/// Phase 1d — the status edge (docs/design/
/// shell-redesign-rail-views-tabs-2026-11-05.md §2.1, DESIGN §30): ONE
/// honest line at the window bottom — mesh · backend · daemon ·
/// attention — the operator's ambient awareness and the landing
/// surface's seed. Every segment is source-honest (the doctor truth,
/// the discovered palette, the session registry) and clickable into the
/// surface that owns the fact: backend → Models tab, attention → the
/// landing inbox, a dead daemon → the ONE-click arm (G2: the arm
/// converges the resident daemon through the supervised
/// `startSupervisedWorld` seam — the daemon owns the executor since
/// harness ADR 0156), and queue health → the Work surface.
library;

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ecs_world/creature_mark.dart';
import 'package:lastanswer/ecs_world/creatures.dart';
import 'package:lastanswer/ui_models/models_view.dart' show executorFactLabel;
import 'package:lastanswer/ui_settings/features/storage_backends_state.dart';
import 'package:lastanswer/ui_shell/shell_theme.dart';

/// The edge's height — one compact line, quieter than a tab strip.
const double kStatusEdgeHeight = 26;

/// The color of a palette-health status word (the one mapping the shell
/// uses: edge dot, Models rows, inbox chips).
Color healthColor(final LaPalette palette, final String status) =>
    switch (status) {
      'ok' => palette.accent,
      'failed' => palette.danger,
      'not_downloaded' || 'downloading' || 'loading' => palette.caution,
      _ => palette.inkQuiet,
    };

/// One health dot: a 7px disc, the status word's color.
final class HealthDot extends StatelessWidget {
  const HealthDot({required this.status, this.size = 7, super.key});

  final String status;
  final double size;

  @override
  Widget build(final BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: healthColor(context.la, status),
      shape: BoxShape.circle,
    ),
  );
}

/// The window-bottom status line.
final class StatusEdge extends StatelessWidget {
  const StatusEdge({
    required this.world,
    required this.onOpenModels,
    required this.onOpenInbox,
    this.onOpenWork,
    super.key,
  });

  final WorldStateService world;

  /// Opens the Models surface as a tab of the active view (the backend
  /// segment's click).
  final VoidCallback onOpenModels;

  /// Shows the Conversations view whose landing state is the inbox (the
  /// attention segment's click).
  final VoidCallback onOpenInbox;

  /// Opens the Work surface (the queue segment's click). Null leaves the
  /// segment informational.
  final VoidCallback? onOpenWork;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    final style = context.laUi.micro.copyWith(color: la.inkMuted);
    final backends = context.read<StorageBackendsNotifier?>();
    return Container(
      key: const ValueKey('shell.statusEdge'),
      height: kStatusEdgeHeight,
      decoration: BoxDecoration(
        color: la.surface,
        border: Border(top: BorderSide(color: context.shellHairline)),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          world,
          if (backends is Listenable) backends,
        ]),
        builder: (final context, final _) => DefaultTextStyle.merge(
          style: style,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            // ONE honest line — and it DEGRADES honestly (the owner's
            // half-screen desktop is a first-class width): the world
            // and backend segments ellipsize before anything drops;
            // the chosen-rung segment hides below [560]; the ambient
            // mesh segment and the queue health segment below [720];
            // the attention segment keeps its natural width (a waiting
            // human decision is the loudest fact the edge carries) and
            // compacts below [560].
            child: LayoutBuilder(
              builder: (final context, final constraints) {
                final showAmbient = constraints.maxWidth >= 720;
                final showMesh = showAmbient;
                final showVia =
                    constraints.maxWidth >= 560 && world.selectedRungId != null;
                return Row(
                  children: [
                    if (_worldSegmentVisible(world)) ...[
                      Flexible(
                        child: _WorldSegment(
                          world: world,
                          onOpenModels: onOpenModels,
                        ),
                      ),
                      _SegmentDivider(),
                    ],
                    Flexible(
                      child: _BackendSegment(
                        world: world,
                        onOpenModels: onOpenModels,
                      ),
                    ),
                    // Harness ADR 0156 §6 — queue health rides the edge
                    // while there is any (a resting queue says nothing),
                    // on the wide layout only: it yields its label before
                    // the daemon's arm button ever shrinks.
                    if (showAmbient)
                      Flexible(
                        child: _QueueSegment(world: world, onTap: onOpenWork),
                      ),
                    if (showMesh) ...[
                      _SegmentDivider(),
                      _MeshSegment(backends: backends),
                    ],
                    const Spacer(),
                    if (showVia) ...[
                      Flexible(
                        child: _EdgeSegment(
                          keyName: 'edge.rung',
                          label: viaLabel(context, world.selectedRungId!),
                          onTap: onOpenModels,
                        ),
                      ),
                      _SegmentDivider(),
                    ],
                    // Flexible so a long named refusal in the world
                    // segment ellipsizes instead of starving the count.
                    Flexible(
                      child: _AttentionSegment(
                        world: world,
                        onOpenInbox: onOpenInbox,
                        compact: constraints.maxWidth < 560,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The chosen delegation rung's segment label.
  static String viaLabel(final BuildContext context, final String rung) =>
      context.l10n.statusEdgeVia(rung);
}

/// Whether the edge has anything HUMAN to say about agents. A resting
/// app with no queued work says nothing: the process is not a status the
/// reader asked for. Only a live/starting/failed helper or work that
/// actually waits puts a segment here.
bool _worldSegmentVisible(final WorldStateService world) =>
    world.daemonLive ||
    world.armState != WorldArmState.idle ||
    world.agentsUnsupported ||
    world.queueHealth.queued > 0 ||
    world.agentsWaitReason != null;

/// The agents segment: only human state — ready, starting, failed, or
/// off-because-work-waits. The process itself never appears as a chip.
final class _WorldSegment extends StatelessWidget {
  const _WorldSegment({required this.world, required this.onOpenModels});

  final WorldStateService world;
  final VoidCallback onOpenModels;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    final l10n = context.l10n;
    if (world.armState == WorldArmState.arming) {
      return _EdgeSegment(
        keyName: 'edge.world',
        dotColor: la.caution,
        label: l10n.statusEdgeWorldArming,
        spinner: true,
        onTap: onOpenModels,
      );
    }
    if (world.armState == WorldArmState.error) {
      return _EdgeSegment(
        keyName: 'edge.world',
        dotColor: la.danger,
        label: l10n.statusEdgeArmFailed(world.armError ?? 'retry'),
        onTap: onOpenModels,
      );
    }
    if (world.daemonLive) {
      return _EdgeSegment(
        keyName: 'edge.world',
        // 3d — the world creature: awake and calm while the helper
        // lives, asleep when it is off (DESIGN v2). The words carry
        // the state; the creature only keeps it company.
        leading: const CreatureMark(
          actorId: kWorldCreatureId,
          mood: CreatureMood.calm,
          size: 14,
        ),
        label: world.daemonBinaryStale == true
            ? l10n.statusEdgeWorldLiveStale
            : l10n.statusEdgeWorldLive,
        onTap: onOpenModels,
      );
    }
    if (world.agentsUnsupported) {
      return _EdgeSegment(
        keyName: 'edge.world',
        label: l10n.agentsUnavailableHere,
      );
    }
    // Off, and a real need waits: one context-only control to ask.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _EdgeSegment(
            keyName: 'edge.world',
            leading: const CreatureMark(
              actorId: kWorldCreatureId,
              mood: CreatureMood.asleep,
              size: 14,
            ),
            label: l10n.statusEdgeWorldDown,
            onTap: onOpenModels,
          ),
        ),
        const SizedBox(width: 4),
        _ArmButton(world: world),
      ],
    );
  }
}

/// The edge's context-only control: asks for agents when work waits.
/// `edge.arm` is kept as a widget-key alias for the agent UI contract.
final class _ArmButton extends StatelessWidget {
  const _ArmButton({required this.world});

  final WorldStateService world;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    return Semantics(
      button: true,
      label: 'edge.arm',
      hint: context.l10n.edgeArmWorld,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const ValueKey('edge.arm'),
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(world.requestAgents()),
          child: Container(
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: la.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: Text(
                context.l10n.statusEdgeArm,
                style: context.laUi.micro.copyWith(
                  fontWeight: FontWeight.w600,
                  color: la.accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The backend segment: the declared primary rung with its health dot —
/// the degraded primary is visible BEFORE the send (G3).
final class _BackendSegment extends StatelessWidget {
  const _BackendSegment({required this.world, required this.onOpenModels});

  final WorldStateService world;
  final VoidCallback onOpenModels;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final primary = world.primaryRung;
    if (primary == null) {
      return _EdgeSegment(
        keyName: 'edge.backend',
        label: world.paletteAbsence != null
            ? l10n.statusEdgePaletteRefused
            : l10n.statusEdgeNoPalette,
        onTap: onOpenModels,
      );
    }
    return _EdgeSegment(
      keyName: 'edge.backend',
      dotColor: healthColor(context.la, primary.healthStatus),
      label: l10n.statusEdgePrimary(primary.id),
      tooltip: [
        if (primary.model != null) '${primary.provider ?? ''}/${primary.model}',
        if (primary.health?.code != null) '${primary.health!.code}',
        if (primary.health?.detail != null) '${primary.health!.detail}',
      ].join(' · '),
      onTap: onOpenModels,
    );
  }
}

/// The queue segment (harness ADR 0156 §6): running, queued and
/// waiting-on-you counts while any of them is non-zero — the ambient
/// fact that work is moving, stuck or addressed to the human. The
/// executor's presence rides the tooltip (the Work screen states it);
/// a resting queue renders nothing at all.
final class _QueueSegment extends StatelessWidget {
  const _QueueSegment({required this.world, required this.onTap});

  final WorldStateService world;
  final VoidCallback? onTap;

  @override
  Widget build(final BuildContext context) {
    final health = world.queueHealth;
    if (health.quiet) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SegmentDivider(),
        // Flexible INSIDE this row: the label ellipsizes under a tight
        // edge instead of overflowing it (a non-flex child of a
        // min-sized row is measured unbounded).
        Flexible(
          child: _EdgeSegment(
            keyName: 'edge.queue',
            label: context.l10n.statusEdgeQueue(
              health.running,
              health.queued,
              health.waitingOnYou,
            ),
            tooltip: executorFactLabel(context.l10n, world.executor),
            onTap: onTap,
          ),
        ),
      ],
    );
  }
}

/// The mesh segment: the app's own mesh role (separate plane from the
/// harness world — both named, neither guessed).
final class _MeshSegment extends StatelessWidget {
  const _MeshSegment({required this.backends});

  final StorageBackendsNotifier? backends;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final role = backends?.meshRole;
    final connected = backends?.meshService?.isConnected ?? false;
    final label = switch (role) {
      MeshRole.main => l10n.statusEdgeMeshMain,
      MeshRole.joined =>
        connected ? l10n.statusEdgeMeshJoined : l10n.statusEdgeMeshJoining,
      _ => l10n.statusEdgeMeshOff,
    };
    return _EdgeSegment(
      keyName: 'edge.mesh',
      dotColor: switch (role) {
        MeshRole.main => context.la.accent,
        MeshRole.joined => connected ? context.la.accent : context.la.caution,
        _ => context.la.inkQuiet,
      },
      label: label,
    );
  }
}

/// The attention segment: open permissions + running tasks (the inbox's
/// count). Danger-colored when a permission waits — a human decision is
/// the loudest fact the edge can carry.
final class _AttentionSegment extends StatelessWidget {
  const _AttentionSegment({
    required this.world,
    required this.onOpenInbox,
    this.compact = false,
  });

  final WorldStateService world;
  final VoidCallback onOpenInbox;

  /// Narrow windows keep the count-only label (the permissions split
  /// is the inbox's detail, not the edge's at that width).
  final bool compact;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final count = world.attentionCount;
    final waiting = world.permissions.isNotEmpty;
    return _EdgeSegment(
      keyName: 'edge.attention',
      dotColor: waiting
          ? context.la.danger
          : count > 0
          ? context.la.caution
          : null,
      label: waiting && !compact
          ? l10n.statusEdgeAttentionWaiting(
              world.permissions.length,
              world.runningTasks.length,
            )
          : l10n.statusEdgeAttention(count),
      onTap: onOpenInbox,
    );
  }
}

/// One edge segment: optional dot + label, optionally clickable. The
/// agent-facing identity is the inner [ValueKey] ([keyName]), never the
/// widget key.
final class _EdgeSegment extends StatelessWidget {
  const _EdgeSegment({
    required this.keyName,
    required this.label,
    this.leading,
    this.dotColor,
    this.tooltip,
    this.spinner = false,
    this.onTap,
  });

  final String keyName;
  final String label;

  /// 3d — an optional creature mark before the dot/label (the world
  /// segment's living state); the segment's contract key and Semantics
  /// stay exactly as they were.
  final Widget? leading;
  final Color? dotColor;
  final String? tooltip;
  final bool spinner;
  final VoidCallback? onTap;

  @override
  Widget build(final BuildContext context) {
    Widget segment = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading case final lead?) ...[lead, const SizedBox(width: 8)],
        if (spinner)
          LaSpinner(
            size: 9,
            strokeWidth: 1.5,
            color: dotColor ?? context.laUi.inkQuiet,
          )
        else if (dotColor case final color?)
          // Wave K: the edge's status dots are 6px with 8px gaps.
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        if (dotColor != null || spinner) const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      segment = LaTooltip(message: tooltip!, child: segment);
    }
    // Phase 2 — the agent/screen-reader contract: the Semantics name
    // IS the widget key; the human words ride the hint.
    segment = Semantics(
      button: onTap != null,
      label: keyName,
      hint: label,
      child: MouseRegion(
        cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          key: ValueKey(keyName),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: segment,
        ),
      ),
    );
    return segment;
  }
}

/// The quiet `·` between segments.
final class _SegmentDivider extends StatelessWidget {
  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Text('·', style: TextStyle(color: context.la.inkQuiet)),
  );
}
