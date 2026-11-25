/// The actor host's handle on one ACP session.
///
/// The host fans addressed beats here the same way it fans them to a
/// text brain. The worker does not mint an actor and does not own a room.
library;

import 'package:flutter/foundation.dart' show Listenable;

import 'package:lastanswer/data_agents/acp/acp_live_turn.dart';

export 'package:lastanswer/data_agents/acp/acp_live_turn.dart';

abstract interface class AcpTurnWorker {
  String get actorId;

  /// The ACP provider's model id (`grok`, `codex`, a saved server key).
  String get agentId;

  bool get isRunning;

  /// Fires when [narration] or [liveTurn] changes. The host rebuilds
  /// the chat from this, not from a journal write.
  Listenable get activity;

  /// What this actor is doing. Idle and listening stay off the host map.
  AcpNarration get narration;

  /// The in-memory turn for the room this actor is answering, or null
  /// when the turn has settled or has nothing to show yet.
  AcpLiveTurn? get liveTurn;

  Future<void> handleBeat(Map<String, Object?> beat);

  Future<void> stop();
}
