/// ADR 0122/0136/0121 — the complete context wiring: exact viewport
/// sizing, honest disclosure, one span renderer, speaker grouping, and
/// the tool loop that finally executes declared actions instead of
/// answering `tool_call_unbound`.

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_journal/bot_dispatch_loop.dart';
import 'package:lastanswer/ui_chat/actor_brain.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';
import 'package:xsoulspace_inference_core/xsoulspace_inference_core.dart';

void main() {
  group('exact viewport sizing', () {
    test('one huge old beat no longer decides the tier', () {
      final chars = List<int>.filled(30, 40);
      chars[0] = 30000;
      final plan = ContextPlan.resolve(
        profile: const ContextProfile(windowTokens: 1000),
        systemChars: 200,
        promptChars: chars.fold<int>(0, (sum, n) => sum + n),
        beatCount: 30,
        beatChars: chars,
        absoluteBeatCount: 40,
      );
      // Quantized front at 38; the page carries only beats 38..40.
      expect(plan.omittedBeats, 27);
      expect(plan.pageStart, 27);
      expect(plan.transcriptTokens, 30); // 3 × 40 chars / 4
    });

    test('omitted count is exact even without tier compression', () {
      final plan = ContextPlan.resolve(
        profile: const ContextProfile(windowTokens: 256000),
        systemChars: 100,
        promptChars: 1000,
        beatCount: 42,
        beatChars: List<int>.filled(42, 24),
        absoluteBeatCount: 42,
      );
      expect(plan.compressed, isFalse);
      expect(plan.omittedBeats, greaterThan(0));
    });
  });

  group('one span renderer', () {
    test('head+tail names the exact omission and the pan route', () {
      final span = projectDispatchSpan(
        text: '0123456789' * 10,
        budget: 20,
        panRoute: 'thread_read(beat:12)',
      );
      expect(span.clipped, isTrue);
      expect(span.omittedChars, 80);
      expect(span.text, contains('80 chars omitted'));
      expect(span.text, contains('thread_read(beat:12)'));
      expect(span.text.length, lessThan(100));
    });

    test('viewport disclosure is gated on the window, not on compressed', () {
      expect(
        viewportDisclosure(
          omittedBeats: 0,
          shownBeats: 24,
          panRoute: 'thread_read',
        ),
        isEmpty,
      );
      final line = viewportDisclosure(
        omittedBeats: 18,
        shownBeats: 24,
        panRoute: 'thread_read(afterBeat:0, limit:18)',
      );
      expect(line, contains('18 older beats'));
      expect(line, contains('thread_read(afterBeat:0, limit:18)'));
    });
  });

  test('consecutive same-author beats fold into one speaker turn', () {
    final groups = groupDispatchBeats(
      beats: const [
        DispatchBeat(beat: 12, author: 'ada', text: 'one'),
        DispatchBeat(beat: 13, author: 'ada', text: 'two'),
        DispatchBeat(beat: 14, author: 'ada', text: 'three'),
        DispatchBeat(beat: 15, author: 'bob', text: 'four'),
      ],
      selfActorId: 'guide',
      displayName: (id) => id == 'ada' ? 'Ada' : id,
    );
    expect(groups.length, 2);
    expect(groups.first.beats, [12, 13, 14]);
    expect(groups.first.label, contains('beats 12–14'));
    expect(groups.first.text, 'one\ntwo\nthree');
    expect(groups.last.fromMe, isFalse);
  });

  group('declared actions', () {
    ToolRegistry registry() => ToolRegistry()
      ..register(
        ToolDef(
          name: const ToolName('thread_read'),
          description: 'read beats',
          execute: (args) async => 'ok',
        ),
      );

    test('a JSON envelope becomes a bound tool call', () {
      final calls = declaredActions(
        '{"name":"thread_read","arguments":{"limit":8}}',
        registry(),
      );
      expect(calls.length, 1);
      expect(calls.first.name.value, 'thread_read');
      expect(calls.first.arguments['limit'], 8);
    });

    test('plain prose is never demoted into a tool call', () {
      expect(declaredActions('a perfectly ordinary reply', registry()), isEmpty);
    });

    test('malformed envelopes bounce as a named invalid action', () {
      final calls = declaredActions('{"name":', registry());
      expect(calls.single.name.value, '__invalid_action');
    });
  });

  test('bot loop executes calls on an append-only prompt', () async {
    final seenSystems = <String>[];
    final seenTurns = <List<BrainTurn>>[];
    final brain = _SequencedBrain((system, turns) {
      seenSystems.add(system);
      seenTurns.add(List.of(turns));
    });
    final registry = ToolRegistry()
      ..register(
        ToolDef(
          name: const ToolName('thread_read'),
          description: 'read beats',
          execute: (args) async => 'beat 3: the answer',
        ),
      );
    final result = await BotDispatchLoop(
      brain: brain,
      registry: registry,
      posture: const BotToolPosture(),
    ).run(system: 'head', turns: const [
      BrainTurn(fromMe: false, content: 'oldest'),
      BrainTurn(fromMe: false, content: 'question'),
    ]);

    expect(result.usedTools, isTrue);
    expect(result.toolCalls, ['thread_read']);
    expect(result.text, 'final answer');
    // The head never changes and round two strictly APPENDS turns — the
    // provider prefix cache survives every tool round.
    expect(seenSystems.length, 2);
    expect(seenSystems.first, seenSystems.last);
    expect(seenTurns.last.length, greaterThan(seenTurns.first.length));
    expect(seenTurns.last.sublist(0, seenTurns.first.length), seenTurns.first);
  });

  test('posture is deny-by-default', () {
    const posture = BotToolPosture();
    expect(posture.ray, isFalse);
    expect(posture.memory, isFalse);
    expect(posture.say, isFalse);
    final armed = BotToolPosture.fromConfig({
      'realm_bot_tools': {'ray': true, 'memory': true},
    });
    expect(armed.ray, isTrue);
    expect(armed.memory, isTrue);
    expect(armed.say, isFalse);
  });
}

final class _SequencedBrain implements ActorBrain {
  _SequencedBrain(this.observe);

  final void Function(String system, List<BrainTurn> turns) observe;
  var _round = 0;

  @override
  String get ref => 'test:sequenced';

  @override
  String get label => 'sequenced';

  @override
  Future<String> generate({
    required String system,
    required List<BrainTurn> turns,
  }) async {
    observe(system, turns);
    return 'unreachable';
  }

  @override
  Stream<String>? streamGenerate({
    required String system,
    required List<BrainTurn> turns,
  }) => null;

  @override
  Future<BrainToolResult> generateWithTools({
    required String system,
    required List<BrainTurn> turns,
    ToolRegistry? registry,
  }) async {
    observe(system, turns);
    _round++;
    if (_round == 1) {
      return const BrainToolResult(
        text: '{"name":"thread_read","arguments":{"limit":8}}',
      );
    }
    return const BrainToolResult(text: 'final answer');
  }
}
