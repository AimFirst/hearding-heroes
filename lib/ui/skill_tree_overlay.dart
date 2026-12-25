import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';

/// Interactive 360-degree pannable and zoomable CustomPainter overlay for the
/// Royal Guild Skill Tree constellation web (`ROOT_STANDARD` + 4 quadrants).
class RadialSkillTreeOverlay extends StatefulWidget {
  /// Creates the radial skill tree overlay.
  const RadialSkillTreeOverlay({super.key});

  @override
  State<RadialSkillTreeOverlay> createState() => _RadialSkillTreeOverlayState();
}

class _RadialSkillTreeOverlayState extends State<RadialSkillTreeOverlay> {
  Offset _pan = Offset.zero;
  double _zoom = 0.56;
  double _scaleStartZoom = 0.56;
  String _selectedNodeId = 'ROOT_STANDARD';
  Size _canvasSize = const Size(380, 480);

  static const double _minZoom = 0.30;
  static const double _maxZoom = 1.65;

  void _adjustZoom(double factor) {
    setState(() {
      _zoom = (_zoom * factor).clamp(_minZoom, _maxZoom);
    });
  }

  void _recenter() {
    setState(() {
      _pan = Offset.zero;
      _zoom = 0.56;
    });
  }

  Offset _worldToScreen(Vector2 pos, Size size) {
    return Offset(
      size.width / 2 + _pan.dx + pos.x * _zoom,
      size.height / 2 + _pan.dy + pos.y * _zoom,
    );
  }

  void _handleTapUp(
    TapUpDetails details,
    List<SkillNodeSnapshot> nodes,
  ) {
    final Offset local = details.localPosition;
    SkillNodeSnapshot? best;
    double bestDist = 32.0;
    for (final SkillNodeSnapshot node in nodes) {
      final Offset screen = _worldToScreen(node.position, _canvasSize);
      final double dist = (local - screen).distance;
      if (dist <= bestDist) {
        bestDist = dist;
        best = node;
      }
    }
    if (best != null) {
      setState(() {
        _selectedNodeId = best!.id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        final List<SkillNodeSnapshot> nodes = vm.skillTreeNodes;
        SkillNodeSnapshot selected = nodes.first;
        for (final SkillNodeSnapshot n in nodes) {
          if (n.id == _selectedNodeId) {
            selected = n;
            break;
          }
        }

        return Container(
          color: const Color(0xF511131D),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Top Header Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C2030),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF7B6342),
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Text(
                                'Royal Guild Skill Tree',
                                style: TextStyle(
                                  color: Color(0xFFFFE082),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '${nodes.where((SkillNodeSnapshot n) => n.currentRank > 0).length}/${nodes.length} Constellation Nodes • Drag & Pinch/Scroll',
                                style: const TextStyle(
                                  color: Color(0xFFB0BEC5),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B2138),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCE93D8)),
                          ),
                          child: Text(
                            '${vm.crownSeals}♛',
                            style: const TextStyle(
                              color: Color(0xFFF3E5F5),
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: vm.closeSkillTree,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF392F25),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFF8C6E4B),
                                ),
                              ),
                              child: const Text(
                                'Close',
                                style: TextStyle(
                                  color: Color(0xFFFFF8E1),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Interactive 360° Constellation Canvas
                Expanded(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      _canvasSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: Listener(
                              onPointerSignal: (PointerSignalEvent event) {
                                if (event is PointerScrollEvent) {
                                  final double factor =
                                      event.scrollDelta.dy < 0 ? 1.1 : 0.9;
                                  _adjustZoom(factor);
                                }
                              },
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onScaleStart: (ScaleStartDetails details) {
                                  _scaleStartZoom = _zoom;
                                },
                                onScaleUpdate: (ScaleUpdateDetails details) {
                                  setState(() {
                                    _pan += details.focalPointDelta;
                                    if (details.scale != 1.0) {
                                      _zoom = (_scaleStartZoom * details.scale)
                                          .clamp(_minZoom, _maxZoom);
                                    }
                                  });
                                },
                                onTapUp: (TapUpDetails details) =>
                                    _handleTapUp(details, nodes),
                                child: ClipRect(
                                  child: CustomPaint(
                                    painter: _RadialSkillTreePainter(
                                      nodes: nodes,
                                      selectedNodeId: selected.id,
                                      pan: _pan,
                                      zoom: _zoom,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 10,
                            top: 8,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _ZoomBtn(
                                  label: '+',
                                  onTap: () => _adjustZoom(1.18),
                                ),
                                const SizedBox(height: 5),
                                _ZoomBtn(
                                  label: '-',
                                  onTap: () => _adjustZoom(0.84),
                                ),
                                const SizedBox(height: 5),
                                _ZoomBtn(
                                  label: '⊙',
                                  onTap: _recenter,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Bottom Selected Node Inspector Card
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                  child: _NodeDetailCard(
                    node: selected,
                    crownSeals: vm.crownSeals,
                    onUpgrade: () => vm.unlockSkillNode(selected.id),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  const _ZoomBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xDD1C2030),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF7B6342)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFFFFE082),
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _NodeDetailCard extends StatelessWidget {
  const _NodeDetailCard({
    required this.node,
    required this.crownSeals,
    required this.onUpgrade,
  });

  final SkillNodeSnapshot node;
  final int crownSeals;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final (String quadLabel, Color quadColor) = switch (node.quadrant) {
      SkillTreeQuadrant.root => ('Root Standard', const Color(0xFFFFD54F)),
      SkillTreeQuadrant.martial => ('Iron & Might', const Color(0xFFEF5350)),
      SkillTreeQuadrant.arcaneFaith =>
        ('Arcane & Ruin', const Color(0xFF4FC3F7)),
      SkillTreeQuadrant.civicCommerce =>
        ('Commerce & Cunning', const Color(0xFF81C784)),
      SkillTreeQuadrant.pioneerSovereign =>
        ('Sanctuary & Legacy', const Color(0xFFCE93D8)),
    };

    final String actionLabel;
    if (node.isMaxed) {
      actionLabel = 'Maxed ★';
    } else if (!node.prereqsMet) {
      actionLabel = 'Locked (${node.nextCost ?? 0}♛)';
    } else {
      actionLabel = node.currentRank == 0
          ? 'Unlock (${node.nextCost ?? 0}♛)'
          : 'Rank Up (${node.nextCost ?? 0}♛)';
    }

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1F2C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: node.canUpgrade
              ? const Color(0xFFFFD54F)
              : quadColor.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: quadColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: quadColor.withValues(alpha: 0.75)),
                ),
                child: Text(
                  quadLabel,
                  style: TextStyle(
                    color: quadColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  node.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFFF8E1),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                'Rank ${node.currentRank}/${node.maxRank}',
                style: const TextStyle(
                  color: Color(0xFFFFE082),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            node.description,
            style: const TextStyle(
              color: Color(0xFFE0D7CE),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  node.prerequisiteSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: node.prereqsMet
                        ? const Color(0xFFA5D6A7)
                        : const Color(0xFF90A4AE),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              MouseRegion(
                cursor: node.canUpgrade
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                child: GestureDetector(
                  onTap: node.canUpgrade ? onUpgrade : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: node.isMaxed
                          ? const Color(0xFF2E5C3E)
                          : (node.canUpgrade
                              ? const Color(0xFFD99335)
                              : const Color(0xFF35323A)),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: node.isMaxed
                            ? const Color(0xFF66BB6A)
                            : (node.canUpgrade
                                ? const Color(0xFFFFE082)
                                : const Color(0xFF5A5663)),
                      ),
                    ),
                    child: Text(
                      actionLabel,
                      style: TextStyle(
                        color: node.isMaxed
                            ? const Color(0xFFC8E6C9)
                            : (node.canUpgrade
                                ? const Color(0xFF1F160D)
                                : const Color(0xFF9E98A6)),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadialSkillTreePainter extends CustomPainter {
  _RadialSkillTreePainter({
    required this.nodes,
    required this.selectedNodeId,
    required this.pan,
    required this.zoom,
  });

  final List<SkillNodeSnapshot> nodes;
  final String selectedNodeId;
  final Offset pan;
  final double zoom;

  static const Color _bgColor = Color(0xFF10131F);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = _bgColor,
    );

    final Offset origin = Offset(size.width / 2 + pan.dx, size.height / 2 + pan.dy);

    // Subtle decorative starfield.
    final math.Random rng = math.Random(104);
    final Paint starPaint = Paint()..color = const Color(0x44FFF8E1);
    for (int i = 0; i < 65; i++) {
      final double sx = (rng.nextDouble() * 1400.0 - 700.0) * zoom + origin.dx;
      final double sy = (rng.nextDouble() * 1400.0 - 700.0) * zoom + origin.dy;
      canvas.drawCircle(Offset(sx, sy), (1.0 + (i % 2) * 0.8), starPaint);
    }

    // Concentric constellation guide rings.
    final Paint ringPaint = Paint()
      ..color = const Color(0x2290A4AE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final double r in <double>[110.0, 210.0, 325.0, 415.0, 505.0]) {
      canvas.drawCircle(origin, r * zoom, ringPaint);
    }

    // Four directional quadrant compass labels.
    _paintQuadrantLabel(
      canvas,
      origin + Offset(0, -565.0 * zoom),
      'ARCANE & RUIN',
      const Color(0xFF4FC3F7),
    );
    _paintQuadrantLabel(
      canvas,
      origin + Offset(-565.0 * zoom, 0),
      'IRON & MIGHT',
      const Color(0xFFEF5350),
    );
    _paintQuadrantLabel(
      canvas,
      origin + Offset(565.0 * zoom, 0),
      'COMMERCE & CUNNING',
      const Color(0xFF81C784),
    );
    _paintQuadrantLabel(
      canvas,
      origin + Offset(0, 565.0 * zoom),
      'SANCTUARY & LEGACY',
      const Color(0xFFCE93D8),
    );

    final Map<String, SkillNodeSnapshot> byId = <String, SkillNodeSnapshot>{
      for (final SkillNodeSnapshot n in nodes) n.id: n,
    };

    // 1. Dependency lines (render beneath nodes).
    final Paint linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final SkillNodeSnapshot node in nodes) {
      final Offset to = origin + Offset(node.position.x, node.position.y) * zoom;
      final List<String> allParents = <String>[
        ...node.requiredAllNodeIds,
        ...node.requiredAnyNodeIds,
      ];
      for (final String parentId in allParents) {
        final SkillNodeSnapshot? parent = byId[parentId];
        if (parent == null) {
          continue;
        }
        final Offset from =
            origin + Offset(parent.position.x, parent.position.y) * zoom;
        final bool crossQuad = parent.quadrant != node.quadrant &&
            parent.quadrant != SkillTreeQuadrant.root;
        final bool satisfied = parent.isMaxed;
        final bool activeEdge = satisfied && node.currentRank > 0;

        linePaint
          ..color = activeEdge
              ? const Color(0xFFFFD54F)
              : (satisfied
                  ? const Color(0xBB81D4FA)
                  : const Color(0x44607D8B))
          ..strokeWidth = activeEdge ? 2.8 : (satisfied ? 2.0 : 1.3);

        if (crossQuad) {
          final Offset mid = Offset.lerp(from, to, 0.5)!;
          final Offset control = Offset.lerp(mid, origin, 0.35)!;
          final Path arc = Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
          canvas.drawPath(arc, linePaint);
        } else {
          canvas.drawLine(from, to, linePaint);
        }
      }
    }

    // 2. Nodes.
    final Paint fillPaint = Paint();
    final Paint strokePaint = Paint()..style = PaintingStyle.stroke;

    for (final SkillNodeSnapshot node in nodes) {
      final Offset pos =
          origin + Offset(node.position.x, node.position.y) * zoom;
      final Color quadColor = switch (node.quadrant) {
        SkillTreeQuadrant.root => const Color(0xFFFFD54F),
        SkillTreeQuadrant.martial => const Color(0xFFEF5350),
        SkillTreeQuadrant.arcaneFaith => const Color(0xFF4FC3F7),
        SkillTreeQuadrant.civicCommerce => const Color(0xFF81C784),
        SkillTreeQuadrant.pioneerSovereign => const Color(0xFFCE93D8),
      };

      final double baseR = node.id == 'ROOT_STANDARD'
          ? 24.0
          : (node.isKeystone ? 19.0 : 16.5);
      final double r = (baseR * zoom).clamp(11.0, 34.0);
      final bool isSelected = node.id == selectedNodeId;

      if (node.canUpgrade) {
        fillPaint.color = const Color(0x44FFD54F);
        canvas.drawCircle(pos, r + 6.0, fillPaint);
      }

      if (isSelected) {
        strokePaint
          ..color = const Color(0xFFFFF8E1)
          ..strokeWidth = 2.6;
        canvas.drawCircle(pos, r + 4.0, strokePaint);
      }

      final Color bodyColor;
      final Color borderColor;
      if (node.isMaxed) {
        bodyColor = quadColor.withValues(alpha: 0.38);
        borderColor = const Color(0xFFFFD54F);
      } else if (node.currentRank > 0) {
        bodyColor = quadColor.withValues(alpha: 0.28);
        borderColor = quadColor;
      } else if (node.prereqsMet) {
        bodyColor = const Color(0xFF23283A);
        borderColor = quadColor.withValues(alpha: 0.85);
      } else {
        bodyColor = const Color(0xFF171A26);
        borderColor = const Color(0xFF455A64);
      }

      fillPaint.color = bodyColor;
      strokePaint
        ..color = borderColor
        ..strokeWidth = node.isMaxed ? 2.4 : 1.7;

      if (node.isKeystone && node.id != 'ROOT_STANDARD') {
        final Path diamond = Path()
          ..moveTo(pos.dx, pos.dy - r)
          ..lineTo(pos.dx + r, pos.dy)
          ..lineTo(pos.dx, pos.dy + r)
          ..lineTo(pos.dx - r, pos.dy)
          ..close();
        canvas.drawPath(diamond, fillPaint);
        canvas.drawPath(diamond, strokePaint);
      } else {
        canvas.drawCircle(pos, r, fillPaint);
        canvas.drawCircle(pos, r, strokePaint);
      }

      final String badgeText = node.id == 'ROOT_STANDARD'
          ? '★'
          : (node.isKeystone
              ? (node.isMaxed ? '✓' : '◆')
              : '${node.currentRank}/${node.maxRank}');
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: badgeText,
          style: TextStyle(
            color: node.prereqsMet || node.currentRank > 0
                ? const Color(0xFFFFF8E1)
                : const Color(0xFF78909C),
            fontSize: (r * 0.62).clamp(8.5, 13.0),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));

      if (zoom >= 0.56) {
        final TextPainter nameTp = TextPainter(
          text: TextSpan(
            text: _shortNodeName(node.name),
            style: TextStyle(
              color: node.prereqsMet || node.currentRank > 0
                  ? const Color(0xFFE0E0E0)
                  : const Color(0xFF78909C),
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        nameTp.paint(
          canvas,
          Offset(pos.dx - nameTp.width / 2, pos.dy + r + 3.0),
        );
      }
    }
  }

  void _paintQuadrantLabel(
    Canvas canvas,
    Offset pos,
    String text,
    Color color,
  ) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color.withValues(alpha: 0.78),
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  static String _shortNodeName(String name) {
    return name
        .replaceAll(' Blueprint', '')
        .replaceAll(' Grandmaster Wing', ' Wing')
        .replaceAll(' Pioneer Caravan Slot', ' Slot');
  }

  @override
  bool shouldRepaint(covariant _RadialSkillTreePainter oldDelegate) {
    return oldDelegate.selectedNodeId != selectedNodeId ||
        oldDelegate.pan != pan ||
        oldDelegate.zoom != zoom ||
        oldDelegate.nodes != nodes;
  }
}
