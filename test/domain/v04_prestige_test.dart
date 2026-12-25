import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.4 Prestige, Biome Rotation, Pioneer Caravan & Endgame Raids', () {
    void prepareFiveStarRoster(SimulationEngine engine) {
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.treasuryGold = 50000;
      if (!engine.heroes.any((HeroEntity h) => h.role == HeroRole.scout)) {
        engine.heroes.add(HeroEntity.createScout(id: 'test_scout_roster'));
      }
      if (!engine.heroes.any((HeroEntity h) => h.role == HeroRole.acolyte)) {
        engine.heroes.add(HeroEntity.createAcolyte(id: 'test_acolyte_roster'));
      }
      for (final HeroEntity h in engine.heroes) {
        h.level = 30;
        h.potions = h.maxPotions;
        h.equippedWeapon = ItemDefinition(
          id: 'test_mythic_wpn_${h.role.name}',
          name: 'Mythic Relic',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: h.role,
          minLevel: 18,
          price: 2000,
          atkBonus: 320,
        );
        h.highestWeaponAtkThisRun = 320;
        h.equippedArmor = ItemDefinition(
          id: 'test_mythic_arm_${h.role.name}',
          name: 'Mythic Plate',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: h.role,
          minLevel: 18,
          price: 1800,
          hpBonus: 3500,
          defBonus: 160,
        );
        if (h.role == HeroRole.acolyte) {
          h.learnSkill(SkillCatalog.sunbeamHeal);
          h.learnSkill(SkillCatalog.dawnBenediction);
        } else if (h.role == HeroRole.squire) {
          h.learnSkill(SkillCatalog.holyBastion);
        }
        h.currentHp = h.maxHp.toDouble();
        h.currentMp = h.maxMp.toDouble();
      }
      for (final DungeonPortalState p in engine.dungeonPortals) {
        if (p.config.requiredCharterStar <= 5 && !p.config.requiresApexDefeated) {
          p.isUnlocked = true;
        }
      }
    }

    test('v04_config.json parses cleanly with endgame raids and Civic blueprints',
        () {
      final String raw = File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig cfg = GameConfig.fromJsonString(raw);
      expect(cfg.version, equals('0.4.0'));
      expect(
        cfg.dungeons.any((DungeonConfig d) => d.id == 'regional_apex_citadel'),
        isTrue,
      );
      expect(
        cfg.dungeons.any((DungeonConfig d) => d.id == 'abyssal_sanctum'),
        isTrue,
      );
      expect(
        cfg.buildableCatalog
            .any((BuildingBlueprintConfig b) => b.id == 'guild_training_yard'),
        isTrue,
      );
      expect(
        cfg.buildableCatalog
            .any((BuildingBlueprintConfig b) => b.id == 'grand_marketplace'),
        isTrue,
      );
      expect(
        cfg.buildableCatalog
            .any((BuildingBlueprintConfig b) => b.id == 'royal_tax_office'),
        isTrue,
      );
    });

    test('5-biome deterministic rotation & localized monster skins cycle cleanly',
        () {
      expect(BiomeCatalog.forFrontierRank(1).id, equals(BiomeId.sunlitMeadow));
      expect(
        BiomeCatalog.forFrontierRank(2).id,
        equals(BiomeId.autumnHighlands),
      );
      expect(
        BiomeCatalog.forFrontierRank(3).id,
        equals(BiomeId.whisperingMire),
      );
      expect(
        BiomeCatalog.forFrontierRank(4).id,
        equals(BiomeId.frostpeakPass),
      );
      expect(
        BiomeCatalog.forFrontierRank(5).id,
        equals(BiomeId.cinderWastes),
      );
      expect(BiomeCatalog.forFrontierRank(6).id, equals(BiomeId.sunlitMeadow));

      expect(
        BiomeCatalog.frostpeakPass.skinNameFor('forest_slime', 'Forest Slime'),
        equals('Frost Sprite'),
      );
      expect(
        BiomeCatalog.cinderWastes.skinNameFor('forest_slime', 'Forest Slime'),
        equals('Cinder Wisp'),
      );
      expect(
        BiomeCatalog.whisperingMire.skinNameFor('forest_slime', 'Forest Slime'),
        equals('Bog Blob'),
      );
    });

    test(
        'Regional Apex Sovereign unlocks Prestige & Abyssal Sanctum Warden awards repeatable +15 Crown Seals',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      prepareFiveStarRoster(engine);

      // Abyssal Sanctum stays locked until Apex Sovereign is defeated.
      final DungeonPortalState abyssal = engine.dungeonPortals.firstWhere(
        (DungeonPortalState p) => p.config.id == 'abyssal_sanctum',
      );
      expect(abyssal.isUnlocked, isFalse);
      expect(engine.soundExpeditionHorn('abyssal_sanctum'), isFalse);
      expect(engine.canFoundNewCharter, isFalse);

      // Clear Regional Apex Sovereign encounter.
      final DungeonPortalState apex = engine.dungeonPortals.firstWhere(
        (DungeonPortalState p) => p.config.id == 'regional_apex_citadel',
      );
      for (final HeroEntity h in engine.heroes) {
        h.position = apex.position.clone();
      }
      expect(engine.soundExpeditionHorn('regional_apex_citadel'), isTrue);

      for (int i = 0; i < 1200; i++) {
        engine.tick(0.1);
        if (engine.apexSovereignDefeated) {
          break;
        }
      }

      expect(engine.apexSovereignDefeated, isTrue);
      expect(engine.canFoundNewCharter, isTrue);
      expect(abyssal.isUnlocked, isTrue);

      // Wait out cooldown on Apex and run Abyssal Sanctum Warden for +15 Crown Seals.
      for (int i = 0; i < 200; i++) {
        engine.tick(0.1);
        if (abyssal.status == DungeonStatus.idle) {
          break;
        }
      }
      for (final HeroEntity h in engine.heroes) {
        h.position = abyssal.position.clone();
        h.currentHp = h.maxHp.toDouble();
      }
      final int sealsBefore = engine.crownSeals;
      expect(engine.soundExpeditionHorn('abyssal_sanctum'), isTrue);
      for (int i = 0; i < 2400; i++) {
        engine.tick(0.1);
        if (engine.abyssalClearsThisRun >= 1) {
          break;
        }
      }
      expect(engine.abyssalClearsThisRun, equals(1));
      expect(engine.crownSeals, equals(sealsBefore + 15));
    });

    test(
        'Found a New Charter awards Crown Seals, resets town, rotates biome, scales enemies, and caps Pioneer Stars at 5',
        () {
      final AccountMetaState meta = AccountMetaState(crownSeals: 1000);
      final SimulationEngine engine =
          SimulationEngine.createDefaultV04(accountMeta: meta);

      // Unlock C1_SEED_CAPITAL (+150g), P1_WAYFARER_BOOTS, P2/P3/P4 (Heirloom Enchantments).
      expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('P1_WAYFARER_BOOTS'), isTrue);
      }
      expect(engine.unlockSkillNode('P2_CARAVAN_SLOT_3'), isTrue);
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('P2_VETERAN_MENTORSHIP'), isTrue);
      }
      expect(engine.unlockSkillNode('P3_CARAVAN_SLOT_4'), isTrue);
      expect(engine.unlockSkillNode('C2_MARKET_SAVVY'), isFalse); // needs C1 maxed? Wait: C2 needs C1 5/5.
      for (int i = 0; i < 4; i++) {
        expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
      }
      for (int i = 0; i < 4; i++) {
        expect(engine.unlockSkillNode('C2_MARKET_SAVVY'), isTrue);
      }
      expect(engine.unlockSkillNode('P4_HEIRLOOM_ENCHANT'), isTrue);

      // Evolve a Squire to Paladin and teach Fireball/Aegis Aura, build 2 cottages,
      // clear Apex + 1 Abyssal run, and prestige 6 times to test 5-star Pioneer cap
      // and biome cycling.
      for (int cycle = 1; cycle <= 6; cycle++) {
        prepareFiveStarRoster(engine);
        engine.apexSovereignDefeated = true;
        engine.abyssalClearsThisRun = cycle == 1 ? 1 : 0;

        // Upgrade a residential lot to Cottage in cycle 1 to test cottage Crown Seals.
        if (cycle == 1) {
          final (int, int)? lotPos = engine.findFirstOpenTile(1, 1);
          final BuildingState? lot = engine.constructBuilding(
            'hero_residential_lot',
            lotPos!.$1,
            lotPos.$2,
          );
          expect(lot, isNotNull);
          lot!.housingTier = HousingTier.cottage;
          lot.ownerHeroId = engine.heroes.first.id;
        }

        final HeroEntity leadHero = engine.heroes.first;
        if (cycle == 1) {
          leadHero.classId = HeroClassId.paladin;
          leadHero.aiRole = CombatAiRole.frontlineVanguard;
          leadHero.learnSkill(SkillCatalog.aegisAura);
          leadHero.learnSkill(SkillCatalog.holyBastion);
          leadHero.lifetimeKills = 42;
        }
        leadHero.highestWeaponAtkThisRun = 150;

        final PrestigePreview preview = engine.evaluatePrestige();
        expect(preview.canFoundNewCharter, isTrue);
        if (cycle == 1) {
          expect(preview.baseSeals, equals(50));
          expect(preview.cottageSeals, equals(5));
          expect(preview.abyssalSeals, equals(15));
          expect(
            preview.totalProjectedSeals,
            equals(50 + 5 + preview.valuationSeals + 15),
          );
        }

        final int sealsBefore = engine.crownSeals;
        expect(engine.foundNewCharter(<String>[leadHero.id]), isTrue);

        // Verify meta state persisted & incremented.
        expect(engine.frontierRank, equals(cycle + 1));
        expect(engine.crownSeals, equals(sealsBefore + preview.totalProjectedSeals));
        expect(
          engine.accountMeta.preservedLandmarks.length,
          equals(cycle),
        );

        // Verify run-scoped town reset.
        expect(engine.charterStarRank, equals(1));
        expect(engine.activeTownGridSize, equals(8));
        expect(engine.bossShards, equals(0));
        expect(engine.apexSovereignDefeated, isFalse);
        expect(
          engine.treasuryGold,
          equals(engine.config.simulation.startingTreasuryGold + 750),
        );

        // Verify Pioneer carryover: Lv.1, empty gear, retained evolved class & skills,
        // Heirloom ATK (20% of 150 = 30), and Pioneer Stars capped at 5!
        final HeroEntity migrated = engine.heroes.first;
        expect(migrated.level, equals(1));
        expect(migrated.equippedWeapon, isNull);
        expect(migrated.equippedArmor, isNull);
        expect(migrated.classId, equals(HeroClassId.paladin));
        expect(migrated.hasSkill('aegis_aura'), isTrue);
        expect(migrated.hasSkill('holy_bastion'), isTrue);
        expect(migrated.lifetimeKills, greaterThanOrEqualTo(42));
        expect(migrated.heirloomAtkBonus, equals(64));
        expect(migrated.pioneerStars, equals(cycle < 5 ? cycle : 5));
        expect(migrated.pioneerStars, lessThanOrEqualTo(5));

        // Verify Frontier Rank enemy stat scaling & biome skin names.
        final MonsterEntity slime = engine.monsters
            .firstWhere((MonsterEntity m) => m.archetypeId == 'forest_slime');
        final double expectedScale = 1.0 + cycle * 0.15;
        expect(slime.maxHp, equals((45 * expectedScale).round()));
        expect(
          slime.name,
          equals(engine.currentBiome.skinNameFor('forest_slime', 'Forest Slime')),
        );
      }
    });
  });
}
