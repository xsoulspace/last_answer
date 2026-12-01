import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/permissions/scoped_permission_rule_store_persisted.dart';
import 'package:xsoulspace_permission_core/xsoulspace_permission_core.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('perm_store_');
  });
  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('round-trips rules through disk', () async {
    final path = '${tmp.path}/rules.json';
    final store = PersistedScopedPermissionRuleStore(filePath: path);
    await store.load();
    store.put(ScopedPermissionRule(
      id: 'r1',
      scope: PermissionScope.project('p1'),
      kinds: {PermissionKind.execute},
      effect: PermissionRuleEffect.allow,
      allowScope: PermissionGrantScope.always,
    ));
    store.veto(ScopedPermissionRule(
      id: 'v1',
      scope: PermissionScope.project('p1'),
      kinds: {PermissionKind.delete},
      effect: PermissionRuleEffect.deny,
      reason: 'no deletes',
    ));
    // Allow the async save to settle.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final reloaded = PersistedScopedPermissionRuleStore(filePath: path);
    await reloaded.load();
    expect(reloaded.store.rules.length, 2);
    final ids = reloaded.store.rules.map((r) => r.id).toSet();
    expect(ids, containsAll(['r1', 'v1']));
    // Veto dominates.
    final decision = reloaded.store.decide(PermissionRequest(
      id: 'x',
      title: 't',
      kind: PermissionKind.delete,
      scope: PermissionScope.project('p1'),
    ));
    expect(decision, isA<PermissionDeny>());
  });

  test('revoke removes and persists', () async {
    final path = '${tmp.path}/rules2.json';
    final store = PersistedScopedPermissionRuleStore(filePath: path);
    await store.load();
    store.put(ScopedPermissionRule(
      id: 'r2',
      scope: PermissionScope.global,
      kinds: {PermissionKind.read},
      effect: PermissionRuleEffect.allow,
    ));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(store.revoke('r2'), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final reloaded = PersistedScopedPermissionRuleStore(filePath: path);
    await reloaded.load();
    expect(reloaded.store.rules, isEmpty);
  });

  test('corrupt file degrades to empty store', () async {
    final path = '${tmp.path}/bad.json';
    await File(path).writeAsString('{not json');
    final store = PersistedScopedPermissionRuleStore(filePath: path);
    await store.load();
    expect(store.store.rules, isEmpty);
  });

  test('missing file loads empty', () async {
    final path = '${tmp.path}/nope.json';
    final store = PersistedScopedPermissionRuleStore(filePath: path);
    await store.load();
    expect(store.store.rules, isEmpty);
  });
}
