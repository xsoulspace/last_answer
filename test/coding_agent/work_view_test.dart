// ignore_for_file: lines_longer_than_80_chars

/// The Work surfaces (harness ADR 0154/0155/0156; LA's work-items plan,
/// LA ADR 0040): the ONE Work screen — a derived board, a view of the
/// harness — and an item's own surface.
///
/// Two lanes, by the house law: PROJECTIONS render from the read model's
/// test seams with no journal (no timer, no IO); the acts that write ride
/// a REAL store in `runAsync` and assert the journal's own rows back —
/// never a fixture's guess of what the harness wrote.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/data_journal/realm_world.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_chat/palette_health.dart';
import 'package:lastanswer/ui_shell/status_edge.dart';
import 'package:lastanswer/ui_work/ui_work.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

import '../shell/hermetic_world_state.dart';

Widget _wrap(final Widget child) => MaterialApp(
  // The kit overlay host (the same shape as last_answer_app.dart):
  // LaSelect/LaTooltip/LaDialog need a Portal ancestor.
  builder: (final context, final child) =>
      Portal(child: child ?? const SizedBox.shrink()),
  locale: const Locale('en'),
  localizationsDelegates: S.localizationsDelegates,
  supportedLocales: S.supportedLocales,
  home: Scaffold(body: child),
);

WorkItemRow _item(
  final String id, {
  final String kind = 'task',
  final String status = 'open',
  final String? title,
  final String? firstLine,
  final List<String> addressees = const <String>[],
  final String? latestState,
  final bool legacy = false,
  final String? statusReason,
}) => WorkItemRow(
  itemId: id,
  threadId: 'thread-$id',
  kind: kind,
  status: status,
  title: title,
  firstLine: firstLine,
  actorId: 'human-1',
  addressees: addressees,
  cites: const <String>[],
  dependsOn: const <String>[],
  acceptance: const <String, Object?>{'kind': 'none'},
  acceptanceState: 'unverified',
  wish: false,
  attempts: const <String>[],
  latestState: latestState,
  legacy: legacy,
  statusReason: statusReason,
  createdAt: '2026-11-26T10:00:00.000Z',
);

bool _inColumn(final WidgetTester tester, final String column, final String id) =>
    find
        .descendant(
          of: find.byKey(ValueKey('work.column.$column')),
          matching: find.byKey(ValueKey('work.row.$id')),
        )
        .evaluate()
        .isNotEmpty;

ProfileActorAuthority _human(final String actor, final String root) =>
    ProfileActorAuthority(
      actor: actor,
      conversationId: 'lastanswer',
      actorReference: 'persistent-entity:realm-actor:$actor',
      projectId: root,
      projectRoot: root,
    );

Map<String, Object?> _doctor(final String worldHome) => <String, Object?>{
  'daemon': <String, Object?>{'live': true, 'pid': 42, 'worldHome': worldHome},
  'artifacts': <String, Object?>{
    'daemon': <String, Object?>{
      'present': false,
      'path': '/nonexistent/ecsai_daemon.exe',
    },
  },
};

/// One real-IO world: a real `RealmControlStore` under a temp home, the
/// seated human, no polling (the journal watch alone refreshes).
Future<WorldStateService> _realWorld() async {
  final temp = await Directory.systemTemp.createTemp('work_view_world_');
  addTearDown(() => temp.delete(recursive: true));
  RealmWorld.debugDeviceHome = temp.path;
  addTearDown(() => RealmWorld.debugDeviceHome = null);
  final root = '${temp.path}/worlds/local';
  final store = RealmControlStore(
    Directory('${temp.path}/coordination')..createSync(recursive: true),
  );
  final world = WorldStateService(
    store: store,
    health: PaletteHealthStore(resolveHome: () => temp.path),
    debugDoctor: (_) => _doctor(root),
    debugWorldHome: root,
    debugDeviceHome: temp.path,
  )..humanAuthority = () => _human('human-1', root);
  addTearDown(world.dispose);
  return world;
}

/// Pumps until the real store answered [done]. Every hop of a journal
/// read needs one turn of the REAL event loop (a `runAsync` window) and
/// one frame to continue, so a fixed wait races the store; this loop
/// yields both until the expected fact is on screen — and fails by name
/// if the store never answers.
Future<void> _until(
  final WidgetTester tester,
  final bool Function() done,
) async {
  for (var cycle = 0; cycle < 400; cycle++) {
    if (done()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  fail('the real store did not answer within 400 cycles');
}

bool _shown(final WidgetTester tester, final Key key) =>
    find.byKey(key).evaluate().isNotEmpty;

String _headline(final WidgetTester tester, final String itemId) => tester
    .widget<Text>(find.byKey(ValueKey('work.item.$itemId.headline')))
    .data!;

void main() {
  group('the Work screen (a projection: no journal)', () {
    Future<void> pumpWork(
      final WidgetTester tester,
      final WorldStateService world, {
      final ValueChanged<String>? onOpenItem,
    }) => tester.pumpWidget(
      _wrap(
        WorkView(world: world, onOpenItem: onOpenItem ?? (_) {}),
      ),
    );

    testWidgets('the board derives its columns from status and live attempts',
        (final tester) async {
      final world = hermeticWorldState(daemonLive: true);
      addTearDown(world.dispose);
      world.humanAuthority = () => _human('human-1', '/nonexistent');
      world.debugWorkItemsOverride = <WorkItemRow>[
        _item('item-old', status: 'verified', title: 'shipped once'),
        _item('item-titled', title: 'Ship the Work screen'),
        _item(
          'item-untitled',
          kind: 'goal',
          status: 'active',
          firstLine: 'an untitled goal, in its first line',
        ),
        _item('item-idea', kind: 'idea'),
        _item('item-running', title: 'Running', latestState: 'started'),
        _item(
          'item-blocked',
          title: 'Waiting on a key',
          status: 'blocked',
          statusReason: 'no model credential',
          addressees: const <String>['scout'],
        ),
        _item(
          'task-legacy',
          status: 'failed',
          title: 'meaning-inventory',
          legacy: true,
          latestState: 'failed',
        ),
      ];
      final opened = <String>[];
      await pumpWork(tester, world, onOpenItem: opened.add);
      await tester.pump();

      // Open: no live attempt. In progress: a lease. Blocked: the
      // status. Done leaves the board until it is asked for.
      expect(_inColumn(tester, 'open', 'item-titled'), isTrue);
      expect(_inColumn(tester, 'open', 'item-untitled'), isTrue);
      expect(_inColumn(tester, 'open', 'item-idea'), isTrue);
      expect(_inColumn(tester, 'progress', 'item-running'), isTrue);
      expect(_inColumn(tester, 'open', 'item-running'), isFalse);
      expect(_inColumn(tester, 'blocked', 'item-blocked'), isTrue);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('work.row.item-blocked')),
          matching: find.text('no model credential'),
        ),
        findsOneWidget,
      );
      // An adopted pre-item run record is on the same board, named.
      expect(_inColumn(tester, 'done', 'task-legacy'), isFalse);
      expect(find.byKey(const ValueKey('work.column.done')), findsNothing);
      // A headline is the title or the first line; an item with neither
      // shows its own id — never a blank card.
      expect(_headline(tester, 'item-untitled'), 'an untitled goal, in its first line');
      expect(_headline(tester, 'item-idea'), 'item-idea');
      // Queue health and the executor's presence ride the header.
      expect(
        find.textContaining('0 running · 0 queued · 0 waiting on you'),
        findsOneWidget,
      );

      // "Needs me": addressed to the human, or blocked.
      await tester.tap(find.byKey(const ValueKey('work.filter.needsMe')));
      await tester.pump();
      expect(find.byKey(const ValueKey('work.row.item-titled')), findsNothing);
      expect(find.byKey(const ValueKey('work.row.item-blocked')), findsOneWidget);

      // A kind filter narrows; All widens to the closed work.
      await tester.tap(find.byKey(const ValueKey('work.filter.needsMe')));
      await tester.tap(find.byKey(const ValueKey('work.filter.kind.goal')));
      await tester.pump();
      expect(find.byKey(const ValueKey('work.row.item-titled')), findsNothing);
      expect(find.byKey(const ValueKey('work.row.item-untitled')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('work.filter.kind.all')));
      await tester.tap(find.byKey(const ValueKey('work.filter.all')));
      await tester.pump();
      expect(_inColumn(tester, 'done', 'item-old'), isTrue);
      expect(_inColumn(tester, 'done', 'task-legacy'), isTrue);
      expect(find.text('run record'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('work.item.item-old.status')))
            .data,
        'verified',
      );

      // A card opens the item's tab with the item's id.
      await tester.tap(find.byKey(const ValueKey('work.row.item-titled')));
      expect(opened, ['item-titled']);
    });

    testWidgets('a narrow window stacks the columns', (final tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final world = hermeticWorldState(daemonLive: true);
      addTearDown(world.dispose);
      world.debugWorkItemsOverride = <WorkItemRow>[
        _item('item-titled', title: 'Ship the Work screen'),
      ];
      await pumpWork(tester, world);
      await tester.pump();
      expect(find.byKey(const ValueKey('work.board')), findsOneWidget);
      expect(_inColumn(tester, 'open', 'item-titled'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty realm is the named empty state', (final tester) async {
      final world = hermeticWorldState();
      addTearDown(world.dispose);
      world.debugWorkItemsOverride = const <WorkItemRow>[];
      await pumpWork(tester, world);
      await tester.pump();

      expect(find.byKey(const ValueKey('work.empty')), findsOneWidget);
      expect(
        find.text('No work items yet. Create an idea, a goal or a task to begin.'),
        findsOneWidget,
      );
    });

    testWidgets('queue health names running, queued and waiting on you',
        (final tester) async {
      final world = hermeticWorldState(daemonLive: true);
      addTearDown(world.dispose);
      world.humanAuthority = () => _human('human-1', '/nonexistent');
      world.debugWorkItemsOverride = <WorkItemRow>[
        _item('item-mine', addressees: const <String>['human-1']),
        _item('item-theirs', addressees: const <String>['scout']),
      ];
      world.debugTasksOverride = const <WorldTaskRow>[
        WorldTaskRow(taskId: 'task-q', state: 'queued', task: '', terminal: false),
        WorldTaskRow(taskId: 'task-r', state: 'started', task: '', terminal: false),
      ];
      world.debugExecutorOverride = const WorldExecutor(
        live: true,
        pid: 4242,
        schedulerId: 'ecsai-executor',
      );
      await pumpWork(tester, world);
      await tester.pump();

      expect(
        find.textContaining('1 running · 1 queued · 1 waiting on you'),
        findsOneWidget,
      );
      expect(find.textContaining('executor live · pid 4242'), findsOneWidget);
    });
  });

  group('the status edge queue segment (ADR 0156 §6)', () {
    testWidgets('it appears only while work waits, and opens the Work tab',
        (final tester) async {
      final world = hermeticWorldState(daemonLive: true);
      addTearDown(world.dispose);
      var opened = 0;
      await tester.pumpWidget(
        _wrap(
          StatusEdge(
            world: world,
            onOpenModels: () {},
            onOpenInbox: () {},
            onOpenWork: () => opened += 1,
          ),
        ),
      );
      // A resting queue says nothing.
      expect(find.byKey(const ValueKey('edge.queue')), findsNothing);

      world.debugTasksOverride = const <WorldTaskRow>[
        WorldTaskRow(taskId: 'task-q', state: 'queued', task: '', terminal: false),
      ];
      world.notifyListeners();
      await tester.pump();
      expect(find.byKey(const ValueKey('edge.queue')), findsOneWidget);
      expect(find.text('0 run · 1 queued · 0 yours'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('edge.queue')));
      expect(opened, 1);
    });
  });

  group("the acts (a REAL store: the journal's own rows answer)", () {
    testWidgets('the new-item sheet creates a goal in-process and opens it',
        (final tester) async {
      SharedPreferences.setMockInitialValues({});
      late final WorldStateService world;
      await tester.runAsync(() async => world = await _realWorld());
      final opened = <String>[];
      await tester.pumpWidget(
        _wrap(WorkView(world: world, onOpenItem: opened.add)),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('work.empty')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('work.new')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('work.new.dialog')), findsOneWidget);
      // Create waits for a body.
      final create = tester.widget<LaButton>(
        find.byKey(const ValueKey('work.new.create')),
      );
      expect(create.onPressed, isNull);
      // One act: no second "delegate" button, and with no seat lane a
      // task is tracked, not run — said in the sheet.
      expect(find.byKey(const ValueKey('work.new.delegate')), findsNothing);
      expect(find.byKey(const ValueKey('work.new.trackHint')), findsOneWidget);
      expect(find.byKey(const ValueKey('work.new.trackOnly')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('work.new.kind.goal')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('work.new.title')),
        'Ship the Work screen',
      );
      await tester.enterText(
        find.byKey(const ValueKey('work.new.body')),
        'one screen, a view of the harness',
      );
      await tester.enterText(
        find.byKey(const ValueKey('work.new.definitionOfDone')),
        'a session resumes real work from an item',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('work.new.create')));
      await _until(tester, () => opened.isNotEmpty);

      final row = world.workItems.single;
      expect(row.itemId, opened.single);
      expect(row.kind, 'goal');
      expect(row.status, 'active');
      expect(row.title, 'Ship the Work screen');
      expect(row.definitionOfDone, 'a session resumes real work from an item');
      expect(row.actorId, 'human-1');
      // In-process creation admits no attempt.
      expect(row.attempts, isEmpty);
      expect(find.byKey(const ValueKey('work.refusal')), findsNothing);
    });

    testWidgets('an item surface shows the record, posts a contribution '
        'and moves by a status beat', (final tester) async {
      SharedPreferences.setMockInitialValues({});
      late final WorldStateService world;
      late final String itemId;
      await tester.runAsync(() async {
        world = await _realWorld();
        final created = await world.itemCreate(
          kind: 'task',
          task: 'write the release note',
          title: 'Release note',
        );
        itemId = created['itemId']! as String;
      });
      await tester.pumpWidget(
        _wrap(
          WorkItemSurface(
            world: world,
            itemId: itemId,
            onTapItem: (_) {},
            onTapActor: (_) {},
          ),
        ),
      );
      const titleKey = ValueKey('work.item.title');
      await _until(tester, () => _shown(tester, titleKey));

      // The record: kind, title, status, the opening beats.
      expect(tester.widget<Text>(find.byKey(titleKey)).data, 'Release note');
      expect(find.byKey(const ValueKey('work.item.kind.task')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('work.item.status.open')),
        findsOneWidget,
      );
      // Creation writes two beats: the item and its opening status.
      expect(find.byKey(const ValueKey('work.item.beat.1')), findsOneWidget);
      expect(find.byKey(const ValueKey('work.item.beat.2')), findsOneWidget);
      expect(find.byKey(const ValueKey('work.item.beat.3')), findsNothing);
      expect(find.text('write the release note'), findsOneWidget);
      // No attempt, nothing queued: nothing to explain.
      expect(find.byKey(const ValueKey('work.item.why')), findsNothing);

      // A contribution lands as a beat; the field clears.
      await tester.enterText(
        find.byKey(const ValueKey('work.item.composer')),
        'the draft is in docs/release.md',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('work.item.post')));
      await _until(
        tester,
        () => _shown(tester, const ValueKey('work.item.beat.3')),
      );
      expect(find.text('the draft is in docs/release.md'), findsOneWidget);
      expect(
        tester
            .widget<LaTextArea>(
              find.byKey(const ValueKey('work.item.composer')),
            )
            .controller
            ?.text,
        isEmpty,
      );
      // A post never moves the item.
      expect(world.workItems.single.status, 'open');

      // The creator moves it with one status beat.
      await tester.tap(find.byKey(const ValueKey('work.item.status.verified')));
      // 'verified' is a closure status: the item leaves the OPEN workItems
      // projection. The same key is used by the action button while the old
      // status is held, so wait for the PILL specifically, not any widget
      // carrying that key.
      await _until(
        tester,
        () => find
            .byWidgetPredicate(
              (final widget) =>
                  widget is LaPill &&
                  widget.key == const ValueKey('work.item.status.verified'),
            )
            .evaluate()
            .isNotEmpty,
      );
      // The word it holds is the pill now, no longer offered as a button;
      // the word it left is offered again.
      await _until(
        tester,
        () => _shown(tester, const ValueKey('work.item.status.open')),
      );
      expect(find.byKey(const ValueKey('work.item.status.verified')), findsOneWidget);
      // The status word is the pill's label.
      expect(
        tester
            .widget<LaPill>(
              find.byKey(const ValueKey('work.item.status.verified')),
            )
            .label,
        'verified',
      );

      // A refusal is the harness's envelope, verbatim: `superseded` must
      // name its successor.
      await tester.tap(find.byKey(const ValueKey('work.item.status.superseded')));
      await _until(
        tester,
        () => _shown(tester, const ValueKey('work.item.refusal')),
      );
      expect(find.textContaining('item_successor_required'), findsOneWidget);
      expect(
        _shown(tester, const ValueKey('work.item.status.verified')),
        isTrue,
      );
    });
  });
}
