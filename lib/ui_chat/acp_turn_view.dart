/// The ACP turn, live or settled: thoughts, prose, tools, and the plan
/// in arrival order. Ink carries the data. A thought is quieter. A
/// failed tool or message uses danger.
library;

import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/acp/acp_live_turn.dart';
import 'package:lastanswer/ui_shell/shell_theme.dart';

/// The live turn above the work strip. Empty segments take no space.
class AcpTurnView extends StatelessWidget {
  const AcpTurnView({
    required this.segments,
    required this.keyPrefix,
    super.key,
  });

  final List<AcpTurnSegment> segments;
  final String keyPrefix;

  @override
  Widget build(final BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(
        left: ShellTokens.messageGutter,
        bottom: 8,
      ),
      child: AcpTurnBlocks(segments: segments, keyPrefix: keyPrefix),
    );
  }
}

/// The blocks themselves. The settled beat row already has the gutter.
class AcpTurnBlocks extends StatelessWidget {
  const AcpTurnBlocks({
    required this.segments,
    required this.keyPrefix,
    super.key,
  });

  final List<AcpTurnSegment> segments;
  final String keyPrefix;

  @override
  Widget build(final BuildContext context) {
    final laUi = context.laUi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < segments.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _block(laUi, segments[index], index),
          ),
      ],
    );
  }

  Widget _block(
    final LaUiTheme laUi,
    final AcpTurnSegment segment,
    final int index,
  ) => switch (segment) {
    AcpThoughtSegment() => _thought(laUi, segment, index),
    AcpMessageSegment() => _message(laUi, segment, index),
    AcpToolSegment() => _tool(laUi, segment),
    AcpPlanSegment() => _plan(laUi, segment),
  };

  Widget _thought(
    final LaUiTheme laUi,
    final AcpThoughtSegment segment,
    final int index,
  ) => DecoratedBox(
    key: ValueKey('$keyPrefix.thought.${segment.messageId ?? index}'),
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: laUi.rule, width: 2)),
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        segment.text,
        style: laUi.compact.copyWith(color: laUi.inkMuted),
      ),
    ),
  );

  Widget _message(
    final LaUiTheme laUi,
    final AcpMessageSegment segment,
    final int index,
  ) => Text(
    segment.text,
    key: ValueKey('$keyPrefix.message.${segment.messageId ?? index}'),
    style: laUi.body.copyWith(color: segment.failed ? laUi.danger : laUi.ink),
  );

  Widget _tool(final LaUiTheme laUi, final AcpToolSegment segment) {
    final failed = segment.status == 'failed';
    final status = segment.status;
    return Column(
      key: ValueKey('$keyPrefix.tool.${segment.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(segment.title, style: laUi.compact.copyWith(color: laUi.ink)),
        if (status != null && status.isNotEmpty)
          Text(
            status,
            style: laUi.micro.copyWith(
              color: failed ? laUi.danger : laUi.inkQuiet,
            ),
          ),
        if (segment.preview != null && segment.preview!.isNotEmpty)
          Text(
            segment.preview!,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: laUi.compact.copyWith(color: laUi.inkMuted),
          ),
      ],
    );
  }

  Widget _plan(final LaUiTheme laUi, final AcpPlanSegment segment) => Column(
    key: ValueKey('$keyPrefix.plan'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final entry in segment.entries)
        Text(
          '${entry.content} · ${entry.status}',
          style: laUi.compact.copyWith(color: laUi.inkMuted),
        ),
    ],
  );
}
