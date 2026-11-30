/// The ACP bridge's smart-policy gate: a final scoped/stance allow answers
/// the round-trip without a consent card; a veto or an undecided request
/// still renders the reject-first card. Hermetic (scripted transport, no
/// agent process, no realm world) — this pins the wiring, not the policy
/// algebra (see test/doc/chat_permission_policy_test.dart for that).
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart'
    show AcpPromptUpdate, ChatPermissionPolicy;
import 'package:lastanswer/data_agents/acp/acp_actor_bridge.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_registry.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_transport.dart';
import 'package:xsoulspace_permission_core/xsoulspace_permission_core.dart';

final class _GateTransport implements AcpBridgeTransport {
  final StreamController<AcpBridgePermissionRequest> _permissions =
      StreamController<AcpBridgePermissionRequest>.broadcast();

  void emit(final AcpBridgePermissionRequest request) =>
      _permissions.add(request);

  @override
  Stream<AcpBridgePermissionRequest> get permissionRequests =>
      _permissions.stream;

  @override
  List<AcpBridgePermissionRequest> get pendingPermissions => const [];

  @override
  Future<void> start() async {}

  @override
  Future<String> newSession(final String workingDirectory) async => 'session';

  @override
  Future<String> resume(
    final String sessionId, {
    required final String workingDirectory,
  }) async => sessionId;

  @override
  Stream<AcpPromptUpdate> send(
    final String prompt, {
    required final String sessionId,
  }) => const Stream<AcpPromptUpdate>.empty();

  @override
  Future<void> stop() => _permissions.close();
}

AcpBridgePermissionRequest requestOf(
  final String kind,
  final void Function(bool) onAnswer,
) => AcpBridgePermissionRequest(
  title: 'bridged agent wants to $kind',
  kind: kind,
  details: '@@ -1 +1 @@',
  onAnswer: (final allow) {
    onAnswer(allow);
    return Future<void>.value();
  },
);

void main() {
  setUp(() {
    AcpBridgeRegistry.permissions.value = const [];
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 10));

  test('scoped allow auto-answers: no consent card, request allowed', () async {
    final transport = _GateTransport();
    final rules = ScopedPermissionRuleStore()
      ..put(
        ScopedPermissionRule(
          id: 'edits:project-a',
          scope: PermissionScope.project('project-a'),
          kinds: const {PermissionKind.edit},
          effect: PermissionRuleEffect.allow,
        ),
      );
    final outcomes = <bool>[];
    final bridge = AcpActorBridge(
      actorId: 'gate-allow',
      agentId: 'fake',
      workingDirectory: '/workspace/project-a',
      transport: transport,
      hostDriven: true,
      // ask is the default stance: the scoped rule supplies the allow.
      scopedPermissionRules: rules,
      permissionScope: PermissionScope.project('project-a'),
    );
    addTearDown(bridge.stop);
    bridge.arm();

    transport.emit(requestOf('edit', outcomes.add));
    await settle();

    expect(outcomes, <bool>[true]);
    expect(AcpBridgeRegistry.permissions.value, isEmpty);
  });

  test('veto surfaces the reject-first card; answer rejects', () async {
    final transport = _GateTransport();
    final rules = ScopedPermissionRuleStore()
      ..veto(
        ScopedPermissionRule(
          id: 'veto:execute',
          scope: PermissionScope.project('project-a'),
          kinds: const {PermissionKind.execute},
          effect: PermissionRuleEffect.deny,
          reason: 'no shell here',
        ),
      );
    final outcomes = <bool>[];
    final bridge = AcpActorBridge(
      actorId: 'gate-veto',
      agentId: 'fake',
      workingDirectory: '/workspace/project-a',
      transport: transport,
      hostDriven: true,
      // Even full access cannot auto-answer a human veto.
      permissionPolicy: ChatPermissionPolicy.fullAccess,
      scopedPermissionRules: rules,
      permissionScope: PermissionScope.project('project-a'),
    );
    addTearDown(bridge.stop);
    bridge.arm();

    transport.emit(requestOf('execute', outcomes.add));
    await settle();

    expect(outcomes, isEmpty, reason: 'a veto is never auto-allowed');
    final rows = AcpBridgeRegistry.permissions.value;
    expect(rows, hasLength(1));
    expect(rows.single.kind, 'execute');

    await rows.single.answer(false);
    expect(outcomes, <bool>[false]);
  });

  test('scope derives from the workspace path when none is injected', () async {
    final transport = _GateTransport();
    final rules = ScopedPermissionRuleStore()
      ..put(
        ScopedPermissionRule(
          id: 'edits:project-a',
          scope: PermissionScope.project('/workspace/project-a'),
          kinds: const {PermissionKind.edit},
          effect: PermissionRuleEffect.allow,
        ),
      );
    final outcomes = <bool>[];
    final bridge = AcpActorBridge(
      actorId: 'gate-derived',
      agentId: 'fake',
      workingDirectory: '/workspace/project-a',
      transport: transport,
      hostDriven: true,
      // No explicit scope: the project is derived from workingDirectory;
      // ask is the default stance.
      scopedPermissionRules: rules,
    );
    addTearDown(bridge.stop);
    bridge.arm();

    transport.emit(requestOf('edit', outcomes.add));
    await settle();

    expect(outcomes, <bool>[true]);
    expect(AcpBridgeRegistry.permissions.value, isEmpty);
  });
}
