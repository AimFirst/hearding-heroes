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
  final Paint _frostTickPaint = Paint()
    ..color = const Color(0xCC80D8FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _goldenAuraPaint = Paint()
    ..color = const Color(0xBBFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4;
  final Paint _goldenSparklePaint = Paint()
    ..color = const Color(0xFFFFF59D)
    ..style = PaintingStyle.fill;
  final Paint _escapeBarPaint = Paint()..color = const Color(0xFFFFCA28);
  final Paint _siegeAuraPaint = Paint()
    ..color = const Color(0xCCEF5350)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.8;
  final Paint _siegeBadgeBgPaint = Paint()..color = const Color(0xDD4E1212);
  final Paint _siegeBadgeBorderPaint = Paint()
    ..color = const Color(0xFFFF8A80)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  TextPainter? _cachedSiegeBadgePainter;
  int _cachedSiegeRank = -1;

  @override
  void onRemove() {
    _cachedSiegeBadgePainter?.dispose();
    _cachedSiegeBadgePainter = null;
    super.onRemove();
  }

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
    final double vScale = monster.visualScale;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, size.y - 5.0),
        width: 26.0 * vScale,
        height: 8.0 * vScale,
      ),
      _shadowPaint,
    );

    if (monster.isSiegeBoss) {
      final double pulse = 0.55 + 0.40 * math.sin(_animTime * 6.0);
      _siegeAuraPaint.color = const Color(0xFFEF5350).withValues(alpha: pulse);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 6.0),
          width: 40.0 * vScale,
          height: 16.0 * vScale,
        ),
        _siegeAuraPaint,
      );
      if (_cachedSiegeRank != monster.siegeRank ||
          _cachedSiegeBadgePainter == null) {
        _cachedSiegeBadgePainter?.dispose();
        _cachedSiegeRank = monster.siegeRank;
        _cachedSiegeBadgePainter = TextPainter(
          text: TextSpan(
            text: 'SIEGE R${monster.siegeRank}',
            style: const TextStyle(
              color: Color(0xFFFFCDD2),
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      }
      final TextPainter tp = _cachedSiegeBadgePainter!;
      final Rect badgeRect = Rect.fromCenter(
        center: Offset(center.dx, -17.0),
        width: tp.width + 10.0,
        height: tp.height + 4.0,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(5.0)),
        _siegeBadgeBgPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(5.0)),
        _siegeBadgeBorderPaint,
      );
      tp.paint(
        canvas,
        Offset(center.dx - tp.width / 2, -17.0 - tp.height / 2),
      );
    }

    if (monster.isGoldenSighting) {
      final double pulse = 0.55 + 0.35 * math.sin(_animTime * 5.2);
      _goldenAuraPaint.color = const Color(0xFFFFD54F).withValues(alpha: pulse);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 6.0),
          width: 36.0 * vScale,
          height: 14.0 * vScale,
        ),
        _goldenAuraPaint,
      );
      for (int i = 0; i < 4; i++) {
        final double a = _animTime * 3.0 + i * (math.pi / 2.0);
        canvas.drawCircle(
          Offset(
            center.dx + math.cos(a) * 18.0 * vScale,
            center.dy + math.sin(a) * 12.0 * vScale - 2.0,
          ),
          2.0,
          _goldenSparklePaint,
        );
      }
    }

    if (monster.hasThorns) {
      _frostTickPaint.color = const Color(0xFF66BB6A);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 6.0),
          width: 34.0 * vScale,
          height: 14.0 * vScale,
        ),
        _frostTickPaint,
      );
      _frostTickPaint.color = const Color(0xCC80D8FF);
    }

    if (monster.isMarked) {
      _selectionPaint.color = const Color(0xFFE53935);
      canvas.drawCircle(center, 18.0 * vScale, _selectionPaint);
      _selectionPaint.color = const Color(0xFFFF8A65);
    }

    if (monster.isSlowed) {
      for (int i = 0; i < 4; i++) {
        final double a = _animTime * 2.2 + i * (math.pi / 2.0);
        final Offset p = Offset(
          center.dx + math.cos(a) * 16.0,
          size.y - 6.0 + math.sin(a) * 5.0,
        );
        canvas.drawLine(p + const Offset(-2.5, 0), p + const Offset(2.5, 0), _frostTickPaint);
        canvas.drawLine(p + const Offset(0, -2.5), p + const Offset(0, 2.5), _frostTickPaint);
      }
    }

    final Paint activePaint = monster.hitFlashRemaining > 0.0
        ? _flashPaint
        : (monster.isSlowed ? _icePaint : _spritePaint);

    // Subtle alive bob/squish, attack lunge, and hit recoil.
    final double wobbleSpeed = monster.isSlowed ? 2.5 : 6.0;
    final double wobble = math.sin(_animTime * wobbleSpeed);
    double scaleX = 1.0 + (monster.archetypeId == 'forest_slime' ? wobble * 0.07 : 0.0);
    double scaleY = 1.0 - (monster.archetypeId == 'forest_slime' ? wobble * 0.07 : 0.0);
    final double bobY = monster.archetypeId == 'forest_slime'
        ? 0.0
        : -wobble.abs() * (monster.archetypeId == 'thorn_goblin' ? 2.5 : 1.5);

    double lungeX = 0.0;
    double lungeY = 0.0;
    if (monster.attackLungeRemaining > 0.0) {
      final double t =
          (1.0 - monster.attackLungeRemaining / 0.20).clamp(0.0, 1.0);
      final double pulse = math.sin(t * math.pi);
      lungeX = monster.attackDirection.x * 12.0 * pulse;
      lungeY = monster.attackDirection.y * 12.0 * pulse;
      scaleX += 0.12 * pulse;
      scaleY -= 0.08 * pulse;
    }

    double shakeX = 0.0;
    if (monster.hitRecoilRemaining > 0.0) {
      final double s = (monster.hitRecoilRemaining / 0.14).clamp(0.0, 1.0);
      shakeX = math.sin(_animTime * 65.0) * 3.5 * s;
      scaleX += 0.09 * s;
      scaleY -= 0.09 * s;
    }

    canvas.save();
    canvas.translate(center.dx + lungeX + shakeX, center.dy + 2.0 + bobY + lungeY);
    if (monster.attackDirection.x > 0.1) {
      canvas.scale(-1.0, 1.0);
    }
    canvas.scale(scaleX * vScale, scaleY * vScale);

    final ui.Image? sprite =
        assets.sprite('monsters/${monster.archetypeId}.png');
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final double drawSize = switch (monster.archetypeId) {
        'deep_swamp_hydra' || 'glacial_wyrm' => 46.0,
        'timber_wolf' ||
        'moss_golem' ||
        'mire_lurker_shaman' ||
        'briar_dreadknight' ||
        'forest_boar_alpha' ||
        'gilded_goblin' =>
          42.0,
        'golden_slime' => 38.0,
        _ => 36.0,
      };
      final Rect dst = Rect.fromCenter(
        center: Offset.zero,
        width: drawSize,
        height: drawSize,
      );
      canvas.drawImageRect(sprite, src, dst, activePaint);
    } else {
      _renderProceduralFallback(canvas, Offset.zero);
    }

    canvas.restore();

    if (monster.isElite) {
      // Gold Elite crest diamond overhead.
      final Path crown = Path()
        ..moveTo(center.dx - 7.0, -4.0)
        ..lineTo(center.dx - 4.0, -11.0)
        ..lineTo(center.dx, -6.0)
        ..lineTo(center.dx + 4.0, -11.0)
        ..lineTo(center.dx + 7.0, -4.0)
        ..close();
      _fillPaint.color = const Color(0xFFFFCA28);
      canvas.drawPath(crown, _fillPaint);
      canvas.drawPath(crown, _outlinePaint);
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

    if (monster.isGoldenSighting && monster.escapeTimerTotal > 0.0) {
      final double escapeRatio =
          (monster.escapeTimerRemaining / monster.escapeTimerTotal)
              .clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 7.0, barW, 2.6),
          const Radius.circular(1.3),
        ),
        _hpBgPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 7.0, barW * escapeRatio, 2.6),
          const Radius.circular(1.3),
        ),
        _escapeBarPaint,
      );
    }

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
    if (monster.hitFlashRemaining > 0.0) {
      _fillPaint.color = const Color(0xFFFFFFFF);
      canvas.drawCircle(center, 15.0, _fillPaint);
      canvas.drawCircle(center, 15.0, _outlinePaint);
      return;
    }

    switch (monster.archetypeId) {
      case 'golden_slime':
        _fillPaint.color = const Color(0xFFFFD54F);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 2), width: 28, height: 22),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 2), width: 28, height: 22),
          _outlinePaint,
        );
        _fillPaint.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(center + const Offset(-5, -3), 3.0, _fillPaint);
      case 'gilded_goblin':
        _fillPaint.color = const Color(0xFFFFB300);
        canvas.drawCircle(center, 12.5, _fillPaint);
        canvas.drawCircle(center, 12.5, _outlinePaint);
        _fillPaint.color = const Color(0xFF8D6E63);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(9, 4), width: 12, height: 10),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(9, 4), width: 12, height: 10),
          _outlinePaint,
        );
      case 'starlight_stag':
        // Graceful golden-cream celestial stag with glowing crystal antlers.
        _fillPaint.color = const Color(0xFFFFF3C4);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(2, 5), width: 26, height: 15),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(2, 5), width: 26, height: 15),
          _outlinePaint,
        );
        canvas.drawLine(center + const Offset(-7, 10), center + const Offset(-8, 16), _outlinePaint);
        canvas.drawLine(center + const Offset(7, 10), center + const Offset(8, 16), _outlinePaint);
        canvas.drawCircle(center + const Offset(-8, -6), 7.5, _fillPaint);
        canvas.drawCircle(center + const Offset(-8, -6), 7.5, _outlinePaint);
        _goldenAuraPaint.color = const Color(0xFFFFE082);
        canvas.drawLine(center + const Offset(-10, -12), center + const Offset(-16, -24), _goldenAuraPaint);
        canvas.drawLine(center + const Offset(-13, -18), center + const Offset(-19, -17), _goldenAuraPaint);
        canvas.drawLine(center + const Offset(-5, -12), center + const Offset(1, -24), _goldenAuraPaint);
        canvas.drawLine(center + const Offset(-2, -18), center + const Offset(4, -17), _goldenAuraPaint);
        _fillPaint.color = const Color(0xFF4FC3F7);
        canvas.drawCircle(center + const Offset(-10, -7), 1.8, _fillPaint);
        _fillPaint.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(center + const Offset(-16, -24), 2.1, _fillPaint);
        canvas.drawCircle(center + const Offset(1, -24), 2.1, _fillPaint);
      case 'moss_golem':
        // Chunky mossy stone torso with glowing emerald eyes and shoulder mushrooms.
        _fillPaint.color = const Color(0xFF8D857B);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center + const Offset(0, 2), width: 30.0, height: 26.0),
            const Radius.circular(8.0),
          ),
          _fillPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center + const Offset(0, 2), width: 30.0, height: 26.0),
            const Radius.circular(8.0),
          ),
          _outlinePaint,
        );
        _fillPaint.color = const Color(0xFF66BB6A);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, -9.0), width: 24, height: 10),
          _fillPaint,
        );
        _fillPaint.color = const Color(0xFF69F0AE);
        canvas.drawCircle(center + const Offset(-5, -1.5), 2.5, _fillPaint);
        canvas.drawCircle(center + const Offset(5, -1.5), 2.5, _fillPaint);
        _fillPaint.color = const Color(0xFFE53935);
        canvas.drawCircle(center + const Offset(-7, -13), 3.0, _fillPaint);
        canvas.drawCircle(center + const Offset(8, -12), 2.5, _fillPaint);
      case 'mire_lurker_shaman':
        // Tattered bog cloak, horned driftwood mask & glowing totem orb.
        _fillPaint.color = const Color(0xFF2E6F5E);
        final Path cloak = Path()
          ..moveTo(center.dx - 13, center.dy + 14)
          ..lineTo(center.dx - 9, center.dy - 6)
          ..lineTo(center.dx + 9, center.dy - 6)
          ..lineTo(center.dx + 13, center.dy + 14)
          ..close();
        canvas.drawPath(cloak, _fillPaint);
        canvas.drawPath(cloak, _outlinePaint);
        _fillPaint.color = const Color(0xFF8D6E63);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, -5), width: 18, height: 20),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, -5), width: 18, height: 20),
          _outlinePaint,
        );
        _fillPaint.color = const Color(0xFFFFCA28);
        canvas.drawCircle(center + const Offset(-3.5, -5), 2.2, _fillPaint);
        canvas.drawCircle(center + const Offset(3.5, -5), 2.2, _fillPaint);
        canvas.drawLine(
          center + const Offset(-14, 12),
          center + const Offset(-14, -10),
          _outlinePaint,
        );
        _fillPaint.color = const Color(0xFF64FFDA);
        canvas.drawCircle(center + const Offset(-14, -11), 3.8, _fillPaint);
      case 'deep_swamp_hydra':
        // Coiled three-headed emerald-teal swamp serpent.
        _fillPaint.color = const Color(0xFF26897E);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 7), width: 32, height: 16),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 7), width: 32, height: 16),
          _outlinePaint,
        );
        for (final Offset hp in const <Offset>[
          Offset(-11, -6),
          Offset(0, -11),
          Offset(11, -6),
        ]) {
          canvas.drawLine(center + const Offset(0, 5), center + hp, _outlinePaint);
          canvas.drawCircle(center + hp, 6.0, _fillPaint);
          canvas.drawCircle(center + hp, 6.0, _outlinePaint);
        }
        _fillPaint.color = const Color(0xFFFFB74D);
        canvas.drawCircle(center + const Offset(-11, -6.5), 1.6, _fillPaint);
        canvas.drawCircle(center + const Offset(0, -11.5), 1.8, _fillPaint);
        canvas.drawCircle(center + const Offset(11, -6.5), 1.6, _fillPaint);
      case 'briar_dreadknight':
        // Horned dark-iron helm, royal-violet visor & thorn greatsword.
        _fillPaint.color = const Color(0xFF4B3D52);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center + const Offset(0, 2), width: 24, height: 26),
            const Radius.circular(6.0),
          ),
          _fillPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center + const Offset(0, 2), width: 24, height: 26),
            const Radius.circular(6.0),
          ),
          _outlinePaint,
        );
        _fillPaint.color = const Color(0xFFEA80FC);
        canvas.drawRect(
          Rect.fromCenter(center: center + const Offset(0, -4), width: 12, height: 3.2),
          _fillPaint,
        );
        _fillPaint.color = const Color(0xFFB0BEC5);
        canvas.drawRect(
          Rect.fromCenter(center: center + const Offset(-15, -2), width: 4.5, height: 22),
          _fillPaint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: center + const Offset(-15, -2), width: 4.5, height: 22),
          _outlinePaint,
        );
      case 'glacial_wyrm':
        // Crystalline frosty sky-blue dragon silhouette with dorsal spines & cyan eyes.
        _fillPaint.color = const Color(0xFF81D4FA);
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 3), width: 32, height: 20),
          _fillPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: center + const Offset(0, 3), width: 32, height: 20),
          _outlinePaint,
        );
        final Path hornL = Path()
          ..moveTo(center.dx - 11, center.dy - 6)
          ..lineTo(center.dx - 15, center.dy - 17)
          ..lineTo(center.dx - 5, center.dy - 8)
          ..close();
        final Path hornR = Path()
          ..moveTo(center.dx + 5, center.dy - 8)
          ..lineTo(center.dx + 14, center.dy - 16)
          ..lineTo(center.dx + 11, center.dy - 6)
          ..close();
        _fillPaint.color = const Color(0xFFE1F5FE);
        canvas.drawPath(hornL, _fillPaint);
        canvas.drawPath(hornL, _outlinePaint);
        canvas.drawPath(hornR, _fillPaint);
        canvas.drawPath(hornR, _outlinePaint);
        canvas.drawCircle(center + const Offset(-6, -2), 2.4, _fillPaint);
        canvas.drawCircle(center + const Offset(4, -2), 2.4, _fillPaint);
      default:
        final Color baseColor = monster.isSlowed
            ? const Color(0xFF4FC3F7)
            : switch (monster.archetypeId) {
                'forest_slime' => const Color(0xFF4CAF50),
                'thorn_goblin' => const Color(0xFF7CB342),
                _ => const Color(0xFF90A4AE),
              };
        _fillPaint.color = baseColor;
        canvas.drawCircle(center, 14.0, _fillPaint);
        canvas.drawCircle(center, 14.0, _outlinePaint);
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapMonster(monster.id);
  }
}
