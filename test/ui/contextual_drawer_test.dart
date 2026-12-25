import 'package:flutter/gestures.dart';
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
    expect(tester.getTopLeft(effectsText).dy, closeTo(effectsYWithBuff, 1e-6));

    // Expire Aegis Aura -> info card stays visible with 'Expired' and card doesn't shrink.
    squire.aegisBuffRemaining = 0.0;
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('None'), findsOneWidget);
    expect(find.text('Aegis Aura'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(tester.getTopLeft(effectsText).dy, closeTo(effectsYWithBuff, 1e-6));
    expect(
      tester.getRect(find.byType(ContextualDrawer)).bottom,
      closeTo(cardBottomWithBuff, 1e-6),
    );

    // Close the tooltip explicitly via its close button.
    await tester.tap(find.byKey(const Key('inline_info_close')));
    await tester.pump();
    expect(find.text('Aegis Aura'), findsNothing);
    expect(tester.getTopLeft(effectsText).dy, closeTo(effectsYWithBuff, 1e-6));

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
    expect(tester.getTopLeft(effectsText).dy, closeTo(effectsYWithBuff, 1e-6));
    expect(
      tester.getRect(find.byType(ContextualDrawer)).bottom,
      closeTo(cardBottomWithBuff, 1e-6),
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
    expect(find.text('Heroes Inside (1)'), findsOneWidget);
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
    expect(tester.getTopLeft(effectsLabel).dy, closeTo(effectsY, 1e-6));

    // Expire Frost Nova slow -> tooltip persists with 'Expired' and card stays anchored.
    wolf.slowRemaining = 0.0;
    wolf.slowMultiplier = 0.0;
    vm.onSimulationTick(0.2);
    await tester.pump();

    expect(find.text('None'), findsOneWidget);
    expect(find.text('Chilled'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(tester.getTopLeft(effectsLabel).dy, closeTo(effectsY, 1e-6));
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

  testWidgets('BottomActionDock Charter button opens Town Charter requirements sheet',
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

  testWidgets('Building drawer shows Shop Upgrade Tracks, sequential locks, bulk upgrades & mouse drag scroll',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    engine.treasuryGold = 5000;
    vm.selectBuilding('weapon_smithy');

    await tester.pumpWidget(
      ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Directionality(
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
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Shop Stock (0/36 Unlocked)'), findsOneWidget);
    expect(find.text('Squire Weapons'), findsOneWidget);
    expect(find.textContaining('Bronze Sword'), findsOneWidget);
    expect(find.text('Unlock (60g)'), findsWidgets);
    expect(find.text('More ↓'), findsOneWidget);

    // Verify mouse click-drag scrolling works inside the drawer.
    final ScrollableState scrollState =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    final double offsetBefore = scrollState.position.pixels;
    final TestGesture drag = await tester.startGesture(
      tester.getCenter(find.byType(ContextualDrawer)),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(0, -140));
    await drag.up();
    await tester.pumpAndSettle();
    expect(scrollState.position.pixels, greaterThan(offsetBefore));

    // Scroll back up to top so Squire Weapons Unlock button is visible.
    scrollState.position.jumpTo(0);
    await tester.pumpAndSettle();

    // Unlock Bronze Sword -> deducts 60g and advances focus to Reinforced Blade.
    await tester.tap(find.text('Unlock (60g)').first);
    await tester.pumpAndSettle();
    expect(engine.isItemUnlocked('wpn_bronze_sword'), isTrue);
    expect(engine.treasuryGold, equals(4940));
    expect(find.text('Shop Stock (1/36 Unlocked)'), findsOneWidget);

    // Verify Reinforced Blade is now unlockable for 180g.
    expect(find.textContaining('Reinforced Blade'), findsOneWidget);
    await tester.tap(find.text('Unlock (180g)').first);
    await tester.pumpAndSettle();
    expect(engine.isItemUnlocked('wpn_reinf_blade'), isTrue);
    expect(engine.treasuryGold, equals(4760));

    // Promote to 2-Star Charter -> Iron Greatsword (next tier) can now be unlocked.
    if (engine.heroes.length < 3) {
      engine.heroes.add(HeroEntity.createScout(id: 'test_scout_drawer'));
    }
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);
    vm.onSimulationTick(0.2);
    await tester.pumpAndSettle();

    expect(find.textContaining('Iron Greatsword'), findsOneWidget);
    await tester.tap(find.text('Unlock (450g)').first);
    await tester.pumpAndSettle();
    expect(engine.isItemUnlocked('wpn_iron_greatsword'), isTrue);
    expect(engine.treasuryGold, equals(1810)); // 4760 - 2500 - 450

    // Test bulk upgrade selector (+5).
    final int lvlBefore = engine.buildings['weapon_smithy']!.upgradeLevel;
    await tester.tap(find.text('+5'));
    await tester.pump();
    expect(find.textContaining('Upgrade +5'), findsOneWidget);
    await tester.tap(find.textContaining('Upgrade +5'));
    await tester.pump();
    expect(engine.buildings['weapon_smithy']!.upgradeLevel, equals(lvlBefore + 5));
  });

  testWidgets('TopHudBar Heroes pill opens Hero Roster and selects hero with camera focus',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(
      ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ChangeNotifierProvider<TownViewModel>.value(
            value: vm,
            child: const SizedBox(
              width: 420,
              height: 760,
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
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('hud_heroes_button')));
    await tester.pumpAndSettle();
    expect(vm.selectionType, equals(SelectionType.heroRoster));
    expect(find.text('Town Heroes'), findsOneWidget);

    final int seqBefore = vm.cameraFocusSeq;
    await tester.tap(find.text('Locate').first);
    await tester.pumpAndSettle();
    expect(vm.selectionType, equals(SelectionType.hero));
    expect(vm.cameraFocusSeq, equals(seqBefore + 1));
  });

  testWidgets(
      'ScrollableSheetBody ignores nested horizontal scroll notifications and never flickers',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    vm.selectBuilding('weapon_smithy');

    await tester.pumpWidget(
      ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Directionality(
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
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('More ↓'), findsOneWidget);
    final Finder verticalScrollable = find.byType(Scrollable).first;
    final double baselineWidth = tester.getSize(verticalScrollable).width;

    // Pump nested horizontal scrolling and simulated 10 Hz ViewModel refreshes.
    final Finder horizontalScrollable = find.byWidgetPredicate(
      (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    expect(horizontalScrollable, findsWidgets);

    final ScrollableState innerState =
        tester.state<ScrollableState>(horizontalScrollable.first);
    for (int i = 0; i < 6; i++) {
      innerState.position.jumpTo(innerState.position.maxScrollExtent > 0
          ? (i.isEven ? 10.0 : 0.0)
          : 0.0);
      vm.onSimulationTick(0.15);
      await tester.pump();
      expect(find.text('More ↓'), findsOneWidget);
      expect(tester.getSize(verticalScrollable).width, equals(baselineWidth));
    }
  });

  testWidgets(
      'Building drawer keeps Shop Stock vertically anchored when heroes enter and leave',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.insideBuildingId = null;
    vm.selectBuilding('weapon_smithy');

    await tester.pumpWidget(
      ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Directionality(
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
      ),
    );
    await tester.pump();

    final double emptyY = tester.getTopLeft(find.text('Squire Weapons')).dy;
    expect(find.text('None right now'), findsOneWidget);

    // Hero walks into the Smithy -> strip stays same 44px height, zero shift.
    squire.insideBuildingId = 'weapon_smithy';
    vm.onSimulationTick(0.2);
    await tester.pump();
    expect(find.text('Heroes Inside (1)'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Squire Weapons')).dy,
      closeTo(emptyY, 1e-6),
    );

    // Hero leaves the Smithy -> zero shift back.
    squire.insideBuildingId = null;
    vm.onSimulationTick(0.2);
    await tester.pump();
    expect(find.text('None right now'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Squire Weapons')).dy,
      closeTo(emptyY, 1e-6),
    );
  });

  testWidgets('Guild Hall renders Skill Tomes cards with descriptions and cooldown tags',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500;
    final TownViewModel vm = TownViewModel(engine);
    vm.selectBuilding('mages_tower');

    await tester.pumpWidget(
      ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Directionality(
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
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Skill Tomes (0/4 Researched)'), findsOneWidget);
    expect(find.text('Fireball'), findsOneWidget);
    expect(find.text('8s CD'), findsOneWidget);
    expect(find.text('Frost Nova'), findsOneWidget);
    expect(find.text('14s CD'), findsOneWidget);

    await tester.tap(find.text('Research (80g)'));
    await tester.pump();
    expect(engine.researchedSkillIds.contains('fireball'), isTrue);
    expect(find.text('Skill Tomes (1/4 Researched)'), findsOneWidget);
    expect(find.text('Researched'), findsOneWidget);
  });
}
