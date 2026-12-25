import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'models.dart';
import 'skill_tree.dart';

/// Progression tier classifying Set-Piece, Apex Sovereign, and Abyssal raids.
enum DungeonTier {
  standard,
  apexSovereign,
  abyssalEndgame,
}

/// Visual effect categories rendered inside the 2D side-scroller dungeon view.
enum DungeonVfxKind {
  slashArc,
  arrow,
  arcaneBolt,
  holySmite,
  fireball,
  frostNova,
  healBurst,
  aegisRing,
  bossSkill,
  damageEnemy,
  critEnemy,
  damageHero,
  statusBanner,
}

/// Bounded pure-Dart transient VFX item inside an active Set-Piece Dungeon.
class DungeonVisualEffect {
  /// Creates a dungeon chamber visual effect.
  DungeonVisualEffect({
    required this.kind,
    required this.startPos,
    required this.endPos,
    required this.text,
    required this.durationSec,
    required this.colorHex,
    this.elapsedSec = 0.0,
  });

  /// Effect category controlling how the side-scroller renders this item.
  final DungeonVfxKind kind;

  /// Chamber-space origin coordinates (`[0..360] x [0..240]`).
  final Vector2 startPos;

  /// Chamber-space destination coordinates (`[0..360] x [0..240]`).
  final Vector2 endPos;

  /// Optional floating damage, heal, or banner label.
  final String text;

  /// Total effect lifetime in seconds.
  final double durationSec;

  /// Elapsed time in seconds since creation.
  double elapsedSec;

  /// ARGB accent color hex.
  final int colorHex;

  /// Normalized progress in `[0.0, 1.0]`.
  double get progress =>
      durationSec > 0.0 ? (elapsedSec / durationSec).clamp(0.0, 1.0) : 1.0;

  /// Whether this effect has finished its animation duration.
  bool get isExpired => elapsedSec >= durationSec;
}

/// Immutable spawn entry inside one chamber of a Set-Piece Dungeon.
class DungeonEnemySpawnConfig {
  /// Creates a dungeon enemy spawn entry.
  const DungeonEnemySpawnConfig({
    required this.archetypeId,
    required this.count,
    this.isBoss = false,
  });

  final String archetypeId;
  final int count;
  final bool isBoss;
}

/// Immutable room layout for a Set-Piece Dungeon chamber.
class DungeonRoomConfig {
  /// Creates a dungeon room definition.
  const DungeonRoomConfig({
    required this.roomIndex,
    required this.name,
    required this.spawns,
  });

  final int roomIndex;
  final String name;
  final List<DungeonEnemySpawnConfig> spawns;
}

/// Immutable blueprint for a Set-Piece Dungeon Portal on the Perimeter Wilds.
class DungeonConfig {
  /// Creates a Set-Piece Dungeon definition.
  const DungeonConfig({
    required this.id,
    required this.name,
    required this.bossId,
    required this.bossName,
    required this.bossMechanicSummary,
    required this.recommendedLevel,
    required this.requiredCharterStar,
    required this.bossShardReward,
    required this.partyGoldReward,
    required this.position,
    required this.rooms,
    this.maxPartySize = 4,
    this.musterDurationSec = 30.0,
    this.cooldownDurationSec = 12.0,
    this.accentColorHex = 0xFFFFB74D,
    this.tier = DungeonTier.standard,
    this.crownSealReward = 0,
    this.requiresApexDefeated = false,
  });

  final String id;
  final String name;
  final String bossId;
  final String bossName;
  final String bossMechanicSummary;
  final int recommendedLevel;
  final int requiredCharterStar;
  final int bossShardReward;
  final int partyGoldReward;
  final Vector2 position;
  final List<DungeonRoomConfig> rooms;
  final int maxPartySize;
  final double musterDurationSec;
  final double cooldownDurationSec;
  final int accentColorHex;
  final DungeonTier tier;
  final int crownSealReward;
  final bool requiresApexDefeated;
}

/// Mutable runtime state of a Set-Piece Dungeon Portal and any active raid.
class DungeonPortalState {
  /// Creates a runtime portal state from [config].
  DungeonPortalState({
    required this.config,
    required this.isUnlocked,
  }) : position = config.position.clone();

  /// Immutable blueprint driving this dungeon.
  final DungeonConfig config;

  /// World coordinates of the dungeon portal entrance (moves outward if
  /// expanded town walls ever approach it).
  final Vector2 position;

  /// Whether the Town Charter Star requirement has unlocked this portal.
  bool isUnlocked;

  /// Current lifecycle state (`idle`, `mustering`, `inProgress`, `cooldown`).
  DungeonStatus status = DungeonStatus.idle;

  /// Countdown timer in seconds for mustering or post-clear cooldown.
  double timerSec = 0.0;

  /// Cumulative number of victorious boss clears for this dungeon.
  int clearCount = 0;

  /// Treasury incentive gold committed to the active Expedition Call.
  int bonusIncentiveGold = 0;

  /// Participating hero IDs assigned to this expedition.
  final List<String> partyHeroIds = <String>[];

  /// Living & downed enemies inside the currently active chamber.
  final List<MonsterEntity> roomEnemies = <MonsterEntity>[];

  /// Active 1-based chamber index while [status] is [DungeonStatus.inProgress].
  int currentRoomNumber = 0;

  /// Breather countdown between cleared rooms for Cleric revives.
  double interRoomPauseSec = 0.0;

  /// Combat time elapsed in the active chamber (drives Boss Fury soft-enrage).
  double roomCombatElapsedSec = 0.0;

  /// Current Boss Fury soft-enrage stacks (`0..6`) in the final chamber.
  int bossFuryStacks = 0;

  /// Continuous animation clock (seconds) while an expedition is in progress.
  double elapsedAnimSec = 0.0;

  /// Cumulative horizontal side-scroll distance in logical pixels.
  double scrollDistance = 0.0;

  /// Active transient visual effects inside the current chamber.
  final List<DungeonVisualEffect> activeEffects = <DungeonVisualEffect>[];

  /// Human-readable live summary shown in the Dungeon inspection drawer.
  String statusSummary = 'Awaiting Expedition Horn';

  /// Logical chamber dimensions used for autonomous positioning inside a room.
  static const double chamberWidth = 360.0;
  static const double chamberHeight = 240.0;

  /// Duration of the inter-room advance transition pause.
  static const double interRoomPauseDuration = 1.8;

  /// Hard upper bound on concurrent chamber VFX to keep rendering O(1).
  static const int maxActiveEffects = 24;

  /// Active chamber display name, or empty string when not inside a room.
  String get currentRoomName {
    if (currentRoomNumber >= 1 && currentRoomNumber <= config.rooms.length) {
      return config.rooms[currentRoomNumber - 1].name;
    }
    return '';
  }

  /// Appends [effect] while enforcing [maxActiveEffects].
  void addVisualEffect(DungeonVisualEffect effect) {
    while (activeEffects.length >= maxActiveEffects) {
      activeEffects.removeAt(0);
    }
    activeEffects.add(effect);
  }
}

/// Pure-Dart orchestrator for explicit Set-Piece Dungeon expeditions.
class DungeonSystem {
  /// Creates a Set-Piece Dungeon coordinator.
  DungeonSystem({
    required this.config,
    required this.combat,
  });

  /// Active game configuration.
  final GameConfig config;

  /// Shared combat evaluator & resolver.
  final CombatSystem combat;

  int _nextEnemySeq = 1;

  /// Sounds the Expedition Horn at [portal], deducts [bonusIncentiveGold] from
  /// Treasury, and dispatches up to `4` ready heroes to muster at the gate.
  bool soundExpeditionHorn({
    required DungeonPortalState portal,
    required List<DungeonPortalState> allPortals,
    required List<HeroEntity> heroes,
    required int charterStarRank,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    int bonusIncentiveGold = 0,
    bool apexSovereignDefeated = false,
  }) {
    if (!portal.isUnlocked ||
        charterStarRank < portal.config.requiredCharterStar ||
        (portal.config.requiresApexDefeated && !apexSovereignDefeated) ||
        portal.status != DungeonStatus.idle) {
      return false;
    }
    if (bonusIncentiveGold < 0 || getTreasury() < bonusIncentiveGold) {
      return false;
    }
    // One active muster/raid at a time keeps hero routing crisp and readable.
    for (final DungeonPortalState p in allPortals) {
      if (p.status == DungeonStatus.mustering ||
          p.status == DungeonStatus.inProgress) {
        return false;
      }
    }

    final List<HeroEntity> eligible = _selectExpeditionParty(
      heroes,
      portal.config,
      bonusIncentiveGold: bonusIncentiveGold,
    );
    if (eligible.isEmpty) {
      return false;
    }

    if (bonusIncentiveGold > 0) {
      setTreasury(getTreasury() - bonusIncentiveGold);
    }

    portal.status = DungeonStatus.mustering;
    portal.timerSec = portal.config.musterDurationSec;
    portal.bonusIncentiveGold = bonusIncentiveGold;
    portal.partyHeroIds
      ..clear()
      ..addAll(eligible.map((HeroEntity h) => h.id));
    portal.roomEnemies.clear();
    portal.currentRoomNumber = 0;
    portal.interRoomPauseSec = 0.0;
    portal.elapsedAnimSec = 0.0;
    portal.scrollDistance = 0.0;
    portal.activeEffects.clear();
    portal.statusSummary =
        'Muster called (${eligible.length}/${portal.config.maxPartySize} heroes en route)';

    for (final HeroEntity h in eligible) {
      h.activeDungeonId = portal.config.id;
      h.isDungeonDowned = false;
      h.insideBuildingId = null;
      h.buildingVisitRemaining = 0.0;
      h.targetMonsterId = null;
      h.targetCampId = null;
      h.state = HeroState.dungeonMuster;
      h.statusText = 'Marching to ${portal.config.name}';
    }

    events.add(
      SimulationEvent(
        type: SimulationEventType.dungeonHornSounded,
        position: portal.position.clone(),
        value: bonusIncentiveGold,
        text: 'EXPEDITION: ${portal.config.name}!',
        entityId: portal.config.id,
      ),
    );
    return true;
  }

  /// Cancels an active muster before entering Room 1, refunding incentive gold.
  bool cancelMuster({
    required DungeonPortalState portal,
    required List<HeroEntity> heroes,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    if (portal.status != DungeonStatus.mustering) {
      return false;
    }
    if (portal.bonusIncentiveGold > 0) {
      setTreasury(getTreasury() + portal.bonusIncentiveGold);
    }
    for (final String heroId in portal.partyHeroIds) {
      final HeroEntity? h = _findHero(heroes, heroId);
      if (h != null && h.activeDungeonId == portal.config.id) {
        h.activeDungeonId = null;
        h.isDungeonDowned = false;
        h.state = HeroState.returnTown;
        h.statusText = 'Expedition cancelled';
      }
    }
    portal.status = DungeonStatus.idle;
    portal.timerSec = 0.0;
    portal.bonusIncentiveGold = 0;
    portal.partyHeroIds.clear();
    portal.statusSummary = 'Awaiting Expedition Horn';
    return true;
  }

  /// Advances all Set-Piece Dungeon portals and active room combat by [dt].
  void tick({
    required List<DungeonPortalState> portals,
    required List<HeroEntity> heroes,
    required Map<String, BuildingState> buildings,
    required int charterStarRank,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required void Function(int gainedShards) onShardsEarned,
    required void Function() onDungeonCleared,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
    required List<SimulationEvent> events,
    Set<String> unlockedItemIds = const <String>{},
    bool isWellRested = false,
    bool apexSovereignDefeated = false,
    double enemyStatMultiplier = 1.0,
    double enemyRewardMultiplier = 1.0,
    String Function(String archetypeId, String fallbackName)?
        monsterNameResolver,
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
    double globalXpMultiplier = 1.0,
    void Function(int crownSeals)? onCrownSealsEarned,
    void Function(DungeonConfig clearedConfig)? onSpecialDungeonCleared,
    void Function(HeroEntity killer, MonsterEntity defeated)?
        onDungeonMonsterDefeated,
  }) {
    final Map<String, SkillDefinition> skillById = <String, SkillDefinition>{
      for (final SkillDefinition s in config.skills) s.id: s,
    };

    for (final DungeonPortalState portal in portals) {
      final bool apexGateMet =
          !portal.config.requiresApexDefeated || apexSovereignDefeated;
      if (!portal.isUnlocked &&
          charterStarRank >= portal.config.requiredCharterStar &&
          apexGateMet) {
        portal.isUnlocked = true;
      }

      switch (portal.status) {
        case DungeonStatus.idle:
          break;
        case DungeonStatus.cooldown:
          portal.timerSec = math.max(0.0, portal.timerSec - dt);
          if (portal.timerSec <= 0.0) {
            portal.status = DungeonStatus.idle;
            portal.statusSummary = 'Awaiting Expedition Horn';
          } else {
            portal.statusSummary =
                'Portal reforming (${portal.timerSec.ceil()}s)';
          }
        case DungeonStatus.mustering:
          _tickMuster(
            portal: portal,
            heroes: heroes,
            dt: dt,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
            enemyStatMultiplier: enemyStatMultiplier,
            enemyRewardMultiplier: enemyRewardMultiplier,
            monsterNameResolver: monsterNameResolver,
          );
        case DungeonStatus.inProgress:
          _tickInProgress(
            portal: portal,
            heroes: heroes,
            buildings: buildings,
            skillById: skillById,
            charterStarRank: charterStarRank,
            unlockedItemIds: unlockedItemIds,
            dt: dt,
            onShardsEarned: onShardsEarned,
            onDungeonCleared: onDungeonCleared,
            onHeroKnockedOut: onHeroKnockedOut,
            events: events,
            isWellRested: isWellRested,
            enemyStatMultiplier: enemyStatMultiplier,
            enemyRewardMultiplier: enemyRewardMultiplier,
            monsterNameResolver: monsterNameResolver,
            skillBonuses: skillBonuses,
            globalXpMultiplier: globalXpMultiplier,
            onCrownSealsEarned: onCrownSealsEarned,
            onSpecialDungeonCleared: onSpecialDungeonCleared,
            onDungeonMonsterDefeated: onDungeonMonsterDefeated,
          );
      }
    }
  }

  List<HeroEntity> _selectExpeditionParty(
    List<HeroEntity> heroes,
    DungeonConfig dungeon, {
    int bonusIncentiveGold = 0,
  }) {
    final List<HeroEntity> candidates = heroes
        .where(
          (HeroEntity h) =>
              !h.isKnockedOut &&
              !h.isCarriedByCart &&
              h.activeDungeonId == null,
        )
        .toList();
    if (candidates.isEmpty) {
      return const <HeroEntity>[];
    }

    // Score heroes by level readiness, role synergy (reward Vanguard/Healer),
    // and HP percentage. Higher bonus gold draws stronger veterans first.
    candidates.sort((HeroEntity a, HeroEntity b) {
      final int levelDiffA = (a.level - dungeon.recommendedLevel).abs();
      final int levelDiffB = (b.level - dungeon.recommendedLevel).abs();
      final double scoreA =
          a.level * 3.0 - levelDiffA + a.hpRatio * 4.0 + (bonusIncentiveGold * 0.01);
      final double scoreB =
          b.level * 3.0 - levelDiffB + b.hpRatio * 4.0 + (bonusIncentiveGold * 0.01);
      return scoreB.compareTo(scoreA);
    });

    final int cap = math.min(dungeon.maxPartySize, candidates.length);
    return candidates.take(cap).toList(growable: false);
  }

  void _tickMuster({
    required DungeonPortalState portal,
    required List<HeroEntity> heroes,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    double enemyStatMultiplier = 1.0,
    double enemyRewardMultiplier = 1.0,
    String Function(String archetypeId, String fallbackName)?
        monsterNameResolver,
  }) {
    portal.timerSec = math.max(0.0, portal.timerSec - dt);

    // Prune heroes that somehow became unavailable while marching.
    final List<HeroEntity> party = <HeroEntity>[];
    for (final String id in portal.partyHeroIds.toList()) {
      final HeroEntity? h = _findHero(heroes, id);
      if (h == null || h.isKnockedOut || h.activeDungeonId != portal.config.id) {
        portal.partyHeroIds.remove(id);
      } else {
        party.add(h);
      }
    }

    if (party.isEmpty) {
      if (portal.bonusIncentiveGold > 0) {
        setTreasury(getTreasury() + portal.bonusIncentiveGold);
      }
      portal.bonusIncentiveGold = 0;
      portal.status = DungeonStatus.idle;
      portal.statusSummary = 'Awaiting Expedition Horn';
      return;
    }

    int arrivedCount = 0;
    for (final HeroEntity h in party) {
      if (h.position.distanceTo(portal.position) <= 58.0) {
        arrivedCount++;
        h.statusText = 'Ready at ${portal.config.name}';
      }
    }

    final bool everyoneArrived = arrivedCount == party.length;
    if (everyoneArrived || (portal.timerSec <= 0.0 && arrivedCount > 0)) {
      // Keep only arrived heroes if timer expired mid-march.
      final List<HeroEntity> entering = party
          .where((HeroEntity h) => h.position.distanceTo(portal.position) <= 68.0)
          .toList(growable: false);
      for (final HeroEntity h in party) {
        if (!entering.contains(h)) {
          h.activeDungeonId = null;
          h.state = HeroState.returnTown;
          h.statusText = 'Missed dungeon muster';
        }
      }
      portal.partyHeroIds
        ..clear()
        ..addAll(entering.map((HeroEntity h) => h.id));
      _enterRoom(
        portal,
        entering,
        roomIndex: 1,
        enemyStatMultiplier: enemyStatMultiplier,
        enemyRewardMultiplier: enemyRewardMultiplier,
        monsterNameResolver: monsterNameResolver,
      );
      return;
    }

    if (portal.timerSec <= 0.0 && arrivedCount == 0) {
      // Force any remaining healthy marching heroes in if portal muster finished
      // just shy of the gate, or refund if none close.
      cancelMuster(
        portal: portal,
        heroes: heroes,
        getTreasury: getTreasury,
        setTreasury: setTreasury,
      );
      return;
    }

    portal.statusSummary =
        'Muster $arrivedCount/${party.length} (${portal.timerSec.ceil()}s)';
  }

  void _enterRoom(
    DungeonPortalState portal,
    List<HeroEntity> party, {
    required int roomIndex,
    double enemyStatMultiplier = 1.0,
    double enemyRewardMultiplier = 1.0,
    String Function(String archetypeId, String fallbackName)?
        monsterNameResolver,
  }) {
    portal.status = DungeonStatus.inProgress;
    portal.currentRoomNumber = roomIndex;
    portal.interRoomPauseSec = 0.0;
    portal.roomCombatElapsedSec = 0.0;
    portal.bossFuryStacks = 0;
    portal.roomEnemies.clear();

    for (int i = 0; i < party.length; i++) {
      final HeroEntity h = party[i];
      h.state = HeroState.dungeonCombat;
      h.insideBuildingId = null;
      h.targetMonsterId = null;
      if (!h.isDungeonDowned) {
        final bool isFrontline = h.aiRole == CombatAiRole.frontlineVanguard ||
            h.aiRole == CombatAiRole.meleeBruiser;
        final double slotX = isFrontline ? 84.0 : 46.0;
        final double slotY = (60.0 + i * 36.0).clamp(44.0, 196.0);
        h.position = Vector2(slotX, slotY);
        h.velocity = Vector2.zero();
        h.attackDirection = Vector2(1.0, 0.0);
        h.statusText = 'Clearing Room $roomIndex/${portal.config.rooms.length}';
      }
    }

    final DungeonRoomConfig roomCfg = portal.config.rooms[roomIndex - 1];
    int enemySlot = 0;
    for (final DungeonEnemySpawnConfig spawn in roomCfg.spawns) {
      final MonsterArchetypeConfig? arch = config.monsters[spawn.archetypeId];
      if (arch == null) {
        continue;
      }
      final String displayName =
          monsterNameResolver?.call(arch.id, arch.name) ?? arch.name;
      for (int k = 0; k < spawn.count; k++) {
        final double posX = spawn.isBoss
            ? 286.0
            : (244.0 + (enemySlot % 2) * 32.0);
        final double posY =
            spawn.isBoss ? 120.0 : (62.0 + (enemySlot * 38.0) % 132.0);
        enemySlot++;
        final MonsterEntity monster = MonsterEntity(
          id: '${portal.config.id}_r${roomIndex}_${_nextEnemySeq++}',
          archetypeId: arch.id,
          campId: portal.config.id,
          name: displayName,
          level: arch.level,
          maxHp: math.max(1, (arch.maxHp * enemyStatMultiplier).round()),
          atk: math.max(1, (arch.atk * enemyStatMultiplier).round()),
          def: arch.def,
          moveSpeed: arch.moveSpeedPxPerSec,
          attackInterval: arch.attackIntervalSec,
          xpReward: math.max(1, (arch.xpReward * enemyRewardMultiplier).round()),
          goldDrop: math.max(1, (arch.goldDrop * enemyRewardMultiplier).round()),
          position: Vector2(posX, posY),
          homePosition: Vector2(posX, posY),
          ring: arch.ring,
          visualScale: spawn.isBoss ? math.max(1.8, arch.visualScale) : arch.visualScale,
          isElite: spawn.isBoss || arch.isElite,
          signatureSkillId: arch.signatureSkillId,
          signatureCooldownSec: arch.signatureCooldownSec,
          bossShardDropChance: 0.0,
          bossShardDropCount: 0,
          attackRangePx: arch.attackRangePx,
        )..attackDirection = Vector2(-1.0, 0.0);
        portal.roomEnemies.add(monster);
      }
    }

    portal.statusSummary =
        'Room $roomIndex/${portal.config.rooms.length}: ${roomCfg.name}';
  }

  void _tickInProgress({
    required DungeonPortalState portal,
    required List<HeroEntity> heroes,
    required Map<String, BuildingState> buildings,
    required Map<String, SkillDefinition> skillById,
    required int charterStarRank,
    required Set<String> unlockedItemIds,
    required double dt,
    required void Function(int gainedShards) onShardsEarned,
    required void Function() onDungeonCleared,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
    required List<SimulationEvent> events,
    required bool isWellRested,
    double enemyStatMultiplier = 1.0,
    double enemyRewardMultiplier = 1.0,
    String Function(String archetypeId, String fallbackName)?
        monsterNameResolver,
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
    double globalXpMultiplier = 1.0,
    void Function(int crownSeals)? onCrownSealsEarned,
    void Function(DungeonConfig clearedConfig)? onSpecialDungeonCleared,
    void Function(HeroEntity killer, MonsterEntity defeated)?
        onDungeonMonsterDefeated,
  }) {
    final List<HeroEntity> party = portal.partyHeroIds
        .map((String id) => _findHero(heroes, id))
        .whereType<HeroEntity>()
        .toList(growable: false);

    if (party.isEmpty) {
      _abortEmptyParty(portal);
      return;
    }

    portal.elapsedAnimSec += dt;
    portal.roomCombatElapsedSec += dt;
    for (final DungeonVisualEffect effect in portal.activeEffects) {
      effect.elapsedSec += dt;
    }
    portal.activeEffects.removeWhere((DungeonVisualEffect e) => e.isExpired);

    // Boss Fury soft-enrage timer in the final chamber (25s start, +1 every 15s, cap 6).
    if (portal.interRoomPauseSec <= 0.0 &&
        portal.currentRoomNumber == portal.config.rooms.length &&
        portal.roomCombatElapsedSec >= 25.0) {
      final int targetStacks =
          math.min(6, 1 + ((portal.roomCombatElapsedSec - 25.0) ~/ 15.0));
      if (targetStacks > portal.bossFuryStacks) {
        portal.bossFuryStacks = targetStacks;
        portal.addVisualEffect(
          DungeonVisualEffect(
            kind: DungeonVfxKind.statusBanner,
            startPos: Vector2(
              DungeonPortalState.chamberWidth * 0.5,
              DungeonPortalState.chamberHeight * 0.22,
            ),
            endPos: Vector2(
              DungeonPortalState.chamberWidth * 0.5,
              DungeonPortalState.chamberHeight * 0.22,
            ),
            text: 'BOSS FURY x$targetStacks!',
            durationSec: 1.5,
            colorHex: 0xFFFF5252,
          ),
        );
      }
    }

    // Handle brief breather pause before entering next room.
    if (portal.interRoomPauseSec > 0.0) {
      portal.interRoomPauseSec = math.max(0.0, portal.interRoomPauseSec - dt);
      portal.scrollDistance += 220.0 * dt;
      for (int i = 0; i < party.length; i++) {
        final HeroEntity h = party[i];
        h.tickTimers(dt);
        if (!h.isDungeonDowned && !h.isKnockedOut) {
          final bool isFrontline = h.aiRole == CombatAiRole.frontlineVanguard ||
              h.aiRole == CombatAiRole.meleeBruiser;
          final double targetX = isFrontline ? 84.0 : 46.0;
          final double targetY = (60.0 + i * 36.0).clamp(44.0, 196.0);
          h.position.moveToward(Vector2(targetX, targetY), 95.0 * dt);
          h.velocity = Vector2(h.effectiveMoveSpeed, 0.0);
          h.attackDirection = Vector2(1.0, 0.0);
        } else {
          h.velocity = Vector2.zero();
        }
      }
      if (portal.interRoomPauseSec <= 0.0) {
        final int nextRoom = portal.currentRoomNumber + 1;
        if (nextRoom <= portal.config.rooms.length) {
          _enterRoom(
            portal,
            party,
            roomIndex: nextRoom,
            enemyStatMultiplier: enemyStatMultiplier,
            enemyRewardMultiplier: enemyRewardMultiplier,
            monsterNameResolver: monsterNameResolver,
          );
        }
      }
      return;
    }

    final List<HeroEntity> standing = party
        .where((HeroEntity h) => !h.isDungeonDowned && !h.isKnockedOut)
        .toList(growable: false);

    // Party wipe -> 0 Boss Shards, Rescue Cart hauls everyone home from portal.
    if (standing.isEmpty) {
      _handlePartyWipe(
        portal: portal,
        party: party,
        onHeroKnockedOut: onHeroKnockedOut,
        events: events,
      );
      return;
    }

    final double potionBonus = buildings['apothecary']?.totalBonus ?? 0.0;
    final double warriorBonus = buildings['warriors_hall']?.totalBonus ?? 0.0;
    final double mageBonus = buildings['mages_tower']?.totalBonus ?? 0.0;
    final double scoutBonus = buildings['scouts_lodge']?.totalBonus ?? 0.0;
    final double acolyteBonus = buildings['acolytes_chapel']?.totalBonus ?? 0.0;

    final List<SimulationEvent> chamberEvents = <SimulationEvent>[];

    // 1. Tick standing heroes inside dungeon (allowFlee: false!).
    for (final HeroEntity hero in standing) {
      hero.tickTimers(dt);
      if (hero.isStunned) {
        hero.velocity = Vector2.zero();
        hero.statusText = 'Stunned!';
        continue;
      }
      final CombatAction action = CombatSystem.evaluateHeroAction(
        hero,
        portal.roomEnemies,
        dt,
        allies: standing,
        allowFlee: false,
        worldWidth: DungeonPortalState.chamberWidth,
        worldHeight: DungeonPortalState.chamberHeight,
      );
      int unlockedPotionHeal = 50;
      for (final ItemDefinition item in config.items) {
        if (item.type == ItemType.consumable &&
            unlockedItemIds.contains(item.id) &&
            item.minCharterStar <= charterStarRank &&
            hero.level >= item.minLevel) {
          unlockedPotionHeal = math.max(unlockedPotionHeal, item.healAmount);
        }
      }
      hero.targetMonsterId = action.targetMonsterId;
      combat.executeHeroCombatAction(
        hero: hero,
        action: action,
        allMonsters: portal.roomEnemies,
        skillById: skillById,
        worldWidth: DungeonPortalState.chamberWidth,
        worldHeight: DungeonPortalState.chamberHeight,
        dt: dt,
        potionPotencyBonus: potionBonus,
        warriorSkillBonus: warriorBonus,
        mageSpellBonus: mageBonus,
        scoutSkillBonus: scoutBonus,
        acolyteSkillBonus: acolyteBonus,
        potionBaseHeal: unlockedPotionHeal,
        allHeroes: standing,
        skillBonuses: skillBonuses,
        events: chamberEvents,
        emitInDungeon: true,
        onMonsterDefeated: (HeroEntity killer, MonsterEntity defeated) {
          killer.lifetimeKills += 1;
          onDungeonMonsterDefeated?.call(killer, defeated);
          final double mult = (isWellRested ? 1.25 : 1.0) *
              (1.0 + killer.effectiveGoldDropBonus + skillBonuses.lootGoldBonus);
          final int gold = (defeated.goldDrop * mult).round();
          double packXpBonus = killer.quirkPackXpAuraBonus > 0.0 ? 0.05 : 0.0;
          double maxAllyAura = 0.0;
          for (final HeroEntity ally in standing) {
            if (ally.id != killer.id &&
                ally.quirkPackXpAuraBonus > maxAllyAura) {
              maxAllyAura = ally.quirkPackXpAuraBonus;
            }
          }
          packXpBonus += maxAllyAura;
          final double xpMult = (isWellRested ? 1.25 : 1.0) *
              (globalXpMultiplier + packXpBonus) *
              killer.effectiveXpMultiplier;
          final int xp = (defeated.xpReward * xpMult).round();
          killer.pocketGold += gold;
          final bool leveledUp = killer.grantXp(xp);
          if (leveledUp) {
            chamberEvents.add(
              SimulationEvent(
                type: SimulationEventType.levelUp,
                position: killer.position.clone(),
                value: killer.level,
                text: 'LEVEL UP!',
                entityId: killer.id,
              ),
            );
          }
        },
        onHeroKnockedOut: (_) {},
      );
    }

    // Smoothly track party X progress for subtle parallax drift during combat.
    if (standing.isNotEmpty) {
      double sumX = 0.0;
      for (final HeroEntity h in standing) {
        sumX += h.position.x;
      }
      final double avgX = sumX / standing.length;
      final double avgProgress = ((avgX - 46.0) / 180.0).clamp(0.0, 1.0);
      final double targetScroll =
          (portal.currentRoomNumber - 1) * 420.0 + avgProgress * 64.0;
      if (targetScroll > portal.scrollDistance) {
        portal.scrollDistance +=
            (targetScroll - portal.scrollDistance) * math.min(1.0, dt * 3.0);
      }
    }

    // 2. Tick room enemies & boss signature skills against standing party members.
    combat.tickDungeonEnemies(
      portal: portal,
      enemies: portal.roomEnemies,
      standingParty: standing,
      summonBuilder: (String archetypeId, Vector2 pos) {
        final MonsterArchetypeConfig? arch = config.monsters[archetypeId];
        if (arch == null) {
          return null;
        }
        return MonsterEntity(
          id: '${portal.config.id}_add_${_nextEnemySeq++}',
          archetypeId: arch.id,
          campId: portal.config.id,
          name: monsterNameResolver?.call(arch.id, arch.name) ?? arch.name,
          level: arch.level,
          maxHp: math.max(1, (arch.maxHp * enemyStatMultiplier).round()),
          atk: math.max(1, (arch.atk * enemyStatMultiplier).round()),
          def: arch.def,
          moveSpeed: arch.moveSpeedPxPerSec,
          attackInterval: arch.attackIntervalSec,
          xpReward: math.max(1, (arch.xpReward * enemyRewardMultiplier).round()),
          goldDrop: math.max(1, (arch.goldDrop * enemyRewardMultiplier).round()),
          position: pos,
          homePosition: pos,
          ring: arch.ring,
          visualScale: arch.visualScale,
          attackRangePx: arch.attackRangePx,
        )..attackDirection = Vector2(-1.0, 0.0);
      },
      dt: dt,
      events: chamberEvents,
      emitInDungeon: true,
      bossFuryStacks: portal.bossFuryStacks,
    );

    _recordChamberVisualEvents(portal, chamberEvents, events);

    portal.roomEnemies.removeWhere((MonsterEntity m) => !m.isAlive);

    // Check if last standing hero just dropped this tick.
    final bool anyStandingNow = party.any(
      (HeroEntity h) => !h.isDungeonDowned && !h.isKnockedOut,
    );
    if (!anyStandingNow) {
      _handlePartyWipe(
        portal: portal,
        party: party,
        onHeroKnockedOut: onHeroKnockedOut,
        events: events,
      );
      return;
    }

    // 3. Check if room is cleared.
    if (portal.roomEnemies.isEmpty) {
      if (portal.currentRoomNumber < portal.config.rooms.length) {
        _handleInterRoomTransition(portal, party, events);
      } else {
        _handleDungeonVictory(
          portal: portal,
          party: party,
          onShardsEarned: onShardsEarned,
          onDungeonCleared: onDungeonCleared,
          events: events,
          enemyRewardMultiplier: enemyRewardMultiplier,
          onCrownSealsEarned: onCrownSealsEarned,
          onSpecialDungeonCleared: onSpecialDungeonCleared,
        );
      }
    }
  }

  void _handleInterRoomTransition(
    DungeonPortalState portal,
    List<HeroEntity> party,
    List<SimulationEvent> events,
  ) {
    final bool hasLivingHealer = party.any(
      (HeroEntity h) =>
          !h.isDungeonDowned &&
          !h.isKnockedOut &&
          ClassEvolutionCatalog.canHealerReviveInDungeon(h.classId),
    );
    int revivedCount = 0;
    if (hasLivingHealer) {
      for (final HeroEntity h in party) {
        if (h.isDungeonDowned) {
          h.isDungeonDowned = false;
          h.currentHp = math.max(1.0, h.maxHp * 0.25);
          h.currentMp = math.max(h.currentMp, h.maxMp * 0.25);
          h.statusText = 'Revived by Cleric (25% HP)!';
          revivedCount++;
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.healBurst,
              startPos: h.position.clone(),
              endPos: h.position.clone(),
              text: 'REVIVED!',
              durationSec: 0.9,
              colorHex: 0xFF69F0AE,
            ),
          );
        }
      }
    }

    events.add(
      SimulationEvent(
        type: SimulationEventType.dungeonRoomCleared,
        position: portal.position.clone(),
        value: portal.currentRoomNumber,
        text: 'Room ${portal.currentRoomNumber} Cleared!',
        entityId: portal.config.id,
      ),
    );

    if (revivedCount > 0) {
      events.add(
        SimulationEvent(
          type: SimulationEventType.dungeonClericRevive,
          position: portal.position.clone(),
          value: revivedCount,
          text: 'CLERIC REVIVE ($revivedCount)!',
          entityId: portal.config.id,
        ),
      );
      portal.addVisualEffect(
        DungeonVisualEffect(
          kind: DungeonVfxKind.statusBanner,
          startPos: Vector2(
            DungeonPortalState.chamberWidth * 0.5,
            DungeonPortalState.chamberHeight * 0.25,
          ),
          endPos: Vector2(
            DungeonPortalState.chamberWidth * 0.5,
            DungeonPortalState.chamberHeight * 0.25,
          ),
          text: 'CLERIC REVIVE ($revivedCount)!',
          durationSec: 1.2,
          colorHex: 0xFF69F0AE,
        ),
      );
    }

    portal.interRoomPauseSec = DungeonPortalState.interRoomPauseDuration;
    portal.statusSummary =
        'Room ${portal.currentRoomNumber} Cleared — Advancing...';
  }

  void _handleDungeonVictory({
    required DungeonPortalState portal,
    required List<HeroEntity> party,
    required void Function(int gainedShards) onShardsEarned,
    required void Function() onDungeonCleared,
    required List<SimulationEvent> events,
    double enemyRewardMultiplier = 1.0,
    void Function(int crownSeals)? onCrownSealsEarned,
    void Function(DungeonConfig clearedConfig)? onSpecialDungeonCleared,
  }) {
    final int shards = portal.config.bossShardReward;
    if (shards > 0) {
      onShardsEarned(shards);
    }
    portal.clearCount += 1;
    onDungeonCleared();

    final int seals = portal.config.crownSealReward;
    if (seals > 0) {
      onCrownSealsEarned?.call(seals);
    }
    onSpecialDungeonCleared?.call(portal.config);

    final int scaledBaseGold =
        (portal.config.partyGoldReward * enemyRewardMultiplier).round();
    final int totalGold = scaledBaseGold + portal.bonusIncentiveGold;
    final int perHeroGold =
        party.isNotEmpty ? (totalGold / party.length).round() : 0;

    for (int i = 0; i < party.length; i++) {
      final HeroEntity h = party[i];
      h.pocketGold += perHeroGold;
      h.goldEarnedThisTrip += perHeroGold;
      h.activeDungeonId = null;
      h.isDungeonDowned = false;
      if (h.currentHp <= 0.0) {
        h.currentHp = math.max(1.0, h.maxHp * 0.20);
      }
      final double spreadX = (i - (party.length - 1) / 2.0) * 28.0;
      h.position = Vector2(
        (portal.position.x + spreadX).clamp(32.0, config.world.width - 32.0),
        (portal.position.y + 36.0).clamp(32.0, config.world.height - 32.0),
      );
      h.state = HeroState.returnTown;
      h.statusText = 'Victorious! +${perHeroGold}g';
    }

    if (portal.config.tier == DungeonTier.apexSovereign) {
      events.add(
        SimulationEvent(
          type: SimulationEventType.apexSovereignDefeated,
          position: portal.position.clone(),
          value: 1,
          text: 'APEX SOVEREIGN VANQUISHED! New Charter Unlocked!',
          entityId: portal.config.id,
        ),
      );
    } else if (portal.config.tier == DungeonTier.abyssalEndgame) {
      events.add(
        SimulationEvent(
          type: SimulationEventType.abyssalRaidCleared,
          position: portal.position.clone(),
          value: seals,
          text: 'ABYSSAL WARDEN SLAIN! +$seals♛',
          entityId: portal.config.id,
        ),
      );
    } else {
      events.add(
        SimulationEvent(
          type: SimulationEventType.dungeonCleared,
          position: portal.position.clone(),
          value: shards,
          text: '${portal.config.bossName} Slain! +$shards◆',
          entityId: portal.config.id,
        ),
      );
    }

    portal.bonusIncentiveGold = 0;
    portal.partyHeroIds.clear();
    portal.roomEnemies.clear();
    portal.currentRoomNumber = 0;
    portal.interRoomPauseSec = 0.0;
    portal.roomCombatElapsedSec = 0.0;
    portal.bossFuryStacks = 0;
    portal.elapsedAnimSec = 0.0;
    portal.scrollDistance = 0.0;
    portal.activeEffects.clear();
    portal.status = DungeonStatus.cooldown;
    portal.timerSec = portal.config.cooldownDurationSec;
    portal.statusSummary =
        'Cleared! Reforming (${portal.timerSec.ceil()}s)';
  }

  void _handlePartyWipe({
    required DungeonPortalState portal,
    required List<HeroEntity> party,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
    required List<SimulationEvent> events,
  }) {
    for (int i = 0; i < party.length; i++) {
      final HeroEntity h = party[i];
      final double spreadX = (i - (party.length - 1) / 2.0) * 32.0;
      h.position = Vector2(
        (portal.position.x + spreadX).clamp(32.0, config.world.width - 32.0),
        (portal.position.y + 30.0).clamp(32.0, config.world.height - 32.0),
      );
      h.activeDungeonId = null;
      h.isDungeonDowned = false;
      h.currentHp = 0.0;
      h.state = HeroState.knockedOut;
      h.statusText = 'Party wiped — awaiting Rescue Cart';
      onHeroKnockedOut(h);
    }

    events.add(
      SimulationEvent(
        type: SimulationEventType.dungeonFailed,
        position: portal.position.clone(),
        text: 'EXPEDITION FAILED — RESCUE CART!',
        entityId: portal.config.id,
      ),
    );

    portal.bonusIncentiveGold = 0;
    portal.partyHeroIds.clear();
    portal.roomEnemies.clear();
    portal.currentRoomNumber = 0;
    portal.interRoomPauseSec = 0.0;
    portal.roomCombatElapsedSec = 0.0;
    portal.bossFuryStacks = 0;
    portal.elapsedAnimSec = 0.0;
    portal.scrollDistance = 0.0;
    portal.activeEffects.clear();
    portal.status = DungeonStatus.cooldown;
    portal.timerSec = portal.config.cooldownDurationSec;
    portal.statusSummary = 'Expedition Failed (${portal.timerSec.ceil()}s)';
  }

  void _abortEmptyParty(DungeonPortalState portal) {
    portal.bonusIncentiveGold = 0;
    portal.partyHeroIds.clear();
    portal.roomEnemies.clear();
    portal.currentRoomNumber = 0;
    portal.interRoomPauseSec = 0.0;
    portal.roomCombatElapsedSec = 0.0;
    portal.bossFuryStacks = 0;
    portal.elapsedAnimSec = 0.0;
    portal.scrollDistance = 0.0;
    portal.activeEffects.clear();
    portal.status = DungeonStatus.idle;
    portal.statusSummary = 'Awaiting Expedition Horn';
  }

  void _recordChamberVisualEvents(
    DungeonPortalState portal,
    List<SimulationEvent> chamberEvents,
    List<SimulationEvent> worldEvents,
  ) {
    for (final SimulationEvent ev in chamberEvents) {
      final Vector2 start = ev.position.clone();
      final Vector2 end = (ev.targetPosition ?? ev.position).clone();
      switch (ev.type) {
        case SimulationEventType.squireSlash:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.slashArc,
              startPos: start,
              endPos: end,
              text: '',
              durationSec: 0.22,
              colorHex: 0xFFE3F2FD,
            ),
          );
        case SimulationEventType.scoutArrow:
        case SimulationEventType.piercingVolleyCast:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.arrow,
              startPos: start,
              endPos: end,
              text: '',
              durationSec: 0.24,
              colorHex: 0xFFFFE082,
            ),
          );
        case SimulationEventType.arcaneBolt:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.arcaneBolt,
              startPos: start,
              endPos: end,
              text: '',
              durationSec: 0.28,
              colorHex: 0xFF80D8FF,
            ),
          );
        case SimulationEventType.acolyteSmite:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.holySmite,
              startPos: start,
              endPos: end,
              text: '',
              durationSec: 0.28,
              colorHex: 0xFFFFF59D,
            ),
          );
        case SimulationEventType.fireballCast:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.fireball,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.42,
              colorHex: 0xFFFF7043,
            ),
          );
        case SimulationEventType.frostNovaCast:
        case SimulationEventType.monsterFrostfireBreath:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.frostNova,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.50,
              colorHex: 0xFF4FC3F7,
            ),
          );
        case SimulationEventType.sunbeamHealCast:
        case SimulationEventType.potionDrink:
        case SimulationEventType.monsterMurkyMend:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.healBurst,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.55,
              colorHex: 0xFF69F0AE,
            ),
          );
        case SimulationEventType.aegisCast:
        case SimulationEventType.sanctuaryWardCast:
        case SimulationEventType.hasteBlessingCast:
        case SimulationEventType.evasiveRollCast:
        case SimulationEventType.t2SkillCast:
        case SimulationEventType.t3UltimateCast:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.aegisRing,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.45,
              colorHex: 0xFF4DD0E1,
            ),
          );
        case SimulationEventType.dungeonBossSkill:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.bossSkill,
              startPos: Vector2(
                DungeonPortalState.chamberWidth * 0.5,
                DungeonPortalState.chamberHeight * 0.5,
              ),
              endPos: Vector2(
                DungeonPortalState.chamberWidth * 0.5,
                DungeonPortalState.chamberHeight * 0.5,
              ),
              text: ev.text,
              durationSec: 0.85,
              colorHex: portal.config.accentColorHex,
            ),
          );
          worldEvents.add(
            SimulationEvent(
              type: SimulationEventType.dungeonBossSkill,
              position: portal.position.clone(),
              text: ev.text,
              entityId: ev.entityId,
            ),
          );
        case SimulationEventType.critNumber:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.critEnemy,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.75,
              colorHex: 0xFFFFEB3B,
            ),
          );
        case SimulationEventType.damageNumber:
          final bool isHeroTarget =
              ev.entityId != null && portal.partyHeroIds.contains(ev.entityId);
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: isHeroTarget
                  ? DungeonVfxKind.damageHero
                  : DungeonVfxKind.damageEnemy,
              startPos: start,
              endPos: end,
              text: ev.text,
              durationSec: 0.65,
              colorHex: isHeroTarget ? 0xFFFF8A80 : 0xFFFFFFFF,
            ),
          );
        case SimulationEventType.levelUp:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.statusBanner,
              startPos: start,
              endPos: start,
              text: 'LEVEL UP! Lv.${ev.value}',
              durationSec: 1.0,
              colorHex: 0xFFFFEA70,
            ),
          );
          worldEvents.add(
            SimulationEvent(
              type: SimulationEventType.levelUp,
              position: portal.position.clone(),
              value: ev.value,
              text: ev.text,
              entityId: ev.entityId,
            ),
          );
        case SimulationEventType.monsterSlimeSlam:
        case SimulationEventType.monsterGoblinBash:
        case SimulationEventType.monsterWolfClaw:
        case SimulationEventType.monsterGroundSlam:
        case SimulationEventType.monsterTripleSnap:
        case SimulationEventType.monsterThornyBulwark:
          portal.addVisualEffect(
            DungeonVisualEffect(
              kind: DungeonVfxKind.slashArc,
              startPos: start,
              endPos: end,
              text: '',
              durationSec: 0.22,
              colorHex: 0xFFFF8A65,
            ),
          );
        default:
          break;
      }
    }
  }

  HeroEntity? _findHero(List<HeroEntity> heroes, String id) {
    for (final HeroEntity h in heroes) {
      if (h.id == id) {
        return h;
      }
    }
    return null;
  }
}
