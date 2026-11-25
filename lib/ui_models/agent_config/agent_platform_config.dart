/// Zed-style single-file configuration for agent runtimes and providers.
///
/// One declarative JSON document (`agent_config.json`) where any person can
/// register ACP agent servers (`command`/`args`/`env`), declare hosted
/// inference providers (which env var carries the API key, base URL, model
/// list), and pick chat defaults — the same shape Zed spells in
/// `settings.json` under `agent_servers`. The settings pane edits the SAME
/// document, so file and UI never diverge.
///
/// ADR 0032 (2026-11-19): the LIVE editor is the agent-servers section
/// only — provider/model/chat-default editing moved to the Models
/// surface (the world palette is the dispatch truth). The stored
/// `providers`/`chat` entries remain a READ-ONLY fallback (the brain
/// pickers' hosted-model derivation) until a named sunset.
///
/// Secrets are deliberately NOT stored here: provider API keys live in the
/// platform secure store (entered in the UI) or in an environment variable
/// named by [ProviderConfig.apiKeyEnv] — never in a file that may be synced
/// or shared.
library;

import 'dart:convert';

/// One registered ACP agent server (Zed's `agent_servers` entry).
final class AgentServerConfig {
  const AgentServerConfig({
    required this.command,
    this.displayName,
    this.args = const [],
    this.env = const {},
  });

  factory AgentServerConfig.fromJson(final Map<String, dynamic> json) =>
      AgentServerConfig(
        command: _nonEmptyString(json['command']) ?? '',
        displayName: _nonEmptyString(json['displayName']),
        args: _stringList(json['args']),
        env: _stringMap(json['env']),
      );

  /// Executable to spawn (absolute path, or a name resolved on `PATH`).
  final String command;

  /// Human label shown in pickers; defaults to the registry key.
  final String? displayName;

  final List<String> args;

  /// Extra environment for the agent process. Values support
  /// `${VAR}` expansion from the process environment.
  final Map<String, String> env;

  Map<String, dynamic> toJson() => {
    'command': command,
    if (displayName != null) 'displayName': displayName,
    if (args.isNotEmpty) 'args': args,
    if (env.isNotEmpty) 'env': env,
  };

  AgentServerConfig copyWith({
    final String? command,
    final String? displayName,
    final List<String>? args,
    final Map<String, String>? env,
  }) => AgentServerConfig(
    command: command ?? this.command,
    displayName: displayName ?? this.displayName,
    args: args ?? this.args,
    env: env ?? this.env,
  );
}

/// One hosted inference provider (chat-completions compatible).
final class ProviderConfig {
  const ProviderConfig({
    this.apiKeyEnv = '',
    this.baseUrl = '',
    this.models = const [],
    this.defaultModel = '',
  });

  factory ProviderConfig.fromJson(final Map<String, dynamic> json) =>
      ProviderConfig(
        apiKeyEnv: _nonEmptyString(json['apiKeyEnv']) ?? '',
        baseUrl: _nonEmptyString(json['baseUrl']) ?? '',
        models: _stringList(json['models']),
        defaultModel: _nonEmptyString(json['defaultModel']) ?? '',
      );

  /// Environment variable carrying the API key at runtime
  /// (e.g. `OPENROUTER_API_KEY`). Empty = secure-store key only.
  final String apiKeyEnv;

  final String baseUrl;
  final List<String> models;

  /// Preferred model of this provider; empty = first of [models].
  final String defaultModel;

  Map<String, dynamic> toJson() => {
    if (apiKeyEnv.isNotEmpty) 'apiKeyEnv': apiKeyEnv,
    if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
    if (models.isNotEmpty) 'models': models,
    if (defaultModel.isNotEmpty) 'defaultModel': defaultModel,
  };

  ProviderConfig copyWith({
    final String? apiKeyEnv,
    final String? baseUrl,
    final List<String>? models,
    final String? defaultModel,
  }) => ProviderConfig(
    apiKeyEnv: apiKeyEnv ?? this.apiKeyEnv,
    baseUrl: baseUrl ?? this.baseUrl,
    models: models ?? this.models,
    defaultModel: defaultModel ?? this.defaultModel,
  );
}

/// Chat-surface defaults applied to NEW conversations (a chat document may
/// override provider/model/system prompt per doc).
final class ChatConfig {
  const ChatConfig({
    this.defaultProvider = '',
    this.defaultModel = '',
    this.systemPrompt = '',
  });

  factory ChatConfig.fromJson(final Map<String, dynamic> json) => ChatConfig(
    defaultProvider: _nonEmptyString(json['defaultProvider']) ?? '',
    defaultModel: _nonEmptyString(json['defaultModel']) ?? '',
    systemPrompt: json['systemPrompt'] is String
        ? json['systemPrompt'] as String
        : '',
  );

  /// Registry key in [AgentPlatformConfig.providers]; empty = none.
  final String defaultProvider;
  final String defaultModel;
  final String systemPrompt;

  Map<String, dynamic> toJson() => {
    if (defaultProvider.isNotEmpty) 'defaultProvider': defaultProvider,
    if (defaultModel.isNotEmpty) 'defaultModel': defaultModel,
    if (systemPrompt.isNotEmpty) 'systemPrompt': systemPrompt,
  };

  ChatConfig copyWith({
    final String? defaultProvider,
    final String? defaultModel,
    final String? systemPrompt,
  }) => ChatConfig(
    defaultProvider: defaultProvider ?? this.defaultProvider,
    defaultModel: defaultModel ?? this.defaultModel,
    systemPrompt: systemPrompt ?? this.systemPrompt,
  );
}

/// One advertised select choice. Non-secret.
final class AcpAdvertisedChoice {
  const AcpAdvertisedChoice({required this.value, required this.name});

  final String value;
  final String name;

  Map<String, dynamic> toJson() => {'value': value, 'name': name};
}

/// One advertised config option (model, thought level, and whatever
/// else the agent offered).
final class AcpAdvertisedOption {
  const AcpAdvertisedOption({
    required this.id,
    required this.name,
    this.currentValue = '',
    this.choices = const [],
  });

  final String id;
  final String name;
  final String currentValue;
  final List<AcpAdvertisedChoice> choices;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (currentValue.isNotEmpty) 'currentValue': currentValue,
    'options': [for (final choice in choices) choice.toJson()],
  };
}

/// One advertised session mode.
final class AcpAdvertisedMode {
  const AcpAdvertisedMode({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// Saved ACP session overrides for one catalog id, plus the last
/// advertised surface so settings can render before the next handshake.
/// An empty [mode] and an empty [config] leave the agent default.
final class AcpSessionPreference {
  const AcpSessionPreference({
    this.mode = '',
    this.config = const {},
    this.currentModeId = '',
    this.modes = const [],
    this.options = const [],
  });

  final String mode;
  final Map<String, String> config;
  final String currentModeId;
  final List<AcpAdvertisedMode> modes;
  final List<AcpAdvertisedOption> options;

  bool get hasSurface => modes.isNotEmpty || options.isNotEmpty;

  bool get isEmpty =>
      mode.trim().isEmpty &&
      config.isEmpty &&
      !hasSurface &&
      currentModeId.isEmpty;

  AcpSessionPreference copyWith({
    final String? mode,
    final Map<String, String>? config,
    final String? currentModeId,
    final List<AcpAdvertisedMode>? modes,
    final List<AcpAdvertisedOption>? options,
  }) => AcpSessionPreference(
    mode: mode ?? this.mode,
    config: config ?? this.config,
    currentModeId: currentModeId ?? this.currentModeId,
    modes: modes ?? this.modes,
    options: options ?? this.options,
  );

  Map<String, dynamic> toJson() => {
    if (mode.trim().isNotEmpty) 'mode': mode.trim(),
    if (config.isNotEmpty) 'config': config,
    if (hasSurface || currentModeId.isNotEmpty)
      'advertised': {
        if (currentModeId.isNotEmpty) 'currentModeId': currentModeId,
        if (modes.isNotEmpty)
          'modes': [for (final mode in modes) mode.toJson()],
        if (options.isNotEmpty)
          'configOptions': [for (final option in options) option.toJson()],
      },
  };

  bool sameAs(final AcpSessionPreference other) =>
      mode == other.mode &&
      currentModeId == other.currentModeId &&
      _stringMapEquals(config, other.config) &&
      _modesEqual(modes, other.modes) &&
      _optionsEqual(options, other.options);
}

bool _stringMapEquals(
  final Map<String, String> a,
  final Map<String, String> b,
) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

bool _modesEqual(
  final List<AcpAdvertisedMode> a,
  final List<AcpAdvertisedMode> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].id != b[i].id || a[i].name != b[i].name) return false;
  }
  return true;
}

bool _optionsEqual(
  final List<AcpAdvertisedOption> a,
  final List<AcpAdvertisedOption> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].id != b[i].id ||
        a[i].name != b[i].name ||
        a[i].currentValue != b[i].currentValue ||
        a[i].choices.length != b[i].choices.length) {
      return false;
    }
    for (var j = 0; j < a[i].choices.length; j++) {
      if (a[i].choices[j].value != b[i].choices[j].value ||
          a[i].choices[j].name != b[i].choices[j].name) {
        return false;
      }
    }
  }
  return true;
}

AcpSessionPreference? _sessionPreferenceFromJson(final Object? raw) {
  if (raw is! Map) return null;
  final json = raw.cast<String, dynamic>();
  final config = <String, String>{};
  final rawConfig = json['config'];
  if (rawConfig is Map) {
    rawConfig.forEach((final key, final value) {
      if (value is String &&
          value.trim().isNotEmpty &&
          '$key'.trim().isNotEmpty) {
        config['$key'.trim()] = value.trim();
      }
    });
  }
  final advertised = json['advertised'];
  final modes = <AcpAdvertisedMode>[];
  final options = <AcpAdvertisedOption>[];
  var currentModeId = '';
  if (advertised is Map) {
    final current = advertised['currentModeId'];
    if (current is String) currentModeId = current;
    final rawModes = advertised['modes'];
    if (rawModes is List) {
      for (final item in rawModes) {
        if (item is! Map) continue;
        final id = item['id'];
        if (id is! String || id.isEmpty) continue;
        final name = item['name'];
        modes.add(
          AcpAdvertisedMode(
            id: id,
            name: name is String && name.isNotEmpty ? name : id,
          ),
        );
      }
    }
    final rawOptions = advertised['configOptions'];
    if (rawOptions is List) {
      for (final item in rawOptions) {
        if (item is! Map) continue;
        final id = item['id'];
        if (id is! String || id.isEmpty) continue;
        final name = item['name'];
        final currentValue = item['currentValue'];
        final choices = <AcpAdvertisedChoice>[];
        final rawChoices = item['options'];
        if (rawChoices is List) {
          for (final choice in rawChoices) {
            if (choice is! Map) continue;
            final value = choice['value'];
            if (value is! String || value.isEmpty) continue;
            final choiceName = choice['name'];
            choices.add(
              AcpAdvertisedChoice(
                value: value,
                name: choiceName is String && choiceName.isNotEmpty
                    ? choiceName
                    : value,
              ),
            );
          }
        }
        if (choices.isEmpty) continue;
        options.add(
          AcpAdvertisedOption(
            id: id,
            name: name is String && name.isNotEmpty ? name : id,
            currentValue: currentValue is String ? currentValue : '',
            choices: choices,
          ),
        );
      }
    }
  }
  final mode = json['mode'];
  return AcpSessionPreference(
    mode: mode is String ? mode.trim() : '',
    config: config,
    currentModeId: currentModeId,
    modes: modes,
    options: options,
  );
}

/// The whole configuration document.
final class AgentPlatformConfig {
  const AgentPlatformConfig({
    this.version = currentVersion,
    this.agentServers = const {},
    this.providers = const {},
    this.chat = const ChatConfig(),
    this.sessionOptions = const {},
  });

  factory AgentPlatformConfig.fromJson(final Map<String, dynamic> json) {
    final version = json['version'] is int
        ? json['version'] as int
        : currentVersion;
    final servers = <String, AgentServerConfig>{};
    final rawServers = json['agentServers'];
    if (rawServers is Map) {
      rawServers.forEach((final key, final value) {
        if (value is Map) {
          servers['$key'] = AgentServerConfig.fromJson(
            value.cast<String, dynamic>(),
          );
        }
      });
    }
    final providers = <String, ProviderConfig>{};
    final rawProviders = json['providers'];
    if (rawProviders is Map) {
      rawProviders.forEach((final key, final value) {
        if (value is Map) {
          providers['$key'] = ProviderConfig.fromJson(
            value.cast<String, dynamic>(),
          );
        }
      });
    }
    final sessions = <String, AcpSessionPreference>{};
    final rawSessions = json['sessionOptions'];
    if (rawSessions is Map) {
      rawSessions.forEach((final key, final value) {
        final preference = _sessionPreferenceFromJson(value);
        if (preference != null &&
            !preference.isEmpty &&
            '$key'.trim().isNotEmpty) {
          sessions['$key'.trim()] = preference;
        }
      });
    }
    return AgentPlatformConfig(
      version: version,
      agentServers: servers,
      providers: providers,
      chat: json['chat'] is Map
          ? ChatConfig.fromJson((json['chat'] as Map).cast<String, dynamic>())
          : const ChatConfig(),
      sessionOptions: sessions,
    );
  }

  factory AgentPlatformConfig.decode(final String contents) {
    if (contents.trim().isEmpty) return AgentPlatformConfig.defaults();
    final decoded = jsonDecode(contents);
    if (decoded is Map<String, dynamic>) {
      return AgentPlatformConfig.fromJson(decoded);
    }
    if (decoded is Map) {
      return AgentPlatformConfig.fromJson(decoded.cast<String, dynamic>());
    }
    throw const FormatException('agent config must be a JSON object');
  }

  /// Factory defaults: the hosted OpenRouter provider lane exists, no agent
  /// servers registered (the built-in catalog covers the known CLIs).
  factory AgentPlatformConfig.defaults() => const AgentPlatformConfig(
    providers: {openRouterId: ProviderConfig(apiKeyEnv: 'OPENROUTER_API_KEY')},
  );

  /// Known hosted provider registry keys and their factory defaults.
  static const String openRouterId = 'open_router';

  static const int currentVersion = 1;

  final int version;
  final Map<String, AgentServerConfig> agentServers;
  final Map<String, ProviderConfig> providers;
  final ChatConfig chat;

  /// Per catalog id (`antigravity`, `grok`, `codex`). Values are option
  /// ids and labels, never credentials.
  final Map<String, AcpSessionPreference> sessionOptions;

  Map<String, dynamic> toJson() => {
    'version': version,
    if (agentServers.isNotEmpty)
      'agentServers': {
        for (final entry in agentServers.entries)
          entry.key: entry.value.toJson(),
      },
    if (providers.isNotEmpty)
      'providers': {
        for (final entry in providers.entries) entry.key: entry.value.toJson(),
      },
    'chat': chat.toJson(),
    if (sessionOptions.isNotEmpty)
      'sessionOptions': {
        for (final entry in sessionOptions.entries)
          if (!entry.value.isEmpty) entry.key: entry.value.toJson(),
      },
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Expands `${VAR}` references against [environment]. Unknown variables
  /// expand to the empty string and are reported as [missing] so surfaces
  /// can name the fix ("set OPENROUTER_API_KEY").
  ({String value, List<String> missing}) expandEnv(
    final String raw, {
    final Map<String, String> environment = const {},
  }) {
    final missing = <String>[];
    final value = raw.replaceAllMapped(_envPattern, (final match) {
      final name = match.group(1) ?? '';
      final resolved = environment[name];
      if (resolved == null) missing.add(name);
      return resolved ?? '';
    });
    return (value: value, missing: missing);
  }

  AgentPlatformConfig copyWith({
    final Map<String, AgentServerConfig>? agentServers,
    final Map<String, ProviderConfig>? providers,
    final ChatConfig? chat,
    final Map<String, AcpSessionPreference>? sessionOptions,
  }) => AgentPlatformConfig(
    version: version,
    agentServers: agentServers ?? this.agentServers,
    providers: providers ?? this.providers,
    chat: chat ?? this.chat,
    sessionOptions: sessionOptions ?? this.sessionOptions,
  );
}

final RegExp _envPattern = RegExp(r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}');

String? _nonEmptyString(final Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

List<String> _stringList(final Object? value) => value is List
    ? [
        for (final item in value)
          if (item is String && item.isNotEmpty) item,
      ]
    : const [];

Map<String, String> _stringMap(final Object? value) => value is Map
    ? {
        for (final entry in value.entries)
          if (entry.value is String) '${entry.key}': entry.value as String,
      }
    : const {};
