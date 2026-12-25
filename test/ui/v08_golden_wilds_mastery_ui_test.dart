import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  Widget buildHarness(TownViewModel vm) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ChangeNotifierProvider<TownViewModel>.value(
        value: vm,
        child: const SizedBox(
          width: 390,
          height: 844,
          child: Stack(
            children: <Widget>[
              Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
              Positioned(
                left: 0,
                right: 0,
                bottom: 56,
                child: ContextualDrawer(),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: BottomActionDock(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('TopHudBar shows Golden Sighting pill and tapping opens MonsterSheet',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final MonsterEntity golden = engine.goldenWilds.spawnSighting(
      charterStarRank: 2,
      enemyStatMultiplier: 1.0,
      enemyRewardMultiplier: 1.0,
      world: engine.config.world,
      activeTownGridSize: engine.activeTownGridSize,
      monsters: engine.monsters,
      events: <SimulationEvent>[],
      forcedKind: GoldenSightingKind.goldenSlime,
    );
    engine.accountMeta.starlightPolish = 3;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    expect(find.byKey(const Key('hud_starlight_polish_tag')), findsOneWidget);
    expect(find.byKey(const Key('hud_golden_sighting_pill')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hud_golden_sighting_pill')));
    await tester.pumpAndSettle();

    expect(vm.selectionType, equals(SelectionType.monster));
    expect(vm.selectedId, equals(golden.id));
    expect(find.byKey(const Key('monster_golden_sighting_badge')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HeroSheet Gear Mastery upgrades Weapon and Armor mastery interactively',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.accountMeta.starlightPolish = 5;
    final HeroEntity hero = engine.heroes.first;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    vm.selectHero(hero.id);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hero_mastery_section')), findsOneWidget);
    expect(find.text('Weapon: R0 Standard (+0%)'), findsOneWidget);
    expect(find.text('Armor: R0 Standard (+0%)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hero_upgrade_weapon_mastery')));
    await tester.pump();
    expect(hero.weaponMasteryRank, equals(1));
    expect(engine.starlightPolish, equals(4));
    expect(find.text('Weapon: R1 Fine (+6%)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hero_upgrade_armor_mastery')));
    await tester.pump();
    expect(hero.armorMasteryRank, equals(1));
    expect(engine.starlightPolish, equals(3));
    expect(find.text('Armor: R1 Fine (+6%)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
