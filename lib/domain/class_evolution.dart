/// Starter hero archetype determining base Guild Hall & equipment compatibility.
enum HeroRole {
  squire,
  apprentice,
  scout,
  acolyte,
}

/// Tactical combat AI behavior profile shared across Tier 1–3 classes.
enum CombatAiRole {
  frontlineVanguard,
  meleeBruiser,
  backlineStriker,
  backlineSupport,
}

/// Complete multi-tier class evolution identifier (Tier 1 -> Tier 2 -> Tier 3).
enum HeroClassId {
  squire,
  scout,
  apprentice,
  acolyte,
  paladin,
  berserker,
  sharpshooter,
  treasureHunter,
  archmage,
  spellblade,
  highCleric,
  battleMonk,
  templarVanguard,
  juggernautMarauder,
  hawkeyeRanger,
  shadowAssassin,
  elementalistSovereign,
  arcaneKnight,
  saintOfDawn,
  divineBrawler,
}

/// Immutable specification for a Tier 1, Tier 2, or Tier 3 hero class.
class ClassEvolutionDefinition {
  /// Creates a class evolution definition.
  const ClassEvolutionDefinition({
    required this.id,
    required this.displayName,
    required this.baseRole,
    required this.tier,
    required this.aiRole,
    required this.minLevel,
    required this.crestCost,
    required this.roleSummary,
    this.parentClassId,
    this.requiredBuildingId,
    this.requiresGrandmasterWing = false,
    this.hpMult = 1.0,
    this.mpMult = 1.0,
    this.atkMult = 1.0,
    this.defMult = 1.0,
    this.moveSpeedMult = 1.0,
    this.attackIntervalMult = 1.0,
    this.attackRangeOverridePx,
    this.kiteMinDistanceOverridePx,
    this.critChanceBonus = 0.0,
    this.bonusGoldMultiplier = 0.0,
  });

  /// Class identifier.
  final HeroClassId id;

  /// Human-readable class title shown in UI & promotion banners.
  final String displayName;

  /// Starter archetype lineage (determines equipment & starter hall compatibility).
  final HeroRole baseRole;

  /// Evolution tier (`1`, `2`, or `3`).
  final int tier;

  /// Active Combat AI role used by `CombatSystem`.
  final CombatAiRole aiRole;

  /// Prerequisite class ID for Tier 2/3 promotions (`null` for Tier 1).
  final HeroClassId? parentClassId;

  /// Specialization Hall ID required to purchase the Promotion Crest.
  final String? requiredBuildingId;

  /// Whether the Specialization Hall must have the 4-Star Grandmaster Wing.
  final bool requiresGrandmasterWing;

  /// Minimum hero level required (`1`, `10`, or `20`).
  final int minLevel;

  /// Personal pocket gold cost of the Promotion Crest.
  final int crestCost;

  /// Short tactical summary shown in the Career Evolution sheet.
  final String roleSummary;

  /// Scaling multipliers applied on top of base + gear stats (`1.0` for Tier 1).
  final double hpMult;
  final double mpMult;
  final double atkMult;
  final double defMult;
  final double moveSpeedMult;
  final double attackIntervalMult;

  /// Optional melee/ranged attack reach override (e.g., Spellblade, Battle Monk).
  final double? attackRangeOverridePx;

  /// Optional kiting buffer override (`0.0` disables kiting when melee).
  final double? kiteMinDistanceOverridePx;

  /// Additive critical strike probability bonus.
  final double critChanceBonus;

  /// Bonus gold multiplier earned on kills (Treasure Hunter / Shadow Assassin).
  final double bonusGoldMultiplier;
}

/// Canonical catalog of all 20 Hero Classes across Tiers 1, 2, and 3.
class ClassEvolutionCatalog {
  ClassEvolutionCatalog._();

  static const Map<HeroClassId, ClassEvolutionDefinition> _byId =
      <HeroClassId, ClassEvolutionDefinition>{
    HeroClassId.squire: ClassEvolutionDefinition(
      id: HeroClassId.squire,
      displayName: 'Squire',
      baseRole: HeroRole.squire,
      tier: 1,
      aiRole: CombatAiRole.frontlineVanguard,
      minLevel: 1,
      crestCost: 0,
      roleSummary: 'Sturdy frontline protector',
    ),
    HeroClassId.scout: ClassEvolutionDefinition(
      id: HeroClassId.scout,
      displayName: 'Scout',
      baseRole: HeroRole.scout,
      tier: 1,
      aiRole: CombatAiRole.backlineStriker,
      minLevel: 1,
      crestCost: 0,
      roleSummary: 'Agile kiting marksman',
    ),
    HeroClassId.apprentice: ClassEvolutionDefinition(
      id: HeroClassId.apprentice,
      displayName: 'Apprentice',
      baseRole: HeroRole.apprentice,
      tier: 1,
      aiRole: CombatAiRole.backlineStriker,
      minLevel: 1,
      crestCost: 0,
      roleSummary: 'Ranged arcane caster',
    ),
    HeroClassId.acolyte: ClassEvolutionDefinition(
      id: HeroClassId.acolyte,
      displayName: 'Acolyte',
      baseRole: HeroRole.acolyte,
      tier: 1,
      aiRole: CombatAiRole.backlineSupport,
      minLevel: 1,
      crestCost: 0,
      roleSummary: 'Healer & party buffer',
    ),

    // ---------------- Tier 2 (Level 10) ----------------
    HeroClassId.paladin: ClassEvolutionDefinition(
      id: HeroClassId.paladin,
      displayName: 'Paladin',
      baseRole: HeroRole.squire,
      tier: 2,
      aiRole: CombatAiRole.frontlineVanguard,
      parentClassId: HeroClassId.squire,
      requiredBuildingId: 'paladin_barracks',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Armored Tank • Barrier & Aura',
      hpMult: 1.38,
      mpMult: 1.30,
      atkMult: 1.24,
      defMult: 1.42,
      moveSpeedMult: 1.05,
    ),
    HeroClassId.berserker: ClassEvolutionDefinition(
      id: HeroClassId.berserker,
      displayName: 'Berserker',
      baseRole: HeroRole.squire,
      tier: 2,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.squire,
      requiredBuildingId: 'berserker_pit',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Furious Cleave • Heavy Melee DPS',
      hpMult: 1.25,
      mpMult: 1.10,
      atkMult: 1.44,
      defMult: 1.15,
      moveSpeedMult: 1.14,
      attackIntervalMult: 0.88,
      critChanceBonus: 0.08,
    ),
    HeroClassId.sharpshooter: ClassEvolutionDefinition(
      id: HeroClassId.sharpshooter,
      displayName: 'Sharpshooter',
      baseRole: HeroRole.scout,
      tier: 2,
      aiRole: CombatAiRole.backlineStriker,
      parentClassId: HeroClassId.scout,
      requiredBuildingId: 'archery_range',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Long-Range Sniper • High Crit',
      hpMult: 1.22,
      mpMult: 1.20,
      atkMult: 1.42,
      defMult: 1.16,
      moveSpeedMult: 1.08,
      attackRangeOverridePx: 215.0,
      critChanceBonus: 0.14,
    ),
    HeroClassId.treasureHunter: ClassEvolutionDefinition(
      id: HeroClassId.treasureHunter,
      displayName: 'Treasure Hunter',
      baseRole: HeroRole.scout,
      tier: 2,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.scout,
      requiredBuildingId: 'shadow_guild',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Crit Flanker • +30% Loot Gold',
      hpMult: 1.26,
      mpMult: 1.20,
      atkMult: 1.38,
      defMult: 1.20,
      moveSpeedMult: 1.18,
      attackIntervalMult: 0.86,
      attackRangeOverridePx: 52.0,
      kiteMinDistanceOverridePx: 0.0,
      critChanceBonus: 0.16,
      bonusGoldMultiplier: 0.30,
    ),
    HeroClassId.archmage: ClassEvolutionDefinition(
      id: HeroClassId.archmage,
      displayName: 'Archmage',
      baseRole: HeroRole.apprentice,
      tier: 2,
      aiRole: CombatAiRole.backlineStriker,
      parentClassId: HeroClassId.apprentice,
      requiredBuildingId: 'arcane_observatory',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'AoE Burst • Chain Lightning',
      hpMult: 1.20,
      mpMult: 1.45,
      atkMult: 1.45,
      defMult: 1.15,
      moveSpeedMult: 1.05,
      attackRangeOverridePx: 210.0,
    ),
    HeroClassId.spellblade: ClassEvolutionDefinition(
      id: HeroClassId.spellblade,
      displayName: 'Spellblade',
      baseRole: HeroRole.apprentice,
      tier: 2,
      aiRole: CombatAiRole.frontlineVanguard,
      parentClassId: HeroClassId.apprentice,
      requiredBuildingId: 'runic_forge',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Armored Mage • Runic Barrier',
      hpMult: 1.42,
      mpMult: 1.25,
      atkMult: 1.35,
      defMult: 1.45,
      moveSpeedMult: 1.12,
      attackIntervalMult: 0.88,
      attackRangeOverridePx: 54.0,
      kiteMinDistanceOverridePx: 0.0,
    ),
    HeroClassId.highCleric: ClassEvolutionDefinition(
      id: HeroClassId.highCleric,
      displayName: 'High Cleric',
      baseRole: HeroRole.acolyte,
      tier: 2,
      aiRole: CombatAiRole.backlineSupport,
      parentClassId: HeroClassId.acolyte,
      requiredBuildingId: 'grand_cathedral',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Cleanse & Major Heal Support',
      hpMult: 1.28,
      mpMult: 1.45,
      atkMult: 1.24,
      defMult: 1.28,
      moveSpeedMult: 1.06,
    ),
    HeroClassId.battleMonk: ClassEvolutionDefinition(
      id: HeroClassId.battleMonk,
      displayName: 'Battle Monk',
      baseRole: HeroRole.acolyte,
      tier: 2,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.acolyte,
      requiredBuildingId: 'monastery',
      minLevel: 10,
      crestCost: 260,
      roleSummary: 'Melee Striker • Off-Heal Ki',
      hpMult: 1.36,
      mpMult: 1.25,
      atkMult: 1.38,
      defMult: 1.32,
      moveSpeedMult: 1.15,
      attackIntervalMult: 0.85,
      attackRangeOverridePx: 52.0,
      kiteMinDistanceOverridePx: 0.0,
    ),

    // ---------------- Tier 3 (Level 20 Capstones) ----------------
    HeroClassId.templarVanguard: ClassEvolutionDefinition(
      id: HeroClassId.templarVanguard,
      displayName: 'Templar Vanguard',
      baseRole: HeroRole.squire,
      tier: 3,
      aiRole: CombatAiRole.frontlineVanguard,
      parentClassId: HeroClassId.paladin,
      requiredBuildingId: 'paladin_barracks',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Grandmaster Citadel Tank',
      hpMult: 1.80,
      mpMult: 1.60,
      atkMult: 1.58,
      defMult: 1.88,
      moveSpeedMult: 1.10,
    ),
    HeroClassId.juggernautMarauder: ClassEvolutionDefinition(
      id: HeroClassId.juggernautMarauder,
      displayName: 'Juggernaut Marauder',
      baseRole: HeroRole.squire,
      tier: 3,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.berserker,
      requiredBuildingId: 'berserker_pit',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Unstoppable AoE Ravager',
      hpMult: 1.62,
      mpMult: 1.25,
      atkMult: 1.92,
      defMult: 1.42,
      moveSpeedMult: 1.20,
      attackIntervalMult: 0.80,
      critChanceBonus: 0.14,
    ),
    HeroClassId.hawkeyeRanger: ClassEvolutionDefinition(
      id: HeroClassId.hawkeyeRanger,
      displayName: 'Hawkeye Ranger',
      baseRole: HeroRole.scout,
      tier: 3,
      aiRole: CombatAiRole.backlineStriker,
      parentClassId: HeroClassId.sharpshooter,
      requiredBuildingId: 'archery_range',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Apex Volley & Deadeye Master',
      hpMult: 1.52,
      mpMult: 1.45,
      atkMult: 1.88,
      defMult: 1.38,
      moveSpeedMult: 1.16,
      attackRangeOverridePx: 235.0,
      critChanceBonus: 0.22,
    ),
    HeroClassId.shadowAssassin: ClassEvolutionDefinition(
      id: HeroClassId.shadowAssassin,
      displayName: 'Shadow Assassin',
      baseRole: HeroRole.scout,
      tier: 3,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.treasureHunter,
      requiredBuildingId: 'shadow_guild',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Lethal Crit • +55% Loot Gold',
      hpMult: 1.56,
      mpMult: 1.40,
      atkMult: 1.84,
      defMult: 1.42,
      moveSpeedMult: 1.26,
      attackIntervalMult: 0.78,
      attackRangeOverridePx: 54.0,
      kiteMinDistanceOverridePx: 0.0,
      critChanceBonus: 0.26,
      bonusGoldMultiplier: 0.55,
    ),
    HeroClassId.elementalistSovereign: ClassEvolutionDefinition(
      id: HeroClassId.elementalistSovereign,
      displayName: 'Elementalist Sovereign',
      baseRole: HeroRole.apprentice,
      tier: 3,
      aiRole: CombatAiRole.backlineStriker,
      parentClassId: HeroClassId.archmage,
      requiredBuildingId: 'arcane_observatory',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Meteor Storm Arch-Caster',
      hpMult: 1.50,
      mpMult: 1.90,
      atkMult: 1.94,
      defMult: 1.36,
      moveSpeedMult: 1.12,
      attackRangeOverridePx: 225.0,
    ),
    HeroClassId.arcaneKnight: ClassEvolutionDefinition(
      id: HeroClassId.arcaneKnight,
      displayName: 'Arcane Knight',
      baseRole: HeroRole.apprentice,
      tier: 3,
      aiRole: CombatAiRole.frontlineVanguard,
      parentClassId: HeroClassId.spellblade,
      requiredBuildingId: 'runic_forge',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Runic Vanguard • Barrier Nova',
      hpMult: 1.82,
      mpMult: 1.55,
      atkMult: 1.76,
      defMult: 1.84,
      moveSpeedMult: 1.18,
      attackIntervalMult: 0.82,
      attackRangeOverridePx: 56.0,
      kiteMinDistanceOverridePx: 0.0,
    ),
    HeroClassId.saintOfDawn: ClassEvolutionDefinition(
      id: HeroClassId.saintOfDawn,
      displayName: 'Saint of Dawn',
      baseRole: HeroRole.acolyte,
      tier: 3,
      aiRole: CombatAiRole.backlineSupport,
      parentClassId: HeroClassId.highCleric,
      requiredBuildingId: 'grand_cathedral',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Party-Wide Benediction & Ward',
      hpMult: 1.62,
      mpMult: 1.90,
      atkMult: 1.56,
      defMult: 1.60,
      moveSpeedMult: 1.12,
    ),
    HeroClassId.divineBrawler: ClassEvolutionDefinition(
      id: HeroClassId.divineBrawler,
      displayName: 'Divine Brawler',
      baseRole: HeroRole.acolyte,
      tier: 3,
      aiRole: CombatAiRole.meleeBruiser,
      parentClassId: HeroClassId.battleMonk,
      requiredBuildingId: 'monastery',
      requiresGrandmasterWing: true,
      minLevel: 20,
      crestCost: 750,
      roleSummary: 'Celestial Fist & Party Ki Heal',
      hpMult: 1.72,
      mpMult: 1.55,
      atkMult: 1.82,
      defMult: 1.64,
      moveSpeedMult: 1.24,
      attackIntervalMult: 0.78,
      attackRangeOverridePx: 54.0,
      kiteMinDistanceOverridePx: 0.0,
    ),
  };

  /// All 20 class evolution definitions.
  static Iterable<ClassEvolutionDefinition> get all => _byId.values;

  /// Looks up a [ClassEvolutionDefinition] by [id].
  static ClassEvolutionDefinition byId(HeroClassId id) => _byId[id]!;

  /// Returns the Tier-1 starting class matching [role].
  static ClassEvolutionDefinition starterForRole(HeroRole role) {
    return switch (role) {
      HeroRole.squire => _byId[HeroClassId.squire]!,
      HeroRole.scout => _byId[HeroClassId.scout]!,
      HeroRole.apprentice => _byId[HeroClassId.apprentice]!,
      HeroRole.acolyte => _byId[HeroClassId.acolyte]!,
    };
  }

  /// Returns the direct next-tier evolution options from [classId].
  static List<ClassEvolutionDefinition> childrenOf(HeroClassId classId) {
    return _byId.values
        .where((ClassEvolutionDefinition def) => def.parentClassId == classId)
        .toList(growable: false);
  }

  /// Returns `true` if [heroClassId] belongs to [requiredClassId]'s lineage
  /// (either exact match or an evolved descendant of it).
  static bool matchesOrDescendsFrom(
    HeroClassId heroClassId,
    HeroClassId requiredClassId,
  ) {
    HeroClassId? cursor = heroClassId;
    while (cursor != null) {
      if (cursor == requiredClassId) {
        return true;
      }
      cursor = _byId[cursor]?.parentClassId;
    }
    return false;
  }

  /// Whether a surviving ally of [classId] can revive downed dungeon mates
  /// between rooms (`Acolyte`, `High Cleric`, `Saint of Dawn`, `Battle Monk`,
  /// `Divine Brawler`).
  static bool canHealerReviveInDungeon(HeroClassId classId) {
    return _byId[classId]?.baseRole == HeroRole.acolyte;
  }

  /// Parses a camelCase or snake_case string into a [HeroClassId].
  static HeroClassId parseClassId(String raw) {
    return switch (raw) {
      'squire' => HeroClassId.squire,
      'scout' => HeroClassId.scout,
      'apprentice' => HeroClassId.apprentice,
      'acolyte' => HeroClassId.acolyte,
      'paladin' => HeroClassId.paladin,
      'berserker' => HeroClassId.berserker,
      'sharpshooter' => HeroClassId.sharpshooter,
      'treasureHunter' || 'treasure_hunter' => HeroClassId.treasureHunter,
      'archmage' => HeroClassId.archmage,
      'spellblade' => HeroClassId.spellblade,
      'highCleric' || 'high_cleric' => HeroClassId.highCleric,
      'battleMonk' || 'battle_monk' => HeroClassId.battleMonk,
      'templarVanguard' || 'templar_vanguard' => HeroClassId.templarVanguard,
      'juggernautMarauder' ||
      'juggernaut_marauder' =>
        HeroClassId.juggernautMarauder,
      'hawkeyeRanger' || 'hawkeye_ranger' => HeroClassId.hawkeyeRanger,
      'shadowAssassin' || 'shadow_assassin' => HeroClassId.shadowAssassin,
      'elementalistSovereign' ||
      'elementalist_sovereign' =>
        HeroClassId.elementalistSovereign,
      'arcaneKnight' || 'arcane_knight' => HeroClassId.arcaneKnight,
      'saintOfDawn' || 'saint_of_dawn' => HeroClassId.saintOfDawn,
      'divineBrawler' || 'divine_brawler' => HeroClassId.divineBrawler,
      _ => throw FormatException('Unknown HeroClassId "$raw".'),
    };
  }
}
