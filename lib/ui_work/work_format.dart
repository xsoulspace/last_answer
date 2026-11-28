/// Harness ADR 0154 / ADR 0155 / ADR 0156 — the Work surfaces' shared
/// presenters: the words and inks the Work screen and an item's surface
/// both use, so the two never drift.
///
/// The vocabulary is the harness's. A kind label and a status word come
/// from the lifecycle the items were created under (the default
/// `goal_vector_v1`, harness ADR 0155 §5) — nothing here invents a word,
/// and a word this build does not know renders as itself.
library;

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart'
    show GoalVectorLifecycle;

/// The surface id of one item's tab (the `work:` family's mint). Lives
/// here, not in the shell, so a leaf (the inbox's chat host) can open
/// the one detail without importing the shell.
String workItemSurfaceId(final String itemId) => 'work:$itemId';

/// The human label of an item kind; an unknown kind is its own word.
String workKindLabel(final S l10n, final String kind) => switch (kind) {
  'idea' => l10n.workKindIdea,
  'goal' => l10n.workKindGoal,
  'task' => l10n.workKindTask,
  _ => kind,
};

/// Whether a status word counts as open work (the lifecycle's reading).
bool workStatusIsOpen(final String status) =>
    const GoalVectorLifecycle().isOpen(status);

/// A status word's ink: open work is the accent, a block is a caution,
/// a failure is danger, and a closed word rests quiet.
Color workStatusInk(final BuildContext context, final String status) {
  final la = context.la;
  if (status == 'failed') return la.danger;
  if (status == 'blocked') return la.caution;
  if (workStatusIsOpen(status)) return la.accent;
  return la.inkQuiet;
}

/// An attempt state's ink (the queue's own words): a live attempt is
/// the accent, a failed or an unproven one is danger, a cancelled one is
/// caution, the rest quiet.
Color workAttemptInk(final BuildContext context, final String state) {
  final la = context.la;
  if (state == 'failed' || state == 'unknown') return la.danger;
  if (state == 'cancelled') return la.caution;
  if (state == 'leased' || state == 'started' || state == 'verifying') {
    return la.accent;
  }
  return la.inkQuiet;
}

/// One line a list row shows for an item: its title when it has one,
/// else the body's FIRST line (a display affordance — the whole body is
/// the thread's first beat and renders whole on the item's surface),
/// else the id. Nothing stored is ever shortened to become this.
String workItemHeadline(final WorkItemRow item) {
  final title = item.title;
  if (title != null && title.isNotEmpty) return title;
  final firstLine = item.firstLine;
  if (firstLine != null && firstLine.trim().isNotEmpty) return firstLine;
  return item.itemId;
}

/// The refusal an envelope names, as the lines a surface renders — the
/// harness's code, its recovery text and its list of known words,
/// verbatim.
String envelopeRefusalLines(final Map<String, Object?> envelope) {
  final code = '${envelope['bounce'] ?? 'refused'}';
  final buffer = StringBuffer(code);
  final refusal = envelope['refusal'];
  if (refusal is Map) {
    final recovery = refusal['recovery'];
    if (recovery is String && recovery.isNotEmpty) {
      buffer.write('\n$recovery');
    }
    final known = refusal['known'];
    if (known is List && known.isNotEmpty) {
      buffer.write('\nknown: ${known.join(', ')}');
    }
  } else if (refusal is String && refusal.isNotEmpty) {
    buffer.write('\n$refusal');
  }
  return '$buffer';
}

/// A list of names as one mono line, or null when there is none.
String? workNames(final Iterable<String> names) {
  final listed = names.toList();
  return listed.isEmpty ? null : listed.join(', ');
}

/// What the Work composer asks for: one unit of work.
final class WorkDraft {
  const WorkDraft({
    required this.kind,
    required this.title,
    required this.body,
    required this.definitionOfDone,
  });

  /// `idea` | `goal` | `task`.
  final String kind;

  /// Empty when untitled (the harness stores an absent key, never an
  /// empty title).
  final String title;
  final String body;
  final String definitionOfDone;
}

/// The outcome of asking the app's own seat to admit a runnable task:
/// the item id the world admitted, or the world's own words.
final class WorkAdmission {
  const WorkAdmission.admitted(this.itemId) : refusal = null;
  const WorkAdmission.refused(this.refusal) : itemId = null;

  final String? itemId;
  final String? refusal;

  bool get ok => itemId != null;
}

/// The shell's seat lane: the only way work RUNS from the Work screen.
typedef WorkRun = Future<WorkAdmission> Function(WorkDraft draft);

/// The board's four columns, derived from an item's status and its live
/// attempts — never hand-placed. The words are the screen's; an item's
/// own status word is what a card shows.
enum WorkColumn { open, progress, blocked, done }

/// Where an item sits on the board.
WorkColumn workColumnOf(final WorkItemRow item) {
  if (!item.isOpen) return WorkColumn.done;
  if (item.inProgress) return WorkColumn.progress;
  if (item.status == 'blocked') return WorkColumn.blocked;
  return WorkColumn.open;
}
