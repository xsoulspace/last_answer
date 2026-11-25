import 'dart:async';
import 'dart:io';

import 'package:dart_acp_toolkit/dart_acp_toolkit.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart'
    show
        CodingHostUpdate,
        CodingObservationUpdate,
        CodingTextPhase,
        CodingTextUpdate;

export 'package:dart_acp_toolkit/dart_acp_toolkit.dart'
    show
        AcpAuthMethod,
        AcpAuthRequiredException,
        AcpRemoteError,
        AcpSessionModeInfo,
        AcpSessionModes;

/// A known desktop ACP agent and how to discover or install it.
final class AcpAgentCatalogEntry {
  const AcpAgentCatalogEntry({
    required this.id,
    required this.displayName,
    required this.commandCandidates,
    this.arguments = const [],
    this.installCommand,
    this.installHint,
    this.authHint,
  });

  final String id;
  final String displayName;
  final List<String> commandCandidates;
  final List<String> arguments;

  /// A declarative, user-approved installation command.
  ///
  /// The runtime never executes this automatically.
  final List<String>? installCommand;
  final String? installHint;

  /// What the user runs to authenticate, for terminal-auth agents (the
  /// credentials stay in the agent's own store — Last Answer never holds
  /// them). Agents that complete OAuth over ACP answer
  /// `session/authenticate` instead and do not need this.
  final String? authHint;
}

/// Declarative catalog for common desktop ACP clients.
///
/// The Gemini CLI binary stays out (ADR 0023, amended 2026-11-24).
/// Antigravity is the optional Google successor: `agy` with arguments
/// `['acp']` when that binary is on PATH. Own ecsai actors stay primary.
final class AcpAgentCatalog {
  const AcpAgentCatalog({this.entries = defaultEntries});

  static const List<AcpAgentCatalogEntry> defaultEntries = [
    AcpAgentCatalogEntry(
      id: 'claude-code-acp',
      displayName: 'Claude Code ACP',
      commandCandidates: ['claude-code-acp'],
      installCommand: [
        'npm',
        'install',
        '-g',
        '@zed-industries/claude-code-acp',
      ],
      installHint: 'Requires Node.js and global npm access.',
      authHint:
          'Run `claude /login` in a terminal (Anthropic OAuth); the '
          'ACP adapter reuses the CLI credentials.',
    ),
    AcpAgentCatalogEntry(
      id: 'codex',
      displayName: 'Codex CLI',
      // The ACP launcher is Zed's separate adapter package; the stock
      // `codex` binary is the interactive CLI and never speaks ACP.
      commandCandidates: ['codex-acp'],
      installCommand: ['npm', 'install', '-g', '@zed-industries/codex-acp'],
      installHint:
          'Requires Node.js and the Codex CLI installed and logged in '
          '(`codex login`).',
      authHint:
          'Run `codex login` in a terminal (ChatGPT or API key); '
          'credentials stay in the CLI config.',
    ),
    AcpAgentCatalogEntry(
      id: 'pi',
      displayName: 'Pi (pi-acp)',
      commandCandidates: ['pi-acp'],
      installCommand: ['npm', 'install', '-g', 'pi-acp'],
      installHint:
          'ACP adapter for the pi coding agent; requires Node.js and '
          "pi's own provider credentials.",
      authHint:
          'Run `pi auth <provider>` in a terminal to check or set '
          'provider credentials; they stay in the pi config store.',
    ),
    AcpAgentCatalogEntry(
      id: 'grok',
      displayName: 'Grok',
      // The stock `grok` binary speaks ACP itself. `agent stdio` is the
      // JSON-RPC process; the interactive TUI does not.
      commandCandidates: ['grok'],
      arguments: ['agent', 'stdio'],
      authHint:
          'Sign in by running `grok` once, or set XAI_API_KEY. '
          'Last Answer does not read the Grok CLI auth file.',
    ),
    AcpAgentCatalogEntry(
      id: 'antigravity',
      displayName: 'Antigravity',
      // The stock `agy` binary speaks ACP itself. `acp` is the JSON-RPC
      // process; the interactive TUI does not. Do not launch bare `agy`.
      commandCandidates: ['agy'],
      arguments: ['acp'],
      installHint:
          'Install from Agents settings. Last Answer downloads the ACP '
          'registry binary, checks its sha256, and keeps it in the app '
          'support folder. An `agy` binary on PATH is used only when no '
          'managed install is saved.',
      authHint:
          'Sign in from Agents settings. Antigravity opens the browser '
          'and keeps the credential in ~/.gemini/antigravity-acp/. '
          'Last Answer does not read or store it.',
    ),
  ];

  final List<AcpAgentCatalogEntry> entries;
}

/// An agent discovered on `PATH`.
final class AcpAgentInstallation {
  const AcpAgentInstallation({
    required this.entry,
    required this.path,
    this.version,
  });

  final AcpAgentCatalogEntry entry;
  final String path;
  final String? version;
}

extension AcpAgentInstallationX on AcpAgentInstallation {
  static AcpAgentInstallation localBinary({
    required String path,
    String displayName = 'Local ACP client',
    List<String> arguments = const [],
  }) => AcpAgentInstallation(
    entry: AcpAgentCatalogEntry(
      id: 'local:$path',
      displayName: displayName,
      commandCandidates: const [],
      arguments: arguments,
      installHint: 'Selected from the local filesystem.',
    ),
    path: path,
  );
}

/// Lifecycle state of the shared ACP agent process.
enum AcpRuntimeStatus { idle, starting, ready, stopped, error }

/// Reads the saved session overrides at the moment a session starts.
/// An empty mode and an empty config mean "leave the agent default".
typedef AcpSessionChoiceReader =
    ({String mode, Map<String, String> config}) Function();

/// Receives the options the agent advertised after a session starts
/// or after a live choice is pushed. Non-secret labels and ids only.
typedef AcpSessionSurfaceWriter = void Function(AcpObservedSession session);

/// One advertised session mode, flattened for the settings document.
final class AcpObservedMode {
  const AcpObservedMode({required this.id, required this.name});

  final String id;
  final String name;
}

/// One choice inside an advertised config option.
final class AcpObservedChoice {
  const AcpObservedChoice({required this.value, required this.name});

  final String value;
  final String name;
}

/// One advertised config option the settings pane can render.
final class AcpObservedOption {
  const AcpObservedOption({
    required this.id,
    required this.name,
    required this.currentValue,
    required this.choices,
  });

  final String id;
  final String name;
  final String currentValue;
  final List<AcpObservedChoice> choices;
}

/// The mode set and config options a live session just advertised.
final class AcpObservedSession {
  const AcpObservedSession({
    required this.currentModeId,
    required this.modes,
    required this.options,
  });

  final String currentModeId;
  final List<AcpObservedMode> modes;
  final List<AcpObservedOption> options;

  bool get isEmpty => modes.isEmpty && options.isEmpty;
}

/// Configuration for a spawned ACP runtime.
final class AcpRuntimeConfig {
  const AcpRuntimeConfig({
    required this.command,
    this.arguments = const [],
    this.workingDirectory,
    this.environment,
    this.agentId,
    this.readSessionChoices,
    this.onSessionSurface,
  });

  factory AcpRuntimeConfig.fromInstallation(
    final AcpAgentInstallation installation, {
    final String? workingDirectory,
  }) => AcpRuntimeConfig(
    command: installation.path,
    arguments: installation.entry.arguments,
    workingDirectory: workingDirectory,
    agentId: installation.entry.id,
  );

  final String command;
  final List<String> arguments;
  final String? workingDirectory;
  final Map<String, String>? environment;

  /// Catalog id (`antigravity`, `grok`, `codex`) when this process is
  /// one of those agents. Live choice pushes match on this id.
  final String? agentId;

  /// Saved overrides, read when a session is opened. Null skips them.
  final AcpSessionChoiceReader? readSessionChoices;

  /// Called with the advertised surface after open and after a push.
  final AcpSessionSurfaceWriter? onSessionSurface;
}

/// Metadata for an active ACP session.
final class AcpAgentSession {
  const AcpAgentSession({required this.id, required this.workingDirectory});

  final String id;
  final String workingDirectory;
}

/// Streaming update from an active prompt turn.
final class AcpPromptUpdate {
  const AcpPromptUpdate({
    this.textDelta,
    this.message,
    this.toolStatus,
    this.planEntries,
    this.signal,
  });

  /// Incremental spoken prose. A thought, a settled host replacement,
  /// and a title-less tool update leave this null.
  final String? textDelta;

  /// Tool-call title when the agent sent one. A title-less update leaves
  /// this null so a raw id is not counted as a new tool.
  final String? message;

  /// Tool-call lifecycle (`pending`/`in_progress`/`completed`/`failed`) —
  /// carried alongside [message] so surfaces can show WHERE a tool is,
  /// not just that it exists.
  final String? toolStatus;

  /// Agent plan entry texts (`session/update` kind `plan`).
  final List<String>? planEntries;

  /// The ordered fact for a live turn. When this is set, [textDelta] is
  /// only the incremental prose yield for older readers.
  final AcpTurnSignal? signal;
}

/// One ordered fact inside a prompt turn.
sealed class AcpTurnSignal {
  const AcpTurnSignal();
}

/// Spoken prose. The same [messageId] grows one message.
final class AcpMessageSignal extends AcpTurnSignal {
  const AcpMessageSignal(this.text, {this.messageId});

  final String text;
  final String? messageId;
}

/// Agent reasoning. It is not spoken prose.
final class AcpThoughtSignal extends AcpTurnSignal {
  const AcpThoughtSignal(this.text, {this.messageId});

  final String text;
  final String? messageId;
}

/// A tool call, born or updated. Null fields are unchanged. A present
/// [contentLines] list replaces the previous collection.
final class AcpToolSignal extends AcpTurnSignal {
  const AcpToolSignal({
    required this.toolCallId,
    this.title,
    this.name,
    this.kind,
    this.status,
    this.contentLines,
  });

  final String toolCallId;
  final String? title;
  final String? name;
  final String? kind;
  final String? status;
  final List<String>? contentLines;
}

/// One plan row.
final class AcpPlanSignalEntry {
  const AcpPlanSignalEntry({required this.content, required this.status});

  final String content;
  final String status;
}

/// The agent's plan, replaced wholesale.
final class AcpPlanSignal extends AcpTurnSignal {
  const AcpPlanSignal(this.entries);

  final List<AcpPlanSignalEntry> entries;
}

/// Harness streaming text. [phase] is `delta`, `settled`, or `failed`.
/// Settlement replaces the provisional text.
final class AcpHostTextSignal extends AcpTurnSignal {
  const AcpHostTextSignal({required this.phase, required this.text});

  final String phase;
  final String text;
}

/// A harness observation. [kind] is `toolResult`, `status`, or
/// `terminalSummary`.
final class AcpHostObservationSignal extends AcpTurnSignal {
  const AcpHostObservationSignal({
    required this.label,
    required this.detail,
    required this.kind,
  });

  final String label;
  final String detail;
  final String kind;
}

/// Maps one ACP session update onto the prompt stream.
///
/// Thoughts stay off [AcpPromptUpdate.textDelta]. A host `delta` is
/// incremental prose. A host `settled` or `failed` is a signal only, so
/// the provisional text is not written a second time. A titled tool
/// still fills [AcpPromptUpdate.message]. A title-less tool does not.
AcpPromptUpdate? acpPromptUpdateFor(final AcpSessionUpdate update) {
  final host = CodingHostUpdate.tryFromAcpUpdate(update);
  if (host != null) return _hostPrompt(host);
  return switch (update) {
    AgentMessageChunk() => _textChunkPrompt(
      update.content,
      update.messageId,
      thought: false,
    ),
    AgentThoughtChunk() => _textChunkPrompt(
      update.content,
      update.messageId,
      thought: true,
    ),
    ToolCall() => _toolPrompt(
      toolCallId: update.toolCallId,
      title: update.title,
      status: update.status,
      kind: update.kind,
      name: update.name,
      content: update.content,
    ),
    ToolCallUpdate() => _toolPrompt(
      toolCallId: update.toolCallId,
      title: update.title,
      status: update.status,
      kind: update.kind,
      name: update.name,
      content: update.content,
    ),
    Plan() => AcpPromptUpdate(
      planEntries: [for (final entry in update.entries) entry.content],
      signal: AcpPlanSignal([
        for (final entry in update.entries)
          AcpPlanSignalEntry(content: entry.content, status: entry.status),
      ]),
    ),
    _ => null,
  };
}

AcpPromptUpdate? _hostPrompt(final CodingHostUpdate host) => switch (host) {
  CodingTextUpdate(:final phase, :final text) => AcpPromptUpdate(
    textDelta: phase == CodingTextPhase.delta && text.isNotEmpty ? text : null,
    signal: AcpHostTextSignal(phase: phase.name, text: text),
  ),
  CodingObservationUpdate(:final label, :final detail, :final kind) =>
    AcpPromptUpdate(
      signal: AcpHostObservationSignal(
        label: label,
        detail: detail,
        kind: kind.name,
      ),
    ),
  _ => null,
};

AcpPromptUpdate? _textChunkPrompt(
  final AcpContentBlock content,
  final String? messageId, {
  required final bool thought,
}) {
  if (content is! AcpTextBlock || content.text.isEmpty) return null;
  if (thought) {
    return AcpPromptUpdate(
      signal: AcpThoughtSignal(content.text, messageId: messageId),
    );
  }
  return AcpPromptUpdate(
    textDelta: content.text,
    signal: AcpMessageSignal(content.text, messageId: messageId),
  );
}

AcpPromptUpdate _toolPrompt({
  required final String toolCallId,
  required final String? title,
  required final String? status,
  required final String? kind,
  required final String? name,
  required final List<AcpToolCallContent>? content,
}) {
  final trimmed = title?.trim() ?? '';
  final message = trimmed.isEmpty ? null : trimmed;
  return AcpPromptUpdate(
    message: message,
    toolStatus: status,
    signal: AcpToolSignal(
      toolCallId: toolCallId,
      title: message,
      name: name,
      kind: kind,
      status: status,
      contentLines: _toolLines(content),
    ),
  );
}

List<String>? _toolLines(final List<AcpToolCallContent>? content) {
  if (content == null) return null;
  final lines = <String>[];
  for (final item in content) {
    final line = switch (item) {
      AcpToolCallText(:final text) when text.isNotEmpty => text,
      AcpToolCallDiff(:final path) when path.isNotEmpty => path,
      AcpToolCallRaw(:final raw)
          when raw['type'] is String && (raw['type']! as String).isNotEmpty =>
        raw['type']! as String,
      _ => null,
    };
    if (line != null) lines.add(line);
  }
  return lines;
}

/// Completed prompt turn.
final class AcpPromptResult {
  const AcpPromptResult({required this.sessionId, required this.stopReason});

  final String sessionId;
  final String stopReason;
}

/// Creates or attaches an ACP client. Production code uses [AcpClient.spawn].
/// The permission delegate answers agent `session/request_permission` calls
/// (null = the toolkit's safe default: reject); [onStderr] observes the
/// agent's stderr lines (the pipe is drained regardless).
typedef AcpClientFactory =
    Future<AcpClient> Function(
      AcpRuntimeConfig config,
      AcpPermissionDelegate? permissionDelegate, {
      void Function(String line)? onStderr,
    });

Future<AcpClient> spawnAcpClient(
  final AcpRuntimeConfig config,
  final AcpPermissionDelegate? permissionDelegate, {
  final void Function(String line)? onStderr,
}) => AcpClient.spawn(
  config.command,
  config.arguments,
  workingDirectory: config.workingDirectory,
  environment: config.environment,
  permissionHandler: permissionDelegate,
  onStderr: onStderr,
);

/// Discovers desktop ACP agents without executing their commands.
class AcpInstallationService {
  AcpInstallationService({
    final AcpAgentCatalog? catalog,
    this.processRunner = _runWhich,
  }) : catalog = catalog ?? const AcpAgentCatalog();

  final AcpAgentCatalog catalog;
  final Future<ProcessRunResult?> Function(String candidate) processRunner;

  Future<List<AcpAgentInstallation>> detectAll() async {
    final installations = <AcpAgentInstallation>[];
    for (final entry in catalog.entries) {
      final installation = await detect(entry);
      if (installation != null) installations.add(installation);
    }
    return installations;
  }

  Future<AcpAgentInstallation?> detect(final AcpAgentCatalogEntry entry) async {
    for (final candidate in entry.commandCandidates) {
      try {
        final result = await processRunner(candidate);
        if (result == null || result.exitCode != 0) continue;
        final path = result.stdout.trim();
        if (path.isEmpty || path.contains('\n')) continue;
        return AcpAgentInstallation(entry: entry, path: path);
      } on ProcessException {
        continue;
      }
    }
    return null;
  }

  Future<AcpAgentInstallation?> detectLocalPath(final String path) async {
    final file = File(path);
    if (!file.isAbsolute || !file.existsSync()) return null;
    if (FileSystemEntity.typeSync(path) != FileSystemEntityType.file) {
      return null;
    }
    final stat = file.statSync();
    if (!stat.modeString().contains('x')) return null;
    return AcpAgentInstallationX.localBinary(path: path);
  }
}

final class ProcessRunResult {
  const ProcessRunResult(this.exitCode, this.stdout);

  final int exitCode;
  final String stdout;
}

Future<ProcessRunResult?> _runWhich(final String candidate) async {
  final result = await Process.run('which', [candidate]);
  return ProcessRunResult(result.exitCode, '${result.stdout}');
}

/// One `session/request_permission` the agent raised mid-turn. Exactly one
/// answer is honored; a second call is a no-op. Unanswered requests hold the
/// agent's tool call until the user answers or the turn is cancelled.
final class AcpPendingPermission {
  AcpPendingPermission._(this.request);

  final AcpPermissionRequest request;
  final Completer<AcpPermissionOutcome> _completer =
      Completer<AcpPermissionOutcome>();

  bool get isAnswered => _completer.isCompleted;
  Future<AcpPermissionOutcome> get future => _completer.future;

  Future<AcpPermissionOutcome> allow() => _answer(AcpPermissionOutcome.allow);
  Future<AcpPermissionOutcome> reject() => _answer(AcpPermissionOutcome.reject);

  Future<AcpPermissionOutcome> _answer(final AcpPermissionOutcome outcome) {
    if (!_completer.isCompleted) _completer.complete(outcome);
    return _completer.future;
  }
}

/// Owns one initialized ACP client process and its sessions.
class AcpAgentRuntime {
  AcpAgentRuntime({this.clientFactory = spawnAcpClient});

  final AcpClientFactory clientFactory;

  AcpRuntimeStatus _status = AcpRuntimeStatus.idle;
  AcpClient? _client;
  Future<void>? _starting;
  Object? _error;
  final Map<String, AcpAgentSession> _sessions = {};
  String? _currentSessionId;
  static final Set<AcpAgentRuntime> _live = {};

  final List<AcpPendingPermission> _pendingPermissions = [];
  AcpRuntimeConfig? _activeConfig;
  final _permissionController =
      StreamController<AcpPendingPermission>.broadcast();

  /// Every `session/request_permission` the agent raises mid-turn, as an
  /// awaitable pending request. UI surfaces render these in-flow and answer
  /// via [AcpPendingPermission.allow] / [AcpPendingPermission.reject].
  Stream<AcpPendingPermission> get permissionRequests =>
      _permissionController.stream;

  /// Currently unanswered requests (late subscribers read this snapshot
  /// instead of replaying the broadcast stream).
  List<AcpPendingPermission> get pendingPermissions =>
      List.unmodifiable(_pendingPermissions);

  AcpRuntimeStatus get status => _status;
  Object? get error => _error;
  bool get isReady => _status == AcpRuntimeStatus.ready;
  Map<String, AcpAgentSession> get sessions => Map.unmodifiable(_sessions);
  String? get currentSessionId => _currentSessionId;

  /// Starts and initializes the agent once. [onStderr] observes the
  /// agent's stderr lines (diagnostics only — the client drains the pipe
  /// regardless so a chatty agent cannot block on a full buffer).
  Future<void> start(
    final AcpRuntimeConfig config, {
    final void Function(String line)? onStderr,
  }) {
    if (_status == AcpRuntimeStatus.ready ||
        _status == AcpRuntimeStatus.starting) {
      return Future.value();
    }
    if (_client != null) {
      throw StateError('A previous ACP client must be stopped before start');
    }
    _error = null;
    _status = AcpRuntimeStatus.starting;
    final future = _start(config, onStderr);
    _starting = future;
    return future;
  }

  Future<void> _start(
    final AcpRuntimeConfig config, [
    final void Function(String line)? onStderr,
  ]) async {
    try {
      final client = await clientFactory(
        config,
        _handlePermission,
        onStderr: onStderr,
      );
      await client.initialize();
      _client = client;
      _activeConfig = config;
      final agentId = config.agentId;
      if (agentId != null && agentId.isNotEmpty) _live.add(this);
      _status = AcpRuntimeStatus.ready;
    } on Object catch (error) {
      _error = error;
      _status = AcpRuntimeStatus.error;
      rethrow;
    } finally {
      _starting = null;
    }
  }

  Future<AcpPermissionOutcome> _handlePermission(
    final AcpPermissionRequest request,
  ) {
    final pending = AcpPendingPermission._(request);
    _pendingPermissions.add(pending);
    _permissionController.add(pending);
    return pending.future.whenComplete(() {
      _pendingPermissions.remove(pending);
    });
  }

  Future<String> newSession(final String workingDirectory) async {
    final client = await _requireClient();
    final sessionId = await client.newSession(cwd: workingDirectory);
    final session = AcpAgentSession(
      id: sessionId,
      workingDirectory: workingDirectory,
    );
    _sessions[sessionId] = session;
    _currentSessionId = sessionId;
    await _applySavedChoices(sessionId);
    return sessionId;
  }

  /// Resumes a PREVIOUS conversation (`session/load`): the agent replays
  /// its history and the session becomes this runtime's current —
  /// [send] continues the same conversation. This is the multiplayer
  /// handoff path (the session id lives on the shared chat doc) and the
  /// process-restart recovery path. Throws [AcpRemoteError] (typically
  /// -32601 for agents without the method) — callers fall back to
  /// [newSession] with their own context-reset marker.
  Future<String> resume(
    final String sessionId, {
    required final String workingDirectory,
  }) async {
    final client = await _requireClient();
    final confirmed = await client.loadSession(
      sessionId,
      cwd: workingDirectory,
    );
    final session = AcpAgentSession(
      id: confirmed,
      workingDirectory: workingDirectory,
    );
    _sessions[confirmed] = session;
    _currentSessionId = confirmed;
    await _applySavedChoices(confirmed);
    return confirmed;
  }

  /// The mode set the agent advertised for [sessionId] (null when the
  /// agent does not implement session modes — the client-side permission
  /// policy still applies).
  AcpSessionModes? sessionModesOf(final String sessionId) =>
      _client?.sessionModesOf(sessionId);

  /// Switches the agent's OWN mode (`session/set_mode`) — the agent side
  /// of the codex/zed/cursor-style switcher. Client-side policy stays
  /// the enforcement layer regardless.
  Future<void> setMode(final String sessionId, final String modeId) async {
    final client = await _requireClient();
    await client.setSessionMode(sessionId, modeId);
  }

  /// Config options the agent advertised for [sessionId].
  List<AcpConfigOption> configOptionsOf(final String sessionId) =>
      _client?.configOptionsOf(sessionId) ?? const [];

  /// Sets one advertised config option on the live session.
  Future<void> setConfigOption(
    final String sessionId,
    final String configId,
    final String value,
  ) async {
    final client = await _requireClient();
    await client.setConfigOption(sessionId, configId, value);
  }

  /// Pushes [mode] and [config] onto every live runtime whose catalog
  /// id is [agentId]. A value the agent does not currently offer is
  /// skipped. An empty mode or a missing config key leaves that knob
  /// on the agent default.
  static Future<void> pushSessionChoices({
    required final String agentId,
    required final String mode,
    required final Map<String, String> config,
  }) async {
    _live.removeWhere(
      (final runtime) =>
          runtime._client == null || runtime.status == AcpRuntimeStatus.stopped,
    );
    for (final runtime in _live.toList()) {
      if (runtime._activeConfig?.agentId != agentId) continue;
      final sessionId = runtime.currentSessionId;
      if (sessionId == null || runtime.status != AcpRuntimeStatus.ready) {
        continue;
      }
      try {
        await runtime.applySessionChoices(
          sessionId,
          mode: mode,
          config: config,
        );
        runtime._publishSurface(sessionId);
      } on Object {
        // One live session failing leaves the others alone.
      }
    }
  }

  Future<void> _applySavedChoices(final String sessionId) async {
    final reader = _activeConfig?.readSessionChoices;
    if (reader != null) {
      try {
        final choices = reader();
        await applySessionChoices(
          sessionId,
          mode: choices.mode,
          config: choices.config,
        );
      } on Object {
        // A broken reader must not fail the session itself.
      }
    }
    _publishSurface(sessionId);
  }

  /// Applies overrides that are still in the advertised set. Model is
  /// sent before thought level because a model change replaces the
  /// choices of the later options.
  Future<void> applySessionChoices(
    final String sessionId, {
    required final String mode,
    required final Map<String, String> config,
  }) async {
    final trimmedMode = mode.trim();
    final modes = sessionModesOf(sessionId);
    if (trimmedMode.isNotEmpty && modes != null) {
      final known = modes.available.any((final item) => item.id == trimmedMode);
      if (known && modes.currentModeId != trimmedMode) {
        try {
          await setMode(sessionId, trimmedMode);
        } on Object {
          // Leave the agent's mode.
        }
      }
    }
    final pending = <String, String>{
      for (final entry in config.entries)
        if (entry.key.trim().isNotEmpty && entry.value.trim().isNotEmpty)
          entry.key.trim(): entry.value.trim(),
    };
    final ids = _orderedOptionIds(configOptionsOf(sessionId), pending.keys);
    for (final id in ids) {
      final value = pending[id];
      if (value == null) continue;
      final option = _optionById(configOptionsOf(sessionId), id);
      if (option == null || !_valueAllowed(option, value)) continue;
      if (option.currentValue == value) continue;
      try {
        await setConfigOption(sessionId, id, value);
      } on Object {
        // Skip a refused option.
      }
    }
  }

  void _publishSurface(final String sessionId) {
    final writer = _activeConfig?.onSessionSurface;
    if (writer == null) return;
    final modes = sessionModesOf(sessionId);
    final options = configOptionsOf(sessionId);
    writer(
      AcpObservedSession(
        currentModeId: modes?.currentModeId ?? '',
        modes: [
          for (final mode in modes?.available ?? const <AcpSessionModeInfo>[])
            if (mode.id.isNotEmpty)
              AcpObservedMode(id: mode.id, name: mode.name ?? mode.id),
        ],
        options: [
          for (final option in options)
            if (option.id.isNotEmpty && option.options.isNotEmpty)
              AcpObservedOption(
                id: option.id,
                name: option.name.isEmpty ? option.id : option.name,
                currentValue: option.currentValue ?? '',
                choices: [
                  for (final choice in option.options)
                    AcpObservedChoice(
                      value: choice.value,
                      name: (choice.name == null || choice.name!.isEmpty)
                          ? choice.value
                          : choice.name!,
                    ),
                ],
              ),
        ],
      ),
    );
  }

  /// Switches the session used by [send] when no explicit ID is supplied.
  void switchTo(final String sessionId) {
    if (!_sessions.containsKey(sessionId)) {
      throw StateError('Unknown ACP session: $sessionId');
    }
    _currentSessionId = sessionId;
  }

  Stream<AcpPromptUpdate> send(final String prompt, {final String? sessionId}) {
    final controller = StreamController<AcpPromptUpdate>();
    unawaited(_send(prompt, sessionId ?? _currentSessionId, controller));
    return controller.stream;
  }

  Future<void> _send(
    final String prompt,
    final String? requestedSessionId,
    final StreamController<AcpPromptUpdate> controller,
  ) async {
    try {
      final client = await _requireClient();
      if (requestedSessionId == null) {
        throw StateError('No current ACP session');
      }
      await client.promptText(
        requestedSessionId,
        prompt,
        onUpdate: (update) {
          if (controller.isClosed) return;
          final prompt = acpPromptUpdateFor(update);
          if (prompt != null) controller.add(prompt);
        },
      );
      await controller.close();
    } on Object catch (error) {
      _error = error;
      if (!controller.isClosed) {
        controller.addError(error);
        await controller.close();
      }
    }
    final client = _client;
    if ((client?.isClosed ?? false) && _status == AcpRuntimeStatus.ready) {
      _client = null;
      _status = AcpRuntimeStatus.stopped;
    }
  }

  /// Answers the agent's `auth_required` over ACP (session/authenticate)
  /// with the chosen [methodId] — for agents that complete auth in
  /// protocol (Antigravity advertises `oauth-personal`, `gemini-api-key`,
  /// and others). Terminal-auth agents need their own login first; the
  /// chat surface then names the fix from the catalog hint. The app
  /// never stores the CLI credential.
  Future<void> authenticate(final String methodId) async {
    final client = await _requireClient();
    await client.authenticate(methodId);
  }

  void cancel([final String? sessionId]) {
    final id = sessionId ?? _currentSessionId;
    if (id == null) return;
    _client?.cancel(id);
  }

  Future<void> stop() async {
    _live.remove(this);
    _activeConfig = null;
    final client = _client;
    _client = null;
    _sessions.clear();
    _currentSessionId = null;
    if (_status != AcpRuntimeStatus.error) _status = AcpRuntimeStatus.stopped;
    await client?.dispose();
  }

  static List<String> _orderedOptionIds(
    final List<AcpConfigOption> options,
    final Iterable<String> wanted,
  ) {
    final byId = {for (final option in options) option.id: option};
    final ids =
        [
          for (final id in wanted)
            if (byId.containsKey(id)) id,
        ]..sort((final a, final b) {
          final rank = _optionRank(byId[a]!).compareTo(_optionRank(byId[b]!));
          if (rank != 0) return rank;
          final left = options.indexWhere((final option) => option.id == a);
          final right = options.indexWhere((final option) => option.id == b);
          return left.compareTo(right);
        });
    return ids;
  }

  static int _optionRank(final AcpConfigOption option) {
    final id = option.id.toLowerCase();
    final category = (option.category ?? '').toLowerCase();
    if (id == 'model' || category == 'model') return 0;
    if (id == 'thought_level' ||
        category == 'thought_level' ||
        category == 'thought') {
      return 1;
    }
    return 2;
  }

  static AcpConfigOption? _optionById(
    final List<AcpConfigOption> options,
    final String id,
  ) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return null;
  }

  static bool _valueAllowed(final AcpConfigOption option, final String value) {
    if (option.options.isEmpty) return false;
    return option.options.any((final choice) => choice.value == value);
  }

  Future<AcpClient> _requireClient() async {
    final inFlight = _starting;
    if (inFlight != null) await inFlight;
    final client = _client;
    if (client == null || client.isClosed) {
      throw StateError('ACP runtime is not ready');
    }
    if (_status != AcpRuntimeStatus.ready) {
      throw StateError('ACP runtime is not ready');
    }
    return client;
  }
}
