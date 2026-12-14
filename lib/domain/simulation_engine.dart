import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'economy_system.dart';
import 'hero_ai_state_machine.dart';
import 'models.dart';
import 'rescue_cart_system.dart';

/// Pure-Dart deterministic simulation engine orchestrating town economy,
/// autonomous hero FSMs, Ring 1 monster camps, combat, and the Rescue Cart.
class SimulationEngine {
  /// Constructs a simulation engine from a validated [config].
  SimulationEngine._({
    required this.config,
    required math.Random random,
  })  : _random = random,
        treasuryGold = config.simulation.startingTreasuryGold,
        economy = EconomySystem(config.simulation),
        combat = CombatSystem(random: random) {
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

    for (final BuildingConfig b in config.buildings) {
      buildings[b.id] = b.toState();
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
      final MonsterCamp camp = MonsterCamp(
        id: c.id,
        monsterId: c.monsterId,
        position: c.position,
        spawnCount: c.spawnCount,
        respawnDelaySec: c.respawnDelaySec,
      );
      camps.add(camp);
      _spawnCampWave(camp);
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

  /// Immutable configuration driving this simulation.
  final GameConfig config;

  final math.Random _random;

  /// Economy helper.
  late final EconomySystem economy;

  /// Combat system.
  late final CombatSystem combat;

  /// Rescue Cart system.
  late final RescueCartSystem rescueCartSystem;

  /// Hero AI state machine.
  late final HeroAiStateMachine heroAi;

  /// Player's Town Treasury gold (`>= 0`).
  int treasuryGold;

  /// Current simulation speed multiplier (`0.0` paused, `1.0`, or `2.0`).
  double timeScale = 1.0;

  /// Elapsed simulated seconds.
  double elapsedSeconds = 0.0;

  /// Pre-placed town buildings keyed by building ID.
  final Map<String, BuildingState> buildings = <String, BuildingState>{};

  /// Active hero roster.
  final List<HeroEntity> heroes = <HeroEntity>[];

  /// Active Ring 1 monster camps.
  final List<MonsterCamp> camps = <MonsterCamp>[];

  /// Active monsters currently alive on the field.
  final List<MonsterEntity> monsters = <MonsterEntity>[];

  /// Invulnerable Inn Rescue Cart state.
  late final RescueCartEntity rescueCart;

  /// Skill IDs researched by the player at Guild Halls.
  final Set<String> researchedSkillIds = <String>{};

  final List<SimulationEvent> _pendingEvents = <SimulationEvent>[];
  int _nextMonsterSeq = 1;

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

    // 3. Remove slain monsters & tick camp respawns.
    monsters.removeWhere((MonsterEntity m) => !m.isAlive);
    _tickMonsterCamps(dt);

    // 4. Advance the invulnerable Inn Rescue Cart.
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    if (inn != null) {
      rescueCartSystem.tick(
        cart: rescueCart,
        heroes: heroes,
        innBuilding: inn,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        events: _pendingEvents,
      );
    }

    // 5. Prevent outdoor heroes and monsters from stacking on top of each other.
    _resolveEntitySeparation(dt);
  }

  /// Sets simulation speed (`0.0`, `1.0`, or `2.0`).
  void setTimeScale(double scale) {
    timeScale = scale.clamp(0.0, 4.0);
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

  /// Researches a Guild Hall skill tome using Treasury gold.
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
    if (skill == null || treasuryGold < skill.researchCost) {
      return false;
    }
    treasuryGold -= skill.researchCost;
    researchedSkillIds.add(skill.id);

    final BuildingState? guild = buildings[skill.buildingId];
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
    final int totalGold = defeated.goldDrop + bountyBonus;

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

    final bool leveledUp = killer.grantXp(defeated.xpReward);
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
        .where((HeroEntity h) => !h.isInsideBuilding && !h.isCarriedByCart)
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
    if (config.world.isInsideTown(candidate) != config.world.isInsideTown(pos)) {
      return;
    }
    pos.x = nextX;
    pos.y = nextY;
  }
}
