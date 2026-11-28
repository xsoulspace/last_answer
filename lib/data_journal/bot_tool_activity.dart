/// Durable, filterable tool activity for in-app bots (owner-gated by
/// `realm_bot_tools.toolBeats`). The same typed-attachment pattern the ACP
/// turn surface uses: the beat text stays a short honest one-liner, the
/// structured payload rides an attachment named by kind + version.
library;

const botToolActivityKind = 'bot-tool-activity';
const botToolActivityVersion = 1;

final class BotToolActivity {
  const BotToolActivity({
    required this.tool,
    required this.arguments,
    required this.result,
    this.panRoute,
  });

  final String tool;
  final String arguments;
  final String result;
  final String? panRoute;

  String get oneLine => 'tool: $tool';

  Map<String, Object?> attachment() => <String, Object?>{
    'kind': botToolActivityKind,
    'version': botToolActivityVersion,
    'tool': tool,
    'arguments': arguments,
    'result': result,
    if (panRoute != null) 'panRoute': panRoute,
  };

  /// Reads a `bot-tool-activity` attachment. Any other kind returns null.
  static BotToolActivity? from(final Iterable<Object?> attachments) {
    for (final raw in attachments) {
      if (raw is! Map) continue;
      final map = Map<String, Object?>.from(raw);
      if (map['kind'] != botToolActivityKind ||
          map['version'] != botToolActivityVersion) {
        continue;
      }
      return BotToolActivity(
        tool: '${map['tool'] ?? ''}',
        arguments: '${map['arguments'] ?? ''}',
        result: '${map['result'] ?? ''}',
        panRoute: map['panRoute'] as String?,
      );
    }
    return null;
  }
}
