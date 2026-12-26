import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v1.1 Combat Difficulty, Mid-Tier Skills & Complete Gear', () {
    test('v04_config.json parses cleanly with rebalanced monsters, ranged attacks, 8 new skills & gear',
        () {
      final String rawJson =
          File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig cfg = GameConfig.fromJsonString(rawJson);

      expect(cfg.simulation.bagReturnThresholdGold, equals(95));
      expect(cfg.monsters['timber_wolf']!.moveSpeedPxPerSec, equals(96.0));
      expect(cfg.monsters['timber_wolf']!.signatureSkillId,
          equals('hamstring_lunge'));
      expect(cfg.monsters['thorn_goblin']!.attackRangePx, equals(145.0));
      expect(cfg.monsters['mire_lurker_shaman']!.attackRangePx, equals(175.0));
      expect(cfg.monsters['glacial_wyrm']!.attackRangePx, equals(160.0));

      // Starter passive income trimmed (~50%).
      final BuildingConfig inn =
          cfg.buildings.firstWhere((BuildingConfig b) => b.id == 'inn_cozy_tavern');
      expect(inn.basePassiveGoldPerMin, equals(45));

      // All 8 new mid-tier skills present.
      final Set<String> skillIds =
          cfg.skills.map((SkillDefinition s) => s.id).toSet();
      expect(
        skillIds,
        containsAll(<String>[
          'taunt_slam',
          'iron_bulwark',
          'arcane_ward',
          'inferno_lance',
          'snare_trap',
          'focus_barrage',
          'group_mend',
          'purifying_light',
        ]),
      );

      // Complete Lv.6/12/18 weapons & armor for all 4 starter classes.
      final Set<String> itemIds =
          cfg.items.map((ItemDefinition i) => i.id).toSet();
      expect(
        itemIds,
        containsAll(<String>[
          'arm_silk_mantle',
          'arm_stalker_leathers',
          'arm_chapel_raiment',
          'wpn_steel_archstaff',
          'wpn_steel_censer',
          'arm_steel_plate',
          'arm_astral_robe',
          'arm_gale_brigandine',
          'arm_sunwoven_vestments',
          'wpn_mithril_longbow',
          'wpn_mithril_starstaff',
          'wpn_mithril_dawnmace',
          'arm_mithril_aegis',
          'arm_mithril_weave',
          'arm_mithril_shadowmail',
          'arm_mithril_sanctuary',
        ]),
      );
    });

    test('diminishing DEF curve scales smoothly and never reduces incoming hits to 0',
        () {
      final CombatSystem combat = CombatSystem();
      final HeroEntity squire = HeroEntity.createSquire(level: 10)
        ..state = HeroState.patrolHunt
        ..position = Vector2(500.0, 500.0);
      final MonsterEntity golem = MonsterEntity(
        id: 'test_golem',
        archetypeId: 'moss_golem',
        campId: 'c1',
        name: 'Moss Golem',
        level: 8,
        maxHp: 420,
        atk: 40,
        def: 18,
        moveSpeed: 52.0,
        attackInterval: 1.5,
        xpReward: 110,
        goldDrop: 52,
        position: Vector2(530.0, 500.0),
      )..attackCooldown = 0.0;

      final double hpBefore = squire.currentHp;
      combat.tickMonsters(
        monsters: <MonsterEntity>[golem],
        heroes: <HeroEntity>[squire],
        dt: 0.1,
        events: <SimulationEvent>[],
        onHeroKnockedOut: (_) {},
      );
      final double dealt = hpBefore - squire.currentHp;
      // Under old flat DEF, 40 - effectiveDef*0.6 could plummet near 1. Under
      // diminishing curve 40 * (100 / (100 + def*4)) deals meaningful damage.
      final double expected = (40.0 * (100.0 / (100.0 + squire.effectiveDef * 4.0))).roundToDouble();
      expect(dealt, closeTo(expected, 1.0));
      expect(dealt, greaterThanOrEqualTo(10.0));
      expect(squire.currentHp, greaterThanOrEqualTo(0.0));
    });

    test('ranged goblin fires dart from 120px, wolf overtakes apprentice, and monsters pursue retreating heroes',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final MonsterArchetypeConfig wolfArch =
          engine.config.monsters['timber_wolf']!;
      final HeroClassConfig appArch =
          engine.config.classes[HeroRole.apprentice]!;
      expect(wolfArch.moveSpeedPxPerSec, greaterThan(appArch.moveSpeedPxPerSec));

      final CombatSystem combat = CombatSystem();
      final HeroEntity apprentice = HeroEntity.createApprentice(level: 2)
        ..state = HeroState.returnTown
        ..position = Vector2(1600.0, 2200.0);
      final MonsterEntity goblin = MonsterEntity(
        id: 'ranged_goblin',
        archetypeId: 'thorn_goblin',
        campId: 'camp_ranged',
        name: 'Thorn Goblin',
        level: 3,
        maxHp: 95,
        atk: 14,
        def: 4,
        moveSpeed: 68.0,
        attackInterval: 1.35,
        attackRangePx: 145.0,
        xpReward: 32,
        goldDrop: 18,
        position: Vector2(1720.0, 2200.0),
      )..attackCooldown = 0.0;

      final List<SimulationEvent> events = <SimulationEvent>[];
      combat.tickMonsters(
        monsters: <MonsterEntity>[goblin],
        heroes: <HeroEntity>[apprentice],
        dt: 0.1,
        events: events,
        onHeroKnockedOut: (_) {},
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
      );

      expect(
        events.any(
          (SimulationEvent e) =>
              e.type == SimulationEventType.monsterDartShot,
        ),
        isTrue,
      );
      expect(apprentice.currentHp, lessThan(apprentice.maxHp));
      expect(goblin.targetHeroId, equals(apprentice.id));
    });

    test('camp pack aggro alerts up to 2 idle campmates when hero attacks', () {
      final CombatSystem combat = CombatSystem();
      final HeroEntity squire = HeroEntity.createSquire(level: 5)
        ..state = HeroState.patrolHunt
        ..position = Vector2(100.0, 100.0);
      final List<MonsterEntity> pack = <MonsterEntity>[
        MonsterEntity.createForestSlime(id: 's1', campId: 'pack_a', position: Vector2(130.0, 100.0)),
        MonsterEntity.createForestSlime(id: 's2', campId: 'pack_a', position: Vector2(150.0, 120.0)),
        MonsterEntity.createForestSlime(id: 's3', campId: 'pack_a', position: Vector2(160.0, 80.0)),
        MonsterEntity.createForestSlime(id: 's4', campId: 'pack_a', position: Vector2(170.0, 110.0)),
      ];

      combat.executeHeroCombatAction(
        hero: squire,
        action: const CombatAction(
          type: CombatActionType.basicAttack,
          targetMonsterId: 's1',
        ),
        allMonsters: pack,
        skillById: const <String, SkillDefinition>{},
        worldWidth: 3200.0,
        worldHeight: 3200.0,
        dt: 0.1,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
      );

      final int alerted = pack
          .where((MonsterEntity m) => m.id != 's1' && m.targetHeroId == squire.id)
          .length;
      expect(alerted, equals(2));
    });

    test('new mid-tier skills taunt enemies, slow chasers, and AoE heal allies', () {
      final CombatSystem combat = CombatSystem();
      final HeroEntity squire = HeroEntity.createSquire(level: 5)
        ..learnSkill(SkillCatalog.tauntSlam)
        ..position = Vector2(100.0, 100.0);
      final HeroEntity acolyte = HeroEntity.createAcolyte(level: 6)
        ..learnSkill(SkillCatalog.groupMend)
        ..position = Vector2(120.0, 100.0);
      squire.currentHp = squire.maxHp * 0.5;
      acolyte.currentHp = acolyte.maxHp * 0.5;
      final MonsterEntity wolf = MonsterEntity.createTimberWolf(
        id: 'w1',
        position: Vector2(150.0, 100.0),
      )..targetHeroId = acolyte.id;

      final CombatAction tauntAction =
          CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[wolf], 0.1);
      expect(tauntAction.skillId, equals(SkillCatalog.tauntSlam.id));

      final List<SimulationEvent> events = <SimulationEvent>[];
      combat.executeHeroCombatAction(
        hero: squire,
        action: tauntAction,
        allMonsters: <MonsterEntity>[wolf],
        skillById: <String, SkillDefinition>{
          SkillCatalog.tauntSlam.id: SkillCatalog.tauntSlam,
        },
        worldWidth: 3200.0,
        worldHeight: 3200.0,
        dt: 0.1,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: events,
        onMonsterDefeated: (_, __) {},
      );
      expect(wolf.targetHeroId, equals(squire.id));
      expect(
        events.any((SimulationEvent e) => e.type == SimulationEventType.tauntCast),
        isTrue,
      );

      final CombatAction healAction = CombatSystem.evaluateHeroAction(
        acolyte,
        <MonsterEntity>[wolf],
        0.1,
        allies: <HeroEntity>[squire, acolyte],
      );
      expect(healAction.skillId, equals(SkillCatalog.groupMend.id));
      final double sqBefore = squire.currentHp;
      final double acBefore = acolyte.currentHp;
      combat.executeHeroCombatAction(
        hero: acolyte,
        action: healAction,
        allMonsters: <MonsterEntity>[wolf],
        allHeroes: <HeroEntity>[squire, acolyte],
        skillById: <String, SkillDefinition>{
          SkillCatalog.groupMend.id: SkillCatalog.groupMend,
        },
        worldWidth: 3200.0,
        worldHeight: 3200.0,
        dt: 0.1,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: events,
        onMonsterDefeated: (_, __) {},
      );
      expect(squire.currentHp, greaterThan(sqBefore));
      expect(acolyte.currentHp, greaterThan(acBefore));
    });

    test('Dungeon Boss Fury soft-enrage stacks after 25s in the final chamber', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final DungeonPortalState boarPortal = engine.dungeonPortals
          .firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den');

      for (final HeroEntity h in engine.heroes) {
        h.level = 12;
        h.insideBuildingId = null;
        h.position = boarPortal.position.clone();
      }
      expect(engine.soundExpeditionHorn('boar_alpha_den'), isTrue);
      engine.tick(0.1);
      // Fast-forward into final room by clearing enemies cleanly.
      while (boarPortal.currentRoomNumber < boarPortal.config.rooms.length) {
        for (final MonsterEntity e in boarPortal.roomEnemies) {
          e.currentHp = 0.0;
        }
        engine.tick(2.5);
      }
      expect(boarPortal.bossFuryStacks, equals(0));
      // Keep boss alive & party tanky while ticking 45s in the boss room.
      for (final MonsterEntity e in boarPortal.roomEnemies) {
        e.currentHp = e.maxHp.toDouble();
      }
      boarPortal.roomCombatElapsedSec = 26.0;
      engine.tick(0.1);
      expect(boarPortal.bossFuryStacks, equals(1));
      boarPortal.roomCombatElapsedSec = 41.0;
      engine.tick(0.1);
      expect(boarPortal.bossFuryStacks, equals(2));
    });
  });

  group('v1.1 Escalating Frontier Sieges', () {
    test('warning -> active -> rally alarm -> defeat escalates rank, awards Shards/Gold, and resets on Prestige',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.frontierSiege.timerSec = 1.0;
      engine.tick(1.1);

      expect(engine.frontierSiege.phase, equals(SiegePhase.warning));
      expect(engine.frontierSiege.siegeRank, equals(1));

      // Advance through warning to spawn active Siege Boss.
      engine.tick(FrontierSiegeSystem.warningDurationSec + 0.1);
      expect(engine.frontierSiege.phase, equals(SiegePhase.active));
      final MonsterEntity? boss = engine.activeSiegeBoss;
      expect(boss, isNotNull);
      expect(boss!.isSiegeBoss, isTrue);

      // Automatic rally triggers when the siege spawns (even without calling
      // soundSiegeAlarm manually): healthy indoor heroes exit & target the boss.
      final HeroEntity squire = engine.heroes.first;
      expect(
        engine.heroes.every(
          (HeroEntity h) =>
              !h.isInsideBuilding &&
              h.state == HeroState.patrolHunt &&
              h.targetMonsterId == boss.id,
        ),
        isTrue,
      );

      // Heroes carrying full gold bags do NOT abandon an active siege to shop.
      squire.goldEarnedThisTrip = 999;
      engine.tick(0.1);
      expect(squire.state, equals(HeroState.patrolHunt));
      expect(squire.targetMonsterId, equals(boss.id));

      // Calling soundSiegeAlarm explicitly remains idempotent and safe.
      expect(engine.soundSiegeAlarm(), isTrue);

      // Defeat Siege Rank 1 boss through SimulationEngine.tick -> escalates to Rank 2,
      // emits siegeDefeated, and awards 1 Shard + 100g.
      final int shardsBefore = engine.bossShards;
      final int goldBefore = engine.treasuryGold;
      boss.position = squire.position + Vector2(20.0, 0.0);
      boss.currentHp = 1.0;
      squire.attackCooldown = 0.0;
      engine.drainEvents();
      engine.tick(0.1);
      final List<SimulationEvent> defeatEvents = engine.drainEvents();

      expect(
        defeatEvents.any(
          (SimulationEvent e) => e.type == SimulationEventType.siegeDefeated,
        ),
        isTrue,
      );
      expect(engine.frontierSiege.siegeRank, equals(2));
      expect(engine.frontierSiege.siegesDefeatedThisRun, equals(1));
      expect(engine.bossShards, equals(shardsBefore + 1));
      expect(engine.treasuryGold, equals(goldBefore + 100));

      // Prestige resets Siege Rank back to 1.
      engine.charterStarRank = 5;
      engine.apexSovereignDefeated = true;
      expect(engine.foundNewCharter(<String>[squire.id]), isTrue);
      expect(engine.frontierSiege.siegeRank, equals(1));
      expect(engine.frontierSiege.siegesDefeatedThisRun, equals(0));
      expect(engine.frontierSiege.phase, equals(SiegePhase.dormant));
    });

    test('under-geared Lv.1 hero fighting v1.1 Timber Wolf gets knocked out and rescued',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity apprentice =
          engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.apprentice);
      final MonsterEntity wolf = engine.monsters
          .firstWhere((MonsterEntity m) => m.archetypeId == 'timber_wolf');

      // Place un-geared Lv.1 Apprentice directly beside a v1.1 Timber Wolf (96 px/s, hamstring lunge).
      apprentice
        ..insideBuildingId = null
        ..buildingVisitRemaining = 0.0
        ..state = HeroState.patrolHunt
        ..potions = 0
        ..position = wolf.position + Vector2(24.0, 0.0);
      // Clear other heroes so wolf focuses the Apprentice cleanly.
      for (final HeroEntity h in engine.heroes) {
        if (h.id != apprentice.id) {
          h.insideBuildingId = 'inn_cozy_tavern';
          h.buildingVisitRemaining = 120.0;
        }
      }

      bool sawKnockout = false;
      bool sawRescueReturn = false;
      for (int i = 0; i < 600; i++) {
        engine.tick(0.1);
        expect(engine.treasuryGold, greaterThanOrEqualTo(0));
        expect(apprentice.pocketGold, greaterThanOrEqualTo(0));
        expect(apprentice.currentHp, greaterThanOrEqualTo(0.0));
        if (apprentice.isKnockedOut) {
          sawKnockout = true;
        } else if (sawKnockout && apprentice.state == HeroState.restAtInn) {
          sawRescueReturn = true;
          break;
        }
      }

      expect(sawKnockout, isTrue);
      expect(sawRescueReturn, isTrue);
    });

    test('cozy gate breach deducts capped gold, applies Town Rattled, keeps rank unchanged & gold >= 0',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 500;
      final MonsterEntity boss = engine.frontierSiege.spawnSiegeNow(
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
        monsters: engine.monsters,
        events: <SimulationEvent>[],
        gate: CardinalGate.south,
      );
      boss.position = FrontierSiegeSystem.gateOuterPosition(
        CardinalGate.south,
        engine.config.world,
        engine.activeTownGridSize,
      );
      // Keep heroes safely inside town so gate is uncontested.
      for (final HeroEntity h in engine.heroes) {
        h.insideBuildingId = 'inn_cozy_tavern';
      }

      engine.frontierSiege.tick(
        dt: FrontierSiegeSystem.breachThresholdSec + 0.5,
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
        monsters: engine.monsters,
        heroes: engine.heroes,
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int val) => engine.treasuryGold = val,
        events: <SimulationEvent>[],
      );

      expect(engine.treasuryGold, equals(450)); // 10% of 500g = 50g loss
      expect(engine.frontierSiege.isTownRattled, isTrue);
      expect(engine.frontierSiege.siegeRank, equals(1)); // Same rank rematch
      expect(engine.frontierSiege.phase, equals(SiegePhase.dormant));
      expect(engine.activeSiegeBoss, isNull);
      expect(
        engine.frontierSiege.timerSec,
        greaterThan(FrontierSiegeSystem.respawnMaxSec),
      );
      expect(
        engine.frontierSiege.timerSec,
        inInclusiveRange(
          FrontierSiegeSystem.breachRespawnMinSec,
          FrontierSiegeSystem.breachRespawnMaxSec,
        ),
      );

      final double expectedTimer = engine.frontierSiege.timerSec;
      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 2,
        savedAtUtc: DateTime.utc(2026, 12, 25, 16, 0),
        deviceId: 'test-device',
      );
      final SaveSnapshot? restoredSnap =
          SaveSnapshot.tryFromJsonString(snap.toJsonString());
      expect(restoredSnap, isNotNull);
      final SimulationEngine restoredEngine =
          SimulationEngine.fromSnapshot(engine.config, restoredSnap!);
      expect(restoredEngine.frontierSiege.timerSec, closeTo(expectedTimer, 0.1));
    });
  });

  group('v1.1 4-Quadrant Skill Tree Reachability & Save v7 Migration', () {
    test('every Tier-2 Specialization Hall is reachable for <= 130 Crown Seals', () {
      const List<String> hallNodes = <String>[
        'M3_PALADIN_HALL',
        'M3_BERSERKER_PIT',
        'A3_ARCANE_OBS',
        'A3_RUNIC_FORGE',
        'M3_ARCHERY_RANGE',
        'M3_SHADOW_GUILD',
        'A3_CATHEDRAL',
        'A3_MONASTERY',
      ];
      for (final String hallId in hallNodes) {
        final RoyalSkillTreeState tree = RoyalSkillTreeState();
        int spent = 0;
        void buyTree(String nodeId) {
          if (tree.isMaxed(nodeId)) {
            return;
          }
          final SkillNodeDefinition def = SkillTreeCatalog.byId(nodeId)!;
          for (final String req in def.requiredAllNodeIds) {
            buyTree(req);
          }
          while (!tree.isMaxed(nodeId)) {
            final int? cost = tree.upgradeNode(nodeId, 9999);
            expect(cost, isNotNull);
            spent += cost!;
          }
        }

        buyTree(hallId);
        expect(spent, equals(126), reason: 'Expected $hallId to cost 126♛');
      }
    });

    test('SaveSnapshot schemaVersion 7 round-trips Frontier Siege & migrates v6->v7',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.frontierSiege.siegeRank = 4;
      engine.frontierSiege.siegesDefeatedThisRun = 3;
      engine.frontierSiege.townRattledRemainingSec = 18.0;

      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 12,
        savedAtUtc: DateTime.utc(2026, 12, 25, 12, 0),
        deviceId: 'test-device',
      );
      expect(snap.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));

      final SaveSnapshot? roundTripped =
          SaveSnapshot.tryFromJsonString(snap.toJsonString());
      expect(roundTripped, isNotNull);
      final SimulationEngine hydrated =
          SimulationEngine.fromSnapshot(engine.config, roundTripped!);
      expect(hydrated.frontierSiege.siegeRank, equals(4));
      expect(hydrated.frontierSiege.siegesDefeatedThisRun, equals(3));
      expect(hydrated.frontierSiege.townRattledRemainingSec, closeTo(18.0, 0.1));

      // Verify legacy v6 envelope migrates cleanly to v7.
      final Map<String, Object?> v6Payload = snap.toPayloadWithoutChecksum();
      v6Payload['schemaVersion'] = 6;
      final Map<String, Object?> v6Town =
          Map<String, Object?>.from(v6Payload['town'] as Map<Object?, Object?>)
            ..remove('siege');
      v6Payload['town'] = v6Town;
      final SaveSnapshot? migrated = SaveSnapshot.tryFromJsonMap(
        v6Payload,
        verifyChecksum: false,
      );
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(migrated.town.siege, isNull);
    });
  });

  group('Wilds Camp Density, Per-Slot Replenishment & Target Spreading', () {
    test('v04_config.json and defaultV04 expose 18 camps scaling across 1★..4★', () {
      final String rawJson =
          File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig jsonCfg = GameConfig.fromJsonString(rawJson);
      final GameConfig defCfg = GameConfig.defaultV04();

      expect(jsonCfg.monsterCamps.length, equals(18));
      expect(defCfg.monsterCamps.length, equals(18));
      expect(
        jsonCfg.monsterCamps.where((MonsterCampConfig c) => c.requiredCharterStar <= 1).length,
        equals(5),
      );
      expect(
        jsonCfg.monsterCamps.where((MonsterCampConfig c) => c.requiredCharterStar <= 2).length,
        equals(10),
      );
      expect(
        jsonCfg.monsterCamps.where((MonsterCampConfig c) => c.requiredCharterStar <= 3).length,
        equals(14),
      );
      expect(
        jsonCfg.monsterCamps.where((MonsterCampConfig c) => c.requiredCharterStar <= 4).length,
        equals(18),
      );
    });

    test('Lv.12 heroes prefer level-appropriate Ring 2 camps and 12 heroes spread across sites', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      // Promote cleanly 1★ -> 2★ -> 3★ so Ring 2 & 3★ camps unlock and spawn.
      engine.treasuryGold = 50000;
      engine.bossShards = 20;
      while (engine.heroes.length < 6) {
        engine.heroes.add(
          HeroEntity.createSquire(id: 'promo_hero_${engine.heroes.length}', level: 10),
        );
      }
      for (final HeroEntity h in engine.heroes) {
        h.level = 10;
      }
      expect(engine.promoteCharter(), isTrue); // 2★
      for (int i = 0; i < 2; i++) {
        final (int, int)? slot = engine.findFirstOpenTile(1, 1);
        expect(slot, isNotNull);
        final BuildingState? lot =
            engine.constructBuilding('hero_residential_lot', slot!.$1, slot.$2);
        expect(lot, isNotNull);
        lot!.housingTier = HousingTier.cottage;
        lot.ownerHeroId = 'mock_owner_$i';
      }
      expect(engine.promoteCharter(), isTrue); // 3★

      final int totalAlive = engine.monsters.where((MonsterEntity m) => m.isAlive).length;
      expect(totalAlive, equals(39));

      // Place a Lv.12 hero right next to a Lv.1 Forest Slime; they should pick
      // a Ring-2 Lv.8-14 mob rather than wasting time one-shotting the slime.
      final MonsterEntity slime = engine.monsters
          .firstWhere((MonsterEntity m) => m.archetypeId == 'forest_slime');
      final HeroEntity veteran = engine.heroes.first
        ..level = 12
        ..state = HeroState.patrolHunt
        ..insideBuildingId = null
        ..position = slime.position + Vector2(30.0, 0.0)
        ..targetMonsterId = null
        ..targetCampId = null;

      engine.heroes.clear();
      for (int i = 0; i < 12; i++) {
        engine.heroes.add(
          HeroEntity.createSquire(id: 'spread_hero_$i', level: 12)
            ..state = HeroState.patrolHunt
            ..insideBuildingId = null
            ..position = Vector2(1600.0, 1600.0),
        );
      }
      engine.heroes[0] = veteran;

      engine.tick(0.05);

      final MonsterEntity? vetTarget = engine.monsters
          .where((MonsterEntity m) => m.id == veteran.targetMonsterId)
          .firstOrNull;
      expect(vetTarget, isNotNull);
      expect(vetTarget!.level, greaterThanOrEqualTo(8));

      final Set<String?> distinctCamps = engine.heroes
          .map((HeroEntity h) => h.targetCampId)
          .where((String? id) => id != null)
          .toSet();
      expect(distinctCamps.length, greaterThanOrEqualTo(4));
    });

    test('Partially cleared camps continuously replenish missing slots without waiting for full wipe', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final MonsterCamp slimeCamp =
          engine.camps.firstWhere((MonsterCamp c) => c.id == 'camp_slimes_1');
      expect(slimeCamp.spawnCount, equals(3));

      // Leave 1 slime alive out of 3.
      final List<MonsterEntity> campSlimes = engine.monsters
          .where((MonsterEntity m) => m.campId == slimeCamp.id)
          .toList();
      expect(campSlimes.length, equals(3));
      campSlimes[1].currentHp = 0.0;
      campSlimes[2].currentHp = 0.0;

      // Freeze heroes inside so camp counts isolate replenishment.
      for (final HeroEntity h in engine.heroes) {
        h.insideBuildingId = 'inn_cozy_tavern';
        h.state = HeroState.restAtInn;
        h.recoveryNapRemaining = 999.0;
      }

      for (int i = 0; i < 80; i++) {
        engine.tick(0.1);
      }
      final int aliveAfter = engine.monsters
          .where((MonsterEntity m) => m.campId == slimeCamp.id && m.isAlive)
          .length;
      expect(aliveAfter, greaterThanOrEqualTo(2));
    });
  });
}
