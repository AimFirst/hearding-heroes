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
  final Paint _rarityRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final Paint _raritySparklePaint = Paint()..style = PaintingStyle.fill;
  final Paint _partyRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _partyPipPaint = Paint()..style = PaintingStyle.fill;
  final List<Paint> _masteryTintPaints = List<Paint>.generate(
    dom.GearMasteryCatalog.maxRank + 1,
    (int rank) {
      final Paint p = Paint()..filterQuality = FilterQuality.medium;
      if (rank > 0) {
        final Color tint = Color(dom.GearMasteryCatalog.byRank(rank).tintColorHex);
        p.colorFilter = ColorFilter.mode(
          tint.withValues(alpha: (0.20 + rank * 0.05).clamp(0.0, 0.45)),
          BlendMode.srcATop,
        );
      }
      return p;
    },
    growable: false,
  );

  Paint _paintForMastery(int rank, Paint basePaint) {
    if (hero.hitFlashRemaining > 0.0 || rank <= 0) {
      return basePaint;
    }
    return _masteryTintPaints[rank.clamp(0, dom.GearMasteryCatalog.maxRank)];
  }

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
    if (hero.isCarriedByCart || hero.isInsideBuilding || hero.isInDungeon) {
      return false;
    }
    return super.containsLocalPoint(point);
  }

  @override
  void render(Canvas canvas) {
    if (hero.isCarriedByCart || hero.isInsideBuilding || hero.isInDungeon) {
      // Drawn inside RescueCartComponent or hidden inside a building/dungeon.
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

    // Cozy Adventuring Party crest ring & pip under foot.
    final dom.AdventuringPartyDefinition? partyDef =
        !hero.isKnockedOut ? dom.AdventuringPartyCatalog.byId(hero.partyId) : null;
    if (partyDef != null) {
      final Color pColor = Color(partyDef.colorHex);
      _partyRingPaint.color = pColor.withValues(alpha: 0.85);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 7.5),
          width: 31.0,
          height: 11.0,
        ),
        _partyRingPaint,
      );
      final Offset pipCenter = Offset(center.dx + 15.5, size.y - 7.5);
      _partyPipPaint.color = pColor;
      canvas.drawCircle(pipCenter, 3.2, _partyPipPaint);
      canvas.drawCircle(pipCenter, 3.2, _outlinePaint);
    }

    // Subtle under-foot rarity shimmer ring (Rare+) & orbiting sparkles (Epic+).
    if (hero.rarity != dom.HeroRarity.common && !hero.isKnockedOut) {
      final double shimmer = 0.50 + 0.30 * math.sin(_animTime * 4.5);
      final bool isMythic = hero.isMythic;
      final bool isLegendaryPlus =
          hero.rarity == dom.HeroRarity.legendary || isMythic;
      final dom.MythicHeroDefinition? mythicDef = hero.mythicDef;
      final Color rarityColor = mythicDef != null
          ? Color(mythicDef.auraColorHex)
          : Color(dom.HeroRarityCatalog.byRarity(hero.rarity).accentColorHex);
      _rarityRingPaint
        ..color = rarityColor.withValues(alpha: isMythic ? shimmer + 0.1 : shimmer)
        ..strokeWidth = isMythic ? 2.6 : (isLegendaryPlus ? 2.2 : 1.6);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, size.y - 7.5),
          width: isMythic ? 36.0 : (isLegendaryPlus ? 32.0 : 28.0),
          height: isMythic ? 13.0 : (isLegendaryPlus ? 11.5 : 10.0),
        ),
        _rarityRingPaint,
      );
      if (isMythic) {
        // Outer prismatic companion halo for named Mythic legends.
        _rarityRingPaint
          ..color = const Color(0xFFFF6EC7).withValues(alpha: shimmer * 0.75)
          ..strokeWidth = 1.4;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.dx, size.y - 7.5),
            width: 41.0,
            height: 15.5,
          ),
          _rarityRingPaint,
        );
      }
      if (hero.rarity == dom.HeroRarity.epic || isLegendaryPlus) {
        final int sparkCount = isMythic ? 4 : (isLegendaryPlus ? 3 : 2);
        final double speed = isMythic ? 3.4 : (isLegendaryPlus ? 2.8 : 2.1);
        for (int i = 0; i < sparkCount; i++) {
          final double a = _animTime * speed + i * (math.pi * 2.0 / sparkCount);
          _raritySparklePaint.color = isMythic && i.isOdd
              ? const Color(0xFFFF6EC7).withValues(alpha: 0.92)
              : rarityColor.withValues(alpha: 0.88);
          canvas.drawCircle(
            Offset(
              center.dx + math.cos(a) * (isMythic ? 17.5 : 15.0),
              size.y - 7.5 + math.sin(a) * 5.5 - 2.2 * math.sin(a * 2.0).abs(),
            ),
            isMythic ? 2.2 : (isLegendaryPlus ? 1.9 : 1.5),
            _raritySparklePaint,
          );
        }
      }
    }

    // Barrier Shield azure dome & Aegis Aura rotating cyan rune ring.
    if (hero.hasBarrierShield) {
      canvas.drawCircle(
        Offset(center.dx, center.dy + 2.0),
        22.0,
        _auraDomePaint,
      );
      canvas.drawCircle(
        Offset(center.dx, center.dy + 2.0),
        22.0,
        _auraRingPaint,
      );
    }
    if (hero.hasAegisAura) {
      _renderAegisRing(canvas, Offset(center.dx, size.y - 8.0));
    }

    // Sanctuary Ward warm golden halo & Blessing of Haste golden sparks.
    if (hero.hasSanctuaryWard) {
      _levelUpRingPaint.color = const Color(0xBBFFD54F);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 2.0),
          width: 34.0,
          height: 40.0,
        ),
        _levelUpRingPaint,
      );
    }
    if (hero.hasHasteBuff || hero.hasPastryBuff || hero.hasGildedFortune) {
      _fillPaint.color = hero.hasGildedFortune
          ? const Color(0xFFFFD54F)
          : (hero.hasPastryBuff
              ? const Color(0xFFFFB74D)
              : const Color(0xFFFFEE58));
      for (int i = 0; i < 3; i++) {
        final double a = _animTime * 6.0 + i * (math.pi * 2 / 3);
        canvas.drawCircle(
          Offset(
            center.dx + math.cos(a) * 14.0,
            center.dy + 8.0 + math.sin(a) * 5.0,
          ),
          hero.hasGildedFortune ? 2.4 : 2.0,
          _fillPaint,
        );
      }
    }

    // Level-Up or Class Promotion golden outline pulse + dual golden halo.
    if (hero.levelUpPulseRemaining > 0.0 || hero.promotionPulseRemaining > 0.0) {
      final double pulse =
          0.55 + 0.45 * math.sin(_animTime * 14.0);
      _levelUpRingPaint.color = hero.promotionPulseRemaining > 0.0
          ? const Color(0xFFFFB300).withValues(alpha: pulse)
          : const Color(0xFFFFD54F).withValues(alpha: pulse);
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
    double doorOffsetY = 0.0;
    if (hero.doorTransitionRemaining > 0.0 && !hero.isKnockedOut) {
      final double t =
          (1.0 - hero.doorTransitionRemaining / 0.28).clamp(0.0, 1.0);
      final double doorScale = 0.78 + 0.22 * t;
      scaleX *= doorScale;
      scaleY *= doorScale;
      doorOffsetY = (1.0 - t) * 6.0;
    }
    if (hero.hitRecoilRemaining > 0.0 && !hero.isKnockedOut) {
      final double strength = (hero.hitRecoilRemaining / 0.14).clamp(0.0, 1.0);
      shakeX = math.sin(_animTime * 65.0) * 3.2 * strength;
      scaleX += 0.08 * strength;
      scaleY -= 0.08 * strength;
    }

    canvas.save();
    canvas.translate(
      center.dx + lungeX + shakeX,
      center.dy + bounceY + lungeY + levelHopY + doorOffsetY,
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

    // Layer 0 (behind body): Tier 2 / Tier 3 Hero Evolution Cape.
    if (!hero.isKnockedOut && hero.classTier >= 2) {
      _fillPaint.color = hero.classTier >= 3
          ? const Color(0xFFFFB300)
          : const Color(0xFF8E24AA);
      final Path cape = Path()
        ..moveTo(-9.0, -2.0)
        ..lineTo(9.0, -2.0)
        ..lineTo(13.0, 20.0)
        ..lineTo(-13.0, 20.0)
        ..close();
      canvas.drawPath(cape, _fillPaint);
      canvas.drawPath(cape, _outlinePaint);
    }

    // Layer 1: Body
    _drawBodyLayer(canvas, activePaint);
    // Layer 2: Headgear (tinted by Armor Mastery rank 1..5)
    final Paint armorPaint =
        _paintForMastery(hero.armorMasteryRank, activePaint);
    _drawHeadgearLayer(canvas, armorPaint);
    if (!hero.isKnockedOut && hero.armorMasteryRank >= 3) {
      final Color armorTint = Color(
        dom.GearMasteryCatalog.byRank(hero.armorMasteryRank).tintColorHex,
      );
      _raritySparklePaint.color = armorTint.withValues(
        alpha: 0.55 + 0.35 * math.sin(_animTime * 6.0),
      );
      canvas.drawCircle(const Offset(-9.0, -24.0), 1.8, _raritySparklePaint);
      if (hero.armorMasteryRank >= 4) {
        canvas.drawCircle(const Offset(9.0, -22.0), 1.8, _raritySparklePaint);
      }
    }
    // Tier 2 / 3 Sovereign Crest Halo / Crown above headgear.
    if (!hero.isKnockedOut && hero.classTier >= 2) {
      _fillPaint.color = hero.classTier >= 3
          ? const Color(0xFFFFEA00)
          : const Color(0xFFB2FF59);
      canvas.drawCircle(const Offset(-5.0, -29.0), 2.5, _fillPaint);
      canvas.drawCircle(const Offset(5.0, -29.0), 2.5, _fillPaint);
      if (hero.classTier >= 3) {
        canvas.drawCircle(const Offset(0.0, -32.0), 3.2, _fillPaint);
      }
    }
    // Layer 3: Weapon with +45° to -45° slash arc & Weapon Mastery tint/glow.
    final Paint weaponPaint =
        _paintForMastery(hero.weaponMasteryRank, activePaint);
    _drawWeaponLayer(canvas, weaponPaint);

    canvas.restore();

    if (hero.isKnockedOut) {
      _renderKnockoutVisuals(canvas, center);
    } else {
      _renderHpBar(canvas);
      if (hero.pioneerStars > 0) {
        _renderPioneerStars(canvas);
      }
    }
  }

  void _renderPioneerStars(Canvas canvas) {
    final int stars = hero.pioneerStars.clamp(1, 5);
    const double spacing = 6.5;
    final double startX = size.x / 2 - ((stars - 1) * spacing) / 2;
    _fillPaint.color = const Color(0xFFFFD54F);
    for (int i = 0; i < stars; i++) {
      final Offset p = Offset(startX + i * spacing, -4.5);
      canvas.drawCircle(p, 2.3, _fillPaint);
      canvas.drawCircle(p, 2.3, _outlinePaint);
    }
  }

  void _drawBodyLayer(Canvas canvas, Paint paint) {
    final String key = switch (hero.role) {
      dom.HeroRole.squire => 'heroes/squire_body.png',
      dom.HeroRole.apprentice => 'heroes/apprentice_body.png',
      dom.HeroRole.scout => 'heroes/scout_body.png',
      dom.HeroRole.acolyte => 'heroes/acolyte_body.png',
    };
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

    if (hero.role == dom.HeroRole.acolyte) {
      _drawAcolyteChibiFallback(canvas);
      return;
    }

    // Procedural fallback: chibi body + tunic.
    _fillPaint.color = switch (hero.role) {
      dom.HeroRole.squire => const Color(0xFF2B6CB0),
      dom.HeroRole.apprentice => const Color(0xFF7B42BC),
      dom.HeroRole.scout => const Color(0xFF2E7D32),
      dom.HeroRole.acolyte => const Color(0xFFFFF8E1),
    };
    final RRect tunic = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-10.0, -2.0, 20.0, 20.0),
      const Radius.circular(6.0),
    );
    canvas.drawRRect(tunic, _fillPaint);
    canvas.drawRRect(tunic, _outlinePaint);
    if (hero.role == dom.HeroRole.scout) {
      _fillPaint.color = const Color(0xFF6D4C41);
      canvas.drawRect(const Rect.fromLTWH(-10.0, 6.0, 20.0, 3.0), _fillPaint);
    }

    _fillPaint.color = const Color(0xFFFFDBB8);
    canvas.drawCircle(const Offset(0.0, -11.0), 10.0, _fillPaint);
    canvas.drawCircle(const Offset(0.0, -11.0), 10.0, _outlinePaint);
  }

  void _drawAcolyteChibiFallback(Canvas canvas) {
    // Dark brown boots.
    _fillPaint.color = const Color(0xFF6D4C41);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-7.5, 16.0, 5.5, 6.0),
        const Radius.circular(2.0),
      ),
      _fillPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.0, 16.0, 5.5, 6.0),
        const Radius.circular(2.0),
      ),
      _fillPaint,
    );

    // Cream-and-gold flared clerical robe matching sprite A-pose silhouette.
    final Path robe = Path()
      ..moveTo(-7.5, -2.0)
      ..lineTo(7.5, -2.0)
      ..lineTo(13.0, 6.5)
      ..lineTo(10.0, 8.5)
      ..lineTo(8.0, 6.0)
      ..lineTo(10.5, 17.5)
      ..lineTo(-10.5, 17.5)
      ..lineTo(-8.0, 6.0)
      ..lineTo(-10.0, 8.5)
      ..lineTo(-13.0, 6.5)
      ..close();
    _fillPaint.color = const Color(0xFFFFF5DF);
    canvas.drawPath(robe, _fillPaint);
    canvas.drawPath(robe, _outlinePaint);

    // Golden stole, robe hem trim & brown belt.
    _fillPaint.color = const Color(0xFFE6A82E);
    canvas.drawRect(const Rect.fromLTWH(-2.8, -1.5, 5.6, 18.0), _fillPaint);
    canvas.drawRect(const Rect.fromLTWH(-9.5, 15.0, 19.0, 2.2), _fillPaint);
    _fillPaint.color = const Color(0xFF795548);
    canvas.drawRect(const Rect.fromLTWH(-7.8, 7.0, 15.6, 2.5), _fillPaint);
    _fillPaint.color = const Color(0xFFFFD54F);
    canvas.drawRect(const Rect.fromLTWH(-1.8, 6.8, 3.6, 3.0), _fillPaint);

    // Warm sunlit skin head, expressive eyes & rosy blush.
    _fillPaint.color = const Color(0xFFFFDCB9);
    canvas.drawCircle(const Offset(0.0, -11.5), 10.2, _fillPaint);
    canvas.drawCircle(const Offset(0.0, -11.5), 10.2, _outlinePaint);

    // Warm chestnut hair framing face.
    final Path hair = Path()
      ..moveTo(-10.5, -10.5)
      ..quadraticBezierTo(-11.0, -23.0, 0.0, -23.5)
      ..quadraticBezierTo(11.0, -23.0, 10.5, -10.5)
      ..lineTo(7.5, -13.5)
      ..lineTo(3.5, -12.0)
      ..lineTo(0.0, -14.5)
      ..lineTo(-4.0, -12.0)
      ..lineTo(-7.5, -13.5)
      ..close();
    _fillPaint.color = const Color(0xFF7B4E2D);
    canvas.drawPath(hair, _fillPaint);
    canvas.drawPath(hair, _outlinePaint);

    // Eyes & blush.
    _fillPaint.color = const Color(0xFF3E2723);
    canvas.drawCircle(const Offset(-3.5, -10.5), 1.6, _fillPaint);
    canvas.drawCircle(const Offset(3.5, -10.5), 1.6, _fillPaint);
    _fillPaint.color = const Color(0x66FF8A65);
    canvas.drawOval(const Rect.fromLTWH(-6.8, -8.5, 3.0, 1.8), _fillPaint);
    canvas.drawOval(const Rect.fromLTWH(3.8, -8.5, 3.0, 1.8), _fillPaint);
  }

  void _drawHeadgearLayer(Canvas canvas, Paint paint) {
    final String? key = switch (hero.role) {
      dom.HeroRole.squire => 'heroes/squire_headgear.png',
      dom.HeroRole.apprentice => 'heroes/apprentice_headgear.png',
      dom.HeroRole.scout || dom.HeroRole.acolyte => null,
    };
    final ui.Image? img = key != null ? assets.sprite(key) : null;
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

    switch (hero.role) {
      case dom.HeroRole.squire:
        _fillPaint.color = const Color(0xFFB0BEC5);
        final RRect helm = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10.0, -23.0, 20.0, 12.0),
          const Radius.circular(5.0),
        );
        canvas.drawRRect(helm, _fillPaint);
        canvas.drawRRect(helm, _outlinePaint);
        _fillPaint.color = const Color(0xFF1E88E5);
        canvas.drawOval(const Rect.fromLTWH(-4.0, -30.0, 9.0, 8.0), _fillPaint);
      case dom.HeroRole.apprentice:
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
      case dom.HeroRole.scout:
        if (assets.sprite('heroes/scout_body.png') != null) {
          // Keep Scout's crisp hair & emerald hood collar unobstructed.
          return;
        }
        final Path hood = Path()
          ..moveTo(-12.0, -14.0)
          ..quadraticBezierTo(0.0, -28.0, 11.0, -15.0)
          ..close();
        _fillPaint.color = const Color(0xFF2E7D32);
        canvas.drawPath(hood, _fillPaint);
        canvas.drawPath(hood, _outlinePaint);
        _fillPaint.color = const Color(0xFFFFB300);
        canvas.drawOval(const Rect.fromLTWH(2.0, -27.0, 7.0, 4.0), _fillPaint);
      case dom.HeroRole.acolyte:
        if (assets.sprite('heroes/acolyte_body.png') != null) {
          return;
        }
        // Subtle sunlit gold circlet & gem above Acolyte's forehead.
        _fillPaint.color = const Color(0xFFFFCA28);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-8.5, -17.5, 17.0, 2.8),
            const Radius.circular(1.2),
          ),
          _fillPaint,
        );
        _fillPaint.color = const Color(0xFFFFF59D);
        canvas.drawCircle(const Offset(0.0, -16.1), 2.1, _fillPaint);
        canvas.drawCircle(const Offset(0.0, -16.1), 2.1, _outlinePaint);
    }
  }

  void _drawWeaponLayer(Canvas canvas, Paint paint) {
    final bool isSwinging = hero.attackSwingRemaining > 0.0;
    final double swingProgress = isSwinging
        ? (1.0 - hero.attackSwingRemaining / 0.18).clamp(0.0, 1.0)
        : 0.0;
    final double angleRad = isSwinging
        ? (hero.role == dom.HeroRole.squire
            ? (0.96 - 2.27 * swingProgress)
            : (0.15 - 0.55 * math.sin(swingProgress * math.pi)))
        : (hero.levelUpPulseRemaining > 0.0 ? -0.55 : 0.15);

    canvas.save();
    canvas.translate(
      11.0,
      isSwinging && hero.role != dom.HeroRole.squire ? 0.0 : 4.0,
    );
    canvas.rotate(angleRad);

    final String? key = switch (hero.role) {
      dom.HeroRole.squire => 'heroes/wpn_sword.png',
      dom.HeroRole.apprentice => 'heroes/wpn_staff.png',
      dom.HeroRole.scout || dom.HeroRole.acolyte => null,
    };
    final ui.Image? img = key != null ? assets.sprite(key) : null;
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
      _fillPaint.color = hero.equippedWeapon != null
          ? const Color(0xFFCFD8DC)
          : const Color(0xFFBCAAA4);
      canvas.drawRect(const Rect.fromLTWH(-2.5, -20.0, 5.0, 18.0), _fillPaint);
      canvas.drawRect(const Rect.fromLTWH(-2.5, -20.0, 5.0, 18.0), _outlinePaint);
      _fillPaint.color = const Color(0xFFFFCA28);
      canvas.drawRect(const Rect.fromLTWH(-6.0, -4.0, 12.0, 3.0), _fillPaint);
    } else if (hero.role == dom.HeroRole.scout) {
      // Curved wooden bow & taut bowstring.
      _outlinePaint.color = const Color(0xFF8D6E63);
      _outlinePaint.strokeWidth = 3.0;
      canvas.drawArc(
        const Rect.fromLTWH(-6.0, -18.0, 12.0, 26.0),
        -math.pi / 2.2,
        math.pi * 0.9,
        false,
        _outlinePaint,
      );
      _outlinePaint.color = const Color(0xFFFFF8E1);
      _outlinePaint.strokeWidth = 1.2;
      canvas.drawLine(
        const Offset(-1.0, -16.0),
        const Offset(-1.0, 6.0),
        _outlinePaint,
      );
      _outlinePaint.color = const Color(0xFF2B1D12);
      _outlinePaint.strokeWidth = 1.8;
    } else if (hero.role == dom.HeroRole.acolyte) {
      // Sunlit golden crosier staff.
      _fillPaint.color = const Color(0xFF8D6E63);
      canvas.drawRect(const Rect.fromLTWH(-2.0, -18.0, 4.0, 20.0), _fillPaint);
      _fillPaint.color = const Color(0xFFFFCA28);
      canvas.drawCircle(const Offset(0.0, -21.0), 5.0, _fillPaint);
      canvas.drawCircle(const Offset(0.0, -21.0), 5.0, _outlinePaint);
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

    // Subtle twinkling Mastery glint on Rank 3+ weapons.
    if (hero.weaponMasteryRank >= 3 && !hero.isKnockedOut) {
      final Color wTint = Color(
        dom.GearMasteryCatalog.byRank(hero.weaponMasteryRank).tintColorHex,
      );
      _raritySparklePaint.color = wTint.withValues(
        alpha: 0.60 + 0.35 * math.sin(_animTime * 7.5 + 1.0),
      );
      canvas.drawCircle(const Offset(2.0, -19.0), 2.1, _raritySparklePaint);
      if (hero.weaponMasteryRank >= 5) {
        canvas.drawCircle(const Offset(-2.0, -10.0), 1.8, _raritySparklePaint);
      }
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
    // Subtle twinkling Mastery glint on Rank 3+ weapons.
    if (hero.weaponMasteryRank >= 3 && !hero.isKnockedOut) {
      final Color wTint = Color(
        dom.GearMasteryCatalog.byRank(hero.weaponMasteryRank).tintColorHex,
      );
      _raritySparklePaint.color = wTint.withValues(
        alpha: 0.60 + 0.35 * math.sin(_animTime * 7.5 + 1.0),
      );
      canvas.drawCircle(const Offset(2.0, -19.0), 2.1, _raritySparklePaint);
      if (hero.weaponMasteryRank >= 5) {
        canvas.drawCircle(const Offset(-2.0, -10.0), 1.8, _raritySparklePaint);
      }
    }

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
