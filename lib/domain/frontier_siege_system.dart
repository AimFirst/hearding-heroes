import 'dart:math' as math;

import 'config.dart';
import 'models.dart';
import 'town_layout.dart';

/// Lifecycle phase of an escalating Frontier Siege boss event.
enum SiegePhase {
  dormant,
  warning,
  active,
}

/// Rotating visual/mechanic archetype for Frontier Siege bosses.
class SiegeBossArchetype {
  /// Creates a siege boss archetype.
  const SiegeBossArchetype({
    required this.archetypeId,
    required this.title,
    required this.signatureSkillId,
    required this.signatureCooldownSec,
    required this.visualScale,
    required this.attackIntervalSec,
    required this.attackRangePx,
    required this.escortArchetypeId,
  });

  final String archetypeId;
  final String title;
  final String signatureSkillId;
  final double signatureCooldownSec;
  final double visualScale;
  final double attackIntervalSec;
  final double attackRangePx;
  final String escortArchetypeId;
}

/// Payout awarded upon defeating a Frontier Siege boss.
class SiegeVictoryReward {
  /// Creates a siege victory reward record.
  const SiegeVictoryReward({
    required this.defeatedRank,
    required this.shardReward,
    required this.treasuryReward,
  });

  final int defeatedRank;
  final int shardReward;
  final int treasuryReward;
}

/// Pure-Dart orchestrator for escalating Town-Gate **Frontier Siege** bosses
/// that march toward the town walls and require town-wide defense.
///
/// Each victory escalates [siegeRank] permanently for the active Charter run;
/// `Found a New Charter` (Prestige) resets [siegeRank] back to `1`.
class FrontierSiegeSystem {
  /// Creates a Frontier Siege system seeded with [random].
  FrontierSiegeSystem({required math.Random random}) : _random = random;

  final math.Random _random;

  /// Initial grace period before the first Siege warning (seconds).
  static const double initialGraceSec = 180.0;

  /// Minimum cooldown between subsequent Siege warnings (seconds).
  static const double respawnMinSec = 240.0;

  /// Maximum cooldown between subsequent Siege warnings (seconds).
  static const double respawnMaxSec = 300.0;

  /// Minimum cooldown after a failed Siege gate breach (seconds).
  static const double breachRespawnMinSec = 900.0;

  /// Maximum cooldown after a failed Siege gate breach (seconds).
  static const double breachRespawnMaxSec = 1080.0;

  /// Warning countdown before the boss spawns outside the gate (seconds).
  static const double warningDurationSec = 30.0;

  /// Maximum duration before an undefeated Siege boss breaches the gate.
  static const double activeTimeoutSec = 120.0;

  /// Uncontested gate-sieging seconds required to trigger a cozy Gate Breach.
  static const double breachThresholdSec = 12.0;

  /// Duration of the `"Town Rattled"` passive-income penalty after a breach.
  static const double townRattledDurationSec = 45.0;

  /// Fractional passive-income reduction applied while Town Rattled (`-15%`).
  static const double townRattledPenalty = 0.15;

  /// Rotating 5-boss Frontier Siege roster using storybook monster sprites.
  static const List<SiegeBossArchetype> archetypes = <SiegeBossArchetype>[
    SiegeBossArchetype(
      archetypeId: 'timber_wolf',
      title: 'Siege Timber Alpha',
      signatureSkillId: 'hamstring_lunge',
      signatureCooldownSec: 6.5,
      visualScale: 1.80,
      attackIntervalSec: 1.15,
      attackRangePx: 48.0,
      escortArchetypeId: 'thorn_goblin',
    ),
    SiegeBossArchetype(
      archetypeId: 'moss_golem',
      title: 'Briar War-Golem',
      signatureSkillId: 'ground_slam',
      signatureCooldownSec: 7.5,
      visualScale: 1.85,
      attackIntervalSec: 1.45,
      attackRangePx: 50.0,
      escortArchetypeId: 'forest_slime',
    ),
    SiegeBossArchetype(
      archetypeId: 'deep_swamp_hydra',
      title: 'Mire Plague Hydra',
      signatureSkillId: 'triple_snap',
      signatureCooldownSec: 6.5,
      visualScale: 1.92,
      attackIntervalSec: 1.25,
      attackRangePx: 52.0,
      escortArchetypeId: 'mire_lurker_shaman',
    ),
    SiegeBossArchetype(
      archetypeId: 'briar_dreadknight',
      title: 'Dreadknight Warlord',
      signatureSkillId: 'thorny_bulwark',
      signatureCooldownSec: 8.0,
      visualScale: 1.96,
      attackIntervalSec: 1.20,
      attackRangePx: 52.0,
      escortArchetypeId: 'thorn_goblin',
    ),
    SiegeBossArchetype(
      archetypeId: 'glacial_wyrm',
      title: 'Frostfire Wyrmlord',
      signatureSkillId: 'frostfire_breath',
      signatureCooldownSec: 7.0,
      visualScale: 2.05,
      attackIntervalSec: 1.30,
      attackRangePx: 155.0,
      escortArchetypeId: 'mire_lurker_shaman',
    ),
  ];

  /// Current escalating Siege Rank (`1, 2, 3...`, reset on Prestige).
  int siegeRank = 1;

  /// Number of Siege bosses defeated during the active Charter run.
  int siegesDefeatedThisRun = 0;

  /// Seconds between automated Gate Watchtower siege volleys.
  static const double watchtowerFireIntervalSec = 2.5;

  /// Remaining cooldown until the next Gate Watchtower volley.
  double watchtowerFireCooldown = 0.0;

  /// Active lifecycle phase.
  SiegePhase phase = SiegePhase.dormant;

  /// Countdown timer in seconds for the current [phase].
  double timerSec = initialGraceSec;

  /// Gate targeted by the upcoming or active Siege wave.
  CardinalGate targetGate = CardinalGate.south;

  /// Entity ID of the active Siege boss, if spawned.
  String? activeBossId;

  /// Entity IDs of active Siege escort units.
  final List<String> activeEscortIds = <String>[];

  /// Accumulated uncontested time the boss has pounded on the gate.
  double gateBreachProgressSec = 0.0;

  /// Remaining duration of the cozy `"Town Rattled"` penalty after a breach.
  double townRattledRemainingSec = 0.0;

  int _nextSeq = 1;

  /// Whether the town is currently recovering from a recent gate breach.
  bool get isTownRattled => townRattledRemainingSec > 0.0;

  /// Normalized gate breach progress in `[0.0, 1.0]`.
  double get breachFraction =>
      (gateBreachProgressSec / breachThresholdSec).clamp(0.0, 1.0);

  /// Active archetype for [siegeRank].
  SiegeBossArchetype archetypeForRank(int rank) {
    final int idx = math.max(0, rank - 1) % archetypes.length;
    return archetypes[idx];
  }

  /// Boss Shard reward for defeating [rank].
  static int shardRewardForRank(int rank) {
    if (rank >= 5) {
      return 3;
    }
    if (rank >= 3) {
      return 2;
    }
    return 1;
  }

  /// Treasury Gold reward for defeating [rank].
  static int treasuryRewardForRank(int rank) => 100 * math.max(1, rank);

  /// Escort count accompanying [rank].
  static int escortCountForRank(int rank) {
    if (rank >= 4) {
      return 2;
    }
    if (rank >= 2) {
      return 1;
    }
    return 0;
  }

  /// Display label for [gate].
  static String gateLabel(CardinalGate gate) => switch (gate) {
        CardinalGate.north => 'North Gate',
        CardinalGate.south => 'South Gate',
        CardinalGate.east => 'East Gate',
        CardinalGate.west => 'West Gate',
      };

  /// Computes the exterior gate point where Siege units converge.
  static Vector2 gateOuterPosition(
    CardinalGate gate,
    WorldConfig world,
    int gridSize,
  ) {
    final Vector2 g = world.gatePositionForGrid(gate, gridSize);
    return switch (gate) {
      CardinalGate.north => Vector2(g.x, g.y - 28.0),
      CardinalGate.south => Vector2(g.x, g.y + 28.0),
      CardinalGate.east => Vector2(g.x + 28.0, g.y),
      CardinalGate.west => Vector2(g.x - 28.0, g.y),
    };
  }

  /// Advances timers, warning transitions, spawns, and cozy breach logic.
  void tick({
    required double dt,
    required double enemyStatMultiplier,
    required double enemyRewardMultiplier,
    required WorldConfig world,
    required int activeTownGridSize,
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    BuildingState? gateWatchtower,
    int charterStarRank = 1,
    void Function(MonsterEntity defeated)? onSiegeTargetDefeated,
  }) {
    if (dt <= 0.0) {
      return;
    }

    if (townRattledRemainingSec > 0.0) {
      townRattledRemainingSec = math.max(0.0, townRattledRemainingSec - dt);
    }

    switch (phase) {
      case SiegePhase.dormant:
        timerSec = math.max(0.0, timerSec - dt);
        if (timerSec <= 0.0) {
          targetGate =
              CardinalGate.values[_random.nextInt(CardinalGate.values.length)];
          phase = SiegePhase.warning;
          timerSec = warningDurationSec;
          final SiegeBossArchetype arch = archetypeForRank(siegeRank);
          final Vector2 gatePos =
              gateOuterPosition(targetGate, world, activeTownGridSize);
          events.add(
            SimulationEvent(
              type: SimulationEventType.siegeWarning,
              position: gatePos,
              value: siegeRank,
              text:
                  'Siege Rank $siegeRank: ${arch.title} approaching ${gateLabel(targetGate)}!',
            ),
          );
        }

      case SiegePhase.warning:
        timerSec = math.max(0.0, timerSec - dt);
        if (timerSec <= 0.0) {
          spawnSiegeNow(
            enemyStatMultiplier: enemyStatMultiplier,
            enemyRewardMultiplier: enemyRewardMultiplier,
            world: world,
            activeTownGridSize: activeTownGridSize,
            monsters: monsters,
            events: events,
            gate: targetGate,
          );
        }

      case SiegePhase.active:
        timerSec = math.max(0.0, timerSec - dt);
        MonsterEntity? boss;
        for (final MonsterEntity m in monsters) {
          if (m.id == activeBossId && m.isAlive) {
            boss = m;
            break;
          }
        }
        if (boss == null) {
          // Boss already removed or killed cleanly outside notifyBossDefeated.
          phase = SiegePhase.dormant;
          activeBossId = null;
          activeEscortIds.clear();
          gateBreachProgressSec = 0.0;
          timerSec = _rollRespawnDelay();
          return;
        }

        final Vector2 gateOuter =
            gateOuterPosition(targetGate, world, activeTownGridSize);
        final bool atGate = boss.position.distanceTo(gateOuter) <= 55.0;
        bool hasNearbyDefender = false;
        for (final HeroEntity h in heroes) {
          if (!h.isKnockedOut &&
              !h.isInsideBuilding &&
              !h.isInDungeon &&
              h.position.distanceTo(gateOuter) <= 180.0) {
            hasNearbyDefender = true;
            break;
          }
        }

        if (atGate && !hasNearbyDefender) {
          final double breachRate = gateWatchtower != null ? 0.65 : 1.0;
          gateBreachProgressSec += dt * breachRate;
        } else {
          gateBreachProgressSec = math.max(0.0, gateBreachProgressSec - dt * 0.5);
        }

        if (gateWatchtower != null) {
          watchtowerFireCooldown = math.max(0.0, watchtowerFireCooldown - dt);
          if (watchtowerFireCooldown <= 0.0) {
            watchtowerFireCooldown = watchtowerFireIntervalSec;
            final int dmg = math.max(
              15,
              ((45 + charterStarRank * 25 + siegeRank * 20) *
                      (1.0 + gateWatchtower.totalBonus))
                  .round(),
            );
            boss.applyDamage(dmg.toDouble());
            events.add(
              SimulationEvent(
                type: SimulationEventType.watchtowerVolley,
                position: boss.position.clone(),
                value: dmg,
                text: 'Watchtower -$dmg',
                entityId: gateWatchtower.id,
              ),
            );
            events.add(
              SimulationEvent(
                type: SimulationEventType.damageNumber,
                position: Vector2(boss.position.x, boss.position.y - 18.0),
                value: dmg,
                text: '-$dmg',
                entityId: boss.id,
              ),
            );
            if (!boss.isAlive) {
              onSiegeTargetDefeated?.call(boss);
              return;
            }
          }
        }

        if (gateBreachProgressSec >= breachThresholdSec || timerSec <= 0.0) {
          _triggerGateBreach(
            world: world,
            activeTownGridSize: activeTownGridSize,
            monsters: monsters,
            heroes: heroes,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
            events: events,
          );
        }
    }
  }

  /// Immediately spawns the current [siegeRank] boss and escorts outside [gate].
  MonsterEntity spawnSiegeNow({
    required double enemyStatMultiplier,
    required double enemyRewardMultiplier,
    required WorldConfig world,
    required int activeTownGridSize,
    required List<MonsterEntity> monsters,
    required List<SimulationEvent> events,
    CardinalGate? gate,
  }) {
    // Clean any lingering previous siege wave.
    if (activeBossId != null || activeEscortIds.isNotEmpty) {
      monsters.removeWhere(
        (MonsterEntity m) =>
            m.id == activeBossId || activeEscortIds.contains(m.id),
      );
      activeBossId = null;
      activeEscortIds.clear();
    }

    targetGate = gate ??
        CardinalGate.values[_random.nextInt(CardinalGate.values.length)];
    final SiegeBossArchetype arch = archetypeForRank(siegeRank);
    final Vector2 gateOuter =
        gateOuterPosition(targetGate, world, activeTownGridSize);
    final Vector2 outDir = switch (targetGate) {
      CardinalGate.north => Vector2(0.0, -1.0),
      CardinalGate.south => Vector2(0.0, 1.0),
      CardinalGate.east => Vector2(1.0, 0.0),
      CardinalGate.west => Vector2(-1.0, 0.0),
    };
    final Vector2 spawnPos = Vector2(
      (gateOuter.x + outDir.x * 165.0).clamp(64.0, world.width - 64.0),
      (gateOuter.y + outDir.y * 165.0).clamp(64.0, world.height - 64.0),
    );

    final int rankPow = math.max(0, siegeRank - 1);
    final int bossHp = math.max(
      100,
      (420.0 * math.pow(1.62, rankPow) * enemyStatMultiplier).round(),
    );
    final int bossAtk = math.max(
      10,
      (22.0 * math.pow(1.36, rankPow) * enemyStatMultiplier).round(),
    );
    final int bossDef = math.max(2, (6.0 * math.pow(1.28, rankPow)).round());
    final double bossSpeed = 74.0 + math.min(24.0, rankPow * 3.0);
    final int bossLevel = 3 + rankPow * 3;
    final int bossXp =
        math.max(50, (180 * siegeRank * enemyRewardMultiplier).round());
    final int bossGold =
        math.max(30, (80 * siegeRank * enemyRewardMultiplier).round());

    final String bossId = 'siege_boss_r${siegeRank}_${_nextSeq++}';
    final MonsterEntity boss = MonsterEntity(
      id: bossId,
      archetypeId: arch.archetypeId,
      campId: 'frontier_siege',
      name: '${arch.title} (R$siegeRank)',
      level: bossLevel,
      maxHp: bossHp,
      atk: bossAtk,
      def: bossDef,
      moveSpeed: bossSpeed,
      attackInterval: arch.attackIntervalSec,
      xpReward: bossXp,
      goldDrop: bossGold,
      position: spawnPos,
      homePosition: gateOuter,
      ring: math.min(3, math.max(1, (siegeRank + 1) ~/ 2)),
      visualScale: arch.visualScale,
      isElite: true,
      signatureSkillId: arch.signatureSkillId,
      signatureCooldownSec: arch.signatureCooldownSec,
      attackRangePx: arch.attackRangePx,
      isSiegeBoss: true,
      isSiegeUnit: true,
      siegeRank: siegeRank,
    );
    monsters.add(boss);
    activeBossId = bossId;

    final int escorts = escortCountForRank(siegeRank);
    final Vector2 tangent = Vector2(-outDir.y, outDir.x);
    for (int i = 0; i < escorts; i++) {
      final double side = i.isEven ? -1.0 : 1.0;
      final Vector2 ePos = Vector2(
        (spawnPos.x + tangent.x * side * 44.0 + outDir.x * 26.0)
            .clamp(64.0, world.width - 64.0),
        (spawnPos.y + tangent.y * side * 44.0 + outDir.y * 26.0)
            .clamp(64.0, world.height - 64.0),
      );
      final String escortId = 'siege_escort_r${siegeRank}_${_nextSeq++}';
      monsters.add(
        MonsterEntity(
          id: escortId,
          archetypeId: arch.escortArchetypeId,
          campId: 'frontier_siege',
          name: 'Siege Raider',
          level: math.max(1, bossLevel - 1),
          maxHp: math.max(40, (bossHp * 0.24).round()),
          atk: math.max(6, (bossAtk * 0.45).round()),
          def: math.max(1, (bossDef * 0.45).round()),
          moveSpeed: math.max(68.0, bossSpeed - 4.0),
          attackInterval: 1.35,
          xpReward: math.max(20, (bossXp * 0.22).round()),
          goldDrop: math.max(12, (bossGold * 0.22).round()),
          position: ePos,
          homePosition: gateOuter,
          ring: boss.ring,
          visualScale: 1.05,
          attackRangePx: arch.escortArchetypeId == 'thorn_goblin'
              ? 145.0
              : (arch.escortArchetypeId == 'mire_lurker_shaman'
                  ? 175.0
                  : 46.0),
          isSiegeUnit: true,
          siegeRank: siegeRank,
        ),
      );
      activeEscortIds.add(escortId);
    }

    phase = SiegePhase.active;
    watchtowerFireCooldown = watchtowerFireIntervalSec;
    timerSec = activeTimeoutSec;
    gateBreachProgressSec = 0.0;

    events.add(
      SimulationEvent(
        type: SimulationEventType.siegeStarted,
        position: spawnPos.clone(),
        value: siegeRank,
        text: '${boss.name} attacks ${gateLabel(targetGate)}!',
        entityId: bossId,
      ),
    );
    return boss;
  }

  /// Processes defeat of a Siege boss: advances [siegeRank], awards scaled
  /// rewards, and clears any lingering phase state.
  SiegeVictoryReward? notifyBossDefeated(String monsterId) {
    if (monsterId != activeBossId) {
      return null;
    }
    final int defeatedRank = siegeRank;
    final int shards = shardRewardForRank(defeatedRank);
    final int gold = treasuryRewardForRank(defeatedRank);
    siegeRank += 1;
    siegesDefeatedThisRun += 1;
    activeBossId = null;
    activeEscortIds.clear();
    gateBreachProgressSec = 0.0;
    phase = SiegePhase.dormant;
    timerSec = _rollRespawnDelay();
    return SiegeVictoryReward(
      defeatedRank: defeatedRank,
      shardReward: shards,
      treasuryReward: gold,
    );
  }

  void _triggerGateBreach({
    required WorldConfig world,
    required int activeTownGridSize,
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    final int currentTreasury = getTreasury();
    final int maxLoss = 500 * math.max(1, siegeRank);
    final int loss = math.min(maxLoss, (currentTreasury * 0.10).round());
    setTreasury(math.max(0, currentTreasury - loss));

    final String? bossId = activeBossId;
    final Set<String> removeIds = <String>{
      if (bossId != null) bossId,
      ...activeEscortIds,
    };
    monsters.removeWhere((MonsterEntity m) => removeIds.contains(m.id));
    for (final HeroEntity h in heroes) {
      if (removeIds.contains(h.targetMonsterId)) {
        h.targetMonsterId = null;
      }
    }

    final Vector2 gatePos =
        gateOuterPosition(targetGate, world, activeTownGridSize);
    townRattledRemainingSec = townRattledDurationSec;
    gateBreachProgressSec = 0.0;
    activeBossId = null;
    activeEscortIds.clear();
    phase = SiegePhase.dormant;
    timerSec = _rollBreachRespawnDelay();

    // Cozy breach: siegeRank intentionally stays the same for the rematch.
    events.add(
      SimulationEvent(
        type: SimulationEventType.siegeBreached,
        position: gatePos,
        value: loss,
        text: loss > 0
            ? '${gateLabel(targetGate)} Breached! -${loss}g'
            : '${gateLabel(targetGate)} Breached! Town Rattled',
      ),
    );
  }

  /// Resets Siege progression cleanly on Prestige (`Found a New Charter`).
  void resetForNewCharter() {
    siegeRank = 1;
    siegesDefeatedThisRun = 0;
    phase = SiegePhase.dormant;
    timerSec = initialGraceSec;
    targetGate = CardinalGate.south;
    activeBossId = null;
    activeEscortIds.clear();
    gateBreachProgressSec = 0.0;
    townRattledRemainingSec = 0.0;
  }

  /// Restores persisted Siege state (normalizing active/warning to `dormant`).
  void restoreState({
    required int savedSiegeRank,
    required int savedSiegesDefeatedThisRun,
    required double savedNextSiegeTimerSec,
    required double savedTownRattledRemainingSec,
  }) {
    siegeRank = math.max(1, savedSiegeRank);
    siegesDefeatedThisRun = math.max(0, savedSiegesDefeatedThisRun);
    phase = SiegePhase.dormant;
    activeBossId = null;
    activeEscortIds.clear();
    gateBreachProgressSec = 0.0;
    timerSec = savedNextSiegeTimerSec.clamp(15.0, breachRespawnMaxSec);
    townRattledRemainingSec =
        savedTownRattledRemainingSec.clamp(0.0, townRattledDurationSec);
  }

  double _rollRespawnDelay() {
    return respawnMinSec + _random.nextDouble() * (respawnMaxSec - respawnMinSec);
  }

  double _rollBreachRespawnDelay() {
    return breachRespawnMinSec +
        _random.nextDouble() * (breachRespawnMaxSec - breachRespawnMinSec);
  }
}
