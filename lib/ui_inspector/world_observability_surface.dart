/// The inspector tab's usable observability surface.
///
/// Complementary to the room-scoped work strip in `world_chat_surface`:
/// this one is GLOBAL and answers "what is the world doing right now?" —
/// daemon/executor/arm, live actor narrations, loop telemetry, work items
/// and verdicts, and the durable tool-activity feed. It reads the services
/// the shell already provides above the tab; it does NOT require a paired
/// harness session registry, which is why the old deep inspector tab was
/// empty in normal app use.
library;

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_shell/shell_theme.dart';

final class WorldObservabilitySurface extends StatelessWidget {
  const WorldObservabilitySurface({
    super.key,
    required this.world,
    required this.chat,
  });

  final WorldStateService? world;
  final RealmChatService? chat;

  @override
  Widget build(final BuildContext context) {
    // A pane mounted outside the shell (an isolated widget test, a deep
    // link) has no world services. Honest absence: no fabricated rows.
    final state = world;
    final conversations = chat;
    if (state == null || conversations == null) {
      return const SizedBox.shrink();
    }
    final laUi = context.laUi;
    final l10n = context.l10n;
    final muted = context.shellMuted;
    Widget line(final String label, final String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: laUi.compact.copyWith(color: muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: laUi.mono.copyWith(fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    Widget section(final String title, final List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(title, style: laUi.compact.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ...rows,
      ],
    );

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[state, conversations]),
      builder: (final context, final _) {
        final on = l10n.worldObsOn;
        final off = l10n.worldObsOff;
        final stateRows = <Widget>[
          line(l10n.worldObsDaemon, state.daemonLive ? on : off),
          line(l10n.worldObsExecutor, state.executorLive ? on : off),
          line(l10n.worldObsArm, '${state.armState}'),
          if (state.armError != null && state.armError!.isNotEmpty)
            line('', '${state.armError}'),
          line(
            l10n.worldObsWork,
            '${state.openWorkItems.length} / ${state.tasks.length}',
          ),
          line(l10n.worldObsVerdicts, '${state.verdicts.length}'),
        ];
        final narrations = <Widget>[
          for (final entry in conversations.botNarration.entries)
            if (entry.value.statusLine case final status?)
              line(entry.key, status),
          if (conversations.botNarration.isEmpty) line('', l10n.worldObsEmpty),
        ];
        final telemetry = <Widget>[
          for (final item in state.telemetryByActor.values.take(8))
            line(
              item.actorId,
              '${item.rounds}r · ${item.toolCalls} tools · '
              '${item.cachedTokens}/${item.promptTokens} cached'
              '${item.stalled ? ' · stalled' : ''}',
            ),
          if (state.telemetryByActor.isEmpty) line('', l10n.worldObsEmpty),
        ];
        final tools = <Widget>[
          for (final beat in conversations.beats.reversed)
            if (BotToolActivity.from(
                  beat['attachments'] as List? ?? const <Object?>[],
                )
                case final activity?)
              line('${beat['beat']} · ${activity.tool}', activity.result),
          if (!conversations.beats.any(
            (beat) =>
                BotToolActivity.from(
                  beat['attachments'] as List? ?? const <Object?>[],
                ) !=
                null,
          ))
            line('', l10n.worldObsEmpty),
        ];
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section(l10n.worldObsTitle, stateRows),
              section(l10n.worldObsNarrations, narrations),
              section(l10n.worldObsTelemetry, telemetry),
              section(l10n.worldObsToolActivity, tools),
            ],
          ),
        );
      },
    );
  }
}
