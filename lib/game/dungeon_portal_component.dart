import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// Renders an interactive Set-Piece Dungeon Portal on the Perimeter Wilds
/// with glowing arcane vortex runes, muster/raid indicators, and Charter locks.
class DungeonPortalComponent extends PositionComponent
    with TapCallbacks, HoverCallbacks {
  /// Creates a portal component backed by [portal].
  DungeonPortalComponent({
    required this.portal,
    required this.assets,
    required this.onTapDungeon,
    required this.isSelectedCallback,
  }) : super(
          position: Vector2(portal.position.x, portal.position.y),
          size: Vector2(104.0, 104.0),
          anchor: Anchor.center,
          priority: 26,
        ) {
    _titlePainter = TextPainter(
      text: TextSpan(
        text: portal.config.name,
        style: const TextStyle(
          color: Color(0xFFFFF8E1),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// Domain portal state.
  final dom.DungeonPortalState portal;

  /// Preloaded asset registry for stone archway sprites.
  final GameAssetRegistry assets;

  /// Callback invoked when the player taps this portal.
  final void Function(String dungeonId) onTapDungeon;

  /// Callback checking if this dungeon is currently inspected.
  final bool Function(String dungeonId) isSelectedCallback;

  late final TextPainter _titlePainter;
  final TextPainter _statusPainter = TextPainter(textDirection: TextDirection.ltr);
  String _cachedStatus = '';
  double _animTime = 0.0;
  bool _hovered = false;

  final Paint _shadowPaint = Paint()..color = const Color(0x48100C08);
  final Paint _stonePaint = Paint()..color = const Color(0xFF6B655E);
  final Paint _stoneDarkPaint = Paint()..color = const Color(0xFF47423C);
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF211B16)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..strokeJoin = StrokeJoin.round;
  final Paint _vortexPaint = Paint();
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4;
  final Paint _pillBgPaint = Paint()..color = const Color(0xE01B1622);

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    if (position.x != portal.position.x || position.y != portal.position.y) {
      position.setValues(portal.position.x, portal.position.y);
    }

    final String nextStatus;
    if (!portal.isUnlocked) {
      nextStatus = portal.config.requiresApexDefeated
          ? 'Defeat Apex Sovereign'
          : 'Unlocks ${portal.config.requiredCharterStar}★';
    } else if (portal.status == dom.DungeonStatus.mustering) {
      nextStatus = 'Muster ${portal.timerSec.ceil()}s';
    } else if (portal.status == dom.DungeonStatus.inProgress) {
      nextStatus =
          'Raid ${portal.currentRoomNumber}/${portal.config.rooms.length}';
    } else if (portal.status == dom.DungeonStatus.cooldown) {
      nextStatus = '${portal.timerSec.ceil()}s';
    } else if (portal.config.tier == dom.DungeonTier.apexSovereign) {
      nextStatus = 'Apex Lv.${portal.config.recommendedLevel} • Prestige';
    } else if (portal.config.tier == dom.DungeonTier.abyssalEndgame) {
      nextStatus =
          'Abyssal Lv.${portal.config.recommendedLevel} • +${portal.config.crownSealReward}♛';
    } else {
      nextStatus =
          'Lv.${portal.config.recommendedLevel} • +${portal.config.bossShardReward}◆';
    }

    if (nextStatus != _cachedStatus) {
      _cachedStatus = nextStatus;
      _statusPainter
        ..text = TextSpan(
          text: nextStatus,
          style: TextStyle(
            color: portal.isUnlocked
                ? const Color(0xFFE1BEE7)
                : const Color(0xFFB0BEC5),
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        )
        ..layout();
    }
  }

  @override
  void onHoverEnter() {
    _hovered = true;
  }

  @override
  void onHoverExit() {
    _hovered = false;
  }

  @override
  void render(Canvas canvas) {
    final Offset center = Offset(size.x / 2, size.y / 2 + 6.0);
    final Color accent = Color(portal.config.accentColorHex);
    final bool selected = isSelectedCallback(portal.config.id);

    // Ground stone plinth shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + 4.0, center.dy + 22.0),
        width: 78.0,
        height: 26.0,
      ),
      _shadowPaint,
    );

    if (selected || _hovered) {
      _ringPaint
        ..color = selected ? const Color(0xFFFFD54F) : const Color(0x99FFE082)
        ..strokeWidth = selected ? 2.8 : 2.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 20.0),
          width: 82.0,
          height: 30.0,
        ),
        _ringPaint,
      );
    }

    // Swirling arcane portal interior (drawn behind the stone archway sprite).
    final Rect archInner = Rect.fromCenter(
      center: Offset(center.dx, center.dy - 2.0),
      width: 40.0,
      height: 50.0,
    );
    _vortexPaint.color = portal.isUnlocked
        ? accent.withValues(alpha: 0.34 + 0.14 * math.sin(_animTime * 3.0))
        : const Color(0x99263238);
    canvas.drawOval(archInner, _vortexPaint);

    if (portal.isUnlocked) {
      _ringPaint
        ..color = accent.withValues(alpha: 0.85)
        ..strokeWidth = 2.0;
      final double pulseR = 14.0 + math.sin(_animTime * 4.0) * 3.0;
      canvas.drawCircle(
        Offset(center.dx, center.dy - 2.0),
        pulseR,
        _ringPaint,
      );
      _vortexPaint.color = const Color(0xCCFFF8E1);
      for (int i = 0; i < 4; i++) {
        final double a = _animTime * 2.2 + i * (math.pi / 2.0);
        canvas.drawCircle(
          Offset(
            center.dx + math.cos(a) * 12.0,
            center.dy - 2.0 + math.sin(a) * 16.0,
          ),
          2.2,
          _vortexPaint,
        );
      }
    }

    final ui.Image? portalImg = assets.sprite('environment/dungeon_portal.png');
    if (portalImg != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        portalImg.width.toDouble(),
        portalImg.height.toDouble(),
      );
      final double aspect = portalImg.width / portalImg.height;
      double drawW = 92.0;
      double drawH = drawW / aspect;
      if (drawH > 92.0) {
        drawH = 92.0;
        drawW = drawH * aspect;
      }
      final Rect dst = Rect.fromCenter(
        center: Offset(center.dx, center.dy - 4.0),
        width: drawW,
        height: drawH,
      );
      canvas.drawImageRect(portalImg, src, dst, _spritePaint);
    } else {
      // Cobbled threshold step & twin carved stone pillars fallback.
      final RRect baseStep = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 20.0),
          width: 68.0,
          height: 16.0,
        ),
        const Radius.circular(6.0),
      );
      canvas.drawRRect(baseStep, _stoneDarkPaint);
      canvas.drawRRect(baseStep, _outlinePaint);

      final RRect leftPillar = RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 29.0, center.dy - 22.0, 12.0, 42.0),
        const Radius.circular(3.0),
      );
      final RRect rightPillar = RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx + 17.0, center.dy - 22.0, 12.0, 42.0),
        const Radius.circular(3.0),
      );
      final RRect lintel = RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 32.0, center.dy - 33.0, 64.0, 14.0),
        const Radius.circular(6.0),
      );
      canvas.drawRRect(leftPillar, _stonePaint);
      canvas.drawRRect(leftPillar, _outlinePaint);
      canvas.drawRRect(rightPillar, _stonePaint);
      canvas.drawRRect(rightPillar, _outlinePaint);
      canvas.drawRRect(lintel, _stonePaint);
      canvas.drawRRect(lintel, _outlinePaint);

      _vortexPaint.color =
          portal.isUnlocked ? accent : const Color(0xFF78909C);
      canvas.drawCircle(Offset(center.dx, center.dy - 26.0), 5.0, _vortexPaint);
      canvas.drawCircle(Offset(center.dx, center.dy - 26.0), 5.0, _outlinePaint);
    }

    // Pulsing beacon when mustering or active raid.
    if (portal.status == dom.DungeonStatus.mustering ||
        portal.status == dom.DungeonStatus.inProgress) {
      final double ringScale = 1.0 + ((_animTime * 1.4) % 1.0) * 0.6;
      _ringPaint
        ..color = (portal.status == dom.DungeonStatus.mustering
                ? const Color(0xFFFFD54F)
                : const Color(0xFFFF7043))
            .withValues(alpha: 0.75)
        ..strokeWidth = 2.4;
      canvas.drawCircle(
        Offset(center.dx, center.dy - 2.0),
        22.0 * ringScale,
        _ringPaint,
      );
    }

    // Status pill cleanly anchored below plinth.
    final double statusW = _statusPainter.width + 12.0;
    final RRect statusPill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 4.0),
        width: statusW,
        height: 15.0,
      ),
      const Radius.circular(6.0),
    );
    canvas.drawRRect(statusPill, _pillBgPaint);
    _statusPainter.paint(
      canvas,
      Offset(size.x / 2 - _statusPainter.width / 2, size.y - 10.0),
    );

    if (_hovered ||
        selected ||
        portal.status == dom.DungeonStatus.mustering ||
        portal.status == dom.DungeonStatus.inProgress) {
      final double titleW = _titlePainter.width + 12.0;
      final RRect titlePill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.x / 2, 4.0),
          width: titleW,
          height: 16.0,
        ),
        const Radius.circular(7.0),
      );
      canvas.drawRRect(titlePill, _pillBgPaint);
      _titlePainter.paint(
        canvas,
        Offset(size.x / 2 - _titlePainter.width / 2, -2.5),
      );
    }
  }

  @override
  void onRemove() {
    _titlePainter.dispose();
    _statusPainter.dispose();
    super.onRemove();
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapDungeon(portal.config.id);
  }
}
