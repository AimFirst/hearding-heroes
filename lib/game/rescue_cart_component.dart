import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// Invulnerable Inn Rescue Cart component transporting knocked-out heroes
/// safely back to the Inn & Cozy Tavern.
class RescueCartComponent extends PositionComponent {
  /// Creates the rescue cart component bound to [cart].
  RescueCartComponent({
    required this.cart,
    required this.assets,
  }) : super(
          position: Vector2(cart.position.x, cart.position.y),
          size: Vector2(44.0, 34.0),
          anchor: Anchor.center,
          priority: 55,
        );

  /// Domain rescue cart entity.
  final dom.RescueCartEntity cart;

  /// Preloaded sprite registry.
  final GameAssetRegistry assets;

  double _wheelAngle = 0.0;

  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _woodPaint = Paint()..color = const Color(0xFF8D6E63);
  final Paint _pillowPaint = Paint()..color = const Color(0xFFE57373);
  final Paint _crossPaint = Paint()..color = const Color(0xFFFFFFFF);
  final Paint _wheelPaint = Paint()..color = const Color(0xFF4E342E);
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2B1D12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(cart.position.x, cart.position.y);
    if (cart.state != dom.RescueCartState.idleAtInn) {
      _wheelAngle += dt * 10.0;
    }
  }

  @override
  void render(Canvas canvas) {
    if (cart.state == dom.RescueCartState.idleAtInn) {
      // Parked discreetly beside the Inn.
      return;
    }

    final ui.Image? sprite = assets.sprite('buildings/rescue_cart.png');
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      canvas.drawImageRect(
        sprite,
        src,
        Rect.fromLTWH(0, 0, size.x, size.y),
        _spritePaint,
      );
      return;
    }

    // Procedural fallback: cozy wooden cart with pillow bed & white cross.
    final RRect bed = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.0, 6.0, 36.0, 18.0),
      const Radius.circular(5.0),
    );
    canvas.drawRRect(bed, _woodPaint);
    canvas.drawRRect(bed, _outlinePaint);

    // Red cozy pillow/blanket inside cart.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8.0, 8.0, 26.0, 8.0),
        const Radius.circular(3.0),
      ),
      _pillowPaint,
    );

    // White cross emblem on side.
    canvas.drawRect(const Rect.fromLTWH(20.0, 16.0, 4.0, 8.0), _crossPaint);
    canvas.drawRect(const Rect.fromLTWH(18.0, 18.0, 8.0, 4.0), _crossPaint);

    // Spinning wooden wheels.
    _drawWheel(canvas, const Offset(12.0, 27.0));
    _drawWheel(canvas, const Offset(32.0, 27.0));
  }

  void _drawWheel(Canvas canvas, Offset center) {
    canvas.drawCircle(center, 5.5, _wheelPaint);
    canvas.drawCircle(center, 5.5, _outlinePaint);
    final double dx = math.cos(_wheelAngle) * 4.0;
    final double dy = math.sin(_wheelAngle) * 4.0;
    canvas.drawLine(
      Offset(center.dx - dx, center.dy - dy),
      Offset(center.dx + dx, center.dy + dy),
      _crossPaint,
    );
  }
}
