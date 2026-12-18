import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('Simulate 10-Minute Economy Run: Verify progression and zero deadlocks',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    expect(engine.unlockItem('potion_minor_hp'), isTrue);
    expect(engine.unlockItem('wpn_bronze_sword'), isTrue);
    expect(engine.unlockItem('wpn_oak_staff'), isTrue);
    final int treasuryAfterUnlocks = engine.treasuryGold;
    const double dt = 0.1;
    const int totalSteps = (10 * 60) ~/ dt; // 6000 ticks

    for (int i = 0; i < totalSteps; i++) {
      engine.tick(dt);
      // Validate gold balances never turn negative.
      expect(engine.treasuryGold >= 0, isTrue);
      for (final HeroEntity hero in engine.heroes) {
        expect(hero.pocketGold >= 0, isTrue);
        expect(hero.currentHp >= 0, isTrue);
      }
    }

    // After 10 minutes, heroes must have earned gold and leveled up.
    expect(engine.heroes.any((HeroEntity h) => h.level > 1), isTrue);
    expect(engine.treasuryGold > treasuryAfterUnlocks, isTrue); // Town gathered sales taxes
  });

  test('GameConfig.fromJsonString parses v01_config.json and clamps bad bounds',
      () {
    final String rawJson =
        File('assets/data/v01_config.json').readAsStringSync();
    final GameConfig config = GameConfig.fromJsonString(rawJson);

    expect(config.version, equals('0.1.0'));
    expect(config.simulation.startingTreasuryGold, equals(250));
    expect(config.simulation.baseSalesTaxCut, equals(0.25));
    expect(config.buildings.length, equals(5));
    expect(config.startingHeroes.length, equals(4));
    expect(config.items.length, equals(7));
    expect(config.skills.length, equals(3));
    expect(config.monsters.length, equals(3));
    expect(config.monsterCamps.length, equals(4));

    // Malformed JSON throws FormatException.
    expect(
      () => GameConfig.fromJsonString('[]'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => GameConfig.fromJsonString('{"version": ""}'),
      throwsA(isA<FormatException>()),
    );

    // Out-of-bounds numeric values are clamped safely.
    final String clampedRaw = rawJson
        .replaceFirst('"startingTreasuryGold": 250', '"startingTreasuryGold": -99')
        .replaceFirst('"baseSalesTaxCut": 0.25', '"baseSalesTaxCut": 5.0');
    final GameConfig clamped = GameConfig.fromJsonString(clampedRaw);
    expect(clamped.simulation.startingTreasuryGold, equals(0));
    expect(clamped.simulation.baseSalesTaxCut, equals(0.9));
  });

  test('Building micro-upgrades scale 1.12x and Master Anvil boosts tax cut',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final BuildingState smithy = engine.buildings['weapon_smithy']!;

    expect(smithy.upgradeLevel, equals(0));
    expect(smithy.nextUpgradeCost, equals(50));
    expect(
      engine.economy.effectiveSalesTaxCut(smithy),
      closeTo(0.25, 1e-6),
    );

    expect(engine.upgradeBuilding('weapon_smithy'), isTrue);
    expect(smithy.upgradeLevel, equals(1));
    expect(engine.treasuryGold, equals(200));
    // 50 * 1.12 = 56
    expect(smithy.nextUpgradeCost, equals(56));
    expect(
      engine.economy.effectiveSalesTaxCut(smithy),
      closeTo(0.255, 1e-6),
    );

    expect(engine.upgradeBuilding('weapon_smithy'), isTrue);
    expect(smithy.upgradeLevel, equals(2));
    // 50 * 1.12^2 = 62.72 -> 63
    expect(smithy.nextUpgradeCost, equals(63));
  });

  test('Guild Hall research unlocks hero skill purchase and Priority Bounty pays +25g',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.grantXp(100); // Level 2 so Aegis Aura is eligible.
    squire.pocketGold = 80;

    // Research Aegis Aura (80g Treasury cost).
    expect(engine.researchSkill('aegis_aura'), isTrue);
    expect(engine.treasuryGold, equals(170));

    final int treasuryBeforeHeroBuy = engine.treasuryGold;
    final bool learned = engine.economy.buySkill(
      hero: squire,
      skill: SkillCatalog.aegisAura,
      researchedSkillIds: engine.researchedSkillIds,
      smithy: engine.buildings['weapon_smithy'],
      getTreasury: () => engine.treasuryGold,
      setTreasury: (int val) => engine.treasuryGold = val,
    );
    expect(learned, isTrue);
    expect(squire.hasSkill('aegis_aura'), isTrue);
    expect(squire.pocketGold, equals(30)); // 80 - 50
    // 25% of 50g = 12g tax yield.
    expect(engine.treasuryGold, equals(treasuryBeforeHeroBuy + 12));

    // Priority Bounty Flag: 25g Treasury cost, +25g bonus when hero defeats target.
    final MonsterEntity slime = engine.monsters.firstWhere(
      (MonsterEntity m) => m.archetypeId == 'forest_slime',
    );
    final int treasuryBeforeBounty = engine.treasuryGold;
    expect(engine.placeBountyFlag(slime.id), isTrue);
    expect(slime.hasBountyFlag, isTrue);
    expect(engine.treasuryGold, equals(treasuryBeforeBounty - 25));

    // Position Squire next to flagged slime and defeat it.
    squire.state = HeroState.patrolHunt;
    squire.position = slime.position + Vector2(20, 0);
    squire.targetMonsterId = slime.id;
    final int goldBeforeKill = squire.pocketGold;

    for (int i = 0; i < 100 && slime.isAlive; i++) {
      engine.tick(0.1);
    }

    expect(slime.isAlive, isFalse);
    // Hero received 10g drop + 25g bounty bonus = +35g.
    expect(
      squire.pocketGold,
      greaterThanOrEqualTo(goldBeforeKill + slime.goldDrop + 25),
    );
  });

  test('Heroes step inside Apothecary, Smithy, and Guild Hall while spending time there',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);

    // Give Squire Lv2, gold for potions + Bronze Sword + Aegis Aura.
    squire.grantXp(100);
    squire.pocketGold = 200;
    expect(engine.unlockItem('potion_minor_hp'), isTrue);
    expect(engine.unlockItem('arm_bronze_buckler'), isTrue);
    expect(engine.researchSkill('aegis_aura'), isTrue);

    // Starts inside Inn initially, then visits Apothecary -> Smithy -> Warrior's Hall.
    expect(squire.insideBuildingId, equals('inn_cozy_tavern'));

    final List<String> visitedBuildings = <String>[];
    for (int i = 0; i < 400; i++) {
      engine.tick(0.1);
      final String? bId = squire.insideBuildingId;
      if (bId != null && !visitedBuildings.contains(bId)) {
        visitedBuildings.add(bId);
      }
      if (squire.state == HeroState.patrolHunt) {
        break;
      }
    }

    expect(
      visitedBuildings,
      containsAll(<String>[
        'inn_cozy_tavern',
        'apothecary',
        'weapon_smithy',
        'warriors_hall',
      ]),
    );
    expect(squire.isInsideBuilding, isFalse);
    expect(squire.potions, equals(2));
    expect(squire.equippedArmor?.id, equals('arm_bronze_buckler'));
    expect(squire.hasSkill('aegis_aura'), isTrue);
  });

  test('All shop items start locked and require Treasury gold + met prerequisites',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.level = 18;
    squire.pocketGold = 5000;

    // 1. All items start locked; heroes cannot buy locked potions or gear.
    expect(engine.unlockedItemIds, isEmpty);
    expect(
      engine.economy.findBestAffordablePotion(
        squire,
        engine.config.items,
        unlockedItemIds: engine.unlockedItemIds,
        charterStarRank: engine.charterStarRank,
      ),
      isNull,
    );
    expect(
      engine.economy.findBestAffordableEquipment(
        squire,
        engine.config.items,
        unlockedItemIds: engine.unlockedItemIds,
        charterStarRank: engine.charterStarRank,
      ),
      isNull,
    );
    final ItemDefinition bronzeSword = engine.config.items
        .firstWhere((ItemDefinition i) => i.id == 'wpn_bronze_sword');
    expect(
      engine.economy.buyAndEquipItem(
        hero: squire,
        item: bronzeSword,
        unlockedItemIds: engine.unlockedItemIds,
        smithy: engine.buildings['weapon_smithy'],
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int val) => engine.treasuryGold = val,
      ),
      isFalse,
    );

    // 2. Charter-gated items cannot be unlocked before Charter star rank is met.
    engine.treasuryGold = 50000;
    expect(engine.unlockItem('wpn_iron_greatsword'), isFalse); // Needs 2*
    expect(engine.unlockItem('potion_greater_hp'), isFalse); // Needs 2*
    expect(engine.unlockItem('wpn_steel_champion'), isFalse); // Needs 3*
    expect(engine.unlockItem('pastry_sweetroll'), isFalse); // Needs 3* + Bakery
    expect(engine.unlockItem('wpn_mithril_sunblade'), isFalse); // Needs 4*
    expect(engine.unlockItem('potion_heroic_elixir'), isFalse); // Needs 4*

    // 3. Skills whose Guild Hall is not built cannot be researched.
    expect(engine.researchSkill('piercing_volley'), isFalse);

    // 4. Insufficient Treasury gold blocks unlocking 1* items.
    engine.treasuryGold = 20;
    expect(engine.unlockItem('wpn_bronze_sword'), isFalse);

    // 5. Unlocking a 1* item deducts Treasury gold, emits event, and lets hero buy it.
    engine.treasuryGold = 100;
    engine.drainEvents();
    expect(engine.unlockItem('wpn_bronze_sword'), isTrue);
    expect(engine.treasuryGold, equals(40)); // 100 - 60
    expect(engine.isItemUnlocked('wpn_bronze_sword'), isTrue);
    // Duplicate unlock rejected.
    expect(engine.unlockItem('wpn_bronze_sword'), isFalse);
    expect(
      engine.drainEvents().any(
            (SimulationEvent e) =>
                e.type == SimulationEventType.itemUnlocked &&
                e.entityId == 'wpn_bronze_sword',
          ),
      isTrue,
    );

    final ItemDefinition? available = engine.economy.findBestAffordableEquipment(
      squire,
      engine.config.items,
      unlockedItemIds: engine.unlockedItemIds,
      charterStarRank: engine.charterStarRank,
    );
    expect(available?.id, equals('wpn_bronze_sword'));
    expect(
      engine.economy.buyAndEquipItem(
        hero: squire,
        item: available!,
        unlockedItemIds: engine.unlockedItemIds,
        smithy: engine.buildings['weapon_smithy'],
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int val) => engine.treasuryGold = val,
      ),
      isTrue,
    );
    expect(squire.equippedWeapon?.id, equals('wpn_bronze_sword'));

    // 6. Promoting to 2* Charter blocks Cozy Bakery pastry until Cozy Bakery is built.
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 50000;
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);
    expect(engine.unlockItem('wpn_iron_greatsword'), isTrue);
    expect(engine.unlockItem('potion_greater_hp'), isTrue);
    expect(engine.unlockItem('pastry_croissant'), isFalse); // Bakery not built yet!

    final (int, int)? bakerySlot = engine.findFirstOpenTile(2, 2);
    expect(bakerySlot, isNotNull);
    expect(
      engine.constructBuilding('cozy_bakery', bakerySlot!.$1, bakerySlot.$2),
      isNotNull,
    );
    expect(engine.unlockItem('pastry_croissant'), isTrue);
    expect(engine.unlockItem('pastry_sweetroll'), isFalse); // Still needs 3*

    // 7. Found a New Charter resets unlockedItemIds.
    engine.charterStarRank = 5;
    engine.apexSovereignDefeated = true;
    expect(engine.foundNewCharter(<String>[squire.id]), isTrue);
    expect(engine.unlockedItemIds, isEmpty);
  });
}
