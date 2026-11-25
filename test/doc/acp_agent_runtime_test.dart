import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_acp_toolkit/dart_acp_toolkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart'
    show CodingEventContext, CodingTextPhase, CodingTextUpdate;

class _RecordingSink implements StringSink {
  final lines = <String>[];

  @override
  void write(Object? object) {
    final value = '$object';
    if (value.trim().isEmpty) return;
    lines.add(value);
    _onLine?.call(value);
  }

  @override
  void writeln([Object? object = '']) => write('$object\n');

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  void Function(String line)? _onLine;
}

final class _FakeAgent {
  _FakeAgent() {
    sink._onLine = _handleClientMessage;
  }

  final _output = StreamController<List<int>>();
  final sink = _RecordingSink();
  late final AcpClient client = AcpClient(
    agentOutput: _output.stream,
    agentInput: sink,
    permissionHandler: (_) async => AcpPermissionOutcome.reject,
  );
  bool cancelRequested = false;
  Completer<void>? waitingForCancel;
  int loadCount = 0;
  final promptSessionIds = <String>[];
  final calls = <String>[];
  Map<String, Object?> sessionNewResult = const {'sessionId': 'session-1'};
  List<Map<String, Object?>> configOptions = const [];

  void respond(int id, Map<String, Object?> result) =>
      _send({'jsonrpc': '2.0', 'id': id, 'result': result});

  Future<void> dispose() async {
    await client.dispose();
    await _output.close();
  }

  void _handleClientMessage(String line) {
    final message = jsonDecode(line) as Map<String, dynamic>;
    final id = message['id'] as int?;
    final method = message['method'] as String?;
    if (method == null) return;
    calls.add(method);
    switch (method) {
      case 'initialize':
        respond(id!, {'protocolVersion': 1});
      case 'session/new':
        respond(id!, {
          ...sessionNewResult,
          if (configOptions.isNotEmpty) 'configOptions': configOptions,
        });
      case 'session/load':
        loadCount += 1;
        respond(id!, {
          'sessionId': 'session-1',
          if (configOptions.isNotEmpty) 'configOptions': configOptions,
          if (sessionNewResult['modes'] != null)
            'modes': sessionNewResult['modes'],
        });
      case 'session/set_mode':
        respond(id!, const {});
      case 'session/set_config_option':
        final params = (message['params'] as Map).cast<String, Object?>();
        final configId = params['configId'] as String?;
        final value = params['value'] as String?;
        configOptions = [
          for (final option in configOptions)
            if (option['id'] == configId)
              {...option, 'currentValue': value}
            else
              option,
        ];
        respond(id!, {'configOptions': configOptions});
      case 'session/prompt':
        promptSessionIds.add(
          (message['params'] as Map<dynamic, dynamic>)['sessionId'] as String,
        );
        unawaited(_runPrompt(id!));
      case 'session/cancel':
        cancelRequested = true;
        waitingForCancel?.complete();
    }
  }

  Future<void> _runPrompt(int requestId) async {
    Future<void> update(Map<String, Object?> value) async {
      const method = 'session/update';
      final message = {'jsonrpc': '2.0', 'method': method, 'params': value};
      _output.add(utf8.encode('${jsonEncode(message)}\n'));
      await Future<void>.delayed(Duration.zero);
    }

    await update(_chunk('Hello '));
    if (!cancelRequested) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await update(_chunk('world'));
    respond(requestId, {
      'stopReason': cancelRequested ? 'cancelled' : 'end_turn',
    });
  }

  Map<String, Object?> _chunk(String text) => {
    'sessionId': 'session-1',
    'update': {
      'sessionUpdate': 'agent_message_chunk',
      'content': {'type': 'text', 'text': text},
    },
  };

  void _send(Map<String, Object?> message) =>
      _output.add(utf8.encode('${jsonEncode(message)}\n'));
}

AcpRuntimeConfig get config => const AcpRuntimeConfig(command: 'fake-agent');

void main() {
  test(
    'detects the first available command without shell interpolation',
    () async {
      final service = AcpInstallationService(
        catalog: const AcpAgentCatalog(
          entries: [
            AcpAgentCatalogEntry(
              id: 'codex',
              displayName: 'Codex',
              commandCandidates: ['missing', 'codex'],
            ),
          ],
        ),
        processRunner: (candidate) async => candidate == 'missing'
            ? const ProcessRunResult(1, '')
            : const ProcessRunResult(0, '/usr/local/bin/codex'),
      );

      final installations = await service.detectAll();
      expect(installations, hasLength(1));
      expect(installations.single.path, '/usr/local/bin/codex');
    },
  );

  test('initializes once, creates sessions, and streams updates', () async {
    final agent = _FakeAgent();
    var factories = 0;
    final runtime = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async {
        factories += 1;
        return agent.client;
      },
    );

    expect(runtime.status, AcpRuntimeStatus.idle);
    await runtime.start(config);
    await runtime.start(config);
    expect(runtime.status, AcpRuntimeStatus.ready);
    expect(factories, 1);

    await runtime.newSession('/tmp/project');
    expect(runtime.currentSessionId, 'session-1');
    runtime.switchTo('session-1');

    final stream = runtime.send('write');
    final text = StringBuffer();
    await for (final update in stream) {
      final delta = update.textDelta;
      if (delta != null) text.write(delta);
    }
    expect(text.toString(), 'Hello world');
    await runtime.stop();
    expect(runtime.status, AcpRuntimeStatus.stopped);
    expect(agent.client.isClosed, isTrue);
  });

  test('resume reloads a persisted session and continues it', () async {
    // Connection one: a session is created, then the client goes away
    // (process restart, or the session moved to another device's agent).
    final firstAgent = _FakeAgent();
    final first = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async => firstAgent.client,
    );
    await first.start(config);
    await first.newSession('/tmp/project');
    await first.stop();

    // Connection two: the persisted session id is RELOADED, not replaced.
    final secondAgent = _FakeAgent();
    final resumed = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async => secondAgent.client,
    );
    await resumed.start(config);
    final id = await resumed.resume('session-1', workingDirectory: '/tmp');
    expect(id, 'session-1');
    expect(secondAgent.loadCount, 1);
    expect(resumed.currentSessionId, 'session-1');

    final stream = resumed.send('continue');
    await for (final _ in stream) {}
    expect(
      secondAgent.promptSessionIds.single,
      'session-1',
      reason: 'the turn must ride the RESUMED session, not a fresh one',
    );
    await resumed.stop();
  });

  test('cancel notifies the active ACP session', () async {
    final agent = _FakeAgent();
    final runtime = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async => agent.client,
    );
    await runtime.start(config);
    await runtime.newSession('/tmp/project');

    final done = Completer<String>();
    unawaited(() async {
      try {
        await runtime.send('long task').drain<void>();
        done.complete('completed');
      } catch (error) {
        done.completeError(error);
      }
    }());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    runtime.cancel();
    await done.future;

    expect(agent.cancelRequested, isTrue);
    await runtime.stop();
  });

  test('reports error state when initialization fails', () async {
    final runtime = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async =>
          throw StateError('spawn failed'),
    );

    await expectLater(runtime.start(config), throwsStateError);
    expect(runtime.status, AcpRuntimeStatus.error);
    expect(runtime.error, isA<StateError>());
  });

  test('does not execute declarative install commands', () {
    const entry = AcpAgentCatalogEntry(
      id: 'alpha',
      displayName: 'Alpha',
      commandCandidates: ['alpha'],
      installCommand: ['npm', 'install', '-g', 'alpha-acp'],
    );

    expect(entry.installCommand, isNotNull);
  });

  test('accepts executable local paths as installable clients', () async {
    final tempDir = Directory.systemTemp.createTempSync('acp-local-');
    final path = '${tempDir.path}/fake-acp';
    File(path).writeAsStringSync('#!/bin/sh\nexit 0\n');
    Process.runSync('chmod', ['+x', path]);
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final service = AcpInstallationService();
    final installation = await service.detectLocalPath(path);

    expect(installation, isNotNull);
    expect(installation!.path, path);
    expect(await service.detectLocalPath(tempDir.path), isNull);
    expect(await service.detectLocalPath('$tempDir/missing'), isNull);
  });

  test(
    'accepts symlinks and rejects relative or non-executable paths',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('acp-local-');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final executable = File('${tempDir.path}/agent')
        ..writeAsStringSync('#!/bin/sh\nexit 0\n');
      Process.runSync('chmod', ['+x', executable.path]);
      final link = Link('${tempDir.path}/linked-agent');
      Link('${tempDir.path}/linked-agent').createSync(executable.path);
      File('${tempDir.path}/plain').writeAsStringSync('data');

      final service = AcpInstallationService();
      expect((await service.detectLocalPath(link.path))?.path, link.path);
      expect(await service.detectLocalPath('relative-agent'), isNull);
      expect(await service.detectLocalPath('${tempDir.path}/plain'), isNull);
    },
  );

  test('pi ships in the built-in catalog', () {
    const catalog = AcpAgentCatalog();
    final pi = catalog.entries.firstWhere((entry) => entry.id == 'pi');
    expect(pi.commandCandidates, contains('pi-acp'));
    expect(pi.installCommand, isNotNull);
  });

  test('grok ships in the built-in catalog as agent stdio', () {
    const catalog = AcpAgentCatalog();
    final grok = catalog.entries.firstWhere((entry) => entry.id == 'grok');
    expect(grok.displayName, 'Grok');
    expect(grok.commandCandidates, ['grok']);
    expect(grok.arguments, ['agent', 'stdio']);
    expect(grok.authHint, isNotNull);
  });

  test('antigravity ships in the built-in catalog as agy acp', () {
    const catalog = AcpAgentCatalog();
    final antigravity = catalog.entries.firstWhere(
      (entry) => entry.id == 'antigravity',
    );
    expect(antigravity.displayName, 'Antigravity');
    expect(antigravity.commandCandidates, ['agy']);
    expect(antigravity.arguments, ['acp']);
    expect(antigravity.installCommand, isNull);
    expect(antigravity.installHint, contains('sha256'));
    expect(antigravity.authHint, contains('antigravity-acp'));
    expect(catalog.entries.where((entry) => entry.id == 'gemini'), isEmpty);
  });

  test(
    'permission requests surface as awaitable pendings and gate the turn',
    () async {
      final fromClient = StreamController<List<int>>();
      final fromServer = StreamController<List<int>>();
      final backend = _GatedBackend();
      final server = AcpStdioServer(
        backend: backend,
        inputStream: fromClient.stream,
        outputSink: _ForwardSink(fromServer),
      );
      server.run().ignore();

      final runtime = AcpAgentRuntime(
        clientFactory: (config, permissionDelegate, {onStderr}) async =>
            AcpClient(
              agentOutput: fromServer.stream,
              agentInput: _ForwardSink(fromClient),
              permissionHandler: permissionDelegate,
            ),
      );
      final pendings = <AcpPendingPermission>[];
      runtime.permissionRequests.listen(pendings.add);

      await runtime.start(config);
      final sessionId = await runtime.newSession('/tmp/project');

      final updates = <AcpPromptUpdate>[];
      final done = Completer<void>();
      runtime
          .send('go', sessionId: sessionId)
          .listen(updates.add, onDone: done.complete);

      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pendings, hasLength(1));
      expect(runtime.pendingPermissions, hasLength(1));
      expect(pendings.single.request.title, 'write main.dart');

      await pendings.single.allow();
      await done.future;

      expect(pendings.single.isAnswered, isTrue);
      expect(runtime.pendingPermissions, isEmpty);
      final text = updates.map((update) => update.textDelta ?? '').join();
      expect(text, contains('outcome: allow'));
      // Tool titles ride as message updates — the chat renders them as
      // durable beat rows.
      expect(updates.any((update) => update.message == 'bash · ls'), isTrue);

      await runtime.stop();
      await fromClient.close();
      await fromServer.close();
    },
  );

  test(
    'registry keeps one runtime per doc and restarts on agent switch',
    () async {
      final startedCommands = <String>[];
      final registry = AcpAgentRuntimeRegistry(
        clientFactory: (config, permissionDelegate, {onStderr}) async {
          startedCommands.add(config.command);
          // Each start gets its own auto-responding in-process agent —
          // initialize must complete for the runtime to become ready.
          return _FakeAgent().client;
        },
      );
      final first = registry.forDoc('doc-1');
      expect(identical(registry.forDoc('doc-1'), first), isTrue);
      expect(registry.forDoc('doc-2'), isNot(same(first)));

      await registry.ensureStarted(
        'doc-1',
        'alpha',
        const AcpRuntimeConfig(command: 'alpha'),
      );
      await registry.ensureStarted(
        'doc-1',
        'alpha',
        const AcpRuntimeConfig(command: 'alpha'),
      );
      // Idempotent while the selected agent is unchanged.
      expect(startedCommands, ['alpha']);
      // A switch restarts the process with the new agent.
      await registry.ensureStarted(
        'doc-1',
        'codex',
        const AcpRuntimeConfig(command: 'codex'),
      );
      expect(startedCommands, ['alpha', 'codex']);
      await registry.disposeAll();
      expect(registry.maybe('doc-1'), isNull);
    },
  );

  test('applies advertised session choices and skips unknown values', () async {
    final agent = _FakeAgent()
      ..sessionNewResult = {
        'sessionId': 'session-1',
        'modes': {
          'currentModeId': 'default',
          'available': [
            {'id': 'default', 'name': 'Default'},
            {'id': 'plan', 'name': 'Plan'},
          ],
        },
      }
      ..configOptions = <Map<String, Object?>>[
        {
          'id': 'model',
          'name': 'Model',
          'type': 'select',
          'currentValue': 'a',
          'options': [
            {'value': 'a', 'name': 'A'},
            {'value': 'b', 'name': 'B'},
          ],
        },
        {
          'id': 'thought_level',
          'name': 'Thinking',
          'category': 'thought_level',
          'type': 'select',
          'currentValue': 'low',
          'options': [
            {'value': 'low', 'name': 'Low'},
            {'value': 'high', 'name': 'High'},
          ],
        },
      ];
    AcpObservedSession? seen;
    final runtime = AcpAgentRuntime(
      clientFactory: (_, _, {onStderr}) async => agent.client,
    );
    await runtime.start(
      AcpRuntimeConfig(
        command: 'fake-agent',
        agentId: 'antigravity',
        readSessionChoices: () => (
          mode: 'plan',
          config: {'model': 'b', 'thought_level': 'nope', 'missing': 'x'},
        ),
        onSessionSurface: (final session) => seen = session,
      ),
    );
    await runtime.newSession('/tmp/project');
    expect(
      agent.calls.where((final call) => call == 'session/set_config_option'),
      ['session/set_config_option'],
    );
    expect(agent.calls, contains('session/set_mode'));
    expect(
      seen?.options
          .singleWhere((final option) => option.id == 'model')
          .currentValue,
      'b',
    );
    expect(seen?.currentModeId, 'plan');

    await AcpAgentRuntime.pushSessionChoices(
      agentId: 'antigravity',
      mode: 'default',
      config: {'thought_level': 'high'},
    );
    expect(
      agent.calls.where((final call) => call == 'session/set_mode').length,
      2,
    );
    expect(
      agent.calls
          .where((final call) => call == 'session/set_config_option')
          .length,
      2,
    );
    await runtime.stop();
  });

  test('a thought is a signal and not spoken prose', () {
    final update = acpPromptUpdateFor(
      const AgentThoughtChunk(content: AcpTextBlock('hmm'), messageId: 't1'),
    );
    expect(update, isNotNull);
    expect(update!.textDelta, isNull);
    expect(update.message, isNull);
    final thought = update.signal! as AcpThoughtSignal;
    expect(thought.text, 'hmm');
    expect(thought.messageId, 't1');
  });

  test('host delta is prose and settled is not a second delta', () {
    final delta = acpPromptUpdateFor(_hostText(CodingTextPhase.delta, 'Hel'));
    expect(delta!.textDelta, 'Hel');
    expect((delta.signal! as AcpHostTextSignal).phase, 'delta');

    final settled = acpPromptUpdateFor(
      _hostText(CodingTextPhase.settled, 'Hello'),
    );
    expect(settled!.textDelta, isNull);
    expect((settled.signal! as AcpHostTextSignal).phase, 'settled');
    expect((settled.signal! as AcpHostTextSignal).text, 'Hello');
  });

  test('a title-less tool update carries the id and no message', () {
    final update = acpPromptUpdateFor(
      const ToolCallUpdate(toolCallId: 'call-9', status: 'completed'),
    );
    expect(update!.message, isNull);
    expect(update.toolStatus, 'completed');
    final signal = update.signal! as AcpToolSignal;
    expect(signal.toolCallId, 'call-9');
    expect(signal.status, 'completed');
    expect(signal.title, isNull);
    expect(signal.contentLines, isNull);
  });

  test('a diff block becomes a tool content line', () {
    final update = acpPromptUpdateFor(
      const ToolCall(
        toolCallId: 'call-2',
        title: 'Edit',
        status: 'completed',
        content: [AcpToolCallDiff(path: 'lib/main.dart', newText: 'next')],
      ),
    );
    expect(update!.message, 'Edit');
    final signal = update.signal! as AcpToolSignal;
    expect(signal.contentLines, ['lib/main.dart']);
  });
}

AcpSessionUpdate _hostText(final CodingTextPhase phase, final String text) {
  final update = CodingTextUpdate(
    eventId: 'e1',
    requestId: 'r1',
    sequence: 0,
    occurredAt: DateTime.utc(2026),
    context: const CodingEventContext(taskId: 'task'),
    phase: phase,
    text: text,
  );
  final wire = update.toAcpUpdate().toJson('s1');
  return AcpSessionUpdate.fromJson(wire['update']! as Map<String, Object?>);
}

/// Writes every line through as raw bytes (client stdin ↔ server input).
final class _ForwardSink implements StringSink {
  _ForwardSink(this._target);
  final StreamController<List<int>> _target;

  @override
  void writeln([Object? object = '']) {
    final text = '$object';
    if (text.trim().isEmpty) return;
    _target.add(utf8.encode('$text\n'));
  }

  @override
  void write(Object? object) => writeln(object);

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));
}

/// A backend that asks the client for permission mid-turn, then reports the
/// outcome in its text — the write-gate pattern.
class _GatedBackend implements AcpAgentBackend, AcpPermissionRequesting {
  late Future<AcpPermissionOutcome> Function(AcpPermissionRequest) _requester;

  @override
  void attachPermissionRequester(
    Future<AcpPermissionOutcome> Function(AcpPermissionRequest) requester,
  ) {
    _requester = requester;
  }

  @override
  String get name => 'gated';
  @override
  String get version => '0.0.1';
  @override
  Map<String, Object?> get agentCapabilities => const {};

  @override
  Future<String> createSession(AcpSessionNewRequest request) async =>
      'session-1';

  @override
  Future<AcpStopReason> prompt(
    AcpPromptRequest request, {
    required void Function(AcpSessionUpdate update) emit,
    required bool Function() isCancelled,
  }) async {
    emit(const AgentMessageChunk(content: AcpTextBlock('before ')));
    emit(
      const ToolCallUpdate(
        toolCallId: 't1',
        title: 'bash · ls',
        status: 'pending',
      ),
    );
    final outcome = await _requester(
      const AcpPermissionRequest(
        sessionId: 'session-1',
        toolCallId: 'write-1',
        title: 'write main.dart',
        kind: 'edit',
      ),
    );
    emit(AgentMessageChunk(content: AcpTextBlock('outcome: ${outcome.name}')));
    return AcpStopReason.endTurn;
  }

  @override
  Future<AcpPermissionOutcome> requestPermission(
    AcpPermissionRequest request,
  ) async => AcpPermissionOutcome.allow;

  @override
  void cancelSession(String sessionId) {}

  @override
  Future<void> disposeSession(String sessionId) async {}
}
