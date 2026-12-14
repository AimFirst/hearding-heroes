import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// Floating personality speech-bubble bark that persists for 2.0 seconds.
class FloatingBarkComponent extends PositionComponent {
  /// Creates a floating speech bubble at [position] displaying [text].
  FloatingBarkComponent({
    required Vector2 position,
    required this.text,
  }) : super(position: position, priority: 90) {
    _painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xFF2B2118),
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: 136.0);
  }

  /// Bark text displayed inside the speech bubble.
  final String text;

  late final TextPainter _painter;
  final Paint _bgPaint = Paint();
  final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  double _elapsed = 0.0;
  static const double _duration = 2.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 8.0 * dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = _elapsed > 1.5
        ? ((_duration - _elapsed) / 0.5).clamp(0.0, 1.0)
        : 1.0;
    if (alpha <= 0.01) {
      return;
    }

    final double boxW = _painter.width + 14.0;
    final double boxH = _painter.height + 10.0;
    final RRect bubble = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: boxW, height: boxH),
      const Radius.circular(8.0),
    );

    _bgPaint.color = const Color(0xFFFFF8E7).withValues(alpha: 0.94 * alpha);
    _borderPaint.color = const Color(0xFF3E2723).withValues(alpha: alpha);

    canvas.drawRRect(bubble, _bgPaint);
    canvas.drawRRect(bubble, _borderPaint);

    canvas.saveLayer(
      null,
      Paint()..color = Color.fromRGBO(255, 255, 255, alpha),
    );
    _painter.paint(canvas, Offset(-_painter.width / 2, -_painter.height / 2));
    canvas.restore();
  }
}
