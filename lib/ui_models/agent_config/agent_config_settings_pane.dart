import 'package:flutter/foundation.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/acp/antigravity_install_exception.dart';
import 'package:lastanswer/ui_models/agent_config/agent_config.dart';
import 'package:lastanswer/ui_models/agent_config/antigravity_install_stub.dart'
    if (dart.library.io) 'package:lastanswer/data_agents/acp/antigravity_install_action.dart';

/// The user-friendly wrapper over the agent-servers half of the one
/// agent config document (Zed-parity): register ACP agent servers
/// (`command`/`args`/`env`). Edits accumulate in a draft and land in
/// the file on SAVE — file and UI edit the same document, never
/// diverge.
///
/// ADR 0032 — this pane used to also edit inference providers, chat
/// defaults and the subscription plans; ALL of that lives in the
/// Models surface now (the world palette is the dispatch truth, the
/// subscription panes ride their catalog rows). The stored
/// `providers`/`chat` entries keep their read-only fallback role (the
/// brain pickers' hosted-model derivation) — this pane no longer
/// writes them.
///
/// DESIGN.md discipline: a pane, not a page; label gutter + mono fields;
/// hairlines separate regions; no cards/chips; every actionable element
/// carries an `agent_config.*` key.
class AgentConfigSettingsPane extends StatefulWidget {
  const AgentConfigSettingsPane({this.closeOnSave = true, super.key});

  /// True when shown modally (save closes the sheet); false when embedded
  /// as a settings section (save stays put).
  final bool closeOnSave;

  /// Re-opens the pane as a modal sheet from any surface (chat toolbar,
  /// agent-doc status rule).
  static Future<void> show(final BuildContext context) => showLaSheet<void>(
    context: context,
    builder: (final context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (final context, final scrollController) => SingleChildScrollView(
        controller: scrollController,
        child: const Padding(
          padding: EdgeInsets.only(bottom: 24),
          child: AgentConfigSettingsPane(),
        ),
      ),
    ),
  );

  @override
  State<AgentConfigSettingsPane> createState() =>
      _AgentConfigSettingsPaneState();
}

class _AgentConfigSettingsPaneState extends State<AgentConfigSettingsPane> {
  AgentConfigStore get _store => context.read<AgentConfigStore>();

  final _serverControllers = <String, _ServerFields>{};
  String? _saveError;
  String? _antigravityMessage;
  bool _antigravityBusy = false;

  @override
  void initState() {
    super.initState();
    _resetFromStore();
  }

  void _resetFromStore() {
    _draft = _store.config;
    _serverControllers
      ..clear()
      ..addAll({
        for (final entry in _draft.agentServers.entries)
          entry.key: _ServerFields(entry.value),
      });
  }

  late AgentPlatformConfig _draft;

  Future<void> _save() async {
    try {
      await _store.save(
        _draft.copyWith(
          agentServers: {
            for (final entry in _serverControllers.entries)
              if (entry.key.trim().isNotEmpty)
                entry.key: entry.value.toConfig(),
          },
        ),
      );
      if (!mounted) return;
      setState(() => _saveError = null);
      if (mounted && widget.closeOnSave) Navigator.of(context).maybePop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saveError = error.toString());
    }
  }

  @override
  Widget build(final BuildContext context) {
    context.watch<AgentConfigStore>();
    final theme = context.laUi;
    // Self-scrolling: the pane must not overflow any host (sheet,
    // section, narrow window) as rows are added.
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                Text(context.l10n.agentSettingsTitle, style: theme.emphasis),
                const Spacer(),
                LaButton(
                  key: const Key('agent_config.save'),
                  variant: LaButtonVariant.ghost,
                  onPressed: _save,
                  label: context.l10n.save,
                ),
              ],
            ),
          ),
          if (_store.lastError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                context.l10n.agentConfigUnreadable(_store.lastError!),
                key: const Key('agent_config.load_error'),
                style: theme.compact.copyWith(color: theme.danger),
              ),
            ),
          const _PaneDivider(),
          _agentsSection(theme),
          if (_saveError != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _saveError!,
                style: theme.compact.copyWith(color: theme.danger),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // AGENT SERVERS
  // ------------------------------------------------------------------

  Widget _agentsSection(final LaUiTheme theme) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            Text(
              context.l10n.agentServersSection.toUpperCase(),
              style: _sectionLabel(theme),
            ),
            const Spacer(),
            LaButton(
              key: const Key('agent_config.server.add'),
              variant: LaButtonVariant.ghost,
              onPressed: () => setState(() {
                _serverControllers['server-${_serverControllers.length + 1}'] =
                    _ServerFields(const AgentServerConfig(command: ''));
              }),
              label: '+ ${context.l10n.agentServerAdd}',
            ),
          ],
        ),
        if (!kIsWeb) _antigravityButton(),
        if (_antigravityMessage != null)
          Text(
            _antigravityMessage!,
            key: const Key('agent_config.antigravity.status'),
            style: theme.compact,
          ),
        _sessionBlock(theme, 'antigravity', emptyHint: _antigravityInstalled),
        _sessionBlock(theme, 'grok'),
        _sessionBlock(theme, 'codex'),
        if (_serverControllers.isEmpty)
          Text(context.l10n.agentServersEmptyHint, style: theme.compact),
        for (final entry in _serverControllers.entries)
          _serverRow(theme, entry.key, entry.value),
      ],
    ),
  );

  bool get _antigravityInstalled {
    final saved = _store.config.agentServers['antigravity'];
    return saved != null && saved.command.trim().isNotEmpty;
  }

  Widget _antigravityButton() {
    final l10n = context.l10n;
    if (_antigravityInstalled) {
      return LaButton(
        key: const Key('agent_config.antigravity.signin'),
        variant: LaButtonVariant.ghost,
        onPressed: _antigravityBusy ? null : _signInAntigravity,
        label: l10n.agentAntigravitySignIn,
      );
    }
    return LaButton(
      key: const Key('agent_config.antigravity.install'),
      variant: LaButtonVariant.ghost,
      onPressed: _antigravityBusy ? null : _installAntigravity,
      label: _antigravityBusy
          ? l10n.agentAntigravityInstalling
          : l10n.agentAntigravityInstall,
    );
  }

  Future<void> _installAntigravity() async {
    setState(() {
      _antigravityBusy = true;
      _antigravityMessage = context.l10n.agentAntigravityInstalling;
    });
    try {
      final installed = await installManagedAntigravity();
      if (!mounted) return;
      final config = AgentServerConfig(
        command: installed.command,
        displayName: 'Antigravity',
        args: installed.args,
      );
      await _store.putAgentServer('antigravity', config);
      if (!mounted) return;
      final previous = _serverControllers.remove('antigravity');
      previous?.name.dispose();
      previous?.command.dispose();
      previous?.args.dispose();
      previous?.env.dispose();
      _serverControllers['antigravity'] = _ServerFields(config);
      setState(() {
        _antigravityBusy = false;
        _antigravityMessage = null;
      });
    } on AntigravityHashMismatch {
      if (!mounted) return;
      setState(() {
        _antigravityBusy = false;
        _antigravityMessage = context.l10n.agentAntigravityHashMismatch;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _antigravityBusy = false;
        _antigravityMessage = error.toString();
      });
    }
  }

  Future<void> _signInAntigravity() async {
    final saved = _store.config.agentServers['antigravity'];
    if (saved == null || saved.command.trim().isEmpty) return;
    setState(() {
      _antigravityBusy = true;
      _antigravityMessage = context.l10n.agentAntigravitySignIn;
    });
    try {
      final signedIn = await signInManagedAntigravity(
        command: saved.command,
        args: saved.args,
      );
      if (!mounted) return;
      setState(() {
        _antigravityBusy = false;
        _antigravityMessage = signedIn
            ? context.l10n.agentAntigravitySignedIn
            : context.l10n.agentAntigravityAuthUnavailable;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _antigravityBusy = false;
        _antigravityMessage = error.toString();
      });
    }
  }

  Widget _sessionBlock(
    final LaUiTheme theme,
    final String agentId, {
    final bool emptyHint = false,
  }) {
    final preference =
        _store.config.sessionOptions[agentId] ?? const AcpSessionPreference();
    final rows = <Widget>[
      for (final option in preference.options)
        _optionRow(theme, agentId, preference, option),
      if (preference.modes.isNotEmpty) _modeRow(theme, agentId, preference),
    ];
    if (rows.isEmpty) {
      if (!emptyHint) return const SizedBox.shrink();
      return Text(
        context.l10n.agentSessionOptionsEmpty,
        key: Key('agent_config.session.$agentId.empty'),
        style: theme.compact,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        if (agentId != 'antigravity')
          Text(_sessionAgentLabel(agentId), style: _sectionLabel(theme)),
        Text(context.l10n.agentSessionOptionsHint, style: theme.compact),
        ...rows,
      ],
    );
  }

  String _sessionAgentLabel(final String agentId) => switch (agentId) {
    'grok' => 'Grok',
    'codex' => 'Codex',
    _ => agentId,
  };

  Widget _optionRow(
    final LaUiTheme theme,
    final String agentId,
    final AcpSessionPreference preference,
    final AcpAdvertisedOption option,
  ) {
    final saved = preference.config[option.id];
    final selected =
        saved != null &&
            option.choices.any((final choice) => choice.value == saved)
        ? saved
        : option.currentValue;
    return _choiceRow(
      theme,
      label: option.name,
      rowKey: 'agent_config.session.$agentId.config.${option.id}',
      choices: [
        for (final choice in option.choices)
          (value: choice.value, name: choice.name),
      ],
      selected: selected,
      onSelect: (final value) => _chooseConfig(agentId, option.id, value),
    );
  }

  Widget _modeRow(
    final LaUiTheme theme,
    final String agentId,
    final AcpSessionPreference preference,
  ) {
    final saved = preference.mode.trim();
    final selected =
        preference.modes.any((final mode) => mode.id == saved) &&
            saved.isNotEmpty
        ? saved
        : preference.currentModeId;
    return _choiceRow(
      theme,
      label: context.l10n.agentSessionMode,
      rowKey: 'agent_config.session.$agentId.mode',
      choices: [
        for (final mode in preference.modes) (value: mode.id, name: mode.name),
      ],
      selected: selected,
      onSelect: (final value) => _chooseMode(agentId, value),
    );
  }

  Widget _choiceRow(
    final LaUiTheme theme, {
    required final String label,
    required final String rowKey,
    required final List<({String value, String name})> choices,
    required final String selected,
    required final Future<void> Function(String value) onSelect,
  }) => Column(
    key: Key(rowKey),
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(label, style: theme.micro),
      Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final choice in choices)
            GestureDetector(
              key: Key('$rowKey.${choice.value}'),
              onTap: _antigravityBusy || choice.value == selected
                  ? null
                  : () {
                      unawaited(onSelect(choice.value));
                    },
              child: Text(
                choice.name,
                style: _mono(
                  theme,
                  color: choice.value == selected ? null : theme.inkQuiet,
                ),
              ),
            ),
        ],
      ),
    ],
  );

  Future<void> _chooseConfig(
    final String agentId,
    final String optionId,
    final String value,
  ) async {
    final current =
        _store.config.sessionOptions[agentId] ?? const AcpSessionPreference();
    final config = {...current.config, optionId: value};
    await _store.putSessionChoices(agentId, mode: current.mode, config: config);
    if (!mounted) return;
    final saved =
        _store.config.sessionOptions[agentId] ?? const AcpSessionPreference();
    await AcpAgentRuntime.pushSessionChoices(
      agentId: agentId,
      mode: saved.mode,
      config: saved.config,
    );
  }

  Future<void> _chooseMode(final String agentId, final String mode) async {
    final current =
        _store.config.sessionOptions[agentId] ?? const AcpSessionPreference();
    await _store.putSessionChoices(agentId, mode: mode, config: current.config);
    if (!mounted) return;
    final saved =
        _store.config.sessionOptions[agentId] ?? const AcpSessionPreference();
    await AcpAgentRuntime.pushSessionChoices(
      agentId: agentId,
      mode: saved.mode,
      config: saved.config,
    );
  }

  Widget _serverRow(
    final LaUiTheme theme,
    final String id,
    final _ServerFields fields,
  ) => Container(
    // A row container is a grouping rule on the grid, not decorative chrome.
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      border: Border.all(color: theme.rule, width: 0.6),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: _field(
                theme,
                key: Key('agent_config.server.$id.name'),
                controller: fields.name,
                hint: context.l10n.agentServerNameHint,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                theme,
                key: Key('agent_config.server.$id.command'),
                controller: fields.command,
                hint: context.l10n.agentServerCommandHint,
              ),
            ),
            LaButton.icon(
              key: Key('agent_config.server.$id.remove'),
              size: LaButtonSize.sm,
              tooltip: context.l10n.agentServerRemove,
              onPressed: () => setState(() {
                _serverControllers.remove(id);
              }),
              icon: const Icon(Icons.close, size: 16),
            ),
          ],
        ),
        _field(
          theme,
          key: Key('agent_config.server.$id.args'),
          controller: fields.args,
          hint: context.l10n.agentServerArgsHint,
        ),
        _field(
          theme,
          key: Key('agent_config.server.$id.env'),
          controller: fields.env,
          hint: context.l10n.agentServerEnvHint,
          maxLines: 2,
        ),
      ],
    ),
  );

  // ------------------------------------------------------------------
  // shared quiet widgets (no chrome — label + hairline underline)
  // ------------------------------------------------------------------

  Widget _field(
    final LaUiTheme theme, {
    required final Key key,
    required final TextEditingController controller,
    required final String hint,
    final int maxLines = 1,
  }) => LaField(
    key: key,
    controller: controller,
    maxLines: maxLines,
    style: _mono(theme),
    placeholder: hint,
    placeholderStyle: _mono(theme, color: theme.inkQuiet),
  );

  TextStyle _sectionLabel(final LaUiTheme theme) =>
      theme.micro.copyWith(letterSpacing: 1.2);

  TextStyle _mono(final LaUiTheme theme, {final Color? color}) =>
      color == null ? theme.mono : theme.mono.copyWith(color: color);
}

/// The pane's 16px hairline separator (was `Divider(height: 16)`).
class _PaneDivider extends StatelessWidget {
  const _PaneDivider();

  @override
  Widget build(final BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: LaHairline(),
  );
}

final class _ServerFields {
  _ServerFields(AgentServerConfig config)
    : name = TextEditingController(text: config.displayName ?? ''),
      command = TextEditingController(text: config.command),
      args = TextEditingController(text: config.args.join(', ')),
      env = TextEditingController(
        text: config.env.entries.map((e) => '${e.key}=${e.value}').join('\n'),
      );

  final TextEditingController name;
  final TextEditingController command;
  final TextEditingController args;
  final TextEditingController env;

  AgentServerConfig toConfig() => AgentServerConfig(
    command: command.text.trim(),
    displayName: name.text.trim().isEmpty ? null : name.text.trim(),
    args: args.text
        .split(',')
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList(),
    env: {
      for (final line in env.text.split('\n'))
        if (line.contains('='))
          line.substring(0, line.indexOf('=')).trim(): line
              .substring(line.indexOf('=') + 1)
              .trim(),
    },
  );
}
