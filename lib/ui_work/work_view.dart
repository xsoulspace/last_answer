/// Harness ADR 0154 / 0155 / 0156 and LA ADR 0040 — the ONE Work
/// screen, a view of the harness and nothing else.
///
/// The screen keeps no store of its own. Its rows are the harness's own
/// `task list` (read by `WorldStateService` as the device human — the
/// same call every seat makes), each row opens the item's own tab
/// (`work:<itemId>`, the one detail), and every button is a verb an
/// actor can call. The board's four columns are DERIVED from an item's
/// status and its live attempts, never hand-placed:
///
/// * **Open** — open work with no live attempt (a queued attempt names
///   on its item why it is not running);
/// * **In progress** — an attempt holds a lease;
/// * **Blocked** — the status says so, with its reason on the item;
/// * **Done** — verified, failed, superseded, achieved, abandoned.
///
/// One composer: an idea or a goal is created in-process and never
/// runs; a TASK RUNS BY DEFAULT — it is admitted through the shell's
/// seat lane, so an actor takes it under the resident daemon — and
/// "track only" is the exception. This module is a leaf: it never
/// imports the shell — the shell passes the routing and the seat lane
/// in.
library;

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_models/models_view.dart' show executorFactLabel;
import 'package:lastanswer/ui_work/work_format.dart';

final class WorkView extends StatefulWidget {
  const WorkView({
    required this.world,
    required this.onOpenItem,
    this.run,
    super.key,
  });

  /// The world's read model; null (a hermetic shell) renders the honest
  /// quiet note.
  final WorldStateService? world;

  /// Opens an item's tab with the item's id.
  final ValueChanged<String> onOpenItem;

  /// The shell's seat lane: admits a runnable task. Null means no seat
  /// serves this project — a task is then created "track only" and the
  /// composer says so.
  final WorkRun? run;

  @override
  State<WorkView> createState() => _WorkViewState();
}

/// Below this width the columns stack instead of scrolling sideways.
const double _stackBelow = 760;

class _WorkViewState extends State<WorkView> {
  /// Closed work shown beside the open columns.
  bool _showAll = false;

  /// The "needs me" preset: work addressed to the human, or blocked.
  bool _needsMe = false;

  /// The kind filter; null is every kind.
  String? _kind;

  /// The harness's last refusal to a create or an admission.
  Map<String, Object?>? _refusal;
  bool _busy = false;

  Future<void> _newItem() async {
    final world = widget.world;
    if (world == null || _busy) return;
    final draft = await showLaDialog<WorkDraft>(
      context: context,
      builder: (_) => _NewItemDialog(
        // A task runs by default only where a seat serves the project.
        canRun: widget.run != null,
      ),
    );
    if (draft == null || draft.body.trim().isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _refusal = null;
    });
    final Map<String, Object?> envelope;
    final run = widget.run;
    // Runnable means delegated (harness ADR 0156 §3): a task runs by
    // default, through the app's own seat; an idea or a goal never runs,
    // and a task with no seat is tracked, not run — said, not hidden.
    if (draft.kind == 'task' && run != null) {
      // A task that will ACTUALLY run is the first real need for acting
      // agents. The ask happens BEFORE admission: a "Not now" spawns
      // nothing and the view names why the work waits. Ideas, goals and
      // track-only tasks never reach this seam.
      final ready = await world.requestAgents();
      envelope = ready
          ? await _runThrough(run, draft)
          : <String, Object?>{
              'ok': false,
              'bounce': world.agentsWaitReason ?? 'agents_not_ready',
            };
    } else {
      envelope = await world.itemCreate(
        kind: draft.kind,
        task: draft.body,
        title: draft.title,
        definitionOfDone: draft.definitionOfDone,
      );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refusal = envelope['ok'] == true ? null : envelope;
    });
    // The new item opens in its own tab: the record is where the work
    // continues.
    final created = envelope['itemId'] ?? envelope['taskId'];
    if (envelope['ok'] == true && created is String) {
      widget.onOpenItem(created);
    }
  }

  /// The seat lane answers its own result type; the refusal is the
  /// world's own words, never a fabricated success.
  Future<Map<String, Object?>> _runThrough(
    final WorkRun run,
    final WorkDraft draft,
  ) async {
    final WorkAdmission admitted;
    try {
      admitted = await run(draft);
    } on Object catch (error) {
      return <String, Object?>{'ok': false, 'bounce': '$error'};
    }
    final itemId = admitted.itemId;
    return itemId == null
        ? <String, Object?>{'ok': false, 'bounce': '${admitted.refusal}'}
        : <String, Object?>{'ok': true, 'itemId': itemId, 'taskId': itemId};
  }

  @override
  Widget build(final BuildContext context) {
    final world = widget.world;
    if (world == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            context.l10n.boardsNoWorld,
            key: const ValueKey('work.empty'),
            style: context.laUi.micro.copyWith(color: context.la.inkMuted),
          ),
        ),
      );
    }
    final l10n = context.l10n;
    return Column(
      key: const ValueKey('work.view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: world,
                  builder: (final context, final _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _healthLine(context, world),
                        key: const ValueKey('work.health'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.laUi.micro.copyWith(
                          color: context.la.inkMuted,
                        ),
                      ),
                      if (_refusal case final refusal?)
                        Text(
                          envelopeRefusalLines(refusal),
                          key: const ValueKey('work.refusal'),
                          style: LaTokens.mono(10, context.la.danger),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              LaButton(
                key: const ValueKey('work.new'),
                label: l10n.workNewItem,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                onPressed: _busy ? null : () => unawaited(_newItem()),
              ),
            ],
          ),
        ),
        _filterRow(context, world),
        Expanded(
          child: LayoutBuilder(
            builder: (final context, final constraints) => _board(
              context,
              world,
              stack: constraints.maxWidth < _stackBelow,
            ),
          ),
        ),
      ],
    );
  }

  /// Queue health (ADR 0156 §6) and the executor's presence: the one
  /// line that says whether the work on this screen is moving.
  String _healthLine(
    final BuildContext context,
    final WorldStateService world,
  ) {
    final l10n = context.l10n;
    final health = world.queueHealth;
    final queue = l10n.workHealth(
      health.running,
      health.queued,
      health.waitingOnYou,
    );
    return '$queue · ${executorFactLabel(l10n, world.executor)}';
  }

  Widget _filterRow(final BuildContext context, final WorldStateService world) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _FilterPill(
            key: const ValueKey('work.filter.needsMe'),
            label: l10n.workFilterNeedsMe,
            selected: _needsMe,
            onTap: () => setState(() => _needsMe = !_needsMe),
          ),
          const SizedBox(width: 6),
          _FilterPill(
            key: const ValueKey('work.filter.open'),
            label: l10n.workFilterOpen,
            selected: !_showAll,
            onTap: () => setState(() => _showAll = false),
          ),
          _FilterPill(
            key: const ValueKey('work.filter.all'),
            label: l10n.workFilterAll,
            selected: _showAll,
            onTap: () => setState(() => _showAll = true),
          ),
          const SizedBox(width: 6),
          for (final kind in const <String?>[null, 'idea', 'goal', 'task'])
            _FilterPill(
              key: ValueKey('work.filter.kind.${kind ?? 'all'}'),
              label: kind == null
                  ? l10n.workFilterAll
                  : workKindLabel(l10n, kind),
              selected: _kind == kind,
              onTap: () => setState(() => _kind = kind),
            ),
        ],
      ),
    );
  }

  /// The board: the presets decide which rows, the columns decide where.
  Widget _board(
    final BuildContext context,
    final WorldStateService world, {
    required final bool stack,
  }) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: world,
      builder: (final context, final _) {
        final me = world.humanActorId;
        // "Needs me": addressed to the human, or blocked — the work
        // that waits on a decision rather than on an actor.
        bool needsMe(final WorkItemRow item) =>
            item.status == 'blocked' ||
            (me != null && item.addressees.contains(me));
        // The list's own order (open first, addressed to the caller
        // first, newest first) is kept inside every column.
        final items = <WorkItemRow>[
          for (final item in world.workItems)
            if ((_showAll || item.isOpen) &&
                (!_needsMe || needsMe(item)) &&
                (_kind == null || item.kind == _kind))
              item,
        ];
        final columns = <(WorkColumn, String)>[
          (WorkColumn.open, l10n.workColumnOpen),
          (WorkColumn.progress, l10n.workColumnProgress),
          (WorkColumn.blocked, l10n.workColumnBlocked),
          // Closed work leaves the board until it is asked for.
          if (_showAll) (WorkColumn.done, l10n.workColumnDone),
        ];
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.workEmpty,
                key: const ValueKey('work.empty'),
                style: context.laUi.micro.copyWith(color: context.la.inkMuted),
              ),
            ),
          );
        }
        final lanes = <Widget>[
          for (final (column, label) in columns)
            _ColumnLane(
              key: ValueKey('work.column.${column.name}'),
              column: column,
              label: label,
              items: [
                for (final item in items)
                  if (workColumnOf(item) == column) item,
              ],
              onTap: widget.onOpenItem,
            ),
        ];
        if (stack) {
          return ListView(
            key: const ValueKey('work.board'),
            padding: const EdgeInsets.only(bottom: 12),
            children: lanes,
          );
        }
        return SingleChildScrollView(
          key: const ValueKey('work.board'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < lanes.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                SizedBox(width: _laneWidth, child: lanes[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One lane's fixed width on a wide window (the board scrolls sideways
/// rather than squeezing a card unreadable).
const double _laneWidth = 264;

/// One column: its label with its count, then its cards.
final class _ColumnLane extends StatelessWidget {
  const _ColumnLane({
    required this.column,
    required this.label,
    required this.items,
    required this.onTap,
    super.key,
  });

  final WorkColumn column;
  final String label;
  final List<WorkItemRow> items;
  final ValueChanged<String> onTap;

  @override
  Widget build(final BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          '$label (${items.length})',
          key: ValueKey('work.columnLabel.${column.name}'),
          style: context.laUi.micro,
        ),
      ),
      for (final item in items) ...[
        _Card(item: item, onTap: () => onTap(item.itemId)),
        const SizedBox(height: 6),
      ],
    ],
  );
}

/// A scope pill: accent ink while it is the selected filter.
final class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    return LaPill(
      label: label,
      color: selected ? la.accent : la.inkMuted,
      background: selected ? la.accent.withValues(alpha: 0.12) : null,
      onTap: onTap,
    );
  }
}

/// One work item on the board: kind, headline (title or first line),
/// the status word with its reason, addressees and attempts. Opens the
/// item's tab.
final class _Card extends StatelessWidget {
  const _Card({required this.item, required this.onTap});

  final WorkItemRow item;
  final VoidCallback onTap;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final la = context.la;
    final attempts = item.attemptTotal;
    final meta = <String>[
      if (item.legacy) l10n.workLegacyRecord,
      if (attempts > 0) '$attempts attempt${attempts == 1 ? '' : 's'}',
      if (item.addressees.isNotEmpty) '→ ${item.addressees.join(', ')}',
      if (item.parentId case final String parent)
        '${l10n.workItemParent} $parent',
    ].join(' · ');
    return LaBox(
      key: ValueKey('work.row.${item.itemId}'),
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      border: BorderSide(
        color: item.isOpen ? la.rule : la.rule.withValues(alpha: 0.5),
      ),
      radius: BorderRadius.circular(4),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            workItemHeadline(item),
            key: ValueKey('work.item.${item.itemId}.headline'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: item.isOpen
                ? context.laUi.compact
                : context.laUi.compact.copyWith(color: la.inkQuiet),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LaPill(
                key: ValueKey('work.item.${item.itemId}.kind'),
                label: workKindLabel(l10n, item.kind),
                color: la.accent,
                background: la.accent.withValues(alpha: 0.12),
              ),
              Text(
                item.status,
                key: ValueKey('work.item.${item.itemId}.status'),
                style: LaTokens.mono(10, workStatusInk(context, item.status)),
              ),
            ],
          ),
          if (item.statusReason case final String reason when reason.isNotEmpty)
            Text(
              reason,
              key: ValueKey('work.item.${item.itemId}.reason'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: LaTokens.mono(9, la.inkMuted),
            ),
          if (meta.isNotEmpty)
            Text(
              meta,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: LaTokens.mono(9, la.inkQuiet),
            ),
        ],
      ),
    );
  }
}

/// The new-item sheet: a kind, a title, the work and what "done" means.
final class _NewItemDialog extends StatefulWidget {
  const _NewItemDialog({required this.canRun});

  /// Whether a seat serves this project, so a task can run.
  final bool canRun;

  @override
  State<_NewItemDialog> createState() => _NewItemDialogState();
}

final class _NewItemDialogState extends State<_NewItemDialog> {
  String _kind = 'task';

  /// The exception to "a task runs": create it and nobody runs it.
  bool _trackOnly = false;
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _definition = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _definition.dispose();
    super.dispose();
  }

  bool get _isTask => _kind == 'task';

  void _close() {
    Navigator.of(context).pop(
      WorkDraft(
        kind: _kind,
        title: _title.text.trim(),
        body: _body.text.trim(),
        definitionOfDone: _definition.text.trim(),
      ),
    );
  }

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final canCreate = _body.text.trim().isNotEmpty;
    // With no seat a task cannot run: it is tracked, and the sheet
    // says so instead of offering a lane that is not there.
    final mayTrackOnly = _isTask && widget.canRun;
    final tracking = _isTask && (!widget.canRun || _trackOnly);
    return LaDialog(
      key: const ValueKey('work.new.dialog'),
      titleText: l10n.workNewItem,
      width: 520,
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final kind in const <String>['idea', 'goal', 'task'])
                  LaButton(
                    key: ValueKey('work.new.kind.$kind'),
                    label: workKindLabel(l10n, kind),
                    variant: _kind == kind
                        ? LaButtonVariant.secondary
                        : LaButtonVariant.ghost,
                    size: LaButtonSize.sm,
                    onPressed: () => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            LaField(
              key: const ValueKey('work.new.title'),
              controller: _title,
              placeholder: l10n.workNewTitle,
            ),
            const SizedBox(height: 8),
            LaTextArea(
              key: const ValueKey('work.new.body'),
              controller: _body,
              minLines: 4,
              maxLines: 10,
              placeholder: l10n.workNewBody,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            LaField(
              key: const ValueKey('work.new.definitionOfDone'),
              controller: _definition,
              placeholder: l10n.workNewDefinition,
            ),
            if (mayTrackOnly) ...[
              const SizedBox(height: 10),
              LaButton(
                key: const ValueKey('work.new.trackOnly'),
                label: l10n.workNewTrackOnly,
                variant: _trackOnly
                    ? LaButtonVariant.secondary
                    : LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                onPressed: () => setState(() => _trackOnly = !_trackOnly),
              ),
            ],
            if (tracking) ...[
              const SizedBox(height: 8),
              Text(
                l10n.workNewTrackHint,
                key: const ValueKey('work.new.trackHint'),
                style: context.laUi.micro.copyWith(color: context.la.inkMuted),
              ),
            ] else if (_isTask) ...[
              const SizedBox(height: 8),
              Text(
                l10n.workNewRunHint,
                key: const ValueKey('work.new.runHint'),
                style: context.laUi.micro.copyWith(color: context.la.inkMuted),
              ),
            ],
          ],
        ),
      ),
      actions: [
        LaButton(
          key: const ValueKey('work.new.cancel'),
          label: l10n.modelsCancel,
          variant: LaButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        LaButton(
          key: const ValueKey('work.new.create'),
          label: l10n.workNewCreate,
          variant: LaButtonVariant.primary,
          onPressed: canCreate ? _close : null,
        ),
      ],
    );
  }
}
