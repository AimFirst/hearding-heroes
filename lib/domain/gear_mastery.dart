/// Equipment slot eligible for account-persistent Hero Gear Mastery (GDD §4.9).
enum MasterySlot {
  weapon,
  armor,
}

/// Immutable tier definition for per-hero Weapon or Armor Mastery (`Rank 0..5`).
class GearMasteryTier {
  /// Creates a gear mastery tier definition.
  const GearMasteryTier({
    required this.rank,
    required this.title,
    required this.gearStatBonus,
    required this.polishCostToNext,
    required this.tintColorHex,
  });

  /// Mastery rank (`0..5`).
  final int rank;

  /// Player-facing title (e.g. `Masterwork`).
  final String title;

  /// Additive percentage multiplier applied to currently equipped weapon ATK or
  /// armor DEF (`0.20` = `+20%`). Zero bonus applies when the slot is empty.
  final double gearStatBonus;

  /// Starlight Polish cost to advance to `rank + 1`, or `null` at max rank.
  final int? polishCostToNext;

  /// ARGB tint color applied to modular weapon/headgear layers (`0` = none).
  final int tintColorHex;
}

/// Canonical `Rank 0..5` Weapon & Armor Mastery table specified in GDD §4.9.
class GearMasteryCatalog {
  GearMasteryCatalog._();

  /// Maximum attainable mastery rank per slot.
  static const int maxRank = 5;

  /// Ordered mastery tier definitions (`Rank 0` through `Rank 5`).
  static const List<GearMasteryTier> tiers = <GearMasteryTier>[
    GearMasteryTier(
      rank: 0,
      title: 'Standard',
      gearStatBonus: 0.0,
      polishCostToNext: 1,
      tintColorHex: 0x00000000,
    ),
    GearMasteryTier(
      rank: 1,
      title: 'Fine',
      gearStatBonus: 0.06,
      polishCostToNext: 2,
      tintColorHex: 0xFFE0E6ED,
    ),
    GearMasteryTier(
      rank: 2,
      title: 'Tempered',
      gearStatBonus: 0.12,
      polishCostToNext: 4,
      tintColorHex: 0xFF64B5F6,
    ),
    GearMasteryTier(
      rank: 3,
      title: 'Masterwork',
      gearStatBonus: 0.20,
      polishCostToNext: 7,
      tintColorHex: 0xFFCE93D8,
    ),
    GearMasteryTier(
      rank: 4,
      title: 'Relic-Forged',
      gearStatBonus: 0.30,
      polishCostToNext: 12,
      tintColorHex: 0xFFFFD54F,
    ),
    GearMasteryTier(
      rank: 5,
      title: 'Mythic-Forged',
      gearStatBonus: 0.42,
      polishCostToNext: null,
      tintColorHex: 0xFFFF6EC7,
    ),
  ];

  /// Returns the tier definition for [rank] clamped to `0..5`.
  static GearMasteryTier byRank(int rank) {
    final int clamped = rank.clamp(0, maxRank);
    return tiers[clamped];
  }

  /// Starlight Polish cost to advance from [currentRank] to `currentRank + 1`,
  /// or `null` if already maxed.
  static int? upgradeCost(int currentRank) {
    if (currentRank < 0 || currentRank >= maxRank) {
      return null;
    }
    return tiers[currentRank].polishCostToNext;
  }

  /// Fractional equipped-gear bonus multiplier for [rank] (`0.0..0.42`).
  static double bonusForRank(int rank) => byRank(rank).gearStatBonus;
}
