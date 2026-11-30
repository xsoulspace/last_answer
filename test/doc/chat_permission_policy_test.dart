import 'package:dart_acp_toolkit/dart_acp_toolkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:xsoulspace_permission_core/xsoulspace_permission_core.dart';

AcpPermissionRequest requestOf(final String kind) => AcpPermissionRequest(
  sessionId: 'session-1',
  toolCallId: 'tool-1',
  title: 'Run tests',
  kind: kind,
  details: 'dart test',
);

ScopedPermissionRule allowRule(
  final String id,
  final PermissionScope scope,
  final Set<PermissionKind> kinds,
) => ScopedPermissionRule(
  id: id,
  scope: scope,
  kinds: kinds,
  effect: PermissionRuleEffect.allow,
);

ScopedPermissionRule vetoRule(
  final String id,
  final PermissionScope scope,
  final Set<PermissionKind> kinds,
) => ScopedPermissionRule(
  id: id,
  scope: scope,
  kinds: kinds,
  effect: PermissionRuleEffect.deny,
  reason: 'human refused this class of request',
);

void main() {
  test('ask (the default) never auto-allows — deny-by-default', () {
    for (final kind in ['read', 'edit', 'move', 'execute', 'delete', 'other']) {
      expect(
        ChatPermissionPolicy.ask.autoAllows(requestOf(kind)),
        isFalse,
        reason: 'ask must surface buttons for $kind',
      );
    }
    expect(ChatPermissionPolicy.fromName(null), ChatPermissionPolicy.ask);
    expect(ChatPermissionPolicy.fromName('nonsense'), ChatPermissionPolicy.ask);
  });

  test('workspace edits auto-allows the working set, asks for the rest', () {
    const policy = ChatPermissionPolicy.workspaceEdits;
    expect(policy.autoAllows(requestOf('read')), isTrue);
    expect(policy.autoAllows(requestOf('edit')), isTrue);
    expect(policy.autoAllows(requestOf('move')), isTrue);
    expect(
      policy.autoAllows(requestOf('execute')),
      isFalse,
      reason: 'a command execution is not a workspace edit',
    );
    expect(policy.autoAllows(requestOf('delete')), isFalse);
    expect(policy.autoAllows(requestOf('other')), isFalse);
  });

  test('full access answers everything', () {
    const policy = ChatPermissionPolicy.fullAccess;
    for (final kind in ['read', 'edit', 'move', 'execute', 'delete', 'other']) {
      expect(policy.autoAllows(requestOf(kind)), isTrue);
    }
  });

  test('agent-mode preference maps onto advertised ids, else null', () {
    const claude = AcpSessionModes(
      currentModeId: 'default',
      available: [
        AcpSessionModeInfo(id: 'default', name: 'Always ask'),
        AcpSessionModeInfo(id: 'acceptEdits', name: 'Accept edits'),
        AcpSessionModeInfo(id: 'plan', name: 'Plan mode'),
        AcpSessionModeInfo(id: 'bypassPermissions', name: 'Bypass'),
      ],
    );
    expect(ChatPermissionPolicy.ask.preferredAgentModeId(claude), 'default');
    expect(
      ChatPermissionPolicy.workspaceEdits.preferredAgentModeId(claude),
      'acceptEdits',
    );
    expect(
      ChatPermissionPolicy.fullAccess.preferredAgentModeId(claude),
      'bypassPermissions',
    );

    // An agent without modes: the client-side policy is the only layer.
    const none = AcpSessionModes();
    expect(ChatPermissionPolicy.fullAccess.preferredAgentModeId(none), isNull);
  });

  test('decide speaks the shared contract: escalate, not a soft deny', () {
    expect(
      ChatPermissionPolicy.ask.decide(requestOf('read')),
      isA<PermissionEscalate>(),
    );
    expect(
      ChatPermissionPolicy.workspaceEdits.decide(requestOf('edit')),
      isA<PermissionAllow>(),
    );
    expect(
      ChatPermissionPolicy.workspaceEdits.decide(requestOf('execute')),
      isA<PermissionEscalate>(),
    );
  });

  test('core adaptation preserves identity and unknown wire kinds', () {
    final request = ChatPermissionPolicy.workspaceEdits.coreRequestOf(
      requestOf('teleport'),
    );
    // Unknown wire kinds coerce to other with the raw token preserved —
    // the closed vocabulary never lies about what it did not model.
    expect(request.kind, PermissionKind.other);
    expect(request.wireKind, 'teleport');
    expect(request.id, 'tool-1');
    expect(request.origin, 'acp-session:session-1');
    expect(request.details, 'dart test');
    // And the stance escalates what the vocabulary does not model.
    expect(
      ChatPermissionPolicy.workspaceEdits.decide(requestOf('teleport')),
      isA<PermissionEscalate>(),
    );
  });

  group('scoped rules (FirstMatchPolicy composition)', () {
    test('a scoped allow auto-answers only inside its own prefix', () {
      final rules = ScopedPermissionRuleStore()
        ..put(
          allowRule(
            'edits:project-a',
            PermissionScope.project('project-a'),
            const {PermissionKind.edit, PermissionKind.move},
          ),
        );
      const stance = ChatPermissionPolicy.ask;
      final projectA = PermissionScope.project('project-a');
      final projectB = PermissionScope.project('project-b');

      // At the covered project, an edit is a final allow → auto-answered.
      expect(
        stance.autoAllows(
          requestOf('edit'),
          scopedRules: rules,
          scope: projectA,
        ),
        isTrue,
      );
      expect(
        stance.decide(requestOf('move'), scopedRules: rules, scope: projectA),
        isA<PermissionAllow>(),
      );
      // Same kind, sibling project: not covered → still a prompt.
      expect(
        stance.autoAllows(
          requestOf('edit'),
          scopedRules: rules,
          scope: projectB,
        ),
        isFalse,
      );
      // A child scope (channel/task) inherits the project allow.
      final child = PermissionScope.channel('project-a', 'room-1');
      expect(
        stance.autoAllows(requestOf('edit'), scopedRules: rules, scope: child),
        isTrue,
      );
      // A different kind at the same project is NOT granted.
      expect(
        stance.autoAllows(
          requestOf('execute'),
          scopedRules: rules,
          scope: projectA,
        ),
        isFalse,
      );
    });

    test('a veto wins over fullAccess and revocation restores the allow', () {
      final rules = ScopedPermissionRuleStore();
      const stance = ChatPermissionPolicy.fullAccess;
      final scope = PermissionScope.task('project-a', 'room-1', 'task-42');
      final request = requestOf('execute');

      // Without the veto, full access auto-answers the execute.
      expect(
        stance.autoAllows(request, scopedRules: rules, scope: scope),
        isTrue,
      );

      // A task-level veto is a final DENY: it dominates the stance allow,
      // so the request is NOT auto-answered and still surfaces the UI.
      rules.veto(vetoRule(
        'veto:task-42:execute',
        scope,
        const {PermissionKind.execute},
      ));
      expect(
        stance.decide(request, scopedRules: rules, scope: scope),
        isA<PermissionDeny>(),
      );
      expect(
        stance.autoAllows(request, scopedRules: rules, scope: scope),
        isFalse,
        reason: 'a veto must never be auto-allowed',
      );

      // Revoking the veto uncovers the stance allow again.
      expect(rules.revoke('veto:task-42:execute'), isTrue);
      expect(
        stance.autoAllows(request, scopedRules: rules, scope: scope),
        isTrue,
      );
    });

    test('an unscoped request is not covered by a project rule', () {
      final rules = ScopedPermissionRuleStore()
        ..put(
          allowRule(
            'edits:project-a',
            PermissionScope.project('project-a'),
            const {PermissionKind.edit},
          ),
        );
      // No scope supplied → global: a project rule must not match it.
      final decision = ChatPermissionPolicy.ask.decide(
        requestOf('edit'),
        scopedRules: rules,
      );
      expect(decision, isA<PermissionEscalate>());
      expect(
        ChatPermissionPolicy.ask.autoAllows(
          requestOf('edit'),
          scopedRules: rules,
        ),
        isFalse,
      );
      // A child field without a project is normalized to global too —
      // no hidden wildcard across projects.
      expect(PermissionScope(channel: 'room-1'), PermissionScope.global);
    });

    test('revoking a scoped allow returns the request to the prompt', () {
      final rules = ScopedPermissionRuleStore()
        ..put(
          allowRule(
            'read:project-a',
            PermissionScope.project('project-a'),
            const {PermissionKind.read},
          ),
        );
      const stance = ChatPermissionPolicy.ask;
      final scope = PermissionScope.project('project-a');

      expect(
        stance.autoAllows(requestOf('read'), scopedRules: rules, scope: scope),
        isTrue,
      );
      expect(rules.revoke('read:project-a'), isTrue);
      expect(
        stance.decide(requestOf('read'), scopedRules: rules, scope: scope),
        isA<PermissionEscalate>(),
      );
      expect(
        stance.autoAllows(requestOf('read'), scopedRules: rules, scope: scope),
        isFalse,
      );
    });

    test('no blanket allow-all: empty store and narrow grants stay narrow', () {
      final empty = ScopedPermissionRuleStore();
      for (final kind in [
        'read',
        'edit',
        'move',
        'execute',
        'delete',
        'other',
      ]) {
        expect(
          ChatPermissionPolicy.ask.autoAllows(
            requestOf(kind),
            scopedRules: empty,
          ),
          isFalse,
          reason: 'ask must not invent an allow for $kind',
        );
      }
      // A scoped edit grant does not turn workspaceEdits into YOLO:
      // execute/delete/other still escalate even at a covered project.
      final rules = ScopedPermissionRuleStore()
        ..put(
          allowRule(
            'edits:project-a',
            PermissionScope.project('project-a'),
            const {PermissionKind.edit},
          ),
        );
      final scope = PermissionScope.project('project-a');
      for (final kind in ['execute', 'delete', 'other']) {
        expect(
          ChatPermissionPolicy.workspaceEdits.autoAllows(
            requestOf(kind),
            scopedRules: rules,
            scope: scope,
          ),
          isFalse,
          reason: 'scoped rules add an allow, never a blanket one ($kind)',
        );
      }
    });

    test('coreRequestOf carries the supplied scope, default global', () {
      final core = ChatPermissionPolicy.ask.coreRequestOf(
        requestOf('edit'),
        scope: PermissionScope.task('project-a', 'room-1', 'task-42'),
      );
      expect(core.scope.project, 'project-a');
      expect(core.scope.channel, 'room-1');
      expect(core.scope.task, 'task-42');
      expect(
        ChatPermissionPolicy.ask.coreRequestOf(requestOf('edit')).scope,
        PermissionScope.global,
      );
    });
  });
}
