import 'dart:math' as math;

import 'config.dart';
import 'models.dart';

/// Prospective Tier-1 adventurer currently visiting the Inn Recruitment Board.
class TavernVisitor {
  /// Creates a Tavern visitor applicant.
  TavernVisitor({
    required this.id,
    required this.name,
    required this.role,
    required this.trait,
    required this.rarity,
    this.isPinned = false,
    this.heroicQuirkId,
    this.mythicId,
  });

  /// Unique visitor identifier within this save.
  final String id;

  /// Generated cozy adventurer name (with epithets for Rare+, handcrafted for Mythic).
  final String name;

  /// Tier-1 base class archetype.
  final HeroRole role;

  /// Cosmetic personality trait driving floating speech barks.
  final PersonalityTrait trait;

  /// Rolled renown rarity tier (`common`..`mythic`).
  final HeroRarity rarity;

  /// Whether the player reserved a room at the Inn for this applicant.
  bool isPinned;

  /// Optional rolled Legendary Heroic Quirk or Mythic Signature Quirk ID.
  final String? heroicQuirkId;

  /// Optional handcrafted Mythic unique hero ID from [MythicHeroCatalog].
  final String? mythicId;

  /// Whether this visitor is a named Mythic unique legend.
  bool get isMythic => rarity == HeroRarity.mythic || mythicId != null;

  /// Resolved quirk definition for [heroicQuirkId], or `null` if none.
  HeroicQuirkDefinition? get heroicQuirk =>
      HeroicQuirkCatalog.byId(heroicQuirkId);

  /// Resolved Mythic unique definition for [mythicId], or `null` if not Mythic.
  MythicHeroDefinition? get mythicDef => MythicHeroCatalog.byId(mythicId);
}

/// Pure-Dart deterministic Tavern Recruitment Board controller managing visitor
/// generation, Guild-Hall-gated class pools, natural 45–60s rotations,
/// escalating paid refreshes, 1-slot Pin/Reserve, and GDD §11.6 hiring costs.
class TavernRecruitmentSystem {
  /// Creates a Tavern recruitment system driven by [config] and [random].
  TavernRecruitmentSystem({
    required this.config,
    required math.Random random,
  }) : _random = random;

  /// Active Tavern recruitment configuration.
  final TavernRecruitmentConfig config;

  final math.Random _random;

  /// Current visitors displayed on the Inn Visitor Board.
  final List<TavernVisitor> visitors = <TavernVisitor>[];

  /// Seconds remaining until the next natural visitor rotation.
  double refreshTimerSec = 45.0;

  /// Full duration of the current rotation window in seconds.
  double currentRotationDurationSec = 45.0;

  /// Consecutive manual paid refreshes executed in the current rotation window.
  int manualRefreshCount = 0;

  /// Consecutive manual refreshes toward the Tavern Buzz pity guarantee (`0..threshold`).
  int tavernBuzzCount = 0;

  /// Monotonic sequence counter for generated visitor IDs.
  int nextVisitorSeq = 1;

  /// Hard safety ceiling on manual refresh cost.
  static const int maxManualRefreshCost = 500000;

  static const List<String> _firstNames = <String>[
    'Alden',
    'Lyra',
    'Cedric',
    'Mira',
    'Garrick',
    'Elena',
    'Tomas',
    'Nora',
    'Bram',
    'Sylvia',
    'Oren',
    'Faye',
    'Dorian',
    'Tessa',
    'Corin',
    'Evelyn',
    'Rowan',
    'Clara',
    'Milo',
    'Briar',
    'Hugh',
    'Juniper',
    'Felix',
    'Wren',
  ];

  static const List<String> _lastNames = <String>[
    'Hearth',
    'Windstep',
    'Ironwood',
    'Dawnbloom',
    'Stone',
    'Brightbow',
    'Sunwarden',
    'Frostweave',
    'Oakshield',
    'Starling',
    'Emberhand',
    'Meadowbrook',
    'Silverleaf',
    'Goldcrest',
    'Mossfoot',
    'Highwater',
  ];

  static const List<String> _rareTitles = <String>[
    'Vigilant',
    'Stalwart',
    'Swift',
    'Kindhearted',
    'Clever',
    'Keen-Eyed',
    'Brightblade',
    'Silver-Tongued',
  ];

  static const List<String> _epicEpithets = <String>[
    'the Storm-Warden',
    'of Golden Vale',
    'the Dawnseeker',
    'the Spell-Breaker',
    'of Highspire',
    'the Briar-Born',
    'the Shield-Bearer',
    'of Starfall',
  ];

  static const List<String> _legendaryHonorifics = <String>[
    'Sir',
    'Lady',
    'Archon',
    'Warden',
    'Champion',
    'Saint',
  ];

  static const List<String> _legendaryEpithets = <String>[
    'Light of the Frontier',
    'Scourge of Shadows',
    'Bane of Wyrms',
    'Crown-Sworn Legend',
    'Voice of the Dawn',
    'First of the Charter',
  ];

  /// Returns distinct Tier-1 [HeroRole]s whose corresponding Guild Hall
  /// (`BuildingKind.guild`) is constructed in town. Falls back to `[squire]`
  /// if no guild halls exist yet.
  List<HeroRole> eligibleRoles(
    Map<String, BuildingState> buildings,
    Map<HeroRole, HeroClassConfig> classes,
  ) {
    const List<HeroRole> order = <HeroRole>[
      HeroRole.squire,
      HeroRole.apprentice,
      HeroRole.scout,
      HeroRole.acolyte,
    ];
    final Set<HeroRole> built = <HeroRole>{};
    for (final BuildingState b in buildings.values) {
      if (b.kind == BuildingKind.guild && b.guildClass != null) {
        built.add(b.guildClass!);
      }
    }
    final List<HeroRole> result = <HeroRole>[
      for (final HeroRole role in order)
        if (built.contains(role) && classes.containsKey(role)) role,
    ];
    if (result.isEmpty) {
      if (classes.containsKey(HeroRole.squire)) {
        return const <HeroRole>[HeroRole.squire];
      }
      if (classes.isNotEmpty) {
        return <HeroRole>[classes.keys.first];
      }
    }
    return result;
  }

  /// Computes the starting level for a recruit of [rarity] accounting for the
  /// 3★ Guild Training Yard (`Lv. 5`) and rarity bonus levels (Legendary `+1`).
  int startingLevelFor(
    HeroRarity rarity, {
    required int charterStarRank,
    required bool hasTrainingYard,
  }) {
    final int base = (charterStarRank >= 3 && hasTrainingYard) ? 5 : 1;
    return base + config.tierConfig(rarity).bonusStartingLevels;
  }

  /// Computes the GDD §11.6 hiring fee in Treasury gold for [rarity] given
  /// [currentRosterCount].
  int computeHireCost({
    required HeroRarity rarity,
    required int currentRosterCount,
  }) {
    final int extraSlots =
        math.max(0, currentRosterCount - config.starterRosterFloor);
    final double scale = 1.0 + extraSlots * config.rosterSizeCostStep;
    final double mult = config.tierConfig(rarity).hireCostMultiplier;
    return math.max(0, (config.baseHireCost * scale * mult).round());
  }

  /// Current Treasury gold cost for the next manual Tavern refresh at
  /// [charterStarRank] (`round(base(star) * refreshCostMultiplier^manualRefreshCount * (1 - discountRatio))`).
  int nextManualRefreshCostForCharter(
    int charterStarRank, {
    double discountRatio = 0.0,
  }) {
    final int base = config.baseRefreshCostForCharter(charterStarRank);
    final int exponent = manualRefreshCount.clamp(0, 16);
    final double disc = discountRatio.clamp(0.0, 0.25);
    final num raw =
        base * math.pow(config.refreshCostMultiplier, exponent) * (1.0 - disc);
    return raw.round().clamp(0, maxManualRefreshCost);
  }

  /// Current Treasury gold cost for the next manual refresh at Charter `1★`.
  int get nextManualRefreshCost => nextManualRefreshCostForCharter(1);

  /// Whether an unpinned Mythic unique visitor is currently waiting on the board.
  bool get hasUnpinnedMythic =>
      visitors.any((TavernVisitor v) => v.isMythic && !v.isPinned);

  /// Rolls an initial batch of [TavernRecruitmentConfig.visitorSlots] visitors
  /// and arms a fresh natural rotation timer.
  void rollInitialVisitors({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
    Set<String> excludedMythicIds = const <String>{},
    double luckBonus = 0.0,
  }) {
    visitors.clear();
    manualRefreshCount = 0;
    _resetRotationTimer();
    _fillUnpinnedSlots(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: classes,
      existingHeroNames: existingHeroNames,
      excludedMythicIds: excludedMythicIds,
      luckBonus: luckBonus,
    );
  }

  /// Advances the natural 45–60s visitor rotation timer. When the timer hits
  /// `0`, resets [manualRefreshCount] to `0`, preserves any pinned visitor, and
  /// replaces all unpinned slots.
  ///
  /// Returns `true` when a natural rotation occurred.
  bool tick({
    required double dt,
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
    Set<String> excludedMythicIds = const <String>{},
    double luckBonus = 0.0,
  }) {
    if (dt <= 0.0) {
      return false;
    }
    refreshTimerSec -= dt;
    if (refreshTimerSec > 0.0) {
      return false;
    }
    manualRefreshCount = 0;
    _resetRotationTimer();
    visitors.removeWhere((TavernVisitor v) => !v.isPinned);
    _fillUnpinnedSlots(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: classes,
      existingHeroNames: existingHeroNames,
      excludedMythicIds: excludedMythicIds,
      luckBonus: luckBonus,
    );
    return true;
  }

  /// Replaces all unpinned visitors immediately, increments [manualRefreshCount]
  /// and [tavernBuzzCount], and enforces the Charter-scaled Tavern Buzz pity
  /// guarantee (`1★`: Rare+, `2★–3★`: Epic+, `4★–5★`: Legendary+) on the
  /// [TavernRecruitmentConfig.buzzPityThreshold]-th consecutive manual refresh.
  /// Resets [tavernBuzzCount] to `0` whenever a new roll meets or exceeds the
  /// featured tier (naturally or via pity).
  void manualRefresh({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
    Set<String> excludedMythicIds = const <String>{},
    double luckBonus = 0.0,
  }) {
    manualRefreshCount += 1;
    tavernBuzzCount += 1;
    final HeroRarity pityTier = config.buzzPityRarityForCharter(charterStarRank);
    final bool triggerPity = tavernBuzzCount >= config.buzzPityThreshold;

    visitors.removeWhere((TavernVisitor v) => !v.isPinned);
    final List<TavernVisitor> added = _fillUnpinnedSlots(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: classes,
      existingHeroNames: existingHeroNames,
      excludedMythicIds: excludedMythicIds,
      guaranteedMinRarity: triggerPity ? pityTier : null,
      luckBonus: luckBonus,
    );
    if (added.any((TavernVisitor v) => v.rarity.index >= pityTier.index)) {
      tavernBuzzCount = 0;
    }
  }

  /// Toggles pin/reserve status for [visitorId]. At most
  /// [TavernRecruitmentConfig.maxPinnedVisitors] applicant(s) may be pinned;
  /// pinning a new visitor unpins any previously pinned visitor.
  bool togglePin(String visitorId) {
    if (config.maxPinnedVisitors <= 0) {
      return false;
    }
    TavernVisitor? target;
    for (final TavernVisitor v in visitors) {
      if (v.id == visitorId) {
        target = v;
        break;
      }
    }
    if (target == null) {
      return false;
    }
    if (target.isPinned) {
      target.isPinned = false;
      return true;
    }
    int currentlyPinned =
        visitors.where((TavernVisitor v) => v.isPinned).length;
    if (currentlyPinned >= config.maxPinnedVisitors) {
      for (final TavernVisitor v in visitors) {
        if (v.isPinned) {
          v.isPinned = false;
          currentlyPinned -= 1;
          if (currentlyPinned < config.maxPinnedVisitors) {
            break;
          }
        }
      }
    }
    target.isPinned = true;
    return true;
  }

  /// Finds and removes the visitor with [visitorId], returning it for hiring.
  TavernVisitor? takeVisitor(String visitorId) {
    for (int i = 0; i < visitors.length; i++) {
      if (visitors[i].id == visitorId) {
        return visitors.removeAt(i);
      }
    }
    return null;
  }

  /// Returns the visitor matching [visitorId], or `null` if absent.
  TavernVisitor? findById(String visitorId) {
    for (final TavernVisitor v in visitors) {
      if (v.id == visitorId) {
        return v;
      }
    }
    return null;
  }

  /// Restores persisted Tavern board state from a save snapshot, sanitizing
  /// invalid roles, duplicate Mythic IDs, capping pinned visitors, and
  /// refilling only if empty.
  void restoreState({
    required List<TavernVisitor> restoredVisitors,
    required double savedRefreshTimerSec,
    required double savedRotationDurationSec,
    required int savedManualRefreshCount,
    required int savedNextVisitorSeq,
    int savedTavernBuzzCount = 0,
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
    Set<String> excludedMythicIds = const <String>{},
  }) {
    final List<HeroRole> roles = eligibleRoles(buildings, classes);
    final Set<HeroRole> allowed = roles.toSet();

    visitors.clear();
    int pinnedCount = 0;
    int maxSeqSeen = math.max(1, savedNextVisitorSeq);
    final Set<String> seenIds = <String>{};
    final Set<String> seenMythicIds = Set<String>.from(excludedMythicIds);

    for (final TavernVisitor v in restoredVisitors) {
      if (visitors.length >= config.visitorSlots) {
        break;
      }
      if (!allowed.contains(v.role) || !seenIds.add(v.id)) {
        continue;
      }
      final String? mId = v.mythicId;
      if (mId != null) {
        if (MythicHeroCatalog.byId(mId) == null || !seenMythicIds.add(mId)) {
          continue;
        }
      }
      final String? qId = v.heroicQuirkId;
      final String? validQuirkId =
          HeroicQuirkCatalog.byId(qId) != null ? qId : null;
      final bool allowPin = v.isPinned && pinnedCount < config.maxPinnedVisitors;
      if (allowPin) {
        pinnedCount += 1;
      }
      visitors.add(
        TavernVisitor(
          id: v.id,
          name: v.name,
          role: v.role,
          trait: v.trait,
          rarity: v.rarity,
          isPinned: allowPin,
          heroicQuirkId: validQuirkId,
          mythicId: mId,
        ),
      );
      final int idx = v.id.lastIndexOf('_');
      if (idx >= 0 && idx + 1 < v.id.length) {
        final int? parsed = int.tryParse(v.id.substring(idx + 1));
        if (parsed != null && parsed >= maxSeqSeen) {
          maxSeqSeen = parsed + 1;
        }
      }
    }

    nextVisitorSeq = maxSeqSeen;
    manualRefreshCount = math.max(0, savedManualRefreshCount);
    tavernBuzzCount =
        savedTavernBuzzCount.clamp(0, config.buzzPityThreshold);
    currentRotationDurationSec = savedRotationDurationSec
        .clamp(config.rotationMinSec, config.rotationMaxSec);
    refreshTimerSec = savedRefreshTimerSec.clamp(0.0, config.rotationMaxSec);

    if (visitors.isEmpty) {
      rollInitialVisitors(
        charterStarRank: charterStarRank,
        buildings: buildings,
        classes: classes,
        existingHeroNames: existingHeroNames,
        excludedMythicIds: excludedMythicIds,
      );
    } else if (refreshTimerSec <= 0.0) {
      _resetRotationTimer();
    }
  }

  /// Rolls a rarity tier according to Charter-scaled odds plus optional
  /// [luckBonus] shifted from Common into eligible Rare/Epic/Legendary tiers
  /// (never introducing Legendary at `1★` and leaving Mythic untouched).
  HeroRarity rollRarity(int charterStarRank, {double luckBonus = 0.0}) {
    final Map<HeroRarity, double> base = config.oddsForCharter(charterStarRank);
    final Map<HeroRarity, double> odds = Map<HeroRarity, double>.from(base);
    final double clampedLuck = luckBonus.clamp(0.0, 0.05);
    if (clampedLuck > 0.0) {
      final double availableCommon = odds[HeroRarity.common] ?? 0.0;
      final double shift = math.min(availableCommon, clampedLuck);
      if (shift > 0.0) {
        const Map<HeroRarity, double> shares = <HeroRarity, double>{
          HeroRarity.rare: 0.55,
          HeroRarity.epic: 0.30,
          HeroRarity.legendary: 0.15,
        };
        double weightSum = 0.0;
        for (final MapEntry<HeroRarity, double> e in shares.entries) {
          if ((odds[e.key] ?? 0.0) > 0.0) {
            weightSum += e.value;
          }
        }
        if (weightSum > 0.0) {
          odds[HeroRarity.common] = availableCommon - shift;
          for (final MapEntry<HeroRarity, double> e in shares.entries) {
            if ((odds[e.key] ?? 0.0) > 0.0) {
              odds[e.key] = (odds[e.key] ?? 0.0) + shift * (e.value / weightSum);
            }
          }
        }
      }
    }
    final double roll = _random.nextDouble();
    double cumulative = 0.0;
    for (final HeroRarity r in HeroRarity.values) {
      cumulative += odds[r] ?? 0.0;
      if (roll < cumulative) {
        return r;
      }
    }
    return HeroRarity.common;
  }

  void _resetRotationTimer() {
    final double span = math.max(0.0, config.rotationMaxSec - config.rotationMinSec);
    final double duration = config.rotationMinSec + _random.nextDouble() * span;
    currentRotationDurationSec = duration;
    refreshTimerSec = duration;
  }

  List<TavernVisitor> _fillUnpinnedSlots({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    required Iterable<String> existingHeroNames,
    Set<String> excludedMythicIds = const <String>{},
    HeroRarity? guaranteedMinRarity,
    double luckBonus = 0.0,
  }) {
    final List<HeroRole> roles = eligibleRoles(buildings, classes);
    if (roles.isEmpty) {
      return const <TavernVisitor>[];
    }

    final Set<String> usedNames = <String>{
      ...existingHeroNames,
      for (final TavernVisitor v in visitors) v.name,
    };
    final Set<String> usedMythicIds = <String>{
      ...excludedMythicIds,
      for (final TavernVisitor v in visitors)
        if (v.mythicId != null) v.mythicId!,
    };
    final Set<HeroRole> usedRolesInBatch = <HeroRole>{
      for (final TavernVisitor v in visitors) v.role,
    };
    final bool avoidDuplicates = roles.length >= 3;
    final List<TavernVisitor> added = <TavernVisitor>[];
    bool pityApplied = false;

    while (visitors.length < config.visitorSlots) {
      final List<HeroRole> rolePool;
      if (avoidDuplicates) {
        final List<HeroRole> unused = roles
            .where((HeroRole r) => !usedRolesInBatch.contains(r))
            .toList(growable: false);
        rolePool = unused.isNotEmpty ? unused : roles;
      } else {
        rolePool = roles;
      }

      HeroRole role = rolePool[_random.nextInt(rolePool.length)];
      HeroRarity rarity = rollRarity(charterStarRank, luckBonus: luckBonus);

      // Apply Tavern Buzz pity guarantee on the first newly rolled slot if
      // needed (never promoting into Mythic).
      if (guaranteedMinRarity != null && !pityApplied) {
        final HeroRarity cappedMin = guaranteedMinRarity == HeroRarity.mythic
            ? HeroRarity.legendary
            : guaranteedMinRarity;
        if (rarity.index < cappedMin.index) {
          rarity = cappedMin;
        }
        pityApplied = true;
      }

      PersonalityTrait trait =
          PersonalityTrait.values[_random.nextInt(PersonalityTrait.values.length)];
      String name;
      String? heroicQuirkId;
      String? mythicId;

      if (rarity == HeroRarity.mythic) {
        final MythicHeroDefinition? mythic = _pickAvailableMythic(
          preferredRole: role,
          eligibleRoles: roles,
          usedMythicIds: usedMythicIds,
        );
        if (mythic != null) {
          role = mythic.role;
          name = mythic.name;
          trait = mythic.trait;
          heroicQuirkId = mythic.signatureQuirkId;
          mythicId = mythic.id;
          usedMythicIds.add(mythic.id);
        } else {
          // Pool exhausted — gracefully downgrade to Legendary so duplicates never happen.
          rarity = HeroRarity.legendary;
          heroicQuirkId = _rollLegendaryQuirkId();
          name = _generateName(rarity, usedNames);
        }
      } else {
        if (rarity == HeroRarity.legendary) {
          heroicQuirkId = _rollLegendaryQuirkId();
        }
        name = _generateName(rarity, usedNames);
      }

      usedRolesInBatch.add(role);
      usedNames.add(name);

      final int seq = nextVisitorSeq++;
      final TavernVisitor visitor = TavernVisitor(
        id: 'visitor_$seq',
        name: name,
        role: role,
        trait: trait,
        rarity: rarity,
        heroicQuirkId: heroicQuirkId,
        mythicId: mythicId,
      );
      visitors.add(visitor);
      added.add(visitor);
    }
    return added;
  }

  /// Picks an unrecruited Mythic unique hero from an eligible Guild Hall role,
  /// preferring [preferredRole] before falling back to any eligible role.
  MythicHeroDefinition? _pickAvailableMythic({
    required HeroRole preferredRole,
    required List<HeroRole> eligibleRoles,
    required Set<String> usedMythicIds,
  }) {
    final List<MythicHeroDefinition> preferred = MythicHeroCatalog.all
        .where(
          (MythicHeroDefinition m) =>
              m.role == preferredRole && !usedMythicIds.contains(m.id),
        )
        .toList(growable: false);
    if (preferred.isNotEmpty) {
      return preferred[_random.nextInt(preferred.length)];
    }
    final Set<HeroRole> allowed = eligibleRoles.toSet();
    final List<MythicHeroDefinition> fallback = MythicHeroCatalog.all
        .where(
          (MythicHeroDefinition m) =>
              allowed.contains(m.role) && !usedMythicIds.contains(m.id),
        )
        .toList(growable: false);
    if (fallback.isNotEmpty) {
      return fallback[_random.nextInt(fallback.length)];
    }
    return null;
  }

  String _rollLegendaryQuirkId() {
    const List<HeroicQuirkDefinition> pool = HeroicQuirkCatalog.legendaryPool;
    return pool[_random.nextInt(pool.length)].id;
  }

  String _generateName(HeroRarity rarity, Set<String> usedNames) {
    for (int attempt = 0; attempt < 16; attempt++) {
      final String first = _firstNames[_random.nextInt(_firstNames.length)];
      final String candidate = switch (rarity) {
        HeroRarity.common =>
          '$first ${_lastNames[_random.nextInt(_lastNames.length)]}',
        HeroRarity.rare =>
          '$first the ${_rareTitles[_random.nextInt(_rareTitles.length)]}',
        HeroRarity.epic =>
          '$first ${_epicEpithets[_random.nextInt(_epicEpithets.length)]}',
        HeroRarity.legendary || HeroRarity.mythic =>
          '${_legendaryHonorifics[_random.nextInt(_legendaryHonorifics.length)]} '
              '$first, '
              '${_legendaryEpithets[_random.nextInt(_legendaryEpithets.length)]}',
      };
      if (!usedNames.contains(candidate)) {
        return candidate;
      }
    }
    final String fallbackFirst = _firstNames[_random.nextInt(_firstNames.length)];
    return '$fallbackFirst ${_lastNames[_random.nextInt(_lastNames.length)]}';
  }
}
