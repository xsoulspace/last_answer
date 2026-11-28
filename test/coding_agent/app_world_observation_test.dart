/// The app-side fold into the ONE harness read model (ADR 0160): every
/// promised section is present, memory keeps its privacy/attribution,
/// no record clock is fabricated, an unfillable section NAMES its blocker,
/// and the read tool pages the same bytes through `queryObservation`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_journal/journal_contracts.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/mcp/observation_mcp_tools.dart';
import 'package:lastanswer/ui_inspector/app_world_observation.dart';
import 'package:mcp_toolkit/mcp_toolkit.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

final class _Resolver implements MemoryWorkspaceResolver {
  const _Resolver(this.root);

  final String root;

  @override
  String contextWorkspace(final String docId) => root;
}

final class _Fixture {
  _Fixture({
    required this.temp,
    required this.workspace,
    required this.memory,
    required this.world,
    required this.chat,
  });

  final Directory temp;
  final String workspace;
  final HarnessMemoryTools memory;
  final WorldStateService world;
  final RealmChatService chat;

  AppWorldObservationSource get source => AppWorldObservationSource(
    world: world,
    chat: chat,
    memory: memory,
    workspace: workspace,
  );

  Future<void> dispose() async {
    chat.dispose();
    world.dispose();
    await temp.delete(recursive: true);
  }
}

Future<_Fixture> _fixture() async {
  final temp = await Directory.systemTemp.createTemp('la_obs_test_');
  final home = Directory('${temp.path}/home')..createSync(recursive: true);
  final workspace = '${temp.path}/workspace';
  // realmProjectKey resolves symlinks of a REAL workspace root.
  Directory(workspace).createSync(recursive: true);
  final memory = HarnessMemoryTools(
    backend: _Resolver(workspace),
    home: home.path,
    realmId: 'obs-test',
  );
  for (final entry in <Map<String, Object?>>[
    <String, Object?>{
      'op': 'note',
      'docId': workspace,
      'actor': 'actor-a',
      'scope': 'actor',
      'text': 'private actor fact',
    },
    <String, Object?>{
      'op': 'note',
      'docId': workspace,
      'actor': 'human',
      'scope': 'commons',
      'text': 'public realm fact',
    },
    <String, Object?>{
      'op': 'note',
      'docId': workspace,
      'actor': 'human',
      'text': 'sealed project fact',
    },
  ]) {
    final receipt = await memory.execute(entry);
    expect(receipt['ok'], isTrue, reason: 'memory note: $receipt');
  }

  final realm = await RealmWorld.open(
    rootOverride: '${temp.path}/realm',
  );
  if (realm == null) fail('realm world unsupported on this platform');
  final roster = ActorRoster(replicaId: 'obs-test')
    ..upsert(
      const ActorProfile(actorId: 'actor-a', displayName: 'Actor A'),
    );
  final chat = RealmChatService(
    debugWorldOverride: realm,
    debugRosterOverride: roster,
    debugStartBotDispatcher: false,
    debugAccountName: 'Human',
  );
  await chat.ensureReady();
  await chat.startThread(
    topic: 'Observation room',
    participants: const <String>['actor-a'],
  );
  await chat.say('first beat');
  await chat.say('second beat');

  final world = WorldStateService(debugDeviceHome: temp.path);
  world.debugTasksOverride = [
    const WorldTaskRow(
      taskId: 'task-1',
      state: 'succeeded',
      task: 'do the thing',
      terminal: true,
      summary: 'done',
      at: '2020-01-01T10:00:00Z',
      actorId: 'actor-a',
    ),
    const WorldTaskRow(
      taskId: 'task-2',
      state: 'queued',
      task: 'no clock here',
      terminal: false,
    ),
  ];
  world.debugTelemetryOverride = <String, ActorTelemetry>{
    'actor-a': const ActorTelemetry(
      actorId: 'actor-a',
      rounds: 2,
      promptTokens: 100,
      cachedTokens: 40,
      stalled: false,
      toolCalls: 1,
      at: '2020-01-01T10:01:00Z',
    ),
  };
  world.debugPermissionsOverride = [
    InboxPermission(
      sessionId: 'session-1',
      title: 'allow one edit',
      answer: (allow) async {},
      actorId: 'actor-a',
      since: '2020-01-01T10:02:00Z',
    ),
  ];
  world.debugVerdictsOverride = const [
    WorldVerdictRow(
      id: 'task-1',
      state: 'succeeded',
      line: 'done',
      at: '2020-01-01T10:03:00Z',
    ),
  ];

  chat.debugNarrationOverride = <String, BotNarration>{
    'actor-a': BotNarration(
      state: BotNarrationState.thinking,
      detail: 'Observation room',
      since: DateTime.utc(2020, 1, 3),
    ),
  };
  RealmBotHost.lastDispatchPacket = <String, Object?>{
    'actor': 'actor-a',
    'threadId': 'thread-1',
    'brainRef': 'local:qwen',
    'sampledPath': 'sampled',
    'systemChars': 100,
    'turns': 2,
    'rounds': 1,
    'tools': <Object?>[],
    'rawChars': 42,
    'cleaned': 'the answer',
    'at': '2020-01-02T10:00:00Z',
  };
  return _Fixture(
    temp: temp,
    workspace: workspace,
    memory: memory,
    world: world,
    chat: chat,
  );
}

AgentCallEntry _entry(final String name) => [
  ...worldObserveMcpEntries(),
  ...worldActMcpEntries(),
].firstWhere((final e) => e.name == name);

bool _okOf(final AgentResult result) => result.data['ok'] == true;

void main() {
  Map<String, Object?>? savedPacket;

  setUp(() {
    savedPacket = RealmBotHost.lastDispatchPacket;
  });

  tearDown(() => RealmBotHost.lastDispatchPacket = savedPacket);

  test('every promised section folds with real ids and privacy tags',
      () async {
    final fixture = await _fixture();
    addTearDown(fixture.dispose);
    final observation = await fixture.source.sample();

    expect(observation.source, appObservationSource);
    for (final section in kAppObservationSections) {
      expect(
        observation.section(section),
        isNotNull,
        reason: 'missing section $section',
      );
    }

    final beats = observation.section('chat/beats')!.records;
    expect(
      beats.map((final r) => r.label),
      contains('first beat'),
    );
    expect(
      beats.every((final r) => r.id.startsWith('beat:')),
      isTrue,
    );

    final actorMemory = observation.section('memory/actor')!.records;
    expect(actorMemory, isNotEmpty);
    expect(actorMemory.first.privacy, 'actor');
    expect(actorMemory.first.actorId, 'actor-a');
    expect(actorMemory.first.data['scope'], 'actor');
    final commons = observation.section('memory/commons')!.records;
    expect(commons, isNotEmpty);
    expect(commons.first.privacy, 'commons');
    final project = observation.section('memory/project')!.records;
    expect(project, isNotEmpty);
    expect(project.first.privacy, 'project');

    final packet = observation.section('thinking/narration')!.records.firstWhere(
      (final r) => r.id == 'dispatch:last',
    );
    expect(packet.privacy, 'volatile');
    for (final key in <String>[
      'threadId',
      'brainRef',
      'sampledPath',
      'tools',
      'rawChars',
      'cleaned',
      'at',
    ]) {
      expect(packet.data.containsKey(key), isTrue, reason: 'packet:$key');
    }
    expect(
      packet.links,
      contains('thread:thread-1'),
    );

    final health = observation.section('world/health')!.records.single;
    expect(health.data.containsKey('daemonPid'), isTrue);
    expect(health.data.containsKey('agentsMode'), isTrue);
    expect(
      health.data.containsKey('palette') ||
          observation
              .section('world/health')!
              .absences
              .any((final a) => a.contains('no model palette declared')),
      isTrue,
    );
    expect(
      observation.section('permissions/grants')!.records,
      isNotEmpty,
    );
    expect(observation.section('ui/surfaces')!.absences, isNotEmpty);
  });

  test('clocks come from records — the sample time is never stamped',
      () async {
    final fixture = await _fixture();
    addTearDown(fixture.dispose);
    final before = DateTime.now().toUtc();
    final observation = await fixture.source.sample();
    final after = DateTime.now().toUtc();

    expect(
      observation.asOf.isBefore(before) == false &&
          observation.asOf.isAfter(after) == false,
      isTrue,
    );
    final all = observation.records.toList();
    for (final record in all) {
      expect(
        record.at == null || record.at!.isBefore(before),
        isTrue,
        reason: '${record.id} carries a fabricated sample clock',
      );
    }

    final task = observation.section('tasks/work')!.records.firstWhere(
      (final r) => r.id == 'task:task-1',
    );
    expect(task.at, DateTime.utc(2020, 1, 1, 10));
    final untimed = observation.section('tasks/work')!.records.firstWhere(
      (final r) => r.id == 'task:task-2',
    );
    expect(untimed.at, isNull);
    final packet = observation.section('thinking/narration')!.records.firstWhere(
      (final r) => r.id == 'dispatch:last',
    );
    expect(packet.at, DateTime.utc(2020, 1, 2, 10));
    final narration = observation
        .section('thinking/narration')!
        .records
        .firstWhere((final r) => r.id == 'thinking:actor-a');
    expect(narration.at, DateTime.utc(2020, 1, 3));
  });

  test('unfillable sections name their blocker', () async {
    final fixture = await _fixture();
    addTearDown(fixture.dispose);
    RealmBotHost.lastDispatchPacket = null;
    final observation = await fixture.source.sample();

    expect(
      observation.section('thinking/narration')!.absences,
      contains('RealmBotHost.lastDispatchPacket not sampled yet'),
    );
    expect(
      observation
          .section('thinking/narration')!
          .absences
          .any((final a) => a.contains('ContextPlan fields not recorded')),
      isTrue,
    );
    expect(
      observation.section('assets')!.absences.any(
            (final a) => a.contains('RealmChatMediaShare keeps no static'),
          ),
      isTrue,
    );

    final coldChat = RealmChatService(
      debugAccountName: 'Human',
      debugStartBotDispatcher: false,
    );
    addTearDown(coldChat.dispose);
    final cold = await AppWorldObservationSource(
      world: fixture.world,
      chat: coldChat,
      memory: fixture.memory,
    ).sample();
    expect(
      cold.section('chat/beats')!.absences,
      contains('chat service not ready'),
    );

    final savedChats = List.of(RealmChatService.debugInstances);
    final savedWorlds = List.of(WorldStateService.debugInstances);
    RealmChatService.debugInstances.clear();
    WorldStateService.debugInstances.clear();
    addTearDown(() {
      RealmChatService.debugInstances
        ..clear()
        ..addAll(savedChats);
      WorldStateService.debugInstances
        ..clear()
        ..addAll(savedWorlds);
    });
    final unbound = await AppWorldObservationSource.sampleLive();
    for (final section in kAppObservationSections) {
      expect(
        unbound.section(section)!.absences,
        isNotEmpty,
        reason: '$section must name the no-service blocker',
      );
    }
  });

  test('world_observe pages the ONE observation; world_act refuses writes',
      () async {
    final fixture = await _fixture();
    addTearDown(fixture.dispose);

    final first = await _entry('world_observe').invokeDirect(<String, Object?>{
      'section': 'chat/beats',
      'limit': 1,
    });
    expect(_okOf(first), isTrue, reason: first.message);
    final sections = (first.data['sections'] as List).cast<Map>();
    expect(sections, hasLength(1));
    expect(sections.first['name'], 'chat/beats');
    final firstRecords = (sections.first['records'] as List).cast<Map>();
    expect(firstRecords, hasLength(1));
    final cursor = sections.first['nextCursor'] as String?;
    expect(cursor, isNotNull);

    final second = await _entry('world_observe').invokeDirect(<String, Object?>{
      'section': 'chat/beats',
      'limit': 1,
      'cursor': cursor!,
    });
    expect(_okOf(second), isTrue, reason: second.message);
    final secondRecords =
        ((second.data['sections'] as List).cast<Map>().first['records'] as List)
            .cast<Map>();
    expect(secondRecords, hasLength(1));
    expect(secondRecords.first['id'], isNot(firstRecords.first['id']));

    final filtered = await _entry('world_observe').invokeDirect(
      <String, Object?>{'section': 'chat/beats', 'query': 'second'},
    );
    expect(_okOf(filtered), isTrue);
    final filteredRecords = ((filtered.data['sections'] as List)
            .cast<Map>()
            .first['records'] as List)
        .cast<Map>();
    expect(filteredRecords.map((final r) => r['label']), contains('second beat'));

    final dry = await _entry('world_act').invokeDirect(<String, Object?>{
      'verb': 'task.say',
      'id': 'beat-1',
      'dryRun': true,
    });
    expect(_okOf(dry), isTrue, reason: dry.message);
    expect(dry.data['verb'], 'task.say');
    expect(dry.data['id'], 'beat-1');

    final unarmed = await _entry('world_act').invokeDirect(
      <String, Object?>{'verb': 'task.say'},
    );
    expect(_okOf(unarmed), isFalse);
    expect(unarmed.message, contains('world_act_not_armed'));

    final configDir = Directory('${fixture.temp.path}/.xsoulspace')
      ..createSync(recursive: true);
    File('${configDir.path}/config.json').writeAsStringSync(
      '{"world_act": true}',
    );
    final armed = await _entry('world_act').invokeDirect(
      <String, Object?>{'verb': 'task.say'},
    );
    // Arming permits an ATTEMPT only — no write authority is added here.
    expect(_okOf(armed), isFalse);
    expect(armed.message, contains('world_act_unbound'));
  });
}
