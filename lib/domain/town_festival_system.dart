import 'dart:math' as math;

/// Timed town-wide festivities hosted at the Royal Festival Pavilion.
enum TownFestivalKind {
  heroicFeast,
  marketDay,
  festivalOfValor,
  starlightLure,
}

/// Immutable configuration for a [TownFestivalKind].
class TownFestivalDefinition {
  /// Creates a town festival definition.
  const TownFestivalDefinition({
    required this.kind,
    required this.name,
    required this.description,
    required this.goldCost,
    required this.baseDurationSec,
    required this.cooldownSec,
    this.bossShardCost = 0,
    this.xpBonus = 0.0,
    this.maxHpBonus = 0.0,
    this.atkBonus = 0.0,
    this.speedBonus = 0.0,
    this.salesTaxBonus = 0.0,
    this.bagThresholdMult = 1.0,
    this.goldDropBonus = 0.0,
    this.summonsGoldenWilds = false,
  });

  final TownFestivalKind kind;
  final String name;
  final String description;
  final int goldCost;
  final int bossShardCost;
  final double baseDurationSec;
  final double cooldownSec;
  final double xpBonus;
  final double maxHpBonus;
  final double atkBonus;
  final double speedBonus;
  final double salesTaxBonus;
  final double bagThresholdMult;
  final double goldDropBonus;
  final bool summonsGoldenWilds;
}

/// Canonical catalog of Royal Festival Pavilion timed events.
class TownFestivalCatalog {
  TownFestivalCatalog._();

  static const TownFestivalDefinition heroicFeast = TownFestivalDefinition(
    kind: TownFestivalKind.heroicFeast,
    name: 'Heroic Feast',
    description: '+25% Hero XP & +15% Max HP for 2m.',
    goldCost: 350,
    baseDurationSec: 120.0,
    cooldownSec: 180.0,
    xpBonus: 0.25,
    maxHpBonus: 0.15,
  );

  static const TownFestivalDefinition marketDay = TownFestivalDefinition(
    kind: TownFestivalKind.marketDay,
    name: 'Market Day',
    description: '+15% sales tax & faster town shopping trips for 90s.',
    goldCost: 300,
    baseDurationSec: 90.0,
    cooldownSec: 180.0,
    salesTaxBonus: 0.15,
    bagThresholdMult: 0.50,
  );

  static const TownFestivalDefinition festivalOfValor = TownFestivalDefinition(
    kind: TownFestivalKind.festivalOfValor,
    name: 'Festival of Valor',
    description: '+25% Hero ATK & +15% Move/Attack Speed for 90s.',
    goldCost: 1200,
    bossShardCost: 5,
    baseDurationSec: 90.0,
    cooldownSec: 240.0,
    atkBonus: 0.25,
    speedBonus: 0.15,
  );

  static const TownFestivalDefinition starlightLure = TownFestivalDefinition(
    kind: TownFestivalKind.starlightLure,
    name: 'Starlight Lure',
    description: 'Summons a Golden Wilds sighting & +20% gold drops (1h CD).',
    goldCost: 2500,
    bossShardCost: 12,
    baseDurationSec: 60.0,
    cooldownSec: 3600.0,
    goldDropBonus: 0.20,
    summonsGoldenWilds: true,
  );

  /// All available town festivals in display order.
  static const List<TownFestivalDefinition> all = <TownFestivalDefinition>[
    heroicFeast,
    marketDay,
    festivalOfValor,
    starlightLure,
  ];

  /// Looks up the definition for [kind].
  static TownFestivalDefinition byKind(TownFestivalKind kind) => switch (kind) {
        TownFestivalKind.heroicFeast => heroicFeast,
        TownFestivalKind.marketDay => marketDay,
        TownFestivalKind.festivalOfValor => festivalOfValor,
        TownFestivalKind.starlightLure => starlightLure,
      };
}

/// Pure-Dart state machine managing Royal Festival Pavilion active buffs & cooldowns.
class TownFestivalSystem {
  /// Creates an idle festival system.
  TownFestivalSystem();

  /// Currently running festival, or `null` if none is active.
  TownFestivalKind? activeFestival;

  /// Remaining seconds on the active festival.
  double activeRemainingSec = 0.0;

  /// Total duration in seconds of the active festival.
  double activeTotalSec = 0.0;

  /// Per-festival remaining cooldown seconds.
  final Map<TownFestivalKind, double> cooldownsRemaining =
      <TownFestivalKind, double>{};

  /// Definition of the currently active festival, if any.
  TownFestivalDefinition? get activeDefinition => activeFestival != null
      ? TownFestivalCatalog.byKind(activeFestival!)
      : null;

  /// Active XP bonus fraction (`0.0` when idle).
  double get xpBonus => activeDefinition?.xpBonus ?? 0.0;

  /// Active hero Max HP bonus fraction (`0.0` when idle).
  double get maxHpBonus => activeDefinition?.maxHpBonus ?? 0.0;

  /// Active hero Attack bonus fraction (`0.0` when idle).
  double get atkBonus => activeDefinition?.atkBonus ?? 0.0;

  /// Active hero Move/Attack Speed bonus fraction (`0.0` when idle).
  double get speedBonus => activeDefinition?.speedBonus ?? 0.0;

  /// Active shop sales tax bonus fraction (`0.0` when idle).
  double get salesTaxBonus => activeDefinition?.salesTaxBonus ?? 0.0;

  /// Active patrol bag-return threshold multiplier (`1.0` when idle).
  double get bagThresholdMultiplier => activeDefinition?.bagThresholdMult ?? 1.0;

  /// Active monster gold drop bonus fraction (`0.0` when idle).
  double get goldDropBonus => activeDefinition?.goldDropBonus ?? 0.0;

  /// Remaining cooldown in seconds for [kind].
  double cooldownFor(TownFestivalKind kind) =>
      cooldownsRemaining[kind] ?? 0.0;

  /// Resets all active timers and cooldowns (used on Prestige reset).
  void reset() {
    activeFestival = null;
    activeRemainingSec = 0.0;
    activeTotalSec = 0.0;
    cooldownsRemaining.clear();
  }

  /// Advances active festival and cooldown timers by [dt] seconds.
  void tick(double dt) {
    if (dt <= 0.0) {
      return;
    }
    if (activeFestival != null) {
      activeRemainingSec = math.max(0.0, activeRemainingSec - dt);
      if (activeRemainingSec <= 0.0) {
        activeFestival = null;
        activeTotalSec = 0.0;
      }
    }
    for (final TownFestivalKind kind in TownFestivalKind.values) {
      final double rem = cooldownsRemaining[kind] ?? 0.0;
      if (rem > 0.0) {
        final double next = math.max(0.0, rem - dt);
        if (next <= 0.0) {
          cooldownsRemaining.remove(kind);
        } else {
          cooldownsRemaining[kind] = next;
        }
      }
    }
  }

  /// Whether [kind] can currently be started.
  bool canStart(
    TownFestivalKind kind, {
    required int treasuryGold,
    int bossShards = 0,
    required bool hasPavilion,
  }) {
    if (!hasPavilion || activeFestival != null) {
      return false;
    }
    if (cooldownFor(kind) > 0.0) {
      return false;
    }
    final TownFestivalDefinition def = TownFestivalCatalog.byKind(kind);
    return treasuryGold >= def.goldCost && bossShards >= def.bossShardCost;
  }

  /// Starts [kind], scaling duration by [durationBonus] (`festival_lanterns`).
  TownFestivalDefinition startFestival(
    TownFestivalKind kind, {
    required double durationBonus,
  }) {
    final TownFestivalDefinition def = TownFestivalCatalog.byKind(kind);
    final double total =
        def.baseDurationSec * (1.0 + math.max(0.0, durationBonus));
    activeFestival = kind;
    activeTotalSec = total;
    activeRemainingSec = total;
    cooldownsRemaining[kind] = def.cooldownSec;
    return def;
  }

  /// Restores persisted festival state safely from a save snapshot.
  void restoreState({
    required TownFestivalKind? savedActiveFestival,
    required double savedActiveRemainingSec,
    required double savedActiveTotalSec,
    required Map<TownFestivalKind, double> savedCooldowns,
  }) {
    if (savedActiveFestival != null && savedActiveRemainingSec > 0.0) {
      activeFestival = savedActiveFestival;
      activeRemainingSec = savedActiveRemainingSec;
      activeTotalSec = math.max(savedActiveTotalSec, savedActiveRemainingSec);
    } else {
      activeFestival = null;
      activeRemainingSec = 0.0;
      activeTotalSec = 0.0;
    }
    cooldownsRemaining.clear();
    savedCooldowns.forEach((TownFestivalKind k, double v) {
      if (v > 0.0) {
        cooldownsRemaining[k] = v;
      }
    });
  }
}
