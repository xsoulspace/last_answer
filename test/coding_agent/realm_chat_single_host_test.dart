import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart';

void main() {
  test('two ensureReady calls keep one bot host', () async {
    final temp = await Directory.systemTemp.createTemp('la_one_host_');
    addTearDown(() async {
      await temp.delete(recursive: true);
    });
    final opened = await RealmWorld.open(rootOverride: temp.path);
    if (opened == null) fail('realm world unsupported on this platform');
    final service = RealmChatService(
      debugWorldOverride: opened,
      debugRosterOverride: ActorRoster(replicaId: 'single-host'),
      debugStartBotDispatcher: false,
    );
    addTearDown(service.dispose);

    final gate = Completer<void>();
    service.debugAfterBots = () => gate.future;
    final first = service.ensureReady();
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (service.bots == null) {
      if (DateTime.now().isAfter(deadline)) {
        fail('bot host was not assigned');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final host = service.bots;
    final second = service.ensureReady();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(service.bots, same(host));
    expect(service.isReady, isFalse);

    gate.complete();
    await Future.wait(<Future<void>>[first, second]);
    expect(service.isReady, isTrue);
    expect(service.bots, same(host));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
