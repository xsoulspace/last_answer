/// The inspector tab's observable surface renders from the services the
/// shell already owns — no paired harness session registry required.

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/world_observability_surface.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(final Widget child) => MaterialApp(
  builder: (final context, final child) =>
      Portal(child: child ?? const SizedBox.shrink()),
  locale: const Locale('en'),
  localizationsDelegates: S.localizationsDelegates,
  supportedLocales: S.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('renders world truth and the tool-activity section', (
    tester,
  ) async {
    final chat = RealmChatService(debugAccountName: 'Human');
    final world = WorldStateService();
    addTearDown(() {
      chat.dispose();
      world.dispose();
    });
    await tester.pumpWidget(
      _wrap(
        WorldObservabilitySurface(world: world, chat: chat),
      ),
    );
    await tester.pump();
    expect(find.text('World observability'), findsOneWidget);
    expect(find.text('Daemon'), findsOneWidget);
    expect(find.text('Actor activity'), findsOneWidget);
    expect(find.text('Loop telemetry'), findsOneWidget);
    expect(find.text('Tool activity'), findsOneWidget);
  });

  testWidgets('honest absence outside the shell', (tester) async {
    await tester.pumpWidget(
      _wrap(const WorldObservabilitySurface(world: null, chat: null)),
    );
    await tester.pump();
    expect(find.text('World observability'), findsNothing);
  });
}
