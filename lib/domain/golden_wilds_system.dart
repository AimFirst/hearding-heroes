import 'dart:math' as math;

import 'config.dart';
import 'models.dart';
import 'town_layout.dart';

/// Archetype variants for timed Golden Wilds Sightings (GDD §7.1).
enum GoldenSightingKind {
  goldenSlime,
  gildedGoblin,
  starlightStag,
}

/// Immutable tuning specification for a Golden Wilds rare creature.
class GoldenSightingDefinition {
  /// Creates a Golden Wilds sighting definition.
  const GoldenSightingDefinition({
    required this.kind,
    required this.archetypeId,
    required this.displayName,
    required this.baseHp,
    required this.baseAtk,
    required this.baseDef,
    required this.moveSpeed,
    required this.baseGoldDrop,
    required this.baseXpReward,
    required this.basePolishReward,
    this.visualScale = 1.25,
  });

  final GoldenSightingKind kind;
  final String archetypeId;
  final String displayName;
  final int baseHp;
  final int baseAtk;
  final int baseDef;
  final double moveSpeed;
  final int baseGoldDrop;
  final int baseXpReward;
  final int basePolishReward;
  final double visualScale;
}

/// Pure-Dart spawner and escape-timer manager for periodic Golden Wilds
/// Sightings rewarding persistent **Starlight Polish** & *Gilded Fortune*.
class GoldenWildsSystem {
  /// Creates a Golden Wilds system seeded by [random].
  GoldenWildsSystem({
    required math.Random random,
  }) : _random = random {
    nextSpawnTimerSec = _rollSpawnDelay();
  }

  final math.Random _random;

  /// Minimum active simulation interval between sightings (`3 minutes`).
  static const double spawnMinSec = 180.0;

  /// Maximum active simulation interval between sightings (`5 minutes`).
  static const double spawnMaxSec = 300.0;

  /// Seconds a sighting lingers before fleeing back into the wilds.
  static const double escapeDurationSec = 60.0;

  /// Duration of the *Gilded Fortune* gold bonus buff granted on defeat.
  static const double gildedFortuneDurationSec = 60.0;

  /// Bonus gold drop fraction granted while *Gilded Fortune* is active (`+25%`).
  static const double gildedFortuneGoldBonus = 0.25;

  /// Built-in Golden Wilds sighting definitions.
  static const List<GoldenSightingDefinition> definitions =
      <GoldenSightingDefinition>[
    GoldenSightingDefinition(
      kind: GoldenSightingKind.goldenSlime,
      archetypeId: 'golden_slime',
      displayName: 'Golden Slime',
      baseHp: 85,
      baseAtk: 7,
      baseDef: 2,
      moveSpeed: 42.0,
      baseGoldDrop: 90,
      baseXpReward: 55,
      basePolishReward: 1,
      visualScale: 1.25,
    ),
    GoldenSightingDefinition(
      kind: GoldenSightingKind.gildedGoblin,
      archetypeId: 'gilded_goblin',
      displayName: 'Gilded Goblin',
      baseHp: 110,
      baseAtk: 10,
      baseDef: 3,
      moveSpeed: 54.0,
      baseGoldDrop: 120,
      baseXpReward: 75,
      basePolishReward: 1,
      visualScale: 1.25,
    ),
    GoldenSightingDefinition(
      kind: GoldenSightingKind.starlightStag,
      archetypeId: 'starlight_stag',
      displayName: 'Starlight Stag',
      baseHp: 165,
      baseAtk: 12,
      baseDef: 5,
      moveSpeed: 62.0,
      baseGoldDrop: 185,
      baseXpReward: 120,
      basePolishReward: 2,
      visualScale: 1.38,
    ),
  ];

  /// Seconds remaining until the next Golden Wilds sighting spawns.
  double nextSpawnTimerSec = 210.0;

  /// Instance ID of the currently active Golden Wilds monster, if any.
  String? activeMonsterId;

  /// Monotonic counter for generated sighting entity IDs.
  int nextSightingSeq = 1;

  /// Advances active sighting escape timer or spawns a new sighting once
  /// [nextSpawnTimerSec] elapses. Returns the newly spawned entity if any.
  MonsterEntity? tick({
    required double dt,
    required int charterStarRank,
    required double enemyStatMultiplier,
    required double enemyRewardMultiplier,
    required WorldConfig world,
    required int activeTownGridSize,
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required List<SimulationEvent> events,
  }) {
    if (dt <= 0.0) {
      return null;
    }

    if (activeMonsterId != null) {
      MonsterEntity? active;
      int activeIndex = -1;
      for (int i = 0; i < monsters.length; i++) {
        if (monsters[i].id == activeMonsterId) {
          active = monsters[i];
          activeIndex = i;
          break;
        }
      }
      if (active == null || !active.isAlive) {
        activeMonsterId = null;
        nextSpawnTimerSec = _rollSpawnDelay();
        return null;
      }

      active.escapeTimerRemaining =
          math.max(0.0, active.escapeTimerRemaining - dt);
      if (active.escapeTimerRemaining <= 0.0) {
        final Vector2 fleePos = active.position.clone();
        final String fledName = active.name;
        final String fledId = active.id;
        active.currentHp = 0.0;
        monsters.removeAt(activeIndex);
        for (final HeroEntity h in heroes) {
          if (h.targetMonsterId == fledId) {
            h.targetMonsterId = null;
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.goldenSightingEscaped,
            position: fleePos,
            text: '$fledName escaped!',
            entityId: fledId,
          ),
        );
        activeMonsterId = null;
        nextSpawnTimerSec = _rollSpawnDelay();
      }
      return null;
    }

    nextSpawnTimerSec -= dt;
    if (nextSpawnTimerSec <= 0.0) {
      return spawnSighting(
        charterStarRank: charterStarRank,
        enemyStatMultiplier: enemyStatMultiplier,
        enemyRewardMultiplier: enemyRewardMultiplier,
        world: world,
        activeTownGridSize: activeTownGridSize,
        monsters: monsters,
        events: events,
      );
    }
    return null;
  }

  /// Spawns a Golden Wilds sighting outside the town walls at a random perimeter
  /// angle and arms its 60-second escape countdown.
  MonsterEntity spawnSighting({
    required int charterStarRank,
    required double enemyStatMultiplier,
    required double enemyRewardMultiplier,
    required WorldConfig world,
    required int activeTownGridSize,
    required List<MonsterEntity> monsters,
    required List<SimulationEvent> events,
    GoldenSightingKind? forcedKind,
  }) {
    // Clear any stale previous sighting reference.
    if (activeMonsterId != null) {
      monsters.removeWhere((MonsterEntity m) => m.id == activeMonsterId);
      activeMonsterId = null;
    }

    final int star = charterStarRank.clamp(1, 5);
    final GoldenSightingDefinition def;
    if (forcedKind != null) {
      def = definitions.firstWhere(
        (GoldenSightingDefinition d) => d.kind == forcedKind,
      );
    } else {
      final int poolSize = star >= 2 ? definitions.length : 2;
      def = definitions[_random.nextInt(poolSize)];
    }

    final double halfExtent = world.halfExtentForGrid(activeTownGridSize);
    final double maxBound = math.min(world.width, world.height) * 0.45;
    final double minDist = math.min(halfExtent + 360.0, maxBound);
    final double maxDist = math.max(minDist, math.min(halfExtent + 620.0, maxBound));

    // Spawn in diagonal wilds quadrants well clear of all 4 cardinal town gates.
    const List<(double, double)> diagonalBands = <(double, double)>[
      (0.48, 1.09), // SE wilds
      (2.05, 2.66), // SW wilds
      (3.62, 4.23), // NW wilds
      (5.19, 5.80), // NE wilds
    ];
    const double minGateClearance = 360.0;

    bool isFarFromAllGates(Vector2 candidate) {
      for (final CardinalGate gate in CardinalGate.values) {
        final Vector2 gatePos = world.gatePositionForGrid(gate, activeTownGridSize);
        if (candidate.distanceTo(gatePos) < minGateClearance) {
          return false;
        }
      }
      return true;
    }

    Vector2 spawnPos = Vector2(
      (world.townCenter.x + maxBound * 0.7).clamp(120.0, world.width - 120.0),
      (world.townCenter.y + maxBound * 0.7).clamp(120.0, world.height - 120.0),
    );
    double bestMinGateDist = -1.0;
    for (int attempt = 0; attempt < 16; attempt++) {
      final (double lo, double hi) =
          diagonalBands[_random.nextInt(diagonalBands.length)];
      final double angle = lo + _random.nextDouble() * (hi - lo);
      final double ringDist =
          minDist + _random.nextDouble() * (maxDist - minDist);
      final Vector2 candidate = Vector2(
        (world.townCenter.x + math.cos(angle) * ringDist)
            .clamp(120.0, world.width - 120.0),
        (world.townCenter.y + math.sin(angle) * ringDist)
            .clamp(120.0, world.height - 120.0),
      );
      if (isFarFromAllGates(candidate)) {
        spawnPos = candidate;
        break;
      }
      double nearestGate = double.infinity;
      for (final CardinalGate gate in CardinalGate.values) {
        final double d =
            candidate.distanceTo(world.gatePositionForGrid(gate, activeTownGridSize));
        if (d < nearestGate) {
          nearestGate = d;
        }
      }
      if (nearestGate > bestMinGateDist) {
        bestMinGateDist = nearestGate;
        spawnPos = candidate;
      }
    }

    final int level = math.max(1, (star - 1) * 4 + (def.kind == GoldenSightingKind.starlightStag ? 3 : 1));
    final double starStatScale = 1.0 + (star - 1) * 0.75;
    final double starRewardScale = 1.0 + (star - 1) * 0.55;
    final int polishReward = def.basePolishReward + (star >= 4 ? 1 : 0);

    final int seq = nextSightingSeq++;
    final MonsterEntity entity = MonsterEntity(
      id: 'golden_${def.archetypeId}_$seq',
      archetypeId: def.archetypeId,
      campId: 'golden_wilds',
      name: def.displayName,
      level: level,
      maxHp: math.max(20, (def.baseHp * starStatScale * enemyStatMultiplier).round()),
      atk: math.max(1, (def.baseAtk * starStatScale * enemyStatMultiplier).round()),
      def: math.max(0, (def.baseDef * starStatScale).round()),
      moveSpeed: def.moveSpeed,
      attackInterval: 1.5,
      xpReward: math.max(10, (def.baseXpReward * starRewardScale * enemyRewardMultiplier).round()),
      goldDrop: math.max(20, (def.baseGoldDrop * starRewardScale * enemyRewardMultiplier).round()),
      position: spawnPos,
      homePosition: spawnPos.clone(),
      ring: math.min(3, math.max(1, (star + 1) ~/ 2)),
      visualScale: def.visualScale,
      isElite: true,
      isGoldenSighting: true,
      escapeTimerRemaining: escapeDurationSec,
      escapeTimerTotal: escapeDurationSec,
      starlightPolishReward: polishReward,
    );

    monsters.add(entity);
    activeMonsterId = entity.id;
    nextSpawnTimerSec = _rollSpawnDelay();

    events.add(
      SimulationEvent(
        type: SimulationEventType.goldenSightingSpawned,
        position: spawnPos.clone(),
        value: polishReward,
        text: '${entity.name} spotted!',
        entityId: entity.id,
      ),
    );
    return entity;
  }

  /// Clears active tracking when a sighting is slain and rolls a new spawn delay.
  void notifyDefeated(String monsterId) {
    if (activeMonsterId == monsterId) {
      activeMonsterId = null;
      nextSpawnTimerSec = _rollSpawnDelay();
    }
  }

  /// Resets state cleanly when Founding a New Charter.
  void resetForNewCharter() {
    activeMonsterId = null;
    nextSpawnTimerSec = _rollSpawnDelay();
  }

  double _rollSpawnDelay() {
    return spawnMinSec + _random.nextDouble() * (spawnMaxSec - spawnMinSec);
  }
}
