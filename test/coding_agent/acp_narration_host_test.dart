import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_worker.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_world.dart';

final class _FakeAcp implements AcpTurnWorker {
  _FakeAcp(this.actorId);

  final _TurnActivity _activity = _TurnActivity();

  @override
  final String actorId;

  @override
  String get agentId => 'grok';

  @override
  bool get isRunning => true;

  @override
  Listenable get activity => _activity;

  @override
  AcpNarration narration = AcpNarration(
    state: AcpNarrationState.thinking,
    since: DateTime.utc(2026),
  );

  @override
  AcpLiveTurn? liveTurn;

  void setNarration(final AcpNarration next) {
    narration = next;
    _activity.poke();
  }

  @override
  Future<void> handleBeat(final Map<String, Object?> beat) async {}

  @override
  Future<void> stop() async {}
}

final class _TurnActivity extends ChangeNotifier {
  void poke() => notifyListeners();
}

void main() {
  test('ACP narration joins the host map only while working', () async {
    final temp = await Directory.systemTemp.createTemp('la_acp_narration_');
    addTearDown(() => temp.delete(recursive: true));
    final world = await RealmWorld.open(rootOverride: temp.path);
    if (world == null) fail('realm world unsupported on this platform');
    const actor = ActorProfile(
      actorId: 'bob',
      displayName: 'Bob',
      kind: ActorKind.agent,
      brainRef: 'acp:grok',
    );
    final fake = _FakeAcp(actor.actorId);
    var changes = 0;
    final host = RealmBotHost(
      world: world,
      humanActorId: 'human-tester',
      resolveOpenRouterApiKey: () => null,
      debugStartDispatcher: false,
      createAcpWorker: (final _) => fake,
      onChanged: () => changes++,
    );
    addTearDown(host.stopAll);

    host.syncBots(const [actor]);
    expect(host.narrations['bob']?.state, BotNarrationState.thinking);

    final before = changes;
    fake.setNarration(
      AcpNarration(
        state: AcpNarrationState.generating,
        since: DateTime.utc(2026, 1, 2),
        detail: 'shell',
      ),
    );
    expect(changes, greaterThan(before));
    expect(host.narrations['bob']?.state, BotNarrationState.generating);
    expect(host.narrations['bob']?.detail, 'shell');

    fake.setNarration(
      AcpNarration(
        state: AcpNarrationState.listening,
        since: DateTime.utc(2026, 1, 3),
      ),
    );
    expect(host.narrations['bob'], isNull);
  });
}
