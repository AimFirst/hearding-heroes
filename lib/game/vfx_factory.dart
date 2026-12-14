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
  }

  final String text;
  final Color color;
  final double fontSize;
  final double duration;
  final double riseSpeed;

  late final TextPainter _painter;
  double _elapsed = 0.0;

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
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(255, 255, 255, alpha));
    _painter.paint(canvas, Offset(-_painter.width / 2, -_painter.height / 2));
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

/// Level-Up Pillar: 32x200 golden beam + 16 rising star particles at 120 px/s
/// + `"LEVEL UP!"` badge rising 24px over 1.2s.
class LevelUpPillarComponent extends PositionComponent {
  /// Creates a Level-Up Pillar effect centered on [position].
  LevelUpPillarComponent({required Vector2 position})
      : super(position: position, priority: 85) {
    final math.Random rng = math.Random(7);
    for (int i = 0; i < 16; i++) {
      _starX[i] = (rng.nextDouble() - 0.5) * 28.0;
      _starY[i] = rng.nextDouble() * -24.0;
    }
    _textPainter = TextPainter(
      text: const TextSpan(
        text: 'LEVEL UP!',
        style: TextStyle(
          color: Color(0xFFFFEA70),
          fontSize: 13.0,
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
  }

  final List<double> _starX = List<double>.filled(16, 0.0);
  final List<double> _starY = List<double>.filled(16, 0.0);
  late final TextPainter _textPainter;
  final Paint _beamPaint = Paint();
  final Paint _starPaint = Paint();
  double _elapsed = 0.0;
  static const double _duration = 1.2;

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
    final double alpha = progress < 0.25
        ? progress / 0.25
        : (1.0 - (progress - 0.25) / 0.75).clamp(0.0, 1.0);

    const Rect beamRect = Rect.fromLTWH(-16.0, -200.0, 32.0, 200.0);
    _beamPaint.shader = ui.Gradient.linear(
      const Offset(0, -200),
      const Offset(0, 0),
      <Color>[
        const Color(0xFFFFE57F).withValues(alpha: 0.0),
        const Color(0xFFFFD54F).withValues(alpha: 0.55 * alpha),
      ],
    );
    canvas.drawRect(beamRect, _beamPaint);

    _starPaint.color = const Color(0xFFFFF59D).withValues(alpha: alpha);
    for (int i = 0; i < 16; i++) {
      final Offset p = Offset(_starX[i], _starY[i]);
      canvas.drawCircle(p, 2.2, _starPaint);
    }

    final double textY = -44.0 - 24.0 * progress;
    canvas.saveLayer(
      null,
      Paint()..color = Color.fromRGBO(255, 255, 255, alpha),
    );
    _textPainter.paint(canvas, Offset(-_textPainter.width / 2, textY));
    canvas.restore();
  }
}

/// Expanding AoE spell ring burst for Fireball (48px) and Frost Nova (80px).
class SpellRingBurstComponent extends PositionComponent {
  /// Creates an expanding AoE spell burst at [position].
  SpellRingBurstComponent({
    required Vector2 position,
    required this.maxRadius,
    required this.color,
  }) : super(position: position, priority: 70);

  final double maxRadius;
  final Color color;
  final Paint _fillPaint = Paint();
  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  double _elapsed = 0.0;
  static const double _duration = 0.45;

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
    final double r = math.max(6.0, maxRadius * t);
    final double alpha = (1.0 - t).clamp(0.0, 1.0);

    _fillPaint.color = color.withValues(alpha: 0.28 * alpha);
    _strokePaint.color = color.withValues(alpha: 0.85 * alpha);
    canvas.drawCircle(Offset.zero, r, _fillPaint);
    canvas.drawCircle(Offset.zero, r, _strokePaint);
  }
}

/// Spawns and caps concurrent VFX components on [world] to keep 60 FPS smooth.
class VfxFactory {
  /// Creates a VFX factory attached to [world].
  VfxFactory(this.world);

  /// Target Flame world receiving VFX children.
  final World world;

  static const int _maxConcurrentVfx = 48;

  /// Translates a [dom.SimulationEvent] into bounded visual effects.
  void emitForEvent(dom.SimulationEvent event) {
    final int currentVfx = world.children.where((Component c) {
      return c is FloatingNumberComponent ||
          c is CoinPopComponent ||
          c is LevelUpPillarComponent ||
          c is SpellRingBurstComponent ||
          c is FloatingBarkComponent;
    }).length;
    if (currentVfx >= _maxConcurrentVfx) {
      return;
    }

    final Vector2 pos = Vector2(event.position.x, event.position.y);
    switch (event.type) {
      case dom.SimulationEventType.damageNumber:
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -24),
            text: event.text,
            color: const Color(0xFFFFFFFF),
            fontSize: 12.5,
          ),
        );
      case dom.SimulationEventType.critNumber:
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -28),
            text: event.text,
            color: const Color(0xFFFFEB3B),
            fontSize: 16.5,
          ),
        );
      case dom.SimulationEventType.coinPop:
        world.add(CoinPopComponent(position: pos));
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -20),
            text: event.text,
            color: const Color(0xFFFFD54F),
            fontSize: 12.0,
          ),
        );
      case dom.SimulationEventType.levelUp:
        world.add(LevelUpPillarComponent(position: pos));
      case dom.SimulationEventType.fireballCast:
        world.add(
          SpellRingBurstComponent(
            position: pos,
            maxRadius: event.radius > 0 ? event.radius : 48.0,
            color: const Color(0xFFFF6D00),
          ),
        );
      case dom.SimulationEventType.frostNovaCast:
        world.add(
          SpellRingBurstComponent(
            position: pos,
            maxRadius: event.radius > 0 ? event.radius : 80.0,
            color: const Color(0xFF40C4FF),
          ),
        );
      case dom.SimulationEventType.aegisCast:
        world.add(
          SpellRingBurstComponent(
            position: pos,
            maxRadius: 34.0,
            color: const Color(0xFF00E5FF),
          ),
        );
      case dom.SimulationEventType.potionDrink:
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -24),
            text: event.text,
            color: const Color(0xFF69F0AE),
            fontSize: 12.5,
          ),
        );
      case dom.SimulationEventType.speechBark:
        world.add(
          FloatingBarkComponent(
            position: pos + Vector2(0, -48),
            text: event.text,
          ),
        );
      case dom.SimulationEventType.bountyClaimed:
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -34),
            text: event.text,
            color: const Color(0xFFFFAB40),
            fontSize: 14.0,
          ),
        );
      case dom.SimulationEventType.townPurchase:
      case dom.SimulationEventType.buildingUpgraded:
      case dom.SimulationEventType.skillResearched:
      case dom.SimulationEventType.heroRecovered:
        world.add(
          FloatingNumberComponent(
            position: pos + Vector2(0, -36),
            text: event.text,
            color: const Color(0xFF80D8FF),
            fontSize: 11.5,
            duration: 1.0,
          ),
        );
      case dom.SimulationEventType.heroKnockedOut:
        world.add(
          FloatingBarkComponent(
            position: pos + Vector2(0, -46),
            text: 'Need Rescue Cart!',
          ),
        );
    }
  }
}
