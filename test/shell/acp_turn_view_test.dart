import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/acp/acp_live_turn.dart';
import 'package:lastanswer/ui_chat/acp_turn_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('one tool key survives a status update beside a thought', (
    tester,
  ) async {
    const prefix = 'worldchat.acpTurn.bob';
    Future<void> pump(final List<AcpTurnSegment> segments) => tester.pumpWidget(
      MaterialApp(
        home: AcpTurnView(segments: segments, keyPrefix: prefix),
      ),
    );

    await pump(const [
      AcpToolSegment(id: 'c1', title: 'shell', status: 'pending'),
    ]);
    expect(find.byKey(const ValueKey('$prefix.tool.c1')), findsOneWidget);
    expect(find.text('shell'), findsOneWidget);

    await pump(const [
      AcpThoughtSegment(text: 'looking'),
      AcpMessageSegment(text: 'Hel'),
      AcpToolSegment(id: 'c1', title: 'shell', status: 'completed'),
    ]);
    expect(find.byKey(const ValueKey('$prefix.tool.c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('$prefix.thought.0')), findsOneWidget);
    expect(find.text('looking'), findsOneWidget);
    expect(find.text('Hel'), findsOneWidget);
    expect(find.textContaining('completed'), findsOneWidget);
    expect(find.byKey(const ValueKey('$prefix.tool.c1')), findsOneWidget);
  });

  testWidgets('an empty turn takes no space', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AcpTurnView(
          segments: <AcpTurnSegment>[],
          keyPrefix: 'worldchat.acpTurn.bob',
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
  });
}
