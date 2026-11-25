/// Item 2e — the ACP external-actor bridge v1, pinned over the REAL
/// [RealmChatService] on a hermetic [RealmWorld] (the runAsync-style
/// real-IO pattern the room tests use). The transport is scripted: a
/// beat becomes a prompt, the streamed deltas land as ONE attributed
/// beat, permissions surface as 0c rows, and stop() tears down clean.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_agents/acp/acp_actor_bridge.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_registry.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_transport.dart';
import 'package:lastanswer/data_agents/acp/acp_live_turn.dart';
import 'package:lastanswer/data_agents/acp/acp_shot_session.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_claim.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart';

/// A scripted [AcpBridgeTransport]: records prompts, replays queued
/// update scripts per turn, and lets the test emit permission requests.
final class _ScriptedTransport implements AcpBridgeTransport {
  final List<String> prompts = <String>[];
  final List<List<AcpPromptUpdate>> _script = <List<AcpPromptUpdate>>[];
  final List<AcpBridgePermissionRequest> _pending =
      <AcpBridgePermissionRequest>[];
  final StreamController<AcpBridgePermissionRequest> _permissions =
      StreamController<AcpBridgePermissionRequest>.broadcast();

  bool started = false;
  bool stopped = false;
  int sessions = 0;
  int resumes = 0;
  String? workingDirectory;
  Object? nextError;
  Object? resumeError;
  final Set<String> _ids = <String>{};

  void scriptReply(final List<AcpPromptUpdate> updates) => _script.add(updates);

  void emitPermission(final AcpBridgePermissionRequest request) {
    _pending.add(request);
    _permissions.add(request);
  }

  @override
  Future<void> start() {
    started = true;
    return Future<void>.value();
  }

  @override
  Future<String> newSession(final String workingDirectory) {
    sessions++;
    this.workingDirectory = workingDirectory;
    final id = 'scripted-session-$sessions';
    _ids.add(id);
    return Future<String>.value(id);
  }

  @override
  Future<String> resume(
    final String sessionId, {
    required final String workingDirectory,
  }) {
    resumes++;
    this.workingDirectory = workingDirectory;
    final error = resumeError;
    if (error != null) return Future<String>.error(error);
    _ids.add(sessionId);
    return Future<String>.value(sessionId);
  }

  @override
  Stream<AcpPromptUpdate> send(
    final String prompt, {
    required final String sessionId,
  }) {
    if (!_ids.contains(sessionId)) {
      return Stream<AcpPromptUpdate>.error(StateError('acp_bridge_no_session'));
    }
    prompts.add(prompt);
    final updates = _script.isEmpty
        ? const <AcpPromptUpdate>[]
        : _script.removeAt(0);
    final error = nextError;
    nextError = null;
    final controller = StreamController<AcpPromptUpdate>();
    scheduleMicrotask(() {
      updates.forEach(controller.add);
      if (error != null) controller.addError(error);
      unawaited(controller.close());
    });
    return controller.stream;
  }

  @override
  Stream<AcpBridgePermissionRequest> get permissionRequests =>
      _permissions.stream;

  @override
  List<AcpBridgePermissionRequest> get pendingPermissions =>
      List<AcpBridgePermissionRequest>.unmodifiable(_pending);

  @override
  Future<void> stop() {
    stopped = true;
    return Future<void>.value();
  }

  Future<void> dispose() async {
    await _permissions.close();
  }
}

/// A transport whose prompt stream stays open until [closeTurn].
final class _HeldTransport implements AcpBridgeTransport {
  final List<String> prompts = <String>[];
  final StreamController<AcpPromptUpdate> _updates =
      StreamController<AcpPromptUpdate>();
  final StreamController<AcpBridgePermissionRequest> _permissions =
      StreamController<AcpBridgePermissionRequest>.broadcast();

  bool started = false;
  String? workingDirectory;
  final Set<String> _ids = <String>{};

  void add(final AcpPromptUpdate update) => _updates.add(update);

  Future<void> closeTurn() => _updates.close();

  @override
  Future<void> start() {
    started = true;
    return Future<void>.value();
  }

  @override
  Future<String> newSession(final String workingDirectory) {
    this.workingDirectory = workingDirectory;
    _ids.add('held-session');
    return Future<String>.value('held-session');
  }

  @override
  Future<String> resume(
    final String sessionId, {
    required final String workingDirectory,
  }) {
    this.workingDirectory = workingDirectory;
    _ids.add(sessionId);
    return Future<String>.value(sessionId);
  }

  @override
  Stream<AcpPromptUpdate> send(
    final String prompt, {
    required final String sessionId,
  }) {
    prompts.add(prompt);
    return _updates.stream;
  }

  @override
  Stream<AcpBridgePermissionRequest> get permissionRequests =>
      _permissions.stream;

  @override
  List<AcpBridgePermissionRequest> get pendingPermissions => const [];

  @override
  Future<void> stop() => Future<void>.value();

  Future<void> dispose() => _permissions.close();
}

/// One hermetic room: a world, a service, the bridged agent actor, its
/// DM thread, and the human's id.
final class _Room {
  _Room({
    required this.temp,
    required this.world,
    required this.service,
    required this.bridgeActor,
    required this.threadId,
    required this.humanId,
  });

  final Directory temp;
  final RealmWorld world;
  final RealmChatService service;
  final ActorProfile bridgeActor;
  final String threadId;
  final String humanId;

  Future<void> dispose() async {
    service.dispose();
    await temp.delete(recursive: true);
  }
}

Future<_Room> _openRoom(final String label) async {
  final temp = await Directory.systemTemp.createTemp('la_acp_bridge_$label');
  final opened = await RealmWorld.open(rootOverride: temp.path);
  if (opened == null) {
    await temp.delete(recursive: true);
    fail('realm world unsupported on this platform');
  }
  final service = RealmChatService(
    debugWorldOverride: opened,
    debugRosterOverride: ActorRoster(replicaId: 'tester'),
    debugStartBotDispatcher: false,
  );
  await service.ensureReady();
  final bridgeActor = (await service.createActor(
    displayName: 'Codex (bridged)',
    kind: ActorKind.agent,
    brainRef: 'acp:codex',
    role: 'acp bridge',
  ))!;
  await service.openDm(bridgeActor.actorId);
  final threadId = service.dmThreadOf(bridgeActor.actorId);
  if (threadId == null) fail('no DM thread for the bridged actor');
  return _Room(
    temp: temp,
    world: opened,
    service: service,
    bridgeActor: bridgeActor,
    threadId: threadId,
    humanId: service.humanActorId!,
  );
}

AcpActorBridge _startBridge(
  final _Room room,
  final AcpBridgeTransport transport,
) {
  final bridge = AcpActorBridge(
    actorId: room.bridgeActor.actorId,
    agentId: 'codex',
    threadId: room.threadId,
    workingDirectory: room.temp.path,
    transport: transport,
  );
  AcpBridgeRegistry.register(bridge);
  bridge.start(room.service);
  return bridge;
}

/// Polls with real delays until [done] is true (plain `test()` runs real
/// async — no fake clock to pump).
Future<void> _settle(
  final bool Function() done, {
  final String reason = 'condition',
  // 20s, not 8s: these conditions poll real async chains (journal read +
  // service notify + bridge scan) with no fake clock to pump, and the
  // full-suite parallel load stretches them well past 8s (the observed
  // cursor-seed flake). A longer deadline only delays the give-up point;
  // it never changes a passing run.
  final Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for $reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<List<Map<String, Object?>>> _beatsUntil(
  final _Room room,
  final bool Function(List<Map<String, Object?>>) done, {
  final Duration timeout = const Duration(seconds: 8),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    final beats = await room.service.beatsFor(room.threadId);
    if (done(beats)) return beats;
    if (DateTime.now().isAfter(deadline)) return beats;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<Map<String, Object?>> _storedBeat(
  final _Room room,
  final int number,
) async {
  final beats = await _beatsUntil(
    room,
    (final rows) => rows.any((final row) => row['beat'] == number),
  );
  return beats.firstWhere((final row) => row['beat'] == number);
}

Future<int> _replyFrom(
  final _Room room,
  final String actor,
  final int parent,
) async {
  final beats = await _beatsUntil(
    room,
    (final rows) => rows.any(
      (final row) => row['author'] == actor && row['replyTo'] == parent,
    ),
  );
  final reply = beats.firstWhere(
    (final row) => row['author'] == actor && row['replyTo'] == parent,
  );
  return reply['beat']! as int;
}

String _spoken(final String author, final String text) => '$author: $text';

String _textReplyingTo(
  final List<Map<String, Object?>> beats,
  final String actor,
  final int parent,
) {
  final reply = beats.firstWhere(
    (final row) => row['author'] == actor && row['replyTo'] == parent,
  );
  return '${reply['text']}';
}

void main() {
  tearDown(AcpBridgeRegistry.debugReset);

  // (a) An addressed beat becomes exactly ONE prompt; the streamed deltas
  // land as ONE attributed beat (author = the bridge actor, addressedTo =
  // the human), tool statuses as a compact trailing line.
  test('addressed beat -> one prompt -> one attributed beat', () async {
    final room = await _openRoom('a');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    transport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'Hello'),
      AcpPromptUpdate(textDelta: ', world'),
      AcpPromptUpdate(message: 'shell', toolStatus: 'completed'),
    ]);
    final bridge = _startBridge(room, transport);
    addTearDown(bridge.stop);
    await _settle(() => bridge.cursorSeeded, reason: 'cursor seed');

    await room.service.say('please greet');

    final beats = await _beatsUntil(room, (final b) => b.length >= 2);
    expect(transport.prompts, <String>[_spoken(room.humanId, 'please greet')]);
    expect(transport.started, isTrue);
    expect(transport.workingDirectory, room.temp.path);
    expect(beats, hasLength(greaterThanOrEqualTo(2)));
    final reply = beats.last;
    expect(reply['author'], room.bridgeActor.actorId);
    expect((reply['addressedTo']! as List).cast<String>(), <String>[
      room.humanId,
    ]);
    expect(reply['text'], 'Hello, world');
    expect('${reply['text']}', isNot(contains('· tool:')));
    final turn = acpTurnOf(reply['attachments'] as List? ?? const []);
    expect(turn, isNotNull);
    expect(turn!.prose, 'Hello, world');
    final tool = turn.segments.whereType<AcpToolSegment>().single;
    expect(tool.title, 'shell');
    expect(tool.status, 'completed');

    // The bridge's OWN reply beat never re-prompts (no loop): after the
    // journal watch settles, exactly one prompt was sent.
    await _settle(
      () => bridge.cursor >= (beats.last['beat']! as int),
      reason: 'cursor past own reply',
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(transport.prompts, hasLength(1));
  }, timeout: const Timeout(Duration(minutes: 2)));

  // (b) Unaddressed beats and the bridge's own beats never prompt (the
  // cursor law judges them and moves on).
  test('unaddressed and own beats never prompt', () async {
    final room = await _openRoom('b');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    final bridge = _startBridge(room, transport);
    addTearDown(bridge.stop);
    await _settle(() => bridge.cursorSeeded, reason: 'cursor seed');

    // An unaddressed beat (journal plane, no addressee): the bridge scans
    // it, advances the cursor, and does NOT prompt.
    final unaddressed = await room.world
        .sessionFor(room.humanId)
        .say(room.threadId, 'thinking out loud');
    await _settle(
      () => bridge.cursor >= unaddressed,
      reason: 'cursor past unaddressed beat',
    );
    expect(transport.prompts, isEmpty);

    // A beat authored by the bridge actor itself: skipped by author.
    final own = await room.world
        .sessionFor(room.bridgeActor.actorId)
        .say(room.threadId, 'self note', addressedTo: <String>[room.humanId]);
    await _settle(() => bridge.cursor >= own, reason: 'cursor past own beat');
    expect(transport.prompts, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  // (c) A permission request surfaces as an InboxPermission row with the
  // actor attribution; answer(true/false) resolves the transport request
  // exactly once and removes the row.
  test('permission surfaces attributed, answers once', () async {
    final room = await _openRoom('c');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    final bridge = _startBridge(room, transport);
    addTearDown(bridge.stop);
    await _settle(() => bridge.cursorSeeded, reason: 'cursor seed');

    final outcomes = <bool>[];
    final request = AcpBridgePermissionRequest(
      title: 'Codex (bridged) wants to edit foo.dart',
      kind: 'edit',
      details: '@@ -1 +1 @@',
      onAnswer: (final allow) {
        outcomes.add(allow);
        return Future<void>.value();
      },
    );
    transport.emitPermission(request);

    await _settle(
      () => AcpBridgeRegistry.permissions.value.isNotEmpty,
      reason: 'permission row',
    );
    final row = AcpBridgeRegistry.permissions.value.single;
    expect(row.actorId, room.bridgeActor.actorId);
    expect(row.sessionId, startsWith('acp-'));
    expect(row.title, contains('wants to edit foo.dart'));
    expect(row.diff, '@@ -1 +1 @@');

    await row.answer(true);
    expect(outcomes, <bool>[true]);
    expect(request.isAnswered, isTrue);
    expect(AcpBridgeRegistry.permissions.value, isEmpty);

    // A second answer is a no-op (exactly-once under the request).
    await row.answer(false);
    expect(outcomes, <bool>[true]);
  }, timeout: const Timeout(Duration(minutes: 2)));

  // (d) stop() rejects + removes open rows, stops the transport, and
  // ignores later addressed beats.
  test('stop removes rows, rejects open, ignores later', () async {
    final room = await _openRoom('d');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    final bridge = _startBridge(room, transport);
    await _settle(() => bridge.cursorSeeded, reason: 'cursor seed');

    final outcomes = <bool>[];
    final request = AcpBridgePermissionRequest(
      title: 'edit',
      onAnswer: (final allow) {
        outcomes.add(allow);
        return Future<void>.value();
      },
    );
    transport.emitPermission(request);
    await _settle(
      () => AcpBridgeRegistry.permissions.value.isNotEmpty,
      reason: 'permission row',
    );

    await bridge.stop();
    expect(AcpBridgeRegistry.permissions.value, isEmpty);
    expect(outcomes, <bool>[false]); // reject-first on teardown
    expect(transport.stopped, isTrue);
    expect(AcpBridgeRegistry.bridges.value, isNot(contains(bridge)));

    // A later addressed beat is ignored (the listener is gone).
    await room.service.say('are you still there?');
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(transport.prompts, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('host-driven handleBeat says one beat and does not scan', () async {
    final room = await _openRoom('host');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    transport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'GATE-OK'),
    ]);
    final bridge = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: transport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(bridge.stop);
    bridge.arm();
    expect(bridge.isRunning, isTrue);
    expect(AcpBridgeRegistry.bridges.value, contains(bridge));

    await room.service.say('old history');
    final stored = await _storedBeat(room, 1);
    expect(transport.prompts, isEmpty);
    expect(transport.started, isFalse);

    await bridge.handleBeat(stored);
    final beats = await _beatsUntil(
      room,
      (final rows) =>
          rows.any((final beat) => '${beat['text'] ?? ''}'.contains('GATE-OK')),
    );
    expect(transport.prompts, <String>[_spoken(room.humanId, 'old history')]);
    expect(transport.workingDirectory, room.temp.path);
    final reply = beats.lastWhere(
      (final beat) => '${beat['author']}' == room.bridgeActor.actorId,
    );
    expect(reply['text'], 'GATE-OK');
    expect(reply['replyTo'], 1);
    expect(acpTurnOf(reply['attachments'] as List? ?? const []), isNull);
    expect((reply['addressedTo']! as List).cast<String>(), <String>[
      room.humanId,
    ]);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'a held stream narrates thinking, then generating, then listening',
    () async {
      final room = await _openRoom('live');
      addTearDown(room.dispose);
      final transport = _HeldTransport();
      addTearDown(transport.dispose);
      final bridge = _startBridge(room, transport);
      addTearDown(bridge.stop);
      await _settle(() => bridge.cursorSeeded, reason: 'cursor seed');

      final seen = <AcpNarrationState>[];
      bridge.activity.addListener(() => seen.add(bridge.narration.state));

      await room.service.say('please greet');
      await _settle(
        () => seen.contains(AcpNarrationState.thinking),
        reason: 'thinking',
      );
      expect(bridge.liveTurn, isNull);

      transport
        ..add(const AcpPromptUpdate(signal: AcpThoughtSignal('looking')))
        ..add(const AcpPromptUpdate(textDelta: 'Hel'));
      await _settle(() => bridge.liveTurn != null, reason: 'live turn');
      expect(seen, contains(AcpNarrationState.generating));
      final live = bridge.liveTurn!;
      expect(
        live.segments.whereType<AcpThoughtSegment>().single.text,
        'looking',
      );
      expect(live.segments.whereType<AcpMessageSegment>().single.text, 'Hel');

      transport.add(const AcpPromptUpdate(textDelta: 'lo'));
      await _settle(
        () =>
            bridge.liveTurn?.segments
                .whereType<AcpMessageSegment>()
                .single
                .text ==
            'Hello',
        reason: 'grown message',
      );
      expect(
        bridge.liveTurn!.segments.whereType<AcpThoughtSegment>(),
        isNotEmpty,
      );

      await transport.closeTurn();
      await _settle(
        () => bridge.narration.state == AcpNarrationState.listening,
        reason: 'listening',
      );
      expect(bridge.liveTurn, isNull);
      final beats = await room.service.beatsFor(room.threadId);
      final reply = beats.lastWhere(
        (final beat) => '${beat['author']}' == room.bridgeActor.actorId,
      );
      expect(reply['text'], 'Hello');
      final settled = acpTurnOf(reply['attachments'] as List? ?? const []);
      expect(
        settled!.segments.whereType<AcpThoughtSegment>().single.text,
        'looking',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('two bridges open one session for one beat', () async {
    final room = await _openRoom('one-session');
    addTearDown(room.dispose);
    final firstTransport = _ScriptedTransport();
    final secondTransport = _ScriptedTransport();
    addTearDown(firstTransport.dispose);
    addTearDown(secondTransport.dispose);
    firstTransport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'one'),
    ]);
    secondTransport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'two'),
    ]);
    final first = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: firstTransport,
      world: room.world,
      hostDriven: true,
    );
    final second = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: secondTransport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(first.stop);
    addTearDown(second.stop);
    first.arm();
    second.arm();
    expect(first.isRunning, isTrue);
    expect(second.isRunning, isFalse);

    final beat = <String, Object?>{
      'threadId': room.threadId,
      'beat': 1,
      'author': room.humanId,
      'text': 'ping',
      'addressedTo': <String>[room.bridgeActor.actorId],
    };
    await second.handleBeat(beat);
    await first.handleBeat(beat);

    expect(secondTransport.sessions, 0);
    expect(secondTransport.prompts, isEmpty);
    expect(firstTransport.sessions, 1);
    expect(firstTransport.prompts, <String>[_spoken(room.humanId, 'ping')]);
    final beats = await room.service.beatsFor(room.threadId);
    final replies = [
      for (final row in beats)
        if ('${row['author']}' == room.bridgeActor.actorId) row,
    ];
    expect(replies, hasLength(1));
    expect(replies.single['text'], 'one');
    expect(replies.single['replyTo'], 1);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a held claim does not open a session', () async {
    final room = await _openRoom('held-claim');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    transport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'late'),
    ]);
    await room.world.store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: room.threadId,
        beat: 1,
        actorId: room.bridgeActor.actorId,
        now: DateTime.now().toUtc(),
      ),
    );
    final bridge = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: transport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(bridge.stop);
    bridge.arm();
    await bridge.handleBeat(<String, Object?>{
      'threadId': room.threadId,
      'beat': 1,
      'author': room.humanId,
      'text': 'ping',
      'addressedTo': <String>[room.bridgeActor.actorId],
    });
    expect(transport.sessions, 0);
    expect(transport.prompts, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a stale claim with no reply opens one session', () async {
    final room = await _openRoom('stale-claim');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    transport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'taken'),
    ]);
    final past = DateTime.now().toUtc().subtract(
      acpTurnClaimStaleAfter + const Duration(minutes: 1),
    );
    await room.world.store.transact((final tx) {
      tx.put(
        acpTurnClaimCollection,
        acpTurnClaimKey(room.threadId, 1, room.bridgeActor.actorId),
        <String, Object?>{
          'threadId': room.threadId,
          'beat': 1,
          'actorId': room.bridgeActor.actorId,
          'at': past.toIso8601String(),
        },
      );
    });
    final bridge = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: transport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(bridge.stop);
    bridge.arm();
    await bridge.handleBeat(<String, Object?>{
      'threadId': room.threadId,
      'beat': 1,
      'author': room.humanId,
      'text': 'ping',
      'addressedTo': <String>[room.bridgeActor.actorId],
    });
    expect(transport.sessions, 1);
    expect(transport.prompts, <String>[_spoken(room.humanId, 'ping')]);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a stale claim with a reply does not open a session', () async {
    final room = await _openRoom('stale-reply');
    addTearDown(room.dispose);
    final transport = _ScriptedTransport();
    addTearDown(transport.dispose);
    transport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'again'),
    ]);
    await room.world
        .sessionFor(room.bridgeActor.actorId)
        .say(
          room.threadId,
          'already',
          addressedTo: <String>[room.humanId],
          replyTo: 1,
        );
    final past = DateTime.now().toUtc().subtract(
      acpTurnClaimStaleAfter + const Duration(minutes: 1),
    );
    await room.world.store.transact((final tx) {
      tx.put(
        acpTurnClaimCollection,
        acpTurnClaimKey(room.threadId, 1, room.bridgeActor.actorId),
        <String, Object?>{
          'threadId': room.threadId,
          'beat': 1,
          'actorId': room.bridgeActor.actorId,
          'at': past.toIso8601String(),
        },
      );
    });
    final bridge = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: transport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(bridge.stop);
    bridge.arm();
    await bridge.handleBeat(<String, Object?>{
      'threadId': room.threadId,
      'beat': 1,
      'author': room.humanId,
      'text': 'ping',
      'addressedTo': <String>[room.bridgeActor.actorId],
    });
    expect(transport.sessions, 0);
    expect(transport.prompts, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'a reply graph keeps one session and hangs each answer on its node',
    () async {
      // 1 human root
      // └─ 2 actor, continues 1
      //    └─ 3 human, continues 2  → actor answers, replyTo 3
      // └─ 4 human, continues 1     → actor answers, replyTo 4
      //    └─ 6 human, continues that answer → actor answers, replyTo 6
      final room = await _openRoom('graph');
      addTearDown(room.dispose);
      final transport = _ScriptedTransport();
      addTearDown(transport.dispose);
      transport
        ..scriptReply(const <AcpPromptUpdate>[
          AcpPromptUpdate(textDelta: 'from-root'),
        ])
        ..scriptReply(const <AcpPromptUpdate>[
          AcpPromptUpdate(textDelta: 'down-the-reply'),
        ])
        ..scriptReply(const <AcpPromptUpdate>[
          AcpPromptUpdate(textDelta: 'other-branch'),
        ])
        ..scriptReply(const <AcpPromptUpdate>[
          AcpPromptUpdate(textDelta: 'deeper'),
        ]);
      final bridge = AcpActorBridge(
        actorId: room.bridgeActor.actorId,
        agentId: 'grok',
        workingDirectory: room.temp.path,
        transport: transport,
        world: room.world,
        hostDriven: true,
      );
      addTearDown(bridge.stop);
      bridge.arm();

      final actor = room.bridgeActor.actorId;
      final root = await room.world
          .sessionFor(room.humanId)
          .say(room.threadId, 'root', addressedTo: <String>[actor]);
      await bridge.handleBeat(await _storedBeat(room, root));

      final fromRoot = await _replyFrom(room, actor, root);
      final down = await room.world
          .sessionFor(room.humanId)
          .say(
            room.threadId,
            'down the reply',
            addressedTo: <String>[actor],
            replyTo: fromRoot,
          );
      final sibling = await room.world
          .sessionFor(room.humanId)
          .say(
            room.threadId,
            'other branch',
            addressedTo: <String>[actor],
            replyTo: root,
          );
      await bridge.handleBeat(await _storedBeat(room, down));
      await bridge.handleBeat(await _storedBeat(room, sibling));
      // Redelivering the sibling must not open another answer.
      await bridge.handleBeat(await _storedBeat(room, sibling));

      final alongSibling = await _replyFrom(room, actor, sibling);
      final deeper = await room.world
          .sessionFor(room.humanId)
          .say(
            room.threadId,
            'continue the branch',
            addressedTo: <String>[actor],
            replyTo: alongSibling,
          );
      await bridge.handleBeat(await _storedBeat(room, deeper));

      expect(transport.sessions, 2);
      final human = room.humanId;
      final downTheReply =
          '${_spoken(actor, 'from-root')}\n\n'
          '${_spoken(human, 'down the reply')}';
      final otherBranch =
          '${_spoken(human, 'root')}\n\n${_spoken(human, 'other branch')}';
      final deeperLine =
          '${_spoken(actor, 'other-branch')}\n\n'
          '${_spoken(human, 'continue the branch')}';
      expect(transport.prompts, <String>[
        _spoken(human, 'root'),
        downTheReply,
        otherBranch,
        deeperLine,
      ]);
      expect(transport.prompts[2], isNot(contains('from-root')));
      final beats = await room.service.beatsFor(room.threadId);
      expect(_textReplyingTo(beats, actor, root), 'from-root');
      expect(_textReplyingTo(beats, actor, down), 'down-the-reply');
      expect(_textReplyingTo(beats, actor, sibling), 'other-branch');
      expect(_textReplyingTo(beats, actor, deeper), 'deeper');
      final actorReplies = [
        for (final row in beats)
          if ('${row['author']}' == actor) row['replyTo'],
      ];
      expect(actorReplies, <Object?>[root, down, sibling, deeper]);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('a fresh bridge resumes a shot that still extends', () async {
    final room = await _openRoom('resume-shot');
    addTearDown(room.dispose);
    final firstTransport = _ScriptedTransport();
    addTearDown(firstTransport.dispose);
    firstTransport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'from-root'),
    ]);
    final first = AcpActorBridge(
      actorId: room.bridgeActor.actorId,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: firstTransport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(first.stop);
    first.arm();
    final actor = room.bridgeActor.actorId;
    final human = room.humanId;
    final root = await room.world
        .sessionFor(human)
        .say(room.threadId, 'root', addressedTo: <String>[actor]);
    await first.handleBeat(await _storedBeat(room, root));
    final fromRoot = await _replyFrom(room, actor, root);
    await first.stop();

    final next = await room.world
        .sessionFor(human)
        .say(
          room.threadId,
          'continue',
          addressedTo: <String>[actor],
          replyTo: fromRoot,
        );
    final secondTransport = _ScriptedTransport();
    addTearDown(secondTransport.dispose);
    secondTransport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'continued'),
    ]);
    final second = AcpActorBridge(
      actorId: actor,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: secondTransport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(second.stop);
    second.arm();
    await second.handleBeat(await _storedBeat(room, next));

    expect(secondTransport.resumes, 1);
    expect(secondTransport.sessions, 0);
    expect(secondTransport.prompts, <String>[
      '${_spoken(actor, 'from-root')}\n\n${_spoken(human, 'continue')}',
    ]);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a failed resume opens one new session with the whole cut', () async {
    final room = await _openRoom('resume-fails');
    addTearDown(room.dispose);
    final firstTransport = _ScriptedTransport();
    addTearDown(firstTransport.dispose);
    firstTransport.scriptReply(const <AcpPromptUpdate>[
      AcpPromptUpdate(textDelta: 'from-root'),
    ]);
    final actor = room.bridgeActor.actorId;
    final human = room.humanId;
    final first = AcpActorBridge(
      actorId: actor,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: firstTransport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(first.stop);
    first.arm();
    final root = await room.world
        .sessionFor(human)
        .say(room.threadId, 'root', addressedTo: <String>[actor]);
    await first.handleBeat(await _storedBeat(room, root));
    final fromRoot = await _replyFrom(room, actor, root);
    await first.stop();

    final next = await room.world
        .sessionFor(human)
        .say(
          room.threadId,
          'continue',
          addressedTo: <String>[actor],
          replyTo: fromRoot,
        );
    final secondTransport = _ScriptedTransport();
    addTearDown(secondTransport.dispose);
    secondTransport
      ..resumeError = StateError('no session/load')
      ..scriptReply(const <AcpPromptUpdate>[
        AcpPromptUpdate(textDelta: 'fresh'),
      ]);
    final second = AcpActorBridge(
      actorId: actor,
      agentId: 'grok',
      workingDirectory: room.temp.path,
      transport: secondTransport,
      world: room.world,
      hostDriven: true,
    );
    addTearDown(second.stop);
    second.arm();
    await second.handleBeat(await _storedBeat(room, next));

    expect(secondTransport.resumes, 1);
    expect(secondTransport.sessions, 1);
    final wholeCut =
        '${_spoken(human, 'root')}\n\n'
        '${_spoken(actor, 'from-root')}\n\n'
        '${_spoken(human, 'continue')}';
    expect(secondTransport.prompts, <String>[wholeCut]);
    final shots = await room.world.store.transact(
      (final tx) =>
          readAcpShotSessions(tx, threadId: room.threadId, actorId: actor),
    );
    expect(shots, hasLength(1));
    expect(shots.single.shown, <int>[root, fromRoot, next]);
    expect(shots.single.sessionId, 'scripted-session-1');
  }, timeout: const Timeout(Duration(minutes: 2)));

  // (e) The desktop gate's pure helper.
  test('acpBridgeAvailability names the desktop + detection facts', () {
    expect(
      acpBridgeAvailability(<String>['codex'], 'macos'),
      AcpBridgeAvailability.available,
    );
    expect(
      acpBridgeAvailability(<String>['pi'], 'linux'),
      AcpBridgeAvailability.available,
    );
    expect(
      acpBridgeAvailability(<String>['codex'], 'windows'),
      AcpBridgeAvailability.available,
    );
    expect(
      acpBridgeAvailability(const <String>[], 'macos'),
      AcpBridgeAvailability.noAgentsDetected,
    );
    expect(
      acpBridgeAvailability(const <String>[], 'windows'),
      AcpBridgeAvailability.noAgentsDetected,
    );
    expect(
      acpBridgeAvailability(<String>['codex'], 'ios'),
      AcpBridgeAvailability.unsupportedPlatform,
    );
    expect(
      acpBridgeAvailability(<String>['codex'], 'android'),
      AcpBridgeAvailability.unsupportedPlatform,
    );
  });
}
