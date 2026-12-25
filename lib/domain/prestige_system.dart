import 'dart:math' as math;

import 'biome_theme.dart';
import 'config.dart';
import 'models.dart';
import 'royal_deeds.dart';
import 'skill_tree.dart';

/// Preserved historical town landmark stored on the Kingdom Map after
/// completing a 5-Star Charter and founding a New Charter.
class PreservedCharterLandmark {
  /// Creates a preserved charter landmark record.
  const PreservedCharterLandmark({
    required this.frontierRank,
    required this.biomeId,
    required this.townTitle,
    required this.cottagesBuilt,
    required this.townValuation,
    required this.crownSealsAwarded,
    required this.pioneerNames,
    this.passiveTributePerMin = 15,
  });

  final int frontierRank;
  final BiomeId biomeId;
  final String townTitle;
  final int cottagesBuilt;
  final int townValuation;
  final int crownSealsAwarded;
  final List<String> pioneerNames;
  final int passiveTributePerMin;
}

/// Veteran hero carried over through the Pioneer Caravan into a new Frontier.
class PioneerRecord {
  /// Creates a pioneer migration record.
  const PioneerRecord({
    required this.id,
    required this.name,
    required this.role,
    required this.trait,
    required this.classId,
    required this.aiRole,
    required this.pioneerStars,
    required this.learnedSkills,
    required this.lifetimeKills,
    this.heirloomAtkBonus = 0,
    this.rarity = HeroRarity.common,
    this.heroicQuirkId,
    this.mythicId,
    this.weaponMasteryRank = 0,
    this.armorMasteryRank = 0,
  });

  final String id;
  final String name;
  final HeroRole role;
  final PersonalityTrait trait;
  final HeroClassId classId;
  final CombatAiRole aiRole;
  final int pioneerStars;
  final List<SkillDefinition> learnedSkills;
  final int lifetimeKills;
  final int heirloomAtkBonus;
  final HeroRarity rarity;
  final String? heroicQuirkId;
  final String? mythicId;
  final int weaponMasteryRank;
  final int armorMasteryRank;
}

/// Read-only preview of Crown Seal payouts and next Frontier multipliers before
/// executing the Found a New Charter ritual.
class PrestigePreview {
  /// Creates a prestige evaluation preview.
  const PrestigePreview({
    required this.currentFrontierRank,
    required this.nextFrontierRank,
    required this.currentBiome,
    required this.nextBiome,
    required this.isCharter5Star,
    required this.isApexDefeated,
    required this.canFoundNewCharter,
    required this.baseSeals,
    required this.cottageSeals,
    required this.valuationSeals,
    required this.abyssalSeals,
    required this.totalProjectedSeals,
    required this.townValuation,
    required this.builtCottages,
    required this.abyssalClearsThisRun,
    required this.caravanCapacity,
    required this.nextEnemyStatMultiplier,
    required this.nextEnemyRewardMultiplier,
  });

  final int currentFrontierRank;
  final int nextFrontierRank;
  final BiomeTheme currentBiome;
  final BiomeTheme nextBiome;
  final bool isCharter5Star;
  final bool isApexDefeated;
  final bool canFoundNewCharter;
  final int baseSeals;
  final int cottageSeals;
  final int valuationSeals;
  final int abyssalSeals;
  final int totalProjectedSeals;
  final int townValuation;
  final int builtCottages;
  final int abyssalClearsThisRun;
  final int caravanCapacity;
  final double nextEnemyStatMultiplier;
  final double nextEnemyRewardMultiplier;
}

/// Persistent account-wide meta-progression state surviving all Prestige resets.
class AccountMetaState {
  /// Creates an account meta-state starting at Frontier Rank 1.
  AccountMetaState({
    this.frontierRank = 1,
    this.crownSeals = 0,
    this.lifetimeCrownSealsEarned = 0,
    this.lifetimeDungeonsCleared = 0,
    this.totalAbyssalClears = 0,
    RoyalSkillTreeState? skillTree,
  }) : skillTree = skillTree ?? RoyalSkillTreeState();

  /// Active infinite Frontier prestige rank (`1, 2, 3...`).
  int frontierRank;

  /// Spendable Crown Seals meta-currency (`>= 0`).
  int crownSeals;

  /// Spendable Starlight Polish meta-currency earned from Golden Wilds (`>= 0`).
  int starlightPolish = 0;

  /// Cumulative Crown Seals earned across the account lifetime.
  int lifetimeCrownSealsEarned;

  /// Cumulative Set-Piece & Endgame Dungeons cleared across all runs.
  int lifetimeDungeonsCleared;

  /// Cumulative Abyssal Sanctum Warden clears across all runs.
  int totalAbyssalClears;

  /// Account-wide Radial Royal Guild Skill Tree progression.
  final RoyalSkillTreeState skillTree;

  /// Account-persistent Royal Relic Vault & hot-swappable active pedestals.
  final RelicVaultState relicVault = RelicVaultState();

  /// Account-persistent Royal Deeds achievements & lifetime counters.
  final RoyalDeedsState royalDeeds = RoyalDeedsState();

  /// Unique Tier-3 Capstone class IDs unlocked across the account lifetime.
  final Set<String> unlockedCapstoneIds = <String>{};

  /// Completed 5-Star Charter towns preserved as tribute-yielding landmarks.
  final List<PreservedCharterLandmark> preservedLandmarks =
      <PreservedCharterLandmark>[];

  /// Biomes experienced and unlocked as cosmetic account badges.
  final Set<BiomeId> unlockedBiomeBadges = <BiomeId>{BiomeId.sunlitMeadow};

  /// Mythic unique hero IDs ever recruited on this account (history/Codex hook).
  /// Active-roster uniqueness enforces against current heroes & Pioneers so
  /// retiring a Mythic returns them to the Tavern pool.
  final Set<String> recruitedMythicIds = <String>{};

  /// Deterministic biome theme for the current [frontierRank].
  BiomeTheme get currentBiome => BiomeCatalog.forFrontierRank(frontierRank);

  /// Deterministic biome theme for the next Prestige Frontier Rank.
  BiomeTheme get nextBiome => BiomeCatalog.forFrontierRank(frontierRank + 1);

  /// Enemy HP and Attack multiplier for [frontierRank] (`+15%` per rank > 1).
  double get enemyStatMultiplier =>
      1.0 + math.max(0, frontierRank - 1) * 0.15;

  /// Enemy XP and Gold drop multiplier for [frontierRank] (`+10%` per rank > 1).
  double get enemyRewardMultiplier =>
      1.0 + math.max(0, frontierRank - 1) * 0.10;

  /// Passive Treasury gold/min yielded by preserved historical landmarks.
  int get landmarkTributeGoldPerMin => preservedLandmarks.fold<int>(
        0,
        (int sum, PreservedCharterLandmark l) => sum + l.passiveTributePerMin,
      );
}

/// Pure-Dart evaluator for Town Valuation, Crown Seals payouts, and Pioneer
/// Caravan migration.
class PrestigeSystem {
  /// Creates a prestige evaluator.
  const PrestigeSystem();

  /// Hard cap on Pioneer Stars per veteran hero (GDD §8.3 & §11.4).
  static const int maxPioneerStars = 5;

  /// Base Crown Seals awarded upon founding a New Charter (GDD §8.4).
  static const int baseCompletionSeals = 50;

  /// Bonus Crown Seals per Hero Cottage / Manor built in the completed run.
  static const int sealsPerCottage = 5;

  /// Town Valuation gold threshold per +1 Crown Seal.
  static const int valuationDivisor = 10000;

  /// Crown Seals awarded per Abyssal Sanctum Warden clear.
  static const int sealsPerAbyssalClear = 15;

  /// Computes deterministic non-negative Town Valuation from Treasury,
  /// constructed buildings, micro-upgrades, housing, and equipped hero gear.
  int computeTownValuation({
    required int treasuryGold,
    required Map<String, BuildingState> buildings,
    required List<HeroEntity> heroes,
    required List<BuildingBlueprintConfig> catalog,
  }) {
    final Map<String, int> buildCosts = <String, int>{
      for (final BuildingBlueprintConfig bp in catalog) bp.id: bp.buildCost,
    };

    int total = math.max(0, treasuryGold);
    for (final BuildingState b in buildings.values) {
      final String baseId = b.id.startsWith('hero_residential_lot_')
          ? 'hero_residential_lot'
          : b.id;
      total += buildCosts[baseId] ?? 150;
      if (b.hasGrandmasterWing) {
        total += b.grandmasterWingCost;
      }
      if (b.kind == BuildingKind.residentialLot) {
        if (b.housingTier == HousingTier.cottage) {
          total += 200;
        } else if (b.housingTier == HousingTier.manor) {
          total += 800;
        }
      }
      // Sum approximate upgrade investment without exponential overflow.
      final int cappedLevel = math.min(b.upgradeLevel, 60);
      for (int lv = 0; lv < cappedLevel; lv++) {
        final num raw = b.upgradeBaseCost * math.pow(b.upgradeCostMultiplier, lv);
        total += raw.round();
      }
    }

    for (final HeroEntity h in heroes) {
      total += math.max(0, h.pocketGold);
      total += h.equippedWeapon?.price ?? 0;
      total += h.equippedArmor?.price ?? 0;
      total += h.level * 50;
    }
    return math.max(0, total);
  }

  /// Evaluates Crown Seal payouts and readiness for Founding a New Charter.
  PrestigePreview evaluatePrestige({
    required AccountMetaState meta,
    required int charterStarRank,
    required bool apexSovereignDefeated,
    required int builtCottages,
    required int townValuation,
    required int abyssalClearsThisRun,
  }) {
    final int nextRank = meta.frontierRank + 1;
    final int cottageSeals = math.max(0, builtCottages) * sealsPerCottage;
    final int valuationSeals = math.max(0, townValuation) ~/ valuationDivisor;
    final int abyssalSeals =
        math.max(0, abyssalClearsThisRun) * sealsPerAbyssalClear;
    final int totalSeals =
        baseCompletionSeals + cottageSeals + valuationSeals + abyssalSeals;
    final SkillTreeBonuses bonuses = meta.skillTree.computeBonuses();
    final bool is5Star = charterStarRank >= 5;

    return PrestigePreview(
      currentFrontierRank: meta.frontierRank,
      nextFrontierRank: nextRank,
      currentBiome: BiomeCatalog.forFrontierRank(meta.frontierRank),
      nextBiome: BiomeCatalog.forFrontierRank(nextRank),
      isCharter5Star: is5Star,
      isApexDefeated: apexSovereignDefeated,
      canFoundNewCharter: is5Star && apexSovereignDefeated,
      baseSeals: baseCompletionSeals,
      cottageSeals: cottageSeals,
      valuationSeals: valuationSeals,
      abyssalSeals: abyssalSeals,
      totalProjectedSeals: totalSeals,
      townValuation: math.max(0, townValuation),
      builtCottages: math.max(0, builtCottages),
      abyssalClearsThisRun: math.max(0, abyssalClearsThisRun),
      caravanCapacity: bonuses.caravanSlotCapacity,
      nextEnemyStatMultiplier: 1.0 + math.max(0, nextRank - 1) * 0.15,
      nextEnemyRewardMultiplier: 1.0 + math.max(0, nextRank - 1) * 0.10,
    );
  }

  /// Packages up to [capacity] selected veteran heroes into [PioneerRecord]s
  /// for the Pioneer Caravan, capping [pioneerStars] at [maxPioneerStars] (`5`).
  List<PioneerRecord> buildPioneerCaravan({
    required List<HeroEntity> heroes,
    required List<String> selectedHeroIds,
    required int capacity,
    required bool heirloomEnchantUnlocked,
  }) {
    final int safeCap = capacity.clamp(1, 5);
    final Map<String, HeroEntity> byId = <String, HeroEntity>{
      for (final HeroEntity h in heroes) h.id: h,
    };
    final Set<String> seen = <String>{};
    final List<PioneerRecord> records = <PioneerRecord>[];

    for (final String heroId in selectedHeroIds) {
      if (records.length >= safeCap) {
        break;
      }
      if (!seen.add(heroId)) {
        continue;
      }
      final HeroEntity? hero = byId[heroId];
      if (hero == null) {
        continue;
      }
      final int nextStars = math.min(maxPioneerStars, hero.pioneerStars + 1);
      final int bestWeaponAtk = math.max(
        hero.highestWeaponAtkThisRun,
        hero.equippedWeapon?.atkBonus ?? 0,
      );
      final int heirloomAtk =
          heirloomEnchantUnlocked ? (bestWeaponAtk * 0.20).round() : 0;

      records.add(
        PioneerRecord(
          id: hero.id,
          name: hero.name,
          role: hero.role,
          trait: hero.trait,
          classId: hero.classId,
          aiRole: hero.aiRole,
          pioneerStars: nextStars,
          learnedSkills: List<SkillDefinition>.from(hero.learnedSkills),
          lifetimeKills: hero.lifetimeKills,
          heirloomAtkBonus: heirloomAtk,
          rarity: hero.rarity,
          heroicQuirkId: hero.heroicQuirkId,
          mythicId: hero.mythicId,
          weaponMasteryRank:
              hero.weaponMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
          armorMasteryRank:
              hero.armorMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
        ),
      );
    }
    return records;
  }
}
