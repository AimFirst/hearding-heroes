import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';

void main() {
  test('GameConfig.fromJsonString parses v02_config.json cleanly', () {
    final String rawJson = File('assets/data/v02_config.json').readAsStringSync();
    final GameConfig config = GameConfig.fromJsonString(rawJson);

    expect(config.version, equals('0.2.0'));
    expect(config.charterTiers.length, equals(5));
    expect(config.buildableCatalog.length, equals(4));
    expect(config.classes.keys, containsAll(<HeroRole>[
      HeroRole.squire,
      HeroRole.apprentice,
      HeroRole.scout,
      HeroRole.acolyte,
    ]));
    expect(config.skills.length, equals(9));
    expect(config.monsters.keys, containsAll(<String>[
      'forest_slime',
      'thorn_goblin',
      'timber_wolf',
      'moss_golem',
      'mire_lurker_shaman',
      'deep_swamp_hydra',
      'briar_dreadknight',
      'glacial_wyrm',
    ]));
    expect(config.monsterCamps.length, equals(9));
  });

  test('Manual Town Charter promotion ladder (1-Star -> 5-Star) expands grid and unlocks Ring 2 & 3',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    expect(engine.charterStarRank, equals(1));
    expect(engine.activeTownGridSize, equals(8));
    expect(engine.currentCharter.populationCap, equals(4));

    // Ring 2 & 3 camps start locked at 1-Star.
    expect(
      engine.camps.where((MonsterCamp c) => c.ring == 2).every((MonsterCamp c) => !c.isUnlocked),
      isTrue,
    );
    expect(
      engine.camps.where((MonsterCamp c) => c.ring == 3).every((MonsterCamp c) => !c.isUnlocked),
      isTrue,
    );

    // Cannot promote without resources and hero level requirements.
    expect(engine.canPromoteCharter(), isFalse);
    expect(engine.promoteCharter(), isFalse);

    // Meet 2-Star requirements: 3 heroes Lv.5+, 2500g, 3 Boss Shards.
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 3000;
    engine.bossShards = 3;
    expect(engine.canPromoteCharter(), isTrue);
    expect(engine.promoteCharter(), isTrue);

    expect(engine.charterStarRank, equals(2));
    expect(engine.activeTownGridSize, equals(12));
    expect(engine.currentCharter.populationCap, equals(8));
    expect(engine.treasuryGold, equals(500));
    expect(engine.bossShards, equals(0));
    // 2★ Ring 2 camps unlocked; 3★ Frontier Ring 2 & Ring 3 camps still locked.
    expect(
      engine.camps
          .where((MonsterCamp c) => c.ring == 2 && c.requiredCharterStar <= 2)
          .every((MonsterCamp c) => c.isUnlocked),
      isTrue,
    );
    expect(
      engine.camps
          .where((MonsterCamp c) => c.requiredCharterStar > 2)
          .every((MonsterCamp c) => !c.isUnlocked),
      isTrue,
    );

    // Construct Cozy Bakery + 10 residential lots & convert to Cottages to reach 5-Star.
    engine.treasuryGold = 200000;
    engine.bossShards = 60;
    for (int i = 0; i < 10; i++) {
      final (int, int)? slot = engine.findFirstOpenTile(1, 1);
      expect(slot, isNotNull);
      final BuildingState? lot =
          engine.constructBuilding('hero_residential_lot', slot!.$1, slot.$2);
      expect(lot, isNotNull);
      lot!.housingTier = HousingTier.cottage;
      lot.ownerHeroId = 'mock_owner_$i';
    }
    while (engine.heroes.length < 12) {
      engine.heroes.add(HeroEntity.createScout(id: 'extra_${engine.heroes.length}', level: 18));
    }
    for (final HeroEntity h in engine.heroes) {
      h.level = 18;
    }

    // 2 -> 3 (16x16), 3 -> 4 (20x20, Ring 3 unlocks), 4 -> 5 (24x24).
    expect(engine.promoteCharter(), isTrue);
    expect(engine.activeTownGridSize, equals(16));
    expect(engine.currentCharter.populationCap, equals(12));

    expect(engine.promoteCharter(), isTrue);
    expect(engine.activeTownGridSize, equals(20));
    expect(engine.currentCharter.populationCap, equals(16));
    expect(
      engine.camps.where((MonsterCamp c) => c.ring == 3).every((MonsterCamp c) => c.isUnlocked),
      isTrue,
    );

    expect(engine.promoteCharter(), isTrue);
    expect(engine.activeTownGridSize, equals(24));
    expect(engine.currentCharter.populationCap, equals(20));

    // All camps remain safely outside the 24x24 town enclosure.
    for (final MonsterCamp camp in engine.camps) {
      expect(
        engine.config.world.isInsideTownForGrid(
          camp.position,
          engine.activeTownGridSize,
        ),
        isFalse,
      );
    }
  });

  test('Layout Rearrange Mode is gated at 2-Star and blocks invalid overlaps',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    // Blocked at 1-Star.
    expect(engine.moveBuilding('weapon_smithy', 0, 6), isFalse);

    // Promote to 2-Star (12x12 grid).
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 3000;
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);

    final int layoutBefore = engine.layoutVersion;
    // Out-of-bounds rejected.
    expect(engine.moveBuilding('weapon_smithy', 11, 11), isFalse);
    // Overlap with Inn rejected.
    final (int, int) innOrigin =
        engine.gridOriginFor(engine.buildings['inn_cozy_tavern']!);
    expect(
      engine.moveBuilding('weapon_smithy', innOrigin.$1, innOrigin.$2),
      isFalse,
    );

    // Valid open tile in expanded 12x12 perimeter succeeds.
    final (int, int)? open = engine.findFirstOpenTile(2, 2);
    expect(open, isNotNull);
    expect(engine.moveBuilding('weapon_smithy', open!.$1, open.$2), isTrue);
    expect(engine.layoutVersion, equals(layoutBefore + 1));
  });

  test('Cozy Bakery haste pastries and Hero Residential Cottages & Manors work end-to-end',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 5000;
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);

    // Construct Cozy Bakery & a Hero Residential Lot.
    final (int, int)? bakeryTile = engine.findFirstOpenTile(2, 2);
    expect(bakeryTile, isNotNull);
    final BuildingState? bakery =
        engine.constructBuilding('cozy_bakery', bakeryTile!.$1, bakeryTile.$2);
    expect(bakery, isNotNull);

    final (int, int)? lotTile = engine.findFirstOpenTile(1, 1);
    expect(lotTile, isNotNull);
    final BuildingState? lot =
        engine.constructBuilding('hero_residential_lot', lotTile!.$1, lotTile.$2);
    expect(lot, isNotNull);

    final HeroEntity hero = engine.heroes.first;
    hero.pocketGold = 400;

    // Warm Croissant pastry starts locked until unlocked with Treasury gold.
    expect(
      engine.economy.findBestAffordablePastry(
        hero,
        engine.config.items,
        unlockedItemIds: engine.unlockedItemIds,
        charterStarRank: engine.charterStarRank,
      ),
      isNull,
    );
    expect(engine.unlockItem('pastry_croissant'), isTrue);

    // Warm Croissant pastry gives +15% haste bonus once unlocked.
    final ItemDefinition? croissant = engine.economy.findBestAffordablePastry(
      hero,
      engine.config.items,
      unlockedItemIds: engine.unlockedItemIds,
      charterStarRank: engine.charterStarRank,
    );
    expect(croissant, isNotNull);
    expect(
      engine.economy.buyPastry(
        hero: hero,
        pastry: croissant!,
        unlockedItemIds: engine.unlockedItemIds,
        bakery: bakery,
        smithy: engine.buildings['weapon_smithy'],
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
      ),
      isTrue,
    );
    expect(hero.hasPastryBuff, isTrue);
    expect(hero.effectiveMoveSpeed, greaterThan(hero.moveSpeed));

    // Claim residential lot -> Cottage (+15% recovery bonus, 12g rent).
    expect(
      engine.economy.claimResidentialLot(
        hero: hero,
        lot: lot!,
        smithy: engine.buildings['weapon_smithy'],
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
      ),
      isTrue,
    );
    expect(lot.housingTier, equals(HousingTier.cottage));
    expect(lot.housingRecoveryBonus, closeTo(0.15, 1e-6));
    expect(lot.rentPerCycle, equals(12));

    // Rescue Cart drops knocked-out homeowner at their Cottage with +15% nap speed.
    final double innNap = engine.rescueCartSystem.computeNapDurationSeconds(
      heroLevel: hero.level,
      innBuilding: engine.buildings['inn_cozy_tavern'],
    );
    final double cottageNap = engine.rescueCartSystem.computeNapDurationSeconds(
      heroLevel: hero.level,
      innBuilding: engine.buildings['inn_cozy_tavern'],
      housingBonus: lot.housingRecoveryBonus,
    );
    expect(cottageNap, closeTo(innNap / 1.15, 1e-6));

    // Rescue Cart delivers downed homeowner straight to Cottage.
    hero.position = Vector2(1600.0, 2100.0);
    hero.applyDamage(9999);
    for (int i = 0; i < 600 && hero.isKnockedOut; i++) {
      engine.tick(0.1);
    }
    expect(hero.state, equals(HeroState.restAtInn));
    expect(hero.insideBuildingId, equals(lot.id));

    // At 4-Star Charter & Lv.15+, Cottage upgrades to Two-Story Manor (+30%, 24g rent).
    engine.charterStarRank = 4;
    hero.level = 15;
    hero.pocketGold = 700;
    expect(engine.upgradeCottageToManor(lot.id), isTrue);
    expect(lot.housingTier, equals(HousingTier.manor));
    expect(lot.housingRecoveryBonus, closeTo(0.30, 1e-6));
    expect(lot.rentPerCycle, equals(24));
    expect(lot.effectivePassiveGoldPerMin, closeTo(144.0, 1e-6));
  });

  test('Buildings generate passive Treasury gold scaled by type and upgrade level',
      () {
    // v0.1 stays 0 passive gold so exact v0.1 tax tests remain unchanged.
    final SimulationEngine v01 = SimulationEngine.createDefault();
    expect(v01.totalPassiveGoldPerMin, equals(0));

    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    // Prevent hero purchases/knockouts from altering Treasury during test window.
    for (final HeroEntity h in engine.heroes) {
      h.pocketGold = 0;
    }

    // Starter buildings: Inn (90) + Smithy (72) + Apothecary (60) + Warrior (48) + Mage (48) = 318g/m.
    expect(engine.totalPassiveGoldPerMin, equals(318));
    final BuildingState inn = engine.buildings['inn_cozy_tavern']!;
    expect(inn.effectivePassiveGoldPerMin, closeTo(90.0, 1e-6));
    expect(inn.nextPassiveGoldPerMin, closeTo(112.5, 1e-6));

    // Advance 12s (past all staggered initial timers) -> Treasury increases from passive payouts.
    final int treasuryStart = engine.treasuryGold;
    for (int i = 0; i < 120; i++) {
      engine.tick(0.1);
    }
    expect(engine.treasuryGold, greaterThan(treasuryStart));

    // Upgrading Inn by 4 levels doubles its passive rate (+100% -> 180g/m).
    engine.treasuryGold = 5000;
    for (int i = 0; i < 4; i++) {
      expect(engine.upgradeBuilding('inn_cozy_tavern'), isTrue);
    }
    expect(inn.effectivePassiveGoldPerMin, closeTo(180.0, 1e-6));
    // Total passive rate rose by +90g/m (318 -> 408).
    expect(engine.totalPassiveGoldPerMin, equals(408));
  });

  test('Hero Residential Lot cap scales by Charter rank (12 -> 16 -> 20)', () {
    final String rawV04 = File('assets/data/v04_config.json').readAsStringSync();
    final GameConfig jsonConfig = GameConfig.fromJsonString(rawV04);
    final BuildingBlueprintConfig jsonLotBp = jsonConfig.buildableCatalog
        .firstWhere((BuildingBlueprintConfig b) => b.id == 'hero_residential_lot');
    expect(jsonLotBp.maxCountForCharter(2), equals(12));
    expect(jsonLotBp.maxCountForCharter(3), equals(12));
    expect(jsonLotBp.maxCountForCharter(4), equals(16));
    expect(jsonLotBp.maxCountForCharter(5), equals(20));
    expect(
      jsonConfig.charterTiers[3].unlocksSummary,
      contains('16 Houses'),
    );
    expect(
      jsonConfig.charterTiers[4].unlocksSummary,
      contains('20 Houses'),
    );

    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final BuildingBlueprintConfig lotBp = engine.config.buildableCatalog
        .firstWhere((BuildingBlueprintConfig b) => b.id == 'hero_residential_lot');
    final TownViewModel vm = TownViewModel(engine);

    void padHeroes(int count, int level) {
      while (engine.heroes.length < count) {
        final HeroEntity h = HeroEntity.createSquire(
          id: 'test_hero_${engine.heroes.length + 1}',
          name: 'Builder ${engine.heroes.length + 1}',
          position: engine.config.world.townCenter.clone(),
        )..level = level;
        engine.heroes.add(h);
      }
      for (final HeroEntity h in engine.heroes) {
        if (h.level < level) {
          h.level = level;
        }
      }
    }

    int buildAvailableLots(int targetTotal) {
      int built = engine.buildings.values
          .where((BuildingState b) => b.kind == BuildingKind.residentialLot)
          .length;
      while (built < targetTotal) {
        final List<TownPlot> plots =
            engine.availablePlotsForBlueprint('hero_residential_lot');
        if (plots.isEmpty) {
          break;
        }
        final BuildingState? created = engine.constructBuildingOnPlot(
          'hero_residential_lot',
          plots.first.id,
        );
        expect(created, isNotNull, reason: 'Failed to build lot #${built + 1}');
        created!.housingTier = HousingTier.cottage;
        built += 1;
      }
      return built;
    }

    // 1★ -> 2★ Charter promotion.
    padHeroes(3, 5);
    engine.treasuryGold = 500000;
    engine.bossShards = 100;
    expect(engine.promoteCharter(), isTrue);
    expect(engine.charterStarRank, equals(2));
    expect(engine.maxCountForBlueprint(lotBp), equals(12));
    expect(
      vm.buildableBlueprints
          .firstWhere((BuildableBlueprintSnapshot b) => b.id == 'hero_residential_lot')
          .maxCount,
      equals(12),
    );
    expect(buildAvailableLots(12), equals(12));
    // No 13th lot allowed at 2★.
    expect(
      engine.availablePlotsForBlueprint('hero_residential_lot'),
      isEmpty,
    );

    // 2★ -> 3★ Charter promotion: cap stays 12 even though 2 extra 3★ plots exist.
    padHeroes(6, 10);
    expect(engine.promoteCharter(), isTrue);
    expect(engine.charterStarRank, equals(3));
    expect(engine.maxCountForBlueprint(lotBp), equals(12));
    final List<TownPlot> plotsAt3Star =
        engine.availablePlotsForBlueprint('hero_residential_lot');
    expect(plotsAt3Star, isNotEmpty);
    expect(
      engine.constructBuildingOnPlot(
        'hero_residential_lot',
        plotsAt3Star.first.id,
      ),
      isNull,
    );

    // 3★ -> 4★ Charter promotion: cap rises to 16.
    padHeroes(8, 15);
    expect(engine.promoteCharter(), isTrue);
    expect(engine.charterStarRank, equals(4));
    expect(engine.maxCountForBlueprint(lotBp), equals(16));
    expect(
      vm.buildableBlueprints
          .firstWhere((BuildableBlueprintSnapshot b) => b.id == 'hero_residential_lot')
          .maxCount,
      equals(16),
    );
    expect(buildAvailableLots(16), equals(16));
    final List<TownPlot> overflow4Star =
        engine.availablePlotsForBlueprint('hero_residential_lot');
    expect(overflow4Star, isNotEmpty);
    expect(
      engine.constructBuildingOnPlot(
        'hero_residential_lot',
        overflow4Star.first.id,
      ),
      isNull,
    );

    // 4★ -> 5★ Charter promotion: cap rises to 20 and uses the 2 new 5★ plots.
    padHeroes(12, 18);
    expect(engine.promoteCharter(), isTrue);
    expect(engine.charterStarRank, equals(5));
    expect(engine.maxCountForBlueprint(lotBp), equals(20));
    expect(
      vm.buildableBlueprints
          .firstWhere((BuildableBlueprintSnapshot b) => b.id == 'hero_residential_lot')
          .maxCount,
      equals(20),
    );
    expect(buildAvailableLots(20), equals(20));
    expect(engine.isPlotOccupied('plot_5_cot_w1'), isTrue);
    expect(engine.isPlotOccupied('plot_5_cot_e1'), isTrue);
    expect(
      engine.availablePlotsForBlueprint('hero_residential_lot'),
      isEmpty,
    );
    // Attempting a 21st lot fails even if an extra plot ID is passed.
    expect(
      engine.constructBuildingOnPlot('hero_residential_lot', 'plot_5_cot_w1'),
      isNull,
    );

    // Save snapshot round-trip preserves all 20 residential lots.
    final SaveSnapshot snap = engine.exportSnapshot(
      saveRevision: 1,
      savedAtUtc: DateTime.utc(2026, 12, 25),
      deviceId: 'test-device',
    );
    final SimulationEngine restored =
        SimulationEngine.fromSnapshot(jsonConfig, snap);
    final int restoredLots = restored.buildings.values
        .where((BuildingState b) => b.kind == BuildingKind.residentialLot)
        .length;
    expect(restoredLots, equals(20));
  });
}
