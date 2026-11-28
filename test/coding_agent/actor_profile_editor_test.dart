import 'package:flutter_portal/flutter_portal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:la_locale/la_locale.dart';
import 'package:la_ui_kit/la_ui_kit.dart';
import 'package:lastanswer/ui_chat/actor_profile_editor.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // The editor applies EVERY change immediately (no Save). The pins read
  // the emitted named fields, never pixels (the candidate test seam law).
  Future<void> pump(
    WidgetTester tester, {
    required void Function({
      String? displayName,
      String? role,
      String? systemPrompt,
      String? brainRef,
      String? avatar,
      List<String>? brainSet,
      bool? selfBind,
    })
    onChanged,
    List<String> initialBrainSet = const <String>[],
    bool initialSelfBind = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        // The kit overlay host: the anchored avatar palette builds
        // PortalTargets even while closed (the house test pattern).
        builder: (final context, final child) =>
            Portal(child: child ?? const SizedBox.shrink()),
        localizationsDelegates: S.localizationsDelegates,
        supportedLocales: S.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ActorProfileEditor(
              profile: const ActorProfile(
                actorId: 'scout',
                displayName: 'Scout',
                brainRef: 'cast:alpha',
              ),
              brainOptions: const [
                (ref: 'cast:alpha', label: 'Alpha'),
                (ref: 'cast:beta', label: 'Beta'),
                (ref: 'cast:gamma', label: 'Gamma'),
              ],
              initialBrainSet: initialBrainSet,
              initialSelfBind: initialSelfBind,
              key: const ValueKey('actor.editor'),
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('Automatic is the seed for an empty set: no write on open', (
    final tester,
  ) async {
    List<String>? changed;
    await pump(
      tester,
      onChanged:
          ({
            displayName,
            role,
            systemPrompt,
            brainRef,
            avatar,
            brainSet,
            selfBind,
          }) {
            if (brainSet != null) changed = brainSet;
          },
    );
    expect(
      find.byKey(const ValueKey('actor.edit.brainSet.add')),
      findsNothing,
      reason: 'Automatic hides the set editor entirely',
    );
    expect(changed, isNull, reason: 'opening the panel writes nothing');
  });

  testWidgets('own set: seeded rows, add appends, remove/reorder write the '
      'ORDER immediately', (final tester) async {
    List<String>? changed;
    await pump(
      tester,
      initialBrainSet: const ['beta', 'alpha'],
      onChanged:
          ({
            displayName,
            role,
            systemPrompt,
            brainRef,
            avatar,
            brainSet,
            selfBind,
          }) {
            if (brainSet != null) changed = brainSet;
          },
    );
    expect(find.text('1. Beta'), findsOneWidget);
    expect(find.text('2. Alpha'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('actor.edit.brainSet.add')));
    await tester.pump();
    await tester.tap(find.text('Gamma').last);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('actor.edit.brainSet.up.gamma')),
    );
    await tester.pump();
    expect(changed, ['beta', 'gamma', 'alpha']);
  });

  testWidgets(
    'switching Own set OFF emits an EMPTY list (world policy whole)',
    (final tester) async {
      List<String>? changed;
      await pump(
        tester,
        initialBrainSet: const ['beta'],
        onChanged:
            ({
              displayName,
              role,
              systemPrompt,
              brainRef,
              avatar,
              brainSet,
              selfBind,
            }) {
              if (brainSet != null) changed = brainSet;
            },
      );
      await tester.tap(find.byKey(const ValueKey('actor.edit.brainSet.own')));
      await tester.pump();
      expect(changed, isEmpty);
    },
  );

  testWidgets('the self-rebind switch emits immediately', (final tester) async {
    bool? changed;
    await pump(
      tester,
      onChanged:
          ({
            displayName,
            role,
            systemPrompt,
            brainRef,
            avatar,
            brainSet,
            selfBind,
          }) {
            if (selfBind != null) changed = selfBind;
          },
    );
    await tester.tap(find.byKey(const ValueKey('actor.edit.selfBind')));
    await tester.pump();
    expect(changed, isFalse);
  });

  testWidgets('text commits on the debounce, and one header revert restores '
      'the session', (final tester) async {
    final changes = <String, Object?>{};
    await pump(
      tester,
      onChanged:
          ({
            displayName,
            role,
            systemPrompt,
            brainRef,
            avatar,
            brainSet,
            selfBind,
          }) {
            if (displayName != null) changes['displayName'] = displayName;
          },
    );
    final nameField = find.byKey(const ValueKey(actorEditorNameKey));
    await tester.enterText(nameField, 'Scout Prime');
    await tester.pump(const Duration(milliseconds: 450));
    expect(changes['displayName'], 'Scout Prime');
    final revert = find.byKey(const ValueKey(actorEditorRevertKey));
    expect(revert, findsOneWidget);
    await tester.tap(revert);
    await tester.pump();
    expect(tester.widget<LaField>(nameField).controller?.text, 'Scout');
    expect(changes['displayName'], 'Scout');
    expect(revert, findsNothing);
  });

  testWidgets('the displayed avatar is the picker: an anchored palette writes '
      'immediately, no dialog', (final tester) async {
    String? changed;
    await pump(
      tester,
      onChanged:
          ({
            displayName,
            role,
            systemPrompt,
            brainRef,
            avatar,
            brainSet,
            selfBind,
          }) {
            if (avatar != null) changed = avatar;
          },
    );
    expect(find.byKey(const ValueKey('actor.avatar.dialog')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('actor.avatar.trigger.scout')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('actor.avatar.glyph.leaf')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('actor.avatar.glyph.leaf')));
    await tester.pump();
    expect(changed, 'leaf');
  });
}
