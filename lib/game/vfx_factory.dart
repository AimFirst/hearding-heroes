import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'floating_bark_component.dart';

/// Floating integer damage or crit badge rising and fading over 0.75 seconds.
class FloatingNumberComponent extends PositionComponent {
  /// Creates a floating damage/heal/gold number at [position].
  FloatingNumberComponent({
    required Vector2 position,
    required this.text,
    required this.color,
    this.fontSize = 13.0,
    this.duration = 0.75,
    this.riseSpeed = 34.0,
  }) : super(position: position, priority: 80) {
    _painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          shadows: const <Shadow>[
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
    _layerBounds = Rect.fromCenter(
      center: Offset.zero,
      width: _painter.width + 8.0,
      height: _painter.height + 8.0,
    );
  }

  final String text;
  final Color color;
  final double fontSize;
  final double duration;
  final double riseSpeed;

  late final TextPainter _painter;
  late final Rect _layerBounds;
  final Paint _layerPaint = Paint();
  double _elapsed = 0.0;

  @override
  void onRemove() {
    _painter.dispose();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= riseSpeed * dt;
    if (_elapsed >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = (1.0 - _elapsed / duration).clamp(0.0, 1.0);
    if (alpha <= 0.01) {
      return;
    }
    final Offset textOffset = Offset(-_painter.width / 2, -_painter.height / 2);
    if (alpha >= 0.99) {
      _painter.paint(canvas, textOffset);
      return;
    }
    _layerPaint.color = Color.fromRGBO(255, 255, 255, alpha);
    canvas.saveLayer(_layerBounds, _layerPaint);
    _painter.paint(canvas, textOffset);
    canvas.restore();
  }
}

/// 6 golden circular coin particles bursting radially 30px then arcing down.
class CoinPopComponent extends PositionComponent {
  /// Creates a coin pop burst at [position].
  CoinPopComponent({required Vector2 position})
      : super(position: position, priority: 75) {
    for (int i = 0; i < 6; i++) {
      final double angle = (i / 6.0) * math.pi * 2.0 + 0.3;
      _vx[i] = math.cos(angle) * 46.0;
      _vy[i] = math.sin(angle) * 32.0 - 48.0;
      _px[i] = 0.0;
      _py[i] = 0.0;
    }
  }

  final List<double> _px = List<double>.filled(6, 0.0);
  final List<double> _py = List<double>.filled(6, 0.0);
  final List<double> _vx = List<double>.filled(6, 0.0);
  final List<double> _vy = List<double>.filled(6, 0.0);

  final Paint _fillPaint = Paint()..color = const Color(0xFFFFD54F);
  final Paint _rimPaint = Paint()
    ..color = const Color(0xFFB26A00)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;

  double _elapsed = 0.0;
  static const double _duration = 0.65;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    for (int i = 0; i < 6; i++) {
      _vy[i] += 180.0 * dt;
      _px[i] += _vx[i] * dt;
      _py[i] += _vy[i] * dt;
    }
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = (1.0 - _elapsed / _duration).clamp(0.0, 1.0);
    _fillPaint.color = const Color(0xFFFFD54F).withValues(alpha: alpha);
    _rimPaint.color = const Color(0xFFB26A00).withValues(alpha: alpha);
    for (int i = 0; i < 6; i++) {
      final Offset center = Offset(_px[i], _py[i]);
      canvas.drawCircle(center, 4.0, _fillPaint);
      canvas.drawCircle(center, 4.0, _rimPaint);
    }
  }
}

/// Level-Up Pillar: 36x220 golden beam + white-gold core + ground shockwaves
/// + 16 rising 4-pointed star particles + `"LEVEL UP! Lv.X"` badge over 1.4s.
class LevelUpPillarComponent extends PositionComponent {
  /// Creates a Level-Up Pillar effect centered on [position].
  LevelUpPillarComponent({
    required Vector2 position,
    this.level = 0,
  }) : super(position: position, priority: 85) {
    final math.Random rng = math.Random(7);
    for (int i = 0; i < 16; i++) {
      _starX[i] = (rng.nextDouble() - 0.5) * 34.0;
      _starY[i] = rng.nextDouble() * -24.0;
    }
    final String label = level > 0 ? 'LEVEL UP! Lv.$level' : 'LEVEL UP!';
    _textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Color(0xFFFFEA70),
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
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
    _textLayerBounds = Rect.fromCenter(
      center: Offset.zero,
      width: _textPainter.width + 8.0,
      height: _textPainter.height + 8.0,
    );
    _beamPaint.shader = ui.Gradient.linear(
      const Offset(0, -220),
      const Offset(0, 0),
      const <Color>[
        Color(0x00FFE57F),
        Color(0xFFFFD54F),
      ],
    );
    _coreBeamPaint.shader = ui.Gradient.linear(
      const Offset(0, -220),
      const Offset(0, 0),
      const <Color>[
        Color(0x00FFFFFF),
        Color(0xFFFFFDE7),
      ],
    );
  }

  /// New hero level reached, or `0` if omitted.
  final int level;

  final List<double> _starX = List<double>.filled(16, 0.0);
  final List<double> _starY = List<double>.filled(16, 0.0);
  late final TextPainter _textPainter;
  late final Rect _textLayerBounds;
  final Paint _beamPaint = Paint();
  final Paint _coreBeamPaint = Paint();
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  final Paint _starPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.0;
  final Paint _layerPaint = Paint();
  double _elapsed = 0.0;
  static const double _duration = 1.4;

  @override
  void onRemove() {
    _textPainter.dispose();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    for (int i = 0; i < 16; i++) {
      _starY[i] -= 120.0 * dt;
    }
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double progress = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = progress < 0.20
        ? progress / 0.20
        : (1.0 - (progress - 0.20) / 0.80).clamp(0.0, 1.0);

    // Expanding ground shockwave rings at feet.
    _ringPaint.color = const Color(0xFFFFD54F).withValues(alpha: alpha * 0.9);
    final double r1 = 10.0 + 38.0 * progress;
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r1 * 2.0, height: r1 * 0.95),
      _ringPaint,
    );
    if (progress > 0.15) {
      final double p2 = ((progress - 0.15) / 0.85).clamp(0.0, 1.0);
      _ringPaint.color =
          const Color(0xFFFFF59D).withValues(alpha: (1.0 - p2) * 0.75);
      final double r2 = 8.0 + 30.0 * p2;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: r2 * 2.0,
          height: r2 * 0.95,
        ),
        _ringPaint,
      );
    }

    // Outer golden pillar + inner white-gold core using pre-allocated shaders.
    const Rect beamRect = Rect.fromLTWH(-18.0, -220.0, 36.0, 220.0);
    _beamPaint.color = Color.fromRGBO(255, 255, 255, 0.58 * alpha);
    canvas.drawRect(beamRect, _beamPaint);

    const Rect coreRect = Rect.fromLTWH(-5.0, -220.0, 10.0, 220.0);
    _coreBeamPaint.color = Color.fromRGBO(255, 255, 255, 0.70 * alpha);
    canvas.drawRect(coreRect, _coreBeamPaint);

    // 16 twinkling 4-pointed star sparkles rising upward.
    for (int i = 0; i < 16; i++) {
      final double twinkle =
          0.6 + 0.4 * math.sin(progress * 18.0 + i * 1.1);
      _starPaint.color =
          const Color(0xFFFFF59D).withValues(alpha: alpha * twinkle);
      final Offset p = Offset(_starX[i], _starY[i]);
      final double ray = 3.2 * twinkle;
      canvas.drawLine(p + Offset(-ray, 0), p + Offset(ray, 0), _starPaint);
      canvas.drawLine(p + Offset(0, -ray), p + Offset(0, ray), _starPaint);
    }

    final double textY = -46.0 - 28.0 * progress;
    final double popScale = progress < 0.18
        ? (0.7 + 0.45 * (progress / 0.18))
        : (progress < 0.30
            ? (1.15 - 0.15 * ((progress - 0.18) / 0.12))
            : 1.0);
    final Offset textOffset =
        Offset(-_textPainter.width / 2, -_textPainter.height / 2);
    canvas.save();
    canvas.translate(0.0, textY);
    canvas.scale(popScale, popScale);
    if (alpha >= 0.99) {
      _textPainter.paint(canvas, textOffset);
    } else {
      _layerPaint.color = Color.fromRGBO(255, 255, 255, alpha);
      canvas.saveLayer(_textLayerBounds, _layerPaint);
      _textPainter.paint(canvas, textOffset);
      canvas.restore();
    }
    canvas.restore();
  }
}

/// Squire melee crescent slash arc + metallic impact sparks.
class MeleeSlashComponent extends PositionComponent {
  /// Creates a sword slash arc oriented from [origin] toward [target].
  MeleeSlashComponent({
    required Vector2 origin,
    required Vector2 target,
  })  : _angle = math.atan2(target.y - origin.y, target.x - origin.x),
        _impactOffset = _computeImpactOffset(origin, target),
        super(position: origin.clone(), priority: 72);

  final double _angle;
  final Offset _impactOffset;
  final Paint _outerArcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 5.0;
  final Paint _coreArcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.2;
  final Paint _sparkPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.8;

  double _elapsed = 0.0;
  static const double _duration = 0.22;

  static Offset _computeImpactOffset(Vector2 origin, Vector2 target) {
    final Vector2 delta = target - origin;
    final double dist = delta.length;
    if (dist <= 1e-3) {
      return const Offset(22.0, 0.0);
    }
    final double reach = math.min(dist, 30.0);
    return Offset((delta.x / dist) * reach, (delta.y / dist) * reach);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    final double radius = 22.0 + 12.0 * t;

    canvas.save();
    canvas.rotate(_angle);
    final Rect arcRect = Rect.fromCenter(
      center: const Offset(10.0, 0.0),
      width: radius * 2.0,
      height: radius * 1.6,
    );
    _outerArcPaint.color = const Color(0xFF90CAF9).withValues(alpha: 0.85 * alpha);
    _coreArcPaint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
    canvas.drawArc(arcRect, -0.95, 1.9, false, _outerArcPaint);
    canvas.drawArc(arcRect, -0.75, 1.5, false, _coreArcPaint);
    canvas.restore();

    // 5 metallic spark streaks radiating from the strike point.
    _sparkPaint.color = const Color(0xFFFFF59D).withValues(alpha: alpha);
    for (int i = 0; i < 5; i++) {
      final double a = _angle + (i - 2) * 0.45;
      final double r0 = 4.0 + 12.0 * t;
      final double r1 = r0 + 7.0;
      canvas.drawLine(
        _impactOffset + Offset(math.cos(a) * r0, math.sin(a) * r0),
        _impactOffset + Offset(math.cos(a) * r1, math.sin(a) * r1),
        _sparkPaint,
      );
    }
  }
}

/// Apprentice basic ranged attack: glowing arcane orb projectile with comet
/// trail and crisp impact pop.
class ArcaneBoltComponent extends PositionComponent {
  /// Creates an arcane bolt traveling from [origin] to [target].
  ArcaneBoltComponent({
    required Vector2 origin,
    required Vector2 target,
  })  : _start = origin + Vector2(0.0, -8.0),
        _end = target.clone(),
        super(position: origin + Vector2(0.0, -8.0), priority: 74);

  final Vector2 _start;
  final Vector2 _end;
  final Paint _trailPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.5;
  final Paint _glowPaint = Paint();
  final Paint _corePaint = Paint();
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;

  double _elapsed = 0.0;
  static const double _flightDuration = 0.16;
  static const double _burstDuration = 0.14;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _flightDuration + _burstDuration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (_elapsed < _flightDuration) {
      final double t = (_elapsed / _flightDuration).clamp(0.0, 1.0);
      final double curX = (_end.x - _start.x) * t;
      final double curY = (_end.y - _start.y) * t;
      final double tailT = math.max(0.0, t - 0.35);
      final double tailX = (_end.x - _start.x) * tailT;
      final double tailY = (_end.y - _start.y) * tailT;

      _trailPaint.color = const Color(0xBBAB47BC);
      canvas.drawLine(Offset(tailX, tailY), Offset(curX, curY), _trailPaint);

      _glowPaint.color = const Color(0x8840C4FF);
      _corePaint.color = const Color(0xFFE1F5FE);
      canvas.drawCircle(Offset(curX, curY), 6.5, _glowPaint);
      canvas.drawCircle(Offset(curX, curY), 3.2, _corePaint);
      return;
    }

    final double bt =
        ((_elapsed - _flightDuration) / _burstDuration).clamp(0.0, 1.0);
    final double alpha = (1.0 - bt).clamp(0.0, 1.0);
    final Offset impact = Offset(_end.x - _start.x, _end.y - _start.y);
    _ringPaint.color = const Color(0xFFCE93D8).withValues(alpha: alpha);
    _glowPaint.color = const Color(0xFF40C4FF).withValues(alpha: 0.45 * alpha);
    canvas.drawCircle(impact, 6.0 + 12.0 * bt, _glowPaint);
    canvas.drawCircle(impact, 8.0 + 14.0 * bt, _ringPaint);
  }
}

/// Forest Slime attack VFX: emerald goo splash ring + flying droplets.
class SlimeSlamVfxComponent extends PositionComponent {
  /// Creates a slime splash effect at [target].
  SlimeSlamVfxComponent({required Vector2 target})
      : super(position: target.clone(), priority: 71);

  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;
  final Paint _dropPaint = Paint();

  double _elapsed = 0.0;
  static const double _duration = 0.34;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    _ringPaint.color = const Color(0xFF66BB6A).withValues(alpha: alpha);
    _dropPaint.color = const Color(0xFF81C784).withValues(alpha: alpha);
    canvas.drawCircle(Offset.zero, 6.0 + 18.0 * t, _ringPaint);

    for (int i = 0; i < 6; i++) {
      final double a = (i / 6.0) * math.pi * 2.0 + 0.25;
      final double dist = 5.0 + 19.0 * t;
      final double arcY = -math.sin(t * math.pi) * 8.0;
      canvas.drawCircle(
        Offset(math.cos(a) * dist, math.sin(a) * dist * 0.7 + arcY),
        2.6 * (1.0 - t * 0.5),
        _dropPaint,
      );
    }
  }
}

/// Thorn Goblin attack VFX: jagged club bash arc + spiky impact lines.
class GoblinBashVfxComponent extends PositionComponent {
  /// Creates a club bash effect oriented from [origin] toward [target].
  GoblinBashVfxComponent({
    required Vector2 origin,
    required Vector2 target,
  })  : _angle = math.atan2(target.y - origin.y, target.x - origin.x),
        super(position: target.clone(), priority: 71);

  final double _angle;
  final Paint _arcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.5;
  final Paint _spikePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.0;

  double _elapsed = 0.0;
  static const double _duration = 0.26;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    _arcPaint.color = const Color(0xFFFFB74D).withValues(alpha: alpha);
    _spikePaint.color = const Color(0xFFDCE775).withValues(alpha: alpha);

    final Rect r = Rect.fromCenter(
      center: Offset.zero,
      width: 24.0 + 10.0 * t,
      height: 24.0 + 10.0 * t,
    );
    canvas.drawArc(r, _angle - 1.1, 2.2, false, _arcPaint);

    for (int i = 0; i < 5; i++) {
      final double a = (i / 5.0) * math.pi * 2.0 + _angle;
      final double r0 = 5.0 + 8.0 * t;
      final double r1 = r0 + 7.0;
      canvas.drawLine(
        Offset(math.cos(a) * r0, math.sin(a) * r0),
        Offset(math.cos(a) * r1, math.sin(a) * r1),
        _spikePaint,
      );
    }
  }
}

/// Wild Timber Wolf attack VFX: three parallel crimson-and-white claw slashes.
class WolfClawVfxComponent extends PositionComponent {
  /// Creates a triple claw-rend slash effect at [target].
  WolfClawVfxComponent({
    required Vector2 origin,
    required Vector2 target,
  })  : _angle = math.atan2(target.y - origin.y, target.x - origin.x) + 0.55,
        super(position: target.clone(), priority: 72);

  final double _angle;
  final Paint _clawOuterPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.2;
  final Paint _clawCorePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.4;

  double _elapsed = 0.0;
  static const double _duration = 0.28;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    final double sweep = math.min(1.0, t * 2.5);
    const double halfLen = 14.0;
    const double startX = -halfLen;
    final double endX = -halfLen + (halfLen * 2.0) * sweep;

    _clawOuterPaint.color = const Color(0xFFEF5350).withValues(alpha: alpha);
    _clawCorePaint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);

    canvas.save();
    canvas.rotate(_angle);
    for (int i = -1; i <= 1; i++) {
      final double y = i * 5.5;
      canvas.drawLine(Offset(startX, y), Offset(endX, y), _clawOuterPaint);
      canvas.drawLine(Offset(startX, y), Offset(endX, y), _clawCorePaint);
    }
    canvas.restore();
  }
}

/// Fireball skill VFX: blazing projectile streaking to target, followed by an
/// expanding 48px fiery explosion shockwave and radial embers.
class FireballSpellComponent extends PositionComponent {
  /// Creates a Fireball spell animation from [origin] to [epicenter].
  FireballSpellComponent({
    required Vector2 origin,
    required Vector2 epicenter,
    required this.maxRadius,
  })  : _start = origin + Vector2(0.0, -8.0),
        _end = epicenter.clone(),
        super(position: origin + Vector2(0.0, -8.0), priority: 76);

  final Vector2 _start;
  final Vector2 _end;
  final double maxRadius;

  final Paint _trailPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 6.0;
  final Paint _fillPaint = Paint();
  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2;

  double _elapsed = 0.0;
  static const double _flightDuration = 0.18;
  static const double _boomDuration = 0.48;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _flightDuration + _boomDuration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (_elapsed < _flightDuration) {
      final double t = (_elapsed / _flightDuration).clamp(0.0, 1.0);
      final double cx = (_end.x - _start.x) * t;
      final double cy = (_end.y - _start.y) * t;
      final double tailT = math.max(0.0, t - 0.35);
      final double tx = (_end.x - _start.x) * tailT;
      final double ty = (_end.y - _start.y) * tailT;

      _trailPaint.color = const Color(0xAAFF5722);
      canvas.drawLine(Offset(tx, ty), Offset(cx, cy), _trailPaint);

      _fillPaint.color = const Color(0xCCFF9800);
      canvas.drawCircle(Offset(cx, cy), 9.0, _fillPaint);
      _fillPaint.color = const Color(0xFFFFF59D);
      canvas.drawCircle(Offset(cx, cy), 4.5, _fillPaint);
      return;
    }

    final double bt =
        ((_elapsed - _flightDuration) / _boomDuration).clamp(0.0, 1.0);
    final double alpha = (1.0 - bt).clamp(0.0, 1.0);
    final Offset center = Offset(_end.x - _start.x, _end.y - _start.y);
    final double r = math.max(10.0, maxRadius * (0.25 + 0.75 * bt));

    _fillPaint.color = const Color(0xFFFF6D00).withValues(alpha: 0.35 * alpha);
    _strokePaint.color = const Color(0xFFFF3D00).withValues(alpha: 0.9 * alpha);
    canvas.drawCircle(center, r, _fillPaint);
    canvas.drawCircle(center, r, _strokePaint);

    // Hot yellow-white core flash early in detonation.
    if (bt < 0.45) {
      final double coreAlpha = (1.0 - bt / 0.45).clamp(0.0, 1.0);
      _fillPaint.color =
          const Color(0xFFFFF59D).withValues(alpha: 0.85 * coreAlpha);
      canvas.drawCircle(center, r * 0.45, _fillPaint);
    }

    // 10 radial ember sparks.
    _fillPaint.color = const Color(0xFFFFAB40).withValues(alpha: alpha);
    for (int i = 0; i < 10; i++) {
      final double a = (i / 10.0) * math.pi * 2.0 + 0.15;
      final double dist = r * (0.55 + 0.55 * bt);
      canvas.drawCircle(
        center + Offset(math.cos(a) * dist, math.sin(a) * dist),
        2.6 * alpha,
        _fillPaint,
      );
    }
  }
}

/// Frost Nova skill VFX: icy beam cast followed by an expanding 80px frost
/// shockwave, 6-point snowflake rune lines, and 8 diamond ice shards.
class FrostNovaSpellComponent extends PositionComponent {
  /// Creates a Frost Nova spell animation from [origin] to [epicenter].
  FrostNovaSpellComponent({
    required Vector2 origin,
    required Vector2 epicenter,
    required this.maxRadius,
  })  : _start = origin + Vector2(0.0, -8.0),
        _end = epicenter.clone(),
        super(position: origin + Vector2(0.0, -8.0), priority: 76);

  final Vector2 _start;
  final Vector2 _end;
  final double maxRadius;

  final Paint _beamPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.0;
  final Paint _fillPaint = Paint();
  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;

  double _elapsed = 0.0;
  static const double _castDuration = 0.10;
  static const double _novaDuration = 0.60;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _castDuration + _novaDuration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final Offset center = Offset(_end.x - _start.x, _end.y - _start.y);

    if (_elapsed < _castDuration) {
      final double ct = (_elapsed / _castDuration).clamp(0.0, 1.0);
      _beamPaint.color =
          const Color(0xFF80D8FF).withValues(alpha: 0.9 * (1.0 - ct * 0.4));
      canvas.drawLine(Offset.zero, center * ct, _beamPaint);
      return;
    }

    final double nt =
        ((_elapsed - _castDuration) / _novaDuration).clamp(0.0, 1.0);
    final double alpha = (1.0 - nt).clamp(0.0, 1.0);
    final double r = math.max(12.0, maxRadius * (0.2 + 0.8 * nt));

    _fillPaint.color = const Color(0xFF40C4FF).withValues(alpha: 0.24 * alpha);
    _strokePaint.color = const Color(0xFF80D8FF).withValues(alpha: 0.9 * alpha);
    canvas.drawCircle(center, r, _fillPaint);
    canvas.drawCircle(center, r, _strokePaint);

    // 6-point snowflake rune lines across the nova center.
    _beamPaint.color = const Color(0xFFE1F5FE).withValues(alpha: 0.7 * alpha);
    for (int i = 0; i < 3; i++) {
      final double a = (i / 3.0) * math.pi;
      final Offset d = Offset(math.cos(a) * r * 0.72, math.sin(a) * r * 0.72);
      canvas.drawLine(center - d, center + d, _beamPaint);
    }

    // 8 diamond ice shards bursting outward.
    _fillPaint.color = const Color(0xFFE1F5FE).withValues(alpha: alpha);
    for (int i = 0; i < 8; i++) {
      final double a = (i / 8.0) * math.pi * 2.0 + nt * 0.4;
      final Offset shardCenter =
          center + Offset(math.cos(a) * r * 0.85, math.sin(a) * r * 0.85);
      canvas.save();
      canvas.translate(shardCenter.dx, shardCenter.dy);
      canvas.rotate(a);
      canvas.drawRect(const Rect.fromLTWH(-4.0, -2.0, 8.0, 4.0), _fillPaint);
      canvas.restore();
    }
  }
}

/// Aegis Aura cast flash: rising cyan rune dome and ascending streaks.
class AegisCastVfxComponent extends PositionComponent {
  /// Creates an Aegis Aura activation burst centered on [position].
  AegisCastVfxComponent({required Vector2 position})
      : super(position: position.clone(), priority: 75);

  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _streakPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.2;

  double _elapsed = 0.0;
  static const double _duration = 0.55;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);

    _ringPaint.color = const Color(0xFF00E5FF).withValues(alpha: alpha);
    canvas.drawCircle(Offset(0.0, -8.0 * t), 18.0 + 20.0 * t, _ringPaint);

    _streakPaint.color = const Color(0xFF80D8FF).withValues(alpha: alpha);
    for (int i = 0; i < 4; i++) {
      final double a = (i / 4.0) * math.pi * 2.0 + 0.4;
      final double x = math.cos(a) * 18.0;
      final double yBottom = 8.0 - 28.0 * t;
      canvas.drawLine(
        Offset(x, yBottom),
        Offset(x, yBottom - 12.0),
        _streakPaint,
      );
    }
  }
}

/// Potion healing burst: expanding emerald ring + rising `+` sparkles.
class HealSparkleComponent extends PositionComponent {
  /// Creates a healing sparkle burst at [position].
  HealSparkleComponent({required Vector2 position})
      : super(position: position.clone(), priority: 75);

  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;
  final Paint _plusPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.0;

  double _elapsed = 0.0;
  static const double _duration = 0.65;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    _ringPaint.color = const Color(0xFF69F0AE).withValues(alpha: alpha);
    _plusPaint.color = const Color(0xFFB9F6CA).withValues(alpha: alpha);

    canvas.drawCircle(Offset.zero, 10.0 + 18.0 * t, _ringPaint);
    for (int i = 0; i < 6; i++) {
      final double a = (i / 6.0) * math.pi * 2.0;
      final double x = math.cos(a) * 14.0;
      final double y = math.sin(a) * 6.0 - 26.0 * t;
      canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), _plusPaint);
      canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), _plusPaint);
    }
  }
}

/// Golden 8-pointed starburst flash behind critical hit numbers.
class CritBurstComponent extends PositionComponent {
  /// Creates a critical hit starburst centered at [position].
  CritBurstComponent({required Vector2 position})
      : super(position: position.clone(), priority: 79);

  final Paint _starPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.2;

  double _elapsed = 0.0;
  static const double _duration = 0.28;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);
    _starPaint.color = const Color(0xFFFFEB3B).withValues(alpha: alpha);
    final double r0 = 4.0 + 6.0 * t;
    final double r1 = 12.0 + 14.0 * t;
    for (int i = 0; i < 8; i++) {
      final double a = (i / 8.0) * math.pi * 2.0;
      canvas.drawLine(
        Offset(math.cos(a) * r0, math.sin(a) * r0),
        Offset(math.cos(a) * r1, math.sin(a) * r1),
        _starPaint,
      );
    }
  }
}

/// Confetti & golden sparkle fanfare burst for Class Promotions & Dungeon Clears.
class PromotionConfettiComponent extends PositionComponent {
  /// Creates a confetti burst centered at [position].
  PromotionConfettiComponent({required Vector2 position})
      : super(position: position, priority: 84) {
    final math.Random rng = math.Random(42);
    for (int i = 0; i < 20; i++) {
      final double a = (i / 20.0) * math.pi * 2.0 + rng.nextDouble() * 0.2;
      final double speed = 55.0 + rng.nextDouble() * 65.0;
      _vx[i] = math.cos(a) * speed;
      _vy[i] = math.sin(a) * speed * 0.65 - 65.0;
      _px[i] = 0.0;
      _py[i] = 0.0;
      _colors[i] = _palette[i % _palette.length];
    }
  }

  static const List<Color> _palette = <Color>[
    Color(0xFFFFD54F),
    Color(0xFFFF7043),
    Color(0xFF4FC3F7),
    Color(0xFF81C784),
    Color(0xFFCE93D8),
  ];

  final List<double> _px = List<double>.filled(20, 0.0);
  final List<double> _py = List<double>.filled(20, 0.0);
  final List<double> _vx = List<double>.filled(20, 0.0);
  final List<double> _vy = List<double>.filled(20, 0.0);
  final List<Color> _colors = List<Color>.filled(20, const Color(0xFFFFD54F));
  final Paint _paint = Paint();
  double _elapsed = 0.0;
  static const double _duration = 1.25;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    for (int i = 0; i < 20; i++) {
      _vy[i] += 150.0 * dt;
      _px[i] += _vx[i] * dt;
      _py[i] += _vy[i] * dt;
    }
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = (1.0 - _elapsed / _duration).clamp(0.0, 1.0);
    for (int i = 0; i < 20; i++) {
      _paint.color = _colors[i].withValues(alpha: alpha);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(_px[i], _py[i]),
          width: 4.5,
          height: 3.0,
        ),
        _paint,
      );
    }
  }
}

/// Spawns and caps concurrent VFX components on [world] to keep 60 FPS smooth.
class VfxFactory {
  /// Creates a VFX factory attached to [world].
  VfxFactory(this.world);

  /// Target Flame world receiving VFX children.
  final World world;

  static const int _maxConcurrentVfx = 80;

  static bool _isVfxComponent(Component c) {
    return c is FloatingNumberComponent ||
        c is CoinPopComponent ||
        c is LevelUpPillarComponent ||
        c is MeleeSlashComponent ||
        c is ArcaneBoltComponent ||
        c is SlimeSlamVfxComponent ||
        c is GoblinBashVfxComponent ||
        c is WolfClawVfxComponent ||
        c is FireballSpellComponent ||
        c is FrostNovaSpellComponent ||
        c is AegisCastVfxComponent ||
        c is HealSparkleComponent ||
        c is CritBurstComponent ||
        c is PromotionConfettiComponent ||
        c is FloatingBarkComponent;
  }

  /// Counts currently active VFX children, avoiding extra allocations.
  int _countActiveVfx() {
    int count = 0;
    for (final Component c in world.children) {
      if (_isVfxComponent(c)) {
        count += 1;
      }
    }
    return count;
  }

  /// Translates a batch of [events] into bounded visual effects, counting
  /// active VFX components once per frame.
  void emitForEvents(List<dom.SimulationEvent> events) {
    if (events.isEmpty) {
      return;
    }
    int activeVfx = _countActiveVfx();
    for (final dom.SimulationEvent event in events) {
      if (activeVfx >= _maxConcurrentVfx) {
        return;
      }
      activeVfx += _emitSingle(event);
    }
  }

  /// Translates a [dom.SimulationEvent] into bounded visual effects.
  void emitForEvent(dom.SimulationEvent event) {
    if (_countActiveVfx() >= _maxConcurrentVfx) {
      return;
    }
    _emitSingle(event);
  }

  int _emitSingle(dom.SimulationEvent event) {
    int added = 0;
    void spawn(Component component) {
      world.add(component);
      added += 1;
    }

    final Vector2 pos = Vector2(event.position.x, event.position.y);
    final Vector2 target = event.targetPosition != null
        ? Vector2(event.targetPosition!.x, event.targetPosition!.y)
        : pos;

    switch (event.type) {
      case dom.SimulationEventType.damageNumber:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -24),
            text: event.text,
            color: const Color(0xFFFFFFFF),
            fontSize: 12.5,
          ),
        );
      case dom.SimulationEventType.critNumber:
        spawn(CritBurstComponent(position: pos + Vector2(0, -10)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -28),
            text: event.text,
            color: const Color(0xFFFFEB3B),
            fontSize: 16.5,
          ),
        );
      case dom.SimulationEventType.squireSlash:
        spawn(MeleeSlashComponent(origin: pos, target: target));
      case dom.SimulationEventType.arcaneBolt:
        spawn(ArcaneBoltComponent(origin: pos, target: target));
      case dom.SimulationEventType.scoutArrow:
      case dom.SimulationEventType.piercingVolleyCast:
        spawn(ArcaneBoltComponent(origin: pos, target: target));
      case dom.SimulationEventType.markedTargetCast:
        spawn(CritBurstComponent(position: target));
      case dom.SimulationEventType.evasiveRollCast:
        spawn(AegisCastVfxComponent(position: pos));
      case dom.SimulationEventType.acolyteSmite:
        spawn(ArcaneBoltComponent(origin: pos, target: target));
      case dom.SimulationEventType.sunbeamHealCast:
      case dom.SimulationEventType.monsterMurkyMend:
        spawn(HealSparkleComponent(position: target));
        if (event.text.isNotEmpty) {
          spawn(
            FloatingNumberComponent(
              position: target + Vector2(0, -24),
              text: event.text,
              color: const Color(0xFF69F0AE),
              fontSize: 12.5,
            ),
          );
        }
      case dom.SimulationEventType.hasteBlessingCast:
      case dom.SimulationEventType.sanctuaryWardCast:
        spawn(AegisCastVfxComponent(position: target));
      case dom.SimulationEventType.monsterSlimeSlam:
        spawn(SlimeSlamVfxComponent(target: target));
      case dom.SimulationEventType.monsterGoblinBash:
      case dom.SimulationEventType.monsterGroundSlam:
        spawn(GoblinBashVfxComponent(origin: pos, target: target));
      case dom.SimulationEventType.monsterWolfClaw:
      case dom.SimulationEventType.monsterTripleSnap:
        spawn(WolfClawVfxComponent(origin: pos, target: target));
      case dom.SimulationEventType.monsterThornyBulwark:
        spawn(AegisCastVfxComponent(position: pos));
      case dom.SimulationEventType.monsterFrostfireBreath:
        spawn(
          FrostNovaSpellComponent(
            origin: pos,
            epicenter: target,
            maxRadius: event.radius > 0 ? event.radius : 96.0,
          ),
        );
      case dom.SimulationEventType.coinPop:
        spawn(CoinPopComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -20),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 12.0,
          ),
        );
      case dom.SimulationEventType.levelUp:
        spawn(
          LevelUpPillarComponent(position: pos, level: event.value),
        );
      case dom.SimulationEventType.fireballCast:
        spawn(
          FireballSpellComponent(
            origin: pos,
            epicenter: target,
            maxRadius: event.radius > 0 ? event.radius : 48.0,
          ),
        );
      case dom.SimulationEventType.frostNovaCast:
        spawn(
          FrostNovaSpellComponent(
            origin: pos,
            epicenter: target,
            maxRadius: event.radius > 0 ? event.radius : 80.0,
          ),
        );
      case dom.SimulationEventType.aegisCast:
        spawn(AegisCastVfxComponent(position: pos));
      case dom.SimulationEventType.potionDrink:
        spawn(HealSparkleComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -24),
            text: event.text,
            color: const Color(0xFF69F0AE),
            fontSize: 12.5,
          ),
        );
      case dom.SimulationEventType.speechBark:
        spawn(
          FloatingBarkComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
          ),
        );
      case dom.SimulationEventType.bountyClaimed:
      case dom.SimulationEventType.bossShardDrop:
        spawn(CritBurstComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -34),
            text: event.text,
            color: event.type == dom.SimulationEventType.bossShardDrop
                ? const Color(0xFFCE93D8)
                : const Color(0xFFFFAB40),
            fontSize: 14.0,
          ),
        );
      case dom.SimulationEventType.rentCollected:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -34),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 12.0,
            duration: 0.95,
          ),
        );
      case dom.SimulationEventType.townPurchase:
      case dom.SimulationEventType.buildingUpgraded:
      case dom.SimulationEventType.buildingConstructed:
      case dom.SimulationEventType.buildingMoved:
      case dom.SimulationEventType.charterPromoted:
      case dom.SimulationEventType.houseBuilt:
      case dom.SimulationEventType.houseUpgraded:
      case dom.SimulationEventType.pastryConsumed:
      case dom.SimulationEventType.offlineCatchUp:
      case dom.SimulationEventType.skillResearched:
      case dom.SimulationEventType.itemUnlocked:
      case dom.SimulationEventType.heroRecovered:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -36),
            text: event.text,
            color: event.type == dom.SimulationEventType.charterPromoted
                ? const Color(0xFFFFEA70)
                : const Color(0xFF80D8FF),
            fontSize: event.type == dom.SimulationEventType.charterPromoted
                ? 15.0
                : 11.5,
            duration: event.type == dom.SimulationEventType.charterPromoted
                ? 1.6
                : 1.0,
          ),
        );
      case dom.SimulationEventType.heroKnockedOut:
        spawn(
          FloatingBarkComponent(
            position: pos + Vector2(0, -46),
            text: 'Need Rescue Cart!',
          ),
        );
      case dom.SimulationEventType.heroPromoted:
      case dom.SimulationEventType.grandmasterWingBuilt:
        spawn(LevelUpPillarComponent(position: pos));
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        if (event.text.isNotEmpty) {
          spawn(
            FloatingNumberComponent(
              position: pos + Vector2(0, -46),
              text: event.text,
              color: const Color(0xFFFFEA70),
              fontSize: 14.5,
              duration: 1.6,
            ),
          );
        }
      case dom.SimulationEventType.dungeonHornSounded:
        spawn(AegisCastVfxComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.5,
            duration: 1.4,
          ),
        );
      case dom.SimulationEventType.dungeonRoomCleared:
      case dom.SimulationEventType.dungeonClericRevive:
        spawn(HealSparkleComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -36),
            text: event.text,
            color: const Color(0xFF69F0AE),
            fontSize: 13.0,
            duration: 1.2,
          ),
        );
      case dom.SimulationEventType.dungeonCleared:
        spawn(CoinPopComponent(position: pos));
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -46),
            text: event.text,
            color: const Color(0xFFFFEA70),
            fontSize: 15.0,
            duration: 1.8,
          ),
        );
      case dom.SimulationEventType.dungeonFailed:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: const Color(0xFFEF5350),
            fontSize: 13.0,
            duration: 1.5,
          ),
        );
      case dom.SimulationEventType.dungeonBossSkill:
        spawn(
          FireballSpellComponent(
            origin: pos,
            epicenter: pos,
            maxRadius: 56.0,
          ),
        );
      case dom.SimulationEventType.t2SkillCast:
      case dom.SimulationEventType.t3UltimateCast:
        spawn(
          FireballSpellComponent(
            origin: pos,
            epicenter: target,
            maxRadius: event.radius > 0 ? event.radius : 64.0,
          ),
        );
      case dom.SimulationEventType.apexSovereignDefeated:
      case dom.SimulationEventType.charterFounded:
        spawn(LevelUpPillarComponent(position: pos));
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -28)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
            color: const Color(0xFFFFEA70),
            fontSize: 15.0,
            duration: 2.0,
          ),
        );
      case dom.SimulationEventType.abyssalRaidCleared:
      case dom.SimulationEventType.crownSealsEarned:
      case dom.SimulationEventType.skillNodeUnlocked:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -20)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: const Color(0xFFCE93D8),
            fontSize: 14.0,
            duration: 1.6,
          ),
        );
      case dom.SimulationEventType.caravanTariffArrived:
        spawn(CoinPopComponent(position: pos));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -36),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.5,
            duration: 1.3,
          ),
        );
      case dom.SimulationEventType.heroHired:
        final bool isRarePlus = event.value >= dom.HeroRarity.rare.index;
        if (isRarePlus) {
          spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        }
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: switch (event.value) {
              4 => const Color(0xFFFF6EC7),
              3 => const Color(0xFFFFD54F),
              2 => const Color(0xFFCE93D8),
              1 => const Color(0xFF64B5F6),
              _ => const Color(0xFFFFF8E1),
            },
            fontSize: isRarePlus ? 13.0 : 11.5,
            duration: 1.4,
          ),
        );
      case dom.SimulationEventType.heroRetired:
        spawn(
          FloatingBarkComponent(
            position: pos + Vector2(0, -44),
            text: event.text,
          ),
        );
      case dom.SimulationEventType.tavernRefreshed:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -36),
            text: event.text,
            color: const Color(0xFFFFE082),
            fontSize: 11.0,
            duration: 1.0,
          ),
        );
      case dom.SimulationEventType.goldenSightingSpawned:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -18)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -38),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.0,
            duration: 1.6,
          ),
        );
      case dom.SimulationEventType.goldenSightingDefeated:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -44),
            text: event.text,
            color: const Color(0xFFFFF176),
            fontSize: 14.0,
            duration: 1.7,
          ),
        );
      case dom.SimulationEventType.goldenSightingEscaped:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -32),
            text: event.text,
            color: const Color(0xFFFFCC80),
            fontSize: 11.5,
            duration: 1.3,
          ),
        );
      case dom.SimulationEventType.masteryUpgraded:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -20)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: Color(
              dom.GearMasteryCatalog.byRank(event.value).tintColorHex,
            ),
            fontSize: 12.5,
            duration: 1.4,
          ),
        );
      case dom.SimulationEventType.relicDiscovered:
      case dom.SimulationEventType.relicUpgraded:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -44),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.5,
            duration: 1.7,
          ),
        );
      case dom.SimulationEventType.curioWagonArrived:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -40),
            text: event.text,
            color: const Color(0xFFE1BEE7),
            fontSize: 12.5,
            duration: 1.6,
          ),
        );
      case dom.SimulationEventType.curioWagonDeparted:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -32),
            text: event.text,
            color: const Color(0xFFBCAAA4),
            fontSize: 11.0,
            duration: 1.2,
          ),
        );
      case dom.SimulationEventType.deedTierCompleted:
      case dom.SimulationEventType.deedMilestoneClaimed:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -46),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.5,
            duration: 1.7,
          ),
        );
      case dom.SimulationEventType.tauntCast:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -34),
            text: event.text.isNotEmpty ? event.text : 'TAUNT!',
            color: const Color(0xFFFF8A65),
            fontSize: 11.5,
            duration: 0.9,
          ),
        );
      case dom.SimulationEventType.monsterDartShot:
        final Vector2 dartTarget = event.targetPosition != null
            ? Vector2(event.targetPosition!.x, event.targetPosition!.y)
            : (pos + Vector2(40, 0));
        spawn(
          ArcaneBoltComponent(
            origin: pos,
            target: dartTarget,
          ),
        );
      case dom.SimulationEventType.monsterHexBolt:
        final Vector2 hexTarget = event.targetPosition != null
            ? Vector2(event.targetPosition!.x, event.targetPosition!.y)
            : (pos + Vector2(40, 0));
        spawn(
          ArcaneBoltComponent(
            origin: pos,
            target: hexTarget,
          ),
        );
      case dom.SimulationEventType.siegeWarning:
      case dom.SimulationEventType.siegeStarted:
      case dom.SimulationEventType.siegeAlarmRung:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
            color: const Color(0xFFFF7043),
            fontSize: 13.5,
            duration: 2.0,
          ),
        );
      case dom.SimulationEventType.siegeDefeated:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -28)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 14.0,
            duration: 2.0,
          ),
        );
      case dom.SimulationEventType.siegeBreached:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
            color: const Color(0xFFEF5350),
            fontSize: 13.5,
            duration: 2.0,
          ),
        );
      case dom.SimulationEventType.watchtowerVolley:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -34),
            text: event.text,
            color: const Color(0xFFFFB74D),
            fontSize: 11.5,
            duration: 0.9,
          ),
        );
      case dom.SimulationEventType.contractCompleted:
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -44),
            text: event.text,
            color: const Color(0xFFFFE082),
            fontSize: 12.5,
            duration: 1.8,
          ),
        );
      case dom.SimulationEventType.contractClaimed:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -24)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -46),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 13.0,
            duration: 1.8,
          ),
        );
      case dom.SimulationEventType.festivalStarted:
        spawn(PromotionConfettiComponent(position: pos + Vector2(0, -30)));
        spawn(
          FloatingNumberComponent(
            position: pos + Vector2(0, -52),
            text: event.text,
            color: const Color(0xFFFFF176),
            fontSize: 14.0,
            duration: 2.2,
          ),
        );
    }
    return added;
  }
}
