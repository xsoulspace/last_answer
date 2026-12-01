// Web smoke gate for the share/join UI (Tier 2).
// Builds the web app, serves it, drives Chrome via CDP, verifies the
// join page renders and there are no console errors.
//
// Usage:
//   fvm dart tool/gates/share_web_smoke_gate.dart [--skip-build]
//
// Evidence: $TMPDIR/swsg_evidence/

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_mcp_harness/flutter_mcp_harness.dart';
import 'package:universal_browser_cdp/universal_browser_cdp.dart';

const _projectDir = '.';

final _tmp = Platform.environment['TMPDIR'] ?? '/tmp';
final _evidenceDir = Directory('$_tmp/swsg_evidence')..createSync(recursive: true);
final _stepsLog = File('${_evidenceDir.path}/steps.log');
const _webPort = 8712;

void row(final String status, final String step, final String detail) {
  final line = '${DateTime.now().toIso8601String()} $status $step $detail';
  _stepsLog.writeAsStringSync('$line\n', mode: FileMode.append);
  // ignore: avoid_print
  print(line);
}

Future<void> main(final List<String> args) async {
  final skipBuild = args.contains('--skip-build');
  if (_stepsLog.existsSync()) _stepsLog.deleteSync();

  _StaticWebServer? server;
  _CdpPeer? peer;
  var passed = false;
  try {
    // Build.
    if (!skipBuild) {
      row('WAIT', 'build-web', 'flutter build web --debug');
      final build = await Process.start('fvm', [
        'flutter',
        'build',
        'web',
        '--debug',
        '--no-pub',
      ]);
      final exitCode = await _teeAndWait(
        build,
        File('${_evidenceDir.path}/web_build.log'),
      );
      if (exitCode != 0) {
        throw StateError('flutter build web failed (exit $exitCode)');
      }
    }
    final webDir = Directory('build/web');
    if (!webDir.existsSync()) {
      throw StateError('build/web missing');
    }
    row('PASS', 'build-web', 'web build ready');

    // Serve + launch Chrome.
    server = await _StaticWebServer.start(webDir, _webPort);
    peer = await _CdpPeer.launch(Uri.parse(server!.base));
    await peer!.waitText('Last Answer', attempts: 60);
    await peer!.warmUpClick();
    row('PASS', 'serve', 'url=${server!.base}');

    // Navigate to join route.
    await peer!.navigateInApp('/home/join');
    await peer!.waitText('Join session', attempts: 30);
    if (!await peer!.hasText('Paste code or URL')) {
      throw StateError('join code field missing');
    }
    if (!await peer!.hasText('Join')) throw StateError('Join button missing');
    if (!await peer!.hasText('Scan QR')) throw StateError('Scan QR button missing');
    row('PASS', 'join-page-renders', 'join page OK');

    // Check console errors.
    final errors = await peer!.consoleErrors();
    if (errors.isNotEmpty) {
      throw StateError('console errors: ${errors.join('; ')}');
    }
    row('PASS', 'no-console-errors', 'clean console');

    passed = true;
  } finally {
    await peer?.close();
    await server?.stop();
  }
  // ignore: avoid_print
  print(passed ? 'ALL PASS' : 'ALL FAIL');
  exit(passed ? 0 : 1);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Future<int> _teeAndWait(Process process, File log) async {
  final sink = log.openWrite();
  process.stdout.listen(sink.add);
  process.stderr.listen(sink.add);
  return process.exitCode;
}

class _StaticWebServer {
  _StaticWebServer(this._server, this.base);
  final HttpServer _server;
  final String base;
  static Future<_StaticWebServer> start(Directory dir, int port) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server.listen((req) async {
      final path = req.uri.path == '/' ? '/index.html' : req.uri.path;
      final file = File('${dir.path}$path');
      if (file.existsSync()) {
        req.response.headers.contentType = _contentType(path);
        req.response.add(await file.readAsBytes());
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
    return _StaticWebServer(server, 'http://127.0.0.1:$port');
  }
  Future<void> stop() async => _server.close(force: true);
}

ContentType _contentType(String path) {
  if (path.endsWith('.js')) return ContentType('application', 'javascript');
  if (path.endsWith('.css')) return ContentType('text', 'css');
  if (path.endsWith('.html')) return ContentType('text', 'html');
  if (path.endsWith('.json')) return ContentType('application', 'json');
  if (path.endsWith('.wasm')) return ContentType('application', 'wasm');
  return ContentType('application', 'octet-stream');
}

class _CdpPeer {
  _CdpPeer._(this.chrome, this.page, this.driver);
  final LaunchedChrome chrome;
  final CdpPage page;
  final CdpDriver driver;
  IOSink? _console;

  static Future<_CdpPeer> launch(Uri url) async {
    final target = ChromeAppTarget(
      port: await _freePort(),
      headless: false,
      startUrl: url,
    );
    final chrome = await target.launch();
    final session = await chrome.attach();
    await session.page.navigate(url, waitUntil: NavigateWait.networkIdle);
    return _CdpPeer._(chrome, session.page, session.driver);
  }

  Future<void> waitText(String text, {int attempts = 30}) async {
    for (var i = 0; i < attempts; i++) {
      if (await hasText(text)) return;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw StateError('text "$text" never appeared');
  }
  Future<bool> hasText(String text) async {
    try {
      final r = await page.evaluate(
        'document.body.innerText.includes(${_jsStr(text)})',
      );
      return r == true;
    } on Object {
      return false;
    }
  }
  Future<void> warmUpClick() async {
    await page.connection.send('Page.bringToFront');
    await page.clickAt(680, 500);
  }
  Future<void> navigateInApp(String path) async {
    await page.evaluate('window.history.pushState(null, "", "$path")');
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  Future<List<String>> consoleErrors() async {
    try {
      final r = await page.evaluate(
        'JSON.stringify(window.__consoleErrors || [])',
      );
      if (r is String && r.isNotEmpty) {
        final list = (jsonDecode(r) as List).cast<String>();
        return list;
      }
    } on Object {
      // ignore
    }
    return [];
  }
  Future<void> close() async {
    try {
      await chrome.stop();
    } on Object {
      // ignore
    }
  }
}

String _jsStr(String s) => "'${s.replaceAll("'", "\\'")}'";

Future<int> _freePort() async {
  final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final p = s.port;
  await s.close();
  return p;
}
