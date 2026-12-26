import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.8 Golden Wilds Sightings & Hero Weapon/Armor Mastery', () {
    test('Golden Wilds spawns outside walls, accepts Bounty Flag, and escapes after 60s',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.goldenWilds.nextSpawnTimerSec = 1.0;

      // Advance past spawn delay -> sighting appears outside town walls.
      final MonsterEntity? spawned = engine.goldenWilds.tick(
        dt: 1.5,
        charterStarRank: engine.charterStarRank,
        enemyStatMultiplier: engine.accountMeta.enemyStatMultiplier,
        enemyRewardMultiplier: engine.accountMeta.enemyRewardMultiplier,
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
        monsters: engine.monsters,
        heroes: engine.heroes,
        events: <SimulationEvent>[],
      );
      expect(spawned, isNotNull);
      expect(spawned!.isGoldenSighting, isTrue);
      expect(engine.activeGoldenSighting?.id, equals(spawned.id));
      expect(
        engine.config.world.isInsideTownForGrid(
          spawned.position,
          engine.activeTownGridSize,
        ),
        isFalse,
      );

      // Bounty Flag can target Golden Wilds sighting.
      engine.treasuryGold = 500;
      expect(engine.placeBountyFlag(spawned.id), isTrue);
      expect(spawned.hasBountyFlag, isTrue);

      // Advance past 60s escape countdown -> despawns cleanly & resets timer.
      final List<SimulationEvent> escapeEvents = <SimulationEvent>[];
      engine.heroes.first.targetMonsterId = spawned.id;
      engine.goldenWilds.tick(
        dt: 61.0,
        charterStarRank: engine.charterStarRank,
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
        monsters: engine.monsters,
        heroes: engine.heroes,
        events: escapeEvents,
      );
      expect(engine.activeGoldenSighting, isNull);
      expect(engine.heroes.first.targetMonsterId, isNull);
      expect(
        escapeEvents.any(
          (SimulationEvent e) => e.type == SimulationEventType.goldenSightingEscaped,
        ),
        isTrue,
      );
      expect(engine.goldenWilds.nextSpawnTimerSec, greaterThanOrEqualTo(180.0));
    });

    test('Defeating Golden Wilds awards Starlight Polish & Gilded Fortune to party',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final List<SimulationEvent> events = <SimulationEvent>[];
      final MonsterEntity golden = engine.goldenWilds.spawnSighting(
        charterStarRank: 4,
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: engine.config.world,
        activeTownGridSize: engine.activeTownGridSize,
        monsters: engine.monsters,
        events: events,
        forcedKind: GoldenSightingKind.starlightStag,
      );
      expect(golden.starlightPolishReward, equals(3)); // 2 base + 1 at 4★+

      final HeroEntity killer = engine.heroes.first;
      final HeroEntity ally = engine.heroes.last;
      killer
        ..insideBuildingId = null
        ..position = golden.position + Vector2(20.0, 0.0)
        ..targetMonsterId = golden.id
        ..equippedWeapon = const ItemDefinition(
          id: 'god_blade',
          name: 'Test Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: null,
          minLevel: 1,
          price: 100,
          atkBonus: 5000,
        );
      ally
        ..insideBuildingId = null
        ..position = golden.position + Vector2(60.0, 0.0);

      final CombatSystem combat = engine.combat;
      // Trigger direct lethal attack via engine tick simulation or combat helper.
      engine.drainEvents();
      combat.executeHeroCombatAction(
        hero: killer,
        action: CombatAction(
          type: CombatActionType.basicAttack,
          targetMonsterId: golden.id,
        ),
        allMonsters: engine.monsters,
        skillById: const <String, SkillDefinition>{},
        worldWidth: engine.config.world.width,
        worldHeight: engine.config.world.height,
        dt: 0.1,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (HeroEntity k, MonsterEntity d) {
          // Run one engine tick after lethal hit? Better: verify through tick()!
          expect(d.isGoldenSighting, isTrue);
        },
      );

      // Reset & execute real lethal defeat through SimulationEngine.tick()!
      final SimulationEngine sim = SimulationEngine.createDefaultV04();
      final MonsterEntity g2 = sim.goldenWilds.spawnSighting(
        charterStarRank: 4,
        enemyStatMultiplier: 1.0,
        enemyRewardMultiplier: 1.0,
        world: sim.config.world,
        activeTownGridSize: sim.activeTownGridSize,
        monsters: sim.monsters,
        events: <SimulationEvent>[],
        forcedKind: GoldenSightingKind.starlightStag,
      );
      g2.currentHp = 1.0;
      sim.heroes.first
        ..state = HeroState.patrolHunt
        ..insideBuildingId = null
        ..position = g2.position + Vector2(18.0, 0.0)
        ..targetMonsterId = g2.id
        ..attackCooldown = 0.0
        ..equippedWeapon = const ItemDefinition(
          id: 'god_blade_2',
          name: 'Test Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: null,
          minLevel: 1,
          price: 100,
          atkBonus: 500,
        );
      sim.heroes.last
        ..state = HeroState.patrolHunt
        ..insideBuildingId = null
        ..position = g2.position + Vector2(80.0, 0.0);

      sim.drainEvents();
      sim.tick(0.2);
      final List<SimulationEvent> defeatEvents = sim.drainEvents();
      expect(sim.starlightPolish, equals(3));
      expect(sim.activeGoldenSighting, isNull);
      expect(sim.heroes.first.hasGildedFortune, isTrue);
      expect(sim.heroes.last.hasGildedFortune, isTrue);
      expect(sim.heroes.first.effectiveGoldDropBonus, closeTo(0.25, 1e-6));
      expect(
        defeatEvents.any(
          (SimulationEvent e) =>
              e.type == SimulationEventType.goldenSightingDefeated,
        ),
        isTrue,
      );
    });

    test('Weapon & Armor Mastery scales equipped gear only, caps at Rank 5 & persists on Pioneer',
        () {
      expect(GearMasteryCatalog.maxRank, equals(5));
      expect(GearMasteryCatalog.upgradeCost(0), equals(1));
      expect(GearMasteryCatalog.upgradeCost(1), equals(2));
      expect(GearMasteryCatalog.upgradeCost(2), equals(4));
      expect(GearMasteryCatalog.upgradeCost(3), equals(7));
      expect(GearMasteryCatalog.upgradeCost(4), equals(12));
      expect(GearMasteryCatalog.upgradeCost(5), isNull);

      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity hero = engine.heroes.first;
      final int bareAtk = hero.effectiveAtk;
      final int bareDef = hero.effectiveDef;

      engine.accountMeta.starlightPolish = 1 + 2 + 4 + 7 + 12; // Exact Rank 5 cost (26)
      for (int i = 0; i < 5; i++) {
        expect(engine.upgradeHeroMastery(hero.id, MasterySlot.weapon), isTrue);
      }
      expect(hero.weaponMasteryRank, equals(5));
      expect(engine.starlightPolish, equals(0));
      expect(engine.upgradeHeroMastery(hero.id, MasterySlot.weapon), isFalse);

      // Unequipped hero gains zero bonus (preserves Smithy loop on Prestige).
      expect(hero.effectiveWeaponAtkBonus, equals(0));
      expect(hero.effectiveAtk, equals(bareAtk));

      // Equipping a weapon applies +42% Mastery multiplier!
      hero.equippedWeapon = const ItemDefinition(
        id: 'iron_sword',
        name: 'Iron Sword',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: null,
        minLevel: 1,
        price: 100,
        atkBonus: 100,
      );
      expect(hero.effectiveWeaponAtkBonus, equals(142));
      expect(hero.effectiveAtk, greaterThan(bareAtk + 100));

      // Armor Mastery Rank 3 (+20% DEF on equipped armor only).
      engine.accountMeta.starlightPolish = 1 + 2 + 4; // 7
      for (int i = 0; i < 3; i++) {
        expect(engine.upgradeHeroMastery(hero.id, MasterySlot.armor), isTrue);
      }
      expect(hero.effectiveArmorDefBonus, equals(0));
      expect(hero.effectiveDef, equals(bareDef));
      hero.equippedArmor = const ItemDefinition(
        id: 'steel_plate',
        name: 'Steel Plate',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: null,
        minLevel: 1,
        price: 150,
        defBonus: 50,
      );
      expect(hero.effectiveArmorDefBonus, equals(60));
      expect(hero.effectiveDef, equals(bareDef + 60));

      // Pioneer Caravan preserves Mastery ranks while resetting gear slots empty.
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.apexSovereignDefeated = true;
      engine.accountMeta.starlightPolish = 9;
      expect(engine.foundNewCharter(<String>[hero.id]), isTrue);
      final HeroEntity pioneer = engine.heroes.first;
      expect(pioneer.equippedWeapon, isNull);
      expect(pioneer.equippedArmor, isNull);
      expect(pioneer.weaponMasteryRank, equals(5));
      expect(pioneer.armorMasteryRank, equals(3));
      expect(engine.starlightPolish, equals(9));
    });

    test('SaveSnapshot schemaVersion 4 round-trips polish & mastery and migrates v3->v4',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.accountMeta.starlightPolish = 14;
      engine.heroes.first
        ..weaponMasteryRank = 4
        ..armorMasteryRank = 2;

      final SaveSnapshot v4 = engine.exportSnapshot(
        saveRevision: 20,
        savedAtUtc: DateTime.utc(2026, 12, 25, 13, 0, 0),
        deviceId: 'dev-v4',
      );
      expect(v4.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));

      final SaveSnapshot? parsed =
          SaveSnapshot.tryFromJsonString(v4.toJsonString(), verifyChecksum: true);
      expect(parsed, isNotNull);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(engine.config, parsed!);
      expect(restored.starlightPolish, equals(14));
      expect(restored.heroes.first.weaponMasteryRank, equals(4));
      expect(restored.heroes.first.armorMasteryRank, equals(2));

      // Verify deterministic v3 -> v4 migration.
      final Map<String, Object?> v3Body = v4.toPayloadWithoutChecksum();
      v3Body['schemaVersion'] = 3;
      final Map<String, Object?> metaMap =
          Map<String, Object?>.from(v3Body['accountMeta']! as Map<Object?, Object?>);
      metaMap.remove('starlightPolish');
      v3Body['accountMeta'] = metaMap;
      final Map<String, Object?> townMap =
          Map<String, Object?>.from(v3Body['town']! as Map<Object?, Object?>);
      final List<Object?> rawHeroes = townMap['heroes']! as List<Object?>;
      townMap['heroes'] = rawHeroes.map((Object? h) {
        final Map<String, Object?> copy =
            Map<String, Object?>.from(h! as Map<Object?, Object?>);
        copy.remove('weaponMasteryRank');
        copy.remove('armorMasteryRank');
        return copy;
      }).toList();
      v3Body['town'] = townMap;
      v3Body['checksum'] = SaveSnapshot.computeEnvelopeChecksum(v3Body);

      final SaveSnapshot? migrated =
          SaveSnapshot.tryFromJsonMap(v3Body, verifyChecksum: true);
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(migrated.accountMeta.starlightPolish, equals(0));
      expect(
        migrated.town.heroes.every(
          (HeroSaveSnapshot h) =>
              h.weaponMasteryRank == 0 && h.armorMasteryRank == 0,
        ),
        isTrue,
      );
    });

    test('Golden Wilds bosses and Ring 2/3 wilds camps always stay far from town gates',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      const List<(int, int)> charterGrids = <(int, int)>[
        (1, 8),
        (2, 12),
        (3, 16),
        (4, 20),
        (5, 24),
      ];
      for (final (int star, int grid) in charterGrids) {
        for (int sample = 0; sample < 10; sample++) {
          final MonsterEntity boss = engine.goldenWilds.spawnSighting(
            charterStarRank: star,
            enemyStatMultiplier: 1.0,
            enemyRewardMultiplier: 1.0,
            world: engine.config.world,
            activeTownGridSize: grid,
            monsters: engine.monsters,
            events: <SimulationEvent>[],
          );
          expect(
            engine.config.world.isInsideTownForGrid(boss.position, grid),
            isFalse,
          );
          for (final CardinalGate gate in CardinalGate.values) {
            final Vector2 gatePos =
                engine.config.world.gatePositionForGrid(gate, grid);
            expect(
              boss.position.distanceTo(gatePos),
              greaterThanOrEqualTo(360.0),
              reason: 'Star $star sample $sample too close to $gate',
            );
          }
        }
      }

      // Verify all 13 Ring 2/3 wilds camps stay well clear (>450px) of all 5★ gates.
      const Set<String> ring23Camps = <String>{
        'camp_golems_e',
        'camp_golems_w',
        'camp_shaman_sw',
        'camp_shaman_se',
        'camp_hydra_s',
        'camp_golems_nw',
        'camp_shaman_ne',
        'camp_hydra_sw',
        'camp_hydra_e',
        'camp_dreadknight_n',
        'camp_dreadknight_w',
        'camp_wyrm_ne',
        'camp_wyrm_se',
      };
      for (final MonsterCampConfig camp in engine.config.monsterCamps) {
        if (!ring23Camps.contains(camp.id)) {
          continue;
        }
        for (final CardinalGate gate in CardinalGate.values) {
          final Vector2 gatePos =
              engine.config.world.gatePositionForGrid(gate, 24);
          expect(
            camp.position.distanceTo(gatePos),
            greaterThan(450.0),
            reason: '${camp.id} too close to 5★ $gate',
          );
        }
      }
    });
  });
}
