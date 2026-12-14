import 'dart:math' as math;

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

/// Unified `1600 x 1600` Flame diorama world rendering the walled town,
/// Perimeter Wilds camps, buildings, paper-doll heroes, monsters, Rescue Cart,
/// and bounded VFX.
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
  final List<_CampDecor> _campDecor = <_CampDecor>[];
  final List<_TreeDecor> _trees = <_TreeDecor>[];

  // Cached paints for zero per-frame allocation in render().
  final Paint _grassPaint = Paint()..color = const Color(0xFF7CB368);
  final Paint _grassPatchPaint = Paint()..color = const Color(0xFF6FA45C);
  final Paint _roadPaint = Paint()
    ..color = const Color(0xFFD7BE82)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 34.0;
  final Paint _townFloorPaint = Paint()..color = const Color(0xFFC8B99B);
  final Paint _tileGridPaint = Paint()
    ..color = const Color(0x227D6D54)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _wallPaint = Paint()..color = const Color(0xFF7B7D85);
  final Paint _wallTrimPaint = Paint()
    ..color = const Color(0xFF454954)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _campPadPaint = Paint()..color = const Color(0x555E4B32);
  final Paint _campRingPaint = Paint()
    ..color = const Color(0x448D6E63)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _treeCanopyPaint = Paint()..color = const Color(0xFF4B8B47);
  final Paint _treeShadowPaint = Paint()..color = const Color(0x33000000);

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

    // Cache monster camp labels & decorative perimeter trees.
    for (final dom.MonsterCamp camp in engine.camps) {
      final String label =
          engine.config.monsters[camp.monsterId]?.name ?? 'Wild Camp';
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xDDFFF3E0),
            fontSize: 10.0,
            fontWeight: FontWeight.w700,
            shadows: <Shadow>[
              Shadow(
                color: Color(0xFF000000),
                blurRadius: 2.0,
                offset: Offset(1, 1),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _campDecor.add(
        _CampDecor(
          position: Offset(camp.position.x, camp.position.y),
          labelPainter: tp,
        ),
      );
    }

    _generatePerimeterTrees();
    _syncMonsterComponents();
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
    final dom.WorldConfig w = engine.config.world;

    // 1. Unified 1600 x 1600 sunlit meadow backdrop.
    canvas.drawRect(Rect.fromLTWH(0, 0, w.width, w.height), _grassPaint);

    // Subtle meadow patches.
    canvas.drawCircle(const Offset(340, 620), 140, _grassPatchPaint);
    canvas.drawCircle(const Offset(1280, 520), 160, _grassPatchPaint);
    canvas.drawCircle(const Offset(420, 1340), 150, _grassPatchPaint);
    canvas.drawCircle(const Offset(1240, 1180), 130, _grassPatchPaint);

    // 2. Dirt trails from South & East Town Gates to Ring 1 Monster Camps.
    final Offset southGate = Offset(w.southGate.x, w.southGate.y);
    final Offset eastGate = Offset(w.eastGate.x, w.eastGate.y);
    canvas.drawLine(
      Offset(w.townCenter.x, w.townCenter.y),
      southGate,
      _roadPaint,
    );
    canvas.drawLine(
      Offset(w.townCenter.x, w.townCenter.y),
      eastGate,
      _roadPaint,
    );
    for (final _CampDecor camp in _campDecor) {
      final Offset gateway =
          camp.position.dy < 700 && camp.position.dx > 800
              ? eastGate
              : southGate;
      canvas.drawLine(gateway, camp.position, _roadPaint);
    }

    // 3. Central 512 x 512 Walled Town Courtyard & 8x8 tile grid.
    final Rect townRect = Rect.fromLTRB(
      w.townMinX,
      w.townMinY,
      w.townMaxX,
      w.townMaxY,
    );
    canvas.drawRect(townRect, _townFloorPaint);
    for (int i = 1; i < w.townGridSize; i++) {
      final double x = w.townMinX + i * w.tileSize;
      final double y = w.townMinY + i * w.tileSize;
      canvas.drawLine(Offset(x, w.townMinY), Offset(x, w.townMaxY), _tileGridPaint);
      canvas.drawLine(Offset(w.townMinX, y), Offset(w.townMaxX, y), _tileGridPaint);
    }

    // 4. Town Perimeter Walls with South Gate (800, 1056) & East Gate (1056, 800).
    const double wallT = 14.0;
    const double gateHalf = 36.0;
    // North wall
    _drawWallSegment(
      canvas,
      Rect.fromLTWH(w.townMinX - wallT / 2, w.townMinY - wallT / 2, 512 + wallT, wallT),
    );
    // West wall
    _drawWallSegment(
      canvas,
      Rect.fromLTWH(w.townMinX - wallT / 2, w.townMinY, wallT, 512),
    );
    // South wall (split at South Gate x = 800)
    _drawWallSegment(
      canvas,
      Rect.fromLTRB(
        w.townMinX - wallT / 2,
        w.townMaxY - wallT / 2,
        w.southGate.x - gateHalf,
        w.townMaxY + wallT / 2,
      ),
    );
    _drawWallSegment(
      canvas,
      Rect.fromLTRB(
        w.southGate.x + gateHalf,
        w.townMaxY - wallT / 2,
        w.townMaxX + wallT / 2,
        w.townMaxY + wallT / 2,
      ),
    );
    // East wall (split at East Gate y = 800)
    _drawWallSegment(
      canvas,
      Rect.fromLTRB(
        w.townMaxX - wallT / 2,
        w.townMinY - wallT / 2,
        w.townMaxX + wallT / 2,
        w.eastGate.y - gateHalf,
      ),
    );
    _drawWallSegment(
      canvas,
      Rect.fromLTRB(
        w.townMaxX - wallT / 2,
        w.eastGate.y + gateHalf,
        w.townMaxX + wallT / 2,
        w.townMaxY + wallT / 2,
      ),
    );

    // 5. Ring 1 Monster Camp pads & labels.
    for (final _CampDecor camp in _campDecor) {
      canvas.drawCircle(camp.position, 44.0, _campPadPaint);
      canvas.drawCircle(camp.position, 44.0, _campRingPaint);
      camp.labelPainter.paint(
        canvas,
        Offset(
          camp.position.dx - camp.labelPainter.width / 2,
          camp.position.dy + 48.0,
        ),
      );
    }

    // 6. Decorative Perimeter Wilds trees (well clear of camps and roads).
    for (final _TreeDecor tree in _trees) {
      canvas.drawCircle(
        tree.position + const Offset(4.0, 6.0),
        tree.radius,
        _treeShadowPaint,
      );
      canvas.drawCircle(tree.position, tree.radius, _treeCanopyPaint);
    }

    super.render(canvas);
  }

  void _drawWallSegment(Canvas canvas, Rect rect) {
    canvas.drawRect(rect, _wallPaint);
    canvas.drawRect(rect, _wallTrimPaint);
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

  void _generatePerimeterTrees() {
    final math.Random rng = math.Random(17);
    final dom.WorldConfig w = engine.config.world;
    for (int i = 0; i < 42; i++) {
      final double x = 60.0 + rng.nextDouble() * (w.width - 120.0);
      final double y = 60.0 + rng.nextDouble() * (w.height - 120.0);
      final dom.Vector2 candidate = dom.Vector2(x, y);
      // Keep out of town enclosure + margin.
      if (x >= w.townMinX - 64 &&
          x <= w.townMaxX + 64 &&
          y >= w.townMinY - 64 &&
          y <= w.townMaxY + 64) {
        continue;
      }
      // Keep clear of monster camps.
      bool nearCamp = false;
      for (final dom.MonsterCamp camp in engine.camps) {
        if (candidate.distanceTo(camp.position) < 95.0) {
          nearCamp = true;
          break;
        }
      }
      if (nearCamp) {
        continue;
      }
      _trees.add(
        _TreeDecor(
          position: Offset(x, y),
          radius: 14.0 + rng.nextDouble() * 10.0,
        ),
      );
    }
  }
}

class _CampDecor {
  const _CampDecor({
    required this.position,
    required this.labelPainter,
  });

  final Offset position;
  final TextPainter labelPainter;
}

class _TreeDecor {
  const _TreeDecor({
    required this.position,
    required this.radius,
  });

  final Offset position;
  final double radius;
}
