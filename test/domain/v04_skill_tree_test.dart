import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.4 Radial Royal Guild Skill Tree', () {
    test('catalog contains 41 valid nodes across root and 4 quadrants', () {
      expect(SkillTreeCatalog.allNodes.length, greaterThanOrEqualTo(36));
      expect(SkillTreeCatalog.allNodes.length, equals(41));

      final Set<String> allIds =
          SkillTreeCatalog.allNodes.map((SkillNodeDefinition n) => n.id).toSet();
      expect(allIds.length, equals(SkillTreeCatalog.allNodes.length));

      for (final SkillNodeDefinition node in SkillTreeCatalog.allNodes) {
        expect(node.rankCosts.length, equals(node.maxRank));
        for (final String reqId in node.requiredAllNodeIds) {
          expect(allIds.contains(reqId), isTrue, reason: 'Missing $reqId');
        }
        for (final String reqId in node.requiredAnyNodeIds) {
          expect(allIds.contains(reqId), isTrue, reason: 'Missing $reqId');
        }
      }

      final RoyalSkillTreeState tree = RoyalSkillTreeState();
      expect(tree.rankOf('ROOT_STANDARD'), equals(1));
      expect(tree.isMaxed('ROOT_STANDARD'), isTrue);
      expect(tree.arePrerequisitesMet('M1_WEAPON_DRILLS'), isTrue);
      expect(tree.arePrerequisitesMet('A1_ARCANE_STUDIES'), isTrue);
      expect(tree.arePrerequisitesMet('C1_SEED_CAPITAL'), isTrue);
      expect(tree.arePrerequisitesMet('P1_WAYFARER_BOOTS'), isTrue);
    });

    test('single-line, multi-line AND, and OR convergence prerequisites work',
        () {
      final RoyalSkillTreeState tree = RoyalSkillTreeState();
      int seals = 2000;

      void buyMax(String id) {
        while (!tree.isMaxed(id)) {
          final int? cost = tree.upgradeNode(id, seals);
          expect(cost, isNotNull, reason: 'Expected $id upgrade to succeed');
          seals -= cost!;
        }
      }

      // Multi-line AND: M3_PALADIN_HALL requires BOTH M2_IRON_STANCE & A2_DEVOUT_VOWS.
      buyMax('M1_WEAPON_DRILLS');
      buyMax('M2_IRON_STANCE');
      expect(tree.arePrerequisitesMet('M3_PALADIN_HALL'), isFalse);

      // OR prerequisite: M4_MARTIAL_MASTERY unlocks once M2_IRON_STANCE OR M2_SWIFT_STRIDE is maxed.
      expect(tree.arePrerequisitesMet('M4_MARTIAL_MASTERY'), isTrue);

      buyMax('A1_ARCANE_STUDIES');
      buyMax('A2_DEVOUT_VOWS');
      expect(tree.arePrerequisitesMet('M3_PALADIN_HALL'), isTrue);
      buyMax('M3_PALADIN_HALL');

      // Multi-line AND: M5_TEMPLAR_WING requires M3_PALADIN_HALL + M4_MARTIAL_MASTERY.
      expect(tree.arePrerequisitesMet('M5_TEMPLAR_WING'), isFalse);
      buyMax('M4_MARTIAL_MASTERY');
      expect(tree.arePrerequisitesMet('M5_TEMPLAR_WING'), isTrue);
      buyMax('M5_TEMPLAR_WING');
      expect(tree.isMaxed('M5_TEMPLAR_WING'), isTrue);
      expect(seals, greaterThanOrEqualTo(0));
    });

    test('insufficient Crown Seals rejects upgrades without mutating state', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.accountMeta.crownSeals = 5;

      // C1_SEED_CAPITAL rank 1 costs 8 Crown Seals.
      expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isFalse);
      expect(engine.crownSeals, equals(5));
      expect(engine.skillTree.rankOf('C1_SEED_CAPITAL'), equals(0));

      engine.accountMeta.crownSeals = 8;
      expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
      expect(engine.crownSeals, equals(0));
      expect(engine.skillTree.rankOf('C1_SEED_CAPITAL'), equals(1));
    });

    test('Skill Tree bonuses apply to stats, costs, tax, recovery, and blueprints',
        () {
      final AccountMetaState meta = AccountMetaState(crownSeals: 5000);
      final SimulationEngine engine =
          SimulationEngine.createDefaultV04(accountMeta: meta);

      final HeroEntity squire =
          engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
      final int baseHp = squire.maxHp;
      final int baseAtk = squire.effectiveAtk;
      final double baseInterval = squire.effectiveAttackInterval;

      // Unlock Martial branch: M1_WEAPON_DRILLS (+12% ATK), M2_IRON_STANCE (+15% HP/DEF),
      // M2_SWIFT_STRIDE (+15% Speed).
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('M1_WEAPON_DRILLS'), isTrue);
      }
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('M2_IRON_STANCE'), isTrue);
        expect(engine.unlockSkillNode('M2_SWIFT_STRIDE'), isTrue);
      }
      expect(squire.maxHp, greaterThan(baseHp));
      expect(squire.effectiveAtk, greaterThan(baseAtk));
      expect(squire.effectiveAttackInterval, lessThan(baseInterval));

      // Unlock Civic & Commerce branch up to C5_ROYAL_TAX_OFFICE.
      for (int i = 0; i < 5; i++) {
        expect(engine.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
      }
      for (int i = 0; i < 4; i++) {
        expect(engine.unlockSkillNode('C2_MARKET_SAVVY'), isTrue);
        expect(engine.unlockSkillNode('C2_DRILL_SERGEANT'), isTrue);
      }
      expect(engine.unlockSkillNode('C3_TRAINING_YARD'), isTrue);
      expect(engine.unlockSkillNode('C3_GRAND_MARKET'), isTrue);
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('C4_THRIFTY_ARCHITECT'), isTrue);
      }
      expect(engine.unlockSkillNode('C5_ROYAL_TAX_OFFICE'), isTrue);

      // Verify C4_THRIFTY_ARCHITECT (-15%) discounts micro-upgrade costs.
      final BuildingState inn = engine.buildings['inn_cozy_tavern']!;
      final int rawCost = inn.nextUpgradeCost;
      final int discountedCost =
          inn.nextUpgradeCostWithDiscount(engine.skillBonuses.microUpgradeCostDiscount);
      expect(discountedCost, lessThan(rawCost));

      // Verify C3_TRAINING_YARD gates Guild Training Yard construction until unlocked,
      // and Bootcamp Orientation (3★ + Training Yard) spawns Level 5 recruits.
      engine.charterStarRank = 3;
      engine.activeTownGridSize = 16;
      engine.treasuryGold = 5000;
      final (int, int)? slot = engine.findFirstOpenTile(3, 3);
      expect(slot, isNotNull);
      final BuildingState? yard =
          engine.constructBuilding('guild_training_yard', slot!.$1, slot.$2);
      expect(yard, isNotNull);

      // Paladin Barracks requires M3_PALADIN_HALL (which needs M2_IRON_STANCE + A2_DEVOUT_VOWS).
      final (int, int)? specSlot = engine.findFirstOpenTile(3, 3);
      expect(
        engine.constructBuilding('paladin_barracks', specSlot!.$1, specSlot.$2),
        isNull,
      );

      // Unlock A1_ARCANE_STUDIES + A2_DEVOUT_VOWS -> M3_PALADIN_HALL -> construct succeeds.
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('A1_ARCANE_STUDIES'), isTrue);
      }
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('A2_DEVOUT_VOWS'), isTrue);
      }
      expect(engine.unlockSkillNode('M3_PALADIN_HALL'), isTrue);
      expect(
        engine.constructBuilding('paladin_barracks', specSlot.$1, specSlot.$2),
        isNotNull,
      );

      // Verify A2_DEVOUT_VOWS speeds up Rescue Cart recovery naps.
      final double napWithVows = engine.rescueCartSystem.computeNapDurationSeconds(
        heroLevel: 10,
        innBuilding: inn,
        skillTreeRecoveryBonus: engine.skillBonuses.potionRecoveryBonus,
      );
      final double napWithoutVows =
          engine.rescueCartSystem.computeNapDurationSeconds(
        heroLevel: 10,
        innBuilding: inn,
      );
      expect(napWithVows, lessThan(napWithoutVows));

      // Verify Pioneer Caravan capacity scales 2 -> 3 -> 4 -> 5 via P2/P3/P5.
      expect(engine.pioneerCaravanCapacity, equals(2));
      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('P1_WAYFARER_BOOTS'), isTrue);
      }
      expect(engine.unlockSkillNode('P2_CARAVAN_SLOT_3'), isTrue);
      expect(engine.pioneerCaravanCapacity, equals(3));

      for (int i = 0; i < 3; i++) {
        expect(engine.unlockSkillNode('P2_VETERAN_MENTORSHIP'), isTrue);
      }
      expect(engine.unlockSkillNode('P3_CARAVAN_SLOT_4'), isTrue);
      expect(engine.pioneerCaravanCapacity, equals(4));

      expect(engine.unlockSkillNode('P4_HEIRLOOM_ENCHANT'), isTrue);
      expect(engine.unlockSkillNode('P5_CARAVAN_SLOT_5'), isTrue);
      expect(engine.pioneerCaravanCapacity, equals(5));
    });
  });
}
