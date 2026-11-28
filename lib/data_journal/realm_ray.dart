/// The REAL ray for in-app bots, over the realm conversation journal.
///
/// The harness owns the algorithm (`raycastBeatsDetailed` in
/// `visibility.dart`); this file only MATERIALIZES the product-agnostic
/// [BeatRelations] interface from beats that `DurableConversation.read`
/// already returned under the bot's own authority. There is no second
/// retrieval algorithm and no raw journal scan: every candidate is a beat
/// the viewer is allowed to read.
library;

import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';

/// One page beat in the ray's address space: `threadId#beat`.
final class JournalRayBeat {
  const JournalRayBeat({
    required this.id,
    required this.threadId,
    required this.beat,
    required this.author,
    required this.text,
    required this.addressedTo,
    required this.replyTo,
  });

  factory JournalRayBeat.fromMap(String threadId, Map<String, Object?> raw) {
    final number = (raw['beat'] as num?)?.toInt() ?? 0;
    return JournalRayBeat(
      id: '$threadId#$number',
      threadId: threadId,
      beat: number,
      author: '${raw['author'] ?? ''}',
      text: '${raw['text'] ?? ''}',
      addressedTo: {
        for (final id in (raw['addressedTo'] as List? ?? const <Object?>[]))
          '$id',
      },
      replyTo: (raw['replyTo'] as num?)?.toInt(),
    );
  }

  final String id;
  final String threadId;
  final int beat;
  final String author;
  final String text;
  final Set<String> addressedTo;
  final int? replyTo;

  Map<String, Object?> toJson() => <String, Object?>{
    'beat': beat,
    'author': author,
    'text': text,
  };
}

/// Honest accounting from the one ray algorithm.
final class JournalRayResult {
  const JournalRayResult({
    required this.hits,
    required this.keywordHitsTotal,
    required this.keywordHitsDropped,
    required this.mode,
  });

  final List<JournalRayBeat> hits;
  final int keywordHitsTotal;
  final int keywordHitsDropped;

  /// `ray` for the real algorithm, `page-only` for the degraded fallback.
  final String mode;
}

/// Raycast [beats] (already authority-filtered by the conversation read)
/// for [query], scoped to [threadId] and addressed as [viewer].
JournalRayResult journalRay({
  required String threadId,
  required String viewer,
  required String query,
  required List<Map<String, Object?>> beats,
  int limit = 20,
}) {
  final entries = [
    for (final raw in beats) JournalRayBeat.fromMap(threadId, raw),
  ];
  final relations = _JournalBeatRelations(threadId, entries);
  final ray = raycastBeatsDetailed(
    relations,
    viewer,
    query,
    options: RaycastOptions(
      focusThreads: <String>{threadId},
      maxKeywordHits: limit,
      maxThreadBeatsPerThread: entries.length,
    ),
  );
  final byId = <String, JournalRayBeat>{
    for (final entry in entries) entry.id: entry,
  };
  return JournalRayResult(
    hits: [
      for (final id in ray.beats) byId[id],
    ].whereType<JournalRayBeat>().take(limit).toList(),
    keywordHitsTotal: ray.keywordHitsTotal,
    keywordHitsDropped: ray.keywordHitsDropped,
    mode: 'ray',
  );
}

final class _JournalBeatRelations implements BeatRelations {
  _JournalBeatRelations(this.threadId, this.entries);

  final String threadId;
  final List<JournalRayBeat> entries;

  @override
  String? threadOf(final String beatId) =>
      entries.any((entry) => entry.id == beatId) ? threadId : null;

  @override
  List<String> beatsOfThread(final String id) => id == threadId
      ? [for (final entry in entries) entry.id]
      : const <String>[];

  @override
  Iterable<String> threadsOf(final String viewer) =>
      entries.any((entry) => entry.author == viewer)
      ? <String>{threadId}
      : const <String>[];

  @override
  ThreadLifecycle lifecycleOf(final String id) =>
      id == threadId ? ThreadLifecycle.alive : ThreadLifecycle.dead;

  @override
  bool threadReadable(final String id, final String viewer) => id == threadId;

  @override
  String? privateTo(final String beatId) => null;

  @override
  List<String> beatsAddressedTo(final String viewer) => [
    for (final entry in entries)
      if (entry.addressedTo.contains(viewer)) entry.id,
  ];

  @override
  List<String> audienceBeatsFor(final String viewer) => [
    for (final entry in entries)
      if (entry.author == viewer || entry.addressedTo.contains(viewer))
        entry.id,
  ];

  @override
  bool grantedTo(final String beatId, final String viewer) => false;

  @override
  List<String> grantedBeatsFor(final String viewer) => const <String>[];

  @override
  List<String> supportingBeatsOf(final String beatId) {
    final entry = entries
        .where((candidate) => candidate.id == beatId)
        .firstOrNull;
    if (entry?.replyTo == null) return const <String>[];
    final address = '$threadId#${entry!.replyTo}';
    return entries.any((candidate) => candidate.id == address)
        ? <String>[address]
        : const <String>[];
  }

  @override
  Iterable<String> hitsFor(final Set<String> terms) {
    if (terms.isEmpty) return const <String>[];
    return [
      for (final entry in entries)
        if (ContextState.tokenize(entry.text).any(terms.contains)) entry.id,
    ];
  }
}
