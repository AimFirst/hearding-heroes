import 'dart:convert';
import 'dart:math' as math;

import 'dungeon_system.dart';
import 'models.dart';
import 'town_layout.dart';

/// Town Charter rank definition (`1-Star` through `5-Star`).
class CharterTierConfig {
  /// Creates a charter tier configuration.
  const CharterTierConfig({
    required this.starRank,
    required this.title,
    required this.gridSize,
    required this.populationCap,
    required this.goldCost,
    required this.bossShardCost,
    required this.requiredHeroCount,
    required this.requiredHeroLevel,
    required this.requiredCottages,
    required this.unlocksSummary,
  });

  final int starRank;
  final String title;
  final int gridSize;
  final int populationCap;
  final int goldCost;
  final int bossShardCost;
  final int requiredHeroCount;
  final int requiredHeroLevel;
  final int requiredCottages;
  final String unlocksSummary;

  /// Canonical 5-tier GDD Town Charter progression ladder.
  static const List<CharterTierConfig> defaultTiers = <CharterTierConfig>[
    CharterTierConfig(
      starRank: 1,
      title: 'Frontier Camp',
      gridSize: 8,
      populationCap: 4,
      goldCost: 0,
      bossShardCost: 0,
      requiredHeroCount: 0,
      requiredHeroLevel: 1,
      requiredCottages: 0,
      unlocksSummary: '8x8 Town, Pop Cap 4, Ring 1 Perimeter Wilds',
    ),
    CharterTierConfig(
      starRank: 2,
      title: 'Settled Village',
      gridSize: 12,
      populationCap: 8,
      goldCost: 2500,
      bossShardCost: 3,
      requiredHeroCount: 3,
      requiredHeroLevel: 5,
      requiredCottages: 0,
      unlocksSummary:
          '12x12 Town, Pop Cap 8, Cozy Bakery, Hero Cottages, Layout Rearrange & Ring 2',
    ),
    CharterTierConfig(
      starRank: 3,
      title: 'Bustling Town',
      gridSize: 16,
      populationCap: 12,
      goldCost: 10000,
      bossShardCost: 8,
      requiredHeroCount: 6,
      requiredHeroLevel: 10,
      requiredCottages: 2,
      unlocksSummary:
          "16x16 Town, Pop Cap 12, Enchanter's Workshop, Bounty Hall, Gate Watchtower, Steel Gear (Lv.12+)",
    ),
    CharterTierConfig(
      starRank: 4,
      title: 'Trade Hub',
      gridSize: 20,
      populationCap: 16,
      goldCost: 30000,
      bossShardCost: 15,
      requiredHeroCount: 8,
      requiredHeroLevel: 15,
      requiredCottages: 6,
      unlocksSummary:
          '20x20 Town, Pop Cap 16, 16 Houses, Royal Pavilion, Two-Story Manors, Mithril Gear (Lv.18+) & Ring 3',
    ),
    CharterTierConfig(
      starRank: 5,
      title: 'Royal Charter',
      gridSize: 24,
      populationCap: 20,
      goldCost: 100000,
      bossShardCost: 25,
      requiredHeroCount: 12,
      requiredHeroLevel: 18,
      requiredCottages: 10,
      unlocksSummary:
          '24x24 Royal Capital, Pop Cap 20, 20 Houses, Masterwork Domain',
    ),
  ];
}

/// Constructible town building blueprint unlocked via Charter progression.
class BuildingBlueprintConfig {
  /// Creates a constructible building blueprint.
  const BuildingBlueprintConfig({
    required this.id,
    required this.name,
    required this.description,
    required this.footprintWidthTiles,
    required this.footprintHeightTiles,
    required this.kind,
    required this.buildCost,
    required this.requiredCharterStar,
    required this.upgradeId,
    required this.upgradeName,
    required this.upgradeDescription,
    required this.upgradeBaseCost,
    required this.upgradeCostMultiplier,
    required this.upgradeBonusPerLevel,
    this.guildClass,
    this.basePassiveGoldPerMin = 0,
    this.isRepeatable = false,
    this.maxCount = 1,
    this.maxCountByCharter = const <int, int>{},
    this.grandmasterWingCost = 0,
    this.tier2ClassId,
    this.tier3ClassId,
    this.requiredSkillNodeId,
    this.requiredWingSkillNodeId,
  });

  final String id;
  final String name;
  final String description;
  final int footprintWidthTiles;
  final int footprintHeightTiles;
  final BuildingKind kind;
  final HeroRole? guildClass;
  final int buildCost;
  final int requiredCharterStar;
  final int basePassiveGoldPerMin;
  final bool isRepeatable;
  final int maxCount;
  final Map<int, int> maxCountByCharter;
  final int grandmasterWingCost;

  /// Effective maximum instances allowed at [charterStarRank].
  ///
  /// Resolves the highest configured Charter threshold `<= charterStarRank`
  /// in [maxCountByCharter], falling back to [maxCount] when unset.
  int maxCountForCharter(int charterStarRank) {
    if (maxCountByCharter.isEmpty) {
      return maxCount;
    }
    int bestStar = -1;
    int resolved = maxCount;
    for (final MapEntry<int, int> entry in maxCountByCharter.entries) {
      if (entry.key <= charterStarRank && entry.key > bestStar) {
        bestStar = entry.key;
        resolved = entry.value;
      }
    }
    return resolved;
  }
  final HeroClassId? tier2ClassId;
  final HeroClassId? tier3ClassId;
  final String? requiredSkillNodeId;
  final String? requiredWingSkillNodeId;
  final String upgradeId;
  final String upgradeName;
  final String upgradeDescription;
  final int upgradeBaseCost;
  final double upgradeCostMultiplier;
  final double upgradeBonusPerLevel;

  /// Instantiates a [BuildingState] placed at [position] with [instanceId].
  BuildingState toState({
    required String instanceId,
    required Vector2 position,
  }) {
    return BuildingState(
      id: instanceId,
      name: name,
      footprintWidthTiles: footprintWidthTiles,
      footprintHeightTiles: footprintHeightTiles,
      position: position.clone(),
      kind: kind,
      housingTier: HousingTier.emptyLot,
      basePassiveGoldPerMin: basePassiveGoldPerMin,
      guildClass: guildClass,
      upgradeId: upgradeId,
      upgradeName: upgradeName,
      upgradeDescription: upgradeDescription,
      upgradeBaseCost: upgradeBaseCost,
      upgradeCostMultiplier: upgradeCostMultiplier,
      upgradeBonusPerLevel: upgradeBonusPerLevel,
      grandmasterWingCost: grandmasterWingCost,
      tier2ClassId: tier2ClassId,
      tier3ClassId: tier3ClassId,
    );
  }

  /// Canonical v0.2 buildable town structures & residential lots.
  static const List<BuildingBlueprintConfig> defaultV02Catalog =
      <BuildingBlueprintConfig>[
    BuildingBlueprintConfig(
      id: 'scouts_lodge',
      name: "Scout's Lodge",
      description: 'Guild Hall for Scouts. Researches ranged & marksmanship skills.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.guild,
      guildClass: HeroRole.scout,
      buildCost: 120,
      requiredCharterStar: 1,
      basePassiveGoldPerMin: 54,
      upgradeId: 'fletching_bench',
      upgradeName: 'Fletching Bench',
      upgradeDescription: '+0.5% Scout crit & skill damage per level',
      upgradeBaseCost: 55,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'acolytes_chapel',
      name: "Acolyte's Chapel",
      description: 'Guild Hall for Acolytes. Researches healing & blessing tomes.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.guild,
      guildClass: HeroRole.acolyte,
      buildCost: 120,
      requiredCharterStar: 1,
      basePassiveGoldPerMin: 54,
      upgradeId: 'sacred_incense',
      upgradeName: 'Sacred Incense',
      upgradeDescription: '+0.5% healing & ward potency per level',
      upgradeBaseCost: 55,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'cozy_bakery',
      name: 'Cozy Bakery',
      description: 'Sells warm pastries granting heroes combat & travel haste.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.service,
      buildCost: 250,
      requiredCharterStar: 2,
      basePassiveGoldPerMin: 96,
      upgradeId: 'warm_ovens',
      upgradeName: 'Warm Ovens',
      upgradeDescription: '+0.5% pastry haste & duration per level',
      upgradeBaseCost: 65,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'hero_residential_lot',
      name: 'Hero Residential Lot',
      description:
          'Open 1x1 parcel. Heroes claim it to build a Cottage (+15% recovery & rent).',
      footprintWidthTiles: 1,
      footprintHeightTiles: 1,
      kind: BuildingKind.residentialLot,
      buildCost: 150,
      requiredCharterStar: 2,
      basePassiveGoldPerMin: 72,
      isRepeatable: true,
      maxCount: 12,
      maxCountByCharter: <int, int>{2: 12, 3: 12, 4: 16, 5: 20},
      upgradeId: 'garden_upkeep',
      upgradeName: 'Garden Upkeep',
      upgradeDescription: '+0.5% neighborhood charm & rent value per level',
      upgradeBaseCost: 45,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
  ];

  /// Canonical v0.3 buildable catalog adding the 8 Class Specialization Halls.
  static const List<BuildingBlueprintConfig> defaultV03Catalog =
      <BuildingBlueprintConfig>[
    ...defaultV02Catalog,
    BuildingBlueprintConfig(
      id: 'paladin_barracks',
      name: 'Paladin Barracks',
      description: 'Promotes Lv.10 Squires to Paladin (Lv.20 Templar Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.squire,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.paladin,
      tier3ClassId: HeroClassId.templarVanguard,
      upgradeId: 'bastion_drills',
      upgradeName: 'Bastion Drills',
      upgradeDescription: '+0.5% Paladin armor & shield potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'berserker_pit',
      name: 'Berserker Pit',
      description: 'Promotes Lv.10 Squires to Berserker (Lv.20 Juggernaut Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.squire,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.berserker,
      tier3ClassId: HeroClassId.juggernautMarauder,
      upgradeId: 'frenzy_sparring',
      upgradeName: 'Frenzy Sparring',
      upgradeDescription: '+0.5% Berserker cleave potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'archery_range',
      name: 'Archery Range',
      description: 'Promotes Lv.10 Scouts to Sharpshooter (Lv.20 Hawkeye Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.scout,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.sharpshooter,
      tier3ClassId: HeroClassId.hawkeyeRanger,
      upgradeId: 'wind_sighting',
      upgradeName: 'Wind Sighting',
      upgradeDescription: '+0.5% Sharpshooter precision per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'shadow_guild',
      name: 'Shadow Guild',
      description: 'Promotes Lv.10 Scouts to Treasure Hunter (Lv.20 Assassin Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.scout,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.treasureHunter,
      tier3ClassId: HeroClassId.shadowAssassin,
      upgradeId: 'vault_heists',
      upgradeName: 'Vault Heists',
      upgradeDescription: '+0.5% Shadow strike potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'arcane_observatory',
      name: 'Arcane Observatory',
      description: 'Promotes Lv.10 Apprentices to Archmage (Lv.20 Elementalist Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.apprentice,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.archmage,
      tier3ClassId: HeroClassId.elementalistSovereign,
      upgradeId: 'starlight_lens',
      upgradeName: 'Starlight Lens',
      upgradeDescription: '+0.5% Archmage spell potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'runic_forge',
      name: 'Runic Forge',
      description: 'Promotes Lv.10 Apprentices to Spellblade (Lv.20 Arcane Knight Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.apprentice,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.spellblade,
      tier3ClassId: HeroClassId.arcaneKnight,
      upgradeId: 'runic_quenching',
      upgradeName: 'Runic Quenching',
      upgradeDescription: '+0.5% Spellblade barrier & slash per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'grand_cathedral',
      name: 'Grand Cathedral',
      description: 'Promotes Lv.10 Acolytes to High Cleric (Lv.20 Saint of Dawn Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.acolyte,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.highCleric,
      tier3ClassId: HeroClassId.saintOfDawn,
      upgradeId: 'sunlit_relics',
      upgradeName: 'Sunlit Relics',
      upgradeDescription: '+0.5% Cathedral healing & cleanse per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'monastery',
      name: 'Monastery',
      description: 'Promotes Lv.10 Acolytes to Battle Monk (Lv.20 Divine Brawler Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.acolyte,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.battleMonk,
      tier3ClassId: HeroClassId.divineBrawler,
      upgradeId: 'iron_palm_katas',
      upgradeName: 'Iron Palm Katas',
      upgradeDescription: '+0.5% Monk strike & Ki potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
  ];

  /// Canonical v0.4 buildable catalog adding Civic & Commerce buildings and
  /// Radial Royal Guild Skill Tree node gating for specialization halls & wings.
  static const List<BuildingBlueprintConfig> defaultV04Catalog =
      <BuildingBlueprintConfig>[
    ...defaultV02Catalog,
    BuildingBlueprintConfig(
      id: 'guild_training_yard',
      name: 'Guild Training Yard',
      description:
          '+0.5% town-wide XP per level. At 3★, recruits arrive at Level 5!',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.service,
      buildCost: 400,
      requiredCharterStar: 2,
      basePassiveGoldPerMin: 75,
      requiredSkillNodeId: 'C3_TRAINING_YARD',
      upgradeId: 'combat_curriculum',
      upgradeName: 'Combat Curriculum',
      upgradeDescription: '+0.5% town-wide kill XP gain per level',
      upgradeBaseCost: 70,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'grand_marketplace',
      name: 'Grand Marketplace',
      description:
          'Bustling commercial bazaar; at 4★ hosts periodic Merchant Caravans.',
      footprintWidthTiles: 4,
      footprintHeightTiles: 4,
      kind: BuildingKind.service,
      buildCost: 950,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 240,
      requiredSkillNodeId: 'C3_GRAND_MARKET',
      upgradeId: 'trade_tariffs',
      upgradeName: 'Trade Tariffs',
      upgradeDescription: '+0.5% passive Treasury trade yield per level',
      upgradeBaseCost: 95,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'enchanters_workshop',
      name: "Enchanter's Workshop",
      description:
          'Sells enchanted Charms boosting ATK, DEF, HP & monster gold drops.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.service,
      buildCost: 420,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 65,
      upgradeId: 'arcane_etching',
      upgradeName: 'Arcane Etching',
      upgradeDescription: '+0.5% equipped charm stat & gold potency per level',
      upgradeBaseCost: 75,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'gate_watchtower',
      name: 'Gate Watchtower',
      description:
          'Fires watchfire bolts during Frontier Sieges & slows gate breach by 35%.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.service,
      buildCost: 480,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 60,
      upgradeId: 'watchfire_ballistas',
      upgradeName: 'Watchfire Ballistas',
      upgradeDescription: '+1.0% siege volley damage per level',
      upgradeBaseCost: 80,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.01,
    ),
    BuildingBlueprintConfig(
      id: 'bounty_hall',
      name: 'Bounty Hall',
      description:
          'Posts rotating Wanted Contracts paying Boss Shards, Starlight Polish & gold.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.service,
      buildCost: 380,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 55,
      upgradeId: 'guild_ledgers',
      upgradeName: 'Guild Ledgers',
      upgradeDescription: '+0.5% Wanted Contract gold payout per level',
      upgradeBaseCost: 70,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'royal_pavilion',
      name: 'Royal Festival Pavilion',
      description:
          'Hosts timed Town Festivals: Heroic Feast, Market Day & Starlight Lure.',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.service,
      buildCost: 1100,
      requiredCharterStar: 4,
      basePassiveGoldPerMin: 110,
      upgradeId: 'festival_lanterns',
      upgradeName: 'Festival Lanterns',
      upgradeDescription: '+0.5% Town Festival duration per level',
      upgradeBaseCost: 95,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'royal_tax_office',
      name: 'Royal Tax Office',
      description: 'Amplifies shop sales tax cuts & Treasury efficiency.',
      footprintWidthTiles: 2,
      footprintHeightTiles: 2,
      kind: BuildingKind.service,
      buildCost: 1500,
      requiredCharterStar: 4,
      basePassiveGoldPerMin: 180,
      requiredSkillNodeId: 'C5_ROYAL_TAX_OFFICE',
      upgradeId: 'creative_accounting',
      upgradeName: 'Creative Accounting',
      upgradeDescription: '+0.5% town sales tax cut per level',
      upgradeBaseCost: 110,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'paladin_barracks',
      name: 'Paladin Barracks',
      description: 'Promotes Lv.10 Squires to Paladin (Lv.20 Templar Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.squire,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.paladin,
      tier3ClassId: HeroClassId.templarVanguard,
      requiredSkillNodeId: 'M3_PALADIN_HALL',
      requiredWingSkillNodeId: 'M5_TEMPLAR_WING',
      upgradeId: 'bastion_drills',
      upgradeName: 'Bastion Drills',
      upgradeDescription: '+0.5% Paladin armor & shield potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'berserker_pit',
      name: 'Berserker Pit',
      description: 'Promotes Lv.10 Squires to Berserker (Lv.20 Juggernaut Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.squire,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.berserker,
      tier3ClassId: HeroClassId.juggernautMarauder,
      requiredSkillNodeId: 'M3_BERSERKER_PIT',
      requiredWingSkillNodeId: 'M5_JUGGERNAUT_WING',
      upgradeId: 'frenzy_sparring',
      upgradeName: 'Frenzy Sparring',
      upgradeDescription: '+0.5% Berserker cleave potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'archery_range',
      name: 'Archery Range',
      description: 'Promotes Lv.10 Scouts to Sharpshooter (Lv.20 Hawkeye Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.scout,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.sharpshooter,
      tier3ClassId: HeroClassId.hawkeyeRanger,
      requiredSkillNodeId: 'M3_ARCHERY_RANGE',
      requiredWingSkillNodeId: 'M5_HAWKEYE_WING',
      upgradeId: 'wind_sighting',
      upgradeName: 'Wind Sighting',
      upgradeDescription: '+0.5% Sharpshooter precision per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'shadow_guild',
      name: 'Shadow Guild',
      description: 'Promotes Lv.10 Scouts to Treasure Hunter (Lv.20 Assassin Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.scout,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.treasureHunter,
      tier3ClassId: HeroClassId.shadowAssassin,
      requiredSkillNodeId: 'M3_SHADOW_GUILD',
      requiredWingSkillNodeId: 'M5_ASSASSIN_WING',
      upgradeId: 'vault_heists',
      upgradeName: 'Vault Heists',
      upgradeDescription: '+0.5% Shadow strike potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'arcane_observatory',
      name: 'Arcane Observatory',
      description: 'Promotes Lv.10 Apprentices to Archmage (Lv.20 Elementalist Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.apprentice,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.archmage,
      tier3ClassId: HeroClassId.elementalistSovereign,
      requiredSkillNodeId: 'A3_ARCANE_OBS',
      requiredWingSkillNodeId: 'A5_ELEMENTALIST_WING',
      upgradeId: 'starlight_lens',
      upgradeName: 'Starlight Lens',
      upgradeDescription: '+0.5% Archmage spell potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'runic_forge',
      name: 'Runic Forge',
      description: 'Promotes Lv.10 Apprentices to Spellblade (Lv.20 Arcane Knight Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.apprentice,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.spellblade,
      tier3ClassId: HeroClassId.arcaneKnight,
      requiredSkillNodeId: 'A3_RUNIC_FORGE',
      requiredWingSkillNodeId: 'A5_ARCANE_KNIGHT_WING',
      upgradeId: 'runic_quenching',
      upgradeName: 'Runic Quenching',
      upgradeDescription: '+0.5% Spellblade barrier & slash per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'grand_cathedral',
      name: 'Grand Cathedral',
      description: 'Promotes Lv.10 Acolytes to High Cleric (Lv.20 Saint of Dawn Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.acolyte,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.highCleric,
      tier3ClassId: HeroClassId.saintOfDawn,
      requiredSkillNodeId: 'A3_CATHEDRAL',
      requiredWingSkillNodeId: 'A5_SAINT_WING',
      upgradeId: 'sunlit_relics',
      upgradeName: 'Sunlit Relics',
      upgradeDescription: '+0.5% Cathedral healing & cleanse per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
    BuildingBlueprintConfig(
      id: 'monastery',
      name: 'Monastery',
      description: 'Promotes Lv.10 Acolytes to Battle Monk (Lv.20 Divine Brawler Wing).',
      footprintWidthTiles: 3,
      footprintHeightTiles: 3,
      kind: BuildingKind.specializationHall,
      guildClass: HeroRole.acolyte,
      buildCost: 650,
      requiredCharterStar: 3,
      basePassiveGoldPerMin: 120,
      grandmasterWingCost: 1400,
      tier2ClassId: HeroClassId.battleMonk,
      tier3ClassId: HeroClassId.divineBrawler,
      requiredSkillNodeId: 'A3_MONASTERY',
      requiredWingSkillNodeId: 'A5_BRAWLER_WING',
      upgradeId: 'iron_palm_katas',
      upgradeName: 'Iron Palm Katas',
      upgradeDescription: '+0.5% Monk strike & Ki potency per level',
      upgradeBaseCost: 85,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    ),
  ];
}

/// Core simulation tuning parameters loaded from `v01_config.json`.
class SimulationRulesConfig {
  /// Creates simulation rules config.
  const SimulationRulesConfig({
    required this.startingTreasuryGold,
    required this.baseSalesTaxCut,
    required this.xpCurveBase,
    required this.xpCurveExponent,
    required this.bagReturnThresholdGold,
    required this.hotCocoaRecoveryFee,
    required this.baseNapSecondsPerLevel,
    required this.rescueCartSpeedPxPerSec,
    required this.bountyFlagCost,
    required this.bountyBonusReward,
  });

  final int startingTreasuryGold;
  final double baseSalesTaxCut;
  final int xpCurveBase;
  final double xpCurveExponent;
  final int bagReturnThresholdGold;
  final int hotCocoaRecoveryFee;
  final double baseNapSecondsPerLevel;
  final double rescueCartSpeedPxPerSec;
  final int bountyFlagCost;
  final int bountyBonusReward;
}

/// Unified `1600 x 1600` world geometry and camera bounds config.
class WorldConfig {
  /// Creates world geometry config.
  const WorldConfig({
    required this.width,
    required this.height,
    required this.townCenter,
    required this.townGridSize,
    required this.tileSize,
    required this.southGate,
    required this.eastGate,
    required this.cameraStart,
    required this.minZoom,
    required this.maxZoom,
  });

  final double width;
  final double height;
  final Vector2 townCenter;
  final int townGridSize;
  final double tileSize;
  final Vector2 southGate;
  final Vector2 eastGate;
  final Vector2 cameraStart;
  final double minZoom;
  final double maxZoom;

  /// Half-width of the walled town enclosure in logical units.
  double get townHalfExtent => (townGridSize * tileSize) / 2.0;

  /// Minimum X coordinate of the town enclosure.
  double get townMinX => townCenter.x - townHalfExtent;

  /// Maximum X coordinate of the town enclosure.
  double get townMaxX => townCenter.x + townHalfExtent;

  /// Minimum Y coordinate of the town enclosure.
  double get townMinY => townCenter.y - townHalfExtent;

  /// Maximum Y coordinate of the town enclosure.
  double get townMaxY => townCenter.y + townHalfExtent;

  /// Returns `true` when [point] lies inside the walled town interior.
  bool isInsideTown(Vector2 point) {
    return point.x >= townMinX &&
        point.x <= townMaxX &&
        point.y >= townMinY &&
        point.y <= townMaxY;
  }

  /// Dynamic half-extent for an expanded Charter [gridSize].
  double halfExtentForGrid(int gridSize) => (gridSize * tileSize) / 2.0;

  /// Dynamic town minimum X for [gridSize].
  double minXForGrid(int gridSize) => townCenter.x - halfExtentForGrid(gridSize);

  /// Dynamic town maximum X for [gridSize].
  double maxXForGrid(int gridSize) => townCenter.x + halfExtentForGrid(gridSize);

  /// Dynamic town minimum Y for [gridSize].
  double minYForGrid(int gridSize) => townCenter.y - halfExtentForGrid(gridSize);

  /// Dynamic town maximum Y for [gridSize].
  double maxYForGrid(int gridSize) => townCenter.y + halfExtentForGrid(gridSize);

  /// Dynamic North Gate center for [gridSize].
  Vector2 northGateForGrid(int gridSize) =>
      Vector2(townCenter.x, minYForGrid(gridSize));

  /// Dynamic South Gate center for [gridSize].
  Vector2 southGateForGrid(int gridSize) =>
      Vector2(townCenter.x, maxYForGrid(gridSize));

  /// Dynamic East Gate center for [gridSize].
  Vector2 eastGateForGrid(int gridSize) =>
      Vector2(maxXForGrid(gridSize), townCenter.y);

  /// Dynamic West Gate center for [gridSize].
  Vector2 westGateForGrid(int gridSize) =>
      Vector2(minXForGrid(gridSize), townCenter.y);

  /// Dynamic world position for any cardinal [gate] at [gridSize].
  Vector2 gatePositionForGrid(CardinalGate gate, int gridSize) => switch (gate) {
        CardinalGate.north => northGateForGrid(gridSize),
        CardinalGate.south => southGateForGrid(gridSize),
        CardinalGate.east => eastGateForGrid(gridSize),
        CardinalGate.west => westGateForGrid(gridSize),
      };

  /// All four cardinal gate centers `(N, S, E, W)` for [gridSize].
  List<Vector2> allGatesForGrid(int gridSize) => <Vector2>[
        northGateForGrid(gridSize),
        southGateForGrid(gridSize),
        eastGateForGrid(gridSize),
        westGateForGrid(gridSize),
      ];

  /// Returns `true` when [point] lies inside the [gridSize] town interior.
  bool isInsideTownForGrid(Vector2 point, int gridSize) {
    return point.x >= minXForGrid(gridSize) &&
        point.x <= maxXForGrid(gridSize) &&
        point.y >= minYForGrid(gridSize) &&
        point.y <= maxYForGrid(gridSize);
  }
}

/// Building blueprint configuration.
class BuildingConfig {
  /// Creates a building blueprint config.
  const BuildingConfig({
    required this.id,
    required this.name,
    required this.footprintWidthTiles,
    required this.footprintHeightTiles,
    required this.position,
    required this.upgradeId,
    required this.upgradeName,
    required this.upgradeDescription,
    required this.upgradeBaseCost,
    required this.upgradeCostMultiplier,
    required this.upgradeBonusPerLevel,
    this.kind = BuildingKind.service,
    this.guildClass,
    this.basePassiveGoldPerMin = 0,
  });

  final String id;
  final String name;
  final int footprintWidthTiles;
  final int footprintHeightTiles;
  final Vector2 position;
  final BuildingKind kind;
  final HeroRole? guildClass;
  final int basePassiveGoldPerMin;
  final String upgradeId;
  final String upgradeName;
  final String upgradeDescription;
  final int upgradeBaseCost;
  final double upgradeCostMultiplier;
  final double upgradeBonusPerLevel;

  /// Instantiates a mutable [BuildingState] from this config.
  BuildingState toState() {
    return BuildingState(
      id: id,
      name: name,
      footprintWidthTiles: footprintWidthTiles,
      footprintHeightTiles: footprintHeightTiles,
      position: position.clone(),
      kind: guildClass != null ? BuildingKind.guild : kind,
      basePassiveGoldPerMin: basePassiveGoldPerMin,
      guildClass: guildClass,
      upgradeId: upgradeId,
      upgradeName: upgradeName,
      upgradeDescription: upgradeDescription,
      upgradeBaseCost: upgradeBaseCost,
      upgradeCostMultiplier: upgradeCostMultiplier,
      upgradeBonusPerLevel: upgradeBonusPerLevel,
    );
  }
}

/// Base class tuning profile loaded from `v01_config.json`.
class HeroClassConfig {
  /// Creates a hero class profile.
  const HeroClassConfig({
    required this.role,
    required this.displayName,
    required this.aiRole,
    required this.baseHp,
    required this.baseMp,
    required this.baseAtk,
    required this.baseDef,
    required this.moveSpeedPxPerSec,
    required this.attackRangePx,
    required this.kiteMinDistancePx,
    required this.attackIntervalSec,
    required this.potionHpThreshold,
    required this.fleeHpThreshold,
    required this.maxPotions,
  });

  final HeroRole role;
  final String displayName;
  final CombatAiRole aiRole;
  final int baseHp;
  final int baseMp;
  final int baseAtk;
  final int baseDef;
  final double moveSpeedPxPerSec;
  final double attackRangePx;
  final double kiteMinDistancePx;
  final double attackIntervalSec;
  final double potionHpThreshold;
  final double fleeHpThreshold;
  final int maxPotions;
}

/// Starting hero roster entry loaded from `v01_config.json`.
class StartingHeroConfig {
  /// Creates a starting hero config entry.
  const StartingHeroConfig({
    required this.id,
    required this.name,
    required this.heroClass,
    required this.level,
    required this.pocketGold,
    required this.trait,
    this.rarity = HeroRarity.common,
  });

  final String id;
  final String name;
  final HeroRole heroClass;
  final int level;
  final int pocketGold;
  final PersonalityTrait trait;
  final HeroRarity rarity;
}

/// Data-driven tuning configuration for the Inn Tavern Recruitment Board and
/// Hero Rarity odds/multipliers (GDD §4.8 & §11.6).
class TavernRecruitmentConfig {
  /// Creates a Tavern recruitment configuration.
  const TavernRecruitmentConfig({
    required this.visitorSlots,
    required this.maxPinnedVisitors,
    required this.rotationMinSec,
    required this.rotationMaxSec,
    required this.baseHireCost,
    required this.rosterSizeCostStep,
    required this.starterRosterFloor,
    required this.baseRefreshCost,
    required this.refreshCostMultiplier,
    required this.rarities,
    required this.charterOdds,
    this.charterRefreshBaseCosts = defaultCharterRefreshBaseCosts,
    this.buzzPityThreshold = 10,
  });

  /// Canonical GDD §4.8 / §11.6 defaults with Charter-scaled refresh costs,
  /// `1.5x` ramp, and `0 / 10` Tavern Buzz pity guarantee.
  const TavernRecruitmentConfig.defaults()
      : visitorSlots = 3,
        maxPinnedVisitors = 1,
        rotationMinSec = 45.0,
        rotationMaxSec = 60.0,
        baseHireCost = 50,
        rosterSizeCostStep = 0.15,
        starterRosterFloor = 2,
        baseRefreshCost = 25,
        refreshCostMultiplier = 1.5,
        rarities = HeroRarityCatalog.defaults,
        charterOdds = defaultCharterOdds,
        charterRefreshBaseCosts = defaultCharterRefreshBaseCosts,
        buzzPityThreshold = 10;

  /// Charter-scaled base Treasury gold costs for manual Tavern refreshes (`v0.7`).
  static const Map<int, int> defaultCharterRefreshBaseCosts = <int, int>{
    1: 25,
    2: 75,
    3: 250,
    4: 800,
    5: 2500,
  };

  /// Default Charter-scaled rarity probability table (`1★` through `5★`, `v0.7`).
  static const Map<int, Map<HeroRarity, double>> defaultCharterOdds =
      <int, Map<HeroRarity, double>>{
    1: <HeroRarity, double>{
      HeroRarity.common: 0.89,
      HeroRarity.rare: 0.10,
      HeroRarity.epic: 0.01,
      HeroRarity.legendary: 0.0,
      HeroRarity.mythic: 0.0,
    },
    2: <HeroRarity, double>{
      HeroRarity.common: 0.785,
      HeroRarity.rare: 0.175,
      HeroRarity.epic: 0.0375,
      HeroRarity.legendary: 0.0025,
      HeroRarity.mythic: 0.0,
    },
    3: <HeroRarity, double>{
      HeroRarity.common: 0.6615,
      HeroRarity.rare: 0.24,
      HeroRarity.epic: 0.09,
      HeroRarity.legendary: 0.0075,
      HeroRarity.mythic: 0.001,
    },
    4: <HeroRarity, double>{
      HeroRarity.common: 0.5475,
      HeroRarity.rare: 0.29,
      HeroRarity.epic: 0.14,
      HeroRarity.legendary: 0.02,
      HeroRarity.mythic: 0.0025,
    },
    5: <HeroRarity, double>{
      HeroRarity.common: 0.435,
      HeroRarity.rare: 0.33,
      HeroRarity.epic: 0.19,
      HeroRarity.legendary: 0.04,
      HeroRarity.mythic: 0.005,
    },
  };

  /// Number of concurrent prospective applicants shown at the Inn.
  final int visitorSlots;

  /// Maximum applicants the player may pin across refreshes.
  final int maxPinnedVisitors;

  /// Minimum natural rotation timer in seconds.
  final double rotationMinSec;

  /// Maximum natural rotation timer in seconds.
  final double rotationMaxSec;

  /// Base hiring cost in Treasury gold for a Common 3rd hero.
  final int baseHireCost;

  /// Roster-size scaling step per hero above [starterRosterFloor].
  final double rosterSizeCostStep;

  /// Minimum starter hero count guaranteed at run start & prestige padding.
  final int starterRosterFloor;

  /// Base Treasury gold cost for a manual Tavern refresh.
  final int baseRefreshCost;

  /// Exponential multiplier applied to consecutive manual refreshes.
  final double refreshCostMultiplier;

  /// Per-tier rarity stat, XP, rent, cost, and starting-level tuning.
  final Map<HeroRarity, HeroRarityTierConfig> rarities;

  /// Rarity roll probabilities keyed by Town Charter Star Rank (`1..5`).
  final Map<int, Map<HeroRarity, double>> charterOdds;

  /// Charter-scaled base manual Tavern refresh costs keyed by Star Rank (`1..5`).
  final Map<int, int> charterRefreshBaseCosts;

  /// Consecutive manual refreshes required to trigger the Tavern Buzz guarantee.
  final int buzzPityThreshold;

  /// Returns the tier config for [rarity], falling back to canonical defaults.
  HeroRarityTierConfig tierConfig(HeroRarity rarity) =>
      rarities[rarity] ?? HeroRarityCatalog.byRarity(rarity);

  /// Returns the base manual refresh gold cost for [charterStarRank] (`1..5`).
  int baseRefreshCostForCharter(int charterStarRank) {
    final int clamped = charterStarRank.clamp(1, 5);
    return charterRefreshBaseCosts[clamped] ??
        defaultCharterRefreshBaseCosts[clamped] ??
        baseRefreshCost;
  }

  /// Returns the Tavern Buzz guaranteed minimum rarity for [charterStarRank]:
  /// `1★`: Rare+, `2★–3★`: Epic+, `4★–5★`: Legendary+.
  HeroRarity buzzPityRarityForCharter(int charterStarRank) {
    final int clamped = charterStarRank.clamp(1, 5);
    if (clamped <= 1) {
      return HeroRarity.rare;
    }
    if (clamped <= 3) {
      return HeroRarity.epic;
    }
    return HeroRarity.legendary;
  }

  /// Returns rarity odds for [charterStarRank] clamped to `1..5`.
  Map<HeroRarity, double> oddsForCharter(int charterStarRank) {
    final int clamped = charterStarRank.clamp(1, 5);
    return charterOdds[clamped] ??
        defaultCharterOdds[clamped] ??
        defaultCharterOdds[1]!;
  }
}

/// Monster archetype definition loaded from config JSON.
class MonsterArchetypeConfig {
  /// Creates a monster archetype config.
  const MonsterArchetypeConfig({
    required this.id,
    required this.name,
    required this.level,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.moveSpeedPxPerSec,
    required this.attackIntervalSec,
    required this.xpReward,
    required this.goldDrop,
    this.ring = 1,
    this.visualScale = 1.0,
    this.isElite = false,
    this.signatureSkillId,
    this.signatureCooldownSec = 8.0,
    this.attackRangePx = 46.0,
    this.bossShardDropChance = 0.0,
    this.bossShardDropCount = 1,
  });

  final String id;
  final String name;
  final int level;
  final int maxHp;
  final int atk;
  final int def;
  final double moveSpeedPxPerSec;
  final double attackIntervalSec;
  final int xpReward;
  final int goldDrop;
  final int ring;
  final double visualScale;
  final bool isElite;
  final String? signatureSkillId;
  final double signatureCooldownSec;
  final double attackRangePx;
  final double bossShardDropChance;
  final int bossShardDropCount;
}

/// Monster camp placement and respawn config.
class MonsterCampConfig {
  /// Creates a monster camp config.
  const MonsterCampConfig({
    required this.id,
    required this.monsterId,
    required this.position,
    required this.spawnCount,
    required this.respawnDelaySec,
    this.ring = 1,
    this.requiredCharterStar = 1,
  });

  final String id;
  final String monsterId;
  final Vector2 position;
  final int spawnCount;
  final double respawnDelaySec;
  final int ring;
  final int requiredCharterStar;
}

/// Strongly-typed, schema-validated configuration for Herding Heroes.
class GameConfig {
  /// Creates a validated game configuration.
  const GameConfig({
    required this.version,
    required this.simulation,
    required this.world,
    required this.buildings,
    required this.classes,
    required this.startingHeroes,
    required this.items,
    required this.skills,
    required this.monsters,
    required this.monsterCamps,
    this.charterTiers = CharterTierConfig.defaultTiers,
    this.buildableCatalog = BuildingBlueprintConfig.defaultV02Catalog,
    this.dungeons = const <DungeonConfig>[],
    this.tavernRecruitment = const TavernRecruitmentConfig.defaults(),
  });

  final String version;
  final SimulationRulesConfig simulation;
  final WorldConfig world;
  final List<BuildingConfig> buildings;
  final Map<HeroRole, HeroClassConfig> classes;
  final List<StartingHeroConfig> startingHeroes;
  final List<ItemDefinition> items;
  final List<SkillDefinition> skills;
  final Map<String, MonsterArchetypeConfig> monsters;
  final List<MonsterCampConfig> monsterCamps;
  final List<CharterTierConfig> charterTiers;
  final List<BuildingBlueprintConfig> buildableCatalog;
  final List<DungeonConfig> dungeons;
  final TavernRecruitmentConfig tavernRecruitment;

  /// Parses and validates a JSON string from `assets/data/v01_config.json`.
  factory GameConfig.fromJsonString(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Root v01_config.json must be a JSON object.');
    }
    return GameConfig.fromJson(decoded);
  }

  /// Parses and validates a decoded JSON map, clamping numeric bounds safely.
  factory GameConfig.fromJson(Map<String, Object?> json) {
    final String version = _reqString(json, 'version');
    final Map<String, Object?> simMap = _reqMap(json, 'simulation');
    final Map<String, Object?> worldMap = _reqMap(json, 'world');

    final double minZoom = _reqDouble(worldMap, 'minZoom', min: 0.25, max: 1.5);
    final double maxZoom =
        _reqDouble(worldMap, 'maxZoom', min: minZoom, max: 4.0);

    final SimulationRulesConfig simulation = SimulationRulesConfig(
      startingTreasuryGold: _reqInt(simMap, 'startingTreasuryGold', min: 0),
      baseSalesTaxCut: _reqDouble(simMap, 'baseSalesTaxCut', min: 0.0, max: 0.9),
      xpCurveBase: _reqInt(simMap, 'xpCurveBase', min: 1),
      xpCurveExponent: _reqDouble(simMap, 'xpCurveExponent', min: 1.0, max: 5.0),
      bagReturnThresholdGold:
          _reqInt(simMap, 'bagReturnThresholdGold', min: 1),
      hotCocoaRecoveryFee: _reqInt(simMap, 'hotCocoaRecoveryFee', min: 0),
      baseNapSecondsPerLevel:
          _reqDouble(simMap, 'baseNapSecondsPerLevel', min: 0.5, max: 120.0),
      rescueCartSpeedPxPerSec:
          _reqDouble(simMap, 'rescueCartSpeedPxPerSec', min: 20.0, max: 2000.0),
      bountyFlagCost: _reqInt(simMap, 'bountyFlagCost', min: 0),
      bountyBonusReward: _reqInt(simMap, 'bountyBonusReward', min: 0),
    );

    final WorldConfig world = WorldConfig(
      width: _reqDouble(worldMap, 'width', min: 256.0, max: 10000.0),
      height: _reqDouble(worldMap, 'height', min: 256.0, max: 10000.0),
      townCenter: _reqVector2(worldMap, 'townCenter'),
      townGridSize: _reqInt(worldMap, 'townGridSize', min: 2, max: 64),
      tileSize: _reqDouble(worldMap, 'tileSize', min: 16.0, max: 256.0),
      southGate: _reqVector2(worldMap, 'southGate'),
      eastGate: _reqVector2(worldMap, 'eastGate'),
      cameraStart: _reqVector2(worldMap, 'cameraStart'),
      minZoom: minZoom,
      maxZoom: maxZoom,
    );

    final List<BuildingConfig> buildings = _reqList(json, 'buildings')
        .map(_parseBuilding)
        .toList(growable: false);

    final Map<String, Object?> classesMap = _reqMap(json, 'classes');
    final Map<HeroRole, HeroClassConfig> classes = <HeroRole, HeroClassConfig>{};
    for (final MapEntry<String, Object?> entry in classesMap.entries) {
      final HeroRole role = _parseHeroRole(entry.key);
      final Map<String, Object?> clsMap = _asMap(entry.value, 'classes.${entry.key}');
      classes[role] = HeroClassConfig(
        role: role,
        displayName: _reqString(clsMap, 'displayName'),
        aiRole: _parseAiRole(_reqString(clsMap, 'aiRole')),
        baseHp: _reqInt(clsMap, 'baseHp', min: 1),
        baseMp: _reqInt(clsMap, 'baseMp', min: 0),
        baseAtk: _reqInt(clsMap, 'baseAtk', min: 1),
        baseDef: _reqInt(clsMap, 'baseDef', min: 0),
        moveSpeedPxPerSec:
            _reqDouble(clsMap, 'moveSpeedPxPerSec', min: 10.0, max: 1000.0),
        attackRangePx:
            _reqDouble(clsMap, 'attackRangePx', min: 10.0, max: 1000.0),
        kiteMinDistancePx:
            _optDouble(clsMap, 'kiteMinDistancePx', defaultValue: 0.0, min: 0.0),
        attackIntervalSec:
            _reqDouble(clsMap, 'attackIntervalSec', min: 0.1, max: 10.0),
        potionHpThreshold:
            _reqDouble(clsMap, 'potionHpThreshold', min: 0.0, max: 0.99),
        fleeHpThreshold:
            _reqDouble(clsMap, 'fleeHpThreshold', min: 0.0, max: 0.99),
        maxPotions: _reqInt(clsMap, 'maxPotions', min: 0, max: 20),
      );
    }

    final List<StartingHeroConfig> startingHeroes = _reqList(json, 'startingHeroes')
        .map((Object? item) {
      final Map<String, Object?> m = _asMap(item, 'startingHeroes[]');
      return StartingHeroConfig(
        id: _reqString(m, 'id'),
        name: _reqString(m, 'name'),
        heroClass: _parseHeroRole(_reqString(m, 'heroClass')),
        level: _reqInt(m, 'level', min: 1, max: 99),
        pocketGold: _reqInt(m, 'pocketGold', min: 0),
        trait: _parseTrait(_reqString(m, 'trait')),
        rarity: m['rarity'] is String
            ? _parseHeroRarity(m['rarity'] as String)
            : HeroRarity.common,
      );
    }).toList(growable: false);

    final List<ItemDefinition> items =
        _reqList(json, 'items').map(_parseItem).toList(growable: false);
    final List<SkillDefinition> skills =
        _reqList(json, 'skills').map(_parseSkill).toList(growable: false);

    final Map<String, Object?> monstersMap = _reqMap(json, 'monsters');
    final Map<String, MonsterArchetypeConfig> monsters =
        <String, MonsterArchetypeConfig>{};
    for (final MapEntry<String, Object?> entry in monstersMap.entries) {
      final Map<String, Object?> m = _asMap(entry.value, 'monsters.${entry.key}');
      monsters[entry.key] = MonsterArchetypeConfig(
        id: entry.key,
        name: _reqString(m, 'name'),
        level: _reqInt(m, 'level', min: 1, max: 99),
        maxHp: _reqInt(m, 'maxHp', min: 1),
        atk: _reqInt(m, 'atk', min: 0),
        def: _reqInt(m, 'def', min: 0),
        moveSpeedPxPerSec:
            _reqDouble(m, 'moveSpeedPxPerSec', min: 5.0, max: 1000.0),
        attackIntervalSec:
            _reqDouble(m, 'attackIntervalSec', min: 0.1, max: 10.0),
        xpReward: _reqInt(m, 'xpReward', min: 0),
        goldDrop: _reqInt(m, 'goldDrop', min: 0),
        ring: _optInt(m, 'ring', defaultValue: 1, min: 1),
        visualScale: _optDouble(
          m,
          'visualScale',
          defaultValue: 1.0,
          min: 0.5,
          max: 3.0,
        ),
        isElite: _optBool(m, 'isElite', defaultValue: false),
        signatureSkillId: m['signatureSkillId'] is String
            ? m['signatureSkillId'] as String
            : null,
        signatureCooldownSec: _optDouble(
          m,
          'signatureCooldownSec',
          defaultValue: 8.0,
          min: 1.0,
          max: 60.0,
        ),
        attackRangePx: _optDouble(
          m,
          'attackRangePx',
          defaultValue: 46.0,
          min: 30.0,
          max: 320.0,
        ),
        bossShardDropChance: _optDouble(
          m,
          'bossShardDropChance',
          defaultValue: 0.0,
          min: 0.0,
          max: 1.0,
        ),
        bossShardDropCount:
            _optInt(m, 'bossShardDropCount', defaultValue: 1, min: 0),
      );
    }

    final List<MonsterCampConfig> camps = _reqList(json, 'monsterCamps')
        .map((Object? item) {
      final Map<String, Object?> m = _asMap(item, 'monsterCamps[]');
      final String monsterId = _reqString(m, 'monsterId');
      if (!monsters.containsKey(monsterId)) {
        throw FormatException('Unknown monsterId "$monsterId" in monsterCamps.');
      }
      return MonsterCampConfig(
        id: _reqString(m, 'id'),
        monsterId: monsterId,
        position: _reqVector2(m, 'position'),
        spawnCount: _reqInt(m, 'spawnCount', min: 1, max: 20),
        respawnDelaySec:
            _reqDouble(m, 'respawnDelaySec', min: 0.5, max: 600.0),
        ring: _optInt(m, 'ring', defaultValue: 1, min: 1),
        requiredCharterStar:
            _optInt(m, 'requiredCharterStar', defaultValue: 1, min: 1),
      );
    }).toList(growable: false);

    final List<CharterTierConfig> charterTiers =
        json['charterTiers'] is List<Object?>
            ? (json['charterTiers'] as List<Object?>)
                .map(_parseCharterTier)
                .toList(growable: false)
            : CharterTierConfig.defaultTiers;

    final List<BuildingBlueprintConfig> buildableCatalog =
        json['buildableCatalog'] is List<Object?>
            ? (json['buildableCatalog'] as List<Object?>)
                .map(_parseBlueprint)
                .toList(growable: false)
            : BuildingBlueprintConfig.defaultV02Catalog;

    final List<DungeonConfig> dungeons = json['dungeons'] is List<Object?>
        ? (json['dungeons'] as List<Object?>)
            .map((Object? item) => _parseDungeon(item, monsters))
            .toList(growable: false)
        : const <DungeonConfig>[];

    final TavernRecruitmentConfig tavernRecruitment =
        json['tavernRecruitment'] is Map<String, Object?>
            ? _parseTavernRecruitment(
                json['tavernRecruitment'] as Map<String, Object?>,
              )
            : const TavernRecruitmentConfig.defaults();

    return GameConfig(
      version: version,
      simulation: simulation,
      world: world,
      buildings: buildings,
      classes: classes,
      startingHeroes: startingHeroes,
      items: items,
      skills: skills,
      monsters: monsters,
      monsterCamps: camps,
      charterTiers: charterTiers,
      buildableCatalog: buildableCatalog,
      dungeons: dungeons,
      tavernRecruitment: tavernRecruitment,
    );
  }

  /// Built-in default v0.3 configuration matching `assets/data/v03_config.json`.
  factory GameConfig.defaultV03() {
    final GameConfig base = GameConfig.defaultV02();
    final Map<String, MonsterArchetypeConfig> v03Monsters =
        <String, MonsterArchetypeConfig>{
      for (final MapEntry<String, MonsterArchetypeConfig> entry
          in base.monsters.entries)
        entry.key: MonsterArchetypeConfig(
          id: entry.value.id,
          name: entry.value.name,
          level: entry.value.level,
          maxHp: entry.value.maxHp,
          atk: entry.value.atk,
          def: entry.value.def,
          moveSpeedPxPerSec: entry.value.moveSpeedPxPerSec,
          attackIntervalSec: entry.value.attackIntervalSec,
          xpReward: entry.value.xpReward,
          goldDrop: entry.value.goldDrop,
          ring: entry.value.ring,
          visualScale: entry.value.visualScale,
          isElite: entry.value.isElite,
          signatureSkillId: entry.value.signatureSkillId,
          signatureCooldownSec: entry.value.signatureCooldownSec,
          bossShardDropChance: switch (entry.key) {
            'deep_swamp_hydra' => 0.10,
            'glacial_wyrm' => 0.15,
            _ => 0.0,
          },
          bossShardDropCount: entry.key == 'glacial_wyrm' ? 1 : 1,
        ),
      'forest_boar_alpha': const MonsterArchetypeConfig(
        id: 'forest_boar_alpha',
        name: 'Forest Boar Alpha',
        level: 5,
        maxHp: 560,
        atk: 24,
        def: 6,
        moveSpeedPxPerSec: 68.0,
        attackIntervalSec: 1.4,
        xpReward: 220,
        goldDrop: 80,
        ring: 1,
        visualScale: 1.85,
        isElite: true,
        signatureSkillId: 'wild_charge',
        signatureCooldownSec: 6.5,
      ),
      'mire_witch_matron': const MonsterArchetypeConfig(
        id: 'mire_witch_matron',
        name: 'Mire Witch Matron',
        level: 10,
        maxHp: 1450,
        atk: 38,
        def: 10,
        moveSpeedPxPerSec: 52.0,
        attackIntervalSec: 1.5,
        xpReward: 480,
        goldDrop: 160,
        ring: 2,
        visualScale: 1.9,
        isElite: true,
        signatureSkillId: 'toxic_cauldron',
        signatureCooldownSec: 7.5,
      ),
      'wyrmfang_lieutenant': const MonsterArchetypeConfig(
        id: 'wyrmfang_lieutenant',
        name: 'Wyrmfang Lieutenant',
        level: 15,
        maxHp: 3400,
        atk: 64,
        def: 18,
        moveSpeedPxPerSec: 60.0,
        attackIntervalSec: 1.4,
        xpReward: 920,
        goldDrop: 320,
        ring: 3,
        visualScale: 2.0,
        isElite: true,
        signatureSkillId: 'cleave_swipe',
        signatureCooldownSec: 7.0,
      ),
      'abyssal_gatekeeper': const MonsterArchetypeConfig(
        id: 'abyssal_gatekeeper',
        name: 'Abyssal Gatekeeper',
        level: 20,
        maxHp: 6800,
        atk: 92,
        def: 24,
        moveSpeedPxPerSec: 56.0,
        attackIntervalSec: 1.45,
        xpReward: 1600,
        goldDrop: 600,
        ring: 3,
        visualScale: 2.15,
        isElite: true,
        signatureSkillId: 'shadow_nova',
        signatureCooldownSec: 8.0,
      ),
    };

    return GameConfig(
      version: '0.3.0',
      simulation: base.simulation,
      world: base.world,
      buildings: base.buildings,
      classes: base.classes,
      startingHeroes: base.startingHeroes,
      items: base.items,
      skills: SkillCatalog.allV03,
      monsters: v03Monsters,
      monsterCamps: base.monsterCamps,
      charterTiers: base.charterTiers,
      buildableCatalog: BuildingBlueprintConfig.defaultV03Catalog,
      dungeons: defaultV03Dungeons,
    );
  }

  /// Built-in default v0.4/v1.1 configuration adding the Regional Apex Sovereign,
  /// repeatable Abyssal Sanctum Warden raid, Skill Tree gated structures,
  /// rebalanced enemy stats/speeds/ranges, trimmed passive income, 8 mid-tier
  /// Guild Hall skills, and complete Lv.6/12/18 Smithy gear tracks.
  factory GameConfig.defaultV04() {
    final GameConfig base = GameConfig.defaultV03();
    final Map<String, int> passiveByBuilding = <String, int>{
      'inn_cozy_tavern': 45,
      'weapon_smithy': 36,
      'apothecary': 30,
      'warriors_hall': 24,
      'mages_tower': 24,
    };
    final List<BuildingConfig> v04Buildings = base.buildings
        .map(
          (BuildingConfig b) => BuildingConfig(
            id: b.id,
            name: b.name,
            footprintWidthTiles: b.footprintWidthTiles,
            footprintHeightTiles: b.footprintHeightTiles,
            position: b.position,
            kind: b.kind,
            guildClass: b.guildClass,
            basePassiveGoldPerMin:
                passiveByBuilding[b.id] ?? b.basePassiveGoldPerMin,
            upgradeId: b.upgradeId,
            upgradeName: b.upgradeName,
            upgradeDescription: b.upgradeDescription,
            upgradeBaseCost: b.upgradeBaseCost,
            upgradeCostMultiplier: b.upgradeCostMultiplier,
            upgradeBonusPerLevel: b.upgradeBonusPerLevel,
          ),
        )
        .toList(growable: false);

    final Map<String, int> passiveByBlueprint = <String, int>{
      'scouts_lodge': 30,
      'acolytes_chapel': 30,
      'cozy_bakery': 55,
    };
    final List<BuildingBlueprintConfig> v04Catalog =
        BuildingBlueprintConfig.defaultV04Catalog
            .map(
              (BuildingBlueprintConfig bp) => passiveByBlueprint.containsKey(bp.id)
                  ? BuildingBlueprintConfig(
                      id: bp.id,
                      name: bp.name,
                      description: bp.description,
                      footprintWidthTiles: bp.footprintWidthTiles,
                      footprintHeightTiles: bp.footprintHeightTiles,
                      kind: bp.kind,
                      guildClass: bp.guildClass,
                      buildCost: bp.buildCost,
                      requiredCharterStar: bp.requiredCharterStar,
                      basePassiveGoldPerMin: passiveByBlueprint[bp.id]!,
                      isRepeatable: bp.isRepeatable,
                      maxCount: bp.maxCount,
                      maxCountByCharter: bp.maxCountByCharter,
                      grandmasterWingCost: bp.grandmasterWingCost,
                      tier2ClassId: bp.tier2ClassId,
                      tier3ClassId: bp.tier3ClassId,
                      requiredSkillNodeId: bp.requiredSkillNodeId,
                      requiredWingSkillNodeId: bp.requiredWingSkillNodeId,
                      upgradeId: bp.upgradeId,
                      upgradeName: bp.upgradeName,
                      upgradeDescription: bp.upgradeDescription,
                      upgradeBaseCost: bp.upgradeBaseCost,
                      upgradeCostMultiplier: bp.upgradeCostMultiplier,
                      upgradeBonusPerLevel: bp.upgradeBonusPerLevel,
                    )
                  : bp,
            )
            .toList(growable: false);

    final SimulationRulesConfig v04Sim = SimulationRulesConfig(
      startingTreasuryGold: base.simulation.startingTreasuryGold,
      baseSalesTaxCut: base.simulation.baseSalesTaxCut,
      xpCurveBase: base.simulation.xpCurveBase,
      xpCurveExponent: base.simulation.xpCurveExponent,
      bagReturnThresholdGold: 95,
      hotCocoaRecoveryFee: base.simulation.hotCocoaRecoveryFee,
      baseNapSecondsPerLevel: base.simulation.baseNapSecondsPerLevel,
      rescueCartSpeedPxPerSec: base.simulation.rescueCartSpeedPxPerSec,
      bountyFlagCost: base.simulation.bountyFlagCost,
      bountyBonusReward: base.simulation.bountyBonusReward,
    );

    final Map<String, MonsterArchetypeConfig> v04Monsters =
        <String, MonsterArchetypeConfig>{
      'forest_slime': const MonsterArchetypeConfig(
        id: 'forest_slime',
        name: 'Forest Slime',
        level: 1,
        maxHp: 60,
        atk: 9,
        def: 2,
        moveSpeedPxPerSec: 52.0,
        attackIntervalSec: 1.15,
        xpReward: 18,
        goldDrop: 10,
      ),
      'thorn_goblin': const MonsterArchetypeConfig(
        id: 'thorn_goblin',
        name: 'Thorn Goblin',
        level: 3,
        maxHp: 95,
        atk: 14,
        def: 4,
        moveSpeedPxPerSec: 68.0,
        attackIntervalSec: 1.35,
        xpReward: 32,
        goldDrop: 18,
        attackRangePx: 145.0,
      ),
      'timber_wolf': const MonsterArchetypeConfig(
        id: 'timber_wolf',
        name: 'Wild Timber Wolf',
        level: 5,
        maxHp: 165,
        atk: 23,
        def: 6,
        moveSpeedPxPerSec: 96.0,
        attackIntervalSec: 0.95,
        xpReward: 55,
        goldDrop: 28,
        signatureSkillId: 'hamstring_lunge',
        signatureCooldownSec: 6.5,
      ),
      'moss_golem': const MonsterArchetypeConfig(
        id: 'moss_golem',
        name: 'Moss Golem',
        level: 8,
        maxHp: 420,
        atk: 36,
        def: 18,
        moveSpeedPxPerSec: 52.0,
        attackIntervalSec: 1.55,
        xpReward: 110,
        goldDrop: 52,
        ring: 2,
        visualScale: 1.15,
        signatureSkillId: 'ground_slam',
        signatureCooldownSec: 8.5,
      ),
      'mire_lurker_shaman': const MonsterArchetypeConfig(
        id: 'mire_lurker_shaman',
        name: 'Mire Lurker Shaman',
        level: 10,
        maxHp: 310,
        atk: 42,
        def: 10,
        moveSpeedPxPerSec: 66.0,
        attackIntervalSec: 1.4,
        xpReward: 135,
        goldDrop: 65,
        ring: 2,
        signatureSkillId: 'murky_mend',
        signatureCooldownSec: 7.5,
        attackRangePx: 175.0,
      ),
      'deep_swamp_hydra': const MonsterArchetypeConfig(
        id: 'deep_swamp_hydra',
        name: 'Deep Swamp Hydra',
        level: 14,
        maxHp: 1150,
        atk: 64,
        def: 22,
        moveSpeedPxPerSec: 70.0,
        attackIntervalSec: 1.25,
        xpReward: 290,
        goldDrop: 140,
        ring: 2,
        visualScale: 1.35,
        isElite: true,
        signatureSkillId: 'triple_snap',
        signatureCooldownSec: 7.0,
        bossShardDropChance: 0.10,
        bossShardDropCount: 1,
      ),
      'briar_dreadknight': const MonsterArchetypeConfig(
        id: 'briar_dreadknight',
        name: 'Briar Dreadknight',
        level: 18,
        maxHp: 1650,
        atk: 88,
        def: 34,
        moveSpeedPxPerSec: 82.0,
        attackIntervalSec: 1.2,
        xpReward: 420,
        goldDrop: 210,
        ring: 3,
        visualScale: 1.2,
        signatureSkillId: 'thorny_bulwark',
        signatureCooldownSec: 9.0,
      ),
      'glacial_wyrm': const MonsterArchetypeConfig(
        id: 'glacial_wyrm',
        name: 'Glacial Wyrm',
        level: 22,
        maxHp: 3200,
        atk: 122,
        def: 40,
        moveSpeedPxPerSec: 88.0,
        attackIntervalSec: 1.35,
        xpReward: 780,
        goldDrop: 380,
        ring: 3,
        visualScale: 1.4,
        isElite: true,
        signatureSkillId: 'frostfire_breath',
        signatureCooldownSec: 8.0,
        attackRangePx: 160.0,
        bossShardDropChance: 0.15,
        bossShardDropCount: 1,
      ),
      'forest_boar_alpha': const MonsterArchetypeConfig(
        id: 'forest_boar_alpha',
        name: 'Forest Boar Alpha',
        level: 5,
        maxHp: 980,
        atk: 38,
        def: 10,
        moveSpeedPxPerSec: 92.0,
        attackIntervalSec: 1.25,
        xpReward: 220,
        goldDrop: 80,
        ring: 1,
        visualScale: 1.85,
        isElite: true,
        signatureSkillId: 'wild_charge',
        signatureCooldownSec: 6.5,
      ),
      'mire_witch_matron': const MonsterArchetypeConfig(
        id: 'mire_witch_matron',
        name: 'Mire Witch Matron',
        level: 10,
        maxHp: 2600,
        atk: 62,
        def: 16,
        moveSpeedPxPerSec: 70.0,
        attackIntervalSec: 1.35,
        xpReward: 480,
        goldDrop: 160,
        ring: 2,
        visualScale: 1.9,
        isElite: true,
        signatureSkillId: 'toxic_cauldron',
        signatureCooldownSec: 7.5,
        attackRangePx: 185.0,
      ),
      'wyrmfang_lieutenant': const MonsterArchetypeConfig(
        id: 'wyrmfang_lieutenant',
        name: 'Wyrmfang Lieutenant',
        level: 15,
        maxHp: 6200,
        atk: 102,
        def: 26,
        moveSpeedPxPerSec: 80.0,
        attackIntervalSec: 1.25,
        xpReward: 920,
        goldDrop: 320,
        ring: 3,
        visualScale: 2.0,
        isElite: true,
        signatureSkillId: 'cleave_swipe',
        signatureCooldownSec: 7.0,
      ),
      'abyssal_gatekeeper': const MonsterArchetypeConfig(
        id: 'abyssal_gatekeeper',
        name: 'Abyssal Gatekeeper',
        level: 20,
        maxHp: 12500,
        atk: 148,
        def: 36,
        moveSpeedPxPerSec: 76.0,
        attackIntervalSec: 1.3,
        xpReward: 1600,
        goldDrop: 600,
        ring: 3,
        visualScale: 2.15,
        isElite: true,
        signatureSkillId: 'shadow_nova',
        signatureCooldownSec: 8.0,
        attackRangePx: 170.0,
      ),
      'regional_apex_sovereign': const MonsterArchetypeConfig(
        id: 'regional_apex_sovereign',
        name: 'Regional Apex Sovereign',
        level: 25,
        maxHp: 42000,
        atk: 235,
        def: 48,
        moveSpeedPxPerSec: 82.0,
        attackIntervalSec: 1.3,
        xpReward: 4000,
        goldDrop: 1500,
        ring: 3,
        visualScale: 2.2,
        isElite: true,
        signatureSkillId: 'apex_sovereign_wrath',
        signatureCooldownSec: 7.0,
      ),
      'abyssal_sanctum_warden': const MonsterArchetypeConfig(
        id: 'abyssal_sanctum_warden',
        name: 'Abyssal Sanctum Warden',
        level: 30,
        maxHp: 78000,
        atk: 320,
        def: 60,
        moveSpeedPxPerSec: 80.0,
        attackIntervalSec: 1.25,
        xpReward: 8000,
        goldDrop: 3000,
        ring: 3,
        visualScale: 2.2,
        isElite: true,
        signatureSkillId: 'abyssal_void_aura',
        signatureCooldownSec: 6.5,
      ),
    };

    final List<ItemDefinition> v04Items = <ItemDefinition>[
      ...base.items,
      // 2★ Armor (Lv.6)
      const ItemDefinition(
        id: 'arm_silk_mantle',
        name: 'Silk Arc-Mantle',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.apprentice,
        minLevel: 6,
        minCharterStar: 2,
        unlockCost: 450,
        price: 320,
        hpBonus: 48,
        defBonus: 4,
        mpBonus: 22,
      ),
      const ItemDefinition(
        id: 'arm_stalker_leathers',
        name: 'Stalker Leathers',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.scout,
        minLevel: 6,
        minCharterStar: 2,
        unlockCost: 450,
        price: 320,
        hpBonus: 55,
        defBonus: 5,
      ),
      const ItemDefinition(
        id: 'arm_chapel_raiment',
        name: 'Chapel Raiment',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.acolyte,
        minLevel: 6,
        minCharterStar: 2,
        unlockCost: 450,
        price: 320,
        hpBonus: 52,
        defBonus: 5,
        mpBonus: 24,
      ),
      // 3★ Weapons & Armor (Lv.12)
      const ItemDefinition(
        id: 'wpn_steel_archstaff',
        name: 'Steel Archstaff',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.apprentice,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1100,
        price: 780,
        atkBonus: 28,
        mpBonus: 18,
      ),
      const ItemDefinition(
        id: 'wpn_steel_censer',
        name: 'Gilded Steel Censer',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.acolyte,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1100,
        price: 780,
        atkBonus: 24,
        mpBonus: 26,
      ),
      const ItemDefinition(
        id: 'arm_steel_plate',
        name: 'Tempered Steel Plate',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.squire,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1150,
        price: 820,
        hpBonus: 145,
        defBonus: 13,
      ),
      const ItemDefinition(
        id: 'arm_astral_robe',
        name: 'Astral Weave Robe',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.apprentice,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1100,
        price: 780,
        hpBonus: 100,
        defBonus: 9,
        mpBonus: 38,
      ),
      const ItemDefinition(
        id: 'arm_gale_brigandine',
        name: 'Galewind Brigandine',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.scout,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1100,
        price: 780,
        hpBonus: 115,
        defBonus: 11,
      ),
      const ItemDefinition(
        id: 'arm_sunwoven_vestments',
        name: 'Sunwoven Vestments',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.acolyte,
        minLevel: 12,
        minCharterStar: 3,
        unlockCost: 1100,
        price: 780,
        hpBonus: 110,
        defBonus: 10,
        mpBonus: 42,
      ),
      // 4★ Weapons & Armor (Lv.18)
      const ItemDefinition(
        id: 'wpn_mithril_longbow',
        name: 'Mithril Starbow',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.scout,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        atkBonus: 46,
      ),
      const ItemDefinition(
        id: 'wpn_mithril_starstaff',
        name: 'Mithril Starstaff',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.apprentice,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        atkBonus: 46,
        mpBonus: 30,
      ),
      const ItemDefinition(
        id: 'wpn_mithril_dawnmace',
        name: 'Mithril Dawnmace',
        type: ItemType.weapon,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.acolyte,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        atkBonus: 40,
        mpBonus: 40,
      ),
      const ItemDefinition(
        id: 'arm_mithril_aegis',
        name: 'Mithril Aegis Mail',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.squire,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2500,
        price: 1750,
        hpBonus: 240,
        defBonus: 22,
      ),
      const ItemDefinition(
        id: 'arm_mithril_weave',
        name: 'Mithril Arc-Weave',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.apprentice,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        hpBonus: 175,
        defBonus: 15,
        mpBonus: 55,
      ),
      const ItemDefinition(
        id: 'arm_mithril_shadowmail',
        name: 'Mithril Shadowmail',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.scout,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        hpBonus: 195,
        defBonus: 18,
      ),
      const ItemDefinition(
        id: 'arm_mithril_sanctuary',
        name: 'Mithril Sanctuary Robe',
        type: ItemType.armor,
        buildingId: 'weapon_smithy',
        classReq: HeroRole.acolyte,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        hpBonus: 190,
        defBonus: 17,
        mpBonus: 60,
      ),
      const ItemDefinition(
        id: 'charm_lucky_clover',
        name: 'Lucky Clover Charm',
        type: ItemType.charm,
        buildingId: 'enchanters_workshop',
        classReq: null,
        minLevel: 8,
        minCharterStar: 3,
        unlockCost: 350,
        price: 240,
        atkBonus: 4,
        hpBonus: 25,
        goldDropBonus: 0.10,
      ),
      const ItemDefinition(
        id: 'charm_ember_whetstone',
        name: 'Ember Whetstone',
        type: ItemType.charm,
        buildingId: 'enchanters_workshop',
        classReq: null,
        minLevel: 11,
        minCharterStar: 3,
        unlockCost: 700,
        price: 480,
        atkBonus: 11,
        hpBonus: 45,
        defBonus: 3,
        goldDropBonus: 0.12,
      ),
      const ItemDefinition(
        id: 'charm_runic_wardstone',
        name: 'Runic Wardstone',
        type: ItemType.charm,
        buildingId: 'enchanters_workshop',
        classReq: null,
        minLevel: 14,
        minCharterStar: 4,
        unlockCost: 1350,
        price: 920,
        atkBonus: 18,
        hpBonus: 95,
        defBonus: 7,
        goldDropBonus: 0.16,
      ),
      const ItemDefinition(
        id: 'charm_starlight_amulet',
        name: 'Starlight Amulet',
        type: ItemType.charm,
        buildingId: 'enchanters_workshop',
        classReq: null,
        minLevel: 18,
        minCharterStar: 4,
        unlockCost: 2400,
        price: 1650,
        atkBonus: 28,
        hpBonus: 160,
        defBonus: 12,
        goldDropBonus: 0.22,
      ),
    ];

    return GameConfig(
      version: '0.4.0',
      simulation: v04Sim,
      world: base.world,
      buildings: v04Buildings,
      classes: base.classes,
      startingHeroes: const <StartingHeroConfig>[
        StartingHeroConfig(
          id: 'hero_1',
          name: 'Gerald the Bold',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.overconfident,
        ),
        StartingHeroConfig(
          id: 'hero_2',
          name: 'Pippa Sparkwhistle',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.dramaQueen,
        ),
      ],
      items: v04Items,
      skills: SkillCatalog.allV04,
      monsters: v04Monsters,
      monsterCamps: base.monsterCamps,
      charterTiers: base.charterTiers,
      buildableCatalog: v04Catalog,
      dungeons: defaultV04Dungeons,
      tavernRecruitment: const TavernRecruitmentConfig.defaults(),
    );
  }

  /// Canonical v0.4 dungeon roster adding the 5-Star Regional Apex Sovereign
  /// encounter and repeatable Abyssal Sanctum Warden endgame raid.
  static final List<DungeonConfig> defaultV04Dungeons = <DungeonConfig>[
    ...defaultV03Dungeons,
    DungeonConfig(
      id: 'regional_apex_citadel',
      name: "Apex Sovereign's Throne",
      bossId: 'regional_apex_sovereign',
      bossName: 'Regional Apex Sovereign',
      bossMechanicSummary:
          'Meteor Slam, Royal Roar stun & <25% HP Enrage — Unlocks Prestige',
      recommendedLevel: 25,
      requiredCharterStar: 5,
      bossShardReward: 0,
      partyGoldReward: 12000,
      position: Vector2(640.0, 620.0),
      accentColorHex: 0xFFFFD54F,
      tier: DungeonTier.apexSovereign,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Sovereign Outer Bastion',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'briar_dreadknight', count: 2),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Royal Vanguard Hall',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'glacial_wyrm', count: 1),
            DungeonEnemySpawnConfig(archetypeId: 'briar_dreadknight', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: 'Throne of the Sovereign',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'regional_apex_sovereign',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
    DungeonConfig(
      id: 'abyssal_sanctum',
      name: 'Abyssal Sanctum',
      bossId: 'abyssal_sanctum_warden',
      bossName: 'Abyssal Sanctum Warden',
      bossMechanicSummary:
          'Stacking Void Auras • Repeatable +15 Crown Seals Endgame Raid',
      recommendedLevel: 30,
      requiredCharterStar: 5,
      requiresApexDefeated: true,
      bossShardReward: 0,
      crownSealReward: 15,
      partyGoldReward: 20000,
      position: Vector2(1600.0, 290.0),
      accentColorHex: 0xFFE040FB,
      tier: DungeonTier.abyssalEndgame,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Shattered Threshold',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'glacial_wyrm', count: 2),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Void Conduit',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'abyssal_gatekeeper', count: 1),
            DungeonEnemySpawnConfig(archetypeId: 'briar_dreadknight', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: "Warden's Abyssal Core",
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'abyssal_sanctum_warden',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
  ];

  /// Canonical 4 Set-Piece Dungeons spanning 1-Star through 4-Star gates.
  static final List<DungeonConfig> defaultV03Dungeons = <DungeonConfig>[
    DungeonConfig(
      id: 'boar_alpha_den',
      name: "Boar's Hollow",
      bossId: 'forest_boar_alpha',
      bossName: 'Forest Boar Alpha',
      bossMechanicSummary: 'Wild Charge line dash with 1.5s stun',
      recommendedLevel: 5,
      requiredCharterStar: 1,
      bossShardReward: 3,
      partyGoldReward: 250,
      position: Vector2(1530.0, 2320.0),
      accentColorHex: 0xFFFFB74D,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Mossy Burrow Gate',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'forest_slime', count: 2),
            DungeonEnemySpawnConfig(archetypeId: 'thorn_goblin', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Tusked Thicket',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'thorn_goblin', count: 2),
            DungeonEnemySpawnConfig(archetypeId: 'timber_wolf', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: 'Alpha Wallow',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'forest_boar_alpha',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
    DungeonConfig(
      id: 'mire_witch_sanctum',
      name: 'Whispering Bog Crypt',
      bossId: 'mire_witch_matron',
      bossName: 'Mire Witch Matron',
      bossMechanicSummary: 'Summons bog slimes & Toxic Cauldron AoE ring',
      recommendedLevel: 10,
      requiredCharterStar: 2,
      bossShardReward: 5,
      partyGoldReward: 750,
      position: Vector2(760.0, 2480.0),
      accentColorHex: 0xFFAB47BC,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Misty Causeway',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'timber_wolf', count: 2),
            DungeonEnemySpawnConfig(archetypeId: 'moss_golem', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Hexed Marsh Vault',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'moss_golem', count: 1),
            DungeonEnemySpawnConfig(archetypeId: 'mire_lurker_shaman', count: 2),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: "Matron's Cauldron",
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'mire_witch_matron',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
    DungeonConfig(
      id: 'wyrmfang_citadel',
      name: 'Wyrmfang Keep',
      bossId: 'wyrmfang_lieutenant',
      bossName: 'Wyrmfang Lieutenant',
      bossMechanicSummary: 'Cleave Swipe frontal arc + Molten Scales reflect',
      recommendedLevel: 15,
      requiredCharterStar: 3,
      bossShardReward: 8,
      partyGoldReward: 2000,
      position: Vector2(2580.0, 2060.0),
      accentColorHex: 0xFFEF5350,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Scorched Bailey',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'moss_golem', count: 2),
            DungeonEnemySpawnConfig(archetypeId: 'mire_lurker_shaman', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Drakescale Armory',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'deep_swamp_hydra', count: 1),
            DungeonEnemySpawnConfig(archetypeId: 'mire_lurker_shaman', count: 2),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: 'Ember War-Hall',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'wyrmfang_lieutenant',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
    DungeonConfig(
      id: 'abyssal_gate',
      name: 'Abyssal Threshold',
      bossId: 'abyssal_gatekeeper',
      bossName: 'Abyssal Gatekeeper',
      bossMechanicSummary: 'Shadow Nova full-room pulse & chilling slow',
      recommendedLevel: 20,
      requiredCharterStar: 4,
      bossShardReward: 12,
      partyGoldReward: 5000,
      position: Vector2(2520.0, 740.0),
      accentColorHex: 0xFF7E57C2,
      rooms: const <DungeonRoomConfig>[
        DungeonRoomConfig(
          roomIndex: 1,
          name: 'Obsidian Cloister',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'briar_dreadknight', count: 2),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 2,
          name: 'Twilight Spire',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(archetypeId: 'briar_dreadknight', count: 1),
            DungeonEnemySpawnConfig(archetypeId: 'glacial_wyrm', count: 1),
          ],
        ),
        DungeonRoomConfig(
          roomIndex: 3,
          name: 'Sanctum Gate',
          spawns: <DungeonEnemySpawnConfig>[
            DungeonEnemySpawnConfig(
              archetypeId: 'abyssal_gatekeeper',
              count: 1,
              isBoss: true,
            ),
          ],
        ),
      ],
    ),
  ];

  /// Built-in default v0.2 configuration matching `assets/data/v02_config.json`.
  factory GameConfig.defaultV02() {
    return GameConfig(
      version: '0.2.0',
      simulation: const SimulationRulesConfig(
        startingTreasuryGold: 450,
        baseSalesTaxCut: 0.25,
        xpCurveBase: 100,
        xpCurveExponent: 1.65,
        bagReturnThresholdGold: 60,
        hotCocoaRecoveryFee: 5,
        baseNapSecondsPerLevel: 10.0,
        rescueCartSpeedPxPerSec: 195.0,
        bountyFlagCost: 25,
        bountyBonusReward: 25,
      ),
      world: WorldConfig(
        width: 3200.0,
        height: 3200.0,
        townCenter: Vector2(1600.0, 1600.0),
        townGridSize: 8,
        tileSize: 64.0,
        southGate: Vector2(1600.0, 1856.0),
        eastGate: Vector2(1856.0, 1600.0),
        cameraStart: Vector2(1600.0, 1690.0),
        minZoom: 0.35,
        maxZoom: 1.8,
      ),
      buildings: <BuildingConfig>[
        BuildingConfig(
          id: 'inn_cozy_tavern',
          name: 'Inn & Cozy Tavern',
          footprintWidthTiles: 3,
          footprintHeightTiles: 3,
          position: Vector2(1464.0, 1466.0),
          basePassiveGoldPerMin: 90,
          upgradeId: 'cozy_beds',
          upgradeName: 'Cozy Beds',
          upgradeDescription: '+0.5% HP/MP & knockout recovery speed per level',
          upgradeBaseCost: 40,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'weapon_smithy',
          name: 'Weapon & Armor Smithy',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(1412.0, 1722.0),
          basePassiveGoldPerMin: 72,
          upgradeId: 'master_anvil',
          upgradeName: 'Master Anvil',
          upgradeDescription: '+0.5% shop sales tax cut per level',
          upgradeBaseCost: 50,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'apothecary',
          name: 'Alchemy Apothecary',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(1788.0, 1458.0),
          basePassiveGoldPerMin: 60,
          upgradeId: 'potent_distilling',
          upgradeName: 'Potent Distilling',
          upgradeDescription: '+0.5% potion healing potency per level',
          upgradeBaseCost: 45,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'warriors_hall',
          name: "Warrior's Hall",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(1788.0, 1722.0),
          kind: BuildingKind.guild,
          guildClass: HeroRole.squire,
          basePassiveGoldPerMin: 48,
          upgradeId: 'shield_drills',
          upgradeName: 'Shield Drills',
          upgradeDescription: '+0.5% warrior skill potency per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'mages_tower',
          name: "Mage's Tower",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(1682.0, 1458.0),
          kind: BuildingKind.guild,
          guildClass: HeroRole.apprentice,
          basePassiveGoldPerMin: 48,
          upgradeId: 'mana_condenser',
          upgradeName: 'Mana Condenser',
          upgradeDescription: '+0.5% spell damage per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
      ],
      classes: const <HeroRole, HeroClassConfig>{
        HeroRole.squire: HeroClassConfig(
          role: HeroRole.squire,
          displayName: 'Squire',
          aiRole: CombatAiRole.frontlineVanguard,
          baseHp: 120,
          baseMp: 30,
          baseAtk: 12,
          baseDef: 5,
          moveSpeedPxPerSec: 85.0,
          attackRangePx: 48.0,
          kiteMinDistancePx: 0.0,
          attackIntervalSec: 1.2,
          potionHpThreshold: 0.40,
          fleeHpThreshold: 0.20,
          maxPotions: 2,
        ),
        HeroRole.apprentice: HeroClassConfig(
          role: HeroRole.apprentice,
          displayName: 'Apprentice',
          aiRole: CombatAiRole.backlineStriker,
          baseHp: 75,
          baseMp: 60,
          baseAtk: 15,
          baseDef: 2,
          moveSpeedPxPerSec: 80.0,
          attackRangePx: 192.0,
          kiteMinDistancePx: 72.0,
          attackIntervalSec: 1.4,
          potionHpThreshold: 0.50,
          fleeHpThreshold: 0.30,
          maxPotions: 2,
        ),
        HeroRole.scout: HeroClassConfig(
          role: HeroRole.scout,
          displayName: 'Scout',
          aiRole: CombatAiRole.backlineStriker,
          baseHp: 90,
          baseMp: 40,
          baseAtk: 14,
          baseDef: 3,
          moveSpeedPxPerSec: 102.0,
          attackRangePx: 176.0,
          kiteMinDistancePx: 72.0,
          attackIntervalSec: 1.05,
          potionHpThreshold: 0.45,
          fleeHpThreshold: 0.25,
          maxPotions: 2,
        ),
        HeroRole.acolyte: HeroClassConfig(
          role: HeroRole.acolyte,
          displayName: 'Acolyte',
          aiRole: CombatAiRole.backlineSupport,
          baseHp: 85,
          baseMp: 75,
          baseAtk: 10,
          baseDef: 3,
          moveSpeedPxPerSec: 84.0,
          attackRangePx: 156.0,
          kiteMinDistancePx: 64.0,
          attackIntervalSec: 1.35,
          potionHpThreshold: 0.50,
          fleeHpThreshold: 0.30,
          maxPotions: 2,
        ),
      },
      startingHeroes: const <StartingHeroConfig>[
        StartingHeroConfig(
          id: 'hero_1',
          name: 'Gerald the Bold',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.overconfident,
        ),
        StartingHeroConfig(
          id: 'hero_2',
          name: 'Pippa Sparkwhistle',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.dramaQueen,
        ),
        StartingHeroConfig(
          id: 'hero_3',
          name: 'Rowan Swiftarrow',
          heroClass: HeroRole.scout,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.pennyPincher,
        ),
        StartingHeroConfig(
          id: 'hero_4',
          name: 'Clara Sunveil',
          heroClass: HeroRole.acolyte,
          level: 1,
          pocketGold: 45,
          trait: PersonalityTrait.foodie,
        ),
      ],
      items: const <ItemDefinition>[
        ItemDefinition(
          id: 'potion_minor_hp',
          name: 'Minor Health Vial',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 1,
          minCharterStar: 1,
          unlockCost: 30,
          price: 15,
          healAmount: 40,
        ),
        ItemDefinition(
          id: 'potion_greater_hp',
          name: 'Greater Health Vial',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 5,
          minCharterStar: 2,
          unlockCost: 180,
          price: 45,
          healAmount: 110,
        ),
        ItemDefinition(
          id: 'potion_superior_draught',
          name: 'Superior Vitality Draught',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 10,
          minCharterStar: 3,
          unlockCost: 380,
          price: 90,
          healAmount: 190,
        ),
        ItemDefinition(
          id: 'potion_heroic_elixir',
          name: 'Heroic Elixir',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 14,
          minCharterStar: 4,
          unlockCost: 600,
          price: 140,
          healAmount: 280,
        ),
        ItemDefinition(
          id: 'potion_sovereign_panacea',
          name: 'Sovereign Panacea',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 20,
          minCharterStar: 5,
          unlockCost: 1500,
          price: 320,
          healAmount: 480,
        ),
        ItemDefinition(
          id: 'pastry_croissant',
          name: 'Warm Croissant',
          type: ItemType.pastry,
          buildingId: 'cozy_bakery',
          classReq: null,
          minLevel: 1,
          minCharterStar: 2,
          unlockCost: 120,
          price: 25,
          hasteBonus: 0.15,
          buffDurationSec: 45.0,
        ),
        ItemDefinition(
          id: 'pastry_sweetroll',
          name: 'Honey-Glazed Sweetroll',
          type: ItemType.pastry,
          buildingId: 'cozy_bakery',
          classReq: null,
          minLevel: 8,
          minCharterStar: 3,
          unlockCost: 320,
          price: 60,
          hasteBonus: 0.25,
          buffDurationSec: 60.0,
        ),
        ItemDefinition(
          id: 'pastry_spiced_brioche',
          name: 'Spiced Brioche Loaf',
          type: ItemType.pastry,
          buildingId: 'cozy_bakery',
          classReq: null,
          minLevel: 11,
          minCharterStar: 3,
          unlockCost: 580,
          price: 110,
          hasteBonus: 0.32,
          buffDurationSec: 72.0,
        ),
        ItemDefinition(
          id: 'pastry_golden_strudel',
          name: 'Golden Apple Strudel',
          type: ItemType.pastry,
          buildingId: 'cozy_bakery',
          classReq: null,
          minLevel: 15,
          minCharterStar: 4,
          unlockCost: 1100,
          price: 210,
          hasteBonus: 0.40,
          buffDurationSec: 85.0,
        ),
        ItemDefinition(
          id: 'pastry_royal_galette',
          name: 'Royal Crown Galette',
          type: ItemType.pastry,
          buildingId: 'cozy_bakery',
          classReq: null,
          minLevel: 20,
          minCharterStar: 5,
          unlockCost: 2200,
          price: 420,
          hasteBonus: 0.50,
          buffDurationSec: 100.0,
        ),
        ItemDefinition(
          id: 'wpn_bronze_sword',
          name: 'Bronze Sword',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'wpn_oak_staff',
          name: 'Oak Staff',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'wpn_ash_shortbow',
          name: 'Ashwood Shortbow',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.scout,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'wpn_sunlit_mace',
          name: 'Sunlit Mace',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.acolyte,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'arm_bronze_buckler',
          name: 'Bronze Buckler',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 25,
          defBonus: 2,
        ),
        ItemDefinition(
          id: 'arm_apprentice_robe',
          name: 'Apprentice Robe',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 15,
          defBonus: 1,
          mpBonus: 10,
        ),
        ItemDefinition(
          id: 'arm_ranger_jerkin',
          name: 'Ranger Jerkin',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.scout,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 20,
          defBonus: 2,
        ),
        ItemDefinition(
          id: 'arm_acolyte_vestments',
          name: 'Acolyte Vestments',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.acolyte,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 18,
          defBonus: 2,
          mpBonus: 12,
        ),
        ItemDefinition(
          id: 'wpn_reinf_blade',
          name: 'Reinforced Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 9,
        ),
        ItemDefinition(
          id: 'wpn_runed_wand',
          name: 'Runed Wand',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 9,
        ),
        ItemDefinition(
          id: 'wpn_hunters_recurve',
          name: "Hunter's Recurve",
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.scout,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 9,
        ),
        ItemDefinition(
          id: 'wpn_radiant_crosier',
          name: 'Radiant Crosier',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.acolyte,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 8,
          mpBonus: 10,
        ),
        ItemDefinition(
          id: 'wpn_iron_greatsword',
          name: 'Iron Greatsword',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 6,
          minCharterStar: 2,
          unlockCost: 450,
          price: 320,
          atkBonus: 16,
        ),
        ItemDefinition(
          id: 'wpn_iron_yew_bow',
          name: 'Ironwood Longbow',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.scout,
          minLevel: 6,
          minCharterStar: 2,
          unlockCost: 450,
          price: 320,
          atkBonus: 16,
        ),
        ItemDefinition(
          id: 'wpn_arcane_rod',
          name: 'Cobalt Arc-Rod',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 6,
          minCharterStar: 2,
          unlockCost: 450,
          price: 320,
          atkBonus: 16,
        ),
        ItemDefinition(
          id: 'wpn_silver_scepter',
          name: 'Silver Benediction',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.acolyte,
          minLevel: 6,
          minCharterStar: 2,
          unlockCost: 450,
          price: 320,
          atkBonus: 14,
          mpBonus: 18,
        ),
        ItemDefinition(
          id: 'arm_iron_plate',
          name: 'Iron Hauberk',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 6,
          minCharterStar: 2,
          unlockCost: 480,
          price: 340,
          hpBonus: 70,
          defBonus: 6,
        ),
        ItemDefinition(
          id: 'wpn_steel_champion',
          name: 'Tempered Steel Edge',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 12,
          minCharterStar: 3,
          unlockCost: 1100,
          price: 780,
          atkBonus: 28,
        ),
        ItemDefinition(
          id: 'wpn_steel_gale_bow',
          name: 'Galewind Composite',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.scout,
          minLevel: 12,
          minCharterStar: 3,
          unlockCost: 1100,
          price: 780,
          atkBonus: 28,
        ),
        ItemDefinition(
          id: 'wpn_mithril_sunblade',
          name: 'Mithril Sovereign Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 18,
          minCharterStar: 4,
          unlockCost: 2400,
          price: 1650,
          atkBonus: 46,
        ),
      ],
      skills: SkillCatalog.allV02,
      monsters: const <String, MonsterArchetypeConfig>{
        'forest_slime': MonsterArchetypeConfig(
          id: 'forest_slime',
          name: 'Forest Slime',
          level: 1,
          maxHp: 45,
          atk: 6,
          def: 1,
          moveSpeedPxPerSec: 40.0,
          attackIntervalSec: 1.2,
          xpReward: 18,
          goldDrop: 10,
        ),
        'thorn_goblin': MonsterArchetypeConfig(
          id: 'thorn_goblin',
          name: 'Thorn Goblin',
          level: 3,
          maxHp: 65,
          atk: 10,
          def: 2,
          moveSpeedPxPerSec: 55.0,
          attackIntervalSec: 1.5,
          xpReward: 32,
          goldDrop: 18,
        ),
        'timber_wolf': MonsterArchetypeConfig(
          id: 'timber_wolf',
          name: 'Wild Timber Wolf',
          level: 5,
          maxHp: 110,
          atk: 16,
          def: 4,
          moveSpeedPxPerSec: 75.0,
          attackIntervalSec: 1.0,
          xpReward: 55,
          goldDrop: 28,
        ),
        'moss_golem': MonsterArchetypeConfig(
          id: 'moss_golem',
          name: 'Moss Golem',
          level: 8,
          maxHp: 260,
          atk: 24,
          def: 12,
          moveSpeedPxPerSec: 38.0,
          attackIntervalSec: 1.7,
          xpReward: 110,
          goldDrop: 52,
          ring: 2,
          visualScale: 1.15,
          signatureSkillId: 'ground_slam',
          signatureCooldownSec: 8.5,
          bossShardDropChance: 0.08,
        ),
        'mire_lurker_shaman': MonsterArchetypeConfig(
          id: 'mire_lurker_shaman',
          name: 'Mire Lurker Shaman',
          level: 10,
          maxHp: 190,
          atk: 28,
          def: 6,
          moveSpeedPxPerSec: 54.0,
          attackIntervalSec: 1.5,
          xpReward: 135,
          goldDrop: 65,
          ring: 2,
          signatureSkillId: 'murky_mend',
          signatureCooldownSec: 7.5,
          bossShardDropChance: 0.10,
        ),
        'deep_swamp_hydra': MonsterArchetypeConfig(
          id: 'deep_swamp_hydra',
          name: 'Deep Swamp Hydra',
          level: 14,
          maxHp: 680,
          atk: 42,
          def: 15,
          moveSpeedPxPerSec: 50.0,
          attackIntervalSec: 1.4,
          xpReward: 290,
          goldDrop: 140,
          ring: 2,
          visualScale: 1.35,
          isElite: true,
          signatureSkillId: 'triple_snap',
          signatureCooldownSec: 7.0,
          bossShardDropChance: 0.45,
          bossShardDropCount: 1,
        ),
        'briar_dreadknight': MonsterArchetypeConfig(
          id: 'briar_dreadknight',
          name: 'Briar Dreadknight',
          level: 18,
          maxHp: 950,
          atk: 58,
          def: 26,
          moveSpeedPxPerSec: 62.0,
          attackIntervalSec: 1.3,
          xpReward: 420,
          goldDrop: 210,
          ring: 3,
          visualScale: 1.2,
          signatureSkillId: 'thorny_bulwark',
          signatureCooldownSec: 9.0,
          bossShardDropChance: 0.25,
        ),
        'glacial_wyrm': MonsterArchetypeConfig(
          id: 'glacial_wyrm',
          name: 'Glacial Wyrm',
          level: 22,
          maxHp: 1850,
          atk: 82,
          def: 30,
          moveSpeedPxPerSec: 66.0,
          attackIntervalSec: 1.5,
          xpReward: 780,
          goldDrop: 380,
          ring: 3,
          visualScale: 1.4,
          isElite: true,
          signatureSkillId: 'frostfire_breath',
          signatureCooldownSec: 8.0,
          bossShardDropChance: 1.0,
          bossShardDropCount: 2,
        ),
      },
      monsterCamps: <MonsterCampConfig>[
        MonsterCampConfig(
          id: 'camp_slimes_1',
          monsterId: 'forest_slime',
          position: Vector2(1060.0, 1740.0),
          spawnCount: 3,
          respawnDelaySec: 6.0,
          ring: 1,
          requiredCharterStar: 1,
        ),
        MonsterCampConfig(
          id: 'camp_goblins_1',
          monsterId: 'thorn_goblin',
          position: Vector2(2140.0, 1690.0),
          spawnCount: 3,
          respawnDelaySec: 8.0,
          ring: 1,
          requiredCharterStar: 1,
        ),
        MonsterCampConfig(
          id: 'camp_goblins_wnw',
          monsterId: 'thorn_goblin',
          position: Vector2(1020.0, 1320.0),
          spawnCount: 3,
          respawnDelaySec: 8.0,
          ring: 1,
          requiredCharterStar: 1,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_nw',
          monsterId: 'timber_wolf',
          position: Vector2(1230.0, 990.0),
          spawnCount: 3,
          respawnDelaySec: 11.0,
          ring: 1,
          requiredCharterStar: 1,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_se',
          monsterId: 'timber_wolf',
          position: Vector2(2100.0, 2240.0),
          spawnCount: 3,
          respawnDelaySec: 11.0,
          ring: 1,
          requiredCharterStar: 1,
        ),
        MonsterCampConfig(
          id: 'camp_golems_e',
          monsterId: 'moss_golem',
          position: Vector2(2620.0, 1180.0),
          spawnCount: 3,
          respawnDelaySec: 13.0,
          ring: 2,
          requiredCharterStar: 2,
        ),
        MonsterCampConfig(
          id: 'camp_golems_w',
          monsterId: 'moss_golem',
          position: Vector2(360.0, 1520.0),
          spawnCount: 3,
          respawnDelaySec: 13.0,
          ring: 2,
          requiredCharterStar: 2,
        ),
        MonsterCampConfig(
          id: 'camp_shaman_sw',
          monsterId: 'mire_lurker_shaman',
          position: Vector2(980.0, 2360.0),
          spawnCount: 3,
          respawnDelaySec: 13.0,
          ring: 2,
          requiredCharterStar: 2,
        ),
        MonsterCampConfig(
          id: 'camp_shaman_se',
          monsterId: 'mire_lurker_shaman',
          position: Vector2(2440.0, 2500.0),
          spawnCount: 3,
          respawnDelaySec: 13.0,
          ring: 2,
          requiredCharterStar: 2,
        ),
        MonsterCampConfig(
          id: 'camp_hydra_s',
          monsterId: 'deep_swamp_hydra',
          position: Vector2(1960.0, 2740.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
          ring: 2,
          requiredCharterStar: 2,
        ),
        MonsterCampConfig(
          id: 'camp_golems_nw',
          monsterId: 'moss_golem',
          position: Vector2(520.0, 1020.0),
          spawnCount: 3,
          respawnDelaySec: 12.0,
          ring: 2,
          requiredCharterStar: 3,
        ),
        MonsterCampConfig(
          id: 'camp_shaman_ne',
          monsterId: 'mire_lurker_shaman',
          position: Vector2(2220.0, 560.0),
          spawnCount: 3,
          respawnDelaySec: 12.0,
          ring: 2,
          requiredCharterStar: 3,
        ),
        MonsterCampConfig(
          id: 'camp_hydra_sw',
          monsterId: 'deep_swamp_hydra',
          position: Vector2(1240.0, 2760.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
          ring: 2,
          requiredCharterStar: 3,
        ),
        MonsterCampConfig(
          id: 'camp_hydra_e',
          monsterId: 'deep_swamp_hydra',
          position: Vector2(2840.0, 1740.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
          ring: 2,
          requiredCharterStar: 3,
        ),
        MonsterCampConfig(
          id: 'camp_dreadknight_n',
          monsterId: 'briar_dreadknight',
          position: Vector2(1140.0, 540.0),
          spawnCount: 3,
          respawnDelaySec: 16.0,
          ring: 3,
          requiredCharterStar: 4,
        ),
        MonsterCampConfig(
          id: 'camp_dreadknight_w',
          monsterId: 'briar_dreadknight',
          position: Vector2(460.0, 1980.0),
          spawnCount: 3,
          respawnDelaySec: 16.0,
          ring: 3,
          requiredCharterStar: 4,
        ),
        MonsterCampConfig(
          id: 'camp_wyrm_ne',
          monsterId: 'glacial_wyrm',
          position: Vector2(2680.0, 560.0),
          spawnCount: 2,
          respawnDelaySec: 22.0,
          ring: 3,
          requiredCharterStar: 4,
        ),
        MonsterCampConfig(
          id: 'camp_wyrm_se',
          monsterId: 'glacial_wyrm',
          position: Vector2(2820.0, 2660.0),
          spawnCount: 2,
          respawnDelaySec: 22.0,
          ring: 3,
          requiredCharterStar: 4,
        ),
      ],
    );
  }

  /// Built-in default v0.1 configuration matching `assets/data/v01_config.json`.
  factory GameConfig.defaultV01() {
    return GameConfig(
      version: '0.1.0',
      simulation: const SimulationRulesConfig(
        startingTreasuryGold: 250,
        baseSalesTaxCut: 0.25,
        xpCurveBase: 100,
        xpCurveExponent: 1.65,
        bagReturnThresholdGold: 60,
        hotCocoaRecoveryFee: 5,
        baseNapSecondsPerLevel: 10.0,
        rescueCartSpeedPxPerSec: 180.0,
        bountyFlagCost: 25,
        bountyBonusReward: 25,
      ),
      world: WorldConfig(
        width: 1600.0,
        height: 1600.0,
        townCenter: Vector2(800.0, 800.0),
        townGridSize: 8,
        tileSize: 64.0,
        southGate: Vector2(800.0, 1056.0),
        eastGate: Vector2(1056.0, 800.0),
        cameraStart: Vector2(800.0, 1000.0),
        minZoom: 0.6,
        maxZoom: 1.8,
      ),
      buildings: <BuildingConfig>[
        BuildingConfig(
          id: 'inn_cozy_tavern',
          name: 'Inn & Cozy Tavern',
          footprintWidthTiles: 3,
          footprintHeightTiles: 3,
          position: Vector2(664.0, 666.0),
          upgradeId: 'cozy_beds',
          upgradeName: 'Cozy Beds',
          upgradeDescription: '+0.5% HP/MP & knockout recovery speed per level',
          upgradeBaseCost: 40,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'weapon_smithy',
          name: 'Weapon & Armor Smithy',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(612.0, 922.0),
          upgradeId: 'master_anvil',
          upgradeName: 'Master Anvil',
          upgradeDescription: '+0.5% shop sales tax cut per level',
          upgradeBaseCost: 50,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'apothecary',
          name: 'Alchemy Apothecary',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(988.0, 658.0),
          upgradeId: 'potent_distilling',
          upgradeName: 'Potent Distilling',
          upgradeDescription: '+0.5% potion healing potency per level',
          upgradeBaseCost: 45,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'warriors_hall',
          name: "Warrior's Hall",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(988.0, 922.0),
          guildClass: HeroRole.squire,
          upgradeId: 'shield_drills',
          upgradeName: 'Shield Drills',
          upgradeDescription: '+0.5% warrior skill potency per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'mages_tower',
          name: "Mage's Tower",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(882.0, 658.0),
          guildClass: HeroRole.apprentice,
          upgradeId: 'mana_condenser',
          upgradeName: 'Mana Condenser',
          upgradeDescription: '+0.5% spell damage per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
      ],
      classes: const <HeroRole, HeroClassConfig>{
        HeroRole.squire: HeroClassConfig(
          role: HeroRole.squire,
          displayName: 'Squire',
          aiRole: CombatAiRole.frontlineVanguard,
          baseHp: 120,
          baseMp: 30,
          baseAtk: 12,
          baseDef: 5,
          moveSpeedPxPerSec: 85.0,
          attackRangePx: 48.0,
          kiteMinDistancePx: 0.0,
          attackIntervalSec: 1.2,
          potionHpThreshold: 0.40,
          fleeHpThreshold: 0.20,
          maxPotions: 2,
        ),
        HeroRole.apprentice: HeroClassConfig(
          role: HeroRole.apprentice,
          displayName: 'Apprentice',
          aiRole: CombatAiRole.backlineStriker,
          baseHp: 75,
          baseMp: 60,
          baseAtk: 15,
          baseDef: 2,
          moveSpeedPxPerSec: 80.0,
          attackRangePx: 192.0,
          kiteMinDistancePx: 72.0,
          attackIntervalSec: 1.4,
          potionHpThreshold: 0.50,
          fleeHpThreshold: 0.30,
          maxPotions: 2,
        ),
      },
      startingHeroes: const <StartingHeroConfig>[
        StartingHeroConfig(
          id: 'hero_1',
          name: 'Gerald the Bold',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.overconfident,
        ),
        StartingHeroConfig(
          id: 'hero_2',
          name: 'Bramwell Coppercoin',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.pennyPincher,
        ),
        StartingHeroConfig(
          id: 'hero_3',
          name: 'Pippa Sparkwhistle',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.dramaQueen,
        ),
        StartingHeroConfig(
          id: 'hero_4',
          name: 'Toby Crumbcatcher',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.foodie,
        ),
      ],
      items: const <ItemDefinition>[
        ItemDefinition(
          id: 'potion_minor_hp',
          name: 'Minor Health Vial',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 1,
          unlockCost: 30,
          price: 15,
          healAmount: 40,
        ),
        ItemDefinition(
          id: 'wpn_bronze_sword',
          name: 'Bronze Sword',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'wpn_oak_staff',
          name: 'Oak Staff',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 1,
          unlockCost: 60,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'arm_bronze_buckler',
          name: 'Bronze Buckler',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 25,
          defBonus: 2,
        ),
        ItemDefinition(
          id: 'arm_apprentice_robe',
          name: 'Apprentice Robe',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 2,
          unlockCost: 90,
          price: 65,
          hpBonus: 15,
          defBonus: 1,
          mpBonus: 10,
        ),
        ItemDefinition(
          id: 'wpn_reinf_blade',
          name: 'Reinforced Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 9,
        ),
        ItemDefinition(
          id: 'wpn_runed_wand',
          name: 'Runed Wand',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 4,
          unlockCost: 180,
          price: 140,
          atkBonus: 9,
        ),
      ],
      skills: SkillCatalog.all,
      monsters: const <String, MonsterArchetypeConfig>{
        'forest_slime': MonsterArchetypeConfig(
          id: 'forest_slime',
          name: 'Forest Slime',
          level: 1,
          maxHp: 45,
          atk: 6,
          def: 1,
          moveSpeedPxPerSec: 40.0,
          attackIntervalSec: 1.2,
          xpReward: 18,
          goldDrop: 10,
        ),
        'thorn_goblin': MonsterArchetypeConfig(
          id: 'thorn_goblin',
          name: 'Thorn Goblin',
          level: 3,
          maxHp: 65,
          atk: 10,
          def: 2,
          moveSpeedPxPerSec: 55.0,
          attackIntervalSec: 1.5,
          xpReward: 32,
          goldDrop: 18,
        ),
        'timber_wolf': MonsterArchetypeConfig(
          id: 'timber_wolf',
          name: 'Wild Timber Wolf',
          level: 5,
          maxHp: 110,
          atk: 16,
          def: 4,
          moveSpeedPxPerSec: 75.0,
          attackIntervalSec: 1.0,
          xpReward: 55,
          goldDrop: 28,
        ),
      },
      monsterCamps: <MonsterCampConfig>[
        MonsterCampConfig(
          id: 'camp_slimes_1',
          monsterId: 'forest_slime',
          position: Vector2(650.0, 1250.0),
          spawnCount: 2,
          respawnDelaySec: 8.0,
        ),
        MonsterCampConfig(
          id: 'camp_goblins_1',
          monsterId: 'thorn_goblin',
          position: Vector2(950.0, 1250.0),
          spawnCount: 2,
          respawnDelaySec: 12.0,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_nw',
          monsterId: 'timber_wolf',
          position: Vector2(300.0, 300.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_se',
          monsterId: 'timber_wolf',
          position: Vector2(1300.0, 1300.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
        ),
      ],
    );
  }

  static BuildingConfig _parseBuilding(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'buildings[]');
    final Map<String, Object?> fp = _reqMap(m, 'footprintTiles');
    final Map<String, Object?> upg = _reqMap(m, 'microUpgrade');
    final Object? guildRaw = m['guildClass'];
    return BuildingConfig(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      footprintWidthTiles: _reqInt(fp, 'width', min: 1, max: 8),
      footprintHeightTiles: _reqInt(fp, 'height', min: 1, max: 8),
      position: _reqVector2(m, 'position'),
      basePassiveGoldPerMin:
          _optInt(m, 'basePassiveGoldPerMin', defaultValue: 0, min: 0),
      guildClass: guildRaw is String ? _parseHeroRole(guildRaw) : null,
      upgradeId: _reqString(upg, 'id'),
      upgradeName: _reqString(upg, 'name'),
      upgradeDescription: _reqString(upg, 'description'),
      upgradeBaseCost: _reqInt(upg, 'baseCost', min: 1),
      upgradeCostMultiplier:
          _reqDouble(upg, 'costMultiplier', min: 1.0, max: 5.0),
      upgradeBonusPerLevel:
          _reqDouble(upg, 'bonusPerLevel', min: 0.0, max: 1.0),
    );
  }

  static ItemDefinition _parseItem(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'items[]');
    final Object? classRaw = m['classReq'];
    final int price = _reqInt(m, 'price', min: 0);
    final int defaultUnlockCost = math.max(25, (price * 1.4).round());
    return ItemDefinition(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      type: _parseItemType(_reqString(m, 'type')),
      buildingId: _reqString(m, 'buildingId'),
      classReq: classRaw is String ? _parseHeroRole(classRaw) : null,
      minLevel: _reqInt(m, 'minLevel', min: 1, max: 99),
      minCharterStar: _optInt(m, 'minCharterStar', defaultValue: 1, min: 1),
      unlockCost: _optInt(
        m,
        'unlockCost',
        defaultValue: defaultUnlockCost,
        min: 0,
      ),
      price: price,
      healAmount: _optInt(m, 'healAmount', defaultValue: 0, min: 0),
      atkBonus: _optInt(m, 'atkBonus', defaultValue: 0, min: 0),
      hpBonus: _optInt(m, 'hpBonus', defaultValue: 0, min: 0),
      defBonus: _optInt(m, 'defBonus', defaultValue: 0, min: 0),
      mpBonus: _optInt(m, 'mpBonus', defaultValue: 0, min: 0),
      hasteBonus: _optDouble(m, 'hasteBonus', defaultValue: 0.0, min: 0.0, max: 2.0),
      buffDurationSec:
          _optDouble(m, 'buffDurationSec', defaultValue: 0.0, min: 0.0, max: 300.0),
      goldDropBonus:
          _optDouble(m, 'goldDropBonus', defaultValue: 0.0, min: 0.0, max: 2.0),
    );
  }

  static SkillDefinition _parseSkill(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'skills[]');
    final Object? reqClassRaw = m['requiredClassId'];
    return SkillDefinition(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      buildingId: _reqString(m, 'buildingId'),
      classReq: _parseHeroRole(_reqString(m, 'classReq')),
      requiredClassId: reqClassRaw is String
          ? ClassEvolutionCatalog.parseClassId(reqClassRaw)
          : null,
      requiresGrandmasterWing:
          _optBool(m, 'requiresGrandmasterWing', defaultValue: false),
      minCharterStar: _optInt(m, 'minCharterStar', defaultValue: 1, min: 1),
      researchCost: _reqInt(m, 'researchCost', min: 0),
      heroBuyCost: _reqInt(m, 'heroBuyCost', min: 0),
      minLevel: _reqInt(m, 'minLevel', min: 1, max: 99),
      cooldownSec: _reqDouble(m, 'cooldownSec', min: 0.1, max: 120.0),
      durationSec: _reqDouble(m, 'durationSec', min: 0.0, max: 120.0),
      damageReduction:
          _optDouble(m, 'damageReduction', defaultValue: 0.0, min: 0.0, max: 0.9),
      atkMultiplier:
          _optDouble(m, 'atkMultiplier', defaultValue: 0.0, min: 0.0, max: 20.0),
      aoeRadiusPx:
          _optDouble(m, 'aoeRadiusPx', defaultValue: 0.0, min: 0.0, max: 500.0),
      slowMultiplier:
          _optDouble(m, 'slowMultiplier', defaultValue: 0.0, min: 0.0, max: 0.9),
      healAmount: _optInt(m, 'healAmount', defaultValue: 0, min: 0),
      hasteBonus:
          _optDouble(m, 'hasteBonus', defaultValue: 0.0, min: 0.0, max: 2.0),
      damageAmp:
          _optDouble(m, 'damageAmp', defaultValue: 0.0, min: 0.0, max: 2.0),
      targetsAlly: _optBool(m, 'targetsAlly', defaultValue: false),
      shieldRatio:
          _optDouble(m, 'shieldRatio', defaultValue: 0.0, min: 0.0, max: 1.5),
      cleansesDebuffs: _optBool(m, 'cleansesDebuffs', defaultValue: false),
      chainTargets: _optInt(m, 'chainTargets', defaultValue: 0, min: 0),
      isPartyAoe: _optBool(m, 'isPartyAoe', defaultValue: false),
      bonusGoldOnHit: _optInt(m, 'bonusGoldOnHit', defaultValue: 0, min: 0),
      isUltimate: _optBool(m, 'isUltimate', defaultValue: false),
      tauntsEnemies: _optBool(m, 'tauntsEnemies', defaultValue: false),
    );
  }

  static Map<int, int> _parseMaxCountByCharter(Object? raw) {
    if (raw == null) {
      return const <int, int>{};
    }
    final Map<String, Object?> m = _asMap(raw, 'maxCountByCharter');
    final Map<int, int> parsed = <int, int>{};
    for (final MapEntry<String, Object?> entry in m.entries) {
      final int? star = int.tryParse(entry.key);
      if (star == null || star < 1 || star > 5) {
        throw FormatException(
          'Invalid Charter star key "${entry.key}" in maxCountByCharter.',
        );
      }
      final Object? value = entry.value;
      if (value is! num) {
        throw FormatException(
          'Expected integer for maxCountByCharter["${entry.key}"].',
        );
      }
      final int cap = value.round();
      if (cap < 1 || cap > 100) {
        throw FormatException(
          'Value $cap out of range (1..100) for maxCountByCharter["${entry.key}"].',
        );
      }
      parsed[star] = cap;
    }
    return Map<int, int>.unmodifiable(parsed);
  }

  static CharterTierConfig _parseCharterTier(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'charterTiers[]');
    return CharterTierConfig(
      starRank: _reqInt(m, 'starRank', min: 1, max: 5),
      title: _reqString(m, 'title'),
      gridSize: _reqInt(m, 'gridSize', min: 4, max: 64),
      populationCap: _reqInt(m, 'populationCap', min: 1, max: 50),
      goldCost: _reqInt(m, 'goldCost', min: 0),
      bossShardCost: _reqInt(m, 'bossShardCost', min: 0),
      requiredHeroCount: _optInt(m, 'requiredHeroCount', defaultValue: 0, min: 0),
      requiredHeroLevel: _optInt(m, 'requiredHeroLevel', defaultValue: 1, min: 1),
      requiredCottages: _optInt(m, 'requiredCottages', defaultValue: 0, min: 0),
      unlocksSummary: _reqString(m, 'unlocksSummary'),
    );
  }

  static BuildingBlueprintConfig _parseBlueprint(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'buildableCatalog[]');
    final Map<String, Object?> fp = _reqMap(m, 'footprintTiles');
    final Map<String, Object?> upg = _reqMap(m, 'microUpgrade');
    final Object? guildRaw = m['guildClass'];
    final Object? t2Raw = m['tier2ClassId'];
    final Object? t3Raw = m['tier3ClassId'];
    final Object? reqSkillRaw = m['requiredSkillNodeId'];
    final Object? reqWingRaw = m['requiredWingSkillNodeId'];
    return BuildingBlueprintConfig(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      description: _reqString(m, 'description'),
      footprintWidthTiles: _reqInt(fp, 'width', min: 1, max: 8),
      footprintHeightTiles: _reqInt(fp, 'height', min: 1, max: 8),
      kind: _parseBuildingKind(_reqString(m, 'kind')),
      guildClass: guildRaw is String ? _parseHeroRole(guildRaw) : null,
      buildCost: _reqInt(m, 'buildCost', min: 0),
      requiredCharterStar: _optInt(m, 'requiredCharterStar', defaultValue: 1, min: 1),
      basePassiveGoldPerMin:
          _optInt(m, 'basePassiveGoldPerMin', defaultValue: 0, min: 0),
      isRepeatable: _optBool(m, 'isRepeatable', defaultValue: false),
      maxCount: _optInt(m, 'maxCount', defaultValue: 1, min: 1),
      maxCountByCharter: _parseMaxCountByCharter(m['maxCountByCharter']),
      grandmasterWingCost:
          _optInt(m, 'grandmasterWingCost', defaultValue: 0, min: 0),
      tier2ClassId:
          t2Raw is String ? ClassEvolutionCatalog.parseClassId(t2Raw) : null,
      tier3ClassId:
          t3Raw is String ? ClassEvolutionCatalog.parseClassId(t3Raw) : null,
      requiredSkillNodeId: reqSkillRaw is String ? reqSkillRaw : null,
      requiredWingSkillNodeId: reqWingRaw is String ? reqWingRaw : null,
      upgradeId: _reqString(upg, 'id'),
      upgradeName: _reqString(upg, 'name'),
      upgradeDescription: _reqString(upg, 'description'),
      upgradeBaseCost: _reqInt(upg, 'baseCost', min: 1),
      upgradeCostMultiplier:
          _reqDouble(upg, 'costMultiplier', min: 1.0, max: 5.0),
      upgradeBonusPerLevel:
          _reqDouble(upg, 'bonusPerLevel', min: 0.0, max: 1.0),
    );
  }

  static DungeonConfig _parseDungeon(
    Object? raw,
    Map<String, MonsterArchetypeConfig> monsters,
  ) {
    final Map<String, Object?> m = _asMap(raw, 'dungeons[]');
    final String bossId = _reqString(m, 'bossId');
    if (!monsters.containsKey(bossId)) {
      throw FormatException('Unknown bossId "$bossId" in dungeons[].');
    }
    final List<DungeonRoomConfig> rooms = _reqList(m, 'rooms').map((Object? r) {
      final Map<String, Object?> rm = _asMap(r, 'dungeons[].rooms[]');
      final List<DungeonEnemySpawnConfig> spawns =
          _reqList(rm, 'spawns').map((Object? s) {
        final Map<String, Object?> sm = _asMap(s, 'spawns[]');
        final String archId = _reqString(sm, 'archetypeId');
        if (!monsters.containsKey(archId)) {
          throw FormatException('Unknown archetypeId "$archId" in dungeon room.');
        }
        return DungeonEnemySpawnConfig(
          archetypeId: archId,
          count: _reqInt(sm, 'count', min: 1, max: 10),
          isBoss: _optBool(sm, 'isBoss', defaultValue: false),
        );
      }).toList(growable: false);
      return DungeonRoomConfig(
        roomIndex: _reqInt(rm, 'roomIndex', min: 1, max: 10),
        name: _reqString(rm, 'name'),
        spawns: spawns,
      );
    }).toList(growable: false);

    final Object? tierRaw = m['tier'];
    final DungeonTier tier = switch (tierRaw) {
      'apexSovereign' => DungeonTier.apexSovereign,
      'abyssalEndgame' => DungeonTier.abyssalEndgame,
      _ => DungeonTier.standard,
    };

    return DungeonConfig(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      bossId: bossId,
      bossName: _reqString(m, 'bossName'),
      bossMechanicSummary: _reqString(m, 'bossMechanicSummary'),
      recommendedLevel: _reqInt(m, 'recommendedLevel', min: 1, max: 99),
      requiredCharterStar: _reqInt(m, 'requiredCharterStar', min: 1, max: 5),
      bossShardReward: _reqInt(m, 'bossShardReward', min: 0, max: 100),
      partyGoldReward: _reqInt(m, 'partyGoldReward', min: 0),
      position: _reqVector2(m, 'position'),
      rooms: rooms,
      maxPartySize: _optInt(m, 'maxPartySize', defaultValue: 4, min: 1),
      musterDurationSec: _optDouble(
        m,
        'musterDurationSec',
        defaultValue: 30.0,
        min: 3.0,
        max: 120.0,
      ),
      cooldownDurationSec: _optDouble(
        m,
        'cooldownDurationSec',
        defaultValue: 12.0,
        min: 1.0,
        max: 120.0,
      ),
      accentColorHex: _optInt(
        m,
        'accentColorHex',
        defaultValue: 0xFFFFB74D,
      ),
      tier: tier,
      crownSealReward: _optInt(m, 'crownSealReward', defaultValue: 0, min: 0),
      requiresApexDefeated:
          _optBool(m, 'requiresApexDefeated', defaultValue: false),
    );
  }

  static HeroRole _parseHeroRole(String raw) {
    return switch (raw) {
      'squire' => HeroRole.squire,
      'apprentice' => HeroRole.apprentice,
      'scout' => HeroRole.scout,
      'acolyte' => HeroRole.acolyte,
      _ => throw FormatException('Unknown HeroRole "$raw".'),
    };
  }

  static CombatAiRole _parseAiRole(String raw) {
    return switch (raw) {
      'frontlineVanguard' => CombatAiRole.frontlineVanguard,
      'meleeBruiser' => CombatAiRole.meleeBruiser,
      'backlineStriker' => CombatAiRole.backlineStriker,
      'backlineSupport' => CombatAiRole.backlineSupport,
      _ => throw FormatException('Unknown CombatAiRole "$raw".'),
    };
  }

  static BuildingKind _parseBuildingKind(String raw) {
    return switch (raw) {
      'service' => BuildingKind.service,
      'guild' => BuildingKind.guild,
      'residentialLot' => BuildingKind.residentialLot,
      'specializationHall' => BuildingKind.specializationHall,
      _ => throw FormatException('Unknown BuildingKind "$raw".'),
    };
  }

  static PersonalityTrait _parseTrait(String raw) {
    return switch (raw) {
      'pennyPincher' => PersonalityTrait.pennyPincher,
      'dramaQueen' => PersonalityTrait.dramaQueen,
      'overconfident' => PersonalityTrait.overconfident,
      'foodie' => PersonalityTrait.foodie,
      _ => throw FormatException('Unknown PersonalityTrait "$raw".'),
    };
  }

  static HeroRarity _parseHeroRarity(String raw) {
    return switch (raw) {
      'common' => HeroRarity.common,
      'rare' => HeroRarity.rare,
      'epic' => HeroRarity.epic,
      'legendary' => HeroRarity.legendary,
      'mythic' => HeroRarity.mythic,
      _ => throw FormatException('Unknown HeroRarity "$raw".'),
    };
  }

  static TavernRecruitmentConfig _parseTavernRecruitment(
    Map<String, Object?> m,
  ) {
    final double rotMin = _optDouble(
      m,
      'rotationMinSec',
      defaultValue: 45.0,
      min: 5.0,
      max: 600.0,
    );
    final double rotMax = _optDouble(
      m,
      'rotationMaxSec',
      defaultValue: 60.0,
      min: rotMin,
      max: 600.0,
    );

    final Map<HeroRarity, HeroRarityTierConfig> rarities =
        Map<HeroRarity, HeroRarityTierConfig>.from(HeroRarityCatalog.defaults);
    final Object? rawRarities = m['rarities'];
    if (rawRarities is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in rawRarities.entries) {
        final HeroRarity rarity = _parseHeroRarity(entry.key);
        final HeroRarityTierConfig fallback = HeroRarityCatalog.byRarity(rarity);
        final Map<String, Object?> rm =
            _asMap(entry.value, 'tavernRecruitment.rarities.${entry.key}');
        final String displayName = rm['displayName'] is String &&
                (rm['displayName'] as String).isNotEmpty
            ? rm['displayName'] as String
            : fallback.displayName;
        rarities[rarity] = HeroRarityTierConfig(
          rarity: rarity,
          displayName: displayName,
          statMultiplier: _optDouble(
            rm,
            'statMultiplier',
            defaultValue: fallback.statMultiplier,
            min: 0.5,
            max: 5.0,
          ),
          xpBonus: _optDouble(
            rm,
            'xpBonus',
            defaultValue: fallback.xpBonus,
            min: 0.0,
            max: 5.0,
          ),
          rentBonus: _optDouble(
            rm,
            'rentBonus',
            defaultValue: fallback.rentBonus,
            min: 0.0,
            max: 5.0,
          ),
          hireCostMultiplier: _optDouble(
            rm,
            'hireCostMultiplier',
            defaultValue: fallback.hireCostMultiplier,
            min: 0.1,
            max: 20.0,
          ),
          bonusStartingLevels: _optInt(
            rm,
            'bonusStartingLevels',
            defaultValue: fallback.bonusStartingLevels,
            min: 0,
          ).clamp(0, 10),
          accentColorHex: _optInt(
            rm,
            'accentColorHex',
            defaultValue: fallback.accentColorHex,
            min: 0,
          ),
        );
      }
    }

    final Map<int, Map<HeroRarity, double>> charterOdds =
        <int, Map<HeroRarity, double>>{
      for (final MapEntry<int, Map<HeroRarity, double>> e
          in TavernRecruitmentConfig.defaultCharterOdds.entries)
        e.key: Map<HeroRarity, double>.from(e.value),
    };
    final Object? rawOdds = m['charterOdds'];
    if (rawOdds is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in rawOdds.entries) {
        final int? star = int.tryParse(entry.key);
        if (star == null || star < 1 || star > 5) {
          continue;
        }
        final Map<String, Object?> om =
            _asMap(entry.value, 'tavernRecruitment.charterOdds.${entry.key}');
        final Map<HeroRarity, double> parsed = <HeroRarity, double>{};
        double total = 0.0;
        for (final HeroRarity r in HeroRarity.values) {
          final double w = _optDouble(
            om,
            r.name,
            defaultValue: 0.0,
            min: 0.0,
            max: 100.0,
          );
          parsed[r] = w;
          total += w;
        }
        if (total > 0.0) {
          charterOdds[star] = <HeroRarity, double>{
            for (final HeroRarity r in HeroRarity.values)
              r: (parsed[r] ?? 0.0) / total,
          };
        }
      }
    }

    final Map<int, int> charterRefreshBaseCosts = Map<int, int>.from(
      TavernRecruitmentConfig.defaultCharterRefreshBaseCosts,
    );
    final Object? rawRefreshCosts = m['charterRefreshBaseCosts'];
    if (rawRefreshCosts is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in rawRefreshCosts.entries) {
        final int? star = int.tryParse(entry.key);
        if (star == null || star < 1 || star > 5) {
          continue;
        }
        final Object? val = entry.value;
        if (val is num && val.isFinite) {
          charterRefreshBaseCosts[star] =
              math.max(0, math.min(500000, val.round()));
        }
      }
    }

    return TavernRecruitmentConfig(
      visitorSlots: _optInt(m, 'visitorSlots', defaultValue: 3, min: 1).clamp(1, 6),
      maxPinnedVisitors:
          _optInt(m, 'maxPinnedVisitors', defaultValue: 1, min: 0).clamp(0, 3),
      rotationMinSec: rotMin,
      rotationMaxSec: rotMax,
      baseHireCost: _optInt(m, 'baseHireCost', defaultValue: 50, min: 0),
      rosterSizeCostStep: _optDouble(
        m,
        'rosterSizeCostStep',
        defaultValue: 0.15,
        min: 0.0,
        max: 2.0,
      ),
      starterRosterFloor:
          _optInt(m, 'starterRosterFloor', defaultValue: 2, min: 1).clamp(1, 4),
      baseRefreshCost: _optInt(m, 'baseRefreshCost', defaultValue: 25, min: 0),
      refreshCostMultiplier: _optDouble(
        m,
        'refreshCostMultiplier',
        defaultValue: 1.5,
        min: 1.0,
        max: 5.0,
      ),
      rarities: Map<HeroRarity, HeroRarityTierConfig>.unmodifiable(rarities),
      charterOdds: Map<int, Map<HeroRarity, double>>.unmodifiable(
        <int, Map<HeroRarity, double>>{
          for (final MapEntry<int, Map<HeroRarity, double>> e
              in charterOdds.entries)
            e.key: Map<HeroRarity, double>.unmodifiable(e.value),
        },
      ),
      charterRefreshBaseCosts:
          Map<int, int>.unmodifiable(charterRefreshBaseCosts),
      buzzPityThreshold:
          _optInt(m, 'buzzPityThreshold', defaultValue: 10, min: 1).clamp(1, 100),
    );
  }

  static ItemType _parseItemType(String raw) {
    return switch (raw) {
      'consumable' => ItemType.consumable,
      'weapon' => ItemType.weapon,
      'armor' => ItemType.armor,
      'pastry' => ItemType.pastry,
      'charm' => ItemType.charm,
      _ => throw FormatException('Unknown ItemType "$raw".'),
    };
  }

  static bool _optBool(
    Map<String, Object?> parent,
    String key, {
    required bool defaultValue,
  }) {
    final Object? value = parent[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is bool) {
      return value;
    }
    throw FormatException('Expected boolean for "$key".');
  }

  static Map<String, Object?> _reqMap(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    return _asMap(value, key);
  }

  static Map<String, Object?> _asMap(Object? value, String label) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw FormatException('Expected object for "$label".');
  }

  static List<Object?> _reqList(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    if (value is List<Object?>) {
      return value;
    }
    throw FormatException('Expected list for "$key".');
  }

  static String _reqString(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    if (value is String && value.isNotEmpty) {
      return value;
    }
    throw FormatException('Expected non-empty string for "$key".');
  }

  static int _reqInt(
    Map<String, Object?> parent,
    String key, {
    int? min,
    int? max,
  }) {
    final Object? value = parent[key];
    if (value is! num) {
      throw FormatException('Expected integer for "$key".');
    }
    int result = value.round();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static int _optInt(
    Map<String, Object?> parent,
    String key, {
    required int defaultValue,
    int? min,
  }) {
    final Object? value = parent[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is! num) {
      throw FormatException('Expected integer for "$key".');
    }
    final int parsed = value.round();
    return min != null ? math.max(min, parsed) : parsed;
  }

  static double _reqDouble(
    Map<String, Object?> parent,
    String key, {
    double? min,
    double? max,
  }) {
    final Object? value = parent[key];
    if (value is! num) {
      throw FormatException('Expected number for "$key".');
    }
    double result = value.toDouble();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static double _optDouble(
    Map<String, Object?> parent,
    String key, {
    required double defaultValue,
    double? min,
    double? max,
  }) {
    final Object? value = parent[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is! num) {
      throw FormatException('Expected number for "$key".');
    }
    double result = value.toDouble();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static Vector2 _reqVector2(Map<String, Object?> parent, String key) {
    final Map<String, Object?> m = _reqMap(parent, key);
    return Vector2(
      _reqDouble(m, 'x', min: 0.0, max: 10000.0),
      _reqDouble(m, 'y', min: 0.0, max: 10000.0),
    );
  }
}
