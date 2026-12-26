import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('All curated plots are non-overlapping, clear of avenues/plaza, and meet tier capacity',
      () {
    final List<TownPlot> plots = TownLayoutCatalog.allPlots;

    // 1. Unique IDs & zero overlap between any two plots.
    final Set<String> seenIds = <String>{};
    for (int i = 0; i < plots.length; i++) {
      final TownPlot a = plots[i];
      expect(seenIds.add(a.id), isTrue, reason: 'Duplicate plot id ${a.id}');

      // Must fit strictly inside wall bounds for its own required Charter rank.
      final int gridForRank = switch (a.requiredCharterStar) {
        1 => 8,
        2 => 12,
        3 => 16,
        4 => 20,
        _ => 24,
      };
      expect(
        a.fitsInsideGrid(gridForRank),
        isTrue,
        reason: '${a.id} exceeds wall bounds for ${a.requiredCharterStar}★ ($gridForRank x $gridForRank)',
      );

      // Must not overlap central Plaza Well (r = 54) or 4 Main Avenues (|x| < 22 or |y| < 22).
      expect(
        a.rightOffset <= -24.0 || a.leftOffset >= 24.0,
        isTrue,
        reason: '${a.id} overlaps North/South Main Avenue',
      );
      expect(
        a.bottomOffset <= -24.0 || a.topOffset >= 24.0,
        isTrue,
        reason: '${a.id} overlaps East/West Main Avenue',
      );

      for (int j = i + 1; j < plots.length; j++) {
        final TownPlot b = plots[j];
        final bool overlapX =
            a.leftOffset < b.rightOffset && a.rightOffset > b.leftOffset;
        final bool overlapY =
            a.topOffset < b.bottomOffset && a.bottomOffset > b.topOffset;
        expect(
          overlapX && overlapY,
          isFalse,
          reason: 'Plots ${a.id} and ${b.id} overlap',
        );
      }
    }

    // 2. Verify tier capacity guarantees.
    final int open1StarMedium = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar == 1 &&
              p.size == PlotSize.medium &&
              p.starterBuildingId == null,
        )
        .length;
    expect(open1StarMedium, greaterThanOrEqualTo(2));

    final int cottagesAt2Star = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= 2 && p.size == PlotSize.cottage,
        )
        .length;
    expect(cottagesAt2Star, greaterThanOrEqualTo(10));

    final int cottagesAt4Star = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= 4 && p.size == PlotSize.cottage,
        )
        .length;
    expect(cottagesAt4Star, greaterThanOrEqualTo(16));

    final int cottagesAt5Star = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= 5 && p.size == PlotSize.cottage,
        )
        .length;
    expect(cottagesAt5Star, greaterThanOrEqualTo(20));

    final int grandAt3Star = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= 3 && p.size == PlotSize.grand,
        )
        .length;
    expect(grandAt3Star, greaterThanOrEqualTo(1));

    final int largeBy3Star = plots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= 3 &&
              p.size == PlotSize.large &&
              p.starterBuildingId == null,
        )
        .length;
    expect(largeBy3Star, greaterThanOrEqualTo(9));
  });

  test('Curated plot API constructs and moves buildings while blocking invalid plots',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final List<TownPlot> scoutPlots =
        engine.availablePlotsForBlueprint('scouts_lodge');
    expect(scoutPlots.length, greaterThanOrEqualTo(2));

    // Rejects wrong plot size (Inn/large plot for 2x2 Scout's Lodge).
    expect(
      engine.constructBuildingOnPlot('scouts_lodge', 'plot_1_inn'),
      isNull,
    );

    // Valid open 1★ medium plot succeeds and binds pad metadata.
    final TownPlot chosen = scoutPlots.first;
    final BuildingState? built =
        engine.constructBuildingOnPlot('scouts_lodge', chosen.id);
    expect(built, isNotNull);
    expect(built!.plotId, equals(chosen.id));
    expect(engine.isPlotOccupied(chosen.id), isTrue);

    // Duplicate placement on occupied plot fails.
    expect(
      engine.constructBuildingOnPlot('acolytes_chapel', chosen.id),
      isNull,
    );

    // Promote to 2★ and relocate Scout's Lodge to an open 2★ medium plot.
    for (int i = 0; i < 3; i++) {
      engine.heroes[i].level = 5;
    }
    engine.treasuryGold = 5000;
    engine.bossShards = 3;
    expect(engine.promoteCharter(), isTrue);

    final List<TownPlot> moveTargets =
        engine.availablePlotsForBuildingMove('scouts_lodge');
    final TownPlot dest =
        moveTargets.firstWhere((TownPlot p) => p.requiredCharterStar == 2);
    expect(engine.moveBuildingToPlot('scouts_lodge', dest.id), isTrue);
    expect(built.plotId, equals(dest.id));
    expect(engine.isPlotOccupied(chosen.id), isFalse);
    expect(engine.isPlotOccupied(dest.id), isTrue);
  });

  test('4-gate pathing crosses walls strictly inside cardinal gate openings', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);

    // Test routing from Inn doorway to targets outside all 4 cardinal walls.
    final List<Vector2> targets = <Vector2>[
      Vector2(1600.0, 1000.0), // North
      Vector2(1600.0, 2200.0), // South
      Vector2(2200.0, 1600.0), // East
      Vector2(1000.0, 1600.0), // West
      Vector2(1140.0, 1140.0), // NW Wolves
    ];

    for (final Vector2 target in targets) {
      squire.position = engine.doorwayForBuilding(
        engine.buildings['inn_cozy_tavern']!,
      );
      squire.insideBuildingId = null;
      squire.state = HeroState.patrolHunt;

      bool wasInside = w.isInsideTownForGrid(squire.position, grid);
      bool crossedWall = false;
      for (int i = 0; i < 400; i++) {
        final Vector2 prev = squire.position.clone();
        final Vector2 wp = TownNavigation.computeNextMoveWaypoint(
          from: prev,
          to: target,
          world: w,
          gridSize: grid,
        );
        final Vector2 next = prev.clone()..moveToward(wp, 8.5);
        squire.position = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: next,
          world: w,
          gridSize: grid,
          allowGatePassage: true,
        );
        final bool isInside = w.isInsideTownForGrid(squire.position, grid);
        if (wasInside != isInside) {
          crossedWall = true;
          final bool inNsGate = (squire.position.x - w.townCenter.x).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          final bool inEwGate = (squire.position.y - w.townCenter.y).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          expect(
            inNsGate || inEwGate,
            isTrue,
            reason:
                'Hero crossed wall outside gate corridor at ${squire.position} heading to $target',
          );
        }
        wasInside = isInside;
        if (squire.position.distanceTo(target) < 12.0) {
          break;
        }
      }
      expect(crossedWall, isTrue);
      expect(squire.position.distanceTo(target), lessThan(20.0));
    }
  });

  test('Kiting hero and chasing monster never clip inside town walls', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;
    final double maxY = w.maxYForGrid(grid);

    // Apprentice just outside South wall kiting north directly into the wall.
    final HeroEntity apprentice =
        HeroEntity.createApprentice(position: Vector2(1450.0, maxY + 22.0));
    apprentice.state = HeroState.patrolHunt;
    final MonsterEntity wolf = MonsterEntity.createTimberWolf(
      position: Vector2(1450.0, maxY + 60.0),
    );

    for (int i = 0; i < 60; i++) {
      final CombatAction action = CombatSystem.evaluateHeroAction(
        apprentice,
        <MonsterEntity>[wolf],
        0.1,
      );
      engine.combat.executeHeroCombatAction(
        hero: apprentice,
        action: action,
        allMonsters: <MonsterEntity>[wolf],
        skillById: const <String, SkillDefinition>{},
        worldWidth: w.width,
        worldHeight: w.height,
        dt: 0.1,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
        world: w,
        activeTownGridSize: grid,
      );
      expect(
        w.isInsideTownForGrid(apprentice.position, grid),
        isFalse,
        reason: 'Kiting hero clipped inside wall at ${apprentice.position}',
      );
    }

    // Monster chasing hero who retreated inside South Gate de-aggros & stays outside.
    final HeroEntity insideHero =
        HeroEntity.createSquire(position: Vector2(1600.0, maxY - 40.0));
    insideHero.state = HeroState.patrolHunt;
    final MonsterEntity chaser = MonsterEntity.createTimberWolf(
      position: Vector2(1600.0, maxY + 30.0),
    );
    chaser.homePosition.x = 1600.0;
    chaser.homePosition.y = maxY + 180.0;
    chaser.targetHeroId = insideHero.id;

    for (int i = 0; i < 60; i++) {
      engine.combat.tickMonsters(
        monsters: <MonsterEntity>[chaser],
        heroes: <HeroEntity>[insideHero],
        dt: 0.1,
        events: <SimulationEvent>[],
        onHeroKnockedOut: (_) {},
        world: w,
        activeTownGridSize: grid,
      );
      expect(chaser.targetHeroId, isNull);
      expect(w.isInsideTownForGrid(chaser.position, grid), isFalse);
    }
  });

  test('Rescue Cart exits and re-enters strictly through cardinal gates', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.position = Vector2(1140.0, 1140.0); // NW Timber Wolf camp
    squire.insideBuildingId = null;
    squire.applyDamage(9999);

    bool wasInside = w.isInsideTownForGrid(engine.rescueCart.position, grid);
    int gateCrossings = 0;
    for (int i = 0; i < 400 && squire.isKnockedOut; i++) {
      engine.tick(0.1);
      final bool isInside =
          w.isInsideTownForGrid(engine.rescueCart.position, grid);
      if (wasInside != isInside) {
        gateCrossings += 1;
        final bool inNsGate =
            (engine.rescueCart.position.x - w.townCenter.x).abs() <=
                TownNavigation.gatePassHalfWidth + 2.0;
        final bool inEwGate =
            (engine.rescueCart.position.y - w.townCenter.y).abs() <=
                TownNavigation.gatePassHalfWidth + 2.0;
        expect(
          inNsGate || inEwGate,
          isTrue,
          reason:
              'Rescue cart crossed wall outside gate at ${engine.rescueCart.position}',
        );
      }
      wasInside = isInside;
    }

    expect(gateCrossings, greaterThanOrEqualTo(2));
    expect(squire.state, equals(HeroState.restAtInn));
  });

  test('Ring 1 camps spread across all 4 gates and scenic trails stay outside walls', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;

    final Set<CardinalGate> ring1Gates = <CardinalGate>{};
    for (final MonsterCamp camp in engine.camps) {
      if (camp.ring == 1) {
        final CardinalGate gate =
            TownNavigation.chooseBestGate(w.townCenter, camp.position, w, grid);
        ring1Gates.add(gate);
      }
    }
    expect(
      ring1Gates,
      containsAll(<CardinalGate>[
        CardinalGate.north,
        CardinalGate.south,
        CardinalGate.east,
        CardinalGate.west,
      ]),
      reason: 'Ring 1 camps should distribute across all 4 cardinal gates',
    );

    // Verify scenic trails are smooth multi-point curves staying outside walls.
    for (final int gridSize in <int>[8, 12, 16, 20, 24]) {
      final double minX = w.minXForGrid(gridSize);
      final double maxX = w.maxXForGrid(gridSize);
      final double minY = w.minYForGrid(gridSize);
      final double maxY = w.maxYForGrid(gridSize);
      final double pushExtent = w.halfExtentForGrid(gridSize) + 130.0;

      for (final MonsterCamp camp in engine.camps) {
        final Vector2 dxdy = camp.position - w.townCenter;
        final double maxAbs =
            dxdy.x.abs() > dxdy.y.abs() ? dxdy.x.abs() : dxdy.y.abs();
        final Vector2 target = maxAbs < pushExtent && maxAbs > 1e-3
            ? Vector2(
                (w.townCenter.x + dxdy.x * (pushExtent / maxAbs))
                    .clamp(80.0, w.width - 80.0),
                (w.townCenter.y + dxdy.y * (pushExtent / maxAbs))
                    .clamp(80.0, w.height - 80.0),
              )
            : camp.position;

        final ScenicTrail trail = TownNavigation.buildScenicTrail(
          target: target,
          world: w,
          gridSize: gridSize,
        );
        expect(trail.points.length, greaterThanOrEqualTo(6));
        final Vector2 expectedGatePos = w.gatePositionForGrid(trail.gate, gridSize);
        expect(trail.points.first.distanceTo(expectedGatePos), lessThan(0.5));
        expect(trail.points.last.distanceTo(target), lessThan(0.5));
        for (int i = 1; i < trail.points.length; i++) {
          final Vector2 pt = trail.points[i];
          final bool insideWall =
              pt.x > minX + 1.0 && pt.x < maxX - 1.0 && pt.y > minY + 1.0 && pt.y < maxY - 1.0;
          expect(
            insideWall,
            isFalse,
            reason: 'Scenic trail point $pt cut inside grid=$gridSize walls',
          );
        }
      }
    }

    // Heroes following scenic trails reach all 4 Ring 1 camps and Boar's Hollow at 60 FPS.
    const double dt = 1.0 / 60.0;
    final List<Vector2> destinations = <Vector2>[
      for (final MonsterCamp c in engine.camps)
        if (c.ring == 1) c.position,
      engine.dungeonPortals.firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den').position,
    ];
    for (final Vector2 dest in destinations) {
      final HeroEntity hero = HeroEntity.createSquire(
        position: engine.doorwayForBuilding(engine.buildings['inn_cozy_tavern']!),
      );
      hero.state = HeroState.patrolHunt;
      bool reached = false;
      for (int step = 0; step < 1200; step++) {
        final Vector2 prev = hero.position.clone();
        final Vector2 wp = TownNavigation.trailFollowingWaypoint(
          from: prev,
          destination: dest,
          world: w,
          gridSize: grid,
        );
        final Vector2 cand = prev.clone()
          ..moveToward(wp, hero.effectiveMoveSpeed * dt);
        hero.position = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: cand,
          world: w,
          gridSize: grid,
          allowGatePassage: true,
        );
        if (hero.position.distanceTo(dest) <= 20.0) {
          reached = true;
          break;
        }
      }
      expect(reached, isTrue, reason: 'Hero did not reach $dest via scenic trail');
    }
  });

  test('Returning heroes around all 4 gates never circle or stall at 60 FPS', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;
    final double minX = w.minXForGrid(grid);
    final double maxX = w.maxXForGrid(grid);
    final double minY = w.minYForGrid(grid);
    final double maxY = w.maxYForGrid(grid);
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;
    final Vector2 innDoor =
        engine.doorwayForBuilding(engine.buildings['inn_cozy_tavern']!);

    const double dt = 1.0 / 60.0;
    final List<Vector2> starts = <Vector2>[
      // Exact reproduced coordinate from 60 FPS recording.
      Vector2(1585.6, 1857.3),
    ];
    for (double lateral = -48.0; lateral <= 48.0; lateral += 16.0) {
      for (final double dist in <double>[0.5, 4.0, 12.0, 32.0, 60.0]) {
        starts.add(Vector2(cx + lateral, minY - dist)); // North gate
        starts.add(Vector2(cx + lateral, maxY + dist)); // South gate
        starts.add(Vector2(minX - dist, cy + lateral)); // West gate
        starts.add(Vector2(maxX + dist, cy + lateral)); // East gate
      }
    }

    for (final Vector2 start in starts) {
      final HeroEntity hero = HeroEntity.createSquire(position: start.clone());
      hero.state = HeroState.returnTown;
      bool wasInside = w.isInsideTownForGrid(hero.position, grid);
      bool reached = false;
      for (int step = 0; step < 900; step++) {
        final Vector2 prev = hero.position.clone();
        final Vector2 wp = TownNavigation.computeNextMoveWaypoint(
          from: prev,
          to: innDoor,
          world: w,
          gridSize: grid,
        );
        final Vector2 cand = prev.clone()
          ..moveToward(wp, hero.effectiveMoveSpeed * dt);
        hero.position = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: cand,
          world: w,
          gridSize: grid,
          allowGatePassage: true,
        );
        final bool isInside = w.isInsideTownForGrid(hero.position, grid);
        if (wasInside != isInside) {
          final bool inNsGate = (hero.position.x - cx).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          final bool inEwGate = (hero.position.y - cy).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          expect(
            inNsGate || inEwGate,
            isTrue,
            reason: 'Hero from $start crossed wall outside gate at ${hero.position}',
          );
        }
        wasInside = isInside;
        if (hero.position.distanceTo(innDoor) <= 16.0) {
          reached = true;
          break;
        }
      }
      expect(
        reached,
        isTrue,
        reason: 'Hero starting at $start stalled at ${hero.position}',
      );
    }

    // 180-second live simulation at 60 FPS with zero returnTown stalls.
    final SimulationEngine sim = SimulationEngine.createDefaultV04();
    expect(sim.unlockItem('potion_minor_hp'), isTrue);
    final Map<String, Vector2> lastSample = <String, Vector2>{};
    final Map<String, int> stallSamples = <String, int>{};

    for (int tick = 0; tick < 60 * 180; tick++) {
      sim.tick(dt);
      if (tick % 30 == 0) {
        for (final HeroEntity h in sim.heroes) {
          if (h.isInsideBuilding ||
              h.isKnockedOut ||
              h.state != HeroState.returnTown) {
            stallSamples[h.id] = 0;
            lastSample[h.id] = h.position.clone();
            continue;
          }
          final Vector2? prev = lastSample[h.id];
          if (prev != null && prev.distanceTo(h.position) < 20.0) {
            final int count = (stallSamples[h.id] ?? 0) + 1;
            stallSamples[h.id] = count;
            expect(
              count,
              lessThan(4),
              reason:
                  '${h.name} stalled in returnTown near ${h.position} at t=${(tick * dt).toStringAsFixed(1)}s',
            );
          } else {
            stallSamples[h.id] = 0;
          }
          lastSample[h.id] = h.position.clone();
        }
      }
    }
  });

  SimulationEngine createTwoStarTownWithEightHeroes() {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 100000;
    engine.bossShards = 10;

    void fillRosterTo(int targetCount) {
      int guard = 0;
      while (engine.heroes.length < targetCount && guard < 20) {
        guard += 1;
        if (engine.tavernRecruitment.visitors.isEmpty) {
          engine.refreshTavernVisitors();
        }
        final List<TavernVisitor> visitors =
            List<TavernVisitor>.from(engine.tavernRecruitment.visitors);
        for (final TavernVisitor v in visitors) {
          if (engine.heroes.length >= targetCount) {
            break;
          }
          engine.hireTavernVisitor(v.id);
        }
      }
    }

    fillRosterTo(4);
    for (final HeroEntity h in engine.heroes) {
      h.level = 5;
    }
    expect(engine.promoteCharter(), isTrue);
    expect(engine.activeTownGridSize, equals(12));
    fillRosterTo(8);
    expect(engine.heroes.length, equals(8));
    return engine;
  }

  test('2-star 4-way intersection crowd clears without deadlocking at 60 FPS',
      () {
    final SimulationEngine engine = createTwoStarTownWithEightHeroes();
    final WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;

    // Disable wild monsters so this test isolates town intersection traffic.
    engine.monsters.clear();
    for (final MonsterCamp camp in engine.camps) {
      camp.respawnTimer = 9999.0;
    }

    // Build Cottage Lane homes on both sides of South Main Avenue.
    final List<String> plotIds = <String>[
      'plot_2_cot_sw1',
      'plot_2_cot_se1',
      'plot_2_cot_sw2',
      'plot_2_cot_se2',
      'plot_2_cot_sw3',
      'plot_2_cot_se3',
    ];
    final List<BuildingState> cottages = <BuildingState>[];
    for (final String pid in plotIds) {
      final BuildingState? lot =
          engine.constructBuildingOnPlot('hero_residential_lot', pid);
      expect(lot, isNotNull, reason: 'Failed to build lot on $pid');
      cottages.add(lot!);
    }

    final List<Vector2> starts = <Vector2>[
      Vector2(cx + 196.0, cy + 202.0), // E -> SW1
      Vector2(cx - 196.0, cy + 202.0), // W -> SE1
      Vector2(cx, cy + 310.0), // S -> Inn
      Vector2(cx, cy + 90.0), // N -> SW2
      Vector2(cx - 120.0, cy + 202.0), // W -> SE2
      Vector2(cx + 4.0, cy + 330.0), // S -> Inn
      Vector2(cx + 120.0, cy + 202.0), // E -> SW3
      Vector2(cx - 4.0, cy + 120.0), // N -> SE3
    ];
    final List<BuildingState?> homes = <BuildingState?>[
      cottages[0],
      cottages[1],
      null,
      cottages[2],
      cottages[3],
      null,
      cottages[4],
      cottages[5],
    ];

    final Map<String, bool> wasInsideTown = <String, bool>{};
    final Map<String, bool> reachedHome = <String, bool>{};

    for (int i = 0; i < engine.heroes.length; i++) {
      final HeroEntity h = engine.heroes[i];
      h.insideBuildingId = null;
      h.currentHp = h.maxHp.toDouble();
      h.currentMp = h.maxMp.toDouble();
      h.recoveryNapRemaining = 0.0;
      h.buildingVisitRemaining = 0.0;
      h.position = starts[i].clone();
      h.velocity = Vector2.zero();
      h.state = HeroState.returnTown;
      if (homes[i] != null) {
        h.pocketGold = 500;
        expect(
          engine.economy.claimResidentialLot(
            hero: h,
            lot: homes[i]!,
            smithy: engine.buildings['weapon_smithy'],
            getTreasury: () => engine.treasuryGold,
            setTreasury: (int val) => engine.treasuryGold = val,
          ),
          isTrue,
        );
      }
      wasInsideTown[h.id] = w.isInsideTownForGrid(h.position, grid);
      reachedHome[h.id] = false;
    }

    const double dt = 1.0 / 60.0;
    for (int tick = 0; tick < 60 * 12; tick++) {
      engine.tick(dt);
      for (final HeroEntity h in engine.heroes) {
        final bool isInside = w.isInsideTownForGrid(h.position, grid);
        if (wasInsideTown[h.id]! != isInside) {
          final bool inNsGate = (h.position.x - cx).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          final bool inEwGate = (h.position.y - cy).abs() <=
              TownNavigation.gatePassHalfWidth + 1.0;
          expect(inNsGate || inEwGate, isTrue);
        }
        wasInsideTown[h.id] = isInside;
        if (isInside && !h.isInsideBuilding) {
          final bool inWell =
              (h.position.x - cx).abs() < 22.0 && (h.position.y - cy).abs() < 22.0;
          expect(
            inWell,
            isFalse,
            reason: '${h.name} pushed into Plaza Well at ${h.position}',
          );
        }
        if (h.insideBuildingId != null || h.state != HeroState.returnTown) {
          reachedHome[h.id] = true;
        }
      }
      if (reachedHome.values.every((bool done) => done)) {
        break;
      }
    }

    for (final HeroEntity h in engine.heroes) {
      expect(
        reachedHome[h.id],
        isTrue,
        reason:
            '${h.name} failed to clear 4-way hub; ended at ${h.position} (${h.state})',
      );
    }
  });

  test('2-star Settled Village 8-hero live simulation has zero outdoor stalls at 60 FPS',
      () {
    final SimulationEngine engine = createTwoStarTownWithEightHeroes();
    engine.unlockItem('potion_minor_hp');
    engine.unlockItem('wpn_bronze_sword');
    engine.unlockItem('wpn_oak_staff');
    engine.unlockItem('arm_bronze_buckler');

    for (final String pid in <String>[
      'plot_2_cot_sw1',
      'plot_2_cot_sw2',
      'plot_2_cot_sw3',
      'plot_2_cot_sw4',
      'plot_2_cot_se1',
      'plot_2_cot_se2',
    ]) {
      engine.constructBuildingOnPlot('hero_residential_lot', pid);
    }
    for (final HeroEntity h in engine.heroes) {
      h.pocketGold = 250;
    }

    const double dt = 1.0 / 60.0;
    final Map<String, Vector2> lastSample = <String, Vector2>{};
    final Map<String, int> stallSamples = <String, int>{};

    for (int tick = 0; tick < 60 * 120; tick++) {
      engine.tick(dt);
      expect(engine.treasuryGold, greaterThanOrEqualTo(0));
      if (tick % 30 == 0) {
        for (final HeroEntity h in engine.heroes) {
          expect(h.pocketGold, greaterThanOrEqualTo(0));
          expect(h.currentHp, greaterThanOrEqualTo(0.0));
          final bool isWalkingState = h.state == HeroState.returnTown ||
              h.state == HeroState.shopTown ||
              h.state == HeroState.trainGuild ||
              h.state == HeroState.restAtInn;
          if (h.isInsideBuilding ||
              h.isKnockedOut ||
              h.isCarriedByCart ||
              h.isInDungeon ||
              !isWalkingState) {
            stallSamples[h.id] = 0;
            lastSample[h.id] = h.position.clone();
            continue;
          }
          final Vector2? prev = lastSample[h.id];
          if (prev != null && prev.distanceTo(h.position) < 18.0) {
            final int count = (stallSamples[h.id] ?? 0) + 1;
            stallSamples[h.id] = count;
            expect(
              count,
              lessThan(4),
              reason:
                  '${h.name} stalled in ${h.state} near ${h.position} at t=${(tick * dt).toStringAsFixed(1)}s (${h.statusText})',
            );
          } else {
            stallSamples[h.id] = 0;
          }
          lastSample[h.id] = h.position.clone();
        }
      }
    }
  });

  test('Stationary outdoor heroes still separate to avoid stacking', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.monsters.clear();
    for (final MonsterCamp camp in engine.camps) {
      camp.respawnTimer = 9999.0;
    }

    final DungeonPortalState portal = engine.dungeonPortals.first;
    portal.status = DungeonStatus.mustering;
    portal.timerSec = 10.0;

    final HeroEntity a = engine.heroes[0];
    final HeroEntity b = engine.heroes[1];
    final Vector2 musterPos = portal.position.clone();
    for (final HeroEntity h in <HeroEntity>[a, b]) {
      h.insideBuildingId = null;
      h.activeDungeonId = portal.config.id;
      h.state = HeroState.dungeonMuster;
      h.position = musterPos.clone();
      h.velocity = Vector2.zero();
      h.currentHp = h.maxHp.toDouble();
    }

    const double dt = 1.0 / 60.0;
    for (int tick = 0; tick < 60; tick++) {
      engine.tick(dt);
    }

    expect(a.position.distanceTo(b.position), greaterThanOrEqualTo(26.0));
  });

  test('Two Squires crossing at 2-star West Avenue T-junction clear cleanly at 1x and 4x',
      () {
    for (final double dt in <double>[1.0 / 60.0, 0.05]) {
      final SimulationEngine engine = createTwoStarTownWithEightHeroes();
      engine.monsters.clear();
      for (final MonsterCamp camp in engine.camps) {
        camp.respawnTimer = 9999.0;
      }
      final WorldConfig w = engine.config.world;
      final double cx = w.townCenter.x;
      final double cy = w.townCenter.y;
      final BuildingState smithy = engine.buildings['weapon_smithy']!;
      final BuildingState inn = engine.buildings['inn_cozy_tavern']!;

      // Park unused heroes safely inside the Inn so the T-junction test is isolated.
      for (final HeroEntity h in engine.heroes) {
        h
          ..insideBuildingId = inn.id
          ..state = HeroState.restAtInn
          ..recoveryNapRemaining = 999.0;
      }

      // Hero A walks north along West flank lane (c.x - 260) toward Inn doorway.
      // Hero B walks west along West Main Avenue (y = c.y) through (c.x - 260, c.y)
      // toward Smithy / West Market exit.
      final HeroEntity a = engine.heroes[0]
        ..insideBuildingId = null
        ..recoveryNapRemaining = 0.0
        ..buildingVisitRemaining = 0.0
        ..currentHp = engine.heroes[0].maxHp.toDouble()
        ..currentMp = engine.heroes[0].maxMp.toDouble()
        ..state = HeroState.returnTown
        ..position = Vector2(cx - 260.0, cy + 44.0)
        ..velocity = Vector2(0.0, -70.0);
      final HeroEntity b = engine.heroes[1]
        ..insideBuildingId = null
        ..recoveryNapRemaining = 0.0
        ..buildingVisitRemaining = 0.0
        ..currentHp = engine.heroes[1].maxHp.toDouble()
        ..currentMp = engine.heroes[1].maxMp.toDouble()
        ..state = HeroState.shopTown
        ..shopSubStep = 1
        ..pocketGold = 500
        ..position = Vector2(cx - 216.0, cy)
        ..velocity = Vector2(-70.0, 0.0);
      engine.unlockItem('wpn_bronze_sword');

      final Vector2 junction = Vector2(cx - 260.0, cy);
      final int steps = (2.0 / dt).ceil();
      bool clearedJunction = false;
      for (int i = 0; i < steps; i++) {
        engine.tick(dt);
        if (a.position.distanceTo(junction) > 36.0 &&
            (b.position.distanceTo(junction) > 36.0 ||
                b.insideBuildingId == smithy.id)) {
          clearedJunction = true;
          break;
        }
      }

      expect(
        clearedJunction,
        isTrue,
        reason:
            'dt=$dt heroes stalled near T-junction: A=${a.position} (${a.state}), B=${b.position} (${b.state})',
      );
    }
  });
}
