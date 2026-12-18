import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'In-progress dungeon renders 2D side-scroller, auto-docks, dismisses, and selects heroes',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final TownViewModel vm = TownViewModel(engine);
    final DungeonPortalState portal = engine.dungeonPortals.first;

    for (final HeroEntity h in engine.heroes) {
      h.level = 6;
      h.insideBuildingId = null;
      h.position = portal.position.clone();
    }

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const SizedBox(
            width: 420,
            height: 760,
            child: Column(
              children: <Widget>[
                TopHudBar(),
                Spacer(),
                ContextualDrawer(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Start expedition -> transitions directly into Room 1 combat.
    expect(vm.soundExpeditionHorn(portal.config.id), isTrue);
    engine.tick(0.1);
    vm.onSimulationTick(0.2);
    await tester.pumpAndSettle();

    // Auto-docked side-scroller appears automatically even with SelectionType.none.
    expect(vm.selectionType, equals(SelectionType.none));
    expect(vm.shouldShowDockedDungeonScroller, isTrue);
    expect(find.byType(DungeonSideScrollerView), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('dungeon_side_scroller_canvas')),
      findsOneWidget,
    );
    expect(find.textContaining('Room 1/3'), findsOneWidget);

    // Dismiss via X hides the dock for this run.
    await tester.tap(find.text('X'));
    await tester.pumpAndSettle();
    expect(vm.shouldShowDockedDungeonScroller, isFalse);
    expect(find.byType(DungeonSideScrollerView), findsNothing);

    // Selecting the dungeon restores the live 2D side-scroller view.
    vm.selectDungeon(portal.config.id);
    await tester.pumpAndSettle();
    expect(find.byType(DungeonSideScrollerView), findsOneWidget);

    // Tapping a party hero chip opens that hero's inspection sheet.
    final String firstHeroFirstName = engine.heroes.first.name.split(' ').first;
    await tester.tap(find.text(firstHeroFirstName));
    await tester.pumpAndSettle();
    expect(vm.selectionType, equals(SelectionType.hero));
    expect(vm.selectedId, equals(engine.heroes.first.id));
  });

  testWidgets(
      'DungeonSideScrollerView renders cleanly at 300px width across combat, advance banner, and boss room',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    final DungeonPortalState portal = engine.dungeonPortals.first;

    for (final HeroEntity h in engine.heroes) {
      h.level = 10;
      h.insideBuildingId = null;
      h.position = portal.position.clone();
      if (h.role == HeroRole.apprentice) {
        h.learnSkill(SkillCatalog.fireball);
      }
    }

    expect(vm.soundExpeditionHorn(portal.config.id), isTrue);
    engine.tick(0.1);
    vm.selectDungeon(portal.config.id);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 300,
              child: ContextualDrawer(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(DungeonSideScrollerView), findsOneWidget);

    // Tick into Room 1 clear -> inter-room advance scroll banner.
    for (int i = 0; i < 400; i++) {
      engine.tick(0.1);
      vm.onSimulationTick(0.1);
      if (portal.interRoomPauseSec > 0.0) {
        break;
      }
    }
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Advance into Room 3 (Boss Room).
    for (int i = 0; i < 600; i++) {
      engine.tick(0.1);
      vm.onSimulationTick(0.1);
      if (portal.currentRoomNumber == 3 && portal.roomEnemies.isNotEmpty) {
        break;
      }
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Room 3/3'), findsOneWidget);
    expect(find.textContaining('BOSS '), findsOneWidget);
  });
}
