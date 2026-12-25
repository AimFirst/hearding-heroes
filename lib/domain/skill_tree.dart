import 'dart:math' as math;

import 'models.dart';

/// Quadrant classification for the Radial Royal Guild Skill Tree constellation.
enum SkillTreeQuadrant {
  root,
  martial,
  arcaneFaith,
  civicCommerce,
  pioneerSovereign,
}

/// Immutable node definition inside the Royal Guild Skill Tree constellation.
class SkillNodeDefinition {
  /// Creates a skill tree node definition.
  const SkillNodeDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.quadrant,
    required this.maxRank,
    required this.rankCosts,
    required this.angleDeg,
    required this.radius,
    this.requiredAllNodeIds = const <String>[],
    this.requiredAnyNodeIds = const <String>[],
    this.isKeystone = false,
    this.unlocksBuildingId,
    this.unlocksGrandmasterWingBuildingId,
  });

  /// Unique canonical node identifier (GDD §8.5.1).
  final String id;

  /// Human-readable display title.
  final String name;

  /// Concise description of the mechanical effect.
  final String description;

  /// Constellation quadrant.
  final SkillTreeQuadrant quadrant;

  /// Maximum rank (`1` for keystones, `3..5` for stepping stones).
  final int maxRank;

  /// Crown Seal cost per rank upgrade (`rankCosts[currentRank]`).
  final List<int> rankCosts;

  /// Polar angle in degrees (`0°` East, `-90°` North, `180°` West, `90°` South).
  final double angleDeg;

  /// Radial distance in logical constellation canvas units from `(0, 0)`.
  final double radius;

  /// Nodes that MUST all be at max rank to unlock this node.
  final List<String> requiredAllNodeIds;

  /// Nodes where AT LEAST ONE must be at max rank (used by Mastery hubs).
  final List<String> requiredAnyNodeIds;

  /// Whether this is a `1/1` single-rank milestone or building keystone.
  final bool isKeystone;

  /// Optional constructible building ID gated by this node.
  final String? unlocksBuildingId;

  /// Optional Specialization Hall ID whose Grandmaster Wing is gated by this node.
  final String? unlocksGrandmasterWingBuildingId;

  /// Cartesian coordinates on the radial constellation plane.
  Vector2 get treePosition {
    if (radius <= 0.0) {
      return Vector2.zero();
    }
    final double rad = angleDeg * (math.pi / 180.0);
    return Vector2(math.cos(rad) * radius, math.sin(rad) * radius);
  }

  /// Crown Seal cost to advance from [currentRank] to `currentRank + 1`, or
  /// `null` if already at [maxRank].
  int? costForRank(int currentRank) {
    if (currentRank < 0 || currentRank >= maxRank || currentRank >= rankCosts.length) {
      return null;
    }
    return rankCosts[currentRank];
  }
}

/// Aggregated passive and unlock bonuses computed from [RoyalSkillTreeState].
class SkillTreeBonuses {
  /// Creates a computed bonuses snapshot.
  const SkillTreeBonuses({
    this.physicalAtkBonus = 0.0,
    this.hpDefBonus = 0.0,
    this.speedBonus = 0.0,
    this.martialSkillPotencyBonus = 0.0,
    this.magicHealBonus = 0.0,
    this.cooldownReduction = 0.0,
    this.potionRecoveryBonus = 0.0,
    this.mysticSkillPotencyBonus = 0.0,
    this.seedCapitalGold = 0,
    this.salesTaxBonus = 0.0,
    this.globalXpBonus = 0.0,
    this.microUpgradeCostDiscount = 0.0,
    this.lootGoldBonus = 0.0,
    this.caravanSlotCapacity = 2,
    this.relicPedestalCapacity = 2,
    this.veteranMentorshipPerPioneer = 0.0,
    this.heirloomEnchantUnlocked = false,
  });

  final double physicalAtkBonus;
  final double hpDefBonus;
  final double speedBonus;
  final double martialSkillPotencyBonus;
  final double magicHealBonus;
  final double cooldownReduction;
  final double potionRecoveryBonus;
  final double mysticSkillPotencyBonus;
  final int seedCapitalGold;
  final double salesTaxBonus;
  final double globalXpBonus;
  final double microUpgradeCostDiscount;
  final double lootGoldBonus;
  final int caravanSlotCapacity;
  final int relicPedestalCapacity;
  final double veteranMentorshipPerPioneer;
  final bool heirloomEnchantUnlocked;
}

/// Complete GDD §8.5.1 Radial Royal Guild Skill Tree catalog (41 nodes).
class SkillTreeCatalog {
  SkillTreeCatalog._();

  /// Canonical 41-node constellation graph across root + 4 quadrants.
  static const List<SkillNodeDefinition> allNodes = <SkillNodeDefinition>[
    // ---------------- Central Root ----------------
    SkillNodeDefinition(
      id: 'ROOT_STANDARD',
      name: 'Kingdom Standard',
      description: 'Unlocks all 4 starting quadrant paths.',
      quadrant: SkillTreeQuadrant.root,
      maxRank: 1,
      rankCosts: <int>[0],
      angleDeg: 0.0,
      radius: 0.0,
      isKeystone: true,
    ),

    // ---------------- Martial Quadrant (West) ----------------
    SkillNodeDefinition(
      id: 'M1_WEAPON_DRILLS',
      name: 'Weapon Drills',
      description: '+4% Physical Attack per rank (+12% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[10, 15, 20],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 180.0,
      radius: 105.0,
    ),
    SkillNodeDefinition(
      id: 'M2_IRON_STANCE',
      name: 'Iron Stance',
      description: '+5% Hero Max HP & Defense per rank (+15% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[15, 25, 35],
      requiredAllNodeIds: <String>['M1_WEAPON_DRILLS'],
      angleDeg: 202.0,
      radius: 200.0,
    ),
    SkillNodeDefinition(
      id: 'M2_SWIFT_STRIDE',
      name: 'Swift Stride',
      description: '+5% Movement & Attack Speed per rank (+15% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[15, 25, 35],
      requiredAllNodeIds: <String>['M1_WEAPON_DRILLS'],
      angleDeg: 158.0,
      radius: 200.0,
    ),
    SkillNodeDefinition(
      id: 'M3_PALADIN_HALL',
      name: 'Paladin Barracks Blueprint',
      description: 'Unlocks Paladin Barracks at 3-Star Charter (Lv. 10 Paladin).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[60],
      requiredAllNodeIds: <String>['M2_IRON_STANCE', 'A2_DEVOUT_VOWS'],
      angleDeg: 218.0,
      radius: 305.0,
      isKeystone: true,
      unlocksBuildingId: 'paladin_barracks',
    ),
    SkillNodeDefinition(
      id: 'M3_BERSERKER_PIT',
      name: 'Berserker Pit Blueprint',
      description: 'Unlocks Berserker Pit at 3-Star Charter (Lv. 10 Berserker).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[55],
      requiredAllNodeIds: <String>['M2_IRON_STANCE'],
      angleDeg: 196.0,
      radius: 300.0,
      isKeystone: true,
      unlocksBuildingId: 'berserker_pit',
    ),
    SkillNodeDefinition(
      id: 'M3_ARCHERY_RANGE',
      name: 'Archery Range Blueprint',
      description: 'Unlocks Archery Range at 3-Star Charter (Lv. 10 Sharpshooter).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[55],
      requiredAllNodeIds: <String>['M2_SWIFT_STRIDE'],
      angleDeg: 164.0,
      radius: 300.0,
      isKeystone: true,
      unlocksBuildingId: 'archery_range',
    ),
    SkillNodeDefinition(
      id: 'M3_SHADOW_GUILD',
      name: 'Shadow Guild Blueprint',
      description: 'Unlocks Shadow Guild at 3-Star Charter (Lv. 10 Treasure Hunter).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[60],
      requiredAllNodeIds: <String>['M2_SWIFT_STRIDE', 'C2_MARKET_SAVVY'],
      angleDeg: 142.0,
      radius: 305.0,
      isKeystone: true,
      unlocksBuildingId: 'shadow_guild',
    ),
    SkillNodeDefinition(
      id: 'M4_MARTIAL_MASTERY',
      name: 'Martial Mastery',
      description: '+5% Tier-2 & Tier-3 Martial Skill Potency per rank (+20% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 4,
      rankCosts: <int>[30, 45, 60, 80],
      requiredAnyNodeIds: <String>['M2_IRON_STANCE', 'M2_SWIFT_STRIDE'],
      angleDeg: 180.0,
      radius: 365.0,
    ),
    SkillNodeDefinition(
      id: 'M5_TEMPLAR_WING',
      name: 'Templar Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Paladin Barracks.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[150],
      requiredAllNodeIds: <String>['M3_PALADIN_HALL', 'M4_MARTIAL_MASTERY'],
      angleDeg: 216.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'paladin_barracks',
    ),
    SkillNodeDefinition(
      id: 'M5_JUGGERNAUT_WING',
      name: 'Juggernaut Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Berserker Pit.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[140],
      requiredAllNodeIds: <String>['M3_BERSERKER_PIT', 'M4_MARTIAL_MASTERY'],
      angleDeg: 192.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'berserker_pit',
    ),
    SkillNodeDefinition(
      id: 'M5_HAWKEYE_WING',
      name: 'Hawkeye Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Archery Range.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[140],
      requiredAllNodeIds: <String>['M3_ARCHERY_RANGE', 'M4_MARTIAL_MASTERY'],
      angleDeg: 168.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'archery_range',
    ),
    SkillNodeDefinition(
      id: 'M5_ASSASSIN_WING',
      name: 'Assassin Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Shadow Guild.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[150],
      requiredAllNodeIds: <String>['M3_SHADOW_GUILD', 'M4_MARTIAL_MASTERY'],
      angleDeg: 144.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'shadow_guild',
    ),

    // ---------------- Arcane & Faith Quadrant (North) ----------------
    SkillNodeDefinition(
      id: 'A1_ARCANE_STUDIES',
      name: 'Arcane & Sacred Studies',
      description: '+4% Magic & Healing Potency per rank (+12% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[10, 15, 20],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: -90.0,
      radius: 105.0,
    ),
    SkillNodeDefinition(
      id: 'A2_MANA_WELL',
      name: 'Mana Well',
      description: '-4% Skill Cooldown Time per rank (-12% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[15, 25, 35],
      requiredAllNodeIds: <String>['A1_ARCANE_STUDIES'],
      angleDeg: -112.0,
      radius: 200.0,
    ),
    SkillNodeDefinition(
      id: 'A2_DEVOUT_VOWS',
      name: 'Devout Vows',
      description: '+5% Potion & Inn Recovery Efficacy per rank (+15% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[15, 25, 35],
      requiredAllNodeIds: <String>['A1_ARCANE_STUDIES'],
      angleDeg: -68.0,
      radius: 200.0,
    ),
    SkillNodeDefinition(
      id: 'A3_ARCANE_OBS',
      name: 'Arcane Observatory Blueprint',
      description: 'Unlocks Arcane Observatory at 3-Star Charter (Lv. 10 Archmage).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[55],
      requiredAllNodeIds: <String>['A2_MANA_WELL'],
      angleDeg: -128.0,
      radius: 300.0,
      isKeystone: true,
      unlocksBuildingId: 'arcane_observatory',
    ),
    SkillNodeDefinition(
      id: 'A3_RUNIC_FORGE',
      name: 'Runic Forge Blueprint',
      description: 'Unlocks Runic Forge at 3-Star Charter (Lv. 10 Spellblade).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[60],
      requiredAllNodeIds: <String>['A2_MANA_WELL', 'M2_IRON_STANCE'],
      angleDeg: -106.0,
      radius: 305.0,
      isKeystone: true,
      unlocksBuildingId: 'runic_forge',
    ),
    SkillNodeDefinition(
      id: 'A3_CATHEDRAL',
      name: 'Grand Cathedral Blueprint',
      description: 'Unlocks Grand Cathedral at 3-Star Charter (Lv. 10 High Cleric).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[55],
      requiredAllNodeIds: <String>['A2_DEVOUT_VOWS'],
      angleDeg: -52.0,
      radius: 300.0,
      isKeystone: true,
      unlocksBuildingId: 'grand_cathedral',
    ),
    SkillNodeDefinition(
      id: 'A3_MONASTERY',
      name: 'Monastery Blueprint',
      description: 'Unlocks Monastery at 3-Star Charter (Lv. 10 Battle Monk).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[60],
      requiredAllNodeIds: <String>['A2_DEVOUT_VOWS', 'M2_SWIFT_STRIDE'],
      angleDeg: -74.0,
      radius: 305.0,
      isKeystone: true,
      unlocksBuildingId: 'monastery',
    ),
    SkillNodeDefinition(
      id: 'A4_MYSTIC_MASTERY',
      name: 'Mystic Mastery',
      description: '+5% Tier-2 & Tier-3 Spell & Aura Potency per rank (+20% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 4,
      rankCosts: <int>[30, 45, 60, 80],
      requiredAnyNodeIds: <String>['A2_MANA_WELL', 'A2_DEVOUT_VOWS'],
      angleDeg: -90.0,
      radius: 365.0,
    ),
    SkillNodeDefinition(
      id: 'A5_ELEMENTALIST_WING',
      name: 'Elementalist Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Arcane Observatory.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[140],
      requiredAllNodeIds: <String>['A3_ARCANE_OBS', 'A4_MYSTIC_MASTERY'],
      angleDeg: -126.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'arcane_observatory',
    ),
    SkillNodeDefinition(
      id: 'A5_ARCANE_KNIGHT_WING',
      name: 'Arcane Knight Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Runic Forge.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[150],
      requiredAllNodeIds: <String>['A3_RUNIC_FORGE', 'A4_MYSTIC_MASTERY'],
      angleDeg: -102.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'runic_forge',
    ),
    SkillNodeDefinition(
      id: 'A5_SAINT_WING',
      name: 'Saint of Dawn Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Grand Cathedral.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[140],
      requiredAllNodeIds: <String>['A3_CATHEDRAL', 'A4_MYSTIC_MASTERY'],
      angleDeg: -54.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'grand_cathedral',
    ),
    SkillNodeDefinition(
      id: 'A5_BRAWLER_WING',
      name: 'Divine Brawler Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Monastery.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[150],
      requiredAllNodeIds: <String>['A3_MONASTERY', 'A4_MYSTIC_MASTERY'],
      angleDeg: -78.0,
      radius: 445.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'monastery',
    ),

    // ---------------- Civic & Commerce Quadrant (East) ----------------
    SkillNodeDefinition(
      id: 'C1_SEED_CAPITAL',
      name: 'Seed Capital',
      description: '+150g Starting Town Treasury Gold per rank (+750g max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 5,
      rankCosts: <int>[8, 12, 18, 25, 35],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 0.0,
      radius: 105.0,
    ),
    SkillNodeDefinition(
      id: 'C2_MARKET_SAVVY',
      name: 'Market Savvy',
      description: '+4% Town Sales Tax Cut on shop purchases per rank (+16% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 4,
      rankCosts: <int>[15, 25, 40, 60],
      requiredAllNodeIds: <String>['C1_SEED_CAPITAL'],
      angleDeg: 22.0,
      radius: 205.0,
    ),
    SkillNodeDefinition(
      id: 'C2_DRILL_SERGEANT',
      name: 'Drill Sergeant',
      description: '+5% Global Hero XP Gain per rank (+20% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 4,
      rankCosts: <int>[15, 25, 40, 60],
      requiredAllNodeIds: <String>['C1_SEED_CAPITAL'],
      angleDeg: -22.0,
      radius: 205.0,
    ),
    SkillNodeDefinition(
      id: 'C3_TRAINING_YARD',
      name: 'Guild Training Yard Blueprint',
      description: 'Unlocks Guild Training Yard at 2-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[45],
      requiredAllNodeIds: <String>['C2_DRILL_SERGEANT'],
      angleDeg: -26.0,
      radius: 320.0,
      isKeystone: true,
      unlocksBuildingId: 'guild_training_yard',
    ),
    SkillNodeDefinition(
      id: 'C3_GRAND_MARKET',
      name: 'Grand Marketplace Blueprint',
      description: 'Unlocks Grand Marketplace at 3-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[85],
      requiredAllNodeIds: <String>['C2_MARKET_SAVVY', 'C2_DRILL_SERGEANT'],
      angleDeg: 6.0,
      radius: 305.0,
      isKeystone: true,
      unlocksBuildingId: 'grand_marketplace',
    ),
    SkillNodeDefinition(
      id: 'C4_THRIFTY_ARCHITECT',
      name: 'Thrifty Architect',
      description: '-5% Infinite Micro-Upgrade Gold Cost per rank (-15% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[35, 55, 80],
      requiredAllNodeIds: <String>['C3_GRAND_MARKET'],
      angleDeg: 16.0,
      radius: 400.0,
    ),
    SkillNodeDefinition(
      id: 'C3_RELIC_PEDESTAL_3',
      name: '3rd Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots from 2 to 3.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[70],
      requiredAllNodeIds: <String>['C2_MARKET_SAVVY'],
      angleDeg: 34.0,
      radius: 315.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'C5_ROYAL_TAX_OFFICE',
      name: 'Royal Tax Office Blueprint',
      description: 'Unlocks Royal Tax Office at 4-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[160],
      requiredAllNodeIds: <String>['C4_THRIFTY_ARCHITECT', 'C3_TRAINING_YARD'],
      angleDeg: -8.0,
      radius: 465.0,
      isKeystone: true,
      unlocksBuildingId: 'royal_tax_office',
    ),

    // ---------------- Pioneer & Sovereign Quadrant (South) ----------------
    SkillNodeDefinition(
      id: 'P1_WAYFARER_BOOTS',
      name: "Wayfarer's Compass",
      description: '+5% Hero Loot Gold Dropped by Monsters per rank (+15% max).',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 3,
      rankCosts: <int>[10, 18, 28],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 90.0,
      radius: 105.0,
    ),
    SkillNodeDefinition(
      id: 'P2_CARAVAN_SLOT_3',
      name: '3rd Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity from 2 to 3 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[50],
      requiredAllNodeIds: <String>['P1_WAYFARER_BOOTS'],
      angleDeg: 112.0,
      radius: 205.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P2_VETERAN_MENTORSHIP',
      name: 'Veteran Mentorship',
      description: 'Non-Pioneer recruits gain +5% bonus XP per Pioneer per rank.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 3,
      rankCosts: <int>[20, 35, 55],
      requiredAllNodeIds: <String>['P1_WAYFARER_BOOTS'],
      angleDeg: 68.0,
      radius: 205.0,
    ),
    SkillNodeDefinition(
      id: 'P3_CARAVAN_SLOT_4',
      name: '4th Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity from 3 to 4 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[120],
      requiredAllNodeIds: <String>['P2_CARAVAN_SLOT_3', 'P2_VETERAN_MENTORSHIP'],
      angleDeg: 90.0,
      radius: 305.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P3_RELIC_PEDESTAL_4',
      name: '4th Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots from 3 to 4.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[110],
      requiredAllNodeIds: <String>['P2_CARAVAN_SLOT_3'],
      angleDeg: 122.0,
      radius: 315.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P4_HEIRLOOM_ENCHANT',
      name: 'Heirloom Enchantments',
      description:
          'Pioneers start each run with 20% of their previous highest weapon ATK.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[180],
      requiredAllNodeIds: <String>['P3_CARAVAN_SLOT_4', 'C2_MARKET_SAVVY'],
      angleDeg: 72.0,
      radius: 395.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P5_CARAVAN_SLOT_5',
      name: '5th Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity to maximum 5 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[250],
      requiredAllNodeIds: <String>['P4_HEIRLOOM_ENCHANT', 'C5_ROYAL_TAX_OFFICE'],
      angleDeg: 54.0,
      radius: 465.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P5_RELIC_PEDESTAL_5',
      name: '5th Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots to maximum 5.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[220],
      requiredAllNodeIds: <String>[
        'P3_RELIC_PEDESTAL_4',
        'C4_THRIFTY_ARCHITECT',
      ],
      angleDeg: 34.0,
      radius: 470.0,
      isKeystone: true,
    ),
  ];

  static final Map<String, SkillNodeDefinition> _byId =
      <String, SkillNodeDefinition>{
    for (final SkillNodeDefinition n in allNodes) n.id: n,
  };

  /// Looks up a [SkillNodeDefinition] by its canonical [id].
  static SkillNodeDefinition? byId(String id) => _byId[id];
}

/// Mutable account-wide Royal Guild Skill Tree progression state.
class RoyalSkillTreeState {
  /// Creates a skill tree state with `ROOT_STANDARD` initialized at rank `1`.
  RoyalSkillTreeState({
    Map<String, int>? initialRanks,
  }) : _ranks = <String, int>{
          'ROOT_STANDARD': 1,
          ...?initialRanks,
        };

  final Map<String, int> _ranks;

  /// Unmodifiable view of current node ranks.
  Map<String, int> get ranks => Map<String, int>.unmodifiable(_ranks);

  /// Replaces invested node ranks in-place (preserving `ROOT_STANDARD: 1`).
  void replaceRanks(Map<String, int> validatedRanks) {
    _ranks
      ..clear()
      ..addAll(validatedRanks);
    _ranks['ROOT_STANDARD'] = 1;
  }

  /// Current rank invested in [nodeId] (`0` if unlearned).
  int rankOf(String nodeId) => _ranks[nodeId] ?? 0;

  /// Whether [nodeId] has at least rank `1`.
  bool hasUnlockedNode(String nodeId) => rankOf(nodeId) >= 1;

  /// Whether [nodeId] has reached its maximum rank.
  bool isMaxed(String nodeId) {
    final SkillNodeDefinition? def = SkillTreeCatalog.byId(nodeId);
    if (def == null) {
      return false;
    }
    return rankOf(nodeId) >= def.maxRank;
  }

  /// Number of constellation nodes with at least rank `1`.
  int get unlockedNodeCount =>
      _ranks.values.where((int r) => r > 0).length;

  /// Sum of all ranks invested across non-root nodes.
  int get totalRanksInvested {
    int total = 0;
    _ranks.forEach((String id, int rank) {
      if (id != 'ROOT_STANDARD') {
        total += rank;
      }
    });
    return total;
  }

  /// Evaluates whether all AND / OR prerequisite lines for [nodeId] are maxed.
  bool arePrerequisitesMet(String nodeId) {
    final SkillNodeDefinition? def = SkillTreeCatalog.byId(nodeId);
    if (def == null) {
      return false;
    }
    for (final String reqId in def.requiredAllNodeIds) {
      if (!isMaxed(reqId)) {
        return false;
      }
    }
    if (def.requiredAnyNodeIds.isNotEmpty) {
      final bool anyMet = def.requiredAnyNodeIds.any(isMaxed);
      if (!anyMet) {
        return false;
      }
    }
    return true;
  }

  /// Next Crown Seal cost to upgrade [nodeId], or `null` if maxed/missing.
  int? nextCost(String nodeId) {
    final SkillNodeDefinition? def = SkillTreeCatalog.byId(nodeId);
    if (def == null) {
      return null;
    }
    return def.costForRank(rankOf(nodeId));
  }

  /// Whether [nodeId] can currently be upgraded using [availableCrownSeals].
  bool canUpgrade(String nodeId, int availableCrownSeals) {
    if (isMaxed(nodeId) || !arePrerequisitesMet(nodeId)) {
      return false;
    }
    final int? cost = nextCost(nodeId);
    return cost != null && availableCrownSeals >= cost;
  }

  /// Purchases one rank of [nodeId] if prerequisites and [availableCrownSeals]
  /// allow it. Returns the Crown Seal cost spent, or `null` if rejected.
  int? upgradeNode(String nodeId, int availableCrownSeals) {
    if (!canUpgrade(nodeId, availableCrownSeals)) {
      return null;
    }
    final int? cost = nextCost(nodeId);
    if (cost == null) {
      return null;
    }
    _ranks[nodeId] = rankOf(nodeId) + 1;
    return cost;
  }

  /// Computes aggregate gameplay modifiers from all invested skill nodes.
  SkillTreeBonuses computeBonuses() {
    final int slotBonus = (hasUnlockedNode('P2_CARAVAN_SLOT_3') ? 1 : 0) +
        (hasUnlockedNode('P3_CARAVAN_SLOT_4') ? 1 : 0) +
        (hasUnlockedNode('P5_CARAVAN_SLOT_5') ? 1 : 0);
    final int relicSlotBonus = (hasUnlockedNode('C3_RELIC_PEDESTAL_3') ? 1 : 0) +
        (hasUnlockedNode('P3_RELIC_PEDESTAL_4') ? 1 : 0) +
        (hasUnlockedNode('P5_RELIC_PEDESTAL_5') ? 1 : 0);
    return SkillTreeBonuses(
      physicalAtkBonus: rankOf('M1_WEAPON_DRILLS') * 0.04,
      hpDefBonus: rankOf('M2_IRON_STANCE') * 0.05,
      speedBonus: rankOf('M2_SWIFT_STRIDE') * 0.05,
      martialSkillPotencyBonus: rankOf('M4_MARTIAL_MASTERY') * 0.05,
      magicHealBonus: rankOf('A1_ARCANE_STUDIES') * 0.04,
      cooldownReduction: rankOf('A2_MANA_WELL') * 0.04,
      potionRecoveryBonus: rankOf('A2_DEVOUT_VOWS') * 0.05,
      mysticSkillPotencyBonus: rankOf('A4_MYSTIC_MASTERY') * 0.05,
      seedCapitalGold: rankOf('C1_SEED_CAPITAL') * 150,
      salesTaxBonus: rankOf('C2_MARKET_SAVVY') * 0.04,
      globalXpBonus: rankOf('C2_DRILL_SERGEANT') * 0.05,
      microUpgradeCostDiscount: rankOf('C4_THRIFTY_ARCHITECT') * 0.05,
      lootGoldBonus: rankOf('P1_WAYFARER_BOOTS') * 0.05,
      caravanSlotCapacity: (2 + slotBonus).clamp(2, 5),
      relicPedestalCapacity: (2 + relicSlotBonus).clamp(2, 5),
      veteranMentorshipPerPioneer: rankOf('P2_VETERAN_MENTORSHIP') * 0.05,
      heirloomEnchantUnlocked: hasUnlockedNode('P4_HEIRLOOM_ENCHANT'),
    );
  }
}
