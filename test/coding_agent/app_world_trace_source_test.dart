/// The full inspector is fed by Last Answer's own world, not by an empty
/// paired-session registry: product records materialize into the ONE
/// harness InspectorTrace model and drive the graph/2D bands.
///
/// Gate A invariants: no fabricated clocks, no fabricated edges, needs
/// attributed to REAL actors only, and honest absence where the world
/// stated nothing.

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_journal/journal_contracts.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/app_world_trace_source.dart';

void main() {
  Map<String, Object?>? savedPacket;

  setUp(() {
    savedPacket = RealmBotHost.lastDispatchPacket;
    RealmBotHost.lastDispatchPacket = null;
  });

  tearDown(() => RealmBotHost.lastDispatchPacket = savedPacket);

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
        actorId: 'arenukvern',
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
        at: '2026-11-28T10:01:00Z',
      ),
    };
    world.debugPermissionsOverride = [
      InboxPermission(
        sessionId: 'session-1',
        title: 'allow one edit',
        answer: (allow) async {},
        actorId: 'ecsaiguide',
        since: '2026-11-28T10:02:00Z',
      ),
    ];
    world.debugVerdictsOverride = [
      const WorldVerdictRow(
        id: 'task-1',
        state: 'failed',
        line: 'coding_source_effect_missing',
        at: '2026-11-28T10:03:00Z',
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
      contains('verdict:task-1'),
    );
    expect(trace.metrics['sessionId'], 'app-world');
    expect(trace.metrics['daemonLive'], isA<bool>());
  });

  test(
    'real clocks are used verbatim — sample time is never stamped',
    () async {
      final world = WorldStateService();
      final chat = RealmChatService(debugAccountName: 'Human');
      addTearDown(() {
        chat.dispose();
        world.dispose();
      });
      world.debugTasksOverride = [
        const WorldTaskRow(
          taskId: 'task-clock',
          state: 'succeeded',
          task: 'timed',
          terminal: true,
          at: '2020-01-01T10:00:00Z',
        ),
      ];
      final before = DateTime.now().toUtc();
      final trace = await AppWorldTraceSource(
        world: world,
        chat: chat,
      ).sample();
      final after = DateTime.now().toUtc();
      expect(trace!.clockMode, 'wall');
      final task = trace.rows.firstWhere(
        (r) => r.occurrenceId == 'task:task-clock',
      );
      expect(task.t.toUtc(), DateTime.utc(2020, 1, 1, 10));
      expect(task.t.isBefore(before), isTrue);
      expect(task.t.isBefore(after), isTrue);
    },
  );

  test('a missing clock switches the WHOLE axis to ordinal ticks', () async {
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    world.debugTasksOverride = [
      const WorldTaskRow(
        taskId: 'task-timed',
        state: 'succeeded',
        task: 'timed',
        terminal: true,
        at: '2026-11-28T10:00:00Z',
      ),
      const WorldTaskRow(
        taskId: 'task-untimed',
        state: 'queued',
        task: 'no clock',
        terminal: false,
      ),
    ];
    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(trace!.clockMode, 'ordinal');
    expect(trace.metrics['clockMode'], 'ordinal');
    expect(trace.metrics['rowsWithClock'], 1);
    // Ordinal ticks are deterministic positions, not a wall clock.
    expect(trace.rows.every((r) => r.t.year == 1970), isTrue);
    final result = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(
      trace.rows.map((r) => r.t.toIso8601String()).toList(),
      result!.rows.map((r) => r.t.toIso8601String()).toList(),
    );
  });

  test('needs name real actors, never an id standing in for one', () async {
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    world.debugTasksOverride = [
      const WorldTaskRow(
        taskId: 'task-actor',
        state: 'failed',
        task: 'do',
        terminal: true,
        actorId: 'real-actor',
        at: '2026-11-28T10:00:00Z',
      ),
    ];
    world.debugPermissionsOverride = [
      InboxPermission(
        sessionId: 'session-actor',
        title: 'allow one edit',
        answer: (allow) async {},
        actorId: 'real-actor',
      ),
    ];
    world.debugVerdictsOverride = [
      const WorldVerdictRow(
        id: 'task-actor',
        state: 'failed',
        line: 'coding_source_effect_missing',
      ),
      const WorldVerdictRow(
        id: 'unknown-session',
        state: 'failed',
        line: 'text_unanswered',
      ),
    ];
    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(trace!.needs.length, 3);
    final permission = trace.needs.firstWhere(
      (n) => n.id == 'permission:session-actor',
    );
    expect(permission.actorId, 'real-actor');
    final attributed = trace.needs.firstWhere(
      (n) => n.id == 'verdict:task-actor',
    );
    expect(attributed.actorId, 'real-actor');
    final unattributed = trace.needs.firstWhere(
      (n) => n.id == 'verdict:unknown-session',
    );
    expect(unattributed.actorId, isNull);
    expect(unattributed.title, 'text_unanswered');
  });

  test('telemetry counts are structured and units are printed', () async {
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    world.debugTelemetryOverride = {
      'ecsaiguide': const ActorTelemetry(
        actorId: 'ecsaiguide',
        rounds: 2,
        promptTokens: 100,
        cachedTokens: 40,
        stalled: false,
        toolCalls: 1,
        at: '2026-11-28T10:00:00Z',
      ),
    };
    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    final byActor = trace!.metrics['telemetryByActor'] as Map<String, Object?>;
    final metrics = byActor['ecsaiguide'] as Map<String, Object?>;
    expect(metrics['rounds'], 2);
    expect(metrics['cachedTokens'], 40);
    expect(metrics['cacheHitRate'], 0.4);
    final row = trace.rows.singleWhere((r) => r.tool == 'tool_loop');
    expect(row.detail, contains('cache 40 of 100 tokens (40%)'));
    expect(row.detail, isNot(contains('0/5706')));
  });

  test('dispatch packet hydrates an honest context projection', () async {
    RealmBotHost.lastDispatchPacket = <String, Object?>{
      'actor': 'ecsaiguide',
      'threadId': 'thread-1',
      'brainRef': 'local:qwen3.5-0.8b',
      'sampledPath': true,
      'systemChars': 1172,
      'turns': 13,
      'rounds': 1,
      'tools': [],
      'rawChars': 10,
      'cleaned': 'The model.',
      'at': '2026-11-28T20:03:02Z',
    };
    final world = WorldStateService();
    final chat = RealmChatService(debugAccountName: 'Human');
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    final trace = await AppWorldTraceSource(world: world, chat: chat).sample();
    expect(trace!.projections, hasLength(1));
    expect(trace.projections.single.actor, 'ecsaiguide');
    expect(trace.projections.single.retrievalQuery, contains('1172 chars'));
    expect(trace.projections.single.workingSetTokens, isNull);
    expect(trace.contextCuts, hasLength(1));
    expect(
      trace.contextCuts.single.absences,
      contains('token accounting not recorded'),
    );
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
    expect(trace.needs, isEmpty);
  });
}
