import 'dart:math' as math;

import 'class_evolution.dart';

/// Category tabs organizing permanent Royal Deeds (GDD §8.7).
enum DeedCategory {
  classMastery,
  monsterHunter,
  townCommerce,
  tavernLegends,
}

/// Five-tier achievement rank progression (`Bronze -> Mythic`).
enum DeedTierRank {
  none,
  bronze,
  silver,
  gold,
  royal,
  mythic,
}

/// Target modifier channel granted by a Royal Deed track.
enum DeedBonusKind {
  squireAtk,
  scoutAtk,
  apprenticeAtk,
  acolyteAtkHeal,
  globalAtk,
  globalHpDef,
  eliteBossDamage,
  goldDrop,
  globalXp,
  salesTax,
  cottageRent,
  recoverySpeed,
  passiveGold,
  tavernRefreshDiscount,
  tavernLuck,
}

/// Immutable definition for a 5-tier Royal Deed achievement track.
class RoyalDeedDefinition {
  /// Creates a Royal Deed definition.
  const RoyalDeedDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.bonusKind,
    required this.tierThresholds,
    required this.tierBonuses,
  });

  /// Canonical deed identifier.
  final String id;

  /// Human-readable title.
  final String name;

  /// Short player-facing objective & bonus description.
  final String description;

  /// Category tab grouping.
  final DeedCategory category;

  /// Capped bonus stat/economy channel.
  final DeedBonusKind bonusKind;

  /// Thresholds required for Tiers 1..5 (`Bronze` .. `Mythic`).
  final List<int> tierThresholds;

  /// Cumulative bonus fraction at Tiers 1..5.
  final List<double> tierBonuses;

  /// Evaluates achieved tier (`0..5`) for [count].
  int tierForCount(int count) {
    int reached = 0;
    for (int i = 0; i < tierThresholds.length; i++) {
      if (count >= tierThresholds[i]) {
        reached = i + 1;
      }
    }
    return reached;
  }

  /// Next threshold above [count], or `null` once Mythic (Tier 5) is reached.
  int? nextThresholdFor(int count) {
    for (final int threshold in tierThresholds) {
      if (count < threshold) {
        return threshold;
      }
    }
    return null;
  }

  /// Bonus fraction earned at [tier] (`0..5`).
  double bonusAtTier(int tier) {
    if (tier <= 0) {
      return 0.0;
    }
    final int idx = (tier - 1).clamp(0, tierBonuses.length - 1);
    return tierBonuses[idx];
  }
}

/// Cumulative Deed Point milestone awarding permanent Crown Seals.
class DeedMilestoneDefinition {
  /// Creates a Deed Milestone definition.
  const DeedMilestoneDefinition({
    required this.id,
    required this.requiredPoints,
    required this.crownSealReward,
    required this.title,
  });

  final String id;
  final int requiredPoints;
  final int crownSealReward;
  final String title;
}

/// Hard-capped permanent account bonuses computed from [RoyalDeedsState].
class RoyalDeedBonuses {
  /// Creates an immutable deed bonuses aggregate.
  const RoyalDeedBonuses({
    this.squireAtkBonus = 0.0,
    this.scoutAtkBonus = 0.0,
    this.apprenticeAtkBonus = 0.0,
    this.acolyteAtkHealBonus = 0.0,
    this.globalAtkBonus = 0.0,
    this.globalHpDefBonus = 0.0,
    this.eliteBossDamageBonus = 0.0,
    this.goldDropBonus = 0.0,
    this.globalXpBonus = 0.0,
    this.salesTaxBonus = 0.0,
    this.rentBonus = 0.0,
    this.recoverySpeedBonus = 0.0,
    this.passiveGoldBonus = 0.0,
    this.tavernRefreshDiscount = 0.0,
    this.tavernLuckBonus = 0.0,
  });

  /// Zero bonuses before any deeds reach Bronze.
  static const RoyalDeedBonuses zero = RoyalDeedBonuses();

  final double squireAtkBonus;
  final double scoutAtkBonus;
  final double apprenticeAtkBonus;
  final double acolyteAtkHealBonus;
  final double globalAtkBonus;
  final double globalHpDefBonus;
  final double eliteBossDamageBonus;
  final double goldDropBonus;
  final double globalXpBonus;
  final double salesTaxBonus;
  final double rentBonus;
  final double recoverySpeedBonus;
  final double passiveGoldBonus;
  final double tavernRefreshDiscount;
  final double tavernLuckBonus;

  /// Combined deed Attack bonus (`global + class mastery`) for [role].
  double classAtkBonusFor(HeroRole role) {
    final double classBonus = switch (role) {
      HeroRole.squire => squireAtkBonus,
      HeroRole.scout => scoutAtkBonus,
      HeroRole.apprentice => apprenticeAtkBonus,
      HeroRole.acolyte => acolyteAtkHealBonus,
    };
    return globalAtkBonus + classBonus;
  }
}

/// Canonical catalog of 16 five-tier Royal Deeds (`80` max Deed Points) and
/// 7 Crown Seal milestones specified in GDD §8.7.
class RoyalDeedCatalog {
  RoyalDeedCatalog._();

  /// Maximum cumulative Deed Points (`16 * 5 = 80`).
  static const int maxDeedPoints = 80;

  /// Standard 5-tier capped micro-bonus curve (`+0.5% -> +3.0%`).
  static const List<double> _std3 = <double>[0.005, 0.010, 0.015, 0.020, 0.030];

  /// Slightly higher 5-tier capped micro-bonus curve (`+0.5% -> +5.0%`).
  static const List<double> _std5 = <double>[0.005, 0.010, 0.020, 0.035, 0.050];

  /// Display label for [tier].
  static String tierLabel(DeedTierRank tier) => switch (tier) {
        DeedTierRank.none => 'Unranked',
        DeedTierRank.bronze => 'Bronze',
        DeedTierRank.silver => 'Silver',
        DeedTierRank.gold => 'Gold',
        DeedTierRank.royal => 'Royal',
        DeedTierRank.mythic => 'Mythic',
      };

  /// Accent color hex (ARGB) for [tier].
  static int tierColorHex(DeedTierRank tier) => switch (tier) {
        DeedTierRank.none => 0xFF8D7D70,
        DeedTierRank.bronze => 0xFFCD8A4B,
        DeedTierRank.silver => 0xFFCFD8DC,
        DeedTierRank.gold => 0xFFFFD54F,
        DeedTierRank.royal => 0xFFCE93D8,
        DeedTierRank.mythic => 0xFFFF6EC7,
      };

  /// Converts numeric tier `0..5` to [DeedTierRank].
  static DeedTierRank rankFromInt(int tier) {
    final int clamped = tier.clamp(0, 5);
    return DeedTierRank.values[clamped];
  }

  /// Complete list of 16 permanent Royal Deeds across 4 categories.
  static const List<RoyalDeedDefinition> all = <RoyalDeedDefinition>[
    // ---------------- Class Mastery (4) ----------------
    RoyalDeedDefinition(
      id: 'deed_squire_kills',
      name: 'Vanguard Drillmaster',
      description: 'Monsters slain by Squires. Grants Squire ATK (max +3%).',
      category: DeedCategory.classMastery,
      bonusKind: DeedBonusKind.squireAtk,
      tierThresholds: <int>[25, 150, 750, 3000, 12000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_scout_kills',
      name: 'Wilds Tracker',
      description: 'Monsters slain by Scouts. Grants Scout ATK (max +3%).',
      category: DeedCategory.classMastery,
      bonusKind: DeedBonusKind.scoutAtk,
      tierThresholds: <int>[25, 150, 750, 3000, 12000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_apprentice_kills',
      name: 'Arcane Archivist',
      description:
          'Monsters slain by Apprentices. Grants Apprentice ATK (max +3%).',
      category: DeedCategory.classMastery,
      bonusKind: DeedBonusKind.apprenticeAtk,
      tierThresholds: <int>[25, 150, 750, 3000, 12000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_acolyte_kills',
      name: 'Dawn Shepherd',
      description:
          'Monsters slain by Acolytes. Grants Acolyte ATK/Heal (max +3%).',
      category: DeedCategory.classMastery,
      bonusKind: DeedBonusKind.acolyteAtkHeal,
      tierThresholds: <int>[25, 150, 750, 3000, 12000],
      tierBonuses: _std3,
    ),

    // ---------------- Monster & Dungeon Hunter (4) ----------------
    RoyalDeedDefinition(
      id: 'deed_total_kills',
      name: 'Frontier Defender',
      description: 'Total monsters slain. Grants global ATK (max +3%).',
      category: DeedCategory.monsterHunter,
      bonusKind: DeedBonusKind.globalAtk,
      tierThresholds: <int>[100, 500, 2500, 10000, 50000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_elite_kills',
      name: 'Champion Bane',
      description:
          'Elites & Bosses defeated. Grants Elite/Boss DMG (max +5%).',
      category: DeedCategory.monsterHunter,
      bonusKind: DeedBonusKind.eliteBossDamage,
      tierThresholds: <int>[5, 25, 100, 400, 1500],
      tierBonuses: _std5,
    ),
    RoyalDeedDefinition(
      id: 'deed_dungeons_cleared',
      name: 'Delver of Depths',
      description: 'Dungeons cleared. Grants monster gold drops (max +5%).',
      category: DeedCategory.monsterHunter,
      bonusKind: DeedBonusKind.goldDrop,
      tierThresholds: <int>[1, 5, 20, 60, 150],
      tierBonuses: _std5,
    ),
    RoyalDeedDefinition(
      id: 'deed_golden_wilds',
      name: 'Starlight Hunter',
      description:
          'Golden Wilds sightings caught. Grants global XP (max +3%).',
      category: DeedCategory.monsterHunter,
      bonusKind: DeedBonusKind.globalXp,
      tierThresholds: <int>[1, 5, 15, 40, 100],
      tierBonuses: _std3,
    ),

    // ---------------- Town & Commerce (4) ----------------
    RoyalDeedDefinition(
      id: 'deed_tax_gold',
      name: 'Royal Treasurer',
      description:
          'Lifetime shop sales tax earned. Grants sales tax cut (max +3%).',
      category: DeedCategory.townCommerce,
      bonusKind: DeedBonusKind.salesTax,
      tierThresholds: <int>[250, 2000, 15000, 100000, 500000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_cottages_built',
      name: 'Master Builder',
      description:
          'Cottages & Manors raised. Grants housing rent (max +3%).',
      category: DeedCategory.townCommerce,
      bonusKind: DeedBonusKind.cottageRent,
      tierThresholds: <int>[1, 5, 15, 40, 100],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_items_sold',
      name: 'Bustling Market',
      description:
          'Gear, potions & pastries sold. Grants recovery speed (max +3%).',
      category: DeedCategory.townCommerce,
      bonusKind: DeedBonusKind.recoverySpeed,
      tierThresholds: <int>[10, 75, 350, 1500, 6000],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_relics_discovered',
      name: 'Vault Curator',
      description:
          'Unique Town Relics found. Grants passive town gold (max +3%).',
      category: DeedCategory.townCommerce,
      bonusKind: DeedBonusKind.passiveGold,
      tierThresholds: <int>[1, 3, 6, 9, 12],
      tierBonuses: _std3,
    ),

    // ---------------- Tavern & Legends (4) ----------------
    RoyalDeedDefinition(
      id: 'deed_heroes_hired',
      name: 'Innkeeper Host',
      description:
          'Heroes hired from the Tavern. Cuts refresh cost (max -10%).',
      category: DeedCategory.tavernLegends,
      bonusKind: DeedBonusKind.tavernRefreshDiscount,
      tierThresholds: <int>[2, 10, 30, 80, 200],
      tierBonuses: <double>[0.02, 0.04, 0.06, 0.08, 0.10],
    ),
    RoyalDeedDefinition(
      id: 'deed_legendaries_hired',
      name: 'Beacon of Renown',
      description:
          'Legendary+ heroes recruited. Boosts Rare+ Tavern luck (max +2%).',
      category: DeedCategory.tavernLegends,
      bonusKind: DeedBonusKind.tavernLuck,
      tierThresholds: <int>[1, 3, 8, 20, 50],
      tierBonuses: <double>[0.004, 0.008, 0.012, 0.016, 0.020],
    ),
    RoyalDeedDefinition(
      id: 'deed_mythics_discovered',
      name: 'Chronicler of Myths',
      description:
          'Unique Mythic heroes met. Grants global HP & DEF (max +3%).',
      category: DeedCategory.tavernLegends,
      bonusKind: DeedBonusKind.globalHpDef,
      tierThresholds: <int>[1, 2, 4, 6, 8],
      tierBonuses: _std3,
    ),
    RoyalDeedDefinition(
      id: 'deed_capstones_unlocked',
      name: 'Order of Grandmasters',
      description:
          'Unique Tier-3 Capstones reached. Grants global XP (max +3%).',
      category: DeedCategory.tavernLegends,
      bonusKind: DeedBonusKind.globalXp,
      tierThresholds: <int>[1, 2, 4, 6, 8],
      tierBonuses: _std3,
    ),
  ];

  /// 7 cumulative Deed Point milestone payouts awarding Crown Seals.
  static const List<DeedMilestoneDefinition> milestones =
      <DeedMilestoneDefinition>[
    DeedMilestoneDefinition(
      id: 'deed_ms_5',
      requiredPoints: 5,
      crownSealReward: 10,
      title: 'Frontier Chronicle',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_12',
      requiredPoints: 12,
      crownSealReward: 15,
      title: 'Village Legend',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_20',
      requiredPoints: 20,
      crownSealReward: 25,
      title: 'Charter Historian',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_30',
      requiredPoints: 30,
      crownSealReward: 35,
      title: 'Royal Archivist',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_45',
      requiredPoints: 45,
      crownSealReward: 50,
      title: 'Realm Luminary',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_60',
      requiredPoints: 60,
      crownSealReward: 75,
      title: 'Sovereign Paragon',
    ),
    DeedMilestoneDefinition(
      id: 'deed_ms_80',
      requiredPoints: 80,
      crownSealReward: 120,
      title: 'Eternal Chronicler',
    ),
  ];

  static final Map<String, RoyalDeedDefinition> _byId =
      <String, RoyalDeedDefinition>{
    for (final RoyalDeedDefinition d in all) d.id: d,
  };

  static final Map<String, DeedMilestoneDefinition> _milestoneById =
      <String, DeedMilestoneDefinition>{
    for (final DeedMilestoneDefinition m in milestones) m.id: m,
  };

  /// Looks up a deed by [id].
  static RoyalDeedDefinition? byId(String? id) =>
      id == null ? null : _byId[id];

  /// Looks up a milestone by [id].
  static DeedMilestoneDefinition? milestoneById(String? id) =>
      id == null ? null : _milestoneById[id];

  /// Returns all deeds belonging to [category].
  static List<RoyalDeedDefinition> forCategory(DeedCategory category) {
    return all
        .where((RoyalDeedDefinition d) => d.category == category)
        .toList(growable: false);
  }
}

/// Account-persistent Royal Deeds state tracking lifetime counters, achieved
/// tiers, and idempotent Crown Seal milestone claims.
class RoyalDeedsState {
  /// Creates an empty Royal Deeds state.
  RoyalDeedsState();

  /// Lifetime integer counters keyed by deed ID.
  final Map<String, int> counters = <String, int>{};

  /// Milestone IDs already claimed for Crown Seals.
  final Set<String> claimedMilestoneIds = <String>{};

  /// Current counter value for [deedId].
  int countOf(String deedId) => counters[deedId] ?? 0;

  /// Current achieved tier (`0..5`) for [deedId].
  int tierOf(String deedId) {
    final RoyalDeedDefinition? def = RoyalDeedCatalog.byId(deedId);
    if (def == null) {
      return 0;
    }
    return def.tierForCount(countOf(deedId));
  }

  /// Sum of achieved tiers across all 16 Royal Deeds (`0..80`).
  int get totalDeedPoints {
    int sum = 0;
    for (final RoyalDeedDefinition def in RoyalDeedCatalog.all) {
      sum += def.tierForCount(countOf(def.id));
    }
    return sum;
  }

  /// Increments [deedId] by [delta] and returns the newly reached tier (`1..5`)
  /// if a threshold was crossed, or `0` otherwise.
  int increment(String deedId, [int delta = 1]) {
    if (delta <= 0) {
      return 0;
    }
    final RoyalDeedDefinition? def = RoyalDeedCatalog.byId(deedId);
    if (def == null) {
      return 0;
    }
    final int prev = countOf(deedId);
    final int prevTier = def.tierForCount(prev);
    final int next = prev + delta;
    counters[deedId] = next;
    final int nextTier = def.tierForCount(next);
    return nextTier > prevTier ? nextTier : 0;
  }

  /// Sets [deedId] to `max(current, value)` and returns the newly reached tier
  /// (`1..5`) if a threshold was crossed, or `0` otherwise.
  int setMax(String deedId, int value) {
    final RoyalDeedDefinition? def = RoyalDeedCatalog.byId(deedId);
    if (def == null || value <= 0) {
      return 0;
    }
    final int prev = countOf(deedId);
    if (value <= prev) {
      return 0;
    }
    final int prevTier = def.tierForCount(prev);
    counters[deedId] = value;
    final int nextTier = def.tierForCount(value);
    return nextTier > prevTier ? nextTier : 0;
  }

  /// Whether [milestoneId] has reached its required points and is unclaimed.
  bool canClaimMilestone(String milestoneId) {
    final DeedMilestoneDefinition? ms =
        RoyalDeedCatalog.milestoneById(milestoneId);
    if (ms == null || claimedMilestoneIds.contains(milestoneId)) {
      return false;
    }
    return totalDeedPoints >= ms.requiredPoints;
  }

  /// All milestones currently eligible to claim Crown Seals.
  List<DeedMilestoneDefinition> get claimableMilestones =>
      RoyalDeedCatalog.milestones
          .where((DeedMilestoneDefinition m) => canClaimMilestone(m.id))
          .toList(growable: false);

  /// Idempotently claims [milestoneId], returning Crown Seals awarded (`0` if
  /// already claimed or ineligible).
  int claimMilestone(String milestoneId) {
    if (!canClaimMilestone(milestoneId)) {
      return 0;
    }
    final DeedMilestoneDefinition ms =
        RoyalDeedCatalog.milestoneById(milestoneId)!;
    claimedMilestoneIds.add(milestoneId);
    return ms.crownSealReward;
  }

  /// Replaces state safely from a validated save snapshot.
  void replaceState({
    required Map<String, int> savedCounters,
    required Iterable<String> savedClaimedMilestones,
  }) {
    counters.clear();
    for (final MapEntry<String, int> entry in savedCounters.entries) {
      if (RoyalDeedCatalog.byId(entry.key) != null && entry.value > 0) {
        counters[entry.key] = entry.value;
      }
    }
    claimedMilestoneIds.clear();
    for (final String msId in savedClaimedMilestones) {
      if (RoyalDeedCatalog.milestoneById(msId) != null) {
        claimedMilestoneIds.add(msId);
      }
    }
  }

  /// Computes hard-capped permanent account bonuses across all achieved deeds.
  RoyalDeedBonuses computeBonuses() {
    double squireAtk = 0.0;
    double scoutAtk = 0.0;
    double apprenticeAtk = 0.0;
    double acolyteAtkHeal = 0.0;
    double globalAtk = 0.0;
    double globalHpDef = 0.0;
    double eliteBoss = 0.0;
    double goldDrop = 0.0;
    double globalXp = 0.0;
    double salesTax = 0.0;
    double rent = 0.0;
    double recovery = 0.0;
    double passive = 0.0;
    double refreshDisc = 0.0;
    double luck = 0.0;

    for (final RoyalDeedDefinition def in RoyalDeedCatalog.all) {
      final int tier = def.tierForCount(countOf(def.id));
      if (tier <= 0) {
        continue;
      }
      final double b = def.bonusAtTier(tier);
      switch (def.bonusKind) {
        case DeedBonusKind.squireAtk:
          squireAtk += b;
        case DeedBonusKind.scoutAtk:
          scoutAtk += b;
        case DeedBonusKind.apprenticeAtk:
          apprenticeAtk += b;
        case DeedBonusKind.acolyteAtkHeal:
          acolyteAtkHeal += b;
        case DeedBonusKind.globalAtk:
          globalAtk += b;
        case DeedBonusKind.globalHpDef:
          globalHpDef += b;
        case DeedBonusKind.eliteBossDamage:
          eliteBoss += b;
        case DeedBonusKind.goldDrop:
          goldDrop += b;
        case DeedBonusKind.globalXp:
          globalXp += b;
        case DeedBonusKind.salesTax:
          salesTax += b;
        case DeedBonusKind.cottageRent:
          rent += b;
        case DeedBonusKind.recoverySpeed:
          recovery += b;
        case DeedBonusKind.passiveGold:
          passive += b;
        case DeedBonusKind.tavernRefreshDiscount:
          refreshDisc += b;
        case DeedBonusKind.tavernLuck:
          luck += b;
      }
    }

    return RoyalDeedBonuses(
      squireAtkBonus: math.min(0.03, squireAtk),
      scoutAtkBonus: math.min(0.03, scoutAtk),
      apprenticeAtkBonus: math.min(0.03, apprenticeAtk),
      acolyteAtkHealBonus: math.min(0.03, acolyteAtkHeal),
      globalAtkBonus: math.min(0.03, globalAtk),
      globalHpDefBonus: math.min(0.03, globalHpDef),
      eliteBossDamageBonus: math.min(0.05, eliteBoss),
      goldDropBonus: math.min(0.05, goldDrop),
      globalXpBonus: math.min(0.06, globalXp),
      salesTaxBonus: math.min(0.03, salesTax),
      rentBonus: math.min(0.03, rent),
      recoverySpeedBonus: math.min(0.03, recovery),
      passiveGoldBonus: math.min(0.03, passive),
      tavernRefreshDiscount: math.min(0.10, refreshDisc),
      tavernLuckBonus: math.min(0.02, luck),
    );
  }
}
