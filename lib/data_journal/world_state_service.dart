/// Phase 1d — the world's read model for the shell chrome (docs/design/
/// ecsai-modelscope-first-priority-2026-11-05.md G2–G5): ONE dynamic
/// assembly of the facts the status edge, the landing inbox and the
/// Models surface render.
///
/// Dynamic by law (the owner's Zed rule): the model palette is NEVER a
/// hardcoded cast. It is DISCOVERED from the config chain — the user's
/// explicit config-root override, else the device-global
/// `~/.xsoulspace/config.json` (the owner's 2026-11-19 law: ALWAYS the
/// global config by default; a local config is preserved for
/// overrides, so LA never follows a checkout's file, the daemon's
/// authority row, or an ancestor walk-up) — and parsed with the
/// harness's OWN parser (`parsePaletteConfig`), so a refusal is the
/// harness's named code, verbatim. Health merges from the daemon's
/// `palette_health.json` (ADR 0119); the escalation ladder from
/// `realm_actor_escalation`; tasks and telemetry from the realm journal
/// the app already holds a store on; permissions and verdicts from the
/// live session registry.
///
/// Process telemetry + read-only journal projections, never world
/// authority: every absence degrades to a named quiet state. The writes
/// are the supervised WORLD converge — the resident DAEMON only (harness
/// ADR 0156: the daemon starts the executor on demand and the executor
/// leaves when the queue drains), the validated palette-config save, and
/// the thin work-item verbs that ride the in-process seat tool as the
/// device human (ADR 0154/0155) — every one answering an envelope, never
/// an exception in the UI.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:lastanswer/data_agents/acp/acp_bridge_registry.dart';
import 'package:lastanswer/data_agents/supervised/supervised_world.dart';
import 'package:lastanswer/data_journal/journal_contracts.dart';
import 'package:lastanswer/data_journal/palette_lanes.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/ui_chat/actor_brain.dart';
import 'package:lastanswer/ui_chat/palette_health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

export 'package:lastanswer/data_journal/journal_contracts.dart'
    show ActorTelemetry;

/// One palette rung, merged: the config declaration × the daemon's
/// health verdict × the escalation ladder × the delegation choice.
@immutable
final class WorldRung {
  const WorldRung({
    required this.id,
    required this.role,
    required this.primary,
    required this.builtin,
    this.provider,
    this.model,
    this.health,
    this.ladderNext,
  });

  /// The palette entry id (`modelscope_qwen38max`) — the only id the
  /// world's verbs accept.
  final String id;

  /// `generative` | `decision`.
  final String role;
  final bool primary;

  /// A composition-root built-in lane (`qwen`, `lfm`,
  /// `apple_foundation_afm`, …) — the local lanes.
  final bool builtin;

  final String? provider;
  final String? model;

  /// The daemon's health verdict, null when the health file names no
  /// entry (an unknown rung has no verdict — honest absence).
  final PaletteBrainHealth? health;

  /// The escalation ladder's next rung, when the global config declares
  /// one for this entry.
  final String? ladderNext;

  String get healthStatus => health?.status ?? 'unknown';

  /// An on-device lane (native engine, loopback decision or Apple
  /// Foundation): builtin AND a family the composition root serves
  /// locally. `builtin` alone is NOT the local fact — the composition
  /// root's `jev`/`open_router` builtins ride the HOSTED OpenRouter
  /// lane, and an unknown builtin claims nothing (the lane mirror in
  /// `palette_lanes.dart`, 2026-11-15).
  bool get isLocal => builtin && builtinLaneIsLocal(builtinLaneFamily(id));
}

/// One durable-task row, projected from the realm journal's
/// `durable_tasks` collection (ADR 0118 D3: the queue record is the
/// delegation's authority).
@immutable
final class WorldTaskRow {
  const WorldTaskRow({
    required this.taskId,
    required this.state,
    required this.task,
    required this.terminal,
    this.modelId,
    this.summary,
    this.at,
    this.addressees = const [],
    this.visibility,
    this.projectId,
    this.actorId,
    this.cancelRequested = false,
  });

  final String taskId;

  /// The world's own state word (`queued`, `leased`, `started`,
  /// `verifying`, `succeeded`, `failed`, `cancelled`, `unknown`).
  final String state;

  /// The delegated sentence.
  final String task;

  /// True when the world reached a terminal state.
  final bool terminal;

  final String? modelId;

  /// The terminal record's result summary or failure reason, when set.
  final String? summary;

  /// Best-known timestamp (terminal `at`, else the row's own).
  final String? at;

  final List<String> addressees;

  /// ADR 0151 — the task's declared access dimension: `actor`
  /// (individual to the addressed peer), `workspace` (per project) or
  /// `realm` (global). Null on rows that predate the declaration: those
  /// read as the workspace default, never as "unknown", because the
  /// pre-ADR `list` already showed them to the project.
  final String? visibility;

  /// The project scope the task is sealed to (ADR 0107) — the board's
  /// workspace filter key. Null = the row predates scope rows (honest
  /// absence renders as "unscoped").
  final String? projectId;

  /// The actor that admitted the task — the board's origin attribution
  /// (human vs agent delegation at a glance).
  final String? actorId;

  /// A durable cancel riding a still-running task — an attention fact
  /// (the work may have physical effects; the request waits on it).
  final bool cancelRequested;

  bool get running => !terminal;
}

/// ADR 0154 / ADR 0155 — one work item (an idea, a goal or a task),
/// projected from the realm journal's `work_items` collection. An item
/// IS a thread of beats; the row is the harness's own fold of that
/// thread (a projection rewritten with every typed beat), read here
/// VERBATIM — LA adds no state of its own and never edits the row.
@immutable
final class WorkItemRow {
  const WorkItemRow({
    required this.itemId,
    required this.threadId,
    required this.kind,
    required this.status,
    required this.actorId,
    required this.addressees,
    required this.cites,
    required this.dependsOn,
    required this.acceptance,
    required this.acceptanceState,
    required this.wish,
    required this.attempts,
    this.title,
    this.firstLine,
    this.statusReason,
    this.statusBy,
    this.statusAt,
    this.statusSuccessor,
    this.statusBlockedOn = const <String>[],
    this.verdictBy,
    this.verdictNote,
    this.owner,
    this.projectId,
    this.visibility,
    this.parentId,
    this.supersededBy,
    this.definitionOfDone,
    this.createdAt,
    this.updatedAt,
    this.attemptCount,
    this.latestState,
    this.legacy = false,
  });

  final String itemId;

  /// The item's conversation thread; EMPTY for an adopted pre-item run
  /// record, which has no thread until its first write.
  final String threadId;

  /// `idea` | `goal` | `task` (the harness `WorkItemKind` wire word).
  final String kind;

  /// The one-line title stored verbatim; null when the item has none —
  /// an absent key, never a body shortened to look like one (ADR 0154
  /// §5).
  final String? title;

  /// The body's first line — a DISPLAY affordance for an untitled item.
  /// The whole body is the thread's first beat and is read whole through
  /// [WorldStateService.itemShow]; nothing stored is ever shortened.
  final String? firstLine;

  /// idea: `active|abandoned`; goal: `active|achieved|abandoned`; task:
  /// `open|blocked|verified|failed|superseded` (the default lifecycle's
  /// words, harness ADR 0155 §5).
  final String status;
  final String? statusReason;
  final String? statusBy;
  final String? statusAt;

  /// The successor a `superseded` status beat named.
  final String? statusSuccessor;

  /// What a `blocked` status beat named as the block's cause (item ids).
  final List<String> statusBlockedOn;

  /// The review verdict's author and note, when a verdict was given.
  final String? verdictBy;
  final String? verdictNote;

  /// The item's declared owner, when it has one (the creator by
  /// default; null is the row's own absence).
  final String? owner;

  /// The creator.
  final String actorId;
  final String? projectId;

  /// `actor|workspace|realm` (ADR 0151); null on a row declaring none.
  final String? visibility;
  final List<String> addressees;
  final String? parentId;
  final List<String> cites;
  final List<String> dependsOn;
  final String? supersededBy;

  /// `{kind: none|check|structural|review, ...}` verbatim.
  final Map<String, Object?> acceptance;

  /// `unverified|accepted|rejected`.
  final String acceptanceState;
  final String? definitionOfDone;

  /// A goal with no definition of done.
  final bool wish;

  /// The `durable_tasks` ids of the item's attempts (a retry is a new
  /// one; empty for an idea, a goal, or a task that never ran).
  final List<String> attempts;
  final String? createdAt;
  final String? updatedAt;

  /// Open work (the orientation raycast's reading): `active`, `open` or
  /// `blocked`.
  bool get isOpen =>
      status == 'active' || status == 'open' || status == 'blocked';

  /// How many attempts the item has. A row read from the harness list
  /// knows the count, not the ids; the ids are the detail's.
  int get attemptTotal => attemptCount ?? attempts.length;

  /// The latest attempt's queue state (`queued`, `leased`, `started`,
  /// settled words) when the list row carried one.
  final String? latestState;

  /// The number of attempts when the row came from the harness list.
  final int? attemptCount;

  /// True for a pre-item queue row the harness list adopts read-only: a
  /// run record with no item thread. Its status is DERIVED from the
  /// queue state (queued → open, succeeded → verified, anything else
  /// → failed: an unproven outcome is a visible failure).
  final bool legacy;

  /// An attempt holds a lease right now.
  bool get inProgress => latestState == 'leased' || latestState == 'started';
}

/// ADR 0156 §6 — whether an EXECUTOR is live, read off the journal's
/// presence row (`coordination/executor`, the harness
/// `executorPresenceReport` shape). The executor (the scheduler and its
/// actor processes) starts on demand and leaves when the queue drains,
/// so "not live" is a normal resting state that names its reason.
@immutable
final class WorldExecutor {
  const WorldExecutor({
    this.live = false,
    this.schedulerId,
    this.pid,
    this.since,
    this.updatedAt,
    this.reason,
  });

  factory WorldExecutor.fromRow(
    final Map<String, Object?>? row, {
    final DateTime? now,
  }) {
    final report = executorPresenceReport(row, now: now);
    return WorldExecutor(
      live: report['live'] == true,
      schedulerId: report['schedulerId'] as String?,
      pid: report['pid'] as int?,
      since: report['since'] as String?,
      updatedAt: report['updatedAt'] as String?,
      reason: report['reason'] as String?,
    );
  }

  /// No executor ever wrote a presence row.
  static const WorldExecutor none = WorldExecutor(reason: 'no_executor');

  /// Running AND heartbeating (a running row older than the harness's
  /// 45 s staleness bound reads as not live).
  final bool live;
  final String? schedulerId;
  final int? pid;

  /// When the executor's current run started.
  final String? since;
  final String? updatedAt;

  /// Why no executor is live: its own exit reason, `executor_stale` (a
  /// running row that stopped heartbeating) or `no_executor`. Null live.
  final String? reason;
}

/// ADR 0156 §6 — queue health, the status edge's reading: how many
/// attempts run, how many wait in the queue, how many open items are
/// addressed to the seated human, and whether an executor is live.
@immutable
final class WorldQueueHealth {
  const WorldQueueHealth({
    required this.running,
    required this.queued,
    required this.waitingOnYou,
    required this.executorLive,
  });

  /// Attempts leased or started (not terminal, past the queue).
  final int running;

  /// Attempts admitted and waiting for an executor.
  final int queued;

  /// Open items that name the seated human among their addressees.
  final int waitingOnYou;

  /// Whether an executor is live right now ([WorldStateService.executor]
  /// names the reason when not).
  final bool executorLive;

  /// Nothing running, nothing queued, nothing addressed to the human.
  bool get quiet => running == 0 && queued == 0 && waitingOnYou == 0;
}

/// The status words the default lifecycle (harness ADR 0155 §5,
/// `goal_vector_v1`) gives one item kind — the menu an item surface
/// offers. The harness owns the vocabulary; an item under another
/// lifecycle refuses a foreign word by name and the surface renders the
/// refusal with the list of known words.
List<String> workStatusVocabulary(final String kind) {
  final parsed = WorkItemKind.parse(kind);
  if (parsed == null) return const <String>[];
  final words = const GoalVectorLifecycle().statusesFor(parsed).toList();
  words.sort();
  return words;
}

/// One pending permission from the live session registry (Lane A — the
/// in-app agent-doc sessions; the reject-first inbox rows).
@immutable
final class InboxPermission {
  const InboxPermission({
    required this.sessionId,
    required this.title,
    required this.answer,
    this.kind,
    this.since,
    this.actorId,
    this.diff,
  });

  final String sessionId;
  final String title;
  final String? kind;
  final String? since;

  /// 2c — the ASKING ACTOR (the session's origin actor id, unresolved):
  /// the change card is attributed, never an anonymous "SYS". Null when
  /// the session carries no actor identity (honest absence).
  final String? actorId;

  /// 2c — the proposed change's unified diff, when the pending
  /// round-trip carries one (the meaning review proposal, exact-matched
  /// to the pending permission by proposalId+effectDigest upstream).
  /// Null = no diff to show; the card stays a title-only interrupt.
  final String? diff;

  /// Answers the round-trip through the session's own handle (allow =
  /// the write proceeds; reject = it never lands).
  final Future<void> Function(bool allow) answer;
}

/// 2c — the tolerant diff finder: the review proposal nests its unified
/// diff under the host's own payload shape (`result.proposal.diff`
/// today); the walk names the FACT (the first `diff` string), never the
/// path, and is bounded (a display read, never an unbounded descent).
String? _firstDiffString(final Object? node, [final int depth = 0]) {
  if (node == null || depth > 6) return null;
  if (node is Map) {
    final direct = node['diff'];
    if (direct is String && direct.isNotEmpty) return direct;
    for (final value in node.values) {
      final found = _firstDiffString(value, depth + 1);
      if (found != null) return found;
    }
    return null;
  }
  if (node is List) {
    for (final value in node) {
      final found = _firstDiffString(value, depth + 1);
      if (found != null) return found;
    }
  }
  return null;
}

/// One last-verdict row: a session's verdict/spend projection or a
/// durable task's terminal record.
@immutable
final class WorldVerdictRow {
  const WorldVerdictRow({
    required this.id,
    required this.state,
    required this.line,
    this.spend,
    this.at,
  });

  final String id;

  /// `succeeded` / `failed` / `cancelled` / a session verdict word.
  final String state;

  /// One honest line (the summary, the verdict text).
  final String line;

  final String? spend;
  final String? at;
}

/// The daemon's arm state (G2's one-click converge).
enum WorldArmState { idle, arming, error }

/// How the app starts agents. The PROCESS is an implementation detail of
/// acting agents: the human chooses WHEN they may start, never which
/// binary runs. Persisted; [AgentsMode.whenNeeded] is the first-entry
/// default — notes, ideas and chat never need a helper.
enum AgentsMode { whenNeeded, always, off }

extension AgentsModeWire on AgentsMode {
  String get wireName => switch (this) {
    AgentsMode.whenNeeded => 'whenNeeded',
    AgentsMode.always => 'always',
    AgentsMode.off => 'off',
  };

  static AgentsMode? parse(final Object? value) => switch (value) {
    'whenNeeded' => AgentsMode.whenNeeded,
    'always' => AgentsMode.always,
    'off' => AgentsMode.off,
    _ => null,
  };
}

/// One pending human decision to turn agents on. Published by
/// [WorldStateService.requestAgents] and answered by the shell's single
/// decision sheet; the completer is the hand-off, never a second source
/// of truth. Answering twice is a no-op.
final class AgentsConsentRequest {
  AgentsConsentRequest() : _done = Completer<bool>();

  final Completer<bool> _done;
  bool answered = false;

  Future<bool> get answer => _done.future;

  void resolve(final bool allow) {
    if (answered) return;
    answered = true;
    if (!_done.isCompleted) _done.complete(allow);
  }
}

/// The health lanes (daemon process + journal executor presence) have no
/// notification stream of their own — unlike the journal's shared
/// `watchLogGrowth`. This is the ONE named long safety refresh for those
/// lanes; it is NOT a UI driver. The journal refreshes on append.
const Duration kAgentsHealthSafetyRefresh = Duration(seconds: 60);

/// The world's read model + the ONE write seam (arm/stop/restart the
/// supervised daemon, save a validated palette config).
final class WorldStateService extends ChangeNotifier {
  WorldStateService({
    this._store,
    PaletteHealthStore? health,
    this.debugDoctor,
    this.debugWorldHome,
    this.debugDeviceHome,
  }) : _health = health ?? PaletteHealthStore() {
    debugInstances.add(this);
    unawaited(_loadConfigRoot());
    unawaited(_loadAgentsMode());
  }

  /// Debug seam for the observability MCP tool (like RealmChatService's):
  /// the newest live service answers; a disposed service does not invent
  /// world state.
  static final List<WorldStateService> debugInstances = <WorldStateService>[];

  /// The device home the config chain reads (tests pin it so the
  /// operator's real global file never leaks into a fixture — the
  /// production answer is [RealmWorld.deviceHome]).
  final String? debugDeviceHome;

  /// The user-chosen config root (2026-11-18 v3.2, refined by the
  /// owner's 2026-11-19 law): where `.xsoulspace/config.json` is read
  /// from FIRST. Null = the device-global `~/.xsoulspace` — ALWAYS the
  /// default; a workspace-local config applies only through this
  /// explicit override, never by walking up or by following the
  /// daemon's authority row. Persisted across runs.
  static const String _configRootPrefsKey = 'ecsai.configRootOverride';
  String? _configRootOverride;
  String? get configRootOverride => _configRootOverride;

  set configRootOverride(final String? value) {
    final trimmed = value?.trim();
    final next = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (next == _configRootOverride) return;
    _configRootOverride = next;
    unawaited(_persistConfigRoot(next));
    unawaited(refresh());
  }

  Future<void> _loadConfigRoot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_configRootPrefsKey);
      if (stored == null || stored.isEmpty || stored == _configRootOverride) {
        return;
      }
      _configRootOverride = stored;
      unawaited(refresh());
    } on Object {
      // A closed prefs lane keeps the session override only — never a
      // crash over a preference.
    }
  }

  Future<void> _persistConfigRoot(final String? value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_configRootPrefsKey);
      } else {
        await prefs.setString(_configRootPrefsKey, value);
      }
    } on Object {
      // Same honesty: persistence failure degrades to session-only.
    }
  }

  // ---- agents lifecycle (the human's WHEN, never the process) ----

  static const String _agentsModePrefsKey = 'ecsai.agentsMode';
  AgentsMode _agentsMode = AgentsMode.whenNeeded;

  /// Read once at construction, beside the config root — an unreadable
  /// preference keeps the first-entry default (never a silent `off`).
  Future<void> _loadAgentsMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final parsed = AgentsModeWire.parse(prefs.getString(_agentsModePrefsKey));
      if (parsed == null || parsed == _agentsMode) return;
      _agentsMode = parsed;
      _notifyIfChanged();
    } on Object {
      // A closed prefs lane keeps the session value — same honesty law.
    }
  }

  AgentsMode get agentsMode => _agentsMode;

  set agentsMode(final AgentsMode value) {
    if (value == _agentsMode) return;
    _agentsMode = value;
    unawaited(_persistAgentsMode(value));
    _notifyIfChanged();
  }

  Future<void> _persistAgentsMode(final AgentsMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_agentsModePrefsKey, mode.wireName);
    } on Object {
      // Session-only degradation, identical to the config-root law.
    }
  }

  /// The ONE pending consent decision, null when no decision waits. The
  /// shell listens through [notifyListeners] and shows exactly one sheet.
  AgentsConsentRequest? _pendingConsent;
  AgentsConsentRequest? get pendingAgentsConsent => _pendingConsent;

  /// Why agents did not start on the last real need — named, so the work
  /// item can say why it waits instead of silently stalling.
  String? _agentsWaitReason;
  String? get agentsWaitReason => _agentsWaitReason;

  /// The web report's `unsupported` answer (no process runtime here).
  /// The chrome renders "Agents are unavailable here" from this fact.
  bool _agentsUnsupported = false;
  bool get agentsUnsupported => debugAgentsUnsupported ?? _agentsUnsupported;

  /// Test seam: pins the web-unsupported fact in a VM widget test.
  @visibleForTesting
  bool? debugAgentsUnsupported;

  /// Test seam: auto-answer a published consent (a hermetic view without
  /// a shell has no decision sheet to answer it).
  @visibleForTesting
  bool? debugAutoAnswerConsent;

  /// A real need for acting agents. NEVER called by plain notes, ideas
  /// or chat. Returns false honestly (no process spawn) when refused;
  /// the reason rides [agentsWaitReason].
  ///
  /// A decision is published once and shared by every concurrent caller.
  /// Once the human answers, `whenNeeded` arms through the EXISTING
  /// `armWorld()` seam — every named refusal/finding stays verbatim.
  Future<bool> requestAgents() async {
    if (_daemonLive) {
      _agentsWaitReason = null;
      return true;
    }
    if (kIsWeb || (debugAgentsUnsupported ?? false)) {
      // The supervised adapter's web stub answers `unsupported: true`
      // (no dart:io): report the capability gap, never a silent no-op.
      _agentsUnsupported = true;
      _agentsWaitReason = 'agents_unavailable_here';
      _notifyIfChanged();
      return false;
    }
    switch (_agentsMode) {
      case AgentsMode.off:
        _agentsWaitReason = 'agents_mode_off';
        _notifyIfChanged();
        return false;
      case AgentsMode.always:
        final report = await armWorld();
        final ok = report['ok'] == true;
        if (!ok) {
          _agentsWaitReason = '${report['bounce'] ?? 'world_arm_failed'}';
        }
        return ok;
      case AgentsMode.whenNeeded:
        final existing = _pendingConsent;
        final fresh = existing == null;
        final request = existing ?? AgentsConsentRequest();
        if (fresh) {
          _pendingConsent = request;
          _agentsWaitReason = 'agents_consent_pending';
          // A hermetic test without a shell answers BEFORE publish, so
          // no orphan sheet ever opens (the shell skips answered ones).
          final auto = debugAutoAnswerConsent;
          if (auto != null) request.resolve(auto);
          _notifyIfChanged();
        }
        final allow = await request.answer;
        if (identical(_pendingConsent, request)) {
          _pendingConsent = null;
          _notifyIfChanged();
        }
        if (!allow) {
          _agentsWaitReason = 'agents_consent_declined';
          _notifyIfChanged();
          return false;
        }
        final report = await armWorld();
        final ok = report['ok'] == true;
        if (!ok) {
          _agentsWaitReason = '${report['bounce'] ?? 'world_arm_failed'}';
        }
        return ok;
    }
  }

  /// Test seam: replaces the host doctor probe (file IO) with a fixed
  /// report map (`daemon` + `daemonExe` sections).
  @visibleForTesting
  final Map<String, Object?> Function(String workspace)? debugDoctor;

  /// Test seam: pins the realm world home (production derives it from
  /// [RealmWorld.realmControlStorePath]).
  @visibleForTesting
  final String? debugWorldHome;

  RealmControlStore? _store;
  final PaletteHealthStore _health;
  Timer? _poll;
  bool _refreshing = false;

  // ---- daemon (the doctor truth, the same `ecsai --status` serves) ----

  bool _daemonLive = false;
  int? _daemonPid;
  String? _daemonStartedAt;
  bool? _daemonBinaryStale;
  String? _daemonExePath;
  bool _daemonExePresent = false;
  String? _worldHome;
  String? _harnessRoot;

  bool get daemonLive => _daemonLive;
  int? get daemonPid => _daemonPid;
  String? get daemonStartedAt => _daemonStartedAt;
  bool? get daemonBinaryStale => _daemonBinaryStale;

  /// The AOT daemon artifact the arm converges (`build/ecsai_daemon.exe`
  /// under the harness root), null when the doctor found none — the arm
  /// then refuses by name instead of guessing a binary.
  String? get daemonExePath => _daemonExePath;

  /// The realm world home the daemon serves (`~/.xsoulspace/worlds/local`
  /// shape); null until the first refresh resolved it.
  String? get worldHome => _worldHome ?? debugWorldHome;

  /// The harness checkout root the doctor resolved (`artifacts.root`,
  /// the `ECSAID_ROOT` / walk-up law) — an informational fact since ADR
  /// 0156 (the resident daemon resolves its own executor from its own
  /// executable; the arm refuses nothing on this root); null when
  /// unresolved.
  String? get harnessRoot => _harnessRoot;

  // ---- executor (the demand-driven executor's presence, ADR 0156 §6) ----

  WorldExecutor _executor = WorldExecutor.none;

  /// Whether an executor is live — the journal's own presence row
  /// (`coordination/executor`), never an oka registry lease: since ADR
  /// 0156 the resident daemon starts the executor on demand and it
  /// leaves when the queue drains, so no Last Answer component owns it.
  /// False is a normal resting state — read [executor] for the reason.
  bool get executorLive => executor.live;

  /// The executor's presence: live, since when, and — when not live —
  /// the named reason.
  WorldExecutor get executor => debugExecutorOverride ?? _executor;

  /// Test seam: overrides the executor presence projection (the journal
  /// wrote no row in a hermetic test). Never set from product.
  @visibleForTesting
  WorldExecutor? debugExecutorOverride;

  // ---- arm state (G2) ----

  WorldArmState _armState = WorldArmState.idle;
  String? _armError;
  List<String> _armFindings = const [];
  Map<String, Object?>? _lastArmReport;

  WorldArmState get armState => _armState;
  String? get armError => _armError;
  List<String> get armFindings => _armFindings;
  Map<String, Object?>? get lastArmReport => _lastArmReport;

  // ---- palette (dynamic — the config chain, never a hardcoded cast) ----

  PaletteConfig? _palette;
  String? _paletteConfigPath;
  String? _paletteAbsence;
  Map<String, String> _ladder = const {};
  List<WorldRung> _rungs = const [];
  String? _selectedRungId;

  /// The parsed palette declaration, null when no config declares one.
  PaletteConfig? get palette => _palette;

  /// The config file the palette was discovered in (the editor's
  /// target), null when none declares `model_palette`.
  String? get paletteConfigPath => _paletteConfigPath;

  /// Why no palette is shown — the harness's own refusal code when the
  /// document failed to parse (`palette_malformed_config: …`), null when
  /// the palette is present or simply undeclared.
  String? get paletteAbsence => _paletteAbsence;

  /// The escalation ladder (`rung → next rung`) from the device-global
  /// config's `realm_actor_escalation`.
  Map<String, String> get ladder => _ladder;

  /// Every declared rung, merged with health + ladder, in cast order.
  List<WorldRung> get rungs => _rungs;

  /// The rung the human picked for delegation this session (G3: the
  /// delegate surface shows the rung it will use); null = the world's
  /// primary default.
  String? get selectedRungId => _selectedRungId;

  void selectRung(final String? rungId) {
    if (_selectedRungId == rungId) return;
    _selectedRungId = rungId;
    _notifyIfChanged();
  }

  /// The declared primary generative rung (what a delegation without an
  /// explicit `modelId` lands on — G3's "degraded primary visible
  /// BEFORE the send").
  WorldRung? get primaryRung {
    final id = _palette?.primaryGenerative?.id;
    if (id == null) return null;
    for (final rung in _rungs) {
      if (rung.id == id) return rung;
    }
    return null;
  }

  /// G6 — the wire facts of one palette rung, for the `cast:` brainRef
  /// grammar (actor_brain): the declaration's provider transport,
  /// endpoint and credential env NAME, exactly as the config document
  /// declares them. Null when the palette names no such entry.
  CastBrainDecl? castDeclFor(final String entryId) {
    final config = _palette;
    if (config == null) return null;
    final entry = config.entry(entryId);
    if (entry == null) return null;
    if (entry.builtin) {
      return CastBrainDecl(id: entryId, model: entryId, transport: 'builtin');
    }
    final provider = entry.provider == null
        ? null
        : config.provider(entry.provider!);
    final model = entry.model == null ? null : provider?.model(entry.model!);
    return CastBrainDecl(
      id: entryId,
      model: entry.model ?? '',
      providerId: entry.provider,
      transport: provider?.transport.wireName ?? 'openrouter',
      baseUrl: provider?.baseUrl,
      credentialEnv: provider?.credentialEnv,
      maxOutputTokens: model?.maxOutputTokens,
      reasoningEffort: model?.reasoningEffort,
      includeReasoning: model?.includeReasoning,
    );
  }

  /// The transport wire name a cast rung rides (wave N2): null for a
  /// composition-root builtin (the lane mirror names its family) or an
  /// unknown rung — the editor's reasoning tiers resolve through this,
  /// keeping the brain lane host-import-free.
  String? transportOfRung(final String rungId) {
    final config = _palette;
    if (config == null) return null;
    final entry = config.entry(rungId);
    if (entry == null || entry.builtin || entry.provider == null) {
      return null;
    }
    return config.provider(entry.provider!)?.transport.wireName;
  }

  /// The generative rungs as brain declarations (the actor picker's
  /// palette section, G6).
  List<CastBrainDecl> get generativeDecls => [
    for (final rung in _rungs)
      if (rung.role == 'generative') ?castDeclFor(rung.id),
  ];

  /// The raw durable row of one task, VERBATIM (wave N5: the detail
  /// pane's source — journal truth, never a re-summary).
  Future<Map<String, Object?>?> taskDetail(final String taskId) async {
    final store = _store;
    if (store == null) return null;
    final row = await store.read('durable_tasks', taskId);
    return row == null ? null : Map<String, Object?>.from(row);
  }

  /// The queue's control events for one task: verbatim rows in store
  /// order (the event shape is the queue's own; the pane renders it
  /// raw, so a future field never needs a UI migration).
  Future<List<Map<String, Object?>>> taskEvents(final String taskId) async {
    final store = _store;
    if (store == null) return const <Map<String, Object?>>[];
    final rows = await store.scan('control_task_events');
    return <Map<String, Object?>>[
      for (final entry in rows.entries)
        if ('${(entry.value as Map)['taskId']}' == taskId ||
            entry.key.startsWith('$taskId#'))
          Map<String, Object?>.from(entry.value as Map),
    ];
  }

  /// The owner's cancel through the queue's OWN verb (ADR 0114: the
  /// request is durable; work that never began is cancelled outright).
  /// A bounce renders VERBATIM — the refusal names its input.
  Future<Map<String, Object?>> taskCancel(final String taskId) async {
    final store = _store;
    if (store == null) {
      return const <String, Object?>{'ok': false, 'bounce': 'realm_not_ready'};
    }
    try {
      final record = await DurableTaskQueue(
        store: store,
      ).requestCancel(taskId, reason: 'owner_cancelled_from_last_answer');
      await refresh();
      return <String, Object?>{'ok': true, 'state': record.state.name};
    } on Object catch (error) {
      return <String, Object?>{'ok': false, 'bounce': '$error'};
    }
  }

  // ---- work items (ADR 0154 / ADR 0155: an item is a thread of beats) ----
  //
  // THIN by the module-reuse law (the palette verbs' precedent): every
  // item read and write below rides the host's own in-process durable
  // participation dispatcher (`DurableRealmTools.invoke` → the `task`
  // tool), so the item's law — who may read, who may move which status,
  // what a verdict closes — is the harness's, never a copy here. A
  // refusal lands as the harness's envelope (`ok: false` + its bounce
  // code); a transport surprise lands as a named outcome. Nothing throws
  // into the UI, and a successful write re-reads the journal so every
  // projection answers from the beats it just wrote.

  /// The device human's authority — the ONE the item verbs ride. The
  /// chat service owns the identity (the roster's stable human id); the
  /// shell wires this seam exactly like the chat service's own G6 seams.
  /// Null = no human is seated yet, and every item verb answers
  /// `realm_not_ready` rather than writing as somebody else.
  ProfileActorAuthority? Function()? humanAuthority;

  /// The seated human's actor id, null until one is.
  String? get humanActorId => humanAuthority?.call()?.actor;

  /// `task show` — the EXACT record: the item, its links, its attempts
  /// with their timelines, the conversation's tail and — for a queued
  /// attempt — the named reason it is not running. The harness's own
  /// visibility law applies: a `workspace` item of another project, or
  /// an `actor` item addressed to others, answers `task_not_visible`.
  Future<Map<String, Object?>> itemShow(final String itemId) =>
      _itemVerb('show', {'taskId': itemId}, writes: false);

  /// Every beat of the item's thread, oldest first, VERBATIM — the
  /// cursor-fed projection the chat surface reads (the `show` envelope
  /// carries only the last 24). An unreadable thread is an empty list.
  Future<List<Map<String, Object?>>> itemBeats(final String threadId) async {
    final store = _store;
    if (store == null) return const <Map<String, Object?>>[];
    try {
      return await conversationProjectionFor(store).beatsOfThread(threadId);
    } on Object {
      return const <Map<String, Object?>>[];
    }
  }

  /// `task say` — a CONTRIBUTION on the item's thread (any reader may
  /// post). [addressedTo] names readers the item already addresses;
  /// posting never widens who can read.
  Future<Map<String, Object?>> itemSay(
    final String itemId,
    final String text, {
    final List<String> addressedTo = const <String>[],
  }) => _itemVerb('say', {
    'taskId': itemId,
    'text': text,
    if (addressedTo.isNotEmpty) 'addressedTo': addressedTo,
  });

  /// `task status` — one status beat. The creator may set any word of
  /// the kind's vocabulary; somebody addressed moves the work words only
  /// (`item_status_acceptance_only` names the refusal). [successor] is
  /// required by the `superseded` word.
  Future<Map<String, Object?>> itemStatus(
    final String itemId,
    final String status, {
    final String? reason,
    final String? successor,
  }) => _itemVerb('status', {
    'taskId': itemId,
    'status': status,
    if (reason != null && reason.isNotEmpty) 'reason': reason,
    if (successor != null && successor.isNotEmpty) 'successor': successor,
  });

  /// `task verdict` — a review verdict (the acceptance word lands here,
  /// never by the executor's own status).
  Future<Map<String, Object?>> itemVerdict(
    final String itemId,
    final bool accepted, {
    final String? note,
  }) => _itemVerb('verdict', {
    'taskId': itemId,
    'verdict': accepted ? 'accept' : 'reject',
    if (note != null && note.isNotEmpty) 'note': note,
  });

  /// `task create` — an idea, a goal or a task with its thread in one
  /// transaction. ALWAYS `runnable: false`: this in-process path binds
  /// no palette, so a runnable create would be refused; an item that
  /// must run is delegated from a seat that holds the palette.
  Future<Map<String, Object?>> itemCreate({
    required final String kind,
    required final String task,
    final String? title,
    final String? parentId,
    final String? definitionOfDone,
    final List<String> cites = const <String>[],
  }) => _itemVerb('create', {
    'kind': kind,
    'task': task,
    if (title != null && title.isNotEmpty) 'title': title,
    if (parentId != null && parentId.isNotEmpty) 'parentId': parentId,
    if (definitionOfDone != null && definitionOfDone.isNotEmpty)
      'definitionOfDone': definitionOfDone,
    if (cites.isNotEmpty) 'cites': cites,
    'runnable': false,
  });

  /// `task cancel` — the creator withdraws the work: every attempt still
  /// in flight is cancelled and, once nothing runs, the item closes.
  Future<Map<String, Object?>> itemCancel(final String itemId) =>
      _itemVerb('cancel', {'taskId': itemId});

  /// `task compose` — a summary beat on [itemId] that `summarizes` its
  /// [children]'s beats (the sources stay where they are).
  Future<Map<String, Object?>> itemCompose(
    final String itemId,
    final String text,
    final List<String> children,
  ) => _itemVerb('compose', {
    'taskId': itemId,
    'text': text,
    'children': children,
  });

  /// `task guide` — the creator's STEERING of the executing cast (harness
  /// ADR 0154 §3), creator-only: an addressee who posts here is refused
  /// by name (`guidance_not_owner`) and should post a contribution.
  Future<Map<String, Object?>> itemGuide(
    final String itemId,
    final String text, {
    final String? requestId,
  }) => _itemVerb('guide', {
    'taskId': itemId,
    'text': text,
    if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
  });

  /// `task retry` — a NEW attempt on the item (the first run of a task
  /// created without a cast, or a retry after a failure). Bounded like
  /// any run: a frozen check and an exact cast, so it answers the
  /// harness's named refusal when this in-process seat binds neither
  /// (`delegation_verification_unbound`, `model_palette_unbound`) — the
  /// surface renders it and points at a delegated run.
  Future<Map<String, Object?>> itemRetry(
    final String itemId, {
    final List<String> addressees = const <String>[],
    final String? note,
  }) => _itemVerb('retry', {
    'taskId': itemId,
    if (addressees.isNotEmpty) 'addressees': addressees,
    if (note != null && note.isNotEmpty) 'note': note,
  });

  /// `task resolve` — the owner's decision on an `unknown` attempt
  /// (harness ADR 0156 §5): [confirm] settles the attempt as succeeded
  /// (the effect happened), else it settles as failed and the item
  /// retries as a new attempt.
  Future<Map<String, Object?>> itemResolve(
    final String itemId,
    final String attemptId, {
    required final bool confirm,
    final String? note,
  }) => _itemVerb('resolve', {
    'taskId': itemId,
    'attemptId': attemptId,
    'decision': confirm ? 'confirm' : 'discard',
    if (note != null && note.isNotEmpty) 'note': note,
  });

  /// `task link` — one typed link beat: [link] is a harness
  /// `WorkLinkType` wire word (`cites`, `parent`, `dependsOn`;
  /// `supersededBy` rides a status beat and is refused here by name).
  Future<Map<String, Object?>> itemLink(
    final String itemId, {
    required final String link,
    required final String to,
    final String? note,
  }) => _itemVerb('link', {
    'taskId': itemId,
    'link': link,
    'to': to,
    if (note != null && note.isNotEmpty) 'note': note,
  });

  Future<Map<String, Object?>> _itemVerb(
    final String op,
    final Map<String, Object?> args, {
    final bool writes = true,
  }) async {
    final store = _store;
    final seat = humanAuthority?.call();
    if (store == null || seat == null) {
      return const <String, Object?>{'ok': false, 'bounce': 'realm_not_ready'};
    }
    try {
      final tools = DurableRealmTools(
        store: store,
        queue: DurableTaskQueue(store: store),
        // The palette LA discovered (the harness's own parser, the
        // device-global chain) — a `retry` admits its attempt against
        // it exactly as a seat does. The verification policy stays
        // UNBOUND: only a run without a declared oracle needs it, and
        // such a run answers the harness's named
        // `delegation_verification_unbound` — rendered, never hidden.
        palette: _palette,
      );
      final envelope = await tools.invoke(seat, 'task', {'op': op, ...args});
      if (envelope['ok'] == true && writes) await _refreshJournalNow();
      return envelope;
    } on Object catch (error) {
      return <String, Object?>{
        'ok': false,
        'bounce': 'item_verb_failed',
        'refusal': '$error',
      };
    }
  }

  // ---- journal projections (tasks, telemetry) ----

  List<WorldTaskRow> _tasks = const [];
  Map<String, ActorTelemetry> _telemetryByActor = const {};

  List<WorkItemRow> _workItems = const [];

  /// The work items of the WHOLE journal of this device (ADR 0154/0155),
  /// oldest first — never filtered by visibility (the boards' law: LA
  /// shows the realm it holds; the item's own read refuses what the human
  /// may not open, by name, and the surface renders that refusal).
  List<WorkItemRow> get workItems => debugWorkItemsOverride ?? _workItems;

  /// Test seam: overrides the journal item projection (widget tests bind
  /// no journal rows). Never set from product.
  @visibleForTesting
  List<WorkItemRow>? debugWorkItemsOverride;

  /// Open items, newest first (a backlog reads most recent first).
  List<WorkItemRow> get openWorkItems => <WorkItemRow>[
    for (final item in workItems)
      if (item.isOpen) item,
  ].reversed.toList();

  /// ADR 0156 §6 — queue health for the status edge and the Work screen.
  WorldQueueHealth get queueHealth {
    var queued = 0;
    var running = 0;
    for (final task in tasks) {
      if (task.terminal) continue;
      if (task.state == 'queued') {
        queued += 1;
      } else {
        running += 1;
      }
    }
    final human = humanActorId;
    var waitingOnYou = 0;
    if (human != null) {
      for (final item in workItems) {
        if (item.isOpen && item.addressees.contains(human)) waitingOnYou += 1;
      }
    }
    return WorldQueueHealth(
      running: running,
      queued: queued,
      waitingOnYou: waitingOnYou,
      executorLive: executor.live,
    );
  }

  /// Test seam: overrides the journal task projection (widget tests bind
  /// no journal rows). Never set from product.
  @visibleForTesting
  List<WorldTaskRow>? debugTasksOverride;

  /// Durable-task rows, running first, then most recent terminal.
  List<WorldTaskRow> get tasks => debugTasksOverride ?? _tasks;

  List<WorldTaskRow> get runningTasks => [
    for (final task in tasks)
      if (task.running) task,
  ];

  /// The newest telemetry row per actor (cache-hit %, rounds, stalled).
  /// Test seam: overrides the journal telemetry projection (widget
  /// tests bind no journal rows). Never set from product.
  @visibleForTesting
  Map<String, ActorTelemetry>? debugTelemetryOverride;

  Map<String, ActorTelemetry> get telemetryByActor =>
      debugTelemetryOverride ?? _telemetryByActor;

  // ---- session registry projections (permissions, verdicts) ----

  List<InboxPermission> _permissions = const [];
  List<WorldVerdictRow> _verdicts = const [];

  /// Test seams: override the registry projections (a permission needs a
  /// live session handle; tests bind the row shape directly). Never set
  /// from product.
  @visibleForTesting
  List<InboxPermission>? debugPermissionsOverride;
  @visibleForTesting
  List<WorldVerdictRow>? debugVerdictsOverride;

  /// Open Lane-A permissions across the live sessions (reject-first
  /// rows of the landing inbox), plus the ACP bridge rows (item 2e):
  /// registry rows are session facts, bridge rows are device-local
  /// facts of this app run — both honest, one shape, one list.
  List<InboxPermission> get permissions => <InboxPermission>[
    ...(debugPermissionsOverride ?? _permissions),
    ...AcpBridgeRegistry.permissions.value,
  ];

  /// Last verdicts: session verdict/spend lines plus the newest terminal
  /// durable tasks, most recent first.
  List<WorldVerdictRow> get verdicts => debugVerdictsOverride ?? _verdicts;

  /// The attention count the status edge renders: open permissions plus
  /// running/queued tasks (the operator's ambient awareness, redesign
  /// §2.1).
  int get attentionCount => permissions.length + runningTasks.length;

  // ---- polling ----

  /// The ONE long safety refresh for the lanes with NO notification
  /// stream (the doctor's daemon facts and the journal's executor
  /// presence). The journal/task/telemetry lanes refresh on append via
  /// [_journalWatch] on the shared `watchLogGrowth` stream — a short
  /// periodic poll is a bad pattern here and is deliberately absent.
  /// The shell calls [refresh] explicitly once at start; this timer only
  /// catches a hand-edited, silent daemon record.
  void startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(kAgentsHealthSafetyRefresh, (_) {
      unawaited(refresh());
    });
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  /// The dirty-flag guard: a notify only when a projected fact moved.
  /// Widgets below the edge rebuild on every notification, so a burst of
  /// identical journal hints (or a health pass that changed nothing)
  /// must not mint a new frame. The signature is a SERIALIZED projection
  /// of every fact chrome reads; functions (permission answers) and
  /// widget-affect-free object identities are deliberately excluded.
  String _lastProjectionSignature = '';

  String _projectionSignature() => jsonEncode(<Object?>[
    _daemonLive,
    _daemonPid,
    _daemonStartedAt,
    _daemonBinaryStale,
    _daemonExePath,
    _daemonExePresent,
    _worldHome,
    _harnessRoot,
    _executor.live,
    _executor.pid,
    _executor.schedulerId,
    _executor.reason,
    _armState.name,
    _armError,
    _armFindings,
    _lastArmReport,
    _palette?.primaryGenerative?.id,
    _paletteConfigPath,
    _paletteAbsence,
    _ladder,
    [for (final rung in _rungs) '${rung.id}:${rung.healthStatus}'],
    _selectedRungId,
    [for (final task in tasks) '${task.taskId}:${task.state}:${task.summary}'],
    [
      for (final item in workItems)
        '${item.itemId}:${item.status}:${item.latestState}',
    ],
    [
      for (final entry in telemetryByActor.entries)
        '${entry.key}:${entry.value.rounds}:${entry.value.stalled}',
    ],
    [
      for (final permission in permissions)
        '${permission.sessionId}:${permission.title}',
    ],
    [for (final verdict in verdicts) '${verdict.id}:${verdict.state}'],
    _agentsMode.wireName,
    _pendingConsent == null,
    _agentsWaitReason,
    _agentsUnsupported,
  ]);

  bool _disposed = false;

  void _notifyIfChanged() {
    // A prefs load or a journal watch hint can land after teardown.
    if (_disposed) return;
    final signature = _projectionSignature();
    if (signature == _lastProjectionSignature) return;
    _lastProjectionSignature = signature;
    notifyListeners();
  }

  /// One read pass. Never throws: every lane degrades to its named
  /// quiet state (telemetry is not authority).
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      _refreshDaemon();
      await _refreshJournal();
      _refreshPalette();
      _refreshSessions();
    } on Object catch (error) {
      // A failed pass keeps the previous projection; the edge renders
      // the last known truth rather than flapping.
      debugPrint('world_state refresh failed: $error');
    } finally {
      _refreshing = false;
    }
    _notifyIfChanged();
  }

  // ---- daemon ----

  String _resolveWorldHome() =>
      debugWorldHome ??
      Directory(RealmWorld.realmControlStorePath()).parent.path;

  void _refreshDaemon() {
    final workspace = _resolveWorldHome();
    Map<String, Object?> report;
    try {
      if (debugDoctor case final doctor?) {
        report = doctor(workspace);
      } else {
        // The harness root rides EXPLICITLY (the CLI's own law — the
        // 2026-11-18 arm finding): without it the doctor's artifact
        // section resolves nothing and the arm refuses
        // `daemon_artifact_absent` forever, even on a fresh build.
        final typed = collectEcsaiDoctorReport(
          workspace: workspace,
          harnessRoot: resolveDoctorHarnessRoot(),
        );
        report = typed.toJson();
      }
    } on Object {
      return; // an unreadable doctor keeps the last known daemon state
    }
    final daemon = report['daemon'];
    if (daemon is Map) {
      _daemonLive = daemon['live'] == true;
      _daemonPid = daemon['pid'] as int?;
      _daemonStartedAt = daemon['residentStartedAt'] as String?;
      _daemonBinaryStale = daemon['binaryStaleVsArtifact'] as bool?;
      final home = daemon['worldHome'];
      if (home is String && home.isNotEmpty) _worldHome = home;
    }
    final artifacts = report['artifacts'];
    if (artifacts is Map && artifacts['daemon'] is Map) {
      final exe = artifacts['daemon']! as Map;
      _daemonExePresent = exe['present'] == true;
      _daemonExePath = exe['path'] as String?;
    }
    if (artifacts is Map) {
      final root = artifacts['root'];
      _harnessRoot = root is String && root.isNotEmpty ? root : null;
    }
  }

  /// Test seam: replaces the supervised converge the arm performs (a
  /// test never spawns a daemon nor touches the real oka registry); the
  /// value is the report the arm renders. Never set from product.
  @visibleForTesting
  Future<Map<String, Object?>> Function({
    required String daemonExecutablePath,
    String? workspaceHint,
    String? daemonLogPath,
  })?
  debugStartWorld;

  /// G2 — the one-click arm: converges the machine's world through the
  /// supervised adapter (oka_supervisor SDK) in ONE pass — the resident
  /// DAEMON only (readiness gate = the owner pointer's live pid). Since
  /// harness ADR 0156 the daemon itself starts the executor when queued
  /// work may run (resolving it from its own executable under the
  /// harness checkout), so the arm asks for no scheduler entrypoint, no
  /// Dart runtime and no harness root. Honest receipts: `alreadyRunning`
  /// is success, findings render, and a missing AOT artifact refuses BY
  /// NAME (`daemon_artifact_absent`) — never a spinner without an end.
  Future<Map<String, Object?>> armWorld() async {
    if (_armState == WorldArmState.arming) return _lastArmReport ?? const {};
    final exe = _daemonExePath;
    if (!_daemonExePresent || exe == null || exe.isEmpty) {
      const finding =
          'build/ecsai_daemon.exe was not found under the harness root — '
          'build the AOT daemon first (the app never downloads one).';
      _armState = WorldArmState.error;
      _armError = 'daemon_artifact_absent';
      _armFindings = const [finding];
      _notifyIfChanged();
      return {
        'ok': false,
        'bounce': 'daemon_artifact_absent',
        'component': ecsaiDaemonComponentId,
        'components': supervisedWorldComponentIds,
      };
    }
    _armState = WorldArmState.arming;
    _armError = null;
    _armFindings = const [];
    _notifyIfChanged();
    try {
      final home = worldHome ?? _resolveWorldHome();
      final debugStart = debugStartWorld;
      final report = debugStart != null
          ? await debugStart(
              daemonExecutablePath: exe,
              workspaceHint: home,
              daemonLogPath: '$home/daemon-app.log',
            )
          : await startSupervisedWorld(
              daemonExecutablePath: exe,
              workspaceHint: home,
              daemonLogPath: '$home/daemon-app.log',
            );
      _lastArmReport = report;
      // The web stub's named `unsupported` answer surfaces as "Agents
      // are unavailable here" — never a silent no-op. A successful
      // converge clears the last reason the work was waiting on.
      _agentsUnsupported = report['unsupported'] == true;
      if (report['ok'] == true) _agentsWaitReason = null;
      _armState = report['ok'] == true
          ? WorldArmState.idle
          : WorldArmState.error;
      if (_armState == WorldArmState.error) {
        _armError = '${report['bounce'] ?? 'world_arm_failed'}';
        _armFindings = [
          for (final finding in (report['findings'] as List? ?? const []))
            '$finding',
        ];
      }
      await refresh();
      return report;
    } on Object catch (error) {
      _armState = WorldArmState.error;
      _armError = '$error';
      _armFindings = const [];
      _notifyIfChanged();
      return {'ok': false, 'bounce': '$error'};
    }
  }

  /// Stops the machine's world through the same supervised ladder: the
  /// daemon (record-driven, with the pointer-pid SIGTERM fallback). The
  /// executor is the daemon's own (ADR 0156) and is left to leave by
  /// itself when its work is done.
  Future<Map<String, Object?>> stopWorld() async {
    try {
      final report = await stopSupervisedWorld(
        workspace: worldHome ?? _resolveWorldHome(),
      );
      await refresh();
      return report;
    } on Object catch (error) {
      return {'ok': false, 'bounce': '$error'};
    }
  }

  /// Restart = the verified stop ladder, then one converge pass (the
  /// palette editor's "restart world" affordance, G7 first step).
  Future<Map<String, Object?>> restartWorld() async {
    await stopWorld();
    return armWorld();
  }

  // ---- journal ----

  StreamSubscription<void>? _journalWatch;
  bool _journalRefreshing = false;
  bool _journalRerun = false;

  Future<void> _refreshJournal() async {
    final store = _store ??= (debugWorldHome == null
        ? (await RealmWorld.open())?.store
        : null);
    if (store == null) return;
    _attachJournalWatch(store);
    try {
      final tasks = await store.scan('durable_tasks');
      // The terminal record lives in its own collection (the queue's ONE
      // terminal writer, `durable_task_results`); the task row carries
      // only the state word and the settle stamp.
      final results = await store.scan('durable_task_results');
      _tasks = _projectTasks(tasks, results);
    } on Object {
      // An unreadable journal keeps the previous task projection.
    }
    try {
      final telemetry = await store.scan(toolLoopTelemetryCollection);
      _telemetryByActor = _projectTelemetry(telemetry);
    } on Object {
      // Same quiet degradation.
    }
    await _refreshWorkItems(store);
  }

  /// ADR 0154/0155/0156 — the work items and the executor's presence,
  /// each lane degrading to its previous projection when unreadable.
  /// The item rows are the harness's own fold, read verbatim; the one
  /// read LA adds is an UNTITLED item's body first line (its thread's
  /// first beat) — a display affordance, memoized because that beat is
  /// immutable.
  Future<void> _refreshWorkItems(final RealmControlStore store) async {
    try {
      // ONE READ (LA ADR 0040 §3): the rows are the harness's own `task
      // list` — the same call every seat makes, as the device human — so
      // the screen shows exactly what an actor sees: items AND the
      // pre-item rows the list adopts, in the list's own order (open
      // first, addressed to the caller first). With no seated human (a
      // hermetic shell) or a refused list, the item rows are read off the
      // journal directly and the list's adoption is not available.
      final listed = humanAuthority == null
          ? null
          : await _itemVerb('list', const <String, Object?>{}, writes: false);
      final rows = listed?['tasks'];
      var projected = const <WorkItemRow>[];
      var listedOk = false;
      if (listed?['ok'] == true && rows is List) {
        projected = await _listedWorkItems(rows, store);
        listedOk = true;
      }
      if (!listedOk) {
        final items = await store.scan(WorkItems.items);
        for (final row in items.values) {
          final itemId = row['itemId'];
          final threadId = row['threadId'];
          if (itemId is! String ||
              threadId is! String ||
              row['title'] is String ||
              _firstLineByItem.containsKey(itemId)) {
            continue;
          }
          final body = await store.read('thread_beats', '$threadId#1');
          final text = body?['text'];
          _firstLineByItem[itemId] = text is String ? _firstLine(text) : null;
        }
        projected = _projectWorkItems(items);
      }
      _workItems = projected;
    } on Object {
      // An unreadable collection keeps the previous item projection.
    }
    try {
      _executor = WorldExecutor.fromRow(await readExecutorPresence(store));
    } on Object {
      // Same quiet degradation: the previous presence answer stands.
    }
  }

  /// The harness list's rows as display rows, in the list's order. An
  /// untitled item's body first line is read from its thread's first
  /// beat (memoized: that beat is immutable).
  Future<List<WorkItemRow>> _listedWorkItems(
    final List<Object?> rows,
    final RealmControlStore store,
  ) async {
    final out = <WorkItemRow>[];
    for (final raw in rows) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final isItem = row['status'] is String && row['kind'] != null;
      final id = '${row['itemId'] ?? row['taskId'] ?? ''}';
      if (id.isEmpty) continue;
      String? firstLine;
      final threadId = row['threadId'] as String?;
      if (isItem && row['title'] is! String && threadId != null) {
        firstLine = _firstLineByItem[id];
        if (firstLine == null && !_firstLineByItem.containsKey(id)) {
          final body = await store.read('thread_beats', '$threadId#1');
          final text = body?['text'];
          firstLine = text is String ? _firstLine(text) : null;
          _firstLineByItem[id] = firstLine;
        }
      }
      final state = row['state'] as String?;
      final acceptanceKind = row['acceptance'] as String?;
      final legacy = !isItem;
      out.add(
        WorkItemRow(
          itemId: id,
          threadId: threadId ?? '',
          kind: '${row['kind'] ?? 'task'}',
          status: isItem
              ? row['status']! as String
              : switch (state) {
                  'queued' => 'open',
                  'succeeded' => 'verified',
                  _ => 'failed',
                },
          title: row['title'] as String?,
          firstLine: firstLine,
          statusReason:
              (isItem ? row['statusReason'] : row['reason']) as String?,
          actorId: '${row['actorId'] ?? ''}',
          projectId: row['projectId'] as String?,
          visibility: row['visibility'] as String?,
          addressees: _namesOf(row['addressees']),
          cites: const <String>[],
          dependsOn: const <String>[],
          acceptance: acceptanceKind == null
              ? const <String, Object?>{}
              : Map<String, Object?>.unmodifiable(<String, Object?>{
                  'kind': acceptanceKind,
                }),
          acceptanceState: '${row['acceptanceState'] ?? 'unverified'}',
          definitionOfDone: row['definitionOfDone'] as String?,
          wish: false,
          attempts: const <String>[],
          createdAt: row['admittedAt'] as String?,
          updatedAt: row['updatedAt'] as String?,
          attemptCount: row['attempts'] is int
              ? row['attempts']! as int
              : (legacy ? 1 : 0),
          latestState: state,
          legacy: legacy,
        ),
      );
    }
    return List.unmodifiable(out);
  }

  /// The body's first line of each UNTITLED item, by item id.
  final Map<String, String?> _firstLineByItem = <String, String?>{};

  static String _firstLine(final String text) {
    final cut = text.indexOf('\n');
    return cut < 0 ? text : text.substring(0, cut);
  }

  static List<String> _namesOf(final Object? raw) => raw is List
      ? List.unmodifiable(<String>[for (final name in raw) '$name'])
      : const <String>[];

  /// Oldest first (a backlog reads in the order it was written); the id
  /// breaks a tie so the order is stable across passes.
  List<WorkItemRow> _projectWorkItems(
    final Map<String, Map<String, Object?>> rows,
  ) {
    final projected =
        <WorkItemRow>[
          for (final row in rows.values) ...[?_workItemRow(row)],
        ]..sort(
          (a, b) => (a.createdAt ?? '').compareTo(b.createdAt ?? '') != 0
              ? (a.createdAt ?? '').compareTo(b.createdAt ?? '')
              : a.itemId.compareTo(b.itemId),
        );
    return List.unmodifiable(projected);
  }

  WorkItemRow? _workItemRow(final Map<String, Object?> row) {
    final itemId = row['itemId'];
    final threadId = row['threadId'];
    final kind = row['kind'];
    if (itemId is! String || threadId is! String || kind is! String) {
      return null;
    }
    final acceptance = row['acceptance'];
    return WorkItemRow(
      itemId: itemId,
      threadId: threadId,
      kind: kind,
      status: '${row['status'] ?? ''}',
      title: row['title'] as String?,
      firstLine: _firstLineByItem[itemId],
      statusReason: row['statusReason'] as String?,
      statusBy: row['statusBy'] as String?,
      statusAt: row['statusAt'] as String?,
      statusSuccessor: row['statusSuccessor'] as String?,
      statusBlockedOn: _namesOf(row['statusBlockedOn']),
      verdictBy: row['verdictBy'] as String?,
      verdictNote: row['verdictNote'] as String?,
      owner: row['owner'] as String?,
      actorId: '${row['actorId'] ?? ''}',
      projectId: row['projectId'] as String?,
      visibility: row['visibility'] as String?,
      addressees: _namesOf(row['addressees']),
      parentId: row['parentId'] as String?,
      cites: _namesOf(row['cites']),
      dependsOn: _namesOf(row['dependsOn']),
      supersededBy: row['supersededBy'] as String?,
      acceptance: acceptance is Map
          ? Map.unmodifiable(<String, Object?>{
              for (final entry in acceptance.entries)
                '${entry.key}': entry.value,
            })
          : const <String, Object?>{},
      acceptanceState: '${row['acceptanceState'] ?? 'unverified'}',
      definitionOfDone: row['definitionOfDone'] as String?,
      wish: row['wish'] == true,
      attempts: _namesOf(row['attempts']),
      createdAt: row['createdAt'] as String?,
      updatedAt: row['updatedAt'] as String?,
    );
  }

  /// The journal's watch subscription (ADR 0039 follow-up): an append
  /// refreshes the task/telemetry projection within a beat instead of
  /// waiting for the ambient poll — the LaWorldFeed discipline (the
  /// watch event is a HINT; the re-scan is the truth). The ambient poll
  /// stays as the fallback lane for everything else.
  void _attachJournalWatch(final RealmControlStore store) {
    if (_journalWatch != null) return;
    Timer? debounce;
    _journalWatch = store.watch().listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), () {
        unawaited(_refreshJournalNow());
      });
    });
  }

  /// One watch-driven journal pass: coalesced (a burst of appends is
  /// one re-scan), never overlapping, and a rerun queued mid-flight is
  /// drained before settling — one notification per settled state.
  Future<void> _refreshJournalNow() async {
    if (_journalRefreshing) {
      _journalRerun = true;
      return;
    }
    _journalRefreshing = true;
    try {
      do {
        _journalRerun = false;
        await _refreshJournal();
      } while (_journalRerun);
    } finally {
      _journalRefreshing = false;
    }
    _notifyIfChanged();
  }

  static List<WorldTaskRow> _projectTasks(
    final Map<String, Map<String, Object?>> rows,
    final Map<String, Map<String, Object?>> results,
  ) {
    final projected = <WorldTaskRow>[
      for (final entry in rows.entries) ...[
        ?_taskRow(entry.key, entry.value, results),
      ],
    ];
    // Running first (the inbox's top section), then most recent.
    projected.sort((a, b) {
      if (a.running != b.running) return a.running ? -1 : 1;
      return (b.at ?? '').compareTo(a.at ?? '');
    });
    return List.unmodifiable(projected);
  }

  static WorldTaskRow? _taskRow(
    final String key,
    final Map<String, Object?> row,
    final Map<String, Map<String, Object?>> results,
  ) {
    final state = '${row['state'] ?? ''}';
    if (state.isEmpty) return null;
    final id = row['taskId'] as String? ?? key;
    // The journal row carries the delegated sentence in its payload
    // (`prompt`), the rung it ran on in `model`, and its timestamps as
    // admitted/started/settled — the terminal RESULT text lives in the
    // actor's doc (the `task op:show` tool composes it), so the inbox
    // renders the sentence + the state word, never an invented summary.
    final payload = row['payload'] is Map
        ? Map<String, Object?>.from(row['payload']! as Map)
        : const <String, Object?>{};
    // The terminal record: the harness's queue writes it to its OWN
    // `durable_task_results` row, never onto the task row (reading only
    // `row['terminal']` left every settled task without its reason). An
    // INLINE `terminal` map — a shape fixtures and older readers carry —
    // still wins when present.
    final inline = row['terminal'];
    final settled = results[id];
    final terminalMap = inline is Map
        ? Map<String, Object?>.from(inline)
        : settled == null
        ? const <String, Object?>{}
        : Map<String, Object?>.from(settled);
    final isTerminal =
        terminalMap.isNotEmpty ||
        row['settledAt'] != null ||
        const {'succeeded', 'failed', 'cancelled', 'unknown'}.contains(state);
    String? summary;
    final result = terminalMap['result'];
    if (result is Map && result['summary'] is String) {
      summary = result['summary'] as String;
    }
    summary ??= terminalMap['reason'] as String?;
    final at =
        row['settledAt'] as String? ??
        terminalMap['at'] as String? ??
        row['startedAt'] as String? ??
        row['leaseAcquiredAt'] as String? ??
        row['admittedAt'] as String?;
    return WorldTaskRow(
      taskId: id,
      state: isTerminal ? '${terminalMap['state'] ?? state}' : state,
      task: '${payload['prompt'] ?? ''}',
      terminal: isTerminal,
      modelId: row['model'] as String? ?? payload['declaredModelId'] as String?,
      summary: summary,
      at: at,
      addressees: [
        for (final addressee
            in (payload['addressees'] as List? ??
                row['addressees'] as List? ??
                const []))
          '$addressee',
      ],
      projectId: row['projectId'] as String?,
      visibility:
          payload['visibility'] as String? ?? row['visibility'] as String?,
      actorId: row['actorId'] as String?,
      cancelRequested:
          row['cancelRequested'] == true ||
          terminalMap['cancelRequested'] == true,
    );
  }

  static Map<String, ActorTelemetry> _projectTelemetry(
    final Map<String, Map<String, Object?>> rows,
  ) {
    final newest = <String, ActorTelemetry>{};
    for (final row in rows.values) {
      final actorId = '${row['actorId'] ?? ''}';
      if (actorId.isEmpty) continue;
      final at = row['at'] as String? ?? '';
      final existing = newest[actorId];
      if (existing != null && (existing.at ?? '').compareTo(at) >= 0) {
        continue;
      }
      newest[actorId] = ActorTelemetry(
        actorId: actorId,
        rounds: (row['rounds'] as num?)?.toInt() ?? 0,
        promptTokens: (row['promptTokens'] as num?)?.toInt() ?? 0,
        cachedTokens: (row['cachedTokens'] as num?)?.toInt() ?? 0,
        stalled: row['stalled'] == true,
        toolCalls: (row['toolCalls'] as num?)?.toInt() ?? 0,
        completionTokens: (row['completionTokens'] as num?)?.toInt() ?? 0,
        promptChars: (row['promptChars'] as num?)?.toInt() ?? 0,
        appliedWrites: (row['appliedWrites'] as num?)?.toInt() ?? 0,
        escalatedFrom: row['escalatedFrom'] is String
            ? row['escalatedFrom']! as String
            : null,
        at: row['at'] as String?,
      );
    }
    return Map.unmodifiable(newest);
  }

  // ---- palette discovery (the dynamic chain) ----

  void _refreshPalette() {
    final discovered = _discoverPaletteConfig();
    final path = discovered?.$1;
    final raw = discovered?.$2;
    _paletteConfigPath = path;
    if (raw == null) {
      _palette = null;
      _paletteAbsence = null;
      _rungs = const [];
      _ladder = const {};
      return;
    }
    try {
      _palette = parsePaletteConfig(raw);
      _paletteAbsence = null;
    } on PaletteConfigError catch (error) {
      // The harness's own named refusal, verbatim — never a silent
      // fallback cast (ADR 0043 house law).
      _palette = null;
      _paletteAbsence = '$error';
      _rungs = const [];
      return;
    }
    _ladder = _readLadder();
    _rungs = _mergeRungs(_palette!, _health.entries, _ladder);
  }

  /// Walks the config chain (the owner's law, 2026-11-19: ALWAYS the
  /// global config by default — a local config is preserved for
  /// overrides) and returns the winning file path plus its raw
  /// `model_palette` object. LA never follows a checkout's local
  /// config: neither the daemon's authority row (it used to drag the
  /// app into a dev tree) nor an ancestor walk-up of the world home.
  (String, Map<String, Object?>)? _discoverPaletteConfig() {
    for (final candidate in _configCandidates()) {
      final json = _readJsonMap(candidate);
      final palette = json?['model_palette'];
      if (palette is Map) {
        return (candidate, Map<String, Object?>.from(palette));
      }
    }
    return null;
  }

  List<String> _configCandidates() {
    final candidates = <String>[];
    // 1. The user's explicit choice — the override is exactly how a
    //    workspace-local config applies (its documented purpose).
    final override = _configRootOverride;
    if (override != null && override.isNotEmpty) {
      final root = override.endsWith('/.xsoulspace')
          ? override.substring(0, override.length - '/.xsoulspace'.length)
          : override;
      candidates.add('$root/.xsoulspace/config.json');
    }
    // 2. The device-global config — THE default. The harness's own
    //    palette chain reads the same file (palette_config.dart).
    candidates.add('${_deviceHome()}/.xsoulspace/config.json');
    return candidates;
  }

  String _deviceHome() => debugDeviceHome ?? RealmWorld.deviceHome();

  Map<String, String> _readLadder() {
    final json = _readJsonMap('${_deviceHome()}/.xsoulspace/config.json');
    final raw = json?['realm_actor_escalation'];
    if (raw is! Map) return const {};
    return Map.unmodifiable(<String, String>{
      for (final entry in raw.entries)
        if (entry.value is String) '${entry.key}': entry.value! as String,
    });
  }

  static List<WorldRung> _mergeRungs(
    final PaletteConfig config,
    final Map<String, PaletteBrainHealth> health,
    final Map<String, String> ladder,
  ) => List.unmodifiable([
    for (final entry in config.cast)
      WorldRung(
        id: entry.id,
        role: entry.role,
        primary: entry.primary,
        builtin: entry.builtin,
        provider: entry.provider,
        model: entry.model,
        health: health[entry.id],
        ladderNext: ladder[entry.id],
      ),
  ]);

  /// The owner's config document as a read-only map. Used for posture
  /// decisions (bot tools, memory, ray); never a write door — config
  /// authority stays harness-owned and goes through propose/apply.
  Map<String, Object?> readConfigDocument() =>
      _readJsonMap(_paletteConfigPath ?? _configCandidates().last) ??
      <String, Object?>{};

  /// Validates + saves a `model_palette` JSON document into the
  /// discovered config file (G7 first step: the editor writes the REAL
  /// palette document with harness-grade named refusals; a `.bak`
  /// sibling keeps the previous bytes). Returns null on success, else
  /// the named refusal — the harness parser's code verbatim, or the
  /// write failure.
  String? savePaletteJson(final String rawJson) {
    final path = _paletteConfigPath ?? _configCandidates().last;
    Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      return 'json_malformed: ${error.message}';
    }
    if (decoded is! Map) return 'palette_malformed_config: expected an object';
    try {
      parsePaletteConfig(decoded);
    } on PaletteConfigError catch (error) {
      return '$error';
    }
    try {
      final file = File(path);
      final document = _readJsonMap(path) ?? <String, Object?>{};
      if (file.existsSync()) {
        File('$path.bak').writeAsStringSync(file.readAsStringSync());
      }
      document['model_palette'] = decoded;
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(document)}\n',
      );
    } on Object catch (error) {
      return 'palette_write_failed: $error';
    }
    _refreshPalette();
    _notifyIfChanged();
    return null;
  }

  static Map<String, Object?>? _readJsonMap(final String path) {
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return null;
      return Map<String, Object?>.from(decoded);
    } on Object {
      return null;
    }
  }

  // ---- session registry ----

  void _refreshSessions() {
    final permissions = <InboxPermission>[];
    final verdicts = <WorldVerdictRow>[];
    try {
      for (final entry in HarnessSessionRegistry.instance.sessions.entries) {
        final snapshot = entry.value.state;
        final id = entry.key;
        final title = snapshot.pendingPermissionTitle;
        if (title != null && title.isNotEmpty) {
          final handle = entry.value;
          permissions.add(
            InboxPermission(
              sessionId: id,
              title: title,
              kind: snapshot.pendingPermissionKind,
              since: snapshot.pendingPermissionSince?.toIso8601String(),
              // 2c — the proposed diff rides the interrupt: the
              // snapshot's own review proposal (the host keeps the
              // issued proposal; display JSON supplies no authority).
              // The asking actor's ID is NOT in the registry snapshot
              // (harness gap — attribution resolves through the room
              // join at render time, and the gap is filed).
              diff: _firstDiffString(snapshot.reviewProposal),
              answer: (final allow) async {
                handle.answerPermission(allow: allow);
                await refresh();
              },
            ),
          );
        }
        final verdict = snapshot.verdict;
        if (verdict != null && verdict.isNotEmpty) {
          final outcomeState = snapshot.outcome?['state'];
          verdicts.add(
            WorldVerdictRow(
              id: id,
              state: outcomeState is String && outcomeState.isNotEmpty
                  ? outcomeState
                  : verdict,
              line: verdict,
              spend: snapshot.spend == null ? null : '${snapshot.spend}',
            ),
          );
        }
      }
    } on Object {
      // The registry is in-process; a handle mid-dispose never takes
      // the projection down.
    }
    // Terminal durable tasks join the verdict list (newest first).
    for (final task in _tasks) {
      if (!task.terminal) continue;
      verdicts.add(
        WorldVerdictRow(
          id: task.taskId,
          state: task.state,
          line: task.summary ?? task.task,
          at: task.at,
        ),
      );
      if (verdicts.length >= 12) break;
    }
    _permissions = List.unmodifiable(permissions);
    _verdicts = List.unmodifiable(verdicts);
  }

  /// Answers one inbox permission through its session handle.
  Future<void> answerPermission(
    final InboxPermission permission, {
    required final bool allow,
  }) => permission.answer(allow);

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    unawaited(_journalWatch?.cancel());
    _journalWatch = null;
    debugInstances.remove(this);
    super.dispose();
  }
}
