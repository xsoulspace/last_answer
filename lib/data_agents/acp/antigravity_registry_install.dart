import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:lastanswer/data_agents/acp/antigravity_install_exception.dart';

export 'package:lastanswer/data_agents/acp/antigravity_install_exception.dart';

/// ACP registry id of the binary Zed installs for Google Antigravity.
const antigravityRegistryId = 'antigravity-acp';

/// Index Zed and JetBrains read for one-click agent installs.
const antigravityRegistryIndexUrl =
    'https://cdn.agentclientprotocol.com/registry/v1/latest/registry.json';

/// Auth method the registry server advertises for a personal Google account.
const antigravitySignInMethodId = 'oauth-personal';

/// One platform build inside the `antigravity-acp` registry entry.
final class AntigravityRegistryBinary {
  const AntigravityRegistryBinary({
    required this.version,
    required this.archiveUrl,
    required this.sha256,
    required this.commandRelative,
    required this.args,
  });

  final String version;
  final String archiveUrl;
  final String sha256;
  final String commandRelative;
  final List<String> args;
}

/// A checked extract ready to save as an agent server.
final class AntigravityInstalled {
  const AntigravityInstalled({
    required this.version,
    required this.command,
    required this.args,
  });

  final String version;
  final String command;
  final List<String> args;
}

/// `oauth-personal` when advertised, otherwise the first non-empty method.
String? preferredAcpAuthMethod(final Iterable<String> methodIds) {
  final ids = [
    for (final id in methodIds)
      if (id.trim().isNotEmpty) id.trim(),
  ];
  for (final id in ids) {
    if (id == antigravitySignInMethodId) return id;
  }
  return ids.isEmpty ? null : ids.first;
}

/// Registry platform key for this process (`darwin-aarch64`, …).
String acpRegistryPlatformKey() {
  switch (Abi.current()) {
    case Abi.macosArm64:
      return 'darwin-aarch64';
    case Abi.macosX64:
      return 'darwin-x86_64';
    case Abi.linuxX64:
      return 'linux-x86_64';
    case Abi.linuxArm64:
      return 'linux-aarch64';
    case Abi.windowsX64:
      return 'windows-x86_64';
    case Abi.windowsArm64:
      return 'windows-aarch64';
    default:
      throw AntigravityInstallException(
        'no Antigravity build for ${Abi.current()}',
      );
  }
}

/// Reads the `antigravity-acp` binary block for [platformKey].
AntigravityRegistryBinary parseAntigravityBinary(
  final String indexJson,
  final String platformKey,
) {
  final decoded = jsonDecode(indexJson);
  if (decoded is! Map) {
    throw AntigravityInstallException('registry index is not an object');
  }
  final agents = decoded['agents'];
  if (agents is! List) {
    throw AntigravityInstallException('registry index has no agents');
  }
  Map<Object?, Object?>? agent;
  for (final entry in agents) {
    if (entry is Map && entry['id'] == antigravityRegistryId) {
      agent = entry;
      break;
    }
  }
  if (agent == null) {
    throw AntigravityInstallException(
      '$antigravityRegistryId is not in the registry',
    );
  }
  final version = agent['version'];
  final distribution = agent['distribution'];
  if (version is! String || version.isEmpty || distribution is! Map) {
    throw AntigravityInstallException('registry entry is missing a binary');
  }
  final binaries = distribution['binary'];
  if (binaries is! Map) {
    throw AntigravityInstallException('registry entry has no binary map');
  }
  final platform = binaries[platformKey];
  if (platform is! Map) {
    throw AntigravityInstallException('no Antigravity build for $platformKey');
  }
  final archiveUrl = platform['archive'];
  final sha = platform['sha256'];
  final command = platform['cmd'];
  if (archiveUrl is! String ||
      sha is! String ||
      command is! String ||
      archiveUrl.isEmpty ||
      sha.isEmpty ||
      command.isEmpty) {
    throw AntigravityInstallException(
      'registry build for $platformKey is incomplete',
    );
  }
  final rawArgs = platform['args'];
  final args = <String>[
    if (rawArgs is List)
      for (final arg in rawArgs)
        if (arg is String) arg,
  ];
  return AntigravityRegistryBinary(
    version: version,
    archiveUrl: archiveUrl,
    sha256: sha.toLowerCase(),
    commandRelative: command,
    args: args,
  );
}

/// Downloads the registry zip, checks sha256, and extracts the server binary.
///
/// [fetchText] and [downloadTo] are the test seams. The default talks to
/// the network only when the user presses Install.
final class AntigravityRegistryInstaller {
  AntigravityRegistryInstaller({
    this.platformKey = acpRegistryPlatformKey,
    this.fetchText,
    this.downloadTo,
  });

  final String Function() platformKey;
  final Future<String> Function(Uri uri)? fetchText;
  final Future<void> Function(Uri uri, File dest)? downloadTo;

  Future<AntigravityInstalled> install({required Directory cacheRoot}) async {
    final index = await (fetchText ?? _fetchText)(
      Uri.parse(antigravityRegistryIndexUrl),
    );
    final binary = parseAntigravityBinary(index, platformKey());
    final zip = File(
      '${Directory.systemTemp.path}/antigravity-${binary.version}.zip',
    );
    try {
      await (downloadTo ?? _downloadTo)(Uri.parse(binary.archiveUrl), zip);
      final actual = _sha256OfFile(zip);
      if (actual != binary.sha256) {
        throw AntigravityHashMismatch(expected: binary.sha256, actual: actual);
      }
      final versionDir = Directory(
        '${cacheRoot.path}/antigravity-acp/${binary.version}',
      );
      if (versionDir.existsSync()) versionDir.deleteSync(recursive: true);
      versionDir.createSync(recursive: true);
      _extractZip(zip, versionDir);
      final command = _resolveCommand(versionDir, binary.commandRelative);
      if (!Platform.isWindows) {
        final chmod = await Process.run('chmod', ['+x', command.path]);
        if (chmod.exitCode != 0) {
          throw AntigravityInstallException(
            'could not mark ${command.path} executable',
          );
        }
      }
      return AntigravityInstalled(
        version: binary.version,
        command: command.path,
        args: binary.args,
      );
    } finally {
      if (zip.existsSync()) zip.deleteSync();
    }
  }
}

Future<String> _fetchText(final Uri uri) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw AntigravityInstallException(
        'registry returned ${response.statusCode}',
      );
    }
    return await utf8.decodeStream(response);
  } finally {
    client.close(force: true);
  }
}

Future<void> _downloadTo(final Uri uri, final File dest) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw AntigravityInstallException(
        'download returned ${response.statusCode}',
      );
    }
    final sink = dest.openWrite();
    await response.pipe(sink).timeout(const Duration(minutes: 15));
  } finally {
    client.close(force: true);
  }
}

String _sha256OfFile(final File file) {
  final capture = _DigestCapture();
  final input = sha256.startChunkedConversion(capture);
  final opened = file.openSync();
  try {
    while (true) {
      final chunk = opened.readSync(64 * 1024);
      if (chunk.isEmpty) break;
      input.add(chunk);
    }
  } finally {
    opened.closeSync();
  }
  input.close();
  final digest = capture.value;
  if (digest == null) {
    throw AntigravityInstallException('downloaded archive is empty');
  }
  return digest.toString();
}

void _extractZip(final File zip, final Directory root) {
  final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
  for (final entry in archive.files) {
    if (!entry.isFile) continue;
    final name = entry.name.replaceAll(RegExp(r'\\'), '/');
    if (name.startsWith('/') || name.split('/').contains('..')) {
      throw AntigravityInstallException('archive entry refused: $name');
    }
    final out = File('${root.path}/$name');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(entry.content);
  }
}

File _resolveCommand(final Directory root, final String commandRelative) {
  final relative = commandRelative.replaceFirst(RegExp(r'^\./'), '');
  final direct = File('${root.path}/$relative');
  if (direct.existsSync()) return direct;
  final base = relative.split('/').last;
  for (final entity in root.listSync(recursive: true)) {
    if (entity is File && entity.uri.pathSegments.last == base) return entity;
  }
  throw AntigravityInstallException('archive has no $relative');
}

final class _DigestCapture implements Sink<Digest> {
  Digest? value;

  @override
  void add(final Digest data) => value = data;

  @override
  void close() {}
}
