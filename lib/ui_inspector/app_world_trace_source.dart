/// The inspector's app-backed trace source.
///
/// The old inspector read ONLY a harness session registry, which normal
/// app use never populates (only an open agent doc registers there). This
/// source materializes the SAME `InspectorTrace` model from Last Answer's
/// realm world — tasks, work items, telemetry, permissions, verdicts,
/// narrations, beats and tool activity — so the full observer (status rule,
/// 3D scene, 2D bands, command palette) has real data without fake
/// sessions. The harness still owns the trace algorithm and the viewer;
/// this file only maps product records into its normalized vocabulary.
library;

import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:xsoulspace_agentic_harness_inspector/xsoulspace_agentic_harness_inspector.dart';

final class AppWorldTraceSource extends TraceSource {
  AppWorldTraceSource({required this.world, required this.chat});

  final WorldStateService world;
  final RealmChatService chat;

  static DateTime _time(String? raw) =>
      DateTime.tryParse(raw ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<InspectorTrace?> sample() async {
    try {
      final now = DateTime.now();
      final rows = <TraceRow>[];
      final steps = <TraceStep>[];
      final beats = <TraceBeat>[];

      for (final task in world.tasks) {
        rows.add(
          TraceRow(
            t: _time(task.at),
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
          ),
        );
      }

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
            t: _time(item.createdAt),
          ),
        );
      }

      for (final entry in world.telemetryByActor.values) {
        rows.add(
          TraceRow(
            t: now,
            actor: entry.actorId,
            kind: entry.stalled ? TraceRowKind.bounce : TraceRowKind.toolResult,
            tool: 'tool_loop',
            ok: !entry.stalled,
            errorCode: entry.stalled ? 'loop_stalled' : null,
            detail:
                '${entry.rounds} rounds · ${entry.toolCalls} tools · '
                '${entry.cachedTokens}/${entry.promptTokens} cached',
            chainId: entry.actorId,
            occurrenceId: 'telemetry:${entry.actorId}',
            provenance: TraceProvenance(
              kind: TraceProvenanceKind.pulse,
              sourceId: entry.actorId,
            ),
          ),
        );
      }

      for (final permission in world.permissions) {
        rows.add(
          TraceRow(
            t: _time(permission.since),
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
          ),
        );
      }

      for (final verdict in world.verdicts) {
        final success = verdict.state == 'succeeded';
        rows.add(
          TraceRow(
            t: _time(verdict.at),
            actor: 'world',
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
          ),
        );
      }

      for (final beat in chat.beats) {
        final author = '${beat['author'] ?? ''}';
        final threadId = '${beat['threadId'] ?? ''}';
        final text = '${beat['text'] ?? ''}';
        final activity = BotToolActivity.from(
          beat['attachments'] as List? ?? const <Object?>[],
        );
        if (activity != null) {
          rows.add(
            TraceRow(
              t: _time(beat['at'] as String?),
              actor: author,
              kind: TraceRowKind.toolResult,
              tool: activity.tool,
              detail: activity.result,
              chainId: threadId,
              occurrenceId: 'tool:${beat['beat']}',
              provenance: TraceProvenance(
                kind: TraceProvenanceKind.toolResult,
                sourceId: '$threadId#${beat['beat']}',
              ),
            ),
          );
          continue;
        }
        if (text.trim().isEmpty) continue;
        final addressed = (beat['addressedTo'] as List? ?? const <Object?>[]);
        if (addressed.isNotEmpty) {
          beats.add(
            TraceBeat(
              id: '$threadId#${beat['beat']}',
              speakerActor: author,
              addressedToActor: '${addressed.first}',
              kind: 'conversation',
              at: _time(beat['at'] as String?),
            ),
          );
        }
        rows.add(
          TraceRow(
            t: _time(beat['at'] as String?),
            actor: author,
            kind: TraceRowKind.toolResult,
            tool: 'beat',
            detail: text.length > 400 ? '${text.substring(0, 400)}…' : text,
            chainId: threadId,
            occurrenceId: 'beat:${beat['beat']}',
            threadId: threadId,
            provenance: TraceProvenance(
              kind: TraceProvenanceKind.beat,
              sourceId: '$threadId#${beat['beat']}',
            ),
          ),
        );
      }

      final health = world.queueHealth;
      final metrics = <String, Object?>{
        'sessionId': 'app-world',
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
        'lastDispatch': RealmBotHost.lastDispatchPacket,
      };
      // The replay world builds a monotonic tick log from row order: feed
      // it chronological rows, never the service's mixed emit order.
      rows.sort((a, b) => a.t.compareTo(b.t));
      return InspectorTrace(
        rows: List.unmodifiable(rows),
        steps: List.unmodifiable(steps),
        beats: List.unmodifiable(beats),
        metrics: metrics,
      );
    } on Object {
      // A world mid-flush is a null, not a thrown viewer error.
      return null;
    }
  }
}
