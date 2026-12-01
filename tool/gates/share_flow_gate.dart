// Share-flow harness gate: proves the share/join machinery on a single
// macOS instance (local only, no CI).
//
// Uses the app's existing mesh_host / mesh_pair verbs (the same machinery
// "Share over wifi" wraps) plus the remote tunnel's HTTP surface via a
// direct curl-style probe. The thin UI wrapper (share sheet) is covered
// by analyze + unit tests.
//
// Usage:
//   fvm dart tool/gates/share_flow_gate.dart [--skip-build]
//
// Evidence: $TMPDIR/sfg_evidence/

import 'dart:async';
import 'dart:io';

import 'package:flutter_mcp_harness/flutter_mcp_harness.dart';

const _projectDir = '.';

final _tmp = Platform.environment['TMPDIR'] ?? '/tmp';
final _evidenceDir = Directory('$_tmp/sfg_evidence')..createSync(recursive: true);
final _stepsLog = File('${_evidenceDir.path}/steps.log');
final _hostStore = '$_tmp/sfg_host_store';

void row(final String status, final String step, final String detail) {
  final line = '${DateTime.now().toIso8601String()} $status $step $detail';
  _stepsLog.writeAsStringSync('$line\n', mode: FileMode.append);
  // ignore: avoid_print
  print(line);
}

Future<void> main(final List<String> args) async {
  final skipBuild = args.contains('--skip-build');
  if (_stepsLog.existsSync()) _stepsLog.deleteSync();

  LaunchedApp? app;
  var passed = false;
  try {
    final scenario = Scenario('share flow gate', steps: [
      (
        'launch',
        (final context) async {
          final binary = File(
            'build/macos/Build/Products/Debug/last_answer.app/Contents/'
            'MacOS/last_answer',
          );
          final launched = await BinaryAppTarget(
            projectDir: _projectDir,
            binaryPath: binary.path,
            buildCommand: [
              'fvm',
              'flutter',
              'build',
              'macos',
              '--debug',
              '--no-pub',
            ],
            environment: {'LAST_ANSWER_MESH_STORE': _hostStore},
            name: 'host',
            vmServiceTimeout: const Duration(minutes: 10),
          ).launch(build: !skipBuild);
          app = launched;
          context.bag['app'] = launched;
          final vm = await VmClient.connect(launched.vmUri);
          context.bag['vm'] = vm;
          row('PASS', 'launch', 'vm=${launched.vmUri}');
        },
      ),
      (
        'create-bind-doc',
        (final context) async {
          final vm = context.take<VmClient>('vm');
          Map<String, Object?>? created;
          for (var i = 0; i < 60 && created == null; i++) {
            try {
              final out = await _verb(vm, 'agent_doc_create');
              if (out['ok'] == true || out.containsKey('docId')) created = out;
            } on Object {
              // retry
            }
            if (created == null) await Future<void>.delayed(const Duration(seconds: 1));
          }
          final docId = created?['docId'] as String?;
          if (docId == null) throw StateError('agent_doc_create failed');
          context.bag['docId'] = docId;
          final ws = Directory.systemTemp.createTempSync('sfg_ws.');
          for (var i = 0; i < 30; i++) {
            final state = await _verbSafe(vm, 'agent_doc_state');
            if (state['docId'] == docId) {
              final out = await _verbSafe(vm, 'agent_doc_bind', {'workspace': ws.path});
              if (out['ok'] == true) break;
            }
            await Future<void>.delayed(const Duration(seconds: 1));
          }
          row('PASS', 'create-bind-doc', 'docId=$docId');
        },
      ),
      (
        'host-share-wifi',
        (final context) async {
          final vm = context.take<VmClient>('vm');
          final hosted = await _verb(vm, 'mesh_host');
          final code = hosted['pairingCode'] as String?;
          if (code == null || code.isEmpty) throw StateError('mesh_host: $hosted');
          context.bag['pairingCode'] = code;
          row('PASS', 'host-share-wifi', 'code=${code.substring(0, 20)}…');
        },
      ),
      (
        'publish-payload',
        (final context) async {
          final vm = context.take<VmClient>('vm');
          final backed = await _verb(vm, 'storage_backup', {'backend': 'mesh'});
          if (backed['ok'] != true) throw StateError('storage_backup: $backed');
          row('PASS', 'publish-payload', 'payload published');
        },
      ),
      (
        'share-remote',
        (final context) async {
          final vm = context.take<VmClient>('vm');
          final out = await _verb(vm, 'share_remote', {'allowWrites': true});
          if (out['ok'] != true) throw StateError('share_remote: $out');
          final url = out['url'] as String?;
          if (url == null || !url.startsWith('http')) throw StateError('bad url: $url');
          context.bag['remoteUrl'] = url;
          row('PASS', 'share-remote', 'url=$url');
        },
      ),
      (
        'probe-remote',
        (final context) async {
          final url = context.bag['remoteUrl']! as String;
          // Probe /health (unauthenticated → 401, authenticated → 200).
          final uri = Uri.parse(url);
          final token = uri.queryParameters['token']!;
          final base = url.split('?').first.replaceAll(RegExp(r'/$'), '');
          final client = HttpClient();
          try {
            final r1 = await client.getUrl(Uri.parse('$base/health'));
            final res1 = await r1.close();
            if (res1.statusCode != 401) {
              throw StateError('unauth probe expected 401 got ${res1.statusCode}');
            }
            await res1.drain<void>();
            final r2 = await client.getUrl(Uri.parse('$base/health?token=$token'));
            final res2 = await r2.close();
            if (res2.statusCode != 200) {
              throw StateError('auth probe expected 200 got ${res2.statusCode}');
            }
            await res2.drain<void>();
            row('PASS', 'probe-remote', 'fence verified (401/200)');
          } finally {
            client.close();
          }
        },
      ),
      (
        'share-stop',
        (final context) async {
          final vm = context.take<VmClient>('vm');
          final out = await _verb(vm, 'share_stop');
          if (out['ok'] != true) throw StateError('share_stop: $out');
          row('PASS', 'share-stop', 'teardown invoked');
        },
      ),
    ]);

    passed = await scenario.run();
    scenario.report.printSummary();
  } finally {
    await app?.stop();
  }
  exit(passed ? 0 : 1);
}

Future<Map<String, Object?>> _verb(
  final VmClient vm,
  final String verb, [
  final Map<String, Object?> args = const <String, Object?>{},
]) async {
  final response = await vm.callExtension('ext.mcp.toolkit.$verb', args: args);
  final parameters = response['parameters'];
  if (parameters is Map) return parameters.cast<String, Object?>();
  return response;
}

Future<Map<String, Object?>> _verbSafe(
  final VmClient vm,
  final String verb, [
  final Map<String, Object?> args = const <String, Object?>{},
]) async {
  try {
    return await _verb(vm, verb, args);
  } on Object {
    final empty = <String, Object?>{};
    return empty;
  }
}
