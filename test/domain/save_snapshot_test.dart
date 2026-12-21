import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('SaveSnapshot & SimulationEngine persistence', () {
    test('Full late-game state round-trips through JSON cleanly', () {
      final GameConfig config = GameConfig.defaultV04();
      final AccountMetaState meta = AccountMetaState(
        frontierRank: 3,
        crownSeals: 420,
        lifetimeCrownSealsEarned: 900,
        lifetimeDungeonsCleared: 12,
        totalAbyssalClears: 2,
        skillTree: RoyalSkillTreeState(
          initialRanks: <String, int>{
            'ROOT_STANDARD': 1,
            'M1_WEAPON_DRILLS': 3,
            'C1_SEED_CAPITAL': 2,
          },
        ),
      );
      meta.unlockedBiomeBadges.add(BiomeId.autumnHighlands);
      meta.preservedLandmarks.add(
        const PreservedCharterLandmark(
          frontierRank: 1,
          biomeId: BiomeId.sunlitMeadow,
          townTitle: 'Royal Charter',
          cottagesBuilt: 10,
          townValuation: 185000,
          crownSealsAwarded: 118,
          pioneerNames: <String>['Gerald', 'Pippa'],
        ),
      );

      final SimulationEngine engine = SimulationEngine.fromConfig(
        config,
        seed: 7,
        accountMeta: meta,
      );
      engine.treasuryGold = 54321;
      engine.bossShards = 19;
      engine.charterStarRank = 4;
      engine.activeTownGridSize = engine.currentCharter.gridSize;
      engine.totalDungeonsCleared = 7;
      engine.apexSovereignDefeated = true;
      engine.abyssalClearsThisRun = 1;
      engine.wellRestedRemainingSec = 240.0;
      engine.elapsedSeconds = 1234.5;
      engine.setTimeScale(2.0);
      engine.unlockedItemIds.add('potion_minor_hp');
      engine.unlockedItemIds.add('wpn_bronze_sword');
      engine.researchedSkillIds.add('aegis_aura');

      final BuildingState inn = engine.buildings['inn_cozy_tavern']!;
      inn.upgradeLevel = 12;

      // Construct a residential lot and assign ownership to hero 0 as a Manor.
      final TownPlot? lotPlot = engine
          .availablePlotsForBlueprint('hero_residential_lot')
          .cast<TownPlot?>()
          .firstOrNull;
      expect(lotPlot, isNotNull);
      final BuildingState? lot =
          engine.constructBuildingOnPlot('hero_residential_lot', lotPlot!.id);
      expect(lot, isNotNull);
      final HeroEntity hero0 = engine.heroes.first;
      lot!
        ..housingTier = HousingTier.manor
        ..ownerHeroId = hero0.id
        ..name = "Gerald's Manor"
        ..upgradeLevel = 3;
      hero0
        ..homeBuildingId = lot.id
        ..housingRecoveryBonus = lot.housingRecoveryBonus
        ..level = 15
        ..xp = 222
        ..pocketGold = 800
        ..potions = 2
        ..pioneerStars = 2
        ..lifetimeKills = 77
        ..heirloomAtkBonus = 6
        ..highestWeaponAtkThisRun = 30
        ..classId = HeroClassId.paladin
        ..aiRole = CombatAiRole.frontlineVanguard
        ..careerGoalClassId = HeroClassId.templarVanguard;

      final ItemDefinition? sword = config.items
          .where((ItemDefinition i) => i.id == 'wpn_bronze_sword')
          .firstOrNull;
      if (sword != null) {
        hero0.equippedWeapon = sword;
      }
      final SkillDefinition? aegis = config.skills
          .where((SkillDefinition s) => s.id == 'aegis_aura')
          .firstOrNull;
      if (aegis != null) {
        hero0.learnSkill(aegis);
      }

      // Put one dungeon portal on cooldown with prior clears.
      engine.dungeonPortals.first
        ..clearCount = 3
        ..status = DungeonStatus.cooldown
        ..timerSec = 9.5;

      final DateTime savedAt = DateTime.utc(2026, 12, 20, 21, 0, 0);
      final SaveSnapshot exported = engine.exportSnapshot(
        saveRevision: 42,
        savedAtUtc: savedAt,
        deviceId: 'test-device-1',
        preferences: const SavePreferencesSnapshot(
          isBgmMuted: true,
          isSfxMuted: true,
        ),
        pendingCloudSync: true,
      );

      final String jsonString = exported.toJsonString();
      final SaveSnapshot? decoded =
          SaveSnapshot.tryFromJsonString(jsonString, verifyChecksum: true);
      expect(decoded, isNotNull);
      expect(decoded!.saveRevision, 42);
      expect(decoded.savedAtUtc, savedAt);
      expect(decoded.deviceId, 'test-device-1');
      expect(decoded.pendingCloudSync, isTrue);
      expect(decoded.preferences.isBgmMuted, isTrue);
      expect(decoded.preferences.isSfxMuted, isTrue);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(config, decoded, seed: 99);

      expect(restored.frontierRank, 3);
      expect(restored.crownSeals, 420);
      expect(restored.accountMeta.lifetimeCrownSealsEarned, 900);
      expect(restored.accountMeta.lifetimeDungeonsCleared, 12);
      expect(restored.accountMeta.totalAbyssalClears, 2);
      expect(restored.skillTree.rankOf('M1_WEAPON_DRILLS'), 3);
      expect(restored.skillTree.rankOf('C1_SEED_CAPITAL'), 2);
      expect(restored.accountMeta.preservedLandmarks, hasLength(1));
      expect(
        restored.accountMeta.unlockedBiomeBadges,
        contains(BiomeId.autumnHighlands),
      );
      expect(restored.treasuryGold, engine.treasuryGold);
      expect(restored.bossShards, 19);
      expect(restored.charterStarRank, 4);
      expect(restored.activeTownGridSize, 20);
      expect(restored.totalDungeonsCleared, 7);
      expect(restored.apexSovereignDefeated, isTrue);
      expect(restored.abyssalClearsThisRun, 1);
      expect(restored.wellRestedRemainingSec, closeTo(240.0, 1e-6));
      expect(restored.elapsedSeconds, closeTo(1234.5, 1e-6));
      expect(restored.timeScale, 2.0);
      expect(restored.unlockedItemIds, contains('wpn_bronze_sword'));
      expect(restored.researchedSkillIds, contains('aegis_aura'));
      expect(restored.buildings['inn_cozy_tavern']?.upgradeLevel, 12);

      final BuildingState? restoredLot = restored.buildings[lot.id];
      expect(restoredLot, isNotNull);
      expect(restoredLot!.housingTier, HousingTier.manor);
      expect(restoredLot.ownerHeroId, hero0.id);
      expect(restoredLot.name, "Gerald's Manor");
      expect(restoredLot.upgradeLevel, 3);

      final HeroEntity restoredHero =
          restored.heroes.firstWhere((HeroEntity h) => h.id == hero0.id);
      expect(restoredHero.level, 15);
      expect(restoredHero.xp, 222);
      expect(restoredHero.pocketGold, 800);
      expect(restoredHero.potions, 2);
      expect(restoredHero.pioneerStars, 2);
      expect(restoredHero.lifetimeKills, 77);
      expect(restoredHero.heirloomAtkBonus, 6);
      expect(restoredHero.highestWeaponAtkThisRun, 30);
      expect(restoredHero.classId, HeroClassId.paladin);
      expect(restoredHero.careerGoalClassId, HeroClassId.templarVanguard);
      expect(restoredHero.equippedWeapon?.id, 'wpn_bronze_sword');
      expect(restoredHero.hasSkill('aegis_aura'), isTrue);
      expect(restoredHero.homeBuildingId, lot.id);
      expect(restoredHero.insideBuildingId, lot.id);
      expect(restoredHero.state, HeroState.restAtInn);

      expect(restored.dungeonPortals.first.clearCount, 3);
      expect(restored.dungeonPortals.first.status, DungeonStatus.cooldown);
      expect(restored.dungeonPortals.first.timerSec, closeTo(9.5, 1e-6));
    });

    test('Mid-dungeon export refunds incentive gold without mutating live state', () {
      final GameConfig config = GameConfig.defaultV04();
      final SimulationEngine engine = SimulationEngine.fromConfig(config);
      engine.treasuryGold = 500;
      final DungeonPortalState portal = engine.dungeonPortals.first;
      portal
        ..status = DungeonStatus.inProgress
        ..bonusIncentiveGold = 150;
      engine.heroes.first
        ..state = HeroState.dungeonCombat
        ..activeDungeonId = portal.config.id;

      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 1,
        savedAtUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
        deviceId: 'dev',
      );

      // Live engine remains untouched.
      expect(engine.treasuryGold, 500);
      expect(portal.status, DungeonStatus.inProgress);
      expect(engine.heroes.first.state, HeroState.dungeonCombat);

      // Restored engine refunds bonus gold and cleanly resets portal & hero.
      final SimulationEngine restored = SimulationEngine.fromSnapshot(config, snap);
      expect(restored.treasuryGold, 650);
      expect(restored.dungeonPortals.first.status, DungeonStatus.idle);
      expect(restored.dungeonPortals.first.bonusIncentiveGold, 0);
      expect(restored.heroes.first.state, HeroState.restAtInn);
      expect(restored.heroes.first.activeDungeonId, isNull);
    });

    test('Knocked-out hero keeps recovery nap and resolves on offline catch-up', () {
      final GameConfig config = GameConfig.defaultV04();
      final SimulationEngine engine = SimulationEngine.fromConfig(config);
      final HeroEntity squire = engine.heroes.first;
      squire.level = 5;
      squire.applyDamage(99999);
      expect(squire.state, HeroState.knockedOut);

      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 1,
        savedAtUtc: DateTime.utc(2026, 12, 20, 12, 0, 0),
        deviceId: 'dev',
      );
      final SimulationEngine restored = SimulationEngine.fromSnapshot(config, snap);
      final HeroEntity restoredSquire = restored.heroes.first;
      expect(restoredSquire.recoveryNapRemaining, greaterThan(0.0));
      expect(restoredSquire.needsHotCocoaFee, isTrue);

      final OfflineCatchUpReport report =
          restored.applyOfflineAbsence(const Duration(minutes: 45));
      expect(report.wellRestedActivated, isTrue);
      expect(report.napsCompleted, 1);
      expect(restoredSquire.recoveryNapRemaining, 0.0);
      expect(restoredSquire.currentHp, restoredSquire.maxHp.toDouble());
      expect(restored.isWellRested, isTrue);
    });

    test('Clamps tampered values and drops unknown IDs safely', () {
      final GameConfig config = GameConfig.defaultV04();
      final SimulationEngine engine = SimulationEngine.fromConfig(config);
      final Map<String, Object?> jsonMap = engine
          .exportSnapshot(
            saveRevision: -5,
            savedAtUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
            deviceId: 'dev',
          )
          .toJson();

      final Map<String, Object?> meta =
          jsonMap['accountMeta']! as Map<String, Object?>;
      meta['crownSeals'] = -999;
      meta['frontierRank'] = 0;
      meta['skillTreeRanks'] = <String, Object?>{
        'UNKNOWN_NODE': 5,
        'M1_WEAPON_DRILLS': 99,
      };

      final Map<String, Object?> town =
          jsonMap['town']! as Map<String, Object?>;
      town['treasuryGold'] = -1000;
      town['bossShards'] = -5;
      town['charterStarRank'] = 99;
      town['unlockedItemIds'] = <String>['ghost_sword', 'potion_minor_hp'];
      town['researchedSkillIds'] = <String>['fake_spell', 'aegis_aura'];
      final List<Object?> heroes = town['heroes']! as List<Object?>;
      final Map<String, Object?> firstHero =
          heroes.first! as Map<String, Object?>;
      firstHero['pioneerStars'] = 42;
      firstHero['pocketGold'] = -50;
      firstHero['level'] = 0;
      firstHero['equippedWeaponId'] = 'missing_weapon';
      firstHero['learnedSkillIds'] = <String>['missing_skill', 'aegis_aura'];

      final String rawTampered = jsonEncode(jsonMap);
      // Integrity verification MUST reject tampered payload.
      expect(
        SaveSnapshot.tryFromJsonString(rawTampered, verifyChecksum: true),
        isNull,
      );

      // Even with checksum bypassed, clamping & unknown-ID filtering preserve invariants.
      final SaveSnapshot? clamped =
          SaveSnapshot.tryFromJsonString(rawTampered, verifyChecksum: false);
      expect(clamped, isNotNull);
      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(config, clamped!);
      expect(restored.treasuryGold, 0);
      expect(restored.bossShards, 0);
      expect(restored.crownSeals, 0);
      expect(restored.frontierRank, 1);
      expect(restored.charterStarRank, 5);
      expect(restored.skillTree.rankOf('UNKNOWN_NODE'), 0);
      expect(restored.skillTree.rankOf('M1_WEAPON_DRILLS'), 3);
      expect(restored.unlockedItemIds, <String>{'potion_minor_hp'});
      expect(restored.researchedSkillIds, <String>{'aegis_aura'});
      expect(restored.heroes.first.pioneerStars, 5);
      expect(restored.heroes.first.pocketGold, 0);
      expect(restored.heroes.first.level, 1);
      expect(restored.heroes.first.equippedWeapon, isNull);
    });

    test('Canonical checksum is invariant to JSON key order', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final Map<String, Object?> original = engine
          .exportSnapshot(
            saveRevision: 3,
            savedAtUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
            deviceId: 'dev',
          )
          .toJson();

      final Map<String, Object?> reversed = <String, Object?>{};
      for (final String key in original.keys.toList().reversed) {
        reversed[key] = original[key];
      }

      final SaveSnapshot? parsed = SaveSnapshot.tryFromJsonString(
        jsonEncode(reversed),
        verifyChecksum: true,
      );
      expect(parsed, isNotNull);
      expect(parsed!.saveRevision, 3);
    });

    test('Rejects oversized payloads and unsupported future schema versions', () {
      final String huge = '{"pad":"${'a' * (SaveSnapshot.maxPayloadBytes + 10)}"}';
      expect(SaveSnapshot.tryFromJsonString(huge), isNull);

      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final Map<String, Object?> future = engine
          .exportSnapshot(
            saveRevision: 1,
            savedAtUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
            deviceId: 'dev',
          )
          .toJson();
      future['schemaVersion'] = SaveSnapshot.currentSchemaVersion + 1;
      expect(
        SaveSnapshot.tryFromJsonString(jsonEncode(future), verifyChecksum: false),
        isNull,
      );
    });
  });
}
