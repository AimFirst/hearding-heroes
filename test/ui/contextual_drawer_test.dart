import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'Hero drawer keeps stable size and keeps clicked info open after expiry',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.state = HeroState.patrolHunt;
    squire.aegisBuffRemaining = 2.0;
    squire.learnSkill(SkillCatalog.aegisAura);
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

    // Verify status effect icon is visible & drawer card has a baseline height.
    final Finder effectsText = find.text('Effects:');
    expect(effectsText, findsOneWidget);
    final double cardBottomWithBuff =
        tester.getRect(find.byType(ContextualDrawer)).bottom;
    final double effectsYWithBuff = tester.getTopLeft(effectsText).dy;

    // Tap the Aegis Aura status effect icon (the 30x30 tile).
    await tester.tap(find.text('2s'));
    await tester.pump();

    expect(find.text('Aegis Aura'), findsOneWidget);
    expect(find.text('Active: 2.0s'), findsOneWidget);
    // Card anchor & Effects row must not shift vertically when tooltip opens above!
    expect(tester.getTopLeft(effectsText).dy, equals(effectsYWithBuff));

    // Expire Aegis Aura -> info card stays visible with 'Expired' and card doesn't shrink.
    squire.aegisBuffRemaining = 0.0;
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('None'), findsOneWidget);
    expect(find.text('Aegis Aura'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(tester.getTopLeft(effectsText).dy, equals(effectsYWithBuff));
    expect(
      tester.getRect(find.byType(ContextualDrawer)).bottom,
      equals(cardBottomWithBuff),
    );

    // Close the tooltip explicitly via X.
    await tester.tap(find.text('X').first);
    await tester.pump();
    expect(find.text('Aegis Aura'), findsNothing);
    expect(tester.getTopLeft(effectsText).dy, equals(effectsYWithBuff));

    // Equip Bronze Sword + 1 potion and verify clicking Gear/Potion tiles shows info without shifting card.
    squire.equippedWeapon = engine.config.items
        .firstWhere((ItemDefinition i) => i.id == 'wpn_bronze_sword');
    squire.potions = 1;
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(find.text('1/2'));
    await tester.pump();

    expect(find.text('Minor Health Vial'), findsOneWidget);
    expect(tester.getTopLeft(effectsText).dy, equals(effectsYWithBuff));
    expect(
      tester.getRect(find.byType(ContextualDrawer)).bottom,
      equals(cardBottomWithBuff),
    );
  });

  testWidgets('Building drawer shows hero portraits inside and opens hero card on tap',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.insideBuildingId = 'weapon_smithy';
    vm.selectBuilding('weapon_smithy');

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

    expect(find.text('Weapon & Armor Smithy'), findsOneWidget);
    expect(find.text('Heroes Inside'), findsOneWidget);
    expect(find.text('Gerald'), findsOneWidget);

    // Tapping the occupant hero portrait opens that hero's info card.
    await tester.tap(find.text('Gerald'));
    await tester.pumpAndSettle();

    expect(vm.selectionType, equals(SelectionType.hero));
    expect(vm.selectedId, equals(squire.id));
    expect(find.text('Gerald the Bold'), findsOneWidget);
  });

  testWidgets('Monster drawer shows clickable status effects and persists Expired tooltip',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final MonsterEntity wolf = engine.monsters
        .firstWhere((MonsterEntity m) => m.archetypeId == 'timber_wolf');
    wolf.applySlow(0.6, 2.0);
    vm.selectMonster(wolf.id);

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

    final Finder effectsLabel = find.text('Effects:');
    expect(effectsLabel, findsOneWidget);
    final double effectsY = tester.getTopLeft(effectsLabel).dy;

    await tester.tap(find.text('2s'));
    await tester.pump();

    expect(find.text('Chilled'), findsOneWidget);
    expect(find.text('Active: 2.0s'), findsOneWidget);
    expect(tester.getTopLeft(effectsLabel).dy, equals(effectsY));

    // Expire Frost Nova slow -> tooltip persists with 'Expired' and card stays anchored.
    wolf.slowRemaining = 0.0;
    wolf.slowMultiplier = 0.0;
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('None'), findsOneWidget);
    expect(find.text('Chilled'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(tester.getTopLeft(effectsLabel).dy, equals(effectsY));
  });

  testWidgets('Charter drawer promotes 1-Star -> 2-Star and Build Catalog builds Scout Lodge',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final TownViewModel vm = TownViewModel(engine);

    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 3500;
    engine.bossShards = 3;
    vm.openCharterSheet();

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

    expect(find.text('1-Star: Frontier Camp'), findsOneWidget);
    await tester.tap(find.text('Promote to 2★ Charter'));
    await tester.pump();

    expect(vm.charterStarRank, equals(2));
    expect(find.text('2-Star: Settled Village'), findsOneWidget);

    vm.openBuildCatalog();
    await tester.pump();
    expect(find.text('Town Construction Catalog'), findsOneWidget);
    expect(find.text("Scout's Lodge (2x2)"), findsOneWidget);

    await tester.tap(find.text('Auto').first);
    await tester.pump();
    expect(engine.buildings.containsKey('scouts_lodge'), isTrue);
  });

  testWidgets('TopHudBar Charter button opens Town Charter requirements sheet',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: ChangeNotifierProvider<TownViewModel>.value(
            value: vm,
            child: const SizedBox(
              width: 420,
              height: 740,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  TopHudBar(),
                  ContextualDrawer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Charter'), findsOneWidget);
    await tester.tap(find.text('Charter'));
    await tester.pumpAndSettle();

    expect(vm.selectionType, equals(SelectionType.charter));
    expect(find.text('1-Star: Frontier Camp'), findsOneWidget);
    expect(
      find.textContaining('Next Promotion: 2-Star Settled Village'),
      findsOneWidget,
    );
  });

  testWidgets('Building drawer shows Shop Stock unlocks and enforces Charter gates',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    engine.treasuryGold = 5000;
    vm.selectBuilding('weapon_smithy');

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

    expect(find.text('Shop Stock (0/20 Unlocked)'), findsOneWidget);
    expect(find.textContaining('Bronze Sword'), findsOneWidget);
    expect(find.text('Unlock (60g)'), findsWidgets);

    // Unlock Bronze Sword -> deducts 60g and transitions button to Unlocked badge.
    await tester.tap(find.text('Unlock (60g)').first);
    await tester.pump();
    expect(engine.isItemUnlocked('wpn_bronze_sword'), isTrue);
    expect(engine.treasuryGold, equals(4940));
    expect(find.text('Shop Stock (1/20 Unlocked)'), findsOneWidget);
    expect(find.text('Unlocked'), findsOneWidget);

    // Scroll to 2*-gated Iron Greatsword and verify Needs 2* cannot be unlocked at 1*.
    final Finder ironFinder = find.textContaining('Iron Greatsword');
    await tester.scrollUntilVisible(
      ironFinder,
      120.0,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    expect(ironFinder, findsOneWidget);
    expect(find.text('Needs 2★'), findsWidgets);

    await tester.tap(find.text('Needs 2★').first);
    await tester.pump();
    expect(engine.isItemUnlocked('wpn_iron_greatsword'), isFalse);
    expect(engine.treasuryGold, equals(4940));

    // Promote to 2-Star Charter -> Iron Greatsword can now be unlocked for 450g.
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('Unlock (450g)'), findsWidgets);
    await tester.tap(find.text('Unlock (450g)').first);
    await tester.pump();
    expect(engine.isItemUnlocked('wpn_iron_greatsword'), isTrue);
    expect(engine.treasuryGold, equals(1990)); // 4940 - 2500 (2* charter) - 450
  });
}
