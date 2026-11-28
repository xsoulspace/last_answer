/// ADR 0121/0136 — the missing host half of local-model tooling.
///
/// The inference client can render tool contracts and parse tool calls,
/// but nothing used to execute them: a declared action envelope from a
/// local bot failed with `tool_call_unbound` and became a `degraded:`
/// status. This loop ports the proven shape from the harness
/// `RealmActorToolLoop` down into the in-app bot path:
///
///   * frozen head = persona + SORTED tool contracts (byte-stable),
///   * append-only turns: round k's prompt is a prefix of round k+1's,
///   * declared JSON envelopes work on brains with no native tool channel,
///   * idle bound, repeat-stall breaker and named convergence nudges,
///   * results are head+tail projected with an exact pan route,
///   * one final plain-text answer; tool rounds are never durable beats.
library;

import 'dart:convert';

import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/ui_chat/actor_brain.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart'
    show projectDispatchSpan;
import 'package:xsoulspace_inference_core/xsoulspace_inference_core.dart';

/// Owner-gated posture for in-app bots. Deny by default: absent config
/// gives the read floor only — every tool beyond it needs an explicit
/// `realm_bot_tools` key, written through the harness config doors.
final class BotToolPosture {
  const BotToolPosture({
    this.ray = false,
    this.memory = false,
    this.say = false,
    this.toolBeats = false,
    this.maxRounds = 6,
  });

  factory BotToolPosture.fromConfig(Map<String, Object?>? config) {
    final raw = config?['realm_bot_tools'];
    if (raw is! Map) return const BotToolPosture();
    final max = raw['maxRounds'];
    return BotToolPosture(
      ray: raw['ray'] == true,
      memory: raw['memory'] == true,
      say: raw['say'] == true,
      toolBeats: raw['toolBeats'] == true,
      maxRounds: max is int && max >= 2 && max <= 24 ? max : 6,
    );
  }

  /// Ranked ray retrieval (`thread_search`).
  final bool ray;

  /// Actor memory wake / find / note.
  final bool memory;

  /// The `say` verb (replies to a named thread).
  final bool say;

  /// Durable, filterable tool-activity beats (off by default: activity is
  /// narrated either way, and only an owner opts into journal rows).
  final bool toolBeats;

  /// Idle/work bound for one dispatch.
  final int maxRounds;
}

/// The one answer a dispatch posts, plus honest accounting.
final class BotDispatchLoopResult {
  const BotDispatchLoopResult({
    required this.text,
    required this.rounds,
    required this.toolCalls,
  });

  final String text;
  final int rounds;

  /// Tool names in execution order (telemetry and narration).
  final List<String> toolCalls;

  bool get usedTools => toolCalls.isNotEmpty;
}

/// One bounded generation with tools. Created per dispatch; the brain and
/// registry outlive it.
final class BotDispatchLoop {
  BotDispatchLoop({
    required this.brain,
    required this.registry,
    required this.posture,
    this.onActivity,
    this.onToolBeat,
    this.resultBudgetChars = 12000,
  });

  final ActorBrain brain;
  final ToolRegistry registry;
  final BotToolPosture posture;

  /// Narration/telemetry hook. Never receives a partial answer as a beat.
  final void Function(String line)? onActivity;

  /// Optional durable tool-activity sink (owner-gated). Each call produces
  /// ONE structured activity record; it is never a partial assistant answer.
  final void Function(BotToolActivity activity)? onToolBeat;

  /// The dispatch's projection budget (tiered by [ContextPlan]).
  final int resultBudgetChars;

  /// [seedText] is an already-generated first round (the streaming path
  /// in the bot host): the loop executes its declared actions instead of
  /// generating twice. Without it, round one calls
  /// [ActorBrain.generateWithTools].
  Future<BotDispatchLoopResult> run({
    required String system,
    required List<BrainTurn> turns,
    String? seedText,
  }) async {
    // `system` is the frozen head: persona + SORTED tool contracts. The
    // caller composes it once so the first (streamed) round and every
    // later round see byte-identical bytes — the cache law.
    var current = List<BrainTurn>.of(turns);
    final audit = <String>[];
    final repeats = <String, int>{};
    var rounds = 0;
    var roundsSinceWork = 0;
    var emptyResponses = 0;
    var lastResults = '';
    var stalled = false;
    var text = '';
    final circuitBreaker = posture.maxRounds + 4;

    while (roundsSinceWork < posture.maxRounds && rounds < circuitBreaker) {
      rounds++;
      final BrainToolResult response;
      if (rounds == 1 && seedText != null) {
        response = BrainToolResult(text: seedText);
      } else {
        response = await brain.generateWithTools(
          system: system,
          turns: current,
          registry: registry,
        );
      }
      text = response.text;
      var calls = response.toolCalls;
      if (calls.isEmpty && text.trim().isNotEmpty) {
        calls = declaredActions(text, registry);
      }
      if (calls.isEmpty) {
        if (text.trim().isEmpty && emptyResponses < 2) {
          emptyResponses++;
          current = [
            ...current,
            const BrainTurn(
              fromMe: false,
              content:
                  '(Your last reply was empty. Call a tool to '
                  'continue, or reply with your final message now.)',
            ),
          ];
          continue;
        }
        return BotDispatchLoopResult(
          text: text.trim().isEmpty
              ? '(empty model response after $rounds round(s) — ask again)'
              : text.trim(),
          rounds: rounds,
          toolCalls: List.of(audit),
        );
      }
      final results = StringBuffer();
      for (final call in calls) {
        final name = call.name.value;
        final output = await _executeCall(registry, call);
        audit.add(name);
        onActivity?.call('tool: $name');
        final projected = projectDispatchSpan(
          text: output,
          budget: resultBudgetChars,
          panRoute: 'thread_read(toolResult:$name, offset:0)',
        );
        onToolBeat?.call(
          BotToolActivity(
            tool: name,
            arguments: jsonEncode(call.arguments),
            result: projected.text,
            panRoute: projected.panRoute,
          ),
        );
        results.writeln('- $name → ${projected.text}');
        final key = '$name:${jsonEncode(call.arguments)}';
        final count = (repeats[key] ?? 0) + 1;
        repeats[key] = count;
        if (count >= 3) {
          stalled = true;
          onActivity?.call('repeat-stall: $name');
        }
      }
      final roundResults = results.toString();
      final worked = roundResults != lastResults;
      roundsSinceWork = worked ? 0 : roundsSinceWork + 1;
      lastResults = roundResults;
      if (stalled) break;

      // Repair law: the model's own envelope re-enters as its own named
      // turn. A refused attempt the model can no longer see makes repair
      // blind guessing (a real failure in the 2026-11-04 live run).
      final own = text.length > 1200
          ? '${text.substring(0, 1200)}…[own reply clipped — '
                're-issue envelopes in full]'
          : text;
      final converge = roundsSinceWork >= posture.maxRounds - 3
          ? ' The idle bound is near ($roundsSinceWork rounds without '
                'new work): converge now — one tool call and your final '
                'reply.'
          : '';
      final repair = roundResults.contains('INVALID ACTION')
          ? ' A result above is INVALID ACTION: your previous envelope '
                'is quoted as your turn just above it — re-issue the SAME '
                'tool with exactly the fix named, changing nothing else.'
          : '';
      current = [
        ...current,
        BrainTurn(fromMe: true, content: own),
        BrainTurn(
          fromMe: false,
          content:
              'Tool results:\n$roundResults\n'
              'Continue: call more tools to do the work, or reply with '
              'your final one message now.$converge$repair',
        ),
      ];
    }
    return BotDispatchLoopResult(
      text: text.trim().isEmpty
          ? '(tool bound reached without a final reply — ask again)'
          : text.trim(),
      rounds: rounds,
      toolCalls: List.of(audit),
    );
  }
}

Future<String> _executeCall(ToolRegistry registry, ToolCall call) async {
  final def = registry.get(call.name);
  if (def == null) {
    return 'INVALID ACTION: unknown tool ${call.name.value}';
  }
  try {
    return await def.execute(call.arguments) ?? '(no output)';
  } on Object catch (error) {
    return 'TOOL ERROR ${call.name.value}: $error';
  }
}

/// Contracts in SORTED name order so the head is byte-stable across
/// dispatches (ADR 0136) — an unsorted registry cold-starts the cache.
String workDiscipline(ToolRegistry registry) {
  final contracts = [
    for (final tool in registry.tools.values)
      {
        'name': tool.name.value,
        'description': tool.description,
        'arguments': tool.argsSchema.toJson(),
      },
  ]..sort((a, b) => (a['name']! as String).compareTo(b['name']! as String));
  return 'You act through DECLARED ACTIONS. To use a tool, reply with a '
      'JSON object {"name":"tool name","arguments":{...}}, optionally in '
      'a json fence. You MAY chain several envelopes in one reply; every '
      'result comes back together. No other keys; anything that is not '
      'an envelope-shaped JSON object is read as your plain message. '
      'Available tool contracts: ${jsonEncode(contracts)}. '
      'A large result comes back head+tail — pan the rest with the named '
      'thread_read route. When the work is done, reply with ONE short '
      'plain sentence (no JSON) — that ends your turn.';
}

/// Declared action envelopes → tool calls, IN ORDER. SHAPE is the
/// discriminator: brace-led text or a complete fence means envelope
/// intent; malformed or unknown envelopes bounce as NAMED invalid-action
/// results the model repairs from; prose with no envelope is just a
/// reply (never demoted, never executed).
List<ToolCall> declaredActions(String text, ToolRegistry registry) {
  final body = text.trim();
  final shaped =
      body.startsWith('{') || body.startsWith('[') || body.contains('```');
  if (!shaped) return const <ToolCall>[];
  final calls = <ToolCall>[];
  for (final match in RegExp(
    r'```(?:json)?\s*([\s\S]*?)```',
  ).allMatches(text)) {
    _addEnvelope(match.group(1)!, registry, calls);
  }
  if (body.startsWith('{') || body.startsWith('[')) {
    _addEnvelope(body, registry, calls);
  }
  if (calls.isEmpty) {
    calls.add(
      ToolCall(
        name: const ToolName('__invalid_action'),
        arguments: <String, dynamic>{
          'reason': 'malformed tool envelope',
          'received': text.length > 200 ? text.substring(0, 200) : body,
        },
      ),
    );
  }
  return calls;
}

void _addEnvelope(String raw, ToolRegistry registry, List<ToolCall> out) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw.trim());
  } on Object {
    return;
  }
  void addOne(Object? value) {
    if (value is! Map) return;
    final name = value['name'];
    if (name is! String || name.isEmpty) return;
    final args = value['arguments'];
    out.add(
      ToolCall(
        name: ToolName(name),
        arguments: args is Map
            ? Map<String, dynamic>.from(args)
            : <String, dynamic>{},
      ),
    );
  }

  if (decoded is List) {
    decoded.forEach(addOne);
  } else {
    addOne(decoded);
  }
}
