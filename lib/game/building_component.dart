import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import 'asset_registry.dart';

/// Renders a pre-placed town building with sprite-or-Canvas fallback,
/// directional isometric shadow, and hover/tap inspection support.
class BuildingComponent extends PositionComponent
    with TapCallbacks, HoverCallbacks {
  /// Creates a building component backed by [buildingState].
  BuildingComponent({
    required this.buildingState,
    required this.assets,
    required this.onTapBuilding,
    required this.isSelectedCallback,
    required this.occupantCountCallback,
  }) : super(
          position: Vector2(
            buildingState.position.x,
            buildingState.position.y,
          ),
          size: Vector2(
            buildingState.padWidth > 0.0
                ? buildingState.padWidth
                : buildingState.footprintWidthTiles * 64.0,
            buildingState.padHeight > 0.0
                ? buildingState.padHeight
                : buildingState.footprintHeightTiles * 64.0,
          ),
          anchor: Anchor.center,
          priority: 30 +
              ((buildingState.position.y +
                          (buildingState.padHeight > 0.0
                                  ? buildingState.padHeight
                                  : buildingState.footprintHeightTiles * 64.0) *
                              0.18) *
                      0.02)
                  .round(),
        ) {
    _updateNamePainter();

    _tierPainter = TextPainter(textDirection: TextDirection.ltr);
    _occupantPainter = TextPainter(textDirection: TextDirection.ltr);
    _updateTierText();
    _updateOccupantText(0);
  }

  /// Domain state for this building.
  final dom.BuildingState buildingState;

  /// Preloaded asset registry.
  final GameAssetRegistry assets;

  /// Callback invoked when the player taps this building.
  final void Function(String buildingId) onTapBuilding;

  /// Callback returning whether this building is currently selected.
  final bool Function(String buildingId) isSelectedCallback;

  /// Callback returning how many heroes are currently inside this building.
  final int Function(String buildingId) occupantCountCallback;

  final TextPainter _namePainter = TextPainter(textDirection: TextDirection.ltr);
  late final TextPainter _tierPainter;
  late final TextPainter _occupantPainter;
  String _cachedName = '';
  int _cachedTier = -1;
  int _cachedOccupants = -1;
  bool _isHovered = false;

  final Paint _castShadowPaint = Paint()..color = const Color(0x361E1610);
  final Paint _contactShadowPaint = Paint()..color = const Color(0x5A16100B);
  final Paint _selectionPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;
  final Paint _hoverPaint = Paint()
    ..color = const Color(0x99FFE082)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _roofPaint = Paint();
  final Paint _roofShadePaint = Paint();
  final Paint _roofHighlightPaint = Paint()..color = const Color(0x30FFF8E1);
  final Paint _wallPaint = Paint()..color = const Color(0xFFF3E5AB);
  final Paint _wallShadePaint = Paint()..color = const Color(0xFFD9C7A3);
  final Paint _stonePaint = Paint()..color = const Color(0xFF9E968B);
  final Paint _stoneShadePaint = Paint()..color = const Color(0xFF7B746A);
  final Paint _timberPaint = Paint()..color = const Color(0xFF6B4426);
  final Paint _doorPaint = Paint()..color = const Color(0xFF8C5A33);
  final Paint _glowWindowPaint = Paint()..color = const Color(0xFFFFD15C);
  final Paint _windowGlowHaloPaint = Paint()..color = const Color(0x55FFD54F);
  final Paint _thinInkPaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..strokeJoin = StrokeJoin.round;
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF2D1E12)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeJoin = StrokeJoin.round;
  final Paint _badgeBgPaint = Paint()..color = const Color(0xDD263238);
  final Paint _occupantBgPaint = Paint()..color = const Color(0xEE4A3316);
  final Paint _occupantBorderPaint = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final Paint _occupantDotPaint = Paint()..color = const Color(0xFF69F0AE);
  final Paint _smokePaint = Paint();
  final Paint _doorGlowPaint = Paint();
  final List<double> _smokePhases = <double>[0.0, 0.25, 0.5, 0.75];

  bool get _hasChimneySmoke {
    if (buildingState.kind == dom.BuildingKind.residentialLot) {
      return buildingState.housingTier != dom.HousingTier.emptyLot;
    }
    return buildingState.id == 'inn_cozy_tavern' ||
        buildingState.id == 'weapon_smithy' ||
        buildingState.id == 'cozy_bakery' ||
        buildingState.id == 'apothecary' ||
        buildingState.id == 'runic_forge';
  }

  @override
  void update(double dt) {
    super.update(dt);
    for (int i = 0; i < _smokePhases.length; i++) {
      _smokePhases[i] = (_smokePhases[i] + dt * 0.28) % 1.0;
    }
    if (position.x != buildingState.position.x ||
        position.y != buildingState.position.y) {
      position.setValues(buildingState.position.x, buildingState.position.y);
      final double effH = buildingState.padHeight > 0.0
          ? buildingState.padHeight
          : buildingState.footprintHeightTiles * 64.0;
      priority = 30 + ((buildingState.position.y + effH * 0.18) * 0.02).round();
    }
    if (_cachedName != buildingState.name) {
      _updateNamePainter();
    }
    if (_cachedTier != buildingState.upgradeLevel) {
      _updateTierText();
    }
    final int occ = occupantCountCallback(buildingState.id);
    if (_cachedOccupants != occ) {
      _updateOccupantText(occ);
    }
  }

  @override
  void onHoverEnter() {
    _isHovered = true;
  }

  @override
  void onHoverExit() {
    _isHovered = false;
  }

  @override
  void render(Canvas canvas) {
    final Rect bounds = Rect.fromLTWH(0, 0, size.x, size.y);
    final bool selected = isSelectedCallback(buildingState.id);

    // Directional bottom-right cast shadow + tight contact shadow beneath base.
    final double shadowW = buildingState.id == 'mages_tower'
        ? size.x * 0.62
        : size.x * 0.78;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2 + 12.0, size.y * 0.64),
        width: shadowW,
        height: size.y * 0.34,
      ),
      _castShadowPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2 + 2.0, size.y * 0.60),
        width: shadowW * 0.90,
        height: size.y * 0.25,
      ),
      _contactShadowPaint,
    );

    if (selected || _isHovered) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y * 0.60),
          width: shadowW * 1.04,
          height: size.y * 0.34,
        ),
        selected ? _selectionPaint : _hoverPaint,
      );
    }

    final String? spriteKey = _resolveSpriteKey();
    final ui.Image? sprite =
        spriteKey != null ? assets.sprite(spriteKey) : null;
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final bool isResidential =
          buildingState.kind == dom.BuildingKind.residentialLot;
      final double maxW = isResidential ? size.x * 1.06 : size.x - 8.0;
      final double maxH = isResidential ? size.y * 1.08 : size.y - 6.0;
      final double aspect = sprite.width / sprite.height;
      double drawW = maxW;
      double drawH = drawW / aspect;
      if (drawH > maxH) {
        drawH = maxH;
        drawW = drawH * aspect;
      }
      final Rect dst = Rect.fromCenter(
        center: Offset(size.x / 2, size.y / 2 - (isResidential ? 6.0 : 10.0)),
        width: drawW,
        height: drawH,
      );
      canvas.drawImageRect(sprite, src, dst, _spritePaint);
    } else {
      _renderProceduralFallback(canvas, bounds);
    }

    // Warm doorway threshold glow when a hero enters or exits.
    if (buildingState.doorGlowRemaining > 0.0) {
      final double t = (buildingState.doorGlowRemaining / 0.45).clamp(0.0, 1.0);
      _doorGlowPaint.color = const Color(0xFFFFE082).withValues(alpha: 0.55 * t);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y - 6.0),
          width: 30.0 + (1.0 - t) * 14.0,
          height: 12.0 + (1.0 - t) * 5.0,
        ),
        _doorGlowPaint,
      );
    }

    // Gentle rising chimney smoke puffs on hearths, shops & occupied cottages.
    if (_hasChimneySmoke) {
      final Offset chimney = Offset(size.x * 0.62, size.y * 0.16);
      for (int i = 0; i < _smokePhases.length; i++) {
        final double p = _smokePhases[i];
        final double alpha = math.sin(p * math.pi) * 0.46;
        if (alpha <= 0.02) {
          continue;
        }
        final double dx = p * 16.0 + math.sin(p * math.pi * 2.0 + i) * 3.5;
        final double dy = -p * 30.0;
        final double radius = 3.2 + p * 6.0;
        _smokePaint.color = const Color(0xFFFFF8E8).withValues(alpha: alpha);
        canvas.drawCircle(chimney + Offset(dx, dy), radius, _smokePaint);
      }
    }

    // Show building name pill only on hover or selection so doorways stay clean.
    if (_isHovered || selected) {
      final double pillW = _namePainter.width + 12.0;
      final RRect labelPill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.x / 2, 2.0),
          width: pillW,
          height: 17.0,
        ),
        const Radius.circular(7.0),
      );
      canvas.drawRRect(labelPill, _badgeBgPaint);
      _namePainter.paint(
        canvas,
        Offset(size.x / 2 - _namePainter.width / 2, -4.5),
      );
    }

    if (buildingState.upgradeLevel > 0) {
      final double tierW = _tierPainter.width + 10.0;
      final RRect tierPill = RRect.fromRectAndRadius(
        Rect.fromLTWH(size.x - tierW - 8.0, 10.0, tierW, 16.0),
        const Radius.circular(6.0),
      );
      canvas.drawRRect(tierPill, _badgeBgPaint);
      _tierPainter.paint(
        canvas,
        Offset(size.x - _tierPainter.width - 13.0, 12.0),
      );
    }

    if (_cachedOccupants > 0) {
      final double occW = _occupantPainter.width + 18.0;
      final RRect occPill = RRect.fromRectAndRadius(
        Rect.fromLTWH(8.0, 10.0, occW, 16.0),
        const Radius.circular(8.0),
      );
      canvas.drawRRect(occPill, _occupantBgPaint);
      canvas.drawRRect(occPill, _occupantBorderPaint);
      canvas.drawCircle(const Offset(15.0, 18.0), 3.0, _occupantDotPaint);
      _occupantPainter.paint(canvas, const Offset(21.0, 11.5));
    }
  }

  String? _resolveSpriteKey() {
    if (buildingState.kind == dom.BuildingKind.residentialLot) {
      return switch (buildingState.housingTier) {
        dom.HousingTier.emptyLot => null,
        dom.HousingTier.cottage => 'buildings/hero_cottage.png',
        dom.HousingTier.manor => 'buildings/hero_manor.png',
      };
    }
    return 'buildings/${buildingState.id}.png';
  }

  void _renderProceduralFallback(Canvas canvas, Rect bounds) {
    if (buildingState.kind == dom.BuildingKind.residentialLot &&
        buildingState.housingTier == dom.HousingTier.emptyLot) {
      _renderEmptyLot(canvas, bounds);
      return;
    }

    if (buildingState.kind == dom.BuildingKind.residentialLot) {
      final bool isManor = buildingState.housingTier == dom.HousingTier.manor;
      _renderIsometricStorybookBuilding(
        canvas: canvas,
        bounds: bounds,
        variant: isManor ? 'hero_manor' : 'hero_cottage',
        roofLight: isManor
            ? const Color(0xFF3E689C)
            : const Color(0xFFD15C3A),
        roofDark: isManor
            ? const Color(0xFF28466E)
            : const Color(0xFF9F3D23),
        tallTwoStory: isManor,
      );
      return;
    }

    final (Color roofLight, Color roofDark) = switch (buildingState.id) {
      'scouts_lodge' => (const Color(0xFF3A8241), const Color(0xFF24572B)),
      'acolytes_chapel' => (const Color(0xFFE0A734), const Color(0xFFB37A1A)),
      'cozy_bakery' => (const Color(0xFFD96D36), const Color(0xFFA64B20)),
      'warriors_hall' => (const Color(0xFF3769C4), const Color(0xFF234485)),
      'mages_tower' => (const Color(0xFF7B4EC2), const Color(0xFF53318A)),
      'apothecary' => (const Color(0xFF2E8B8B), const Color(0xFF1D5C5C)),
      'weapon_smithy' => (const Color(0xFF66788A), const Color(0xFF45525E)),
      'paladin_barracks' => (const Color(0xFF2E78D2), const Color(0xFF1C4F91)),
      'berserker_pit' => (const Color(0xFFC63B33), const Color(0xFF8C251F)),
      'archery_range' => (const Color(0xFF2F8A47), const Color(0xFF1D5E2F)),
      'shadow_guild' => (const Color(0xFF5D4687), const Color(0xFF3E2D5E)),
      'arcane_observatory' => (const Color(0xFF5E52C4), const Color(0xFF3D348C)),
      'runic_forge' => (const Color(0xFF357C96), const Color(0xFF205366)),
      'grand_cathedral' => (const Color(0xFFE6B53C), const Color(0xFFB5861D)),
      'monastery' => (const Color(0xFFD97E2E), const Color(0xFF9C5418)),
      'guild_training_yard' =>
        (const Color(0xFFC2593F), const Color(0xFF8C3B28)),
      'grand_marketplace' =>
        (const Color(0xFFD49A34), const Color(0xFF9C6E1D)),
      'royal_tax_office' =>
        (const Color(0xFF5D6D7E), const Color(0xFF3E4B57)),
      'enchanters_workshop' =>
        (const Color(0xFF6A4FB5), const Color(0xFF473380)),
      'gate_watchtower' =>
        (const Color(0xFF7D3232), const Color(0xFF542020)),
      'bounty_hall' =>
        (const Color(0xFFB56E2B), const Color(0xFF7D491B)),
      'royal_pavilion' =>
        (const Color(0xFFC9962B), const Color(0xFF8E6718)),
      _ => (const Color(0xFFD85A3A), const Color(0xFFA13C24)),
    };

    _renderIsometricStorybookBuilding(
      canvas: canvas,
      bounds: bounds,
      variant: buildingState.id,
      roofLight: roofLight,
      roofDark: roofDark,
      tallTwoStory: buildingState.id == 'cozy_bakery' ||
          buildingState.id == 'gate_watchtower' ||
          buildingState.id == 'royal_pavilion' ||
          buildingState.kind == dom.BuildingKind.specializationHall,
    );
  }

  /// Renders a hand-painted 3/4 isometric storybook building matching the angle,
  /// warm timber framing, stone plinth, shingled roof, and lit windows of the
  /// reference PNG buildings.
  void _renderIsometricStorybookBuilding({
    required Canvas canvas,
    required Rect bounds,
    required String variant,
    required Color roofLight,
    required Color roofDark,
    required bool tallTwoStory,
  }) {
    final double cx = bounds.width * 0.5;
    final double baseY = bounds.height * 0.84;
    final double spanX = bounds.width * 0.42;
    final double dropY = bounds.height * 0.14;
    final double wallH =
        tallTwoStory ? bounds.height * 0.34 : bounds.height * 0.25;
    final double plinthH = bounds.height * 0.065;

    final Offset frontBottom = Offset(cx - bounds.width * 0.02, baseY);
    final Offset leftBottom =
        Offset(frontBottom.dx - spanX * 0.88, frontBottom.dy - dropY * 0.92);
    final Offset rightBottom =
        Offset(frontBottom.dx + spanX * 1.04, frontBottom.dy - dropY * 1.02);

    // 1. Dressed stone plinth (front-left & front-right faces).
    final Path plinthLeft = Path()
      ..moveTo(leftBottom.dx, leftBottom.dy)
      ..lineTo(frontBottom.dx, frontBottom.dy)
      ..lineTo(frontBottom.dx, frontBottom.dy - plinthH)
      ..lineTo(leftBottom.dx, leftBottom.dy - plinthH)
      ..close();
    final Path plinthRight = Path()
      ..moveTo(frontBottom.dx, frontBottom.dy)
      ..lineTo(rightBottom.dx, rightBottom.dy)
      ..lineTo(rightBottom.dx, rightBottom.dy - plinthH)
      ..lineTo(frontBottom.dx, frontBottom.dy - plinthH)
      ..close();
    canvas.drawPath(plinthLeft, _stonePaint);
    canvas.drawPath(plinthLeft, _thinInkPaint);
    canvas.drawPath(plinthRight, _stoneShadePaint);
    canvas.drawPath(plinthRight, _thinInkPaint);

    // 2. Cream plaster walls (Manor ground floor uses stone masonry).
    final Offset leftEave = Offset(leftBottom.dx, leftBottom.dy - wallH);
    final Offset frontEave = Offset(frontBottom.dx, frontBottom.dy - wallH);
    final Offset rightEave = Offset(rightBottom.dx, rightBottom.dy - wallH);
    final Offset gablePeak = Offset(
      (leftEave.dx + frontEave.dx) * 0.5 - bounds.width * 0.01,
      math.min(leftEave.dy, frontEave.dy) - bounds.height * 0.24,
    );
    final Offset ridgeRight = Offset(
      gablePeak.dx + (rightBottom.dx - frontBottom.dx) * 0.96,
      gablePeak.dy - dropY * 0.96,
    );

    final Path leftWall = Path()
      ..moveTo(leftBottom.dx, leftBottom.dy - plinthH)
      ..lineTo(frontBottom.dx, frontBottom.dy - plinthH)
      ..lineTo(frontEave.dx, frontEave.dy)
      ..lineTo(gablePeak.dx, gablePeak.dy)
      ..lineTo(leftEave.dx, leftEave.dy)
      ..close();
    final Path rightWall = Path()
      ..moveTo(frontBottom.dx, frontBottom.dy - plinthH)
      ..lineTo(rightBottom.dx, rightBottom.dy - plinthH)
      ..lineTo(rightEave.dx, rightEave.dy)
      ..lineTo(frontEave.dx, frontEave.dy)
      ..close();

    _wallPaint.color = variant == 'hero_manor'
        ? const Color(0xFFE6DEC9)
        : const Color(0xFFF3E7CB);
    canvas.drawPath(leftWall, _wallPaint);
    canvas.drawPath(leftWall, _outlinePaint);
    canvas.drawPath(rightWall, _wallShadePaint);
    canvas.drawPath(rightWall, _outlinePaint);

    // 3. Dark oak timber framing posts & story belt.
    final Paint beam = _timberPaint;
    final double postW = math.max(3.5, bounds.width * 0.045);
    canvas.drawRect(
      Rect.fromLTWH(
        frontBottom.dx - postW * 0.5,
        frontEave.dy,
        postW,
        wallH - plinthH,
      ),
      beam,
    );
    canvas.drawLine(
      Offset(leftEave.dx + 2, leftEave.dy),
      Offset(frontEave.dx - 2, frontEave.dy),
      _outlinePaint,
    );
    if (tallTwoStory) {
      const double midFactor = 0.48;
      canvas.drawLine(
        Offset.lerp(leftBottom, leftEave, midFactor)!,
        Offset.lerp(frontBottom, frontEave, midFactor)!,
        _outlinePaint,
      );
      canvas.drawLine(
        Offset.lerp(frontBottom, frontEave, midFactor)!,
        Offset.lerp(rightBottom, rightEave, midFactor)!,
        _outlinePaint,
      );
    }

    // 4. Front-left arched oak door & warm glowing lantern.
    final Offset doorBase = Offset.lerp(leftBottom, frontBottom, 0.45)!;
    final double doorW = bounds.width * 0.16;
    final double doorH = wallH * (tallTwoStory ? 0.44 : 0.62);
    final RRect doorRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(
        doorBase.dx - doorW * 0.5,
        doorBase.dy - plinthH * 0.35 - doorH,
        doorW,
        doorH,
      ),
      topLeft: Radius.circular(doorW * 0.5),
      topRight: Radius.circular(doorW * 0.5),
    );
    canvas.drawRRect(doorRect, _doorPaint);
    canvas.drawRRect(doorRect, _thinInkPaint);

    // Lantern beside door.
    final Offset lanternPos = Offset(
      doorRect.left - 3.5,
      doorRect.top + doorH * 0.45,
    );
    canvas.drawCircle(lanternPos, 6.5, _windowGlowHaloPaint);
    canvas.drawCircle(lanternPos, 2.5, _glowWindowPaint);

    // 5. Warm golden leaded windows on right wall (plus bakery awning if bakery).
    final Offset winCenter = Offset(
      (frontBottom.dx + rightBottom.dx) * 0.5,
      (frontBottom.dy + rightBottom.dy) * 0.5 - wallH * 0.45,
    );
    final double winW = spanX * 0.42;
    final double winH = wallH * 0.34;
    final Rect winRect =
        Rect.fromCenter(center: winCenter, width: winW, height: winH);
    canvas.drawRect(winRect, _glowWindowPaint);
    canvas.drawRect(winRect, _thinInkPaint);
    canvas.drawLine(
      Offset(winRect.center.dx, winRect.top),
      Offset(winRect.center.dx, winRect.bottom),
      _thinInkPaint,
    );

    if (variant == 'cozy_bakery') {
      // Striped red-and-cream shop awning above display window.
      final Rect awningRect = Rect.fromLTWH(
        winRect.left - 4,
        winRect.top - 8,
        winW + 8,
        9.0,
      );
      _roofPaint.color = const Color(0xFFFFF3E0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(awningRect, const Radius.circular(2)),
        _roofPaint,
      );
      _roofPaint.color = const Color(0xFFD84315);
      for (int s = 0; s < 3; s++) {
        canvas.drawRect(
          Rect.fromLTWH(
            awningRect.left + s * (awningRect.width / 4.5),
            awningRect.top,
            awningRect.width / 8.0,
            awningRect.height,
          ),
          _roofPaint,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(awningRect, const Radius.circular(2)),
        _thinInkPaint,
      );
    }

    // 6. Brick/stone chimney rising behind roof ridge.
    final Offset chimBase = Offset(
      gablePeak.dx + bounds.width * 0.10,
      gablePeak.dy + 6.0,
    );
    final double chimW = bounds.width * 0.11;
    final double chimH = bounds.height * (variant == 'cozy_bakery' ? 0.19 : 0.14);
    final Rect chimRect =
        Rect.fromLTWH(chimBase.dx, chimBase.dy - chimH, chimW, chimH);
    canvas.drawRect(chimRect, _stonePaint);
    canvas.drawRect(chimRect, _thinInkPaint);
    if (variant == 'hero_manor') {
      final Rect chim2 = Rect.fromLTWH(
        ridgeRight.dx - chimW * 1.6,
        ridgeRight.dy - chimH * 0.7,
        chimW,
        chimH * 0.9,
      );
      canvas.drawRect(chim2, _stonePaint);
      canvas.drawRect(chim2, _thinInkPaint);
    }

    // 7. Pitched 3/4 isometric roof (front-right main slope + left gable eave).
    final Path roofSlope = Path()
      ..moveTo(gablePeak.dx - 4.0, gablePeak.dy)
      ..lineTo(ridgeRight.dx + 6.0, ridgeRight.dy)
      ..lineTo(rightEave.dx + 8.0, rightEave.dy + 4.0)
      ..lineTo(frontEave.dx - 2.0, frontEave.dy + 6.0)
      ..close();
    final Path leftEaveSlope = Path()
      ..moveTo(gablePeak.dx - 4.0, gablePeak.dy)
      ..lineTo(leftEave.dx - 8.0, leftEave.dy + 4.0)
      ..lineTo(leftEave.dx - 2.0, leftEave.dy + 8.0)
      ..lineTo(gablePeak.dx, gablePeak.dy + 6.0)
      ..close();

    _roofPaint.color = roofLight;
    _roofShadePaint.color = roofDark;
    canvas.drawPath(leftEaveSlope, _roofShadePaint);
    canvas.drawPath(leftEaveSlope, _outlinePaint);
    canvas.drawPath(roofSlope, _roofPaint);
    canvas.drawLine(
      Offset.lerp(gablePeak, ridgeRight, 0.08)!,
      Offset.lerp(gablePeak, frontEave, 0.28)!,
      _roofHighlightPaint,
    );

    // Layered horizontal shingle lines across the roof slope.
    for (int row = 1; row <= 3; row++) {
      final double t = row / 4.0;
      final Offset a = Offset.lerp(gablePeak, frontEave, t)!;
      final Offset b = Offset.lerp(ridgeRight, rightEave, t)!;
      canvas.drawLine(a, b, _thinInkPaint);
    }
    canvas.drawPath(roofSlope, _outlinePaint);

    // Timber ridge beam along roof peak.
    canvas.drawLine(gablePeak, ridgeRight, _outlinePaint);

    // Roof dormer window on Manor or Bakery.
    if (variant == 'hero_manor' || variant == 'scouts_lodge') {
      final Offset dorm = Offset.lerp(
        Offset.lerp(gablePeak, ridgeRight, 0.45)!,
        Offset.lerp(frontEave, rightEave, 0.45)!,
        0.48,
      )!;
      final Path dormRoof = Path()
        ..moveTo(dorm.dx - 9, dorm.dy)
        ..lineTo(dorm.dx, dorm.dy - 10)
        ..lineTo(dorm.dx + 9, dorm.dy)
        ..close();
      canvas.drawPath(dormRoof, _roofShadePaint);
      canvas.drawPath(dormRoof, _thinInkPaint);
      canvas.drawRect(
        Rect.fromCenter(center: dorm + const Offset(0, 4), width: 10, height: 8),
        _glowWindowPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(center: dorm + const Offset(0, 4), width: 10, height: 8),
        _thinInkPaint,
      );
    }

    // 8. Class / shop signature props.
    if (variant == 'scouts_lodge') {
      // Bullseye archery target beside doorway & emerald banners.
      _roofPaint.color = const Color(0xFF2E7D32);
      canvas.drawRect(
        Rect.fromLTWH(doorRect.left - 8, doorRect.top, 4.5, 16),
        _roofPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(doorRect.right + 3.5, doorRect.top, 4.5, 16),
        _roofPaint,
      );
      final Offset target = Offset(frontBottom.dx + 8.0, frontBottom.dy - 8.0);
      _roofPaint.color = const Color(0xFFFFF8E1);
      canvas.drawCircle(target, 7.5, _roofPaint);
      canvas.drawCircle(target, 7.5, _thinInkPaint);
      _roofPaint.color = const Color(0xFFE53935);
      canvas.drawCircle(target, 4.5, _roofPaint);
      _roofPaint.color = const Color(0xFFFFD54F);
      canvas.drawCircle(target, 2.0, _roofPaint);
    } else if (variant == 'acolytes_chapel') {
      // Sunburst turret bell & white-gold altar banners.
      final Offset spire = Offset(
        (gablePeak.dx + ridgeRight.dx) * 0.45,
        gablePeak.dy - 10.0,
      );
      _roofPaint.color = const Color(0xFFFFEE58);
      canvas.drawCircle(spire, 6.5, _roofPaint);
      canvas.drawCircle(spire, 6.5, _thinInkPaint);
      _roofPaint.color = const Color(0xFFFFCA28);
      canvas.drawRect(
        Rect.fromLTWH(doorRect.left - 7, doorRect.top, 4.0, 15),
        _roofPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(doorRect.right + 3, doorRect.top, 4.0, 15),
        _roofPaint,
      );
    }

    // 9. Specialization Hall Grandmaster Wing: twin golden-bannered towers & crest.
    if (buildingState.kind == dom.BuildingKind.specializationHall) {
      final Offset crestCenter = Offset(
        (gablePeak.dx + frontEave.dx) * 0.5,
        gablePeak.dy + 14.0,
      );
      _roofPaint.color = roofLight;
      canvas.drawCircle(crestCenter, 7.0, _roofPaint);
      canvas.drawCircle(crestCenter, 7.0, _thinInkPaint);

      if (buildingState.hasGrandmasterWing) {
        final List<Offset> towers = <Offset>[
          Offset(leftEave.dx + 4.0, leftEave.dy - 14.0),
          Offset(rightEave.dx - 4.0, rightEave.dy - 14.0),
        ];
        for (final Offset tBase in towers) {
          final Rect shaft = Rect.fromCenter(
            center: tBase,
            width: 14.0,
            height: 26.0,
          );
          canvas.drawRect(shaft, _wallShadePaint);
          canvas.drawRect(shaft, _thinInkPaint);
          final Path spire = Path()
            ..moveTo(shaft.left - 2.0, shaft.top)
            ..lineTo(shaft.center.dx, shaft.top - 16.0)
            ..lineTo(shaft.right + 2.0, shaft.top)
            ..close();
          _roofPaint.color = const Color(0xFFFFCA28);
          canvas.drawPath(spire, _roofPaint);
          canvas.drawPath(spire, _thinInkPaint);
          // Hanging crimson-gold pennant banner.
          _roofPaint.color = const Color(0xFFD84315);
          canvas.drawRect(
            Rect.fromLTWH(shaft.center.dx - 3.0, shaft.top + 3.0, 6.0, 11.0),
            _roofPaint,
          );
        }
      }
    }
  }

  void _renderEmptyLot(Canvas canvas, Rect bounds) {
    final Offset center = Offset(bounds.width / 2, bounds.height / 2);
    _roofPaint.color = const Color(0xFF9CCC65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 46.0, height: 42.0),
        const Radius.circular(6.0),
      ),
      _roofPaint,
    );
    _roofPaint.color = const Color(0xFF6D4C41);
    for (final Offset stake in <Offset>[
      Offset(center.dx - 19, center.dy - 16),
      Offset(center.dx + 19, center.dy - 16),
      Offset(center.dx - 19, center.dy + 16),
      Offset(center.dx + 19, center.dy + 16),
    ]) {
      canvas.drawCircle(stake, 3.0, _roofPaint);
    }
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, 4),
        width: 3.0,
        height: 14.0,
      ),
      _roofPaint,
    );
    _roofPaint.color = const Color(0xFFFFECB3);
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, -4),
        width: 22.0,
        height: 10.0,
      ),
      _roofPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, -4),
        width: 22.0,
        height: 10.0,
      ),
      _thinInkPaint,
    );
  }

  void _updateNamePainter() {
    _cachedName = buildingState.name;
    _namePainter.text = TextSpan(
      text: buildingState.name,
      style: const TextStyle(
        color: Color(0xFFFFF8E1),
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        shadows: <Shadow>[
          Shadow(
            color: Color(0xFF000000),
            blurRadius: 3.0,
            offset: Offset(1, 1),
          ),
        ],
      ),
    );
    _namePainter.layout();
  }

  void _updateTierText() {
    _cachedTier = buildingState.upgradeLevel;
    _tierPainter.text = TextSpan(
      text: 'Lv.${buildingState.upgradeLevel}',
      style: const TextStyle(
        color: Color(0xFFFFD54F),
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
      ),
    );
    _tierPainter.layout();
  }

  void _updateOccupantText(int count) {
    _cachedOccupants = count;
    _occupantPainter.text = TextSpan(
      text: '$count',
      style: const TextStyle(
        color: Color(0xFFFFE082),
        fontSize: 9.5,
        fontWeight: FontWeight.w900,
      ),
    );
    _occupantPainter.layout();
  }

  @override
  void onRemove() {
    _namePainter.dispose();
    _tierPainter.dispose();
    _occupantPainter.dispose();
    super.onRemove();
  }

  @override
  void onTapUp(TapUpEvent event) {
    event.handled = true;
    onTapBuilding(buildingState.id);
  }
}
