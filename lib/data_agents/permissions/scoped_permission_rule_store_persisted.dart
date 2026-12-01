import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:xsoulspace_permission_core/xsoulspace_permission_core.dart';

final class PersistedScopedPermissionRuleStore {
  PersistedScopedPermissionRuleStore({
    required this.filePath,
    ScopedPermissionRuleStore? store,
  }) : store = store ?? ScopedPermissionRuleStore();

  static Future<PersistedScopedPermissionRuleStore> create({
    String documentName = 'scoped_permission_rules.json',
  }) async {
    final support = await getApplicationSupportDirectory();
    return PersistedScopedPermissionRuleStore(
      filePath: '${support.path}${Platform.pathSeparator}$documentName',
    );
  }

  final String filePath;
  final ScopedPermissionRuleStore store;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final file = File(filePath);
    if (!file.existsSync()) return;
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final rules = decoded['rules'];
      if (rules is! List) return;
      for (final entry in rules) {
        if (entry is! Map) continue;
        final rule = _ruleFromJson(Map<String, dynamic>.from(entry));
        if (rule != null) store.put(rule);
      }
    } on Object {
      // Corrupt store: keep empty, never crash the app.
    }
  }

  Future<void> save() async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    final temporary = await file.parent.createTemp('.perm-persist-');
    try {
      final staged = File('${temporary.path}/document.json');
      final payload = jsonEncode({
        'version': 1,
        'rules': [for (final r in store.rules) _ruleToJson(r)],
      });
      await staged.writeAsString(payload, flush: true);
      if (file.existsSync()) {
        await file.delete();
      }
      await staged.rename(filePath);
    } finally {
      try {
        await temporary.delete(recursive: true);
      } on Object {
        // Best effort.
      }
    }
  }

  void put(ScopedPermissionRule rule) {
    store.put(rule);
    unawaited(save());
  }

  void veto(ScopedPermissionRule rule) {
    store.veto(rule);
    unawaited(save());
  }

  bool revoke(String ruleId) {
    final removed = store.revoke(ruleId);
    if (removed) unawaited(save());
    return removed;
  }

  static Map<String, dynamic> _ruleToJson(ScopedPermissionRule r) => {
    'id': r.id,
    'scope': {
      'project': r.scope.project,
      'channel': r.scope.channel,
      'task': r.scope.task,
    },
    'kinds': [for (final k in r.kinds) k.wireName],
    'effect': r.effect.name,
    'allowScope': r.allowScope.name,
    if (r.reason != null) 'reason': r.reason,
  };

  static ScopedPermissionRule? _ruleFromJson(Map<String, dynamic> json) {
    try {
      final id = json['id'] as String?;
      if (id == null || id.isEmpty) return null;
      final scopeJson = json['scope'];
      final scope = scopeJson is Map
          ? PermissionScope(
              project: scopeJson['project'] as String?,
              channel: scopeJson['channel'] as String?,
              task: scopeJson['task'] as String?,
            )
          : PermissionScope.global;
      final kindsRaw = json['kinds'];
      final kinds = <PermissionKind>{};
      if (kindsRaw is List) {
        for (final k in kindsRaw) {
          if (k is String) {
            final parsed = PermissionKind.tryParse(k);
            if (parsed != null) kinds.add(parsed);
          }
        }
      }
      final effectName = json['effect'] as String?;
      final effect = PermissionRuleEffect.values.firstWhere(
        (e) => e.name == effectName,
        orElse: () => PermissionRuleEffect.allow,
      );
      final allowScopeName = json['allowScope'] as String?;
      final allowScope = PermissionGrantScope.values.firstWhere(
        (s) => s.name == allowScopeName,
        orElse: () => PermissionGrantScope.session,
      );
      return ScopedPermissionRule(
        id: id,
        scope: scope,
        kinds: kinds,
        effect: effect,
        allowScope: allowScope,
        reason: json['reason'] as String?,
      );
    } on Object {
      return null;
    }
  }
}
