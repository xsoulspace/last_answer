import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/supervised/supervised_world.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_chat/palette_health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

/// Phase 1d — the world's read model: ONE dynamic assembly of the
/// daemon truth, the DISCOVERED palette (never a hardcoded cast), the
/// journal projections and the arm seam (leg B G2–G5). Since harness
/// ADR 0156 the executor is the daemon's own: its presence is read off
/// the journal (never the oka registry) and the arm converges the daemon
/// alone. Work items (ADR 0154/0155) project and move in-process as the
/// seated human.
void main() {
  late Directory tempRoot;
  late Directory deviceHome;
  late String worldHome;
  late String configRoot;
  late RealmControlStore store;

  Map<String, Object?> doctor({
    final bool live = true,
    final bool exePresent = false,
    final String exePath = '/nonexistent/ecsai_daemon.exe',
    final String? root,
  }) => {
    'daemon': <String, Object?>{
      'live': live,
      'pid': 42,
      'worldHome': worldHome,
      'residentStartedAt': '2026-11-05T10:00:00.000Z',
      'binaryStaleVsArtifact': false,
    },
    'artifacts': {
      'root': root,
      'daemon': {'path': exePath, 'present': exePresent, 'fresh': true},
    },
  };

  void writePaletteConfig(final String dir, final Map<String, Object?> doc) {
    Directory('$dir/.xsoulspace').createSync(recursive: true);
    File('$dir/.xsoulspace/config.json').writeAsStringSync(jsonEncode(doc));
  }

  Map<String, Object?> paletteDoc() => {
    'model_palette': {
      'providers': {
        'modelscope': {
          'transport': 'openai_compatible',
          'base_url': 'https://api-inference.modelscope.ai/v1',
          'credential_env': 'MODELSCOPE_API_KEY',
          'models': [
            {'id': 'Qwen3.8-Max-Preview', 'max_tokens': 262144},
          ],
        },
        'openrouter': {
          'transport': 'openrouter',
          'credential_env': 'OPENROUTER_API_KEY',
          'models': [
            {'id': 'deepseek/deepseek-v4.1-flash-1017'},
          ],
        },
      },
      'cast': [
        {
          'id': 'modelscope_qwen38max',
          'provider': 'modelscope',
          'model': 'Qwen3.8-Max-Preview',
          'role': 'generative',
        },
        {
          'id': 'openrouter_deepseek',
          'provider': 'openrouter',
          'model': 'deepseek/deepseek-v4.1-flash-1017',
          'role': 'generative',
          'primary': true,
        },
        {'id': 'qwen', 'builtin': true, 'role': 'generative'},
        {'id': 'laya', 'builtin': true, 'role': 'decision'},
        {'id': 'jev', 'builtin': true, 'role': 'decision'},
        {'id': 'apple_foundation_afm', 'builtin': true, 'role': 'generative'},
      ],
    },
  };

  void writeHealth() {
    File(
      '${deviceHome.path}/.xsoulspace/palette_health.json',
    ).writeAsStringSync(
      jsonEncode({
        'entries': {
          'openrouter_deepseek': {
            'status': 'failed',
            'code': 'transport_http_403',
            'detail': 'HTTP 403 from the provider',
            'at': '2026-11-05T17:44:00Z',
          },
          'modelscope_qwen38max': {
            'status': 'ok',
            'at': '2026-11-05T17:44:00Z',
          },
          'qwen': {
            'status': 'not_downloaded',
            'detail': 'weights are not cached; the runtime never downloads',
          },
        },
      }),
    );
  }

  void writeGlobalConfig() {
    Directory('${deviceHome.path}/.xsoulspace').createSync(recursive: true);
    File('${deviceHome.path}/.xsoulspace/config.json').writeAsStringSync(
      jsonEncode({
        'realm_actor_escalation': {
          'modelscope_qwen38max': 'openrouter_deepseek',
          'qwen': 'modelscope_qwen38max',
        },
      }),
    );
  }

  Future<WorldStateService> buildService({
    final Map<String, Object?> Function(String)? doctorOverride,
    // The global-config law (2026-11-19): the discovery chain reads
    // [override, device-global]. The palette-staging tests point the
    // OVERRIDE at the staged root — the legitimate way a workspace
    // config applies now; `stagedRoot: false` keeps the global-only
    // default.
    final bool stagedRoot = true,
  }) async {
    final service = WorldStateService(
      store: store,
      health: PaletteHealthStore(resolveHome: () => deviceHome.path),
      debugDoctor: doctorOverride ?? (_) => doctor(),
      debugWorldHome: worldHome,
    );
    if (stagedRoot) {
      // The setter fires its own refresh; wait for ITS completion
      // (one listener notification) so the test's own refresh is not
      // guard-coalesced away — the race the models_local poll names.
      final settled = Completer<void>();
      void listener() {
        if (!settled.isCompleted) settled.complete();
      }

      service.addListener(listener);
      service.configRootOverride = configRoot;
      await settled.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
      service.removeListener(listener);
    }
    return service;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempRoot = Directory.systemTemp.createTempSync('world_state_test');
    deviceHome = Directory('${tempRoot.path}/home')
      ..createSync(recursive: true);
    worldHome = '${tempRoot.path}/worlds/local';
    Directory(worldHome).createSync(recursive: true);
    configRoot = '${tempRoot.path}/harness';
    Directory(configRoot).createSync(recursive: true);
    // The realm's device root moves under the hermetic home (the same
    // pin the realm-chat tests use).
    RealmWorld.debugDeviceHome = deviceHome.path;
    store = RealmControlStore(
      Directory('${tempRoot.path}/coordination')..createSync(recursive: true),
    );
    writeGlobalConfig();
    writeHealth();
    // The authority row's configurationRoot — the daemon's deployment
    // fallback, and since the 2026-11-19 global-config law NO LONGER a
    // candidate in LA's own discovery chain (staged roots apply via
    // the override).
    await store.transact((tx) {
      tx.put('coordination', 'authority', <String, Object?>{
        'state': 'granted',
        'configurationRoot': configRoot,
      });
      // The LIVE journal shape (verified against the realm journal on
      // 2026-11-06): the sentence rides `payload.prompt`, the rung
      // `model`, the timestamps admitted/started/settled — the terminal
      // RESULT text lives in the actor's doc, never in the row.
      tx.put('durable_tasks', 'task-running', <String, Object?>{
        'taskId': 'task-running',
        'state': 'started',
        'model': 'modelscope_qwen38max',
        'payload': {
          'prompt': 'fix the failing shell test',
          'addressees': ['scout'],
        },
        'admittedAt': '2026-11-05T18:00:00Z',
      });
      tx.put('durable_tasks', 'task-done', <String, Object?>{
        'taskId': 'task-done',
        'state': 'succeeded',
        'model': 'modelscope_qwen38max',
        'payload': {'prompt': 'write the note'},
        'settledAt': '2026-11-05T17:00:00Z',
      });
      tx.put('tool_loop_telemetry', 'tl-old', <String, Object?>{
        'actorId': 'scout',
        'rounds': 2,
        'promptTokens': 1000,
        'cachedTokens': 100,
        'stalled': false,
        'at': '2026-11-05T10:00:00Z',
      });
      tx.put('tool_loop_telemetry', 'tl-new', <String, Object?>{
        'actorId': 'scout',
        'rounds': 5,
        'promptTokens': 2000,
        'cachedTokens': 1600,
        'completionTokens': 400,
        'toolCalls': 12,
        'promptChars': 3400,
        'appliedWrites': 3,
        'stalled': true,
        'at': '2026-11-05T12:00:00Z',
      });
    });
  });

  tearDown(() {
    RealmWorld.debugDeviceHome = null;
    tempRoot.deleteSync(recursive: true);
  });

  group('the daemon truth (the doctor probe, G2)', () {
    test('live/pid/stale come from the doctor report', () async {
      final service = await buildService();
      await service.refresh();

      expect(service.daemonLive, isTrue);
      expect(service.daemonPid, 42);
      expect(service.daemonBinaryStale, isFalse);
      expect(service.worldHome, worldHome);
    });

    test('a dead daemon renders down, never an error surface', () async {
      final service = await buildService(
        doctorOverride: (_) => doctor(live: false),
      );
      await service.refresh();

      expect(service.daemonLive, isFalse);
    });

    test('the arm refuses by name when the AOT artifact is absent', () async {
      final service = await buildService();
      await service.refresh();

      final report = await service.armWorld();

      expect(report['ok'], isFalse);
      expect(report['bounce'], 'daemon_artifact_absent');
      expect(service.armState, WorldArmState.error);
      expect(service.armError, 'daemon_artifact_absent');
      // The refusal carries the fix hint — never a silent gap.
      expect(service.armFindings.single, contains('AOT daemon'));
    });
  });

  group('agents lifecycle — the human decides WHEN, never the process', () {
    test('whenNeeded is the first-entry default; off refuses by name and '
        'spawns nothing', () async {
      final service = await buildService(
        doctorOverride: (_) => doctor(live: false, exePresent: true),
      );
      var spawned = 0;
      service.debugStartWorld =
          ({
            required final daemonExecutablePath,
            final workspaceHint,
            final daemonLogPath,
          }) async {
            spawned += 1;
            return <String, Object?>{'ok': true};
          };
      await service.refresh();
      expect(service.agentsMode, AgentsMode.whenNeeded);

      service.agentsMode = AgentsMode.off;
      expect(await service.requestAgents(), isFalse);
      expect(service.agentsWaitReason, 'agents_mode_off');
      expect(spawned, 0);

      // Persisted: the choice is on disk for the next service to read.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ecsai.agentsMode'), 'off');
      addTearDown(service.dispose);
    });

    test(
      'always calls the EXISTING arm verbatim (named refusal survives)',
      () async {
        final service = await buildService(
          doctorOverride: (_) => doctor(live: false),
        );
        await service.refresh();
        service.agentsMode = AgentsMode.always;

        expect(await service.requestAgents(), isFalse);
        expect(service.armError, 'daemon_artifact_absent');
        expect(service.armFindings.single, contains('AOT daemon'));
        addTearDown(service.dispose);
      },
    );

    test(
      'whenNeeded publishes ONE consent; deny never spawns, allow arms',
      () async {
        var spawned = 0;
        final service = await buildService(
          doctorOverride: (_) => doctor(live: false, exePresent: true),
        );
        service.debugStartWorld =
            ({
              required final daemonExecutablePath,
              final workspaceHint,
              final daemonLogPath,
            }) async {
              spawned += 1;
              return <String, Object?>{'ok': true};
            };
        await service.refresh();

        final first = service.requestAgents();
        final second = service.requestAgents();
        final consent = service.pendingAgentsConsent;
        expect(consent, isNotNull);
        // A concurrent need reuses the SAME decision — one sheet, not two.
        expect(service.pendingAgentsConsent, same(consent));

        consent!.resolve(false);
        expect(await first, isFalse);
        expect(await second, isFalse);
        expect(spawned, 0);
        expect(service.agentsWaitReason, 'agents_consent_declined');
        expect(service.pendingAgentsConsent, isNull);

        final third = service.requestAgents();
        service.pendingAgentsConsent!.resolve(true);
        expect(await third, isTrue);
        expect(spawned, 1);
        addTearDown(service.dispose);
      },
    );

    test(
      'the web unsupported report is a named refusal, never a no-op',
      () async {
        final service = await buildService(
          doctorOverride: (_) => doctor(live: false),
        );
        await service.refresh();
        service.debugAgentsUnsupported = true;
        expect(await service.requestAgents(), isFalse);
        expect(service.agentsWaitReason, 'agents_unavailable_here');
        expect(service.agentsUnsupported, isTrue);
        addTearDown(service.dispose);
      },
    );

    test(
      'no short poll: one named long safety refresh + dirty notifications',
      () async {
        expect(kAgentsHealthSafetyRefresh, const Duration(seconds: 60));
        final service = await buildService(
          doctorOverride: (_) => doctor(exePresent: true),
        );
        await service.refresh();
        var notifications = 0;
        void listener() => notifications += 1;
        service.addListener(listener);
        await service.refresh();
        final afterFirst = notifications;
        await service.refresh(); // identical projection — nothing moved
        expect(notifications, afterFirst);
        service.removeListener(listener);
        addTearDown(service.dispose);
      },
    );
  });

  group('the executor presence + the arm (harness ADR 0156)', () {
    /// The executor's presence row, as the scheduler writes it beside the
    /// queue's own coordination records.
    Future<void> writeExecutorPresence({
      required final String state,
      final String reason = '',
      final DateTime? updatedAt,
    }) => store.transact((tx) {
      tx.put('coordination', 'executor', <String, Object?>{
        'state': state,
        'schedulerId': 'ecsai-executor',
        'pid': pid,
        'startedAt': '2026-11-26T10:00:00.000Z',
        if (reason.isNotEmpty) 'reason': reason,
        'updatedAt': (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      });
    });

    test('executorLive reads the journal presence row, never the oka '
        'registry', () async {
      await writeExecutorPresence(state: 'running');
      final service = await buildService();
      await service.refresh();

      expect(service.executorLive, isTrue);
      expect(service.executor.pid, pid);
      expect(service.executor.schedulerId, 'ecsai-executor');
      expect(service.executor.reason, isNull);

      // A running row older than the harness's 45 s staleness bound
      // reads as NOT live: its executor stopped heartbeating (killed,
      // crashed, a machine that slept) and says so by name.
      await writeExecutorPresence(
        state: 'running',
        updatedAt: DateTime.now().toUtc().subtract(const Duration(seconds: 60)),
      );
      await service.refresh();
      expect(service.executorLive, isFalse);
      expect(service.executor.reason, 'executor_stale');
    });

    test(
      'a stopped executor names why it left; no row is no executor',
      () async {
        await writeExecutorPresence(state: 'stopped', reason: 'idle_exit');
        final service = await buildService(
          doctorOverride: (_) => doctor(root: configRoot),
        );
        await service.refresh();
        expect(service.executorLive, isFalse);
        expect(service.executor.reason, 'idle_exit');

        // No presence row at all: none was ever started.
        await store.transact((tx) => tx.remove('coordination', 'executor'));
        await service.refresh();
        expect(service.executorLive, isFalse);
        expect(service.executor.reason, 'no_executor');
        // The harness root stays an informational fact.
        expect(service.harnessRoot, configRoot);
      },
    );

    test('the arm converges the daemon only: no scheduler entrypoint is '
        'asked for', () async {
      // A fake harness checkout that EXISTS but carries no
      // pkgs/xsoulspace_agentic_host/bin/afm_realm_scheduler.dart. Before
      // ADR 0156 that refused the whole arm; the daemon now starts its
      // own executor from its own executable.
      final fakeHarness = '${tempRoot.path}/harness-checkout';
      Directory(fakeHarness).createSync(recursive: true);
      Map<String, Object?>? seen;
      final service = await buildService(
        doctorOverride: (_) => doctor(
          exePresent: true,
          exePath: '$fakeHarness/build/ecsai_daemon.exe',
          root: fakeHarness,
        ),
      );
      service.debugStartWorld =
          ({
            required final daemonExecutablePath,
            final workspaceHint,
            final daemonLogPath,
          }) async {
            seen = <String, Object?>{
              'exe': daemonExecutablePath,
              'workspace': workspaceHint,
              'log': daemonLogPath,
            };
            return <String, Object?>{
              'ok': true,
              'daemon': {'live': true, 'pid': 7},
              'components': supervisedWorldComponentIds,
            };
          };
      await service.refresh();

      final report = await service.armWorld();

      expect(report['ok'], isTrue, reason: '$report');
      expect(seen?['exe'], '$fakeHarness/build/ecsai_daemon.exe');
      expect(seen?['log'], '$worldHome/daemon-app.log');
      expect(report['components'], ['ecsai-daemon']);
      expect(service.armState, WorldArmState.idle);
      expect(service.armError, isNull);
    });

    test('an unresolved harness root is not a refusal', () async {
      // Before ADR 0156 the arm refused `harness_root_unresolved`: the
      // scheduler's script-only entrypoint had to be located first. The
      // daemon resolves its own executor; the root is informational.
      var called = 0;
      final service = await buildService(
        doctorOverride: (_) => doctor(exePresent: true),
      );
      service.debugStartWorld =
          ({
            required final daemonExecutablePath,
            final workspaceHint,
            final daemonLogPath,
          }) async {
            called += 1;
            return <String, Object?>{
              'ok': true,
              'components': supervisedWorldComponentIds,
            };
          };
      await service.refresh();
      expect(service.harnessRoot, isNull);

      final report = await service.armWorld();

      expect(report['ok'], isTrue, reason: '$report');
      expect(called, 1);
    });

    test('the daemon artifact is still the FIRST refusal', () async {
      var called = 0;
      final service = await buildService(
        doctorOverride: (_) => doctor(root: configRoot),
      );
      service.debugStartWorld =
          ({
            required final daemonExecutablePath,
            final workspaceHint,
            final daemonLogPath,
          }) async {
            called += 1;
            return <String, Object?>{'ok': true};
          };
      await service.refresh();

      final report = await service.armWorld();

      expect(report['bounce'], 'daemon_artifact_absent');
      expect(report['component'], 'ecsai-daemon');
      expect(report['components'], ['ecsai-daemon']);
      expect(called, 0, reason: 'nothing spawns before the artifact exists');
    });

    test('a failed converge lands as an arm error with its findings', () async {
      final service = await buildService(
        doctorOverride: (_) => doctor(exePresent: true),
      );
      service.debugStartWorld =
          ({
            required final daemonExecutablePath,
            final workspaceHint,
            final daemonLogPath,
          }) async => <String, Object?>{
            'ok': false,
            'bounce': 'world_converge_failed',
            'findings': ['ecsai-daemon: readiness timeout within 30000ms'],
            'components': supervisedWorldComponentIds,
          };
      await service.refresh();

      final report = await service.armWorld();

      expect(report['ok'], isFalse);
      expect(service.armState, WorldArmState.error);
      expect(service.armError, 'world_converge_failed');
      expect(service.armFindings.single, contains('ecsai-daemon'));
    });
  });

  group('the palette is DISCOVERED, never hardcoded (the Zed rule)', () {
    test('the override leads the chain: the staged root wins over the '
        'global file', () async {
      writePaletteConfig(configRoot, paletteDoc());
      final service = await buildService(); // stagedRoot → the override law
      await service.refresh();

      expect(service.paletteConfigPath, '$configRoot/.xsoulspace/config.json');
      expect(service.paletteAbsence, isNull);
      // Cast order is the palette order — nothing sorted or invented.
      expect(service.rungs.map((final rung) => rung.id), [
        'modelscope_qwen38max',
        'openrouter_deepseek',
        'qwen',
        'laya',
        'jev',
        'apple_foundation_afm',
      ]);
    });

    test('the DEVICE GLOBAL is the default read (the 2026-11-19 law): '
        'no override, no authority row, no walk-up', () async {
      // The global config gains the palette (merged beside the
      // escalation ladder the ladder test reads).
      Directory('${deviceHome.path}/.xsoulspace').createSync(recursive: true);
      File('${deviceHome.path}/.xsoulspace/config.json').writeAsStringSync(
        jsonEncode({
          'realm_actor_escalation': <String, String>{
            'modelscope_qwen38max': 'openrouter_deepseek',
            'qwen': 'modelscope_qwen38max',
          },
          ...paletteDoc(),
        }),
      );
      final service = await buildService(stagedRoot: false);
      await service.refresh();

      expect(
        service.paletteConfigPath,
        '${deviceHome.path}/.xsoulspace/config.json',
      );
      expect(service.rungs, hasLength(6));
    });

    test('health and ladder merge onto the declaration', () async {
      writePaletteConfig(configRoot, paletteDoc());
      final service = await buildService();
      await service.refresh();

      final healthy = service.rungs.firstWhere(
        (final rung) => rung.id == 'modelscope_qwen38max',
      );
      expect(healthy.healthStatus, 'ok');
      expect(healthy.ladderNext, 'openrouter_deepseek');
      expect(healthy.builtin, isFalse);

      // The declared primary is failed health — shown as data, BEFORE
      // any send (G3's acceptance).
      final primary = service.primaryRung!;
      expect(primary.id, 'openrouter_deepseek');
      expect(primary.primary, isTrue);
      expect(primary.healthStatus, 'failed');
      expect(primary.health?.code, 'transport_http_403');

      // The local lane's honesty: not_downloaded + the weights fact.
      final local = service.rungs.firstWhere((final rung) => rung.id == 'qwen');
      expect(local.builtin, isTrue);
      expect(local.isLocal, isTrue);
      expect(local.healthStatus, 'not_downloaded');
      expect(local.health?.detail, contains('never downloads'));

      // The lane-truth law (2026-11-15): builtin is NOT local — jev
      // rides the composition root's HOSTED OpenRouter lane, afm the
      // Apple-specific on-device one.
      final jev = service.rungs.firstWhere((final rung) => rung.id == 'jev');
      expect(jev.builtin, isTrue);
      expect(jev.isLocal, isFalse, reason: 'the hosted OpenRouter lane');
      final afm = service.rungs.firstWhere(
        (final rung) => rung.id == 'apple_foundation_afm',
      );
      expect(afm.builtin, isTrue);
      expect(afm.isLocal, isTrue, reason: 'on-device, Apple-specific');
    });

    test('no config declares a palette: an honest empty, no default', () async {
      final service = await buildService();
      await service.refresh();

      expect(service.palette, isNull);
      expect(service.rungs, isEmpty);
      expect(service.paletteAbsence, isNull);
      expect(service.primaryRung, isNull);
    });

    test('a malformed palette renders the harness refusal verbatim', () async {
      writePaletteConfig(configRoot, {
        'model_palette': {
          'providers': {
            'pigeon': {'transport': 'carrier_pigeon'},
          },
          'cast': <Object?>[],
        },
      });
      final service = await buildService();
      await service.refresh();

      expect(service.palette, isNull);
      expect(service.paletteAbsence, contains('palette_unknown_transport'));
    });

    test(
      'the delegation rung is a session choice, not a config write',
      () async {
        writePaletteConfig(configRoot, paletteDoc());
        final service = await buildService();
        await service.refresh();
        var notified = 0;
        service.addListener(() => notified++);

        service.selectRung('modelscope_qwen38max');
        expect(service.selectedRungId, 'modelscope_qwen38max');
        expect(notified, 1);

        service.selectRung(null);
        expect(service.selectedRungId, isNull);
      },
    );
  });

  group('the editor writes the REAL document (G7 first step)', () {
    test('a valid save lands with a .bak and re-reads the rungs', () async {
      writePaletteConfig(configRoot, paletteDoc());
      final service = await buildService();
      await service.refresh();

      final edited = paletteDoc();
      final cast = (edited['model_palette']! as Map)['cast']! as List;
      cast.add({
        'id': 'modelscope_qwen38flash',
        'provider': 'modelscope',
        'model': 'Qwen3.8-Max-Preview',
        'role': 'generative',
      });
      final refusal = service.savePaletteJson(
        jsonEncode(edited['model_palette']),
      );

      expect(refusal, isNull);
      expect(
        File('$configRoot/.xsoulspace/config.json.bak').existsSync(),
        isTrue,
      );
      expect(
        service.rungs.map((final rung) => rung.id),
        contains('modelscope_qwen38flash'),
      );
    });

    test('malformed JSON is refused before any write', () async {
      writePaletteConfig(configRoot, paletteDoc());
      final service = await buildService();
      await service.refresh();
      final before = File(
        '$configRoot/.xsoulspace/config.json',
      ).readAsStringSync();

      final refusal = service.savePaletteJson('{not json');

      expect(refusal, startsWith('json_malformed'));
      expect(
        File('$configRoot/.xsoulspace/config.json').readAsStringSync(),
        before,
      );
    });

    test(
      'a structurally invalid palette is refused by the harness code',
      () async {
        writePaletteConfig(configRoot, paletteDoc());
        final service = await buildService();
        await service.refresh();

        final refusal = service.savePaletteJson(
          jsonEncode({
            'providers': <String, Object?>{},
            'cast': [
              {'id': 'ghost', 'provider': 'absent', 'model': 'x'},
            ],
          }),
        );

        expect(refusal, isNotNull);
        expect(refusal, contains('palette_'));
      },
    );
  });

  group('the journal projections (tasks, telemetry, attention)', () {
    test('running tasks sort first; terminals carry their summary', () async {
      writePaletteConfig(configRoot, paletteDoc());
      final service = await buildService();
      await service.refresh();

      expect(service.tasks, hasLength(2));
      final running = service.runningTasks.single;
      expect(running.taskId, 'task-running');
      expect(running.state, 'started');
      expect(running.modelId, 'modelscope_qwen38max');
      expect(running.addressees, ['scout']);
      expect(service.tasks.first.taskId, 'task-running');

      final done = service.tasks.last;
      expect(done.terminal, isTrue);
      // The row carries the sentence, not an invented summary — the
      // terminal result text lives in the actor's doc (task op:show).
      expect(done.task, 'write the note');
      expect(done.summary, isNull);
      expect(done.at, '2026-11-05T17:00:00Z');
    });

    test(
      'a settled task carries its terminal record off the results row',
      () async {
        // The harness queue writes the terminal record to its OWN
        // `durable_task_results` row, never onto the task row (the row
        // carries only the state word and the settle stamp).
        await store.transact((tx) {
          tx.put('durable_task_results', 'task-done', <String, Object?>{
            'taskId': 'task-done',
            'state': 'succeeded',
            'epoch': 1,
            'at': '2026-11-05T17:00:05Z',
            'reason': 'frozen_check_passed',
            'result': {'summary': 'the note is in docs/notes.md'},
            'cancelRequested': false,
          });
        });
        final service = await buildService();
        await service.refresh();

        final done = service.tasks.last;
        expect(done.taskId, 'task-done');
        expect(done.state, 'succeeded');
        expect(done.summary, 'the note is in docs/notes.md');
        // The row's own settle stamp wins over the record's.
        expect(done.at, '2026-11-05T17:00:00Z');
      },
    );

    test(
      'telemetry keeps the newest row per actor with its cache rate',
      () async {
        final service = await buildService();
        await service.refresh();

        final scout = service.telemetryByActor['scout']!;
        expect(scout.rounds, 5);
        expect(scout.stalled, isTrue);
        expect(scout.cacheHitRate, closeTo(0.8, 0.001));
        expect(scout.at, '2026-11-05T12:00:00Z');
        // 0b — the inline work texture: the projection keeps the FULL
        // journal row (the old one discarded these and the work cards
        // starved).
        expect(scout.toolCalls, 12);
        expect(scout.completionTokens, 400);
        expect(scout.promptChars, 3400);
        expect(scout.appliedWrites, 3);
      },
    );

    test('attention = open permissions + running tasks', () async {
      final service = await buildService();
      await service.refresh();
      expect(service.attentionCount, 1);

      service.debugPermissionsOverride = [
        InboxPermission(
          sessionId: 'doc-1',
          title: 'write to lib/shell/app_shell.dart',
          answer: (_) async {},
        ),
      ];
      expect(service.attentionCount, 2);
      service.debugPermissionsOverride = null;
    });
  });
  group('work items (harness ADR 0154/0155): the in-process item verbs', () {
    ProfileActorAuthority human(final String actor) => ProfileActorAuthority(
      actor: actor,
      conversationId: 'lastanswer',
      actorReference: 'persistent-entity:realm-actor:$actor',
      projectId: worldHome,
      projectRoot: worldHome,
    );

    test('no seated human: every item verb answers realm_not_ready', () async {
      final service = await buildService();
      await service.refresh();
      expect(service.humanActorId, isNull);

      final envelope = await service.itemCreate(
        kind: 'idea',
        task: 'a thought',
      );
      expect(envelope['ok'], isFalse);
      expect(envelope['bounce'], 'realm_not_ready');
    });

    test('the human creates, moves and posts on an item in-process', () async {
      final service = await buildService();
      service.humanAuthority = () => human('human-1');
      await service.refresh();

      final created = await service.itemCreate(
        kind: 'goal',
        task: 'Ship the Work screen',
        definitionOfDone: 'a session resumes real work from an item',
      );
      expect(created['ok'], isTrue, reason: '$created');
      final itemId = created['itemId']! as String;
      // The create re-read the journal: the row is the harness's fold.
      final row = service.workItems.single;
      expect(row.itemId, itemId);
      expect(row.kind, 'goal');
      expect(row.status, 'active');
      expect(row.isOpen, isTrue);
      expect(row.definitionOfDone, 'a session resumes real work from an item');
      expect(row.wish, isFalse);
      expect(row.actorId, 'human-1');

      // The owner retires the goal from Last Answer: one status beat.
      final moved = await service.itemStatus(
        itemId,
        'achieved',
        reason: 'shipped',
      );
      expect(moved['ok'], isTrue, reason: '$moved');
      expect(moved['status'], 'achieved');
      expect(moved['statusReason'], 'shipped');
      // The harness list folds OPEN work; a closed row leaves the
      // board. Its exact status is the move's own receipt above.
      expect(service.openWorkItems, isEmpty);

      final said = await service.itemSay(
        itemId,
        'retro: the screen merged three lenses',
      );
      expect(said['ok'], isTrue, reason: '$said');
      final shown = await service.itemShow(itemId);
      final threadId = shown['threadId']! as String;
      // The thread's record: the item beat, its opening status beat,
      // the status beat that retired the goal, the contribution.
      expect(await service.itemBeats(threadId), hasLength(4));
      // A contribution never moves the item: only typed beats do. The
      // move's own receipt above carries the settled status verbatim;
      // `task show` still answers the exact record (no board re-summary).
      expect(shown['ok'], isTrue, reason: '$shown');
    });

    test('a refusal is the harness envelope, verbatim', () async {
      final service = await buildService();
      service.humanAuthority = () => human('human-2');
      await service.refresh();

      final created = await service.itemCreate(
        kind: 'task',
        task: 'a tracked task',
      );
      final itemId = created['itemId']! as String;
      // In-process creation is never runnable: no attempt is admitted.
      expect(service.workItems.single.attempts, isEmpty);

      // `superseded` names its successor.
      final refused = await service.itemStatus(itemId, 'superseded');
      expect(refused['ok'], isFalse);
      expect(refused['bounce'], 'item_successor_required');

      // A word outside the kind's vocabulary is refused by name.
      final unknown = await service.itemStatus(itemId, 'done-ish');
      expect(unknown['ok'], isFalse);
      expect(unknown['bounce'], 'item_status_unknown');

      // An item that is not there (or not this human's to open).
      final ghost = await service.itemShow('item-ghost');
      expect(ghost['ok'], isFalse);
      expect(ghost['bounce'], 'task_not_visible');
    });

    test("the status vocabulary is the lifecycle's, per kind", () {
      expect(workStatusVocabulary('goal'), ['abandoned', 'achieved', 'active']);
      expect(workStatusVocabulary('task'), [
        'blocked',
        'failed',
        'open',
        'superseded',
        'verified',
      ]);
      expect(workStatusVocabulary('nope'), isEmpty);
    });

    test('the board reads the harness list: a pre-item queue row is '
        'adopted as a read-only record', () async {
      await store.transact((tx) {
        tx.put('durable_tasks', 'task-adopt-me', <String, Object?>{
          'taskId': 'task-adopt-me',
          'state': 'cancelled',
          'payload': {'prompt': 'a run from before items'},
          'actorId': 'human-1',
          'admittedAt': '2026-11-03T11:00:00.000Z',
        });
      });
      final service = await buildService();
      service.humanAuthority = () => human('human-1');
      await service.refresh();

      // A terminal pre-item run record is not on the OPEN board. Its
      // exact record is the queue receipt below — read verbatim through
      // `task show`, never re-summarized into a board row.
      expect(service.openWorkItems, isEmpty);
      final shown = await service.itemShow('task-adopt-me');
      expect(shown['ok'], isTrue, reason: '$shown');
      expect(shown['state'], 'cancelled');
      expect(shown['kind'], isNull);
      expect(shown['status'], isNull);
    });

    test('queue health counts running, queued and waiting-on-you', () async {
      await store.transact((tx) {
        tx.put('durable_tasks', 'task-queued', <String, Object?>{
          'taskId': 'task-queued',
          'state': 'queued',
          'payload': {'prompt': 'waiting'},
        });
        tx.put('work_items', 'item-addressed', <String, Object?>{
          'itemId': 'item-addressed',
          'threadId': 'thread-addressed',
          'kind': 'task',
          'status': 'open',
          // The list applies the task law: a row the human's seat may
          // not read is not on the human's board. A hand-written row
          // with no project is readable only where the law says so.
          'visibility': 'realm',
          'actorId': 'scout',
          'addressees': ['human-1'],
          'cites': <Object?>[],
          'dependsOn': <Object?>[],
          'acceptance': {'kind': 'none'},
          'acceptanceState': 'unverified',
          'wish': false,
          'attempts': <Object?>[],
          'createdAt': '2026-11-26T10:00:00.000Z',
          'updatedAt': '2026-11-26T10:00:00.000Z',
        });
      });
      final service = await buildService();
      service.humanAuthority = () => human('human-1');
      await service.refresh();

      // `task-running` (setUp) runs; `task-queued` waits; one open item
      // names the human; no executor wrote a presence row.
      final health = service.queueHealth;
      expect(health.running, 1);
      expect(health.queued, 1);
      expect(health.waitingOnYou, 1);
      expect(health.executorLive, isFalse);
      expect(health.quiet, isFalse);

      // Without a seated human nothing is "yours".
      service.humanAuthority = null;
      expect(service.queueHealth.waitingOnYou, 0);
    });
  });

  // Wave N5 — task honesty: the detail pane reads the durable row
  // VERBATIM, the cancel rides the queue's own verb, and bounces name
  // their input (the stuck-rehearsal-row law: nothing is "running"
  // that the queue calls queued).
  group('task honesty (wave N5)', () {
    test(
      'detail verbatim, events raw, cancel through the queue verb',
      () async {
        final service = await buildService();
        await service.refresh();
        // Admit through the queue's OWN verb: the row shape is the
        // queue's contract, not a test fixture guess.
        final admitted = await DurableTaskQueue(store: store).admit(
          const DurableTaskRequest(
            requestId: 'req-stuck',
            model: 'openrouter_deepseek',
            frozenCheck: <String, Object?>{'kind': 'task'},
            payload: <String, Object?>{
              'prompt': 'ADR 0118 fixture task — confirm universal creation.',
            },
          ),
          authority: const DurableTaskAuthority(
            actorId: 'scout',
            projectId: '/proj/sealed',
          ),
        );
        final taskId = admitted.taskId;

        final detail = await service.taskDetail(taskId);
        expect(detail?['state'], 'queued');
        expect(
          (detail?['payload'] as Map<Object?, Object?>?)?['prompt'],
          contains('ADR 0118'),
        );
        // Admission itself is a control event; cancel adds more.
        final eventsBefore = await service.taskEvents(taskId);
        expect(eventsBefore, isNotEmpty);

        final receipt = await service.taskCancel(taskId);
        expect(receipt['ok'], true, reason: 'bounce: ${receipt['bounce']}');
        final after = await service.taskDetail(taskId);
        expect(after?['state'], 'cancelled');
        expect(
          (await service.taskEvents(taskId)).length,
          greaterThan(eventsBefore.length),
        );

        // A ghost id bounces by name, verbatim.
        final bounce = await service.taskCancel('task-ghost');
        expect(bounce['ok'], isFalse);
        expect('${bounce['bounce']}', contains('task_not_found'));
      },
    );
  });
}
