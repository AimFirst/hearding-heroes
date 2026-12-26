import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  SimulationEngine createPromotedEngine({int targetStar = 3}) {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500000;
    engine.bossShards = 100;

    void padHeroes(int count, int level) {
      while (engine.heroes.length < count) {
        engine.heroes.add(
          HeroEntity.createSquire(
            id: 'test_hero_${engine.heroes.length + 1}',
            name: 'Hero ${engine.heroes.length + 1}',
            position: engine.config.world.townCenter.clone(),
          )..level = level,
        );
      }
      for (final HeroEntity h in engine.heroes) {
        if (h.level < level) {
          h.level = level;
        }
      }
    }

    void buildCottages(int target) {
      int built = engine.builtHousingCount;
      while (built < target) {
        final List<TownPlot> plots =
            engine.availablePlotsForBlueprint('hero_residential_lot');
        final BuildingState? lot = engine.constructBuildingOnPlot(
          'hero_residential_lot',
          plots.first.id,
        );
        expect(lot, isNotNull);
        lot!.housingTier = HousingTier.cottage;
        built += 1;
      }
    }

    if (targetStar >= 2) {
      padHeroes(3, 5);
      expect(engine.promoteCharter(), isTrue);
    }
    if (targetStar >= 3) {
      padHeroes(6, 10);
      buildCottages(2);
      expect(engine.promoteCharter(), isTrue);
    }
    if (targetStar >= 4) {
      padHeroes(8, 15);
      buildCottages(6);
      expect(engine.promoteCharter(), isTrue);
    }
    return engine;
  }

  BuildingState buildOnFirstAvailable(SimulationEngine engine, String id) {
    final List<TownPlot> plots = engine.availablePlotsForBlueprint(id);
    expect(plots, isNotEmpty, reason: 'Expected open plot for $id');
    final BuildingState? b = engine.constructBuildingOnPlot(id, plots.first.id);
    expect(b, isNotNull, reason: 'Failed to construct $id');
    return b!;
  }

  group('v1.2a Charter 3★-4★ Mid-Game Buildings', () {
    test('All 4 new buildings construct at 3★/4★ with zero Skill Tree unlocks',
        () {
      final SimulationEngine engine = createPromotedEngine(targetStar: 3);
      expect(engine.accountMeta.crownSeals, equals(0));
      expect(engine.accountMeta.skillTree.totalRanksInvested, equals(0));

      expect(buildOnFirstAvailable(engine, 'enchanters_workshop').id,
          equals('enchanters_workshop'));
      expect(buildOnFirstAvailable(engine, 'gate_watchtower').id,
          equals('gate_watchtower'));
      final BuildingState bountyHall =
          buildOnFirstAvailable(engine, 'bounty_hall');
      expect(bountyHall.id, equals('bounty_hall'));
      expect(engine.bountyBoard.contracts.length,
          equals(BountyBoardSystem.slotCount));

      // Royal Festival Pavilion requires 4★ Charter (still zero Skill Tree).
      final List<TownPlot> pavPlots3 =
          engine.availablePlotsForBlueprint('royal_pavilion');
      expect(pavPlots3, isNotEmpty);
      expect(
        engine.constructBuildingOnPlot('royal_pavilion', pavPlots3.first.id),
        isNull,
      );

      final SimulationEngine engine4 = createPromotedEngine(targetStar: 4);
      expect(buildOnFirstAvailable(engine4, 'royal_pavilion').id,
          equals('royal_pavilion'));
    });

    test('Enchanter Workshop unlocks Charms, equips heroes, and scales stats & gold',
        () {
      final SimulationEngine engine = createPromotedEngine(targetStar: 4);
      final BuildingState workshop =
          buildOnFirstAvailable(engine, 'enchanters_workshop');

      expect(engine.unlockItem('charm_lucky_clover'), isTrue);
      expect(engine.unlockItem('charm_ember_whetstone'), isTrue);

      final HeroEntity hero = engine.heroes.first..level = 12..pocketGold = 1000;
      final int baseAtk = hero.effectiveAtk;
      final int baseDef = hero.effectiveDef;
      final int baseHp = hero.maxHp;
      final double baseGoldBonus = hero.effectiveGoldDropBonus;

      final ItemDefinition? best = engine.economy.findBestAffordableCharm(
        hero,
        engine.config.items,
        unlockedItemIds: engine.unlockedItemIds,
        charterStarRank: engine.charterStarRank,
      );
      expect(best?.id, equals('charm_ember_whetstone'));

      final int taxBefore = engine.treasuryGold;
      expect(
        engine.economy.buyCharm(
          hero: hero,
          charm: best!,
          unlockedItemIds: engine.unlockedItemIds,
          smithy: engine.buildings['weapon_smithy'],
          getTreasury: () => engine.treasuryGold,
          setTreasury: (int v) => engine.treasuryGold = v,
        ),
        isTrue,
      );
      expect(engine.treasuryGold, greaterThan(taxBefore));
      expect(hero.equippedCharm?.id, equals('charm_ember_whetstone'));
      expect(hero.effectiveAtk, greaterThan(baseAtk));
      expect(hero.effectiveDef, greaterThan(baseDef));
      expect(hero.maxHp, greaterThan(baseHp));
      expect(hero.effectiveGoldDropBonus, greaterThan(baseGoldBonus));

      // Upgrading Arcane Etching scales charm potency further.
      workshop.upgradeLevel = 200; // +100% potency
      engine.tick(0.01);
      expect(hero.effectiveCharmAtkBonus, equals(best.atkBonus * 2));
      expect(hero.effectiveCharmGoldDropBonus, closeTo(best.goldDropBonus * 2, 1e-6));
    });

    test('Gate Watchtower fires siege volleys and slows gate breach by 35%', () {
      final SimulationEngine withTower = createPromotedEngine(targetStar: 3);
      buildOnFirstAvailable(withTower, 'gate_watchtower');
      final SimulationEngine withoutTower = createPromotedEngine(targetStar: 3);

      // Keep heroes inside so the gate breach timer accumulates uncontested.
      for (final SimulationEngine eng in <SimulationEngine>[
        withTower,
        withoutTower,
      ]) {
        for (final HeroEntity h in eng.heroes) {
          h.position = eng.config.world.townCenter.clone();
          h.state = HeroState.restAtInn;
          h.insideBuildingId = 'inn_cozy_tavern';
          h.recoveryNapRemaining = 999.0;
        }
      }

      final MonsterEntity bossA = withTower.frontierSiege.spawnSiegeNow(
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: withTower.config.world,
        activeTownGridSize: withTower.activeTownGridSize,
        monsters: withTower.monsters,
        events: <SimulationEvent>[],
        gate: CardinalGate.south,
      );
      final MonsterEntity bossB = withoutTower.frontierSiege.spawnSiegeNow(
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: withoutTower.config.world,
        activeTownGridSize: withoutTower.activeTownGridSize,
        monsters: withoutTower.monsters,
        events: <SimulationEvent>[],
        gate: CardinalGate.south,
      );
      final Vector2 gateOuter = FrontierSiegeSystem.gateOuterPosition(
        CardinalGate.south,
        withTower.config.world,
        withTower.activeTownGridSize,
      );
      bossA.position = gateOuter.clone();
      bossB.position = gateOuter.clone();
      final int initialHp = bossA.currentHp.round();

      for (int i = 0; i < 60; i++) {
        withTower.tick(0.1);
        withoutTower.tick(0.1);
      }

      expect(bossA.currentHp.round(), lessThan(initialHp));
      expect(bossB.currentHp.round(), equals(initialHp));
      expect(
        withTower.frontierSiege.gateBreachProgressSec,
        closeTo(withoutTower.frontierSiege.gateBreachProgressSec * 0.65, 0.15),
      );
    });

    test('Bounty Hall contracts progress, claim Shards/Polish/Gold, and reroll',
        () {
      final SimulationEngine engine = createPromotedEngine(targetStar: 3);
      buildOnFirstAvailable(engine, 'bounty_hall');

      expect(engine.bountyBoard.contracts.length, equals(3));
      // Rolled contracts must never award Starlight Polish, and must pay Hero Stipends.
      for (final WantedContract c in engine.bountyBoard.contracts) {
        expect(c.rewardStarlightPolish, equals(0));
        expect(c.rewardHeroStipend, greaterThan(0));
      }
      // Inject a predictable elite contract to verify payouts deterministically.
      engine.bountyBoard.contracts[0] = WantedContract(
        id: 'test_elite_contract',
        title: 'Test Warrant',
        description: 'Slay 1 elite.',
        kind: ContractObjectiveKind.slayElitesOrBosses,
        targetCount: 1,
        rewardGold: 1500,
        rewardBossShards: 3,
        rewardStarlightPolish: 0,
        rewardHeroStipend: 120,
        charterStarTier: 3,
      );

      final List<WantedContract> done = engine.bountyBoard.recordMonsterSlain(
        ring: 2,
        isEliteOrBoss: true,
      );
      expect(done.any((WantedContract c) => c.id == 'test_elite_contract'), isTrue);
      expect(engine.bountyBoard.claimableCount, greaterThanOrEqualTo(1));

      final int goldBefore = engine.treasuryGold;
      final int shardsBefore = engine.bossShards;
      final int polishBefore = engine.accountMeta.starlightPolish;
      final int heroGoldBefore = engine.heroes.first.pocketGold;
      expect(engine.claimBountyContract('test_elite_contract'), isTrue);
      expect(engine.treasuryGold, equals(goldBefore + 1500));
      expect(engine.bossShards, equals(shardsBefore + 3));
      expect(engine.accountMeta.starlightPolish, equals(polishBefore));
      expect(engine.heroes.first.pocketGold, equals(heroGoldBefore + 120));
      expect(engine.bountyBoard.completedCount, equals(1));
      expect(
        engine.bountyBoard.contracts
            .any((WantedContract c) => c.id == 'test_elite_contract'),
        isFalse,
      );

      // Reroll incomplete contracts charges 200 * charterStarRank Treasury gold.
      final int rerollCost = engine.bountyBoard.rerollCostForCharter(3);
      expect(rerollCost, equals(600));
      final int goldPreReroll = engine.treasuryGold;
      expect(engine.rerollBountyContracts(), isTrue);
      expect(engine.treasuryGold, equals(goldPreReroll - rerollCost));
    });

    test('Royal Pavilion festivals apply buffs, summon Golden Wilds, and respect cooldowns',
        () {
      final SimulationEngine engine = createPromotedEngine(targetStar: 4);
      buildOnFirstAvailable(engine, 'royal_pavilion');

      // Heroic Feast boosts Max HP (+15%) and expires cleanly.
      final int baseHp = engine.heroes.first.maxHp;
      expect(engine.startTownFestival(TownFestivalKind.heroicFeast), isTrue);
      engine.tick(0.1);
      expect(engine.townFestivals.activeFestival, equals(TownFestivalKind.heroicFeast));
      expect(engine.heroes.first.maxHp, greaterThan(baseHp));
      // Cannot stack a second festival while one is active.
      expect(engine.startTownFestival(TownFestivalKind.marketDay), isFalse);

      // Fast-forward past Heroic Feast duration (120s); still on cooldown until 180s.
      engine.townFestivals.tick(125.0);
      expect(engine.townFestivals.activeFestival, isNull);
      expect(engine.townFestivals.cooldownFor(TownFestivalKind.heroicFeast), greaterThan(0.0));
      expect(engine.startTownFestival(TownFestivalKind.heroicFeast), isFalse);

      // Festival of Valor spends 5 Boss Shards and boosts ATK & Speed.
      final int baseAtk = engine.heroes.first.effectiveAtk;
      final double baseSpeed = engine.heroes.first.effectiveMoveSpeed;
      final int shardsPreValor = engine.bossShards;
      expect(engine.startTownFestival(TownFestivalKind.festivalOfValor), isTrue);
      expect(engine.bossShards, equals(shardsPreValor - 5));
      engine.tick(0.1);
      expect(engine.heroes.first.effectiveAtk, greaterThan(baseAtk));
      expect(engine.heroes.first.effectiveMoveSpeed, greaterThan(baseSpeed));
      engine.townFestivals.tick(95.0);
      expect(engine.townFestivals.activeFestival, isNull);

      // Starlight Lure requires 2500g + 12 Boss Shards and has a 1-hour (3600s) CD.
      final int savedShards = engine.bossShards;
      engine.bossShards = 11;
      expect(engine.startTownFestival(TownFestivalKind.starlightLure), isFalse);
      engine.bossShards = savedShards;
      expect(engine.activeGoldenSighting, isNull);
      expect(engine.startTownFestival(TownFestivalKind.starlightLure), isTrue);
      expect(engine.bossShards, equals(savedShards - 12));
      expect(engine.activeGoldenSighting, isNotNull);
      expect(engine.townFestivals.goldDropBonus, closeTo(0.20, 1e-6));
      expect(
        engine.townFestivals.cooldownFor(TownFestivalKind.starlightLure),
        closeTo(3600.0, 1e-6),
      );
      final SaveSnapshot cdSnap = engine.exportSnapshot(
        saveRevision: 9,
        savedAtUtc: DateTime.utc(2026, 12, 26),
        deviceId: 'cd-test',
      );
      expect(
        cdSnap.town.festival?.cooldownsRemaining['starlightLure'],
        closeTo(3600.0, 1e-6),
      );
    });

    test('SaveSnapshot schemaVersion 8 round-trips new state & migrates v7 -> v8',
        () {
      final String rawV04 = File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig config = GameConfig.fromJsonString(rawV04);
      final SimulationEngine engine = createPromotedEngine(targetStar: 4);
      buildOnFirstAvailable(engine, 'enchanters_workshop');
      buildOnFirstAvailable(engine, 'bounty_hall');
      buildOnFirstAvailable(engine, 'royal_pavilion');
      engine.unlockItem('charm_lucky_clover');
      engine.heroes.first.equippedCharm = config.items
          .firstWhere((ItemDefinition i) => i.id == 'charm_lucky_clover');
      engine.heroes.first.partyId = 2;
      engine.bountyBoard.completedCount = 4;
      engine.startTownFestival(TownFestivalKind.marketDay);

      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 7,
        savedAtUtc: DateTime.utc(2026, 12, 25),
        deviceId: 'v12-test',
      );
      expect(snap.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(snap.schemaVersion, equals(8));

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(config, snap);
      expect(restored.heroes.first.equippedCharm?.id,
          equals('charm_lucky_clover'));
      expect(restored.heroes.first.partyId, equals(2));
      expect(restored.bountyBoard.completedCount, equals(4));
      expect(restored.bountyBoard.contracts.length, equals(3));
      expect(restored.townFestivals.activeFestival,
          equals(TownFestivalKind.marketDay));

      // Verify round-trip JSON encode/decode.
      final SaveSnapshot? roundTripped =
          SaveSnapshot.tryFromJsonString(snap.toJsonString());
      expect(roundTripped, isNotNull);
      final SimulationEngine restoredJson =
          SimulationEngine.fromSnapshot(config, roundTripped!);
      expect(restoredJson.heroes.first.equippedCharm?.id,
          equals('charm_lucky_clover'));

      // Verify v7 -> v8 migration.
      final Map<String, Object?> v7Body = snap.toPayloadWithoutChecksum();
      v7Body['schemaVersion'] = 7;
      final Map<String, Object?> townMap =
          Map<String, Object?>.from(v7Body['town']! as Map<Object?, Object?>);
      townMap.remove('bountyBoard');
      townMap.remove('festival');
      final List<Object?> rawHeroes = townMap['heroes']! as List<Object?>;
      townMap['heroes'] = rawHeroes.map((Object? h) {
        final Map<String, Object?> hm =
            Map<String, Object?>.from(h! as Map<Object?, Object?>);
        hm.remove('equippedCharmId');
        hm.remove('partyId');
        return hm;
      }).toList(growable: false);
      v7Body['town'] = townMap;
      final SaveSnapshot? migrated = SaveSnapshot.tryFromJsonMap(
        v7Body,
        verifyChecksum: false,
      );
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(8));
      expect(migrated.town.bountyBoard, isNull);
      expect(migrated.town.festival, isNull);
      expect(migrated.town.heroes.first.equippedCharmId, isNull);
      expect(migrated.town.heroes.first.partyId, isNull);
    });
  });
}
