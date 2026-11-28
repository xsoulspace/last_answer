/// The full inspector is fed by Last Answer's own world, not by an empty
/// paired-session registry: product records materialize into the ONE
/// harness InspectorTrace model and drive the existing 3D/2D bands.

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_journal/journal_contracts.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/app_world_trace_source.dart';
import 'package:xsoulspace_agentic_harness_inspector/xsoulspace_agentic_harness_inspector.dart';

void main() {
  test('realm world records become an InspectorTrace', () async {
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    world.debugTasksOverride = [
      const WorldTaskRow(
        taskId: 'task-1',
        state: 'succeeded',
        task: 'do the thing',
        terminal: true,
        summary: 'done',
        at: '2026-11-28T10:00:00Z',
      ),
    ];
    world.debugTelemetryOverride = {
      'ecsaiguide': const ActorTelemetry(
        actorId: 'ecsaiguide',
        rounds: 2,
        promptTokens: 100,
        cachedTokens: 40,
        stalled: false,
        toolCalls: 1,
      ),
    };
    world.debugPermissionsOverride = [
      InboxPermission(
        sessionId: 'session-1',
        title: 'allow one edit',
        answer: (allow) async {},
      ),
    ];
    world.debugVerdictsOverride = [
      const WorldVerdictRow(
        id: 'verdict-1',
        state: 'failed',
        line: 'coding_source_effect_missing',
      ),
    ];

    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(trace, isNotNull);
    expect(trace!.rows.map((row) => row.occurrenceId), contains('task:task-1'));
    expect(
      trace.rows.map((row) => row.occurrenceId),
      contains('telemetry:ecsaiguide'),
    );
    expect(
      trace.rows.map((row) => row.occurrenceId),
      contains('permission:session-1'),
    );
    expect(
      trace.rows.map((row) => row.occurrenceId),
      contains('verdict:verdict-1'),
    );
    expect(trace.metrics['sessionId'], 'app-world');
    expect(trace.metrics['daemonLive'], isA<bool>());
  });

  test('sampling never throws when services are empty', () async {
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(trace, isNotNull);
    expect(trace!.rows, isEmpty);
  });
}
