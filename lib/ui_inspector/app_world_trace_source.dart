/// The inspector's app-backed trace source.
///
/// The old inspector read ONLY a harness session registry, which normal
/// app use never populates (only an open agent doc registers there). This
/// source materializes the SAME `InspectorTrace` model from Last Answer's
/// realm world — tasks, work items, telemetry, permissions, verdicts,
/// narrations, beats and tool activity — so the full observer (status rule,
/// graph lenses, 2D bands, command palette) has real data without fake
/// sessions. The harness still owns the trace model and the viewer; this
/// file only maps product records into its normalized vocabulary.
///
/// DATA HONESTY LAW (gate A): never stamp `DateTime.now()` on a world
/// record, never invent a causal edge from a null id, never call a sample
/// time an event time. When a record has no clock the WHOLE trace switches
/// to an ordinal `tick+N` axis (declared through [InspectorTrace.clockMode])
/// instead of presenting synthetic instants as wall-clock events.
library;

import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:xsoulspace_agentic_harness_inspector/xsoulspace_agentic_harness_inspector.dart';
// ignore: implementation_imports
import 'package:xsoulspace_agentic_harness_inspector/src/wire_trace.dart'
    show TraceContextCut;

final class AppWorldTraceSource extends TraceSource {
  AppWorldTraceSource({required this.world, required this.chat});

  final WorldStateService world;
  final RealmChatService chat;

  /// A real event clock, or null. Never a fallback to "now".
  static DateTime? _clock(final String? raw) =>
      raw == null ? null : DateTime.tryParse(raw);

  /// An ORDINAL position, not a wall clock. Used only when at least one
  /// record carried no clock; the trace then declares `clockMode: ordinal`
  /// and every temporal lens labels the axis `tick+N`.
  static DateTime _ordinal(final int index) =>
      DateTime.fromMillisecondsSinceEpoch(index + 1, isUtc: true);

  @override
  Future<InspectorTrace?> sample() async {
    try {
      final rows = <TraceRow>[];
      final steps = <TraceStep>[];
      final beats = <TraceBeat>[];
      final needs = <TraceNeed>[];
      final rowClocks = <bool>[];
      var clockMissing = false;
      var beatClockCount = 0;

      void addRow({
        required final DateTime? t,
        required final String actor,
        required final TraceRowKind kind,
        final String? tool,
        final bool? ok,
        final String? errorCode,
        final String? detail,
        final String? chainId,
        final String? occurrenceId,
        final String? threadId,
        final String? replyToOccurrenceId,
        final String? toolResultOccurrenceId,
        final TraceProvenance? provenance,
      }) {
        rowClocks.add(t != null);
        if (t == null) clockMissing = true;
        rows.add(
          TraceRow(
            t: t ?? _ordinal(0),
            actor: actor,
            kind: kind,
            tool: tool,
            ok: ok,
            errorCode: errorCode,
            detail: detail,
            chainId: chainId,
            occurrenceId: occurrenceId,
            threadId: threadId,
            replyToOccurrenceId: replyToOccurrenceId,
            toolResultOccurrenceId: toolResultOccurrenceId,
            provenance: provenance,
          ),
        );
      }

      // Durable tasks: chain and occurrence are the world's own task id —
      // real identity, never a synthesized surrogate.
      for (final task in world.tasks) {
        addRow(
          t: _clock(task.at),
          actor: task.addressees.isEmpty
              ? (task.actorId ?? 'world')
              : task.addressees.first,
          kind: task.terminal
              ? (task.state == 'failed'
                    ? TraceRowKind.bounce
                    : TraceRowKind.stop)
              : TraceRowKind.decision,
          tool: 'task',
          ok: task.terminal ? task.state == 'succeeded' : null,
          errorCode: task.state == 'failed' ? 'task_failed' : null,
          detail: task.summary ?? task.task,
          chainId: task.taskId,
          occurrenceId: 'task:${task.taskId}',
          provenance: TraceProvenance(
            kind: TraceProvenanceKind.decision,
            sourceId: task.taskId,
          ),
        );
      }

      // Open work items are steps. `t` stays null when the item stated no
      // clock — TraceStep permits honest absence.
      for (final item in world.openWorkItems) {
        steps.add(
          TraceStep(
            handle: item.itemId,
            taskId: item.threadId.isEmpty ? null : item.threadId,
            claim:
                item.title ??
                item.firstLine ??
                (item.wish ? 'idea' : item.kind),
            lifecycle: item.inProgress ? 'claimed' : 'open',
            claimantActor: item.owner,
            t: _clock(item.createdAt),
          ),
        );
      }

      // Telemetry: the row's clock is the journal row's own `at`. Counts
      // stay structured in metrics AND become a readable, unit-bearing
      // line — never a bare "0/5706 cached" with no units.
      final telemetry = <String, Object?>{};
      for (final entry in world.telemetryByActor.values) {
        final hit = entry.cacheHitRate;
        telemetry[entry.actorId] = <String, Object?>{
          'rounds': entry.rounds,
          'toolCalls': entry.toolCalls,
          'promptTokens': entry.promptTokens,
          'cachedTokens': entry.cachedTokens,
          'completionTokens': entry.completionTokens,
          'appliedWrites': entry.appliedWrites,
          'cacheHitRate': hit,
        };
        addRow(
          t: _clock(entry.at),
          actor: entry.actorId,
          kind: entry.stalled ? TraceRowKind.bounce : TraceRowKind.toolResult,
          tool: 'tool_loop',
          ok: !entry.stalled,
          errorCode: entry.stalled ? 'loop_stalled' : null,
          detail:
              '${entry.rounds} rounds · ${entry.toolCalls} tool calls · '
              'cache ${entry.cachedTokens} of ${entry.promptTokens} tokens'
              '${hit == null ? '' : ' (${(hit * 100).round()}%)'}',
          chainId: entry.actorId,
          occurrenceId: 'telemetry:${entry.actorId}',
          provenance: TraceProvenance(
            kind: TraceProvenanceKind.pulse,
            sourceId: entry.actorId,
          ),
        );
      }

      for (final permission in world.permissions) {
        final at = _clock(permission.since);
        addRow(
          t: at,
          actor: permission.actorId ?? 'world',
          kind: TraceRowKind.decision,
          tool: 'permission',
          detail: permission.title,
          chainId: permission.sessionId,
          occurrenceId: 'permission:${permission.sessionId}',
          provenance: TraceProvenance(
            kind: TraceProvenanceKind.decision,
            sourceId: permission.sessionId,
          ),
        );
        needs.add(
          TraceNeed(
            id: 'permission:${permission.sessionId}',
            severity: 'permission',
            title: permission.title,
            // Null when the session stated no actor — not the session id.
            actorId: permission.actorId,
            detail: permission.kind,
            at: at,
            sourceId: permission.sessionId,
          ),
        );
      }

      // A verdict row carries no actorId. Resolve it from the real task /
      // permission it names; if nothing names it, the need stays
      // unattributed instead of claiming a fake hub.
      String? verdictActor(final String id) {
        for (final task in world.tasks) {
          if (task.taskId != id) continue;
          return task.actorId ??
              (task.addressees.isEmpty ? null : task.addressees.first);
        }
        for (final permission in world.permissions) {
          if (permission.sessionId == id) return permission.actorId;
        }
        return null;
      }

      for (final verdict in world.verdicts) {
        final success = verdict.state == 'succeeded';
        final at = _clock(verdict.at);
        addRow(
          t: at,
          actor: verdictActor(verdict.id) ?? 'world',
          kind: success ? TraceRowKind.stop : TraceRowKind.bounce,
          tool: 'verdict',
          ok: success,
          errorCode: success ? null : verdict.state,
          detail: verdict.line,
          chainId: verdict.id,
          occurrenceId: 'verdict:${verdict.id}',
          provenance: TraceProvenance(
            kind: TraceProvenanceKind.stop,
            sourceId: verdict.id,
          ),
        );
        if (!success) {
          needs.add(
            TraceNeed(
              id: 'verdict:${verdict.id}',
              severity: 'failed',
              title: verdict.line,
              actorId: verdictActor(verdict.id),
              detail: verdict.spend,
              at: at,
              sourceId: verdict.id,
            ),
          );
        }
      }

      // Beats: every thread id and every reply target is real world data.
      for (final beat in chat.beats) {
        final author = '${beat['author'] ?? ''}';
        final threadId = '${beat['threadId'] ?? ''}';
        final beatId = '${beat['beat'] ?? ''}';
        final text = '${beat['text'] ?? ''}';
        final at = _clock(beat['at'] as String?);
        final replyNum = beat['replyTo'];
        final replyTo = replyNum == null || replyNum is! int
            ? null
            : 'beat:$replyNum';
        final activity = BotToolActivity.from(
          beat['attachments'] as List? ?? const <Object?>[],
        );
        if (activity != null) {
          addRow(
            t: at,
            actor: author,
            kind: TraceRowKind.toolResult,
            tool: activity.tool,
            detail: activity.result,
            chainId: threadId.isEmpty ? null : threadId,
            occurrenceId: 'tool:$beatId',
            threadId: threadId.isEmpty ? null : threadId,
            replyToOccurrenceId: replyTo,
            provenance: TraceProvenance(
              kind: TraceProvenanceKind.toolResult,
              sourceId: '$threadId#$beatId',
            ),
          );
          continue;
        }
        if (text.trim().isEmpty) continue;
        final addressed = beat['addressedTo'] as List? ?? const <Object?>[];
        if (addressed.isNotEmpty) {
          final clocked = at ?? _ordinal(beatClockCount + 1);
          beatClockCount++;
          if (at == null) clockMissing = true;
          beats.add(
            TraceBeat(
              id: '$threadId#$beatId',
              speakerActor: author,
              addressedToActor: '${addressed.first}',
              kind: 'conversation',
              at: clocked,
            ),
          );
        }
        addRow(
          t: at,
          actor: author,
          kind: TraceRowKind.toolResult,
          tool: 'beat',
          detail: text.length > 400 ? '${text.substring(0, 400)}…' : text,
          chainId: threadId.isEmpty ? null : threadId,
          occurrenceId: 'beat:$beatId',
          threadId: threadId.isEmpty ? null : threadId,
          replyToOccurrenceId: replyTo,
          provenance: TraceProvenance(
            kind: TraceProvenanceKind.beat,
            sourceId: '$threadId#$beatId',
          ),
        );
      }

      // One missing clock switches the WHOLE axis to ordinal ticks. A mixed
      // wall/ordinal axis would let the profiler imply real simultaneity
      // between rows that merely share a sample tick.
      final wallClock =
          !clockMissing && rowClocks.isNotEmpty && rowClocks.every((x) => x);
      if (!wallClock) {
        for (var i = 0; i < rows.length; i++) {
          rows[i] = rows[i].copyWith(t: _ordinal(i + 1));
        }
        for (var i = 0; i < beats.length; i++) {
          beats[i] = beats[i].copyWith(at: _ordinal(i + 1));
        }
      }
      rows.sort((a, b) => a.t.compareTo(b.t));

      final health = world.queueHealth;
      final packet = RealmBotHost.lastDispatchPacket;
      final metrics = <String, Object?>{
        'sessionId': 'app-world',
        'clockMode': wallClock ? 'wall' : 'ordinal',
        'rowsWithClock': rowClocks.where((x) => x).length,
        'daemonLive': world.daemonLive,
        'executorLive': world.executorLive,
        'armState': '${world.armState}',
        'running': health.running,
        'queued': health.queued,
        'waitingOnYou': health.waitingOnYou,
        'openWorkItems': world.openWorkItems.length,
        'tasks': world.tasks.length,
        'verdicts': world.verdicts.length,
        'narrations': chat.botNarration.length,
        'telemetryByActor': telemetry,
        'needs': needs.length,
        if (packet != null) 'lastDispatch': packet,
      };

      return InspectorTrace(
        rows: List.unmodifiable(rows),
        steps: List.unmodifiable(steps),
        beats: List.unmodifiable(beats),
        needs: List.unmodifiable(needs),
        projections: _hydrateProjections(packet),
        contextCuts: _hydrateContextCuts(packet),
        clockMode: wallClock ? 'wall' : 'ordinal',
        metrics: metrics,
      );
    } on Object {
      // A world mid-flush is a null, not a thrown viewer error.
      return null;
    }
  }

  /// The dispatch packet records character counts, not token counts. Keep
  /// that distinction visible instead of renaming chars into tokens.
  List<TraceProjection> _hydrateProjections(
    final Map<String, Object?>? packet,
  ) {
    if (packet == null) return const [];
    final actor = packet['actor'];
    if (actor is! String) return const [];
    final buffer = StringBuffer();
    if (packet['systemChars'] is int) {
      buffer.write('system ${packet['systemChars']} chars');
    }
    if (packet['turns'] is int) {
      if (buffer.isNotEmpty) buffer.write(' · ');
      buffer.write('${packet['turns']} turns');
    }
    if (packet['rounds'] is int) {
      if (buffer.isNotEmpty) buffer.write(' · ');
      buffer.write('${packet['rounds']} tool rounds');
    }
    return [
      TraceProjection(
        actor: actor,
        goal: 'dispatch',
        retrievalQuery: buffer.isEmpty ? null : buffer.toString(),
        // Tokens and candidate scores are NOT in the packet. Null/empty
        // means unknown here; the context lens must say so.
      ),
    ];
  }

  List<TraceContextCut> _hydrateContextCuts(
    final Map<String, Object?>? packet,
  ) {
    if (packet == null) return const [];
    final actor = packet['actor'];
    if (actor is! String) return const [];
    final workingSet = <String>[];
    if (packet['systemChars'] is int) {
      workingSet.add('system: ${packet['systemChars']} chars');
    }
    if (packet['turns'] is int) workingSet.add('turns: ${packet['turns']}');
    return [
      TraceContextCut(
        actorHint: actor,
        workingSet: List.unmodifiable(workingSet),
        selectedBeatIds: const [],
        absences: const [
          'candidate scores not recorded',
          'token accounting not recorded',
        ],
        truncated: false,
      ),
    ];
  }
}
