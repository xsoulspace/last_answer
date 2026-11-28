// The inspector tab mounts ONE surface: the always-live world
// observability read. The old paired-session harness pane was removed —
// it needed a registry normal app use never populates, so it showed
// "no live actor work" beside the real world data forever.
import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/ui_shell/surfaces.dart';
import 'package:material_ui/material_ui.dart';

Widget _pumpInspectorTab() => MaterialApp(
  builder: (final context, final child) =>
      Portal(child: child ?? const SizedBox.shrink()),
  localizationsDelegates: S.localizationsDelegates,
  supportedLocales: S.supportedLocales,
  home: Scaffold(
    body: Center(
      child: SizedBox(
        key: const Key('inspector.tab.box'),
        width: 800,
        height: 500,
        child: Builder(
          builder: (final context) {
            final spec = buildShellSurfaces(context)[kInspectorSurfaceId]!;
            return Builder(builder: spec.builder);
          },
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('the tab has no stale registry pane and no duplicate panel', (
    final tester,
  ) async {
    await tester.pumpWidget(_pumpInspectorTab());
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('world_inspector.pane')), findsNothing);
    expect(find.byKey(const Key('world_inspector.rule')), findsNothing);
    expect(find.byKey(const Key('world_inspector.toggle')), findsNothing);
    expect(find.textContaining('no live actor work'), findsNothing);
    expect(
      find.byKey(const Key('world_inspector.observability')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
