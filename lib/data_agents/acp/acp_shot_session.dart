/// One ACP session bound to the beats it has been shown.
///
/// The row lives in the journal so the next process can `session/load`
/// a line whose cut still extends. The bridge's own list wins while
/// that process is up.
library;

import 'package:lastanswer/data_agents/acp/acp_shot_cut.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';

/// Journal collection of ACP shot bindings.
const String acpShotSessionCollection = 'acp_shot_sessions';

/// `threadId#actorId#sessionId`. One row per ACP session.
String acpShotSessionKey(
  final String threadId,
  final String actorId,
  final String sessionId,
) => '$threadId#$actorId#$sessionId';

/// The beats one ACP session has already been shown.
class AcpShotSession {
  /// A binding. [shown] is in cut order. [tip] is its last number.
  const AcpShotSession({
    required this.threadId,
    required this.actorId,
    required this.sessionId,
    required this.shown,
    required this.tip,
  });

  /// The thread the shot answers.
  final String threadId;

  /// The actor whose runtime holds the session.
  final String actorId;

  /// The ACP session id.
  final String sessionId;

  /// Beat numbers already sent to this session, oldest first.
  final List<int> shown;

  /// The last beat number in [shown].
  final int tip;

  /// The journal row.
  Map<String, Object?> toRow() => <String, Object?>{
    'threadId': threadId,
    'actorId': actorId,
    'sessionId': sessionId,
    'shown': shown,
    'tip': tip,
  };

  /// Null when the row is not a shot binding.
  static AcpShotSession? fromRow(final Map<String, Object?> row) {
    final threadId = row['threadId'];
    final actorId = row['actorId'];
    final sessionId = row['sessionId'];
    final shown = _ints(row['shown']);
    if (threadId is! String ||
        actorId is! String ||
        sessionId is! String ||
        shown == null ||
        shown.isEmpty) {
      return null;
    }
    final tip = row['tip'];
    return AcpShotSession(
      threadId: threadId,
      actorId: actorId,
      sessionId: sessionId,
      shown: shown,
      tip: tip is int ? tip : shown.last,
    );
  }
}

/// The shot whose [AcpShotSession.shown] is the longest strict prefix
/// of [next]. Null when none extends.
AcpShotSession? longestExtendingShot(
  final Iterable<AcpShotSession> shots,
  final List<int> next,
) {
  AcpShotSession? best;
  for (final shot in shots) {
    if (!acpShotExtends(shot.shown, next)) continue;
    if (best == null || shot.shown.length > best.shown.length) best = shot;
  }
  return best;
}

/// Writes [session], replacing any row for the same id.
void putAcpShotSession(
  final ControlTransaction tx,
  final AcpShotSession session,
) {
  tx.put(
    acpShotSessionCollection,
    acpShotSessionKey(session.threadId, session.actorId, session.sessionId),
    session.toRow(),
  );
}

/// Drops the binding for one session id.
void removeAcpShotSession(
  final ControlTransaction tx, {
  required final String threadId,
  required final String actorId,
  required final String sessionId,
}) {
  tx.remove(
    acpShotSessionCollection,
    acpShotSessionKey(threadId, actorId, sessionId),
  );
}

/// Bindings for this actor on this thread.
List<AcpShotSession> readAcpShotSessions(
  final ControlTransaction tx, {
  required final String threadId,
  required final String actorId,
}) {
  final out = <AcpShotSession>[];
  for (final row in tx.scan(acpShotSessionCollection).values) {
    final session = AcpShotSession.fromRow(row);
    if (session == null) continue;
    if (session.threadId != threadId || session.actorId != actorId) continue;
    out.add(session);
  }
  return out;
}

List<int>? _ints(final Object? raw) {
  if (raw is! List || raw.isEmpty) return null;
  final out = <int>[];
  for (final item in raw) {
    if (item is int) {
      out.add(item);
    } else if (item is num && item == item.roundToDouble()) {
      out.add(item.toInt());
    } else {
      return null;
    }
  }
  return out;
}
