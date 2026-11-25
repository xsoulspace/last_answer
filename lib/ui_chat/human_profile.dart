/// The device human's identity block. Model and agent profiles keep
/// [ActorProfileEditor]; this block is only the person at the keyboard.
library;

import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/ui_chat/avatar_picker.dart';

/// True only for the stable device human. When [humanActorId] is known,
/// another `ActorKind.human` row is not this person and keeps the agent
/// editor. Before the id exists, kind is the only signal.
bool isDeviceHumanProfile({
  required String actorId,
  required ActorKind kind,
  required String? humanActorId,
}) {
  if (humanActorId != null && humanActorId.isNotEmpty) {
    return actorId == humanActorId;
  }
  return kind == ActorKind.human;
}

/// Name is a fact (the account), plus the avatar mark. No role, persona,
/// brain, or reasoning — those belong to actors that run a brain.
final class HumanProfileSection extends StatelessWidget {
  const HumanProfileSection({
    required this.profile,
    required this.onAvatar,
    super.key,
  });

  final ActorProfile profile;

  /// `''` clears the mark; any other string sets it. Cancel never calls.
  final ValueChanged<String> onAvatar;

  @override
  Widget build(final BuildContext context) {
    final l10n = context.l10n;
    final laUi = context.laUi;
    final avatar = profile.avatar;
    return Column(
      key: const ValueKey('actor.info.human'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.actorsHumanNameAutomatic,
          key: const ValueKey('actor.info.human.name'),
          style: laUi.compact.copyWith(color: laUi.inkMuted),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            LaButton(
              key: const ValueKey('actor.info.avatar'),
              variant: LaButtonVariant.ghost,
              onPressed: () async {
                final picked = await pickActorAvatar(context, current: avatar);
                if (picked != null) onAvatar(picked);
              },
              label: l10n.actorsAvatar,
            ),
            const SizedBox(width: 8),
            if (avatar != null && avatar.isNotEmpty)
              Text(avatar, style: const TextStyle(fontSize: 18)),
          ],
        ),
      ],
    );
  }
}
