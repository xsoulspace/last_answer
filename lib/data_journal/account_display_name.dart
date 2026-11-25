/// The person at this device, for the device-human profile only.
///
/// The mint name `Human` is a placeholder. A real account name replaces
/// it once. A name the roster already carries is left alone.
library;

import 'dart:io' show Platform, Process;

import 'package:flutter/foundation.dart';

/// Prefers [fullName] (macOS `id -F`), then the short account name.
/// Empty strings and the mint placeholder `Human` are skipped.
String? accountDisplayNameFrom({
  String? fullName,
  String? user,
  String? username,
}) {
  for (final raw in [fullName, user, username]) {
    final name = raw?.trim() ?? '';
    if (name.isEmpty || name == 'Human') continue;
    return name;
  }
  return null;
}

/// The OS account name, or null when this process should not look it up
/// (web, Flutter tests — hermetic fixtures keep the mint name).
Future<String?> readAccountDisplayName() async {
  if (kIsWeb) return null;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return null;
  String? full;
  try {
    if (Platform.isMacOS) {
      final result = await Process.run('id', ['-F']);
      if (result.exitCode == 0) full = '${result.stdout}';
    }
  } on Object {
    full = null;
  }
  return accountDisplayNameFrom(
    fullName: full,
    user: Platform.environment['USER'],
    username: Platform.environment['USERNAME'],
  );
}
