// ignore_for_file: avoid_print

/// Verifies the sibling checkouts this workspace's `path:` dependencies need.
///
/// The lockfile pins hosted packages by hash but cannot pin sibling `../`
/// checkouts, so a clean-checkout build depends on these roots being present.
/// This tool makes that dependency visible and records each root's HEAD.
/// Read-only: it never changes the tree.
library;

import 'dart:io';

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final pubspec = File('${root.path}/pubspec.yaml');
  if (!pubspec.existsSync()) {
    stderr.writeln('run from the last_answer workspace root');
    exit(2);
  }
  final siblings = <String>{};
  final re = RegExp(r'^\s+path:\s+(\.\./\S+)');
  for (final line in pubspec.readAsLinesSync()) {
    final match = re.firstMatch(line);
    if (match == null) continue;
    final relative = match.group(1)!;
    // Group by the first real directory after any leading `../` segments,
    // not by a fixed number of segments: `../../../mcp/...` is three levels
    // up, while `../dart_flutter_packages/...` is one.
    final parts = relative.split('/');
    var i = 0;
    while (i < parts.length && parts[i] == '..') {
      i++;
    }
    if (i >= parts.length) continue;
    final rootRelative = <String>[...parts.sublist(0, i), parts[i]].join('/');
    siblings.add(
      Uri.file('${root.path}/$rootRelative').normalizePath().toFilePath(),
    );
  }
  var missing = 0;
  final sorted = siblings.toList()..sort();
  for (final path in sorted) {
    final dir = Directory(path);
    if (!dir.existsSync()) {
      stdout.writeln('MISSING $path');
      missing++;
      continue;
    }
    String head = 'unknown';
    final git = await Process.run('git', ['rev-parse', 'HEAD'], workingDirectory: path);
    if (git.exitCode == 0) head = (git.stdout as String).trim();
    stdout.writeln('OK $path @ ${head.substring(0, head.length > 12 ? 12 : head.length)}');
  }
  stdout.writeln('${sorted.length - missing}/${sorted.length} sibling roots present');
  if (missing > 0) exit(1);
}
