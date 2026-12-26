import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  SimulationEngine createTier4Engine() {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500000;
    engine.bossShards = 100;
    while (engine.heroes.length < 8) {
      engine.heroes.add(
        HeroEntity.createSquire(
          id: 'ui_hero_${engine.heroes.length + 1}',
          name: 'Hero ${engine.heroes.length + 1}',
          position: engine.config.world.townCenter.clone(),
        )..level = 15,
      );
    }
    for (final HeroEntity h in engine.heroes) {
      h.level = 15;
    }
    expect(engine.promoteCharter(), isTrue); // 2★
    for (int i = 0; i < 6; i++) {
      final TownPlot p =
          engine.availablePlotsForBlueprint('hero_residential_lot').first;
      final BuildingState lot =
          engine.constructBuildingOnPlot('hero_residential_lot', p.id)!;
      lot.housingTier = HousingTier.cottage;
    }
    expect(engine.promoteCharter(), isTrue); // 3★
    expect(engine.promoteCharter(), isTrue); // 4★
    for (final String id in <String>[
      'enchanters_workshop',
      'bounty_hall',
      'royal_pavilion',
    ]) {
      final TownPlot p = engine.availablePlotsForBlueprint(id).first;
      expect(engine.constructBuildingOnPlot(id, p.id), isNotNull);
    }
    return engine;
  }

  Widget wrapHud(TownViewModel vm) {
    return Directionality(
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
                child: ContextualDrawer(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('Bounty Hall, Royal Pavilion & Enchanter Workshop UI flows work',
      (WidgetTester tester) async {
    final SimulationEngine engine = createTier4Engine();
    engine.bountyBoard.contracts[0] = WantedContract(
      id: 'ui_contract_ready',
      title: 'Ready Warrant',
      description: 'Slay 1 slime.',
      kind: ContractObjectiveKind.slayMonsters,
      targetCount: 1,
      progress: 1,
      rewardGold: 1500,
      rewardBossShards: 2,
      rewardStarlightPolish: 0,
      rewardHeroStipend: 120,
      charterStarTier: 4,
    );
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(wrapHud(vm));
    await tester.pump();

    // Top HUD shows claimable contract pill; tapping opens Bounty Hall.
    expect(find.byKey(const Key('hud_bounty_ready_pill')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hud_bounty_ready_pill')));
    await tester.pump();
    expect(find.byKey(const Key('bounty_board_section')), findsOneWidget);
    expect(find.text('Ready Warrant'), findsOneWidget);
    expect(find.textContaining('120g/hero'), findsOneWidget);

    final int shardsBefore = engine.bossShards;
    await tester.tap(find.text('Claim').first);
    await tester.pump();
    expect(engine.bossShards, equals(shardsBefore + 2));

    // Royal Pavilion launches a Town Festival and renders all 4 rituals incl. Shard costs.
    vm.openRoyalPavilion();
    await tester.pump();
    expect(find.byKey(const Key('town_festivals_section')), findsOneWidget);
    expect(find.text('Heroic Feast (120s)'), findsOneWidget);
    expect(find.text('Festival of Valor (90s)'), findsOneWidget);
    expect(find.text('Starlight Lure (60s)'), findsOneWidget);
    await tester.tap(find.text('Host (350g)').first);
    await tester.pump();
    expect(find.byKey(const Key('hud_festival_pill')), findsOneWidget);

    // Enchanter's Workshop renders Enchanted Charms shop track.
    vm.selectBuilding('enchanters_workshop');
    await tester.pump();
    expect(find.text('Enchanted Charms'), findsOneWidget);
  });
}
