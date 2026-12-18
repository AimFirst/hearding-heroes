import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('TopHudBar Dungeons chip & Dungeon sheet open, sound horn, and track raid',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final TownViewModel vm = TownViewModel(engine);

    for (final HeroEntity h in engine.heroes) {
      h.level = 5;
      h.insideBuildingId = null;
      h.position = engine.dungeonPortals.first.position.clone();
    }
    engine.treasuryGold = 500;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const SizedBox(
            width: 420,
            height: 740,
            child: Stack(
              children: <Widget>[
                Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: BottomActionDock(),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ContextualDrawer(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Open Dungeons list via BottomActionDock button.
    await tester.tap(find.text('Dungeons'));
    await tester.pumpAndSettle();
    expect(find.text('Set-Piece Dungeons'), findsOneWidget);
    expect(find.text("Boar's Hollow (Lv.5+)"), findsOneWidget);

    // Inspect Boar's Hollow portal sheet.
    await tester.tap(find.text('Inspect'));
    await tester.pumpAndSettle();
    expect(find.text("Boar's Hollow"), findsOneWidget);
    expect(find.text('Sound Horn'), findsOneWidget);

    // Sound Expedition Horn -> muster transitions into live raid Room 1.
    await tester.tap(find.text('Sound Horn'));
    engine.tick(0.1);
    vm.onSimulationTick(0.2);
    await tester.pumpAndSettle();

    expect(find.textContaining('Room 1/3'), findsOneWidget);

    // Open Settings popover and verify Music toggle flips cleanly.
    await tester.tap(find.byKey(const Key('hud_settings_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Music: On'));
    await tester.pump();
    expect(find.text('Music: Off'), findsOneWidget);
    expect(vm.isBgmMuted, isTrue);
  });

  testWidgets('Hero drawer Career Goal chips and Specialization Hall Grandmaster Wing UI work',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final TownViewModel vm = TownViewModel(engine);

    engine.charterStarRank = 4;
    engine.activeTownGridSize = 20;
    engine.treasuryGold = 5000;
    final (int, int)? slot = engine.findFirstOpenTile(3, 3);
    final BuildingState? hall =
        engine.constructBuilding('paladin_barracks', slot!.$1, slot.$2);
    expect(hall, isNotNull);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    vm.selectHero(squire.id);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 420,
              child: ContextualDrawer(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Path:'), findsOneWidget);
    expect(find.text('T2 Paladin'), findsOneWidget);
    await tester.tap(find.text('T2 Paladin'));
    await tester.pump();
    expect(squire.careerGoalClassId, equals(HeroClassId.paladin));

    // Switch to Paladin Barracks Specialization Hall and construct 4★ Grandmaster Wing.
    vm.selectBuilding(hall!.id);
    await tester.pumpAndSettle();
    expect(find.text('Paladin Barracks'), findsOneWidget);
    expect(find.text('GM Wing (4★ • 1400g)'), findsOneWidget);

    await tester.tap(find.text('GM Wing (4★ • 1400g)'));
    await tester.pump();
    expect(hall.hasGrandmasterWing, isTrue);
  });
}
