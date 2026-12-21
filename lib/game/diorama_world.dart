import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import '../state/town_view_model.dart';
import 'asset_registry.dart';
import 'audio_service.dart';
import 'building_component.dart';
import 'dungeon_portal_component.dart';
import 'hero_paper_doll_component.dart';
import 'monster_component.dart';
import 'rescue_cart_component.dart';
import 'vfx_factory.dart';

/// Unified Flame diorama world rendering the walled cobblestone town,
/// corner watchtowers, curved wilds trails, lush meadow, storybook trees,
/// monster camps, dungeon portals, buildings, heroes, Rescue Cart, and VFX.
class DioramaWorld extends World {
  /// Creates the diorama world backed by [engine] and [viewModel].
  DioramaWorld({
    required this.engine,
    required this.viewModel,
    required this.assets,
    this.audioService,
  });

  /// Pure-Dart domain simulation engine.
  final dom.SimulationEngine engine;

  /// Reactive UI view-model for selection callbacks.
  final TownViewModel viewModel;

  /// Preloaded sprite and shader registry.
  final GameAssetRegistry assets;

  /// Optional audio player triggered on discrete simulation events.
  final GameAudioService? audioService;

  late final VfxFactory _vfx;
  final Map<String, BuildingComponent> _buildingComponents =
      <String, BuildingComponent>{};
  final Map<String, HeroPaperDollComponent> _heroComponents =
      <String, HeroPaperDollComponent>{};
  final Map<String, DungeonPortalComponent> _portalComponents =
      <String, DungeonPortalComponent>{};
  final Map<String, MonsterComponent> _monsterComponents =
      <String, MonsterComponent>{};
  ui.Picture? _worldPicture;
  int _bakedLayoutVersion = -1;
  int _syncedWorldGeneration = 0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _vfx = VfxFactory(this);

    await _syncBuildingComponents();
    await _syncDungeonPortalComponents();
    await _syncHeroComponents();

    // Add invulnerable Inn Rescue Cart.
    await add(
      RescueCartComponent(
        cart: engine.rescueCart,
        assets: assets,
      ),
    );

    // Add central clickable Plaza Well opening the Town Charter sheet.
    await add(
      _PlazaWellComponent(
        center: engine.config.world.townCenter,
        viewModel: viewModel,
        assets: assets,
      ),
    );

    // Curated scenic plot highlight overlay during build or rearrange mode.
    await add(_TownPlotOverlayComponent(
      engine: engine,
      viewModel: viewModel,
      assets: assets,
    ));

    // Overhead timber gatehouse arches on all 4 cardinal gates.
    await add(_GateArchOverlayComponent(engine: engine));

    // Pre-bake static terrain, walls, corner towers, plaza, camps & trees.
    _worldPicture = _recordStaticWorldPicture();
    _bakedLayoutVersion = engine.layoutVersion;
    _syncedWorldGeneration = engine.worldGeneration;
    _syncMonsterComponents();
  }

  @override
  void onRemove() {
    _worldPicture?.dispose();
    _worldPicture = null;
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_syncedWorldGeneration != engine.worldGeneration) {
      _resetForWorldGeneration();
    }
    _syncBuildingComponents();
    _syncDungeonPortalComponents();
    _syncHeroComponents();
    _syncMonsterComponents();
    if (_bakedLayoutVersion != engine.layoutVersion) {
      _worldPicture?.dispose();
      _worldPicture = _recordStaticWorldPicture();
      _bakedLayoutVersion = engine.layoutVersion;
    }
    final List<dom.SimulationEvent> events = engine.drainEvents();
    for (final dom.SimulationEvent ev in events) {
      _vfx.emitForEvent(ev);
      audioService?.playEvent(ev);
    }
  }

  void _resetForWorldGeneration() {
    for (final BuildingComponent c in _buildingComponents.values) {
      c.removeFromParent();
    }
    _buildingComponents.clear();
    for (final HeroPaperDollComponent c in _heroComponents.values) {
      c.removeFromParent();
    }
    _heroComponents.clear();
    for (final DungeonPortalComponent c in _portalComponents.values) {
      c.removeFromParent();
    }
    _portalComponents.clear();
    for (final MonsterComponent c in _monsterComponents.values) {
      c.removeFromParent();
    }
    _monsterComponents.clear();
    _syncedWorldGeneration = engine.worldGeneration;
    _bakedLayoutVersion = -1;
  }

  Future<void> _syncDungeonPortalComponents() async {
    for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
      if (_portalComponents.containsKey(portal.config.id)) {
        continue;
      }
      final DungeonPortalComponent comp = DungeonPortalComponent(
        portal: portal,
        assets: assets,
        onTapDungeon: viewModel.selectDungeon,
        isSelectedCallback: (String id) =>
            viewModel.selectionType == SelectionType.dungeon &&
            viewModel.selectedId == id,
      );
      _portalComponents[portal.config.id] = comp;
      await add(comp);
    }
  }

  Future<void> _syncBuildingComponents() async {
    for (final dom.BuildingState b in engine.buildings.values) {
      if (_buildingComponents.containsKey(b.id)) {
        continue;
      }
      final BuildingComponent comp = BuildingComponent(
        buildingState: b,
        assets: assets,
        onTapBuilding: viewModel.selectBuilding,
        isSelectedCallback: (String id) =>
            (viewModel.selectionType == SelectionType.building &&
                viewModel.selectedId == id) ||
            (viewModel.isRearrangeMode && viewModel.movingBuildingId == id),
        occupantCountCallback: (String id) => engine.heroes
            .where((dom.HeroEntity h) => h.insideBuildingId == id)
            .length,
      );
      _buildingComponents[b.id] = comp;
      await add(comp);
    }
  }

  Future<void> _syncHeroComponents() async {
    for (final dom.HeroEntity hero in engine.heroes) {
      if (_heroComponents.containsKey(hero.id)) {
        continue;
      }
      final HeroPaperDollComponent comp = HeroPaperDollComponent(
        hero: hero,
        assets: assets,
        onTapHero: viewModel.selectHero,
        isSelectedCallback: (String id) =>
            viewModel.selectionType == SelectionType.hero &&
            viewModel.selectedId == id,
      );
      _heroComponents[hero.id] = comp;
      await add(comp);
    }
  }

  @override
  void render(Canvas canvas) {
    final ui.Picture? baked = _worldPicture;
    if (baked != null) {
      canvas.drawPicture(baked);
    }
    super.render(canvas);
  }

  ui.Picture _recordStaticWorldPicture() {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    final dom.WorldConfig w = engine.config.world;
    final int gridSize = engine.activeTownGridSize;

    final dom.BiomeTheme biome = engine.currentBiome;
    final List<List<Offset>> trailPolylines =
        _buildWildsTrailPolylines(w, gridSize);
    _paintMeadowTerrain(canvas, w, gridSize, biome);
    _paintCurvedWildsTrails(canvas, w, gridSize, biome, trailPolylines);
    _paintTownCourtyard(canvas, w, gridSize, biome);
    _paintMonsterCamps(canvas, biome);
    _paintTownWallsAndTowers(canvas, w, gridSize, biome);
    _paintPerimeterTrees(canvas, w, gridSize, biome, trailPolylines);

    return recorder.endRecording();
  }

  void _paintMeadowTerrain(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);

    // Biome-tinted base terrain.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.width, w.height),
      Paint()..color = Color(biome.baseTerrainHex),
    );

    // Subtle Ring 3 highland tint & Ring 2 marsh accent.
    if (w.width >= 2400.0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w.width * 0.80, 560.0),
          width: 720.0,
          height: 520.0,
        ),
        Paint()..color = Color(biome.ambientAccentHex).withValues(alpha: 0.14),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w.width * 0.25, w.height * 0.78),
          width: 680.0,
          height: 460.0,
        ),
        Paint()..color = Color(biome.shadeGroveHex),
      );
    }

    // Soft organic sunlit clearings and shaded groves.
    final math.Random rng = math.Random(29);
    final Paint sunlitPaint = Paint()..color = Color(biome.sunlitClearingHex);
    final Paint shadePaint = Paint()..color = Color(biome.shadeGroveHex);
    for (int i = 0; i < 28; i++) {
      final Offset c = Offset(
        80.0 + rng.nextDouble() * (w.width - 160.0),
        80.0 + rng.nextDouble() * (w.height - 160.0),
      );
      final double r = 90.0 + rng.nextDouble() * 140.0;
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.4, height: r),
        i.isEven ? sunlitPaint : shadePaint,
      );
    }

    // Seeded grass tuft blades outside the walled town.
    final Paint tuftPaint = Paint()
      ..color = Color(biome.tuftDarkHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final Paint brightTuftPaint = Paint()
      ..color = Color(biome.tuftBrightHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 420; i++) {
      final double x = 24.0 + rng.nextDouble() * (w.width - 48.0);
      final double y = 24.0 + rng.nextDouble() * (w.height - 48.0);
      if (x >= minX - 18 &&
          x <= maxX + 18 &&
          y >= minY - 18 &&
          y <= maxY + 18) {
        continue;
      }
      final Paint p = i % 3 == 0 ? brightTuftPaint : tuftPaint;
      canvas.drawLine(Offset(x, y), Offset(x - 3.5, y - 6.0), p);
      canvas.drawLine(Offset(x, y), Offset(x + 0.5, y - 7.0), p);
      canvas.drawLine(Offset(x, y), Offset(x + 4.0, y - 5.5), p);
    }

    // Tiny wildflower / ember / snowdrift clusters.
    final List<Color> petalColors = biome.flowerHexes
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint petalPaint = Paint();
    final Paint centerPaint = Paint()..color = Color(biome.ambientAccentHex);
    for (int i = 0; i < 160; i++) {
      final double x = 36.0 + rng.nextDouble() * (w.width - 72.0);
      final double y = 36.0 + rng.nextDouble() * (w.height - 72.0);
      if (x >= minX - 24 &&
          x <= maxX + 24 &&
          y >= minY - 24 &&
          y <= maxY + 24) {
        continue;
      }
      petalPaint.color = petalColors[i % petalColors.length];
      canvas.drawCircle(Offset(x, y), 2.4, petalPaint);
      canvas.drawCircle(Offset(x + 4.5, y + 2.0), 2.0, petalPaint);
      canvas.drawCircle(Offset(x - 3.5, y + 3.0), 1.8, petalPaint);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset(x, y), 1.0, centerPaint);
      }
    }
  }

  List<List<Offset>> _buildWildsTrailPolylines(
    dom.WorldConfig w,
    int gridSize,
  ) {
    final List<List<Offset>> result = <List<Offset>>[];
    final List<dom.Vector2> targets = <dom.Vector2>[
      for (final dom.MonsterCamp camp in engine.camps)
        if (camp.isUnlocked) camp.position,
      for (final dom.DungeonPortalState portal in engine.dungeonPortals)
        if (portal.isUnlocked) portal.position,
    ];

    for (final dom.Vector2 target in targets) {
      final dom.CardinalGate gate =
          dom.TownNavigation.chooseBestGate(w.townCenter, target, w, gridSize);
      final dom.Vector2 gatePos = w.gatePositionForGrid(gate, gridSize);
      final dom.Vector2 exitApron = dom.TownNavigation.gateOutsideStaging(
        w,
        gridSize,
        gate,
        standoff: 56.0,
      );
      final List<dom.Vector2> outerPts = dom.TownNavigation.computeOutsideRoute(
        exitApron,
        target,
        w,
        gridSize,
        clearance: 56.0,
      );
      final List<Offset> poly = <Offset>[
        Offset(gatePos.x, gatePos.y),
        Offset(exitApron.x, exitApron.y),
        for (final dom.Vector2 p in outerPts) Offset(p.x, p.y),
      ];
      result.add(poly);
    }
    return result;
  }

  void _paintCurvedWildsTrails(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
    List<List<Offset>> polylines,
  ) {
    final Path trails = Path();
    for (final List<Offset> pts in polylines) {
      if (pts.length < 2) {
        continue;
      }
      trails.moveTo(pts.first.dx, pts.first.dy);
      if (pts.length == 2) {
        trails.lineTo(pts.last.dx, pts.last.dy);
        continue;
      }
      // Straight perpendicular exit out of the gate arch, then smooth curves.
      for (int i = 1; i < pts.length - 1; i++) {
        final Offset p = pts[i];
        final Offset next = pts[i + 1];
        if (i == 1) {
          // Ensure gate apron stays straight right through the stone piers.
          final Offset approach = Offset.lerp(p, next, 0.25)!;
          trails.lineTo(p.dx, p.dy);
          trails.quadraticBezierTo(p.dx, p.dy, approach.dx, approach.dy);
        } else {
          final Offset mid = Offset.lerp(p, next, 0.5)!;
          trails.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
        }
      }
      trails.lineTo(pts.last.dx, pts.last.dy);
    }

    // Feathered earthy grassy border
    canvas.drawPath(
      trails,
      Paint()
        ..color = Color(biome.trailOuterHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 40.0,
    );
    // Warm outer earthy shoulder
    canvas.drawPath(
      trails,
      Paint()
        ..color = Color(biome.trailMidHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 30.0,
    );
    // Biome cobblestone-sand path
    canvas.drawPath(
      trails,
      Paint()
        ..color = Color(biome.trailInnerHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 22.0,
    );
    // Subtle lighter worn center track
    canvas.drawPath(
      trails,
      Paint()
        ..color = Color(biome.trailCenterHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 9.0,
    );

    // Subtle wooden directional signposts near each gate's apron fork.
    final Paint postPaint = Paint()..color = const Color(0xFF6D4C41);
    final Paint signPaint = Paint()..color = const Color(0xFFD7B98E);
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final dom.CardinalGate gate in dom.CardinalGate.values) {
      final dom.Vector2 apron = dom.TownNavigation.gateOutsideStaging(
        w,
        gridSize,
        gate,
        standoff: 52.0,
      );
      final Offset pos = switch (gate) {
        dom.CardinalGate.north => Offset(apron.x + 34.0, apron.y + 4.0),
        dom.CardinalGate.south => Offset(apron.x + 34.0, apron.y - 4.0),
        dom.CardinalGate.west => Offset(apron.x + 4.0, apron.y - 34.0),
        dom.CardinalGate.east => Offset(apron.x - 4.0, apron.y - 34.0),
      };
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: 4.0, height: 14.0),
        postPaint,
      );
      final Rect board =
          Rect.fromCenter(center: pos + const Offset(2.0, -5.0), width: 13.0, height: 6.0);
      canvas.drawRect(board, signPaint);
      canvas.drawRect(board, ink);
    }
  }

  double _distanceToSegment(Offset p, Offset a, Offset b) {
    final double dx = b.dx - a.dx;
    final double dy = b.dy - a.dy;
    final double lenSq = dx * dx + dy * dy;
    if (lenSq <= 1e-6) {
      return (p - a).distance;
    }
    final double t =
        (((p.dx - a.dx) * dx + (p.dy - a.dy) * dy) / lenSq).clamp(0.0, 1.0);
    final Offset proj = Offset(a.dx + t * dx, a.dy + t * dy);
    return (p - proj).distance;
  }

  void _paintTownCourtyard(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final Offset center = Offset(w.townCenter.x, w.townCenter.y);
    final Rect townRect = Rect.fromLTRB(minX, minY, maxX, maxY);

    // 1. Lush manicured village lawn base (replaces the flat cobblestone slab).
    final Color baseGrass = Color(biome.baseTerrainHex);
    final Color lawnColor = Color.lerp(baseGrass, const Color(0xFFDCEBC6), 0.14)!;
    canvas.drawRect(townRect, Paint()..color = lawnColor);

    // Soft alternating sunlit lawn stripes inside the enclosure.
    final Paint stripePaint = Paint()
      ..color = Color(biome.sunlitClearingHex).withValues(alpha: 0.18);
    for (double y = minY; y < maxY; y += 56.0) {
      canvas.drawRect(Rect.fromLTWH(minX, y, maxX - minX, 28.0), stripePaint);
    }

    // Subtle grass tufts across open lawn areas.
    final math.Random rng = math.Random(73);
    final Paint tuftPaint = Paint()
      ..color = Color(biome.tuftDarkHex).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 180; i++) {
      final double gx = minX + 18.0 + rng.nextDouble() * (maxX - minX - 36.0);
      final double gy = minY + 18.0 + rng.nextDouble() * (maxY - minY - 36.0);
      canvas.drawLine(Offset(gx, gy), Offset(gx - 2.5, gy - 4.5), tuftPaint);
      canvas.drawLine(Offset(gx, gy), Offset(gx + 2.5, gy - 4.0), tuftPaint);
    }

    // 2. Collect cobblestone street corridors (4 cardinal avenues + side lanes + stoops).
    final List<dom.TownStreetSegment> streets =
        dom.TownLayoutCatalog.streetsForGrid(
      townCenterX: w.townCenter.x,
      townCenterY: w.townCenter.y,
      gridSize: gridSize,
      charterStarRank: engine.charterStarRank,
      tileSize: w.tileSize,
    );
    final List<dom.TownPlot> plots = engine.unlockedPlots();

    final Path streetPath = Path();
    final Path avenueShoulderPath = Path();
    final Path lanePath = Path();
    final Path stoopPath = Path();
    for (final dom.TownStreetSegment seg in streets) {
      final Offset a = Offset(seg.start.x, seg.start.y);
      final Offset b = Offset(seg.end.x, seg.end.y);
      if (seg.isMainAvenue) {
        avenueShoulderPath
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
        streetPath
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      } else if (seg.isStoop) {
        stoopPath
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      } else {
        lanePath
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      }
    }

    final Color mortar = Color(biome.courtyardMortarHex);
    final Color curbColor = Color.lerp(mortar, const Color(0xFF5D4C37), 0.42)!;

    // Soft earthy borders under avenues, lanes & stoops.
    canvas.drawPath(
      avenueShoulderPath,
      Paint()
        ..color = curbColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = dom.TownLayoutCatalog.mainAvenueWidth + 8.0,
    );
    canvas.drawPath(
      lanePath,
      Paint()
        ..color = curbColor.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = dom.TownLayoutCatalog.sideLaneWidth + 6.0,
    );
    canvas.drawPath(
      stoopPath,
      Paint()
        ..color = curbColor.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = dom.TownLayoutCatalog.stoopWidth + 4.0,
    );

    // Mortar base for streets.
    final Paint streetMortar = Paint()
      ..color = mortar
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      streetPath,
      streetMortar..strokeWidth = dom.TownLayoutCatalog.mainAvenueWidth,
    );
    canvas.drawPath(
      lanePath,
      streetMortar..strokeWidth = dom.TownLayoutCatalog.sideLaneWidth,
    );
    canvas.drawPath(
      stoopPath,
      streetMortar..strokeWidth = dom.TownLayoutCatalog.stoopWidth,
    );

    // Hand-laid cobblestone pavers clipped strictly to avenues & central plaza.
    final List<Color> stoneTones = biome.stoneTonesHex
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint paverFill = Paint();
    final Paint paverStroke = Paint()
      ..color = const Color(0x446E5D47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    void paintCobblesAlongSegment(Offset a, Offset b, double width) {
      final double dx = b.dx - a.dx;
      final double dy = b.dy - a.dy;
      final double len = math.sqrt(dx * dx + dy * dy);
      if (len < 6.0) {
        return;
      }
      final double ux = dx / len;
      final double uy = dy / len;
      final double nx = -uy;
      final double ny = ux;
      final int rows = (width / 15.0).floor().clamp(1, 3);
      for (double dist = 8.0; dist < len - 6.0; dist += 18.0) {
        for (int r = 0; r < rows; r++) {
          final double lateral = rows == 1
              ? 0.0
              : ((r / (rows - 1)) - 0.5) * (width - 14.0);
          final double jx = (rng.nextDouble() - 0.5) * 2.5;
          final double jy = (rng.nextDouble() - 0.5) * 2.5;
          final Offset p = Offset(
            a.dx + ux * dist + nx * lateral + jx,
            a.dy + uy * dist + ny * lateral + jy,
          );
          final RRect stone = RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 12.0, height: 9.5),
            const Radius.circular(2.6),
          );
          paverFill.color = stoneTones[rng.nextInt(stoneTones.length)];
          canvas.drawRRect(stone, paverFill);
          canvas.drawRRect(stone, paverStroke);
        }
      }
    }

    for (final dom.TownStreetSegment seg in streets) {
      if (!seg.isStoop) {
        paintCobblesAlongSegment(
          Offset(seg.start.x, seg.start.y),
          Offset(seg.end.x, seg.end.y),
          seg.width,
        );
      }
    }

    // 3. Curated plot courtyard pads (occupied = warm stone apron; open = parcel turf + corner stakes).
    final Paint openPlotFill = Paint()..color = const Color(0x28F2E8CF);
    final Paint openPlotBorder = Paint()
      ..color = const Color(0xAA7F6A4F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final Paint stakePaint = Paint()..color = const Color(0xFF6D4C41);
    final Paint inkPaint = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final dom.TownPlot plot in plots) {
      final dom.Vector2 pPos = plot.worldPosition(w.townCenter.x, w.townCenter.y);
      final RRect padRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(pPos.x, pPos.y),
          width: plot.padWidth,
          height: plot.padHeight,
        ),
        const Radius.circular(10.0),
      );
      if (engine.isPlotOccupied(plot.id)) {
        canvas.drawRRect(
          padRect.inflate(3.0),
          Paint()..color = curbColor.withValues(alpha: 0.35),
        );
        canvas.drawRRect(padRect, Paint()..color = mortar.withValues(alpha: 0.90));
        canvas.drawRRect(
          padRect,
          Paint()
            ..color = curbColor.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      } else {
        canvas.drawRRect(padRect, openPlotFill);
        canvas.drawRRect(padRect, openPlotBorder);
        // Four tiny wooden corner survey stakes marking the buildable parcel.
        final Rect r = padRect.outerRect.deflate(4.0);
        for (final Offset corner in <Offset>[
          r.topLeft,
          r.topRight,
          r.bottomLeft,
          r.bottomRight,
        ]) {
          canvas.drawRect(
            Rect.fromCenter(center: corner, width: 4.5, height: 8.5),
            stakePaint,
          );
          canvas.drawRect(
            Rect.fromCenter(center: corner, width: 4.5, height: 8.5),
            inkPaint,
          );
        }
      }
    }

    // 4. Central radial cobblestone plaza ring, wooden benches & glowing streetlamps.
    canvas.drawCircle(center, 60.0, Paint()..color = const Color(0x559E8E72));
    canvas.drawCircle(center, 54.0, Paint()..color = const Color(0xFFCCBFA3));
    for (int ring = 0; ring < 2; ring++) {
      final double r = ring == 0 ? 44.0 : 30.0;
      final int count = ring == 0 ? 18 : 12;
      for (int k = 0; k < count; k++) {
        final double a = (k / count) * math.pi * 2.0;
        final Offset stonePos =
            Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
        paverFill.color = stoneTones[k % stoneTones.length];
        canvas.save();
        canvas.translate(stonePos.dx, stonePos.dy);
        canvas.rotate(a);
        final RRect cobble = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5.0, -6.5, 10.0, 13.0),
          const Radius.circular(3.0),
        );
        canvas.drawRRect(cobble, paverFill);
        canvas.drawRRect(cobble, paverStroke);
        canvas.restore();
      }
    }
    canvas.drawCircle(
      center,
      54.0,
      Paint()
        ..color = const Color(0xFF7B6B53)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 5. Living town props: park benches, streetlamps, clipped hedges, flowerbeds & crates.
    _paintTownProps(canvas, w, gridSize, biome, center);
  }

  void _paintTownProps(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
    Offset center,
  ) {
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final Paint benchWood = Paint()..color = const Color(0xFF8D6E63);
    final Paint hedgeDark = Paint()..color = const Color(0xFF3E7037);
    final Paint hedgeLight = Paint()..color = const Color(0xFF5A9A4E);
    final Paint lampPost = Paint()..color = const Color(0xFF423A34);
    final Paint lampGlow = Paint()..color = const Color(0x48FFE082);
    final Paint lampCore = Paint()..color = const Color(0xFFFFF176);
    final List<Color> petals = biome.flowerHexes
        .map((int hex) => Color(hex))
        .toList(growable: false);

    // 4 tiny wooden benches tucked diagonally around the Plaza Well.
    for (final Offset off in const <Offset>[
      Offset(-44, -44),
      Offset(44, -44),
      Offset(-44, 44),
      Offset(44, 44),
    ]) {
      final Offset p = center + off;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: 16.0, height: 6.0),
          const Radius.circular(2.0),
        ),
        benchWood,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: 16.0, height: 6.0),
          const Radius.circular(2.0),
        ),
        ink,
      );
    }

    // Warm streetlamps flanking each main avenue at cozy intervals.
    final double half = (gridSize * w.tileSize) / 2.0;
    final List<Offset> lamps = <Offset>[
      center + const Offset(-30, -82),
      center + const Offset(30, -82),
      center + const Offset(-30, 82),
      center + const Offset(30, 82),
      center + const Offset(-82, -30),
      center + const Offset(82, -30),
    ];
    if (half >= 360.0) {
      lamps.addAll(<Offset>[
        center + const Offset(-30, -280),
        center + const Offset(30, -280),
        center + const Offset(-30, 280),
        center + const Offset(30, 280),
        center + const Offset(-280, -30),
        center + const Offset(280, -30),
      ]);
    }
    for (final Offset lp in lamps) {
      canvas.drawCircle(lp, 11.0, lampGlow);
      canvas.drawCircle(lp + const Offset(0, 4.0), 3.0, lampPost);
      canvas.drawCircle(lp, 3.0, lampCore);
    }

    // Clipped boxwood hedges & flowerbeds flanking the main avenues inside walls.
    void paintHedgeAndFlowers(Offset pos, int colorSeed) {
      final RRect hedge = RRect.fromRectAndRadius(
        Rect.fromCenter(center: pos, width: 28.0, height: 11.0),
        const Radius.circular(5.0),
      );
      canvas.drawRRect(hedge, hedgeDark);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: pos + const Offset(0, -1.5),
            width: 24.0,
            height: 7.0,
          ),
          const Radius.circular(3.5),
        ),
        hedgeLight,
      );
      canvas.drawRRect(hedge, ink);

      final Paint fp = Paint()..color = petals[colorSeed % petals.length];
      canvas.drawCircle(pos + const Offset(-7, -1), 2.1, fp);
      canvas.drawCircle(pos + const Offset(1, 1), 2.0, fp);
      canvas.drawCircle(pos + const Offset(8, -1.5), 1.9, fp);
    }

    final List<Offset> gardenSpots = <Offset>[
      center + const Offset(-196, -38),
      center + const Offset(-76, -38),
      center + const Offset(135, -56),
      center + const Offset(224, -56),
      center + const Offset(-188, 48),
      center + const Offset(-82, 48),
      center + const Offset(82, 48),
      center + const Offset(188, 48),
    ];
    for (int i = 0; i < gardenSpots.length; i++) {
      paintHedgeAndFlowers(gardenSpots[i], i);
    }

    // Barrels & supply crate beside the Weapon Smithy apron if present.
    final dom.BuildingState? smithy = engine.buildings['weapon_smithy'];
    if (smithy != null) {
      final Offset bPos = Offset(smithy.position.x - 36.0, smithy.position.y + 52.0);
      canvas.drawCircle(bPos, 5.5, Paint()..color = const Color(0xFF795548));
      canvas.drawCircle(bPos, 5.5, ink);
      canvas.drawRect(
        Rect.fromCenter(center: bPos + const Offset(-11, 2), width: 9.0, height: 9.0),
        Paint()..color = const Color(0xFFA1887F),
      );
      canvas.drawRect(
        Rect.fromCenter(center: bPos + const Offset(-11, 2), width: 9.0, height: 9.0),
        ink,
      );
    }
  }

  void _paintTownWallsAndTowers(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final dom.Vector2 ng = w.northGateForGrid(gridSize);
    final dom.Vector2 sg = w.southGateForGrid(gridSize);
    final dom.Vector2 eg = w.eastGateForGrid(gridSize);
    final dom.Vector2 wg = w.westGateForGrid(gridSize);

    const double wallHalf = 9.0;
    const double gateHalf = 38.0;

    final List<Rect> wallSegments = <Rect>[
      // North wall left & right of North Gate
      Rect.fromLTRB(
        minX - wallHalf,
        minY - wallHalf,
        ng.x - gateHalf,
        minY + wallHalf,
      ),
      Rect.fromLTRB(
        ng.x + gateHalf,
        minY - wallHalf,
        maxX + wallHalf,
        minY + wallHalf,
      ),
      // West wall top & bottom of West Gate
      Rect.fromLTRB(
        minX - wallHalf,
        minY,
        minX + wallHalf,
        wg.y - gateHalf,
      ),
      Rect.fromLTRB(
        minX - wallHalf,
        wg.y + gateHalf,
        minX + wallHalf,
        maxY,
      ),
      // South wall left & right of South Gate
      Rect.fromLTRB(
        minX - wallHalf,
        maxY - wallHalf,
        sg.x - gateHalf,
        maxY + wallHalf,
      ),
      Rect.fromLTRB(
        sg.x + gateHalf,
        maxY - wallHalf,
        maxX + wallHalf,
        maxY + wallHalf,
      ),
      // East wall top & bottom of East Gate
      Rect.fromLTRB(
        maxX - wallHalf,
        minY - wallHalf,
        maxX + wallHalf,
        eg.y - gateHalf,
      ),
      Rect.fromLTRB(
        maxX - wallHalf,
        eg.y + gateHalf,
        maxX + wallHalf,
        maxY + wallHalf,
      ),
    ];

    final Paint shadowPaint = Paint()..color = const Color(0x401E1710);
    final Paint frontFacePaint = Paint()..color = Color(biome.wallFrontHex);
    final Paint topParapetPaint = Paint()..color = Color(biome.wallTopHex);
    final Paint merlonPaint = Paint()..color = Color(biome.wallMerlonHex);
    final Paint inkPaint = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // 1. Cast shadows for all walls toward bottom-right.
    for (final Rect seg in wallSegments) {
      canvas.drawRect(seg.shift(const Offset(7.0, 11.0)), shadowPaint);
    }

    // 2. Vertical 3/4 front masonry faces + top parapet walkways + battlements.
    for (final Rect seg in wallSegments) {
      final bool horizontal = seg.width > seg.height;
      final Rect frontFace = Rect.fromLTWH(
        seg.left,
        seg.bottom - 3.0,
        seg.width,
        11.0,
      );
      if (horizontal) {
        canvas.drawRect(frontFace, frontFacePaint);
        canvas.drawRect(frontFace, inkPaint);
      }

      canvas.drawRect(seg, topParapetPaint);
      canvas.drawRect(seg, inkPaint);

      final Paint mortarPaint = Paint()
        ..color = const Color(0x553B3025)
        ..strokeWidth = 1.1;
      if (horizontal) {
        for (double x = seg.left + 12.0; x < seg.right - 16.0; x += 28.0) {
          canvas.drawLine(
            Offset(x, seg.bottom - 3.0),
            Offset(x, seg.bottom + 8.0),
            mortarPaint,
          );
          final Rect merlon = Rect.fromLTWH(x, seg.top + 2.0, 12.0, 7.0);
          canvas.drawRect(merlon, merlonPaint);
          canvas.drawRect(merlon, inkPaint);
        }
      } else {
        for (double y = seg.top + 12.0; y < seg.bottom - 16.0; y += 28.0) {
          canvas.drawLine(
            Offset(seg.left + 1.0, y),
            Offset(seg.right - 1.0, y),
            mortarPaint,
          );
          final Rect merlon = Rect.fromLTWH(seg.left + 2.0, y, 7.0, 12.0);
          canvas.drawRect(merlon, merlonPaint);
          canvas.drawRect(merlon, inkPaint);
        }
      }
    }

    // 3. Gatehouse stone piers + warm glowing lanterns flanking all 4 Gates.
    _paintGatePiers(
      canvas,
      Offset(ng.x - gateHalf, ng.y),
      Offset(ng.x + gateHalf, ng.y),
    );
    _paintGatePiers(
      canvas,
      Offset(sg.x - gateHalf, sg.y),
      Offset(sg.x + gateHalf, sg.y),
    );
    _paintGatePiers(
      canvas,
      Offset(eg.x, eg.y - gateHalf),
      Offset(eg.x, eg.y + gateHalf),
    );
    _paintGatePiers(
      canvas,
      Offset(wg.x, wg.y - gateHalf),
      Offset(wg.x, wg.y + gateHalf),
    );

    // 4. Four Corner Watchtowers with biome-themed conical roofs.
    for (final Offset corner in <Offset>[
      Offset(minX, minY),
      Offset(maxX, minY),
      Offset(minX, maxY),
      Offset(maxX, maxY),
    ]) {
      _paintCornerTower(canvas, corner, biome);
    }
  }

  void _paintGatePiers(Canvas canvas, Offset a, Offset b) {
    final Paint pierStone = Paint()..color = const Color(0xFF9C948A);
    final Paint lanternGlow = Paint()..color = const Color(0x55FFD54F);
    final Paint lanternCore = Paint()..color = const Color(0xFFFFEA70);
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (final Offset p in <Offset>[a, b]) {
      final Rect pier = Rect.fromCenter(center: p, width: 16.0, height: 18.0);
      canvas.drawRect(pier, pierStone);
      canvas.drawRect(pier, ink);
      canvas.drawCircle(p + const Offset(0, -6.0), 9.0, lanternGlow);
      canvas.drawCircle(p + const Offset(0, -6.0), 3.0, lanternCore);
    }
  }

  void _paintCornerTower(Canvas canvas, Offset center, dom.BiomeTheme biome) {
    // Angled bottom-right cast shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(10.0, 12.0),
        width: 44.0,
        height: 28.0,
      ),
      Paint()..color = const Color(0x451E1710),
    );

    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    // Tower stone cylinder body.
    final RRect body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center + const Offset(0, 4.0), width: 32, height: 30),
      const Radius.circular(8.0),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF8C857D));
    canvas.drawRRect(body, ink);

    // Arrow slit window.
    canvas.drawRect(
      Rect.fromCenter(center: center + const Offset(0, 6.0), width: 4.0, height: 10.0),
      Paint()..color = const Color(0xFF2B231D),
    );

    // Terracotta / biome-themed shingle conical roof.
    final Path roof = Path()
      ..moveTo(center.dx - 21.0, center.dy - 4.0)
      ..lineTo(center.dx, center.dy - 30.0)
      ..lineTo(center.dx + 21.0, center.dy - 4.0)
      ..quadraticBezierTo(center.dx, center.dy + 3.0, center.dx - 21.0, center.dy - 4.0)
      ..close();
    canvas.drawPath(roof, Paint()..color = Color(biome.towerRoofHex));
    canvas.drawPath(roof, ink);

    // Roof highlight facet on top-left slope.
    final Path highlight = Path()
      ..moveTo(center.dx - 15.0, center.dy - 5.0)
      ..lineTo(center.dx, center.dy - 26.0)
      ..lineTo(center.dx - 2.0, center.dy - 4.0)
      ..close();
    canvas.drawPath(highlight, Paint()..color = const Color(0x38FFE0B2));
  }

  void _paintMonsterCamps(Canvas canvas, dom.BiomeTheme biome) {
    // Soft feathered earthen camp clearings without harsh rings.
    final Paint outerDirt = Paint()..color = const Color(0x45856C47);
    final Paint innerDirt = Paint()..color = const Color(0x65A68A5D);
    final Paint pebblePaint = Paint()..color = const Color(0x886E5C45);
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    for (final dom.MonsterCamp camp in engine.camps) {
      final Offset c = Offset(camp.position.x, camp.position.y);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 96.0, height: 76.0),
        outerDirt,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 72.0, height: 56.0),
        innerDirt,
      );
      canvas.drawCircle(c + const Offset(-32, 12), 2.5, pebblePaint);
      canvas.drawCircle(c + const Offset(28, -16), 2.0, pebblePaint);
      canvas.drawCircle(c + const Offset(-18, -22), 2.2, pebblePaint);

      // Archetype camp props.
      if (camp.monsterId == 'forest_slime') {
        // Emerald slime puddle + cute spotted red mushrooms.
        canvas.drawOval(
          Rect.fromCenter(
            center: c + const Offset(-14, 6),
            width: 28,
            height: 16,
          ),
          Paint()..color = const Color(0x994CAF50),
        );
        _paintMushroom(canvas, c + const Offset(20, -14), ink);
        _paintMushroom(canvas, c + const Offset(27, -8), ink);
      } else if (camp.monsterId == 'thorn_goblin') {
        // Campfire embers + small stone ring.
        canvas.drawCircle(
          c,
          9.0,
          Paint()..color = const Color(0xFF5D4037),
        );
        canvas.drawCircle(
          c,
          5.5,
          Paint()..color = const Color(0xFFFF7043),
        );
        canvas.drawCircle(
          c,
          2.8,
          Paint()..color = const Color(0xFFFFEE58),
        );
      } else {
        // Timber Wolf rocky den boulders.
        final Paint rock = Paint()..color = const Color(0xFF7D858D);
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(-20, -14), width: 20, height: 14),
          rock,
        );
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(-20, -14), width: 20, height: 14),
          ink,
        );
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(18, 12), width: 16, height: 11),
          rock,
        );
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(18, 12), width: 16, height: 11),
          ink,
        );
      }

      // Camp name badge neatly below clearing.
      final String lockTag = camp.isUnlocked
          ? ''
          : ' (Unlocks ${camp.requiredCharterStar}★)';
      final String rawName =
          engine.config.monsters[camp.monsterId]?.name ?? 'Wild Camp';
      final String baseName = biome.skinNameFor(camp.monsterId, rawName);
      final String label = '$baseName$lockTag';
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: camp.isUnlocked
                ? const Color(0xEEFFF8E1)
                : const Color(0x99CFD8DC),
            fontSize: 10.0,
            fontWeight: FontWeight.w800,
            shadows: const <Shadow>[
              Shadow(
                color: Color(0xFF000000),
                blurRadius: 3.0,
                offset: Offset(1, 1),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy + 40.0));
    }
  }

  void _paintMushroom(Canvas canvas, Offset pos, Paint ink) {
    canvas.drawRect(
      Rect.fromCenter(center: pos + const Offset(0, 3), width: 4, height: 5),
      Paint()..color = const Color(0xFFFFF8E1),
    );
    final Path cap = Path()
      ..addArc(
        Rect.fromCenter(center: pos, width: 11, height: 10),
        math.pi,
        math.pi,
      )
      ..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFFE53935));
    canvas.drawPath(cap, ink);
    canvas.drawCircle(
      pos + const Offset(-1.5, -2.5),
      1.1,
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  void _paintPerimeterTrees(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
    List<List<Offset>> trailPolylines,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final List<dom.Vector2> gates = w.allGatesForGrid(gridSize);

    final math.Random rng = math.Random(17);
    final List<Offset> placed = <Offset>[];

    for (int i = 0; i < 160; i++) {
      final double x = 56.0 + rng.nextDouble() * (w.width - 112.0);
      final double y = 56.0 + rng.nextDouble() * (w.height - 112.0);
      // Keep well clear of town enclosure + perimeter walls/towers.
      if (x >= minX - 58 &&
          x <= maxX + 58 &&
          y >= minY - 58 &&
          y <= maxY + 58) {
        continue;
      }
      // Keep clear of monster camps & dungeon portals.
      bool blocked = false;
      final dom.Vector2 candidate = dom.Vector2(x, y);
      final Offset candidateOff = Offset(x, y);
      for (final dom.MonsterCamp camp in engine.camps) {
        if (candidate.distanceTo(camp.position) < 96.0) {
          blocked = true;
          break;
        }
      }
      if (!blocked) {
        for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
          if (candidate.distanceTo(portal.position) < 105.0) {
            blocked = true;
            break;
          }
        }
      }
      // Keep clear of all 4 cardinal gate approaches.
      if (!blocked) {
        for (final dom.Vector2 gate in gates) {
          if (candidate.distanceTo(gate) < 95.0) {
            blocked = true;
            break;
          }
        }
      }
      // Keep clear of every wilds trail segment so trees never sit on roads.
      if (!blocked) {
        for (final List<Offset> poly in trailPolylines) {
          for (int s = 0; s < poly.length - 1; s++) {
            if (_distanceToSegment(candidateOff, poly[s], poly[s + 1]) < 44.0) {
              blocked = true;
              break;
            }
          }
          if (blocked) {
            break;
          }
        }
      }
      for (final Offset existing in placed) {
        if ((candidateOff - existing).distance < 56.0) {
          blocked = true;
          break;
        }
      }
      if (blocked) {
        continue;
      }
      placed.add(Offset(x, y));
      final double scale = 0.88 + rng.nextDouble() * 0.34;
      final bool isPine = i % 3 == 0;
      final ui.Image? treeImg = assets.sprite(
        isPine ? 'environment/tree_pine.png' : 'environment/tree_oak.png',
      );
      if (treeImg != null) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + 6.0 * scale, y + 3.0 * scale),
            width: 34.0 * scale,
            height: 14.0 * scale,
          ),
          Paint()..color = const Color(0x3D1A2312),
        );
        final double drawH = 62.0 * scale;
        final double drawW = drawH * (treeImg.width / treeImg.height);
        final Paint treePaint = Paint()..filterQuality = FilterQuality.medium;
        if (biome.treeTintHex != 0) {
          treePaint.colorFilter = ColorFilter.mode(
            Color(biome.treeTintHex),
            BlendMode.srcATop,
          );
        }
        canvas.drawImageRect(
          treeImg,
          Rect.fromLTWH(0, 0, treeImg.width.toDouble(), treeImg.height.toDouble()),
          Rect.fromLTWH(x - drawW / 2, y - drawH + 8.0, drawW, drawH),
          treePaint,
        );
      } else if (isPine) {
        _paintPineTree(canvas, Offset(x, y), scale);
      } else {
        _paintOakTree(canvas, Offset(x, y), scale);
      }
    }
  }

  void _paintOakTree(Canvas canvas, Offset base, double scale) {
    final Paint ink = Paint()
      ..color = const Color(0xFF23321B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Angled bottom-right shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: base + Offset(8.0 * scale, 5.0 * scale),
        width: 34.0 * scale,
        height: 16.0 * scale,
      ),
      Paint()..color = const Color(0x3D1A2312),
    );

    // Trunk.
    final RRect trunk = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: base + Offset(0, -6.0 * scale),
        width: 8.0 * scale,
        height: 15.0 * scale,
      ),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(trunk, Paint()..color = const Color(0xFF795548));
    canvas.drawRRect(trunk, ink);

    // Layered scalloped canopy with top-left sunlit highlight.
    final Offset canopyCenter = base + Offset(0, -20.0 * scale);
    final Paint deepGreen = Paint()..color = const Color(0xFF3E7B3A);
    final Paint midGreen = Paint()..color = const Color(0xFF539B4B);
    final Paint sunGreen = Paint()..color = const Color(0xFF75BA64);

    canvas.drawCircle(
      canopyCenter + Offset(-7.0 * scale, 2.0 * scale),
      11.0 * scale,
      deepGreen,
    );
    canvas.drawCircle(
      canopyCenter + Offset(7.0 * scale, 2.0 * scale),
      11.0 * scale,
      deepGreen,
    );
    canvas.drawCircle(
      canopyCenter + Offset(0, -5.0 * scale),
      13.5 * scale,
      midGreen,
    );
    canvas.drawCircle(
      canopyCenter + Offset(-4.0 * scale, -8.0 * scale),
      8.0 * scale,
      sunGreen,
    );
    canvas.drawCircle(
      canopyCenter + Offset(-7.0 * scale, 2.0 * scale),
      11.0 * scale,
      ink,
    );
    canvas.drawCircle(
      canopyCenter + Offset(7.0 * scale, 2.0 * scale),
      11.0 * scale,
      ink,
    );
    canvas.drawCircle(
      canopyCenter + Offset(0, -5.0 * scale),
      13.5 * scale,
      ink,
    );
  }

  void _paintPineTree(Canvas canvas, Offset base, double scale) {
    final Paint ink = Paint()
      ..color = const Color(0xFF1D2C1C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    canvas.drawOval(
      Rect.fromCenter(
        center: base + Offset(8.0 * scale, 5.0 * scale),
        width: 30.0 * scale,
        height: 14.0 * scale,
      ),
      Paint()..color = const Color(0x3D1A2312),
    );

    final Rect trunk = Rect.fromCenter(
      center: base + Offset(0, -4.0 * scale),
      width: 7.0 * scale,
      height: 12.0 * scale,
    );
    canvas.drawRect(trunk, Paint()..color = const Color(0xFF6D4C41));
    canvas.drawRect(trunk, ink);

    final List<Color> tierColors = <Color>[
      const Color(0xFF2F693A),
      const Color(0xFF3E7F47),
      const Color(0xFF539B56),
    ];
    for (int t = 0; t < 3; t++) {
      final double yBottom = base.dy - (8.0 + t * 9.5) * scale;
      final double yTop = yBottom - 16.0 * scale;
      final double halfW = (16.0 - t * 3.2) * scale;
      final Path cone = Path()
        ..moveTo(base.dx - halfW, yBottom)
        ..lineTo(base.dx, yTop)
        ..lineTo(base.dx + halfW, yBottom)
        ..close();
      canvas.drawPath(cone, Paint()..color = tierColors[t]);
      canvas.drawPath(cone, ink);
    }
  }

  void _syncMonsterComponents() {
    final Set<String> activeIds = engine.monsters
        .where((dom.MonsterEntity m) => m.isAlive)
        .map((dom.MonsterEntity m) => m.id)
        .toSet();

    // Remove slain monster components.
    final List<String> toRemove = _monsterComponents.keys
        .where((String id) => !activeIds.contains(id))
        .toList();
    for (final String id in toRemove) {
      _monsterComponents.remove(id)?.removeFromParent();
    }

    // Add newly spawned monster components.
    for (final dom.MonsterEntity monster in engine.monsters) {
      if (!monster.isAlive || _monsterComponents.containsKey(monster.id)) {
        continue;
      }
      final MonsterComponent comp = MonsterComponent(
        monster: monster,
        assets: assets,
        onTapMonster: viewModel.selectMonster,
        isSelectedCallback: (String id) =>
            viewModel.selectionType == SelectionType.monster &&
            viewModel.selectedId == id,
      );
      _monsterComponents[monster.id] = comp;
      add(comp);
    }
  }
}

/// Highlights curated scenic building plots during construction or Layout
/// Rearrange Mode, complete with translucent building sprite previews.
class _TownPlotOverlayComponent extends PositionComponent {
  _TownPlotOverlayComponent({
    required this.engine,
    required this.viewModel,
    required this.assets,
  }) : super(priority: 22);

  final dom.SimulationEngine engine;
  final TownViewModel viewModel;
  final GameAssetRegistry assets;

  double _pulseTime = 0.0;
  final Paint _validFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _validBorderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;
  final Paint _ghostSpritePaint = Paint()
    ..filterQuality = FilterQuality.medium
    ..color = const Color(0x99FFFFFF);
  final Paint _pillBgPaint = Paint()..color = const Color(0xDD263238);
  final TextPainter _labelPainter = TextPainter(textDirection: TextDirection.ltr);

  @override
  void update(double dt) {
    super.update(dt);
    _pulseTime += dt;
  }

  @override
  void render(Canvas canvas) {
    final bool showRearrange =
        viewModel.isRearrangeMode && viewModel.movingBuildingId != null;
    final String? bpId = viewModel.pendingBuildBlueprintId;
    if (!showRearrange && bpId == null) {
      return;
    }

    final List<dom.TownPlot> plots;
    final String previewSpriteKey;
    if (showRearrange) {
      final String movingId = viewModel.movingBuildingId!;
      plots = engine.availablePlotsForBuildingMove(movingId);
      previewSpriteKey = 'buildings/$movingId.png';
    } else {
      plots = engine.availablePlotsForBlueprint(bpId!);
      previewSpriteKey = 'buildings/$bpId.png';
    }

    final double pulse = 0.55 + 0.45 * math.sin(_pulseTime * 4.2);
    _validFillPaint.color = const Color(0xFF66BB6A).withValues(alpha: 0.20 + 0.14 * pulse);
    _validBorderPaint.color = const Color(0xFFFFE082).withValues(alpha: 0.72 + 0.28 * pulse);

    final dom.Vector2 c = engine.config.world.townCenter;
    final ui.Image? ghostImg = assets.sprite(previewSpriteKey);

    for (final dom.TownPlot plot in plots) {
      final dom.Vector2 pos = plot.worldPosition(c.x, c.y);
      final Rect rect = Rect.fromCenter(
        center: Offset(pos.x, pos.y),
        width: plot.padWidth,
        height: plot.padHeight,
      );
      final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10.0));
      canvas.drawRRect(rrect, _validFillPaint);
      canvas.drawRRect(rrect, _validBorderPaint);

      // Corner bracket accents for clear visual affordance.
      const double bLen = 10.0;
      canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(bLen, 0), _validBorderPaint);
      canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(0, bLen), _validBorderPaint);
      canvas.drawLine(rect.topRight, rect.topRight + const Offset(-bLen, 0), _validBorderPaint);
      canvas.drawLine(rect.topRight, rect.topRight + const Offset(0, bLen), _validBorderPaint);
      canvas.drawLine(rect.bottomLeft, rect.bottomLeft + const Offset(bLen, 0), _validBorderPaint);
      canvas.drawLine(rect.bottomLeft, rect.bottomLeft + const Offset(0, -bLen), _validBorderPaint);
      canvas.drawLine(rect.bottomRight, rect.bottomRight + const Offset(-bLen, 0), _validBorderPaint);
      canvas.drawLine(rect.bottomRight, rect.bottomRight + const Offset(0, -bLen), _validBorderPaint);

      if (ghostImg != null) {
        final double aspect = ghostImg.width / ghostImg.height;
        double drawW = plot.padWidth - 10.0;
        double drawH = drawW / aspect;
        if (drawH > plot.padHeight - 8.0) {
          drawH = plot.padHeight - 8.0;
          drawW = drawH * aspect;
        }
        canvas.drawImageRect(
          ghostImg,
          Rect.fromLTWH(0, 0, ghostImg.width.toDouble(), ghostImg.height.toDouble()),
          Rect.fromCenter(
            center: Offset(pos.x, pos.y - 4.0),
            width: drawW,
            height: drawH,
          ),
          _ghostSpritePaint,
        );
      }

      // District name pill above the plot.
      _labelPainter
        ..text = TextSpan(
          text: plot.districtName,
          style: const TextStyle(
            color: Color(0xFFFFF8E1),
            fontSize: 9.0,
            fontWeight: FontWeight.w800,
          ),
        )
        ..layout();
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(pos.x, rect.top - 9.0),
          width: _labelPainter.width + 10.0,
          height: 14.0,
        ),
        const Radius.circular(6.0),
      );
      canvas.drawRRect(pill, _pillBgPaint);
      _labelPainter.paint(
        canvas,
        Offset(pos.x - _labelPainter.width / 2.0, rect.top - 14.0),
      );
    }
  }
}

/// Renders overhead timber gatehouse beams above all 4 cardinal gates so
/// heroes visibly pass underneath the archways.
class _GateArchOverlayComponent extends PositionComponent {
  _GateArchOverlayComponent({required this.engine}) : super(priority: 62);

  final dom.SimulationEngine engine;

  final Paint _beamPaint = Paint()..color = const Color(0xFF6D4C41);
  final Paint _roofPaint = Paint()..color = const Color(0xFFC85436);
  final Paint _inkPaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;

  @override
  void render(Canvas canvas) {
    final dom.WorldConfig w = engine.config.world;
    final int grid = engine.activeTownGridSize;
    final dom.Vector2 northGate = w.northGateForGrid(grid);
    final dom.Vector2 southGate = w.southGateForGrid(grid);
    final dom.Vector2 eastGate = w.eastGateForGrid(grid);
    final dom.Vector2 westGate = w.westGateForGrid(grid);

    // North & South Gate overhead timber arches.
    final Rect northBeam = Rect.fromCenter(
      center: Offset(northGate.x, northGate.y - 14.0),
      width: 78.0,
      height: 11.0,
    );
    canvas.drawRect(northBeam, _roofPaint);
    canvas.drawRect(northBeam, _inkPaint);

    final Rect southBeam = Rect.fromCenter(
      center: Offset(southGate.x, southGate.y - 14.0),
      width: 78.0,
      height: 11.0,
    );
    canvas.drawRect(southBeam, _roofPaint);
    canvas.drawRect(southBeam, _inkPaint);

    // West & East Gate overhead timber arches.
    final Rect westBeam = Rect.fromCenter(
      center: Offset(westGate.x, westGate.y - 14.0),
      width: 14.0,
      height: 76.0,
    );
    canvas.drawRect(westBeam, _beamPaint);
    canvas.drawRect(westBeam, _inkPaint);

    final Rect eastBeam = Rect.fromCenter(
      center: Offset(eastGate.x, eastGate.y - 14.0),
      width: 14.0,
      height: 76.0,
    );
    canvas.drawRect(eastBeam, _beamPaint);
    canvas.drawRect(eastBeam, _inkPaint);
  }
}

/// Interactive central Plaza Well component opening the Town Charter sheet
/// when tapped, with hover/selection/readiness visual highlights.
class _PlazaWellComponent extends PositionComponent
    with TapCallbacks, HoverCallbacks {
  _PlazaWellComponent({
    required dom.Vector2 center,
    required this.viewModel,
    required this.assets,
  }) : super(
          position: Vector2(center.x, center.y),
          size: Vector2(72.0, 72.0),
          anchor: Anchor.center,
          priority: 30 + (center.y * 0.02).round(),
        ) {
    _labelPainter = TextPainter(
      text: const TextSpan(
        text: 'Town Charter',
        style: TextStyle(
          color: Color(0xFFFFF8E1),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          shadows: <Shadow>[
            Shadow(
              color: Color(0xFF000000),
              blurRadius: 3.0,
              offset: Offset(1, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  final TownViewModel viewModel;
  final GameAssetRegistry assets;
  bool _isHovered = false;
  late final TextPainter _labelPainter;
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;

  final Paint _shadowPaint = Paint()..color = const Color(0x441B140E);
  final Paint _stonePaint = Paint()..color = const Color(0xFF9E9890);
  final Paint _waterPaint = Paint()..color = const Color(0xFF4FC3F7);
  final Paint _woodPaint = Paint()..color = const Color(0xFF795548);
  final Paint _roofPaint = Paint()..color = const Color(0xFFD85A3A);
  final Paint _inkPaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _selectionPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4;
  final Paint _hoverPaint = Paint()
    ..color = const Color(0xAAFFE082)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final Paint _readyPaint = Paint()
    ..color = const Color(0x88FFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _pillBgPaint = Paint()..color = const Color(0xDD263238);

  @override
  void onHoverEnter() {
    _isHovered = true;
  }

  @override
  void onHoverExit() {
    _isHovered = false;
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    viewModel.openCharterSheet();
  }

  @override
  void render(Canvas canvas) {
    final Offset center = Offset(size.x / 2, size.y / 2);
    final bool selected = viewModel.selectionType == SelectionType.charter;

    if (selected || _isHovered || viewModel.canPromoteCharter) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center + const Offset(0, 4.0),
          width: 44.0,
          height: 28.0,
        ),
        selected
            ? _selectionPaint
            : (_isHovered ? _hoverPaint : _readyPaint),
      );
    }

    // Bottom-right cast shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(6.0, 10.0),
        width: 48.0,
        height: 28.0,
      ),
      _shadowPaint,
    );

    final ui.Image? wellImg = assets.sprite('environment/plaza_well.png');
    if (wellImg != null) {
      final double aspect = wellImg.width / wellImg.height;
      double drawW = 64.0;
      double drawH = drawW / aspect;
      if (drawH > 68.0) {
        drawH = 68.0;
        drawW = drawH * aspect;
      }
      canvas.drawImageRect(
        wellImg,
        Rect.fromLTWH(0, 0, wellImg.width.toDouble(), wellImg.height.toDouble()),
        Rect.fromCenter(
          center: center + const Offset(0, -4.0),
          width: drawW,
          height: drawH,
        ),
        _spritePaint,
      );
    } else {
      // Stone well rim & cool blue water fallback.
      canvas.drawOval(
        Rect.fromCenter(
          center: center + const Offset(0, 4.0),
          width: 34.0,
          height: 22.0,
        ),
        _stonePaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: center + const Offset(0, 4.0),
          width: 34.0,
          height: 22.0,
        ),
        _inkPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: center + const Offset(0, 2.0),
          width: 24.0,
          height: 14.0,
        ),
        _waterPaint,
      );

      // Wooden support posts & terracotta rooflet.
      canvas.drawRect(
        Rect.fromLTWH(center.dx - 13.0, center.dy - 14.0, 3.5, 16.0),
        _woodPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 9.5, center.dy - 14.0, 3.5, 16.0),
        _woodPaint,
      );
      final Path roof = Path()
        ..moveTo(center.dx - 18.0, center.dy - 11.0)
        ..lineTo(center.dx, center.dy - 26.0)
        ..lineTo(center.dx + 18.0, center.dy - 11.0)
        ..close();
      canvas.drawPath(roof, _roofPaint);
      canvas.drawPath(roof, _inkPaint);
    }

    if (_isHovered || selected) {
      final double pillW = _labelPainter.width + 12.0;
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.x / 2, 0.0),
          width: pillW,
          height: 17.0,
        ),
        const Radius.circular(7.0),
      );
      canvas.drawRRect(pill, _pillBgPaint);
      _labelPainter.paint(
        canvas,
        Offset(size.x / 2 - _labelPainter.width / 2, -6.5),
      );
    }
  }
}
