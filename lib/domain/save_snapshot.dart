import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import 'biome_theme.dart';
import 'bounty_board_system.dart';
import 'models.dart';
import 'town_festival_system.dart';

/// Persisted user audio preferences stored alongside the kingdom save.
class SavePreferencesSnapshot {
  /// Creates an immutable preferences snapshot.
  const SavePreferencesSnapshot({
    this.isBgmMuted = false,
    this.isSfxMuted = false,
  });

  /// Whether looping town background music is muted.
  final bool isBgmMuted;

  /// Whether tactile gameplay SFX are muted.
  final bool isSfxMuted;

  /// Serializes preferences to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'isBgmMuted': isBgmMuted,
        'isSfxMuted': isSfxMuted,
      };

  /// Parses preferences safely from [raw], defaulting missing/invalid fields.
  factory SavePreferencesSnapshot.fromJson(Map<Object?, Object?> raw) {
    return SavePreferencesSnapshot(
      isBgmMuted: _readBool(raw['isBgmMuted'], fallback: false),
      isSfxMuted: _readBool(raw['isSfxMuted'], fallback: false),
    );
  }
}

/// Persisted snapshot of a preserved 5-Star Charter historical landmark.
class PreservedLandmarkSnapshot {
  /// Creates a preserved landmark snapshot.
  const PreservedLandmarkSnapshot({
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

  /// Serializes this landmark record to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'frontierRank': frontierRank,
        'biomeId': biomeId.name,
        'townTitle': townTitle,
        'cottagesBuilt': cottagesBuilt,
        'townValuation': townValuation,
        'crownSealsAwarded': crownSealsAwarded,
        'pioneerNames': List<String>.from(pioneerNames),
        'passiveTributePerMin': passiveTributePerMin,
      };

  /// Parses and clamps a landmark record from [raw], or returns `null` if invalid.
  static PreservedLandmarkSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final BiomeId biome = _readEnum<BiomeId>(
      raw['biomeId'],
      BiomeId.values,
      fallback: BiomeId.sunlitMeadow,
    );
    final String title = _readString(raw['townTitle'], fallback: 'Royal Charter');
    final List<String> names = _readStringList(raw['pioneerNames'], maxCount: 5);
    return PreservedLandmarkSnapshot(
      frontierRank: _readInt(raw['frontierRank'], fallback: 1, min: 1),
      biomeId: biome,
      townTitle: title.isEmpty ? 'Royal Charter' : title,
      cottagesBuilt: _readInt(raw['cottagesBuilt'], fallback: 0, min: 0),
      townValuation: _readInt(raw['townValuation'], fallback: 0, min: 0),
      crownSealsAwarded:
          _readInt(raw['crownSealsAwarded'], fallback: 0, min: 0),
      pioneerNames: names,
      passiveTributePerMin:
          _readInt(raw['passiveTributePerMin'], fallback: 15, min: 0),
    );
  }
}

/// Persisted snapshot of account-wide meta-progression surviving Prestiges.
class AccountMetaSnapshot {
  /// Creates an account meta-state snapshot.
  const AccountMetaSnapshot({
    required this.frontierRank,
    required this.crownSeals,
    required this.lifetimeCrownSealsEarned,
    required this.lifetimeDungeonsCleared,
    required this.totalAbyssalClears,
    required this.skillTreeRanks,
    required this.preservedLandmarks,
    required this.unlockedBiomeIds,
    this.recruitedMythicIds = const <String>[],
    this.starlightPolish = 0,
    this.relicVaultCopies = const <String, int>{},
    this.activeRelicIds = const <String>[],
    this.deedCounters = const <String, int>{},
    this.claimedDeedMilestones = const <String>[],
    this.unlockedCapstoneIds = const <String>[],
  });

  final int frontierRank;
  final int crownSeals;
  final int lifetimeCrownSealsEarned;
  final int lifetimeDungeonsCleared;
  final int totalAbyssalClears;
  final Map<String, int> skillTreeRanks;
  final List<PreservedLandmarkSnapshot> preservedLandmarks;
  final List<BiomeId> unlockedBiomeIds;
  final List<String> recruitedMythicIds;
  final int starlightPolish;
  final Map<String, int> relicVaultCopies;
  final List<String> activeRelicIds;
  final Map<String, int> deedCounters;
  final List<String> claimedDeedMilestones;
  final List<String> unlockedCapstoneIds;

  /// Serializes account meta-progression to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'frontierRank': frontierRank,
        'crownSeals': crownSeals,
        'lifetimeCrownSealsEarned': lifetimeCrownSealsEarned,
        'lifetimeDungeonsCleared': lifetimeDungeonsCleared,
        'totalAbyssalClears': totalAbyssalClears,
        'skillTreeRanks': Map<String, int>.from(skillTreeRanks),
        'preservedLandmarks': preservedLandmarks
            .map((PreservedLandmarkSnapshot l) => l.toJson())
            .toList(growable: false),
        'unlockedBiomeIds': unlockedBiomeIds
            .map((BiomeId b) => b.name)
            .toList(growable: false),
        'recruitedMythicIds': List<String>.from(recruitedMythicIds),
        'starlightPolish': starlightPolish,
        'relicVaultCopies': Map<String, int>.from(relicVaultCopies),
        'activeRelicIds': List<String>.from(activeRelicIds),
        'deedCounters': Map<String, int>.from(deedCounters),
        'claimedDeedMilestones': List<String>.from(claimedDeedMilestones),
        'unlockedCapstoneIds': List<String>.from(unlockedCapstoneIds),
      };

  /// Parses and clamps account meta-progression from [raw].
  factory AccountMetaSnapshot.fromJson(Map<Object?, Object?> raw) {
    final Map<String, int> ranks = <String, int>{};
    final Object? rawRanks = raw['skillTreeRanks'];
    if (rawRanks is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawRanks.entries) {
        final Object? key = entry.key;
        if (key is String && key.isNotEmpty) {
          ranks[key] = _readInt(entry.value, fallback: 0, min: 0, max: 10);
        }
      }
    }

    final List<PreservedLandmarkSnapshot> landmarks =
        <PreservedLandmarkSnapshot>[];
    final Object? rawLandmarks = raw['preservedLandmarks'];
    if (rawLandmarks is List<Object?>) {
      for (final Object? item in rawLandmarks) {
        final PreservedLandmarkSnapshot? parsed =
            PreservedLandmarkSnapshot.tryFromJson(item);
        if (parsed != null) {
          landmarks.add(parsed);
        }
      }
    }

    final Set<BiomeId> biomes = <BiomeId>{BiomeId.sunlitMeadow};
    final Object? rawBiomes = raw['unlockedBiomeIds'];
    if (rawBiomes is List<Object?>) {
      for (final Object? item in rawBiomes) {
        if (item is String) {
          final BiomeId? parsed = _tryParseEnum<BiomeId>(item, BiomeId.values);
          if (parsed != null) {
            biomes.add(parsed);
          }
        }
      }
    }

    final Map<String, int> relicCopies = <String, int>{};
    final Object? rawCopies = raw['relicVaultCopies'];
    if (rawCopies is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawCopies.entries) {
        final Object? key = entry.key;
        if (key is String && key.isNotEmpty) {
          relicCopies[key] = _readInt(
            entry.value,
            fallback: 0,
            min: 0,
            max: TownRelicCatalog.maxCopies,
          );
        }
      }
    }

    final Map<String, int> deedCounters = <String, int>{};
    final Object? rawDeeds = raw['deedCounters'];
    if (rawDeeds is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawDeeds.entries) {
        final Object? key = entry.key;
        if (key is String && key.isNotEmpty) {
          deedCounters[key] = _readInt(entry.value, fallback: 0, min: 0);
        }
      }
    }

    return AccountMetaSnapshot(
      frontierRank: _readInt(raw['frontierRank'], fallback: 1, min: 1),
      crownSeals: _readInt(raw['crownSeals'], fallback: 0, min: 0),
      lifetimeCrownSealsEarned:
          _readInt(raw['lifetimeCrownSealsEarned'], fallback: 0, min: 0),
      lifetimeDungeonsCleared:
          _readInt(raw['lifetimeDungeonsCleared'], fallback: 0, min: 0),
      totalAbyssalClears:
          _readInt(raw['totalAbyssalClears'], fallback: 0, min: 0),
      skillTreeRanks: Map<String, int>.unmodifiable(ranks),
      preservedLandmarks:
          List<PreservedLandmarkSnapshot>.unmodifiable(landmarks),
      unlockedBiomeIds: List<BiomeId>.unmodifiable(biomes),
      recruitedMythicIds:
          _readStringList(raw['recruitedMythicIds'], maxCount: 64),
      starlightPolish:
          _readInt(raw['starlightPolish'], fallback: 0, min: 0),
      relicVaultCopies: Map<String, int>.unmodifiable(relicCopies),
      activeRelicIds: _readStringList(raw['activeRelicIds'], maxCount: 5),
      deedCounters: Map<String, int>.unmodifiable(deedCounters),
      claimedDeedMilestones:
          _readStringList(raw['claimedDeedMilestones'], maxCount: 64),
      unlockedCapstoneIds:
          _readStringList(raw['unlockedCapstoneIds'], maxCount: 32),
    );
  }
}

/// Persisted mutable state for a single town building instance.
class BuildingSaveSnapshot {
  /// Creates a building snapshot.
  const BuildingSaveSnapshot({
    required this.id,
    required this.blueprintId,
    required this.name,
    required this.plotId,
    required this.posX,
    required this.posY,
    required this.upgradeLevel,
    required this.housingTier,
    required this.ownerHeroId,
    required this.hasGrandmasterWing,
    required this.rentTimerSec,
    required this.passiveIncomeTimerSec,
  });

  final String id;
  final String blueprintId;
  final String name;
  final String? plotId;
  final double posX;
  final double posY;
  final int upgradeLevel;
  final HousingTier housingTier;
  final String? ownerHeroId;
  final bool hasGrandmasterWing;
  final double rentTimerSec;
  final double passiveIncomeTimerSec;

  /// Serializes this building snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'blueprintId': blueprintId,
        'name': name,
        'plotId': plotId,
        'posX': posX,
        'posY': posY,
        'upgradeLevel': upgradeLevel,
        'housingTier': housingTier.name,
        'ownerHeroId': ownerHeroId,
        'hasGrandmasterWing': hasGrandmasterWing,
        'rentTimerSec': rentTimerSec,
        'passiveIncomeTimerSec': passiveIncomeTimerSec,
      };

  /// Parses and clamps a building snapshot from [raw], or returns `null` if invalid.
  static BuildingSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    if (id.isEmpty) {
      return null;
    }
    final String blueprintId = _readString(raw['blueprintId'], fallback: id);
    final String? plotId = _readNullableString(raw['plotId']);
    final String? ownerHeroId = _readNullableString(raw['ownerHeroId']);
    return BuildingSaveSnapshot(
      id: id,
      blueprintId: blueprintId.isEmpty ? id : blueprintId,
      name: _readString(raw['name']),
      plotId: plotId,
      posX: _readDouble(raw['posX'], fallback: 800.0, min: 0.0, max: 3200.0),
      posY: _readDouble(raw['posY'], fallback: 800.0, min: 0.0, max: 3200.0),
      upgradeLevel: _readInt(raw['upgradeLevel'], fallback: 0, min: 0, max: 10000),
      housingTier: _readEnum<HousingTier>(
        raw['housingTier'],
        HousingTier.values,
        fallback: HousingTier.emptyLot,
      ),
      ownerHeroId: ownerHeroId,
      hasGrandmasterWing: _readBool(raw['hasGrandmasterWing'], fallback: false),
      rentTimerSec:
          _readDouble(raw['rentTimerSec'], fallback: 60.0, min: 0.0, max: 3600.0),
      passiveIncomeTimerSec: _readDouble(
        raw['passiveIncomeTimerSec'],
        fallback: 10.0,
        min: 0.0,
        max: 3600.0,
      ),
    );
  }
}

/// Persisted progression, gear, housing, and recovery state for a single hero.
class HeroSaveSnapshot {
  /// Creates a hero snapshot.
  const HeroSaveSnapshot({
    required this.id,
    required this.name,
    required this.role,
    required this.classId,
    required this.careerGoalClassId,
    required this.trait,
    required this.level,
    required this.xp,
    required this.pocketGold,
    required this.potions,
    this.equippedWeaponId,
    this.equippedArmorId,
    this.equippedCharmId,
    this.partyId,
    required this.learnedSkillIds,
    required this.homeBuildingId,
    required this.pioneerStars,
    required this.lifetimeKills,
    required this.heirloomAtkBonus,
    required this.highestWeaponAtkThisRun,
    required this.currentHp,
    required this.currentMp,
    required this.recoveryNapRemaining,
    required this.recoveryNapTotal,
    required this.needsHotCocoaFee,
    required this.wasKnockedOut,
    this.rarity = HeroRarity.common,
    this.heroicQuirkId,
    this.mythicId,
    this.weaponMasteryRank = 0,
    this.armorMasteryRank = 0,
  });

  final String id;
  final String name;
  final HeroRole role;
  final HeroClassId classId;
  final HeroClassId? careerGoalClassId;
  final PersonalityTrait trait;
  final HeroRarity rarity;
  final String? heroicQuirkId;
  final String? mythicId;
  final int weaponMasteryRank;
  final int armorMasteryRank;
  final int level;
  final int xp;
  final int pocketGold;
  final int potions;
  final String? equippedWeaponId;
  final String? equippedArmorId;
  final String? equippedCharmId;
  final int? partyId;
  final List<String> learnedSkillIds;
  final String? homeBuildingId;
  final int pioneerStars;
  final int lifetimeKills;
  final int heirloomAtkBonus;
  final int highestWeaponAtkThisRun;
  final double currentHp;
  final double currentMp;
  final double recoveryNapRemaining;
  final double recoveryNapTotal;
  final bool needsHotCocoaFee;
  final bool wasKnockedOut;

  /// Serializes this hero snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'role': role.name,
        'classId': classId.name,
        'careerGoalClassId': careerGoalClassId?.name,
        'trait': trait.name,
        'rarity': rarity.name,
        'heroicQuirkId': heroicQuirkId,
        'mythicId': mythicId,
        'weaponMasteryRank': weaponMasteryRank,
        'armorMasteryRank': armorMasteryRank,
        'level': level,
        'xp': xp,
        'pocketGold': pocketGold,
        'potions': potions,
        'equippedWeaponId': equippedWeaponId,
        'equippedArmorId': equippedArmorId,
        'equippedCharmId': equippedCharmId,
        'partyId': partyId,
        'learnedSkillIds': List<String>.from(learnedSkillIds),
        'homeBuildingId': homeBuildingId,
        'pioneerStars': pioneerStars,
        'lifetimeKills': lifetimeKills,
        'heirloomAtkBonus': heirloomAtkBonus,
        'highestWeaponAtkThisRun': highestWeaponAtkThisRun,
        'currentHp': currentHp,
        'currentMp': currentMp,
        'recoveryNapRemaining': recoveryNapRemaining,
        'recoveryNapTotal': recoveryNapTotal,
        'needsHotCocoaFee': needsHotCocoaFee,
        'wasKnockedOut': wasKnockedOut,
      };

  /// Parses and clamps a hero snapshot from [raw], or returns `null` if invalid.
  static HeroSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    if (id.isEmpty) {
      return null;
    }
    final HeroRole role = _readEnum<HeroRole>(
      raw['role'],
      HeroRole.values,
      fallback: HeroRole.squire,
    );
    final HeroClassId fallbackClass = ClassEvolutionCatalog.starterForRole(role).id;
    final HeroClassId classId = _readEnum<HeroClassId>(
      raw['classId'],
      HeroClassId.values,
      fallback: fallbackClass,
    );
    final String? rawGoal = _readNullableString(raw['careerGoalClassId']);
    final HeroClassId? careerGoal = rawGoal != null
        ? _tryParseEnum<HeroClassId>(rawGoal, HeroClassId.values)
        : null;
    final String name = _readString(raw['name'], fallback: 'Adventurer');
    return HeroSaveSnapshot(
      id: id,
      name: name.isEmpty ? 'Adventurer' : name,
      role: role,
      classId: classId,
      careerGoalClassId: careerGoal,
      trait: _readEnum<PersonalityTrait>(
        raw['trait'],
        PersonalityTrait.values,
        fallback: PersonalityTrait.overconfident,
      ),
      rarity: _readEnum<HeroRarity>(
        raw['rarity'],
        HeroRarity.values,
        fallback: HeroRarity.common,
      ),
      heroicQuirkId: _readNullableString(raw['heroicQuirkId']),
      mythicId: _readNullableString(raw['mythicId']),
      weaponMasteryRank: _readInt(
        raw['weaponMasteryRank'],
        fallback: 0,
        min: 0,
        max: GearMasteryCatalog.maxRank,
      ),
      armorMasteryRank: _readInt(
        raw['armorMasteryRank'],
        fallback: 0,
        min: 0,
        max: GearMasteryCatalog.maxRank,
      ),
      level: _readInt(raw['level'], fallback: 1, min: 1, max: 999),
      xp: _readInt(raw['xp'], fallback: 0, min: 0),
      pocketGold: _readInt(raw['pocketGold'], fallback: 0, min: 0),
      potions: _readInt(raw['potions'], fallback: 0, min: 0, max: 99),
      equippedWeaponId: _readNullableString(raw['equippedWeaponId']),
      equippedArmorId: _readNullableString(raw['equippedArmorId']),
      equippedCharmId: _readNullableString(raw['equippedCharmId']),
      partyId: raw['partyId'] is num
          ? (raw['partyId']! as num).round().clamp(1, 4)
          : null,
      learnedSkillIds: _readStringList(raw['learnedSkillIds'], maxCount: 64),
      homeBuildingId: _readNullableString(raw['homeBuildingId']),
      pioneerStars: _readInt(raw['pioneerStars'], fallback: 0, min: 0, max: 5),
      lifetimeKills: _readInt(raw['lifetimeKills'], fallback: 0, min: 0),
      heirloomAtkBonus: _readInt(raw['heirloomAtkBonus'], fallback: 0, min: 0),
      highestWeaponAtkThisRun:
          _readInt(raw['highestWeaponAtkThisRun'], fallback: 0, min: 0),
      currentHp: _readDouble(raw['currentHp'], fallback: 0.0, min: 0.0),
      currentMp: _readDouble(raw['currentMp'], fallback: 0.0, min: 0.0),
      recoveryNapRemaining: _readDouble(
        raw['recoveryNapRemaining'],
        fallback: 0.0,
        min: 0.0,
        max: 3600.0,
      ),
      recoveryNapTotal: _readDouble(
        raw['recoveryNapTotal'],
        fallback: 0.0,
        min: 0.0,
        max: 3600.0,
      ),
      needsHotCocoaFee: _readBool(raw['needsHotCocoaFee'], fallback: false),
      wasKnockedOut: _readBool(raw['wasKnockedOut'], fallback: false),
    );
  }
}

/// Persisted clear count and cooldown state for a Set-Piece Dungeon Portal.
class DungeonPortalSaveSnapshot {
  /// Creates a dungeon portal snapshot.
  const DungeonPortalSaveSnapshot({
    required this.id,
    required this.clearCount,
    required this.cooldownRemainingSec,
  });

  final String id;
  final int clearCount;
  final double cooldownRemainingSec;

  /// Serializes this portal snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'clearCount': clearCount,
        'cooldownRemainingSec': cooldownRemainingSec,
      };

  /// Parses and clamps a portal snapshot from [raw], or returns `null` if invalid.
  static DungeonPortalSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    if (id.isEmpty) {
      return null;
    }
    return DungeonPortalSaveSnapshot(
      id: id,
      clearCount: _readInt(raw['clearCount'], fallback: 0, min: 0),
      cooldownRemainingSec: _readDouble(
        raw['cooldownRemainingSec'],
        fallback: 0.0,
        min: 0.0,
        max: 3600.0,
      ),
    );
  }
}

/// Persisted state for a single applicant on the Inn Tavern Visitor Board.
class TavernVisitorSaveSnapshot {
  /// Creates a Tavern visitor save snapshot.
  const TavernVisitorSaveSnapshot({
    required this.id,
    required this.name,
    required this.role,
    required this.trait,
    required this.rarity,
    required this.isPinned,
    this.heroicQuirkId,
    this.mythicId,
  });

  final String id;
  final String name;
  final HeroRole role;
  final PersonalityTrait trait;
  final HeroRarity rarity;
  final bool isPinned;
  final String? heroicQuirkId;
  final String? mythicId;

  /// Serializes this visitor snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'role': role.name,
        'trait': trait.name,
        'rarity': rarity.name,
        'isPinned': isPinned,
        'heroicQuirkId': heroicQuirkId,
        'mythicId': mythicId,
      };

  /// Parses and sanitizes a visitor snapshot from [raw], or `null` if invalid.
  static TavernVisitorSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    if (id.isEmpty) {
      return null;
    }
    final String name = _readString(raw['name'], fallback: 'Adventurer');
    return TavernVisitorSaveSnapshot(
      id: id,
      name: name.isEmpty ? 'Adventurer' : name,
      role: _readEnum<HeroRole>(
        raw['role'],
        HeroRole.values,
        fallback: HeroRole.squire,
      ),
      trait: _readEnum<PersonalityTrait>(
        raw['trait'],
        PersonalityTrait.values,
        fallback: PersonalityTrait.overconfident,
      ),
      rarity: _readEnum<HeroRarity>(
        raw['rarity'],
        HeroRarity.values,
        fallback: HeroRarity.common,
      ),
      isPinned: _readBool(raw['isPinned'], fallback: false),
      heroicQuirkId: _readNullableString(raw['heroicQuirkId']),
      mythicId: _readNullableString(raw['mythicId']),
    );
  }
}

/// Persisted state of the Inn Tavern Recruitment Board (`schemaVersion: 3`).
class TavernRecruitmentSaveSnapshot {
  /// Creates a Tavern recruitment save snapshot.
  const TavernRecruitmentSaveSnapshot({
    required this.visitors,
    required this.refreshTimerSec,
    required this.currentRotationDurationSec,
    required this.manualRefreshCount,
    required this.nextVisitorSeq,
    this.tavernBuzzCount = 0,
  });

  final List<TavernVisitorSaveSnapshot> visitors;
  final double refreshTimerSec;
  final double currentRotationDurationSec;
  final int manualRefreshCount;
  final int nextVisitorSeq;
  final int tavernBuzzCount;

  /// Serializes this Tavern board snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'visitors': visitors
            .map((TavernVisitorSaveSnapshot v) => v.toJson())
            .toList(growable: false),
        'refreshTimerSec': refreshTimerSec,
        'currentRotationDurationSec': currentRotationDurationSec,
        'manualRefreshCount': manualRefreshCount,
        'nextVisitorSeq': nextVisitorSeq,
        'tavernBuzzCount': tavernBuzzCount,
      };

  /// Parses and clamps a Tavern board snapshot from [raw], or `null` if invalid.
  static TavernRecruitmentSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final List<TavernVisitorSaveSnapshot> visitors =
        <TavernVisitorSaveSnapshot>[];
    final Object? rawVisitors = raw['visitors'];
    if (rawVisitors is List<Object?>) {
      for (final Object? entry in rawVisitors) {
        final TavernVisitorSaveSnapshot? parsed =
            TavernVisitorSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          visitors.add(parsed);
        }
      }
    }
    return TavernRecruitmentSaveSnapshot(
      visitors: List<TavernVisitorSaveSnapshot>.unmodifiable(visitors),
      refreshTimerSec: _readDouble(
        raw['refreshTimerSec'],
        fallback: 45.0,
        min: 0.0,
        max: 600.0,
      ),
      currentRotationDurationSec: _readDouble(
        raw['currentRotationDurationSec'],
        fallback: 45.0,
        min: 1.0,
        max: 600.0,
      ),
      manualRefreshCount:
          _readInt(raw['manualRefreshCount'], fallback: 0, min: 0, max: 1000),
      nextVisitorSeq:
          _readInt(raw['nextVisitorSeq'], fallback: 1, min: 1),
      tavernBuzzCount:
          _readInt(raw['tavernBuzzCount'], fallback: 0, min: 0, max: 100),
    );
  }
}

/// Persisted single offer inside the Traveling Curio Wagon (`schemaVersion: 5`).
class CurioOfferSaveSnapshot {
  /// Creates a Curio offer snapshot.
  const CurioOfferSaveSnapshot({
    required this.id,
    required this.relicId,
    required this.price,
    required this.isPinned,
    required this.isPurchased,
  });

  final String id;
  final String relicId;
  final int price;
  final bool isPinned;
  final bool isPurchased;

  /// Serializes this offer to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'relicId': relicId,
        'price': price,
        'isPinned': isPinned,
        'isPurchased': isPurchased,
      };

  /// Parses an offer safely from [raw], or returns `null`.
  static CurioOfferSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    final String relicId = _readString(raw['relicId']);
    if (id.isEmpty || relicId.isEmpty) {
      return null;
    }
    return CurioOfferSaveSnapshot(
      id: id,
      relicId: relicId,
      price: _readInt(raw['price'], fallback: 300, min: 0),
      isPinned: _readBool(raw['isPinned'], fallback: false),
      isPurchased: _readBool(raw['isPurchased'], fallback: false),
    );
  }
}

/// Persisted Traveling Curio Wagon state (`schemaVersion: 5`).
class CurioWagonSaveSnapshot {
  /// Creates a Curio Wagon snapshot.
  const CurioWagonSaveSnapshot({
    required this.isVisiting,
    required this.timerSec,
    required this.manualSummonCount,
    required this.nextOfferSeq,
    required this.offers,
  });

  final bool isVisiting;
  final double timerSec;
  final int manualSummonCount;
  final int nextOfferSeq;
  final List<CurioOfferSaveSnapshot> offers;

  /// Serializes wagon state to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'isVisiting': isVisiting,
        'timerSec': timerSec,
        'manualSummonCount': manualSummonCount,
        'nextOfferSeq': nextOfferSeq,
        'offers': offers
            .map((CurioOfferSaveSnapshot o) => o.toJson())
            .toList(growable: false),
      };

  /// Parses wagon state safely from [raw], or returns `null`.
  static CurioWagonSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final List<CurioOfferSaveSnapshot> offers = <CurioOfferSaveSnapshot>[];
    final Object? rawOffers = raw['offers'];
    if (rawOffers is List<Object?>) {
      for (final Object? entry in rawOffers) {
        final CurioOfferSaveSnapshot? parsed =
            CurioOfferSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          offers.add(parsed);
        }
      }
    }
    return CurioWagonSaveSnapshot(
      isVisiting: _readBool(raw['isVisiting'], fallback: false),
      timerSec:
          _readDouble(raw['timerSec'], fallback: 360.0, min: 0.0, max: 600.0),
      manualSummonCount:
          _readInt(raw['manualSummonCount'], fallback: 0, min: 0, max: 1000),
      nextOfferSeq: _readInt(raw['nextOfferSeq'], fallback: 1, min: 1),
      offers: List<CurioOfferSaveSnapshot>.unmodifiable(offers),
    );
  }
}

/// Persisted Frontier Siege progression state (`schemaVersion: 7`).
class FrontierSiegeSaveSnapshot {
  /// Creates a Frontier Siege save snapshot.
  const FrontierSiegeSaveSnapshot({
    required this.siegeRank,
    required this.siegesDefeatedThisRun,
    required this.nextSiegeTimerSec,
    required this.townRattledRemainingSec,
  });

  final int siegeRank;
  final int siegesDefeatedThisRun;
  final double nextSiegeTimerSec;
  final double townRattledRemainingSec;

  /// Serializes siege state to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'siegeRank': siegeRank,
        'siegesDefeatedThisRun': siegesDefeatedThisRun,
        'nextSiegeTimerSec': nextSiegeTimerSec,
        'townRattledRemainingSec': townRattledRemainingSec,
      };

  /// Parses siege state safely from [raw], or returns `null`.
  static FrontierSiegeSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    return FrontierSiegeSaveSnapshot(
      siegeRank: _readInt(raw['siegeRank'], fallback: 1, min: 1),
      siegesDefeatedThisRun:
          _readInt(raw['siegesDefeatedThisRun'], fallback: 0, min: 0),
      nextSiegeTimerSec: _readDouble(
        raw['nextSiegeTimerSec'],
        fallback: 180.0,
        min: 15.0,
        max: 1200.0,
      ),
      townRattledRemainingSec: _readDouble(
        raw['townRattledRemainingSec'],
        fallback: 0.0,
        min: 0.0,
        max: 120.0,
      ),
    );
  }
}

/// Persisted Wanted Contract entry inside [BountyBoardSaveSnapshot].
class BountyContractSaveSnapshot {
  /// Creates a Wanted Contract snapshot.
  const BountyContractSaveSnapshot({
    required this.id,
    required this.title,
    required this.description,
    required this.kind,
    required this.targetCount,
    required this.progress,
    required this.rewardGold,
    required this.rewardBossShards,
    required this.rewardStarlightPolish,
    required this.charterStarTier,
    this.rewardHeroStipend = 0,
  });

  final String id;
  final String title;
  final String description;
  final ContractObjectiveKind kind;
  final int targetCount;
  final int progress;
  final int rewardGold;
  final int rewardBossShards;
  final int rewardStarlightPolish;
  final int rewardHeroStipend;
  final int charterStarTier;

  /// Serializes this contract to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'description': description,
        'kind': kind.name,
        'targetCount': targetCount,
        'progress': progress,
        'rewardGold': rewardGold,
        'rewardBossShards': rewardBossShards,
        'rewardStarlightPolish': rewardStarlightPolish,
        'rewardHeroStipend': rewardHeroStipend,
        'charterStarTier': charterStarTier,
      };

  /// Parses and clamps a contract from [raw], or returns `null`.
  static BountyContractSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String id = _readString(raw['id']);
    if (id.isEmpty) {
      return null;
    }
    final int target = _readInt(raw['targetCount'], fallback: 1, min: 1);
    return BountyContractSaveSnapshot(
      id: id,
      title: _readString(raw['title'], fallback: 'Wanted Contract'),
      description: _readString(raw['description']),
      kind: _readEnum<ContractObjectiveKind>(
        raw['kind'],
        ContractObjectiveKind.values,
        fallback: ContractObjectiveKind.slayMonsters,
      ),
      targetCount: target,
      progress: _readInt(raw['progress'], fallback: 0, min: 0, max: target),
      rewardGold: _readInt(raw['rewardGold'], fallback: 0, min: 0),
      rewardBossShards: _readInt(raw['rewardBossShards'], fallback: 0, min: 0),
      rewardStarlightPolish:
          _readInt(raw['rewardStarlightPolish'], fallback: 0, min: 0),
      rewardHeroStipend:
          _readInt(raw['rewardHeroStipend'], fallback: 0, min: 0),
      charterStarTier:
          _readInt(raw['charterStarTier'], fallback: 3, min: 1, max: 5),
    );
  }
}

/// Persisted Bounty Hall contract board state.
class BountyBoardSaveSnapshot {
  /// Creates a Bounty Board snapshot.
  const BountyBoardSaveSnapshot({
    required this.contracts,
    required this.completedCount,
  });

  final List<BountyContractSaveSnapshot> contracts;
  final int completedCount;

  /// Serializes this Bounty Board snapshot to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'contracts': contracts
            .map((BountyContractSaveSnapshot c) => c.toJson())
            .toList(growable: false),
        'completedCount': completedCount,
      };

  /// Parses Bounty Board state safely from [raw], or returns `null`.
  static BountyBoardSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final List<BountyContractSaveSnapshot> list = <BountyContractSaveSnapshot>[];
    final Object? rawList = raw['contracts'];
    if (rawList is List<Object?>) {
      for (final Object? entry in rawList) {
        final BountyContractSaveSnapshot? parsed =
            BountyContractSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          list.add(parsed);
        }
        if (list.length >= BountyBoardSystem.slotCount) {
          break;
        }
      }
    }
    return BountyBoardSaveSnapshot(
      contracts: List<BountyContractSaveSnapshot>.unmodifiable(list),
      completedCount: _readInt(raw['completedCount'], fallback: 0, min: 0),
    );
  }
}

/// Persisted Royal Festival Pavilion active buff & cooldown state.
class TownFestivalSaveSnapshot {
  /// Creates a town festival snapshot.
  const TownFestivalSaveSnapshot({
    this.activeFestival,
    this.activeRemainingSec = 0.0,
    this.activeTotalSec = 0.0,
    this.cooldownsRemaining = const <String, double>{},
  });

  final TownFestivalKind? activeFestival;
  final double activeRemainingSec;
  final double activeTotalSec;
  final Map<String, double> cooldownsRemaining;

  /// Serializes festival state to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'activeFestival': activeFestival?.name,
        'activeRemainingSec': activeRemainingSec,
        'activeTotalSec': activeTotalSec,
        'cooldownsRemaining': Map<String, double>.from(cooldownsRemaining),
      };

  /// Parses festival state safely from [raw], or returns `null`.
  static TownFestivalSaveSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final String? rawActive = _readNullableString(raw['activeFestival']);
    final TownFestivalKind? active = rawActive != null
        ? _tryParseEnum<TownFestivalKind>(rawActive, TownFestivalKind.values)
        : null;
    final Map<String, double> cds = <String, double>{};
    final Object? rawCds = raw['cooldownsRemaining'];
    if (rawCds is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawCds.entries) {
        final Object? k = entry.key;
        final Object? v = entry.value;
        if (k is String && v is num && v.isFinite && v > 0) {
          cds[k] = v.toDouble().clamp(0.0, 7200.0);
        }
      }
    }
    return TownFestivalSaveSnapshot(
      activeFestival: active,
      activeRemainingSec: _readDouble(
        raw['activeRemainingSec'],
        fallback: 0.0,
        min: 0.0,
        max: 600.0,
      ),
      activeTotalSec: _readDouble(
        raw['activeTotalSec'],
        fallback: 0.0,
        min: 0.0,
        max: 600.0,
      ),
      cooldownsRemaining: Map<String, double>.unmodifiable(cds),
    );
  }
}

/// Persisted run-scoped town economy, Charter, building, hero, and portal state.
class TownSaveSnapshot {
  /// Creates a town state snapshot.
  const TownSaveSnapshot({
    required this.treasuryGold,
    required this.bossShards,
    required this.charterStarRank,
    required this.activeTownGridSize,
    required this.totalDungeonsCleared,
    required this.apexSovereignDefeated,
    required this.abyssalClearsThisRun,
    required this.wellRestedRemainingSec,
    required this.elapsedSeconds,
    required this.timeScale,
    required this.unlockedItemIds,
    required this.researchedSkillIds,
    required this.nextBuildingSeq,
    required this.nextHeroSeq,
    required this.buildings,
    required this.heroes,
    required this.dungeonPortals,
    this.tavern,
    this.curioWagon,
    this.siege,
    this.bountyBoard,
    this.festival,
  });

  final int treasuryGold;
  final int bossShards;
  final int charterStarRank;
  final int activeTownGridSize;
  final int totalDungeonsCleared;
  final bool apexSovereignDefeated;
  final int abyssalClearsThisRun;
  final double wellRestedRemainingSec;
  final double elapsedSeconds;
  final double timeScale;
  final List<String> unlockedItemIds;
  final List<String> researchedSkillIds;
  final int nextBuildingSeq;
  final int nextHeroSeq;
  final List<BuildingSaveSnapshot> buildings;
  final List<HeroSaveSnapshot> heroes;
  final List<DungeonPortalSaveSnapshot> dungeonPortals;
  final TavernRecruitmentSaveSnapshot? tavern;
  final CurioWagonSaveSnapshot? curioWagon;
  final FrontierSiegeSaveSnapshot? siege;
  final BountyBoardSaveSnapshot? bountyBoard;
  final TownFestivalSaveSnapshot? festival;

  /// Serializes this town snapshot to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'treasuryGold': treasuryGold,
        'bossShards': bossShards,
        'charterStarRank': charterStarRank,
        'activeTownGridSize': activeTownGridSize,
        'totalDungeonsCleared': totalDungeonsCleared,
        'apexSovereignDefeated': apexSovereignDefeated,
        'abyssalClearsThisRun': abyssalClearsThisRun,
        'wellRestedRemainingSec': wellRestedRemainingSec,
        'elapsedSeconds': elapsedSeconds,
        'timeScale': timeScale,
        'unlockedItemIds': List<String>.from(unlockedItemIds),
        'researchedSkillIds': List<String>.from(researchedSkillIds),
        'nextBuildingSeq': nextBuildingSeq,
        'nextHeroSeq': nextHeroSeq,
        'buildings': buildings
            .map((BuildingSaveSnapshot b) => b.toJson())
            .toList(growable: false),
        'heroes': heroes
            .map((HeroSaveSnapshot h) => h.toJson())
            .toList(growable: false),
        'dungeonPortals': dungeonPortals
            .map((DungeonPortalSaveSnapshot p) => p.toJson())
            .toList(growable: false),
        'tavern': tavern?.toJson(),
        'curioWagon': curioWagon?.toJson(),
        'siege': siege?.toJson(),
        'bountyBoard': bountyBoard?.toJson(),
        'festival': festival?.toJson(),
      };

  /// Parses and clamps a town state snapshot from [raw].
  factory TownSaveSnapshot.fromJson(Map<Object?, Object?> raw) {
    final List<BuildingSaveSnapshot> buildings = <BuildingSaveSnapshot>[];
    final Object? rawBuildings = raw['buildings'];
    if (rawBuildings is List<Object?>) {
      for (final Object? entry in rawBuildings) {
        final BuildingSaveSnapshot? parsed =
            BuildingSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          buildings.add(parsed);
        }
      }
    }

    final List<HeroSaveSnapshot> heroes = <HeroSaveSnapshot>[];
    final Object? rawHeroes = raw['heroes'];
    if (rawHeroes is List<Object?>) {
      for (final Object? entry in rawHeroes) {
        final HeroSaveSnapshot? parsed = HeroSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          heroes.add(parsed);
        }
      }
    }

    final List<DungeonPortalSaveSnapshot> portals = <DungeonPortalSaveSnapshot>[];
    final Object? rawPortals = raw['dungeonPortals'];
    if (rawPortals is List<Object?>) {
      for (final Object? entry in rawPortals) {
        final DungeonPortalSaveSnapshot? parsed =
            DungeonPortalSaveSnapshot.tryFromJson(entry);
        if (parsed != null) {
          portals.add(parsed);
        }
      }
    }

    final List<String> unlockedItems =
        _readStringList(raw['unlockedItemIds'], maxCount: 256);
    final List<String> researchedSkills =
        _readStringList(raw['researchedSkillIds'], maxCount: 256);

    return TownSaveSnapshot(
      treasuryGold: _readInt(raw['treasuryGold'], fallback: 0, min: 0),
      bossShards: _readInt(raw['bossShards'], fallback: 0, min: 0),
      charterStarRank:
          _readInt(raw['charterStarRank'], fallback: 1, min: 1, max: 5),
      activeTownGridSize:
          _readInt(raw['activeTownGridSize'], fallback: 8, min: 8, max: 24),
      totalDungeonsCleared:
          _readInt(raw['totalDungeonsCleared'], fallback: 0, min: 0),
      apexSovereignDefeated:
          _readBool(raw['apexSovereignDefeated'], fallback: false),
      abyssalClearsThisRun:
          _readInt(raw['abyssalClearsThisRun'], fallback: 0, min: 0),
      wellRestedRemainingSec: _readDouble(
        raw['wellRestedRemainingSec'],
        fallback: 0.0,
        min: 0.0,
        max: 600.0,
      ),
      elapsedSeconds: _readDouble(raw['elapsedSeconds'], fallback: 0.0, min: 0.0),
      timeScale: _readDouble(raw['timeScale'], fallback: 1.0, min: 0.0, max: 4.0),
      unlockedItemIds: List<String>.unmodifiable(unlockedItems),
      researchedSkillIds: List<String>.unmodifiable(researchedSkills),
      nextBuildingSeq: _readInt(raw['nextBuildingSeq'], fallback: 1, min: 1),
      nextHeroSeq: _readInt(raw['nextHeroSeq'], fallback: 100, min: 1),
      buildings: List<BuildingSaveSnapshot>.unmodifiable(buildings),
      heroes: List<HeroSaveSnapshot>.unmodifiable(heroes),
      dungeonPortals: List<DungeonPortalSaveSnapshot>.unmodifiable(portals),
      tavern: TavernRecruitmentSaveSnapshot.tryFromJson(raw['tavern']),
      curioWagon: CurioWagonSaveSnapshot.tryFromJson(raw['curioWagon']),
      siege: FrontierSiegeSaveSnapshot.tryFromJson(raw['siege']),
      bountyBoard: BountyBoardSaveSnapshot.tryFromJson(raw['bountyBoard']),
      festival: TownFestivalSaveSnapshot.tryFromJson(raw['festival']),
    );
  }
}

/// Versioned, integrity-checked pure-Dart save snapshot envelope.
class SaveSnapshot {
  /// Creates a save snapshot envelope, computing [checksum] if omitted.
  SaveSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.saveRevision,
    required DateTime savedAtUtc,
    required this.deviceId,
    this.pendingCloudSync = false,
    required this.accountMeta,
    required this.town,
    this.preferences = const SavePreferencesSnapshot(),
    String? checksum,
  })  : savedAtUtc = savedAtUtc.toUtc(),
        checksum = checksum ??
            computeEnvelopeChecksum(<String, Object?>{
              'schemaVersion': schemaVersion,
              'saveRevision': saveRevision,
              'savedAtUtc': savedAtUtc.toUtc().toIso8601String(),
              'deviceId': deviceId,
              'pendingCloudSync': pendingCloudSync,
              'accountMeta': accountMeta.toJson(),
              'town': town.toJson(),
              'preferences': preferences.toJson(),
            });

  /// Active canonical save schema version.
  static const int currentSchemaVersion = 8;

  /// Hard upper bound matching the Postgres `pg_column_size(payload)` limit.
  static const int maxPayloadBytes = 262144;

  final int schemaVersion;
  final int saveRevision;
  final DateTime savedAtUtc;
  final String deviceId;
  final bool pendingCloudSync;
  final AccountMetaSnapshot accountMeta;
  final TownSaveSnapshot town;
  final SavePreferencesSnapshot preferences;
  final String checksum;

  /// Serializes this snapshot envelope without its `checksum` field.
  Map<String, Object?> toPayloadWithoutChecksum() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'saveRevision': saveRevision,
        'savedAtUtc': savedAtUtc.toUtc().toIso8601String(),
        'deviceId': deviceId,
        'pendingCloudSync': pendingCloudSync,
        'accountMeta': accountMeta.toJson(),
        'town': town.toJson(),
        'preferences': preferences.toJson(),
      };

  /// Serializes this snapshot envelope including its SHA-256 `checksum`.
  Map<String, Object?> toJson() {
    final Map<String, Object?> body = toPayloadWithoutChecksum();
    body['checksum'] = computeEnvelopeChecksum(body);
    return body;
  }

  /// Encodes this snapshot as a compact UTF-8 JSON string.
  String toJsonString() => jsonEncode(toJson());

  /// Computes a canonical key-sorted SHA-256 digest over [payload].
  static String computeEnvelopeChecksum(Map<String, Object?> payload) {
    final String canonical = _canonicalJsonEncode(payload);
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  /// Parses, validates, optionally verifies SHA-256 integrity, and migrates a
  /// JSON save string. Returns `null` when malformed, oversized, corrupt, or
  /// from an unsupported future schema version.
  static SaveSnapshot? tryFromJsonString(
    String raw, {
    bool verifyChecksum = true,
  }) {
    if (raw.isEmpty || utf8.encode(raw).length > maxPayloadBytes) {
      return null;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<Object?, Object?>) {
      return null;
    }
    return tryFromJsonMap(decoded, verifyChecksum: verifyChecksum);
  }

  /// Parses and validates a decoded JSON map into a [SaveSnapshot].
  static SaveSnapshot? tryFromJsonMap(
    Map<Object?, Object?> rawMap, {
    bool verifyChecksum = true,
  }) {
    final Object? rawVersion = rawMap['schemaVersion'];
    if (rawVersion is! int ||
        rawVersion < 1 ||
        rawVersion > currentSchemaVersion) {
      return null;
    }

    final Map<String, Object?> normalized = _normalizeStringKeyMap(rawMap);
    final Object? rawChecksum = normalized.remove('checksum');
    if (verifyChecksum) {
      if (rawChecksum is! String || rawChecksum.isEmpty) {
        return null;
      }
      final String expected = computeEnvelopeChecksum(normalized);
      if (rawChecksum != expected) {
        return null;
      }
    }

    final Map<String, Object?>? migrated =
        _migrateRawEnvelope(normalized, rawVersion);
    if (migrated == null) {
      return null;
    }

    final Object? rawMeta = migrated['accountMeta'];
    final Object? rawTown = migrated['town'];
    if (rawMeta is! Map<Object?, Object?> || rawTown is! Map<Object?, Object?>) {
      return null;
    }

    final Object? rawSavedAt = migrated['savedAtUtc'];
    final DateTime savedAtUtc = (rawSavedAt is String
            ? DateTime.tryParse(rawSavedAt)?.toUtc()
            : null) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    final Object? rawPrefs = migrated['preferences'];
    final SavePreferencesSnapshot preferences = rawPrefs is Map<Object?, Object?>
        ? SavePreferencesSnapshot.fromJson(rawPrefs)
        : const SavePreferencesSnapshot();

    final String deviceId =
        _readString(migrated['deviceId'], fallback: 'local-unknown');
    final int revision =
        _readInt(migrated['saveRevision'], fallback: 1, min: 1);

    return SaveSnapshot(
      schemaVersion: currentSchemaVersion,
      saveRevision: revision,
      savedAtUtc: savedAtUtc,
      deviceId: deviceId.isEmpty ? 'local-unknown' : deviceId,
      pendingCloudSync:
          _readBool(migrated['pendingCloudSync'], fallback: false),
      accountMeta: AccountMetaSnapshot.fromJson(rawMeta),
      town: TownSaveSnapshot.fromJson(rawTown),
      preferences: preferences,
      checksum: rawVersion == currentSchemaVersion &&
              rawChecksum is String &&
              rawChecksum.isNotEmpty
          ? rawChecksum
          : null,
    );
  }

  /// Migrates a validated `schemaVersion: 1` envelope forward to `v2`:
  /// defaults every legacy hero's `rarity` to `'common'` and initializes
  /// `town.tavern` to `null` (so hydration rolls 3 fresh Tavern visitors).
  static Map<String, Object?> migrateV1ToV2(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      final Object? rawHeroes = townCopy['heroes'];
      if (rawHeroes is List<Object?>) {
        final List<Object?> migratedHeroes = <Object?>[];
        for (final Object? entry in rawHeroes) {
          if (entry is Map<Object?, Object?>) {
            final Map<String, Object?> heroCopy = _normalizeStringKeyMap(entry);
            final Object? existingRarity = heroCopy['rarity'];
            if (existingRarity is! String || existingRarity.isEmpty) {
              heroCopy['rarity'] = HeroRarity.common.name;
            }
            migratedHeroes.add(heroCopy);
          }
        }
        townCopy['heroes'] = migratedHeroes;
      }
      townCopy.putIfAbsent('tavern', () => null);
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 2;
    return out;
  }

  /// Migrates a validated `schemaVersion: 2` envelope forward to `v3`:
  /// adds `accountMeta.recruitedMythicIds`, `town.tavern.tavernBuzzCount`,
  /// and nullable `heroicQuirkId` / `mythicId` fields on heroes and visitors.
  static Map<String, Object?> migrateV2ToV3(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawMeta = out['accountMeta'];
    if (rawMeta is Map<Object?, Object?>) {
      final Map<String, Object?> metaCopy = _normalizeStringKeyMap(rawMeta);
      metaCopy.putIfAbsent('recruitedMythicIds', () => <String>[]);
      out['accountMeta'] = metaCopy;
    }
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      final Object? rawHeroes = townCopy['heroes'];
      if (rawHeroes is List<Object?>) {
        final List<Object?> migratedHeroes = <Object?>[];
        for (final Object? entry in rawHeroes) {
          if (entry is Map<Object?, Object?>) {
            final Map<String, Object?> heroCopy = _normalizeStringKeyMap(entry);
            heroCopy.putIfAbsent('heroicQuirkId', () => null);
            heroCopy.putIfAbsent('mythicId', () => null);
            migratedHeroes.add(heroCopy);
          }
        }
        townCopy['heroes'] = migratedHeroes;
      }
      final Object? rawTavern = townCopy['tavern'];
      if (rawTavern is Map<Object?, Object?>) {
        final Map<String, Object?> tavernCopy = _normalizeStringKeyMap(rawTavern);
        tavernCopy.putIfAbsent('tavernBuzzCount', () => 0);
        final Object? rawVisitors = tavernCopy['visitors'];
        if (rawVisitors is List<Object?>) {
          final List<Object?> migratedVisitors = <Object?>[];
          for (final Object? entry in rawVisitors) {
            if (entry is Map<Object?, Object?>) {
              final Map<String, Object?> vCopy = _normalizeStringKeyMap(entry);
              vCopy.putIfAbsent('heroicQuirkId', () => null);
              vCopy.putIfAbsent('mythicId', () => null);
              migratedVisitors.add(vCopy);
            }
          }
          tavernCopy['visitors'] = migratedVisitors;
        }
        townCopy['tavern'] = tavernCopy;
      }
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 3;
    return out;
  }

  /// Migrates a validated `schemaVersion: 3` envelope forward to `v4`:
  /// adds `accountMeta.starlightPolish` and per-hero
  /// `weaponMasteryRank` / `armorMasteryRank` defaulting to `0`.
  static Map<String, Object?> migrateV3ToV4(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawMeta = out['accountMeta'];
    if (rawMeta is Map<Object?, Object?>) {
      final Map<String, Object?> metaCopy = _normalizeStringKeyMap(rawMeta);
      metaCopy.putIfAbsent('starlightPolish', () => 0);
      out['accountMeta'] = metaCopy;
    }
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      final Object? rawHeroes = townCopy['heroes'];
      if (rawHeroes is List<Object?>) {
        final List<Object?> migratedHeroes = <Object?>[];
        for (final Object? entry in rawHeroes) {
          if (entry is Map<Object?, Object?>) {
            final Map<String, Object?> heroCopy = _normalizeStringKeyMap(entry);
            heroCopy.putIfAbsent('weaponMasteryRank', () => 0);
            heroCopy.putIfAbsent('armorMasteryRank', () => 0);
            migratedHeroes.add(heroCopy);
          }
        }
        townCopy['heroes'] = migratedHeroes;
      }
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 4;
    return out;
  }

  /// Migrates a validated `schemaVersion: 4` envelope forward to `v5`:
  /// adds `accountMeta.relicVaultCopies`, `accountMeta.activeRelicIds`, and
  /// nullable `town.curioWagon`.
  static Map<String, Object?> migrateV4ToV5(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawMeta = out['accountMeta'];
    if (rawMeta is Map<Object?, Object?>) {
      final Map<String, Object?> metaCopy = _normalizeStringKeyMap(rawMeta);
      metaCopy.putIfAbsent('relicVaultCopies', () => <String, int>{});
      metaCopy.putIfAbsent('activeRelicIds', () => <String>[]);
      out['accountMeta'] = metaCopy;
    }
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      townCopy.putIfAbsent('curioWagon', () => null);
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 5;
    return out;
  }

  /// Migrates a validated `schemaVersion: 5` envelope forward to `v6`:
  /// adds `accountMeta.deedCounters`, `accountMeta.claimedDeedMilestones`,
  /// and `accountMeta.unlockedCapstoneIds`.
  static Map<String, Object?> migrateV5ToV6(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawMeta = out['accountMeta'];
    if (rawMeta is Map<Object?, Object?>) {
      final Map<String, Object?> metaCopy = _normalizeStringKeyMap(rawMeta);
      metaCopy.putIfAbsent('deedCounters', () => <String, int>{});
      metaCopy.putIfAbsent('claimedDeedMilestones', () => <String>[]);
      metaCopy.putIfAbsent('unlockedCapstoneIds', () => <String>[]);
      out['accountMeta'] = metaCopy;
    }
    out['schemaVersion'] = 6;
    return out;
  }

  /// Migrates a validated `schemaVersion: 6` envelope forward to `v7`:
  /// adds nullable `town.siege`.
  static Map<String, Object?> migrateV6ToV7(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      townCopy.putIfAbsent('siege', () => null);
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 7;
    return out;
  }

  /// Migrates a validated `schemaVersion: 7` envelope forward to `v8`:
  /// adds nullable `town.bountyBoard`, `town.festival`, and hero
  /// `equippedCharmId` / `partyId` defaults.
  static Map<String, Object?> migrateV7ToV8(Map<String, Object?> envelope) {
    final Map<String, Object?> out = Map<String, Object?>.from(envelope);
    final Object? rawTown = out['town'];
    if (rawTown is Map<Object?, Object?>) {
      final Map<String, Object?> townCopy = _normalizeStringKeyMap(rawTown);
      townCopy.putIfAbsent('bountyBoard', () => null);
      townCopy.putIfAbsent('festival', () => null);
      final Object? rawHeroes = townCopy['heroes'];
      if (rawHeroes is List<Object?>) {
        final List<Object?> updatedHeroes = <Object?>[];
        for (final Object? entry in rawHeroes) {
          if (entry is Map<Object?, Object?>) {
            final Map<String, Object?> heroCopy = _normalizeStringKeyMap(entry);
            heroCopy.putIfAbsent('equippedCharmId', () => null);
            heroCopy.putIfAbsent('partyId', () => null);
            updatedHeroes.add(heroCopy);
          } else {
            updatedHeroes.add(entry);
          }
        }
        townCopy['heroes'] = updatedHeroes;
      }
      out['town'] = townCopy;
    }
    out['schemaVersion'] = 8;
    return out;
  }

  /// Sequential forward schema migration pipeline (`v1 -> vN`).
  static Map<String, Object?>? _migrateRawEnvelope(
    Map<String, Object?> envelope,
    int fromVersion,
  ) {
    Map<String, Object?> current = envelope;
    int version = fromVersion;
    while (version < currentSchemaVersion) {
      switch (version) {
        case 1:
          current = migrateV1ToV2(current);
          version = 2;
        case 2:
          current = migrateV2ToV3(current);
          version = 3;
        case 3:
          current = migrateV3ToV4(current);
          version = 4;
        case 4:
          current = migrateV4ToV5(current);
          version = 5;
        case 5:
          current = migrateV5ToV6(current);
          version = 6;
        case 6:
          current = migrateV6ToV7(current);
          version = 7;
        case 7:
          current = migrateV7ToV8(current);
          version = 8;
        default:
          return null;
      }
    }
    current['schemaVersion'] = currentSchemaVersion;
    return current;
  }
}

Map<String, Object?> _normalizeStringKeyMap(Map<Object?, Object?> input) {
  final Map<String, Object?> out = <String, Object?>{};
  for (final MapEntry<Object?, Object?> entry in input.entries) {
    final Object? k = entry.key;
    if (k is String) {
      out[k] = entry.value;
    }
  }
  return out;
}

String _canonicalJsonEncode(Object? value) {
  if (value == null || value is bool || value is String) {
    return jsonEncode(value);
  }
  if (value is int) {
    return value.toString();
  }
  if (value is double) {
    if (!value.isFinite) {
      return '0';
    }
    final double normalized = value == 0.0 ? 0.0 : value;
    if (normalized == normalized.roundToDouble() &&
        normalized.abs() < 1e15) {
      return normalized.toInt().toString();
    }
    return jsonEncode(normalized);
  }
  if (value is List<Object?>) {
    final StringBuffer buf = StringBuffer('[');
    for (int i = 0; i < value.length; i++) {
      if (i > 0) {
        buf.write(',');
      }
      buf.write(_canonicalJsonEncode(value[i]));
    }
    buf.write(']');
    return buf.toString();
  }
  if (value is Map<Object?, Object?>) {
    final List<String> keys = <String>[];
    for (final Object? k in value.keys) {
      if (k is String) {
        keys.add(k);
      }
    }
    keys.sort();
    final StringBuffer buf = StringBuffer('{');
    for (int i = 0; i < keys.length; i++) {
      if (i > 0) {
        buf.write(',');
      }
      final String k = keys[i];
      buf.write(jsonEncode(k));
      buf.write(':');
      buf.write(_canonicalJsonEncode(value[k]));
    }
    buf.write('}');
    return buf.toString();
  }
  return jsonEncode(value.toString());
}

int _readInt(
  Object? raw, {
  required int fallback,
  int? min,
  int? max,
}) {
  int val;
  if (raw is int) {
    val = raw;
  } else if (raw is double && raw.isFinite) {
    val = raw.round();
  } else {
    val = fallback;
  }
  if (min != null) {
    val = math.max(min, val);
  }
  if (max != null) {
    val = math.min(max, val);
  }
  return val;
}

double _readDouble(
  Object? raw, {
  required double fallback,
  double? min,
  double? max,
}) {
  double val;
  if (raw is num && raw.isFinite) {
    val = raw.toDouble();
  } else {
    val = fallback;
  }
  if (min != null) {
    val = math.max(min, val);
  }
  if (max != null) {
    val = math.min(max, val);
  }
  return val;
}

bool _readBool(Object? raw, {required bool fallback}) {
  return raw is bool ? raw : fallback;
}

String _readString(Object? raw, {String fallback = ''}) {
  return raw is String ? raw : fallback;
}

String? _readNullableString(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return raw;
  }
  return null;
}

List<String> _readStringList(Object? raw, {required int maxCount}) {
  if (raw is! List<Object?>) {
    return const <String>[];
  }
  final List<String> result = <String>[];
  for (final Object? entry in raw) {
    if (result.length >= maxCount) {
      break;
    }
    if (entry is String && entry.isNotEmpty) {
      result.add(entry);
    }
  }
  return List<String>.unmodifiable(result);
}

T _readEnum<T extends Enum>(
  Object? raw,
  List<T> values, {
  required T fallback,
}) {
  if (raw is String) {
    final T? parsed = _tryParseEnum<T>(raw, values);
    if (parsed != null) {
      return parsed;
    }
  }
  return fallback;
}

T? _tryParseEnum<T extends Enum>(String name, List<T> values) {
  for (final T value in values) {
    if (value.name == name) {
      return value;
    }
  }
  return null;
}
