// l10n key-parity gate: every translatable key declared in the English ARB
// must also exist in the Italian and Russian ARBs. The check is one-way —
// IT/RU may carry extra keys; only EN keys missing in a locale fail the gate.
//
// Run from the repo root: `fvm dart run tool/check_l10n_parity.dart`
// (plain `dart` works too: dart:convert only, no Flutter or package imports).
//
// Exit 0 = parity OK; 1 = at least one EN key missing from a locale.
import 'dart:convert';
import 'dart:io';

const _localeDir = 'packages/la_locale/lib/src/l10n';
const _reference = 'intl_en.arb';
const _locales = {'it': 'intl_it.arb', 'ru': 'intl_ru.arb'};

void main() {
  final reference = _translatableKeys('$_localeDir/$_reference');
  var failed = false;

  for (final entry in _locales.entries) {
    final locale = entry.key;
    final keys = _translatableKeys('$_localeDir/${entry.value}');
    final missing = reference.where((key) => !keys.contains(key)).toList()
      ..sort();
    if (missing.isEmpty) {
      stdout.writeln('l10n parity [$locale]: OK');
      continue;
    }
    failed = true;
    stderr.writeln(
      'l10n parity [$locale]: ${missing.length} EN key(s) missing:',
    );
    for (final key in missing) {
      stderr.writeln('  - $key');
    }
  }

  if (failed) {
    stderr.writeln(
      'l10n parity: FAILED — add the missing keys to the locale ARBs.',
    );
    exit(1);
  }
  stdout.writeln('l10n parity: OK (all EN keys present in it and ru)');
}

/// Translatable keys are ARB members whose key does not start with '@'
/// (the '@' entries are metadata: descriptions and placeholder types).
Set<String> _translatableKeys(final String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('l10n parity: missing ARB file $path');
    exit(1);
  }
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map<String, dynamic>) {
    stderr.writeln('l10n parity: $path is not a JSON object');
    exit(1);
  }
  return decoded.keys.where((key) => !key.startsWith('@')).toSet();
}
