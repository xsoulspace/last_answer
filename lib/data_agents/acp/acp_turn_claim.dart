/// One ACP session per addressed beat.
///
/// The claim is taken in [RealmControlStore.transact] before
/// `newSession`. The loser does not start a runtime. A turn that
/// finishes in this process settles the row. A turn that fails before
/// it says releases the row. A later delivery may take a claim only
/// when it is older than [acpTurnClaimStaleAfter], was not settled, and
/// the thread has no reply beat from this actor for that beat.
library;

import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';

/// Journal collection for one in-flight or settled ACP answer.
const String acpTurnClaimCollection = 'acp_turn_claims';

/// A live turn holds its claim. A later delivery may take an unsettled
/// claim only after this age, and only when no reply beat exists.
/// Longer than a tool-using turn, so a slow session is not opened twice.
const Duration acpTurnClaimStaleAfter = Duration(hours: 2);

/// `threadId#beat#actorId`. One actor answers a beat once.
String acpTurnClaimKey(
  final String threadId,
  final int beat,
  final String actorId,
) => '$threadId#$beat#$actorId';

/// Takes the claim for this beat. True when this caller may open the
/// session. False when another caller owns it, already settled it, or
/// this actor already replied.
bool takeAcpTurnClaim(
  final ControlTransaction tx, {
  required final String threadId,
  required final int beat,
  required final String actorId,
  required final DateTime now,
  final Duration stale = acpTurnClaimStaleAfter,
}) {
  final key = acpTurnClaimKey(threadId, beat, actorId);
  final existing = tx.get(acpTurnClaimCollection, key);
  if (existing != null &&
      !_canTakeOver(
        tx,
        existing,
        threadId: threadId,
        beat: beat,
        actorId: actorId,
        now: now,
        stale: stale,
      )) {
    return false;
  }
  tx.put(acpTurnClaimCollection, key, <String, Object?>{
    'threadId': threadId,
    'beat': beat,
    'actorId': actorId,
    'at': now.toUtc().toIso8601String(),
  });
  return true;
}

/// The turn finished in this process (a reply, an empty turn, or the
/// error line). A later delivery does not open another session.
void settleAcpTurnClaim(
  final ControlTransaction tx, {
  required final String threadId,
  required final int beat,
  required final String actorId,
  required final DateTime now,
}) {
  final key = acpTurnClaimKey(threadId, beat, actorId);
  final existing = tx.get(acpTurnClaimCollection, key);
  final at = existing?['at'] ?? now.toUtc().toIso8601String();
  tx.put(acpTurnClaimCollection, key, <String, Object?>{
    'threadId': threadId,
    'beat': beat,
    'actorId': actorId,
    'at': at,
    'settled': true,
  });
}

/// The turn failed before it said anything. The next delivery may take
/// the beat.
void releaseAcpTurnClaim(
  final ControlTransaction tx, {
  required final String threadId,
  required final int beat,
  required final String actorId,
}) {
  tx.remove(acpTurnClaimCollection, acpTurnClaimKey(threadId, beat, actorId));
}

bool _canTakeOver(
  final ControlTransaction tx,
  final Map<String, Object?> existing, {
  required final String threadId,
  required final int beat,
  required final String actorId,
  required final DateTime now,
  required final Duration stale,
}) {
  if (existing['settled'] == true) return false;
  if (_hasReply(tx, threadId: threadId, beat: beat, actorId: actorId)) {
    return false;
  }
  final at = DateTime.tryParse('${existing['at'] ?? ''}');
  if (at == null) return true;
  return now.toUtc().difference(at.toUtc()) >= stale;
}

bool _hasReply(
  final ControlTransaction tx, {
  required final String threadId,
  required final int beat,
  required final String actorId,
}) {
  for (final row in tx.scan('thread_beats').values) {
    if (row['threadId'] != threadId) continue;
    if (row['author'] != actorId) continue;
    if (row['replyTo'] == beat) return true;
  }
  return false;
}
