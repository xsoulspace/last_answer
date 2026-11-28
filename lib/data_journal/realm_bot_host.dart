/// ADR 0023/0024 — the bot host: roster actors with a brain binding
/// become live conversational participants.
///
/// Architecture: ONE dispatcher wake loop listens across the project's
/// threads (under the human's authority — the human's app IS the
/// listening surface) and fans each new beat out to the bot it
/// addresses. A beat addressed to a bot triggers one reply: the bounded
/// thread window becomes the transcript, the roster profile becomes the
/// persona, and the reply is said back under the BOT's own session, so
/// presence accrues from action (ADR 0115 rung 3).
///
/// Why one loop: the realm `wait` poll re-scans the shared journal each
/// tick — N per-bot listeners cost N scans per tick against a journal
/// that also carries the harness's world. One dispatcher + fan-out is
/// the same door-knock at one wake cost.
///
/// Bounds: a bot never answers its own beats, a thread whose tail is one
/// long bot-to-bot chain pauses after [maxConsecutiveBotBeats], and a
/// reply that echoes any of the last few beats — its own OR others' — is
/// dropped (small models echo under repetition pressure).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, visibleForTesting;
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_agents/acp/acp_turn_worker.dart';
import 'package:lastanswer/data_journal/bot_dispatch_loop.dart';
import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_ray.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/ui_chat/actor_brain.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

/// The app's project root as the harness memory module sees it. Project
/// scope is sealed to this workspace; an actor's private log is addressed
/// by its own id (host-injected — a bot cannot write as the human).
final class _AppMemoryWorkspace implements MemoryWorkspaceResolver {
  const _AppMemoryWorkspace(this.root);

  final String root;

  @override
  String contextWorkspace(final String docId) => root;
}

/// Two bots politely addressing each other stop after this many
/// consecutive bot beats in one thread.
const maxConsecutiveBotBeats = 8;

/// The transcript PAGE the reply path loads before the plan picks the
/// window (ADR 0122/0136): the plan's tiers never exceed 24 beats, and
/// the quantized slide never walks back more than one quantum — a full
/// page is a safe horizon for both, and the journal read caps at 128.
const _transcriptPageLimit = 128;

/// Presentation hygiene at the LAST door before a beat is written. The
/// native client already cleans its own output; this is a thin defence for
/// any brain that leaks ChatML tokens or a `<think>` span into a reply.
/// The journal keeps the cleaned answer — a half token is not a fact.
String cleanBotReply(final String text) {
  var out = text.replaceAll(RegExp(r'<\|im_start\|>'), '');
  // Remove a COMPLETE think span BEFORE deleting stray closing tags: the
  // old order made a real `<think>` swallow the answer after it.
  final start = out.indexOf('<think>');
  if (start >= 0) {
    final close = out.indexOf('</think>', start + '<think>'.length);
    out =
        out.substring(0, start) +
        (close < 0 ? '' : out.substring(close + '</think>'.length));
  }
  out = out
      .replaceAll('</think>', '')
      .replaceAll(RegExp(r'<\|im_end\|>'), '')
      .replaceAll(RegExp(r'<\|endoftext\|>'), '');
  // A small cast that reproduces a ChatML turn header leaves the ROLE WORD
  // after the bracket tokens are stripped. A bare role label is template
  // debris, not prose — never let it land as a durable answer.
  out = out
      .split('\n')
      .where(
        (line) => !<String>{
          'user',
          'assistant',
          'system',
        }.contains(line.trim().toLowerCase()),
      )
      .join('\n');
  // Small casts can fall into a repeated-line loop; one shared guard at
  // the write door AND at the read door keeps old runaway beats from
  // re-poisoning later prompts.
  return collapseRepeatedLines(out);
}

/// A small model that sees speaker-named history turns sometimes copies
/// the label into its answer (`EcsaiGuide (you): …`). Strip KNOWN speaker
/// labels before the durable write and before the echo guard, so the beat
/// carries only the actor's own words (ADR 0123 attribution stays in the
/// transcript, not in the reply body).
String stripSpeakerPrefix(String text, Iterable<String> names) {
  var out = text.trimLeft();
  for (final name in names) {
    if (name.isEmpty) continue;
    final label = RegExp.escape(name);
    final match = RegExp(
      '^(?:$label)(?:\\s*\\(you\\))?\\s*:\\s*',
      caseSensitive: false,
    ).firstMatch(out);
    if (match != null) {
      out = out.substring(match.end);
      break;
    }
  }
  return out.trim();
}

/// A tiny cast keeps appending its own name as a signature even after a
/// "no signatures" rule. Remove trailing lines that OPEN with a known
/// actor's name — the answer itself stays verbatim. This is output hygiene
/// at the write door, not a rewrite of history.
String stripTrailingSignature(String text, Iterable<String> names) {
  final lines = text.split('\n').map((line) => line.trim()).toList();
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  while (lines.isNotEmpty) {
    final last = lines.last;
    // `ECSAI-GUIDE`, `EcsaiGuide` and `ecsai-guide` are the same mark to
    // a small cast: compare letter/digit runs, not raw spelling.
    final normalized = last.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final isSignature = names.any((name) {
      final n = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      return n.isNotEmpty && normalized.startsWith(n) && last.length <= 80;
    });
    if (!isSignature) break;
    lines.removeLast();
  }
  return lines.join('\n').trim();
}

/// The in-app lane's context profile per brain grammar (the daemon's
/// per-cast config chain has no LA-side equivalent yet): local MLX
/// models ride the compact tier, hosted brains the owner's standing
/// remote assumption (256k). Pure, so the law tests without a host.
ContextProfile botContextProfileFor(final String brainRef) =>
    brainRef.trim().startsWith('local:')
    ? const ContextProfile(windowTokens: 32000)
    : const ContextProfile.defaults();

/// How many recent thread beats the echo guard compares against.
const echoGuardWindow = 6;

/// Normalizes a beat text for echo comparison: lowercase, whitespace
/// runs collapsed, trimmed. Punctuation case and layout are noise; the
/// words are the signal.
String normalizeReplyText(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// True when an edited profile changes what a live loop EMBODIES: the
/// persona the system prompt builds from (display name, role, custom
/// prompt) or the engine binding ([brainRef] carries the cast AND the
/// sampling query). Editing any of these must rebuild the worker —
/// otherwise an edited brain silently keeps the old engine and an edited
/// persona keeps talking as the old self. Pure, so the rebuild rule
/// tests without a live host.
bool botProfileMateriallyChanged({
  required ActorProfile live,
  required ActorProfile stored,
}) =>
    live.brainRef != stored.brainRef ||
    live.displayName != stored.displayName ||
    live.role != stored.role ||
    live.systemPrompt != stored.systemPrompt;

/// True when [reply] is near-identical to ANY of the [window] most
/// recent [recentBeats] (own OR others' — the observed failure is a bot
/// echoing the human verbatim): an exact normalized match, or containment
/// when the shorter side carries real content (≥ 8 normalized chars —
/// short natural replies like "ok" stay legal). Top-level and pure so it
/// tests without a live brain.
bool isEchoOfRecent({
  required String reply,
  required Iterable<String> recentBeats,
  int window = echoGuardWindow,
}) {
  final normalizedReply = normalizeReplyText(reply);
  if (normalizedReply.isEmpty) return false;
  final beats = recentBeats.map(normalizeReplyText).toList();
  final from = beats.length > window ? beats.length - window : 0;
  for (var i = from; i < beats.length; i++) {
    final beat = beats[i];
    if (beat.isEmpty) continue;
    if (beat == normalizedReply) return true;
    final replyShorter = normalizedReply.length < beat.length;
    final shorter = replyShorter ? normalizedReply : beat;
    final longer = replyShorter ? beat : normalizedReply;
    if (shorter.length >= 8 && longer.contains(shorter)) return true;
  }
  return false;
}

/// Wave 3A — actor activity narration: what one bot is doing RIGHT NOW,
/// one line per actor. The reply loop writes it at each phase change;
/// the People tab and the chat header render it, the state intent
/// exports it. Honest and quiet: no history, no animation — [since]
/// carries the elapsed time.
enum BotNarrationState {
  /// The worker exists but was never addressed.
  idle,

  /// Awake and watching for addressed beats — the quiet normal,
  /// rendered as nothing.
  listening,

  /// A wake landed and the reply cycle is live.
  thinking,

  /// The brain is producing the reply.
  generating,

  /// The cycle failed ([BotNarration.detail] carries the exact status).
  failed,

  /// The echo guard dropped the generated reply.
  droppedEcho,
}

/// One actor's narration line. [detail] is phase-dependent: the thread
/// topic (or the actor being answered) while thinking/generating, the
/// exact status string ('failed: …', 'degraded: …') when failed, 'echo
/// dropped' after a guard drop.
final class BotNarration {
  const BotNarration({
    required this.state,
    required this.since,
    this.detail,
    this.partial,
  });

  final BotNarrationState state;
  final String? detail;

  /// The newest cleaned text so far from a streaming local brain. It is a
  /// LIVE preview on the narration line, never a durable beat — the single
  /// final answer is written once, after the stream completes.
  final String? partial;

  /// When this state began — the UI derives elapsed time from it.
  final DateTime since;

  /// The quiet People-tab line for this narration, null when there is
  /// nothing to say (a listening bot is silence). Elapsed minutes ride
  /// along once the state has held for over a minute.
  String? get statusLine {
    final base = switch (state) {
      BotNarrationState.idle => 'idle',
      BotNarrationState.listening => null,
      BotNarrationState.thinking => 'thinking…',
      BotNarrationState.generating =>
        partial == null || partial!.trim().isEmpty
            ? (detail == null || detail!.isEmpty
                  ? 'generating reply…'
                  : 'generating reply to $detail')
            : 'writing: ${partial!.trim()}',
      BotNarrationState.failed => detail ?? 'failed',
      BotNarrationState.droppedEcho => 'echo dropped',
    };
    if (base == null) return null;
    final minutes = DateTime.now().difference(since).inMinutes;
    return minutes > 0 ? '$base · ${minutes}m' : base;
  }
}

/// Runs the shared dispatcher and the live bot workers.
final class RealmBotHost {
  RealmBotHost({
    required this.world,
    required this.humanActorId,
    required this.resolveOpenRouterApiKey,
    this.resolveCast,
    this.resolveCredential,
    this.resolveSubscription,
    this.createAcpWorker,
    this.daemonOwnsActor,
    this.debugBrainOverride,
    this.onChanged,
    this.onWake,
    this.configReader,
    this.debugStartDispatcher = true,
  });

  /// Debug observability: the LAST dispatch's exact prompt shape, sampling
  /// request, cleanup stages and echo comparison. Debug-only readers (the
  /// inspector trace source) surface it; no durable beat carries it.
  static Map<String, Object?>? lastDispatchPacket;

  /// Test seam: false builds the workers without the shared dispatcher
  /// (rebuild-rule tests never arm its 30s wake timer). Production stays
  /// true — never set from product code.
  @visibleForTesting
  final bool debugStartDispatcher;

  /// Test seam: a brain factory overriding [resolveBrain], so narration
  /// and reply-cycle tests script generations without an engine.
  /// Production stays null — never set from product code.
  @visibleForTesting
  final ActorBrain? Function(ActorProfile actor)? debugBrainOverride;

  final RealmWorld world;

  /// The human actor id: the dispatcher listens under this authority —
  /// the human's app is the listening surface; replies are still said
  /// under each bot's own session.
  final String humanActorId;
  final String? Function() resolveOpenRouterApiKey;

  /// Notified when a bot's status changes (started, failed, stopped).
  final void Function()? onChanged;

  /// Notified once per wake with the fresh beats (the UI subscribes to
  /// this instead of polling the journal itself — one scan, one copier).
  final void Function(List<Map<String, Object?>> beats)? onWake;

  /// Read-only owner config for bot posture. Null keeps the deny-by-
  /// default floor (the read tool only); the shell wires the world's
  /// config document through the chat service.
  final Map<String, Object?>? Function()? configReader;

  /// The posture resolved once at construction from [configReader].
  late final BotToolPosture toolPosture = BotToolPosture.fromConfig(
    configReader?.call(),
  );

  /// G6 — the defer-to-daemon law: when the harness daemon's actor
  /// loops are armed, the actors IT owns (a `cast:` brainRef, or a
  /// durable `brainCast` binding) are answered by the daemon, and this
  /// host stops their in-app loop instead of starting one. ONE answerer
  /// per actor; two is a double-answer. Null = nobody is deferred (the
  /// pre-G6 behavior).
  final bool Function(ActorProfile actor)? daemonOwnsActor;

  /// G6 — the palette rung resolver a `cast:` brainRef rides (the shell
  /// wires it from the world's discovered palette; null = no palette,
  /// a cast ref names nothing).
  final CastBrainDecl? Function(String entryId)? resolveCast;

  /// G6 — credential resolution for palette rungs (env name → value).
  final String? Function(String envName)? resolveCredential;

  /// Subscription providers (ADR 0031). Null refuses every
  /// `subscription:` ref — the actor names nothing this host can run.
  final ResolveSubscription? resolveSubscription;

  /// Builds the ACP session for an `acp:` actor. Null, or a null return,
  /// means that actor has no voice yet (the model is not runnable here).
  final AcpTurnWorker? Function(ActorProfile actor)? createAcpWorker;

  final _loops = <String, _BotLoop>{};
  final _acp = <String, AcpTurnWorker>{};
  final _acpListen = <String, VoidCallback>{};

  /// actorId → one-line status ('listening', 'failed: …').
  Map<String, String> get statuses => {
    for (final entry in _loops.entries) entry.key: entry.value.status,
  };

  /// Wave 3A — actorId → the actor's current activity narration (live
  /// workers only; a stopped or removed worker leaves with its loop).
  /// ACP actors join this map only while thinking, generating, or failed.
  /// Listening and idle stay off it, so the header pulse clears.
  Map<String, BotNarration> get narrations => {
    for (final entry in _loops.entries) entry.key: entry.value.narration,
    for (final entry in _acp.entries) entry.key: ?_acpNarration(entry.value),
  };

  /// In-memory ACP turns, keyed by actor. The chat tail reads this.
  Map<String, AcpLiveTurn> get acpLiveTurns => {
    for (final entry in _acp.entries) entry.key: ?entry.value.liveTurn,
  };

  BotNarration? _acpNarration(final AcpTurnWorker worker) {
    final narration = worker.narration;
    final state = switch (narration.state) {
      AcpNarrationState.thinking => BotNarrationState.thinking,
      AcpNarrationState.generating => BotNarrationState.generating,
      AcpNarrationState.failed => BotNarrationState.failed,
      AcpNarrationState.idle || AcpNarrationState.listening => null,
    };
    if (state == null) return null;
    return BotNarration(
      state: state,
      since: narration.since,
      detail: narration.detail,
    );
  }

  void _listenAcp(final String id, final AcpTurnWorker worker) {
    if (_acpListen.containsKey(id)) return;
    void onActivity() => onChanged?.call();
    worker.activity.addListener(onActivity);
    _acpListen[id] = onActivity;
  }

  void _forgetAcp(final String id, final AcpTurnWorker worker) {
    final listener = _acpListen.remove(id);
    if (listener != null) worker.activity.removeListener(listener);
  }

  /// Debug: the dispatcher's cursor + wake counter (the state intent
  /// surfaces it; never read in product paths).
  Map<String, int> get debugCursor => _wake == null ? const {} : _wake!._cursor;
  int get debugWakes => _wake?._wakes ?? -1;
  int get debugDispatches => _wake?._dispatches ?? -1;

  /// Debug: the live worker object for [actorId], null when none runs —
  /// tests assert a profile edit SWAPS this instance (the rebuild rule);
  /// never read in product paths.
  Object? debugLoopFor(String actorId) => _loops[actorId];

  /// The in-process dispatch shortcut: an app-local say nudges the
  /// dispatcher's drain immediately instead of waiting for the
  /// journal watch's next poll. External appends (daemon actors,
  /// seats) still arrive through the watch on their own cadence.
  void nudgeDispatcher() => _wake?.nudge();

  bool isRunning(String actorId) =>
      _loops.containsKey(actorId) || (_acp[actorId]?.isRunning ?? false);

  /// Aligns the workers with the roster: starts workers for actors with
  /// a resolvable brain, stops workers whose actor left, and REBUILDS a
  /// worker whose profile materially changed ([botProfileMateriallyChanged]
  /// — an owner-approved edit via the actor panel or the Settings pane
  /// must take effect, not silently keep the old brain/persona). The
  /// dispatcher runs while at least one worker exists.
  void syncBots(Iterable<ActorProfile> actors) {
    final wanted = <String>{};
    final acpWanted = <String>{};
    var changed = false;
    for (final actor in actors) {
      if (actor.kind == ActorKind.human) continue;
      final acpModel = parseAcpBrainRef(actor.brainRef);
      if (acpModel != null) {
        // An `acp:` brain stays in this process. A stale cast row does
        // not hand the actor to the daemon.
        acpWanted.add(actor.actorId);
        final existing = _acp[actor.actorId];
        if (existing != null && existing.agentId != acpModel) {
          _forgetAcp(actor.actorId, existing);
          unawaited(existing.stop());
          _acp.remove(actor.actorId);
          changed = true;
        }
        if (!_acp.containsKey(actor.actorId)) {
          final worker = createAcpWorker?.call(actor);
          if (worker != null) {
            _acp[actor.actorId] = worker;
            _listenAcp(actor.actorId, worker);
            changed = true;
          }
        }
        continue;
      }
      if (daemonOwnsActor?.call(actor) == true) continue; // deferred
      final brain =
          debugBrainOverride?.call(actor) ??
          resolveBrain(
            actor.brainRef,
            resolveOpenRouterApiKey: resolveOpenRouterApiKey,
            resolveCast: resolveCast,
            resolveCredential: resolveCredential,
            resolveSubscription: resolveSubscription,
          );
      if (brain == null) continue;
      wanted.add(actor.actorId);
      var existing = _loops[actor.actorId];
      if (existing != null &&
          !existing.isStopped &&
          botProfileMateriallyChanged(live: existing.profile, stored: actor)) {
        _loops.remove(actor.actorId)?.stop();
        existing = null;
        changed = true;
      }
      if (existing == null || existing.isStopped) {
        changed = true;
        final loop = _BotLoop(
          world: world,
          profile: actor,
          brain: brain,
          roster: actors,
          posture: toolPosture,
          onChanged: onChanged,
        );
        _loops[actor.actorId] = loop;
      }
    }
    for (final id in _loops.keys.toSet()) {
      if (!wanted.contains(id)) {
        _loops.remove(id)?.stop();
        changed = true;
      }
    }
    for (final id in _acp.keys.toSet()) {
      if (!acpWanted.contains(id)) {
        final worker = _acp.remove(id);
        if (worker != null) {
          _forgetAcp(id, worker);
          unawaited(worker.stop());
          changed = true;
        }
      }
    }
    if (debugStartDispatcher && (_wake == null || _wake!.isStopped)) {
      _wake = _WakeLoop(host: this)..start();
    }
    // A no-op sync stays quiet. The shell binds the ACP factory on
    // every dependency change, and a notify there steals the landing
    // surface.
    if (changed) onChanged?.call();
  }

  _WakeLoop? _wake;

  void stopBot(String actorId) {
    _loops.remove(actorId)?.stop();
    final worker = _acp.remove(actorId);
    if (worker != null) {
      _forgetAcp(actorId, worker);
      unawaited(worker.stop());
    }
  }

  void stopAll() {
    for (final loop in _loops.values) {
      loop.stop();
    }
    _loops.clear();
    for (final entry in _acp.entries) {
      _forgetAcp(entry.key, entry.value);
      unawaited(entry.value.stop());
    }
    _acp.clear();
    _wake?.stop();
    _wake = null;
  }
}

/// The one door-knock: ride the journal's append watch and drain the
/// exact tail (the daemon dispatcher's own pattern — the watch event is
/// a HINT, `changesSince` is the truth), fan out by addressing.
///
/// Plane convergence (2026-11-07): the dispatcher no longer rides the
/// `wait` verb — its cross-thread scan is project-filtered, and LA rooms
/// are realm-sealed (visible to every actor, project-free, ADR 0121).
/// The byte-offset drain sees EVERY `thread_beats` append in the realm:
/// the human's says, in-app replies, daemon-owned actors and external
/// seats alike.
final class _WakeLoop {
  _WakeLoop({required this.host}) : _bornAt = DateTime.now().toUtc();
  final RealmBotHost host;

  /// ADR 0147 — the channel-policy admission test: a thread with no
  /// `access` key admits everyone (today's law); a `members`-read or
  /// `members`-say thread admits only its participants — a bot outside
  /// them gets neither the beat nor a say that would refuse.
  static bool _threadAdmits(Map<String, Object?> thread, String actorId) {
    final access = thread['access'];
    final read = access is Map ? '${access['read'] ?? 'realm'}' : 'realm';
    final say = access is Map ? '${access['say'] ?? 'realm'}' : 'realm';
    if (read != 'members' && say != 'members') return true;
    final participants = (thread['participants'] as List? ?? const <Object?>[])
        .cast<String>();
    return participants.contains(actorId);
  }

  /// Beats older than the loop's birth never dispatch (a restart never
  /// re-answers history, independent of cursor seeding order).
  final DateTime _bornAt;

  final _cursor = <String, int>{};
  int _wakes = 0;
  int _dispatches = 0;
  bool _stopped = false;
  StreamSubscription<void>? _watchSub;

  /// The journal byte cursor + the drain's re-entrance guard. Nudges
  /// before the seed are no-ops (the first pump drains everything said
  /// since the seed anyway).
  int _offset = 0;
  bool _seeded = false;
  bool _draining = false;
  bool _rerun = false;
  int _failures = 0;

  bool get isStopped => _stopped;

  void start() {
    unawaited(_run());
  }

  void stop() {
    _stopped = true;
    unawaited(_watchSub?.cancel() ?? Future<void>.value());
    _watchSub = null;
  }

  /// The in-process shortcut: a say committed by THIS app drains
  /// immediately instead of waiting for the watch's next poll (external
  /// appends — daemon actors, seats — still ride the watch at its own
  /// cadence, the daemon's pattern).
  void nudge() {
    if (_stopped || !_seeded) return;
    unawaited(_pump());
  }

  Future<void> _run() async {
    final store = host.world.store;
    // Seed at the journal's CURRENT end: history is never re-answered
    // (the born-at guard stays as the second law). The per-thread
    // cursor map seeds alongside for the debug surface.
    _offset = store.journalLength();
    try {
      for (final row in (await host.world.projection.threadRows()).values) {
        final id = row['threadId'];
        final last = row['lastBeat'];
        if (id is String && last is int) _cursor[id] = last;
      }
    } on Object {
      // Debug-surface seeding only; the byte cursor is the truth.
    }
    _seeded = true;

    await _pump();
    if (_stopped) return;
    _watchSub = host.world.watchJournal().listen(
      (_) => unawaited(_pump()),
      onError: (Object e) {
        if (++_failures >= 3) _failLoudly('dispatcher watch');
      },
    );
  }

  /// One drain-to-empty pass with a re-entrance guard: an append that
  /// lands mid-dispatch (a bot's own reply, a second room) sets
  /// [_rerun] and the pass repeats — correctness never relies on the
  /// watch hint, the cursor re-reads the exact tail.
  Future<void> _pump() async {
    if (_draining) {
      _rerun = true;
      return;
    }
    _draining = true;
    final store = host.world.store;
    try {
      do {
        _rerun = false;
        while (!_stopped) {
          final changes = await store.changesSince(_offset);
          if (changes.isEmpty) break;
          final beats = <Map<String, Object?>>[
            for (final record in changes.records)
              for (final mutation in record.mutations)
                if (!mutation.isRemove &&
                    mutation.collection == 'thread_beats' &&
                    mutation.value != null)
                  Map<String, Object?>.from(mutation.value!),
          ];
          _offset = changes.newByteOffset;
          if (beats.isEmpty) continue; // beat-less tail: cursor only
          _wakes++;
          _failures = 0;
          for (final beat in beats) {
            if (_stopped) return;
            final threadId = beat['threadId']! as String;
            final number = beat['beat']! as int;
            _cursor[threadId] = number;
            final addressed = (beat['addressedTo']! as List).cast<String>();
            final author = beat['author']! as String;
            final at = DateTime.tryParse(beat['at'] as String? ?? '');
            if (at != null && at.isBefore(_bornAt)) continue;
            // ADR 0147 — the channel-policy wake filter: a bot that may
            // not READ the thread (closed channel, non-member) or may
            // not SAY in it (members-say, non-member) is never woken to
            // reply — waking it would either leak the beat or make its
            // reply refuse. One row read per beat (the projection's
            // cursor-fed cache); absent key → the open law, unchanged.
            final threadRow = await host.world.projection.threadRow(threadId);
            _dispatches++;
            host.onWake?.call([beat]);
            for (final loop in host._loops.values) {
              if (loop.isStopped || loop.profile.actorId == author) continue;
              if (!addressed.contains(loop.profile.actorId)) continue;
              if (threadRow != null &&
                  !_threadAdmits(threadRow, loop.profile.actorId)) {
                continue;
              }
              // Serialize generation: one worker at a time keeps the
              // MLX engine honest and replies ordered.
              await loop.handleBeat(beat);
              if (_stopped) return;
            }
            for (final worker in host._acp.values) {
              if (!worker.isRunning || worker.actorId == author) continue;
              if (!addressed.contains(worker.actorId)) continue;
              if (threadRow != null &&
                  !_threadAdmits(threadRow, worker.actorId)) {
                continue;
              }
              await worker.handleBeat(beat);
              if (_stopped) return;
            }
          }
        }
      } while (_rerun && !_stopped);
    } on RealmControlStoreException catch (error) {
      if (_stopped) return;
      if (error.code == RealmControlStoreCode.offsetInvalid) {
        // A replaced journal generation: resynchronize at the end.
        _offset = store.journalLength();
      } else if (++_failures >= 3) {
        _failLoudly('dispatcher ${error.code}');
        return;
      }
    } on Object {
      if (_stopped) return;
      if (++_failures >= 3) {
        _failLoudly('dispatcher');
        return;
      }
    } finally {
      _draining = false;
    }
  }

  void _failLoudly(String reason) {
    for (final loop in host._loops.values) {
      loop._setStatus('failed: $reason');
    }
    _stopped = true;
    unawaited(_watchSub?.cancel() ?? Future<void>.value());
    _watchSub = null;
    host.onChanged?.call();
  }
}

/// One bot's reply worker: persona + transcript window + bounds. No
/// listen loop of its own — the dispatcher hands it beats.
final class _BotLoop {
  _BotLoop({
    required this.world,
    required this.profile,
    required this.brain,
    required Iterable<ActorProfile> roster,
    this.posture = const BotToolPosture(),
    this.onChanged,
  }) : _displayNames = {
         for (final actor in roster) actor.actorId: actor.displayName,
       },
       _botActorIds = {
         for (final actor in roster)
           if (actor.kind != ActorKind.human) actor.actorId,
       };

  final RealmWorld world;
  final ActorProfile profile;
  final ActorBrain brain;
  final BotToolPosture posture;
  final Map<String, String> _displayNames;

  /// Actor/project/commons memory, built only when the owner's posture
  /// arms it. Null means the tool is not registered at all.
  HarnessMemoryTools? _memoryFor() => posture.memory
      ? HarnessMemoryTools(backend: _AppMemoryWorkspace(world.root))
      : null;
  final Set<String> _botActorIds;
  final void Function()? onChanged;

  RealmWorldSession? _session;
  bool _stopped = false;
  int _failureStreak = 0;
  String _status = 'idle';
  BotNarration _narration = BotNarration(
    state: BotNarrationState.idle,
    since: DateTime.now().toUtc(),
  );

  bool get isStopped => _stopped;
  String get status => _status;
  BotNarration get narration => _narration;

  /// The string status moves with its coarse narration projection: a
  /// failure (or a degraded generation) lands on `failed` with the exact
  /// status as detail, the living states on their narration verb. The
  /// generation cycle's finer phases (thinking/generating/droppedEcho)
  /// never ride this path — they are set explicitly in [_reply] via
  /// [_setNarration], so the presence derivation keeps reading
  /// 'listening' while a reply is being produced. 'stopped' keeps the
  /// last narration: the loop leaves the map with it.
  void _setStatus(String value) {
    _status = value;
    if (value != 'stopped') {
      final failed =
          value.startsWith('failed:') || value.startsWith('degraded:');
      _narration = BotNarration(
        state: failed ? BotNarrationState.failed : BotNarrationState.listening,
        detail: failed ? value : null,
        since: DateTime.now().toUtc(),
      );
    }
    onChanged?.call();
  }

  /// Wave 3A — a generation-cycle narration phase change. String status
  /// untouched; only the visible narration moves.
  void _setNarration(
    BotNarrationState state, {
    String? detail,
    String? partial,
  }) {
    _narration = BotNarration(
      state: state,
      detail: detail,
      partial: partial,
      since: DateTime.now().toUtc(),
    );
    onChanged?.call();
  }

  void stop() {
    _stopped = true;
    _setStatus('stopped');
  }

  /// Replies to one addressed beat (called by the dispatcher, serialized).
  Future<void> handleBeat(Map beat) async {
    if (_stopped) return;
    final session = _session ??= world.sessionFor(profile.actorId);
    // Wave 3A: the dispatcher wake is visible — thinking starts now,
    // naming the actor being answered until the thread topic is known.
    final wokenByAuthor = beat['author']! as String;
    _setNarration(
      BotNarrationState.thinking,
      detail: _displayNames[wokenByAuthor] ?? wokenByAuthor,
    );
    if (_session != null && _status == 'idle') {
      // First use: write the durable registration (idempotent).
      try {
        await session.register(serves: const ['conversation']);
      } on Object {
        _setStatus('failed: registration');
        return;
      }
      _setStatus('listening');
    }
    await _reply(session, beat);
  }

  /// Deny-by-default registry for one dispatch. The read floor is always
  /// present; every other verb is gated by the owner's config posture.
  /// `thread_read` is the highest-value long-text tool: a small local
  /// brain can pan back to an older beat instead of answering from a
  /// compressed tail. The authority is the BOT's session, never the
  /// human's — visibility is enforced by the kernel read.
  ToolRegistry _toolRegistryFor(RealmWorldSession session, String threadId) {
    final registry = ToolRegistry()
      ..register(
        ToolDef.encode(
          name: const ToolName('thread_read'),
          description:
              'Read a bounded page of beats from a conversation. '
              'Arguments: threadId (optional, defaults to the current '
              'thread), afterBeat (int, default 0), limit (int, max 128). '
              'Returns beat numbers, authors and text with a hasMore flag.',
          execute: (arguments) async {
            final args = arguments is Map
                ? Map<String, Object?>.from(arguments)
                : <String, Object?>{};
            final target = '${args['threadId'] ?? threadId}';
            final after = (args['afterBeat'] as num?)?.toInt() ?? 0;
            final limit = ((args['limit'] as num?)?.toInt() ?? 32).clamp(
              1,
              128,
            );
            final read = await world.conversation().read(
              actor: session.authority,
              threadId: target,
              afterBeat: after < 0 ? 0 : after,
              limit: limit,
            );
            return <String, Object?>{
              'threadId': target,
              'lastBeat': read['lastBeat'],
              'hasMore': read['hasMore'] ?? false,
              'beats': [
                for (final entry in (read['beats']! as List).cast<Map>())
                  <String, Object?>{
                    'beat': entry['beat'],
                    'author': entry['author'],
                    'text': entry['text'],
                  },
              ],
            };
          },
        ),
      );
    // Ranked-ish retrieval in the volatile tail. When the harness world
    // ray index is offline this degrades to a bounded page keyword scan
    // and NAMES the degradation — it never pretends a full ray ran.
    if (posture.ray) {
      registry.register(
        ToolDef.encode(
          name: const ToolName('thread_search'),
          description:
              'Find beats in a conversation by keyword. '
              'Arguments: query (string), threadId (optional), limit '
              '(default 8, max 20). Returns matching beat numbers, '
              'authors and text plus a droppedHits count and the '
              'retrieval mode.',
          execute: (arguments) async {
            final args = arguments is Map
                ? Map<String, Object?>.from(arguments)
                : <String, Object?>{};
            final query = '${args['query'] ?? ''}'.toLowerCase();
            final target = '${args['threadId'] ?? threadId}';
            final limit = ((args['limit'] as num?)?.toInt() ?? 8).clamp(1, 20);
            if (query.isEmpty) {
              return <String, Object?>{
                'error': 'query_required',
                'mode': 'page-only',
              };
            }
            final read = await world.conversation().read(
              actor: session.authority,
              threadId: target,
              limit: 128,
            );
            final beats = (read['beats']! as List)
                .cast<Map<dynamic, dynamic>>();
            final JournalRayResult ray;
            try {
              // The ONE ray algorithm, over relation facts materialized
              // from beats already readable under the bot's authority.
              ray = journalRay(
                threadId: target,
                viewer: profile.actorId,
                query: query,
                beats: [
                  for (final entry in beats) Map<String, Object?>.from(entry),
                ],
                limit: limit,
              );
            } on Object {
              // Reduced fidelity is a NAMED condition, never a silent
              // substitute: the model is told this was a page scan.
              final matches = [
                for (final entry in beats)
                  if ('${entry['text'] ?? ''}'.toLowerCase().contains(query))
                    entry,
              ];
              final hits = matches.take(limit).toList();
              return <String, Object?>{
                'threadId': target,
                'query': query,
                'mode': 'page-only',
                'droppedHits': matches.length - hits.length,
                'hits': [
                  for (final entry in hits)
                    <String, Object?>{
                      'beat': entry['beat'],
                      'author': entry['author'],
                      'text': entry['text'],
                    },
                ],
              };
            }
            return <String, Object?>{
              'threadId': target,
              'query': query,
              'mode': ray.mode,
              'keywordHitsTotal': ray.keywordHitsTotal,
              'droppedHits': ray.keywordHitsDropped,
              'hits': [for (final hit in ray.hits) hit.toJson()],
            };
          },
        ),
      );
    }
    // The harness memory tool with a HOST-INJECTED actor id: a bot can
    // write its own private log and read the project log, but can never
    // write as the human or another actor.
    if (posture.memory) {
      registry.register(
        agentMemoryTool(
          memory: _memoryFor()!,
          actorId: profile.actorId,
          docId: 'realm-actor',
        ),
      );
    }
    if (posture.say) {
      registry.register(
        ToolDef.encode(
          name: const ToolName('say'),
          description:
              'Post a durable reply to a conversation. '
              'Arguments: text (string), threadId (optional), '
              'addressedTo (optional list of actor ids; defaults to the '
              'room minus you). Returns the written beat number.',
          execute: (arguments) async {
            final args = arguments is Map
                ? Map<String, Object?>.from(arguments)
                : <String, Object?>{};
            final names = [..._displayNames.values, profile.displayName];
            final text = stripTrailingSignature(
              stripSpeakerPrefix(cleanBotReply('${args['text'] ?? ''}'), names),
              names,
            );
            if (text.trim().isEmpty) {
              return <String, Object?>{'error': 'text_required'};
            }
            final target = '${args['threadId'] ?? threadId}';
            final read = await world.conversation().read(
              actor: session.authority,
              threadId: target,
              limit: 1,
            );
            final room = [
              for (final participant
                  in (read['participants'] as List? ?? const <Object?>[])
                      .cast<String>())
                if (participant != profile.actorId) participant,
            ];
            final explicit = args['addressedTo'];
            final addressed = explicit is List
                ? explicit.map((id) => '$id').toList()
                : room;
            final writtenBeat = await session.say(
              target,
              text,
              addressedTo: addressed.isEmpty
                  ? <String>[profile.actorId]
                  : addressed,
              addressedReply: true,
            );
            return <String, Object?>{
              'ok': true,
              'threadId': target,
              'beat': writtenBeat,
            };
          },
        ),
      );
    }
    return registry;
  }

  /// One durable tool-activity beat. Best-effort: a refusal here never
  /// fails the dispatch, and the activity is already narrated regardless.
  void _writeToolBeat(
    RealmWorldSession session,
    String threadId,
    BotToolActivity activity,
  ) {
    if (_stopped) return;
    unawaited(() async {
      try {
        await session.say(
          threadId,
          activity.oneLine,
          attachments: [activity.attachment()],
        );
      } on Object {
        // Observability is not the reply's acceptance gate.
      }
    }());
  }

  bool _isToolBeat(Map entry) =>
      BotToolActivity.from(
        entry['attachments'] as List? ?? const <Object?>[],
      ) !=
      null;

  Future<void> _reply(RealmWorldSession session, Map beat) async {
    final threadId = beat['threadId']! as String;
    final author = beat['author']! as String;
    final conversation = world.conversation();
    final current = beat['beat']! as int;
    // The endless-participation law (ADR 0122/0136): load one page, let
    // the PLAN pick the window tier, and slide the window's front only
    // in quantized steps — between slides the transcript is a strict
    // PREFIX-EXTENSION of the previous dispatch's, so the provider's
    // prefix cache serves everything up to the new beat. The thread
    // itself never ends; the window is a viewport, and omitted beats
    // stay whole in the journal (a `thread read` pans back).
    final pageAfter = current > _transcriptPageLimit
        ? current - _transcriptPageLimit
        : 0;
    final Map<String, Object?> read;
    try {
      read = await conversation.read(
        actor: session.authority,
        threadId: threadId,
        afterBeat: pageAfter,
        limit: _transcriptPageLimit,
      );
    } on Object {
      // The transcript read failed: the wake produced no work — back to
      // the quiet listening narration, never stuck on thinking.
      _setNarration(BotNarrationState.listening);
      return;
    }
    final page = (read['beats']! as List).cast<Map>();
    // The frozen head is composed BEFORE the plan resolves (its byte
    // length is the plan's systemChars input) and carries NO reply
    // target — the target rides the grounding tail on the final turn,
    // so the head stays byte-stable per (actor, persona) across
    // dispatches (ADR 0136; also fixes the latent "Reply to <yourself>"
    // when the bot answered its own room).
    // Tool contracts ride the FROZEN head (sorted names, byte-stable per
    // (actor, posture)) so the first streamed round and every later tool
    // round see identical bytes. The registry itself stays host-side.
    final registry = _toolRegistryFor(session, threadId);
    final persona = _persona(
      displayName: _displayNames[profile.actorId] ?? profile.displayName,
      role: profile.role,
    );
    final system =
        '$persona\n${workDiscipline(registry)}\n${_BotLoop.replyOnlyRule}';
    // Exact sizing: the plan now estimates the chars the QUANTIZED window
    // actually carries, and reports the exact omitted count itself. One
    // 30k-char beat can no longer silently decide the tier, and the
    // disclosure line below cannot drift from the projection.
    final beatChars = [
      for (final entry in page) (entry['text']! as String).length,
    ];
    final plan = ContextPlan.resolve(
      profile: botContextProfileFor(profile.brainRef),
      systemChars: system.length,
      promptChars: beatChars.fold<int>(0, (sum, n) => sum + n),
      beatCount: page.length,
      beatChars: beatChars,
      absoluteBeatCount: current,
    );
    final windowStart = quantizedWindowStart(
      beatCount: current,
      windowBeats: plan.windowBeats,
    );
    final window = [
      for (final entry in page)
        if ((entry['beat']! as int) > windowStart) entry,
    ];
    // Bot-chain guard: a thread whose tail is one long bot-to-bot
    // exchange pauses this bot until a non-bot word arrives.
    var trailingBotBeats = 0;
    for (final entry in window.reversed) {
      // Tool-activity beats are observability, not bot chatter: they do
      // not advance the chain guard.
      if (_isToolBeat(entry)) continue;
      if (!_botActorIds.contains(entry['author'])) break;
      trailingBotBeats++;
    }
    if (trailingBotBeats >= maxConsecutiveBotBeats) {
      _setNarration(BotNarrationState.listening);
      return;
    }

    // Reply grounding: the ADDRESSED beat rides as the FINAL user turn,
    // speaker-prefixed. The viewport line is emitted whenever the window
    // is narrower than the page — NOT merely when the plan stepped a tier
    // down — and names the exact pan route. All of it rides the volatile
    // tail; the head stays byte-stable.
    final addressedText = (beat['text']! as String).trim();
    final currentBeat = beat['beat']! as int;
    final replyingTo = _displayNames[author] ?? author;
    final panRoute =
        'thread_read(threadId:$threadId, afterBeat:0, '
        'limit:${plan.omittedBeats})';
    final disclosure = viewportDisclosure(
      omittedBeats: plan.omittedBeats,
      shownBeats: window.length,
      panRoute: panRoute,
    );
    // Oversized HISTORY beats get the same head+tail projection and named
    // pan route as tool results; the addressed beat is the question and
    // always stays whole. Consecutive same-author beats then fold into
    // one speaker turn, so a thought sent in several messages arrives as
    // one utterance (durable beats are untouched).
    final historyBeats = [
      for (final entry in window)
        if (entry['beat'] != currentBeat) entry,
    ];
    final projected = [
      for (final entry in historyBeats)
        DispatchBeat(
          beat: entry['beat']! as int,
          author: '${entry['author'] ?? ''}',
          // A historical bot runaway is NOT rewritten in the journal, but
          // it must not be fed back as N assistant turns: collapse it in
          // the view before projecting (the journal stays verbatim).
          text: projectDispatchSpan(
            text: _botActorIds.contains(entry['author'])
                ? collapseRepeatedLines(entry['text']! as String)
                : entry['text']! as String,
            budget: plan.resultBudgetChars,
            panRoute:
                'thread_read(threadId:$threadId, '
                'beat:${entry['beat']})',
          ).text,
        ),
    ];
    final groups = groupDispatchBeats(
      beats: projected,
      selfActorId: profile.actorId,
      displayName: (id) => _displayNames[id] ?? id,
      // Small local casts imitate a visible `(you)` label; their own
      // turns stay assistant turns, just without the quoted label.
      labelSelf: false,
    );
    final grounding =
        '$replyingTo: $addressedText'
        '${disclosure.isEmpty ? '' : '\n$disclosure'}';
    final turns = [
      for (final group in groups)
        BrainTurn(fromMe: group.fromMe, content: group.render()),
      BrainTurn(fromMe: false, content: grounding),
    ];
    // Actor memory rides the VOLATILE TAIL, never the frozen head: a
    // bounded 480-byte wake keeps the prefix cache intact (the daemon
    // precedent). It is inserted BEFORE the addressed beat, which must
    // remain the final turn.
    if (posture.memory) {
      try {
        final wake = await _memoryFor()!.execute(<String, Object?>{
          'op': 'wake',
          'docId': 'realm-actor',
          'actor': profile.actorId,
          'scope': 'actor',
          'budgetBytes': 480,
        });
        final lines = (wake['lines'] as List? ?? const <Object?>[])
            .map((line) => '$line')
            .where((line) => line.trim().isNotEmpty)
            .toList();
        if (lines.isNotEmpty) {
          turns.insert(
            turns.length - 1,
            BrainTurn(
              fromMe: false,
              content: '(from memory) ${lines.join('\n')}',
            ),
          );
        }
      } on Object {
        // No memory log yet is a quiet first run, never a failed reply.
      }
    }
    // Wave 3A: the brain is about to run — the narration names WHAT it
    // works on (the thread topic; a topic-less thread keeps the actor).
    final topic = '${read['topic'] ?? ''}';
    _setNarration(
      BotNarrationState.generating,
      detail: topic.isNotEmpty ? topic : replyingTo,
    );
    final String reply;
    try {
      // The native Qwen STREAM path ignores temperature/repetitionPenalty
      // (pure argmax) and strips think spans per delta. For a 0.8B cast
      // that is the signature-loop root cause, so the DURABLE answer comes
      // from the sampled non-streaming path. Streaming stays a preview for
      // brains whose stream actually honors the binding.
      final ref = profile.brainRef.trim();
      final sampledPath = ref.startsWith('local:') || ref == 'cast:qwen';
      final buffer = StringBuffer();
      final stream = sampledPath
          ? null
          : brain.streamGenerate(system: system, turns: turns);
      if (stream != null) {
        await for (final slice in stream) {
          buffer.write(slice);
          final candidate = buffer.toString().trim();
          final envelopeIntent =
              candidate.startsWith('{') ||
              candidate.startsWith('[') ||
              candidate.contains('```');
          _setNarration(
            BotNarrationState.generating,
            detail: topic.isNotEmpty ? topic : replyingTo,
            // Never narrate raw tool JSON as if it were an answer.
            partial: envelopeIntent ? null : cleanBotReply(candidate),
          );
        }
      }
      final generated =
          await BotDispatchLoop(
            brain: brain,
            registry: registry,
            posture: posture,
            resultBudgetChars: plan.resultBudgetChars,
            onActivity: (line) =>
                _setNarration(BotNarrationState.generating, detail: line),
            onToolBeat: posture.toolBeats
                ? (activity) => _writeToolBeat(session, threadId, activity)
                : null,
          ).run(
            system: system,
            turns: turns,
            // No greedy seed for local casts: round one must use the sampled
            // generateWithTools path.
            seedText: buffer.isEmpty ? null : buffer.toString(),
          );
      final knownNames = [..._displayNames.values, profile.displayName];
      reply = stripTrailingSignature(
        stripSpeakerPrefix(cleanBotReply(generated.text), knownNames),
        knownNames,
      );
      if (generated.usedTools) {
        _setNarration(
          BotNarrationState.generating,
          detail: '${generated.toolCalls.length} tool call(s)',
          partial: reply,
        );
      }
      // Debug-only dispatch packet for the inspector trace — no prompt
      // text or model output is ever written into a durable beat.
      RealmBotHost.lastDispatchPacket = <String, Object?>{
        'actor': profile.actorId,
        'threadId': threadId,
        'brainRef': profile.brainRef,
        'sampledPath': sampledPath,
        'systemChars': system.length,
        'turns': turns.length,
        'rounds': generated.rounds,
        'tools': generated.toolCalls,
        'rawChars': generated.text.length,
        'cleaned': reply,
        'at': DateTime.now().toUtc().toIso8601String(),
      };
      _failureStreak = 0;
    } on BrainUnavailable catch (error) {
      _setStatus('failed: ${error.reason}');
      return;
    } on BrainGenerationFailed catch (error) {
      _failureStreak++;
      // The code alone was the 2026-11-18 blind spot: `native_engine`
      // names the LANE, the message names the REASON (the client's
      // StateError text — load refusal numbers, native error). The
      // message rides the narration truncated; the room reads why.
      final reason = error.message.length <= 140
          ? error.message
          : '${error.message.substring(0, 140)}…';
      _setStatus(
        _failureStreak >= 3
            ? 'failed: ${error.code} · $reason'
            : 'degraded: ${error.code} · $reason',
      );
      return;
    } on Object {
      _failureStreak++;
      _setStatus('degraded: generate');
      return;
    }
    if (_stopped) return;
    if (reply.isEmpty) {
      _setStatus('listening');
      return;
    }
    // Small-model echo guard: a reply that merely repeats any of the
    // last few beats (own OR others', normalized) is dropped — keeping
    // the thread from filling with copies. Dropped echoes count nothing
    // as failure; the bot stays 'listening' and the narration says what
    // happened to the reply.
    if (isEchoOfRecent(
      reply: reply,
      // Exclude the addressed beat: an instruction like "reply with
      // exactly TOKEN" puts TOKEN in that beat, and comparing against it
      // would drop the correct answer as an echo. Compare against EARLIER
      // history only (and never tool-activity rows).
      recentBeats: [
        for (final entry in historyBeats)
          if (!_isToolBeat(entry)) entry['text']! as String,
      ],
    )) {
      _setStatus('listening');
      _setNarration(BotNarrationState.droppedEcho, detail: 'echo dropped');
      return;
    }
    // Channel semantics (ADR 0024): a reply addresses the WHOLE room
    // minus the speaker — the asker first, but every other participant
    // hears it too, so two bots can hold an addressed exchange in one
    // thread. In a two-member DM this is exactly the asker. Bounded by
    // the bot-chain guard above.
    final room = [
      for (final participant
          in (read['participants'] as List? ?? const <Object?>[])
              .cast<String>())
        if (participant != profile.actorId) participant,
    ];
    try {
      // Verbatim write law (ADR 0138 D5): the reply lands as generated
      // — the LA-side 8KB clamp is retired with the kernel plane's;
      // size is a read problem (windows, summaries, zoom), never a
      // write squeeze.
      await session.say(
        threadId,
        reply,
        addressedTo: room.isEmpty ? <String>[author] : room,
        addressedReply: true,
      );
      // Boundary note: a CONCRETE actor-scope fact, never transcript text
      // and never a commons broadcast (ADR 0096 privacy law). Best-effort
      // — a failed note warns and never fails the task.
      if (posture.memory) {
        try {
          await _memoryFor()!.execute(<String, Object?>{
            'op': 'note',
            'docId': 'realm-actor',
            'actor': profile.actorId,
            'scope': 'actor',
            'threadId': threadId,
            'text':
                'Replied in thread $threadId'
                '${topic.trim().isEmpty ? '' : ' about ${topic.trim()}'}.',
          });
        } on Object {
          // Memory is an enrichment, not the reply's acceptance gate.
        }
      }
      _setStatus('listening');
    } on DurableRealmRefusal catch (refusal) {
      _setStatus('failed: ${refusal.code}');
    } on Object {
      _setStatus('degraded: say');
    }
  }

  /// The system prompt for one reply — the FROZEN HEAD (ADR 0136):
  /// byte-stable per (actor, persona), carrying NO reply target (the
  /// target rides the grounding tail on the final turn), so the
  /// provider's prefix cache extends across dispatches instead of
  /// cold-starting per author. An owner-authored persona
  /// ([ActorProfile.systemPrompt], editable in the actor panel and the
  /// Settings pane) IS the prompt verbatim — the one-line reply
  /// discipline below is still appended, because those bounds are the
  /// host's, not the persona's. Without one, today's synthesized shape.
  String _persona({required String displayName, required String role}) {
    if (profile.systemPrompt.isNotEmpty) {
      return '${profile.systemPrompt}\n$_replyDiscipline';
    }
    final roleLine = role.isEmpty ? '' : '\nRole: $role.';
    return 'You are $displayName, a participant in a shared '
        'conversation.$roleLine'
        '\n$_replyDiscipline';
  }

  /// The one-line reply discipline every persona carries: the bounds
  /// that keep a small model conversational (one message, answer the
  /// addressed beat, no echoes, no meta). A const string on purpose —
  /// any interpolation here destabilizes the frozen head.
  String get _replyDiscipline =>
      'Reply with ONE short conversational message. '
      'The last message names who you are answering. '
      'Never repeat a message that was already said. '
      'No name labels, no signatures, no roleplay directions.';

  /// Recency matters more than position for a 0.8B cast: the tool contracts
  /// are appended after the persona, so the reply-only rule rides AFTER
  /// them, last in the system head. Const, so the prefix stays byte-stable.
  static const String replyOnlyRule =
      'FINAL REPLY RULE: write ONLY your answer sentence — no name, no '
      'label, no signature, no repeated lines.';
}
