/// The ACP session for one actor whose brain is `acp:<agentId>`.
///
/// The actor host is the voice. It keeps one worker per actor and hands
/// it addressed beats. `arm` plus [handleBeat] is that path: it does not
/// scan the journal, so the dispatcher and this loop never both answer.
/// [start] remains the one-thread scan the bridge tests bind directly.
/// Neither path mints an actor. The daemon does not own an `acp:` brain.
///
/// Laws:
/// - Cursor law: the beat cursor seeds at the newest beat at bind time
///   — history is not work. A beat prompts the agent ONLY when it is
///   addressed to the bridge actor, authored by someone else, and its
///   beat number is past the cursor. Unaddressed beats and the bridge's
///   own beats never prompt.
/// - One turn, one beat: the prompt streams into one in-memory turn
///   (thoughts, prose, tools, plan, host observations) and is said ONCE
///   under the actor's own journal identity
///   (`world.sessionFor(actorId).say`), addressed back to the asking
///   author. Beat text is spoken prose. Activity rides an `acp-turn`
///   attachment. An empty turn says nothing (never an empty beat).
/// - Reject-first permissions: an agent `session/request_permission`
///   becomes an [InboxPermission] row in [AcpBridgeRegistry] with the
///   bridge actor's attribution, so the room's 0c interrupt card
///   renders it unchanged; the answer wires to the transport's
///   exactly-once request and REMOVES the row. A stopping bridge
///   rejects its still-open requests (an unanswered request must never
///   outlive the loop that owns it).
/// - One runtime per actor: the first live bridge owns the transport.
///   A second bridge for that actor stays stopped, so its wake loop
///   never prompts. The process starts lazily on the first prompt
///   and is reused; a failed start is named in the room as the actor's
///   own error line and retried on the next addressed beat.
/// - One claim per beat, one session per shot: the turn claims
///   `threadId#beat#actorId` before it prompts. The loser does not
///   start a runtime. The claim settles when the turn finishes and
///   releases when it fails before the say. The ACP session continues
///   only while the new cut is a strict extension of the beats that
///   session was shown. A fork or a window slide opens a new session
///   and sends the whole cut.
/// - v1 runway (named, not silent): the cursor lives in memory only —
///   an app restart re-binds at the newest beat and does not replay
///   addressed beats said while the bridge was down; prompt turns are
///   serialized per bridge (no concurrent turns); the live turn is
///   memory only and is cleared before the settled say.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier, Listenable;
import 'package:headless_core/headless_core.dart' show ChatPermissionPolicy;
import 'package:lastanswer/data_agents/acp/acp_bridge_registry.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_transport.dart';
import 'package:lastanswer/data_agents/acp/acp_shot_session.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_claim.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_worker.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:xsoulspace_permission_core/xsoulspace_permission_core.dart'
    show
        PermissionAllow,
        PermissionKind,
        PermissionRequest,
        PermissionScope,
        ScopedPermissionRuleStore;

/// The bridge's lifecycle word (observability rows read it; the runtime
/// underneath keeps its own status — this is the BRIDGE's seat).
enum AcpBridgeStatus { idle, starting, ready, error, stopped }

/// One actor ⇄ one ACP transport. A host-driven worker answers in
/// whichever room the beat names. A scan-path bridge stays on [threadId].
final class AcpActorBridge implements AcpTurnWorker {
  AcpActorBridge({
    required this.actorId,
    required this.agentId,
    required this.transport,
    required this.workingDirectory,
    this.threadId,
    this.world,
    this.hostDriven = false,
    this.permissionPolicy = ChatPermissionPolicy.ask,
    this.scopedPermissionRules,
    this.permissionScope,
  });

  /// The actor's durable world identity. Beats are said under it.
  @override
  final String actorId;

  /// The catalog agent id (`codex`, `claude-code-acp`, `pi`, `local:…`)
  /// — the brainRef's second half.
  @override
  final String agentId;

  /// The room a scan-path bridge is bound to. Null for a host-driven
  /// worker: the beat names the room.
  final String? threadId;

  /// The world a host-driven worker says into. The scan path uses the
  /// service it was started with instead.
  final RealmWorld? world;

  /// True when the actor host delivers beats. That worker must not scan.
  final bool hostDriven;

  final AcpBridgeTransport transport;

  /// The ACP session's cwd. A beat that names no workspace uses the
  /// actor's scratch directory, never the device's first project folder.
  final String workingDirectory;

  /// The per-chat consent stance. Defaults to [ChatPermissionPolicy.ask]
  /// so an unwired bridge keeps the reject-first behaviour byte-for-byte.
  final ChatPermissionPolicy permissionPolicy;

  /// Per-document durable grants/vetoes supplied from the app. Null = no
  /// scoped rules: only [permissionPolicy] decides. A veto here dominates
  /// even a `fullAccess` stance; revoking it restores the stance's answer.
  final ScopedPermissionRuleStore? scopedPermissionRules;

  /// Explicit project/channel/task path for this bridge's requests. Null =
  /// derive from [workingDirectory] and the current room; an unknown
  /// context stays [PermissionScope.global] (never a cross-project
  /// wildcard). The app supplies an explicit scope when it knows one.
  final PermissionScope? permissionScope;

  /// The actor's brain binding vocabulary: `acp:<agentId>` — neither a
  /// daemon `cast:` nor an in-app brain (the defer law stays honest).
  String get brainRef => 'acp:$agentId';

  AcpBridgeStatus _status = AcpBridgeStatus.idle;
  String? _lastError;
  int _cursor = 0;
  bool _cursorSeeded = false;
  bool _running = false;
  bool _processReady = false;
  bool _shotsHydrated = false;
  bool _scanning = false;
  bool _rescan = false;
  int _permissionSeq = 0;
  RealmChatService? _service;
  String? _turnThread;
  StreamSubscription<AcpBridgePermissionRequest>? _permissionSub;
  final List<String> _openPermissionIds = <String>[];
  final List<AcpShotSession> _shots = <AcpShotSession>[];
  final Set<String> _openSessions = <String>{};
  final _TurnActivity _activity = _TurnActivity();
  final AcpTurnFolder _folder = AcpTurnFolder();
  AcpNarration _narration = AcpNarration(
    state: AcpNarrationState.idle,
    since: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
  AcpLiveTurn? _live;

  @override
  Listenable get activity => _activity;

  @override
  AcpNarration get narration => _narration;

  @override
  AcpLiveTurn? get liveTurn => _live;

  /// The bridge's lifecycle word.
  AcpBridgeStatus get status => _status;

  /// The last named failure (null = none) — never a silent lie.
  String? get lastError => _lastError;

  /// Whether the loop is live (start → stop).
  @override
  bool get isRunning => _running;

  /// The beat cursor (the newest beat this bridge has judged).
  int get cursor => _cursor;

  /// Whether the bind-time cursor seed landed (the cursor law's
  /// observable half: until the seed ran, nothing is judged).
  bool get cursorSeeded => _cursorSeeded;

  /// Binds the scan path to [service]: listens for journal activity,
  /// seeds the cursor at the thread's newest beat, and starts answering
  /// addressed beats in [threadId]. A host-driven worker does not scan.
  void start(final RealmChatService service) {
    if (hostDriven || threadId == null || _running) return;
    if (_anotherBridgeIsLive) return;
    _running = true;
    _service = service;
    service.addListener(_onServiceChanged);
    _listenForPermissions();
    unawaited(_bootstrap());
  }

  /// Arms a host-driven worker: permission cards and the registry, no
  /// journal scan. The host delivers beats through [handleBeat].
  /// A second live bridge for this actor stays stopped. Its wake loop
  /// skips a worker that is not running, so it never opens a session.
  void arm() {
    if (_running) return;
    if (_anotherBridgeIsLive) return;
    _running = true;
    _listenForPermissions();
    AcpBridgeRegistry.register(this);
  }

  bool get _anotherBridgeIsLive {
    final live = AcpBridgeRegistry.liveFor(actorId);
    return live != null && !identical(live, this);
  }

  /// One addressed beat from the actor host. The beat names the room.
  @override
  Future<void> handleBeat(final Map<String, Object?> beat) async {
    if (!_running) return;
    final thread = '${beat['threadId'] ?? ''}'.trim();
    final author = '${beat['author'] ?? ''}'.trim();
    final text = '${beat['text'] ?? ''}'.trim();
    final number = beat['beat'];
    if (thread.isEmpty ||
        author.isEmpty ||
        author == actorId ||
        text.isEmpty ||
        number is! int) {
      return;
    }
    final addressed = beat['addressedTo'];
    if (addressed is List &&
        addressed.isNotEmpty &&
        !addressed.map((final id) => '$id').contains(actorId)) {
      return;
    }
    _turnThread = thread;
    final parent = beat['replyTo'];
    await _runTurn(
      text,
      author,
      beatNumber: number,
      replyTo: parent is int ? parent : null,
    );
  }

  void _listenForPermissions() {
    _permissionSub ??= transport.permissionRequests.listen(
      _onPermissionRequest,
      onError: _onPermissionStreamError,
    );
  }

  /// Tears the loop down: ignores later beats, rejects + removes open
  /// permission rows, stops the transport, leaves the registry.
  @override
  Future<void> stop() async {
    if (!_running && _service == null && _status == AcpBridgeStatus.stopped) {
      return;
    }
    _running = false;
    _service?.removeListener(_onServiceChanged);
    _service = null;
    await _permissionSub?.cancel();
    _permissionSub = null;
    // Reject-first teardown: an open request never outlives its loop.
    final openRows = <InboxPermission>[
      for (final row in AcpBridgeRegistry.permissions.value)
        if (row.actorId == actorId) row,
    ];
    for (final row in openRows) {
      try {
        await row.answer(false);
      } on Object catch (error) {
        _lastError = '$error';
      }
    }
    List<String>.of(
      _openPermissionIds,
    ).forEach(AcpBridgeRegistry.removePermission);
    _openPermissionIds.clear();
    _live = null;
    _setNarration(AcpNarrationState.idle);
    AcpBridgeRegistry.unregister(this);
    try {
      await transport.stop();
    } on Object catch (error) {
      _lastError = '$error';
    }
    _status = AcpBridgeStatus.stopped;
  }

  void _onServiceChanged() {
    if (!_running) return;
    unawaited(_scan());
  }

  /// Defensive: the transport's permission lane never errors in v1, but
  /// an async error on it must land as a named fact, never an unhandled
  /// zone crash.
  void _onPermissionStreamError(final Object error) {
    _lastError = '$error';
  }

  Future<void> _bootstrap() async {
    // The first scan seeds the cursor (history is not work); nothing
    // prompts until the seed lands.
    await _scan();
  }

  /// The serialized scan loop: one pass at a time; a notify during a
  /// pass marks it dirty and re-runs (beats are never dropped, never
  /// double-judged).
  Future<void> _scan() async {
    if (_scanning) {
      _rescan = true;
      return;
    }
    _scanning = true;
    try {
      do {
        _rescan = false;
        await _scanOnce();
      } while (_rescan && _running);
    } finally {
      _scanning = false;
    }
  }

  Future<void> _scanOnce() async {
    final service = _service;
    final bound = threadId;
    if (service == null || bound == null || !_running) return;
    final beats = await service.beatsFor(bound);
    if (!_running) return;
    if (!_cursorSeeded) {
      // Cursor law: seed at the newest beat at bind time. The seed pass
      // judges nothing — a room's history is not a work queue.
      for (final beat in beats) {
        final number = beat['beat'];
        if (number is int && number > _cursor) _cursor = number;
      }
      _cursorSeeded = true;
      return;
    }
    for (final beat in beats) {
      if (!_running) return;
      final number = beat['beat'];
      if (number is! int || number <= _cursor) continue;
      _cursor = number;
      final author = '${beat['author'] ?? ''}';
      if (author.isEmpty || author == actorId) continue; // own beat
      final addressed = (beat['addressedTo'] as List? ?? const <Object?>[])
          .cast<String>();
      if (!addressed.contains(actorId)) continue; // not for me
      final text = '${beat['text'] ?? ''}'.trim();
      if (text.isEmpty) continue; // nothing to carry
      final parent = beat['replyTo'];
      await _runTurn(
        text,
        author,
        beatNumber: number,
        replyTo: parent is int ? parent : null,
      );
    }
  }

  /// One prompt turn: fold the stream into a live turn, then say ONE
  /// attributed beat. Beat text is prose. Activity rides the attachment.
  /// The claim is taken before the transport opens a session. The loser
  /// returns without a session and without a say. The prompt is the cut
  /// of this beat, or only its suffix when a live shot already holds
  /// the prefix.
  Future<void> _runTurn(
    final String prompt,
    final String author, {
    required final int beatNumber,
    final int? replyTo,
  }) async {
    var claimed = false;
    var said = false;
    var sent = false;
    AcpShotCut? cut;
    String? sessionId;
    String? replaceSessionId;
    try {
      claimed = await _takeClaim(beatNumber);
      if (!claimed) return;
      _folder.clear();
      _live = null;
      _setNarration(AcpNarrationState.thinking);
      cut = await _cutFor(
        beatNumber,
        author: author,
        text: prompt,
        replyTo: replyTo,
      );
      final opened = await _openShot(cut);
      sessionId = opened.sessionId;
      replaceSessionId = opened.replaceSessionId;
      await for (final update in transport.send(
        opened.prompt,
        sessionId: opened.sessionId,
      )) {
        if (!_running) break;
        _folder.applyUpdate(update);
        _publishLive();
      }
      if (!_running) {
        _live = null;
        _setNarration(AcpNarrationState.idle);
        return;
      }
      sent = true;
      final snap = _folder.snapshot();
      if (snap.saysNothing) {
        _live = null;
        _setNarration(AcpNarrationState.listening);
        said = true;
        return;
      }
      final text = snap.prose.trim().isEmpty ? ' ' : snap.prose.trim();
      final attachments = snap.needsAttachment
          ? <Map<String, Object?>>[snap.attachment()]
          : const <Map<String, Object?>>[];
      // The settled beat is the only copy. The gap is this local await.
      _live = null;
      _activity.poke();
      await _say(
        text,
        author,
        beatNumber: beatNumber,
        attachments: attachments,
      );
      said = true;
      _setNarration(AcpNarrationState.listening);
    } on Object catch (error) {
      _live = null;
      _lastError = '$error';
      if (_status == AcpBridgeStatus.starting) _status = AcpBridgeStatus.error;
      _setNarration(AcpNarrationState.failed, detail: '$error');
      if (!_running || !claimed) return;
      // Honest attributed failure — the room sees the named error, never
      // silence after being addressed. A second refusal stays on
      // [lastError]; it must not escape the turn. This line is not an
      // acp-turn beat. The error line keeps the claim: the beat was
      // answered. A failed error-say releases it.
      try {
        await _say(
          '· acp bridge error: $error',
          author,
          beatNumber: beatNumber,
        );
        said = true;
      } on Object catch (sayError) {
        _lastError = '$sayError';
      }
    } finally {
      if (claimed) {
        try {
          if (said) {
            await _settleClaim(beatNumber);
            final shown = cut;
            final bound = sessionId;
            if (sent && shown != null && bound != null) {
              await _commitShot(
                sessionId: bound,
                cut: shown,
                replaceSessionId: replaceSessionId,
              );
            }
          } else {
            await _releaseClaim(beatNumber);
          }
        } on Object catch (error) {
          _lastError = '$error';
        }
      }
    }
  }

  /// The cut for [beatNumber]. A missing projection, or a beat the
  /// projection has not folded yet, falls back to this beat alone so
  /// the turn still answers.
  Future<AcpShotCut> _cutFor(
    final int beatNumber, {
    required final String author,
    required final String text,
    final int? replyTo,
  }) async {
    final fallback = AcpShotBeat(
      number: beatNumber,
      author: author,
      text: text,
      replyTo: replyTo,
    );
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) {
      return projectAcpShot(<AcpShotBeat>[fallback]);
    }
    try {
      final rows = await speaking.projection.beatsOfThread(thread);
      final beats = <AcpShotBeat>[
        for (final row in rows)
          if (row['beat'] is int)
            AcpShotBeat(
              number: row['beat']! as int,
              author: '${row['author'] ?? ''}',
              text: '${row['text'] ?? ''}',
              replyTo: row['replyTo'] is int ? row['replyTo']! as int : null,
            ),
      ];
      if (!beats.any((final beat) => beat.number == beatNumber)) {
        beats.add(fallback);
      }
      final spine = acpReplySpine(beats, beatNumber);
      if (spine.isEmpty) return projectAcpShot(<AcpShotBeat>[fallback]);
      return projectAcpShot(spine);
    } on Object {
      return projectAcpShot(<AcpShotBeat>[fallback]);
    }
  }

  /// Chooses the session and the prompt bytes for [cut].
  Future<({String sessionId, String prompt, String? replaceSessionId})>
  _openShot(final AcpShotCut cut) async {
    await _hydrateShots();
    final full = renderAcpShot(cut);
    final match = longestExtendingShot(_shots, cut.numbers);
    if (match != null && _openSessions.contains(match.sessionId)) {
      return (
        sessionId: match.sessionId,
        prompt: renderAcpShot(cut, prefix: match.shown.length),
        replaceSessionId: null,
      );
    }
    await _ensureProcess();
    if (match != null) {
      try {
        final confirmed = await transport.resume(
          match.sessionId,
          workingDirectory: workingDirectory,
        );
        _openSessions.add(confirmed);
        return (
          sessionId: confirmed,
          prompt: renderAcpShot(cut, prefix: match.shown.length),
          replaceSessionId: confirmed == match.sessionId
              ? null
              : match.sessionId,
        );
      } on Object {
        final id = await transport.newSession(workingDirectory);
        _openSessions.add(id);
        return (sessionId: id, prompt: full, replaceSessionId: match.sessionId);
      }
    }
    final id = await transport.newSession(workingDirectory);
    _openSessions.add(id);
    return (sessionId: id, prompt: full, replaceSessionId: null);
  }

  Future<void> _hydrateShots() async {
    if (_shotsHydrated) return;
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) return;
    final loaded = await speaking.store.transact(
      (final tx) => readAcpShotSessions(tx, threadId: thread, actorId: actorId),
    );
    _shots.addAll(loaded);
    _shotsHydrated = true;
  }

  Future<void> _commitShot({
    required final String sessionId,
    required final AcpShotCut cut,
    final String? replaceSessionId,
  }) async {
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null || cut.shown.isEmpty) return;
    final session = AcpShotSession(
      threadId: thread,
      actorId: actorId,
      sessionId: sessionId,
      shown: cut.numbers,
      tip: cut.numbers.last,
    );
    await speaking.store.transact((final tx) {
      if (replaceSessionId != null && replaceSessionId != sessionId) {
        removeAcpShotSession(
          tx,
          threadId: thread,
          actorId: actorId,
          sessionId: replaceSessionId,
        );
      }
      putAcpShotSession(tx, session);
    });
    _shots.removeWhere(
      (final shot) =>
          shot.sessionId == sessionId || shot.sessionId == replaceSessionId,
    );
    _shots.add(session);
  }

  void _publishLive() {
    final snap = _folder.snapshot();
    final thread = _turnThread ?? threadId;
    _live = thread == null || snap.segments.isEmpty
        ? null
        : AcpLiveTurn(
            actorId: actorId,
            threadId: thread,
            segments: snap.segments,
          );
    _setNarration(
      AcpNarrationState.generating,
      detail: _folder.activeToolTitle,
    );
  }

  void _setNarration(final AcpNarrationState state, {final String? detail}) {
    if (_narration.state != state || _narration.detail != detail) {
      _narration = AcpNarration(
        state: state,
        since: DateTime.now().toUtc(),
        detail: detail,
      );
    }
    _activity.poke();
  }

  /// Starts the agent process once. Sessions open later, one per shot.
  /// A failed start retries on the next addressed beat (the error is
  /// named, never swallowed).
  Future<void> _ensureProcess() async {
    if (_processReady) return;
    _status = AcpBridgeStatus.starting;
    await transport.start();
    _processReady = true;
    _status = AcpBridgeStatus.ready;
  }

  RealmWorld? get _speaking => world ?? _service?.world;

  String? get _claimThread {
    final thread = _turnThread ?? threadId;
    if (thread == null || thread.isEmpty) return null;
    return thread;
  }

  Future<bool> _takeClaim(final int beatNumber) {
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) {
      return Future<bool>.value(false);
    }
    return speaking.store.transact(
      (final tx) => takeAcpTurnClaim(
        tx,
        threadId: thread,
        beat: beatNumber,
        actorId: actorId,
        now: DateTime.now().toUtc(),
      ),
    );
  }

  Future<void> _settleClaim(final int beatNumber) {
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) return Future<void>.value();
    return speaking.store.transact((final tx) {
      settleAcpTurnClaim(
        tx,
        threadId: thread,
        beat: beatNumber,
        actorId: actorId,
        now: DateTime.now().toUtc(),
      );
    });
  }

  Future<void> _releaseClaim(final int beatNumber) {
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) return Future<void>.value();
    return speaking.store.transact((final tx) {
      releaseAcpTurnClaim(
        tx,
        threadId: thread,
        beat: beatNumber,
        actorId: actorId,
      );
    });
  }

  Future<void> _say(
    final String text,
    final String author, {
    required final int beatNumber,
    final List<Map<String, Object?>> attachments = const [],
  }) async {
    final speaking = _speaking;
    final thread = _claimThread;
    if (speaking == null || thread == null) return;
    await speaking
        .sessionFor(actorId)
        .say(
          thread,
          text,
          addressedTo: <String>[author],
          addressedReply: true,
          replyTo: beatNumber,
          attachments: attachments,
        );
  }

  /// The scope this bridge's requests belong to. An explicit scope (supplied
  /// by the app when it knows the document path) wins; otherwise the
  /// workspace path + current room are the best available context. A room
  /// without a project is normalized to [PermissionScope.global] by the
  /// factory, so a child part never becomes a cross-project wildcard.
  PermissionScope get _requestScope =>
      permissionScope ??
      PermissionScope(project: workingDirectory, channel: _claimThread);

  void _onPermissionRequest(final AcpBridgePermissionRequest request) {
    if (!_running) {
      // A stopped bridge rejects (reject-first law; the row would have
      // no owner).
      unawaited(request.answer(allow: false));
      return;
    }
    // The smart-policy gate. Only a FINAL allow (a named scoped rule or
    // the coarse stance) bypasses the consent surface. A veto
    // (PermissionDeny) and an undecided request (PermissionEscalate) both
    // fall through to the reject-first card below — deny-by-default stays
    // at the surface, and a veto can never be overridden by a stance.
    final seq = ++_permissionSeq;
    final decision = permissionPolicy.decideCore(
      PermissionRequest(
        id: 'acp-bridge-$actorId-$seq',
        title: request.title,
        kind: PermissionKind.coerce(request.kind),
        wireKindOverride: request.kind,
        details: request.details,
        origin: 'acp-session:$actorId',
        scope: _requestScope,
      ),
      scopedRules: scopedPermissionRules,
    );
    if (decision is PermissionAllow) {
      unawaited(request.answer(allow: true));
      return;
    }
    final sessionId = 'acp-$actorId-$seq';
    _openPermissionIds.add(sessionId);
    final title = request.title.trim();
    AcpBridgeRegistry.addPermission(
      InboxPermission(
        sessionId: sessionId,
        // The agent's own request words; the kind is the fallback fact
        // when the agent sent no title (never an invented one).
        title: title.isNotEmpty ? title : 'acp: ${request.kind ?? 'request'}',
        kind: request.kind,
        since: DateTime.now().toUtc().toIso8601String(),
        actorId: actorId,
        diff: request.details,
        answer: (final allow) async {
          AcpBridgeRegistry.removePermission(sessionId);
          _openPermissionIds.remove(sessionId);
          await request.answer(allow: allow);
        },
      ),
    );
  }
}

/// [ChangeNotifier.notifyListeners] is protected, so the chat poke
/// stays inside the subclass.
final class _TurnActivity extends ChangeNotifier {
  void poke() => notifyListeners();
}
