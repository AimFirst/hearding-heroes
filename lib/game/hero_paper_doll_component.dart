import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// 3-layer modular paper-doll hero renderer (`Body` -> `Headgear` -> `Weapon`)
/// with 8Hz walking bounce, 120ms slash arc, Aegis shield ring, hit flash,
/// level-up golden pulse, and knockout surrender state.
class HeroPaperDollComponent extends PositionComponent with TapCallbacks {
  /// Creates a hero component linked to [hero].
  HeroPaperDollComponent({
    required this.hero,
    required this.assets,
    required this.onTapHero,
    required this.isSelectedCallback,
  }) : super(
          position: Vector2(hero.position.x, hero.position.y),
          size: Vector2(46.0, 56.0),
          anchor: Anchor.center,
          priority: 40,
        );

  /// Domain hero entity.
  final dom.HeroEntity hero;

  /// Preloaded sprite and shader registry.
  final GameAssetRegistry assets;

  /// Callback invoked when tapped.
  final void Function(String heroId) onTapHero;

  /// Callback checking if this hero is currently inspected.
  final bool Function(String heroId) isSelectedCallback;

  double _animTime = 0.0;
  double _walkPhase = 0.0;
  bool _facingLeft = false;

  final Paint _shadowPaint = Paint()..color = const Color(0x55000000);
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _flashPaint = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(
      Color(0xFFFFFFFF),
      BlendMode.srcATop,
    );
  final Paint _auraRingPaint = Paint()
    ..color = const Color(0xBB00E5FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _auraInnerPaint = Paint()
    ..color = const Color(0x6680D8FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final Paint _auraDomePaint = Paint()
    ..color = const Color(0x1E00E5FF)
    ..style = PaintingStyle.fill;
  final Paint _staffFlarePaint = Paint()..color = const Color(0xAA40C4FF);
  final Paint _levelUpRingPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _selectionPaint = Paint()
    ..color = const Color(0xFFFFE082)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _hpBgPaint = Paint()..color = const Color(0xBB1A1A1A);
  final Paint _hpFillPaint = Paint()..color = const Color(0xFF66BB6A);
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2B1D12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final Paint _fillPaint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    position.setValues(hero.position.x, hero.position.y);
    priority = 30 + (hero.position.y * 0.02).round();

    if (hero.attackLungeRemaining > 0.0 &&
        hero.attackDirection.x.abs() > 0.05) {
      _facingLeft = hero.attackDirection.x < 0.0;
    } else if (hero.velocity.x.abs() > 2.0) {
      _facingLeft = hero.velocity.x < 0.0;
    }
    if (hero.velocity.length > 4.0) {
      _walkPhase += dt;
    }
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    if (hero.isCarriedByCart || hero.isInsideBuilding) {
      return false;
    }
    return super.containsLocalPoint(point);
  }

  @override
  void render(Canvas canvas) {
    if (hero.isCarriedByCart || hero.isInsideBuilding) {
      // Drawn inside RescueCartComponent or hidden inside a building.
      return;
    }

    final Offset center = Offset(size.x / 2, size.y / 2);

    // Selection ring.
    if (isSelectedCallback(hero.id)) {
      canvas.drawCircle(
        Offset(center.dx, size.y - 8.0),
        20.0,
        _selectionPaint,
      );
    }

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, size.y - 7.0),
        width: 24.0,
        height: 8.0,
      ),
      _shadowPaint,
    );

    // Aegis Aura rotating cyan rune ring beneath hero.
    if (hero.hasAegisAura) {
      _renderAegisRing(canvas, Offset(center.dx, size.y - 8.0));
    }

    // Level-Up golden outline pulse + dual golden halo for 1.2s.
    if (hero.levelUpPulseRemaining > 0.0) {
      final double pulse =
          0.55 + 0.45 * math.sin(_animTime * 14.0);
      _levelUpRingPaint.color =
          const Color(0xFFFFD54F).withValues(alpha: pulse);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 8.0),
          width: 44.0,
          height: 22.0,
        ),
        _levelUpRingPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 2.0),
          width: 38.0,
          height: 46.0,
        ),
        _levelUpRingPaint,
      );
    }

    // 8Hz walking vertical sine oscillation: dy = sin(time * 16) * 3px.
    final bool isMoving = hero.velocity.length > 4.0 && !hero.isKnockedOut;
    final double bounceY =
        isMoving ? math.sin(_walkPhase * 16.0) * 3.0 : 0.0;

    // Celebratory double hop during level-up.
    double levelHopY = 0.0;
    double levelScaleX = 1.0;
    double levelScaleY = 1.0;
    if (hero.levelUpPulseRemaining > 0.0 && !hero.isKnockedOut) {
      final double lt =
          (1.0 - hero.levelUpPulseRemaining / 1.2).clamp(0.0, 1.0);
      final double hop = math.sin(lt * math.pi * 2.0).abs();
      levelHopY = -hop * 11.0;
      levelScaleX = 1.0 - 0.06 * hop;
      levelScaleY = 1.0 + 0.08 * hop;
    }

    // Attack lunge & cast hop offset.
    double lungeX = 0.0;
    double lungeY = 0.0;
    double attackTilt = 0.0;
    if (hero.attackLungeRemaining > 0.0 && !hero.isKnockedOut) {
      final double lungeT =
          (1.0 - hero.attackLungeRemaining / 0.18).clamp(0.0, 1.0);
      final double pulse = math.sin(lungeT * math.pi);
      if (hero.role == dom.HeroRole.squire) {
        lungeX = hero.attackDirection.x * 10.0 * pulse;
        lungeY = hero.attackDirection.y * 10.0 * pulse;
        attackTilt = 0.16 * pulse;
      } else {
        lungeX = -hero.attackDirection.x * 4.0 * pulse;
        lungeY = -hero.attackDirection.y * 4.0 * pulse - 4.0 * pulse;
        attackTilt = -0.10 * pulse;
      }
    }

    // Hit recoil shake & squash.
    double shakeX = 0.0;
    double scaleX = levelScaleX;
    double scaleY = levelScaleY;
    if (hero.hitRecoilRemaining > 0.0 && !hero.isKnockedOut) {
      final double strength = (hero.hitRecoilRemaining / 0.14).clamp(0.0, 1.0);
      shakeX = math.sin(_animTime * 65.0) * 3.2 * strength;
      scaleX += 0.08 * strength;
      scaleY -= 0.08 * strength;
    }

    canvas.save();
    canvas.translate(
      center.dx + lungeX + shakeX,
      center.dy + bounceY + lungeY + levelHopY,
    );

    if (hero.isKnockedOut) {
      // Slapstick kneel / tilt pose.
      canvas.translate(0.0, 7.0);
      canvas.rotate(-0.42);
    } else {
      if (_facingLeft) {
        canvas.scale(-1.0, 1.0);
      }
      if (attackTilt != 0.0) {
        canvas.rotate(attackTilt);
      }
      if (scaleX != 1.0 || scaleY != 1.0) {
        canvas.scale(scaleX, scaleY);
      }
    }

    final Paint activePaint =
        hero.hitFlashRemaining > 0.0 ? _flashPaint : _spritePaint;

    // Layer 1: Body
    _drawBodyLayer(canvas, activePaint);
    // Layer 2: Headgear
    _drawHeadgearLayer(canvas, activePaint);
    // Layer 3: Weapon with +45° to -45° slash arc over 120ms
    _drawWeaponLayer(canvas, activePaint);

    canvas.restore();

    if (hero.isKnockedOut) {
      _renderKnockoutVisuals(canvas, center);
    } else {
      _renderHpBar(canvas);
    }
  }

  void _drawBodyLayer(Canvas canvas, Paint paint) {
    final String key = hero.role == dom.HeroRole.squire
        ? 'heroes/squire_body.png'
        : 'heroes/apprentice_body.png';
    final ui.Image? img = assets.sprite(key);
    if (img != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      const Rect dst = Rect.fromLTWH(-18.0, -24.0, 36.0, 48.0);
      canvas.drawImageRect(img, src, dst, paint);
      return;
    }

    // Procedural fallback: chibi body + tunic.
    _fillPaint.color = hero.role == dom.HeroRole.squire
        ? const Color(0xFF2B6CB0)
        : const Color(0xFF7B42BC);
    final RRect tunic = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-10.0, -2.0, 20.0, 20.0),
      const Radius.circular(6.0),
    );
    canvas.drawRRect(tunic, _fillPaint);
    canvas.drawRRect(tunic, _outlinePaint);

    _fillPaint.color = const Color(0xFFFFDBB8);
    canvas.drawCircle(const Offset(0.0, -11.0), 10.0, _fillPaint);
    canvas.drawCircle(const Offset(0.0, -11.0), 10.0, _outlinePaint);
  }

  void _drawHeadgearLayer(Canvas canvas, Paint paint) {
    final String key = hero.role == dom.HeroRole.squire
        ? 'heroes/squire_headgear.png'
        : 'heroes/apprentice_headgear.png';
    final ui.Image? img = assets.sprite(key);
    if (img != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      final Rect dst = hero.role == dom.HeroRole.squire
          ? const Rect.fromLTWH(-13.5, -31.0, 27.0, 26.0)
          : const Rect.fromLTWH(-15.0, -34.0, 30.0, 26.0);
      canvas.drawImageRect(img, src, dst, paint);
      return;
    }

    if (hero.role == dom.HeroRole.squire) {
      // Procedural knight helm + blue plume.
      _fillPaint.color = const Color(0xFFB0BEC5);
      final RRect helm = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10.0, -23.0, 20.0, 12.0),
        const Radius.circular(5.0),
      );
      canvas.drawRRect(helm, _fillPaint);
      canvas.drawRRect(helm, _outlinePaint);
      _fillPaint.color = const Color(0xFF1E88E5);
      canvas.drawOval(const Rect.fromLTWH(-4.0, -30.0, 9.0, 8.0), _fillPaint);
    } else {
      // Procedural wizard hat + gold star band.
      final Path hat = Path()
        ..moveTo(-14.0, -16.0)
        ..lineTo(0.0, -34.0)
        ..lineTo(14.0, -16.0)
        ..close();
      _fillPaint.color = const Color(0xFF5E35B1);
      canvas.drawPath(hat, _fillPaint);
      canvas.drawPath(hat, _outlinePaint);
      _fillPaint.color = const Color(0xFFFFD54F);
      canvas.drawRect(const Rect.fromLTWH(-10.0, -19.0, 20.0, 3.0), _fillPaint);
    }
  }

  void _drawWeaponLayer(Canvas canvas, Paint paint) {
    final bool isSwinging = hero.attackSwingRemaining > 0.0;
    final double swingProgress = isSwinging
        ? (1.0 - hero.attackSwingRemaining / 0.18).clamp(0.0, 1.0)
        : 0.0;
    // Squire sweeps +55° -> -75° (-130°); Apprentice raises staff forward;
    // victorious raise while leveling up.
    final double angleRad = isSwinging
        ? (hero.role == dom.HeroRole.squire
            ? (0.96 - 2.27 * swingProgress)
            : (0.15 - 0.55 * math.sin(swingProgress * math.pi)))
        : (hero.levelUpPulseRemaining > 0.0 ? -0.55 : 0.15);

    canvas.save();
    canvas.translate(11.0, isSwinging && hero.role == dom.HeroRole.apprentice ? 0.0 : 4.0);
    canvas.rotate(angleRad);

    final String key = hero.role == dom.HeroRole.squire
        ? 'heroes/wpn_sword.png'
        : 'heroes/wpn_staff.png';
    final ui.Image? img = assets.sprite(key);
    if (img != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      canvas.drawImageRect(
        img,
        src,
        const Rect.fromLTWH(-6.0, -24.0, 18.0, 28.0),
        paint,
      );
    } else if (hero.role == dom.HeroRole.squire) {
      // Procedural broadsword.
      _fillPaint.color = hero.equippedWeapon != null
          ? const Color(0xFFCFD8DC)
          : const Color(0xFFBCAAA4);
      canvas.drawRect(const Rect.fromLTWH(-2.5, -20.0, 5.0, 18.0), _fillPaint);
      canvas.drawRect(const Rect.fromLTWH(-2.5, -20.0, 5.0, 18.0), _outlinePaint);
      _fillPaint.color = const Color(0xFFFFCA28);
      canvas.drawRect(const Rect.fromLTWH(-6.0, -4.0, 12.0, 3.0), _fillPaint);
    } else {
      // Procedural oak staff + cyan crystal orb.
      _fillPaint.color = const Color(0xFF8D6E63);
      canvas.drawRect(const Rect.fromLTWH(-2.0, -20.0, 4.0, 22.0), _fillPaint);
      canvas.drawRect(const Rect.fromLTWH(-2.0, -20.0, 4.0, 22.0), _outlinePaint);
      if (isSwinging) {
        final double glow = math.sin(swingProgress * math.pi);
        _staffFlarePaint.color =
            const Color(0xFF40C4FF).withValues(alpha: 0.75 * glow);
        canvas.drawCircle(
          const Offset(0.0, -22.0),
          6.0 + 4.0 * glow,
          _staffFlarePaint,
        );
      }
      _fillPaint.color = const Color(0xFF26C6DA);
      canvas.drawCircle(const Offset(0.0, -22.0), 4.5, _fillPaint);
      canvas.drawCircle(const Offset(0.0, -22.0), 4.5, _outlinePaint);
    }

    canvas.restore();
  }

  void _renderAegisRing(Canvas canvas, Offset center) {
    // Subtle translucent cyan barrier dome around the Squire.
    canvas.drawCircle(
      Offset(center.dx, center.dy - 14.0),
      21.0,
      _auraDomePaint,
    );
    final double startAngle = _animTime * 4.0;
    for (int i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCenter(center: center, width: 40.0, height: 22.0),
        startAngle + i * (math.pi * 2 / 3),
        1.2,
        false,
        _auraRingPaint,
      );
      canvas.drawArc(
        Rect.fromCenter(center: center, width: 28.0, height: 15.0),
        -startAngle * 1.4 + i * (math.pi * 2 / 3),
        1.0,
        false,
        _auraInnerPaint,
      );
    }
  }

  void _renderKnockoutVisuals(Canvas canvas, Offset center) {
    // Spinning dizzy stars overhead.
    for (int i = 0; i < 3; i++) {
      final double a = _animTime * 5.0 + i * (math.pi * 2 / 3);
      final Offset starPos = Offset(
        center.dx + math.cos(a) * 11.0,
        center.dy - 24.0 + math.sin(a) * 4.0,
      );
      _fillPaint.color = const Color(0xFFFFEE58);
      canvas.drawCircle(starPos, 2.5, _fillPaint);
    }

    // Oscillating white surrender flag.
    final double sway = math.sin(_animTime * 6.0) * 0.18;
    canvas.save();
    canvas.translate(center.dx + 10.0, center.dy - 6.0);
    canvas.rotate(sway);
    _fillPaint.color = const Color(0xFF795548);
    canvas.drawRect(const Rect.fromLTWH(-1.0, -20.0, 2.0, 20.0), _fillPaint);
    _fillPaint.color = const Color(0xFFFFFFFF);
    canvas.drawRect(const Rect.fromLTWH(1.0, -20.0, 12.0, 8.0), _fillPaint);
    canvas.drawRect(const Rect.fromLTWH(1.0, -20.0, 12.0, 8.0), _outlinePaint);
    canvas.restore();
  }

  void _renderHpBar(Canvas canvas) {
    const double barW = 30.0;
    const double barH = 4.0;
    final double left = (size.x - barW) / 2;
    const double top = 1.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barW, barH),
        const Radius.circular(2.0),
      ),
      _hpBgPaint,
    );
    final double ratio = hero.hpRatio;
    _hpFillPaint.color = ratio > 0.5
        ? const Color(0xFF66BB6A)
        : (ratio > 0.25 ? const Color(0xFFFFB74D) : const Color(0xFFEF5350));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barW * ratio, barH),
        const Radius.circular(2.0),
      ),
      _hpFillPaint,
    );
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapHero(hero.id);
  }
}
