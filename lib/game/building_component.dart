import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// Renders a pre-placed town building with sprite-or-Canvas fallback and
/// tap inspection support.
class BuildingComponent extends PositionComponent with TapCallbacks {
  /// Creates a building component backed by [buildingState].
  BuildingComponent({
    required this.buildingState,
    required this.assets,
    required this.onTapBuilding,
    required this.isSelectedCallback,
    required this.occupantCountCallback,
  }) : super(
          position: Vector2(
            buildingState.position.x,
            buildingState.position.y,
          ),
          size: Vector2(
            buildingState.footprintWidthTiles * 64.0,
            buildingState.footprintHeightTiles * 64.0,
          ),
          anchor: Anchor.center,
          priority: 20,
        ) {
    _namePainter = TextPainter(
      text: TextSpan(
        text: buildingState.name,
        style: const TextStyle(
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

    _tierPainter = TextPainter(textDirection: TextDirection.ltr);
    _occupantPainter = TextPainter(textDirection: TextDirection.ltr);
    _updateTierText();
    _updateOccupantText(0);
  }

  /// Domain state for this building.
  final dom.BuildingState buildingState;

  /// Preloaded asset registry.
  final GameAssetRegistry assets;

  /// Callback invoked when the player taps this building.
  final void Function(String buildingId) onTapBuilding;

  /// Callback returning whether this building is currently selected.
  final bool Function(String buildingId) isSelectedCallback;

  /// Callback returning how many heroes are currently inside this building.
  final int Function(String buildingId) occupantCountCallback;

  late final TextPainter _namePainter;
  late final TextPainter _tierPainter;
  late final TextPainter _occupantPainter;
  int _cachedTier = -1;
  int _cachedOccupants = -1;

  final Paint _padPaint = Paint()..color = const Color(0x553B2F23);
  final Paint _selectionPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _roofPaint = Paint();
  final Paint _wallPaint = Paint()..color = const Color(0xFFF3E5AB);
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  final Paint _badgeBgPaint = Paint()..color = const Color(0xDD263238);
  final Paint _occupantBgPaint = Paint()..color = const Color(0xEE4A3316);
  final Paint _occupantBorderPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final Paint _occupantDotPaint = Paint()..color = const Color(0xFF69F0AE);

  @override
  void update(double dt) {
    super.update(dt);
    if (_cachedTier != buildingState.upgradeLevel) {
      _updateTierText();
    }
    final int occ = occupantCountCallback(buildingState.id);
    if (_cachedOccupants != occ) {
      _updateOccupantText(occ);
    }
  }

  @override
  void render(Canvas canvas) {
    final Rect bounds = Rect.fromLTWH(0, 0, size.x, size.y);
    final RRect pad = RRect.fromRectAndRadius(
      bounds.deflate(4.0),
      const Radius.circular(14.0),
    );
    canvas.drawRRect(pad, _padPaint);

    if (isSelectedCallback(buildingState.id)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds.deflate(1.0), const Radius.circular(16.0)),
        _selectionPaint,
      );
    }

    final ui.Image? sprite = assets.sprite('buildings/${buildingState.id}.png');
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final double maxW = size.x - 10.0;
      final double maxH = size.y - 10.0;
      final double aspect = sprite.width / sprite.height;
      double drawW = maxW;
      double drawH = drawW / aspect;
      if (drawH > maxH) {
        drawH = maxH;
        drawW = drawH * aspect;
      }
      final Rect dst = Rect.fromCenter(
        center: Offset(size.x / 2, size.y / 2 - 4.0),
        width: drawW,
        height: drawH,
      );
      canvas.drawImageRect(sprite, src, dst, _spritePaint);
    } else {
      _renderProceduralFallback(canvas, bounds);
    }

    // Label pill below sprite.
    final double pillW = _namePainter.width + 12.0;
    final RRect labelPill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 8.0),
        width: pillW,
        height: 16.0,
      ),
      const Radius.circular(6.0),
    );
    canvas.drawRRect(labelPill, _badgeBgPaint);
    _namePainter.paint(
      canvas,
      Offset(size.x / 2 - _namePainter.width / 2, size.y - 14.5),
    );

    if (buildingState.upgradeLevel > 0) {
      final double tierW = _tierPainter.width + 10.0;
      final RRect tierPill = RRect.fromRectAndRadius(
        Rect.fromLTWH(size.x - tierW - 6.0, 4.0, tierW, 16.0),
        const Radius.circular(6.0),
      );
      canvas.drawRRect(tierPill, _badgeBgPaint);
      _tierPainter.paint(
        canvas,
        Offset(size.x - _tierPainter.width - 11.0, 6.0),
      );
    }

    if (_cachedOccupants > 0) {
      final double occW = _occupantPainter.width + 18.0;
      final RRect occPill = RRect.fromRectAndRadius(
        Rect.fromLTWH(6.0, 4.0, occW, 16.0),
        const Radius.circular(8.0),
      );
      canvas.drawRRect(occPill, _occupantBgPaint);
      canvas.drawRRect(occPill, _occupantBorderPaint);
      canvas.drawCircle(const Offset(13.0, 12.0), 3.0, _occupantDotPaint);
      _occupantPainter.paint(canvas, const Offset(19.0, 5.5));
    }
  }

  void _renderProceduralFallback(Canvas canvas, Rect bounds) {
    final Color roofColor = switch (buildingState.id) {
      'inn_cozy_tavern' => const Color(0xFFD85A3A),
      'weapon_smithy' => const Color(0xFF5D6D7E),
      'apothecary' => const Color(0xFF2E8B8B),
      'warriors_hall' => const Color(0xFF2E5CB8),
      'mages_tower' => const Color(0xFF6C46A6),
      _ => const Color(0xFF8D6E63),
    };
    _roofPaint.color = roofColor;

    final Rect bodyRect = Rect.fromCenter(
      center: Offset(bounds.width / 2, bounds.height / 2 + 8.0),
      width: bounds.width * 0.68,
      height: bounds.height * 0.44,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(6.0)),
      _wallPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(6.0)),
      _outlinePaint,
    );

    final Path roof = Path()
      ..moveTo(bodyRect.left - 8.0, bodyRect.top + 4.0)
      ..lineTo(bounds.width / 2, bodyRect.top - bounds.height * 0.28)
      ..lineTo(bodyRect.right + 8.0, bodyRect.top + 4.0)
      ..close();
    canvas.drawPath(roof, _roofPaint);
    canvas.drawPath(roof, _outlinePaint);
  }

  void _updateTierText() {
    _cachedTier = buildingState.upgradeLevel;
    _tierPainter.text = TextSpan(
      text: 'Lv.${buildingState.upgradeLevel}',
      style: const TextStyle(
        color: Color(0xFFFFD54F),
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
      ),
    );
    _tierPainter.layout();
  }

  void _updateOccupantText(int count) {
    _cachedOccupants = count;
    _occupantPainter.text = TextSpan(
      text: '$count',
      style: const TextStyle(
        color: Color(0xFFFFE082),
        fontSize: 9.5,
        fontWeight: FontWeight.w900,
      ),
    );
    _occupantPainter.layout();
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapBuilding(buildingState.id);
  }
}
