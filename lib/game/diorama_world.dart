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
  final Set<String> _scratchActiveIds = <String>{};
  final List<String> _scratchRemoveIds = <String>[];
  ui.Picture? _worldPicture;
  int _bakedLayoutVersion = -1;
  int _syncedWorldGeneration = 0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _vfx = VfxFactory(this);

    _syncBuildingComponents();
    _syncDungeonPortalComponents();
    _syncHeroComponents();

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

    // Add Traveling Curio Wagon parked beside the Plaza whenever visiting.
    await add(
      _CurioWagonComponent(
        engine: engine,
        viewModel: viewModel,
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
    if (events.isNotEmpty) {
      _vfx.emitForEvents(events);
      if (audioService != null) {
        for (final dom.SimulationEvent ev in events) {
          audioService!.playEvent(ev);
        }
      }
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

  void _syncDungeonPortalComponents() {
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
      add(comp);
    }
  }

  void _syncBuildingComponents() {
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
      add(comp);
    }
  }

  void _syncHeroComponents() {
    _scratchActiveIds.clear();
    for (final dom.HeroEntity hero in engine.heroes) {
      _scratchActiveIds.add(hero.id);
    }
    _scratchRemoveIds.clear();
    for (final String id in _heroComponents.keys) {
      if (!_scratchActiveIds.contains(id)) {
        _scratchRemoveIds.add(id);
      }
    }
    for (final String id in _scratchRemoveIds) {
      _heroComponents.remove(id)?.removeFromParent();
    }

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
      add(comp);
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
    final dom.WorldConfig w = engine.config.world;
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(
      recorder,
      Rect.fromLTWH(-200, -200, w.width + 400, w.height + 400),
    );
    final int gridSize = engine.activeTownGridSize;

    final dom.BiomeTheme biome = engine.currentBiome;
    final List<dom.ScenicTrail> trails = _buildScenicTrails(w, gridSize);
    final List<List<Offset>> trailPolylines = <List<Offset>>[
      for (final dom.ScenicTrail t in trails)
        <Offset>[for (final dom.Vector2 p in t.points) Offset(p.x, p.y)],
    ];

    _paintMeadowTerrain(canvas, w, gridSize, biome);
    final _WaterwayLayout waterways = _paintWaterways(canvas, w, gridSize, biome);
    _paintWindingWildsTrails(canvas, w, gridSize, biome, trails);
    _paintTrailBridges(canvas, biome, trailPolylines, waterways.creekSamples);
    _paintTownCourtyard(canvas, w, gridSize, biome);
    _paintMonsterCamps(canvas, biome);
    _paintTownWallsAndTowers(canvas, w, gridSize, biome);
    _paintOuterWallOutskirts(canvas, w, gridSize, biome);
    _paintPerimeterGrovesAndProps(
      canvas,
      w,
      gridSize,
      biome,
      trailPolylines,
      waterways,
    );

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

    // Soft feathered multi-layer sunlit clearings and shaded groves.
    final math.Random rng = math.Random(29);
    final Color sunlitBase = Color(biome.sunlitClearingHex);
    final Color shadeBase = Color(biome.shadeGroveHex);
    final Paint sunlitOuter = Paint()
      ..color = sunlitBase.withValues(alpha: sunlitBase.a * 0.48);
    final Paint sunlitInner = Paint()..color = sunlitBase;
    final Paint shadeOuter = Paint()
      ..color = shadeBase.withValues(alpha: shadeBase.a * 0.50);
    final Paint shadeInner = Paint()..color = shadeBase;
    for (int i = 0; i < 30; i++) {
      final Offset c = Offset(
        80.0 + rng.nextDouble() * (w.width - 160.0),
        80.0 + rng.nextDouble() * (w.height - 160.0),
      );
      final double r = 95.0 + rng.nextDouble() * 145.0;
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.65, height: r * 1.18),
        i.isEven ? sunlitOuter : shadeOuter,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.12, height: r * 0.78),
        i.isEven ? sunlitInner : shadeInner,
      );
    }

    // Seeded grass tuft blades outside the walled town (varied 2- and 3-blade heights).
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

    for (int i = 0; i < 460; i++) {
      final double x = 24.0 + rng.nextDouble() * (w.width - 48.0);
      final double y = 24.0 + rng.nextDouble() * (w.height - 48.0);
      if (x >= minX - 18 &&
          x <= maxX + 18 &&
          y >= minY - 18 &&
          y <= maxY + 18) {
        continue;
      }
      final Paint p = i % 3 == 0 ? brightTuftPaint : tuftPaint;
      final double hScale = 0.8 + rng.nextDouble() * 0.55;
      canvas.drawLine(Offset(x, y), Offset(x - 3.5, y - 5.5 * hScale), p);
      canvas.drawLine(Offset(x, y), Offset(x + 3.8, y - 5.0 * hScale), p);
      if (i % 2 == 0) {
        canvas.drawLine(Offset(x, y), Offset(x + 0.5, y - 7.2 * hScale), p);
      }
    }

    // Clustered wildflower meadow drifts instead of isolated 3-dot flecks.
    final List<Color> petalColors = biome.flowerHexes
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint petalPaint = Paint();
    final Paint leafPaint = Paint()
      ..color = Color(biome.tuftDarkHex).withValues(alpha: 0.72);
    final Paint centerPaint = Paint()..color = Color(biome.ambientAccentHex);
    for (int patch = 0; patch < 34; patch++) {
      final double px = 90.0 + rng.nextDouble() * (w.width - 180.0);
      final double py = 90.0 + rng.nextDouble() * (w.height - 180.0);
      if (px >= minX - 64 &&
          px <= maxX + 64 &&
          py >= minY - 64 &&
          py <= maxY + 64) {
        continue;
      }
      final int flowerCount = 6 + rng.nextInt(7);
      final int baseColorIdx = rng.nextInt(petalColors.length);
      for (int f = 0; f < flowerCount; f++) {
        final double angle = rng.nextDouble() * math.pi * 2.0;
        final double dist = 4.0 + rng.nextDouble() * 34.0;
        final double fx = px + math.cos(angle) * dist * 1.25;
        final double fy = py + math.sin(angle) * dist * 0.85;
        final double pr = 1.5 + rng.nextDouble() * 1.6;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(fx + 1.2, fy + 2.2), width: 4.0, height: 2.2),
          leafPaint,
        );
        petalPaint.color = petalColors[(baseColorIdx + (f % 2)) % petalColors.length];
        canvas.drawCircle(Offset(fx, fy), pr, petalPaint);
        if (pr >= 2.2) {
          canvas.drawCircle(Offset(fx, fy), pr * 0.42, centerPaint);
        }
      }
    }
  }

  _WaterwayPalette _paletteForBiome(dom.BiomeTheme biome) {
    return switch (biome.id) {
      dom.BiomeId.sunlitMeadow => const _WaterwayPalette(
          bank: Color(0xFFB5A078),
          bankEdge: Color(0xFF7D6B4A),
          waterDeep: Color(0xFF4A9EC4),
          waterMid: Color(0xFF6ABAE0),
          shimmer: Color(0x88E3F6FF),
          padFill: Color(0xFF4B9444),
          padBloom: Color(0xFFFFD6E0),
          reed: Color(0xFF3F6F36),
          isLava: false,
        ),
      dom.BiomeId.autumnHighlands => const _WaterwayPalette(
          bank: Color(0xFFA87D51),
          bankEdge: Color(0xFF6E4E31),
          waterDeep: Color(0xFF4C7F9C),
          waterMid: Color(0xFF6B9FBD),
          shimmer: Color(0x80E0F2F7),
          padFill: Color(0xFFE09F3E),
          padBloom: Color(0xFFFFCC80),
          reed: Color(0xFF8C5B2B),
          isLava: false,
        ),
      dom.BiomeId.whisperingMire => const _WaterwayPalette(
          bank: Color(0xFF5C6B5A),
          bankEdge: Color(0xFF354539),
          waterDeep: Color(0xFF28595B),
          waterMid: Color(0xFF3C7E7B),
          shimmer: Color(0x8864FFDA),
          padFill: Color(0xFF2E6F52),
          padBloom: Color(0xFF80FFE8),
          reed: Color(0xFF2B4E3F),
          isLava: false,
        ),
      dom.BiomeId.frostpeakPass => const _WaterwayPalette(
          bank: Color(0xFFDCEBF4),
          bankEdge: Color(0xFF9EB5C4),
          waterDeep: Color(0xFF9CC8E0),
          waterMid: Color(0xFFCEE8F5),
          shimmer: Color(0xCCFFFFFF),
          padFill: Color(0xFFB3DCF0),
          padBloom: Color(0xFFFFFFFF),
          reed: Color(0xFF6E8FA3),
          isLava: false,
        ),
      dom.BiomeId.cinderWastes => const _WaterwayPalette(
          bank: Color(0xFF3B2E2B),
          bankEdge: Color(0xFF1F1614),
          waterDeep: Color(0xFFD84315),
          waterMid: Color(0xFFFF8F00),
          shimmer: Color(0xCCFFEE58),
          padFill: Color(0xFF4A3B38),
          padBloom: Color(0xFFFF6E40),
          reed: Color(0xFF5D4037),
          isLava: true,
        ),
    };
  }

  _WaterwayLayout _paintWaterways(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final _WaterwayPalette pal = _paletteForBiome(biome);

    // 1. Meandering biome-themed creek running across the southern meadow.
    final double baseY = math.min(
      w.height - 260.0,
      math.max(2075.0, maxY + 135.0),
    );
    final List<Offset> controls = <Offset>[
      Offset(-20.0, baseY - 12.0),
      Offset(560.0, baseY + 52.0),
      Offset(1080.0, baseY - 46.0),
      Offset(1580.0, baseY + 34.0),
      Offset(1980.0, baseY - 38.0),
      Offset(2500.0, baseY + 48.0),
      Offset(w.width + 20.0, baseY - 10.0),
    ];

    final List<Offset> creekSamples = <Offset>[];
    final Path creekPath = Path()..moveTo(controls.first.dx, controls.first.dy);
    for (int i = 0; i < controls.length - 1; i++) {
      final Offset p0 = i == 0 ? controls[i] : controls[i - 1];
      final Offset p1 = controls[i];
      final Offset p2 = controls[i + 1];
      final Offset p3 = i + 2 < controls.length ? controls[i + 2] : controls[i + 1];
      const int segSteps = 18;
      for (int s = 1; s <= segSteps; s++) {
        final double t = s / segSteps;
        final Offset pt = _catmullRom(p0, p1, p2, p3, t);
        creekPath.lineTo(pt.dx, pt.dy);
        creekSamples.add(pt);
      }
    }

    canvas.drawPath(
      creekPath,
      Paint()
        ..color = pal.bankEdge.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 60.0,
    );
    canvas.drawPath(
      creekPath,
      Paint()
        ..color = pal.bank
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 52.0,
    );
    canvas.drawPath(
      creekPath,
      Paint()
        ..color = pal.waterDeep
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 38.0,
    );
    canvas.drawPath(
      creekPath,
      Paint()
        ..color = pal.waterMid
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 24.0,
    );

    // Subtle shimmer streaks, lily pads / floating leaves & shore reeds.
    final Paint shimmerPaint = Paint()
      ..color = pal.shimmer
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final Paint padPaint = Paint()..color = pal.padFill;
    final Paint bloomPaint = Paint()..color = pal.padBloom;
    final Paint reedPaint = Paint()
      ..color = pal.reed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final math.Random rng = math.Random(401);
    for (int i = 2; i < creekSamples.length - 2; i += 3) {
      final Offset p = creekSamples[i];
      final Offset next = creekSamples[i + 1];
      final Offset d = next - p;
      final double len = d.distance;
      if (len < 0.1) {
        continue;
      }
      final Offset u = Offset(d.dx / len, d.dy / len);
      final Offset n = Offset(-u.dy, u.dx);
      final double lat = (rng.nextDouble() - 0.5) * 14.0;
      final Offset sStart = p + n * lat;
      canvas.drawLine(sStart, sStart + u * (10.0 + rng.nextDouble() * 14.0), shimmerPaint);

      if (i % 9 == 0) {
        final Offset padPos = p + n * ((rng.nextDouble() - 0.5) * 16.0);
        canvas.drawCircle(padPos, pal.isLava ? 4.2 : 5.5, padPaint);
        if (!pal.isLava && rng.nextDouble() < 0.45) {
          canvas.drawCircle(padPos + const Offset(1.0, -1.0), 1.9, bloomPaint);
        }
      }
      if (i % 6 == 0) {
        final double side = i.isEven ? 1.0 : -1.0;
        final Offset bankPos = p + n * (side * 27.0);
        canvas.drawLine(bankPos, bankPos + const Offset(-2.5, -8.5), reedPaint);
        canvas.drawLine(bankPos, bankPos + const Offset(2.0, -10.0), reedPaint);
      }
    }

    // 2. NE Scenic Meadow Pond (shown when town walls stay well clear of it).
    Offset? pondCenter = const Offset(2060.0, 1110.0);
    const double pondRadiusX = 92.0;
    const double pondRadiusY = 58.0;
    final bool overlapsTown =
        pondCenter.dx + pondRadiusX + 110.0 > minX &&
            pondCenter.dx - pondRadiusX - 110.0 < maxX &&
            pondCenter.dy + pondRadiusY + 110.0 > minY &&
            pondCenter.dy - pondRadiusY - 110.0 < maxY;
    if (overlapsTown) {
      pondCenter = null;
    } else {
      final Rect outerBank = Rect.fromCenter(
        center: pondCenter,
        width: pondRadiusX * 2.0 + 22.0,
        height: pondRadiusY * 2.0 + 18.0,
      );
      canvas.drawOval(outerBank.inflate(6.0), Paint()..color = pal.bankEdge.withValues(alpha: 0.4));
      canvas.drawOval(outerBank, Paint()..color = pal.bank);
      canvas.drawOval(
        Rect.fromCenter(
          center: pondCenter,
          width: pondRadiusX * 2.0,
          height: pondRadiusY * 2.0,
        ),
        Paint()..color = pal.waterDeep,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: pondCenter + const Offset(-6.0, -4.0),
          width: pondRadiusX * 1.62,
          height: pondRadiusY * 1.56,
        ),
        Paint()..color = pal.waterMid,
      );
      // Soft shoreline lily pads, lotus dots & shimmer glints.
      canvas.drawLine(
        pondCenter + const Offset(-38.0, -14.0),
        pondCenter + const Offset(-10.0, -14.0),
        shimmerPaint,
      );
      canvas.drawLine(
        pondCenter + const Offset(10.0, 14.0),
        pondCenter + const Offset(36.0, 14.0),
        shimmerPaint,
      );
      for (final Offset lp in const <Offset>[
        Offset(-34.0, 14.0),
        Offset(-22.0, 22.0),
        Offset(32.0, -14.0),
      ]) {
        canvas.drawCircle(pondCenter + lp, pal.isLava ? 5.0 : 7.0, padPaint);
        if (!pal.isLava) {
          canvas.drawCircle(pondCenter + lp + const Offset(1.0, -1.5), 2.2, bloomPaint);
        }
      }
      // Subtle reed tufts around the pond rim.
      for (final Offset rp in const <Offset>[
        Offset(-86.0, -16.0),
        Offset(-74.0, -34.0),
        Offset(82.0, 18.0),
        Offset(64.0, 40.0),
      ]) {
        final Offset base = pondCenter + rp;
        canvas.drawLine(base, base + const Offset(-2.5, -9.0), reedPaint);
        canvas.drawLine(base, base + const Offset(2.0, -11.0), reedPaint);
        canvas.drawLine(base, base + const Offset(5.0, -7.5), reedPaint);
      }
    }

    return _WaterwayLayout(
      creekSamples: creekSamples,
      pondCenter: pondCenter,
      pondRadiusX: pondRadiusX,
      pondRadiusY: pondRadiusY,
    );
  }

  Offset _catmullRom(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final double t2 = t * t;
    final double t3 = t2 * t;
    final double x = 0.5 *
        ((2.0 * p1.dx) +
            (-p0.dx + p2.dx) * t +
            (2.0 * p0.dx - 5.0 * p1.dx + 4.0 * p2.dx - p3.dx) * t2 +
            (-p0.dx + 3.0 * p1.dx - 3.0 * p2.dx + p3.dx) * t3);
    final double y = 0.5 *
        ((2.0 * p1.dy) +
            (-p0.dy + p2.dy) * t +
            (2.0 * p0.dy - 5.0 * p1.dy + 4.0 * p2.dy - p3.dy) * t2 +
            (-p0.dy + 3.0 * p1.dy - 3.0 * p2.dy + p3.dy) * t3);
    return Offset(x, y);
  }

  List<dom.ScenicTrail> _buildScenicTrails(
    dom.WorldConfig w,
    int gridSize,
  ) {
    return <dom.ScenicTrail>[
      for (final dom.MonsterCamp camp in engine.camps)
        if (camp.isUnlocked)
          dom.TownNavigation.buildScenicTrail(
            target: camp.position,
            world: w,
            gridSize: gridSize,
            isDungeonRoad: false,
          ),
      for (final dom.DungeonPortalState portal in engine.dungeonPortals)
        if (portal.isUnlocked)
          dom.TownNavigation.buildScenicTrail(
            target: portal.position,
            world: w,
            gridSize: gridSize,
            isDungeonRoad: true,
          ),
    ];
  }

  void _paintWindingWildsTrails(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
    List<dom.ScenicTrail> trails,
  ) {
    final Path wildPaths = Path();
    final Path dungeonPaths = Path();
    final Set<dom.CardinalGate> activeGates = <dom.CardinalGate>{};

    for (final dom.ScenicTrail trail in trails) {
      activeGates.add(trail.gate);
      if (trail.points.length < 2) {
        continue;
      }
      final Path targetPath = trail.isDungeonRoad ? dungeonPaths : wildPaths;
      targetPath.moveTo(trail.points.first.x, trail.points.first.y);
      for (int i = 1; i < trail.points.length; i++) {
        targetPath.lineTo(trail.points[i].x, trail.points[i].y);
      }
    }

    // 1. Cobblestone aprons fanning out from all 4 cardinal gates into the wilds.
    final List<Color> stoneTones = biome.stoneTonesHex
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint apronMortar = Paint()..color = Color(biome.courtyardMortarHex);
    final Paint paverFill = Paint();
    final Paint paverStroke = Paint()
      ..color = const Color(0x446E5D47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final math.Random rng = math.Random(109);

    for (final dom.CardinalGate gate in dom.CardinalGate.values) {
      final dom.Vector2 gp = w.gatePositionForGrid(gate, gridSize);
      final bool isNS =
          gate == dom.CardinalGate.north || gate == dom.CardinalGate.south;
      final double outSign = (gate == dom.CardinalGate.south ||
              gate == dom.CardinalGate.east)
          ? 1.0
          : -1.0;
      final Offset apronCenter = isNS
          ? Offset(gp.x, gp.y + outSign * 22.0)
          : Offset(gp.x + outSign * 22.0, gp.y);
      canvas.drawOval(
        Rect.fromCenter(
          center: apronCenter,
          width: isNS ? 66.0 : 50.0,
          height: isNS ? 50.0 : 66.0,
        ),
        apronMortar,
      );
      for (int s = 0; s < 10; s++) {
        final double spread = (rng.nextDouble() - 0.5) * 44.0;
        final double outDist = 6.0 + rng.nextDouble() * 32.0;
        final Offset sp = isNS
            ? Offset(gp.x + spread, gp.y + outSign * outDist)
            : Offset(gp.x + outSign * outDist, gp.y + spread);
        final RRect stone = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: sp,
            width: 8.0 + rng.nextDouble() * 4.5,
            height: 6.5 + rng.nextDouble() * 3.5,
          ),
          const Radius.circular(2.6),
        );
        paverFill.color = stoneTones[rng.nextInt(stoneTones.length)];
        canvas.drawRRect(stone, paverFill);
        canvas.drawRRect(stone, paverStroke);
      }
    }

    // 2. Layered wild dirt paths.
    canvas.drawPath(
      wildPaths,
      Paint()
        ..color = Color(biome.trailOuterHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 38.0,
    );
    canvas.drawPath(
      wildPaths,
      Paint()
        ..color = Color(biome.trailMidHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 28.0,
    );
    canvas.drawPath(
      wildPaths,
      Paint()
        ..color = Color(biome.trailInnerHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 20.0,
    );

    // 3. Wider ancient verge for dungeon roads.
    canvas.drawPath(
      dungeonPaths,
      Paint()
        ..color = Color(biome.trailOuterHex)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 46.0,
    );
    canvas.drawPath(
      dungeonPaths,
      Paint()
        ..color = Color.lerp(Color(biome.trailMidHex), const Color(0xFF7D7B73), 0.35)!
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 34.0,
    );
    canvas.drawPath(
      dungeonPaths,
      Paint()
        ..color = Color.lerp(Color(biome.trailInnerHex), const Color(0xFFA8A49A), 0.32)!
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 24.0,
    );

    // 4. Organic surface texture pass along every trail sample.
    final Paint darkSoil = Paint()
      ..color = Color(biome.trailMidHex).withValues(alpha: 0.38);
    final Paint lightSoil = Paint()
      ..color = Color(biome.trailCenterHex).withValues(alpha: 0.55);
    final Paint rutPaint = Paint()
      ..color = Color(biome.trailMidHex).withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final Paint pebblePaint = Paint()..color = const Color(0xAA7B6B58);
    final Paint vergeTuft = Paint()
      ..color = Color(biome.tuftDarkHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final Paint vergeTuftBright = Paint()
      ..color = Color(biome.tuftBrightHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final Paint milestonePaint = Paint()..color = const Color(0xFF8C867B);
    final Paint milestoneInk = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    for (final dom.ScenicTrail trail in trails) {
      final List<dom.Vector2> pts = trail.points;
      final int lastIdx = pts.length - 1;
      for (int i = 1; i < lastIdx; i++) {
        final Offset prev = Offset(pts[i - 1].x, pts[i - 1].y);
        final Offset cur = Offset(pts[i].x, pts[i].y);
        final Offset next = Offset(pts[i + 1].x, pts[i + 1].y);
        final Offset tanVec = next - prev;
        final double tanLen = tanVec.distance;
        if (tanLen < 0.1) {
          continue;
        }
        final Offset u = Offset(tanVec.dx / tanLen, tanVec.dy / tanLen);
        final Offset n = Offset(-u.dy, u.dx);

        if (trail.isDungeonRoad) {
          // Weathered ancient flagstones rotated along the dungeon road tangent.
          if (i % 2 == 0) {
            final double angle = math.atan2(u.dy, u.dx);
            for (final double side in const <double>[-5.8, 5.8]) {
              final Offset stPos = cur + n * (side + (rng.nextDouble() - 0.5) * 1.8);
              canvas.save();
              canvas.translate(stPos.dx, stPos.dy);
              canvas.rotate(angle + (rng.nextDouble() - 0.5) * 0.14);
              final RRect slab = RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: 13.5, height: 9.2),
                const Radius.circular(2.4),
              );
              paverFill.color = Color.lerp(
                stoneTones[rng.nextInt(stoneTones.length)],
                const Color(0xFF7B8574),
                0.28,
              )!;
              canvas.drawRRect(slab, paverFill);
              canvas.drawRRect(slab, paverStroke);
              canvas.restore();
            }
          }
          // Stone milestone cairn near the dungeon portal approach.
          if (i == lastIdx - 3) {
            final Offset mp = cur + n * 24.0;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: mp, width: 7.5, height: 12.0),
                const Radius.circular(2.5),
              ),
              milestonePaint,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: mp, width: 7.5, height: 12.0),
                const Radius.circular(2.5),
              ),
              milestoneInk,
            );
          }
        } else {
          // Mottled earth patches & subtle dual worn ruts.
          final double lat = (rng.nextDouble() - 0.5) * 12.0;
          canvas.drawOval(
            Rect.fromCenter(
              center: cur + n * lat,
              width: 9.0 + rng.nextDouble() * 8.0,
              height: 5.5 + rng.nextDouble() * 4.5,
            ),
            i.isEven ? lightSoil : darkSoil,
          );
          if (i >= 2 && i <= lastIdx - 2) {
            final Offset rA = cur + n * 5.2;
            final Offset rB = next + n * 5.2;
            final Offset lA = cur - n * 5.2;
            final Offset lB = next - n * 5.2;
            canvas.drawLine(rA, rB, rutPaint);
            canvas.drawLine(lA, lB, rutPaint);
          }
        }

        // Shoulder pebbles along both sides.
        if (rng.nextDouble() < 0.7) {
          final double side = rng.nextBool() ? 1.0 : -1.0;
          final Offset pp = cur + n * (side * (12.0 + rng.nextDouble() * 5.5));
          canvas.drawCircle(pp, 1.4 + rng.nextDouble() * 1.4, pebblePaint);
        }

        // Overhanging grass blades softening trail edges.
        if (i >= 2 && i % 1 == 0 && rng.nextDouble() < 0.78) {
          final double side = i.isEven ? 1.0 : -1.0;
          final Offset gp = cur + n * (side * (trail.isDungeonRoad ? 19.0 : 15.5));
          final Paint tp = i % 3 == 0 ? vergeTuftBright : vergeTuft;
          canvas.drawLine(gp, gp - n * (side * 4.5) + const Offset(-1.5, -3.5), tp);
          canvas.drawLine(gp, gp - n * (side * 3.0) + const Offset(2.0, -4.0), tp);
        }
      }
    }

    // 5. Wooden directional signposts ONLY at gates with active outbound trails.
    final Paint postPaint = Paint()..color = const Color(0xFF6D4C41);
    final Paint signPaint = Paint()..color = const Color(0xFFD7B98E);
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final dom.CardinalGate gate in activeGates) {
      final dom.Vector2 apron = dom.TownNavigation.gateOutsideStaging(
        w,
        gridSize,
        gate,
        standoff: 50.0,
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
      final Rect board = Rect.fromCenter(
        center: pos + const Offset(2.0, -5.0),
        width: 14.0,
        height: 6.5,
      );
      canvas.drawRect(board, signPaint);
      canvas.drawRect(board, ink);
    }
  }

  void _paintTrailBridges(
    Canvas canvas,
    dom.BiomeTheme biome,
    List<List<Offset>> trailPolylines,
    List<Offset> creekSamples,
  ) {
    if (creekSamples.length < 2) {
      return;
    }
    final List<Offset> placed = <Offset>[];
    final Paint shadowPaint = Paint()..color = const Color(0x45121B22);
    final Paint rampPaint = Paint()..color = Color(biome.trailMidHex);
    final Paint plankLight = Paint()..color = const Color(0xFFB3885A);
    final Paint plankDark = Paint()..color = const Color(0xFF9C7146);
    final Paint railPaint = Paint()..color = const Color(0xFF6D4C41);
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final List<Offset> poly in trailPolylines) {
      for (int i = 0; i < poly.length - 1; i++) {
        final Offset a = poly[i];
        final Offset b = poly[i + 1];
        for (int c = 0; c < creekSamples.length - 1; c++) {
          final Offset hit = _segmentIntersection(a, b, creekSamples[c], creekSamples[c + 1]) ??
              Offset.infinite;
          if (!hit.isFinite) {
            continue;
          }
          final bool duplicate = placed.any((Offset p) => (p - hit).distance < 70.0);
          if (duplicate) {
            continue;
          }
          placed.add(hit);

          final double angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
          const double bridgeLen = 58.0;
          const double bridgeW = 30.0;
          canvas.save();
          canvas.translate(hit.dx, hit.dy);
          canvas.rotate(angle);

          // Cast shadow on water below.
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: const Offset(4.0, 6.0),
                width: bridgeLen - 2.0,
                height: bridgeW,
              ),
              const Radius.circular(4.0),
            ),
            shadowPaint,
          );
          // Earthen approach ramps.
          canvas.drawOval(
            Rect.fromCenter(center: const Offset(-bridgeLen / 2.0, 0), width: 16.0, height: bridgeW + 6.0),
            rampPaint,
          );
          canvas.drawOval(
            Rect.fromCenter(center: const Offset(bridgeLen / 2.0, 0), width: 16.0, height: bridgeW + 6.0),
            rampPaint,
          );
          // 7 timber planks.
          const int planks = 7;
          const double pw = bridgeLen / planks;
          for (int p = 0; p < planks; p++) {
            final double px = -bridgeLen / 2.0 + p * pw;
            final Rect plank = Rect.fromLTWH(px, -bridgeW / 2.0, pw, bridgeW);
            canvas.drawRect(plank, p.isEven ? plankLight : plankDark);
            canvas.drawRect(plank, ink);
          }
          // Side wooden guardrails & 4 corner posts.
          for (final double ry in const <double>[-bridgeW / 2.0, bridgeW / 2.0]) {
            final Rect rail = Rect.fromCenter(
              center: Offset(0.0, ry),
              width: bridgeLen + 2.0,
              height: 4.5,
            );
            canvas.drawRect(rail, railPaint);
            canvas.drawRect(rail, ink);
            for (final double px in const <double>[-bridgeLen / 2.0, bridgeLen / 2.0]) {
              final Rect post = Rect.fromCenter(center: Offset(px, ry), width: 6.5, height: 6.5);
              canvas.drawRect(post, railPaint);
              canvas.drawRect(post, ink);
            }
          }
          canvas.restore();
        }
      }
    }
  }

  Offset? _segmentIntersection(Offset p1, Offset p2, Offset p3, Offset p4) {
    final double s1x = p2.dx - p1.dx;
    final double s1y = p2.dy - p1.dy;
    final double s2x = p4.dx - p3.dx;
    final double s2y = p4.dy - p3.dy;
    final double denom = -s2x * s1y + s1x * s2y;
    if (denom.abs() < 1e-6) {
      return null;
    }
    final double s = (-s1y * (p1.dx - p3.dx) + s1x * (p1.dy - p3.dy)) / denom;
    final double t = (s2x * (p1.dy - p3.dy) - s2y * (p1.dx - p3.dx)) / denom;
    if (s >= 0.0 && s <= 1.0 && t >= 0.0 && t <= 1.0) {
      return Offset(p1.dx + t * s1x, p1.dy + t * s1y);
    }
    return null;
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
    final Paint outerDirt = Paint()
      ..color = Color(biome.trailOuterHex).withValues(alpha: 0.55);
    final Paint midDirt = Paint()
      ..color = Color(biome.trailMidHex).withValues(alpha: 0.45);
    final Paint innerDirt = Paint()
      ..color = Color(biome.trailInnerHex).withValues(alpha: 0.55);
    final Paint pebblePaint = Paint()..color = const Color(0x996E5C45);
    final Paint tuftPaint = Paint()
      ..color = Color(biome.tuftDarkHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final Paint unlockedPillBg = Paint()..color = const Color(0xCC241C16);
    final Paint lockedPillBg = Paint()..color = const Color(0x991E262C);
    final Paint pillBorder = Paint()
      ..color = const Color(0x66D7B98E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final dom.MonsterCamp camp in engine.camps) {
      final Offset c = Offset(camp.position.x, camp.position.y);
      final double alphaScale = camp.isUnlocked ? 1.0 : 0.65;
      final math.Random campRng =
          math.Random(camp.id.hashCode & 0x7FFFFFFF);

      // Irregular multi-lobed organic earthen clearing.
      final double lobX = (campRng.nextDouble() - 0.5) * 16.0;
      final double lobY = (campRng.nextDouble() - 0.5) * 10.0;
      canvas.drawOval(
        Rect.fromCenter(center: c + Offset(lobX, lobY), width: 108.0, height: 80.0),
        outerDirt,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c + const Offset(-14.0, 6.0), width: 82.0, height: 60.0),
        midDirt,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c + const Offset(10.0, -4.0), width: 74.0, height: 54.0),
        innerDirt,
      );

      // Scattered pebbles & perimeter grass tufts softening clearing rim.
      for (int p = 0; p < 6; p++) {
        final double a = campRng.nextDouble() * math.pi * 2.0;
        final double d = 24.0 + campRng.nextDouble() * 24.0;
        canvas.drawCircle(
          c + Offset(math.cos(a) * d * 1.15, math.sin(a) * d * 0.82),
          1.8 + campRng.nextDouble() * 1.4,
          pebblePaint,
        );
      }
      for (int t = 0; t < 6; t++) {
        final double a = (t / 6.0) * math.pi * 2.0 + campRng.nextDouble() * 0.4;
        final Offset tp = c + Offset(math.cos(a) * 46.0, math.sin(a) * 34.0);
        canvas.drawLine(tp, tp + const Offset(-2.5, -5.5), tuftPaint);
        canvas.drawLine(tp, tp + const Offset(2.5, -5.0), tuftPaint);
      }

      final Paint spritePaint = Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alphaScale);

      // Archetype landmarks: hybrid sprites with inked Canvas fallbacks.
      if (camp.monsterId == 'forest_slime') {
        final ui.Image? poolImg = assets.sprite('environment/camp_slime_pool.png');
        if (poolImg != null) {
          const double drawW = 68.0;
          final double drawH = drawW * (poolImg.height / poolImg.width);
          canvas.drawImageRect(
            poolImg,
            Rect.fromLTWH(0, 0, poolImg.width.toDouble(), poolImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-4.0, -4.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(-12, 4), width: 34, height: 18),
            Paint()..color = const Color(0xAA4CAF50),
          );
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(-12, 4), width: 34, height: 18),
            ink,
          );
        }
        _paintMushroom(canvas, c + const Offset(24, -14), ink);
        _paintMushroom(canvas, c + const Offset(31, -7), ink);
      } else if (camp.monsterId == 'thorn_goblin') {
        final ui.Image? tentImg = assets.sprite('environment/camp_goblin_tent.png');
        if (tentImg != null) {
          const double drawH = 50.0;
          final double drawW = drawH * (tentImg.width / tentImg.height);
          canvas.drawImageRect(
            tentImg,
            Rect.fromLTWH(0, 0, tentImg.width.toDouble(), tentImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-18.0, -14.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          // Palisade stake fence fallback.
          final Paint stake = Paint()..color = const Color(0xFF6D4C41);
          for (final Offset sp in const <Offset>[
            Offset(-26, -18),
            Offset(-19, -21),
            Offset(-12, -19),
          ]) {
            canvas.drawRect(Rect.fromCenter(center: c + sp, width: 4.5, height: 14.0), stake);
            canvas.drawRect(Rect.fromCenter(center: c + sp, width: 4.5, height: 14.0), ink);
          }
        }
        // Stone-ringed glowing campfire.
        canvas.drawCircle(c + const Offset(12, 4), 15.0, Paint()..color = const Color(0x38FF7043));
        canvas.drawCircle(c + const Offset(12, 4), 9.0, Paint()..color = const Color(0xFF5D4037));
        canvas.drawCircle(c + const Offset(12, 4), 5.6, Paint()..color = const Color(0xFFFF7043));
        canvas.drawCircle(c + const Offset(12, 4), 2.8, Paint()..color = const Color(0xFFFFEE58));
      } else if (camp.monsterId == 'timber_wolf') {
        final ui.Image? denImg = assets.sprite('environment/camp_wolf_den.png');
        if (denImg != null) {
          const double drawH = 52.0;
          final double drawW = drawH * (denImg.width / denImg.height);
          canvas.drawImageRect(
            denImg,
            Rect.fromLTWH(0, 0, denImg.width.toDouble(), denImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-14.0, -14.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          final Paint rock = Paint()..color = const Color(0xFF7D858D);
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(-18, -14), width: 28, height: 18),
            rock,
          );
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(-18, -14), width: 28, height: 18),
            ink,
          );
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(-18, -11), width: 12, height: 9),
            Paint()..color = const Color(0xFF282422),
          );
        }
        // Fallen mossy log & small rock outcrop.
        final RRect log = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + const Offset(20, 12), width: 24, height: 8.5),
          const Radius.circular(3.5),
        );
        canvas.drawRRect(log, Paint()..color = const Color(0xFF795548));
        canvas.drawRRect(log, ink);
        canvas.drawOval(
          Rect.fromCenter(center: c + const Offset(18, 9), width: 9, height: 4),
          Paint()..color = const Color(0xFF5A9A4E),
        );
      } else if (camp.monsterId == 'moss_golem') {
        final ui.Image? lairImg =
            assets.sprite('environment/camp_moss_golem_ruins.png');
        if (lairImg != null) {
          const double drawW = 74.0;
          final double drawH = drawW * (lairImg.height / lairImg.width);
          canvas.drawImageRect(
            lairImg,
            Rect.fromLTWH(0, 0, lairImg.width.toDouble(), lairImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-6.0, -14.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          final Paint stone = Paint()
            ..color = Color.fromRGBO(124, 132, 130, alphaScale);
          final Paint rune = Paint()
            ..color = const Color(0xFF69F0AE).withValues(alpha: alphaScale);
          for (final Offset sp in const <Offset>[
            Offset(-20, -10),
            Offset(0, -18),
            Offset(20, -8),
          ]) {
            final RRect monolith = RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + sp, width: 11.0, height: 24.0),
              const Radius.circular(3.5),
            );
            canvas.drawRRect(monolith, stone);
            canvas.drawRRect(monolith, ink);
            canvas.drawCircle(c + sp + const Offset(0, -3.0), 2.4, rune);
          }
        }
        _paintMushroom(canvas, c + const Offset(28, 12), ink);
      } else if (camp.monsterId == 'mire_lurker_shaman') {
        final ui.Image? lairImg =
            assets.sprite('environment/camp_shaman_hut.png');
        if (lairImg != null) {
          const double drawH = 66.0;
          final double drawW = drawH * (lairImg.width / lairImg.height);
          canvas.drawImageRect(
            lairImg,
            Rect.fromLTWH(0, 0, lairImg.width.toDouble(), lairImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-8.0, -16.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          // Stilted bog hut fallback + bubbling teal cauldron.
          final Path roof = Path()
            ..moveTo(c.dx - 28, c.dy - 10)
            ..lineTo(c.dx - 8, c.dy - 30)
            ..lineTo(c.dx + 12, c.dy - 10)
            ..close();
          canvas.drawPath(
            roof,
            Paint()..color = Color.fromRGBO(121, 102, 68, alphaScale),
          );
          canvas.drawPath(roof, ink);
        }
        // Subtle bog lantern glow halo.
        canvas.drawCircle(
          c + const Offset(16, 6),
          14.0,
          Paint()..color = const Color(0x3364FFDA).withValues(alpha: 0.22 * alphaScale),
        );
      } else if (camp.monsterId == 'deep_swamp_hydra') {
        final ui.Image? lairImg =
            assets.sprite('environment/camp_hydra_nest.png');
        if (lairImg != null) {
          const double drawW = 86.0;
          final double drawH = drawW * (lairImg.height / lairImg.width);
          canvas.drawImageRect(
            lairImg,
            Rect.fromLTWH(0, 0, lairImg.width.toDouble(), lairImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(0.0, -8.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(0, -4), width: 64, height: 34),
            Paint()..color = Color.fromRGBO(38, 137, 126, alphaScale),
          );
          canvas.drawOval(
            Rect.fromCenter(center: c + const Offset(0, -4), width: 64, height: 34),
            ink,
          );
          for (final Offset ep in const <Offset>[
            Offset(-6, -16),
            Offset(4, -18),
          ]) {
            canvas.drawOval(
              Rect.fromCenter(center: c + ep, width: 9, height: 12),
              Paint()..color = const Color(0xFFE6EE9C),
            );
            canvas.drawOval(
              Rect.fromCenter(center: c + ep, width: 9, height: 12),
              ink,
            );
          }
        }
      } else if (camp.monsterId == 'briar_dreadknight') {
        final ui.Image? lairImg =
            assets.sprite('environment/camp_dreadknight_citadel.png');
        if (lairImg != null) {
          const double drawH = 68.0;
          final double drawW = drawH * (lairImg.width / lairImg.height);
          canvas.drawImageRect(
            lairImg,
            Rect.fromLTWH(0, 0, lairImg.width.toDouble(), lairImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(-4.0, -16.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          final RRect arch = RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + const Offset(0, -12), width: 40, height: 32),
            const Radius.circular(6.0),
          );
          canvas.drawRRect(
            arch,
            Paint()..color = Color.fromRGBO(90, 82, 98, alphaScale),
          );
          canvas.drawRRect(arch, ink);
        }
        canvas.drawCircle(
          c + const Offset(20, 4),
          14.0,
          Paint()..color = const Color(0x33CE93D8).withValues(alpha: 0.24 * alphaScale),
        );
      } else if (camp.monsterId == 'glacial_wyrm') {
        final ui.Image? lairImg =
            assets.sprite('environment/camp_wyrm_roost.png');
        if (lairImg != null) {
          const double drawW = 84.0;
          final double drawH = drawW * (lairImg.height / lairImg.width);
          canvas.drawImageRect(
            lairImg,
            Rect.fromLTWH(0, 0, lairImg.width.toDouble(), lairImg.height.toDouble()),
            Rect.fromCenter(center: c + const Offset(0.0, -14.0), width: drawW, height: drawH),
            spritePaint,
          );
        } else {
          final Path spire = Path()
            ..moveTo(c.dx - 24, c.dy + 2)
            ..lineTo(c.dx - 8, c.dy - 28)
            ..lineTo(c.dx + 4, c.dy - 14)
            ..lineTo(c.dx + 16, c.dy - 26)
            ..lineTo(c.dx + 26, c.dy + 2)
            ..close();
          canvas.drawPath(
            spire,
            Paint()..color = Color.fromRGBO(129, 212, 250, alphaScale),
          );
          canvas.drawPath(spire, ink);
        }
        canvas.drawCircle(
          c + const Offset(0, -6),
          22.0,
          Paint()..color = const Color(0x2880D8FF).withValues(alpha: 0.22 * alphaScale),
        );
      } else {
        // Higher-tier / locked camps: weathered standing stones & rune cairns.
        final Paint stone = Paint()
          ..color = Color.fromRGBO(124, 132, 130, alphaScale);
        final Paint rune = Paint()
          ..color = Color(biome.ambientAccentHex).withValues(alpha: camp.isUnlocked ? 0.85 : 0.35);
        for (final Offset sp in const <Offset>[
          Offset(-20, -10),
          Offset(0, -18),
          Offset(20, -8),
        ]) {
          final RRect monolith = RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + sp, width: 10.0, height: 22.0),
            const Radius.circular(3.5),
          );
          canvas.drawRRect(monolith, stone);
          canvas.drawRRect(monolith, ink);
          canvas.drawCircle(c + sp + const Offset(0, -3.0), 2.2, rune);
        }
      }

      // Crisp rounded pill badge neatly below clearing.
      final String lockTag = camp.isUnlocked
          ? ''
          : ' (${camp.requiredCharterStar}★)';
      final String rawName =
          engine.config.monsters[camp.monsterId]?.name ?? 'Wild Camp';
      final String baseName = biome.skinNameFor(camp.monsterId, rawName);
      final String label = '$baseName$lockTag';
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: camp.isUnlocked
                ? const Color(0xFFFFF8E1)
                : const Color(0xB8CFD8DC),
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final Offset pillCenter = Offset(c.dx, c.dy + 46.0);
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: pillCenter,
          width: tp.width + 12.0,
          height: 15.0,
        ),
        const Radius.circular(7.5),
      );
      canvas.drawRRect(pill, camp.isUnlocked ? unlockedPillBg : lockedPillBg);
      canvas.drawRRect(pill, pillBorder);
      tp.paint(canvas, Offset(pillCenter.dx - tp.width / 2.0, pillCenter.dy - tp.height / 2.0));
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

  void _paintOuterWallOutskirts(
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

    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final Paint mossStone = Paint()..color = const Color(0xFF8A8E80);
    final Paint ivyPaint = Paint()..color = const Color(0xFF4C8544);
    final Paint grassTuft = Paint()
      ..color = Color(biome.tuftDarkHex)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final Paint woodPaint = Paint()..color = const Color(0xFF7D5A44);
    final Paint woodLight = Paint()..color = const Color(0xFFA07A5B);
    final Paint hayPaint = Paint()..color = const Color(0xFFE0B85A);
    final Paint soilRow = Paint()..color = const Color(0xFF7A5A3E);
    final Paint cropLeaf = Paint()..color = const Color(0xFF5FA84E);
    final List<Color> petals = biome.flowerHexes
        .map((int hex) => Color(hex))
        .toList(growable: false);
    final Paint flowerPaint = Paint();
    final math.Random rng = math.Random(887);

    // 1. Wall-base grass tufts, mossy stones & ivy flecks grounding the masonry.
    void scatterAlongEdge(Offset a, Offset b, Offset outward) {
      final double len = (b - a).distance;
      final int count = (len / 28.0).floor();
      for (int i = 0; i <= count; i++) {
        final double t = (i + rng.nextDouble() * 0.4) / math.max(1, count);
        final Offset p = Offset.lerp(a, b, t.clamp(0.0, 1.0))! + outward * (10.0 + rng.nextDouble() * 8.0);
        if (i % 3 == 0) {
          canvas.drawOval(Rect.fromCenter(center: p, width: 7.0, height: 4.5), mossStone);
        }
        canvas.drawLine(p, p + const Offset(-2.5, -5.0), grassTuft);
        canvas.drawLine(p, p + const Offset(2.5, -4.5), grassTuft);
        if (i % 4 == 0) {
          canvas.drawCircle(p - outward * 6.0, 3.0, ivyPaint);
        }
      }
    }

    scatterAlongEdge(Offset(minX + 26, minY), Offset(ng.x - 54, minY), const Offset(0, -1));
    scatterAlongEdge(Offset(ng.x + 54, minY), Offset(maxX - 26, minY), const Offset(0, -1));
    scatterAlongEdge(Offset(minX + 26, maxY), Offset(sg.x - 54, maxY), const Offset(0, 1));
    scatterAlongEdge(Offset(sg.x + 54, maxY), Offset(maxX - 26, maxY), const Offset(0, 1));
    scatterAlongEdge(Offset(minX, minY + 26), Offset(minX, wg.y - 54), const Offset(-1, 0));
    scatterAlongEdge(Offset(minX, wg.y + 54), Offset(minX, maxY - 26), const Offset(-1, 0));
    scatterAlongEdge(Offset(maxX, minY + 26), Offset(maxX, eg.y - 54), const Offset(1, 0));
    scatterAlongEdge(Offset(maxX, eg.y + 54), Offset(maxX, maxY - 26), const Offset(1, 0));

    // 2. Cozy W-SW farmstead patch: split-rail fence, golden hay bales & herb rows.
    final Offset farmOrigin = Offset(minX - 42.0, maxY - 92.0);
    // Split-rail vertical fence.
    canvas.drawRect(Rect.fromLTWH(farmOrigin.dx - 18.0, farmOrigin.dy - 14.0, 4.0, 56.0), woodPaint);
    canvas.drawRect(Rect.fromLTWH(farmOrigin.dx - 18.0, farmOrigin.dy - 14.0, 4.0, 56.0), ink);
    for (int i = 0; i < 3; i++) {
      final double py = farmOrigin.dy - 12.0 + i * 24.0;
      canvas.drawRect(Rect.fromCenter(center: Offset(farmOrigin.dx - 16.0, py), width: 6.5, height: 8.5), woodLight);
      canvas.drawRect(Rect.fromCenter(center: Offset(farmOrigin.dx - 16.0, py), width: 6.5, height: 8.5), ink);
    }
    // 3 neat herb/crop rows.
    for (int r = 0; r < 3; r++) {
      final Rect rowRect = Rect.fromLTWH(farmOrigin.dx - 6.0, farmOrigin.dy - 10.0 + r * 14.0, 26.0, 8.0);
      canvas.drawRRect(RRect.fromRectAndRadius(rowRect, const Radius.circular(3.0)), soilRow);
      for (int c = 0; c < 3; c++) {
        canvas.drawCircle(Offset(rowRect.left + 5.0 + c * 8.0, rowRect.center.dy - 1.0), 3.2, cropLeaf);
      }
    }
    // 2 golden hay bales tucked near the corner tower.
    for (final Offset hb in <Offset>[
      Offset(minX - 28.0, maxY - 26.0),
      Offset(minX - 44.0, maxY - 20.0),
    ]) {
      final RRect bale = RRect.fromRectAndRadius(
        Rect.fromCenter(center: hb, width: 15.0, height: 10.0),
        const Radius.circular(3.0),
      );
      canvas.drawRRect(bale, hayPaint);
      canvas.drawRRect(bale, ink);
    }

    // 3. E-NE woodcutter nook: stacked firewood logs, supply crate & barrels.
    final Offset woodOrigin = Offset(maxX + 28.0, minY + 74.0);
    for (int row = 0; row < 2; row++) {
      for (int col = 0; col < 3 - row; col++) {
        final Offset logCenter = woodOrigin + Offset(col * 7.0 + row * 3.5, -row * 6.0);
        canvas.drawCircle(logCenter, 4.0, woodLight);
        canvas.drawCircle(logCenter, 4.0, ink);
      }
    }
    // Supply crate & barrel just below.
    final Rect crate = Rect.fromCenter(center: woodOrigin + const Offset(4.0, 22.0), width: 12.0, height: 12.0);
    canvas.drawRect(crate, woodPaint);
    canvas.drawRect(crate, ink);
    final Offset barrel = woodOrigin + const Offset(16.0, 26.0);
    canvas.drawCircle(barrel, 6.0, woodLight);
    canvas.drawCircle(barrel, 6.0, ink);

    // 4. Tiny wildflower border tufts near the north wall corners.
    for (final Offset fc in <Offset>[
      Offset(minX + 54.0, minY - 22.0),
      Offset(minX + 76.0, minY - 19.0),
      Offset(maxX - 54.0, minY - 22.0),
      Offset(maxX - 76.0, minY - 19.0),
    ]) {
      for (int k = 0; k < 4; k++) {
        flowerPaint.color = petals[(k + fc.dx.toInt()) % petals.length];
        canvas.drawCircle(
          fc + Offset((k - 1.5) * 4.5, (k.isEven ? -2.0 : 2.0)),
          2.0,
          flowerPaint,
        );
      }
    }
  }

  void _paintPerimeterGrovesAndProps(
    Canvas canvas,
    dom.WorldConfig w,
    int gridSize,
    dom.BiomeTheme biome,
    List<List<Offset>> trailPolylines,
    _WaterwayLayout waterways,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    final List<dom.Vector2> gates = w.allGatesForGrid(gridSize);

    bool isClearForPlacement(
      Offset pos, {
      double wallPad = 72.0,
      double campPad = 86.0,
      double portalPad = 98.0,
      double trailPad = 40.0,
      double waterPad = 36.0,
    }) {
      if (pos.dx < 48.0 ||
          pos.dx > w.width - 48.0 ||
          pos.dy < 48.0 ||
          pos.dy > w.height - 48.0) {
        return false;
      }
      if (pos.dx >= minX - wallPad &&
          pos.dx <= maxX + wallPad &&
          pos.dy >= minY - wallPad &&
          pos.dy <= maxY + wallPad) {
        return false;
      }
      final dom.Vector2 vec = dom.Vector2(pos.dx, pos.dy);
      for (final dom.MonsterCamp camp in engine.camps) {
        if (vec.distanceTo(camp.position) < campPad) {
          return false;
        }
      }
      for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
        if (vec.distanceTo(portal.position) < portalPad) {
          return false;
        }
      }
      for (final dom.Vector2 gate in gates) {
        if (vec.distanceTo(gate) < 92.0) {
          return false;
        }
      }
      for (final List<Offset> poly in trailPolylines) {
        for (int s = 0; s < poly.length - 1; s++) {
          if (_distanceToSegment(pos, poly[s], poly[s + 1]) < trailPad) {
            return false;
          }
        }
      }
      for (int c = 0; c < waterways.creekSamples.length - 1; c += 2) {
        if (_distanceToSegment(
              pos,
              waterways.creekSamples[c],
              waterways.creekSamples[math.min(c + 2, waterways.creekSamples.length - 1)],
            ) <
            waterPad) {
          return false;
        }
      }
      final Offset? pond = waterways.pondCenter;
      if (pond != null) {
        final double nx = (pos.dx - pond.dx) / (waterways.pondRadiusX + waterPad * 0.7);
        final double ny = (pos.dy - pond.dy) / (waterways.pondRadiusY + waterPad * 0.7);
        if (nx * nx + ny * ny < 1.0) {
          return false;
        }
      }
      return true;
    }

    final math.Random rng = math.Random(17);
    final List<_ExteriorProp> props = <_ExteriorProp>[];
    final List<Offset> treePositions = <Offset>[];
    final Paint groveShadow = Paint()
      ..color = Color(biome.shadeGroveHex).withValues(alpha: 0.34);

    // 1. Seed ~24 clustered storybook forest groves (3–6 overlapping trees per copse).
    final List<Offset> groveCenters = <Offset>[];
    for (int attempt = 0; attempt < 180 && groveCenters.length < 24; attempt++) {
      final Offset center = Offset(
        110.0 + rng.nextDouble() * (w.width - 220.0),
        110.0 + rng.nextDouble() * (w.height - 220.0),
      );
      if (!isClearForPlacement(center, wallPad: 92.0, trailPad: 52.0, waterPad: 50.0)) {
        continue;
      }
      if (groveCenters.any((Offset g) => (g - center).distance < 190.0)) {
        continue;
      }
      groveCenters.add(center);

      // Soft shared shaded canopy ground pool beneath each grove.
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(6, 10), width: 150.0, height: 100.0),
        groveShadow,
      );

      final int treeCount = 3 + rng.nextInt(4);
      final bool pineGrove = rng.nextDouble() < 0.36;
      for (int t = 0; t < treeCount; t++) {
        final double a = (t / treeCount) * math.pi * 2.0 + rng.nextDouble() * 0.7;
        final double r = t == 0 ? 0.0 : 28.0 + rng.nextDouble() * 26.0;
        final Offset pos = center + Offset(math.cos(a) * r * 1.15, math.sin(a) * r * 0.85);
        if (!isClearForPlacement(pos, wallPad: 74.0, trailPad: 40.0, waterPad: 38.0)) {
          continue;
        }
        if (treePositions.any((Offset e) => (e - pos).distance < 26.0)) {
          continue;
        }
        treePositions.add(pos);
        final bool isPine = pineGrove ? (rng.nextDouble() < 0.78) : (rng.nextDouble() < 0.25);
        props.add(
          _ExteriorProp(
            kind: isPine ? _ExteriorPropKind.pineTree : _ExteriorPropKind.oakTree,
            base: pos,
            scale: 0.80 + rng.nextDouble() * 0.48,
          ),
        );
      }
    }

    // 2. ~16 solitary accent trees in open meadows.
    for (int attempt = 0; attempt < 90 && treePositions.length < 130; attempt++) {
      final Offset pos = Offset(
        80.0 + rng.nextDouble() * (w.width - 160.0),
        80.0 + rng.nextDouble() * (w.height - 160.0),
      );
      if (!isClearForPlacement(pos, wallPad: 80.0, trailPad: 44.0, waterPad: 40.0)) {
        continue;
      }
      if (treePositions.any((Offset e) => (e - pos).distance < 78.0)) {
        continue;
      }
      treePositions.add(pos);
      props.add(
        _ExteriorProp(
          kind: rng.nextDouble() < 0.35
              ? _ExteriorPropKind.pineTree
              : _ExteriorPropKind.oakTree,
          base: pos,
          scale: 0.86 + rng.nextDouble() * 0.34,
        ),
      );
      if (attempt > 35 && props.length > 90) {
        break;
      }
    }

    // 3. ~65 natural ground props (boulders, berry bushes & mossy stumps).
    final List<Offset> groundPropPositions = <Offset>[];
    for (int attempt = 0; attempt < 260 && groundPropPositions.length < 65; attempt++) {
      final Offset pos = Offset(
        70.0 + rng.nextDouble() * (w.width - 140.0),
        70.0 + rng.nextDouble() * (w.height - 140.0),
      );
      if (!isClearForPlacement(
        pos,
        wallPad: 66.0,
        campPad: 82.0,
        portalPad: 95.0,
        trailPad: 34.0,
        waterPad: 30.0,
      )) {
        continue;
      }
      if (groundPropPositions.any((Offset e) => (e - pos).distance < 48.0)) {
        continue;
      }
      groundPropPositions.add(pos);
      final double roll = rng.nextDouble();
      final _ExteriorPropKind kind = roll < 0.36
          ? _ExteriorPropKind.boulder
          : (roll < 0.72 ? _ExteriorPropKind.bush : _ExteriorPropKind.stump);
      props.add(
        _ExteriorProp(
          kind: kind,
          base: pos,
          scale: 0.82 + rng.nextDouble() * 0.36,
        ),
      );
    }

    // Y-sort all trees and props so canopies & bushes overlap cleanly in 3/4 depth.
    props.sort((_ExteriorProp a, _ExteriorProp b) => a.base.dy.compareTo(b.base.dy));

    for (final _ExteriorProp prop in props) {
      switch (prop.kind) {
        case _ExteriorPropKind.oakTree:
          _drawTreeOrFallback(canvas, prop.base, prop.scale, isPine: false, biome: biome);
        case _ExteriorPropKind.pineTree:
          _drawTreeOrFallback(canvas, prop.base, prop.scale, isPine: true, biome: biome);
        case _ExteriorPropKind.boulder:
          _drawBoulderOrFallback(canvas, prop.base, prop.scale);
        case _ExteriorPropKind.bush:
          _drawBushOrFallback(canvas, prop.base, prop.scale, biome);
        case _ExteriorPropKind.stump:
          _drawStumpOrFallback(canvas, prop.base, prop.scale);
      }
    }
  }

  void _drawTreeOrFallback(
    Canvas canvas,
    Offset base,
    double scale, {
    required bool isPine,
    required dom.BiomeTheme biome,
  }) {
    final ui.Image? treeImg = assets.sprite(
      isPine ? 'environment/tree_pine.png' : 'environment/tree_oak.png',
    );
    if (treeImg != null) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(base.dx + 6.0 * scale, base.dy + 3.0 * scale),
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
        Rect.fromLTWH(base.dx - drawW / 2, base.dy - drawH + 8.0, drawW, drawH),
        treePaint,
      );
    } else if (isPine) {
      _paintPineTree(canvas, base, scale);
    } else {
      _paintOakTree(canvas, base, scale);
    }
  }

  void _drawBoulderOrFallback(Canvas canvas, Offset base, double scale) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx + 3.0 * scale, base.dy + 2.0 * scale),
        width: 28.0 * scale,
        height: 11.0 * scale,
      ),
      Paint()..color = const Color(0x351A2312),
    );
    final ui.Image? img = assets.sprite('environment/prop_boulder_mossy.png');
    if (img != null) {
      final double drawH = 26.0 * scale;
      final double drawW = drawH * (img.width / img.height);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(base.dx - drawW / 2, base.dy - drawH + 5.0, drawW, drawH),
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(-4.0 * scale, -3.0 * scale), width: 16.0 * scale, height: 11.0 * scale),
      Paint()..color = const Color(0xFF8C867C),
    );
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(-4.0 * scale, -3.0 * scale), width: 16.0 * scale, height: 11.0 * scale),
      ink,
    );
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(6.0 * scale, -1.0 * scale), width: 11.0 * scale, height: 8.0 * scale),
      Paint()..color = const Color(0xFF78726A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(6.0 * scale, -1.0 * scale), width: 11.0 * scale, height: 8.0 * scale),
      ink,
    );
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(-6.0 * scale, -7.0 * scale), width: 7.0 * scale, height: 3.5 * scale),
      Paint()..color = const Color(0xFF5A9A4E),
    );
  }

  void _drawBushOrFallback(Canvas canvas, Offset base, double scale, dom.BiomeTheme biome) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx + 3.0 * scale, base.dy + 2.0 * scale),
        width: 24.0 * scale,
        height: 10.0 * scale,
      ),
      Paint()..color = const Color(0x351A2312),
    );
    final ui.Image? img = assets.sprite('environment/prop_bush_berries.png');
    if (img != null) {
      final double drawH = 26.0 * scale;
      final double drawW = drawH * (img.width / img.height);
      final Paint p = Paint()..filterQuality = FilterQuality.medium;
      if (biome.treeTintHex != 0) {
        p.colorFilter = ColorFilter.mode(Color(biome.treeTintHex), BlendMode.srcATop);
      }
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(base.dx - drawW / 2, base.dy - drawH + 5.0, drawW, drawH),
        p,
      );
      return;
    }
    final Paint ink = Paint()
      ..color = const Color(0xFF23321B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(base + Offset(-4.5 * scale, -5.0 * scale), 8.0 * scale, Paint()..color = const Color(0xFF3E7B3A));
    canvas.drawCircle(base + Offset(4.5 * scale, -4.5 * scale), 7.5 * scale, Paint()..color = const Color(0xFF4F9245));
    canvas.drawCircle(base + Offset(0.0, -8.0 * scale), 8.5 * scale, Paint()..color = const Color(0xFF66AC58));
    canvas.drawCircle(base + Offset(0.0, -8.0 * scale), 8.5 * scale, ink);
    canvas.drawCircle(base + Offset(-3.0 * scale, -7.0 * scale), 1.8 * scale, Paint()..color = const Color(0xFFE53935));
    canvas.drawCircle(base + Offset(4.0 * scale, -9.0 * scale), 1.6 * scale, Paint()..color = const Color(0xFFFFF8E1));
  }

  void _drawStumpOrFallback(Canvas canvas, Offset base, double scale) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx + 2.5 * scale, base.dy + 2.0 * scale),
        width: 18.0 * scale,
        height: 8.0 * scale,
      ),
      Paint()..color = const Color(0x351A2312),
    );
    final ui.Image? img = assets.sprite('environment/prop_stump_mushrooms.png');
    if (img != null) {
      final double drawH = 24.0 * scale;
      final double drawW = drawH * (img.width / img.height);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(base.dx - drawW / 2, base.dy - drawH + 5.0, drawW, drawH),
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final RRect body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: base + Offset(0, -4.0 * scale), width: 14.0 * scale, height: 10.0 * scale),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF795548));
    canvas.drawRRect(body, ink);
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(0, -8.0 * scale), width: 13.0 * scale, height: 6.5 * scale),
      Paint()..color = const Color(0xFFD7B98E),
    );
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(0, -8.0 * scale), width: 13.0 * scale, height: 6.5 * scale),
      ink,
    );
    _paintMushroom(canvas, base + Offset(9.0 * scale, -1.0 * scale), ink);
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
    _scratchActiveIds.clear();
    for (final dom.MonsterEntity monster in engine.monsters) {
      if (monster.isAlive) {
        _scratchActiveIds.add(monster.id);
      }
    }

    // Remove slain monster components.
    _scratchRemoveIds.clear();
    for (final String id in _monsterComponents.keys) {
      if (!_scratchActiveIds.contains(id)) {
        _scratchRemoveIds.add(id);
      }
    }
    for (final String id in _scratchRemoveIds) {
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
  void onRemove() {
    _labelPainter.dispose();
    super.onRemove();
  }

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
  void onRemove() {
    _labelPainter.dispose();
    super.onRemove();
  }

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

class _WaterwayPalette {
  const _WaterwayPalette({
    required this.bank,
    required this.bankEdge,
    required this.waterDeep,
    required this.waterMid,
    required this.shimmer,
    required this.padFill,
    required this.padBloom,
    required this.reed,
    required this.isLava,
  });

  final Color bank;
  final Color bankEdge;
  final Color waterDeep;
  final Color waterMid;
  final Color shimmer;
  final Color padFill;
  final Color padBloom;
  final Color reed;
  final bool isLava;
}

class _WaterwayLayout {
  const _WaterwayLayout({
    required this.creekSamples,
    required this.pondCenter,
    required this.pondRadiusX,
    required this.pondRadiusY,
  });

  final List<Offset> creekSamples;
  final Offset? pondCenter;
  final double pondRadiusX;
  final double pondRadiusY;
}

enum _ExteriorPropKind {
  oakTree,
  pineTree,
  boulder,
  bush,
  stump,
}

class _ExteriorProp {
  const _ExteriorProp({
    required this.kind,
    required this.base,
    required this.scale,
  });

  final _ExteriorPropKind kind;
  final Offset base;
  final double scale;
}

/// Clickable Traveling Curio Wagon prop parked beside the central Plaza while
/// `engine.curioWagon.isVisiting` is `true` (zero per-frame allocations).
class _CurioWagonComponent extends PositionComponent with TapCallbacks {
  _CurioWagonComponent({
    required this.engine,
    required this.viewModel,
  }) : super(
          position: Vector2(
            engine.config.world.townCenter.x + 62.0,
            engine.config.world.townCenter.y + 8.0,
          ),
          size: Vector2(46.0, 38.0),
          anchor: Anchor.center,
          priority: 36,
        );

  final dom.SimulationEngine engine;
  final TownViewModel viewModel;

  double _animTime = 0.0;

  final Paint _shadowPaint = Paint()..color = const Color(0x55000000);
  final Paint _woodPaint = Paint()..color = const Color(0xFF6D4C41);
  final Paint _wheelPaint = Paint()..color = const Color(0xFF3E2723);
  final Paint _awningPaint = Paint()..color = const Color(0xFF7B1FA2);
  final Paint _stripePaint = Paint()..color = const Color(0xFFFFD54F);
  final Paint _lanternPaint = Paint()..color = const Color(0xFFFFF59D);
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2B1D12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
  }

  @override
  void render(Canvas canvas) {
    if (!engine.curioWagon.isVisiting) {
      return;
    }
    final double bob = math.sin(_animTime * 2.8) * 1.2;
    canvas.drawOval(
      const Rect.fromLTWH(4.0, 29.0, 38.0, 8.0),
      _shadowPaint,
    );

    canvas.save();
    canvas.translate(0.0, bob);

    // Wagon body.
    final RRect body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(6.0, 14.0, 34.0, 14.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(body, _woodPaint);
    canvas.drawRRect(body, _outlinePaint);

    // Striped amethyst & gold canopy.
    final Path canopy = Path()
      ..moveTo(3.0, 15.0)
      ..quadraticBezierTo(23.0, 0.0, 43.0, 15.0)
      ..close();
    canvas.drawPath(canopy, _awningPaint);
    canvas.drawRect(const Rect.fromLTWH(16.0, 7.0, 5.0, 8.0), _stripePaint);
    canvas.drawRect(const Rect.fromLTWH(27.0, 7.0, 5.0, 8.0), _stripePaint);
    canvas.drawPath(canopy, _outlinePaint);

    // Wooden wheels.
    canvas.drawCircle(const Offset(13.0, 29.0), 5.5, _wheelPaint);
    canvas.drawCircle(const Offset(13.0, 29.0), 5.5, _outlinePaint);
    canvas.drawCircle(const Offset(33.0, 29.0), 5.5, _wheelPaint);
    canvas.drawCircle(const Offset(33.0, 29.0), 5.5, _outlinePaint);

    // Glowing lantern pulse.
    final double glow = 0.65 + 0.30 * math.sin(_animTime * 6.0);
    _lanternPaint.color = const Color(0xFFFFF59D).withValues(alpha: glow);
    canvas.drawCircle(const Offset(40.0, 17.0), 3.2, _lanternPaint);
    canvas.restore();
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    if (!engine.curioWagon.isVisiting) {
      return false;
    }
    return super.containsLocalPoint(point);
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!engine.curioWagon.isVisiting) {
      return;
    }
    event.handled = true;
    viewModel.openCurioWagon();
  }
}
