import 'dart:math' as math;

import 'class_evolution.dart';
import 'gear_mastery.dart';
import 'hero_quirks.dart';

export 'class_evolution.dart';
export 'gear_mastery.dart';
export 'hero_quirks.dart';
export 'town_relics.dart';

/// Pure-Dart 2D vector used by the headless simulation layer.
class Vector2 {
  /// Creates a 2D vector at ([x], [y]).
  Vector2(this.x, this.y);

  /// Creates a copy of [other].
  Vector2.copy(Vector2 other)
      : x = other.x,
        y = other.y;

  /// Creates a zero vector `(0, 0)`.
  Vector2.zero()
      : x = 0.0,
        y = 0.0;

  /// Horizontal coordinate in logical world units.
  double x;

  /// Vertical coordinate in logical world units.
  double y;

  /// Euclidean length of this vector.
  double get length => math.sqrt(x * x + y * y);

  /// Euclidean distance between this point and [other].
  double distanceTo(Vector2 other) {
    final double dx = other.x - x;
    final double dy = other.y - y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Returns a unit-length copy of this vector, or `(0, 0)` if zero-length.
  Vector2 normalized() {
    final double len = length;
    if (len <= 1e-6) {
      return Vector2.zero();
    }
    return Vector2(x / len, y / len);
  }

  /// Returns a new vector cloned from this one.
  Vector2 clone() => Vector2(x, y);

  /// Moves this vector toward [target] by at most [maxDistance] and returns
  /// `true` if [target] was reached.
  bool moveToward(Vector2 target, double maxDistance) {
    final double dx = target.x - x;
    final double dy = target.y - y;
    final double dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= maxDistance || dist <= 1e-6) {
      x = target.x;
      y = target.y;
      return true;
    }
    final double ratio = maxDistance / dist;
    x += dx * ratio;
    y += dy * ratio;
    return false;
  }

  /// Vector addition.
  Vector2 operator +(Vector2 other) => Vector2(x + other.x, y + other.y);

  /// Vector subtraction.
  Vector2 operator -(Vector2 other) => Vector2(x - other.x, y - other.y);

  /// Scalar multiplication.
  Vector2 operator *(double scalar) => Vector2(x * scalar, y * scalar);

  @override
  bool operator ==(Object other) {
    return other is Vector2 && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vector2(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// Deterministic daily finite-state-machine states for autonomous heroes.
enum HeroState {
  restAtInn,
  shopTown,
  trainGuild,
  patrolHunt,
  returnTown,
  knockedOut,
  dungeonMuster,
  dungeonCombat,
}

/// Cosmetic hero personality traits driving floating speech barks.
enum PersonalityTrait {
  pennyPincher,
  dramaQueen,
  overconfident,
  foodie,
}

/// In-game renown rarity tier rolled for Tavern visitors and carried across
/// Prestige runs (zero real-money gacha).
enum HeroRarity {
  common,
  rare,
  epic,
  legendary,
  mythic,
}

/// Immutable tuning definition for a single [HeroRarity] tier (GDD §4.8, §11.6).
class HeroRarityTierConfig {
  /// Creates a hero rarity tier configuration.
  const HeroRarityTierConfig({
    required this.rarity,
    required this.displayName,
    required this.statMultiplier,
    required this.xpBonus,
    required this.rentBonus,
    required this.hireCostMultiplier,
    required this.bonusStartingLevels,
    required this.accentColorHex,
  });

  /// Rarity enum value.
  final HeroRarity rarity;

  /// Human-readable tier label (e.g. `Rare`).
  final String displayName;

  /// Multiplicative bonus applied to HP, MP, ATK, and DEF.
  final double statMultiplier;

  /// Additive XP bonus fraction (e.g. `0.10` = `+10%`).
  final double xpBonus;

  /// Additive cottage/manor rent tribute fraction (e.g. `0.15` = `+15%`).
  final double rentBonus;

  /// Hiring fee multiplier relative to a Common applicant.
  final double hireCostMultiplier;

  /// Bonus starting levels awarded when hired from the Tavern board.
  final int bonusStartingLevels;

  /// Canonical UI/world accent color hex (ARGB).
  final int accentColorHex;
}

/// Canonical built-in [HeroRarity] tier metadata matching GDD §4.8 & §11.6.
class HeroRarityCatalog {
  HeroRarityCatalog._();

  /// Common baseline tier.
  static const HeroRarityTierConfig common = HeroRarityTierConfig(
    rarity: HeroRarity.common,
    displayName: 'Common',
    statMultiplier: 1.00,
    xpBonus: 0.0,
    rentBonus: 0.0,
    hireCostMultiplier: 1.0,
    bonusStartingLevels: 0,
    accentColorHex: 0xFFCD8A4B,
  );

  /// Rare tier (`+8%` stats, `+5%` XP, `1.6x` hire cost).
  static const HeroRarityTierConfig rare = HeroRarityTierConfig(
    rarity: HeroRarity.rare,
    displayName: 'Rare',
    statMultiplier: 1.08,
    xpBonus: 0.05,
    rentBonus: 0.0,
    hireCostMultiplier: 1.6,
    bonusStartingLevels: 0,
    accentColorHex: 0xFF64B5F6,
  );

  /// Epic tier (`+16%` stats, `+10%` XP & rent, `3.0x` hire cost).
  static const HeroRarityTierConfig epic = HeroRarityTierConfig(
    rarity: HeroRarity.epic,
    displayName: 'Epic',
    statMultiplier: 1.16,
    xpBonus: 0.10,
    rentBonus: 0.10,
    hireCostMultiplier: 3.0,
    bonusStartingLevels: 0,
    accentColorHex: 0xFFCE93D8,
  );

  /// Legendary tier (`+25%` stats, `+15%` XP & rent, `+1` starting level, `5.5x` cost).
  static const HeroRarityTierConfig legendary = HeroRarityTierConfig(
    rarity: HeroRarity.legendary,
    displayName: 'Legendary',
    statMultiplier: 1.25,
    xpBonus: 0.15,
    rentBonus: 0.15,
    hireCostMultiplier: 5.5,
    bonusStartingLevels: 1,
    accentColorHex: 0xFFFFD54F,
  );

  /// Mythic tier (`+30%` stats, `+20%` XP & rent, `+1` starting level, `9.0x` cost).
  static const HeroRarityTierConfig mythic = HeroRarityTierConfig(
    rarity: HeroRarity.mythic,
    displayName: 'Mythic',
    statMultiplier: 1.30,
    xpBonus: 0.20,
    rentBonus: 0.20,
    hireCostMultiplier: 9.0,
    bonusStartingLevels: 1,
    accentColorHex: 0xFFFF6EC7,
  );

  /// Default rarity tier map keyed by [HeroRarity].
  static const Map<HeroRarity, HeroRarityTierConfig> defaults =
      <HeroRarity, HeroRarityTierConfig>{
    HeroRarity.common: common,
    HeroRarity.rare: rare,
    HeroRarity.epic: epic,
    HeroRarity.legendary: legendary,
    HeroRarity.mythic: mythic,
  };

  /// Returns the default configuration for [rarity].
  static HeroRarityTierConfig byRarity(HeroRarity rarity) {
    return switch (rarity) {
      HeroRarity.common => common,
      HeroRarity.rare => rare,
      HeroRarity.epic => epic,
      HeroRarity.legendary => legendary,
      HeroRarity.mythic => mythic,
    };
  }
}

/// Item category in the town shop catalog.
enum ItemType {
  consumable,
  weapon,
  armor,
  pastry,
  charm,
}

/// Action chosen by [CombatSystem] for a hero on a given tick.
enum CombatActionType {
  idle,
  moveToTarget,
  basicAttack,
  kiteBackward,
  castSkill,
  castAllySkill,
  followAlly,
  drinkPotion,
  flee,
}

/// Category of town building determining layout & hero behavior.
enum BuildingKind {
  service,
  guild,
  residentialLot,
  specializationHall,
}

/// Lifecycle states for a Set-Piece Dungeon Portal.
enum DungeonStatus {
  idle,
  mustering,
  inProgress,
  cooldown,
}

/// Upgrade state of a hero residential lot.
enum HousingTier {
  emptyLot,
  cottage,
  manor,
}

/// Operating states for the invulnerable Inn Rescue Cart.
enum RescueCartState {
  idleAtInn,
  dispatchedToHero,
  returningToInn,
}

/// Discrete visual/audio feedback events emitted by [SimulationEngine].
enum SimulationEventType {
  damageNumber,
  critNumber,
  squireSlash,
  arcaneBolt,
  scoutArrow,
  acolyteSmite,
  monsterSlimeSlam,
  monsterGoblinBash,
  monsterWolfClaw,
  monsterGroundSlam,
  monsterMurkyMend,
  monsterTripleSnap,
  monsterThornyBulwark,
  monsterFrostfireBreath,
  coinPop,
  levelUp,
  fireballCast,
  frostNovaCast,
  aegisCast,
  piercingVolleyCast,
  markedTargetCast,
  evasiveRollCast,
  sunbeamHealCast,
  hasteBlessingCast,
  sanctuaryWardCast,
  potionDrink,
  pastryConsumed,
  speechBark,
  bountyClaimed,
  bossShardDrop,
  townPurchase,
  buildingUpgraded,
  buildingConstructed,
  buildingMoved,
  charterPromoted,
  houseBuilt,
  houseUpgraded,
  rentCollected,
  offlineCatchUp,
  skillResearched,
  itemUnlocked,
  heroKnockedOut,
  heroRecovered,
  heroPromoted,
  grandmasterWingBuilt,
  dungeonHornSounded,
  dungeonRoomCleared,
  dungeonClericRevive,
  dungeonCleared,
  dungeonFailed,
  dungeonBossSkill,
  t2SkillCast,
  t3UltimateCast,
  apexSovereignDefeated,
  abyssalRaidCleared,
  crownSealsEarned,
  skillNodeUnlocked,
  charterFounded,
  caravanTariffArrived,
  heroHired,
  heroRetired,
  tavernRefreshed,
  goldenSightingSpawned,
  goldenSightingDefeated,
  goldenSightingEscaped,
  masteryUpgraded,
  relicDiscovered,
  relicUpgraded,
  curioWagonArrived,
  curioWagonDeparted,
  deedTierCompleted,
  deedMilestoneClaimed,
  siegeWarning,
  siegeStarted,
  siegeDefeated,
  siegeBreached,
  siegeAlarmRung,
  tauntCast,
  monsterDartShot,
  monsterHexBolt,
  watchtowerVolley,
  contractCompleted,
  contractClaimed,
  festivalStarted,
}

/// Immutable item definition loaded from `v01_config.json`.
class ItemDefinition {
  /// Creates an item definition.
  const ItemDefinition({
    required this.id,
    required this.name,
    required this.type,
    required this.buildingId,
    required this.classReq,
    required this.minLevel,
    required this.price,
    this.unlockCost = 0,
    this.minCharterStar = 1,
    this.healAmount = 0,
    this.atkBonus = 0,
    this.hpBonus = 0,
    this.defBonus = 0,
    this.mpBonus = 0,
    this.hasteBonus = 0.0,
    this.buffDurationSec = 0.0,
    this.goldDropBonus = 0.0,
  });

  /// Unique item identifier.
  final String id;

  /// Human-readable item name.
  final String name;

  /// Item category (consumable, weapon, armor, or pastry).
  final ItemType type;

  /// Building ID that stocks this item.
  final String buildingId;

  /// Required hero role, or `null` if usable by any class.
  final HeroRole? classReq;

  /// Minimum hero level required to buy and equip/use.
  final int minLevel;

  /// Town Treasury gold cost to unlock this item for sale at its building.
  final int unlockCost;

  /// Minimum Town Charter Star rank (`1..5`) required to stock this item.
  final int minCharterStar;

  /// Shop purchase price in gold.
  final int price;

  /// Base HP restored when consumed.
  final int healAmount;

  /// Flat attack bonus when equipped.
  final int atkBonus;

  /// Flat max-HP bonus when equipped.
  final int hpBonus;

  /// Flat defense bonus when equipped.
  final int defBonus;

  /// Flat max-MP bonus when equipped.
  final int mpBonus;

  /// Fractional movement & attack haste granted by pastries.
  final double hasteBonus;

  /// Duration in seconds for temporary item buffs (e.g. pastries).
  final double buffDurationSec;

  /// Fractional monster gold drop bonus granted by equipped charms.
  final double goldDropBonus;

  /// Comparative power score used when choosing gear upgrades.
  int get powerScore =>
      atkBonus * 3 +
      hpBonus ~/ 5 +
      defBonus * 4 +
      mpBonus ~/ 4 +
      (goldDropBonus * 100).round();

  /// Canonical upgrade track identifier grouping sequential tiers for a
  /// building, item category, and class requirement.
  String get trackKey => '$buildingId:${type.name}:${classReq?.name ?? 'all'}';

  /// Deterministic tier ordering comparator within a shop upgrade track.
  static int compareTierOrder(ItemDefinition a, ItemDefinition b) {
    final int starCmp = a.minCharterStar.compareTo(b.minCharterStar);
    if (starCmp != 0) {
      return starCmp;
    }
    final int lvCmp = a.minLevel.compareTo(b.minLevel);
    if (lvCmp != 0) {
      return lvCmp;
    }
    final int unlockCmp = a.unlockCost.compareTo(b.unlockCost);
    if (unlockCmp != 0) {
      return unlockCmp;
    }
    final int priceCmp = a.price.compareTo(b.price);
    if (priceCmp != 0) {
      return priceCmp;
    }
    return a.id.compareTo(b.id);
  }
}

/// Immutable Guild Hall skill tome definition.
class SkillDefinition {
  /// Creates a skill definition.
  const SkillDefinition({
    required this.id,
    required this.name,
    required this.buildingId,
    required this.classReq,
    required this.researchCost,
    required this.heroBuyCost,
    required this.minLevel,
    required this.cooldownSec,
    required this.durationSec,
    this.damageReduction = 0.0,
    this.atkMultiplier = 0.0,
    this.aoeRadiusPx = 0.0,
    this.slowMultiplier = 0.0,
    this.healAmount = 0,
    this.hasteBonus = 0.0,
    this.damageAmp = 0.0,
    this.targetsAlly = false,
    this.requiredClassId,
    this.requiresGrandmasterWing = false,
    this.minCharterStar = 1,
    this.shieldRatio = 0.0,
    this.cleansesDebuffs = false,
    this.chainTargets = 0,
    this.isPartyAoe = false,
    this.bonusGoldOnHit = 0,
    this.isUltimate = false,
    this.tauntsEnemies = false,
  });

  /// Unique skill identifier.
  final String id;

  /// Display title of the skill.
  final String name;

  /// Guild Hall building ID where this tome is researched and learned.
  final String buildingId;

  /// Hero class allowed to learn this skill.
  final HeroRole classReq;

  /// Town Treasury cost to research the tome.
  final int researchCost;

  /// Hero pocket gold cost to learn the researched skill.
  final int heroBuyCost;

  /// Minimum hero level required to learn.
  final int minLevel;

  /// Cooldown duration in seconds.
  final double cooldownSec;

  /// Active buff or debuff duration in seconds.
  final double durationSec;

  /// Fractional incoming damage reduction (e.g., 0.35 for Aegis Aura).
  final double damageReduction;

  /// Attack multiplier for offensive skills.
  final double atkMultiplier;

  /// Area-of-effect radius in logical pixels.
  final double aoeRadiusPx;

  /// Fractional movement speed slow applied to targets (e.g., 0.60).
  final double slowMultiplier;

  /// Base HP restored when casting ally heal skills.
  final int healAmount;

  /// Fractional attack/move speed haste granted to an ally.
  final double hasteBonus;

  /// Fractional damage amplification applied to a marked monster.
  final double damageAmp;

  /// Whether this skill targets an injured or active ally instead of a monster.
  final bool targetsAlly;

  /// Optional Tier 2/3 class restriction (`null` allows any hero of [classReq]).
  final HeroClassId? requiredClassId;

  /// Whether the Specialization Hall's Grandmaster Wing must be built first.
  final bool requiresGrandmasterWing;

  /// Minimum Town Charter star rank required to research this tome.
  final int minCharterStar;

  /// Fraction of caster `maxHp` converted into a barrier shield.
  final double shieldRatio;

  /// Whether this ally skill cleanses movement slows & stuns.
  final bool cleansesDebuffs;

  /// Maximum chained targets for bouncing spells (e.g. Chain Lightning).
  final int chainTargets;

  /// Whether this heal/ward affects all active nearby allies instead of one.
  final bool isPartyAoe;

  /// Bonus pocket gold plundered immediately on cast (Treasure Hunter).
  final int bonusGoldOnHit;

  /// Whether this is a Tier-3 Capstone Grandmaster ultimate ability.
  final bool isUltimate;

  /// Whether casting this skill forces nearby monsters to target the caster.
  final bool tauntsEnemies;
}

/// Built-in v0.1 skill catalog constants for tests and defaults.
class SkillCatalog {
  SkillCatalog._();

  /// Warrior's Hall Aegis Aura skill.
  static const SkillDefinition aegisAura = SkillDefinition(
    id: 'aegis_aura',
    name: 'Aegis Aura',
    buildingId: 'warriors_hall',
    classReq: HeroRole.squire,
    researchCost: 80,
    heroBuyCost: 50,
    minLevel: 2,
    cooldownSec: 12.0,
    durationSec: 5.0,
    damageReduction: 0.35,
  );

  /// Mage's Tower Fireball skill.
  static const SkillDefinition fireball = SkillDefinition(
    id: 'fireball',
    name: 'Fireball',
    buildingId: 'mages_tower',
    classReq: HeroRole.apprentice,
    researchCost: 80,
    heroBuyCost: 50,
    minLevel: 2,
    cooldownSec: 8.0,
    durationSec: 0.0,
    atkMultiplier: 1.6,
    aoeRadiusPx: 48.0,
  );

  /// Mage's Tower Frost Nova skill.
  static const SkillDefinition frostNova = SkillDefinition(
    id: 'frost_nova',
    name: 'Frost Nova',
    buildingId: 'mages_tower',
    classReq: HeroRole.apprentice,
    researchCost: 160,
    heroBuyCost: 90,
    minLevel: 4,
    cooldownSec: 14.0,
    durationSec: 3.0,
    atkMultiplier: 1.1,
    aoeRadiusPx: 80.0,
    slowMultiplier: 0.6,
  );

  /// Scout's Lodge Piercing Volley skill.
  static const SkillDefinition piercingVolley = SkillDefinition(
    id: 'piercing_volley',
    name: 'Piercing Volley',
    buildingId: 'scouts_lodge',
    classReq: HeroRole.scout,
    researchCost: 85,
    heroBuyCost: 55,
    minLevel: 2,
    cooldownSec: 7.5,
    durationSec: 0.0,
    atkMultiplier: 1.55,
    aoeRadiusPx: 52.0,
  );

  /// Scout's Lodge Evasive Roll skill.
  static const SkillDefinition evasiveRoll = SkillDefinition(
    id: 'evasive_roll',
    name: 'Evasive Roll',
    buildingId: 'scouts_lodge',
    classReq: HeroRole.scout,
    researchCost: 110,
    heroBuyCost: 70,
    minLevel: 3,
    cooldownSec: 10.0,
    durationSec: 2.5,
    hasteBonus: 0.30,
  );

  /// Scout's Lodge Marked Target skill.
  static const SkillDefinition markedTarget = SkillDefinition(
    id: 'marked_target',
    name: 'Marked Target',
    buildingId: 'scouts_lodge',
    classReq: HeroRole.scout,
    researchCost: 150,
    heroBuyCost: 90,
    minLevel: 4,
    cooldownSec: 12.0,
    durationSec: 6.0,
    atkMultiplier: 1.15,
    damageAmp: 0.25,
  );

  /// Acolyte's Chapel Sunbeam Heal skill.
  static const SkillDefinition sunbeamHeal = SkillDefinition(
    id: 'sunbeam_heal',
    name: 'Sunbeam Heal',
    buildingId: 'acolytes_chapel',
    classReq: HeroRole.acolyte,
    researchCost: 75,
    heroBuyCost: 45,
    minLevel: 1,
    cooldownSec: 6.0,
    durationSec: 0.0,
    healAmount: 55,
    targetsAlly: true,
  );

  /// Acolyte's Chapel Blessing of Haste skill.
  static const SkillDefinition blessingOfHaste = SkillDefinition(
    id: 'blessing_of_haste',
    name: 'Blessing of Haste',
    buildingId: 'acolytes_chapel',
    classReq: HeroRole.acolyte,
    researchCost: 115,
    heroBuyCost: 70,
    minLevel: 2,
    cooldownSec: 11.0,
    durationSec: 6.0,
    hasteBonus: 0.25,
    targetsAlly: true,
  );

  /// Acolyte's Chapel Sanctuary Ward skill.
  static const SkillDefinition sanctuaryWard = SkillDefinition(
    id: 'sanctuary_ward',
    name: 'Sanctuary Ward',
    buildingId: 'acolytes_chapel',
    classReq: HeroRole.acolyte,
    researchCost: 155,
    heroBuyCost: 95,
    minLevel: 4,
    cooldownSec: 14.0,
    durationSec: 5.0,
    damageReduction: 0.30,
    targetsAlly: true,
  );

  // ---------------- Tier 2 & Tier 3 Specialization Skills ----------------

  static const SkillDefinition holyBastion = SkillDefinition(
    id: 'holy_bastion',
    name: 'Holy Bastion',
    buildingId: 'paladin_barracks',
    classReq: HeroRole.squire,
    requiredClassId: HeroClassId.paladin,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 12.0,
    durationSec: 6.0,
    damageReduction: 0.40,
    shieldRatio: 0.25,
  );

  static const SkillDefinition templarVerdict = SkillDefinition(
    id: 'templar_verdict',
    name: 'Templar Verdict',
    buildingId: 'paladin_barracks',
    classReq: HeroRole.squire,
    requiredClassId: HeroClassId.templarVanguard,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 11.0,
    durationSec: 6.0,
    atkMultiplier: 2.30,
    aoeRadiusPx: 76.0,
    shieldRatio: 0.30,
    isUltimate: true,
  );

  static const SkillDefinition bloodWhirlwind = SkillDefinition(
    id: 'blood_whirlwind',
    name: 'Whirlwind Cleave',
    buildingId: 'berserker_pit',
    classReq: HeroRole.squire,
    requiredClassId: HeroClassId.berserker,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 8.0,
    durationSec: 0.0,
    atkMultiplier: 1.85,
    aoeRadiusPx: 72.0,
  );

  static const SkillDefinition juggernautRampage = SkillDefinition(
    id: 'juggernaut_rampage',
    name: 'Juggernaut Slam',
    buildingId: 'berserker_pit',
    classReq: HeroRole.squire,
    requiredClassId: HeroClassId.juggernautMarauder,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 10.0,
    durationSec: 3.0,
    atkMultiplier: 2.60,
    aoeRadiusPx: 88.0,
    slowMultiplier: 0.50,
    isUltimate: true,
  );

  static const SkillDefinition deadeyeSnipe = SkillDefinition(
    id: 'deadeye_snipe',
    name: 'Deadeye Snipe',
    buildingId: 'archery_range',
    classReq: HeroRole.scout,
    requiredClassId: HeroClassId.sharpshooter,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 8.5,
    durationSec: 5.0,
    atkMultiplier: 2.25,
    aoeRadiusPx: 24.0,
    damageAmp: 0.20,
  );

  static const SkillDefinition hawkeyeBarrage = SkillDefinition(
    id: 'hawkeye_barrage',
    name: 'Hawkeye Rain',
    buildingId: 'archery_range',
    classReq: HeroRole.scout,
    requiredClassId: HeroClassId.hawkeyeRanger,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 11.0,
    durationSec: 0.0,
    atkMultiplier: 2.15,
    aoeRadiusPx: 92.0,
    isUltimate: true,
  );

  static const SkillDefinition goldenAmbush = SkillDefinition(
    id: 'golden_ambush',
    name: 'Golden Ambush',
    buildingId: 'shadow_guild',
    classReq: HeroRole.scout,
    requiredClassId: HeroClassId.treasureHunter,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 7.5,
    durationSec: 0.0,
    atkMultiplier: 1.95,
    aoeRadiusPx: 28.0,
    bonusGoldOnHit: 18,
  );

  static const SkillDefinition shadowExecution = SkillDefinition(
    id: 'shadow_execution',
    name: 'Shadow Execution',
    buildingId: 'shadow_guild',
    classReq: HeroRole.scout,
    requiredClassId: HeroClassId.shadowAssassin,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 10.0,
    durationSec: 5.0,
    atkMultiplier: 2.75,
    aoeRadiusPx: 36.0,
    damageAmp: 0.30,
    bonusGoldOnHit: 32,
    isUltimate: true,
  );

  static const SkillDefinition chainLightning = SkillDefinition(
    id: 'chain_lightning',
    name: 'Chain Lightning',
    buildingId: 'arcane_observatory',
    classReq: HeroRole.apprentice,
    requiredClassId: HeroClassId.archmage,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 8.5,
    durationSec: 0.0,
    atkMultiplier: 1.85,
    aoeRadiusPx: 140.0,
    chainTargets: 4,
  );

  static const SkillDefinition arcaneMeteor = SkillDefinition(
    id: 'arcane_meteor',
    name: 'Elemental Meteor',
    buildingId: 'arcane_observatory',
    classReq: HeroRole.apprentice,
    requiredClassId: HeroClassId.elementalistSovereign,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 12.0,
    durationSec: 3.0,
    atkMultiplier: 2.55,
    aoeRadiusPx: 104.0,
    slowMultiplier: 0.45,
    isUltimate: true,
  );

  static const SkillDefinition runicAegis = SkillDefinition(
    id: 'runic_aegis',
    name: 'Runic Barrier',
    buildingId: 'runic_forge',
    classReq: HeroRole.apprentice,
    requiredClassId: HeroClassId.spellblade,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 10.0,
    durationSec: 6.0,
    atkMultiplier: 1.45,
    aoeRadiusPx: 64.0,
    shieldRatio: 0.30,
  );

  static const SkillDefinition arcaneNovaSlash = SkillDefinition(
    id: 'arcane_nova_slash',
    name: 'Aethernova Slash',
    buildingId: 'runic_forge',
    classReq: HeroRole.apprentice,
    requiredClassId: HeroClassId.arcaneKnight,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 11.0,
    durationSec: 6.0,
    atkMultiplier: 2.35,
    aoeRadiusPx: 86.0,
    shieldRatio: 0.35,
    isUltimate: true,
  );

  static const SkillDefinition radiantCleanse = SkillDefinition(
    id: 'radiant_cleanse',
    name: 'Radiant Revival',
    buildingId: 'grand_cathedral',
    classReq: HeroRole.acolyte,
    requiredClassId: HeroClassId.highCleric,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 9.0,
    durationSec: 0.0,
    healAmount: 115,
    cleansesDebuffs: true,
    targetsAlly: true,
  );

  static const SkillDefinition dawnBenediction = SkillDefinition(
    id: 'dawn_benediction',
    name: 'Dawn Benediction',
    buildingId: 'grand_cathedral',
    classReq: HeroRole.acolyte,
    requiredClassId: HeroClassId.saintOfDawn,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 12.0,
    durationSec: 5.0,
    healAmount: 160,
    damageReduction: 0.25,
    cleansesDebuffs: true,
    isPartyAoe: true,
    targetsAlly: true,
    isUltimate: true,
  );

  static const SkillDefinition kiPalmStrike = SkillDefinition(
    id: 'ki_palm_strike',
    name: 'Ki Palm Strike',
    buildingId: 'monastery',
    classReq: HeroRole.acolyte,
    requiredClassId: HeroClassId.battleMonk,
    minCharterStar: 3,
    researchCost: 260,
    heroBuyCost: 140,
    minLevel: 10,
    cooldownSec: 7.5,
    durationSec: 0.0,
    atkMultiplier: 1.80,
    aoeRadiusPx: 54.0,
    healAmount: 45,
  );

  static const SkillDefinition celestialFlurry = SkillDefinition(
    id: 'celestial_flurry',
    name: 'Celestial Flurry',
    buildingId: 'monastery',
    classReq: HeroRole.acolyte,
    requiredClassId: HeroClassId.divineBrawler,
    requiresGrandmasterWing: true,
    minCharterStar: 4,
    researchCost: 520,
    heroBuyCost: 280,
    minLevel: 20,
    cooldownSec: 10.0,
    durationSec: 0.0,
    atkMultiplier: 2.45,
    aoeRadiusPx: 72.0,
    healAmount: 85,
    isPartyAoe: true,
    isUltimate: true,
  );

  /// All v0.1 skills in catalog order.
  static const List<SkillDefinition> all = <SkillDefinition>[
    aegisAura,
    fireball,
    frostNova,
  ];

  /// Full v0.2 skill catalog including Scout and Acolyte tomes.
  static const List<SkillDefinition> allV02 = <SkillDefinition>[
    aegisAura,
    fireball,
    frostNova,
    piercingVolley,
    evasiveRoll,
    markedTarget,
    sunbeamHeal,
    blessingOfHaste,
    sanctuaryWard,
  ];

  // ---------------- Mid-Tier Charter 2★ & 3★ Starter Guild Skills ----------------

  static const SkillDefinition tauntSlam = SkillDefinition(
    id: 'taunt_slam',
    name: 'Vanguard Taunt',
    buildingId: 'warriors_hall',
    classReq: HeroRole.squire,
    minCharterStar: 2,
    researchCost: 180,
    heroBuyCost: 110,
    minLevel: 5,
    cooldownSec: 10.0,
    durationSec: 4.0,
    atkMultiplier: 1.35,
    aoeRadiusPx: 95.0,
    tauntsEnemies: true,
  );

  static const SkillDefinition ironBulwark = SkillDefinition(
    id: 'iron_bulwark',
    name: 'Iron Bulwark',
    buildingId: 'warriors_hall',
    classReq: HeroRole.squire,
    minCharterStar: 3,
    researchCost: 340,
    heroBuyCost: 190,
    minLevel: 9,
    cooldownSec: 14.0,
    durationSec: 6.0,
    damageReduction: 0.40,
    shieldRatio: 0.20,
  );

  static const SkillDefinition arcaneWard = SkillDefinition(
    id: 'arcane_ward',
    name: 'Arcane Ward',
    buildingId: 'mages_tower',
    classReq: HeroRole.apprentice,
    minCharterStar: 2,
    researchCost: 200,
    heroBuyCost: 120,
    minLevel: 6,
    cooldownSec: 13.0,
    durationSec: 5.0,
    atkMultiplier: 1.2,
    aoeRadiusPx: 64.0,
    shieldRatio: 0.22,
  );

  static const SkillDefinition infernoLance = SkillDefinition(
    id: 'inferno_lance',
    name: 'Inferno Lance',
    buildingId: 'mages_tower',
    classReq: HeroRole.apprentice,
    minCharterStar: 3,
    researchCost: 360,
    heroBuyCost: 200,
    minLevel: 9,
    cooldownSec: 9.5,
    durationSec: 0.0,
    atkMultiplier: 2.15,
    aoeRadiusPx: 36.0,
  );

  static const SkillDefinition snareTrap = SkillDefinition(
    id: 'snare_trap',
    name: 'Briar Snare',
    buildingId: 'scouts_lodge',
    classReq: HeroRole.scout,
    minCharterStar: 2,
    researchCost: 195,
    heroBuyCost: 115,
    minLevel: 6,
    cooldownSec: 11.0,
    durationSec: 3.5,
    atkMultiplier: 1.2,
    aoeRadiusPx: 72.0,
    slowMultiplier: 0.55,
  );

  static const SkillDefinition focusBarrage = SkillDefinition(
    id: 'focus_barrage',
    name: 'Focus Barrage',
    buildingId: 'scouts_lodge',
    classReq: HeroRole.scout,
    minCharterStar: 3,
    researchCost: 350,
    heroBuyCost: 195,
    minLevel: 9,
    cooldownSec: 9.0,
    durationSec: 5.0,
    atkMultiplier: 2.05,
    aoeRadiusPx: 60.0,
    damageAmp: 0.20,
  );

  static const SkillDefinition groupMend = SkillDefinition(
    id: 'group_mend',
    name: 'Chapel Chorus',
    buildingId: 'acolytes_chapel',
    classReq: HeroRole.acolyte,
    minCharterStar: 2,
    researchCost: 210,
    heroBuyCost: 125,
    minLevel: 6,
    cooldownSec: 10.5,
    durationSec: 0.0,
    healAmount: 75,
    isPartyAoe: true,
    targetsAlly: true,
  );

  static const SkillDefinition purifyingLight = SkillDefinition(
    id: 'purifying_light',
    name: 'Purifying Light',
    buildingId: 'acolytes_chapel',
    classReq: HeroRole.acolyte,
    minCharterStar: 3,
    researchCost: 360,
    heroBuyCost: 200,
    minLevel: 9,
    cooldownSec: 12.0,
    durationSec: 4.0,
    healAmount: 95,
    cleansesDebuffs: true,
    damageReduction: 0.20,
    targetsAlly: true,
  );

  /// Full v0.3 skill catalog including all Tier-2 & Tier-3 specialization tomes.
  static const List<SkillDefinition> allV03 = <SkillDefinition>[
    ...allV02,
    holyBastion,
    templarVerdict,
    bloodWhirlwind,
    juggernautRampage,
    deadeyeSnipe,
    hawkeyeBarrage,
    goldenAmbush,
    shadowExecution,
    chainLightning,
    arcaneMeteor,
    runicAegis,
    arcaneNovaSlash,
    radiantCleanse,
    dawnBenediction,
    kiPalmStrike,
    celestialFlurry,
  ];

  /// Full v0.4/v1.1 skill catalog adding Charter 2★ & 3★ starter Guild Hall tomes.
  static const List<SkillDefinition> allV04 = <SkillDefinition>[
    ...allV03,
    tauntSlam,
    ironBulwark,
    arcaneWard,
    infernoLance,
    snareTrap,
    focusBarrage,
    groupMend,
    purifyingLight,
  ];
}

/// Runtime state of a town building and its infinite micro-upgrade track.
class BuildingState {
  /// Creates a runtime building state.
  BuildingState({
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
    this.housingTier = HousingTier.emptyLot,
    this.ownerHeroId,
    this.rentTimerSec = 60.0,
    this.basePassiveGoldPerMin = 0,
    this.passiveIncomeTimerSec = 10.0,
    this.guildClass,
    this.upgradeLevel = 0,
    this.hasGrandmasterWing = false,
    this.grandmasterWingCost = 0,
    this.tier2ClassId,
    this.tier3ClassId,
    this.plotId,
    this.padWidth = 0.0,
    this.padHeight = 0.0,
  });

  /// Building identifier (e.g., `inn_cozy_tavern`).
  final String id;

  /// Human-readable building name.
  String name;

  /// Footprint width in 64px tiles.
  final int footprintWidthTiles;

  /// Footprint height in 64px tiles.
  final int footprintHeightTiles;

  /// Center position in logical world units.
  final Vector2 position;

  /// Functional building category.
  final BuildingKind kind;

  /// Current housing upgrade tier if [kind] is [BuildingKind.residentialLot].
  HousingTier housingTier;

  /// Homeowner hero ID for built cottages/manors.
  String? ownerHeroId;

  /// Countdown timer until the next periodic housing rent tribute.
  double rentTimerSec;

  /// Base passive Treasury gold generated per minute before upgrade scaling.
  final int basePassiveGoldPerMin;

  /// Countdown timer until the next 10-second passive income payout.
  double passiveIncomeTimerSec;

  /// Optional guild class served by this building.
  final HeroRole? guildClass;

  /// Micro-upgrade identifier.
  final String upgradeId;

  /// Micro-upgrade display title.
  final String upgradeName;

  /// Micro-upgrade stat description.
  final String upgradeDescription;

  /// Base cost at level 0.
  final int upgradeBaseCost;

  /// Exponential cost multiplier (1.12x in v0.1).
  final double upgradeCostMultiplier;

  /// Bonus granted per upgrade level (0.005 = +0.5%).
  final double upgradeBonusPerLevel;

  /// Current micro-upgrade tier.
  int upgradeLevel;

  /// Whether this Class Specialization Hall has constructed its 4-Star
  /// Grandmaster Wing (enables Level 20 Tier-3 promotions & ultimate tomes).
  bool hasGrandmasterWing;

  /// Treasury gold cost to construct the 4-Star Grandmaster Wing.
  final int grandmasterWingCost;

  /// Tier-2 class enabled by this Specialization Hall, if applicable.
  final HeroClassId? tier2ClassId;

  /// Tier-3 capstone class enabled once the Grandmaster Wing is built.
  final HeroClassId? tier3ClassId;

  /// Curated plot ID occupied by this building, if placed on a district plot.
  String? plotId;

  /// Curated courtyard pad width (`0.0` falls back to tile footprint).
  double padWidth;

  /// Curated courtyard pad height (`0.0` falls back to tile footprint).
  double padHeight;

  /// Transient golden doorway threshold glow remaining in seconds.
  double doorGlowRemaining = 0.0;

  /// Knockout recovery speed bonus granted to the resident homeowner.
  double get housingRecoveryBonus => switch (housingTier) {
        HousingTier.emptyLot => 0.0,
        HousingTier.cottage => 0.15,
        HousingTier.manor => 0.30,
      };

  /// Periodic Treasury rent tribute yielded per 60s cycle.
  int get rentPerCycle => switch (housingTier) {
        HousingTier.emptyLot => 0,
        HousingTier.cottage => 12,
        HousingTier.manor => 24,
      };

  /// Effective passive Treasury gold generated per minute based on building
  /// type, residential housing tier, and upgrade level (`+25%` per tier).
  double get effectivePassiveGoldPerMin => _passiveRateForLevel(upgradeLevel);

  /// Expected passive gold per minute after purchasing one more upgrade.
  double get nextPassiveGoldPerMin => _passiveRateForLevel(upgradeLevel + 1);

  double _passiveRateForLevel(int level) {
    final double upgradeScale = 1.0 + level * 0.25;
    final double wingScale = hasGrandmasterWing ? 1.5 : 1.0;
    if (kind == BuildingKind.residentialLot) {
      final int houseBase = switch (housingTier) {
        HousingTier.emptyLot => 0,
        HousingTier.cottage =>
          basePassiveGoldPerMin > 0 ? basePassiveGoldPerMin : 72,
        HousingTier.manor =>
          (basePassiveGoldPerMin > 0 ? basePassiveGoldPerMin : 72) * 2,
      };
      return houseBase * upgradeScale;
    }
    return basePassiveGoldPerMin * upgradeScale * wingScale;
  }

  /// Gold cost to purchase the next upgrade tier.
  int get nextUpgradeCost {
    final num raw =
        upgradeBaseCost * math.pow(upgradeCostMultiplier, upgradeLevel);
    return math.max(1, raw.round());
  }

  /// Gold cost to purchase the upgrade tier at [level] after applying
  /// [discountRatio] from the Royal Guild Skill Tree (`C4_THRIFTY_ARCHITECT`).
  int upgradeCostForLevel(int level, double discountRatio) {
    final double clamped = discountRatio.clamp(0.0, 0.5);
    final num raw = upgradeBaseCost * math.pow(upgradeCostMultiplier, level);
    final int baseCost = math.max(1, raw.round());
    return math.max(1, (baseCost * (1.0 - clamped)).round());
  }

  /// Gold cost to purchase the next upgrade tier after applying [discountRatio]
  /// from the Royal Guild Skill Tree (`C4_THRIFTY_ARCHITECT`).
  int nextUpgradeCostWithDiscount(double discountRatio) {
    return upgradeCostForLevel(upgradeLevel, discountRatio);
  }

  /// Cumulative fractional bonus provided at an explicit [level].
  double bonusForLevel(int level) => level * upgradeBonusPerLevel;

  /// Expected passive gold per minute at an explicit [level].
  double passiveGoldPerMinForLevel(int level) => _passiveRateForLevel(level);

  /// Cumulative fractional bonus provided by this building's micro-upgrade.
  double get totalBonus => upgradeLevel * upgradeBonusPerLevel;

  /// Cumulative bonus expected after one more upgrade.
  double get nextBonus => (upgradeLevel + 1) * upgradeBonusPerLevel;
}

/// Immutable quote describing the cost and effect of a bulk building upgrade.
class BuildingBulkUpgradeQuote {
  /// Creates a bulk upgrade quote.
  const BuildingBulkUpgradeQuote({
    required this.levels,
    required this.totalCost,
    required this.nextBonusPercent,
    required this.nextPassiveGoldPerMin,
    required this.canAfford,
  });

  /// Number of upgrade levels included in this quote.
  final int levels;

  /// Total Treasury gold required for all [levels].
  final int totalCost;

  /// Projected cumulative bonus percentage after applying [levels].
  final double nextBonusPercent;

  /// Projected passive Treasury income per minute after applying [levels].
  final int nextPassiveGoldPerMin;

  /// Whether the current Treasury balance covers [totalCost].
  final bool canAfford;
}

/// Runtime simulation state for an autonomous hero.
/// Cozy Adventuring Party crest definition (`1..4`, max `4` heroes each).
class AdventuringPartyDefinition {
  /// Creates an immutable party crest definition.
  const AdventuringPartyDefinition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.colorHex,
  });

  /// Canonical party ID (`1..4`).
  final int id;

  /// Full display title (e.g. `Crimson Wolves`).
  final String name;

  /// Compact pill title (e.g. `Crimson`).
  final String shortName;

  /// ARGB crest color hex.
  final int colorHex;
}

/// Canonical catalog & tuning constants for Cozy Adventuring Parties.
class AdventuringPartyCatalog {
  AdventuringPartyCatalog._();

  /// Maximum number of simultaneous Adventuring Parties (`1..4`).
  static const int maxPartyCount = 4;

  /// Maximum number of heroes allowed in a single party.
  static const int maxPartySize = 4;

  /// Distance in pixels within which squadmates grant synergy bonuses.
  static const double partySynergyRadiusPx = 180.0;

  /// Additive Defense bonus when near at least one living squadmate (`+5%`).
  static const double partySynergyDefBonus = 0.05;

  /// Additive kill XP bonus when slaying near at least one living squadmate (`+5%`).
  static const double partySynergyXpBonus = 0.05;

  /// Maximum seconds a departing hero waits at the gate for ready squadmates.
  static const double gateRallyMaxSec = 12.0;

  /// Distance lead before a faster squadmate slows down for trailing allies.
  static const double paceMatchLeadThresholdPx = 95.0;

  /// Fractional move speed applied while waiting for trailing squadmates.
  static const double paceMatchSpeedFactor = 0.35;

  /// Bag fullness fraction allowing nearby squadmates to return together.
  static const double syncedReturnBagRatio = 0.55;

  /// Radius within which squadmates sync their town return trips.
  static const double syncedReturnRadiusPx = 240.0;

  /// Fixed cozy squad crests (`1..4`).
  static const List<AdventuringPartyDefinition> all =
      <AdventuringPartyDefinition>[
    AdventuringPartyDefinition(
      id: 1,
      name: 'Crimson Wolves',
      shortName: 'Crimson',
      colorHex: 0xFFEF5350,
    ),
    AdventuringPartyDefinition(
      id: 2,
      name: 'Sapphire Owls',
      shortName: 'Sapphire',
      colorHex: 0xFF42A5F5,
    ),
    AdventuringPartyDefinition(
      id: 3,
      name: 'Emerald Stags',
      shortName: 'Emerald',
      colorHex: 0xFF66BB6A,
    ),
    AdventuringPartyDefinition(
      id: 4,
      name: 'Amber Shields',
      shortName: 'Amber',
      colorHex: 0xFFFFCA28,
    ),
  ];

  /// Looks up the crest definition for [partyId], or `null` for solo heroes.
  static AdventuringPartyDefinition? byId(int? partyId) {
    if (partyId == null || partyId < 1 || partyId > all.length) {
      return null;
    }
    return all[partyId - 1];
  }
}

class HeroEntity {
  /// Creates a hero entity.
  HeroEntity({
    required this.id,
    required this.name,
    required this.role,
    required this.aiRole,
    required this.trait,
    required this.level,
    required this.baseHp,
    required this.baseMp,
    required this.baseAtk,
    required this.baseDef,
    required this.moveSpeed,
    required this.attackRange,
    required this.kiteMinDistance,
    required this.attackInterval,
    required this.potionHpThreshold,
    required this.fleeHpThreshold,
    required this.maxPotions,
    required this.pocketGold,
    required Vector2 position,
    this.xp = 0,
    this.xpCurveBase = 100,
    this.xpCurveExponent = 1.65,
    this.potions = 0,
    this.equippedWeapon,
    this.equippedArmor,
    this.equippedCharm,
    this.partyId,
    this.state = HeroState.restAtInn,
    this.insideBuildingId,
    this.homeBuildingId,
    this.housingRecoveryBonus = 0.0,
    this.buildingVisitRemaining = 0.0,
    this.cozyBedsBonus = 0.0,
    this.barkCooldown = 4.0,
    this.statusText = 'Resting at Inn',
    this.pioneerStars = 0,
    this.lifetimeKills = 0,
    this.heirloomAtkBonus = 0,
    this.highestWeaponAtkThisRun = 0,
    this.rarity = HeroRarity.common,
    double? rarityStatMultiplier,
    double? rarityXpBonus,
    double? rarityRentBonus,
    this.heroicQuirkId,
    this.mythicId,
    this.weaponMasteryRank = 0,
    this.armorMasteryRank = 0,
    HeroClassId? classId,
  })  : position = position.clone(),
        velocity = Vector2.zero(),
        rarityStatMultiplier = rarityStatMultiplier ??
            HeroRarityCatalog.byRarity(rarity).statMultiplier,
        rarityXpBonus =
            rarityXpBonus ?? HeroRarityCatalog.byRarity(rarity).xpBonus,
        rarityRentBonus =
            rarityRentBonus ?? HeroRarityCatalog.byRarity(rarity).rentBonus,
        classId = classId ?? ClassEvolutionCatalog.starterForRole(role).id {
    _currentHp = maxHp.toDouble();
    _currentMp = maxMp.toDouble();
  }

  /// Convenience factory for a Level-[level] Squire used by tests & defaults.
  factory HeroEntity.createSquire({
    String id = 'test_squire',
    String name = 'Gerald the Bold',
    int level = 1,
    int pocketGold = 35,
    PersonalityTrait trait = PersonalityTrait.overconfident,
    Vector2? position,
  }) {
    return HeroEntity(
      id: id,
      name: name,
      role: HeroRole.squire,
      aiRole: CombatAiRole.frontlineVanguard,
      trait: trait,
      level: level,
      baseHp: 120,
      baseMp: 30,
      baseAtk: 12,
      baseDef: 5,
      moveSpeed: 85.0,
      attackRange: 48.0,
      kiteMinDistance: 0.0,
      attackInterval: 1.2,
      potionHpThreshold: 0.40,
      fleeHpThreshold: 0.20,
      maxPotions: 2,
      pocketGold: pocketGold,
      position: position ?? Vector2(672.0, 672.0),
    );
  }

  /// Convenience factory for a Level-[level] Apprentice used by tests & defaults.
  factory HeroEntity.createApprentice({
    String id = 'test_apprentice',
    String name = 'Pippa Sparkwhistle',
    int level = 1,
    int pocketGold = 35,
    PersonalityTrait trait = PersonalityTrait.dramaQueen,
    Vector2? position,
  }) {
    return HeroEntity(
      id: id,
      name: name,
      role: HeroRole.apprentice,
      aiRole: CombatAiRole.backlineStriker,
      trait: trait,
      level: level,
      baseHp: 75,
      baseMp: 60,
      baseAtk: 15,
      baseDef: 2,
      moveSpeed: 80.0,
      attackRange: 192.0,
      kiteMinDistance: 72.0,
      attackInterval: 1.4,
      potionHpThreshold: 0.50,
      fleeHpThreshold: 0.30,
      maxPotions: 2,
      pocketGold: pocketGold,
      position: position ?? Vector2(672.0, 672.0),
    );
  }

  /// Convenience factory for a Level-[level] Scout used by tests & defaults.
  factory HeroEntity.createScout({
    String id = 'test_scout',
    String name = 'Rowan Swiftarrow',
    int level = 1,
    int pocketGold = 35,
    PersonalityTrait trait = PersonalityTrait.pennyPincher,
    Vector2? position,
  }) {
    return HeroEntity(
      id: id,
      name: name,
      role: HeroRole.scout,
      aiRole: CombatAiRole.backlineStriker,
      trait: trait,
      level: level,
      baseHp: 90,
      baseMp: 40,
      baseAtk: 14,
      baseDef: 3,
      moveSpeed: 102.0,
      attackRange: 176.0,
      kiteMinDistance: 72.0,
      attackInterval: 1.05,
      potionHpThreshold: 0.45,
      fleeHpThreshold: 0.25,
      maxPotions: 2,
      pocketGold: pocketGold,
      position: position ?? Vector2(672.0, 672.0),
    );
  }

  /// Convenience factory for a Level-[level] Acolyte used by tests & defaults.
  factory HeroEntity.createAcolyte({
    String id = 'test_acolyte',
    String name = 'Clara Sunveil',
    int level = 1,
    int pocketGold = 35,
    PersonalityTrait trait = PersonalityTrait.foodie,
    Vector2? position,
  }) {
    return HeroEntity(
      id: id,
      name: name,
      role: HeroRole.acolyte,
      aiRole: CombatAiRole.backlineSupport,
      trait: trait,
      level: level,
      baseHp: 85,
      baseMp: 75,
      baseAtk: 10,
      baseDef: 3,
      moveSpeed: 84.0,
      attackRange: 156.0,
      kiteMinDistance: 64.0,
      attackInterval: 1.35,
      potionHpThreshold: 0.50,
      fleeHpThreshold: 0.30,
      maxPotions: 2,
      pocketGold: pocketGold,
      position: position ?? Vector2(672.0, 672.0),
    );
  }

  /// Unique hero identifier.
  final String id;

  /// Hero display name.
  final String name;

  /// Class archetype.
  final HeroRole role;

  /// Active Tier 1–3 class evolution identifier.
  HeroClassId classId;

  /// Player-assigned Tier-2/3 promotion goal saved toward via Promotion Crests.
  HeroClassId? careerGoalClassId;

  /// Tactical AI role (updates dynamically on class promotions like Spellblade).
  CombatAiRole aiRole;

  /// Active Set-Piece Dungeon ID while mustering or raiding inside a portal.
  String? activeDungeonId;

  /// Whether this hero is downed inside the current Set-Piece Dungeon room.
  bool isDungeonDowned = false;

  /// Cosmetic personality trait.
  final PersonalityTrait trait;

  /// Current hero level (1+).
  int level;

  /// Accumulated XP toward the next level.
  int xp;

  /// XP curve base multiplier.
  final int xpCurveBase;

  /// XP curve exponent.
  final double xpCurveExponent;

  /// Class base stats at Level 1.
  final int baseHp;
  final int baseMp;
  final int baseAtk;
  final int baseDef;
  final double moveSpeed;
  final double attackRange;
  final double kiteMinDistance;
  final double attackInterval;
  final double potionHpThreshold;
  final double fleeHpThreshold;
  final int maxPotions;

  /// Equipped permanent weapon, if any.
  ItemDefinition? equippedWeapon;

  /// Equipped permanent armor, if any.
  ItemDefinition? equippedArmor;

  /// Equipped permanent charm purchased at the Enchanter's Workshop, if any.
  ItemDefinition? equippedCharm;

    /// Optional player-assigned Adventuring Party ID (`1..4`, or `null` if solo).
  int? partyId;

  /// Accumulated seconds spent rallying at the town gate for squadmates.
  double partyRallyWaitSec = 0.0;

  /// Active Defense synergy fraction synced when near a living squadmate.
  double partySynergyDefBonus = 0.0;

  /// Potency bonus fraction synced from the Enchanter's Workshop (`Arcane Etching`).
  double charmPotencyBonus = 0.0;

  /// Temporary Max HP fraction bonus synced from an active Heroic Feast festival.
  double festivalMaxHpBonus = 0.0;

  /// Temporary Attack fraction bonus synced from an active Festival of Valor.
  double festivalAtkBonus = 0.0;

  /// Temporary Move/Attack Speed fraction bonus from an active Festival of Valor.
  double festivalSpeedBonus = 0.0;

  /// Effective charm ATK contribution including Enchanter's Workshop potency.
  int get effectiveCharmAtkBonus => equippedCharm != null
      ? (equippedCharm!.atkBonus * (1.0 + charmPotencyBonus)).round()
      : 0;

  /// Effective charm DEF contribution including Enchanter's Workshop potency.
  int get effectiveCharmDefBonus => equippedCharm != null
      ? (equippedCharm!.defBonus * (1.0 + charmPotencyBonus)).round()
      : 0;

  /// Effective charm Max HP contribution including Enchanter's Workshop potency.
  int get effectiveCharmHpBonus => equippedCharm != null
      ? (equippedCharm!.hpBonus * (1.0 + charmPotencyBonus)).round()
      : 0;

  /// Effective charm monster gold drop bonus including Enchanter potency.
  double get effectiveCharmGoldDropBonus => equippedCharm != null
      ? equippedCharm!.goldDropBonus * (1.0 + charmPotencyBonus)
      : 0.0;

  /// Current Minor Health Vial count in bag.
  int potions;

  /// Hero's private pocket gold balance (`>= 0`).
  int pocketGold;

  /// Gold earned during the current expedition outside town.
  int goldEarnedThisTrip = 0;

  /// Learned Guild Hall skill definitions.
  final List<SkillDefinition> learnedSkills = <SkillDefinition>[];

  /// Remaining cooldown seconds keyed by skill ID.
  final Map<String, double> skillCooldowns = <String, double>{};

  /// Logical world position.
  Vector2 position;

  /// Current movement velocity vector for visuals.
  Vector2 velocity;

  /// Current daily FSM state.
  HeroState state;

  /// Town-wide Cozy Beds fractional bonus applied to HP/MP & recovery speed.
  double cozyBedsBonus;

  /// Remaining basic-attack cooldown in seconds.
  double attackCooldown = 0.0;

  /// Remaining Aegis Aura buff duration in seconds.
  double aegisBuffRemaining = 0.0;

  /// Remaining Sanctuary Ward incoming damage reduction duration in seconds.
  double sanctuaryBuffRemaining = 0.0;

  /// Remaining Blessing of Haste duration in seconds.
  double hasteBuffRemaining = 0.0;

  /// Active haste multiplier from Blessing of Haste.
  double hasteMultiplier = 0.0;

  /// Remaining Cozy Bakery pastry buff duration in seconds.
  double pastryBuffRemaining = 0.0;

  /// Active speed/attack haste bonus from bakery pastries.
  double pastryHasteBonus = 0.0;

  /// Remaining Evasive Roll dodge/sprint burst duration in seconds.
  double evasiveBuffRemaining = 0.0;

  /// Remaining Frostfire slow debuff duration in seconds.
  double slowRemaining = 0.0;

  /// Active fractional slow applied to movement speed.
  double slowMultiplier = 0.0;

  /// Remaining hit-flash VFX timer in seconds.
  double hitFlashRemaining = 0.0;

  /// Remaining weapon slash animation timer in seconds.
  double attackSwingRemaining = 0.0;

  /// Remaining attack lunge tween timer in seconds.
  double attackLungeRemaining = 0.0;

  /// Remaining hit recoil shake timer in seconds.
  double hitRecoilRemaining = 0.0;

  /// Continuous seconds spent in the current kiting reposition burst.
  double kiteDurationSec = 0.0;

  /// Cooldown remaining before this hero considers kiting again.
  double kiteCooldownRemaining = 0.0;

  /// Normalized direction of the most recent attack or cast.
  Vector2 attackDirection = Vector2(1.0, 0.0);

  /// Remaining golden level-up outline pulse timer in seconds.
  double levelUpPulseRemaining = 0.0;

  /// Remaining doorway step-out emerge animation timer in seconds.
  double doorTransitionRemaining = 0.0;

  /// Remaining radiant fanfare pulse timer after purchasing a Class Promotion.
  double promotionPulseRemaining = 0.0;

  /// Temporary barrier shield HP absorbed before actual HP damage.
  double barrierShieldHp = 0.0;

  /// Remaining boss stun duration in seconds.
  double stunRemaining = 0.0;

  /// Remaining knockout recovery nap duration in seconds.
  double recoveryNapRemaining = 0.0;

  /// Total duration of the current recovery nap in seconds.
  double recoveryNapTotal = 0.0;

  /// Whether the hero owes the Hot Cocoa recovery fee upon Inn arrival.
  bool needsHotCocoaFee = false;

  /// Whether the hero is currently stowed inside the Inn Rescue Cart.
  bool isCarriedByCart = false;

  /// Building ID the hero is currently inside (`null` when outdoors).
  String? insideBuildingId;

  /// Residential Cottage or Manor building ID owned by this hero, if any.
  String? homeBuildingId;

  /// Recovery speed multiplier bonus granted by this hero's Cottage/Manor.
  double housingRecoveryBonus;

  /// Remaining time in seconds before the hero finishes using a building.
  double buildingVisitRemaining;

  /// Current hunted monster ID, if locked on.
  String? targetMonsterId;

  /// Current destination monster camp ID while patrolling.
  String? targetCampId;

  /// Internal sub-step index during [HeroState.shopTown] (0=apothecary, 1=smithy).
  int shopSubStep = 0;

  /// Remaining cooldown before the hero may emit another cosmetic bark.
  double barkCooldown;

  /// Short human-readable activity string for the inspection drawer.
  String statusText;

  /// Permanent Pioneer Caravan rank (`0..5` stars).
  int pioneerStars;

  /// In-game renown rarity tier persisted across Prestiges.
  final HeroRarity rarity;

  /// Multiplicative HP/MP/ATK/DEF bonus granted by [rarity].
  final double rarityStatMultiplier;

  /// Additive XP bonus fraction granted by [rarity].
  final double rarityXpBonus;

  /// Additive cottage/manor rent bonus fraction granted by [rarity].
  final double rarityRentBonus;

  /// Optional rolled Legendary Heroic Quirk or Mythic Signature Quirk ID.
  final String? heroicQuirkId;

  /// Optional handcrafted Mythic unique hero ID from [MythicHeroCatalog].
  final String? mythicId;

  /// Permanent Weapon Mastery rank (`0..5`) persisted on Pioneers (GDD §4.9).
  int weaponMasteryRank;

  /// Permanent Armor Mastery rank (`0..5`) persisted on Pioneers (GDD §4.9).
  int armorMasteryRank;

  /// Remaining duration of the *Gilded Fortune* gold drop buff (`+25%` gold).
  double gildedFortuneRemaining = 0.0;

  /// Whether *Gilded Fortune* is currently active on this hero.
  bool get hasGildedFortune => gildedFortuneRemaining > 0.0;

  /// Fractional bonus applied to the currently equipped weapon's ATK (`0.0..0.42`).
  double get weaponMasteryBonus =>
      GearMasteryCatalog.bonusForRank(weaponMasteryRank);

  /// Fractional bonus applied to the currently equipped armor's DEF (`0.0..0.42`).
  double get armorMasteryBonus =>
      GearMasteryCatalog.bonusForRank(armorMasteryRank);

  /// Effective weapon ATK contribution including Weapon Mastery (`0` when unequipped).
  int get effectiveWeaponAtkBonus => equippedWeapon != null
      ? (equippedWeapon!.atkBonus * (1.0 + weaponMasteryBonus)).round()
      : 0;

  /// Effective armor DEF contribution including Armor Mastery (`0` when unequipped).
  int get effectiveArmorDefBonus => equippedArmor != null
      ? (equippedArmor!.defBonus * (1.0 + armorMasteryBonus)).round()
      : 0;

  /// Resolved quirk definition for [heroicQuirkId], or `null` if none.
  HeroicQuirkDefinition? get heroicQuirk =>
      HeroicQuirkCatalog.byId(heroicQuirkId);

  /// Resolved Mythic unique definition for [mythicId], or `null` if not Mythic.
  MythicHeroDefinition? get mythicDef => MythicHeroCatalog.byId(mythicId);

  /// Whether this hero is a named Mythic unique legend.
  bool get isMythic => rarity == HeroRarity.mythic || mythicId != null;

  /// Additive sales tax multiplier granted by this hero's quirk.
  double get quirkSalesTaxBonusMult => heroicQuirk?.salesTaxBonusMult ?? 0.0;

  /// Additive damage bonus vs Elites & Dungeon/Apex bosses from quirk.
  double get quirkEliteBossDamageBonus =>
      heroicQuirk?.eliteBossDamageBonus ?? 0.0;

  /// Additive personal recovery speed bonus from quirk.
  double get quirkRecoverySpeedBonus => heroicQuirk?.recoverySpeedBonus ?? 0.0;

  /// Recovery speed aura granted to allies recovering at the Inn.
  double get quirkAllyInnRecoveryAura =>
      heroicQuirk?.allyInnRecoveryAura ?? 0.0;

  /// XP aura granted to nearby allies (`+5%` self XP when non-zero).
  double get quirkPackXpAuraBonus => heroicQuirk?.packXpAuraBonus ?? 0.0;

  /// Additive Cozy Bakery pastry haste & duration bonus from quirk.
  double get quirkPastryPotencyBonus => heroicQuirk?.pastryPotencyBonus ?? 0.0;

  /// Additive Defense multiplier from quirk.
  double get quirkDefBonus => heroicQuirk?.defBonus ?? 0.0;

  /// Combined monster gold drop multiplier bonus from class evolution, quirk,
  /// equipped charm, and active *Gilded Fortune* buff.
  double get effectiveGoldDropBonus =>
      bonusGoldMultiplier +
      (heroicQuirk?.goldDropBonus ?? 0.0) +
      effectiveCharmGoldDropBonus +
      (hasGildedFortune ? 0.25 : 0.0);

  /// Cumulative lifetime monsters slain across prestige runs.
  int lifetimeKills;

  /// Permanent Heirloom Enchantment weapon ATK bonus carried into this run.
  int heirloomAtkBonus;

  /// Highest equipped weapon ATK seen in the current Charter run.
  int highestWeaponAtkThisRun;

  /// Synced Royal Guild Skill Tree physical ATK bonus (`M1_WEAPON_DRILLS`).
  double skillTreePhysicalAtkBonus = 0.0;

  /// Synced Royal Guild Skill Tree magic & heal bonus (`A1_ARCANE_STUDIES`).
  double skillTreeMagicBonus = 0.0;

  /// Synced Royal Guild Skill Tree Max HP & Defense bonus (`M2_IRON_STANCE`).
  double skillTreeHpDefBonus = 0.0;

  /// Synced Royal Guild Skill Tree Move & Attack Speed bonus (`M2_SWIFT_STRIDE`).
  double skillTreeSpeedBonus = 0.0;

  /// Synced Town Relic attack multiplier bonus.
  double relicAtkBonus = 0.0;

  /// Synced Town Relic Max HP & Defense multiplier bonus.
  double relicHpDefBonus = 0.0;

  /// Synced Town Relic damage bonus vs Elites & Bosses.
  double relicBossDamageBonus = 0.0;

  /// Synced Royal Deeds Attack bonus (`global + class mastery`).
  double deedAtkBonus = 0.0;

  /// Synced Royal Deeds Max HP & Defense bonus.
  double deedHpDefBonus = 0.0;

  /// Synced Royal Deeds damage bonus vs Elites & Bosses.
  double deedBossDamageBonus = 0.0;

  /// Synced Skill Tree damage bonus vs Elites & Bosses.
  double skillTreeBossDamageBonus = 0.0;

  /// Synced Skill Tree additive critical strike chance bonus.
  double skillTreeCritChanceBonus = 0.0;

  /// Synced Skill Tree additive barrier shield potency bonus.
  double skillTreeShieldPotencyBonus = 0.0;

  /// Whether this hero is a veteran Pioneer Caravan migrant.
  bool get isPioneer => pioneerStars > 0;

  /// Baseline HP/ATK/DEF multiplier granted by [pioneerStars] (`+3%` per star).
  double get pioneerStatMultiplier => 1.0 + pioneerStars.clamp(0, 5) * 0.03;

  /// XP acquisition multiplier granted by [pioneerStars] (`+5%` per star).
  double get pioneerXpMultiplier => 1.0 + pioneerStars.clamp(0, 5) * 0.05;

  /// Bonus cottage rent tribute percentage (`+5%` per Pioneer Star).
  double get pioneerRentBonus => pioneerStars.clamp(0, 5) * 0.05;

  /// Combined XP multiplier from Pioneer Stars and Hero Rarity (GDD §11.6).
  double get effectiveXpMultiplier =>
      pioneerXpMultiplier * (1.0 + rarityXpBonus);

  /// Combined cottage/manor rent bonus fraction from Pioneer Stars, Rarity & Quirk.
  double get effectiveRentBonus =>
      pioneerRentBonus + rarityRentBonus + (heroicQuirk?.rentBonus ?? 0.0);

  double _currentHp = 0.0;
  double _currentMp = 0.0;

  /// Current HP (`>= 0`).
  double get currentHp => _currentHp;

  /// Sets current HP safely clamped to `[0, maxHp]`.
  set currentHp(double value) {
    _currentHp = value.clamp(0.0, maxHp.toDouble());
  }

  /// Current MP (`>= 0`).
  double get currentMp => _currentMp;

  /// Sets current MP safely clamped to `[0, maxMp]`.
  set currentMp(double value) {
    _currentMp = value.clamp(0.0, maxMp.toDouble());
  }

  /// Immutable evolution metadata for [classId].
  ClassEvolutionDefinition get classDef => ClassEvolutionCatalog.byId(classId);

  /// Current evolution tier (`1`, `2`, or `3`).
  int get classTier => classDef.tier;

  /// Display title of the hero's current evolved class (e.g. `Paladin`).
  String get classDisplayName => classDef.displayName;

  /// Additive crit bonus granted by the hero's current class evolution & Skill Tree.
  double get critChanceBonus => classDef.critChanceBonus + skillTreeCritChanceBonus;

  /// Bonus kill gold multiplier granted by Treasure Hunter / Shadow Assassin.
  double get bonusGoldMultiplier => classDef.bonusGoldMultiplier;

  /// Effective combat attack reach (incorporates Melee evolved branches).
  double get effectiveAttackRange =>
      classDef.attackRangeOverridePx ?? attackRange;

  /// Effective kiting standoff distance (`0.0` for Melee evolved branches).
  double get effectiveKiteMinDistance =>
      classDef.kiteMinDistanceOverridePx ?? kiteMinDistance;

  /// Effective maximum HP including level growth, armor, class tier, Cozy Beds,
  /// Pioneer Stars, and Skill Tree bonuses.
  int get maxHp {
    final int perLevel = switch (role) {
      HeroRole.squire => 14,
      HeroRole.scout => 11,
      HeroRole.acolyte => 10,
      HeroRole.apprentice => 9,
    };
    final int raw = baseHp +
        (level - 1) * perLevel +
        (equippedArmor?.hpBonus ?? 0) +
        effectiveCharmHpBonus;
    return math.max(
      1,
      (raw *
              classDef.hpMult *
              (1.0 + cozyBedsBonus) *
              pioneerStatMultiplier *
              rarityStatMultiplier *
              (1.0 +
                  skillTreeHpDefBonus +
                  relicHpDefBonus +
                  deedHpDefBonus +
                  festivalMaxHpBonus))
          .round(),
    );
  }

  /// Effective maximum MP including level growth, armor, class tier, Rarity & Cozy Beds.
  int get maxMp {
    final int perLevel = switch (role) {
      HeroRole.squire => 3,
      HeroRole.scout => 4,
      HeroRole.acolyte => 6,
      HeroRole.apprentice => 6,
    };
    final int raw = baseMp + (level - 1) * perLevel + (equippedArmor?.mpBonus ?? 0);
    return math.max(
      1,
      (raw * classDef.mpMult * (1.0 + cozyBedsBonus) * rarityStatMultiplier)
          .round(),
    );
  }

  /// Effective attack power including level growth, weapon, Heirloom charm,
  /// class evolution, Pioneer Stars, Rarity, and Skill Tree bonuses.
  int get effectiveAtk {
    final int perLevel = switch (role) {
      HeroRole.squire => 2,
      HeroRole.acolyte => 2,
      HeroRole.scout => 3,
      HeroRole.apprentice => 3,
    };
    final int raw = baseAtk +
        (level - 1) * perLevel +
        effectiveWeaponAtkBonus +
        effectiveCharmAtkBonus +
        heirloomAtkBonus;
    final double treeAtkBonus =
        (role == HeroRole.squire || role == HeroRole.scout)
            ? skillTreePhysicalAtkBonus
            : skillTreeMagicBonus;
    return math.max(
      1,
      (raw *
              classDef.atkMult *
              pioneerStatMultiplier *
              rarityStatMultiplier *
              (1.0 +
                  treeAtkBonus +
                  relicAtkBonus +
                  deedAtkBonus +
                  festivalAtkBonus))
          .round(),
    );
  }

  /// Effective defense including level growth, armor, class evolution,
  /// Pioneer Stars, Rarity, Quirk, and Skill Tree bonuses.
  int get effectiveDef {
    final int raw =
        baseDef + (level - 1) + effectiveArmorDefBonus + effectiveCharmDefBonus;
    return math.max(
      0,
      (raw *
              classDef.defMult *
              pioneerStatMultiplier *
              rarityStatMultiplier *
              (1.0 + quirkDefBonus + partySynergyDefBonus) *
              (1.0 + skillTreeHpDefBonus + relicHpDefBonus + deedHpDefBonus))
          .round(),
    );
  }

  /// Effective movement speed accounting for class tier, haste, pastry, evasive roll,
  /// Skill Tree speed, & slow.
  double get effectiveMoveSpeed {
    double mult =
        classDef.moveSpeedMult + skillTreeSpeedBonus + festivalSpeedBonus;
    if (hasteBuffRemaining > 0.0) {
      mult += hasteMultiplier;
    }
    if (pastryBuffRemaining > 0.0) {
      mult += pastryHasteBonus;
    }
    if (evasiveBuffRemaining > 0.0) {
      mult += 0.25;
    }
    if (slowRemaining > 0.0) {
      mult *= (1.0 - slowMultiplier).clamp(0.2, 1.0);
    }
    return moveSpeed * mult.clamp(0.25, 2.8);
  }

  /// Effective attack cooldown interval accounting for class tier, haste, pastry,
  /// and Skill Tree speed buffs.
  double get effectiveAttackInterval {
    double speedMult = 1.0 + skillTreeSpeedBonus + festivalSpeedBonus;
    if (hasteBuffRemaining > 0.0) {
      speedMult += hasteMultiplier;
    }
    if (pastryBuffRemaining > 0.0) {
      speedMult += pastryHasteBonus;
    }
    return ((attackInterval * classDef.attackIntervalMult) / speedMult)
        .clamp(0.25, 5.0);
  }

  /// HP ratio in `[0.0, 1.0]`.
  double get hpRatio => maxHp > 0 ? (_currentHp / maxHp).clamp(0.0, 1.0) : 0.0;

  /// Whether this hero is currently knocked out.
  bool get isKnockedOut => state == HeroState.knockedOut;

  /// Whether this hero is currently inside a town building.
  bool get isInsideBuilding => insideBuildingId != null;

  /// Whether this hero is actively fighting inside a Set-Piece Dungeon.
  bool get isInDungeon => state == HeroState.dungeonCombat;

  /// Whether this hero is currently stunned.
  bool get isStunned => stunRemaining > 0.0;

  /// Whether this hero holds an active Barrier Shield.
  bool get hasBarrierShield => barrierShieldHp > 0.5;

  /// Whether Aegis Aura buff is currently active.
  bool get hasAegisAura => aegisBuffRemaining > 0.0;

  /// Whether Sanctuary Ward buff is currently active.
  bool get hasSanctuaryWard => sanctuaryBuffRemaining > 0.0;

  /// Whether Blessing of Haste is currently active.
  bool get hasHasteBuff => hasteBuffRemaining > 0.0;

  /// Whether Cozy Bakery pastry buff is currently active.
  bool get hasPastryBuff => pastryBuffRemaining > 0.0;

  /// Whether Evasive Roll dodge buff is currently active.
  bool get hasEvasiveBuff => evasiveBuffRemaining > 0.0;

  /// Whether Frostfire slow debuff is currently active.
  bool get isSlowed => slowRemaining > 0.0;

  /// Applies a temporary movement slow to this hero.
  void applySlow(double multiplier, double durationSec) {
    slowMultiplier = multiplier.clamp(0.0, 0.8);
    slowRemaining = math.max(slowRemaining, durationSec);
  }

  /// XP required to advance from [level] to `level + 1`.
  int get xpToNextLevel {
    final num raw = xpCurveBase * math.pow(level, xpCurveExponent);
    return math.max(1, raw.round());
  }

  /// Teaches [skill] if not already known.
  void learnSkill(SkillDefinition skill) {
    if (!hasSkill(skill.id)) {
      learnedSkills.add(skill);
      skillCooldowns[skill.id] = 0.0;
    }
  }

  /// Returns `true` if this hero has learned [skillId].
  bool hasSkill(String skillId) {
    return learnedSkills.any((SkillDefinition s) => s.id == skillId);
  }

  /// Returns `true` if [skillId] is learned and off cooldown.
  bool isSkillReady(String skillId) {
    return hasSkill(skillId) && (skillCooldowns[skillId] ?? 0.0) <= 0.0;
  }

  /// Applies [amount] damage, absorbs with Barrier Shield first, triggers hit
  /// flash, and marks knockout/dungeon-downed if HP drops to `0`.
  void applyDamage(double amount) {
    if (state == HeroState.knockedOut || isDungeonDowned || amount <= 0.0) {
      return;
    }
    double remainingDamage = amount;
    if (barrierShieldHp > 0.0) {
      final double absorbed = math.min(barrierShieldHp, remainingDamage);
      barrierShieldHp -= absorbed;
      remainingDamage -= absorbed;
    }
    if (remainingDamage > 0.0) {
      _currentHp = math.max(0.0, _currentHp - remainingDamage);
    }
    hitFlashRemaining = 0.08;
    hitRecoilRemaining = 0.14;
    if (_currentHp <= 0.0) {
      _currentHp = 0.0;
      barrierShieldHp = 0.0;
      stunRemaining = 0.0;
      aegisBuffRemaining = 0.0;
      sanctuaryBuffRemaining = 0.0;
      hasteBuffRemaining = 0.0;
      hasteMultiplier = 0.0;
      evasiveBuffRemaining = 0.0;
      slowRemaining = 0.0;
      slowMultiplier = 0.0;
      targetMonsterId = null;
      velocity = Vector2.zero();
      if (state == HeroState.dungeonCombat) {
        isDungeonDowned = true;
        statusText = 'Downed in dungeon — awaiting Cleric';
      } else {
        state = HeroState.knockedOut;
        activeDungeonId = null;
        insideBuildingId = null;
        buildingVisitRemaining = 0.0;
        statusText = 'Knocked out — awaiting Rescue Cart';
      }
    }
  }

  /// Restores [amount] HP up to [maxHp].
  void heal(double amount) {
    if (amount <= 0.0) {
      return;
    }
    _currentHp = math.min(maxHp.toDouble(), _currentHp + amount);
  }

  /// Grants [amount] XP and processes any resulting level-ups.
  /// Returns `true` if the hero gained at least one level.
  bool grantXp(int amount) {
    if (amount <= 0) {
      return false;
    }
    xp += amount;
    bool leveledUp = false;
    while (xp >= xpToNextLevel) {
      xp -= xpToNextLevel;
      level += 1;
      _currentHp = maxHp.toDouble();
      _currentMp = maxMp.toDouble();
      levelUpPulseRemaining = 1.2;
      leveledUp = true;
    }
    return leveledUp;
  }

  /// Advances per-frame timers on the hero entity.
  void tickTimers(double dt) {
    if (attackCooldown > 0.0) {
      attackCooldown = math.max(0.0, attackCooldown - dt);
    }
    if (aegisBuffRemaining > 0.0) {
      aegisBuffRemaining = math.max(0.0, aegisBuffRemaining - dt);
    }
    if (sanctuaryBuffRemaining > 0.0) {
      sanctuaryBuffRemaining = math.max(0.0, sanctuaryBuffRemaining - dt);
    }
    if (hasteBuffRemaining > 0.0) {
      hasteBuffRemaining = math.max(0.0, hasteBuffRemaining - dt);
      if (hasteBuffRemaining <= 0.0) {
        hasteMultiplier = 0.0;
      }
    }
    if (pastryBuffRemaining > 0.0) {
      pastryBuffRemaining = math.max(0.0, pastryBuffRemaining - dt);
      if (pastryBuffRemaining <= 0.0) {
        pastryHasteBonus = 0.0;
      }
    }
    if (evasiveBuffRemaining > 0.0) {
      evasiveBuffRemaining = math.max(0.0, evasiveBuffRemaining - dt);
    }
    if (gildedFortuneRemaining > 0.0) {
      gildedFortuneRemaining = math.max(0.0, gildedFortuneRemaining - dt);
    }
    if (slowRemaining > 0.0) {
      slowRemaining = math.max(0.0, slowRemaining - dt);
      if (slowRemaining <= 0.0) {
        slowMultiplier = 0.0;
      }
    }
    if (hitFlashRemaining > 0.0) {
      hitFlashRemaining = math.max(0.0, hitFlashRemaining - dt);
    }
    if (hitRecoilRemaining > 0.0) {
      hitRecoilRemaining = math.max(0.0, hitRecoilRemaining - dt);
    }
    if (attackSwingRemaining > 0.0) {
      attackSwingRemaining = math.max(0.0, attackSwingRemaining - dt);
    }
    if (attackLungeRemaining > 0.0) {
      attackLungeRemaining = math.max(0.0, attackLungeRemaining - dt);
    }
    if (levelUpPulseRemaining > 0.0) {
      levelUpPulseRemaining = math.max(0.0, levelUpPulseRemaining - dt);
    }
    if (doorTransitionRemaining > 0.0) {
      doorTransitionRemaining = math.max(0.0, doorTransitionRemaining - dt);
    }
    if (promotionPulseRemaining > 0.0) {
      promotionPulseRemaining = math.max(0.0, promotionPulseRemaining - dt);
    }
    if (stunRemaining > 0.0) {
      stunRemaining = math.max(0.0, stunRemaining - dt);
    }
    if (buildingVisitRemaining > 0.0) {
      buildingVisitRemaining = math.max(0.0, buildingVisitRemaining - dt);
    }
    if (barkCooldown > 0.0) {
      barkCooldown = math.max(0.0, barkCooldown - dt);
    }
    if (kiteCooldownRemaining > 0.0) {
      kiteCooldownRemaining = math.max(0.0, kiteCooldownRemaining - dt);
    }
    for (final String key in skillCooldowns.keys.toList()) {
      final double current = skillCooldowns[key] ?? 0.0;
      if (current > 0.0) {
        skillCooldowns[key] = math.max(0.0, current - dt);
      }
    }
  }
}

/// Runtime simulation state for an active Perimeter Wilds monster.
class MonsterEntity {
  /// Creates a monster entity.
  MonsterEntity({
    required this.id,
    required this.archetypeId,
    required this.campId,
    required this.name,
    required this.level,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.moveSpeed,
    required this.attackInterval,
    required this.xpReward,
    required this.goldDrop,
    required Vector2 position,
    Vector2? homePosition,
    this.ring = 1,
    this.visualScale = 1.0,
    this.isElite = false,
    this.signatureSkillId,
    this.signatureCooldownSec = 8.0,
    this.bossShardDropChance = 0.0,
    this.bossShardDropCount = 1,
    this.isGoldenSighting = false,
    this.escapeTimerRemaining = 0.0,
    this.escapeTimerTotal = 0.0,
    this.starlightPolishReward = 0,
    this.attackRangePx = 46.0,
    this.isSiegeBoss = false,
    this.isSiegeUnit = false,
    this.siegeRank = 0,
  })  : position = position.clone(),
        homePosition = (homePosition ?? position).clone(),
        _currentHp = maxHp.toDouble(),
        signatureCooldown = signatureCooldownSec * 0.4;

  /// Convenience factory for a Forest Slime.
  factory MonsterEntity.createForestSlime({
    String id = 'slime_1',
    String campId = 'camp_slimes_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'forest_slime',
      campId: campId,
      name: 'Forest Slime',
      level: 1,
      maxHp: 45,
      atk: 6,
      def: 1,
      moveSpeed: 40.0,
      attackInterval: 1.2,
      xpReward: 18,
      goldDrop: 10,
      position: position ?? Vector2(650.0, 1250.0),
    );
  }

  /// Convenience factory for a Thorn Goblin.
  factory MonsterEntity.createThornGoblin({
    String id = 'goblin_1',
    String campId = 'camp_goblins_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'thorn_goblin',
      campId: campId,
      name: 'Thorn Goblin',
      level: 3,
      maxHp: 65,
      atk: 10,
      def: 2,
      moveSpeed: 55.0,
      attackInterval: 1.5,
      xpReward: 32,
      goldDrop: 18,
      position: position ?? Vector2(950.0, 1250.0),
    );
  }

  /// Convenience factory for a Wild Timber Wolf.
  factory MonsterEntity.createTimberWolf({
    String id = 'wolf_1',
    String campId = 'camp_wolves_nw',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'timber_wolf',
      campId: campId,
      name: 'Wild Timber Wolf',
      level: 5,
      maxHp: 110,
      atk: 16,
      def: 4,
      moveSpeed: 75.0,
      attackInterval: 1.0,
      xpReward: 55,
      goldDrop: 28,
      position: position ?? Vector2(300.0, 300.0),
    );
  }

  /// Convenience factory for a Ring 2 Moss Golem.
  factory MonsterEntity.createMossGolem({
    String id = 'moss_golem_1',
    String campId = 'camp_golem_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'moss_golem',
      campId: campId,
      name: 'Moss Golem',
      level: 8,
      maxHp: 260,
      atk: 24,
      def: 12,
      moveSpeed: 38.0,
      attackInterval: 1.7,
      xpReward: 110,
      goldDrop: 52,
      ring: 2,
      visualScale: 1.15,
      signatureSkillId: 'ground_slam',
      signatureCooldownSec: 8.5,
      bossShardDropChance: 0.08,
      position: position ?? Vector2(200.0, 200.0),
    );
  }

  /// Convenience factory for a Ring 2 Mire Lurker Shaman.
  factory MonsterEntity.createMireLurkerShaman({
    String id = 'mire_shaman_1',
    String campId = 'camp_shaman_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'mire_lurker_shaman',
      campId: campId,
      name: 'Mire Lurker Shaman',
      level: 10,
      maxHp: 190,
      atk: 28,
      def: 6,
      moveSpeed: 54.0,
      attackInterval: 1.5,
      xpReward: 135,
      goldDrop: 65,
      ring: 2,
      signatureSkillId: 'murky_mend',
      signatureCooldownSec: 7.5,
      bossShardDropChance: 0.10,
      position: position ?? Vector2(200.0, 200.0),
    );
  }

  /// Convenience factory for a Ring 2 Elite Deep Swamp Hydra (1.35x scale).
  factory MonsterEntity.createDeepSwampHydra({
    String id = 'deep_swamp_hydra_1',
    String campId = 'camp_hydra_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'deep_swamp_hydra',
      campId: campId,
      name: 'Deep Swamp Hydra',
      level: 14,
      maxHp: 680,
      atk: 42,
      def: 15,
      moveSpeed: 50.0,
      attackInterval: 1.4,
      xpReward: 290,
      goldDrop: 140,
      ring: 2,
      visualScale: 1.35,
      isElite: true,
      signatureSkillId: 'triple_snap',
      signatureCooldownSec: 7.0,
      bossShardDropChance: 0.45,
      bossShardDropCount: 1,
      position: position ?? Vector2(200.0, 200.0),
    );
  }

  /// Convenience factory for a Ring 3 Briar Dreadknight.
  factory MonsterEntity.createBriarDreadknight({
    String id = 'briar_dreadknight_1',
    String campId = 'camp_dreadknight_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'briar_dreadknight',
      campId: campId,
      name: 'Briar Dreadknight',
      level: 18,
      maxHp: 950,
      atk: 58,
      def: 26,
      moveSpeed: 62.0,
      attackInterval: 1.3,
      xpReward: 420,
      goldDrop: 210,
      ring: 3,
      visualScale: 1.2,
      signatureSkillId: 'thorny_bulwark',
      signatureCooldownSec: 9.0,
      bossShardDropChance: 0.25,
      position: position ?? Vector2(200.0, 200.0),
    );
  }

  /// Convenience factory for a Ring 3 Elite Glacial Wyrm (1.4x scale).
  factory MonsterEntity.createGlacialWyrm({
    String id = 'glacial_wyrm_1',
    String campId = 'camp_wyrm_1',
    Vector2? position,
  }) {
    return MonsterEntity(
      id: id,
      archetypeId: 'glacial_wyrm',
      campId: campId,
      name: 'Glacial Wyrm',
      level: 22,
      maxHp: 1850,
      atk: 82,
      def: 30,
      moveSpeed: 66.0,
      attackInterval: 1.5,
      xpReward: 780,
      goldDrop: 380,
      ring: 3,
      visualScale: 1.4,
      isElite: true,
      signatureSkillId: 'frostfire_breath',
      signatureCooldownSec: 8.0,
      bossShardDropChance: 1.0,
      bossShardDropCount: 2,
      position: position ?? Vector2(200.0, 200.0),
    );
  }

  /// Unique monster instance ID.
  final String id;

  /// Monster archetype ID (`forest_slime`, `thorn_goblin`, `timber_wolf`).
  final String archetypeId;

  /// Parent camp ID.
  final String campId;

  /// Monster display name.
  final String name;

  /// Monster level.
  final int level;

  /// Maximum HP.
  final int maxHp;

  /// Attack rating.
  final int atk;

  /// Defense rating.
  final int def;

  /// Base movement speed in logical pixels per second.
  final double moveSpeed;

  /// Attack interval in seconds.
  final double attackInterval;

  /// XP awarded to the slaying hero.
  final int xpReward;

  /// Base pocket gold dropped to the slaying hero.
  final int goldDrop;

  /// Perimeter Wilds ring index (`1..3`).
  final int ring;

  /// Visual render scale (`1.35`–`1.4` for Elites).
  final double visualScale;

  /// Whether this monster is an Elite specimen.
  final bool isElite;

  /// Optional signature skill identifier triggered in combat.
  final String? signatureSkillId;

  /// Base cooldown in seconds for the signature skill.
  final double signatureCooldownSec;

  /// Probability (`0.0..1.0`) of dropping Boss Shards on defeat.
  final double bossShardDropChance;

  /// Number of Boss Shards awarded when the drop rolls true.
  final int bossShardDropCount;

  /// Whether this entity is a timed Golden Wilds rare sighting (GDD §7.1).
  final bool isGoldenSighting;

  /// Seconds remaining before a Golden Wilds sighting escapes.
  double escapeTimerRemaining;

  /// Full escape countdown duration of a Golden Wilds sighting.
  final double escapeTimerTotal;

  /// Account-persistent Starlight Polish awarded on defeat.
  final int starlightPolishReward;

  /// Effective basic attack range in logical pixels (`46.0` for melee).
  final double attackRangePx;

  /// Whether this monster is the primary boss of an active Frontier Siege.
  final bool isSiegeBoss;

  /// Whether this monster belongs to a Frontier Siege wave (boss or escort).
  final bool isSiegeUnit;

  /// Escalating Frontier Siege rank (`0` for non-siege monsters).
  final int siegeRank;

  /// Current world position.
  Vector2 position;

  /// Camp anchor position used for de-aggro leash returns.
  final Vector2 homePosition;

  /// Remaining attack cooldown in seconds.
  double attackCooldown = 0.0;

  /// Remaining signature skill cooldown in seconds.
  double signatureCooldown;

  /// Remaining Frost Nova slow duration in seconds.
  double slowRemaining = 0.0;

  /// Fractional movement speed slow (`0.6` = 60% slower).
  double slowMultiplier = 0.0;

  /// Remaining Scout Marked Target debuff duration in seconds.
  double markedRemaining = 0.0;

  /// Extra damage multiplier applied while marked.
  double markedDamageAmp = 0.0;

  /// Remaining Briar Dreadknight Thorny Bulwark duration in seconds.
  double thornsRemaining = 0.0;

  /// Fraction of incoming damage reflected while Thorny Bulwark is active.
  double thornsReflectRatio = 0.0;

  /// Remaining white hit-flash timer in seconds.
  double hitFlashRemaining = 0.0;

  /// Remaining attack lunge tween timer in seconds.
  double attackLungeRemaining = 0.0;

  /// Remaining hit recoil shake timer in seconds.
  double hitRecoilRemaining = 0.0;

  /// Continuous seconds spent in the current kiting reposition burst.
  double kiteDurationSec = 0.0;

  /// Cooldown remaining before this hero considers kiting again.
  double kiteCooldownRemaining = 0.0;

  /// Normalized facing/attack direction vector.
  Vector2 attackDirection = Vector2(-1.0, 0.0);

  /// Whether the player placed a Priority Bounty Flag on this monster.
  bool hasBountyFlag = false;

  /// Stacking void aura counter for Abyssal Sanctum Warden / Apex alternation.
  int voidAuraStacks = 0;

  /// Whether a multi-phase Apex Sovereign boss has triggered `<25% HP` Enrage.
  bool hasEnraged = false;

  /// Currently targeted hero ID, or `null` when idle at camp.
  String? targetHeroId;

  double _currentHp;

  /// Current HP (`>= 0`).
  double get currentHp => _currentHp;

  /// Sets current HP safely clamped to `[0, maxHp]`.
  set currentHp(double value) {
    _currentHp = value.clamp(0.0, maxHp.toDouble());
  }

  /// Whether the monster is still alive.
  bool get isAlive => _currentHp > 0.0;

  /// Whether Frost Nova ice slow is currently active.
  bool get isSlowed => slowRemaining > 0.0;

  /// Whether Scout Marked Target damage amplification is active.
  bool get isMarked => markedRemaining > 0.0;

  /// Whether Briar Dreadknight Thorny Bulwark reflection is active.
  bool get hasThorns => thornsRemaining > 0.0;

  /// Effective movement speed accounting for Frost Nova slow.
  double get effectiveMoveSpeed {
    if (!isSlowed) {
      return moveSpeed;
    }
    final double factor = (1.0 - slowMultiplier).clamp(0.1, 1.0);
    return moveSpeed * factor;
  }

  /// Restores [amount] HP up to [maxHp].
  void heal(double amount) {
    if (!isAlive || amount <= 0.0) {
      return;
    }
    _currentHp = math.min(maxHp.toDouble(), _currentHp + amount);
  }

  /// Applies [amount] damage and triggers an 80ms hit flash.
  void applyDamage(double amount) {
    if (!isAlive || amount <= 0.0) {
      return;
    }
    _currentHp = math.max(0.0, _currentHp - amount);
    hitFlashRemaining = 0.08;
    hitRecoilRemaining = 0.14;
    if (!isAlive) {
      targetHeroId = null;
    }
  }

  /// Applies a movement speed slow debuff.
  void applySlow(double multiplier, double durationSec) {
    slowMultiplier = multiplier.clamp(0.0, 0.9);
    slowRemaining = math.max(slowRemaining, durationSec);
  }

  /// Applies Scout Marked Target vulnerability.
  void applyMarked(double damageAmp, double durationSec) {
    markedDamageAmp = math.max(markedDamageAmp, damageAmp.clamp(0.0, 1.0));
    markedRemaining = math.max(markedRemaining, durationSec);
  }

  /// Activates Thorny Bulwark damage reflection shield.
  void applyThorns(double reflectRatio, double durationSec) {
    thornsReflectRatio = math.max(thornsReflectRatio, reflectRatio.clamp(0.0, 0.75));
    thornsRemaining = math.max(thornsRemaining, durationSec);
  }

  /// Clears aggro lock immediately (e.g., when target hero is knocked out).
  void clearAggro() {
    targetHeroId = null;
  }

  /// Advances per-frame timers on the monster.
  void tickTimers(double dt) {
    if (attackCooldown > 0.0) {
      attackCooldown = math.max(0.0, attackCooldown - dt);
    }
    if (signatureCooldown > 0.0) {
      signatureCooldown = math.max(0.0, signatureCooldown - dt);
    }
    if (slowRemaining > 0.0) {
      slowRemaining = math.max(0.0, slowRemaining - dt);
      if (slowRemaining <= 0.0) {
        slowMultiplier = 0.0;
      }
    }
    if (markedRemaining > 0.0) {
      markedRemaining = math.max(0.0, markedRemaining - dt);
      if (markedRemaining <= 0.0) {
        markedDamageAmp = 0.0;
      }
    }
    if (thornsRemaining > 0.0) {
      thornsRemaining = math.max(0.0, thornsRemaining - dt);
      if (thornsRemaining <= 0.0) {
        thornsReflectRatio = 0.0;
      }
    }
    if (hitFlashRemaining > 0.0) {
      hitFlashRemaining = math.max(0.0, hitFlashRemaining - dt);
    }
    if (hitRecoilRemaining > 0.0) {
      hitRecoilRemaining = math.max(0.0, hitRecoilRemaining - dt);
    }
    if (attackLungeRemaining > 0.0) {
      attackLungeRemaining = math.max(0.0, attackLungeRemaining - dt);
    }
  }
}

/// Runtime state for a Perimeter Wilds monster camp.
class MonsterCamp {
  /// Creates a monster camp.
  MonsterCamp({
    required this.id,
    required this.monsterId,
    required Vector2 position,
    required this.spawnCount,
    required this.respawnDelaySec,
    this.ring = 1,
    this.requiredCharterStar = 1,
    this.isUnlocked = true,
  }) : position = position.clone();

  /// Unique camp identifier.
  final String id;

  /// Archetype ID spawned at this camp.
  final String monsterId;

  /// Logical center of the camp.
  final Vector2 position;

  /// Target living monster count per wave.
  final int spawnCount;

  /// Seconds to wait after the camp is cleared before respawning.
  final double respawnDelaySec;

  /// Perimeter Wilds ring index (`1..3`).
  final int ring;

  /// Minimum Town Charter Star rank required to unlock this camp.
  final int requiredCharterStar;

  /// Whether this camp is currently unlocked and spawning.
  bool isUnlocked;

  /// Current countdown timer until the next respawn.
  double respawnTimer = 0.0;
}

/// Runtime state for the invulnerable Inn Rescue Cart.
class RescueCartEntity {
  /// Creates the Inn Rescue Cart at [innPosition].
  RescueCartEntity({
    required Vector2 innPosition,
    this.speed = 180.0,
  }) : position = innPosition.clone();

  /// Current cart state.
  RescueCartState state = RescueCartState.idleAtInn;

  /// Logical world position of the cart.
  Vector2 position;

  /// Downed hero ID currently being retrieved or carried.
  String? targetHeroId;

  /// Travel speed in logical pixels per second.
  final double speed;

  /// FIFO queue of downed hero IDs awaiting pickup.
  final List<String> queue = <String>[];
}

/// Immutable simulation event consumed by the Flame VFX layer.
class SimulationEvent {
  /// Creates a simulation event.
  const SimulationEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.value = 0,
    this.text = '',
    this.entityId,
    this.radius = 0.0,
  });

  /// Event category.
  final SimulationEventType type;

  /// World coordinates where the effect originates.
  final Vector2 position;

  /// Optional destination or impact coordinates for targeted attacks/spells.
  final Vector2? targetPosition;

  /// Numeric magnitude (e.g. damage, gold, level).
  final int value;

  /// Optional text payload (e.g. speech bark line or `"LEVEL UP!"`).
  final String text;

  /// Optional related entity identifier.
  final String? entityId;

  /// Optional AoE radius for spell VFX.
  final double radius;
}
