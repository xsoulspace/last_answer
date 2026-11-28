/// The avatar the human SEES is the avatar they CHANGE (DESIGN §6, direct
/// manipulation): no detached "Avatar" button, no modal. Tapping the
/// displayed identicon opens an anchored compact palette — curated glyphs,
/// one custom mark, Clear — and each choice writes immediately through
/// [onChanged]. The caller owns the durable write (`updateActor`), so the
/// same widget serves every actor and the device human.
///
/// Widget keys stay the agent contract from the retired dialog:
/// `actor.avatar.glyph.<name>`, `actor.avatar.custom`, `actor.avatar.clear`,
/// plus `actor.avatar.trigger.<actorId>` on the displayed mark itself.
library;

import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/ui_chat/actor_avatar.dart';

final class EditableActorAvatar extends StatefulWidget {
  const EditableActorAvatar({
    required this.profile,
    required this.onChanged,
    this.size = 22,
    super.key,
  });

  /// The identity whose mark is shown. The avatar is seeded from it and
  /// re-seeded when a durable write lands.
  final ActorProfile profile;

  /// `''` clears the mark back to the derived identity; any other string
  /// sets it. Called on activation, never on mere hover.
  final ValueChanged<String> onChanged;

  /// The identicon's side length (22 px is the rail/header home).
  final double size;

  @override
  State<EditableActorAvatar> createState() => _EditableActorAvatarState();
}

class _EditableActorAvatarState extends State<EditableActorAvatar> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;
  late String _selected;
  LaMenuAnchorState? _anchor;

  @override
  void initState() {
    super.initState();
    _selected = widget.profile.avatar ?? '';
    _ctrl = TextEditingController(text: _selected);
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(final EditableActorAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profile.avatar != oldWidget.profile.avatar) {
      final next = widget.profile.avatar ?? '';
      if (_ctrl.text != next) _ctrl.text = next;
      if (_selected != next) setState(() => _selected = next);
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) _commitCustom();
  }

  void _commitCustom() {
    final next = _ctrl.text.trim();
    if (next == _selected) return;
    setState(() => _selected = next);
    widget.onChanged(next);
  }

  void _pick(final String name) {
    _ctrl.text = name;
    setState(() => _selected = name);
    widget.onChanged(name);
  }

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final laUi = context.laUi;
    return LaMenuAnchor.builder(
      // Picking one glyph is not the end of the gesture: stay open so a
      // second tap can replace it, exactly like the channel-icon law.
      closeOnActivate: false,
      minWidth: 228,
      entries: [
        LaMenuCustom(
          SizedBox(
            width: 220,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in kActorAvatarGlyphs.keys)
                      LaPressable(
                        key: ValueKey('actor.avatar.glyph.$name'),
                        onTap: () => _pick(name),
                        selected: _selected == name,
                        radius: BorderRadius.circular(8),
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          kActorAvatarGlyphs[name],
                          size: 16,
                          color: laUi.inkMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                LaField(
                  key: const ValueKey('actor.avatar.custom'),
                  controller: _ctrl,
                  focusNode: _focus,
                  onSubmitted: (_) => _commitCustom(),
                  placeholder: l10n.actorsAvatarHint,
                ),
                const SizedBox(height: 6),
                LaButton(
                  key: const ValueKey('actor.avatar.clear'),
                  variant: LaButtonVariant.ghost,
                  onPressed: () {
                    _ctrl.clear();
                    setState(() => _selected = '');
                    widget.onChanged('');
                    _anchor?.close();
                  },
                  label: l10n.actorsAvatarClear,
                ),
              ],
            ),
          ),
        ),
      ],
      childBuilder: (final context, final anchor) {
        _anchor = anchor;
        return LaPressable(
          key: ValueKey('actor.avatar.trigger.${widget.profile.actorId}'),
          onTap: anchor.toggle,
          radius: BorderRadius.circular(10),
          child: ActorAvatar(profile: widget.profile, size: widget.size),
        );
      },
    );
  }
}
