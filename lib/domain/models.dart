import 'dart:math' as math;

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

/// Starter hero class archetype.
enum HeroRole {
  squire,
  apprentice,
}

/// Combat tactical role derived from hero class.
enum CombatAiRole {
  frontlineVanguard,
  backlineStriker,
}

/// Deterministic daily finite-state-machine states for autonomous heroes.
enum HeroState {
  restAtInn,
  shopTown,
  trainGuild,
  patrolHunt,
  returnTown,
  knockedOut,
}

/// Cosmetic hero personality traits driving floating speech barks.
enum PersonalityTrait {
  pennyPincher,
  dramaQueen,
  overconfident,
  foodie,
}

/// Item category in the town shop catalog.
enum ItemType {
  consumable,
  weapon,
  armor,
}

/// Action chosen by [CombatSystem] for a hero on a given tick.
enum CombatActionType {
  idle,
  moveToTarget,
  basicAttack,
  kiteBackward,
  castSkill,
  drinkPotion,
  flee,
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
  monsterSlimeSlam,
  monsterGoblinBash,
  monsterWolfClaw,
  coinPop,
  levelUp,
  fireballCast,
  frostNovaCast,
  aegisCast,
  potionDrink,
  speechBark,
  bountyClaimed,
  townPurchase,
  buildingUpgraded,
  skillResearched,
  heroKnockedOut,
  heroRecovered,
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
    this.healAmount = 0,
    this.atkBonus = 0,
    this.hpBonus = 0,
    this.defBonus = 0,
    this.mpBonus = 0,
  });

  /// Unique item identifier.
  final String id;

  /// Human-readable item name.
  final String name;

  /// Item category (consumable, weapon, or armor).
  final ItemType type;

  /// Building ID that stocks this item.
  final String buildingId;

  /// Required hero role, or `null` if usable by any class.
  final HeroRole? classReq;

  /// Minimum hero level required to buy and equip/use.
  final int minLevel;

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

  /// Comparative power score used when choosing gear upgrades.
  int get powerScore => atkBonus * 3 + hpBonus ~/ 5 + defBonus * 4 + mpBonus ~/ 4;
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

  /// All v0.1 skills in catalog order.
  static const List<SkillDefinition> all = <SkillDefinition>[
    aegisAura,
    fireball,
    frostNova,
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
    this.guildClass,
    this.upgradeLevel = 0,
  });

  /// Building identifier (e.g., `inn_cozy_tavern`).
  final String id;

  /// Human-readable building name.
  final String name;

  /// Footprint width in 64px tiles.
  final int footprintWidthTiles;

  /// Footprint height in 64px tiles.
  final int footprintHeightTiles;

  /// Center position in logical world units.
  final Vector2 position;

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

  /// Gold cost to purchase the next upgrade tier.
  int get nextUpgradeCost {
    final num raw =
        upgradeBaseCost * math.pow(upgradeCostMultiplier, upgradeLevel);
    return math.max(1, raw.round());
  }

  /// Cumulative fractional bonus provided by this building's micro-upgrade.
  double get totalBonus => upgradeLevel * upgradeBonusPerLevel;

  /// Cumulative bonus expected after one more upgrade.
  double get nextBonus => (upgradeLevel + 1) * upgradeBonusPerLevel;
}

/// Runtime simulation state for an autonomous hero.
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
    this.state = HeroState.restAtInn,
    this.insideBuildingId,
    this.buildingVisitRemaining = 0.0,
    this.cozyBedsBonus = 0.0,
    this.barkCooldown = 4.0,
    this.statusText = 'Resting at Inn',
  })  : position = position.clone(),
        velocity = Vector2.zero() {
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

  /// Unique hero identifier.
  final String id;

  /// Hero display name.
  final String name;

  /// Class archetype.
  final HeroRole role;

  /// Tactical AI role.
  final CombatAiRole aiRole;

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

  /// Remaining hit-flash VFX timer in seconds.
  double hitFlashRemaining = 0.0;

  /// Remaining weapon slash animation timer in seconds.
  double attackSwingRemaining = 0.0;

  /// Remaining attack lunge tween timer in seconds.
  double attackLungeRemaining = 0.0;

  /// Remaining hit recoil shake timer in seconds.
  double hitRecoilRemaining = 0.0;

  /// Normalized direction of the most recent attack or cast.
  Vector2 attackDirection = Vector2(1.0, 0.0);

  /// Remaining golden level-up outline pulse timer in seconds.
  double levelUpPulseRemaining = 0.0;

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

  /// Effective maximum HP including level growth, armor, and Cozy Beds bonus.
  int get maxHp {
    final int perLevel = role == HeroRole.squire ? 14 : 9;
    final int raw = baseHp + (level - 1) * perLevel + (equippedArmor?.hpBonus ?? 0);
    return math.max(1, (raw * (1.0 + cozyBedsBonus)).round());
  }

  /// Effective maximum MP including level growth, armor, and Cozy Beds bonus.
  int get maxMp {
    final int perLevel = role == HeroRole.squire ? 3 : 6;
    final int raw = baseMp + (level - 1) * perLevel + (equippedArmor?.mpBonus ?? 0);
    return math.max(1, (raw * (1.0 + cozyBedsBonus)).round());
  }

  /// Effective attack power including level growth and equipped weapon.
  int get effectiveAtk {
    final int perLevel = role == HeroRole.squire ? 2 : 3;
    return baseAtk + (level - 1) * perLevel + (equippedWeapon?.atkBonus ?? 0);
  }

  /// Effective defense including level growth and equipped armor.
  int get effectiveDef {
    return baseDef + (level - 1) + (equippedArmor?.defBonus ?? 0);
  }

  /// HP ratio in `[0.0, 1.0]`.
  double get hpRatio => maxHp > 0 ? (_currentHp / maxHp).clamp(0.0, 1.0) : 0.0;

  /// Whether this hero is currently knocked out.
  bool get isKnockedOut => state == HeroState.knockedOut;

  /// Whether this hero is currently inside a town building.
  bool get isInsideBuilding => insideBuildingId != null;

  /// Whether Aegis Aura buff is currently active.
  bool get hasAegisAura => aegisBuffRemaining > 0.0;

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

  /// Applies [amount] damage, triggers hit flash, and transitions to
  /// [HeroState.knockedOut] if HP drops to `0`.
  void applyDamage(double amount) {
    if (state == HeroState.knockedOut || amount <= 0.0) {
      return;
    }
    _currentHp = math.max(0.0, _currentHp - amount);
    hitFlashRemaining = 0.08;
    hitRecoilRemaining = 0.14;
    if (_currentHp <= 0.0) {
      _currentHp = 0.0;
      state = HeroState.knockedOut;
      insideBuildingId = null;
      buildingVisitRemaining = 0.0;
      targetMonsterId = null;
      velocity = Vector2.zero();
      aegisBuffRemaining = 0.0;
      statusText = 'Knocked out — awaiting Rescue Cart';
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
    if (buildingVisitRemaining > 0.0) {
      buildingVisitRemaining = math.max(0.0, buildingVisitRemaining - dt);
    }
    if (barkCooldown > 0.0) {
      barkCooldown = math.max(0.0, barkCooldown - dt);
    }
    for (final String key in skillCooldowns.keys.toList()) {
      final double current = skillCooldowns[key] ?? 0.0;
      if (current > 0.0) {
        skillCooldowns[key] = math.max(0.0, current - dt);
      }
    }
  }
}

/// Runtime simulation state for an active Ring 1 monster.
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
  })  : position = position.clone(),
        homePosition = (homePosition ?? position).clone(),
        _currentHp = maxHp.toDouble();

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

  /// Current world position.
  Vector2 position;

  /// Camp anchor position used for de-aggro leash returns.
  final Vector2 homePosition;

  /// Remaining attack cooldown in seconds.
  double attackCooldown = 0.0;

  /// Remaining Frost Nova slow duration in seconds.
  double slowRemaining = 0.0;

  /// Fractional movement speed slow (`0.6` = 60% slower).
  double slowMultiplier = 0.0;

  /// Remaining white hit-flash timer in seconds.
  double hitFlashRemaining = 0.0;

  /// Remaining attack lunge tween timer in seconds.
  double attackLungeRemaining = 0.0;

  /// Remaining hit recoil shake timer in seconds.
  double hitRecoilRemaining = 0.0;

  /// Normalized facing/attack direction vector.
  Vector2 attackDirection = Vector2(-1.0, 0.0);

  /// Whether the player placed a Priority Bounty Flag on this monster.
  bool hasBountyFlag = false;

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

  /// Effective movement speed accounting for Frost Nova slow.
  double get effectiveMoveSpeed {
    if (!isSlowed) {
      return moveSpeed;
    }
    final double factor = (1.0 - slowMultiplier).clamp(0.1, 1.0);
    return moveSpeed * factor;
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

  /// Clears aggro lock immediately (e.g., when target hero is knocked out).
  void clearAggro() {
    targetHeroId = null;
  }

  /// Advances per-frame timers on the monster.
  void tickTimers(double dt) {
    if (attackCooldown > 0.0) {
      attackCooldown = math.max(0.0, attackCooldown - dt);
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
