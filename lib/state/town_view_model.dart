import 'package:flutter/foundation.dart';

import '../domain/domain.dart';

/// Currently inspected entity category in the bottom contextual drawer.
enum SelectionType {
  none,
  building,
  hero,
  heroRoster,
  monster,
  charter,
  buildCatalog,
  dungeon,
  dungeonList,
  prestige,
  relicVault,
  curioWagon,
  royalDeeds,
}

/// Read-only snapshot of a single Wanted Contract on the Bounty Hall board.
class WantedContractSnapshot {
  /// Creates a Wanted Contract snapshot.
  const WantedContractSnapshot({
    required this.id,
    required this.title,
    required this.description,
    required this.progress,
    required this.targetCount,
    required this.progressFraction,
    required this.isComplete,
    required this.rewardGold,
    required this.rewardBossShards,
    required this.rewardStarlightPolish,
    this.rewardHeroStipend = 0,
  });

  final String id;
  final String title;
  final String description;
  final int progress;
  final int targetCount;
  final double progressFraction;
  final bool isComplete;
  final int rewardGold;
  final int rewardBossShards;
  final int rewardStarlightPolish;
  final int rewardHeroStipend;
}

/// Read-only snapshot of the Bounty Hall Wanted Contracts board.
class BountyBoardSnapshot {
  /// Creates a Bounty Board snapshot.
  const BountyBoardSnapshot({
    required this.contracts,
    required this.completedCount,
    required this.claimableCount,
    required this.rerollCost,
    required this.canAffordReroll,
    required this.hasIncompleteContracts,
  });

  final List<WantedContractSnapshot> contracts;
  final int completedCount;
  final int claimableCount;
  final int rerollCost;
  final bool canAffordReroll;
  final bool hasIncompleteContracts;
}

/// Read-only snapshot of a single Town Festival option.
class TownFestivalOptionSnapshot {
  /// Creates a festival option snapshot.
  const TownFestivalOptionSnapshot({
    required this.kind,
    required this.name,
    required this.description,
    required this.goldCost,
    this.bossShardCost = 0,
    required this.durationSec,
    required this.cooldownRemainingSec,
    required this.isActive,
    required this.canStart,
  });

  final TownFestivalKind kind;
  final String name;
  final String description;
  final int goldCost;
  final int bossShardCost;
  final int durationSec;
  final int cooldownRemainingSec;
  final bool isActive;
  final bool canStart;
}

/// Read-only snapshot of the Royal Festival Pavilion board.
class TownFestivalBoardSnapshot {
  /// Creates a festival board snapshot.
  const TownFestivalBoardSnapshot({
    required this.activeFestivalName,
    required this.activeRemainingSec,
    required this.activeTotalSec,
    required this.activeFraction,
    required this.options,
  });

  final String? activeFestivalName;
  final int activeRemainingSec;
  final int activeTotalSec;
  final double activeFraction;
  final List<TownFestivalOptionSnapshot> options;
}

/// Compact read-only active festival pill data for the Top HUD ribbon.
class ActiveFestivalHudSnapshot {
  /// Creates an active festival HUD snapshot.
  const ActiveFestivalHudSnapshot({
    required this.name,
    required this.remainingSec,
  });

  final String name;
  final int remainingSec;
}

/// Read-only snapshot of a single Town Relic inside the Royal Relic Vault.
class RelicItemSnapshot {
  /// Creates a relic item snapshot.
  const RelicItemSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.source,
    required this.accentColorHex,
    required this.copies,
    required this.nextStarCopies,
    required this.starRank,
    required this.effectMultiplier,
    required this.isOwned,
    required this.isEquipped,
    required this.canEquip,
  });

  final String id;
  final String name;
  final String description;
  final RelicSource source;
  final int accentColorHex;
  final int copies;
  final int? nextStarCopies;
  final int starRank;
  final double effectMultiplier;
  final bool isOwned;
  final bool isEquipped;
  final bool canEquip;
}

/// Read-only snapshot of the account-persistent Royal Relic Vault.
class RelicVaultSnapshot {
  /// Creates a relic vault snapshot.
  const RelicVaultSnapshot({
    required this.relics,
    required this.activeCount,
    required this.maxSlots,
    required this.ownedCount,
    required this.totalCount,
    required this.isCurioVisiting,
  });

  final List<RelicItemSnapshot> relics;
  final int activeCount;
  final int maxSlots;
  final int ownedCount;
  final int totalCount;
  final bool isCurioVisiting;
}

/// Read-only snapshot of a single offer inside the Traveling Curio Wagon.
class CurioOfferSnapshot {
  /// Creates a curio offer snapshot.
  const CurioOfferSnapshot({
    required this.id,
    required this.relicId,
    required this.name,
    required this.description,
    required this.accentColorHex,
    required this.price,
    required this.ownedCopies,
    required this.currentStar,
    required this.isPinned,
    required this.isPurchased,
    required this.canAfford,
  });

  final String id;
  final String relicId;
  final String name;
  final String description;
  final int accentColorHex;
  final int price;
  final int ownedCopies;
  final int currentStar;
  final bool isPinned;
  final bool isPurchased;
  final bool canAfford;
}

/// Read-only snapshot of the Traveling Curio Wagon at the Plaza.
class CurioWagonSnapshot {
  /// Creates a curio wagon snapshot.
  const CurioWagonSnapshot({
    required this.isVisiting,
    required this.secondsRemaining,
    required this.summonOrRefreshCost,
    required this.canAffordSummonOrRefresh,
    required this.offers,
  });

  final bool isVisiting;
  final int secondsRemaining;
  final int summonOrRefreshCost;
  final bool canAffordSummonOrRefresh;
  final List<CurioOfferSnapshot> offers;
}

/// Read-only snapshot of a single Royal Deed achievement track.
class DeedItemSnapshot {
  /// Creates a deed item snapshot.
  const DeedItemSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.currentCount,
    required this.nextThreshold,
    required this.tier,
    required this.tierLabel,
    required this.tierColorHex,
    required this.currentBonusPercent,
    required this.maxBonusPercent,
  });

  final String id;
  final String name;
  final String description;
  final DeedCategory category;
  final int currentCount;
  final int? nextThreshold;
  final int tier;
  final String tierLabel;
  final int tierColorHex;
  final double currentBonusPercent;
  final double maxBonusPercent;
}

/// Read-only snapshot of a cumulative Deed Point Crown Seal milestone.
class DeedMilestoneSnapshot {
  /// Creates a deed milestone snapshot.
  const DeedMilestoneSnapshot({
    required this.id,
    required this.title,
    required this.requiredPoints,
    required this.crownSealReward,
    required this.isClaimed,
    required this.canClaim,
  });

  final String id;
  final String title;
  final int requiredPoints;
  final int crownSealReward;
  final bool isClaimed;
  final bool canClaim;
}

/// Read-only snapshot of the account-wide Royal Deeds sheet.
class RoyalDeedsSnapshot {
  /// Creates a Royal Deeds snapshot.
  const RoyalDeedsSnapshot({
    required this.deeds,
    required this.milestones,
    required this.totalPoints,
    required this.maxPoints,
    required this.hasClaimableMilestone,
  });

  final List<DeedItemSnapshot> deeds;
  final List<DeedMilestoneSnapshot> milestones;
  final int totalPoints;
  final int maxPoints;
  final bool hasClaimableMilestone;
}

/// Bulk building micro-upgrade selector mode.
enum UpgradeBatchMode {
  x1,
  x5,
  max,
}

/// Read-only snapshot of a Royal Guild Skill Tree constellation node.
class SkillNodeSnapshot {
  /// Creates a skill tree node snapshot.
  const SkillNodeSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.quadrant,
    required this.currentRank,
    required this.maxRank,
    required this.nextCost,
    required this.isKeystone,
    required this.isMaxed,
    required this.prereqsMet,
    required this.canAfford,
    required this.canUpgrade,
    required this.position,
    required this.requiredAllNodeIds,
    required this.requiredAnyNodeIds,
    required this.prerequisiteSummary,
  });

  final String id;
  final String name;
  final String description;
  final SkillTreeQuadrant quadrant;
  final int currentRank;
  final int maxRank;
  final int? nextCost;
  final bool isKeystone;
  final bool isMaxed;
  final bool prereqsMet;
  final bool canAfford;
  final bool canUpgrade;
  final Vector2 position;
  final List<String> requiredAllNodeIds;
  final List<String> requiredAnyNodeIds;
  final String prerequisiteSummary;
}

/// Read-only snapshot of Prestige readiness, Crown Seal payout, Pioneer Caravan
/// selection, and preserved Kingdom landmarks.
class PrestigeSnapshot {
  /// Creates a prestige snapshot.
  const PrestigeSnapshot({
    required this.preview,
    required this.preservedLandmarks,
    required this.landmarkTributePerMin,
    required this.candidateHeroes,
    required this.selectedPioneerIds,
  });

  final PrestigePreview preview;
  final List<PreservedCharterLandmark> preservedLandmarks;
  final int landmarkTributePerMin;
  final List<HeroSnapshot> candidateHeroes;
  final Set<String> selectedPioneerIds;
}

/// Read-only snapshot of a Hero's Tier-2/3 Career Evolution option.
class CareerOptionSnapshot {
  /// Creates a Career Evolution snapshot.
  const CareerOptionSnapshot({
    required this.classId,
    required this.displayName,
    required this.tier,
    required this.roleSummary,
    required this.crestCost,
    required this.minLevel,
    required this.requiredBuildingName,
    required this.requiresGrandmasterWing,
    required this.isSelected,
    required this.isLevelMet,
    required this.isBuildingMet,
    required this.isWingMet,
    required this.canPromoteNow,
    this.lockReason,
  });

  final HeroClassId classId;
  final String displayName;
  final int tier;
  final String roleSummary;
  final int crestCost;
  final int minLevel;
  final String requiredBuildingName;
  final bool requiresGrandmasterWing;
  final bool isSelected;
  final bool isLevelMet;
  final bool isBuildingMet;
  final bool isWingMet;
  final bool canPromoteNow;
  final String? lockReason;

  /// Whether all town/level prerequisites are met for the hero to save & promote.
  bool get isUnlocked => isLevelMet && isBuildingMet && isWingMet;
}

/// Read-only snapshot of an active transient VFX inside a Set-Piece Dungeon.
class DungeonVfxSnapshot {
  /// Creates a dungeon chamber VFX snapshot.
  const DungeonVfxSnapshot({
    required this.kind,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
    required this.text,
    required this.progress,
    required this.colorHex,
  });

  final DungeonVfxKind kind;
  final double startX;
  final double startY;
  final double endX;
  final double endY;
  final String text;
  final double progress;
  final int colorHex;
}

/// Read-only snapshot of an expedition hero inside a Set-Piece Dungeon.
class DungeonPartyMemberSnapshot {
  /// Creates a dungeon party member snapshot.
  const DungeonPartyMemberSnapshot({
    required this.heroId,
    required this.name,
    required this.classDisplayName,
    required this.role,
    required this.level,
    required this.hpFraction,
    required this.isDowned,
    this.classId = HeroClassId.squire,
    this.classTier = 1,
    this.currentHp = 100,
    this.maxHp = 100,
    this.posX = 60.0,
    this.posY = 120.0,
    this.velX = 0.0,
    this.velY = 0.0,
    this.facingLeft = false,
    this.attackSwingRemaining = 0.0,
    this.attackLungeRemaining = 0.0,
    this.attackDirX = 1.0,
    this.attackDirY = 0.0,
    this.hitFlashRemaining = 0.0,
    this.hitRecoilRemaining = 0.0,
    this.hasAegisAura = false,
    this.hasBarrierShield = false,
    this.hasSanctuaryWard = false,
    this.hasHasteBuff = false,
    this.isStunned = false,
    this.isSlowed = false,
    this.hasEquippedWeapon = false,
  });

  final String heroId;
  final String name;
  final String classDisplayName;
  final HeroRole role;
  final int level;
  final double hpFraction;
  final bool isDowned;
  final HeroClassId classId;
  final int classTier;
  final int currentHp;
  final int maxHp;
  final double posX;
  final double posY;
  final double velX;
  final double velY;
  final bool facingLeft;
  final double attackSwingRemaining;
  final double attackLungeRemaining;
  final double attackDirX;
  final double attackDirY;
  final double hitFlashRemaining;
  final double hitRecoilRemaining;
  final bool hasAegisAura;
  final bool hasBarrierShield;
  final bool hasSanctuaryWard;
  final bool hasHasteBuff;
  final bool isStunned;
  final bool isSlowed;
  final bool hasEquippedWeapon;
}

/// Read-only snapshot of an enemy inside an active Set-Piece Dungeon chamber.
class DungeonEnemySnapshot {
  /// Creates a dungeon room enemy snapshot.
  const DungeonEnemySnapshot({
    required this.id,
    required this.name,
    required this.level,
    required this.currentHp,
    required this.maxHp,
    required this.isBoss,
    this.archetypeId = 'forest_slime',
    this.posX = 270.0,
    this.posY = 120.0,
    this.visualScale = 1.0,
    this.facingLeft = true,
    this.attackLungeRemaining = 0.0,
    this.attackDirX = -1.0,
    this.attackDirY = 0.0,
    this.hitFlashRemaining = 0.0,
    this.hitRecoilRemaining = 0.0,
    this.isSlowed = false,
    this.hasThorns = false,
    this.isMarked = false,
    this.hasEnraged = false,
  });

  final String id;
  final String name;
  final int level;
  final int currentHp;
  final int maxHp;
  final bool isBoss;
  final String archetypeId;
  final double posX;
  final double posY;
  final double visualScale;
  final bool facingLeft;
  final double attackLungeRemaining;
  final double attackDirX;
  final double attackDirY;
  final double hitFlashRemaining;
  final double hitRecoilRemaining;
  final bool isSlowed;
  final bool hasThorns;
  final bool isMarked;
  final bool hasEnraged;
}

/// Read-only snapshot of a Set-Piece Dungeon Portal and live expedition state.
class DungeonPortalSnapshot {
  /// Creates a dungeon portal snapshot.
  const DungeonPortalSnapshot({
    required this.id,
    required this.name,
    required this.bossName,
    required this.bossMechanicSummary,
    required this.recommendedLevel,
    required this.requiredCharterStar,
    required this.bossShardReward,
    required this.partyGoldReward,
    required this.isUnlocked,
    required this.status,
    required this.timerSec,
    required this.clearCount,
    required this.bonusIncentiveGold,
    required this.currentRoomNumber,
    required this.totalRooms,
    required this.statusSummary,
    required this.party,
    required this.roomEnemies,
    required this.canSoundHorn,
    required this.worldPosition,
    required this.accentColorHex,
    this.bossId = 'forest_boar_alpha',
    this.tier = DungeonTier.standard,
    this.crownSealReward = 0,
    this.requiresApexDefeated = false,
    this.apexDefeated = false,
    this.currentRoomName = '',
    this.interRoomPauseSec = 0.0,
    this.elapsedAnimSec = 0.0,
    this.scrollDistance = 0.0,
    this.chamberWidth = DungeonPortalState.chamberWidth,
    this.chamberHeight = DungeonPortalState.chamberHeight,
    this.activeEffects = const <DungeonVfxSnapshot>[],
  });

  final String id;
  final String name;
  final String bossId;
  final String bossName;
  final String bossMechanicSummary;
  final int recommendedLevel;
  final int requiredCharterStar;
  final int bossShardReward;
  final int partyGoldReward;
  final bool isUnlocked;
  final DungeonStatus status;
  final double timerSec;
  final int clearCount;
  final int bonusIncentiveGold;
  final int currentRoomNumber;
  final int totalRooms;
  final String statusSummary;
  final List<DungeonPartyMemberSnapshot> party;
  final List<DungeonEnemySnapshot> roomEnemies;
  final bool canSoundHorn;
  final Vector2 worldPosition;
  final int accentColorHex;
  final DungeonTier tier;
  final int crownSealReward;
  final bool requiresApexDefeated;
  final bool apexDefeated;
  final String currentRoomName;
  final double interRoomPauseSec;
  final double elapsedAnimSec;
  final double scrollDistance;
  final double chamberWidth;
  final double chamberHeight;
  final List<DungeonVfxSnapshot> activeEffects;
}

/// Read-only snapshot of Town Charter promotion status & prerequisites.
class CharterSnapshot {
  /// Creates a Town Charter snapshot.
  const CharterSnapshot({
    required this.currentStarRank,
    required this.currentTitle,
    required this.gridSize,
    required this.populationCap,
    required this.heroCount,
    required this.bossShards,
    required this.builtCottages,
    this.nextStarRank,
    this.nextTitle,
    this.nextGridSize,
    this.nextPopulationCap,
    this.nextGoldCost,
    this.nextBossShardCost,
    this.requiredHeroCount,
    this.requiredHeroLevel,
    this.qualifyingHeroCount,
    this.requiredCottages,
    this.nextUnlocksSummary,
    this.goldReady = false,
    this.shardsReady = false,
    this.heroesReady = false,
    this.cottagesReady = false,
    this.canPromote = false,
  });

  final int currentStarRank;
  final String currentTitle;
  final int gridSize;
  final int populationCap;
  final int heroCount;
  final int bossShards;
  final int builtCottages;
  final int? nextStarRank;
  final String? nextTitle;
  final int? nextGridSize;
  final int? nextPopulationCap;
  final int? nextGoldCost;
  final int? nextBossShardCost;
  final int? requiredHeroCount;
  final int? requiredHeroLevel;
  final int? qualifyingHeroCount;
  final int? requiredCottages;
  final String? nextUnlocksSummary;
  final bool goldReady;
  final bool shardsReady;
  final bool heroesReady;
  final bool cottagesReady;
  final bool canPromote;
}

/// Read-only snapshot of a constructible town building or residential lot.
class BuildableBlueprintSnapshot {
  /// Creates a buildable blueprint snapshot.
  const BuildableBlueprintSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.widthTiles,
    required this.heightTiles,
    required this.kind,
    required this.buildCost,
    required this.requiredCharterStar,
    required this.builtCount,
    required this.maxCount,
    required this.isUnlocked,
    required this.canAfford,
    required this.hasOpenSpace,
    this.isSkillTreeUnlocked = true,
    this.requiredSkillNodeName,
    this.basePassiveGoldPerMin = 0,
  });

  final String id;
  final String name;
  final String description;
  final int widthTiles;
  final int heightTiles;
  final BuildingKind kind;
  final int buildCost;
  final int requiredCharterStar;
  final int builtCount;
  final int maxCount;
  final bool isUnlocked;
  final bool canAfford;
  final bool hasOpenSpace;
  final bool isSkillTreeUnlocked;
  final String? requiredSkillNodeName;
  final int basePassiveGoldPerMin;

  /// Whether another instance can currently be built.
  bool get canBuild =>
      isUnlocked &&
      isSkillTreeUnlocked &&
      canAfford &&
      hasOpenSpace &&
      builtCount < maxCount;
}

/// Read-only snapshot of a building shop item and its Treasury unlock status.
class BuildingItemUnlockSnapshot {
  /// Creates a building shop item unlock snapshot.
  const BuildingItemUnlockSnapshot({
    required this.id,
    required this.name,
    required this.type,
    required this.classLabel,
    required this.statSummary,
    required this.minLevel,
    required this.minCharterStar,
    required this.unlockCost,
    required this.heroBuyCost,
    required this.isUnlocked,
    required this.isCharterMet,
    required this.canAfford,
    required this.canUnlock,
    this.classReq,
    this.tierIndex = 1,
    this.isPrerequisiteMet = true,
    this.prerequisiteItemName,
    this.lockReason,
  });

  final String id;
  final String name;
  final ItemType type;
  final HeroRole? classReq;
  final int tierIndex;
  final String? classLabel;
  final String statSummary;
  final int minLevel;
  final int minCharterStar;
  final int unlockCost;
  final int heroBuyCost;
  final bool isUnlocked;
  final bool isCharterMet;
  final bool isPrerequisiteMet;
  final String? prerequisiteItemName;
  final bool canAfford;
  final bool canUnlock;
  final String? lockReason;
}

/// Read-only snapshot of a sequential Majesty-style shop upgrade track.
class ShopUpgradeTrackSnapshot {
  /// Creates a shop upgrade track snapshot.
  const ShopUpgradeTrackSnapshot({
    required this.trackId,
    required this.title,
    required this.itemType,
    required this.classReq,
    required this.tiers,
  });

  final String trackId;
  final String title;
  final ItemType itemType;
  final HeroRole? classReq;
  final List<BuildingItemUnlockSnapshot> tiers;

  /// Number of tiers unlocked in this track.
  int get unlockedCount =>
      tiers.where((BuildingItemUnlockSnapshot t) => t.isUnlocked).length;

  /// Whether every tier in this track has been unlocked.
  bool get isFullyUnlocked => tiers.isNotEmpty && unlockedCount == tiers.length;

  /// Next locked tier in sequence, or `null` when the track is complete.
  BuildingItemUnlockSnapshot? get nextTier {
    for (final BuildingItemUnlockSnapshot tier in tiers) {
      if (!tier.isUnlocked) {
        return tier;
      }
    }
    return null;
  }

  /// Whether the next tier in sequence can be unlocked right now.
  bool get hasImmediatelyUnlockableTier => nextTier?.canUnlock ?? false;
}

/// Read-only snapshot of a Guild Hall skill tome for UI rendering.
class SkillResearchSnapshot {
  /// Creates a skill research snapshot.
  const SkillResearchSnapshot({
    required this.id,
    required this.name,
    required this.minLevel,
    required this.researchCost,
    required this.heroBuyCost,
    required this.isResearched,
    required this.canAfford,
    this.minCharterStar = 1,
    this.isLockedByCharter = false,
    this.requiresGrandmasterWing = false,
    this.isLockedByWing = false,
    this.description = '',
    this.cooldownSec = 0.0,
    this.classReq = HeroRole.squire,
    this.isUltimate = false,
    this.requiredClassName,
  });

  final String id;
  final String name;
  final int minLevel;
  final int researchCost;
  final int heroBuyCost;
  final bool isResearched;
  final bool canAfford;
  final int minCharterStar;
  final bool isLockedByCharter;
  final bool requiresGrandmasterWing;
  final bool isLockedByWing;
  final String description;
  final double cooldownSec;
  final HeroRole classReq;
  final bool isUltimate;
  final String? requiredClassName;
}

/// Read-only snapshot of a hero currently inside a town building.
class BuildingOccupantSnapshot {
  /// Creates a building occupant snapshot.
  const BuildingOccupantSnapshot({
    required this.heroId,
    required this.name,
    required this.role,
    required this.level,
    required this.hpFraction,
    required this.statusText,
  });

  /// Unique hero identifier used to open their inspection card on tap.
  final String heroId;

  /// Hero display name.
  final String name;

  /// Hero class archetype (`squire` or `apprentice`).
  final HeroRole role;

  /// Current hero level.
  final int level;

  /// HP ratio in `[0.0, 1.0]`.
  final double hpFraction;

  /// Current activity inside the building.
  final String statusText;
}

/// Read-only snapshot of a town building and its micro-upgrade state.
class BuildingSnapshot {
  /// Creates a building snapshot.
  const BuildingSnapshot({
    required this.id,
    required this.name,
    required this.kind,
    required this.housingTier,
    required this.upgradeName,
    required this.upgradeDescription,
    required this.upgradeLevel,
    required this.nextUpgradeCost,
    required this.currentBonusPercent,
    required this.nextBonusPercent,
    required this.canAffordUpgrade,
    required this.skills,
    required this.occupants,
    this.items = const <BuildingItemUnlockSnapshot>[],
    this.itemTracks = const <ShopUpgradeTrackSnapshot>[],
    this.batchMode = UpgradeBatchMode.x1,
    this.batchUpgradeLevels = 1,
    this.batchUpgradeCost = 0,
    this.batchNextBonusPercent = 0.0,
    this.batchNextPassiveGoldPerMin = 0,
    this.canAffordBatchUpgrade = false,
    this.ownerHeroName,
    this.housingRecoveryBonusPercent = 0,
    this.rentPerCycle = 0,
    this.passiveGoldPerMin = 0,
    this.nextPassiveGoldPerMin = 0,
    this.canUpgradeManor = false,
    this.isSpecializationHall = false,
    this.hasGrandmasterWing = false,
    this.grandmasterWingCost = 0,
    this.canUpgradeGrandmasterWing = false,
    this.isWingSkillTreeUnlocked = true,
    this.requiredWingSkillNodeName,
    this.tier2ClassName,
    this.tier3ClassName,
    this.tavernBoard,
    this.bountyBoard,
    this.festivalBoard,
  });

  final String id;
  final String name;
  final BuildingKind kind;
  final HousingTier housingTier;
  final String? ownerHeroName;
  final int housingRecoveryBonusPercent;
  final int rentPerCycle;
  final int passiveGoldPerMin;
  final int nextPassiveGoldPerMin;
  final bool canUpgradeManor;
  final bool isSpecializationHall;
  final bool hasGrandmasterWing;
  final int grandmasterWingCost;
  final bool canUpgradeGrandmasterWing;
  final bool isWingSkillTreeUnlocked;
  final String? requiredWingSkillNodeName;
  final String? tier2ClassName;
  final String? tier3ClassName;
  final TavernBoardSnapshot? tavernBoard;
  final BountyBoardSnapshot? bountyBoard;
  final TownFestivalBoardSnapshot? festivalBoard;
  final String upgradeName;
  final String upgradeDescription;
  final int upgradeLevel;
  final int nextUpgradeCost;
  final double currentBonusPercent;
  final double nextBonusPercent;
  final bool canAffordUpgrade;
  final UpgradeBatchMode batchMode;
  final int batchUpgradeLevels;
  final int batchUpgradeCost;
  final double batchNextBonusPercent;
  final int batchNextPassiveGoldPerMin;
  final bool canAffordBatchUpgrade;
  final List<BuildingItemUnlockSnapshot> items;
  final List<ShopUpgradeTrackSnapshot> itemTracks;
  final List<SkillResearchSnapshot> skills;
  final List<BuildingOccupantSnapshot> occupants;
}

/// Read-only snapshot of an active status effect impacting a hero or monster.
class StatusEffectSnapshot {
  /// Creates a status effect snapshot.
  const StatusEffectSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.isBuff,
    this.remainingSec,
    this.totalSec,
  });

  final String id;
  final String name;
  final String description;
  final bool isBuff;
  final double? remainingSec;
  final double? totalSec;

  /// Remaining fraction in `[0.0, 1.0]`, or `null` for untimed effects.
  double? get remainingFraction {
    final double? rem = remainingSec;
    final double? tot = totalSec;
    if (rem == null || tot == null || tot <= 0.0) {
      return null;
    }
    return (rem / tot).clamp(0.0, 1.0);
  }
}

/// Alias preserving backwards compatibility for hero status effect consumers.
typedef HeroStatusEffectSnapshot = StatusEffectSnapshot;

/// Read-only snapshot of a learned hero skill and its live cooldown.
class HeroSkillSnapshot {
  /// Creates a hero skill snapshot.
  const HeroSkillSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.cooldownTotalSec,
    required this.cooldownRemainingSec,
  });

  final String id;
  final String name;
  final String description;
  final double cooldownTotalSec;
  final double cooldownRemainingSec;

  /// Remaining cooldown fraction in `[0.0, 1.0]` (`0.0` = ready).
  double get cooldownFraction {
    if (cooldownTotalSec <= 0.0) {
      return 0.0;
    }
    return (cooldownRemainingSec / cooldownTotalSec).clamp(0.0, 1.0);
  }

  /// Whether this skill is currently cooling down.
  bool get isOnCooldown => cooldownRemainingSec > 0.05;
}

/// Read-only snapshot of an equipped gear slot or consumable pouch on a hero.
class HeroItemSlotSnapshot {
  /// Creates a hero loadout slot snapshot.
  const HeroItemSlotSnapshot({
    required this.slotId,
    required this.itemId,
    required this.name,
    required this.badgeText,
    required this.description,
    required this.isPopulated,
    this.count,
    this.maxCount,
  });

  /// Slot identifier (`weapon`, `armor`, or `potion`).
  final String slotId;

  /// Catalog item ID when equipped/stocked, or `null` for starter gear.
  final String? itemId;

  /// Human-readable item or starter gear title.
  final String name;

  /// Short stat/quantity pill text shown in the info card.
  final String badgeText;

  /// Detailed item description shown on tap.
  final String description;

  /// Whether upgraded gear is equipped or at least 1 vial is carried.
  final bool isPopulated;

  /// Current stack count for consumables.
  final int? count;

  /// Maximum stack capacity for consumables.
  final int? maxCount;
}

/// Read-only snapshot of an autonomous hero for the inspection drawer.
class HeroSnapshot {
  /// Creates a hero snapshot.
  const HeroSnapshot({
    required this.id,
    required this.name,
    required this.role,
    required this.traitLabel,
    required this.level,
    required this.xp,
    required this.xpToNextLevel,
    required this.currentHp,
    required this.maxHp,
    required this.currentMp,
    required this.maxMp,
    required this.atk,
    required this.def,
    required this.pocketGold,
    required this.potions,
    required this.maxPotions,
    required this.weaponName,
    required this.armorName,
    required this.weaponSlot,
    required this.armorSlot,
    required this.potionSlot,
    this.charmSlot = const HeroItemSlotSnapshot(
      slotId: 'charm',
      itemId: null,
      name: 'No Charm',
      badgeText: 'Empty',
      description:
          "Charms boost ATK, DEF, HP & gold drops. Build the Enchanter's Workshop at 3★ Charter.",
      isPopulated: false,
    ),
    required this.learnedSkillNames,
    required this.skills,
    required this.statusEffects,
    required this.state,
    required this.statusText,
    this.homeName,
    this.classId = HeroClassId.squire,
    this.classDisplayName = 'Squire',
    this.classTier = 1,
    this.careerGoalClassId,
    this.careerGoalName,
    this.careerOptions = const <CareerOptionSnapshot>[],
    this.crestCost = 0,
    this.isInDungeon = false,
    this.pioneerStars = 0,
    this.lifetimeKills = 0,
    this.heirloomAtkBonus = 0,
    this.rarity = HeroRarity.common,
    this.rarityLabel = 'Common',
    this.rarityStatBonusPercent = 0,
    this.rarityXpBonusPercent = 0,
    this.rarityRentBonusPercent = 0,
    this.heroicQuirkName,
    this.heroicQuirkSummary,
    this.isMythic = false,
    this.mythicTitle,
    this.weaponMasteryRank = 0,
    this.weaponMasteryTitle = 'Standard',
    this.weaponMasteryBonusPercent = 0,
    this.weaponMasteryCost,
    this.canUpgradeWeaponMastery = false,
    this.armorMasteryRank = 0,
    this.armorMasteryTitle = 'Standard',
    this.armorMasteryBonusPercent = 0,
    this.armorMasteryCost,
    this.canUpgradeArmorMastery = false,
    this.hasGildedFortune = false,
    this.canRetire = false,
    this.retireBlockedReason,
    this.partyId,
    this.hasPartySynergy = false,
  });

  final String id;
  final String name;
  final HeroRole role;
  final HeroClassId classId;
  final String classDisplayName;
  final int classTier;
  final HeroClassId? careerGoalClassId;
  final String? careerGoalName;
  final List<CareerOptionSnapshot> careerOptions;
  final int crestCost;
  final bool isInDungeon;
  final int pioneerStars;
  final int lifetimeKills;
  final int heirloomAtkBonus;
  final HeroRarity rarity;
  final String rarityLabel;
  final int rarityStatBonusPercent;
  final int rarityXpBonusPercent;
  final int rarityRentBonusPercent;
  final String? heroicQuirkName;
  final String? heroicQuirkSummary;
  final bool isMythic;
  final String? mythicTitle;
  final int weaponMasteryRank;
  final String weaponMasteryTitle;
  final int weaponMasteryBonusPercent;
  final int? weaponMasteryCost;
  final bool canUpgradeWeaponMastery;
  final int armorMasteryRank;
  final String armorMasteryTitle;
  final int armorMasteryBonusPercent;
  final int? armorMasteryCost;
  final bool canUpgradeArmorMastery;
  final bool hasGildedFortune;
  final bool canRetire;
  final String? retireBlockedReason;
  final int? partyId;
  final bool hasPartySynergy;
  final String traitLabel;
  final int level;
  final int xp;
  final int xpToNextLevel;
  final int currentHp;
  final int maxHp;
  final int currentMp;
  final int maxMp;
  final int atk;
  final int def;
  final int pocketGold;
  final int potions;
  final int maxPotions;
  final String weaponName;
  final String armorName;
  final HeroItemSlotSnapshot weaponSlot;
  final HeroItemSlotSnapshot armorSlot;
  final HeroItemSlotSnapshot potionSlot;
  final HeroItemSlotSnapshot charmSlot;
  final List<String> learnedSkillNames;
  final List<HeroSkillSnapshot> skills;
  final List<HeroStatusEffectSnapshot> statusEffects;
  final HeroState state;
  final String statusText;
  final String? homeName;
}

/// Read-only snapshot of a single applicant on the Inn Tavern Visitor Board.
class TavernVisitorSnapshot {
  /// Creates a Tavern visitor snapshot.
  const TavernVisitorSnapshot({
    required this.id,
    required this.name,
    required this.role,
    required this.classLabel,
    required this.traitLabel,
    required this.rarity,
    required this.rarityLabel,
    required this.startingLevel,
    required this.hireCost,
    required this.statBonusPercent,
    required this.xpBonusPercent,
    required this.rentBonusPercent,
    required this.isPinned,
    required this.canAfford,
    required this.canHire,
    this.heroicQuirkName,
    this.heroicQuirkSummary,
    this.isMythic = false,
    this.mythicTitle,
  });

  final String id;
  final String name;
  final HeroRole role;
  final String classLabel;
  final String traitLabel;
  final HeroRarity rarity;
  final String rarityLabel;
  final int startingLevel;
  final int hireCost;
  final int statBonusPercent;
  final int xpBonusPercent;
  final int rentBonusPercent;
  final bool isPinned;
  final bool canAfford;
  final bool canHire;
  final String? heroicQuirkName;
  final String? heroicQuirkSummary;
  final bool isMythic;
  final String? mythicTitle;
}

/// Read-only snapshot of the Inn Tavern Recruitment Board.
class TavernBoardSnapshot {
  /// Creates a Tavern board snapshot.
  const TavernBoardSnapshot({
    required this.visitors,
    required this.openSlots,
    required this.rosterCount,
    required this.populationCap,
    required this.refreshTimerSec,
    required this.manualRefreshCost,
    required this.canAffordRefresh,
    required this.manualRefreshCount,
    required this.hasPinnedVisitor,
    this.tavernBuzzCount = 0,
    this.tavernBuzzTarget = 10,
    this.buzzGuaranteeLabel = 'Rare+',
    this.hasUnpinnedMythic = false,
  });

  final List<TavernVisitorSnapshot> visitors;
  final int openSlots;
  final int rosterCount;
  final int populationCap;
  final double refreshTimerSec;
  final int manualRefreshCost;
  final bool canAffordRefresh;
  final int manualRefreshCount;
  final bool hasPinnedVisitor;
  final int tavernBuzzCount;
  final int tavernBuzzTarget;
  final String buzzGuaranteeLabel;
  final bool hasUnpinnedMythic;
}

/// Read-only HUD banner snapshot for an active Golden Wilds sighting.
class GoldenSightingBannerSnapshot {
  /// Creates a Golden Sighting HUD banner snapshot.
  const GoldenSightingBannerSnapshot({
    required this.monsterId,
    required this.name,
    required this.secondsRemaining,
    required this.polishReward,
    required this.hasBountyFlag,
    required this.directionLabel,
  });

  final String monsterId;
  final String name;
  final int secondsRemaining;
  final int polishReward;
  final bool hasBountyFlag;
  final String directionLabel;
}

/// Read-only snapshot of an active or impending Frontier Siege boss event.
class SiegeSnapshot {
  /// Creates a Frontier Siege UI snapshot.
  const SiegeSnapshot({
    required this.phase,
    required this.siegeRank,
    required this.siegesDefeatedThisRun,
    required this.bossId,
    required this.bossName,
    required this.bossHpFraction,
    required this.bossCurrentHp,
    required this.bossMaxHp,
    required this.targetGateLabel,
    required this.timerSec,
    required this.breachFraction,
    required this.isTownRattled,
    required this.townRattledRemainingSec,
    required this.shardReward,
    required this.treasuryReward,
  });

  final SiegePhase phase;
  final int siegeRank;
  final int siegesDefeatedThisRun;
  final String? bossId;
  final String bossName;
  final double bossHpFraction;
  final int bossCurrentHp;
  final int bossMaxHp;
  final String targetGateLabel;
  final int timerSec;
  final double breachFraction;
  final bool isTownRattled;
  final int townRattledRemainingSec;
  final int shardReward;
  final int treasuryReward;
}

/// Read-only snapshot of an active Perimeter Wilds monster.
class MonsterSnapshot {
  /// Creates a monster snapshot.
  const MonsterSnapshot({
    required this.id,
    required this.name,
    required this.level,
    required this.currentHp,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.xpReward,
    required this.goldDrop,
    required this.hasBountyFlag,
    required this.isSlowed,
    required this.statusEffects,
    required this.bountyCost,
    required this.bountyBonus,
    required this.canAffordBounty,
    this.ring = 1,
    this.isElite = false,
    this.bossShardDropChance = 0.0,
    this.archetypeId = 'forest_slime',
    this.isGoldenSighting = false,
    this.escapeTimerRemaining = 0.0,
    this.starlightPolishReward = 0,
    this.isSiegeBoss = false,
    this.siegeRank = 0,
    this.siegeShardReward = 0,
    this.siegeTreasuryReward = 0,
  });

  final String id;
  final String name;
  final String archetypeId;
  final int level;
  final int currentHp;
  final int maxHp;
  final int atk;
  final int def;
  final int xpReward;
  final int goldDrop;
  final bool hasBountyFlag;
  final bool isSlowed;
  final List<StatusEffectSnapshot> statusEffects;
  final int bountyCost;
  final int bountyBonus;
  final bool canAffordBounty;
  final int ring;
  final bool isElite;
  final double bossShardDropChance;
  final bool isGoldenSighting;
  final double escapeTimerRemaining;
  final int starlightPolishReward;
  final bool isSiegeBoss;
  final int siegeRank;
  final int siegeShardReward;
  final int siegeTreasuryReward;
}

/// Narrow, throttled reactive view-model bridging [SimulationEngine] to Flutter UI.
class TownViewModel extends ChangeNotifier {
  /// Creates a view-model bound to [engine].
  TownViewModel(
    this._engine, {
    bool initialBgmMuted = false,
    bool initialSfxMuted = false,
  })  : _isBgmMuted = initialBgmMuted,
        _isSfxMuted = initialSfxMuted;

  final SimulationEngine _engine;

  SelectionType _selectionType = SelectionType.none;
  String? _selectedId;
  bool _isRearrangeMode = false;
  String? _movingBuildingId;
  String? _pendingBuildBlueprintId;
  double _notifyAccumulator = 0.0;
  int _cameraResetSeq = 0;
  int _cameraFocusSeq = 0;
  Vector2? _cameraFocusTarget;
  String? _followedHeroId;
  bool _isBgmMuted;
  bool _isSfxMuted;
  int _milestoneVersion = 0;

  /// Monotonically incremented on player-triggered durable mutations so the
  /// local persistence controller can schedule a debounced save.
  int get milestoneVersion => _milestoneVersion;
  bool _isSkillTreeOpen = false;
  bool _isSettingsOpen = false;
  UpgradeBatchMode _upgradeBatchMode = UpgradeBatchMode.x1;
  final Set<String> _selectedPioneerIds = <String>{};
  final ValueNotifier<int> _dungeonFrameNotifier = ValueNotifier<int>(0);
  String? _dismissedDungeonRunKey;

  static const double _notifyIntervalSec = 0.1; // ~10 Hz UI refresh rate
  static const double _heroInspectIntervalSec = 0.05; // ~20 Hz smooth clock sweep

  /// Current Treasury gold balance.
  int get treasuryGold => _engine.treasuryGold;

  /// Current Boss Shards held in the Town Vault.
  int get bossShards => _engine.bossShards;

  /// Permanent Crown Seals meta-currency.
  int get crownSeals => _engine.crownSeals;

  /// Account-persistent Starlight Polish currency earned from Golden Wilds.
  int get starlightPolish => _engine.starlightPolish;

  /// Banner snapshot for the active Golden Wilds sighting, or `null` if none.
  GoldenSightingBannerSnapshot? get activeGoldenSighting {
    final MonsterEntity? m = _engine.activeGoldenSighting;
    if (m == null) {
      return null;
    }
    final double dx = m.position.x - _engine.config.world.townCenter.x;
    final double dy = m.position.y - _engine.config.world.townCenter.y;
    final String ns = dy < -40.0 ? 'N' : (dy > 40.0 ? 'S' : '');
    final String ew = dx < -40.0 ? 'W' : (dx > 40.0 ? 'E' : '');
    final String dir = (ns + ew).isEmpty ? 'Wilds' : (ns + ew);
    return GoldenSightingBannerSnapshot(
      monsterId: m.id,
      name: m.name,
      secondsRemaining: m.escapeTimerRemaining.ceil().clamp(0, 600),
      polishReward: m.starlightPolishReward,
      hasBountyFlag: m.hasBountyFlag,
      directionLabel: dir,
    );
  }

  /// Read-only snapshot of the Frontier Siege state.
  SiegeSnapshot get siegeSnapshot {
    final FrontierSiegeSystem siege = _engine.frontierSiege;
    final MonsterEntity? boss = _engine.activeSiegeBoss;
    final SiegeBossArchetype arch = siege.archetypeForRank(siege.siegeRank);
    final int currentHp = boss?.currentHp.round() ?? 0;
    final int maxHp = boss?.maxHp ?? 0;
    return SiegeSnapshot(
      phase: siege.phase,
      siegeRank: siege.siegeRank,
      siegesDefeatedThisRun: siege.siegesDefeatedThisRun,
      bossId: boss?.id,
      bossName: boss?.name ?? '${arch.title} (R${siege.siegeRank})',
      bossHpFraction: maxHp > 0 ? (currentHp / maxHp).clamp(0.0, 1.0) : 0.0,
      bossCurrentHp: currentHp,
      bossMaxHp: maxHp,
      targetGateLabel: FrontierSiegeSystem.gateLabel(siege.targetGate),
      timerSec: siege.timerSec.ceil().clamp(0, 3600),
      breachFraction: siege.breachFraction,
      isTownRattled: siege.isTownRattled,
      townRattledRemainingSec: siege.townRattledRemainingSec.ceil().clamp(0, 999),
      shardReward: FrontierSiegeSystem.shardRewardForRank(siege.siegeRank),
      treasuryReward: FrontierSiegeSystem.treasuryRewardForRank(siege.siegeRank),
    );
  }

  /// Pans camera to the targeted gate or active Siege boss and selects it.
  void focusSiegeBoss() {
    final MonsterEntity? boss = _engine.activeSiegeBoss;
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    if (boss != null) {
      _selectionType = SelectionType.monster;
      _selectedId = boss.id;
      _cameraFocusTarget = boss.position.clone();
    } else {
      _cameraFocusTarget = FrontierSiegeSystem.gateOuterPosition(
        _engine.frontierSiege.targetGate,
        _engine.config.world,
        _engine.activeTownGridSize,
      );
    }
    _cameraFocusSeq += 1;
    notifyListeners();
  }

  /// Rings the free Town Alarm Bell to rally healthy heroes to defend the gate.
  bool soundSiegeAlarm() {
    final bool ok = _engine.soundSiegeAlarm();
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Focuses the camera on and selects the active Golden Wilds sighting.
  void focusGoldenSighting() {
    final MonsterEntity? m = _engine.activeGoldenSighting;
    if (m == null) {
      return;
    }
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.monster;
    _selectedId = m.id;
    _cameraFocusTarget = m.position.clone();
    _cameraFocusSeq += 1;
    notifyListeners();
  }

  /// Whether the Traveling Curio Wagon is currently parked at the Town Plaza.
  bool get isCurioWagonVisiting => _engine.curioWagon.isVisiting;

  /// Active equipped relic count (`0..5`).
  int get activeRelicCount => _engine.accountMeta.relicVault.activeRelicIds.length;

  /// Maximum unlocked Relic Pedestal slots (`2..5`).
  int get relicPedestalCapacity => _engine.relicPedestalCapacity;

  /// Read-only snapshot of the permanent Royal Relic Vault.
  RelicVaultSnapshot get relicVaultSnapshot {
    final RelicVaultState vault = _engine.accountMeta.relicVault;
    final int maxSlots = _engine.relicPedestalCapacity;
    final int activeCount = vault.activeRelicIds.length;
    int ownedCount = 0;
    final List<RelicItemSnapshot> items =
        TownRelicCatalog.all.map((TownRelicDefinition def) {
      final int copies = vault.copiesOf(def.id);
      final int star = TownRelicCatalog.starForCopies(copies);
      final bool isOwned = copies > 0;
      if (isOwned) {
        ownedCount += 1;
      }
      final bool isEquipped = vault.isEquipped(def.id);
      return RelicItemSnapshot(
        id: def.id,
        name: def.name,
        description: def.description,
        source: def.source,
        accentColorHex: def.accentColorHex,
        copies: copies,
        nextStarCopies: TownRelicCatalog.copiesForNextStar(copies),
        starRank: star,
        effectMultiplier: TownRelicCatalog.multiplierForStar(star),
        isOwned: isOwned,
        isEquipped: isEquipped,
        canEquip: isOwned && (isEquipped || activeCount < maxSlots),
      );
    }).toList(growable: false);
    return RelicVaultSnapshot(
      relics: items,
      activeCount: activeCount,
      maxSlots: maxSlots,
      ownedCount: ownedCount,
      totalCount: TownRelicCatalog.all.length,
      isCurioVisiting: _engine.curioWagon.isVisiting,
    );
  }

  /// Read-only snapshot of the Traveling Curio Wagon.
  CurioWagonSnapshot get curioWagonSnapshot {
    final CurioWagonSystem wagon = _engine.curioWagon;
    final RelicVaultState vault = _engine.accountMeta.relicVault;
    final int cost = wagon.nextSummonOrRefreshCost(_engine.charterStarRank);
    final List<CurioOfferSnapshot> offers =
        wagon.offers.map((CurioOffer o) {
      final TownRelicDefinition? def = TownRelicCatalog.byId(o.relicId);
      final int copies = vault.copiesOf(o.relicId);
      return CurioOfferSnapshot(
        id: o.id,
        relicId: o.relicId,
        name: def?.name ?? o.relicId,
        description: def?.description ?? '',
        accentColorHex: def?.accentColorHex ?? 0xFFFFD54F,
        price: o.price,
        ownedCopies: copies,
        currentStar: TownRelicCatalog.starForCopies(copies),
        isPinned: o.isPinned,
        isPurchased: o.isPurchased,
        canAfford: !o.isPurchased && wagon.isVisiting && _engine.treasuryGold >= o.price,
      );
    }).toList(growable: false);
    return CurioWagonSnapshot(
      isVisiting: wagon.isVisiting,
      secondsRemaining: wagon.timerSec.ceil().clamp(0, 600),
      summonOrRefreshCost: cost,
      canAffordSummonOrRefresh: _engine.treasuryGold >= cost,
      offers: offers,
    );
  }

  /// Cumulative Deed Points earned across all 16 Royal Deeds (`0..80`).
  int get totalDeedPoints => _engine.accountMeta.royalDeeds.totalDeedPoints;

  /// Whether at least one Crown Seal Deed Milestone is ready to claim.
  bool get hasClaimableDeedMilestone =>
      _engine.accountMeta.royalDeeds.claimableMilestones.isNotEmpty;

  /// Read-only snapshot of all Royal Deeds & Crown Seal milestones.
  RoyalDeedsSnapshot get royalDeedsSnapshot {
    final RoyalDeedsState state = _engine.accountMeta.royalDeeds;
    final List<DeedItemSnapshot> deeds =
        RoyalDeedCatalog.all.map((RoyalDeedDefinition def) {
      final int count = state.countOf(def.id);
      final int tier = def.tierForCount(count);
      final DeedTierRank rank = RoyalDeedCatalog.rankFromInt(tier);
      return DeedItemSnapshot(
        id: def.id,
        name: def.name,
        description: def.description,
        category: def.category,
        currentCount: count,
        nextThreshold: def.nextThresholdFor(count),
        tier: tier,
        tierLabel: RoyalDeedCatalog.tierLabel(rank),
        tierColorHex: RoyalDeedCatalog.tierColorHex(rank),
        currentBonusPercent: def.bonusAtTier(tier) * 100.0,
        maxBonusPercent: def.tierBonuses.last * 100.0,
      );
    }).toList(growable: false);
    final List<DeedMilestoneSnapshot> milestones =
        RoyalDeedCatalog.milestones.map((DeedMilestoneDefinition ms) {
      return DeedMilestoneSnapshot(
        id: ms.id,
        title: ms.title,
        requiredPoints: ms.requiredPoints,
        crownSealReward: ms.crownSealReward,
        isClaimed: state.claimedMilestoneIds.contains(ms.id),
        canClaim: state.canClaimMilestone(ms.id),
      );
    }).toList(growable: false);
    return RoyalDeedsSnapshot(
      deeds: deeds,
      milestones: milestones,
      totalPoints: state.totalDeedPoints,
      maxPoints: RoyalDeedCatalog.maxDeedPoints,
      hasClaimableMilestone: state.claimableMilestones.isNotEmpty,
    );
  }

  /// Opens the Royal Deeds achievements drawer.
  void openRoyalDeeds() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.royalDeeds;
    _selectedId = 'royal_deeds';
    notifyListeners();
  }

  /// Idempotently claims a completed Crown Seal Deed Milestone.
  int claimDeedMilestone(String milestoneId) {
    final int gained = _engine.claimDeedMilestone(milestoneId);
    if (gained > 0) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return gained;
  }

  /// Opens the permanent Royal Relic Vault drawer.
  void openRelicVault() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.relicVault;
    _selectedId = 'relic_vault';
    notifyListeners();
  }

  /// Opens the Traveling Curio Wagon drawer (and focuses the Plaza).
  void openCurioWagon() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.curioWagon;
    _selectedId = 'curio_wagon';
    _cameraFocusTarget = _engine.config.world.townCenter.clone();
    _cameraFocusSeq += 1;
    notifyListeners();
  }

  /// Hot-swaps [relicId] on or off an active Relic Pedestal.
  bool toggleEquipRelic(String relicId) {
    final bool ok = _engine.toggleEquipRelic(relicId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Purchases [offerId] from the Traveling Curio Wagon.
  bool buyCurioOffer(String offerId) {
    final RelicAcquireResult? res = _engine.buyCurioOffer(offerId);
    if (res != null) {
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Toggles the 1-slot Pin lock on [offerId] inside the Curio Wagon.
  bool togglePinCurioOffer(String offerId) {
    final bool ok = _engine.togglePinCurioOffer(offerId);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Pays Treasury gold to summon or refresh the Curio Wagon.
  bool summonOrRefreshCurioWagon() {
    final bool ok = _engine.summonOrRefreshCurioWagon();
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Number of completed Bounty Hall contracts currently ready to claim.
  int get claimableContractCount =>
      _engine.buildings.containsKey('bounty_hall')
          ? _engine.bountyBoard.claimableCount
          : 0;

  /// Active Town Festival summary shown in the Top HUD ribbon, if running.
  ActiveFestivalHudSnapshot? get activeFestivalHud {
    final TownFestivalDefinition? def = _engine.townFestivals.activeDefinition;
    if (def == null || _engine.townFestivals.activeRemainingSec <= 0.0) {
      return null;
    }
    return ActiveFestivalHudSnapshot(
      name: def.name,
      remainingSec: _engine.townFestivals.activeRemainingSec.ceil(),
    );
  }

  /// Claims a completed Bounty Hall Wanted Contract.
  bool claimBountyContract(String contractId) {
    final bool ok = _engine.claimBountyContract(contractId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Rerolls incomplete Bounty Hall Wanted Contracts using Treasury gold.
  bool rerollBountyContracts() {
    final bool ok = _engine.rerollBountyContracts();
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Hosts a timed Town Festival at the Royal Festival Pavilion.
  bool startTownFestival(TownFestivalKind kind) {
    final bool ok = _engine.startTownFestival(kind);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Opens the Bounty Hall inspection drawer if constructed.
  void openBountyHall() {
    if (_engine.buildings.containsKey('bounty_hall')) {
      selectBuilding('bounty_hall');
    }
  }

  /// Opens the Royal Festival Pavilion inspection drawer if constructed.
  void openRoyalPavilion() {
    if (_engine.buildings.containsKey('royal_pavilion')) {
      selectBuilding('royal_pavilion');
    }
  }

  /// Assigns [heroId] to Cozy Adventuring Party [partyId] (`1..4`, or `null` for Solo).
  bool setHeroParty(String heroId, int? partyId) {
    final bool ok = _engine.setHeroParty(heroId, partyId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Cycles [heroId]'s Cozy Adventuring Party crest (`Solo -> P1 -> ... -> P4 -> Solo`).
  void cycleHeroParty(String heroId) {
    _engine.cycleHeroParty(heroId);
    _milestoneVersion += 1;
    notifyListeners();
  }

  /// Spends Starlight Polish to upgrade [heroId]'s permanent [slot] mastery.
  bool upgradeHeroMastery(String heroId, MasterySlot slot) {
    final bool ok = _engine.upgradeHeroMastery(heroId, slot);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Active Frontier Prestige rank (`1, 2, 3...`).
  int get frontierRank => _engine.frontierRank;

  /// Active deterministic biome theme for this Frontier.
  BiomeTheme get currentBiome => _engine.currentBiome;

  /// Whether the 5-Star Regional Apex Sovereign has been defeated this run.
  bool get apexSovereignDefeated => _engine.apexSovereignDefeated;

  /// Whether Founding a New Charter is currently ready (5★ + Apex defeated).
  bool get canFoundNewCharter => _engine.canFoundNewCharter;

  /// Whether the full-screen Radial Royal Guild Skill Tree overlay is open.
  bool get isSkillTreeOpen => _isSkillTreeOpen;

  /// Whether the HUD quick settings popover is currently expanded.
  bool get isSettingsOpen => _isSettingsOpen;

  /// Currently selected bulk building micro-upgrade batch mode.
  UpgradeBatchMode get upgradeBatchMode => _upgradeBatchMode;

  /// Whether at least one building blueprint in the Build Catalog can be built right now.
  bool get hasAffordableBuild =>
      buildableBlueprints.any((BuildableBlueprintSnapshot bp) => bp.canBuild);

  /// Read-only list of all town heroes in stable roster order so rows never
  /// jump around when heroes enter buildings, rest, recover, or level up.
  List<HeroSnapshot> get rosterHeroes {
    return _engine.heroes.map(_snapshotForHero).toList(growable: false);
  }

  /// Toggles the HUD settings popover.
  void toggleSettings() {
    _isSettingsOpen = !_isSettingsOpen;
    notifyListeners();
  }

  /// Closes the HUD settings popover if open.
  void closeSettings() {
    if (!_isSettingsOpen) {
      return;
    }
    _isSettingsOpen = false;
    notifyListeners();
  }

  /// Updates the bulk building micro-upgrade batch mode (`+1`, `+5`, `Max`).
  void setUpgradeBatchMode(UpgradeBatchMode mode) {
    if (_upgradeBatchMode == mode) {
      return;
    }
    _upgradeBatchMode = mode;
    notifyListeners();
  }

  /// Maximum Pioneer Caravan carryover slots (`2..5`).
  int get pioneerCaravanCapacity => _engine.pioneerCaravanCapacity;

  /// Selected Pioneer hero IDs for the next New Charter migration.
  Set<String> get selectedPioneerIds {
    final Set<String> validIds =
        _engine.heroes.map((HeroEntity h) => h.id).toSet();
    _selectedPioneerIds.removeWhere((String id) => !validIds.contains(id));
    return Set<String>.unmodifiable(_selectedPioneerIds);
  }

  /// Whether at least one Skill Tree node can currently be unlocked or ranked up.
  bool get hasAffordableSkillNode => SkillTreeCatalog.allNodes.any(
        (SkillNodeDefinition n) =>
            _engine.skillTree.canUpgrade(n.id, _engine.crownSeals),
      );

  /// Read-only list of all 41 Radial Royal Guild Skill Tree nodes.
  List<SkillNodeSnapshot> get skillTreeNodes {
    return SkillTreeCatalog.allNodes.map((SkillNodeDefinition node) {
      final int rank = _engine.skillTree.rankOf(node.id);
      final bool maxed = _engine.skillTree.isMaxed(node.id);
      final bool prereqsMet = _engine.skillTree.arePrerequisitesMet(node.id);
      final int? cost = _engine.skillTree.nextCost(node.id);
      final bool canAfford = cost != null && _engine.crownSeals >= cost;
      final bool canUpgrade =
          _engine.skillTree.canUpgrade(node.id, _engine.crownSeals);
      return SkillNodeSnapshot(
        id: node.id,
        name: node.name,
        description: node.description,
        quadrant: node.quadrant,
        currentRank: rank,
        maxRank: node.maxRank,
        nextCost: cost,
        isKeystone: node.isKeystone,
        isMaxed: maxed,
        prereqsMet: prereqsMet,
        canAfford: canAfford,
        canUpgrade: canUpgrade,
        position: node.treePosition,
        requiredAllNodeIds: node.requiredAllNodeIds,
        requiredAnyNodeIds: node.requiredAnyNodeIds,
        prerequisiteSummary: _formatPrerequisiteSummary(node),
      );
    }).toList(growable: false);
  }

  /// Read-only snapshot of Prestige status, Crown Seals formula, and Pioneer Caravan.
  PrestigeSnapshot get prestigeSnapshot {
    final PrestigePreview preview = _engine.evaluatePrestige();
    final List<HeroSnapshot> candidates = _engine.heroes
        .map(_snapshotForHero)
        .toList(growable: false);
    return PrestigeSnapshot(
      preview: preview,
      preservedLandmarks: List<PreservedCharterLandmark>.unmodifiable(
        _engine.accountMeta.preservedLandmarks,
      ),
      landmarkTributePerMin: _engine.accountMeta.landmarkTributeGoldPerMin,
      candidateHeroes: candidates,
      selectedPioneerIds: selectedPioneerIds,
    );
  }

  /// Current Town Charter star rank (`1..5`).
  int get charterStarRank => _engine.charterStarRank;

  /// Current Town Charter title (e.g. `Frontier Camp`).
  String get charterTitle => _engine.currentCharter.title;

  /// Current active town grid size (`8`, `12`, `16`, `20`, or `24`).
  int get townGridSize => _engine.activeTownGridSize;

  /// Current hero population cap from the active Town Charter.
  int get populationCap => _engine.currentCharter.populationCap;

  /// Number of open hero recruitment slots available right now.
  int get openHeroSlots {
    final int open = populationCap - _engine.heroes.length;
    return open > 0 ? open : 0;
  }

  /// Read-only snapshot of the Inn Tavern Visitor Board.
  TavernBoardSnapshot get tavernBoard {
    final int open = openHeroSlots;
    final int refreshCost = _engine.tavernRecruitment
        .nextManualRefreshCostForCharter(
      _engine.charterStarRank,
      discountRatio: _engine.activeDeedBonuses.tavernRefreshDiscount,
    );
    final HeroRarity pityTier = _engine.config.tavernRecruitment
        .buzzPityRarityForCharter(_engine.charterStarRank);
    final String buzzLabel =
        '${_engine.config.tavernRecruitment.tierConfig(pityTier).displayName}+';

    final List<TavernVisitorSnapshot> visitors =
        _engine.tavernRecruitment.visitors.map((TavernVisitor v) {
      final HeroRarityTierConfig tier =
          _engine.config.tavernRecruitment.tierConfig(v.rarity);
      final int cost = _engine.hireCostForVisitor(v);
      final bool canAfford = _engine.treasuryGold >= cost;
      final HeroicQuirkDefinition? quirk = v.heroicQuirk;
      final MythicHeroDefinition? mythic = v.mythicDef;
      return TavernVisitorSnapshot(
        id: v.id,
        name: v.name,
        role: v.role,
        classLabel: _formatRole(v.role),
        traitLabel: _formatTrait(v.trait),
        rarity: v.rarity,
        rarityLabel: tier.displayName,
        startingLevel: _engine.startingLevelForVisitor(v),
        hireCost: cost,
        statBonusPercent: ((tier.statMultiplier - 1.0) * 100.0).round(),
        xpBonusPercent: (tier.xpBonus * 100.0).round(),
        rentBonusPercent: (tier.rentBonus * 100.0).round(),
        isPinned: v.isPinned,
        canAfford: canAfford,
        canHire: open > 0 && canAfford,
        heroicQuirkName: quirk?.name,
        heroicQuirkSummary: quirk?.description,
        isMythic: v.isMythic,
        mythicTitle: mythic?.title,
      );
    }).toList(growable: false);

    return TavernBoardSnapshot(
      visitors: visitors,
      openSlots: open,
      rosterCount: _engine.heroes.length,
      populationCap: populationCap,
      refreshTimerSec: _engine.tavernRecruitment.refreshTimerSec,
      manualRefreshCost: refreshCost,
      canAffordRefresh: _engine.treasuryGold >= refreshCost,
      manualRefreshCount: _engine.tavernRecruitment.manualRefreshCount,
      hasPinnedVisitor:
          visitors.any((TavernVisitorSnapshot v) => v.isPinned),
      tavernBuzzCount: _engine.tavernRecruitment.tavernBuzzCount,
      tavernBuzzTarget: _engine.config.tavernRecruitment.buzzPityThreshold,
      buzzGuaranteeLabel: buzzLabel,
      hasUnpinnedMythic: _engine.tavernRecruitment.hasUnpinnedMythic,
    );
  }

  /// Highest rarity among affordable Tavern visitors when open population slots
  /// exist, driving the Top HUD `Heroes` readiness dot (`null` when hidden).
  HeroRarity? get hudRecruitmentDotRarity {
    if (openHeroSlots <= 0) {
      return null;
    }
    HeroRarity? best;
    for (final TavernVisitor v in _engine.tavernRecruitment.visitors) {
      final int cost = _engine.hireCostForVisitor(v);
      if (_engine.treasuryGold < cost) {
        continue;
      }
      if (best == null || v.rarity.index > best.index) {
        best = v.rarity;
      }
    }
    return best;
  }

  /// Total heroes currently in the town roster.
  int get totalHeroCount => _engine.heroes.length;

  /// Remaining Well-Rested bonus duration in seconds (`0` when inactive).
  double get wellRestedRemainingSec => _engine.wellRestedRemainingSec;

  /// Latest offline catch-up report awaiting user dismissal, if any.
  OfflineCatchUpReport? get pendingOfflineReport => _engine.lastOfflineReport;

  /// Whether Layout Rearrange Mode is unlocked (`2-Star+`).
  bool get canRearrangeLayout => _engine.charterStarRank >= 2;

  /// Whether Layout Rearrange Mode is currently active.
  bool get isRearrangeMode => _isRearrangeMode;

  /// Building ID currently picked up in Layout Rearrange Mode, if any.
  String? get movingBuildingId => _movingBuildingId;

  /// Blueprint ID currently queued for tap-to-place construction, if any.
  String? get pendingBuildBlueprintId => _pendingBuildBlueprintId;

  /// Simulation speed (`0.0`, `1.0`, or `2.0`).
  double get timeScale => _engine.timeScale;

  /// World config reference for coordinate conversions.
  WorldConfig get worldConfig => _engine.config.world;

  /// Combined passive Treasury gold per minute across all town buildings.
  int get totalPassiveGoldPerMin => _engine.totalPassiveGoldPerMin;

  /// Whether the Town Charter is ready for manual promotion right now.
  bool get canPromoteCharter => _engine.canPromoteCharter();

  /// Read-only snapshot of Town Charter status & promotion requirements.
  CharterSnapshot get charterSnapshot {
    final CharterTierConfig cur = _engine.currentCharter;
    final CharterProgressStatus? status = _engine.evaluateNextCharter();
    final CharterTierConfig? next = status?.nextTier;
    return CharterSnapshot(
      currentStarRank: cur.starRank,
      currentTitle: cur.title,
      gridSize: _engine.activeTownGridSize,
      populationCap: cur.populationCap,
      heroCount: _engine.heroes.length,
      bossShards: _engine.bossShards,
      builtCottages: _engine.builtHousingCount,
      nextStarRank: next?.starRank,
      nextTitle: next?.title,
      nextGridSize: next?.gridSize,
      nextPopulationCap: next?.populationCap,
      nextGoldCost: next?.goldCost,
      nextBossShardCost: next?.bossShardCost,
      requiredHeroCount: next?.requiredHeroCount,
      requiredHeroLevel: next?.requiredHeroLevel,
      qualifyingHeroCount: status?.qualifyingHeroCount,
      requiredCottages: next?.requiredCottages,
      nextUnlocksSummary: next?.unlocksSummary,
      goldReady: status?.goldReady ?? false,
      shardsReady: status?.shardsReady ?? false,
      heroesReady: status?.heroesReady ?? false,
      cottagesReady: status?.cottagesReady ?? false,
      canPromote: status?.canPromote ?? false,
    );
  }

  /// Read-only catalog of constructible v0.2 buildings & residential lots.
  List<BuildableBlueprintSnapshot> get buildableBlueprints {
    return _engine.config.buildableCatalog.map((BuildingBlueprintConfig bp) {
      final int builtCount = _engine.buildings.values
          .where(
            (BuildingState b) =>
                b.id == bp.id || b.id.startsWith('${bp.id}_'),
          )
          .length;
      final bool isUnlocked =
          _engine.charterStarRank >= bp.requiredCharterStar;
      final bool isSkillUnlocked = _engine.isBlueprintUnlockedBySkillTree(bp);
      final String? reqNodeName = bp.requiredSkillNodeId != null
          ? (SkillTreeCatalog.byId(bp.requiredSkillNodeId!)?.name ??
              bp.requiredSkillNodeId)
          : null;
      final bool canAfford = _engine.treasuryGold >= bp.buildCost;
      final bool hasSpace =
          _engine.availablePlotsForBlueprint(bp.id).isNotEmpty;
      return BuildableBlueprintSnapshot(
        id: bp.id,
        name: bp.name,
        description: bp.description,
        widthTiles: bp.footprintWidthTiles,
        heightTiles: bp.footprintHeightTiles,
        kind: bp.kind,
        buildCost: bp.buildCost,
        requiredCharterStar: bp.requiredCharterStar,
        basePassiveGoldPerMin: bp.basePassiveGoldPerMin,
        builtCount: builtCount,
        maxCount: _engine.maxCountForBlueprint(bp),
        isUnlocked: isUnlocked,
        canAfford: canAfford,
        hasOpenSpace: hasSpace,
        isSkillTreeUnlocked: isSkillUnlocked,
        requiredSkillNodeName: reqNodeName,
      );
    }).toList(growable: false);
  }

  /// Number of heroes currently active (not knocked out and not napping).
  int get activeHeroCount {
    return _engine.heroes.where((HeroEntity h) {
      return !h.isKnockedOut &&
          h.recoveryNapRemaining <= 0.0 &&
          !h.isCarriedByCart;
    }).length;
  }

  /// Number of heroes recovering from knockout or awaiting rescue.
  int get restingHeroCount {
    return _engine.heroes.where((HeroEntity h) {
      return h.isKnockedOut ||
          h.recoveryNapRemaining > 0.0 ||
          h.isCarriedByCart;
    }).length;
  }

  /// Current selection category.
  SelectionType get selectionType => _selectionType;

  /// Current selected entity ID, or `null`.
  String? get selectedId => _selectedId;

  /// Monotonically increasing token observed by the Flame camera for recentering.
  int get cameraResetSeq => _cameraResetSeq;

  /// Monotonically increasing token observed by the Flame camera to focus a portal.
  int get cameraFocusSeq => _cameraFocusSeq;

  /// Target world position requested by [focusWorldPosition], if any.
  Vector2? get cameraFocusTarget => _cameraFocusTarget;

  /// Whether town background music is muted.
  bool get isBgmMuted => _isBgmMuted;

  /// Whether tactile SFX are muted.
  bool get isSfxMuted => _isSfxMuted;

  /// Cumulative victorious Set-Piece Dungeon clears.
  int get totalDungeonsCleared => _engine.totalDungeonsCleared;

  /// Whether any Set-Piece Dungeon is currently mustering or in combat.
  bool get hasActiveDungeon => _engine.dungeonPortals.any(
        (DungeonPortalState p) =>
            p.status == DungeonStatus.mustering ||
            p.status == DungeonStatus.inProgress,
      );

  /// Frame pulse listenable incremented at simulation tick rate while a
  /// dungeon expedition is actively in progress, driving smooth 2D side-scroller
  /// repaints without rebuilding widget trees.
  ValueListenable<int> get dungeonFrameListenable => _dungeonFrameNotifier;

  /// Whether any Set-Piece Dungeon is currently in active room combat.
  bool get hasInProgressDungeon => _engine.dungeonPortals.any(
        (DungeonPortalState p) => p.status == DungeonStatus.inProgress,
      );

  /// Snapshot of the currently active in-progress Set-Piece Dungeon, if any.
  DungeonPortalSnapshot? get activeInProgressDungeon {
    for (final DungeonPortalState p in _engine.dungeonPortals) {
      if (p.status == DungeonStatus.inProgress) {
        return _snapshotForDungeon(p);
      }
    }
    return null;
  }

  /// Whether the bottom side-scroller dungeon dock should appear automatically
  /// when no other contextual drawer or placement mode is active.
  bool get shouldShowDockedDungeonScroller {
    if (_selectionType != SelectionType.none ||
        _isRearrangeMode ||
        _pendingBuildBlueprintId != null) {
      return false;
    }
    for (final DungeonPortalState p in _engine.dungeonPortals) {
      if (p.status == DungeonStatus.inProgress) {
        final String runKey = '${p.config.id}_${p.clearCount}';
        return _dismissedDungeonRunKey != runKey;
      }
    }
    return false;
  }

  /// Dismisses the docked or inspected in-progress dungeon view for this run.
  void dismissActiveDungeonView() {
    for (final DungeonPortalState p in _engine.dungeonPortals) {
      if (p.status == DungeonStatus.inProgress) {
        _dismissedDungeonRunKey = '${p.config.id}_${p.clearCount}';
        break;
      }
    }
    if (_selectionType == SelectionType.dungeon) {
      _selectionType = SelectionType.none;
      _selectedId = null;
    }
    notifyListeners();
  }

  /// Read-only list of all Set-Piece Dungeon Portals on the Perimeter Wilds.
  List<DungeonPortalSnapshot> get dungeonPortals {
    return _engine.dungeonPortals
        .map(_snapshotForDungeon)
        .toList(growable: false);
  }

  /// Read-only snapshot of the currently selected Set-Piece Dungeon Portal.
  DungeonPortalSnapshot? get selectedDungeon {
    if (_selectionType != SelectionType.dungeon || _selectedId == null) {
      return null;
    }
    for (final DungeonPortalState p in _engine.dungeonPortals) {
      if (p.config.id == _selectedId) {
        return _snapshotForDungeon(p);
      }
    }
    return null;
  }

  /// Returns a read-only snapshot of the currently selected building, if any.
  BuildingSnapshot? get selectedBuilding {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return null;
    }
    final BuildingState? b = _engine.buildings[_selectedId];
    if (b == null) {
      return null;
    }
    final List<SkillResearchSnapshot> skills = _engine.config.skills
        .where((SkillDefinition s) => s.buildingId == b.id)
        .map((SkillDefinition s) {
      final bool researched = _engine.researchedSkillIds.contains(s.id);
      final bool lockedByWing =
          s.requiresGrandmasterWing && !b.hasGrandmasterWing;
      final bool starMet = _engine.charterStarRank >= s.minCharterStar;
      return SkillResearchSnapshot(
        id: s.id,
        name: s.name,
        minLevel: s.minLevel,
        researchCost: s.researchCost,
        heroBuyCost: s.heroBuyCost,
        isResearched: researched,
        canAfford: !researched &&
            !lockedByWing &&
            starMet &&
            _engine.treasuryGold >= s.researchCost,
        minCharterStar: s.minCharterStar,
        isLockedByCharter: !starMet,
        requiresGrandmasterWing: s.requiresGrandmasterWing,
        isLockedByWing: lockedByWing,
        description: _describeSkill(s),
        cooldownSec: s.cooldownSec,
        classReq: s.classReq,
        isUltimate: s.isUltimate,
        requiredClassName: s.requiredClassId != null
            ? ClassEvolutionCatalog.byId(s.requiredClassId!).displayName
            : null,
      );
    }).toList(growable: false);

    final List<ItemDefinition> buildingItems = _engine.config.items
        .where((ItemDefinition item) => item.buildingId == b.id)
        .toList(growable: false)
      ..sort(ItemDefinition.compareTierOrder);

    final Map<String, List<ItemDefinition>> rawTracks =
        <String, List<ItemDefinition>>{};
    for (final ItemDefinition item in buildingItems) {
      rawTracks.putIfAbsent(item.trackKey, () => <ItemDefinition>[]).add(item);
    }

    final List<BuildingItemUnlockSnapshot> itemSnapshots =
        <BuildingItemUnlockSnapshot>[];
    final List<ShopUpgradeTrackSnapshot> itemTracks =
        <ShopUpgradeTrackSnapshot>[];

    for (final MapEntry<String, List<ItemDefinition>> entry
        in rawTracks.entries) {
      final List<ItemDefinition> trackDefs = entry.value
        ..sort(ItemDefinition.compareTierOrder);
      final List<BuildingItemUnlockSnapshot> tierSnaps =
          <BuildingItemUnlockSnapshot>[];
      for (int i = 0; i < trackDefs.length; i++) {
        final ItemDefinition item = trackDefs[i];
        final ItemDefinition? prev = i > 0 ? trackDefs[i - 1] : null;
        final bool unlocked = _engine.isItemUnlocked(item.id);
        final bool charterMet = _engine.charterStarRank >= item.minCharterStar;
        final bool prereqMet =
            prev == null || _engine.isItemUnlocked(prev.id);
        final bool canAfford = _engine.treasuryGold >= item.unlockCost;
        final bool canUnlock = _engine.canUnlockItem(item.id);
        final String? lockReason = !charterMet
            ? 'Needs ${item.minCharterStar}★ Charter'
            : (!prereqMet ? 'Unlock ${prev.name} first' : null);

        final BuildingItemUnlockSnapshot snap = BuildingItemUnlockSnapshot(
          id: item.id,
          name: item.name,
          type: item.type,
          classReq: item.classReq,
          tierIndex: i + 1,
          classLabel:
              item.classReq != null ? _formatRole(item.classReq!) : null,
          statSummary: _formatItemStats(item),
          minLevel: item.minLevel,
          minCharterStar: item.minCharterStar,
          unlockCost: item.unlockCost,
          heroBuyCost: item.price,
          isUnlocked: unlocked,
          isCharterMet: charterMet,
          isPrerequisiteMet: prereqMet,
          prerequisiteItemName: prev?.name,
          canAfford: canAfford,
          canUnlock: canUnlock,
          lockReason: lockReason,
        );
        tierSnaps.add(snap);
        itemSnapshots.add(snap);
      }

      final ItemDefinition head = trackDefs.first;
      final String title = switch (head.type) {
        ItemType.consumable => 'Health Vials',
        ItemType.pastry => 'Bakery Pastries',
        ItemType.charm => 'Enchanted Charms',
        ItemType.weapon =>
          '${head.classReq != null ? _formatRole(head.classReq!) : 'All'} Weapons',
        ItemType.armor =>
          '${head.classReq != null ? _formatRole(head.classReq!) : 'All'} Armor',
      };
      itemTracks.add(
        ShopUpgradeTrackSnapshot(
          trackId: entry.key,
          title: title,
          itemType: head.type,
          classReq: head.classReq,
          tiers: tierSnaps,
        ),
      );
    }

    int roleRank(HeroRole? role) => switch (role) {
          HeroRole.squire => 0,
          HeroRole.apprentice => 1,
          HeroRole.scout => 2,
          HeroRole.acolyte => 3,
          null => 4,
        };
    int typeRank(ItemType type) => switch (type) {
          ItemType.weapon => 0,
          ItemType.armor => 1,
          ItemType.consumable => 2,
          ItemType.pastry => 3,
          ItemType.charm => 4,
        };
    itemTracks.sort((ShopUpgradeTrackSnapshot a, ShopUpgradeTrackSnapshot b) {
      final int roleCmp = roleRank(a.classReq).compareTo(roleRank(b.classReq));
      if (roleCmp != 0) {
        return roleCmp;
      }
      return typeRank(a.itemType).compareTo(typeRank(b.itemType));
    });

    final List<BuildingOccupantSnapshot> occupants = _engine.heroes
        .where((HeroEntity h) => h.insideBuildingId == b.id)
        .map(
          (HeroEntity h) => BuildingOccupantSnapshot(
            heroId: h.id,
            name: h.name,
            role: h.role,
            level: h.level,
            hpFraction: h.hpRatio,
            statusText: h.statusText,
          ),
        )
        .toList(growable: false);

    String? ownerName;
    bool canUpgradeManor = false;
    if (b.ownerHeroId != null) {
      for (final HeroEntity h in _engine.heroes) {
        if (h.id == b.ownerHeroId) {
          ownerName = h.name;
          canUpgradeManor = _engine.charterStarRank >= 4 &&
              b.housingTier == HousingTier.cottage &&
              h.level >= 15 &&
              h.pocketGold >= EconomySystem.manorUpgradeCost;
          break;
        }
      }
    }

    final bool isSpecHall = b.kind == BuildingKind.specializationHall;
    final int discountedCost = b.nextUpgradeCostWithDiscount(
      _engine.skillBonuses.microUpgradeCostDiscount,
    );
    final int? exactBatchLevels = switch (_upgradeBatchMode) {
      UpgradeBatchMode.x1 => 1,
      UpgradeBatchMode.x5 => 5,
      UpgradeBatchMode.max => null,
    };
    final BuildingBulkUpgradeQuote batchQuote = _engine.quoteBuildingUpgrade(
      b.id,
      exactLevels: exactBatchLevels,
    );
    final bool wingSkillMet = _engine.isGrandmasterWingUnlockedBySkillTree(b.id);
    String? reqWingNodeName;
    for (final BuildingBlueprintConfig bp in _engine.config.buildableCatalog) {
      if (bp.id == b.id && bp.requiredWingSkillNodeId != null) {
        reqWingNodeName =
            SkillTreeCatalog.byId(bp.requiredWingSkillNodeId!)?.name ??
                bp.requiredWingSkillNodeId;
        break;
      }
    }
    return BuildingSnapshot(
      id: b.id,
      name: b.name,
      kind: b.kind,
      housingTier: b.housingTier,
      ownerHeroName: ownerName,
      housingRecoveryBonusPercent: (b.housingRecoveryBonus * 100.0).round(),
      rentPerCycle: b.rentPerCycle,
      passiveGoldPerMin: b.effectivePassiveGoldPerMin.round(),
      nextPassiveGoldPerMin: b.nextPassiveGoldPerMin.round(),
      canUpgradeManor: canUpgradeManor,
      isSpecializationHall: isSpecHall,
      hasGrandmasterWing: b.hasGrandmasterWing,
      grandmasterWingCost: b.grandmasterWingCost,
      canUpgradeGrandmasterWing: isSpecHall &&
          !b.hasGrandmasterWing &&
          wingSkillMet &&
          _engine.charterStarRank >= 4 &&
          _engine.treasuryGold >= b.grandmasterWingCost,
      isWingSkillTreeUnlocked: wingSkillMet,
      requiredWingSkillNodeName: reqWingNodeName,
      tier2ClassName: b.tier2ClassId != null
          ? ClassEvolutionCatalog.byId(b.tier2ClassId!).displayName
          : null,
      tier3ClassName: b.tier3ClassId != null
          ? ClassEvolutionCatalog.byId(b.tier3ClassId!).displayName
          : null,
      upgradeName: b.upgradeName,
      upgradeDescription: b.upgradeDescription,
      upgradeLevel: b.upgradeLevel,
      nextUpgradeCost: discountedCost,
      currentBonusPercent: b.totalBonus * 100.0,
      nextBonusPercent: b.nextBonus * 100.0,
      canAffordUpgrade: _engine.treasuryGold >= discountedCost,
      batchMode: _upgradeBatchMode,
      batchUpgradeLevels: batchQuote.levels,
      batchUpgradeCost: batchQuote.totalCost,
      batchNextBonusPercent: batchQuote.nextBonusPercent,
      batchNextPassiveGoldPerMin: batchQuote.nextPassiveGoldPerMin,
      canAffordBatchUpgrade: batchQuote.canAfford,
      items: itemSnapshots,
      itemTracks: itemTracks,
      skills: skills,
      occupants: occupants,
      tavernBoard: b.id == 'inn_cozy_tavern' ? tavernBoard : null,
      bountyBoard: b.id == 'bounty_hall' ? _buildBountyBoardSnapshot() : null,
      festivalBoard:
          b.id == 'royal_pavilion' ? _buildFestivalBoardSnapshot(b) : null,
    );
  }

  /// Returns a read-only snapshot of the currently selected hero, if any.
  HeroSnapshot? get selectedHero {
    if (_selectionType != SelectionType.hero || _selectedId == null) {
      return null;
    }
    HeroEntity? hero;
    for (final HeroEntity h in _engine.heroes) {
      if (h.id == _selectedId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      return null;
    }
    return _snapshotForHero(hero);
  }

  HeroSnapshot _snapshotForHero(HeroEntity hero) {
    final HeroEntity resolvedHero = hero;
    final List<HeroSkillSnapshot> skills = resolvedHero.learnedSkills
        .map(
          (SkillDefinition s) => HeroSkillSnapshot(
            id: s.id,
            name: s.name,
            description: _describeSkill(s),
            cooldownTotalSec: s.cooldownSec,
            cooldownRemainingSec: resolvedHero.skillCooldowns[s.id] ?? 0.0,
          ),
        )
        .toList(growable: false);

    final List<HeroStatusEffectSnapshot> statusEffects =
        _collectHeroStatusEffects(hero);
    final HeroItemSlotSnapshot weaponSlot = _buildWeaponSlot(hero);
    final HeroItemSlotSnapshot armorSlot = _buildArmorSlot(hero);
    final HeroItemSlotSnapshot potionSlot = _buildPotionSlot(hero);
    final HeroItemSlotSnapshot charmSlot = _buildCharmSlot(hero);

    final String? homeName = resolvedHero.homeBuildingId != null
        ? _engine.buildings[resolvedHero.homeBuildingId!]?.name
        : null;
    final List<CareerOptionSnapshot> careerOptions =
        _collectCareerOptions(resolvedHero);
    final ClassEvolutionDefinition? goalDef =
        resolvedHero.careerGoalClassId != null
            ? ClassEvolutionCatalog.byId(resolvedHero.careerGoalClassId!)
            : null;

    return HeroSnapshot(
      id: hero.id,
      name: hero.name,
      role: hero.role,
      classId: hero.classId,
      classDisplayName: hero.classDisplayName,
      classTier: hero.classTier,
      careerGoalClassId: hero.careerGoalClassId,
      careerGoalName: goalDef?.displayName,
      careerOptions: careerOptions,
      crestCost: goalDef?.crestCost ?? 0,
      isInDungeon: hero.isInDungeon,
      pioneerStars: hero.pioneerStars,
      lifetimeKills: hero.lifetimeKills,
      heirloomAtkBonus: hero.heirloomAtkBonus,
      rarity: hero.rarity,
      rarityLabel: _engine.config.tavernRecruitment
          .tierConfig(hero.rarity)
          .displayName,
      rarityStatBonusPercent:
          ((hero.rarityStatMultiplier - 1.0) * 100.0).round(),
      rarityXpBonusPercent: (hero.rarityXpBonus * 100.0).round(),
      rarityRentBonusPercent: (hero.rarityRentBonus * 100.0).round(),
      heroicQuirkName: hero.heroicQuirk?.name,
      heroicQuirkSummary: hero.heroicQuirk?.description,
      isMythic: hero.isMythic,
      mythicTitle: hero.mythicDef?.title,
      weaponMasteryRank: hero.weaponMasteryRank,
      weaponMasteryTitle:
          GearMasteryCatalog.byRank(hero.weaponMasteryRank).title,
      weaponMasteryBonusPercent:
          (GearMasteryCatalog.bonusForRank(hero.weaponMasteryRank) * 100.0)
              .round(),
      weaponMasteryCost:
          GearMasteryCatalog.upgradeCost(hero.weaponMasteryRank),
      canUpgradeWeaponMastery:
          _engine.canUpgradeHeroMastery(hero.id, MasterySlot.weapon),
      armorMasteryRank: hero.armorMasteryRank,
      armorMasteryTitle:
          GearMasteryCatalog.byRank(hero.armorMasteryRank).title,
      armorMasteryBonusPercent:
          (GearMasteryCatalog.bonusForRank(hero.armorMasteryRank) * 100.0)
              .round(),
      armorMasteryCost: GearMasteryCatalog.upgradeCost(hero.armorMasteryRank),
      canUpgradeArmorMastery:
          _engine.canUpgradeHeroMastery(hero.id, MasterySlot.armor),
      hasGildedFortune: hero.hasGildedFortune,
      canRetire: _engine.canRetireHero(hero.id),
      retireBlockedReason: _engine.retireBlockedReason(hero.id),
      partyId: hero.partyId,
      hasPartySynergy: hero.partySynergyDefBonus > 0.0,
      traitLabel: _formatTrait(hero.trait),
      level: hero.level,
      xp: hero.xp,
      xpToNextLevel: hero.xpToNextLevel,
      currentHp: hero.currentHp.round(),
      maxHp: hero.maxHp,
      currentMp: hero.currentMp.round(),
      maxMp: hero.maxMp,
      atk: hero.effectiveAtk,
      def: hero.effectiveDef,
      pocketGold: hero.pocketGold,
      potions: hero.potions,
      maxPotions: hero.maxPotions,
      weaponName: weaponSlot.name,
      armorName: armorSlot.name,
      weaponSlot: weaponSlot,
      armorSlot: armorSlot,
      potionSlot: potionSlot,
      charmSlot: charmSlot,
      learnedSkillNames: hero.learnedSkills
          .map((SkillDefinition s) => s.name)
          .toList(growable: false),
      skills: skills,
      statusEffects: statusEffects,
      state: hero.state,
      statusText: hero.statusText,
      homeName: homeName,
    );
  }

  /// Returns a read-only snapshot of the currently selected monster, if any.
  MonsterSnapshot? get selectedMonster {
    if (_selectionType != SelectionType.monster || _selectedId == null) {
      return null;
    }
    MonsterEntity? monster;
    for (final MonsterEntity m in _engine.monsters) {
      if (m.id == _selectedId && m.isAlive) {
        monster = m;
        break;
      }
    }
    if (monster == null) {
      return null;
    }
    final int cost = _engine.config.simulation.bountyFlagCost;
    final int bountyBonus = _engine.config.simulation.bountyBonusReward;
    return MonsterSnapshot(
      id: monster.id,
      name: monster.name,
      level: monster.level,
      currentHp: monster.currentHp.round(),
      maxHp: monster.maxHp,
      atk: monster.atk,
      def: monster.def,
      xpReward: monster.xpReward,
      goldDrop: monster.goldDrop,
      hasBountyFlag: monster.hasBountyFlag,
      isSlowed: monster.isSlowed,
      statusEffects: _collectMonsterStatusEffects(monster, bountyBonus),
      bountyCost: cost,
      bountyBonus: bountyBonus,
      canAffordBounty:
          !monster.hasBountyFlag && _engine.treasuryGold >= cost,
      ring: monster.ring,
      isElite: monster.isElite,
      bossShardDropChance: monster.bossShardDropChance,
      archetypeId: monster.archetypeId,
      isGoldenSighting: monster.isGoldenSighting,
      escapeTimerRemaining: monster.escapeTimerRemaining,
      starlightPolishReward: monster.starlightPolishReward,
      isSiegeBoss: monster.isSiegeBoss,
      siegeRank: monster.siegeRank,
      siegeShardReward: monster.isSiegeBoss
          ? FrontierSiegeSystem.shardRewardForRank(monster.siegeRank)
          : 0,
      siegeTreasuryReward: monster.isSiegeBoss
          ? FrontierSiegeSystem.treasuryRewardForRank(monster.siegeRank)
          : 0,
    );
  }

  /// Called by the Flame game loop after each frame update; throttles UI
  /// notifications to ~10 Hz and clears selection if a selected monster dies.
  void onSimulationTick(double rawDt) {
    if (_selectionType == SelectionType.monster && selectedMonster == null) {
      _selectionType = SelectionType.none;
      _selectedId = null;
      _notifyAccumulator = 0.0;
      notifyListeners();
      return;
    }
    if (hasInProgressDungeon && _engine.timeScale > 0.0) {
      _dungeonFrameNotifier.value =
          (_dungeonFrameNotifier.value + 1) & 0x7fffffff;
    }
    _notifyAccumulator += rawDt;
    final double interval =
        (_selectionType == SelectionType.hero ||
                _selectionType == SelectionType.monster ||
                _selectionType == SelectionType.dungeon ||
                hasInProgressDungeon)
            ? _heroInspectIntervalSec
            : _notifyIntervalSec;
    if (_notifyAccumulator >= interval) {
      _notifyAccumulator = 0.0;
      notifyListeners();
    }
  }

  /// Selects a building by [buildingId].
  void selectBuilding(String buildingId) {
    _isSettingsOpen = false;
    _pendingBuildBlueprintId = null;
    if (_isRearrangeMode) {
      _movingBuildingId = buildingId;
      notifyListeners();
      return;
    }
    _selectionType = SelectionType.building;
    _selectedId = buildingId;
    notifyListeners();
  }

  /// Hero ID currently tracked by the world camera while inspected, or `null`.
  String? get followedHeroId =>
      (_selectionType == SelectionType.hero &&
              _followedHeroId != null &&
              _followedHeroId == _selectedId)
          ? _followedHeroId
          : null;

  /// Whether the world camera is actively following the selected hero.
  bool get isFollowingSelectedHero => followedHeroId != null;

  /// Stops automatic camera following (e.g. after manual map panning).
  void stopFollowingHero() {
    if (_followedHeroId == null) {
      return;
    }
    _followedHeroId = null;
    notifyListeners();
  }

  /// Resumes automatic camera following for the currently selected hero.
  void resumeFollowingSelectedHero() {
    if (_selectionType != SelectionType.hero || _selectedId == null) {
      return;
    }
    _followedHeroId = _selectedId;
    notifyListeners();
  }

  /// Selects a hero by [heroId], defaulting camera follow to them until the
  /// camera is manually moved. Optionally snaps immediately when [focusCamera] is true.
  void selectHero(String heroId, {bool focusCamera = false}) {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.hero;
    _selectedId = heroId;
    _followedHeroId = heroId;
    if (focusCamera) {
      for (final HeroEntity h in _engine.heroes) {
        if (h.id == heroId) {
          _cameraFocusTarget = h.position.clone();
          _cameraFocusSeq += 1;
          break;
        }
      }
    }
    notifyListeners();
  }

  /// Opens the interactive Hero Roster quick-jump drawer.
  void openHeroRoster() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.heroRoster;
    _selectedId = 'hero_roster';
    notifyListeners();
  }

  /// Opens the Inn & Cozy Tavern drawer directly to the Tavern Visitor Board.
  void openTavernRecruitment() {
    selectBuilding('inn_cozy_tavern');
  }

  /// Hires [visitorId] from the Inn Visitor Board.
  bool hireTavernVisitor(String visitorId) {
    final HeroEntity? hired = _engine.hireTavernVisitor(visitorId);
    if (hired != null) {
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Toggles the 1-slot Pin / Reserve lock on [visitorId].
  bool togglePinTavernVisitor(String visitorId) {
    final bool ok = _engine.togglePinTavernVisitor(visitorId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Spends Treasury gold to refresh all unpinned Tavern visitors.
  bool refreshTavernVisitors() {
    final bool ok = _engine.refreshTavernVisitors();
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Gracefully retires [heroId] to the countryside and returns to the Hero
  /// Roster drawer if they were currently inspected.
  bool retireHero(String heroId) {
    final bool ok = _engine.retireHero(heroId);
    if (ok) {
      _selectedPioneerIds.remove(heroId);
      if (_selectionType == SelectionType.hero && _selectedId == heroId) {
        _selectionType = SelectionType.heroRoster;
        _selectedId = 'hero_roster';
      }
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Selects a monster by [monsterId].
  void selectMonster(String monsterId) {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.monster;
    _selectedId = monsterId;
    notifyListeners();
  }

  /// Opens the Town Charter promotion drawer.
  void openCharterSheet() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.charter;
    _selectedId = 'charter';
    notifyListeners();
  }

  /// Opens the Build Catalog drawer for new town buildings & residential lots.
  void openBuildCatalog() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.buildCatalog;
    _selectedId = 'build_catalog';
    notifyListeners();
  }

  /// Opens the Set-Piece Dungeons list drawer.
  void openDungeonList() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _selectionType = SelectionType.dungeonList;
    _selectedId = 'dungeon_list';
    notifyListeners();
  }

  /// Opens the Prestige & Pioneer Caravan drawer.
  void openPrestigeSheet() {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _isSkillTreeOpen = false;
    _selectionType = SelectionType.prestige;
    _selectedId = 'prestige';
    // Pre-populate caravan selection with highest-level heroes if empty.
    if (_selectedPioneerIds.isEmpty) {
      final List<HeroEntity> sorted = List<HeroEntity>.from(_engine.heroes)
        ..sort((HeroEntity a, HeroEntity b) => b.level.compareTo(a.level));
      for (final HeroEntity h in sorted.take(_engine.pioneerCaravanCapacity)) {
        _selectedPioneerIds.add(h.id);
      }
    }
    notifyListeners();
  }

  /// Opens the 360-degree Radial Royal Guild Skill Tree overlay.
  void openSkillTree() {
    _isSettingsOpen = false;
    _isSkillTreeOpen = true;
    notifyListeners();
  }

  /// Closes the Radial Royal Guild Skill Tree overlay.
  void closeSkillTree() {
    if (!_isSkillTreeOpen) {
      return;
    }
    _isSkillTreeOpen = false;
    notifyListeners();
  }

  /// Toggles the Radial Royal Guild Skill Tree overlay.
  void toggleSkillTree() {
    _isSkillTreeOpen = !_isSkillTreeOpen;
    notifyListeners();
  }

  /// Spends Crown Seals to unlock or upgrade [nodeId] in the Skill Tree.
  bool unlockSkillNode(String nodeId) {
    final bool ok = _engine.unlockSkillNode(nodeId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Toggles [heroId] selection in the Pioneer Caravan up to [pioneerCaravanCapacity].
  void togglePioneerSelection(String heroId) {
    if (_selectedPioneerIds.contains(heroId)) {
      _selectedPioneerIds.remove(heroId);
      notifyListeners();
      return;
    }
    if (_selectedPioneerIds.length >= _engine.pioneerCaravanCapacity) {
      return;
    }
    if (_engine.heroes.any((HeroEntity h) => h.id == heroId)) {
      _selectedPioneerIds.add(heroId);
      notifyListeners();
    }
  }

  /// Executes `Found a New Charter` Prestige migration with the chosen Pioneers.
  bool executeFoundNewCharter() {
    final List<String> chosen = selectedPioneerIds.toList(growable: false);
    final bool ok = _engine.foundNewCharter(chosen);
    if (ok) {
      _selectedPioneerIds.clear();
      _dismissedDungeonRunKey = null;
      _selectionType = SelectionType.none;
      _selectedId = null;
      _followedHeroId = null;
      _isRearrangeMode = false;
      _movingBuildingId = null;
      _pendingBuildBlueprintId = null;
      _cameraResetSeq += 1;
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Selects a Set-Piece Dungeon Portal by [dungeonId] and pans camera if [focusCamera] is set.
  void selectDungeon(String dungeonId, {bool focusCamera = false}) {
    _isSettingsOpen = false;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _dismissedDungeonRunKey = null;
    _selectionType = SelectionType.dungeon;
    _selectedId = dungeonId;
    if (focusCamera) {
      for (final DungeonPortalState p in _engine.dungeonPortals) {
        if (p.config.id == dungeonId) {
          _cameraFocusTarget = p.position.clone();
          _cameraFocusSeq += 1;
          break;
        }
      }
    }
    notifyListeners();
  }

  /// Sounds the Expedition Horn for [dungeonId] with optional Treasury gold incentive.
  bool soundExpeditionHorn(
    String dungeonId, {
    int bonusIncentiveGold = 0,
  }) {
    final bool ok = _engine.soundExpeditionHorn(
      dungeonId,
      bonusIncentiveGold: bonusIncentiveGold,
    );
    if (ok) {
      _dismissedDungeonRunKey = null;
      notifyListeners();
    }
    return ok;
  }

  /// Cancels an active dungeon muster before room entry.
  bool cancelDungeonMuster(String dungeonId) {
    final bool ok = _engine.cancelDungeonMuster(dungeonId);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Assigns a Tier-2/3 Career Evolution goal to [heroId].
  bool setHeroCareerGoal(String heroId, HeroClassId targetClassId) {
    final bool ok = _engine.setHeroCareerGoal(heroId, targetClassId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Constructs the 4-Star Grandmaster Wing on the currently selected Specialization Hall.
  bool upgradeSelectedBuildingGrandmasterWing() {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.upgradeToGrandmasterWing(_selectedId!);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Toggles looping background music mute state.
  void toggleBgmMute() {
    _isBgmMuted = !_isBgmMuted;
    _milestoneVersion += 1;
    notifyListeners();
  }

  /// Toggles tactile SFX mute state.
  void toggleSfxMute() {
    _isSfxMuted = !_isSfxMuted;
    _milestoneVersion += 1;
    notifyListeners();
  }

  /// Applies audio preferences restored from an external (cloud) save without
  /// bumping [milestoneVersion].
  void applyRestoredPreferences({
    required bool isBgmMuted,
    required bool isSfxMuted,
  }) {
    _isBgmMuted = isBgmMuted;
    _isSfxMuted = isSfxMuted;
    notifyListeners();
  }

  /// Clears transient UI selection/placement state and refreshes observers
  /// after an external save restore replaces the simulation state in-place.
  void notifyExternalStateChange() {
    _selectedPioneerIds.clear();
    _dismissedDungeonRunKey = null;
    _selectionType = SelectionType.none;
    _selectedId = null;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    _cameraResetSeq += 1;
    notifyListeners();
  }

  /// Clears the current drawer selection and active placement modes.
  void clearSelection() {
    if (_selectionType == SelectionType.none &&
        !_isRearrangeMode &&
        !_isSettingsOpen &&
        _pendingBuildBlueprintId == null) {
      return;
    }
    _isSettingsOpen = false;
    _selectionType = SelectionType.none;
    _selectedId = null;
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    notifyListeners();
  }

  /// Toggles Layout Rearrange Mode (`2-Star+` unlock).
  bool toggleRearrangeMode() {
    if (!canRearrangeLayout) {
      return false;
    }
    _pendingBuildBlueprintId = null;
    _isRearrangeMode = !_isRearrangeMode;
    _movingBuildingId = null;
    if (_isRearrangeMode) {
      _selectionType = SelectionType.none;
      _selectedId = null;
    }
    notifyListeners();
    return true;
  }

  /// Attempts to move the currently selected building in Rearrange Mode to
  /// curated [plotId].
  bool moveSelectedBuildingToPlot(String plotId) {
    final String? id = _movingBuildingId;
    if (!_isRearrangeMode || id == null) {
      return false;
    }
    final bool moved = _engine.moveBuildingToPlot(id, plotId);
    if (moved) {
      _movingBuildingId = null;
      _milestoneVersion += 1;
      notifyListeners();
    }
    return moved;
  }

  /// Attempts to move the currently selected building in Rearrange Mode to
  /// tile coordinates `(gridX, gridY)`.
  bool moveSelectedBuildingToTile(int gridX, int gridY) {
    final String? id = _movingBuildingId;
    if (!_isRearrangeMode || id == null) {
      return false;
    }
    final bool moved = _engine.moveBuilding(id, gridX, gridY);
    if (moved) {
      _movingBuildingId = null;
      _milestoneVersion += 1;
      notifyListeners();
    }
    return moved;
  }

  /// Enters tap-to-place construction mode for [blueprintId].
  void startPlacingBlueprint(String blueprintId) {
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = blueprintId;
    _selectionType = SelectionType.none;
    _selectedId = null;
    notifyListeners();
  }

  /// Cancels any active placement or rearrange mode cleanly.
  void cancelPlacementMode() {
    _isRearrangeMode = false;
    _movingBuildingId = null;
    _pendingBuildBlueprintId = null;
    notifyListeners();
  }

  /// Constructs the pending blueprint on curated [plotId].
  bool constructPendingAtPlot(String plotId) {
    final String? bpId = _pendingBuildBlueprintId;
    if (bpId == null) {
      return false;
    }
    final BuildingState? created =
        _engine.constructBuildingOnPlot(bpId, plotId);
    if (created != null) {
      _pendingBuildBlueprintId = null;
      _selectionType = SelectionType.building;
      _selectedId = created.id;
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Constructs the pending blueprint at tile `(gridX, gridY)`.
  bool constructPendingAtTile(int gridX, int gridY) {
    final String? bpId = _pendingBuildBlueprintId;
    if (bpId == null) {
      return false;
    }
    final BuildingState? created = _engine.constructBuilding(bpId, gridX, gridY);
    if (created != null) {
      _pendingBuildBlueprintId = null;
      _selectionType = SelectionType.building;
      _selectedId = created.id;
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Automatically finds an open curated plot and constructs [blueprintId].
  bool autoConstructBlueprint(String blueprintId) {
    final List<TownPlot> openPlots =
        _engine.availablePlotsForBlueprint(blueprintId);
    if (openPlots.isEmpty) {
      return false;
    }
    final BuildingState? created =
        _engine.constructBuildingOnPlot(blueprintId, openPlots.first.id);
    if (created != null) {
      _pendingBuildBlueprintId = null;
      _selectionType = SelectionType.building;
      _selectedId = created.id;
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Manually promotes the Town Charter to the next star rank.
  bool promoteCharter() {
    final bool ok = _engine.promoteCharter();
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Upgrades the selected Cottage to a Two-Story Manor if eligible.
  bool upgradeSelectedCottageToManor() {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.upgradeCottageToManor(_selectedId!);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Applies [elapsed] offline absence rewards & notifies UI banner.
  OfflineCatchUpReport applyOfflineAbsence(Duration elapsed) {
    final OfflineCatchUpReport report = _engine.applyOfflineAbsence(elapsed);
    notifyListeners();
    return report;
  }

  /// Dismisses the offline welcome-back summary card.
  void dismissOfflineReport() {
    _engine.clearOfflineReport();
    notifyListeners();
  }

  /// Sets the simulation speed multiplier (`0.0`, `1.0`, `2.0`).
  void setTimeScale(double scale) {
    _engine.setTimeScale(scale);
    _milestoneVersion += 1;
    notifyListeners();
  }

  /// Upgrades the currently selected building if Treasury gold is sufficient.
  bool upgradeSelectedBuilding() {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.upgradeBuilding(_selectedId!);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Upgrades the currently selected building using the active
  /// [upgradeBatchMode] (`x1`, `x5`, or `max`).
  bool upgradeSelectedBuildingWithBatch() {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return false;
    }
    final int? exactLevels = switch (_upgradeBatchMode) {
      UpgradeBatchMode.x1 => 1,
      UpgradeBatchMode.x5 => 5,
      UpgradeBatchMode.max => null,
    };
    final int upgraded = _engine.upgradeBuildingBulk(
      _selectedId!,
      exactLevels: exactLevels,
    );
    if (upgraded > 0) {
      _milestoneVersion += 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Researches [skillId] at a Guild Hall if Treasury gold is sufficient.
  bool researchSkill(String skillId) {
    final bool ok = _engine.researchSkill(skillId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Unlocks [itemId] for sale at its shop building if requirements & gold are met.
  bool unlockItem(String itemId) {
    final bool ok = _engine.unlockItem(itemId);
    if (ok) {
      _milestoneVersion += 1;
      notifyListeners();
    }
    return ok;
  }

  /// Places a Priority Bounty Flag on the currently selected monster.
  bool placeBountyOnSelectedMonster() {
    if (_selectionType != SelectionType.monster || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.placeBountyFlag(_selectedId!);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Triggers the Flame camera to recenter on the South Town Gate.
  void requestCameraRecenter() {
    _followedHeroId = null;
    _cameraResetSeq += 1;
    notifyListeners();
  }

  List<StatusEffectSnapshot> _collectMonsterStatusEffects(
    MonsterEntity monster,
    int bountyBonus,
  ) {
    final List<StatusEffectSnapshot> effects = <StatusEffectSnapshot>[];
    if (monster.isSlowed) {
      final int pct = (monster.slowMultiplier * 100.0).round();
      effects.add(
        StatusEffectSnapshot(
          id: 'frost_slow',
          name: 'Chilled',
          description:
              'Movement speed reduced by $pct% by Frost Nova.',
          isBuff: false,
          remainingSec: monster.slowRemaining,
          totalSec: SkillCatalog.frostNova.durationSec,
        ),
      );
    }
    if (monster.hasBountyFlag) {
      effects.add(
        StatusEffectSnapshot(
          id: 'bounty_marked',
          name: 'Priority Bounty',
          description:
              'Targeted by a Sovereign Bounty Flag. Heroes prioritize this '
              'monster for a +${bountyBonus}g kill bonus.',
          isBuff: false,
        ),
      );
    }
    if (monster.isMarked) {
      final int ampPct = (monster.markedDamageAmp * 100.0).round();
      effects.add(
        StatusEffectSnapshot(
          id: 'marked_target',
          name: 'Marked Target',
          description:
              "Scout's Hunter Mark exposes weak points (+$ampPct% incoming damage).",
          isBuff: false,
          remainingSec: monster.markedRemaining,
          totalSec: SkillCatalog.markedTarget.durationSec,
        ),
      );
    }
    if (monster.hasThorns) {
      final int refPct = (monster.thornsReflectRatio * 100.0).round();
      effects.add(
        StatusEffectSnapshot(
          id: 'thorny_bulwark',
          name: 'Thorny Bulwark',
          description:
              'Briar shield reflects $refPct% of incoming melee and ranged damage.',
          isBuff: true,
          remainingSec: monster.thornsRemaining,
          totalSec: 4.0,
        ),
      );
    }
    if (monster.targetHeroId != null) {
      String targetName = 'a hero';
      for (final HeroEntity h in _engine.heroes) {
        if (h.id == monster.targetHeroId) {
          targetName = h.name;
          break;
        }
      }
      effects.add(
        StatusEffectSnapshot(
          id: 'engaged',
          name: 'In Combat',
          description: 'Actively attacking $targetName.',
          isBuff: false,
        ),
      );
    }
    return effects;
  }

  List<HeroStatusEffectSnapshot> _collectHeroStatusEffects(HeroEntity hero) {
    final List<HeroStatusEffectSnapshot> effects = <HeroStatusEffectSnapshot>[];
    if (hero.hasAegisAura) {
      final double warriorBonus =
          _engine.buildings['warriors_hall']?.totalBonus ?? 0.0;
      final double totalDur =
          SkillCatalog.aegisAura.durationSec * (1.0 + warriorBonus);
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'aegis_aura',
          name: 'Aegis Aura',
          description:
              'Reduces incoming combat damage by 35% while the cyan rune barrier holds.',
          isBuff: true,
          remainingSec: hero.aegisBuffRemaining,
          totalSec: totalDur,
        ),
      );
    }
    if (hero.levelUpPulseRemaining > 0.0) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'level_up_glow',
          name: 'Level Up Surge',
          description:
              'Recently leveled up! HP and MP were restored to full with boosted stats.',
          isBuff: true,
          remainingSec: hero.levelUpPulseRemaining,
          totalSec: 1.2,
        ),
      );
    }
    if (hero.isCarriedByCart) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'rescue_transit',
          name: 'Rescue Cart Transit',
          description:
              'Safely stowed in the invulnerable Inn Rescue Cart en route back to town.',
          isBuff: true,
        ),
      );
    } else if (hero.isKnockedOut) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'knocked_out',
          name: 'Knocked Out',
          description:
              'Surrendered at 0 HP. Monsters ignore this hero until the Inn Rescue Cart arrives.',
          isBuff: false,
        ),
      );
    }
    if (hero.recoveryNapRemaining > 0.0) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'recovery_nap',
          name: 'Recovery Nap',
          description:
              'Resting in an Inn bed with hot cocoa, recovering from knockout.',
          isBuff: false,
          remainingSec: hero.recoveryNapRemaining,
          totalSec: hero.recoveryNapTotal,
        ),
      );
    } else if (hero.state == HeroState.restAtInn && !hero.isKnockedOut) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'inn_rest',
          name: 'Inn Recovery',
          description:
              'Relaxing at the Inn & Cozy Tavern while HP and MP regenerate.',
          isBuff: true,
        ),
      );
    }
    if (hero.hasSanctuaryWard) {
      final double acolyteBonus =
          _engine.buildings['acolytes_chapel']?.totalBonus ?? 0.0;
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'sanctuary_ward',
          name: 'Sanctuary Ward',
          description:
              'Golden Acolyte ward reducing incoming damage by 30%.',
          isBuff: true,
          remainingSec: hero.sanctuaryBuffRemaining,
          totalSec:
              SkillCatalog.sanctuaryWard.durationSec * (1.0 + acolyteBonus),
        ),
      );
    }
    if (hero.hasHasteBuff) {
      final int pct = (hero.hasteMultiplier * 100.0).round();
      final double acolyteBonus =
          _engine.buildings['acolytes_chapel']?.totalBonus ?? 0.0;
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'blessing_of_haste',
          name: 'Blessing of Haste',
          description:
              'Acolyte hymn increases movement and attack speed by +$pct%.',
          isBuff: true,
          remainingSec: hero.hasteBuffRemaining,
          totalSec:
              SkillCatalog.blessingOfHaste.durationSec * (1.0 + acolyteBonus),
        ),
      );
    }
    if (hero.hasGildedFortune) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'gilded_fortune',
          name: 'Gilded Fortune',
          description:
              'Golden Wilds blessing granting +25% monster gold drops.',
          isBuff: true,
          remainingSec: hero.gildedFortuneRemaining,
          totalSec: GoldenWildsSystem.gildedFortuneDurationSec,
        ),
      );
    }
    if (hero.hasPastryBuff) {
      final int pct = (hero.pastryHasteBonus * 100.0).round();
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'pastry_haste',
          name: 'Bakery Pastry Rush',
          description:
              'Warm Cozy Bakery treat grants +$pct% attack and movement speed.',
          isBuff: true,
          remainingSec: hero.pastryBuffRemaining,
          totalSec: 45.0,
        ),
      );
    }
    if (hero.hasEvasiveBuff) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'evasive_roll',
          name: 'Evasive Sprint',
          description:
              'Scout tumble burst granting +25% movement speed.',
          isBuff: true,
          remainingSec: hero.evasiveBuffRemaining,
          totalSec: SkillCatalog.evasiveRoll.durationSec,
        ),
      );
    }
    if (_engine.isWellRested) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'well_rested',
          name: 'Well-Rested',
          description:
              'Town hospitality grants +25% XP and +25% Gold drops after returning.',
          isBuff: true,
          remainingSec: _engine.wellRestedRemainingSec,
          totalSec: OfflineCatchUpSystem.wellRestedDurationSec,
        ),
      );
    }
    if (hero.isSlowed) {
      final int pct = (hero.slowMultiplier * 100.0).round();
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'chilled',
          name: 'Frostfire Chill',
          description: 'Glacial Wyrm breath slowed movement speed by $pct%.',
          isBuff: false,
          remainingSec: hero.slowRemaining,
          totalSec: 3.0,
        ),
      );
    }
    if (hero.housingRecoveryBonus > 0.0) {
      final int pct = (hero.housingRecoveryBonus * 100.0).round();
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'housing_bonus',
          name: 'Homeowner Sanctuary',
          description:
              'Personal Cottage/Manor accelerates knockout recovery speed by +$pct% '
              'and pays Treasury rent.',
          isBuff: true,
        ),
      );
    }
    if (hero.cozyBedsBonus > 0.0) {
      final String pct = (hero.cozyBedsBonus * 100.0).toStringAsFixed(1);
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'cozy_beds',
          name: 'Cozy Beds Blessing',
          description:
              'Inn upgrade grants +$pct% max HP/MP and faster knockout recovery.',
          isBuff: true,
        ),
      );
    }
    return effects;
  }

  HeroItemSlotSnapshot _buildWeaponSlot(HeroEntity hero) {
    final ItemDefinition? wpn = hero.equippedWeapon;
    if (wpn == null) {
      final String starterName = switch (hero.role) {
        HeroRole.squire => 'Training Blade',
        HeroRole.apprentice => 'Wooden Twig',
        HeroRole.scout => 'Practice Bow',
        HeroRole.acolyte => 'Brass Bell',
      };
      return HeroItemSlotSnapshot(
        slotId: 'weapon',
        itemId: null,
        name: starterName,
        badgeText: 'Starter',
        description:
            'Basic starter gear (+0 ATK). Hero will purchase stronger weapons '
            'from the Weapon & Armor Smithy once enough loot is gathered.',
        isPopulated: false,
      );
    }
    return HeroItemSlotSnapshot(
      slotId: 'weapon',
      itemId: wpn.id,
      name: wpn.name,
      badgeText: '+${wpn.atkBonus} ATK',
      description:
          'Equipped Smithy weapon granting +${wpn.atkBonus} ATK '
          '(Lv.${wpn.minLevel}+ tier, worth ${wpn.price}g).',
      isPopulated: true,
    );
  }

  HeroItemSlotSnapshot _buildArmorSlot(HeroEntity hero) {
    final ItemDefinition? arm = hero.equippedArmor;
    if (arm == null) {
      return const HeroItemSlotSnapshot(
        slotId: 'armor',
        itemId: null,
        name: 'Cloth Tunic',
        badgeText: 'Starter',
        description:
            'Simple traveler tunic (+0 DEF). Armor upgrades unlock at Lv.2+ '
            'in the Weapon & Armor Smithy.',
        isPopulated: false,
      );
    }
    final List<String> stats = <String>[
      if (arm.hpBonus > 0) '+${arm.hpBonus} HP',
      if (arm.defBonus > 0) '+${arm.defBonus} DEF',
      if (arm.mpBonus > 0) '+${arm.mpBonus} MP',
    ];
    return HeroItemSlotSnapshot(
      slotId: 'armor',
      itemId: arm.id,
      name: arm.name,
      badgeText: stats.join(' • '),
      description:
          'Equipped Smithy armor granting ${stats.join(', ')} '
          '(Lv.${arm.minLevel}+ tier, worth ${arm.price}g).',
      isPopulated: true,
    );
  }

  HeroItemSlotSnapshot _buildPotionSlot(HeroEntity hero) {
    final ItemDefinition? bestPotion = _engine.economy.findBestUnlockedPotion(
      hero,
      _engine.config.items,
      unlockedItemIds: _engine.unlockedItemIds,
      charterStarRank: _engine.charterStarRank,
    );
    final double apothecaryBonus =
        _engine.buildings['apothecary']?.totalBonus ?? 0.0;
    final int baseHeal = bestPotion?.healAmount ?? 40;
    final int healAmt = (baseHeal * (1.0 + apothecaryBonus)).round();
    final int triggerPct = (hero.potionHpThreshold * 100.0).round();
    final String potionName = bestPotion?.name ?? 'Minor Health Vial';
    final int potionPrice = bestPotion?.price ?? 15;
    return HeroItemSlotSnapshot(
      slotId: 'potion',
      itemId: bestPotion?.id ?? 'potion_minor_hp',
      name: potionName,
      badgeText: '${hero.potions}/${hero.maxPotions}',
      description:
          'Restores $healAmt HP automatically in combat when HP drops below '
          '$triggerPct%. Restocked at the Alchemy Apothecary for ${potionPrice}g each.',
      isPopulated: hero.potions > 0,
      count: hero.potions,
      maxCount: hero.maxPotions,
    );
  }

  HeroItemSlotSnapshot _buildCharmSlot(HeroEntity hero) {
    final ItemDefinition? charm = hero.equippedCharm;
    if (charm == null) {
      return const HeroItemSlotSnapshot(
        slotId: 'charm',
        itemId: null,
        name: 'No Charm',
        badgeText: 'Empty',
        description:
            "Enchanted Charms grant bonus ATK, DEF, HP & monster gold drops. "
            "Build the Enchanter's Workshop at 3★ Charter.",
        isPopulated: false,
      );
    }
    final int goldPct = (hero.effectiveCharmGoldDropBonus * 100.0).round();
    final List<String> stats = <String>[
      if (hero.effectiveCharmAtkBonus > 0) '+${hero.effectiveCharmAtkBonus} ATK',
      if (hero.effectiveCharmDefBonus > 0) '+${hero.effectiveCharmDefBonus} DEF',
      if (hero.effectiveCharmHpBonus > 0) '+${hero.effectiveCharmHpBonus} HP',
      if (goldPct > 0) '+$goldPct% Gold',
    ];
    return HeroItemSlotSnapshot(
      slotId: 'charm',
      itemId: charm.id,
      name: charm.name,
      badgeText: goldPct > 0 ? '+$goldPct% Gold' : 'Equipped',
      description:
          "Equipped Enchanter's Charm granting ${stats.join(', ')} "
          '(scaled by Arcane Etching, worth ${charm.price}g).',
      isPopulated: true,
    );
  }

  BountyBoardSnapshot _buildBountyBoardSnapshot() {
    _engine.bountyBoard.ensurePopulated(_engine.charterStarRank);
    final int rerollCost =
        _engine.bountyBoard.rerollCostForCharter(_engine.charterStarRank);
    final List<WantedContractSnapshot> list = _engine.bountyBoard.contracts
        .map(
          (WantedContract c) => WantedContractSnapshot(
            id: c.id,
            title: c.title,
            description: c.description,
            progress: c.progress,
            targetCount: c.targetCount,
            progressFraction: c.progressFraction,
            isComplete: c.isComplete,
            rewardGold: (c.rewardGold *
                    (1.0 +
                        (_engine.buildings['bounty_hall']?.totalBonus ?? 0.0)))
                .round(),
            rewardBossShards: c.rewardBossShards,
            rewardStarlightPolish: c.rewardStarlightPolish,
            rewardHeroStipend: c.rewardHeroStipend,
          ),
        )
        .toList(growable: false);
    final bool hasIncomplete =
        list.any((WantedContractSnapshot c) => !c.isComplete);
    return BountyBoardSnapshot(
      contracts: list,
      completedCount: _engine.bountyBoard.completedCount,
      claimableCount: _engine.bountyBoard.claimableCount,
      rerollCost: rerollCost,
      canAffordReroll:
          hasIncomplete && _engine.treasuryGold >= rerollCost,
      hasIncompleteContracts: hasIncomplete,
    );
  }

  TownFestivalBoardSnapshot _buildFestivalBoardSnapshot(BuildingState pavilion) {
    final TownFestivalSystem fs = _engine.townFestivals;
    final TownFestivalDefinition? activeDef = fs.activeDefinition;
    final double total = fs.activeTotalSec;
    final double frac =
        total > 0.0 ? (fs.activeRemainingSec / total).clamp(0.0, 1.0) : 0.0;
    final List<TownFestivalOptionSnapshot> options = TownFestivalCatalog.all
        .map(
          (TownFestivalDefinition d) => TownFestivalOptionSnapshot(
            kind: d.kind,
            name: d.name,
            description: d.description,
            goldCost: d.goldCost,
            bossShardCost: d.bossShardCost,
            durationSec:
                (d.baseDurationSec * (1.0 + pavilion.totalBonus)).round(),
            cooldownRemainingSec: fs.cooldownFor(d.kind).ceil(),
            isActive: fs.activeFestival == d.kind,
            canStart: fs.canStart(
              d.kind,
              treasuryGold: _engine.treasuryGold,
              bossShards: _engine.bossShards,
              hasPavilion: true,
            ),
          ),
        )
        .toList(growable: false);
    return TownFestivalBoardSnapshot(
      activeFestivalName: activeDef?.name,
      activeRemainingSec: fs.activeRemainingSec.ceil(),
      activeTotalSec: total.ceil(),
      activeFraction: frac,
      options: options,
    );
  }

  DungeonPortalSnapshot _snapshotForDungeon(DungeonPortalState portal) {
    final List<DungeonPartyMemberSnapshot> party = <DungeonPartyMemberSnapshot>[];
    for (final String heroId in portal.partyHeroIds) {
      for (final HeroEntity h in _engine.heroes) {
        if (h.id == heroId) {
          final bool facingLeft = h.attackLungeRemaining > 0.0 &&
                  h.attackDirection.x.abs() > 0.05
              ? h.attackDirection.x < 0.0
              : (h.velocity.x.abs() > 2.0 ? h.velocity.x < 0.0 : false);
          party.add(
            DungeonPartyMemberSnapshot(
              heroId: h.id,
              name: h.name,
              classDisplayName: h.classDisplayName,
              role: h.role,
              level: h.level,
              hpFraction: h.hpRatio,
              isDowned: h.isDungeonDowned || h.isKnockedOut,
              classId: h.classId,
              classTier: h.classTier,
              currentHp: h.currentHp.round(),
              maxHp: h.maxHp,
              posX: h.position.x,
              posY: h.position.y,
              velX: h.velocity.x,
              velY: h.velocity.y,
              facingLeft: facingLeft,
              attackSwingRemaining: h.attackSwingRemaining,
              attackLungeRemaining: h.attackLungeRemaining,
              attackDirX: h.attackDirection.x,
              attackDirY: h.attackDirection.y,
              hitFlashRemaining: h.hitFlashRemaining,
              hitRecoilRemaining: h.hitRecoilRemaining,
              hasAegisAura: h.hasAegisAura,
              hasBarrierShield: h.hasBarrierShield,
              hasSanctuaryWard: h.hasSanctuaryWard,
              hasHasteBuff: h.hasHasteBuff,
              isStunned: h.isStunned,
              isSlowed: h.isSlowed,
              hasEquippedWeapon: h.equippedWeapon != null,
            ),
          );
          break;
        }
      }
    }

    final List<DungeonEnemySnapshot> enemies = portal.roomEnemies
        .map(
          (MonsterEntity m) => DungeonEnemySnapshot(
            id: m.id,
            name: m.name,
            level: m.level,
            currentHp: m.currentHp.round(),
            maxHp: m.maxHp,
            isBoss: m.archetypeId == portal.config.bossId,
            archetypeId: m.archetypeId,
            posX: m.position.x,
            posY: m.position.y,
            visualScale: m.visualScale,
            facingLeft: m.attackDirection.x <= 0.1,
            attackLungeRemaining: m.attackLungeRemaining,
            attackDirX: m.attackDirection.x,
            attackDirY: m.attackDirection.y,
            hitFlashRemaining: m.hitFlashRemaining,
            hitRecoilRemaining: m.hitRecoilRemaining,
            isSlowed: m.isSlowed,
            hasThorns: m.hasThorns,
            isMarked: m.isMarked,
            hasEnraged: m.hasEnraged,
          ),
        )
        .toList(growable: false);

    final List<DungeonVfxSnapshot> effects = portal.activeEffects
        .map(
          (DungeonVisualEffect fx) => DungeonVfxSnapshot(
            kind: fx.kind,
            startX: fx.startPos.x,
            startY: fx.startPos.y,
            endX: fx.endPos.x,
            endY: fx.endPos.y,
            text: fx.text,
            progress: fx.progress,
            colorHex: fx.colorHex,
          ),
        )
        .toList(growable: false);

    final bool anotherActive = _engine.dungeonPortals.any(
      (DungeonPortalState other) =>
          other.config.id != portal.config.id &&
          (other.status == DungeonStatus.mustering ||
              other.status == DungeonStatus.inProgress),
    );
    final bool hasReadyHero = _engine.heroes.any(
      (HeroEntity h) =>
          !h.isKnockedOut && !h.isCarriedByCart && h.activeDungeonId == null,
    );

    return DungeonPortalSnapshot(
      id: portal.config.id,
      name: portal.config.name,
      bossId: portal.config.bossId,
      bossName: portal.config.bossName,
      bossMechanicSummary: portal.config.bossMechanicSummary,
      recommendedLevel: portal.config.recommendedLevel,
      requiredCharterStar: portal.config.requiredCharterStar,
      bossShardReward: portal.config.bossShardReward,
      partyGoldReward: portal.config.partyGoldReward,
      isUnlocked: portal.isUnlocked,
      status: portal.status,
      timerSec: portal.timerSec,
      clearCount: portal.clearCount,
      bonusIncentiveGold: portal.bonusIncentiveGold,
      currentRoomNumber: portal.currentRoomNumber,
      totalRooms: portal.config.rooms.length,
      statusSummary: portal.statusSummary,
      party: party,
      roomEnemies: enemies,
      canSoundHorn: portal.isUnlocked &&
          portal.status == DungeonStatus.idle &&
          !anotherActive &&
          hasReadyHero,
      worldPosition: portal.position.clone(),
      accentColorHex: portal.config.accentColorHex,
      tier: portal.config.tier,
      crownSealReward: portal.config.crownSealReward,
      requiresApexDefeated: portal.config.requiresApexDefeated,
      apexDefeated: _engine.apexSovereignDefeated,
      currentRoomName: portal.currentRoomName,
      interRoomPauseSec: portal.interRoomPauseSec,
      elapsedAnimSec: portal.elapsedAnimSec,
      scrollDistance: portal.scrollDistance,
      chamberWidth: DungeonPortalState.chamberWidth,
      chamberHeight: DungeonPortalState.chamberHeight,
      activeEffects: effects,
    );
  }

  String _formatPrerequisiteSummary(SkillNodeDefinition node) {
    if (node.requiredAllNodeIds.isEmpty && node.requiredAnyNodeIds.isEmpty) {
      return 'Root Keystone (Always Unlocked)';
    }
    final List<String> parts = <String>[];
    for (final String id in node.requiredAllNodeIds) {
      final SkillNodeDefinition? req = SkillTreeCatalog.byId(id);
      parts.add(req?.name ?? id);
    }
    if (node.requiredAnyNodeIds.isNotEmpty) {
      final String anyStr = node.requiredAnyNodeIds
          .map((String id) => SkillTreeCatalog.byId(id)?.name ?? id)
          .join(' OR ');
      parts.add('($anyStr)');
    }
    return 'Requires: ${parts.join(' + ')}';
  }

  List<CareerOptionSnapshot> _collectCareerOptions(HeroEntity hero) {
    final List<ClassEvolutionDefinition> children =
        ClassEvolutionCatalog.childrenOf(hero.classId);
    return children.map((ClassEvolutionDefinition def) {
      String reqBuildingName = 'Town Hall';
      for (final BuildingBlueprintConfig bp
          in _engine.config.buildableCatalog) {
        if (bp.id == def.requiredBuildingId) {
          reqBuildingName = bp.name;
          break;
        }
      }
      final BuildingState? hall = def.requiredBuildingId != null
          ? _engine.buildings[def.requiredBuildingId!]
          : null;
      final bool levelMet = hero.level >= def.minLevel;
      final bool buildingMet = def.requiredBuildingId == null || hall != null;
      final bool wingMet =
          !def.requiresGrandmasterWing || (hall?.hasGrandmasterWing ?? false);

      String? lockReason;
      if (!buildingMet) {
        lockReason = 'Build $reqBuildingName (3★)';
      } else if (!wingMet) {
        lockReason = 'Build Grandmaster Wing (4★)';
      } else if (!levelMet) {
        lockReason = 'Requires Lv.${def.minLevel}';
      }

      return CareerOptionSnapshot(
        classId: def.id,
        displayName: def.displayName,
        tier: def.tier,
        roleSummary: def.roleSummary,
        crestCost: def.crestCost,
        minLevel: def.minLevel,
        requiredBuildingName: reqBuildingName,
        requiresGrandmasterWing: def.requiresGrandmasterWing,
        isSelected: hero.careerGoalClassId == def.id,
        isLevelMet: levelMet,
        isBuildingMet: buildingMet,
        isWingMet: wingMet,
        canPromoteNow: levelMet &&
            buildingMet &&
            wingMet &&
            hero.pocketGold >= def.crestCost,
        lockReason: lockReason,
      );
    }).toList(growable: false);
  }

  static String _describeSkill(SkillDefinition s) {
    if (s.id == SkillCatalog.aegisAura.id) {
      final int pct = (s.damageReduction * 100).round();
      return 'Projects a rotating rune barrier reducing incoming damage by '
          '$pct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.fireball.id) {
      final int pct = (s.atkMultiplier * 100).round();
      return 'Launches a blazing orb dealing $pct% ATK AoE damage in a '
          '${s.aoeRadiusPx.toStringAsFixed(0)}px radius '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.frostNova.id) {
      final int dmgPct = (s.atkMultiplier * 100).round();
      final int slowPct = (s.slowMultiplier * 100).round();
      return 'Erupts an icy burst dealing $dmgPct% ATK AoE damage in an '
          '${s.aoeRadiusPx.toStringAsFixed(0)}px radius and slowing enemies '
          'by $slowPct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.piercingVolley.id) {
      final int pct = (s.atkMultiplier * 100).round();
      return 'Fires a fan of emerald-fletched arrows dealing $pct% ATK AoE '
          'damage in a ${s.aoeRadiusPx.toStringAsFixed(0)}px spread '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.evasiveRoll.id) {
      return 'Acrobatic backstep tumbling away from close threats and granting '
          '+25% speed for ${s.durationSec.toStringAsFixed(1)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.markedTarget.id) {
      final int amp = (s.damageAmp * 100).round();
      return 'Marks an enemy for ${s.durationSec.toStringAsFixed(0)}s so all '
          'allies deal +$amp% extra damage (${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.sunbeamHeal.id) {
      return 'Calls a warm sunbeam healing an injured ally for ${s.healAmount} HP '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.blessingOfHaste.id) {
      final int pct = (s.hasteBonus * 100).round();
      return 'Grants an ally +$pct% movement and attack speed for '
          '${s.durationSec.toStringAsFixed(0)}s (${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.sanctuaryWard.id) {
      final int pct = (s.damageReduction * 100).round();
      return 'Shields an ally with golden light reducing incoming damage by '
          '$pct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.tauntSlam.id) {
      final int pct = (s.atkMultiplier * 100).round();
      return 'Slams the ground for $pct% ATK AoE damage and forces monsters '
          'within ${s.aoeRadiusPx.toStringAsFixed(0)}px to target the Squire '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.ironBulwark.id) {
      final int shieldPct = (s.shieldRatio * 100).round();
      final int drPct = (s.damageReduction * 100).round();
      return 'Raises a reinforced barrier shielding $shieldPct% Max HP and '
          'reducing incoming damage by $drPct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.arcaneWard.id) {
      final int shieldPct = (s.shieldRatio * 100).round();
      final int dmgPct = (s.atkMultiplier * 100).round();
      return 'Surrounds the caster in a $shieldPct% Max HP barrier while blasting '
          'nearby foes for $dmgPct% ATK (${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.infernoLance.id) {
      final int pct = (s.atkMultiplier * 100).round();
      return 'Fires a focused magma spear dealing $pct% ATK single-target burst '
          '(${s.cooldownSec.toStringAsFixed(1)}s CD).';
    }
    if (s.id == SkillCatalog.snareTrap.id) {
      final int dmgPct = (s.atkMultiplier * 100).round();
      final int slowPct = (s.slowMultiplier * 100).round();
      return 'Deploys briar snares dealing $dmgPct% ATK AoE and slowing fast '
          'enemies by $slowPct% for ${s.durationSec.toStringAsFixed(1)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.focusBarrage.id) {
      final int dmgPct = (s.atkMultiplier * 100).round();
      final int ampPct = (s.damageAmp * 100).round();
      return 'Unleashes a volley dealing $dmgPct% ATK and marking targets for '
          '+$ampPct% incoming damage (${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.groupMend.id) {
      return 'Calls a warm chorus healing all nearby allies for '
          '${s.healAmount} HP (${s.cooldownSec.toStringAsFixed(1)}s CD).';
    }
    if (s.id == SkillCatalog.purifyingLight.id) {
      final int drPct = (s.damageReduction * 100).round();
      return 'Cleanses slows/stuns, heals an ally for ${s.healAmount} HP, and '
          'grants $drPct% damage reduction for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.targetsAlly && s.healAmount > 0) {
      final String scope = s.isPartyAoe ? 'the whole party' : 'an injured ally';
      final String cleanse = s.cleansesDebuffs ? ' and cleanses slows/stuns' : '';
      return 'Restores ${s.healAmount} HP to $scope$cleanse '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.atkMultiplier > 0.0) {
      final int pct = (s.atkMultiplier * 100).round();
      final String extra = s.shieldRatio > 0.0
          ? ' + ${(s.shieldRatio * 100).round()}% HP Barrier'
          : (s.bonusGoldOnHit > 0
              ? ' + ${s.bonusGoldOnHit}g plunder'
              : (s.chainTargets > 0 ? ' arcing across ${s.chainTargets} foes' : ''));
      return 'Deals $pct% ATK damage$extra '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.shieldRatio > 0.0) {
      final int shieldPct = (s.shieldRatio * 100).round();
      return 'Raises a $shieldPct% Max HP Barrier for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    return 'Active class skill (${s.cooldownSec.toStringAsFixed(0)}s cooldown).';
  }

  static String _formatRole(HeroRole role) {
    return switch (role) {
      HeroRole.squire => 'Squire',
      HeroRole.apprentice => 'Apprentice',
      HeroRole.scout => 'Scout',
      HeroRole.acolyte => 'Acolyte',
    };
  }

  static String _formatItemStats(ItemDefinition item) {
    if (item.type == ItemType.consumable) {
      return '+${item.healAmount} HP';
    }
    if (item.type == ItemType.pastry) {
      final int pct = (item.hasteBonus * 100).round();
      return '+$pct% Haste (${item.buffDurationSec.round()}s)';
    }
    final List<String> parts = <String>[
      if (item.atkBonus > 0) '+${item.atkBonus} ATK',
      if (item.hpBonus > 0) '+${item.hpBonus} HP',
      if (item.defBonus > 0) '+${item.defBonus} DEF',
      if (item.mpBonus > 0) '+${item.mpBonus} MP',
      if (item.goldDropBonus > 0)
        '+${(item.goldDropBonus * 100).round()}% Gold',
    ];
    return parts.join(' • ');
  }

  static String _formatTrait(PersonalityTrait trait) {
    return switch (trait) {
      PersonalityTrait.pennyPincher => 'Penny-Pincher',
      PersonalityTrait.dramaQueen => 'Drama Queen',
      PersonalityTrait.overconfident => 'Overconfident',
      PersonalityTrait.foodie => 'Foodie',
    };
  }

  @override
  void dispose() {
    _dungeonFrameNotifier.dispose();
    super.dispose();
  }
}
