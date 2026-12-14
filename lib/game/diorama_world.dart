import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import '../state/town_view_model.dart';
import 'asset_registry.dart';
import 'building_component.dart';
import 'hero_paper_doll_component.dart';
import 'monster_component.dart';
import 'rescue_cart_component.dart';
import 'vfx_factory.dart';

/// Unified `1600 x 1600` Flame diorama world rendering the walled cobblestone
/// town, corner watchtowers, curved wilds trails, lush meadow, storybook trees,
/// monster camps, buildings, heroes, Rescue Cart, and bounded VFX.
class DioramaWorld extends World {
  /// Creates the diorama world backed by [engine] and [viewModel].
  DioramaWorld({
    required this.engine,
    required this.viewModel,
    required this.assets,
  });

  /// Pure-Dart domain simulation engine.
  final dom.SimulationEngine engine;

  /// Reactive UI view-model for selection callbacks.
  final TownViewModel viewModel;

  /// Preloaded sprite and shader registry.
  final GameAssetRegistry assets;

  late final VfxFactory _vfx;
  final Map<String, MonsterComponent> _monsterComponents =
      <String, MonsterComponent>{};
  ui.Picture? _worldPicture;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _vfx = VfxFactory(this);

    // Pre-place town buildings.
    for (final dom.BuildingState b in engine.buildings.values) {
      await add(
        BuildingComponent(
          buildingState: b,
          assets: assets,
          onTapBuilding: viewModel.selectBuilding,
          isSelectedCallback: (String id) =>
              viewModel.selectionType == SelectionType.building &&
              viewModel.selectedId == id,
          occupantCountCallback: (String id) => engine.heroes
              .where((dom.HeroEntity h) => h.insideBuildingId == id)
              .length,
        ),
      );
    }

    // Add persistent starter heroes.
    for (final dom.HeroEntity hero in engine.heroes) {
      await add(
        HeroPaperDollComponent(
          hero: hero,
          assets: assets,
          onTapHero: viewModel.selectHero,
          isSelectedCallback: (String id) =>
              viewModel.selectionType == SelectionType.hero &&
              viewModel.selectedId == id,
        ),
      );
    }

    // Add invulnerable Inn Rescue Cart.
    await add(
      RescueCartComponent(
        cart: engine.rescueCart,
        assets: assets,
      ),
    );

    // Overhead timber gatehouse arches so heroes walk underneath them.
    await add(_GateArchOverlayComponent(worldConfig: engine.config.world));

    // Pre-bake static terrain, walls, corner towers, plaza, camps & trees once.
    _worldPicture = _recordStaticWorldPicture();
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
    _syncMonsterComponents();
    final List<dom.SimulationEvent> events = engine.drainEvents();
    for (final dom.SimulationEvent ev in events) {
      _vfx.emitForEvent(ev);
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

    _paintMeadowTerrain(canvas, w);
    _paintCurvedWildsTrails(canvas, w);
    _paintTownCourtyard(canvas, w);
    _paintMonsterCamps(canvas);
    _paintTownWallsAndTowers(canvas, w);
    _paintPlazaWell(canvas, Offset(w.townCenter.x, w.townCenter.y));
    _paintPerimeterTrees(canvas, w);

    return recorder.endRecording();
  }

  void _paintMeadowTerrain(Canvas canvas, dom.WorldConfig w) {
    // Rich sunlit meadow base.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.width, w.height),
      Paint()..color = const Color(0xFF72AA5C),
    );

    // Soft organic sunlit clearings and shaded groves.
    final math.Random rng = math.Random(29);
    final Paint sunlitPaint = Paint()..color = const Color(0x3895CC72);
    final Paint shadePaint = Paint()..color = const Color(0x2E4E7F3E);
    for (int i = 0; i < 18; i++) {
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
      ..color = const Color(0xFF538642)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final Paint brightTuftPaint = Paint()
      ..color = const Color(0xFF8CC46D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 240; i++) {
      final double x = 24.0 + rng.nextDouble() * (w.width - 48.0);
      final double y = 24.0 + rng.nextDouble() * (w.height - 48.0);
      if (x >= w.townMinX - 18 &&
          x <= w.townMaxX + 18 &&
          y >= w.townMinY - 18 &&
          y <= w.townMaxY + 18) {
        continue;
      }
      final Paint p = i % 3 == 0 ? brightTuftPaint : tuftPaint;
      canvas.drawLine(Offset(x, y), Offset(x - 3.5, y - 6.0), p);
      canvas.drawLine(Offset(x, y), Offset(x + 0.5, y - 7.0), p);
      canvas.drawLine(Offset(x, y), Offset(x + 4.0, y - 5.5), p);
    }

    // Tiny wildflower clusters (daisies, buttercups, lavender).
    final List<Color> petalColors = <Color>[
      const Color(0xFFFFF8E1),
      const Color(0xFFFFD54F),
      const Color(0xFFE1BEE7),
    ];
    final Paint petalPaint = Paint();
    final Paint centerPaint = Paint()..color = const Color(0xFFFFB300);
    for (int i = 0; i < 95; i++) {
      final double x = 36.0 + rng.nextDouble() * (w.width - 72.0);
      final double y = 36.0 + rng.nextDouble() * (w.height - 72.0);
      if (x >= w.townMinX - 24 &&
          x <= w.townMaxX + 24 &&
          y >= w.townMinY - 24 &&
          y <= w.townMaxY + 24) {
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

  void _paintCurvedWildsTrails(Canvas canvas, dom.WorldConfig w) {
    final Offset southGate = Offset(w.southGate.x, w.southGate.y);
    final Offset eastGate = Offset(w.eastGate.x, w.eastGate.y);

    final Path trails = Path()
      // South Gate -> Slime Camp (650, 1250)
      ..moveTo(southGate.dx, southGate.dy)
      ..quadraticBezierTo(785, 1170, 650, 1250)
      // South Gate -> Goblin Camp (950, 1250)
      ..moveTo(southGate.dx, southGate.dy)
      ..quadraticBezierTo(820, 1170, 950, 1250)
      // Goblin Camp -> SE Wolf Camp (1300, 1300)
      ..moveTo(950, 1250)
      ..quadraticBezierTo(1140, 1310, 1300, 1300)
      // Slime Camp -> curving smoothly AROUND SW wall corner up to NW Wolf Camp (300, 300)
      ..moveTo(650, 1250)
      ..cubicTo(420, 1210, 390, 820, 300, 300)
      // East Gate -> curving south to SE Wolves & north around NE corner
      ..moveTo(eastGate.dx, eastGate.dy)
      ..quadraticBezierTo(1230, 840, 1300, 1300)
      ..moveTo(eastGate.dx, eastGate.dy)
      ..cubicTo(1210, 640, 1160, 410, 300, 300);

    // Outer earthy shoulder
    canvas.drawPath(
      trails,
      Paint()
        ..color = const Color(0xFFB5965E)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 38.0,
    );
    // Warm sunlit dirt path
    canvas.drawPath(
      trails,
      Paint()
        ..color = const Color(0xFFD9BE87)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 28.0,
    );
    // Subtle lighter worn center track
    canvas.drawPath(
      trails,
      Paint()
        ..color = const Color(0xFFE6CE9B)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 12.0,
    );
  }

  void _paintTownCourtyard(Canvas canvas, dom.WorldConfig w) {
    final Rect townRect = Rect.fromLTRB(
      w.townMinX,
      w.townMinY,
      w.townMaxX,
      w.townMaxY,
    );

    // Warm sandy mortar base inside town enclosure.
    canvas.drawRect(townRect, Paint()..color = const Color(0xFFCBB894));

    // Hand-laid cobblestone pavers across the courtyard.
    final math.Random rng = math.Random(73);
    final List<Color> stoneTones = <Color>[
      const Color(0xFFD6C7A9),
      const Color(0xFFC2B295),
      const Color(0xFFDFD2B6),
      const Color(0xFFB8A88D),
    ];
    final Paint paverFill = Paint();
    final Paint paverStroke = Paint()
      ..color = const Color(0x446E5D47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double y = w.townMinY + 14.0; y < w.townMaxY - 12.0; y += 22.0) {
      final double rowShift = ((y ~/ 22).isEven ? 0.0 : 11.0);
      for (double x = w.townMinX + 14.0 + rowShift;
          x < w.townMaxX - 16.0;
          x += 24.0) {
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

    // Worn stone walkways linking central plaza (800, 800) to buildings & gates.
    final Offset center = Offset(w.townCenter.x, w.townCenter.y);
    final Path walkways = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(w.southGate.x, w.southGate.y)
      ..moveTo(center.dx, center.dy)
      ..lineTo(w.eastGate.x, w.eastGate.y);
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

    // Central circular plaza stone apron.
    canvas.drawCircle(center, 66.0, Paint()..color = const Color(0x66A9997D));
    canvas.drawCircle(center, 58.0, Paint()..color = const Color(0xFFD9CBAF));
    canvas.drawCircle(
      center,
      58.0,
      Paint()
        ..color = const Color(0xFF8C7A60)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _paintPlazaWell(Canvas canvas, Offset center) {
    // Bottom-right cast shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(6.0, 8.0),
        width: 44.0,
        height: 26.0,
      ),
      Paint()..color = const Color(0x441B140E),
    );

    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Stone well rim & cool blue water.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 4.0),
        width: 34.0,
        height: 22.0,
      ),
      Paint()..color = const Color(0xFF9E9890),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 4.0),
        width: 34.0,
        height: 22.0,
      ),
      ink,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 2.0),
        width: 24.0,
        height: 14.0,
      ),
      Paint()..color = const Color(0xFF4FC3F7),
    );

    // Wooden support posts & terracotta rooflet.
    final Paint wood = Paint()..color = const Color(0xFF795548);
    canvas.drawRect(
      Rect.fromLTWH(center.dx - 13.0, center.dy - 14.0, 3.5, 16.0),
      wood,
    );
    canvas.drawRect(
      Rect.fromLTWH(center.dx + 9.5, center.dy - 14.0, 3.5, 16.0),
      wood,
    );
    final Path roof = Path()
      ..moveTo(center.dx - 18.0, center.dy - 11.0)
      ..lineTo(center.dx, center.dy - 26.0)
      ..lineTo(center.dx + 18.0, center.dy - 11.0)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFD85A3A));
    canvas.drawPath(roof, ink);
  }

  void _paintTownWallsAndTowers(Canvas canvas, dom.WorldConfig w) {
    const double wallHalf = 9.0;
    const double gateHalf = 38.0;

    final List<Rect> wallSegments = <Rect>[
      // North wall
      Rect.fromLTRB(
        w.townMinX - wallHalf,
        w.townMinY - wallHalf,
        w.townMaxX + wallHalf,
        w.townMinY + wallHalf,
      ),
      // West wall
      Rect.fromLTRB(
        w.townMinX - wallHalf,
        w.townMinY,
        w.townMinX + wallHalf,
        w.townMaxY,
      ),
      // South wall left & right of South Gate
      Rect.fromLTRB(
        w.townMinX - wallHalf,
        w.townMaxY - wallHalf,
        w.southGate.x - gateHalf,
        w.townMaxY + wallHalf,
      ),
      Rect.fromLTRB(
        w.southGate.x + gateHalf,
        w.townMaxY - wallHalf,
        w.townMaxX + wallHalf,
        w.townMaxY + wallHalf,
      ),
      // East wall top & bottom of East Gate
      Rect.fromLTRB(
        w.townMaxX - wallHalf,
        w.townMinY - wallHalf,
        w.townMaxX + wallHalf,
        w.eastGate.y - gateHalf,
      ),
      Rect.fromLTRB(
        w.townMaxX - wallHalf,
        w.eastGate.y + gateHalf,
        w.townMaxX + wallHalf,
        w.townMaxY + wallHalf,
      ),
    ];

    final Paint shadowPaint = Paint()..color = const Color(0x401E1710);
    final Paint frontFacePaint = Paint()..color = const Color(0xFF726D68);
    final Paint topParapetPaint = Paint()..color = const Color(0xFFB8B0A5);
    final Paint merlonPaint = Paint()..color = const Color(0xFFCEC7BC);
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
      // Vertical south-facing stone drop face below the parapet.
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

      // Parapet walkway top.
      canvas.drawRect(seg, topParapetPaint);
      canvas.drawRect(seg, inkPaint);

      // Periodic stone battlements along the parapet.
      if (horizontal) {
        for (double x = seg.left + 12.0; x < seg.right - 16.0; x += 28.0) {
          final Rect merlon = Rect.fromLTWH(x, seg.top + 2.0, 12.0, 7.0);
          canvas.drawRect(merlon, merlonPaint);
          canvas.drawRect(merlon, inkPaint);
        }
      } else {
        for (double y = seg.top + 12.0; y < seg.bottom - 16.0; y += 28.0) {
          final Rect merlon = Rect.fromLTWH(seg.left + 2.0, y, 7.0, 12.0);
          canvas.drawRect(merlon, merlonPaint);
          canvas.drawRect(merlon, inkPaint);
        }
      }
    }

    // 3. Gatehouse stone piers + warm glowing lanterns flanking South & East Gates.
    _paintGatePiers(
      canvas,
      Offset(w.southGate.x - gateHalf, w.southGate.y),
      Offset(w.southGate.x + gateHalf, w.southGate.y),
    );
    _paintGatePiers(
      canvas,
      Offset(w.eastGate.x, w.eastGate.y - gateHalf),
      Offset(w.eastGate.x, w.eastGate.y + gateHalf),
    );

    // 4. Four Corner Watchtowers with terracotta conical roofs.
    for (final Offset corner in <Offset>[
      Offset(w.townMinX, w.townMinY),
      Offset(w.townMaxX, w.townMinY),
      Offset(w.townMinX, w.townMaxY),
      Offset(w.townMaxX, w.townMaxY),
    ]) {
      _paintCornerTower(canvas, corner);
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

  void _paintCornerTower(Canvas canvas, Offset center) {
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

    // Terracotta shingle conical roof matching Inn & Cozy Tavern.
    final Path roof = Path()
      ..moveTo(center.dx - 21.0, center.dy - 4.0)
      ..lineTo(center.dx, center.dy - 30.0)
      ..lineTo(center.dx + 21.0, center.dy - 4.0)
      ..quadraticBezierTo(center.dx, center.dy + 3.0, center.dx - 21.0, center.dy - 4.0)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFD15638));
    canvas.drawPath(roof, ink);

    // Roof highlight facet on top-left slope.
    final Path highlight = Path()
      ..moveTo(center.dx - 15.0, center.dy - 5.0)
      ..lineTo(center.dx, center.dy - 26.0)
      ..lineTo(center.dx - 2.0, center.dy - 4.0)
      ..close();
    canvas.drawPath(highlight, Paint()..color = const Color(0x38FFE0B2));
  }

  void _paintMonsterCamps(Canvas canvas) {
    final Paint dirtClearing = Paint()..color = const Color(0x706D563B);
    final Paint clearingEdge = Paint()
      ..color = const Color(0x504E3D28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final Paint ink = Paint()
      ..color = const Color(0xFF2D1E12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    for (final dom.MonsterCamp camp in engine.camps) {
      final Offset c = Offset(camp.position.x, camp.position.y);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 92.0, height: 74.0),
        dirtClearing,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 92.0, height: 74.0),
        clearingEdge,
      );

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
      final String label =
          engine.config.monsters[camp.monsterId]?.name ?? 'Wild Camp';
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xEEFFF8E1),
            fontSize: 10.0,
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

  void _paintPerimeterTrees(Canvas canvas, dom.WorldConfig w) {
    final math.Random rng = math.Random(17);
    final List<Offset> placed = <Offset>[];

    for (int i = 0; i < 65; i++) {
      final double x = 56.0 + rng.nextDouble() * (w.width - 112.0);
      final double y = 56.0 + rng.nextDouble() * (w.height - 112.0);
      // Keep well clear of town enclosure + perimeter walls/towers.
      if (x >= w.townMinX - 58 &&
          x <= w.townMaxX + 58 &&
          y >= w.townMinY - 58 &&
          y <= w.townMaxY + 58) {
        continue;
      }
      // Keep clear of monster camps.
      bool blocked = false;
      final dom.Vector2 candidate = dom.Vector2(x, y);
      for (final dom.MonsterCamp camp in engine.camps) {
        if (candidate.distanceTo(camp.position) < 96.0) {
          blocked = true;
          break;
        }
      }
      // Keep clear of South & East gate approaches and other trees.
      if (candidate.distanceTo(w.southGate) < 90.0 ||
          candidate.distanceTo(w.eastGate) < 90.0) {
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
      if (i % 3 == 0) {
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

/// Renders overhead timber gatehouse beams above South and East Gates so
/// heroes visibly pass underneath the archways.
class _GateArchOverlayComponent extends PositionComponent {
  _GateArchOverlayComponent({required this.worldConfig}) : super(priority: 62);

  final dom.WorldConfig worldConfig;

  final Paint _beamPaint = Paint()..color = const Color(0xFF6D4C41);
  final Paint _roofPaint = Paint()..color = const Color(0xFFC85436);
  final Paint _inkPaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;

  @override
  void render(Canvas canvas) {
    // South Gate overhead timber arch.
    final Offset sg = Offset(worldConfig.southGate.x, worldConfig.southGate.y);
    final Rect southBeam = Rect.fromCenter(
      center: sg + const Offset(0, -14.0),
      width: 78.0,
      height: 11.0,
    );
    canvas.drawRect(southBeam, _roofPaint);
    canvas.drawRect(southBeam, _inkPaint);

    // East Gate overhead timber arch.
    final Offset eg = Offset(worldConfig.eastGate.x, worldConfig.eastGate.y);
    final Rect eastBeam = Rect.fromCenter(
      center: eg + const Offset(0, -14.0),
      width: 14.0,
      height: 76.0,
    );
    canvas.drawRect(eastBeam, _beamPaint);
    canvas.drawRect(eastBeam, _inkPaint);
  }
}
