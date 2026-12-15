import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'dungeon_system.dart';
import 'economy_system.dart';
import 'hero_ai_state_machine.dart';
import 'models.dart';
import 'offline_catchup_system.dart';
import 'rescue_cart_system.dart';

/// Diagnostic status of requirements for the next Town Charter promotion.
class CharterProgressStatus {
  /// Creates a Charter promotion readiness summary.
  const CharterProgressStatus({
    required this.nextTier,
    required this.goldReady,
    required this.shardsReady,
    required this.heroesReady,
    required this.cottagesReady,
    required this.qualifyingHeroCount,
    required this.builtCottageCount,
  });

  final CharterTierConfig nextTier;
  final bool goldReady;
  final bool shardsReady;
  final bool heroesReady;
  final bool cottagesReady;
  final int qualifyingHeroCount;
  final int builtCottageCount;

  /// Whether every prerequisite for promoting to [nextTier] is satisfied.
  bool get canPromote =>
      goldReady && shardsReady && heroesReady && cottagesReady;
}

/// Pure-Dart deterministic simulation engine orchestrating town economy,
/// Town Charter progression, housing, autonomous hero FSMs, Perimeter Wilds
/// rings, combat, offline catch-up, and the Rescue Cart.
class SimulationEngine {
  /// Constructs a simulation engine from a validated [config].
  SimulationEngine._({
    required this.config,
    required math.Random random,
  })  : _random = random,
        treasuryGold = config.simulation.startingTreasuryGold,
        activeTownGridSize = config.world.townGridSize,
        economy = EconomySystem(config.simulation),
        combat = CombatSystem(random: random),
        offlineCatchUp = const OfflineCatchUpSystem() {
    rescueCartSystem = RescueCartSystem(
      rules: config.simulation,
      economy: economy,
    );
    heroAi = HeroAiStateMachine(
      config: config,
      combat: combat,
      economy: economy,
      random: random,
    );
    dungeonSystem = DungeonSystem(
      config: config,
      combat: combat,
    );

    for (int i = 0; i < config.buildings.length; i++) {
      final BuildingConfig b = config.buildings[i];
      final BuildingState state = b.toState();
      // Stagger initial payouts so floating +Xg indicators cascade organically.
      state.passiveIncomeTimerSec = 4.0 + (i % 5) * 1.5;
      buildings[b.id] = state;
    }
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;
    rescueCart = RescueCartEntity(
      innPosition: innPos,
      speed: config.simulation.rescueCartSpeedPxPerSec,
    );

    for (int i = 0; i < config.startingHeroes.length; i++) {
      final StartingHeroConfig sh = config.startingHeroes[i];
      final HeroClassConfig? cls = config.classes[sh.heroClass];
      if (cls == null) {
        continue;
      }
      final double offsetX = (i.isEven ? -1.0 : 1.0) * 18.0;
      final double offsetY = (i < 2 ? -1.0 : 1.0) * 14.0;
      heroes.add(
        HeroEntity(
          id: sh.id,
          name: sh.name,
          role: sh.heroClass,
          aiRole: cls.aiRole,
          trait: sh.trait,
          level: sh.level,
          baseHp: cls.baseHp,
          baseMp: cls.baseMp,
          baseAtk: cls.baseAtk,
          baseDef: cls.baseDef,
          moveSpeed: cls.moveSpeedPxPerSec,
          attackRange: cls.attackRangePx,
          kiteMinDistance: cls.kiteMinDistancePx,
          attackInterval: cls.attackIntervalSec,
          potionHpThreshold: cls.potionHpThreshold,
          fleeHpThreshold: cls.fleeHpThreshold,
          maxPotions: cls.maxPotions,
          pocketGold: sh.pocketGold,
          xpCurveBase: config.simulation.xpCurveBase,
          xpCurveExponent: config.simulation.xpCurveExponent,
          position: Vector2(innPos.x + offsetX, innPos.y + offsetY),
          insideBuildingId: inn?.id,
          buildingVisitRemaining: 0.8 + i * 0.4,
          barkCooldown: 3.0 + i * 2.5,
        ),
      );
    }

    for (final MonsterCampConfig c in config.monsterCamps) {
      final bool unlocked = c.requiredCharterStar <= charterStarRank;
      final MonsterCamp camp = MonsterCamp(
        id: c.id,
        monsterId: c.monsterId,
        position: c.position,
        spawnCount: c.spawnCount,
        respawnDelaySec: c.respawnDelaySec,
        ring: c.ring,
        requiredCharterStar: c.requiredCharterStar,
        isUnlocked: unlocked,
      );
      camps.add(camp);
      if (unlocked) {
        _spawnCampWave(camp);
      }
    }

    for (final DungeonConfig d in config.dungeons) {
      dungeonPortals.add(
        DungeonPortalState(
          config: d,
          isUnlocked: d.requiredCharterStar <= charterStarRank,
        ),
      );
    }
  }

  /// Creates a simulation engine from a parsed [GameConfig].
  factory SimulationEngine.fromConfig(
    GameConfig config, {
    int seed = 42,
  }) {
    return SimulationEngine._(
      config: config,
      random: math.Random(seed),
    );
  }

  /// Creates a simulation engine with built-in default v0.1 tuning.
  factory SimulationEngine.createDefault({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV01(),
      seed: seed,
    );
  }

  /// Creates a simulation engine with built-in default v0.2 tuning.
  factory SimulationEngine.createDefaultV02({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV02(),
      seed: seed,
    );
  }

  /// Creates a simulation engine with built-in default v0.3 tuning
  /// (Class Evolutions + Set-Piece Dungeons).
  factory SimulationEngine.createDefaultV03({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV03(),
      seed: seed,
    );
  }

  /// Immutable configuration driving this simulation.
  final GameConfig config;

  final math.Random _random;

  /// Economy helper.
  late final EconomySystem economy;

  /// Combat system.
  late final CombatSystem combat;

  /// Offline catch-up helper.
  final OfflineCatchUpSystem offlineCatchUp;

  /// Rescue Cart system.
  late final RescueCartSystem rescueCartSystem;

  /// Hero AI state machine.
  late final HeroAiStateMachine heroAi;

  /// Set-Piece Dungeon raid coordinator.
  late final DungeonSystem dungeonSystem;

  /// Player's Town Treasury gold (`>= 0`).
  int treasuryGold;

  /// Player's Boss Shards earned from Set-Piece Dungeons & rare Perimeter Elites.
  int bossShards = 0;

  /// Cumulative number of victorious Set-Piece Dungeon expeditions.
  int totalDungeonsCleared = 0;

  /// Current Town Charter star rank (`1..5`).
  int charterStarRank = 1;

  /// Active square town enclosure grid size (`8`, `12`, `16`, `20`, or `24`).
  int activeTownGridSize;

  /// Incremented whenever the town wall or building layout changes so renderers
  /// re-bake static terrain/wall pictures cleanly.
  int layoutVersion = 0;

  /// Remaining duration in seconds of the `+25%` XP/Gold `Well-Rested` aura.
  double wellRestedRemainingSec = 0.0;

  /// Latest offline catch-up summary awaiting UI acknowledgment, if any.
  OfflineCatchUpReport? lastOfflineReport;

  /// Current simulation speed multiplier (`0.0` paused, `1.0`, or `2.0`).
  double timeScale = 1.0;

  /// Elapsed simulated seconds.
  double elapsedSeconds = 0.0;

  /// Pre-placed and player-constructed town buildings keyed by building ID.
  final Map<String, BuildingState> buildings = <String, BuildingState>{};

  /// Active hero roster.
  final List<HeroEntity> heroes = <HeroEntity>[];

  /// Active Perimeter Wilds monster camps.
  final List<MonsterCamp> camps = <MonsterCamp>[];

  /// Active monsters currently alive on the field.
  final List<MonsterEntity> monsters = <MonsterEntity>[];

  /// Set-Piece Dungeon Portals situated across the Perimeter Wilds.
  final List<DungeonPortalState> dungeonPortals = <DungeonPortalState>[];

  /// Invulnerable Inn Rescue Cart state.
  late final RescueCartEntity rescueCart;

  /// Skill IDs researched by the player at Guild Halls.
  final Set<String> researchedSkillIds = <String>{};

  final List<SimulationEvent> _pendingEvents = <SimulationEvent>[];
  int _nextMonsterSeq = 1;
  int _nextBuildingSeq = 1;
  int _nextHeroSeq = 100;
  double _recruitTimerSec = 18.0;

  /// Current Town Charter tier definition.
  CharterTierConfig get currentCharter {
    for (final CharterTierConfig tier in config.charterTiers) {
      if (tier.starRank == charterStarRank) {
        return tier;
      }
    }
    return config.charterTiers.first;
  }

  /// Next Town Charter tier definition, or `null` at 5-Star Royal Charter.
  CharterTierConfig? get nextCharter {
    for (final CharterTierConfig tier in config.charterTiers) {
      if (tier.starRank == charterStarRank + 1) {
        return tier;
      }
    }
    return null;
  }

  /// Whether the active Well-Rested return bonus (`+25%` XP/Gold) is active.
  bool get isWellRested => wellRestedRemainingSec > 0.0;

  /// Number of built Hero Cottages and Two-Story Manors currently in town.
  int get builtHousingCount => buildings.values
      .where(
        (BuildingState b) =>
            b.kind == BuildingKind.residentialLot &&
            b.housingTier != HousingTier.emptyLot,
      )
      .length;

  /// Combined passive Treasury gold per minute across all town buildings.
  int get totalPassiveGoldPerMin {
    double sum = 0.0;
    for (final BuildingState b in buildings.values) {
      sum += b.effectivePassiveGoldPerMin;
    }
    return sum.round();
  }

  /// Advances the simulation using [rawDt] scaled by [timeScale].
  /// Sub-steps large frames so movement & combat stay deterministic.
  void stepWithTimeScale(double rawDt) {
    if (timeScale <= 0.0 || rawDt <= 0.0) {
      return;
    }
    double remaining = (rawDt * timeScale).clamp(0.0, 0.25);
    const double maxStep = 0.05;
    while (remaining > 1e-6) {
      final double step = math.min(maxStep, remaining);
      tick(step);
      remaining -= step;
    }
  }

  /// Advances the simulation deterministically by exactly [dt] seconds.
  void tick(double dt) {
    if (dt <= 0.0) {
      return;
    }
    elapsedSeconds += dt;
    if (wellRestedRemainingSec > 0.0) {
      wellRestedRemainingSec = math.max(0.0, wellRestedRemainingSec - dt);
    }

    // 1. Advance all heroes' daily FSMs and combat actions.
    for (final HeroEntity hero in heroes) {
      heroAi.tickHero(
        hero: hero,
        buildings: buildings,
        monsters: monsters,
        camps: camps,
        researchedSkillIds: researchedSkillIds,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        events: _pendingEvents,
        onMonsterDefeated: _handleMonsterDefeated,
        activeTownGridSize: activeTownGridSize,
        charterStarRank: charterStarRank,
        allHeroes: heroes,
        dungeonPortals: dungeonPortals,
        onHeroKnockedOut: _handleHeroKnockedOut,
      );
    }

    // 1b. Advance Set-Piece Dungeon musters & multi-room combat.
    if (dungeonPortals.isNotEmpty) {
      dungeonSystem.tick(
        portals: dungeonPortals,
        heroes: heroes,
        buildings: buildings,
        charterStarRank: charterStarRank,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        onShardsEarned: (int gained) => bossShards += math.max(0, gained),
        onDungeonCleared: () => totalDungeonsCleared += 1,
        onHeroKnockedOut: _handleHeroKnockedOut,
        events: _pendingEvents,
        isWellRested: isWellRested,
      );
    }

    // 2. Advance monsters and handle any hero knockouts.
    combat.tickMonsters(
      monsters: monsters,
      heroes: heroes,
      dt: dt,
      events: _pendingEvents,
      onHeroKnockedOut: _handleHeroKnockedOut,
    );

    // 3. Remove slain monsters & tick unlocked camp respawns.
    monsters.removeWhere((MonsterEntity m) => !m.isAlive);
    _tickMonsterCamps(dt);

    // 4. Advance the invulnerable Inn Rescue Cart.
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    if (inn != null) {
      rescueCartSystem.tick(
        cart: rescueCart,
        heroes: heroes,
        innBuilding: inn,
        buildings: buildings,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        events: _pendingEvents,
      );
    }

    // 5. Collect building passive gold income & recruit heroes up to pop cap.
    _tickBuildingPassiveIncome(dt);
    _tickHeroRecruitment(dt);

    // 6. Prevent outdoor heroes and monsters from stacking on top of each other.
    _resolveEntitySeparation(dt);
  }

  /// Sets simulation speed (`0.0`, `1.0`, or `2.0`).
  void setTimeScale(double scale) {
    timeScale = scale.clamp(0.0, 4.0);
  }

  /// Evaluates all prerequisites for promoting to the next Town Charter rank.
  CharterProgressStatus? evaluateNextCharter() {
    final CharterTierConfig? next = nextCharter;
    if (next == null) {
      return null;
    }
    final int qualifying = heroes
        .where((HeroEntity h) => h.level >= next.requiredHeroLevel)
        .length;
    final int cottages = builtHousingCount;
    return CharterProgressStatus(
      nextTier: next,
      goldReady: treasuryGold >= next.goldCost,
      shardsReady: bossShards >= next.bossShardCost,
      heroesReady: qualifying >= next.requiredHeroCount,
      cottagesReady: cottages >= next.requiredCottages,
      qualifyingHeroCount: qualifying,
      builtCottageCount: cottages,
    );
  }

  /// Returns `true` when every cost and milestone prerequisite for the next
  /// Town Charter promotion is satisfied.
  bool canPromoteCharter() {
    return evaluateNextCharter()?.canPromote ?? false;
  }

  /// Manually promotes the Town Charter to the next star rank, expanding town
  /// walls, unlocking Perimeter Wilds rings, and updating camp clearances.
  bool promoteCharter() {
    final CharterProgressStatus? status = evaluateNextCharter();
    if (status == null || !status.canPromote) {
      return false;
    }
    final CharterTierConfig next = status.nextTier;
    treasuryGold -= next.goldCost;
    bossShards -= next.bossShardCost;
    charterStarRank = next.starRank;
    activeTownGridSize = next.gridSize;
    layoutVersion += 1;

    _ensureCampsOutsideWalls();
    for (final MonsterCamp camp in camps) {
      if (!camp.isUnlocked && camp.requiredCharterStar <= charterStarRank) {
        camp.isUnlocked = true;
        _spawnCampWave(camp);
      }
    }
    for (final DungeonPortalState portal in dungeonPortals) {
      if (!portal.isUnlocked &&
          portal.config.requiredCharterStar <= charterStarRank) {
        portal.isUnlocked = true;
      }
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.charterPromoted,
        position: config.world.townCenter.clone(),
        value: charterStarRank,
        text: '$charterStarRank★ ${next.title}!',
      ),
    );
    return true;
  }

  /// Converts a building's center coordinate into top-left grid coordinates
  /// `(gridX, gridY)` relative to the current active town bounds.
  (int, int) gridOriginFor(BuildingState building) {
    final WorldConfig w = config.world;
    final double minX = w.minXForGrid(activeTownGridSize);
    final double minY = w.minYForGrid(activeTownGridSize);
    final double left =
        building.position.x - (building.footprintWidthTiles * w.tileSize) / 2.0;
    final double top =
        building.position.y - (building.footprintHeightTiles * w.tileSize) / 2.0;
    return (
      ((left - minX) / w.tileSize).round(),
      ((top - minY) / w.tileSize).round(),
    );
  }

  /// Checks whether a [widthTiles] x [heightTiles] building fits inside the
  /// active walled enclosure at `(gridX, gridY)` without overlapping existing
  /// structures or the central Plaza Well.
  bool canPlaceFootprint({
    required int gridX,
    required int gridY,
    required int widthTiles,
    required int heightTiles,
    String? ignoreBuildingId,
  }) {
    if (gridX < 0 ||
        gridY < 0 ||
        gridX + widthTiles > activeTownGridSize ||
        gridY + heightTiles > activeTownGridSize) {
      return false;
    }
    final WorldConfig w = config.world;
    final double minX = w.minXForGrid(activeTownGridSize);
    final double minY = w.minYForGrid(activeTownGridSize);
    final double candLeft = minX + gridX * w.tileSize;
    final double candTop = minY + gridY * w.tileSize;
    final double candRight = candLeft + widthTiles * w.tileSize;
    final double candBottom = candTop + heightTiles * w.tileSize;

    // Protect central Plaza Well (64x64 around townCenter).
    final double wellMinX = w.townCenter.x - 32.0;
    final double wellMaxX = w.townCenter.x + 32.0;
    final double wellMinY = w.townCenter.y - 32.0;
    final double wellMaxY = w.townCenter.y + 32.0;
    if (candLeft < wellMaxX - 1.0 &&
        candRight > wellMinX + 1.0 &&
        candTop < wellMaxY - 1.0 &&
        candBottom > wellMinY + 1.0) {
      return false;
    }

    for (final BuildingState existing in buildings.values) {
      if (existing.id == ignoreBuildingId) {
        continue;
      }
      final double exHalfW = (existing.footprintWidthTiles * w.tileSize) / 2.0;
      final double exHalfH = (existing.footprintHeightTiles * w.tileSize) / 2.0;
      final double exLeft = existing.position.x - exHalfW;
      final double exRight = existing.position.x + exHalfW;
      final double exTop = existing.position.y - exHalfH;
      final double exBottom = existing.position.y + exHalfH;
      if (candLeft < exRight - 1.0 &&
          candRight > exLeft + 1.0 &&
          candTop < exBottom - 1.0 &&
          candBottom > exTop + 1.0) {
        return false;
      }
    }
    return true;
  }

  /// Finds the first unobstructed tile origin `(gridX, gridY)` inside the
  /// current town enclosure able to fit a [widthTiles] x [heightTiles] building.
  (int, int)? findFirstOpenTile(int widthTiles, int heightTiles) {
    for (int gy = 0; gy <= activeTownGridSize - heightTiles; gy++) {
      for (int gx = 0; gx <= activeTownGridSize - widthTiles; gx++) {
        if (canPlaceFootprint(
          gridX: gx,
          gridY: gy,
          widthTiles: widthTiles,
          heightTiles: heightTiles,
        )) {
          return (gx, gy);
        }
      }
    }
    return null;
  }

  /// Constructs a building from `config.buildableCatalog` at grid `(gridX, gridY)`.
  /// Returns the created [BuildingState] or `null` if blocked/unaffordable.
  BuildingState? constructBuilding(
    String blueprintId,
    int gridX,
    int gridY,
  ) {
    BuildingBlueprintConfig? bp;
    for (final BuildingBlueprintConfig candidate in config.buildableCatalog) {
      if (candidate.id == blueprintId) {
        bp = candidate;
        break;
      }
    }
    if (bp == null || charterStarRank < bp.requiredCharterStar) {
      return null;
    }
    if (treasuryGold < bp.buildCost) {
      return null;
    }

    final int existingCount = buildings.values
        .where(
          (BuildingState b) =>
              b.id == bp!.id || b.id.startsWith('${bp.id}_'),
        )
        .length;
    if (!bp.isRepeatable && existingCount >= bp.maxCount) {
      return null;
    }
    if (existingCount >= bp.maxCount) {
      return null;
    }

    if (!canPlaceFootprint(
      gridX: gridX,
      gridY: gridY,
      widthTiles: bp.footprintWidthTiles,
      heightTiles: bp.footprintHeightTiles,
    )) {
      return null;
    }

    final WorldConfig w = config.world;
    final Vector2 center = Vector2(
      w.minXForGrid(activeTownGridSize) +
          (gridX + bp.footprintWidthTiles / 2.0) * w.tileSize,
      w.minYForGrid(activeTownGridSize) +
          (gridY + bp.footprintHeightTiles / 2.0) * w.tileSize,
    );
    final String instanceId =
        bp.isRepeatable ? '${bp.id}_${_nextBuildingSeq++}' : bp.id;
    final BuildingState created = bp.toState(
      instanceId: instanceId,
      position: center,
    );

    treasuryGold -= bp.buildCost;
    buildings[created.id] = created;
    layoutVersion += 1;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingConstructed,
        position: center.clone(),
        value: bp.buildCost,
        text: created.name,
        entityId: created.id,
      ),
    );
    return created;
  }

  /// Relocates [buildingId] to grid `(gridX, gridY)` during Layout Rearrange Mode
  /// (`2-Star+` Settled Village charter unlock). Returns `true` on success.
  bool moveBuilding(String buildingId, int gridX, int gridY) {
    if (charterStarRank < 2) {
      return false;
    }
    final BuildingState? b = buildings[buildingId];
    if (b == null) {
      return false;
    }
    if (!canPlaceFootprint(
      gridX: gridX,
      gridY: gridY,
      widthTiles: b.footprintWidthTiles,
      heightTiles: b.footprintHeightTiles,
      ignoreBuildingId: buildingId,
    )) {
      return false;
    }
    final WorldConfig w = config.world;
    b.position.x = w.minXForGrid(activeTownGridSize) +
        (gridX + b.footprintWidthTiles / 2.0) * w.tileSize;
    b.position.y = w.minYForGrid(activeTownGridSize) +
        (gridY + b.footprintHeightTiles / 2.0) * w.tileSize;
    layoutVersion += 1;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingMoved,
        position: b.position.clone(),
        text: b.name,
        entityId: b.id,
      ),
    );
    return true;
  }

  /// Upgrades an occupied Cottage to a `Two-Story Manor` (4-Star, Lv.15+ owner).
  bool upgradeCottageToManor(String buildingId) {
    final BuildingState? lot = buildings[buildingId];
    if (lot == null || lot.ownerHeroId == null) {
      return false;
    }
    HeroEntity? owner;
    for (final HeroEntity h in heroes) {
      if (h.id == lot.ownerHeroId) {
        owner = h;
        break;
      }
    }
    if (owner == null) {
      return false;
    }
    final bool ok = economy.upgradeCottageToManor(
      hero: owner,
      lot: lot,
      charterStarRank: charterStarRank,
      smithy: buildings['weapon_smithy'],
      getTreasury: () => treasuryGold,
      setTreasury: (int val) => treasuryGold = math.max(0, val),
    );
    if (ok) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.houseUpgraded,
          position: lot.position.clone(),
          value: EconomySystem.manorUpgradeCost,
          text: lot.name,
          entityId: lot.id,
        ),
      );
    }
    return ok;
  }

  /// Applies [elapsed] offline absence rewards (8-hour overnight tribute cap
  /// and 10-minute `Well-Rested` `+25%` XP/Gold bonus when absent >= 30 min).
  OfflineCatchUpReport applyOfflineAbsence(Duration elapsed) {
    final OfflineCatchUpReport report = offlineCatchUp.calculateAndApply(
      elapsed: elapsed,
      buildings: buildings,
      heroes: heroes,
    );
    treasuryGold += report.housingTributeGold;
    if (report.wellRestedActivated) {
      wellRestedRemainingSec = math.max(
        wellRestedRemainingSec,
        report.wellRestedDurationSec,
      );
    }
    if (report.housingTributeGold > 0 || report.wellRestedActivated) {
      lastOfflineReport = report;
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.offlineCatchUp,
          position: config.world.townCenter.clone(),
          value: report.housingTributeGold,
          text: report.wellRestedActivated
              ? 'Well-Rested! +${report.housingTributeGold}g'
              : '+${report.housingTributeGold}g Tribute',
        ),
      );
    }
    return report;
  }

  /// Clears the stored offline catch-up banner report.
  void clearOfflineReport() {
    lastOfflineReport = null;
  }

  /// Purchases the next infinite micro-upgrade tier for [buildingId] if
  /// Treasury funds are sufficient. Returns `true` on success.
  bool upgradeBuilding(String buildingId) {
    final BuildingState? building = buildings[buildingId];
    if (building == null) {
      return false;
    }
    final int cost = building.nextUpgradeCost;
    if (treasuryGold < cost) {
      return false;
    }
    treasuryGold -= cost;
    building.upgradeLevel += 1;

    if (building.id == 'inn_cozy_tavern') {
      for (final HeroEntity h in heroes) {
        h.cozyBedsBonus = building.totalBonus;
      }
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingUpgraded,
        position: building.position.clone(),
        value: building.upgradeLevel,
        text: '${building.upgradeName} Lv.${building.upgradeLevel}',
        entityId: building.id,
      ),
    );
    return true;
  }

  /// Assigns a Tier-2 or Tier-3 [targetClassId] Career Goal for [heroId].
  /// The hero saves their pocket gold to purchase the Promotion Crest once
  /// level and Specialization Hall prerequisites are met.
  bool setHeroCareerGoal(String heroId, HeroClassId targetClassId) {
    HeroEntity? hero;
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      return false;
    }
    final ClassEvolutionDefinition def =
        ClassEvolutionCatalog.byId(targetClassId);
    if (def.parentClassId != hero.classId) {
      return false;
    }
    hero.careerGoalClassId = targetClassId;
    return true;
  }

  /// Constructs the 4-Star Grandmaster Wing on a Class Specialization Hall,
  /// enabling Level 20 Tier-3 Capstone promotions and ultimate skill tomes.
  bool upgradeToGrandmasterWing(String buildingId) {
    if (charterStarRank < 4) {
      return false;
    }
    final BuildingState? b = buildings[buildingId];
    if (b == null ||
        b.kind != BuildingKind.specializationHall ||
        b.hasGrandmasterWing ||
        treasuryGold < b.grandmasterWingCost) {
      return false;
    }
    treasuryGold -= b.grandmasterWingCost;
    b.hasGrandmasterWing = true;
    layoutVersion += 1;
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.grandmasterWingBuilt,
        position: b.position.clone(),
        value: b.grandmasterWingCost,
        text: '${b.name}: Grandmaster Wing!',
        entityId: b.id,
      ),
    );
    return true;
  }

  /// Sounds the Expedition Horn for Set-Piece Dungeon [dungeonId] with an
  /// optional [bonusIncentiveGold] Treasury reward pool.
  bool soundExpeditionHorn(
    String dungeonId, {
    int bonusIncentiveGold = 0,
  }) {
    for (final DungeonPortalState portal in dungeonPortals) {
      if (portal.config.id == dungeonId) {
        return dungeonSystem.soundExpeditionHorn(
          portal: portal,
          allPortals: dungeonPortals,
          heroes: heroes,
          charterStarRank: charterStarRank,
          getTreasury: () => treasuryGold,
          setTreasury: (int val) => treasuryGold = math.max(0, val),
          events: _pendingEvents,
          bonusIncentiveGold: bonusIncentiveGold,
        );
      }
    }
    return false;
  }

  /// Cancels an active dungeon muster before entry and refunds incentive gold.
  bool cancelDungeonMuster(String dungeonId) {
    for (final DungeonPortalState portal in dungeonPortals) {
      if (portal.config.id == dungeonId) {
        return dungeonSystem.cancelMuster(
          portal: portal,
          heroes: heroes,
          getTreasury: () => treasuryGold,
          setTreasury: (int val) => treasuryGold = math.max(0, val),
        );
      }
    }
    return false;
  }

  /// Researches a Guild Hall or Specialization Hall skill tome using Treasury gold.
  bool researchSkill(String skillId) {
    if (researchedSkillIds.contains(skillId)) {
      return false;
    }
    SkillDefinition? skill;
    for (final SkillDefinition s in config.skills) {
      if (s.id == skillId) {
        skill = s;
        break;
      }
    }
    if (skill == null ||
        charterStarRank < skill.minCharterStar ||
        treasuryGold < skill.researchCost) {
      return false;
    }
    final BuildingState? guild = buildings[skill.buildingId];
    if (skill.requiredClassId != null && guild == null) {
      return false;
    }
    if (skill.requiresGrandmasterWing && !(guild?.hasGrandmasterWing ?? false)) {
      return false;
    }
    treasuryGold -= skill.researchCost;
    researchedSkillIds.add(skill.id);

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.skillResearched,
        position: (guild?.position ?? config.world.townCenter).clone(),
        value: skill.researchCost,
        text: 'Researched ${skill.name}',
        entityId: skill.id,
      ),
    );
    return true;
  }

  /// Spends [bountyFlagCost] from Treasury to place a Priority Bounty Flag on
  /// an active living monster. Returns `true` on success.
  bool placeBountyFlag(String monsterId) {
    final int cost = config.simulation.bountyFlagCost;
    if (treasuryGold < cost) {
      return false;
    }
    for (final MonsterEntity monster in monsters) {
      if (monster.id == monsterId && monster.isAlive && !monster.hasBountyFlag) {
        treasuryGold -= cost;
        monster.hasBountyFlag = true;
        return true;
      }
    }
    return false;
  }

  /// Returns and clears all pending visual events since the last drain.
  List<SimulationEvent> drainEvents() {
    if (_pendingEvents.isEmpty) {
      return const <SimulationEvent>[];
    }
    final List<SimulationEvent> copy = List<SimulationEvent>.from(_pendingEvents);
    _pendingEvents.clear();
    return copy;
  }

  void _handleMonsterDefeated(HeroEntity killer, MonsterEntity defeated) {
    final int bountyBonus =
        defeated.hasBountyFlag ? config.simulation.bountyBonusReward : 0;
    final double wrMult = isWellRested
        ? (1.0 + OfflineCatchUpSystem.wellRestedBonusMultiplier)
        : 1.0;
    final double goldMult = wrMult * (1.0 + killer.bonusGoldMultiplier);
    final int adjustedDrop = (defeated.goldDrop * goldMult).round();
    final int totalGold = adjustedDrop + bountyBonus;

    killer.pocketGold += totalGold;
    killer.goldEarnedThisTrip += totalGold;
    killer.targetMonsterId = null;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.coinPop,
        position: defeated.position.clone(),
        value: totalGold,
        text: '+${totalGold}g',
        entityId: killer.id,
      ),
    );

    if (bountyBonus > 0) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.bountyClaimed,
          position: defeated.position.clone(),
          value: bountyBonus,
          text: 'BOUNTY +${bountyBonus}g!',
          entityId: killer.id,
        ),
      );
    }

    final double shardChance = defeated.bossShardDropChance.clamp(0.0, 1.0);
    if (shardChance > 0.0 && _random.nextDouble() < shardChance) {
      final int gained = math.max(1, defeated.bossShardDropCount);
      bossShards += gained;
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.bossShardDrop,
          position: defeated.position.clone(),
          value: gained,
          text: '+$gained Boss Shard${gained > 1 ? 's' : ''}!',
          entityId: killer.id,
        ),
      );
    }

    final int adjustedXp = (defeated.xpReward * wrMult).round();
    final bool leveledUp = killer.grantXp(adjustedXp);
    if (leveledUp) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.levelUp,
          position: killer.position.clone(),
          value: killer.level,
          text: 'LEVEL UP!',
          entityId: killer.id,
        ),
      );
    }
  }

  void _handleHeroKnockedOut(HeroEntity downedHero) {
    // Immediately clear aggro on all monsters locked onto this downed hero.
    for (final MonsterEntity m in monsters) {
      if (m.targetHeroId == downedHero.id) {
        m.clearAggro();
      }
    }
    rescueCartSystem.enqueueHero(rescueCart, downedHero.id);
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.heroKnockedOut,
        position: downedHero.position.clone(),
        entityId: downedHero.id,
      ),
    );
  }

  void _tickMonsterCamps(double dt) {
    for (final MonsterCamp camp in camps) {
      if (!camp.isUnlocked) {
        continue;
      }
      final int aliveCount = monsters
          .where((MonsterEntity m) => m.campId == camp.id && m.isAlive)
          .length;
      if (aliveCount > 0) {
        camp.respawnTimer = camp.respawnDelaySec;
        continue;
      }
      camp.respawnTimer -= dt;
      if (camp.respawnTimer <= 0.0) {
        _spawnCampWave(camp);
        camp.respawnTimer = camp.respawnDelaySec;
      }
    }
  }

  void _ensureCampsOutsideWalls() {
    final WorldConfig w = config.world;
    final double half = w.halfExtentForGrid(activeTownGridSize);
    const double margin = 130.0;
    final double requiredExtent = half + margin;

    for (final MonsterCamp camp in camps) {
      final double dx = camp.position.x - w.townCenter.x;
      final double dy = camp.position.y - w.townCenter.y;
      final double maxAbs = math.max(dx.abs(), dy.abs());
      if (maxAbs < requiredExtent) {
        if (maxAbs <= 1e-3) {
          camp.position.x = w.townCenter.x;
          camp.position.y =
              (w.townCenter.y + requiredExtent).clamp(80.0, w.height - 80.0);
        } else {
          final double scale = requiredExtent / maxAbs;
          camp.position.x =
              (w.townCenter.x + dx * scale).clamp(80.0, w.width - 80.0);
          camp.position.y =
              (w.townCenter.y + dy * scale).clamp(80.0, w.height - 80.0);
        }
        for (final MonsterEntity m in monsters) {
          if (m.campId == camp.id) {
            m.homePosition.x = camp.position.x;
            m.homePosition.y = camp.position.y;
            if (w.isInsideTownForGrid(m.position, activeTownGridSize)) {
              m.position.x = camp.position.x;
              m.position.y = camp.position.y;
            }
          }
        }
      }
    }

    for (final DungeonPortalState portal in dungeonPortals) {
      final double dx = portal.position.x - w.townCenter.x;
      final double dy = portal.position.y - w.townCenter.y;
      final double maxAbs = math.max(dx.abs(), dy.abs());
      if (maxAbs < requiredExtent + 40.0) {
        final double pushExtent = requiredExtent + 40.0;
        if (maxAbs <= 1e-3) {
          portal.position.x = w.townCenter.x;
          portal.position.y =
              (w.townCenter.y + pushExtent).clamp(96.0, w.height - 96.0);
        } else {
          final double scale = pushExtent / maxAbs;
          portal.position.x =
              (w.townCenter.x + dx * scale).clamp(96.0, w.width - 96.0);
          portal.position.y =
              (w.townCenter.y + dy * scale).clamp(96.0, w.height - 96.0);
        }
      }
    }
  }

  void _tickBuildingPassiveIncome(double dt) {
    for (final BuildingState b in buildings.values) {
      final double perMin = b.effectivePassiveGoldPerMin;
      if (perMin <= 0.0) {
        continue;
      }
      b.passiveIncomeTimerSec -= dt;
      if (b.passiveIncomeTimerSec <= 0.0) {
        b.passiveIncomeTimerSec = 10.0;
        final int payout = math.max(1, (perMin / 6.0).round());
        treasuryGold += payout;
        _pendingEvents.add(
          SimulationEvent(
            type: SimulationEventType.rentCollected,
            position: b.position.clone(),
            value: payout,
            text: '+${payout}g',
            entityId: b.id,
          ),
        );
      }
    }
  }

  void _tickHeroRecruitment(double dt) {
    final int popCap = currentCharter.populationCap;
    if (heroes.length >= popCap) {
      _recruitTimerSec = 15.0;
      return;
    }
    _recruitTimerSec -= dt;
    if (_recruitTimerSec > 0.0) {
      return;
    }
    _recruitTimerSec = 15.0;

    final List<HeroRole> roleRotation = <HeroRole>[
      if (config.classes.containsKey(HeroRole.squire)) HeroRole.squire,
      if (config.classes.containsKey(HeroRole.apprentice)) HeroRole.apprentice,
      if (config.classes.containsKey(HeroRole.scout)) HeroRole.scout,
      if (config.classes.containsKey(HeroRole.acolyte)) HeroRole.acolyte,
    ];
    if (roleRotation.isEmpty) {
      return;
    }
    final HeroRole chosenRole = roleRotation[heroes.length % roleRotation.length];
    final HeroClassConfig? cls = config.classes[chosenRole];
    if (cls == null) {
      return;
    }

    const List<String> names = <String>[
      'Alden Hearth',
      'Lyra Windstep',
      'Cedric Ironwood',
      'Mira Dawnbloom',
      'Garrick Stone',
      'Elena Brightbow',
      'Tomas Sunwarden',
      'Nora Frostweave',
      'Bram Oakshield',
      'Sylvia Starling',
      'Oren Emberhand',
      'Faye Meadowbrook',
      'Dorian Silverleaf',
      'Tessa Goldcrest',
      'Corin Mossfoot',
      'Evelyn Highwater',
    ];
    final int seq = _nextHeroSeq++;
    final String heroName = names[seq % names.length];
    final PersonalityTrait trait =
        PersonalityTrait.values[seq % PersonalityTrait.values.length];
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;

    heroes.add(
      HeroEntity(
        id: 'hero_recruit_$seq',
        name: heroName,
        role: chosenRole,
        aiRole: cls.aiRole,
        trait: trait,
        level: 1,
        baseHp: cls.baseHp,
        baseMp: cls.baseMp,
        baseAtk: cls.baseAtk,
        baseDef: cls.baseDef,
        moveSpeed: cls.moveSpeedPxPerSec,
        attackRange: cls.attackRangePx,
        kiteMinDistance: cls.kiteMinDistancePx,
        attackInterval: cls.attackIntervalSec,
        potionHpThreshold: cls.potionHpThreshold,
        fleeHpThreshold: cls.fleeHpThreshold,
        maxPotions: cls.maxPotions,
        pocketGold: 50,
        xpCurveBase: config.simulation.xpCurveBase,
        xpCurveExponent: config.simulation.xpCurveExponent,
        position: innPos.clone(),
        insideBuildingId: inn?.id,
        buildingVisitRemaining: 1.5,
        cozyBedsBonus: inn?.totalBonus ?? 0.0,
      ),
    );
  }

  void _spawnCampWave(MonsterCamp camp) {
    final MonsterArchetypeConfig? arch = config.monsters[camp.monsterId];
    if (arch == null) {
      return;
    }
    for (int i = 0; i < camp.spawnCount; i++) {
      final double angle =
          (i * math.pi) + (_random.nextDouble() - 0.5) * 0.6;
      final double radius = 26.0 + i * 10.0;
      final Vector2 spawnPos = Vector2(
        (camp.position.x + math.cos(angle) * radius)
            .clamp(32.0, config.world.width - 32.0),
        (camp.position.y + math.sin(angle) * radius)
            .clamp(32.0, config.world.height - 32.0),
      );
      monsters.add(
        MonsterEntity(
          id: '${camp.id}_${_nextMonsterSeq++}',
          archetypeId: arch.id,
          campId: camp.id,
          name: arch.name,
          level: arch.level,
          maxHp: arch.maxHp,
          atk: arch.atk,
          def: arch.def,
          moveSpeed: arch.moveSpeedPxPerSec,
          attackInterval: arch.attackIntervalSec,
          xpReward: arch.xpReward,
          goldDrop: arch.goldDrop,
          position: spawnPos,
          homePosition: camp.position,
          ring: arch.ring,
          visualScale: arch.visualScale,
          isElite: arch.isElite,
          signatureSkillId: arch.signatureSkillId,
          signatureCooldownSec: arch.signatureCooldownSec,
          bossShardDropChance: arch.bossShardDropChance,
          bossShardDropCount: arch.bossShardDropCount,
        ),
      );
    }
  }

  void _resolveEntitySeparation(double dt) {
    const double heroHeroMinSep = 30.0;
    const double monsterMonsterMinSep = 32.0;
    const double heroMonsterMinSep = 32.0;
    final double maxPush = 180.0 * dt;

    final List<HeroEntity> outdoorHeroes = heroes
        .where(
          (HeroEntity h) =>
              !h.isInsideBuilding && !h.isCarriedByCart && !h.isInDungeon,
        )
        .toList(growable: false);
    final List<MonsterEntity> livingMonsters =
        monsters.where((MonsterEntity m) => m.isAlive).toList(growable: false);

    // Hero vs. Hero
    for (int i = 0; i < outdoorHeroes.length; i++) {
      for (int j = i + 1; j < outdoorHeroes.length; j++) {
        final HeroEntity a = outdoorHeroes[i];
        final HeroEntity b = outdoorHeroes[j];
        if (a.isKnockedOut && b.isKnockedOut) {
          continue;
        }
        final double shareA = a.isKnockedOut ? 0.0 : (b.isKnockedOut ? 1.0 : 0.5);
        final double shareB = b.isKnockedOut ? 0.0 : (a.isKnockedOut ? 1.0 : 0.5);
        _separatePair(
          a.position,
          b.position,
          minDist: heroHeroMinSep,
          maxPush: maxPush,
          shareA: shareA,
          shareB: shareB,
          tieAngle: (i + 1) * 1.7 + j * 0.9,
        );
      }
    }

    // Monster vs. Monster
    for (int i = 0; i < livingMonsters.length; i++) {
      for (int j = i + 1; j < livingMonsters.length; j++) {
        _separatePair(
          livingMonsters[i].position,
          livingMonsters[j].position,
          minDist: monsterMonsterMinSep,
          maxPush: maxPush,
          shareA: 0.5,
          shareB: 0.5,
          tieAngle: (i + 2) * 1.3 + j * 1.1,
        );
      }
    }

    // Hero vs. Monster (keeps melee units cleanly face-to-face inside 46px range)
    for (int i = 0; i < outdoorHeroes.length; i++) {
      final HeroEntity h = outdoorHeroes[i];
      for (int j = 0; j < livingMonsters.length; j++) {
        final MonsterEntity m = livingMonsters[j];
        final double shareH = h.isKnockedOut ? 0.0 : 0.5;
        final double shareM = h.isKnockedOut ? 1.0 : 0.5;
        _separatePair(
          h.position,
          m.position,
          minDist: heroMonsterMinSep,
          maxPush: maxPush,
          shareA: shareH,
          shareB: shareM,
          tieAngle: (i + 1) * 2.1 + j * 0.7,
        );
      }
    }
  }

  void _separatePair(
    Vector2 posA,
    Vector2 posB, {
    required double minDist,
    required double maxPush,
    required double shareA,
    required double shareB,
    required double tieAngle,
  }) {
    final double dx = posB.x - posA.x;
    final double dy = posB.y - posA.y;
    final double dist = math.sqrt(dx * dx + dy * dy);
    if (dist >= minDist) {
      return;
    }

    final double nx;
    final double ny;
    if (dist <= 1e-3) {
      nx = math.cos(tieAngle);
      ny = math.sin(tieAngle);
    } else {
      nx = dx / dist;
      ny = dy / dist;
    }

    final double overlap = minDist - dist;
    final double totalPush = math.min(overlap, maxPush);
    if (shareA > 0.0) {
      _applyClampedOffset(posA, -nx * totalPush * shareA, -ny * totalPush * shareA);
    }
    if (shareB > 0.0) {
      _applyClampedOffset(posB, nx * totalPush * shareB, ny * totalPush * shareB);
    }
  }

  void _applyClampedOffset(Vector2 pos, double ox, double oy) {
    final double nextX = (pos.x + ox).clamp(24.0, config.world.width - 24.0);
    final double nextY = (pos.y + oy).clamp(24.0, config.world.height - 24.0);
    final Vector2 candidate = Vector2(nextX, nextY);
    if (config.world.isInsideTownForGrid(candidate, activeTownGridSize) !=
        config.world.isInsideTownForGrid(pos, activeTownGridSize)) {
      return;
    }
    pos.x = nextX;
    pos.y = nextY;
  }
}
