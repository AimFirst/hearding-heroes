import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/town_view_model.dart';

/// Fixed top HUD bar displaying Treasury gold, active/resting hero counts,
/// and simulation speed controls (`Pause`, `1x`, `2x`).
class TopHudBar extends StatelessWidget {
  /// Creates the top HUD bar.
  const TopHudBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        return SafeArea(
          bottom: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xEE211B16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF7D6242), width: 1.5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                _GoldPill(gold: vm.treasuryGold),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroesPill(
                    activeCount: vm.activeHeroCount,
                    restingCount: vm.restingHeroCount,
                  ),
                ),
                const SizedBox(width: 6),
                _SpeedControls(
                  timeScale: vm.timeScale,
                  onSelect: vm.setTimeScale,
                ),
                const SizedBox(width: 6),
                _HomeRecenterButton(
                  onTap: vm.requestCameraRecenter,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GoldPill extends StatelessWidget {
  const _GoldPill({required this.gold});

  final int gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF33271D),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD4A037)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: const Color(0xFFFFD54F),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFB26A00), width: 1.2),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '${gold}g',
            style: const TextStyle(
              color: Color(0xFFFFE082),
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroesPill extends StatelessWidget {
  const _HeroesPill({
    required this.activeCount,
    required this.restingCount,
  });

  final int activeCount;
  final int restingCount;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$activeCount Active • $restingCount Rest',
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Color(0xFFF5EFE6),
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _SpeedControls extends StatelessWidget {
  const _SpeedControls({
    required this.timeScale,
    required this.onSelect,
  });

  final double timeScale;
  final void Function(double scale) onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SpeedButton(
          label: 'II',
          selected: timeScale == 0.0,
          onTap: () => onSelect(0.0),
        ),
        const SizedBox(width: 4),
        _SpeedButton(
          label: '1x',
          selected: timeScale == 1.0,
          onTap: () => onSelect(1.0),
        ),
        const SizedBox(width: 4),
        _SpeedButton(
          label: '2x',
          selected: timeScale == 2.0,
          onTap: () => onSelect(2.0),
        ),
      ],
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color:
                selected ? const Color(0xFFE09F3E) : const Color(0xFF3A3027),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: selected
                  ? const Color(0xFFFFE082)
                  : const Color(0xFF6B5947),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? const Color(0xFF1E1710)
                  : const Color(0xFFEFE6D8),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeRecenterButton extends StatelessWidget {
  const _HomeRecenterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 26,
          height: 24,
          decoration: BoxDecoration(
            color: const Color(0xFF3A3027),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0xFF6B5947)),
          ),
          child: const CustomPaint(
            painter: _HomeIconPainter(),
          ),
        ),
      ),
    );
  }
}

class _HomeIconPainter extends CustomPainter {
  const _HomeIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint fill = Paint()
      ..color = const Color(0xFFFFE082)
      ..style = PaintingStyle.fill;
    final Path roof = Path()
      ..moveTo(c.dx - 7.0, c.dy)
      ..lineTo(c.dx, c.dy - 6.5)
      ..lineTo(c.dx + 7.0, c.dy)
      ..close();
    canvas.drawPath(roof, fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(c.dx - 4.8, c.dy - 0.5, c.dx + 4.8, c.dy + 6.0),
        const Radius.circular(1.2),
      ),
      fill,
    );
    canvas.drawRect(
      Rect.fromLTRB(c.dx - 1.5, c.dy + 2.0, c.dx + 1.5, c.dy + 6.0),
      Paint()..color = const Color(0xFF3A3027),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
