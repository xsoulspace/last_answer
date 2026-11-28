/// Harness ADR 0154 §6 and ADR 0156 §6–7 — ONE work item's surface: the
/// body of a `work:<itemId>` tab.
///
/// An item IS a thread of beats; this surface is that thread's record:
/// the item (kind, status and why it holds it, addressees, acceptance,
/// links), every attempt with its timeline and — for a queued attempt —
/// the named reason it is not running, and the conversation whole. The
/// seated human posts on it as the device human and moves it, through
/// the SAME in-process tool a seat uses (the read model's item verbs):
/// who may post, who may set which status and what a verdict closes is
/// the harness's law, never a copy here. A refusal is the harness's
/// envelope — code and recovery text verbatim.
///
/// Nothing here shortens stored text (harness ADR 0138 D5): a title, a
/// reason and every beat render whole. This module is a leaf: it reads
/// the world's read model and never imports the shell.
library;

import 'dart:convert';

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_models/models_view.dart' show executorFactLabel;
import 'package:lastanswer/ui_work/work_format.dart';

final class WorkItemSurface extends StatefulWidget {
  const WorkItemSurface({
    required this.world,
    required this.itemId,
    this.onTapItem,
    this.onTapActor,
    super.key,
  });

  /// The world's read model; null (a hermetic shell) renders the honest
  /// quiet note.
  final WorldStateService? world;

  /// The item this tab shows.
  final String itemId;

  /// Opens another item's tab (a link, a parent or a child).
  final ValueChanged<String>? onTapItem;

  /// Opens an actor's info tab (an addressee or an author tap).
  final ValueChanged<String>? onTapActor;

  @override
  State<WorkItemSurface> createState() => _WorkItemSurfaceState();
}

final class _WorkItemSurfaceState extends State<WorkItemSurface> {
  /// `task show`'s envelope — the exact record. Null until read, and
  /// null again when the harness refused to open the item.
  Map<String, Object?>? _show;

  /// Every beat of the item's thread, oldest first, verbatim.
  List<Map<String, Object?>> _beats = const <Map<String, Object?>>[];

  /// The harness's last refusal — to an act on this item, or to opening
  /// it: its envelope, rendered verbatim. The next success clears it.
  Map<String, Object?>? _refusal;

  bool _loading = false;
  bool _rerun = false;
  bool _busy = false;

  /// The world this state listens to: the journal watch notifies it.
  WorldStateService? _listened;

  /// The item row's last seen revision stamp. A notification re-reads
  /// the record only when THIS item moved — another item's write costs
  /// this tab nothing.
  String? _seenUpdatedAt;

  final TextEditingController _text = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _successor = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final world = widget.world ?? context.read<WorldStateService?>();
    if (identical(world, _listened)) return;
    _listened?.removeListener(_onWorldChanged);
    _listened = world;
    world?.addListener(_onWorldChanged);
    // The first read happens HERE, not in initState: a world resolved
    // from the tree is bound only once the context can read it, and an
    // item tab must show its record on its own — never wait for the
    // journal's next notification.
    unawaited(_load());
  }

  @override
  void didUpdateWidget(final WorkItemSurface old) {
    super.didUpdateWidget(old);
    if (old.itemId != widget.itemId || old.world != widget.world) {
      _show = null;
      _beats = const <Map<String, Object?>>[];
      _refusal = null;
      _seenUpdatedAt = null;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _listened?.removeListener(_onWorldChanged);
    _text.dispose();
    _reason.dispose();
    _note.dispose();
    _successor.dispose();
    super.dispose();
  }

  void _onWorldChanged() {
    final itemId = widget.itemId;
    for (final row in _listened?.workItems ?? const <WorkItemRow>[]) {
      if (row.itemId != itemId) continue;
      // This item did not move: the open record is still the truth.
      if (row.updatedAt == _seenUpdatedAt) return;
      break;
    }
    unawaited(_load());
  }

  /// One read pass: `task show` (the exact record) and the thread's
  /// whole beat list. Coalesced — a burst of notifications is one
  /// re-read — and never overlapping.
  Future<void> _load() async {
    if (_loading) {
      _rerun = true;
      return;
    }
    _loading = true;
    try {
      do {
        _rerun = false;
        final world = _listened;
        if (world == null) continue;
        Map<String, Object?> show;
        List<Map<String, Object?>> beats;
        try {
          show = await world.itemShow(widget.itemId);
          final threadId = show['threadId'];
          beats = threadId is String
              ? await world.itemBeats(threadId)
              : const <Map<String, Object?>>[];
        } on Object catch (error) {
          // A transport surprise is a named outcome, never an exception
          // in the surface.
          show = <String, Object?>{'ok': false, 'bounce': '$error'};
          beats = const <Map<String, Object?>>[];
        }
        if (!mounted) return;
        setState(() {
          final opened = show['ok'] == true;
          _show = opened ? show : null;
          _beats = beats;
          _refusal = opened ? null : show;
          for (final row in world.workItems) {
            if (row.itemId == widget.itemId) {
              _seenUpdatedAt = row.updatedAt;
              break;
            }
          }
        });
      } while (_rerun);
    } finally {
      _loading = false;
    }
  }

  /// Runs one act on the item and lands its envelope: a success re-reads
  /// the record; a refusal renders verbatim and the record stands.
  Future<void> _act(final Future<Map<String, Object?>> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    Map<String, Object?> envelope;
    try {
      envelope = await act();
    } on Object catch (error) {
      envelope = <String, Object?>{'ok': false, 'bounce': '$error'};
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refusal = envelope['ok'] == true ? null : envelope;
    });
    if (envelope['ok'] == true) await _load();
  }

  bool _isCreator(final Map<String, Object?> show) {
    final human = _listened?.humanActorId;
    return human != null && show['actorId'] == human;
  }

  Future<void> _contribute({required final bool guide}) async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final world = _listened!;
    await _act(
      () => guide
          ? world.itemGuide(widget.itemId, text)
          : world.itemSay(widget.itemId, text),
    );
    // A landed contribution leaves the field; a refused one keeps its
    // text so the human can read the refusal and act on it.
    if (_refusal == null && mounted) _text.clear();
  }

  Future<void> _setStatus(final String status) async {
    final successor = _successor.text.trim();
    await _act(
      () => _listened!.itemStatus(
        widget.itemId,
        status,
        reason: _reason.text.trim(),
        successor: successor.isEmpty ? null : successor,
      ),
    );
  }

  Future<void> _verdict(final bool accepted) => _act(
    () => _listened!.itemVerdict(
      widget.itemId,
      accepted,
      note: _note.text.trim(),
    ),
  );

  @override
  Widget build(final BuildContext context) {
    final world = _listened;
    if (world == null) {
      return _QuietNote(text: context.l10n.boardsNoWorld);
    }
    final show = _show;
    final itemId = widget.itemId;
    return ListView(
      key: ValueKey('work.item.$itemId'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        if (show == null)
          _RefusalLine(envelope: _refusal, quiet: _refusal == null)
        // An adopted pre-item run record: the queue receipt, no item
        // thread (LA ADR 0040 §3). Its facts and its Cancel; nothing
        // else exists to act on until a write adopts it.
        else if (show['kind'] == null) ...[
          _Header(show: show, itemId: itemId),
          const SizedBox(height: 8),
          _LegacyRecord(show: show),
          _RefusalLine(envelope: _refusal),
          if (!_isSettled(show))
            Align(
              alignment: Alignment.centerLeft,
              child: LaButton(
                key: const ValueKey('work.item.cancel'),
                label: context.l10n.workItemCancel,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                onPressed: _busy
                    ? null
                    : () => _act(() => world.itemCancel(itemId)),
              ),
            ),
        ] else ...[
          _Header(show: show, itemId: itemId),
          const SizedBox(height: 8),
          _Facts(show: show, onTapActor: widget.onTapActor),
          _ExecutorLine(show: show),
          _WhyLine(
            show: show,
            daemonLive: world.daemonLive,
            waitReason: world.agentsWaitReason,
          ),
          _Actions(
            show: show,
            busy: _busy,
            isCreator: _isCreator(show),
            reason: _reason,
            successor: _successor,
            note: _note,
            onStatus: _setStatus,
            onVerdict: _verdict,
            onCancel: () => _act(() => world.itemCancel(itemId)),
            // A retry admits a NEW attempt — a real need for acting
            // agents. Refuse before the verb, naming why it waits.
            onRetry: () => _act(() async {
              if (!await world.requestAgents()) {
                return <String, Object?>{
                  'ok': false,
                  'bounce': world.agentsWaitReason ?? 'agents_not_ready',
                };
              }
              return world.itemRetry(itemId);
            }),
          ),
          _Attempts(
            show: show,
            isCreator: _isCreator(show),
            busy: _busy,
            onResolve: (final attemptId, final confirm) => _act(
              () => world.itemResolve(itemId, attemptId, confirm: confirm),
            ),
          ),
          _Links(show: show, onTapItem: widget.onTapItem),
          _RefusalLine(envelope: _refusal),
          _SectionLabel(context.l10n.workItemConversation),
          if (_beats.isEmpty)
            Text(
              context.l10n.workItemNoBeats,
              key: const ValueKey('work.item.noBeats'),
              style: LaTokens.mono(10, context.la.inkQuiet),
            )
          else
            for (final beat in _beats)
              _BeatRow(beat: beat, onTapActor: widget.onTapActor),
          const SizedBox(height: 10),
          _Composer(
            controller: _text,
            busy: _busy,
            canGuide: show['kind'] == 'task' && _isCreator(show),
            onChanged: () => setState(() {}),
            onPost: () => _contribute(guide: false),
            onGuide: () => _contribute(guide: true),
          ),
        ],
      ],
    );
  }
}

/// The item's head: the kind, the title (or the id when untitled — the
/// body is the first beat and renders whole in the conversation), the
/// status and why it holds it.
final class _Header extends StatelessWidget {
  const _Header({required this.show, required this.itemId});

  final Map<String, Object?> show;
  final String itemId;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final la = context.la;
    final title = show['title'] as String?;
    final status = '${show['status'] ?? ''}';
    final reason = show['statusReason'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            LaPill(
              key: ValueKey('work.item.kind.${show['kind']}'),
              label: workKindLabel(l10n, '${show['kind']}'),
              color: la.accent,
              background: la.accent.withValues(alpha: 0.12),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title ?? itemId,
                key: const ValueKey('work.item.title'),
                style: context.laUi.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            LaPill(
              key: ValueKey('work.item.status.$status'),
              label: status,
              color: workStatusInk(context, status),
            ),
            if (reason != null && reason.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reason,
                  key: const ValueKey('work.item.statusReason'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.laUi.micro.copyWith(color: la.inkMuted),
                ),
              ),
            ],
            if (show['statusAt'] case final String at) ...[
              const SizedBox(width: 8),
              Text(at, style: LaTokens.mono(10, la.inkQuiet)),
            ],
          ],
        ),
      ],
    );
  }
}

/// The item's facts: who it addresses, who created it, what "done"
/// means and how it is graded — the harness's words, verbatim.
final class _Facts extends StatelessWidget {
  const _Facts({required this.show, required this.onTapActor});

  final Map<String, Object?> show;
  final ValueChanged<String>? onTapActor;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    final addressees = <String>[
      for (final name in show['addressees'] as List? ?? const <Object?>[])
        '$name',
    ];
    final acceptance = show['acceptance'];
    final acceptanceKind = acceptance is Map ? '${acceptance['kind']}' : '';
    final definition = show['definitionOfDone'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (addressees.isNotEmpty)
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('→', style: LaTokens.mono(11, la.inkQuiet)),
                for (final name in addressees)
                  LaButton(
                    key: ValueKey('work.item.addressee.$name'),
                    label: name,
                    variant: LaButtonVariant.ghost,
                    size: LaButtonSize.sm,
                    dense: true,
                    onPressed: onTapActor == null
                        ? null
                        : () => onTapActor!(name),
                  ),
              ],
            ),
          Row(
            children: [
              Text('by', style: LaTokens.mono(10, la.inkQuiet)),
              LaButton(
                key: ValueKey('work.item.creator.${show['actorId']}'),
                label: '${show['actorId']}',
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                dense: true,
                onPressed: onTapActor == null
                    ? null
                    : () => onTapActor!('${show['actorId']}'),
              ),
              if (show['projectId'] case final String projectId) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    projectId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LaTokens.mono(10, la.inkQuiet),
                  ),
                ),
              ],
            ],
          ),
          if (definition != null && definition.isNotEmpty)
            Text(
              definition,
              key: const ValueKey('work.item.definitionOfDone'),
              style: context.laUi.compact,
            )
          else if (show['wish'] == true)
            Text(
              'wish',
              key: const ValueKey('work.item.wish'),
              style: LaTokens.mono(10, la.inkQuiet),
            ),
          Text(
            'acceptance: $acceptanceKind · ${show['acceptanceState']}',
            key: const ValueKey('work.item.acceptance'),
            style: LaTokens.mono(10, la.inkMuted),
          ),
          // A declared oracle is shown as the harness stored it — the
          // command an attempt runs is not a summary.
          if (acceptance is Map &&
              acceptanceKind != 'none' &&
              acceptanceKind != 'review')
            Text(
              const JsonEncoder.withIndent('  ').convert(acceptance),
              key: const ValueKey('work.item.acceptance.detail'),
              style: LaTokens.mono(9, la.inkQuiet),
            ),
        ],
      ),
    );
  }
}

/// The executor's presence beside the item — shown once the item has an
/// attempt: the fact that says whether anything may pick it up.
final class _ExecutorLine extends StatelessWidget {
  const _ExecutorLine({required this.show});

  final Map<String, Object?> show;

  @override
  Widget build(final BuildContext context) {
    final presence = show['executor'];
    if (presence is! Map) return const SizedBox.shrink();
    final executor = WorldExecutor.fromRow(Map<String, Object?>.from(presence));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        executorFactLabel(context.l10n, executor),
        key: const ValueKey('work.item.executor'),
        style: context.laUi.micro.copyWith(color: context.la.inkQuiet),
      ),
    );
  }
}

/// ADR 0156 §7 — why a QUEUED attempt is not running, by name. When no
/// executor is live because the daemon itself is down, the line says
/// what to do (the daemon is what starts an executor).
final class _WhyLine extends StatelessWidget {
  const _WhyLine({
    required this.show,
    required this.daemonLive,
    this.waitReason,
  });

  final Map<String, Object?> show;
  final bool daemonLive;

  /// The named reason a consent was declined or agents are off — the
  /// work item says why it waits, never a silent stall.
  final String? waitReason;

  @override
  Widget build(final BuildContext context) {
    final why = show['why'];
    final hasWhy = why is Map;
    final reason = hasWhy ? '${why['reason'] ?? ''}' : waitReason ?? '';
    if (!hasWhy && waitReason == null) return const SizedBox.shrink();
    final daemonDown = reason == 'no_executor' && !daemonLive;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        '${context.l10n.workItemNotRunning}: $reason'
        '${daemonDown ? ' — ${context.l10n.inboxQueuedReason}' : ''}',
        key: const ValueKey('work.item.why'),
        style: LaTokens.mono(10, context.la.caution),
      ),
    );
  }
}

/// The item's verbs. Every act is the harness's verb; an act the
/// harness would refuse for this human is not offered (cancel, retry and
/// the owner's decision are the creator's; a verdict is for a
/// review-graded item), and one the harness refuses anyway renders its
/// refusal verbatim.
final class _Actions extends StatelessWidget {
  const _Actions({
    required this.show,
    required this.busy,
    required this.isCreator,
    required this.reason,
    required this.successor,
    required this.note,
    required this.onStatus,
    required this.onVerdict,
    required this.onCancel,
    required this.onRetry,
  });

  final Map<String, Object?> show;
  final bool busy;
  final bool isCreator;
  final TextEditingController reason;
  final TextEditingController successor;
  final TextEditingController note;
  final ValueChanged<String> onStatus;
  final ValueChanged<bool> onVerdict;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final kind = '${show['kind']}';
    final status = '${show['status'] ?? ''}';
    final acceptance = show['acceptance'];
    final review = acceptance is Map && acceptance['kind'] == 'review';
    final attempts = show['attempts'] as List? ?? const <Object?>[];
    final taskOpen = kind == 'task' && workStatusIsOpen(status);
    // A retry is the creator's, on a task that is not running: one that
    // failed, or one that never ran at all.
    final retryable =
        kind == 'task' &&
        (status == 'failed' || (attempts.isEmpty && workStatusIsOpen(status)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LaField(
          key: const ValueKey('work.item.statusReasonField'),
          controller: reason,
          placeholder: l10n.workItemStatusReason,
          enabled: !busy,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Text(
              '${l10n.workItemStatus}:',
              style: context.laUi.micro.copyWith(color: context.la.inkMuted),
            ),
            for (final word in workStatusVocabulary(kind))
              // The status the item holds is not offered twice: the
              // harness refuses a no-op by name.
              if (word != status)
                LaButton(
                  key: ValueKey('work.item.status.$word'),
                  label: word,
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: busy ? null : () => onStatus(word),
                ),
          ],
        ),
        if (workStatusVocabulary(kind).contains('superseded'))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: LaField(
              key: const ValueKey('work.item.successorField'),
              controller: successor,
              placeholder: l10n.workItemSuccessor,
              enabled: !busy,
            ),
          ),
        if (review) ...[
          const SizedBox(height: 8),
          LaField(
            key: const ValueKey('work.item.verdictNoteField'),
            controller: note,
            placeholder: l10n.workItemVerdictNote,
            enabled: !busy,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              LaButton(
                key: const ValueKey('work.item.accept'),
                label: l10n.workItemAccept,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                onPressed: busy ? null : () => onVerdict(true),
              ),
              const SizedBox(width: 6),
              LaButton(
                key: const ValueKey('work.item.reject'),
                label: l10n.workItemReject,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                onPressed: busy ? null : () => onVerdict(false),
              ),
            ],
          ),
        ],
        if (isCreator && (taskOpen || retryable))
          Row(
            children: [
              if (taskOpen)
                LaButton(
                  key: const ValueKey('work.item.cancel'),
                  label: l10n.workItemCancel,
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: busy ? null : onCancel,
                ),
              if (taskOpen && retryable) const SizedBox(width: 6),
              if (retryable)
                LaButton(
                  key: const ValueKey('work.item.retry'),
                  label: l10n.workItemRetry,
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: busy ? null : onRetry,
                ),
            ],
          ),
      ],
    );
  }
}

/// Every attempt with its timeline (ADR 0156 §6: admitted, leased,
/// started, settled — every stamp the queue wrote), and the owner's
/// decision on an uncertain one.
final class _Attempts extends StatelessWidget {
  const _Attempts({
    required this.show,
    required this.isCreator,
    required this.busy,
    required this.onResolve,
  });

  final Map<String, Object?> show;
  final bool isCreator;
  final bool busy;
  final void Function(String attemptId, bool confirm) onResolve;

  @override
  Widget build(final BuildContext context) {
    final attempts = <Map<String, Object?>>[
      for (final attempt in show['attempts'] as List? ?? const <Object?>[])
        if (attempt is Map) Map<String, Object?>.from(attempt),
    ];
    if (attempts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(context.l10n.workItemAttempts),
        for (final (index, attempt) in attempts.indexed)
          _AttemptCard(
            index: index + 1,
            attempt: attempt,
            isCreator: isCreator,
            busy: busy,
            onResolve: onResolve,
          ),
      ],
    );
  }
}

final class _AttemptCard extends StatelessWidget {
  const _AttemptCard({
    required this.index,
    required this.attempt,
    required this.isCreator,
    required this.busy,
    required this.onResolve,
  });

  final int index;
  final Map<String, Object?> attempt;
  final bool isCreator;
  final bool busy;
  final void Function(String attemptId, bool confirm) onResolve;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    final l10n = context.l10n;
    final state = '${attempt['state'] ?? ''}';
    final taskId = '${attempt['taskId'] ?? ''}';
    final timeline = <Map<String, Object?>>[
      for (final event in attempt['timeline'] as List? ?? const <Object?>[])
        if (event is Map) Map<String, Object?>.from(event),
    ];
    return Container(
      key: ValueKey('work.item.attempt.$index'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        border: Border.all(color: la.rule, width: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '#$index · $state',
                key: ValueKey('work.item.attempt.$index.state'),
                style: LaTokens.mono(11, workAttemptInk(context, state)),
              ),
              if (attempt['model'] case final String model) ...[
                const SizedBox(width: 8),
                Text(model, style: LaTokens.mono(10, la.inkMuted)),
              ],
              const Spacer(),
              Text(taskId, style: LaTokens.mono(9, la.inkQuiet)),
            ],
          ),
          for (final (key, label) in const <(String, String)>[
            ('addressee', 'addressee'),
            ('admittedAt', 'admitted'),
            ('startedAt', 'started'),
            ('settledAt', 'settled'),
            ('reason', 'reason'),
            ('resolution', 'resolution'),
          ])
            if (attempt[key] case final String value)
              _FactLine(label: label, value: value),
          for (final event in timeline)
            _TimelineLine(index: index, event: event),
          // An uncertain attempt waits for its owner (ADR 0156 §5).
          if (state == 'unknown' && isCreator)
            Row(
              children: [
                LaButton(
                  key: ValueKey('work.item.resolve.confirm.$taskId'),
                  label: l10n.workItemConfirmEffect,
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: busy ? null : () => onResolve(taskId, true),
                ),
                const SizedBox(width: 6),
                LaButton(
                  key: ValueKey('work.item.resolve.discard.$taskId'),
                  label: l10n.workItemDiscardRetry,
                  variant: LaButtonVariant.ghost,
                  size: LaButtonSize.sm,
                  onPressed: busy ? null : () => onResolve(taskId, false),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// One stamp of an attempt's timeline: when, what happened, who holds
/// the lease, and the detail the queue wrote with it (a cast, a count,
/// a state and reason) — as stored.
final class _TimelineLine extends StatelessWidget {
  const _TimelineLine({required this.index, required this.event});

  final int index;
  final Map<String, Object?> event;

  @override
  Widget build(final BuildContext context) {
    final actor = event['actor'];
    final detail = event['detail'];
    final line = StringBuffer('${event['at']}  ${event['event']}');
    if (actor is String && actor.isNotEmpty) line.write('  $actor');
    if (detail != null) {
      line.write(
        '  ${detail is Map || detail is List ? jsonEncode(detail) : detail}',
      );
    }
    return Text(
      '$line',
      key: ValueKey('work.item.attempt.$index.timeline.${event['event']}'),
      style: LaTokens.mono(9, context.la.inkQuiet),
    );
  }
}

/// The item's typed links — parent, children, citations, dependencies
/// and the successor — each one a hop to the item it names.
final class _Links extends StatelessWidget {
  const _Links({required this.show, required this.onTapItem});

  final Map<String, Object?> show;
  final ValueChanged<String>? onTapItem;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final links = <(String, String)>[
      if (show['parentId'] case final String parent)
        (l10n.workItemParent, parent),
      if (show['supersededBy'] case final String successor)
        (l10n.workItemSupersededBy, successor),
      for (final child in show['children'] as List? ?? const <Object?>[])
        (l10n.workItemChildren, '$child'),
      for (final cite in show['cites'] as List? ?? const <Object?>[])
        ('cites', '$cite'),
      for (final dep in show['dependsOn'] as List? ?? const <Object?>[])
        ('dependsOn', '$dep'),
      for (final cited in show['citedBy'] as List? ?? const <Object?>[])
        ('citedBy', '$cited'),
    ];
    if (links.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(l10n.workItemLinks),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (index, (label, to)) in links.indexed)
              LaButton(
                key: ValueKey('work.item.link.$index'),
                label: '$label $to',
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                dense: true,
                onPressed: onTapItem == null ? null : () => onTapItem!(to),
              ),
          ],
        ),
      ],
    );
  }
}

/// The harness's refusal, verbatim: the code, its recovery text and its
/// list of known words. [quiet] is the state before anything was read
/// or refused (nothing to say yet).
final class _RefusalLine extends StatelessWidget {
  const _RefusalLine({required this.envelope, this.quiet = false});

  final Map<String, Object?>? envelope;
  final bool quiet;

  @override
  Widget build(final BuildContext context) {
    final envelope = this.envelope;
    if (envelope == null) {
      return quiet
          ? Text('…', style: LaTokens.mono(10, context.la.inkQuiet))
          : const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        envelopeRefusalLines(envelope),
        key: const ValueKey('work.item.refusal'),
        style: LaTokens.mono(10, context.la.danger),
      ),
    );
  }
}

/// One beat of the item's thread, whole: who, when, the text as
/// written, and — for a typed beat (a status, a link, an attempt, a
/// verdict…) — the data it carries.
final class _BeatRow extends StatelessWidget {
  const _BeatRow({required this.beat, required this.onTapActor});

  final Map<String, Object?> beat;
  final ValueChanged<String>? onTapActor;

  @override
  Widget build(final BuildContext context) {
    final la = context.la;
    final number = '${beat['beat'] ?? ''}';
    final author = '${beat['author'] ?? ''}';
    final type = beat['type'] as String?;
    final data = beat['data'];
    return Padding(
      key: ValueKey('work.item.beat.$number'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#$number', style: LaTokens.mono(9, la.inkQuiet)),
              const SizedBox(width: 6),
              LaButton(
                key: ValueKey('work.item.beat.$number.author'),
                label: author,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                dense: true,
                onPressed: onTapActor == null
                    ? null
                    : () => onTapActor!(author),
              ),
              const SizedBox(width: 6),
              Text('${beat['at'] ?? ''}', style: LaTokens.mono(9, la.inkQuiet)),
            ],
          ),
          if (type != null) Text(type, style: LaTokens.mono(9, la.inkMuted)),
          Text(beat['text'] as String? ?? '', style: context.laUi.compact),
          if (data != null)
            Text(
              jsonEncode(data),
              key: ValueKey('work.item.beat.$number.data'),
              style: LaTokens.mono(9, la.inkQuiet),
            ),
        ],
      ),
    );
  }
}

/// The composer: a contribution (any reader may post) and, for the
/// creator of a task, the guide button (steering the executing cast).
final class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.busy,
    required this.canGuide,
    required this.onChanged,
    required this.onPost,
    required this.onGuide,
  });

  final TextEditingController controller;
  final bool busy;
  final bool canGuide;
  final VoidCallback onChanged;
  final VoidCallback onPost;
  final VoidCallback onGuide;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final canPost = !busy && controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LaTextArea(
          key: const ValueKey('work.item.composer'),
          controller: controller,
          minLines: 2,
          maxLines: 6,
          enabled: !busy,
          placeholder: l10n.workItemContributeHint,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            LaButton(
              key: const ValueKey('work.item.post'),
              label: l10n.workItemPost,
              variant: LaButtonVariant.primary,
              size: LaButtonSize.sm,
              onPressed: canPost ? onPost : null,
            ),
            if (canGuide) ...[
              const SizedBox(width: 6),
              LaButton(
                key: const ValueKey('work.item.guide'),
                label: l10n.workItemGuide,
                variant: LaButtonVariant.ghost,
                size: LaButtonSize.sm,
                tooltip: l10n.workItemGuideHint,
                onPressed: canPost ? onGuide : null,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// One labelled fact line (mono label, the value as written).
final class _FactLine extends StatelessWidget {
  const _FactLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(final BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ', style: LaTokens.mono(10, context.la.inkQuiet)),
      Expanded(
        child: Text(value, style: LaTokens.mono(10, context.la.inkMuted)),
      ),
    ],
  );
}

/// A section label inside a surface (the shell's chrome owns the shell's;
/// a leaf surface carries its own).
final class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Text(
      text,
      style: context.laUi.micro.copyWith(
        color: context.la.inkMuted,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// The honest absence when no world is bound.
final class _QuietNote extends StatelessWidget {
  const _QuietNote({required this.text});

  final String text;

  @override
  Widget build(final BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        key: const ValueKey('work.item.empty'),
        style: context.laUi.micro.copyWith(color: context.la.inkMuted),
      ),
    ),
  );
}

/// Whether the show record's queue state is a settled word.
bool _isSettled(final Map<String, Object?> show) => switch (show['state']) {
  'succeeded' || 'failed' || 'cancelled' || 'unknown' => true,
  _ => false,
};

/// The run record of an adopted pre-item queue row: every fact the
/// receipt carries, verbatim, one line each. Nothing is invented for a
/// row that never became an item.
final class _LegacyRecord extends StatelessWidget {
  const _LegacyRecord({required this.show});

  final Map<String, Object?> show;

  static const _facts = <String>[
    'state',
    'model',
    'requestId',
    'actorId',
    'admittedAt',
    'startedAt',
    'settledAt',
    'reason',
  ];

  @override
  Widget build(final BuildContext context) => Padding(
    key: const ValueKey('work.item.legacyRecord'),
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final fact in _facts)
          if (show[fact] case final Object value)
            _FactLine(label: fact, value: '$value'),
      ],
    ),
  );
}
