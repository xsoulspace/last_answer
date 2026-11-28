/// ADR 0023 §1a — THE one actor-identity editor, embedded by both edit
/// surfaces: the context column's actor panel (PEOPLE tab, focused
/// actor) and the `actor:<id>` info surface. Everything here applies
/// IMMEDIATELY: no Save, no modal, no draft transaction. `updateActor`
/// is already a partial, durable, atomic write — the editor mirrors that
/// shape in [onChanged] and lets the caller forward named fields.
///
/// Text fields use a hybrid commit (a short debounce so the surface feels
/// live, a guaranteed commit on blur/Enter); every other control commits
/// on activation. One quiet header revert restores the values this panel
/// opened with (an honest write through the same verb, not a fake undo).
///
/// Fields: name, role, persona, brain (from [availableBrainOptions]), the
/// per-actor `reasoning=` override, local sampling overrides, the owner-set
/// avatar, the ordered brain set and the self-rebind permission. The caller
/// owns persistence and the loop rebuild — never this widget.
library;

import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/palette_lanes.dart';
import 'package:lastanswer/ui_chat/actor_brain.dart';
import 'package:lastanswer/ui_chat/brain_provider_picker.dart';
import 'package:lastanswer/ui_chat/editable_actor_avatar.dart';

/// The editor's agent-contract widget keys (DESIGN §6) — shared by both
/// surfaces, so intents target the same fields wherever they render.
const actorEditorNameKey = 'actor.edit.name';
const actorEditorRoleKey = 'actor.edit.role';
const actorEditorPersonaKey = 'actor.edit.persona';
const actorEditorBrainKey = 'actor.edit.brain';
const actorEditorBrainSetOwnKey = 'actor.edit.brainSet.own';
const actorEditorBrainSetAddKey = 'actor.edit.brainSet.add';
const actorEditorSelfBindKey = 'actor.edit.selfBind';
const actorEditorTemperatureKey = 'actor.edit.temperature';
const actorEditorRepetitionKey = 'actor.edit.repetitionPenalty';
const actorEditorRevertKey = 'actor.edit.revert';

/// One field (or a coherent group, such as a rebuilt brainRef) applied
/// now. Null-named fields keep today's value — exactly the partial shape
/// of `RealmChatService.updateActor`.
typedef ActorFieldChanged =
    void Function({
      String? displayName,
      String? role,
      String? systemPrompt,
      String? brainRef,
      String? avatar,
      List<String>? brainSet,
      bool? selfBind,
    });

/// One actor's inline edit form. Compact, immediate, no Save.
final class ActorProfileEditor extends StatefulWidget {
  const ActorProfileEditor({
    required this.profile,
    required this.brainOptions,
    required this.onChanged,
    this.tiersForBrain,
    this.initialBrainSet = const <String>[],
    this.initialSelfBind = true,
    this.castProviders = const {},
    this.includeAvatar = true,
    super.key,
  });

  /// The identity being edited — the fields seed from it.
  final ActorProfile profile;

  /// The brain picker's options (the runtime's [availableBrainOptions]).
  final List<({String ref, String label})> brainOptions;

  /// Palette rung id → provider id, so cast models nest under the
  /// provider the document declared.
  final Map<String, String> castProviders;

  /// Applied on EVERY change — one named field at a time.
  final ActorFieldChanged onChanged;

  /// ADR 0143 — the durable row's ordered brain set seed (empty =
  /// Automatic, the world policy whole).
  final List<String> initialBrainSet;

  /// ADR 0143 — the durable row's self-rebind seed.
  final bool initialSelfBind;

  /// The reasoning tiers the SELECTED brain's lane declares; null hides
  /// the reasoning block entirely (hosts without a palette read model).
  final List<String> Function(String brainRef)? tiersForBrain;

  /// False when the embedding renders the editable avatar in its OWN
  /// identity header (the `actor:<id>` tab) — one mark, one control.
  final bool includeAvatar;

  @override
  State<ActorProfileEditor> createState() => _ActorProfileEditorState();
}

class _ActorProfileEditorState extends State<ActorProfileEditor> {
  static const _debounce = Duration(milliseconds: 400);

  late TextEditingController _name;
  late TextEditingController _role;
  late TextEditingController _persona;
  late TextEditingController _temperature;
  late TextEditingController _repetition;
  late FocusNode _nameFocus;
  late FocusNode _roleFocus;
  late FocusNode _personaFocus;
  late FocusNode _temperatureFocus;
  late FocusNode _repetitionFocus;

  late String? _brainBase;
  late String? _avatar;
  late String? _reasoning;
  late bool _ownSetOn;
  late List<String> _brainSet;
  late bool _selfBind;

  /// What the durable record holds after our writes. Text buffers may
  /// be ahead of it while the debounce is pending.
  late Map<String, Object?> _last;

  /// The values this panel opened with — the one session revert target.
  late Map<String, Object?> _initial;

  final Map<String, Timer> _timers = <String, Timer>{};
  var _seeded = false;

  @override
  void initState() {
    super.initState();
    _seed();
  }

  @override
  void didUpdateWidget(final ActorProfileEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profile != oldWidget.profile) {
      // A changed profile from OUR OWN write already matches `_last`; only
      // an external edit (another seat, a revive) re-bases the panel and
      // moves the revert target.
      if (widget.profile.displayName != _last['displayName'] ||
          widget.profile.brainRef != _last['brainRef']) {
        _seed();
      }
    }
    // An avatar changed in the embedding's own identity header is still
    // part of this session: keep the revert target honest.
    if (widget.profile.avatar != _last['avatar']) {
      setState(() => _last['avatar'] = widget.profile.avatar);
    }
  }

  Map<String, Object?> _values() => <String, Object?>{
    'displayName': widget.profile.displayName,
    'role': widget.profile.role,
    'systemPrompt': widget.profile.systemPrompt,
    'brainRef': widget.profile.brainRef,
    'avatar': widget.profile.avatar,
    'brainSet': [...widget.initialBrainSet],
    'selfBind': widget.initialSelfBind,
  };

  void _apply(final Map<String, Object?> values) {
    final brainRef = values['brainRef']! as String;
    final parsed = parseLocalBrainRef(brainRef);
    _name.text = values['displayName']! as String;
    _role.text = values['role']! as String;
    _persona.text = values['systemPrompt']! as String;
    _temperature.text = parsed?.temperature?.toString() ?? '';
    _repetition.text = parsed?.repetitionPenalty?.toString() ?? '';
    _brainBase = parsed != null
        ? buildLocalBrainRef(
            parsed.cast,
            lora: parsed.lora,
            loraScale: parsed.loraScale,
          )
        : (brainRef.isEmpty ? null : brainRefBase(brainRef));
    _reasoning = brainParam(brainRef, 'reasoning');
    _avatar = values['avatar'] as String?;
    final set = values['brainSet']! as List<String>;
    _ownSetOn = set.isNotEmpty;
    _brainSet = [...set];
    _selfBind = values['selfBind']! as bool;
  }

  void _seed() {
    final values = _values();
    if (_seeded) {
      _name.dispose();
      _role.dispose();
      _persona.dispose();
      _temperature.dispose();
      _repetition.dispose();
      _nameFocus.dispose();
      _roleFocus.dispose();
      _personaFocus.dispose();
      _temperatureFocus.dispose();
      _repetitionFocus.dispose();
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    }
    _seeded = true;
    _name = TextEditingController();
    _role = TextEditingController();
    _persona = TextEditingController();
    _temperature = TextEditingController();
    _repetition = TextEditingController();
    _nameFocus = FocusNode()..addListener(_nameBlur);
    _roleFocus = FocusNode()..addListener(_roleBlur);
    _personaFocus = FocusNode()..addListener(_personaBlur);
    _temperatureFocus = FocusNode()..addListener(_temperatureBlur);
    _repetitionFocus = FocusNode()..addListener(_repetitionBlur);
    _apply(values);
    _last = values;
    _initial = <String, Object?>{
      ...values,
      'brainSet': [...values['brainSet']! as List<String>],
    };
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _name.dispose();
    _role.dispose();
    _persona.dispose();
    _temperature.dispose();
    _repetition.dispose();
    _nameFocus.dispose();
    _roleFocus.dispose();
    _personaFocus.dispose();
    _temperatureFocus.dispose();
    _repetitionFocus.dispose();
    super.dispose();
  }

  bool get _isLocalBinding => (_brainBase ?? '').startsWith('local:');

  bool get _dirty {
    for (final entry in _initial.entries) {
      final now = _last[entry.key];
      final same = entry.value is List<String>
          ? _sameList(entry.value! as List<String>, now! as List<String>)
          : entry.value == now;
      if (!same) return true;
    }
    return _name.text.trim() != _last['displayName'] ||
        _role.text.trim() != _last['role'] ||
        _persona.text != _last['systemPrompt'] ||
        _builtBrainRef() != _last['brainRef'];
  }

  static bool _sameList(final List<String> a, final List<String> b) =>
      a.length == b.length &&
      List.generate(a.length, (final i) => a[i] == b[i]).every((final x) => x);

  // ---- the immediate write lane ----

  void _emit({
    String? displayName,
    String? role,
    String? systemPrompt,
    String? brainRef,
    String? avatar,
    List<String>? brainSet,
    bool? selfBind,
  }) {
    if (displayName != null) _last['displayName'] = displayName;
    if (role != null) _last['role'] = role;
    if (systemPrompt != null) _last['systemPrompt'] = systemPrompt;
    if (brainRef != null) _last['brainRef'] = brainRef;
    if (avatar != null) _last['avatar'] = avatar;
    if (brainSet != null) _last['brainSet'] = [...brainSet];
    if (selfBind != null) _last['selfBind'] = selfBind;
    setState(() {});
    widget.onChanged(
      displayName: displayName,
      role: role,
      systemPrompt: systemPrompt,
      brainRef: brainRef,
      avatar: avatar,
      brainSet: brainSet,
      selfBind: selfBind,
    );
  }

  String _builtBrainRef() {
    final base = _brainBase;
    if (base == null || base.isEmpty) return widget.profile.brainRef;
    final ref = _isLocalBinding
        ? buildLocalBrainRef(
            base.substring('local:'.length),
            temperature: double.tryParse(_temperature.text.trim()),
            repetitionPenalty: double.tryParse(_repetition.text.trim()),
            lora: parseLocalBrainRef(base)?.lora,
            loraScale: parseLocalBrainRef(base)?.loraScale,
          )
        : base;
    return withBrainParam(ref, 'reasoning', _reasoning);
  }

  void _commitBrainRef() {
    final ref = _builtBrainRef();
    if (ref == _last['brainRef']) return;
    _emit(brainRef: ref);
  }

  void _commitText(
    final String key,
    final TextEditingController controller, {
    final bool verbatim = false,
  }) {
    final value = verbatim ? controller.text : controller.text.trim();
    if (value == _last[key]) return;
    switch (key) {
      case 'displayName':
        _emit(displayName: value);
      case 'role':
        _emit(role: value);
      case 'systemPrompt':
        _emit(systemPrompt: value);
      default:
        break;
    }
  }

  void _defer(final String key, final void Function() commit) {
    _timers[key]?.cancel();
    _timers[key] = Timer(_debounce, commit);
  }

  void _flush(final String key, final void Function() commit) {
    _timers.remove(key)?.cancel();
    commit();
  }

  void _nameBlur() {
    if (!_nameFocus.hasFocus && mounted) {
      _flush('displayName', () => _commitText('displayName', _name));
    }
  }

  void _roleBlur() {
    if (!_roleFocus.hasFocus && mounted) {
      _flush('role', () => _commitText('role', _role));
    }
  }

  void _personaBlur() {
    if (!_personaFocus.hasFocus && mounted) {
      _flush(
        'systemPrompt',
        () => _commitText('systemPrompt', _persona, verbatim: true),
      );
    }
  }

  void _temperatureBlur() {
    if (!_temperatureFocus.hasFocus && mounted) {
      _flush('temperature', _commitBrainRef);
    }
  }

  void _repetitionBlur() {
    if (!_repetitionFocus.hasFocus && mounted) {
      _flush('repetition', _commitBrainRef);
    }
  }

  void _setBrain(final String value) {
    setState(() => _brainBase = value);
    _commitBrainRef();
  }

  void _setReasoning(final String? tier) {
    setState(() => _reasoning = tier);
    _commitBrainRef();
  }

  void _setAvatar(final String avatar) {
    setState(() => _avatar = avatar);
    _emit(avatar: avatar);
  }

  void _changeSet(final List<String> next) {
    setState(() {
      _brainSet = next;
      _ownSetOn = next.isNotEmpty;
    });
    _emit(brainSet: _ownSetOn ? next : const <String>[]);
  }

  void _revert() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _apply(_initial);
    _last = <String, Object?>{
      ..._initial,
      'brainSet': [..._initial['brainSet']! as List<String>],
    };
    setState(() {});
    widget.onChanged(
      displayName: _initial['displayName']! as String,
      role: _initial['role']! as String,
      systemPrompt: _initial['systemPrompt']! as String,
      brainRef: _initial['brainRef']! as String,
      // A null mark is the DERIVED identity; the verb clears with ''.
      avatar: (_initial['avatar'] as String?) ?? '',
      brainSet: [..._initial['brainSet']! as List<String>],
      selfBind: _initial['selfBind']! as bool,
    );
  }

  // ---- the compact layout ----

  Widget _field(
    final BuildContext context,
    final String label,
    final Widget child,
  ) {
    final laUi = context.laUi;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                '$label:',
                style: laUi.compact.copyWith(color: laUi.inkMuted),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _section(
    final BuildContext context,
    final String title,
    final List<Widget> children,
  ) {
    final laUi = context.laUi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text(
          title.toUpperCase(),
          style: laUi.compact.copyWith(fontSize: 10, color: laUi.inkQuiet),
        ),
        const SizedBox(height: 4),
        const LaHairline(),
        ...children,
      ],
    );
  }

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final laUi = context.laUi;
    final options = [
      for (final option in widget.brainOptions) option,
      if (_brainBase != null &&
          _brainBase!.isNotEmpty &&
          !widget.brainOptions.any((option) => option.ref == _brainBase))
        (ref: _brainBase!, label: _brainBase!),
    ];

    String? castIdOf(final String ref) =>
        ref.startsWith('cast:') && ref.length > 'cast:'.length
        ? ref.substring('cast:'.length)
        : null;

    String labelOf(final String castId) =>
        widget.brainOptions
            .where((option) => castIdOf(option.ref) == castId)
            .map((option) => option.label)
            .firstOrNull ??
        castId;

    final avatarProfile = ActorProfile(
      actorId: widget.profile.actorId,
      displayName: _name.text.isEmpty
          ? widget.profile.displayName
          : _name.text.trim(),
      kind: widget.profile.kind,
      brainRef: _last['brainRef'] as String? ?? widget.profile.brainRef,
      role: _role.text,
      systemPrompt: _persona.text,
      avatar: _avatar,
    );

    return Column(
      key: const ValueKey('actor.edit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The displayed mark IS the avatar control. Revert is the only
        // batch affordance left, and it hides when nothing changed.
        Row(
          children: [
            if (widget.includeAvatar) ...[
              EditableActorAvatar(
                profile: avatarProfile,
                size: 28,
                onChanged: _setAvatar,
              ),
              const SizedBox(width: 8),
            ],
            // ONE name, ONE control: the heading IS the text field. No
            // read-only name projection beside it, no "Actor name:" label.
            Expanded(
              child: LaField(
                key: const ValueKey(actorEditorNameKey),
                controller: _name,
                focusNode: _nameFocus,
                placeholder: l10n.actorsNameLabel,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                style: laUi.emphasis.copyWith(fontSize: 15),
                onChanged: (_) => _defer(
                  'displayName',
                  () => _commitText('displayName', _name),
                ),
                onSubmitted: (_) => _flush(
                  'displayName',
                  () => _commitText('displayName', _name),
                ),
              ),
            ),
            if (_dirty)
              LaButton.icon(
                key: const ValueKey(actorEditorRevertKey),
                size: LaButtonSize.sm,
                dense: true,
                icon: const Icon(Icons.undo_outlined, size: 15),
                onPressed: _revert,
              ),
          ],
        ),
        _section(context, l10n.actorsIdentitySection, [
          _field(
            context,
            l10n.actorsRoleLabel,
            LaField(
              key: const ValueKey(actorEditorRoleKey),
              controller: _role,
              focusNode: _roleFocus,
              placeholder: l10n.actorsRoleLabel,
              onChanged: (_) =>
                  _defer('role', () => _commitText('role', _role)),
              onSubmitted: (_) =>
                  _flush('role', () => _commitText('role', _role)),
            ),
          ),
          _field(
            context,
            l10n.actorsPersonaLabel,
            LaField(
              key: const ValueKey(actorEditorPersonaKey),
              controller: _persona,
              focusNode: _personaFocus,
              minLines: 2,
              maxLines: 6,
              placeholder: l10n.actorsPersonaLabel,
              onChanged: (_) => _defer(
                'systemPrompt',
                () => _commitText('systemPrompt', _persona, verbatim: true),
              ),
              onSubmitted: (_) => _flush(
                'systemPrompt',
                () => _commitText('systemPrompt', _persona, verbatim: true),
              ),
            ),
          ),
        ]),
        _section(context, l10n.actorsBrainLabel, [
          _field(
            context,
            l10n.modelsProviders,
            BrainProviderPicker(
              options: options,
              brainRef: _brainBase,
              castProviders: widget.castProviders,
              onChanged: _setBrain,
            ),
          ),
          if (widget.tiersForBrain case final tiersFor?) ...[
            if (tiersFor(_brainBase ?? '').isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.actorsReasoningNoLane,
                  style: laUi.compact.copyWith(color: laUi.inkMuted),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tier in <String>{
                      ...tiersFor(_brainBase ?? ''),
                      ?_reasoning,
                    })
                      LaButton(
                        key: ValueKey('actor.edit.reasoning.$tier'),
                        variant: _reasoning == tier
                            ? LaButtonVariant.primary
                            : LaButtonVariant.ghost,
                        size: LaButtonSize.sm,
                        onPressed: () =>
                            _setReasoning(_reasoning == tier ? null : tier),
                        label: _reasoning == tier
                            ? '✓ ${reasoningEffortTitle(tier)}'
                            : reasoningEffortTitle(tier),
                      ),
                  ],
                ),
              ),
          ],
          _field(
            context,
            l10n.actorsBrainSet,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LaRow(
                  key: const ValueKey(actorEditorBrainSetOwnKey),
                  padding: EdgeInsets.zero,
                  title: Text(
                    _ownSetOn
                        ? l10n.actorsBrainSetOwn
                        : l10n.actorsBrainSetAuto,
                    style: laUi.compact,
                  ),
                  trailing: LaSwitch(
                    value: _ownSetOn,
                    onChanged: (final on) =>
                        _changeSet(on ? _brainSet : const <String>[]),
                  ),
                  onTap: () =>
                      _changeSet(_ownSetOn ? const <String>[] : _brainSet),
                ),
                if (_ownSetOn) ...[
                  for (var i = 0; i < _brainSet.length; i++)
                    Row(
                      key: ValueKey('actor.edit.brainSet.row.${_brainSet[i]}'),
                      children: [
                        Expanded(
                          child: Text(
                            '${i + 1}. ${labelOf(_brainSet[i])}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: laUi.compact,
                          ),
                        ),
                        LaButton.icon(
                          key: ValueKey(
                            'actor.edit.brainSet.up.${_brainSet[i]}',
                          ),
                          size: LaButtonSize.sm,
                          icon: const Icon(
                            Icons.arrow_upward_outlined,
                            size: 16,
                          ),
                          onPressed: i == 0
                              ? null
                              : () {
                                  final next = [..._brainSet];
                                  final moved = next.removeAt(i);
                                  next.insert(i - 1, moved);
                                  _changeSet(next);
                                },
                        ),
                        LaButton.icon(
                          key: ValueKey(
                            'actor.edit.brainSet.down.${_brainSet[i]}',
                          ),
                          size: LaButtonSize.sm,
                          icon: const Icon(
                            Icons.arrow_downward_outlined,
                            size: 16,
                          ),
                          onPressed: i == _brainSet.length - 1
                              ? null
                              : () {
                                  final next = [..._brainSet];
                                  final moved = next.removeAt(i);
                                  next.insert(i + 1, moved);
                                  _changeSet(next);
                                },
                        ),
                        LaButton.icon(
                          key: ValueKey(
                            'actor.edit.brainSet.remove.${_brainSet[i]}',
                          ),
                          size: LaButtonSize.sm,
                          icon: const Icon(Icons.close_outlined, size: 16),
                          onPressed: () => _changeSet([
                            for (var j = 0; j < _brainSet.length; j++)
                              if (j != i) _brainSet[j],
                          ]),
                        ),
                      ],
                    ),
                  if (widget.brainOptions.any(
                    (option) =>
                        castIdOf(option.ref) != null &&
                        !_brainSet.contains(castIdOf(option.ref)),
                  ))
                    LaSelect<String>(
                      key: const ValueKey(actorEditorBrainSetAddKey),
                      expand: true,
                      placeholder: l10n.actorsBrainSetAdd,
                      items: [
                        for (final option in widget.brainOptions)
                          if (castIdOf(option.ref) case final castId?)
                            if (!_brainSet.contains(castId))
                              LaSelectItem(value: castId, label: option.label),
                      ],
                      onChanged: (final id) {
                        if (id != null) _changeSet([..._brainSet, id]);
                      },
                    ),
                ],
              ],
            ),
          ),
          LaRow(
            key: const ValueKey(actorEditorSelfBindKey),
            padding: EdgeInsets.zero,
            title: Text(l10n.actorsSelfBind, style: laUi.compact),
            meta: Text(
              l10n.actorsSelfBindHint,
              style: laUi.compact.copyWith(color: laUi.inkMuted),
            ),
            trailing: LaSwitch(
              value: _selfBind,
              onChanged: (final on) {
                setState(() => _selfBind = on);
                _emit(selfBind: on);
              },
            ),
            onTap: () {
              setState(() => _selfBind = !_selfBind);
              _emit(selfBind: _selfBind);
            },
          ),
        ]),
        if (_isLocalBinding)
          _section(context, l10n.actorsSamplingHint, [
            Row(
              children: [
                Expanded(
                  child: LaField(
                    key: const ValueKey(actorEditorTemperatureKey),
                    controller: _temperature,
                    focusNode: _temperatureFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    placeholder: l10n.actorsTemperatureLabel,
                    onChanged: (_) => _defer('temperature', _commitBrainRef),
                    onSubmitted: (_) => _flush('temperature', _commitBrainRef),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LaField(
                    key: const ValueKey(actorEditorRepetitionKey),
                    controller: _repetition,
                    focusNode: _repetitionFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    placeholder: l10n.actorsRepetitionLabel,
                    onChanged: (_) => _defer('repetition', _commitBrainRef),
                    onSubmitted: (_) => _flush('repetition', _commitBrainRef),
                  ),
                ),
              ],
            ),
          ]),
        const SizedBox(height: 8),
      ],
    );
  }
}
