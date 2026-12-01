import 'package:lastanswer/data_agents/permissions/scoped_permission_rule_store_persisted.dart';

final class PermissionRuleStoreHolder {
  PermissionRuleStoreHolder._(this.store);

  static PermissionRuleStoreHolder? _instance;

  static PermissionRuleStoreHolder get instance {
    final existing = _instance;
    if (existing == null) {
      throw StateError('PermissionRuleStoreHolder not initialized; call ensure()');
    }
    return existing;
  }

  static bool get isInitialized => _instance != null;

  static Future<PermissionRuleStoreHolder> ensure() async {
    final existing = _instance;
    if (existing != null) return existing;
    final persisted = await PersistedScopedPermissionRuleStore.create();
    await persisted.load();
    final holder = PermissionRuleStoreHolder._(persisted);
    _instance = holder;
    return holder;
  }

  static Future<PermissionRuleStoreHolder> forTest(String filePath) async {
    final persisted = PersistedScopedPermissionRuleStore(filePath: filePath);
    await persisted.load();
    return PermissionRuleStoreHolder._(persisted);
  }

  final PersistedScopedPermissionRuleStore store;

  static void resetForTest() => _instance = null;
}
