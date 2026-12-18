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

    // Grid overlay visible during Rearrange or tap-to-place construction mode.
    await add(_TownGridOverlayComponent(engine: engine, viewModel: viewModel));

    // Overhead timber gatehouse arches so heroes walk underneath them.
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
    _paintMeadowTerrain(canvas, w, gridSize, biome);
    _paintCurvedWildsTrails(canvas, w, gridSize, biome);
    _paintTownCourtyard(canvas, w, gridSize, biome);
    _paintMonsterCamps(canvas, biome);
    _paintTownWallsAndTowers(canvas, w, gridSize, biome);
    _paintPerimeterTrees(canvas, w, gridSize, biome);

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

  void _paintCurvedWildsTrails(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
  ) {
    final dom.Vector2 sg = w.southGateForGrid(gridSize);
    final dom.Vector2 eg = w.eastGateForGrid(gridSize);
    final Offset southGate = Offset(sg.x, sg.y);
    final Offset eastGate = Offset(eg.x, eg.y);

    final Path trails = Path();
    void addTrail(Offset target, double bendSign) {
      final bool closerSouth =
          (target - southGate).distance <= (target - eastGate).distance;
      final Offset start = closerSouth ? southGate : eastGate;
      final Offset mid = Offset(
        (start.dx + target.dx) * 0.5 +
            (closerSouth ? -36.0 * bendSign : 36.0 * bendSign),
        (start.dy + target.dy) * 0.5 +
            (closerSouth ? 28.0 * bendSign : -28.0 * bendSign),
      );
      trails
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, target.dx, target.dy);
    }

    int idx = 0;
    for (final dom.MonsterCamp camp in engine.camps) {
      if (!camp.isUnlocked) {
        continue;
      }
      addTrail(
        Offset(camp.position.x, camp.position.y),
        idx.isEven ? 1.0 : -1.0,
      );
      idx++;
    }
    for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
      if (!portal.isUnlocked) {
        continue;
      }
      addTrail(
        Offset(portal.position.x, portal.position.y),
        idx.isEven ? 0.8 : -0.8,
      );
      idx++;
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
    final dom.Vector2 sg = w.southGateForGrid(gridSize);
    final dom.Vector2 eg = w.eastGateForGrid(gridSize);

    final Rect townRect = Rect.fromLTRB(minX, minY, maxX, maxY);

    // Warm mortar base inside town enclosure.
    canvas.drawRect(townRect, Paint()..color = Color(biome.courtyardMortarHex));

    // Hand-laid cobblestone pavers across the courtyard.
    final math.Random rng = math.Random(73);
    final List<Color> stoneTones = biome.stoneTonesHex
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint paverFill = Paint();
    final Paint paverStroke = Paint()
      ..color = const Color(0x446E5D47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double y = minY + 14.0; y < maxY - 12.0; y += 22.0) {
      final double rowShift = ((y ~/ 22).isEven ? 0.0 : 11.0);
      for (double x = minX + 14.0 + rowShift; x < maxX - 16.0; x += 24.0) {
        final double jx = (rng.nextDouble() - 0.5) * 4.0;
        final double jy = (rng.nextDouble() - 0.5) * 3.0;
        final double pw = 14.0 + rng.nextDouble() * 5.0;
        final double ph = 11.0 + rng.nextDouble() * 4.0;
        final RRect stone = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x + jx, y + jy), width: pw, height: ph),
          const Radius.circular(3.5),
        );
        paverFill.color = stoneTones[rng.nextInt(stoneTones.length)];
        canvas.drawRRect(stone, paverFill);
        canvas.drawRRect(stone, paverStroke);
      }
    }

    // Worn stone walkways linking central plaza to buildings & gates.
    final Offset center = Offset(w.townCenter.x, w.townCenter.y);
    final Path walkways = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(sg.x, sg.y)
      ..moveTo(center.dx, center.dy)
      ..lineTo(eg.x, eg.y);
    for (final dom.BuildingState b in engine.buildings.values) {
      walkways
        ..moveTo(center.dx, center.dy)
        ..lineTo(b.position.x, b.position.y + 18.0);
    }
    canvas.drawPath(
      walkways,
      Paint()
        ..color = const Color(0x55E5D8BC)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 26.0,
    );

    // Central radial cobblestone plaza ring & warm stone curb.
    canvas.drawCircle(center, 64.0, Paint()..color = const Color(0x559E8E72));
    canvas.drawCircle(center, 56.0, Paint()..color = const Color(0xFFCCBFA3));
    for (int ring = 0; ring < 2; ring++) {
      final double r = ring == 0 ? 45.0 : 31.0;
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
      56.0,
      Paint()
        ..color = const Color(0xFF7B6B53)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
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
    final dom.Vector2 sg = w.southGateForGrid(gridSize);
    final dom.Vector2 eg = w.eastGateForGrid(gridSize);

    const double wallHalf = 9.0;
    const double gateHalf = 38.0;

    final List<Rect> wallSegments = <Rect>[
      // North wall
      Rect.fromLTRB(
        minX - wallHalf,
        minY - wallHalf,
        maxX + wallHalf,
        minY + wallHalf,
      ),
      // West wall
      Rect.fromLTRB(
        minX - wallHalf,
        minY,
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

    // 3. Gatehouse stone piers + warm glowing lanterns flanking South & East Gates.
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
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final dom.Vector2 sg = w.southGateForGrid(gridSize);
    final dom.Vector2 eg = w.eastGateForGrid(gridSize);

    final math.Random rng = math.Random(17);
    final List<Offset> placed = <Offset>[];

    for (int i = 0; i < 140; i++) {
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
      for (final dom.MonsterCamp camp in engine.camps) {
        if (candidate.distanceTo(camp.position) < 96.0) {
          blocked = true;
          break;
        }
      }
      for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
        if (candidate.distanceTo(portal.position) < 105.0) {
          blocked = true;
          break;
        }
      }
      // Keep clear of South & East gate approaches and other trees.
      if (candidate.distanceTo(sg) < 90.0 ||
          candidate.distanceTo(eg) < 90.0) {
        blocked = true;
      }
      for (final Offset existing in placed) {
        if ((Offset(x, y) - existing).distance < 56.0) {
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

/// Renders the subtle 64px tile grid overlay inside town walls during Layout
/// Rearrange Mode or tap-to-place building construction.
class _TownGridOverlayComponent extends PositionComponent {
  _TownGridOverlayComponent({
    required this.engine,
    required this.viewModel,
  }) : super(priority: 22);

  final dom.SimulationEngine engine;
  final TownViewModel viewModel;

  final Paint _linePaint = Paint()
    ..color = const Color(0x66FFF8E1)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final Paint _validTilePaint = Paint()
    ..color = const Color(0x3366BB6A)
    ..style = PaintingStyle.fill;

  @override
  void render(Canvas canvas) {
    final bool showRearrange =
        viewModel.isRearrangeMode && viewModel.movingBuildingId != null;
    final String? bpId = viewModel.pendingBuildBlueprintId;
    if (!showRearrange && bpId == null) {
      if (viewModel.isRearrangeMode) {
        _drawGridLines(canvas);
      }
      return;
    }

    _drawGridLines(canvas);

    int fpW = 1;
    int fpH = 1;
    String? ignoreId;
    if (showRearrange) {
      ignoreId = viewModel.movingBuildingId;
      final dom.BuildingState? b = engine.buildings[ignoreId];
      if (b != null) {
        fpW = b.footprintWidthTiles;
        fpH = b.footprintHeightTiles;
      }
    } else if (bpId != null) {
      for (final dom.BuildingBlueprintConfig bp
          in engine.config.buildableCatalog) {
        if (bp.id == bpId) {
          fpW = bp.footprintWidthTiles;
          fpH = bp.footprintHeightTiles;
          break;
        }
      }
    }

    final dom.WorldConfig w = engine.config.world;
    final int gridSize = engine.activeTownGridSize;
    final double minX = w.minXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);

    for (int gy = 0; gy <= gridSize - fpH; gy++) {
      for (int gx = 0; gx <= gridSize - fpW; gx++) {
        if (engine.canPlaceFootprint(
          gridX: gx,
          gridY: gy,
          widthTiles: fpW,
          heightTiles: fpH,
          ignoreBuildingId: ignoreId,
        )) {
          canvas.drawRect(
            Rect.fromLTWH(
              minX + gx * w.tileSize + 3.0,
              minY + gy * w.tileSize + 3.0,
              w.tileSize - 6.0,
              w.tileSize - 6.0,
            ),
            _validTilePaint,
          );
        }
      }
    }
  }

  void _drawGridLines(Canvas canvas) {
    final dom.WorldConfig w = engine.config.world;
    final int gridSize = engine.activeTownGridSize;
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);

    for (int i = 0; i <= gridSize; i++) {
      final double x = minX + i * w.tileSize;
      final double y = minY + i * w.tileSize;
      canvas.drawLine(Offset(x, minY), Offset(x, maxY), _linePaint);
      canvas.drawLine(Offset(minX, y), Offset(maxX, y), _linePaint);
    }
  }
}

/// Renders overhead timber gatehouse beams above South and East Gates so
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
    final dom.Vector2 southGate = w.southGateForGrid(grid);
    final dom.Vector2 eastGate = w.eastGateForGrid(grid);

    // South Gate overhead timber arch.
    final Offset sg = Offset(southGate.x, southGate.y);
    final Rect southBeam = Rect.fromCenter(
      center: sg + const Offset(0, -14.0),
      width: 78.0,
      height: 11.0,
    );
    canvas.drawRect(southBeam, _roofPaint);
    canvas.drawRect(southBeam, _inkPaint);

    // East Gate overhead timber arch.
    final Offset eg = Offset(eastGate.x, eastGate.y);
    final Rect eastBeam = Rect.fromCenter(
      center: eg + const Offset(0, -14.0),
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
