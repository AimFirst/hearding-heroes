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
    this.musterDurationSec = 18.0,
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

  /// Human-readable live summary shown in the Dungeon inspection drawer.
  String statusSummary = 'Awaiting Expedition Horn';

  /// Logical chamber dimensions used for autonomous positioning inside a room.
  static const double chamberWidth = 360.0;
  static const double chamberHeight = 240.0;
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
    portal.roomEnemies.clear();

    for (int i = 0; i < party.length; i++) {
      final HeroEntity h = party[i];
      h.state = HeroState.dungeonCombat;
      h.insideBuildingId = null;
      h.targetMonsterId = null;
      if (!h.isDungeonDowned) {
        h.position = Vector2(
          48.0 + (i.isEven ? 0.0 : 28.0),
          68.0 + i * 32.0,
        );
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
        final double posX = spawn.isBoss ? 286.0 : (240.0 + (enemySlot % 2) * 34.0);
        final double posY =
            spawn.isBoss ? 120.0 : (64.0 + (enemySlot * 38.0) % 130.0);
        enemySlot++;
        portal.roomEnemies.add(
          MonsterEntity(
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
          ),
        );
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
  }) {
    final List<HeroEntity> party = portal.partyHeroIds
        .map((String id) => _findHero(heroes, id))
        .whereType<HeroEntity>()
        .toList(growable: false);

    if (party.isEmpty) {
      _abortEmptyParty(portal);
      return;
    }

    // Handle brief breather pause before entering next room.
    if (portal.interRoomPauseSec > 0.0) {
      portal.interRoomPauseSec = math.max(0.0, portal.interRoomPauseSec - dt);
      for (final HeroEntity h in party) {
        h.tickTimers(dt);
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
        events: events,
        onMonsterDefeated: (HeroEntity killer, MonsterEntity defeated) {
          killer.lifetimeKills += 1;
          final double mult = (isWellRested ? 1.25 : 1.0) *
              (1.0 + killer.bonusGoldMultiplier + skillBonuses.lootGoldBonus);
          final int gold = (defeated.goldDrop * mult).round();
          final double xpMult = (isWellRested ? 1.25 : 1.0) *
              globalXpMultiplier *
              killer.pioneerXpMultiplier;
          final int xp = (defeated.xpReward * xpMult).round();
          killer.pocketGold += gold;
          killer.grantXp(xp);
        },
        onHeroKnockedOut: (_) {},
      );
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
        );
      },
      dt: dt,
      events: events,
    );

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
    }

    portal.interRoomPauseSec = 1.8;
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
    portal.status = DungeonStatus.cooldown;
    portal.timerSec = portal.config.cooldownDurationSec;
    portal.statusSummary = 'Expedition Failed (${portal.timerSec.ceil()}s)';
  }

  void _abortEmptyParty(DungeonPortalState portal) {
    portal.bonusIncentiveGold = 0;
    portal.partyHeroIds.clear();
    portal.roomEnemies.clear();
    portal.currentRoomNumber = 0;
    portal.status = DungeonStatus.idle;
    portal.statusSummary = 'Awaiting Expedition Horn';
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
