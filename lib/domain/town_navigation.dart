import 'dart:math' as math;

import 'config.dart';
import 'models.dart';
import 'town_layout.dart';

/// Densely sampled winding trail connecting a cardinal town gate straight out
/// through its apron and along a gentle curve toward a wild camp or dungeon.
class ScenicTrail {
  /// Creates an immutable scenic trail definition.
  const ScenicTrail({
    required this.gate,
    required this.target,
    required this.isDungeonRoad,
    required this.points,
  });

  /// Cardinal gate from which this trail departs the town wall.
  final CardinalGate gate;

  /// World-space destination camp or dungeon portal center.
  final Vector2 target;

  /// Whether this trail leads to a dungeon portal (ancient flagstone road).
  final bool isDungeonRoad;

  /// Ordered world-space samples from the gate face out to [target].
  final List<Vector2> points;
}

/// Unified pure-Dart wall collider, 4-gate throat router, perimeter pathfinder,
/// and interior street-network navigator shared by heroes, monsters, and the
/// Inn Rescue Cart.
class TownNavigation {
  TownNavigation._();

  /// Half-thickness of rendered stone perimeter walls.
  static const double wallHalfThickness = 9.0;

  /// Walkable half-width inside each cardinal gate (strictly inside `38px` piers).
  static const double gateHalfWidth = 34.0;

  /// Strict passable half-width inside gate collision corridors.
  static const double gatePassHalfWidth = 28.0;

  /// Default exterior/interior wall standoff margin for entity bodies.
  static const double entityWallMargin = 20.0;

  /// Staging distance inside/outside each gate centerline for straight crossings.
  static const double gateStandoff = 44.0;

  /// Returns the inside-wall throat staging point for [gate].
  static Vector2 gateInsideStaging(
    WorldConfig w,
    int gridSize,
    CardinalGate gate,
  ) {
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;
    return switch (gate) {
      CardinalGate.north => Vector2(cx, w.minYForGrid(gridSize) + gateStandoff),
      CardinalGate.south => Vector2(cx, w.maxYForGrid(gridSize) - gateStandoff),
      CardinalGate.west => Vector2(w.minXForGrid(gridSize) + gateStandoff, cy),
      CardinalGate.east => Vector2(w.maxXForGrid(gridSize) - gateStandoff, cy),
    };
  }

  /// Returns the outside-wall throat staging point for [gate].
  static Vector2 gateOutsideStaging(
    WorldConfig w,
    int gridSize,
    CardinalGate gate, {
    double standoff = gateStandoff,
  }) {
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;
    return switch (gate) {
      CardinalGate.north => Vector2(cx, w.minYForGrid(gridSize) - standoff),
      CardinalGate.south => Vector2(cx, w.maxYForGrid(gridSize) + standoff),
      CardinalGate.west => Vector2(w.minXForGrid(gridSize) - standoff, cy),
      CardinalGate.east => Vector2(w.maxXForGrid(gridSize) + standoff, cy),
    };
  }

  /// Picks the cardinal gate yielding the shortest total path between [from] and [to].
  static CardinalGate chooseBestGate(
    Vector2 from,
    Vector2 to,
    WorldConfig w,
    int gridSize,
  ) {
    final bool fromInside = w.isInsideTownForGrid(from, gridSize);
    CardinalGate best = CardinalGate.south;
    double bestCost = double.infinity;

    for (final CardinalGate gate in CardinalGate.values) {
      final Vector2 inside = gateInsideStaging(w, gridSize, gate);
      final Vector2 outside = gateOutsideStaging(w, gridSize, gate);
      final double cost;
      if (fromInside) {
        cost = from.distanceTo(inside) +
            (gateStandoff * 2.0) +
            _outsidePathLength(outside, to, w, gridSize);
      } else {
        cost = _outsidePathLength(from, outside, w, gridSize) +
            (gateStandoff * 2.0) +
            inside.distanceTo(to);
      }
      if (cost < bestCost) {
        bestCost = cost;
        best = gate;
      }
    }
    return best;
  }

  /// Returns a shortest outside-wall polyline from [from] to [to] that clears
  /// the town enclosure by at least [clearance] logical units.
  static List<Vector2> computeOutsideRoute(
    Vector2 from,
    Vector2 to,
    WorldConfig w,
    int gridSize, {
    double clearance = 38.0,
  }) {
    final double townMinX = w.minXForGrid(gridSize);
    final double townMaxX = w.maxXForGrid(gridSize);
    final double townMinY = w.minYForGrid(gridSize);
    final double townMaxY = w.maxYForGrid(gridSize);

    // Same exterior half-plane fast path: a straight segment on one outer side
    // of the convex town rectangle can never cross into the walls.
    final bool sameExteriorSide =
        (from.y >= townMaxY && to.y >= townMaxY) ||
        (from.y <= townMinY && to.y <= townMinY) ||
        (from.x <= townMinX && to.x <= townMinX) ||
        (from.x >= townMaxX && to.x >= townMaxX);
    if (sameExteriorSide) {
      return <Vector2>[to.clone()];
    }

    final double minX = townMinX - clearance;
    final double maxX = townMaxX + clearance;
    final double minY = townMinY - clearance;
    final double maxY = townMaxY + clearance;

    if (!segmentIntersectsRect(from, to, minX, minY, maxX, maxY)) {
      return <Vector2>[to.clone()];
    }

    // 6-node visibility graph: 0=from, 1..4=inflated outer corners, 5=to.
    final double cornerPad = clearance + 8.0;
    final double cMinX = townMinX - cornerPad;
    final double cMaxX = townMaxX + cornerPad;
    final double cMinY = townMinY - cornerPad;
    final double cMaxY = townMaxY + cornerPad;

    final List<Vector2> nodes = <Vector2>[
      from.clone(),
      Vector2(cMinX, cMinY),
      Vector2(cMaxX, cMinY),
      Vector2(cMaxX, cMaxY),
      Vector2(cMinX, cMaxY),
      to.clone(),
    ];

    // Shrink the exact wall box slightly inward so exterior points sitting right
    // against a gate face never test as "inside" the blocker rect.
    final double innerMinX = townMinX + 0.5;
    final double innerMaxX = townMaxX - 0.5;
    final double innerMinY = townMinY + 0.5;
    final double innerMaxY = townMaxY - 0.5;
    final bool startInBand = from.x >= minX &&
        from.x <= maxX &&
        from.y >= minY &&
        from.y <= maxY;
    final bool endInBand = to.x >= minX &&
        to.x <= maxX &&
        to.y >= minY &&
        to.y <= maxY;

    final List<int> path = _shortestPathIndicesWithIndex(
      nodes: nodes,
      canConnect: (int i, int j) {
        final Vector2 a = nodes[i];
        final Vector2 b = nodes[j];
        final bool touchesStartInBand = startInBand && (i == 0 || j == 0);
        final bool touchesEndInBand = endInBand && (i == 5 || j == 5);
        if (touchesStartInBand || touchesEndInBand) {
          return !segmentIntersectsRect(
            a,
            b,
            innerMinX,
            innerMinY,
            innerMaxX,
            innerMaxY,
          );
        }
        return !segmentIntersectsRect(a, b, minX, minY, maxX, maxY);
      },
    );
    if (path.length <= 1) {
      // Fallback: steer to the nearest outside corner away from the wall box.
      final Vector2 nearestCorner = _nearestOuterCorner(from, nodes);
      return <Vector2>[nearestCorner, to.clone()];
    }
    return <Vector2>[
      for (int i = 1; i < path.length; i++) nodes[path[i]],
    ];
  }

  /// Computes the next movement waypoint for an entity heading from [from] to [to],
  /// enforcing 2-step cardinal gate throat crossings, outside perimeter routing,
  /// and interior cobblestone street routing around the Plaza Well.
  static Vector2 computeNextMoveWaypoint({
    required Vector2 from,
    required Vector2 to,
    required WorldConfig world,
    required int gridSize,
  }) {
    final bool fromInside = world.isInsideTownForGrid(from, gridSize);
    final bool toInside = world.isInsideTownForGrid(to, gridSize);

    if (fromInside != toInside) {
      // If already stepping into a cardinal gate mouth, commit straight through
      // that gate rather than letting chooseBestGate flip directions mid-arch.
      final CardinalGate? committedGate =
          _gateMouthContaining(from, world, gridSize, fromInside);
      if (committedGate != null) {
        return fromInside
            ? gateOutsideStaging(world, gridSize, committedGate)
            : gateInsideStaging(world, gridSize, committedGate);
      }

      final CardinalGate gate = chooseBestGate(from, to, world, gridSize);
      final Vector2 insideStage = gateInsideStaging(world, gridSize, gate);
      final Vector2 outsideStage = gateOutsideStaging(world, gridSize, gate);
      final Vector2 nearStage = fromInside ? insideStage : outsideStage;
      final Vector2 farStage = fromInside ? outsideStage : insideStage;

      if (_isAlignedInGateThroat(from, world, gridSize, gate, fromInside)) {
        return farStage;
      }
      if (fromInside) {
        // Once close to nearStage, head directly to it so throat alignment snaps cleanly.
        if (from.distanceTo(nearStage) <= 64.0 &&
            !_hitsPlazaWell(from, nearStage, world.townCenter)) {
          return nearStage;
        }
        return nextWaypointInsideTown(
          from: from,
          to: nearStage,
          world: world,
          gridSize: gridSize,
        );
      }
      final List<Vector2> outer = computeOutsideRoute(
        from,
        nearStage,
        world,
        gridSize,
      );
      return outer.isNotEmpty ? outer.first : nearStage;
    }

    if (!fromInside) {
      final List<Vector2> outer = computeOutsideRoute(
        from,
        to,
        world,
        gridSize,
      );
      return outer.isNotEmpty ? outer.first : to.clone();
    }

    return nextWaypointInsideTown(
      from: from,
      to: to,
      world: world,
      gridSize: gridSize,
    );
  }

  /// Routes an entity inside the town along the cobblestone avenues, Plaza Ring,
  /// and district side lanes so heroes never cut through the Plaza Well or lots.
  static Vector2 nextWaypointInsideTown({
    required Vector2 from,
    required Vector2 to,
    required WorldConfig world,
    required int gridSize,
  }) {
    final double directDist = from.distanceTo(to);
    if (directDist <= 48.0 && !_hitsPlazaWell(from, to, world.townCenter)) {
      return to.clone();
    }

    final Vector2 c = world.townCenter;
    // Fast direct path when unobstructed by Plaza Well and staying on one avenue/lane.
    final bool sameVerticalAve =
        (from.x - c.x).abs() <= 20.0 && (to.x - c.x).abs() <= 20.0;
    final bool sameHorizontalAve =
        (from.y - c.y).abs() <= 20.0 && (to.y - c.y).abs() <= 20.0;
    if ((sameVerticalAve || sameHorizontalAve) &&
        !_hitsPlazaWell(from, to, c)) {
      return to.clone();
    }

    // Build compact interior street graph: 8-node Plaza Octagon + orthogonal
    // avenue & district lane intersections. Every consecutive edge is minimal
    // so entities project cleanly onto the street network without oscillating.
    final List<Vector2> graphNodes = <Vector2>[
      from.clone(),
      // 8-node Plaza Octagon (indices 1..8, radius 48 around Well center).
      Vector2(c.x, c.y - 48.0), // 1: N
      Vector2(c.x + 34.0, c.y - 34.0), // 2: NE
      Vector2(c.x + 48.0, c.y), // 3: E
      Vector2(c.x + 34.0, c.y + 34.0), // 4: SE
      Vector2(c.x, c.y + 48.0), // 5: S
      Vector2(c.x - 34.0, c.y + 34.0), // 6: SW
      Vector2(c.x - 48.0, c.y), // 7: W
      Vector2(c.x - 34.0, c.y - 34.0), // 8: NW
      // 4 Gate throat inside nodes.
      gateInsideStaging(world, gridSize, CardinalGate.north),
      gateInsideStaging(world, gridSize, CardinalGate.south),
      gateInsideStaging(world, gridSize, CardinalGate.west),
      gateInsideStaging(world, gridSize, CardinalGate.east),
      // Avenue junction hubs for active district lanes.
      Vector2(c.x, c.y + 202.0),
      Vector2(c.x - 196.0, c.y + 202.0),
      Vector2(c.x + 196.0, c.y + 202.0),
      Vector2(c.x - 136.0, c.y),
      Vector2(c.x + 82.0, c.y),
      Vector2(c.x + 188.0, c.y),
    ];

    if (gridSize >= 12) {
      graphNodes.addAll(<Vector2>[
        Vector2(c.x, c.y - 226.0),
        Vector2(c.x - 260.0, c.y - 226.0),
        Vector2(c.x + 260.0, c.y - 226.0),
        Vector2(c.x, c.y + 344.0),
        Vector2(c.x - 318.0, c.y + 344.0),
        Vector2(c.x + 318.0, c.y + 344.0),
        Vector2(c.x - 260.0, c.y),
        Vector2(c.x + 260.0, c.y),
        Vector2(c.x - 260.0, c.y + 202.0),
        Vector2(c.x + 260.0, c.y + 202.0),
      ]);
    }
    if (gridSize >= 16) {
      graphNodes.addAll(<Vector2>[
        Vector2(c.x, c.y - 370.0),
        Vector2(c.x - 416.0, c.y - 226.0),
        Vector2(c.x + 416.0, c.y - 226.0),
        Vector2(c.x - 420.0, c.y + 344.0),
        Vector2(c.x + 420.0, c.y + 344.0),
      ]);
    }
    if (gridSize >= 20) {
      graphNodes.addAll(<Vector2>[
        Vector2(c.x, c.y - 504.0),
        Vector2(c.x, c.y + 504.0),
        Vector2(c.x - 504.0, c.y),
        Vector2(c.x + 504.0, c.y),
      ]);
    }
    if (gridSize >= 24) {
      graphNodes.addAll(<Vector2>[
        Vector2(c.x, c.y - 630.0),
        Vector2(c.x, c.y + 630.0),
      ]);
    }

    graphNodes.add(to.clone());
    final int goalIdx = graphNodes.length - 1;

    final int n = graphNodes.length;
    final List<List<int>> adj = List<List<int>>.generate(n, (_) => <int>[]);
    final List<(int, int)> streetEdges = <(int, int)>[];

    void link(int a, int b, {bool isStreetEdge = false}) {
      if (a == b || _hitsPlazaWell(graphNodes[a], graphNodes[b], c)) {
        return;
      }
      if (!adj[a].contains(b)) {
        adj[a].add(b);
      }
      if (!adj[b].contains(a)) {
        adj[b].add(a);
      }
      if (isStreetEdge) {
        final int lo = a < b ? a : b;
        final int hi = a < b ? b : a;
        if (!streetEdges.any(((int, int) e) => e.$1 == lo && e.$2 == hi)) {
          streetEdges.add((lo, hi));
        }
      }
    }

    // Link all 8 consecutive edges of the Plaza Octagon.
    for (int i = 1; i <= 8; i++) {
      final int next = i == 8 ? 1 : i + 1;
      link(i, next, isStreetEdge: true);
    }

    // Orthogonal street nodes exclude the 4 diagonal octagon corners (2, 4, 6, 8).
    final List<int> orthoIndices = <int>[
      1, 3, 5, 7,
      for (int i = 9; i < goalIdx; i++) i,
    ];

    // Group by shared X (tolerance <= 4.0) and link consecutive Y pairs.
    final Set<int> visitedX = <int>{};
    for (final int seed in orthoIndices) {
      if (visitedX.contains(seed)) {
        continue;
      }
      final double refX = graphNodes[seed].x;
      final List<int> col = <int>[
        for (final int i in orthoIndices)
          if ((graphNodes[i].x - refX).abs() <= 4.0) i,
      ];
      visitedX.addAll(col);
      if (col.length < 2) {
        continue;
      }
      col.sort((int a, int b) => graphNodes[a].y.compareTo(graphNodes[b].y));
      for (int k = 0; k < col.length - 1; k++) {
        link(col[k], col[k + 1], isStreetEdge: true);
      }
    }

    // Group by shared Y (tolerance <= 4.0) and link consecutive X pairs.
    final Set<int> visitedY = <int>{};
    for (final int seed in orthoIndices) {
      if (visitedY.contains(seed)) {
        continue;
      }
      final double refY = graphNodes[seed].y;
      final List<int> row = <int>[
        for (final int i in orthoIndices)
          if ((graphNodes[i].y - refY).abs() <= 4.0) i,
      ];
      visitedY.addAll(row);
      if (row.length < 2) {
        continue;
      }
      row.sort((int a, int b) => graphNodes[a].x.compareTo(graphNodes[b].x));
      for (int k = 0; k < row.length - 1; k++) {
        link(row[k], row[k + 1], isStreetEdge: true);
      }
    }

    // Connect start (0) and goal (goalIdx) via closest street-edge projection
    // so both endpoints of the active street segment are always reachable.
    (int, int)? connectEndpoint(int ep) {
      final Vector2 p = graphNodes[ep];
      (int, int)? bestEdge;
      double bestDistSq = double.infinity;
      for (final (int, int) e in streetEdges) {
        final Vector2 a = graphNodes[e.$1];
        final Vector2 b = graphNodes[e.$2];
        if (_hitsPlazaWell(p, a, c) || _hitsPlazaWell(p, b, c)) {
          continue;
        }
        final double dSq = _distanceSqPointToSegment(p, a, b);
        if (dSq < bestDistSq) {
          bestDistSq = dSq;
          bestEdge = e;
        }
      }
      if (bestEdge != null) {
        link(ep, bestEdge.$1);
        link(ep, bestEdge.$2);
      } else {
        int nearest = 1;
        double nearestDist = double.infinity;
        for (int i = 1; i < goalIdx; i++) {
          if (_hitsPlazaWell(p, graphNodes[i], c)) {
            continue;
          }
          final double d = p.distanceTo(graphNodes[i]);
          if (d < nearestDist) {
            nearestDist = d;
            nearest = i;
          }
        }
        link(ep, nearest);
      }
      for (int i = 1; i < goalIdx; i++) {
        if (p.distanceTo(graphNodes[i]) <= 56.0) {
          link(ep, i);
        }
      }
      return bestEdge;
    }

    final (int, int)? startEdge = connectEndpoint(0);
    final (int, int)? goalEdge = connectEndpoint(goalIdx);

    if ((startEdge != null &&
            goalEdge != null &&
            startEdge.$1 == goalEdge.$1 &&
            startEdge.$2 == goalEdge.$2) ||
        (from.distanceTo(to) <= 110.0 && !_hitsPlazaWell(from, to, c))) {
      link(0, goalIdx);
    }

    final List<int> route = _dijkstra(graphNodes, adj, 0, goalIdx);
    if (route.length <= 1) {
      return to.clone();
    }
    int nextIdx = 1;
    while (nextIdx < route.length - 1) {
      final Vector2 node = graphNodes[route[nextIdx]];
      final Vector2 nextNode = graphNodes[route[nextIdx + 1]];
      final double dist = from.distanceTo(node);
      if (dist < 10.0 ||
          (dist < 24.0 && !_hitsPlazaWell(from, nextNode, c))) {
        nextIdx += 1;
      } else {
        break;
      }
    }
    return graphNodes[route[nextIdx]];
  }

  /// Resolves wall collision between [prevPos] and [desiredPos], returning a
  /// safe position clamped outside solid masonry walls while sliding cleanly.
  static Vector2 resolveWallCollision({
    required Vector2 prevPos,
    required Vector2 desiredPos,
    required WorldConfig world,
    required int gridSize,
    required bool allowGatePassage,
    double margin = entityWallMargin,
  }) {
    final double minX = world.minXForGrid(gridSize);
    final double maxX = world.maxXForGrid(gridSize);
    final double minY = world.minYForGrid(gridSize);
    final double maxY = world.maxYForGrid(gridSize);
    final double cx = world.townCenter.x;
    final double cy = world.townCenter.y;

    double x = desiredPos.x.clamp(24.0, world.width - 24.0);
    double y = desiredPos.y.clamp(24.0, world.height - 24.0);

    final bool wasInside = world.isInsideTownForGrid(prevPos, gridSize);
    final bool inNorthSouthGate = (x - cx).abs() <= gatePassHalfWidth;
    final bool inEastWestGate = (y - cy).abs() <= gatePassHalfWidth;

    if (!allowGatePassage) {
      // Monsters & outdoor combat/kiting must never enter or clip the town wall.
      if (!wasInside) {
        final double outerMinX = minX - margin;
        final double outerMaxX = maxX + margin;
        final double outerMinY = minY - margin;
        final double outerMaxY = maxY + margin;
        if (x > outerMinX && x < outerMaxX && y > outerMinY && y < outerMaxY) {
          // Push out along the shallowest face for smooth wall sliding.
          final double dLeft = (x - outerMinX).abs();
          final double dRight = (outerMaxX - x).abs();
          final double dTop = (y - outerMinY).abs();
          final double dBottom = (outerMaxY - y).abs();
          final double minD = math.min(
            math.min(dLeft, dRight),
            math.min(dTop, dBottom),
          );
          if (minD == dLeft) {
            x = outerMinX;
          } else if (minD == dRight) {
            x = outerMaxX;
          } else if (minD == dTop) {
            y = outerMinY;
          } else {
            y = outerMaxY;
          }
        }
      } else {
        // Inside entity without gate passage stays strictly inside inner walls.
        x = x.clamp(minX + margin, maxX - margin);
        y = y.clamp(minY + margin, maxY - margin);
      }
      return Vector2(x, y);
    }

    // With gate passage: block crossing any solid wall segment outside a gate corridor.
    final bool isInsideNow = world.isInsideTownForGrid(Vector2(x, y), gridSize);
    if (wasInside != isInsideNow) {
      // Determine which edge was crossed.
      final bool crossedNorth = prevPos.y >= minY && y < minY;
      final bool crossedSouth = prevPos.y <= maxY && y > maxY;
      final bool crossedWest = prevPos.x >= minX && x < minX;
      final bool crossedEast = prevPos.x <= maxX && x > maxX;
      final bool enteringNorth = prevPos.y < minY && y >= minY;
      final bool enteringSouth = prevPos.y > maxY && y <= maxY;
      final bool enteringWest = prevPos.x < minX && x >= minX;
      final bool enteringEast = prevPos.x > maxX && x <= maxX;

      if ((crossedNorth || enteringNorth) && !inNorthSouthGate) {
        y = wasInside ? minY + 1.0 : minY - 1.0;
      }
      if ((crossedSouth || enteringSouth) && !inNorthSouthGate) {
        y = wasInside ? maxY - 1.0 : maxY + 1.0;
      }
      if ((crossedWest || enteringWest) && !inEastWestGate) {
        x = wasInside ? minX + 1.0 : minX - 1.0;
      }
      if ((crossedEast || enteringEast) && !inEastWestGate) {
        x = wasInside ? maxX - 1.0 : maxX + 1.0;
      }
    }

    return Vector2(x, y);
  }

  /// Liang-Barsky segment-vs-AABB intersection check.
  static bool segmentIntersectsRect(
    Vector2 p0,
    Vector2 p1,
    double minX,
    double minY,
    double maxX,
    double maxY,
  ) {
    final double dx = p1.x - p0.x;
    final double dy = p1.y - p0.y;
    double tMin = 0.0;
    double tMax = 1.0;

    bool clip(double p, double q) {
      if (p.abs() < 1e-9) {
        return q >= 0.0;
      }
      final double r = q / p;
      if (p < 0.0) {
        if (r > tMax) {
          return false;
        }
        if (r > tMin) {
          tMin = r;
        }
      } else {
        if (r < tMin) {
          return false;
        }
        if (r < tMax) {
          tMax = r;
        }
      }
      return true;
    }

    if (!clip(-dx, p0.x - minX)) return false;
    if (!clip(dx, maxX - p0.x)) return false;
    if (!clip(-dy, p0.y - minY)) return false;
    if (!clip(dy, maxY - p0.y)) return false;
    return tMin <= tMax;
  }

  static CardinalGate? _gateMouthContaining(
    Vector2 from,
    WorldConfig w,
    int gridSize,
    bool fromInside,
  ) {
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    const double mouthDepth = 20.0;

    if ((from.x - cx).abs() <= gatePassHalfWidth) {
      if (fromInside
          ? (from.y - minY >= 0.0 && from.y - minY <= mouthDepth)
          : (minY - from.y >= 0.0 && minY - from.y <= mouthDepth)) {
        return CardinalGate.north;
      }
      if (fromInside
          ? (maxY - from.y >= 0.0 && maxY - from.y <= mouthDepth)
          : (from.y - maxY >= 0.0 && from.y - maxY <= mouthDepth)) {
        return CardinalGate.south;
      }
    }
    if ((from.y - cy).abs() <= gatePassHalfWidth) {
      if (fromInside
          ? (from.x - minX >= 0.0 && from.x - minX <= mouthDepth)
          : (minX - from.x >= 0.0 && minX - from.x <= mouthDepth)) {
        return CardinalGate.west;
      }
      if (fromInside
          ? (maxX - from.x >= 0.0 && maxX - from.x <= mouthDepth)
          : (from.x - maxX >= 0.0 && from.x - maxX <= mouthDepth)) {
        return CardinalGate.east;
      }
    }
    return null;
  }

  static bool _isAlignedInGateThroat(
    Vector2 from,
    WorldConfig w,
    int gridSize,
    CardinalGate gate,
    bool fromInside,
  ) {
    final double cx = w.townCenter.x;
    final double cy = w.townCenter.y;
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    const double alignTol = 24.0;
    const double depthTol = gateStandoff + 16.0;

    return switch (gate) {
      CardinalGate.north => (from.x - cx).abs() <= alignTol &&
          (fromInside
              ? (from.y - minY) <= depthTol
              : (minY - from.y) <= depthTol),
      CardinalGate.south => (from.x - cx).abs() <= alignTol &&
          (fromInside
              ? (maxY - from.y) <= depthTol
              : (from.y - maxY) <= depthTol),
      CardinalGate.west => (from.y - cy).abs() <= alignTol &&
          (fromInside
              ? (from.x - minX) <= depthTol
              : (minX - from.x) <= depthTol),
      CardinalGate.east => (from.y - cy).abs() <= alignTol &&
          (fromInside
              ? (maxX - from.x) <= depthTol
              : (from.x - maxX) <= depthTol),
    };
  }

  static double _outsidePathLength(
    Vector2 a,
    Vector2 b,
    WorldConfig w,
    int gridSize,
  ) {
    final List<Vector2> pts = computeOutsideRoute(a, b, w, gridSize);
    double sum = 0.0;
    Vector2 prev = a;
    for (final Vector2 p in pts) {
      sum += prev.distanceTo(p);
      prev = p;
    }
    return sum;
  }

  static double _distanceSqPointToSegment(Vector2 p, Vector2 a, Vector2 b) {
    final double dx = b.x - a.x;
    final double dy = b.y - a.y;
    final double lenSq = dx * dx + dy * dy;
    if (lenSq <= 1e-6) {
      final double ex = p.x - a.x;
      final double ey = p.y - a.y;
      return ex * ex + ey * ey;
    }
    final double t = (((p.x - a.x) * dx + (p.y - a.y) * dy) / lenSq).clamp(0.0, 1.0);
    final double projX = a.x + t * dx;
    final double projY = a.y + t * dy;
    final double ex = p.x - projX;
    final double ey = p.y - projY;
    return ex * ex + ey * ey;
  }

  static bool _hitsPlazaWell(Vector2 a, Vector2 b, Vector2 center) {
    return segmentIntersectsRect(
      a,
      b,
      center.x - 22.0,
      center.y - 22.0,
      center.x + 22.0,
      center.y + 22.0,
    );
  }

  static Vector2 _nearestOuterCorner(Vector2 p, List<Vector2> nodes) {
    Vector2 best = nodes[1];
    double bestDist = p.distanceTo(best);
    for (int i = 2; i <= 4; i++) {
      final double d = p.distanceTo(nodes[i]);
      if (d < bestDist) {
        bestDist = d;
        best = nodes[i];
      }
    }
    return best;
  }

  static List<int> _shortestPathIndicesWithIndex({
    required List<Vector2> nodes,
    required bool Function(int i, int j) canConnect,
  }) {
    final int n = nodes.length;
    final List<List<int>> adj = List<List<int>>.generate(n, (_) => <int>[]);
    for (int i = 0; i < n; i++) {
      for (int j = i + 1; j < n; j++) {
        if (canConnect(i, j)) {
          adj[i].add(j);
          adj[j].add(i);
        }
      }
    }
    return _dijkstra(nodes, adj, 0, n - 1);
  }

  static List<int> _dijkstra(
    List<Vector2> nodes,
    List<List<int>> adj,
    int start,
    int goal,
  ) {
    final int n = nodes.length;
    final List<double> dist = List<double>.filled(n, double.infinity);
    final List<int> prev = List<int>.filled(n, -1);
    final List<bool> visited = List<bool>.filled(n, false);
    dist[start] = 0.0;

    for (int step = 0; step < n; step++) {
      int u = -1;
      double best = double.infinity;
      for (int i = 0; i < n; i++) {
        if (!visited[i] && dist[i] < best) {
          best = dist[i];
          u = i;
        }
      }
      if (u == -1 || u == goal) {
        break;
      }
      visited[u] = true;
      for (final int v in adj[u]) {
        if (visited[v]) {
          continue;
        }
        final double alt = dist[u] + nodes[u].distanceTo(nodes[v]);
        if (alt < dist[v]) {
          dist[v] = alt;
          prev[v] = u;
        }
      }
    }

    if (prev[goal] == -1 && start != goal) {
      return <int>[start];
    }
    final List<int> path = <int>[];
    int cur = goal;
    while (cur != -1) {
      path.add(cur);
      if (cur == start) {
        break;
      }
      cur = prev[cur];
    }
    return path.reversed.toList(growable: false);
  }

  /// Builds a deterministic smooth winding trail from the best cardinal gate
  /// for [target], exiting perpendicular through the gate apron before curving
  /// gently across the wilds while staying clear of the town walls.
  static ScenicTrail buildScenicTrail({
    required Vector2 target,
    required WorldConfig world,
    required int gridSize,
    bool isDungeonRoad = false,
  }) {
    final CardinalGate gate =
        chooseBestGate(world.townCenter, target, world, gridSize);
    final Vector2 gatePos = world.gatePositionForGrid(gate, gridSize);
    final Vector2 exitApron = gateOutsideStaging(
      world,
      gridSize,
      gate,
      standoff: 54.0,
    );
    final List<Vector2> outerPts = computeOutsideRoute(
      exitApron,
      target,
      world,
      gridSize,
      clearance: 56.0,
    );

    final Vector2 gateNormal = switch (gate) {
      CardinalGate.north => Vector2(0.0, -1.0),
      CardinalGate.south => Vector2(0.0, 1.0),
      CardinalGate.west => Vector2(-1.0, 0.0),
      CardinalGate.east => Vector2(1.0, 0.0),
    };

    final double minX = world.minXForGrid(gridSize) - 42.0;
    final double maxX = world.maxXForGrid(gridSize) + 42.0;
    final double minY = world.minYForGrid(gridSize) - 42.0;
    final double maxY = world.maxYForGrid(gridSize) + 42.0;

    final List<Vector2> controlChain = <Vector2>[
      exitApron,
      ...outerPts,
    ];

    final List<Vector2> samples = <Vector2>[gatePos.clone()];
    void appendUnique(Vector2 p) {
      if (samples.isEmpty || samples.last.distanceTo(p) >= 2.0) {
        samples.add(p);
      }
    }

    // Straight perpendicular apron exit out past the stone gate piers.
    const int apronSteps = 3;
    for (int i = 1; i <= apronSteps; i++) {
      final double t = i / apronSteps;
      appendUnique(
        Vector2(
          gatePos.x + (exitApron.x - gatePos.x) * t,
          gatePos.y + (exitApron.y - gatePos.y) * t,
        ),
      );
    }

    final double seedHash = (target.x * 0.13 + target.y * 0.29).abs();
    final double baseSign = ((seedHash.floor() % 2) == 0) ? 1.0 : -1.0;

    for (int segIdx = 0; segIdx < controlChain.length - 1; segIdx++) {
      final Vector2 p0 = controlChain[segIdx];
      final Vector2 p3 = controlChain[segIdx + 1];
      final double dx = p3.x - p0.x;
      final double dy = p3.y - p0.y;
      final double segLen = math.sqrt(dx * dx + dy * dy);
      if (segLen < 1.0) {
        continue;
      }

      final int steps = math.max(2, (segLen / 22.0).ceil());
      if (segLen < 110.0) {
        for (int i = 1; i <= steps; i++) {
          final double t = i / steps;
          appendUnique(Vector2(p0.x + dx * t, p0.y + dy * t));
        }
        continue;
      }

      final double ux = dx / segLen;
      final double uy = dy / segLen;
      final double nx = -uy;
      final double ny = ux;
      final double maxSway = isDungeonRoad
          ? math.min(28.0, segLen * 0.08)
          : math.min(44.0, segLen * 0.14);
      final double swaySign = segIdx.isEven ? baseSign : -baseSign;
      final double sway1 = maxSway * swaySign;
      final double sway2 = -maxSway * 0.72 * swaySign;

      // Keep the tangent exiting the gate apron smooth along the gate normal.
      final Vector2 c1 = segIdx == 0
          ? Vector2(
              p0.x +
                  (gateNormal.x * 0.55 + ux * 0.45) * (segLen * 0.34) +
                  nx * (sway1 * 0.42),
              p0.y +
                  (gateNormal.y * 0.55 + uy * 0.45) * (segLen * 0.34) +
                  ny * (sway1 * 0.42),
            )
          : Vector2(
              p0.x + dx * 0.33 + nx * sway1,
              p0.y + dy * 0.33 + ny * sway1,
            );
      final Vector2 c2 = Vector2(
        p0.x + dx * 0.67 + nx * sway2,
        p0.y + dy * 0.67 + ny * sway2,
      );

      final List<Vector2> candidateSeg = <Vector2>[];
      bool intrudesOnWall = false;
      for (int i = 1; i <= steps; i++) {
        final double t = i / steps;
        final double u = 1.0 - t;
        final double b0 = u * u * u;
        final double b1 = 3.0 * u * u * t;
        final double b2 = 3.0 * u * t * t;
        final double b3 = t * t * t;
        final double sx = (b0 * p0.x + b1 * c1.x + b2 * c2.x + b3 * p3.x)
            .clamp(36.0, world.width - 36.0);
        final double sy = (b0 * p0.y + b1 * c1.y + b2 * c2.y + b3 * p3.y)
            .clamp(36.0, world.height - 36.0);
        if (sx > minX && sx < maxX && sy > minY && sy < maxY) {
          intrudesOnWall = true;
          break;
        }
        candidateSeg.add(Vector2(sx, sy));
      }

      if (intrudesOnWall) {
        for (int i = 1; i <= steps; i++) {
          final double t = i / steps;
          appendUnique(Vector2(p0.x + dx * t, p0.y + dy * t));
        }
      } else {
        for (final Vector2 pt in candidateSeg) {
          appendUnique(pt);
        }
      }
    }

    if (samples.last.distanceTo(target) > 1.0) {
      samples.add(target.clone());
    }

    return ScenicTrail(
      gate: gate,
      target: target.clone(),
      isDungeonRoad: isDungeonRoad,
      points: samples,
    );
  }

  /// Returns a lookahead waypoint along the curved [buildScenicTrail] when
  /// [from] is outside town and heading outward toward [destination] along the
  /// trail. Falls back to [computeNextMoveWaypoint] when off-trail, near walls,
  /// or close to the gate apron or destination.
  static Vector2 trailFollowingWaypoint({
    required Vector2 from,
    required Vector2 destination,
    required WorldConfig world,
    required int gridSize,
    bool isDungeonRoad = false,
    double maxSnapDistance = 72.0,
    double lookaheadDistance = 52.0,
  }) {
    final bool fromInside = world.isInsideTownForGrid(from, gridSize);
    final bool destInside = world.isInsideTownForGrid(destination, gridSize);
    if (fromInside || destInside || from.distanceTo(destination) <= 85.0) {
      return computeNextMoveWaypoint(
        from: from,
        to: destination,
        world: world,
        gridSize: gridSize,
      );
    }

    final ScenicTrail trail = buildScenicTrail(
      target: destination,
      world: world,
      gridSize: gridSize,
      isDungeonRoad: isDungeonRoad,
    );
    final Vector2 outsideStage = gateOutsideStaging(
      world,
      gridSize,
      trail.gate,
    );
    if (from.distanceTo(outsideStage) <= 75.0 && trail.points.length <= 4) {
      return computeNextMoveWaypoint(
        from: from,
        to: destination,
        world: world,
        gridSize: gridSize,
      );
    }

    int nearestIdx = 0;
    double bestDistSq = double.infinity;
    final List<Vector2> pts = trail.points;
    for (int i = 0; i < pts.length; i++) {
      final double dx = from.x - pts[i].x;
      final double dy = from.y - pts[i].y;
      final double dSq = dx * dx + dy * dy;
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        nearestIdx = i;
      }
    }

    if (bestDistSq > maxSnapDistance * maxSnapDistance) {
      return computeNextMoveWaypoint(
        from: from,
        to: destination,
        world: world,
        gridSize: gridSize,
      );
    }

    // Advance monotonically forward toward the target by at least lookaheadDistance.
    int chosenIdx = pts.length - 1;
    for (int i = nearestIdx + 1; i < pts.length; i++) {
      if (from.distanceTo(pts[i]) >= lookaheadDistance) {
        chosenIdx = i;
        break;
      }
    }
    return pts[chosenIdx].clone();
  }
}
