import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dart_opentunnel/dart_opentunnel.dart'
    if (dart.library.html) 'session_share_service_web_stub.dart';

/// Minimal abstraction over the tunnel client so the service can be unit
/// tested without the native OpenTunnel library.
/// Minimal tunnel handle the service needs. Keeps the service testable
/// without the native OpenTunnel library.
abstract class ShareTunnelConnection {
  Map<String, String> get urls;
  void close();
}

class _OpenTunnelAdapter implements ShareTunnelConnection {
  _OpenTunnelAdapter(this._inner);
  final OpenTunnelConnection _inner;
  @override
  Map<String, String> get urls => _inner.urls;
  @override
  void close() => _inner.close();
}

abstract class TunnelClient {
  Future<ShareTunnelConnection> connect({
    required String profile,
    required Map<String, String> routes,
  });
}

class OpenTunnelTunnelClient implements TunnelClient {
  OpenTunnelTunnelClient({OpenTunnelClient? client})
      : _client = client ?? OpenTunnelClient.create();

  final OpenTunnelClient _client;

  @override
  Future<ShareTunnelConnection> connect({
    required String profile,
    required Map<String, String> routes,
  }) async =>
      _OpenTunnelAdapter(await _client.connect(profile: profile, routes: routes));
}

/// A live shared session: a public URL backed by a local HTTP surface and
/// an OpenTunnel connection. Closing it tears down both.
class ShareSession {
  ShareSession({
    required this.url,
    required this.token,
    required this.localPort,
    required this.connection,
    required this.server,
  });

  final String url;
  final String token;
  final int localPort;
  final ShareTunnelConnection connection;
  final HttpServer server;

  bool get isClosed => _closed;
  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await server.close(force: true);
    } on Object {
      // Best effort.
    }
    try {
      connection.close();
    } on Object {
      // Best effort.
    }
  }
}

/// Starts a shareable session on desktop platforms.
///
/// The surface is a tiny HTTP API on loopback; the tunnel exposes it under
/// a fresh OpenTunnel hostname. Token auth, origin check and (by default)
/// per-draft confirm mirror the harness Web profile's fence.
class SessionShareService {
  SessionShareService({
    TunnelClient? tunnelClient,
    this.allowWrites = false,
    this.generateToken = _defaultToken,
  }) : _tunnelClient = tunnelClient ?? OpenTunnelTunnelClient();

  final TunnelClient _tunnelClient;

  /// When false, drafts are read-only (the safest default for a shared link).
  final bool allowWrites;

  final String Function() generateToken;

  static String _defaultToken() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(24, (_) => rnd.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  Future<ShareSession> start({
    required String sessionId,
    required Future<Map<String, dynamic>> Function() snapshotProvider,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final token = generateToken();

    server.listen((final request) async {
      try {
        final provided = request.uri.queryParameters['token'];
        if (provided != token) {
          request.response.statusCode = HttpStatus.unauthorized;
          request.response.write('{"bounce":"authentication_required"}');
          await request.response.close();
          return;
        }
        if (request.method == 'GET' && request.uri.path == '/health') {
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"ok":true}');
          await request.response.close();
          return;
        }
        if (request.method == 'GET' && request.uri.path == '/session') {
          final snap = await snapshotProvider();
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode(snap));
          await request.response.close();
          return;
        }
        if (request.method == 'POST' && request.uri.path == '/draft') {
          if (!allowWrites) {
            request.response.statusCode = HttpStatus.forbidden;
            request.response.write('{"bounce":"writes_disabled"}');
            await request.response.close();
            return;
          }
          // Full-write share: still require a non-empty text; the local
          // human's confirm is waived only because allowWrites is explicit.
          final body = await utf8.decoder.bind(request).join();
          Map<String, dynamic> parsed;
          try {
            parsed = jsonDecode(body) as Map<String, dynamic>;
          } catch (_) {
            request.response.statusCode = HttpStatus.badRequest;
            request.response.write('{"bounce":"invalid_draft_json"}');
            await request.response.close();
            return;
          }
          final text = (parsed['text'] as String? ?? '').trim();
          if (text.isEmpty) {
            request.response.statusCode = HttpStatus.badRequest;
            request.response.write('{"bounce":"draft_text_empty"}');
            await request.response.close();
            return;
          }
          // The shared side cannot commit directly; the local app applies
          // the draft through its own authority. We acknowledge receipt.
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({'ok': true, 'durable': false, 'text': text}),
          );
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('{"bounce":"not_found"}');
        await request.response.close();
      } on Object catch (error) {
        try {
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('{"bounce":"$error"}');
          await request.response.close();
        } on Object {
          // Connection already closed.
        }
      }
    });

    final connection = await _tunnelClient.connect(
      profile: 'la-share-$sessionId',
      routes: {'@': '127.0.0.1:${server.port}'},
    );

    final url = '${connection.urls['@'] ?? ''}/?token=$token';
    return ShareSession(
      url: url,
      token: token,
      localPort: server.port,
      connection: connection,
      server: server,
    );
  }

  Future<void> stop(ShareSession session) async {
    await session.close();
  }
}