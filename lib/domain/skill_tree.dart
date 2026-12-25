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
    if (currentRank < 0 ||
        currentRank >= maxRank ||
        currentRank >= rankCosts.length) {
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
    this.bossDamageBonus = 0.0,
    this.critChanceBonus = 0.0,
    this.shieldPotencyBonus = 0.0,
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
  final double bossDamageBonus;
  final double critChanceBonus;
  final double shieldPotencyBonus;
}

/// Complete 4-Quadrant Radial Royal Guild Skill Tree catalog (47 nodes).
///
/// Each cardinal quadrant houses 2 distinct Tier-2 Specialization Halls and
/// 2 Tier-3 Grandmaster Wings behind dedicated directional stepping stones,
/// and every Tier-2 Class Hall is reachable for `126♛` from `ROOT_STANDARD`.
class SkillTreeCatalog {
  SkillTreeCatalog._();

  /// Canonical 47-node constellation graph across root + 4 balanced quadrants.
  static const List<SkillNodeDefinition> allNodes = <SkillNodeDefinition>[
    // ---------------- Central Root ----------------
    SkillNodeDefinition(
      id: 'ROOT_STANDARD',
      name: 'Kingdom Standard',
      description: 'Unlocks all 4 directional quadrant paths.',
      quadrant: SkillTreeQuadrant.root,
      maxRank: 1,
      rankCosts: <int>[0],
      angleDeg: 0.0,
      radius: 0.0,
      isKeystone: true,
    ),

    // ---------------- Martial / Iron & Might Quadrant (West) ----------------
    SkillNodeDefinition(
      id: 'M1_WEAPON_DRILLS',
      name: 'Weapon Drills',
      description: '+4% Physical Attack per rank (+12% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[8, 12, 16],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 180.0,
      radius: 110.0,
    ),
    SkillNodeDefinition(
      id: 'M2_IRON_STANCE',
      name: 'Iron Stance',
      description: '+5% Hero Max HP & Defense per rank (+15% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['M1_WEAPON_DRILLS'],
      angleDeg: 205.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'M2_SAVAGE_CLEAVE',
      name: 'Savage Cleave',
      description: '+4% Physical ATK & +3% Crit Chance per rank.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['M1_WEAPON_DRILLS'],
      angleDeg: 155.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'M3_PALADIN_HALL',
      name: 'Paladin Barracks Blueprint',
      description: 'Unlocks Paladin Barracks at 3-Star Charter (Lv. 10 Paladin).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['M2_IRON_STANCE'],
      angleDeg: 214.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'paladin_barracks',
    ),
    SkillNodeDefinition(
      id: 'M3_BERSERKER_PIT',
      name: 'Berserker Pit Blueprint',
      description: 'Unlocks Berserker Pit at 3-Star Charter (Lv. 10 Berserker).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['M2_SAVAGE_CLEAVE'],
      angleDeg: 146.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'berserker_pit',
    ),
    SkillNodeDefinition(
      id: 'M4_MARTIAL_MASTERY',
      name: 'Martial Mastery',
      description: '+5% Tier-2 & Tier-3 Martial Skill Potency per rank (+20% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 4,
      rankCosts: <int>[25, 40, 55, 70],
      requiredAnyNodeIds: <String>['M2_IRON_STANCE', 'M2_SAVAGE_CLEAVE'],
      angleDeg: 180.0,
      radius: 390.0,
    ),
    SkillNodeDefinition(
      id: 'M4_BULWARK_DOCTRINE',
      name: 'Bulwark Doctrine',
      description: '+5% Max HP & DEF and +8% Barrier Shield potency per rank.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[20, 30, 45],
      requiredAllNodeIds: <String>['M3_PALADIN_HALL'],
      angleDeg: 216.0,
      radius: 415.0,
    ),
    SkillNodeDefinition(
      id: 'M4_BLOOD_FRENZY',
      name: 'Blood Frenzy',
      description: '+6% Damage vs Elites & Bosses per rank (+18% max).',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 3,
      rankCosts: <int>[20, 30, 45],
      requiredAllNodeIds: <String>['M3_BERSERKER_PIT'],
      angleDeg: 144.0,
      radius: 415.0,
    ),
    SkillNodeDefinition(
      id: 'M5_TEMPLAR_WING',
      name: 'Templar Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Paladin Barracks.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['M4_BULWARK_DOCTRINE', 'M4_MARTIAL_MASTERY'],
      angleDeg: 214.0,
      radius: 505.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'paladin_barracks',
    ),
    SkillNodeDefinition(
      id: 'M5_JUGGERNAUT_WING',
      name: 'Juggernaut Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Berserker Pit.',
      quadrant: SkillTreeQuadrant.martial,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['M4_BLOOD_FRENZY', 'M4_MARTIAL_MASTERY'],
      angleDeg: 146.0,
      radius: 505.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'berserker_pit',
    ),

    // ---------------- Arcane & Ruin Quadrant (North) ----------------
    SkillNodeDefinition(
      id: 'A1_ARCANE_STUDIES',
      name: 'Arcane Studies',
      description: '+4% Magic & Healing Potency per rank (+12% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[8, 12, 16],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: -90.0,
      radius: 110.0,
    ),
    SkillNodeDefinition(
      id: 'A2_MANA_WELL',
      name: 'Mana Well',
      description: '-4% Skill Cooldown Time per rank (-12% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['A1_ARCANE_STUDIES'],
      angleDeg: -115.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'A2_RUNIC_ARMOR',
      name: 'Runic Armor',
      description: '+10% Barrier Shield potency & +3% HP/DEF per rank.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['A1_ARCANE_STUDIES'],
      angleDeg: -65.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'A3_ARCANE_OBS',
      name: 'Arcane Observatory Blueprint',
      description: 'Unlocks Arcane Observatory at 3-Star Charter (Lv. 10 Archmage).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['A2_MANA_WELL'],
      angleDeg: -124.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'arcane_observatory',
    ),
    SkillNodeDefinition(
      id: 'A3_RUNIC_FORGE',
      name: 'Runic Forge Blueprint',
      description: 'Unlocks Runic Forge at 3-Star Charter (Lv. 10 Spellblade).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['A2_RUNIC_ARMOR'],
      angleDeg: -56.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'runic_forge',
    ),
    SkillNodeDefinition(
      id: 'A4_MYSTIC_MASTERY',
      name: 'Mystic Mastery',
      description: '+5% Tier-2 & Tier-3 Spell & Aura Potency per rank (+20% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 4,
      rankCosts: <int>[25, 40, 55, 70],
      requiredAnyNodeIds: <String>['A2_MANA_WELL', 'A2_RUNIC_ARMOR'],
      angleDeg: -90.0,
      radius: 390.0,
    ),
    SkillNodeDefinition(
      id: 'A4_LEYLINE_SURGE',
      name: 'Leyline Surge',
      description: '+6% Damage vs Elites & Bosses per rank (+18% max).',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[20, 30, 45],
      requiredAllNodeIds: <String>['A3_ARCANE_OBS'],
      angleDeg: -126.0,
      radius: 415.0,
    ),
    SkillNodeDefinition(
      id: 'A4_SPELLSTEEL_EDGE',
      name: 'Spellsteel Edge',
      description: '+4% Magic & Healing Potency and +3% Crit Chance per rank.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 3,
      rankCosts: <int>[20, 30, 45],
      requiredAllNodeIds: <String>['A3_RUNIC_FORGE'],
      angleDeg: -54.0,
      radius: 415.0,
    ),
    SkillNodeDefinition(
      id: 'A5_ELEMENTALIST_WING',
      name: 'Elementalist Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Arcane Observatory.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['A4_LEYLINE_SURGE', 'A4_MYSTIC_MASTERY'],
      angleDeg: -124.0,
      radius: 505.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'arcane_observatory',
    ),
    SkillNodeDefinition(
      id: 'A5_ARCANE_KNIGHT_WING',
      name: 'Arcane Knight Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Runic Forge.',
      quadrant: SkillTreeQuadrant.arcaneFaith,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['A4_SPELLSTEEL_EDGE', 'A4_MYSTIC_MASTERY'],
      angleDeg: -56.0,
      radius: 505.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'runic_forge',
    ),

    // ---------------- Commerce & Cunning Quadrant (East) ----------------
    SkillNodeDefinition(
      id: 'C1_SEED_CAPITAL',
      name: 'Seed Capital',
      description: '+250g Starting Town Treasury Gold per rank (+750g max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[8, 12, 16],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 0.0,
      radius: 110.0,
    ),
    SkillNodeDefinition(
      id: 'M2_SWIFT_STRIDE',
      name: 'Swift Stride',
      description: '+5% Movement & Attack Speed per rank (+15% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['C1_SEED_CAPITAL'],
      angleDeg: -26.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'C2_DRILL_SERGEANT',
      name: 'Drill Sergeant',
      description: '+6% Global Hero XP Gain per rank (+18% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[12, 18, 25],
      requiredAllNodeIds: <String>['C1_SEED_CAPITAL'],
      angleDeg: -8.0,
      radius: 215.0,
    ),
    SkillNodeDefinition(
      id: 'C2_MARKET_SAVVY',
      name: 'Market Savvy',
      description: '+5% Town Sales Tax Cut on shop purchases per rank (+15% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['C1_SEED_CAPITAL'],
      angleDeg: 24.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'M3_ARCHERY_RANGE',
      name: 'Archery Range Blueprint',
      description: 'Unlocks Archery Range at 3-Star Charter (Lv. 10 Sharpshooter).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['M2_SWIFT_STRIDE'],
      angleDeg: -34.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'archery_range',
    ),
    SkillNodeDefinition(
      id: 'C3_TRAINING_YARD',
      name: 'Guild Training Yard Blueprint',
      description: 'Unlocks Guild Training Yard at 2-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['C2_DRILL_SERGEANT'],
      angleDeg: -16.0,
      radius: 315.0,
      isKeystone: true,
      unlocksBuildingId: 'guild_training_yard',
    ),
    SkillNodeDefinition(
      id: 'C3_GRAND_MARKET',
      name: 'Grand Marketplace Blueprint',
      description: 'Unlocks Grand Marketplace at 3-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[75],
      requiredAllNodeIds: <String>['C2_MARKET_SAVVY', 'C2_DRILL_SERGEANT'],
      angleDeg: 0.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'grand_marketplace',
    ),
    SkillNodeDefinition(
      id: 'C3_RELIC_PEDESTAL_3',
      name: '3rd Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots from 2 to 3.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[65],
      requiredAllNodeIds: <String>['C2_MARKET_SAVVY'],
      angleDeg: 16.0,
      radius: 315.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'M3_SHADOW_GUILD',
      name: 'Shadow Guild Blueprint',
      description: 'Unlocks Shadow Guild at 3-Star Charter (Lv. 10 Treasure Hunter).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['C2_MARKET_SAVVY'],
      angleDeg: 34.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'shadow_guild',
    ),
    SkillNodeDefinition(
      id: 'C4_THRIFTY_ARCHITECT',
      name: 'Thrifty Architect',
      description: '-5% Infinite Micro-Upgrade Gold Cost per rank (-15% max).',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 3,
      rankCosts: <int>[30, 45, 65],
      requiredAllNodeIds: <String>['C3_GRAND_MARKET'],
      angleDeg: 0.0,
      radius: 415.0,
    ),
    SkillNodeDefinition(
      id: 'M5_HAWKEYE_WING',
      name: 'Hawkeye Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Archery Range.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['M3_ARCHERY_RANGE', 'C2_DRILL_SERGEANT'],
      angleDeg: -34.0,
      radius: 500.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'archery_range',
    ),
    SkillNodeDefinition(
      id: 'C5_ROYAL_TAX_OFFICE',
      name: 'Royal Tax Office Blueprint',
      description: 'Unlocks Royal Tax Office at 4-Star Charter.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[145],
      requiredAllNodeIds: <String>['C4_THRIFTY_ARCHITECT', 'C3_TRAINING_YARD'],
      angleDeg: -10.0,
      radius: 505.0,
      isKeystone: true,
      unlocksBuildingId: 'royal_tax_office',
    ),
    SkillNodeDefinition(
      id: 'M5_ASSASSIN_WING',
      name: 'Assassin Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Shadow Guild.',
      quadrant: SkillTreeQuadrant.civicCommerce,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['M3_SHADOW_GUILD', 'C4_THRIFTY_ARCHITECT'],
      angleDeg: 34.0,
      radius: 500.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'shadow_guild',
    ),

    // ---------------- Sanctuary & Legacy Quadrant (South) ----------------
    SkillNodeDefinition(
      id: 'P1_WAYFARER_BOOTS',
      name: "Wayfarer's Compass",
      description: '+5% Hero Loot Gold Dropped by Monsters per rank (+15% max).',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 3,
      rankCosts: <int>[8, 12, 16],
      requiredAllNodeIds: <String>['ROOT_STANDARD'],
      angleDeg: 90.0,
      radius: 110.0,
    ),
    SkillNodeDefinition(
      id: 'A2_DEVOUT_VOWS',
      name: 'Devout Vows',
      description: '+5% Potion & Inn Recovery Efficacy per rank (+15% max).',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['P1_WAYFARER_BOOTS'],
      angleDeg: 116.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'P2_CARAVAN_SLOT_3',
      name: '3rd Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity from 2 to 3 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[45],
      requiredAllNodeIds: <String>['P1_WAYFARER_BOOTS'],
      angleDeg: 90.0,
      radius: 215.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P2_VETERAN_MENTORSHIP',
      name: 'Veteran Mentorship',
      description: 'Non-Pioneer recruits gain +5% bonus XP per Pioneer per rank.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 3,
      rankCosts: <int>[12, 16, 22],
      requiredAllNodeIds: <String>['P1_WAYFARER_BOOTS'],
      angleDeg: 64.0,
      radius: 210.0,
    ),
    SkillNodeDefinition(
      id: 'A3_CATHEDRAL',
      name: 'Grand Cathedral Blueprint',
      description: 'Unlocks Grand Cathedral at 3-Star Charter (Lv. 10 High Cleric).',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['A2_DEVOUT_VOWS'],
      angleDeg: 124.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'grand_cathedral',
    ),
    SkillNodeDefinition(
      id: 'P3_RELIC_PEDESTAL_4',
      name: '4th Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots from 3 to 4.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[95],
      requiredAllNodeIds: <String>['P2_CARAVAN_SLOT_3'],
      angleDeg: 108.0,
      radius: 335.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P3_CARAVAN_SLOT_4',
      name: '4th Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity from 3 to 4 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[105],
      requiredAllNodeIds: <String>['P2_CARAVAN_SLOT_3', 'P2_VETERAN_MENTORSHIP'],
      angleDeg: 90.0,
      radius: 325.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'A3_MONASTERY',
      name: 'Monastery Blueprint',
      description: 'Unlocks Monastery at 3-Star Charter (Lv. 10 Battle Monk).',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[40],
      requiredAllNodeIds: <String>['P2_VETERAN_MENTORSHIP'],
      angleDeg: 56.0,
      radius: 325.0,
      isKeystone: true,
      unlocksBuildingId: 'monastery',
    ),
    SkillNodeDefinition(
      id: 'P4_HEIRLOOM_ENCHANT',
      name: 'Heirloom Enchantments',
      description:
          'Pioneers start each run with 20% of their previous highest weapon ATK.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[155],
      requiredAllNodeIds: <String>['P3_CARAVAN_SLOT_4'],
      angleDeg: 90.0,
      radius: 415.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'A5_SAINT_WING',
      name: 'Saint of Dawn Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Grand Cathedral.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['A3_CATHEDRAL', 'P3_RELIC_PEDESTAL_4'],
      angleDeg: 124.0,
      radius: 500.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'grand_cathedral',
    ),
    SkillNodeDefinition(
      id: 'P5_CARAVAN_SLOT_5',
      name: '5th Pioneer Caravan Slot',
      description: 'Increases Pioneer Caravan capacity to maximum 5 heroes.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[210],
      requiredAllNodeIds: <String>['P4_HEIRLOOM_ENCHANT', 'C5_ROYAL_TAX_OFFICE'],
      angleDeg: 96.0,
      radius: 505.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'P5_RELIC_PEDESTAL_5',
      name: '5th Relic Pedestal',
      description: 'Increases active Town Relic Pedestal slots to maximum 5.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[190],
      requiredAllNodeIds: <String>[
        'P3_RELIC_PEDESTAL_4',
        'C4_THRIFTY_ARCHITECT',
      ],
      angleDeg: 78.0,
      radius: 505.0,
      isKeystone: true,
    ),
    SkillNodeDefinition(
      id: 'A5_BRAWLER_WING',
      name: 'Divine Brawler Grandmaster Wing',
      description: 'Unlocks 4-Star Grandmaster Wing for Monastery.',
      quadrant: SkillTreeQuadrant.pioneerSovereign,
      maxRank: 1,
      rankCosts: <int>[130],
      requiredAllNodeIds: <String>['A3_MONASTERY', 'P4_HEIRLOOM_ENCHANT'],
      angleDeg: 56.0,
      radius: 500.0,
      isKeystone: true,
      unlocksGrandmasterWingBuildingId: 'monastery',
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
  int get unlockedNodeCount => _ranks.values.where((int r) => r > 0).length;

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
      physicalAtkBonus: rankOf('M1_WEAPON_DRILLS') * 0.04 +
          rankOf('M2_SAVAGE_CLEAVE') * 0.04,
      hpDefBonus: rankOf('M2_IRON_STANCE') * 0.05 +
          rankOf('M4_BULWARK_DOCTRINE') * 0.05 +
          rankOf('A2_RUNIC_ARMOR') * 0.03,
      speedBonus: rankOf('M2_SWIFT_STRIDE') * 0.05,
      martialSkillPotencyBonus: rankOf('M4_MARTIAL_MASTERY') * 0.05,
      magicHealBonus: rankOf('A1_ARCANE_STUDIES') * 0.04 +
          rankOf('A4_SPELLSTEEL_EDGE') * 0.04,
      cooldownReduction: rankOf('A2_MANA_WELL') * 0.04,
      potionRecoveryBonus: rankOf('A2_DEVOUT_VOWS') * 0.05,
      mysticSkillPotencyBonus: rankOf('A4_MYSTIC_MASTERY') * 0.05,
      seedCapitalGold: rankOf('C1_SEED_CAPITAL') * 250,
      salesTaxBonus: rankOf('C2_MARKET_SAVVY') * 0.05,
      globalXpBonus: rankOf('C2_DRILL_SERGEANT') * 0.06,
      microUpgradeCostDiscount: rankOf('C4_THRIFTY_ARCHITECT') * 0.05,
      lootGoldBonus: rankOf('P1_WAYFARER_BOOTS') * 0.05,
      caravanSlotCapacity: (2 + slotBonus).clamp(2, 5),
      relicPedestalCapacity: (2 + relicSlotBonus).clamp(2, 5),
      veteranMentorshipPerPioneer: rankOf('P2_VETERAN_MENTORSHIP') * 0.05,
      heirloomEnchantUnlocked: hasUnlockedNode('P4_HEIRLOOM_ENCHANT'),
      bossDamageBonus: rankOf('M4_BLOOD_FRENZY') * 0.06 +
          rankOf('A4_LEYLINE_SURGE') * 0.06,
      critChanceBonus: rankOf('M2_SAVAGE_CLEAVE') * 0.03 +
          rankOf('A4_SPELLSTEEL_EDGE') * 0.03,
      shieldPotencyBonus: rankOf('M4_BULWARK_DOCTRINE') * 0.08 +
          rankOf('A2_RUNIC_ARMOR') * 0.10,
    );
  }
}
