/// The cinematic cut for one ACP prompt.
///
/// The journal is the memory. A cut is the reply spine of the beat being
/// answered: verbatim beats, siblings left out, whole beats dropped from
/// the front only when the spine exceeds the window. The drop uses the
/// same front as `quantizedWindowStart` (window 24, quantum 12): between
/// slides the next cut is a strict extension, and one slide costs a new
/// ACP session because a session cannot forget.
library;

/// Beats carried in one cut. Past this the front advances by
/// [acpShotQuantum].
const int acpShotWindowBeats = 24;

/// How many beats one slide drops. Half the window, matching
/// `quantizedWindowStart`.
const int acpShotQuantum = 12;

/// One beat on a reply spine.
class AcpShotBeat {
  /// A stored beat. [replyTo] is its parent, null at the root.
  const AcpShotBeat({
    required this.number,
    required this.author,
    required this.text,
    this.replyTo,
  });

  /// The beat number.
  final int number;

  /// The stored author id.
  final String author;

  /// The stored beat text, unchanged.
  final String text;

  /// The parent beat, when this beat continues one.
  final int? replyTo;
}

/// The beats a prompt may show, plus the numbers left in the journal.
class AcpShotCut {
  /// [shown] is root-ward to the triggering beat. [dropped] is the
  /// front the window slid past, in spine order.
  const AcpShotCut({required this.shown, required this.dropped});

  /// Beats in frame, oldest first. The last is the beat being answered.
  final List<AcpShotBeat> shown;

  /// Beat numbers omitted from the front. They stay in the journal.
  final List<int> dropped;

  /// [shown] as beat numbers.
  List<int> get numbers => [for (final beat in shown) beat.number];
}

/// Index of the first beat the window keeps.
///
/// Same formula as `quantizedWindowStart`: start = q·⌈overflow / q⌉,
/// and the carried window is never larger than [acpShotWindowBeats].
int acpShotWindowStart(final int beatCount) {
  final overflow = beatCount - acpShotWindowBeats;
  if (overflow <= 0 || acpShotQuantum <= 0) return 0;
  return acpShotQuantum * ((overflow + acpShotQuantum - 1) ~/ acpShotQuantum);
}

/// The reply spine of [beat], root first.
///
/// Walks [replyTo] and stops at a missing parent or a repeated number.
/// Beats that do not lie on that walk stay out.
List<AcpShotBeat> acpReplySpine(
  final List<AcpShotBeat> thread,
  final int beat,
) {
  final byNumber = <int, AcpShotBeat>{
    for (final row in thread) row.number: row,
  };
  final walked = <AcpShotBeat>[];
  final seen = <int>{};
  var current = byNumber[beat];
  while (current != null && seen.add(current.number)) {
    walked.add(current);
    final parent = current.replyTo;
    if (parent == null) break;
    current = byNumber[parent];
  }
  return walked.reversed.toList(growable: false);
}

/// Fits [spine] in the window. The last beat stays. Dropped numbers are
/// named by the renderer, not summarized.
AcpShotCut projectAcpShot(final List<AcpShotBeat> spine) {
  if (spine.isEmpty) {
    return const AcpShotCut(shown: <AcpShotBeat>[], dropped: <int>[]);
  }
  final start = acpShotWindowStart(spine.length);
  return AcpShotCut(
    dropped: [for (final beat in spine.take(start)) beat.number],
    shown: spine.sublist(start),
  );
}

/// True when [shown] is a strict prefix of [next].
bool acpShotExtends(final List<int> shown, final List<int> next) {
  if (next.length <= shown.length) return false;
  for (var i = 0; i < shown.length; i++) {
    if (next[i] != shown[i]) return false;
  }
  return true;
}

/// Renders [cut] for a prompt.
///
/// [prefix] is how many shown beats the session already holds. Zero
/// renders the whole cut and, when the front was dropped, the omission
/// line. A positive prefix renders only the new beats, so the omission
/// line stays the head of the session that already has it.
String renderAcpShot(final AcpShotCut cut, {final int prefix = 0}) {
  final beats = prefix <= 0
      ? cut.shown
      : cut.shown.sublist(prefix.clamp(0, cut.shown.length));
  final blocks = <String>[
    if (prefix <= 0 && cut.dropped.isNotEmpty)
      'Off this path, still in the journal: ${cut.dropped.join(', ')}.',
    for (final beat in beats) '${beat.author}: ${beat.text}',
  ];
  return blocks.join('\n\n');
}
