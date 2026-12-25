import 'dart:math' as math;

/// Origin source for a permanent Town Relic in the Royal Relic Vault (GDD §8.6).
enum RelicSource {
  dungeonBoss,
  curioWagon,
}

/// Immutable definition for a permanent Town Relic that grants town-wide or
/// hero-wide bonuses when equipped on an active Relic Pedestal.
class TownRelicDefinition {
  /// Creates a town relic definition.
  const TownRelicDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.source,
    required this.accentColorHex,
    this.dungeonId,
    this.curioBasePrice = 0,
    this.heroAtkBonus = 0.0,
    this.heroDefHpBonus = 0.0,
    this.xpBonus = 0.0,
    this.salesTaxBonus = 0.0,
    this.goldDropBonus = 0.0,
    this.recoverySpeedBonus = 0.0,
    this.rentBonus = 0.0,
    this.passiveGoldBonus = 0.0,
    this.bossDamageBonus = 0.0,
  });

  /// Canonical relic identifier.
  final String id;

  /// Human-readable display title.
  final String name;

  /// Concise description of the `★1` baseline effect.
  final String description;

  /// Primary acquisition source (Dungeon boss or Curio Wagon).
  final RelicSource source;

  /// Associated dungeon portal ID for [RelicSource.dungeonBoss] drops.
  final String? dungeonId;

  /// Base Treasury gold purchase price in the Traveling Curio Wagon.
  final int curioBasePrice;

  /// ARGB accent color used in UI frames and pedestal badges.
  final int accentColorHex;

  /// Base (`★1`) additive hero Attack bonus (`0.06` = `+6%`).
  final double heroAtkBonus;

  /// Base (`★1`) additive hero Max HP & Defense bonus (`0.06` = `+6%`).
  final double heroDefHpBonus;

  /// Base (`★1`) additive global hero XP bonus.
  final double xpBonus;

  /// Base (`★1`) additive town sales tax cut bonus.
  final double salesTaxBonus;

  /// Base (`★1`) additive monster gold drop bonus.
  final double goldDropBonus;

  /// Base (`★1`) additive Inn/Cottage recovery speed bonus.
  final double recoverySpeedBonus;

  /// Base (`★1`) additive Cottage & Manor rent bonus.
  final double rentBonus;

  /// Base (`★1`) additive passive building income multiplier.
  final double passiveGoldBonus;

  /// Base (`★1`) additive damage bonus vs Elites & Bosses.
  final double bossDamageBonus;
}

/// Aggregated bonuses from all currently equipped Town Relics.
class TownRelicBonuses {
  /// Creates an immutable relic bonus aggregate.
  const TownRelicBonuses({
    this.heroAtkBonus = 0.0,
    this.heroDefHpBonus = 0.0,
    this.xpBonus = 0.0,
    this.salesTaxBonus = 0.0,
    this.goldDropBonus = 0.0,
    this.recoverySpeedBonus = 0.0,
    this.rentBonus = 0.0,
    this.passiveGoldBonus = 0.0,
    this.bossDamageBonus = 0.0,
  });

  /// Zero bonuses when no relics are equipped.
  static const TownRelicBonuses zero = TownRelicBonuses();

  final double heroAtkBonus;
  final double heroDefHpBonus;
  final double xpBonus;
  final double salesTaxBonus;
  final double goldDropBonus;
  final double recoverySpeedBonus;
  final double rentBonus;
  final double passiveGoldBonus;
  final double bossDamageBonus;
}

/// Outcome returned when awarding a copy of a Town Relic into [RelicVaultState].
class RelicAcquireResult {
  /// Creates a relic acquisition result.
  const RelicAcquireResult({
    required this.relicId,
    required this.previousStar,
    required this.newStar,
    required this.totalCopies,
    required this.isOverflow,
    this.overflowGold = 0,
  });

  final String relicId;
  final int previousStar;
  final int newStar;
  final int totalCopies;
  final bool isOverflow;
  final int overflowGold;

  /// Whether this acquisition unlocked the relic for the first time (`0 -> ★1`).
  bool get isNewDiscovery => previousStar == 0 && newStar >= 1;

  /// Whether this duplicate raised the relic's Star Polish tier.
  bool get leveledStar => previousStar > 0 && newStar > previousStar;
}

/// Canonical catalog of 12 permanent Town Relics (`6` Dungeon Boss trophies +
/// `6` Traveling Curio Wagon relics) matching GDD §8.6.
class TownRelicCatalog {
  TownRelicCatalog._();

  /// Total copies required to reach maximum `★5` Star Polish.
  static const int maxCopies = 12;

  /// Bonus Treasury gold granted per duplicate copy received after `★5`.
  static const int overflowGoldReward = 500;

  // ---------------- 6 Dungeon Boss Relics ----------------

  static const TownRelicDefinition boarTusk = TownRelicDefinition(
    id: 'relic_boar_tusk',
    name: 'Gilded Boar Tusk',
    description: '+6% Hero Max HP & Defense (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'boar_alpha_den',
    accentColorHex: 0xFFFFCA28,
    heroDefHpBonus: 0.06,
  );

  static const TownRelicDefinition witchCauldron = TownRelicDefinition(
    id: 'relic_witch_cauldron',
    name: 'Bubbling Witch Cauldron',
    description: '+10% town-wide recovery speed (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'mire_witch_sanctum',
    accentColorHex: 0xFF66BB6A,
    recoverySpeedBonus: 0.10,
  );

  static const TownRelicDefinition wyrmfangBanner = TownRelicDefinition(
    id: 'relic_wyrmfang_banner',
    name: 'Wyrmfang War Banner',
    description: '+6% Hero Attack (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'wyrmfang_citadel',
    accentColorHex: 0xFFFF7043,
    heroAtkBonus: 0.06,
  );

  static const TownRelicDefinition abyssalLantern = TownRelicDefinition(
    id: 'relic_abyssal_lantern',
    name: 'Abyssal Gate Lantern',
    description: '+8% damage vs Elites & Bosses (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'abyssal_gate',
    accentColorHex: 0xFFCE93D8,
    bossDamageBonus: 0.08,
  );

  static const TownRelicDefinition sovereignCrown = TownRelicDefinition(
    id: 'relic_sovereign_crown',
    name: "Sovereign's Crest",
    description: '+5% Hero Attack & +6% global XP (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'regional_apex_citadel',
    accentColorHex: 0xFFFFD54F,
    heroAtkBonus: 0.05,
    xpBonus: 0.06,
  );

  static const TownRelicDefinition voidHourglass = TownRelicDefinition(
    id: 'relic_void_hourglass',
    name: 'Sanctum Void Hourglass',
    description: '+8% Elite/Boss damage & +6% gold drops (scales with ★).',
    source: RelicSource.dungeonBoss,
    dungeonId: 'abyssal_sanctum',
    accentColorHex: 0xFFFF6EC7,
    bossDamageBonus: 0.08,
    goldDropBonus: 0.06,
  );

  // ---------------- 6 Curio Wagon Relics ----------------

  static const TownRelicDefinition gildedAnvil = TownRelicDefinition(
    id: 'relic_gilded_anvil',
    name: 'Gilded Anvil Charm',
    description: '+4% shop sales tax cut (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 350,
    accentColorHex: 0xFFFFB74D,
    salesTaxBonus: 0.04,
  );

  static const TownRelicDefinition cocoaKettle = TownRelicDefinition(
    id: 'relic_cocoa_kettle',
    name: 'Enchanted Cocoa Kettle',
    description: '+12% town-wide recovery speed (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 300,
    accentColorHex: 0xFF81D4FA,
    recoverySpeedBonus: 0.12,
  );

  static const TownRelicDefinition hearthBell = TownRelicDefinition(
    id: 'relic_hearth_bell',
    name: 'Cozy Hearth Bell',
    description: '+15% Cottage & Manor rent tribute (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 400,
    accentColorHex: 0xFFA5D6A7,
    rentBonus: 0.15,
  );

  static const TownRelicDefinition wayfarerAtlas = TownRelicDefinition(
    id: 'relic_wayfarer_atlas',
    name: "Wayfarer's Atlas",
    description: '+8% global hero XP gain (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 450,
    accentColorHex: 0xFF90CAF9,
    xpBonus: 0.08,
  );

  static const TownRelicDefinition merchantLedger = TownRelicDefinition(
    id: 'relic_merchant_ledger',
    name: 'Royal Merchant Ledger',
    description: '+10% passive town income (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 550,
    accentColorHex: 0xFFFFE082,
    passiveGoldBonus: 0.10,
  );

  static const TownRelicDefinition luckyHorseshoe = TownRelicDefinition(
    id: 'relic_lucky_horseshoe',
    name: 'Gilded Clover Horseshoe',
    description: '+10% monster gold drops (scales with ★).',
    source: RelicSource.curioWagon,
    curioBasePrice: 500,
    accentColorHex: 0xFF80CBC4,
    goldDropBonus: 0.10,
  );

  /// Complete ordered catalog of all 12 Town Relics.
  static const List<TownRelicDefinition> all = <TownRelicDefinition>[
    boarTusk,
    witchCauldron,
    wyrmfangBanner,
    abyssalLantern,
    sovereignCrown,
    voidHourglass,
    gildedAnvil,
    cocoaKettle,
    hearthBell,
    wayfarerAtlas,
    merchantLedger,
    luckyHorseshoe,
  ];

  /// Subset offered by the Traveling Curio Wagon.
  static const List<TownRelicDefinition> curioPool = <TownRelicDefinition>[
    gildedAnvil,
    cocoaKettle,
    hearthBell,
    wayfarerAtlas,
    merchantLedger,
    luckyHorseshoe,
  ];

  static final Map<String, TownRelicDefinition> _byId =
      <String, TownRelicDefinition>{
    for (final TownRelicDefinition r in all) r.id: r,
  };

  static final Map<String, TownRelicDefinition> _byDungeonId =
      <String, TownRelicDefinition>{
    for (final TownRelicDefinition r in all)
      if (r.dungeonId != null) r.dungeonId!: r,
  };

  /// Looks up a relic definition by [id], returning `null` if unknown.
  static TownRelicDefinition? byId(String? id) {
    if (id == null || id.isEmpty) {
      return null;
    }
    return _byId[id];
  }

  /// Looks up the signature boss relic for [dungeonId], or `null` if none.
  static TownRelicDefinition? forDungeon(String dungeonId) =>
      _byDungeonId[dungeonId];

  /// Star Polish rank (`0..5`) for [copies] collected (`1 / 2 / 4 / 7 / 12`).
  static int starForCopies(int copies) {
    if (copies >= 12) {
      return 5;
    }
    if (copies >= 7) {
      return 4;
    }
    if (copies >= 4) {
      return 3;
    }
    if (copies >= 2) {
      return 2;
    }
    if (copies >= 1) {
      return 1;
    }
    return 0;
  }

  /// Total copies required to reach the next Star tier above [copies], or
  /// `null` once `★5` (`12` copies) is reached.
  static int? copiesForNextStar(int copies) {
    if (copies < 1) {
      return 1;
    }
    if (copies < 2) {
      return 2;
    }
    if (copies < 4) {
      return 4;
    }
    if (copies < 7) {
      return 7;
    }
    if (copies < 12) {
      return 12;
    }
    return null;
  }

  /// Effect scaling multiplier for [star] (`★1: 1.00x` .. `★5: 2.15x`).
  static double multiplierForStar(int star) {
    return switch (star.clamp(0, 5)) {
      1 => 1.00,
      2 => 1.25,
      3 => 1.50,
      4 => 1.80,
      5 => 2.15,
      _ => 0.0,
    };
  }
}

/// Account-persistent Royal Relic Vault storing owned relic copy counts and
/// the active hot-swappable pedestal loadout (`2..5` slots).
class RelicVaultState {
  /// Creates an empty relic vault state.
  RelicVaultState();

  /// Total collected copies keyed by relic ID (`0..12`).
  final Map<String, int> copiesByRelicId = <String, int>{};

  /// Ordered list of currently equipped active relic IDs.
  final List<String> activeRelicIds = <String>[];

  /// Returns owned copy count for [relicId] (`0` if unowned).
  int copiesOf(String relicId) => copiesByRelicId[relicId] ?? 0;

  /// Returns Star Polish rank (`0..5`) for [relicId].
  int starOf(String relicId) =>
      TownRelicCatalog.starForCopies(copiesOf(relicId));

  /// Whether at least 1 copy of [relicId] is owned.
  bool ownsRelic(String relicId) => copiesOf(relicId) > 0;

  /// Whether [relicId] is currently equipped on an active pedestal.
  bool isEquipped(String relicId) => activeRelicIds.contains(relicId);

  /// Records one copy of [relicId], advancing its Star Polish meter or
  /// returning overflow rewards when already at `★5` (`12` copies).
  RelicAcquireResult addRelicCopy(String relicId) {
    final TownRelicDefinition? def = TownRelicCatalog.byId(relicId);
    if (def == null) {
      return RelicAcquireResult(
        relicId: relicId,
        previousStar: 0,
        newStar: 0,
        totalCopies: 0,
        isOverflow: false,
      );
    }
    final int current = copiesOf(relicId);
    final int prevStar = TownRelicCatalog.starForCopies(current);
    if (current >= TownRelicCatalog.maxCopies) {
      return RelicAcquireResult(
        relicId: relicId,
        previousStar: prevStar,
        newStar: 5,
        totalCopies: TownRelicCatalog.maxCopies,
        isOverflow: true,
        overflowGold: TownRelicCatalog.overflowGoldReward,
      );
    }
    final int next = math.min(TownRelicCatalog.maxCopies, current + 1);
    copiesByRelicId[relicId] = next;
    final int nextStar = TownRelicCatalog.starForCopies(next);
    return RelicAcquireResult(
      relicId: relicId,
      previousStar: prevStar,
      newStar: nextStar,
      totalCopies: next,
      isOverflow: false,
    );
  }

  /// Hot-swaps [relicId] on or off an active pedestal up to [maxSlots].
  /// Returns `true` if the active loadout changed.
  bool toggleEquipRelic(String relicId, int maxSlots) {
    if (!ownsRelic(relicId)) {
      return false;
    }
    if (activeRelicIds.contains(relicId)) {
      activeRelicIds.remove(relicId);
      return true;
    }
    if (activeRelicIds.length >= maxSlots.clamp(0, 5)) {
      return false;
    }
    activeRelicIds.add(relicId);
    return true;
  }

  /// Drops unknown/unowned IDs and trims [activeRelicIds] to [maxSlots].
  void clampActiveSlots(int maxSlots) {
    final int safeMax = maxSlots.clamp(0, 5);
    final Set<String> seen = <String>{};
    activeRelicIds.removeWhere((String id) {
      if (TownRelicCatalog.byId(id) == null || !ownsRelic(id)) {
        return true;
      }
      return !seen.add(id);
    });
    if (activeRelicIds.length > safeMax) {
      activeRelicIds.removeRange(safeMax, activeRelicIds.length);
    }
  }

  /// Replaces vault contents safely from a validated save snapshot.
  void replaceState({
    required Map<String, int> copies,
    required List<String> activeIds,
    required int maxSlots,
  }) {
    copiesByRelicId.clear();
    for (final MapEntry<String, int> entry in copies.entries) {
      if (TownRelicCatalog.byId(entry.key) != null && entry.value > 0) {
        copiesByRelicId[entry.key] =
            entry.value.clamp(1, TownRelicCatalog.maxCopies);
      }
    }
    activeRelicIds
      ..clear()
      ..addAll(activeIds);
    clampActiveSlots(maxSlots);
  }

  /// Computes aggregate bonuses across all currently equipped active relics.
  TownRelicBonuses computeActiveBonuses() {
    if (activeRelicIds.isEmpty) {
      return TownRelicBonuses.zero;
    }
    double atk = 0.0;
    double defHp = 0.0;
    double xp = 0.0;
    double tax = 0.0;
    double gold = 0.0;
    double rec = 0.0;
    double rent = 0.0;
    double passive = 0.0;
    double boss = 0.0;
    for (final String id in activeRelicIds) {
      final TownRelicDefinition? def = TownRelicCatalog.byId(id);
      if (def == null) {
        continue;
      }
      final int star = starOf(id);
      if (star <= 0) {
        continue;
      }
      final double mult = TownRelicCatalog.multiplierForStar(star);
      atk += def.heroAtkBonus * mult;
      defHp += def.heroDefHpBonus * mult;
      xp += def.xpBonus * mult;
      tax += def.salesTaxBonus * mult;
      gold += def.goldDropBonus * mult;
      rec += def.recoverySpeedBonus * mult;
      rent += def.rentBonus * mult;
      passive += def.passiveGoldBonus * mult;
      boss += def.bossDamageBonus * mult;
    }
    return TownRelicBonuses(
      heroAtkBonus: atk,
      heroDefHpBonus: defHp,
      xpBonus: xp,
      salesTaxBonus: tax,
      goldDropBonus: gold,
      recoverySpeedBonus: rec,
      rentBonus: rent,
      passiveGoldBonus: passive,
      bossDamageBonus: boss,
    );
  }
}
