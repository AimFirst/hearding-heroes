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
  });

  /// Unique visitor identifier within this save.
  final String id;

  /// Generated cozy adventurer name (with epithets for Rare+).
  final String name;

  /// Tier-1 base class archetype.
  final HeroRole role;

  /// Cosmetic personality trait driving floating speech barks.
  final PersonalityTrait trait;

  /// Rolled renown rarity tier (`common`..`legendary`).
  final HeroRarity rarity;

  /// Whether the player reserved a room at the Inn for this applicant.
  bool isPinned;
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

  /// Monotonic sequence counter for generated visitor IDs.
  int nextVisitorSeq = 1;

  /// Hard safety ceiling on manual refresh cost.
  static const int maxManualRefreshCost = 50000;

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

  /// Current Treasury gold cost for the next manual Tavern refresh
  /// (`round(baseRefreshCost * refreshCostMultiplier^manualRefreshCount)`).
  int get nextManualRefreshCost {
    final int exponent = manualRefreshCount.clamp(0, 16);
    final num raw =
        config.baseRefreshCost * math.pow(config.refreshCostMultiplier, exponent);
    return raw.round().clamp(0, maxManualRefreshCost);
  }

  /// Rolls an initial batch of [TavernRecruitmentConfig.visitorSlots] visitors
  /// and arms a fresh natural rotation timer.
  void rollInitialVisitors({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
  }) {
    visitors.clear();
    manualRefreshCount = 0;
    _resetRotationTimer();
    _fillUnpinnedSlots(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: classes,
      existingHeroNames: existingHeroNames,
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
    );
    return true;
  }

  /// Replaces all unpinned visitors immediately and increments
  /// [manualRefreshCount]. Leaves [refreshTimerSec] untouched so the escalating
  /// refresh cost resets on the next natural rotation.
  void manualRefresh({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
  }) {
    manualRefreshCount += 1;
    visitors.removeWhere((TavernVisitor v) => !v.isPinned);
    _fillUnpinnedSlots(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: classes,
      existingHeroNames: existingHeroNames,
    );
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
  /// invalid roles, capping pinned visitors, and refilling only if empty.
  void restoreState({
    required List<TavernVisitor> restoredVisitors,
    required double savedRefreshTimerSec,
    required double savedRotationDurationSec,
    required int savedManualRefreshCount,
    required int savedNextVisitorSeq,
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    Iterable<String> existingHeroNames = const <String>[],
  }) {
    final List<HeroRole> roles = eligibleRoles(buildings, classes);
    final Set<HeroRole> allowed = roles.toSet();

    visitors.clear();
    int pinnedCount = 0;
    int maxSeqSeen = math.max(1, savedNextVisitorSeq);
    final Set<String> seenIds = <String>{};

    for (final TavernVisitor v in restoredVisitors) {
      if (visitors.length >= config.visitorSlots) {
        break;
      }
      if (!allowed.contains(v.role) || !seenIds.add(v.id)) {
        continue;
      }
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
    currentRotationDurationSec = savedRotationDurationSec
        .clamp(config.rotationMinSec, config.rotationMaxSec);
    refreshTimerSec = savedRefreshTimerSec.clamp(0.0, config.rotationMaxSec);

    if (visitors.isEmpty) {
      rollInitialVisitors(
        charterStarRank: charterStarRank,
        buildings: buildings,
        classes: classes,
        existingHeroNames: existingHeroNames,
      );
    } else if (refreshTimerSec <= 0.0) {
      _resetRotationTimer();
    }
  }

  /// Rolls a rarity tier strictly according to Charter-scaled odds.
  HeroRarity rollRarity(int charterStarRank) {
    final Map<HeroRarity, double> odds = config.oddsForCharter(charterStarRank);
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

  void _fillUnpinnedSlots({
    required int charterStarRank,
    required Map<String, BuildingState> buildings,
    required Map<HeroRole, HeroClassConfig> classes,
    required Iterable<String> existingHeroNames,
  }) {
    final List<HeroRole> roles = eligibleRoles(buildings, classes);
    if (roles.isEmpty) {
      return;
    }

    final Set<String> usedNames = <String>{
      ...existingHeroNames,
      for (final TavernVisitor v in visitors) v.name,
    };
    final Set<HeroRole> usedRolesInBatch = <HeroRole>{
      for (final TavernVisitor v in visitors) v.role,
    };
    final bool avoidDuplicates = roles.length >= 3;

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

      final HeroRole role = rolePool[_random.nextInt(rolePool.length)];
      usedRolesInBatch.add(role);

      final HeroRarity rarity = rollRarity(charterStarRank);
      final PersonalityTrait trait =
          PersonalityTrait.values[_random.nextInt(PersonalityTrait.values.length)];
      final String name = _generateName(rarity, usedNames);
      usedNames.add(name);

      final int seq = nextVisitorSeq++;
      visitors.add(
        TavernVisitor(
          id: 'visitor_$seq',
          name: name,
          role: role,
          trait: trait,
          rarity: rarity,
        ),
      );
    }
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
        HeroRarity.legendary =>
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
