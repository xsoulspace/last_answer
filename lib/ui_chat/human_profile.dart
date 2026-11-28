/// The device human's identity block. Model and agent profiles keep
/// [ActorProfileEditor]; this block is only the person at the keyboard.
/// Their avatar is edited in the identity header's one displayed mark.
library;

import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';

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

/// Name is a fact (the account). No role, persona, brain, or reasoning —
/// those belong to actors that run a brain. The avatar lives in the
/// surface's identity header: ONE mark, ONE control, no duplicate.
final class HumanProfileSection extends StatelessWidget {
  const HumanProfileSection({super.key});

  @override
  Widget build(final BuildContext context) {
    final laUi = context.laUi;
    return Padding(
      key: const ValueKey('actor.info.human'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        context.l10n.actorsHumanNameAutomatic,
        key: const ValueKey('actor.info.human.name'),
        style: laUi.compact.copyWith(color: laUi.inkMuted),
      ),
    );
  }
}
