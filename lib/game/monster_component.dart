import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// Renders an active Ring 1 monster with sprite-or-Canvas fallback, Frost Nova
/// ice tint, hit flash, HP bar, and animated Priority Bounty Flag banner.
class MonsterComponent extends PositionComponent with TapCallbacks {
  /// Creates a monster component bound to [monster].
  MonsterComponent({
    required this.monster,
    required this.assets,
    required this.onTapMonster,
    required this.isSelectedCallback,
  }) : super(
          position: Vector2(monster.position.x, monster.position.y),
          size: Vector2(46.0, 46.0),
          anchor: Anchor.center,
          priority: 35,
        );

  /// Domain monster entity.
  final dom.MonsterEntity monster;

  /// Preloaded sprite registry.
  final GameAssetRegistry assets;

  /// Callback invoked when tapped.
  final void Function(String monsterId) onTapMonster;

  /// Callback returning whether this monster is currently inspected.
  final bool Function(String monsterId) isSelectedCallback;

  double _animTime = 0.0;

  final Paint _shadowPaint = Paint()..color = const Color(0x55000000);
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _flashPaint = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(
      Color(0xFFFFFFFF),
      BlendMode.srcATop,
    );
  final Paint _icePaint = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(
      Color(0x9933C4FF),
      BlendMode.srcATop,
    );
  final Paint _selectionPaint = Paint()
    ..color = const Color(0xFFFF8A65)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _hpBgPaint = Paint()..color = const Color(0xBB1A1A1A);
  final Paint _hpFillPaint = Paint()..color = const Color(0xFFEF5350);
  final Paint _fillPaint = Paint();
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2B1D12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    position.setValues(monster.position.x, monster.position.y);
    priority = 30 + (monster.position.y * 0.02).round();
  }

  @override
  void render(Canvas canvas) {
    if (!monster.isAlive) {
      return;
    }
    final Offset center = Offset(size.x / 2, size.y / 2);

    if (isSelectedCallback(monster.id)) {
      canvas.drawCircle(
        Offset(center.dx, size.y - 6.0),
        20.0,
        _selectionPaint,
      );
    }

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, size.y - 5.0),
        width: 26.0,
        height: 8.0,
      ),
      _shadowPaint,
    );

    final Paint activePaint = monster.hitFlashRemaining > 0.0
        ? _flashPaint
        : (monster.isSlowed ? _icePaint : _spritePaint);

    final ui.Image? sprite =
        assets.sprite('monsters/${monster.archetypeId}.png');
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final double drawSize =
          monster.archetypeId == 'timber_wolf' ? 42.0 : 36.0;
      final Rect dst = Rect.fromCenter(
        center: Offset(center.dx, center.dy + 2.0),
        width: drawSize,
        height: drawSize,
      );
      canvas.drawImageRect(sprite, src, dst, activePaint);
    } else {
      _renderProceduralFallback(canvas, center);
    }

    // HP bar.
    const double barW = 30.0;
    const double barH = 4.0;
    final double left = (size.x - barW) / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 2.0, barW, barH),
        const Radius.circular(2.0),
      ),
      _hpBgPaint,
    );
    final double ratio =
        (monster.currentHp / monster.maxHp).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 2.0, barW * ratio, barH),
        const Radius.circular(2.0),
      ),
      _hpFillPaint,
    );

    // Animated Priority Bounty Flag banner overhead.
    if (monster.hasBountyFlag) {
      final double wave = math.sin(_animTime * 8.0) * 2.5;
      canvas.save();
      canvas.translate(center.dx, -2.0);
      _fillPaint.color = const Color(0xFF5D4037);
      canvas.drawRect(const Rect.fromLTWH(-1.0, -20.0, 2.0, 20.0), _fillPaint);
      final Path flag = Path()
        ..moveTo(1.0, -20.0)
        ..lineTo(18.0, -16.0 + wave)
        ..lineTo(1.0, -10.0)
        ..close();
      _fillPaint.color = const Color(0xFFFF9800);
      canvas.drawPath(flag, _fillPaint);
      canvas.drawPath(flag, _outlinePaint);
      canvas.restore();
    }
  }

  void _renderProceduralFallback(Canvas canvas, Offset center) {
    final Color baseColor = monster.hitFlashRemaining > 0.0
        ? const Color(0xFFFFFFFF)
        : (monster.isSlowed
            ? const Color(0xFF4FC3F7)
            : switch (monster.archetypeId) {
                'forest_slime' => const Color(0xFF4CAF50),
                'thorn_goblin' => const Color(0xFF7CB342),
                _ => const Color(0xFF90A4AE),
              });
    _fillPaint.color = baseColor;
    canvas.drawCircle(center, 14.0, _fillPaint);
    canvas.drawCircle(center, 14.0, _outlinePaint);
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapMonster(monster.id);
  }
}
