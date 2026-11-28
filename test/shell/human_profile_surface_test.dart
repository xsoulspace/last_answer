// The device human's card is not the agent editor. A model actor on
// the same service still gets that editor.
import 'package:flutter_test/flutter_test.dart';
import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_agents/subscriptions/chatgpt_subscription_controller.dart';
import 'package:lastanswer/data_agents/subscriptions/grok_subscription_controller.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_chat/actor_profile_editor.dart';
import 'package:lastanswer/ui_shell/actor_info_surface.dart';
import 'package:lastanswer/ui_shell/view_people.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _drain(final WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  testWidgets('the device human card has no agent fields; a model keeps '
      'the editor', (final tester) async {
    late final RealmChatService service;
    late final String humanId;
    late final String modelId;
    await tester.runAsync(() async {
      final temp = await Directory.systemTemp.createTemp('la_human_profile_');
      addTearDown(() => temp.delete(recursive: true));
      final world = (await RealmWorld.open(rootOverride: temp.path))!;
      service = RealmChatService(
        debugWorldOverride: world,
        debugRosterOverride: ActorRoster(replicaId: 'tester'),
        debugStartBotDispatcher: false,
      );
      addTearDown(service.dispose);
      await service.ensureReady();
      humanId = service.humanActorId!;
      modelId = (await service.createActor(
        displayName: 'Toby Researcher',
        kind: ActorKind.model,
        brainRef: 'local:qwen',
        role: 'researcher',
        systemPrompt: 'You are Toby.',
      ))!.actorId;
    });

    Future<void> pump(final String actorId) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<WorldStateService?>.value(value: null),
            Provider<ChatGptSubscriptionController?>.value(value: null),
            Provider<GrokSubscriptionController?>.value(value: null),
          ],
          child: MaterialApp(
            builder: (final context, final child) =>
                Portal(child: child ?? const SizedBox.shrink()),
            locale: const Locale('en'),
            localizationsDelegates: S.localizationsDelegates,
            supportedLocales: S.supportedLocales,
            home: Scaffold(
              body: ActorInfoSurface(service: service, actorId: actorId),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump(humanId);
    await _drain(tester);
    expect(find.byKey(const ValueKey('actor.info.human')), findsOneWidget);
    // The device human's name is the account — no editor, and never a
    // second read-only name projection in this surface.
    expect(find.byKey(const ValueKey(actorEditorNameKey)), findsNothing);
    expect(find.byKey(const ValueKey('actor.info.avatar')), findsNothing);
    expect(find.byKey(const ValueKey(actorEditorPersonaKey)), findsNothing);
    expect(find.byKey(const ValueKey(actorEditorBrainKey)), findsNothing);
    expect(
      find.byKey(ValueKey('actor.avatar.trigger.$humanId')),
      findsOneWidget,
    );
    expect(find.text('reasoning level'), findsNothing);
    expect(find.text('Persona prompt'), findsNothing);

    await pump(modelId);
    await _drain(tester);
    expect(find.byKey(const ValueKey('actor.info.human')), findsNothing);
    expect(find.byKey(const ValueKey(actorEditorPersonaKey)), findsOneWidget);
    expect(find.byKey(const ValueKey(actorEditorBrainKey)), findsOneWidget);
    expect(
      find.byKey(ValueKey('actor.avatar.trigger.$modelId')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<LaField>(find.byKey(const ValueKey(actorEditorNameKey)))
          .controller
          ?.text,
      'Toby Researcher',
    );

    final focus = PeopleFocus()..focus(humanId);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WorldStateService?>.value(value: null),
          Provider<ChatGptSubscriptionController?>.value(value: null),
          Provider<GrokSubscriptionController?>.value(value: null),
        ],
        child: MaterialApp(
          builder: (final context, final child) =>
              Portal(child: child ?? const SizedBox.shrink()),
          locale: const Locale('en'),
          localizationsDelegates: S.localizationsDelegates,
          supportedLocales: S.supportedLocales,
          home: Scaffold(
            body: PeopleView(service: service, focus: focus),
          ),
        ),
      ),
    );
    await tester.pump();
    await _drain(tester);
    expect(find.byKey(const ValueKey('actor.info.human')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('shell.context.actor.edit')),
      findsNothing,
    );
    expect(find.text('PERSONA'), findsNothing);
    expect(find.text('BRAIN'), findsNothing);

    focus.focus(modelId);
    await tester.pump();
    await _drain(tester);
    expect(find.text('PERSONA'), findsOneWidget);
    expect(find.text('BRAIN'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('shell.context.actor.edit')),
      findsOneWidget,
    );

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
  });
}
