import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.6 Tavern Recruitment Board & Hero Rarity', () {
    test('v04_config.json parses 2 starters and tavernRecruitment tuning cleanly',
        () {
      final String raw = File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig cfg = GameConfig.fromJsonString(raw);

      expect(cfg.startingHeroes.length, equals(2));
      expect(cfg.startingHeroes[0].heroClass, equals(HeroRole.squire));
      expect(cfg.startingHeroes[1].heroClass, equals(HeroRole.apprentice));
      expect(cfg.tavernRecruitment.visitorSlots, equals(3));
      expect(cfg.tavernRecruitment.maxPinnedVisitors, equals(1));
      expect(cfg.tavernRecruitment.rotationMinSec, equals(45.0));
      expect(cfg.tavernRecruitment.rotationMaxSec, equals(60.0));
      expect(cfg.tavernRecruitment.baseHireCost, equals(50));
      expect(cfg.tavernRecruitment.baseRefreshCost, equals(25));
      expect(cfg.tavernRecruitment.refreshCostMultiplier, equals(1.5));
      expect(
        cfg.tavernRecruitment.tierConfig(HeroRarity.legendary).bonusStartingLevels,
        equals(1),
      );
      expect(
        cfg.tavernRecruitment.oddsForCharter(1)[HeroRarity.legendary],
        equals(0.0),
      );
      expect(
        cfg.tavernRecruitment.oddsForCharter(5)[HeroRarity.legendary],
        closeTo(0.04, 1e-6),
      );
      expect(
        cfg.tavernRecruitment.oddsForCharter(5)[HeroRarity.mythic],
        closeTo(0.005, 1e-6),
      );
    });

    test('Fresh v0.4 engine starts with 2 heroes, 2 open slots, and 3 visitors',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      expect(engine.heroes.length, equals(2));
      expect(engine.currentCharter.populationCap, equals(4));
      expect(engine.tavernRecruitment.visitors.length, equals(3));
      expect(engine.treasuryGold, greaterThanOrEqualTo(250));
    });

    test('GDD §11.6 hiring cost table scales with roster size and rarity', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final TavernRecruitmentSystem tr = engine.tavernRecruitment;

      // Roster 2 (3rd slot) — v0.7 GDD §11.6 multipliers (Epic 3.0x, Legendary 5.5x, Mythic 9.0x)
      expect(tr.computeHireCost(rarity: HeroRarity.common, currentRosterCount: 2), 50);
      expect(tr.computeHireCost(rarity: HeroRarity.rare, currentRosterCount: 2), 80);
      expect(tr.computeHireCost(rarity: HeroRarity.epic, currentRosterCount: 2), 150);
      expect(
        tr.computeHireCost(rarity: HeroRarity.legendary, currentRosterCount: 2),
        275,
      );
      expect(
        tr.computeHireCost(rarity: HeroRarity.mythic, currentRosterCount: 2),
        450,
      );

      // Roster 4 (5th slot)
      expect(tr.computeHireCost(rarity: HeroRarity.common, currentRosterCount: 4), 65);
      expect(tr.computeHireCost(rarity: HeroRarity.rare, currentRosterCount: 4), 104);
      expect(tr.computeHireCost(rarity: HeroRarity.epic, currentRosterCount: 4), 195);
      expect(
        tr.computeHireCost(rarity: HeroRarity.legendary, currentRosterCount: 4),
        358,
      );
      expect(
        tr.computeHireCost(rarity: HeroRarity.mythic, currentRosterCount: 4),
        585,
      );

      // Roster 8 (9th slot)
      expect(tr.computeHireCost(rarity: HeroRarity.common, currentRosterCount: 8), 95);
      expect(tr.computeHireCost(rarity: HeroRarity.rare, currentRosterCount: 8), 152);
      expect(tr.computeHireCost(rarity: HeroRarity.epic, currentRosterCount: 8), 285);
      expect(
        tr.computeHireCost(rarity: HeroRarity.legendary, currentRosterCount: 8),
        523,
      );
      expect(
        tr.computeHireCost(rarity: HeroRarity.mythic, currentRosterCount: 8),
        855,
      );

      // Roster 12 (13th slot)
      expect(tr.computeHireCost(rarity: HeroRarity.common, currentRosterCount: 12), 125);
      expect(tr.computeHireCost(rarity: HeroRarity.rare, currentRosterCount: 12), 200);
      expect(tr.computeHireCost(rarity: HeroRarity.epic, currentRosterCount: 12), 375);
      expect(
        tr.computeHireCost(rarity: HeroRarity.legendary, currentRosterCount: 12),
        688,
      );
      expect(
        tr.computeHireCost(rarity: HeroRarity.mythic, currentRosterCount: 12),
        1125,
      );

      // Roster 16 (17th slot)
      expect(tr.computeHireCost(rarity: HeroRarity.common, currentRosterCount: 16), 155);
      expect(tr.computeHireCost(rarity: HeroRarity.rare, currentRosterCount: 16), 248);
      expect(tr.computeHireCost(rarity: HeroRarity.epic, currentRosterCount: 16), 465);
      expect(
        tr.computeHireCost(rarity: HeroRarity.legendary, currentRosterCount: 16),
        853,
      );
      expect(
        tr.computeHireCost(rarity: HeroRarity.mythic, currentRosterCount: 16),
        1395,
      );
    });

    test('Rarity stat, XP, rent multipliers and Legendary +1 starting level', () {
      final HeroEntity common = HeroEntity.createSquire(id: 'c');
      final HeroEntity rare = HeroEntity(
        id: 'r',
        name: 'Rare Squire',
        role: HeroRole.squire,
        aiRole: CombatAiRole.frontlineVanguard,
        trait: PersonalityTrait.overconfident,
        level: 1,
        baseHp: 120,
        baseMp: 30,
        baseAtk: 12,
        baseDef: 5,
        moveSpeed: 85.0,
        attackRange: 48.0,
        kiteMinDistance: 0.0,
        attackInterval: 1.2,
        potionHpThreshold: 0.4,
        fleeHpThreshold: 0.2,
        maxPotions: 2,
        pocketGold: 45,
        position: Vector2.zero(),
        rarity: HeroRarity.rare,
      );
      final HeroEntity legendary = HeroEntity(
        id: 'l',
        name: 'Sir Alden, Light of the Frontier',
        role: HeroRole.squire,
        aiRole: CombatAiRole.frontlineVanguard,
        trait: PersonalityTrait.overconfident,
        level: 1,
        baseHp: 120,
        baseMp: 30,
        baseAtk: 12,
        baseDef: 5,
        moveSpeed: 85.0,
        attackRange: 48.0,
        kiteMinDistance: 0.0,
        attackInterval: 1.2,
        potionHpThreshold: 0.4,
        fleeHpThreshold: 0.2,
        maxPotions: 2,
        pocketGold: 45,
        position: Vector2.zero(),
        rarity: HeroRarity.legendary,
      );

      expect(rare.maxHp, equals((120 * 1.08).round()));
      expect(legendary.maxHp, equals((120 * 1.25).round()));
      expect(legendary.maxMp, equals((30 * 1.25).round()));
      expect(legendary.effectiveAtk, equals((12 * 1.25).round()));
      expect(legendary.effectiveDef, equals((5 * 1.25).round()));
      expect(common.effectiveXpMultiplier, closeTo(1.0, 1e-6));
      expect(rare.effectiveXpMultiplier, closeTo(1.05, 1e-6));
      expect(legendary.effectiveXpMultiplier, closeTo(1.15, 1e-6));
      expect(legendary.effectiveRentBonus, closeTo(0.15, 1e-6));

      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final TavernVisitor legVisitor = TavernVisitor(
        id: 'v_leg',
        name: 'Lady Mira, Dawn Legend',
        role: HeroRole.apprentice,
        trait: PersonalityTrait.foodie,
        rarity: HeroRarity.legendary,
      );
      expect(engine.startingLevelForVisitor(legVisitor), equals(2));

      // 3★ + Guild Training Yard raises base to Lv.5 -> Legendary arrives at Lv.6.
      engine.charterStarRank = 3;
      engine.activeTownGridSize = 16;
      engine.treasuryGold = 5000;
      engine.accountMeta.crownSeals = 1000;
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
      }
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('C2_DRILL_SERGEANT'), isTrue);
      }
      expect(engine.unlockSkillNode('C3_TRAINING_YARD'), isTrue);
      final (int, int)? slot = engine.findFirstOpenTile(3, 3);
      expect(slot, isNotNull);
      expect(
        engine.constructBuilding('guild_training_yard', slot!.$1, slot.$2),
        isNotNull,
      );
      expect(engine.startingLevelForVisitor(legVisitor), equals(6));
    });

    test('Guild Hall pool gating and duplicate-class avoidance when 3+ built',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      // Only Warrior's Hall (squire) and Mage's Tower (apprentice) exist at start.
      final List<HeroRole> initialRoles =
          engine.tavernRecruitment.eligibleRoles(
        engine.buildings,
        engine.config.classes,
      );
      expect(initialRoles, equals(<HeroRole>[HeroRole.squire, HeroRole.apprentice]));
      for (final TavernVisitor v in engine.tavernRecruitment.visitors) {
        expect(initialRoles, contains(v.role));
      }

      // Build Scout's Lodge and Acolyte's Chapel -> 4 Guild Halls available.
      engine.treasuryGold = 2000;
      final (int, int)? slot1 = engine.findFirstOpenTile(2, 2);
      expect(engine.constructBuilding('scouts_lodge', slot1!.$1, slot1.$2), isNotNull);
      final (int, int)? slot2 = engine.findFirstOpenTile(2, 2);
      expect(
        engine.constructBuilding('acolytes_chapel', slot2!.$1, slot2.$2),
        isNotNull,
      );
      expect(engine.refreshTavernVisitors(), isTrue);

      final Set<HeroRole> batchRoles = engine.tavernRecruitment.visitors
          .map((TavernVisitor v) => v.role)
          .toSet();
      expect(batchRoles.length, equals(engine.tavernRecruitment.visitors.length));
    });

    test('Manual refresh escalates 1.5x, pin survives refreshes, rotation resets cost',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 1000;
      final TavernRecruitmentSystem tr = engine.tavernRecruitment;

      expect(tr.nextManualRefreshCost, equals(25));
      final TavernVisitor pinned = tr.visitors.first;
      expect(engine.togglePinTavernVisitor(pinned.id), isTrue);
      expect(pinned.isPinned, isTrue);

      // Pinning a second visitor replaces the first (1-slot pin cap).
      final TavernVisitor second = tr.visitors[1];
      expect(engine.togglePinTavernVisitor(second.id), isTrue);
      expect(pinned.isPinned, isFalse);
      expect(second.isPinned, isTrue);

      // Manual refresh 1: 25g -> next 38g.
      expect(engine.refreshTavernVisitors(), isTrue);
      expect(engine.treasuryGold, equals(975));
      expect(tr.nextManualRefreshCost, equals(38));
      expect(tr.visitors.any((TavernVisitor v) => v.id == second.id), isTrue);

      // Manual refresh 2: 38g -> next 56g.
      expect(engine.refreshTavernVisitors(), isTrue);
      expect(engine.treasuryGold, equals(937));
      expect(tr.nextManualRefreshCost, equals(56));
      expect(tr.visitors.any((TavernVisitor v) => v.id == second.id), isTrue);

      // Advance past natural rotation -> manualRefreshCount resets & pin stays!
      tr.tick(
        dt: 65.0,
        charterStarRank: engine.charterStarRank,
        buildings: engine.buildings,
        classes: engine.config.classes,
      );
      expect(tr.manualRefreshCount, equals(0));
      expect(tr.nextManualRefreshCost, equals(25));
      expect(tr.visitors.any((TavernVisitor v) => v.id == second.id), isTrue);
    });

    test('Hiring enforces gold & pop cap; retirement frees slot, home, aggro & cart',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 5000;

      // Hire up to pop cap (4).
      final String v1 = engine.tavernRecruitment.visitors[0].id;
      final String v2 = engine.tavernRecruitment.visitors[1].id;
      final String v3 = engine.tavernRecruitment.visitors[2].id;
      final int cost1 =
          engine.hireCostForVisitor(engine.tavernRecruitment.findById(v1)!);
      final int goldBefore = engine.treasuryGold;
      final HeroEntity? hired1 = engine.hireTavernVisitor(v1);
      expect(hired1, isNotNull);
      expect(engine.treasuryGold, equals(goldBefore - cost1));
      expect(engine.heroes.length, equals(3));

      expect(engine.hireTavernVisitor(v2), isNotNull);
      expect(engine.heroes.length, equals(4));

      // Pop cap reached -> hiring blocked.
      expect(engine.hireTavernVisitor(v3), isNull);

      // Low gold blocks hiring after freeing a slot.
      engine.treasuryGold = 0;
      expect(engine.retireHero(hired1!.id), isTrue);
      expect(engine.heroes.length, equals(3));
      expect(engine.hireTavernVisitor(v3), isNull);

      // Assign cottage, monster aggro, and rescue cart target to a hero, then retire.
      engine.charterStarRank = 2;
      engine.activeTownGridSize = 12;
      engine.treasuryGold = 1000;
      final (int, int)? lotTile = engine.findFirstOpenTile(1, 1);
      final BuildingState? lot = engine.constructBuilding(
        'hero_residential_lot',
        lotTile!.$1,
        lotTile.$2,
      );
      expect(lot, isNotNull);
      final HeroEntity victim = engine.heroes.last;
      lot!
        ..housingTier = HousingTier.cottage
        ..ownerHeroId = victim.id
        ..name = 'Home';
      victim.homeBuildingId = lot.id;
      engine.monsters.first.targetHeroId = victim.id;
      engine.rescueCart
        ..state = RescueCartState.dispatchedToHero
        ..targetHeroId = victim.id
        ..queue.add(victim.id);

      expect(engine.retireHero(victim.id), isTrue);
      expect(lot.housingTier, equals(HousingTier.emptyLot));
      expect(lot.ownerHeroId, isNull);
      expect(engine.monsters.first.targetHeroId, isNull);
      expect(engine.rescueCart.targetHeroId, isNull);
      expect(engine.rescueCart.queue, isEmpty);

      // Cannot retire last hero or hero on active Dungeon raid.
      while (engine.heroes.length > 1) {
        expect(engine.retireHero(engine.heroes.last.id), isTrue);
      }
      expect(engine.canRetireHero(engine.heroes.first.id), isFalse);
      expect(engine.retireBlockedReason(engine.heroes.first.id), 'Last hero in town');
      expect(engine.retireHero(engine.heroes.first.id), isFalse);

      engine.treasuryGold = 1000;
      engine.tavernRecruitment.rollInitialVisitors(
        charterStarRank: engine.charterStarRank,
        buildings: engine.buildings,
        classes: engine.config.classes,
      );
      final HeroEntity? raider =
          engine.hireTavernVisitor(engine.tavernRecruitment.visitors.first.id);
      expect(raider, isNotNull);
      raider!
        ..activeDungeonId = 'forest_den'
        ..state = HeroState.dungeonCombat;
      expect(engine.canRetireHero(raider.id), isFalse);
      expect(engine.retireBlockedReason(raider.id), 'On a Dungeon raid');
      expect(engine.retireHero(raider.id), isFalse);
    });

    test('Pioneer Caravan retains rarity and pads starters only if < 2 Pioneers',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.apexSovereignDefeated = true;

      // Inject an Epic hero and migrate only that 1 Pioneer.
      final HeroEntity epic = HeroEntity(
        id: 'hero_epic',
        name: 'Lyra the Dawnseeker',
        role: HeroRole.apprentice,
        aiRole: CombatAiRole.backlineStriker,
        trait: PersonalityTrait.dramaQueen,
        level: 20,
        baseHp: 75,
        baseMp: 60,
        baseAtk: 15,
        baseDef: 2,
        moveSpeed: 80.0,
        attackRange: 192.0,
        kiteMinDistance: 72.0,
        attackInterval: 1.4,
        potionHpThreshold: 0.5,
        fleeHpThreshold: 0.3,
        maxPotions: 2,
        pocketGold: 100,
        position: Vector2.zero(),
        rarity: HeroRarity.epic,
      );
      engine.heroes.add(epic);

      expect(engine.foundNewCharter(<String>[epic.id]), isTrue);
      // 1 Pioneer + 1 padded starter = 2 active heroes.
      expect(engine.heroes.length, equals(2));
      expect(engine.heroes.first.rarity, equals(HeroRarity.epic));
      expect(engine.heroes.first.isPioneer, isTrue);
      expect(engine.heroes.first.rarityStatMultiplier, closeTo(1.16, 1e-6));
      expect(engine.tavernRecruitment.visitors.length, equals(3));
    });

    test('SaveSnapshot schemaVersion 2 round-trips rarity & pinned visitor, and migrates v1',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity epicHero = HeroEntity(
        id: 'hero_epic_save',
        name: 'Garrick of Highspire',
        role: HeroRole.squire,
        aiRole: CombatAiRole.frontlineVanguard,
        trait: PersonalityTrait.overconfident,
        level: 4,
        baseHp: 120,
        baseMp: 30,
        baseAtk: 12,
        baseDef: 5,
        moveSpeed: 85.0,
        attackRange: 48.0,
        kiteMinDistance: 0.0,
        attackInterval: 1.2,
        potionHpThreshold: 0.4,
        fleeHpThreshold: 0.2,
        maxPotions: 2,
        pocketGold: 60,
        position: Vector2.zero(),
        rarity: HeroRarity.epic,
      );
      engine.heroes.add(epicHero);
      final TavernVisitor pinnedVisitor = engine.tavernRecruitment.visitors.first;
      expect(engine.togglePinTavernVisitor(pinnedVisitor.id), isTrue);
      engine.treasuryGold = 500;
      expect(engine.refreshTavernVisitors(), isTrue);

      final SaveSnapshot v2 = engine.exportSnapshot(
        saveRevision: 7,
        savedAtUtc: DateTime.utc(2026, 12, 24, 18, 0, 0),
        deviceId: 'dev-v2',
      );
      expect(v2.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      final SaveSnapshot? parsedV2 =
          SaveSnapshot.tryFromJsonString(v2.toJsonString(), verifyChecksum: true);
      expect(parsedV2, isNotNull);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(engine.config, parsedV2!);
      final HeroEntity restoredEpic =
          restored.heroes.firstWhere((HeroEntity h) => h.id == 'hero_epic_save');
      expect(restoredEpic.rarity, equals(HeroRarity.epic));
      expect(restored.tavernRecruitment.manualRefreshCount, equals(1));
      expect(
        restored.tavernRecruitment.visitors.any(
          (TavernVisitor v) => v.id == pinnedVisitor.id && v.isPinned,
        ),
        isTrue,
      );

      // Build a checksum-verified legacy schemaVersion 1 payload (no rarity, no tavern).
      final Map<String, Object?> v1Body = v2.toPayloadWithoutChecksum();
      v1Body['schemaVersion'] = 1;
      final Map<String, Object?> townMap =
          Map<String, Object?>.from(v1Body['town']! as Map<Object?, Object?>);
      townMap.remove('tavern');
      final List<Object?> rawHeroes = townMap['heroes']! as List<Object?>;
      townMap['heroes'] = rawHeroes.map((Object? h) {
        final Map<String, Object?> copy =
            Map<String, Object?>.from(h! as Map<Object?, Object?>);
        copy.remove('rarity');
        return copy;
      }).toList();
      v1Body['town'] = townMap;
      v1Body['checksum'] = SaveSnapshot.computeEnvelopeChecksum(v1Body);

      final SaveSnapshot? migrated =
          SaveSnapshot.tryFromJsonMap(v1Body, verifyChecksum: true);
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(
        migrated.town.heroes.every((HeroSaveSnapshot h) => h.rarity == HeroRarity.common),
        isTrue,
      );
      expect(migrated.town.tavern, isNull);

      final SimulationEngine migratedEngine =
          SimulationEngine.fromSnapshot(engine.config, migrated);
      expect(migratedEngine.tavernRecruitment.visitors.length, equals(3));
    });
  });
}
