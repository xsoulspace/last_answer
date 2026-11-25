import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/acp/antigravity_registry_install.dart';

void main() {
  test('install extracts the registry binary after a matching hash', () async {
    final zipBytes = _zipBytes();
    final cache = Directory.systemTemp.createTempSync('agy-install-');
    addTearDown(() => cache.deleteSync(recursive: true));

    final installed = await _installer(
      zipBytes,
      sha256.convert(zipBytes).toString(),
    ).install(cacheRoot: cache);

    expect(installed.version, '9.9.9');
    expect(installed.command, endsWith('agy_acp_server.par'));
    expect(installed.args, ['--uid=']);
    expect(File(installed.command).readAsBytesSync(), [1, 2, 3, 4]);
    if (!Platform.isWindows) {
      expect(File(installed.command).statSync().modeString(), contains('x'));
    }
  });

  test('install refuses a hash that does not match the registry', () async {
    final cache = Directory.systemTemp.createTempSync('agy-install-bad-');
    addTearDown(() => cache.deleteSync(recursive: true));

    await expectLater(
      _installer(_zipBytes(), 'ab' * 32).install(cacheRoot: cache),
      throwsA(isA<AntigravityHashMismatch>()),
    );
    expect(
      Directory('${cache.path}/antigravity-acp/9.9.9').existsSync(),
      isFalse,
    );
  });

  test('sign-in prefers oauth-personal and skips blank methods', () {
    expect(
      preferredAcpAuthMethod(['gemini-api-key', 'oauth-personal']),
      'oauth-personal',
    );
    expect(preferredAcpAuthMethod(['terminal-login']), 'terminal-login');
    expect(preferredAcpAuthMethod(['', '  ']), isNull);
  });
}

List<int> _zipBytes() {
  final archive = Archive()
    ..addFile(ArchiveFile('agy_acp_server.par', 4, [1, 2, 3, 4]));
  return ZipEncoder().encode(archive);
}

AntigravityRegistryInstaller _installer(
  final List<int> zipBytes,
  final String sha,
) => AntigravityRegistryInstaller(
  platformKey: () => 'test-os',
  fetchText: (final uri) async {
    expect(
      uri.toString(),
      'https://cdn.agentclientprotocol.com/registry/v1/latest/registry.json',
    );
    return jsonEncode({
      'agents': [
        {
          'id': 'antigravity-acp',
          'version': '9.9.9',
          'distribution': {
            'binary': {
              'test-os': {
                'archive': 'https://example.test/agy.zip',
                'sha256': sha,
                'cmd': './agy_acp_server.par',
                'args': ['--uid='],
              },
            },
          },
        },
      ],
    });
  },
  downloadTo: (final uri, final dest) async {
    expect(uri.toString(), 'https://example.test/agy.zip');
    dest.writeAsBytesSync(zipBytes);
  },
);
