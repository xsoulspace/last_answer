import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/sharing/session_share_service.dart';

class _FakeConnection implements ShareTunnelConnection {
  _FakeConnection(this.url);
  final String url;
  bool closed = false;
  @override
  Map<String, String> get urls => {'@': url};
  @override
  void close() => closed = true;
}

class _FakeTunnelClient implements TunnelClient {
  _FakeTunnelClient(this.url);
  final String url;
  int connectCalls = 0;
  @override
  Future<ShareTunnelConnection> connect({
    required String profile,
    required Map<String, String> routes,
  }) async {
    connectCalls++;
    return _FakeConnection(url);
  }
}

void main() {
  test('health requires the token', () async {
    final service = SessionShareService(
      tunnelClient: _FakeTunnelClient('http://127.0.0.1:9999'),
      generateToken: () => 'tok123',
    );
    final session = await service.start(
      sessionId: 's1',
      snapshotProvider: () async => {'title': 'hi'},
    );
    expect(session.url, contains('tok123'));
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:${session.localPort}/health'),
      );
      final res = await req.close();
      expect(res.statusCode, 401);

      final req2 = await client.getUrl(
        Uri.parse('http://127.0.0.1:${session.localPort}/health?token=tok123'),
      );
      final res2 = await req2.close();
      expect(res2.statusCode, 200);
      final body = await res2.transform(utf8.decoder).join();
      expect(body, contains('"ok":true'));
    } finally {
      client.close();
      await service.stop(session);
    }
  });

  test('session snapshot is served with the token', () async {
    final service = SessionShareService(
      tunnelClient: _FakeTunnelClient('http://127.0.0.1:9999'),
      generateToken: () => 'tok456',
    );
    final session = await service.start(
      sessionId: 's2',
      snapshotProvider: () async => {'title': 'hello', 'n': 7},
    );
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:${session.localPort}/session?token=tok456'),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      expect(json['title'], 'hello');
      expect(json['n'], 7);
    } finally {
      client.close();
      await service.stop(session);
    }
  });

  test('writes are disabled by default', () async {
    final service = SessionShareService(
      tunnelClient: _FakeTunnelClient('http://127.0.0.1:9999'),
      generateToken: () => 'tok789',
    );
    final session = await service.start(
      sessionId: 's3',
      snapshotProvider: () async => <String, dynamic>{},
    );
    final client = HttpClient();
    try {
      final req = await client.postUrl(
        Uri.parse('http://127.0.0.1:${session.localPort}/draft?token=tok789'),
      );
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'text': 'hi'}));
      final res = await req.close();
      expect(res.statusCode, 403);
    } finally {
      client.close();
      await service.stop(session);
    }
  });
}