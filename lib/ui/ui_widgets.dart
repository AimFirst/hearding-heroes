import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../domain/domain.dart';
import 'ui_theme.dart';

/// Vector emblem categories used across HUD buttons, dock items, and drawer headers.
enum HudEmblem {
  build,
  dungeons,
  charter,
  relics,
  deeds,
  skills,
  prestige,
  settings,
  heroes,
  heroRoster,
  music,
  sfx,
  rearrange,
  home,
  buildingFallback,
  monsterFallback,
}

/// Flat, recessed read-only stat well visually distinct from clickable buttons.
class StatWell extends StatelessWidget {
  /// Creates a recessed read-only stat well.
  const StatWell({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    this.borderColor = AppColors.wellBorder,
    this.backgroundColor = AppColors.wellBg,
    this.borderRadius = 8.0,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color borderColor;
  final Color backgroundColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: child,
    );
  }
}

/// Raised, beveled RPG action button with clear enabled/disabled states.
class GameActionButton extends StatelessWidget {
  /// Creates a beveled RPG action button.
  const GameActionButton({
    required this.label,
    required this.enabled,
    required this.activeColor,
    required this.activeTextColor,
    required this.onTap,
    this.compact = false,
    this.borderColor,
    this.padding,
    super.key,
  });

  final String label;
  final bool enabled;
  final Color activeColor;
  final Color activeTextColor;
  final VoidCallback onTap;
  final bool compact;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final Color resolvedBorder = enabled
        ? (borderColor ?? AppColors.goldHighlight.withValues(alpha: 0.9))
        : AppColors.disabledBorder;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 30 : 36),
          padding: padding ??
              EdgeInsets.symmetric(
                horizontal: compact ? 9 : 12,
                vertical: compact ? 5 : 7,
              ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: enabled
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color.lerp(activeColor, const Color(0xFFFFFFFF), 0.16)!,
                      activeColor,
                      Color.lerp(activeColor, const Color(0xFF000000), 0.18)!,
                    ],
                  )
                : null,
            color: enabled ? null : AppColors.disabledBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: resolvedBorder, width: enabled ? 1.2 : 1.0),
            boxShadow: enabled
                ? const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 3,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: enabled ? activeTextColor : AppColors.textMuted,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Framed portrait medallion showing an actual PNG sprite for a building, hero,
/// or monster (or a crisp vector emblem when no sprite asset is present).
class EntityAvatar extends StatelessWidget {
  /// Creates an entity avatar for a town building.
  factory EntityAvatar.building({
    required String buildingId,
    required BuildingKind kind,
    HousingTier housingTier = HousingTier.emptyLot,
    double size = 44,
    Key? key,
  }) {
    final String? assetPath = switch (buildingId) {
      'inn_cozy_tavern' => 'assets/sprites/buildings/inn_cozy_tavern.png',
      'weapon_smithy' => 'assets/sprites/buildings/weapon_smithy.png',
      'apothecary' => 'assets/sprites/buildings/apothecary.png',
      'warriors_hall' => 'assets/sprites/buildings/warriors_hall.png',
      'mages_tower' => 'assets/sprites/buildings/mages_tower.png',
      'scouts_lodge' => 'assets/sprites/buildings/scouts_lodge.png',
      'acolytes_chapel' => 'assets/sprites/buildings/acolytes_chapel.png',
      'cozy_bakery' => 'assets/sprites/buildings/cozy_bakery.png',
      'enchanters_workshop' => 'assets/sprites/buildings/enchanters_workshop.png',
      'gate_watchtower' => 'assets/sprites/buildings/gate_watchtower.png',
      'bounty_hall' => 'assets/sprites/buildings/bounty_hall.png',
      'royal_pavilion' => 'assets/sprites/buildings/royal_pavilion.png',
      'arcane_observatory' => 'assets/sprites/buildings/arcane_observatory.png',
      'paladin_barracks' => 'assets/sprites/buildings/paladin_barracks.png',
      'berserker_pit' => 'assets/sprites/buildings/berserker_pit.png',
      'archery_range' => 'assets/sprites/buildings/archery_range.png',
      'shadow_guild' => 'assets/sprites/buildings/shadow_guild.png',
      'runic_forge' => 'assets/sprites/buildings/runic_forge.png',
      'grand_cathedral' => 'assets/sprites/buildings/grand_cathedral.png',
      'monastery' => 'assets/sprites/buildings/monastery.png',
      'guild_training_yard' => 'assets/sprites/buildings/guild_training_yard.png',
      'grand_marketplace' => 'assets/sprites/buildings/grand_marketplace.png',
      'royal_tax_office' => 'assets/sprites/buildings/royal_tax_office.png',
      'hero_residential_lot' => 'assets/sprites/buildings/hero_cottage.png',
      _ => switch (kind) {
          BuildingKind.residentialLot => switch (housingTier) {
              HousingTier.manor => 'assets/sprites/buildings/hero_manor.png',
              HousingTier.cottage => 'assets/sprites/buildings/hero_cottage.png',
              HousingTier.emptyLot => null,
            },
          _ => null,
        },
    };
    final Color accent = switch (kind) {
      BuildingKind.residentialLot => const Color(0xFF81C784),
      BuildingKind.guild => const Color(0xFF64B5F6),
      BuildingKind.specializationHall => const Color(0xFFCE93D8),
      BuildingKind.service => const Color(0xFFFFB74D),
    };
    return EntityAvatar._(
      key: key,
      size: size,
      accentColor: accent,
      assetPath: assetPath,
      fallbackEmblem: buildingId == 'hero_residential_lot' ||
              kind == BuildingKind.residentialLot
          ? HudEmblem.home
          : HudEmblem.buildingFallback,
    );
  }

  /// Creates an entity avatar for a hero role.
  factory EntityAvatar.hero({
    required HeroRole role,
    HeroRarity? rarity,
    double size = 44,
    Key? key,
  }) {
    final Color accent = rarity != null
        ? AppColors.rarityColor(rarity)
        : switch (role) {
            HeroRole.squire => const Color(0xFF64B5F6),
            HeroRole.apprentice => const Color(0xFFCE93D8),
            HeroRole.scout => const Color(0xFF81C784),
            HeroRole.acolyte => const Color(0xFFFFD54F),
          };
    final double borderWidth = rarity == null
        ? 1.5
        : (rarity == HeroRarity.mythic
            ? 2.0
            : (rarity != HeroRarity.common ? 1.7 : 1.5));
    return EntityAvatar._(
      key: key,
      size: size,
      accentColor: accent,
      borderWidth: borderWidth,
      assetPath: 'assets/sprites/heroes/${role.name}_body.png',
      fallbackEmblem: HudEmblem.heroes,
    );
  }

  /// Creates an entity avatar for a monster archetype.
  factory EntityAvatar.monster({
    required String archetypeId,
    bool isElite = false,
    double size = 44,
    Key? key,
  }) {
    const Set<String> spriteArchetypes = <String>{
      'forest_slime',
      'thorn_goblin',
      'timber_wolf',
      'moss_golem',
      'mire_lurker_shaman',
      'deep_swamp_hydra',
      'briar_dreadknight',
      'glacial_wyrm',
      'forest_boar_alpha',
      'golden_slime',
      'gilded_goblin',
    };
    final bool hasSprite = spriteArchetypes.contains(archetypeId);
    return EntityAvatar._(
      key: key,
      size: size,
      accentColor: isElite ? const Color(0xFFFFD54F) : const Color(0xFFEF9A9A),
      assetPath: hasSprite ? 'assets/sprites/monsters/$archetypeId.png' : null,
      fallbackEmblem: HudEmblem.monsterFallback,
      monsterArchetypeId: hasSprite ? null : archetypeId,
    );
  }

  /// Creates a dungeon portal avatar displaying the portal sprite.
  const EntityAvatar.dungeonPortal({
    required this.accentColor,
    this.size = 42,
    this.borderWidth = 1.5,
    super.key,
  })  : assetPath = 'assets/sprites/environment/dungeon_portal.png',
        fallbackEmblem = HudEmblem.dungeons,
        monsterArchetypeId = null;

  /// Creates an emblem avatar for non-entity sheets (Charter, Build, Dungeons, etc.).
  const EntityAvatar.emblem({
    required HudEmblem kind,
    required this.accentColor,
    this.size = 44,
    this.borderWidth = 1.5,
    super.key,
  })  : assetPath = null,
        fallbackEmblem = kind,
        monsterArchetypeId = null;

  const EntityAvatar._({
    required this.size,
    required this.accentColor,
    required this.assetPath,
    required this.fallbackEmblem,
    this.borderWidth = 1.5,
    this.monsterArchetypeId,
    super.key,
  });

  final double size;
  final Color accentColor;
  final double borderWidth;
  final String? assetPath;
  final HudEmblem fallbackEmblem;
  final String? monsterArchetypeId;

  @override
  Widget build(BuildContext context) {
    Widget fallback() {
      final String? arch = monsterArchetypeId;
      if (arch != null && MonsterPortraitPainter.supports(arch)) {
        return Padding(
          padding: EdgeInsets.all(size * 0.1),
          child: CustomPaint(
            painter: MonsterPortraitPainter(archetypeId: arch),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.all(size * 0.2),
        child: CustomPaint(
          painter: HudIconPainter(
            emblem: fallbackEmblem,
            color: accentColor,
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(AppColors.cardBg, accentColor, 0.2)!,
            const Color(0xFF1A140F),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.85),
          width: borderWidth,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: assetPath == null
          ? fallback()
          : Padding(
              padding: EdgeInsets.all(size * 0.08),
              child: Image.asset(
                assetPath!,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stackTrace,
                ) {
                  return fallback();
                },
              ),
            ),
    );
  }
}

/// Resolves the PNG sprite path for an item ID, type, and optional hero role.
String resolveItemSpritePath({
  required String? itemId,
  required ItemType type,
  HeroRole? role,
}) {
  if (type == ItemType.consumable) {
    return 'assets/sprites/items/potion_vial.png';
  }
  if (type == ItemType.pastry) {
    return 'assets/sprites/items/pastry_croissant.png';
  }
  if (type == ItemType.charm) {
    return 'assets/sprites/items/charm_amulet.png';
  }
  if (itemId != null) {
    if (itemId.contains('greatsword') ||
        itemId.contains('steel_champion') ||
        itemId.contains('mithril_sunblade')) {
      return 'assets/sprites/items/wpn_greatsword.png';
    }
    if (itemId.contains('sword') || itemId.contains('blade')) {
      return 'assets/sprites/items/wpn_sword.png';
    }
    if (itemId.contains('staff') ||
        itemId.contains('wand') ||
        itemId.contains('rod')) {
      return 'assets/sprites/items/wpn_staff.png';
    }
    if (itemId.contains('bow') || itemId.contains('recurve')) {
      return 'assets/sprites/items/wpn_bow.png';
    }
    if (itemId.contains('mace') ||
        itemId.contains('crosier') ||
        itemId.contains('scepter')) {
      return 'assets/sprites/items/wpn_mace.png';
    }
    if (itemId.contains('buckler')) {
      return 'assets/sprites/items/arm_buckler.png';
    }
    if (itemId.contains('plate') || itemId.contains('hauberk')) {
      return 'assets/sprites/items/arm_plate.png';
    }
    if (itemId.contains('robe')) {
      return 'assets/sprites/items/arm_robe.png';
    }
    if (itemId.contains('jerkin')) {
      return 'assets/sprites/items/arm_jerkin.png';
    }
    if (itemId.contains('vestments')) {
      return 'assets/sprites/items/arm_vestments.png';
    }
  }
  if (type == ItemType.weapon) {
    return switch (role) {
      HeroRole.apprentice => 'assets/sprites/items/wpn_staff.png',
      HeroRole.scout => 'assets/sprites/items/wpn_bow.png',
      HeroRole.acolyte => 'assets/sprites/items/wpn_mace.png',
      _ => 'assets/sprites/items/wpn_sword.png',
    };
  }
  return switch (role) {
    HeroRole.apprentice => 'assets/sprites/items/arm_robe.png',
    HeroRole.scout => 'assets/sprites/items/arm_jerkin.png',
    HeroRole.acolyte => 'assets/sprites/items/arm_vestments.png',
    _ => 'assets/sprites/items/arm_buckler.png',
  };
}

/// Framed item artwork tile using generated PNG sprites with crisp vector fallback.
class ItemArtworkTile extends StatelessWidget {
  /// Creates an item artwork tile.
  const ItemArtworkTile({
    required this.itemId,
    required this.itemType,
    this.role,
    this.tierIndex = 1,
    this.size = 44,
    this.isUnlocked = true,
    this.isSelected = false,
    this.isLockedByCharter = false,
    this.requiredCharterStar,
    this.showTierBadge = false,
    this.dimmed = false,
    this.onTap,
    super.key,
  });

  final String? itemId;
  final ItemType itemType;
  final HeroRole? role;
  final int tierIndex;
  final double size;
  final bool isUnlocked;
  final bool isSelected;
  final bool isLockedByCharter;
  final int? requiredCharterStar;
  final bool showTierBadge;
  final bool dimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color tierColor = AppColors.itemTierColor(tierIndex);
    final Color borderColor = isSelected
        ? AppColors.goldHighlight
        : (isUnlocked
            ? tierColor
            : (dimmed
                ? AppColors.disabledBorder
                : tierColor.withValues(alpha: 0.6)));
    final String assetPath = resolveItemSpritePath(
      itemId: itemId,
      type: itemType,
      role: role,
    );

    final Widget artwork = Opacity(
      opacity: dimmed && !isUnlocked ? 0.45 : 1.0,
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) {
          return CustomPaint(
            painter: ItemVectorPainter(
              itemId: itemId,
              itemType: itemType,
              role: role,
              tierColor: tierColor,
            ),
          );
        },
      ),
    );

    final Widget tile = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            isUnlocked
                ? Color.lerp(AppColors.cardBg, tierColor, 0.22)!
                : const Color(0xFF201914),
            const Color(0xFF16110D),
          ],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: borderColor,
          width: isSelected ? 2.2 : 1.3,
        ),
        boxShadow: isSelected
            ? <BoxShadow>[
                BoxShadow(
                  color: AppColors.goldHighlight.withValues(alpha: 0.35),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(size * 0.1),
              child: artwork,
            ),
          ),
          if (showTierBadge)
            Positioned(
              left: 2,
              top: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                decoration: BoxDecoration(
                  color: const Color(0xD9120E0B),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: tierColor.withValues(alpha: 0.8),
                    width: 0.7,
                  ),
                ),
                child: Text(
                  AppColors.romanTier(tierIndex),
                  style: TextStyle(
                    color: tierColor,
                    fontSize: 7.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          if (isUnlocked)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: 13,
                height: 13,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.emeraldBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.emerald, width: 1.0),
                ),
                child: const Text(
                  '✓',
                  style: TextStyle(
                    color: Color(0xFFC8E6C9),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
            )
          else if (isLockedByCharter && requiredCharterStar != null)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                decoration: BoxDecoration(
                  color: const Color(0xE62E211B),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFFFAB91).withValues(alpha: 0.8),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$requiredCharterStar★',
                  style: const TextStyle(
                    color: Color(0xFFFFCCBC),
                    fontSize: 7.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            )
          else if (dimmed)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: 12,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xE61F1813),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AppColors.textMuted.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
                child: const CustomPaint(
                  size: Size(7, 7),
                  painter: _MiniLockPainter(color: AppColors.textMuted),
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) {
      return tile;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: tile,
      ),
    );
  }
}

class _MiniLockPainter extends CustomPainter {
  const _MiniLockPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawArc(
      Rect.fromLTWH(size.width * 0.25, 0.4, size.width * 0.5, size.height * 0.55),
      math.pi,
      math.pi,
      false,
      stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.12,
          size.height * 0.42,
          size.width * 0.76,
          size.height * 0.52,
        ),
        const Radius.circular(1.2),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniLockPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Upgraded vector fallback painter for item artwork icons.
class ItemVectorPainter extends CustomPainter {
  /// Creates a vector item icon painter.
  const ItemVectorPainter({
    required this.itemId,
    required this.itemType,
    required this.role,
    required this.tierColor,
  });

  final String? itemId;
  final ItemType itemType;
  final HeroRole? role;
  final Color tierColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double s = size.width / 36.0;
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..color = const Color(0xFF231810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (itemType == ItemType.consumable) {
      fill.color = const Color(0xFFC59B6D);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + Offset(0, -10 * s), width: 6 * s, height: 3.5 * s),
          Radius.circular(1 * s),
        ),
        fill,
      );
      fill.color = const Color(0xFFE53935);
      canvas.drawCircle(c + Offset(0, 3 * s), 9.5 * s, fill);
      canvas.drawCircle(c + Offset(0, 3 * s), 9.5 * s, stroke);
      fill.color = const Color(0xFFFF8A80);
      canvas.drawCircle(c + Offset(-3 * s, 0.5 * s), 2.6 * s, fill);
      return;
    }

    if (itemType == ItemType.pastry) {
      fill.color = const Color(0xFFE6A24C);
      canvas.drawArc(
        Rect.fromCenter(center: c + Offset(0, 3 * s), width: 22 * s, height: 14 * s),
        math.pi,
        math.pi,
        true,
        fill,
      );
      canvas.drawArc(
        Rect.fromCenter(center: c + Offset(0, 3 * s), width: 22 * s, height: 14 * s),
        math.pi,
        math.pi,
        true,
        stroke,
      );
      return;
    }

    if (itemType == ItemType.charm) {
      final Path gem = Path()
        ..moveTo(c.dx, c.dy - 11 * s)
        ..lineTo(c.dx + 8.5 * s, c.dy)
        ..lineTo(c.dx, c.dy + 11 * s)
        ..lineTo(c.dx - 8.5 * s, c.dy)
        ..close();
      fill.color = const Color(0xFFBA68C8);
      canvas.drawPath(gem, fill);
      canvas.drawPath(gem, stroke);
      fill.color = const Color(0xFFFFF176);
      canvas.drawCircle(c + Offset(-2 * s, -3 * s), 2.5 * s, fill);
      return;
    }

    if (itemType == ItemType.weapon) {
      if (role == HeroRole.apprentice || (itemId?.contains('staff') ?? false)) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.pi / 4);
        fill.color = const Color(0xFF8D6E63);
        canvas.drawRect(Rect.fromLTWH(-2 * s, -6 * s, 4 * s, 18 * s), fill);
        fill.color = const Color(0xFF40C4FF);
        canvas.drawCircle(Offset(0, -9 * s), 4.8 * s, fill);
        canvas.drawCircle(Offset(0, -9 * s), 4.8 * s, stroke);
        canvas.restore();
        return;
      }
      if (role == HeroRole.scout || (itemId?.contains('bow') ?? false)) {
        stroke
          ..color = const Color(0xFFA16B3B)
          ..strokeWidth = 2.6 * s;
        canvas.drawArc(
          Rect.fromCenter(center: c + Offset(-2 * s, 0), width: 16 * s, height: 22 * s),
          -math.pi / 2.2,
          math.pi / 1.1,
          false,
          stroke,
        );
        stroke
          ..color = AppColors.textPrimary
          ..strokeWidth = 1.0 * s;
        canvas.drawLine(c + Offset(-2 * s, -10.5 * s), c + Offset(-2 * s, 10.5 * s), stroke);
        return;
      }
      if (role == HeroRole.acolyte || (itemId?.contains('mace') ?? false)) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.pi / 4);
        fill.color = const Color(0xFF795548);
        canvas.drawRect(Rect.fromLTWH(-1.8 * s, -3 * s, 3.6 * s, 15 * s), fill);
        fill.color = tierColor;
        canvas.drawCircle(Offset(0, -7 * s), 5.6 * s, fill);
        canvas.drawCircle(Offset(0, -7 * s), 5.6 * s, stroke);
        canvas.restore();
        return;
      }
      // Broadsword / greatsword
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(math.pi / 4);
      final Path blade = Path()
        ..moveTo(0, -13 * s)
        ..lineTo(3.2 * s, -8 * s)
        ..lineTo(3.2 * s, 5 * s)
        ..lineTo(-3.2 * s, 5 * s)
        ..lineTo(-3.2 * s, -8 * s)
        ..close();
      fill.color = tierColor;
      canvas.drawPath(blade, fill);
      canvas.drawPath(blade, stroke);
      fill.color = const Color(0xFFFFCA28);
      canvas.drawRect(Rect.fromLTWH(-6.5 * s, 4 * s, 13 * s, 2.8 * s), fill);
      fill.color = const Color(0xFF6D4C41);
      canvas.drawRect(Rect.fromLTWH(-1.6 * s, 6.8 * s, 3.2 * s, 5.2 * s), fill);
      canvas.restore();
      return;
    }

    // Armor silhouettes
    if (role == HeroRole.squire && !(itemId?.contains('plate') ?? false)) {
      fill.color = tierColor;
      canvas.drawCircle(c, 10.5 * s, fill);
      canvas.drawCircle(c, 10.5 * s, stroke);
      fill.color = const Color(0xFFFFE082);
      canvas.drawCircle(c, 3.6 * s, fill);
      return;
    }
    final Path tunic = Path()
      ..moveTo(c.dx - 5 * s, c.dy - 9 * s)
      ..lineTo(c.dx + 5 * s, c.dy - 9 * s)
      ..lineTo(c.dx + 11 * s, c.dy - 2 * s)
      ..lineTo(c.dx + 7 * s, c.dy + 1 * s)
      ..lineTo(c.dx + 7 * s, c.dy + 10 * s)
      ..lineTo(c.dx - 7 * s, c.dy + 10 * s)
      ..lineTo(c.dx - 7 * s, c.dy + 1 * s)
      ..lineTo(c.dx - 11 * s, c.dy - 2 * s)
      ..close();
    fill.color = switch (role) {
      HeroRole.apprentice => const Color(0xFF7B42BC),
      HeroRole.scout => const Color(0xFF3E7A4D),
      HeroRole.acolyte => const Color(0xFFEDE2C8),
      _ => tierColor,
    };
    canvas.drawPath(tunic, fill);
    canvas.drawPath(tunic, stroke);
  }

  @override
  bool shouldRepaint(covariant ItemVectorPainter oldDelegate) {
    return oldDelegate.itemId != itemId ||
        oldDelegate.itemType != itemType ||
        oldDelegate.role != role ||
        oldDelegate.tierColor != tierColor;
  }
}

/// Crisp vector icon painter for navigation dock, settings, and sheet emblems.
class HudIconPainter extends CustomPainter {
  /// Creates a HUD vector icon painter.
  const HudIconPainter({
    required this.emblem,
    required this.color,
  });

  final HudEmblem emblem;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double s = math.min(size.width, size.height) / 24.0;
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (emblem) {
      case HudEmblem.build:
        // Hammer tilted diagonally
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, -5 * s), width: 13 * s, height: 6 * s),
            Radius.circular(1.5 * s),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, 4 * s), width: 3.4 * s, height: 13 * s),
            Radius.circular(1.2 * s),
          ),
          fill,
        );
        canvas.restore();
      case HudEmblem.dungeons:
        // Dungeon stone archway portal
        final Path arch = Path()
          ..moveTo(c.dx - 7 * s, c.dy + 8 * s)
          ..lineTo(c.dx - 7 * s, c.dy - 1 * s)
          ..arcToPoint(
            Offset(c.dx + 7 * s, c.dy - 1 * s),
            radius: Radius.circular(7 * s),
          )
          ..lineTo(c.dx + 7 * s, c.dy + 8 * s)
          ..close();
        canvas.drawPath(arch, stroke);
        canvas.drawCircle(c + Offset(0, 1 * s), 3 * s, fill);
      case HudEmblem.charter:
        // 5-point star / royal seal
        final Path star = Path();
        for (int i = 0; i < 10; i++) {
          final double r = i.isEven ? 9.5 * s : 4.2 * s;
          final double a = -math.pi / 2 + i * (math.pi / 5);
          final Offset p = c + Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            star.moveTo(p.dx, p.dy);
          } else {
            star.lineTo(p.dx, p.dy);
          }
        }
        star.close();
        canvas.drawPath(star, fill);
      case HudEmblem.relics:
        // Faceted relic gem resting on a small pedestal.
        final Path gem = Path()
          ..moveTo(c.dx, c.dy - 9.5 * s)
          ..lineTo(c.dx + 6.8 * s, c.dy - 1.5 * s)
          ..lineTo(c.dx, c.dy + 4.5 * s)
          ..lineTo(c.dx - 6.8 * s, c.dy - 1.5 * s)
          ..close();
        canvas.drawPath(gem, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: c + Offset(0, 7.2 * s),
              width: 14.0 * s,
              height: 3.6 * s,
            ),
            Radius.circular(1.2 * s),
          ),
          fill,
        );
      case HudEmblem.deeds:
        // Ribboned royal medal / achievement badge.
        final Path ribbonL = Path()
          ..moveTo(c.dx - 4.0 * s, c.dy + 2.0 * s)
          ..lineTo(c.dx - 6.8 * s, c.dy + 10.0 * s)
          ..lineTo(c.dx - 2.0 * s, c.dy + 7.8 * s)
          ..lineTo(c.dx - 0.5 * s, c.dy + 2.0 * s)
          ..close();
        final Path ribbonR = Path()
          ..moveTo(c.dx + 4.0 * s, c.dy + 2.0 * s)
          ..lineTo(c.dx + 6.8 * s, c.dy + 10.0 * s)
          ..lineTo(c.dx + 2.0 * s, c.dy + 7.8 * s)
          ..lineTo(c.dx + 0.5 * s, c.dy + 2.0 * s)
          ..close();
        canvas.drawPath(ribbonL, fill);
        canvas.drawPath(ribbonR, fill);
        canvas.drawCircle(c + Offset(0, -2.5 * s), 6.8 * s, fill);
        canvas.drawCircle(
          c + Offset(0, -2.5 * s),
          4.0 * s,
          stroke
            ..color = const Color(0xFF1F160D)
            ..strokeWidth = 1.4 * s,
        );
        stroke.color = color;
      case HudEmblem.skills:
        // Constellation connected nodes
        final Offset p1 = c + Offset(-7 * s, 5 * s);
        final Offset p2 = c + Offset(0, -6 * s);
        final Offset p3 = c + Offset(7 * s, 4 * s);
        final Offset p4 = c + Offset(0, 7 * s);
        canvas.drawLine(p1, p2, stroke);
        canvas.drawLine(p2, p3, stroke);
        canvas.drawLine(p1, p4, stroke);
        canvas.drawLine(p4, p3, stroke);
        canvas.drawCircle(p1, 2.5 * s, fill);
        canvas.drawCircle(p2, 3.0 * s, fill);
        canvas.drawCircle(p3, 2.5 * s, fill);
        canvas.drawCircle(p4, 2.2 * s, fill);
      case HudEmblem.prestige:
        // Royal crown
        final Path crown = Path()
          ..moveTo(c.dx - 8.5 * s, c.dy + 6 * s)
          ..lineTo(c.dx - 9.5 * s, c.dy - 4 * s)
          ..lineTo(c.dx - 4 * s, c.dy + 1 * s)
          ..lineTo(c.dx, c.dy - 7 * s)
          ..lineTo(c.dx + 4 * s, c.dy + 1 * s)
          ..lineTo(c.dx + 9.5 * s, c.dy - 4 * s)
          ..lineTo(c.dx + 8.5 * s, c.dy + 6 * s)
          ..close();
        canvas.drawPath(crown, fill);
      case HudEmblem.settings:
        // Clean 6-tooth gear
        for (int i = 0; i < 6; i++) {
          final double a = (i / 6.0) * math.pi * 2;
          canvas.drawLine(
            c + Offset(math.cos(a) * 5.8 * s, math.sin(a) * 5.8 * s),
            c + Offset(math.cos(a) * 9.0 * s, math.sin(a) * 9.0 * s),
            stroke..strokeWidth = 3.0 * s,
          );
        }
        canvas.drawCircle(c, 5.5 * s, stroke..strokeWidth = 2.4 * s);
      case HudEmblem.heroes:
      case HudEmblem.heroRoster:
        // Stylized helmet / hero bust
        canvas.drawCircle(c + Offset(0, -3.5 * s), 4.2 * s, fill);
        canvas.drawArc(
          Rect.fromCenter(center: c + Offset(0, 7.5 * s), width: 14 * s, height: 11 * s),
          math.pi,
          math.pi,
          true,
          fill,
        );
      case HudEmblem.music:
        canvas.drawLine(c + Offset(-2 * s, 5 * s), c + Offset(-2 * s, -6 * s), stroke);
        canvas.drawLine(c + Offset(5 * s, 3 * s), c + Offset(5 * s, -8 * s), stroke);
        canvas.drawLine(c + Offset(-2 * s, -6 * s), c + Offset(5 * s, -8 * s), stroke);
        canvas.drawCircle(c + Offset(-4.5 * s, 5.5 * s), 2.8 * s, fill);
        canvas.drawCircle(c + Offset(2.5 * s, 3.5 * s), 2.8 * s, fill);
      case HudEmblem.sfx:
        final Path speaker = Path()
          ..moveTo(c.dx - 7 * s, c.dy - 3 * s)
          ..lineTo(c.dx - 3 * s, c.dy - 3 * s)
          ..lineTo(c.dx + 2 * s, c.dy - 7 * s)
          ..lineTo(c.dx + 2 * s, c.dy + 7 * s)
          ..lineTo(c.dx - 3 * s, c.dy + 3 * s)
          ..lineTo(c.dx - 7 * s, c.dy + 3 * s)
          ..close();
        canvas.drawPath(speaker, fill);
        canvas.drawArc(
          Rect.fromCenter(center: c + Offset(2 * s, 0), width: 8 * s, height: 10 * s),
          -math.pi / 3,
          math.pi * 2 / 3,
          false,
          stroke,
        );
      case HudEmblem.rearrange:
        // 4-way move arrows
        canvas.drawLine(c + Offset(-7 * s, 0), c + Offset(7 * s, 0), stroke);
        canvas.drawLine(c + Offset(0, -7 * s), c + Offset(0, 7 * s), stroke);
        canvas.drawLine(c + Offset(-3 * s, -5 * s), c + Offset(0, -8 * s), stroke);
        canvas.drawLine(c + Offset(3 * s, -5 * s), c + Offset(0, -8 * s), stroke);
        canvas.drawLine(c + Offset(-3 * s, 5 * s), c + Offset(0, 8 * s), stroke);
        canvas.drawLine(c + Offset(3 * s, 5 * s), c + Offset(0, 8 * s), stroke);
      case HudEmblem.home:
      case HudEmblem.buildingFallback:
        final Path roof = Path()
          ..moveTo(c.dx - 8.5 * s, c.dy)
          ..lineTo(c.dx, c.dy - 7.5 * s)
          ..lineTo(c.dx + 8.5 * s, c.dy)
          ..close();
        canvas.drawPath(roof, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(c.dx - 5.5 * s, c.dy - 0.5 * s, c.dx + 5.5 * s, c.dy + 7 * s),
            Radius.circular(1.2 * s),
          ),
          fill,
        );
      case HudEmblem.monsterFallback:
        // Horned skull/beast silhouette
        canvas.drawCircle(c + Offset(0, 1.5 * s), 6.2 * s, fill);
        canvas.drawLine(c + Offset(-5 * s, -2.5 * s), c + Offset(-8 * s, -7.5 * s), stroke);
        canvas.drawLine(c + Offset(5 * s, -2.5 * s), c + Offset(8 * s, -7.5 * s), stroke);
        fill.color = const Color(0xFF1A140F);
        canvas.drawCircle(c + Offset(-2.3 * s, 1 * s), 1.4 * s, fill);
        canvas.drawCircle(c + Offset(2.3 * s, 1 * s), 1.4 * s, fill);
    }
  }

  @override
  bool shouldRepaint(covariant HudIconPainter oldDelegate) {
    return oldDelegate.emblem != emblem || oldDelegate.color != color;
  }
}

/// Reusable drawer header with a swipe-down dismiss handle, framed entity
/// avatar, title/subtitle, and touch-friendly close button.
class DrawerHeaderBar extends StatelessWidget {
  /// Creates a drawer header bar.
  const DrawerHeaderBar({
    required this.avatar,
    required this.title,
    required this.subtitle,
    required this.onClose,
    super.key,
  });

  final Widget avatar;
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (DragEndDetails details) {
            if ((details.primaryVelocity ?? 0) > 120) {
              onClose();
            }
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.brassBorder.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: <Widget>[
            avatar,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const Key('drawer_close_button'),
                onTap: onClose,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF352A21),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.brassBorder.withValues(alpha: 0.55),
                    ),
                  ),
                  child: const Text(
                    '×',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Scroll container with custom brass scrollbar thumb, top/bottom overflow fade
/// gradients, and a tappable `"More ↓"` hint pill when content continues below.
class ScrollableSheetBody extends StatefulWidget {
  /// Creates a scrollable sheet body.
  const ScrollableSheetBody({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  State<ScrollableSheetBody> createState() => _ScrollableSheetBodyState();
}

class _ScrollableSheetBodyState extends State<ScrollableSheetBody> {
  final ScrollController _controller = ScrollController();
  double _pixels = 0.0;
  double _maxExtent = 0.0;
  double _viewportExtent = 0.0;
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncFromController);
    _scheduleSync();
  }

  @override
  void didUpdateWidget(covariant ScrollableSheetBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      _syncFromController();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_syncFromController);
    _controller.dispose();
    super.dispose();
  }

  void _syncFromController() {
    if (!mounted || !_controller.hasClients) {
      return;
    }
    final ScrollPosition pos = _controller.position;
    if ((pos.pixels - _pixels).abs() < 0.5 &&
        (pos.maxScrollExtent - _maxExtent).abs() < 0.5 &&
        (pos.viewportDimension - _viewportExtent).abs() < 0.5) {
      return;
    }
    setState(() {
      _pixels = pos.pixels;
      _maxExtent = pos.maxScrollExtent;
      _viewportExtent = pos.viewportDimension;
    });
  }

  void _handleMetrics(ScrollMetrics metrics) {
    if (!mounted) {
      return;
    }
    if ((metrics.pixels - _pixels).abs() < 0.5 &&
        (metrics.maxScrollExtent - _maxExtent).abs() < 0.5 &&
        (metrics.viewportDimension - _viewportExtent).abs() < 0.5) {
      return;
    }
    setState(() {
      _pixels = metrics.pixels;
      _maxExtent = metrics.maxScrollExtent;
      _viewportExtent = metrics.viewportDimension;
    });
  }

  void _scrollDownStep() {
    if (!_controller.hasClients) {
      return;
    }
    final double target =
        (_controller.offset + 140.0).clamp(0.0, _controller.position.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canScroll = _maxExtent > 2.0;
    final bool canScrollUp = canScroll && _pixels > 4.0;
    final bool canScrollDown = canScroll && _pixels < _maxExtent - 4.0;

    return Stack(
      children: <Widget>[
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (ScrollMetricsNotification n) {
            if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
              _handleMetrics(n.metrics);
            }
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification n) {
              if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                _handleMetrics(n.metrics);
              }
              return false;
            },
            child: Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: SingleChildScrollView(
                controller: _controller,
                child: widget.child,
              ),
            ),
          ),
        ),
        if (canScrollUp)
          const Positioned(
            top: 0,
            left: 0,
            right: 8,
            height: 18,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppColors.panelBg,
                      Color(0x00211A14),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (canScrollDown) ...<Widget>[
          const Positioned(
            bottom: 0,
            left: 0,
            right: 8,
            height: 26,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: <Color>[
                      AppColors.panelBg,
                      Color(0x00211A14),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 2,
            left: 0,
            right: 8,
            child: Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: _scrollDownStep,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xEE2B2118),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.goldHighlight.withValues(alpha: 0.7),
                        width: 1.0,
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x88000000),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: const Text(
                      'More ↓',
                      style: TextStyle(
                        color: AppColors.goldHighlight,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (canScroll)
          Positioned(
            top: 2,
            bottom: 2,
            right: 0,
            width: 4,
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double trackH = constraints.maxHeight;
                  final double totalH = _viewportExtent + _maxExtent;
                  final double thumbH = totalH > 0
                      ? ((_viewportExtent / totalH) * trackH).clamp(24.0, trackH)
                      : 24.0;
                  final double progress =
                      _maxExtent > 0 ? (_pixels / _maxExtent).clamp(0.0, 1.0) : 0.0;
                  final double thumbTop = progress * (trackH - thumbH);
                  return Stack(
                    children: <Widget>[
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0x553A2F26),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Positioned(
                        top: thumbTop,
                        left: 0,
                        right: 0,
                        height: thumbH,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.goldHighlight.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Shared section header with title and horizontal completion progress bar,
/// matching the Smithy's `Shop Stock (X/Y Unlocked)` header styling.
class SectionProgressHeader extends StatelessWidget {
  /// Creates a section progress header.
  const SectionProgressHeader({
    required this.title,
    required this.progress,
    this.barColor = AppColors.emerald,
    super.key,
  });

  final String title;
  final double progress;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final double clamped = progress.clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        Flexible(
          flex: 3,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.goldHighlight,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0xFF3E342C),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: clamped,
                child: Container(
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Visual checklist row with circular check indicator and optional progress bar,
/// replacing raw ASCII `[✓]` / `[ ]` text rows in Charter and Prestige drawers.
class RequirementProgressRow extends StatelessWidget {
  /// Creates a requirement progress row.
  const RequirementProgressRow({
    required this.label,
    required this.met,
    this.progress,
    super.key,
  });

  final String label;
  final bool met;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final double? clamped = progress?.clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 15,
            height: 15,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: met ? AppColors.emeraldBg : const Color(0xFF231C16),
              shape: BoxShape.circle,
              border: Border.all(
                color: met ? AppColors.emerald : AppColors.textMuted,
                width: 1.2,
              ),
            ),
            child: met
                ? const Text(
                    '✓',
                    style: TextStyle(
                      color: Color(0xFFC8E6C9),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    color: met ? AppColors.emeraldText : AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: met ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                if (clamped != null && !met) ...<Widget>[
                  const SizedBox(height: 2.5),
                  Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3E342C),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: clamped,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.amberFill,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Framed skill artwork medallion rendered with layered storybook-style vector
/// emblems and tier/unlock status badges.
class SkillArtworkTile extends StatelessWidget {
  /// Creates a skill artwork medallion.
  const SkillArtworkTile({
    required this.skillId,
    this.size = 46,
    this.isResearched = false,
    this.isLockedByCharter = false,
    this.isLockedByWing = false,
    this.requiredCharterStar,
    this.isUltimate = false,
    super.key,
  });

  final String skillId;
  final double size;
  final bool isResearched;
  final bool isLockedByCharter;
  final bool isLockedByWing;
  final int? requiredCharterStar;
  final bool isUltimate;

  @override
  Widget build(BuildContext context) {
    final bool locked = isLockedByCharter || isLockedByWing;
    final (Color bgTop, Color bgBottom, Color rim) =
        _skillPalette(skillId, isUltimate);
    final Color borderColor = isResearched
        ? AppColors.emerald
        : (locked ? AppColors.disabledBorder : rim);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 1.05,
          colors: locked
              ? const <Color>[Color(0xFF2D2620), Color(0xFF17120E)]
              : <Color>[bgTop, bgBottom],
        ),
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: borderColor,
          width: isUltimate && !locked ? 1.8 : 1.4,
        ),
        boxShadow: isUltimate && !locked
            ? <BoxShadow>[
                BoxShadow(
                  color: rim.withValues(alpha: 0.38),
                  blurRadius: 7,
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x44000000),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Opacity(
              opacity: locked ? 0.5 : 1.0,
              child: CustomPaint(
                painter: SkillVectorPainter(skillId: skillId),
              ),
            ),
          ),
          if (isResearched)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: 14,
                height: 14,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.emeraldBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.emerald, width: 1.0),
                ),
                child: const Text(
                  '✓',
                  style: TextStyle(
                    color: Color(0xFFC8E6C9),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
            )
          else if (isLockedByCharter && requiredCharterStar != null)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                decoration: BoxDecoration(
                  color: const Color(0xE62E211B),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFFFAB91).withValues(alpha: 0.85),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$requiredCharterStar★',
                  style: const TextStyle(
                    color: Color(0xFFFFCCBC),
                    fontSize: 7.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            )
          else if (isLockedByWing)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: 13,
                height: 13,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xE6241B2B),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AppColors.amethyst.withValues(alpha: 0.8),
                    width: 0.8,
                  ),
                ),
                child: const CustomPaint(
                  size: Size(7, 7),
                  painter: _MiniLockPainter(color: AppColors.amethyst),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static (Color, Color, Color) _skillPalette(String skillId, bool isUltimate) {
    if (isUltimate) {
      return (
        const Color(0xFF6B421A),
        const Color(0xFF2B180B),
        const Color(0xFFFFD54F),
      );
    }
    return switch (skillId) {
      'aegis_aura' || 'holy_bastion' => (
          const Color(0xFF1F637A),
          const Color(0xFF0E2C38),
          const Color(0xFF4DD0E1),
        ),
      'fireball' || 'arcane_meteor' => (
          const Color(0xFF8C3618),
          const Color(0xFF3A1308),
          const Color(0xFFFFA726),
        ),
      'frost_nova' => (
          const Color(0xFF1F5B88),
          const Color(0xFF0E273D),
          const Color(0xFF80D8FF),
        ),
      'piercing_volley' || 'evasive_roll' || 'hawkeye_barrage' => (
          const Color(0xFF26663B),
          const Color(0xFF102B1A),
          const Color(0xFF69F0AE),
        ),
      'marked_target' ||
      'deadeye_snipe' ||
      'blood_whirlwind' ||
      'juggernaut_rampage' =>
        (
          const Color(0xFF7D2727),
          const Color(0xFF331010),
          const Color(0xFFEF9A9A),
        ),
      'sunbeam_heal' ||
      'blessing_of_haste' ||
      'sanctuary_ward' ||
      'radiant_cleanse' ||
      'dawn_benediction' ||
      'templar_verdict' =>
        (
          const Color(0xFF7A5D18),
          const Color(0xFF322408),
          const Color(0xFFFFE082),
        ),
      'chain_lightning' || 'runic_aegis' || 'arcane_nova_slash' => (
          const Color(0xFF3E3B82),
          const Color(0xFF1A173B),
          const Color(0xFF90CAF9),
        ),
      _ => (
          const Color(0xFF5A3775),
          const Color(0xFF241433),
          const Color(0xFFCE93D8),
        ),
    };
  }
}

/// Layered storybook-style vector painter for all configured Guild Hall and
/// Specialization Hall skill icons.
class SkillVectorPainter extends CustomPainter {
  /// Creates a skill vector icon painter.
  const SkillVectorPainter({required this.skillId});

  final String skillId;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double s = math.min(size.width, size.height) / 42.0;
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.8 * s;

    switch (skillId) {
      case 'aegis_aura':
      case 'holy_bastion':
      case 'runic_aegis':
      case 'iron_bulwark':
      case 'arcane_ward':
        stroke.color = const Color(0x7780DEEA);
        canvas.drawCircle(c, 15.5 * s, stroke..strokeWidth = 1.5 * s);
        final Path shield = Path()
          ..moveTo(c.dx, c.dy - 12 * s)
          ..lineTo(c.dx + 10 * s, c.dy - 7.5 * s)
          ..lineTo(c.dx + 8 * s, c.dy + 4.5 * s)
          ..lineTo(c.dx, c.dy + 13 * s)
          ..lineTo(c.dx - 8 * s, c.dy + 4.5 * s)
          ..lineTo(c.dx - 10 * s, c.dy - 7.5 * s)
          ..close();
        fill.color = const Color(0xFF26C6DA);
        canvas.drawPath(shield, fill);
        final Path half = Path()
          ..moveTo(c.dx, c.dy - 12 * s)
          ..lineTo(c.dx + 10 * s, c.dy - 7.5 * s)
          ..lineTo(c.dx + 8 * s, c.dy + 4.5 * s)
          ..lineTo(c.dx, c.dy + 13 * s)
          ..close();
        fill.color = const Color(0xFF80DEEA);
        canvas.drawPath(half, fill);
        stroke
          ..color = const Color(0xFFFFE082)
          ..strokeWidth = 1.9 * s;
        canvas.drawPath(shield, stroke);
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(c + Offset(0, -1 * s), 2.8 * s, fill);
        return;

      case 'fireball':
      case 'arcane_meteor':
      case 'inferno_lance':
        fill.color = const Color(0x66FF5722);
        canvas.drawCircle(c + Offset(-3 * s, 3 * s), 14 * s, fill);
        final Path flame = Path()
          ..moveTo(c.dx - 12 * s, c.dy + 11 * s)
          ..quadraticBezierTo(
            c.dx - 11 * s,
            c.dy - 9 * s,
            c.dx + 3 * s,
            c.dy - 12 * s,
          )
          ..quadraticBezierTo(
            c.dx + 14 * s,
            c.dy - 8 * s,
            c.dx + 10 * s,
            c.dy + 4 * s,
          )
          ..quadraticBezierTo(
            c.dx + 4 * s,
            c.dy + 13 * s,
            c.dx - 12 * s,
            c.dy + 11 * s,
          )
          ..close();
        fill.color = const Color(0xFFFF5722);
        canvas.drawPath(flame, fill);
        fill.color = const Color(0xFFFFA726);
        canvas.drawCircle(c + Offset(1 * s, 0), 8.2 * s, fill);
        fill.color = const Color(0xFFFFF59D);
        canvas.drawCircle(c + Offset(2 * s, -1.5 * s), 4.4 * s, fill);
        fill.color = const Color(0xFFFFE082);
        canvas.drawCircle(c + Offset(-11 * s, -6 * s), 1.8 * s, fill);
        canvas.drawCircle(c + Offset(12 * s, -9 * s), 1.5 * s, fill);
        return;

      case 'frost_nova':
      case 'snare_trap':
        fill.color = const Color(0x4480D8FF);
        canvas.drawCircle(c, 14 * s, fill);
        stroke
          ..color = const Color(0xFF80D8FF)
          ..strokeWidth = 2.4 * s;
        for (int i = 0; i < 3; i++) {
          final double a = (i / 3.0) * math.pi;
          final Offset d = Offset(math.cos(a) * 13 * s, math.sin(a) * 13 * s);
          canvas.drawLine(c - d, c + d, stroke);
        }
        stroke
          ..color = const Color(0xFFE1F5FE)
          ..strokeWidth = 1.4 * s;
        for (int i = 0; i < 6; i++) {
          final double a = (i / 6.0) * math.pi * 2;
          final Offset tip =
              c + Offset(math.cos(a) * 8.5 * s, math.sin(a) * 8.5 * s);
          canvas.drawLine(
            tip,
            tip + Offset(math.cos(a + 0.7) * 4 * s, math.sin(a + 0.7) * 4 * s),
            stroke,
          );
          canvas.drawLine(
            tip,
            tip + Offset(math.cos(a - 0.7) * 4 * s, math.sin(a - 0.7) * 4 * s),
            stroke,
          );
        }
        fill.color = const Color(0xFFFFFFFF);
        canvas.drawCircle(c, 3.2 * s, fill);
        return;

      case 'piercing_volley':
      case 'hawkeye_barrage':
      case 'focus_barrage':
        for (final double angle in <double>[-0.38, 0.0, 0.38]) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(angle - math.pi / 4);
          stroke
            ..color = const Color(0xFFFFF8E1)
            ..strokeWidth = 1.9 * s;
          canvas.drawLine(Offset(-11 * s, 0), Offset(10 * s, 0), stroke);
          final Path head = Path()
            ..moveTo(13.5 * s, 0)
            ..lineTo(7.5 * s, -3.5 * s)
            ..lineTo(7.5 * s, 3.5 * s)
            ..close();
          fill.color = const Color(0xFF69F0AE);
          canvas.drawPath(head, fill);
          stroke.color = const Color(0xFF69F0AE);
          canvas.drawLine(Offset(-11 * s, 0), Offset(-14 * s, -3 * s), stroke);
          canvas.drawLine(Offset(-11 * s, 0), Offset(-14 * s, 3 * s), stroke);
          canvas.restore();
        }
        return;

      case 'evasive_roll':
        stroke
          ..color = const Color(0xFF69F0AE)
          ..strokeWidth = 2.6 * s;
        canvas.drawArc(
          Rect.fromCenter(center: c, width: 24 * s, height: 24 * s),
          -2.4,
          3.4,
          false,
          stroke,
        );
        stroke
          ..color = const Color(0xFFB9F6CA)
          ..strokeWidth = 2.0 * s;
        canvas.drawArc(
          Rect.fromCenter(center: c, width: 15 * s, height: 15 * s),
          0.6,
          3.5,
          false,
          stroke,
        );
        fill.color = const Color(0xFFE8F5E9);
        canvas.drawCircle(c, 3.0 * s, fill);
        return;

      case 'marked_target':
      case 'deadeye_snipe':
        stroke
          ..color = const Color(0xFFEF5350)
          ..strokeWidth = 2.2 * s;
        canvas.drawCircle(c, 11 * s, stroke);
        canvas.drawCircle(c, 5.5 * s, stroke..strokeWidth = 1.6 * s);
        canvas.drawLine(c + Offset(-14 * s, 0), c + Offset(14 * s, 0), stroke);
        canvas.drawLine(c + Offset(0, -14 * s), c + Offset(0, 14 * s), stroke);
        fill.color = const Color(0xFFFFD54F);
        canvas.drawCircle(c, 2.8 * s, fill);
        return;

      case 'sunbeam_heal':
      case 'radiant_cleanse':
      case 'dawn_benediction':
      case 'group_mend':
      case 'purifying_light':
        stroke
          ..color = const Color(0xAAFFE082)
          ..strokeWidth = 1.6 * s;
        for (int i = 0; i < 8; i++) {
          final double a = (i / 8.0) * math.pi * 2;
          canvas.drawLine(
            c + Offset(math.cos(a) * 9 * s, math.sin(a) * 9 * s),
            c + Offset(math.cos(a) * 14.5 * s, math.sin(a) * 14.5 * s),
            stroke,
          );
        }
        fill.color = const Color(0xFF69F0AE);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 17 * s, height: 6.5 * s),
            Radius.circular(2.5 * s),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 6.5 * s, height: 17 * s),
            Radius.circular(2.5 * s),
          ),
          fill,
        );
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(c, 2.6 * s, fill);
        return;

      case 'blessing_of_haste':
        final Path top = Path()
          ..moveTo(c.dx - 7 * s, c.dy - 10 * s)
          ..lineTo(c.dx + 7 * s, c.dy - 10 * s)
          ..lineTo(c.dx, c.dy)
          ..close();
        final Path bot = Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + 7 * s, c.dy + 10 * s)
          ..lineTo(c.dx - 7 * s, c.dy + 10 * s)
          ..close();
        fill.color = const Color(0xFFFFD54F);
        canvas.drawPath(top, fill);
        canvas.drawPath(bot, fill);
        stroke
          ..color = const Color(0xFFFFF8E1)
          ..strokeWidth = 2.0 * s;
        canvas.drawLine(
          c + Offset(-9 * s, -10 * s),
          c + Offset(9 * s, -10 * s),
          stroke,
        );
        canvas.drawLine(
          c + Offset(-9 * s, 10 * s),
          c + Offset(9 * s, 10 * s),
          stroke,
        );
        stroke.color = const Color(0xFF80DEEA);
        canvas.drawArc(
          Rect.fromCenter(center: c, width: 25 * s, height: 14 * s),
          -0.6,
          1.2,
          false,
          stroke,
        );
        canvas.drawArc(
          Rect.fromCenter(center: c, width: 25 * s, height: 14 * s),
          math.pi - 0.6,
          1.2,
          false,
          stroke,
        );
        return;

      case 'sanctuary_ward':
      case 'templar_verdict':
        fill.color = const Color(0x55FFD54F);
        canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, 6 * s),
            width: 26 * s,
            height: 26 * s,
          ),
          math.pi,
          math.pi,
          true,
          fill,
        );
        stroke
          ..color = const Color(0xFFFFE082)
          ..strokeWidth = 2.2 * s;
        canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, 6 * s),
            width: 26 * s,
            height: 26 * s,
          ),
          math.pi,
          math.pi,
          true,
          stroke,
        );
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(c + Offset(0, -1 * s), 3.8 * s, fill);
        return;

      case 'blood_whirlwind':
      case 'juggernaut_rampage':
      case 'taunt_slam':
        stroke
          ..color = const Color(0xFFEF5350)
          ..strokeWidth = 3.2 * s;
        canvas.drawArc(
          Rect.fromCenter(center: c, width: 26 * s, height: 20 * s),
          -0.5,
          4.2,
          false,
          stroke,
        );
        stroke
          ..color = const Color(0xFFFFE082)
          ..strokeWidth = 2.2 * s;
        canvas.drawLine(
          c + Offset(-9 * s, 9 * s),
          c + Offset(9 * s, -9 * s),
          stroke,
        );
        canvas.drawLine(
          c + Offset(-9 * s, -9 * s),
          c + Offset(9 * s, 9 * s),
          stroke,
        );
        return;

      case 'chain_lightning':
      case 'arcane_nova_slash':
        final Path bolt = Path()
          ..moveTo(c.dx + 4 * s, c.dy - 14 * s)
          ..lineTo(c.dx - 7 * s, c.dy + 1 * s)
          ..lineTo(c.dx + 1 * s, c.dy + 1 * s)
          ..lineTo(c.dx - 4 * s, c.dy + 14 * s)
          ..lineTo(c.dx + 8 * s, c.dy - 2 * s)
          ..lineTo(c.dx, c.dy - 2 * s)
          ..close();
        fill.color = const Color(0xFF40C4FF);
        canvas.drawPath(bolt, fill);
        stroke
          ..color = const Color(0xFFFFF8E1)
          ..strokeWidth = 1.4 * s;
        canvas.drawPath(bolt, stroke);
        return;

      default:
        fill.color = const Color(0x44CE93D8);
        canvas.drawCircle(c, 13 * s, fill);
        final Path star = Path();
        for (int i = 0; i < 8; i++) {
          final double r = i.isEven ? 11.5 * s : 4.5 * s;
          final double a = -math.pi / 2 + i * (math.pi / 4);
          final Offset p = c + Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            star.moveTo(p.dx, p.dy);
          } else {
            star.lineTo(p.dx, p.dy);
          }
        }
        star.close();
        fill.color = const Color(0xFFE1BEE7);
        canvas.drawPath(star, fill);
        fill.color = const Color(0xFFFFE082);
        canvas.drawCircle(c, 3.0 * s, fill);
    }
  }

  @override
  bool shouldRepaint(covariant SkillVectorPainter oldDelegate) =>
      oldDelegate.skillId != skillId;
}

/// Bespoke inked storybook vector portraits for boss archetypes that do not yet
/// have generated PNG cutouts (`starlight_stag`, `mire_witch_matron`,
/// `wyrmfang_lieutenant`, `abyssal_gatekeeper`, `regional_apex_sovereign`,
/// `abyssal_sanctum_warden`).
class MonsterPortraitPainter extends CustomPainter {
  /// Creates a monster portrait painter for [archetypeId].
  const MonsterPortraitPainter({required this.archetypeId});

  /// Canonical monster or boss archetype identifier.
  final String archetypeId;

  static const Set<String> _supported = <String>{
    'starlight_stag',
    'mire_witch_matron',
    'wyrmfang_lieutenant',
    'abyssal_gatekeeper',
    'regional_apex_sovereign',
    'abyssal_sanctum_warden',
  };

  /// Returns `true` if a dedicated vector portrait exists for [archetypeId].
  static bool supports(String archetypeId) => _supported.contains(archetypeId);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double s = math.min(size.width, size.height) / 40.0;
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint ink = Paint()
      ..color = const Color(0xFF241810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (archetypeId) {
      case 'starlight_stag':
        // Glowing branching golden crystal antlers & serene cream-gold stag head.
        final Paint antler = Paint()
          ..color = const Color(0xFFFFE082)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * s
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(c + Offset(-6 * s, -4 * s), c + Offset(-13 * s, -15 * s), antler);
        canvas.drawLine(c + Offset(-10 * s, -10 * s), c + Offset(-15 * s, -9 * s), antler);
        canvas.drawLine(c + Offset(-11 * s, -12 * s), c + Offset(-7 * s, -16 * s), antler);
        canvas.drawLine(c + Offset(6 * s, -4 * s), c + Offset(13 * s, -15 * s), antler);
        canvas.drawLine(c + Offset(10 * s, -10 * s), c + Offset(15 * s, -9 * s), antler);
        canvas.drawLine(c + Offset(11 * s, -12 * s), c + Offset(7 * s, -16 * s), antler);
        final Path head = Path()
          ..moveTo(c.dx, c.dy + 13 * s)
          ..lineTo(c.dx - 8 * s, c.dy + 1 * s)
          ..lineTo(c.dx - 7 * s, c.dy - 7 * s)
          ..lineTo(c.dx + 7 * s, c.dy - 7 * s)
          ..lineTo(c.dx + 8 * s, c.dy + 1 * s)
          ..close();
        fill.color = const Color(0xFFFFF3C4);
        canvas.drawPath(head, fill);
        canvas.drawPath(head, ink);
        fill.color = const Color(0xFF4FC3F7);
        canvas.drawCircle(c + Offset(0, -10 * s), 2.8 * s, fill);
        fill.color = const Color(0xFF26C6DA);
        canvas.drawCircle(c + Offset(-3.8 * s, 0), 1.9 * s, fill);
        canvas.drawCircle(c + Offset(3.8 * s, 0), 1.9 * s, fill);
        fill.color = const Color(0xFF4A3422);
        canvas.drawCircle(c + Offset(0, 9.5 * s), 2.0 * s, fill);

      case 'mire_witch_matron':
        // Crooked vine-wrapped plum witch hat & mischievous chartreuse eyes.
        fill.color = const Color(0xFF2E6F52);
        canvas.drawCircle(c + Offset(0, 7 * s), 9.5 * s, fill);
        canvas.drawCircle(c + Offset(0, 7 * s), 9.5 * s, ink);
        fill.color = const Color(0xFF9CCC65);
        canvas.drawCircle(c + Offset(-3.5 * s, 6.5 * s), 2.1 * s, fill);
        canvas.drawCircle(c + Offset(3.5 * s, 6.5 * s), 2.1 * s, fill);
        final Path brim = Path()
          ..addOval(Rect.fromCenter(center: c, width: 32 * s, height: 9 * s));
        fill.color = const Color(0xFF4A148C);
        canvas.drawPath(brim, fill);
        canvas.drawPath(brim, ink);
        final Path cone = Path()
          ..moveTo(c.dx - 11 * s, c.dy + 0)
          ..lineTo(c.dx - 1 * s, c.dy - 17 * s)
          ..lineTo(c.dx + 10 * s, c.dy - 12 * s)
          ..lineTo(c.dx + 4 * s, c.dy - 9 * s)
          ..lineTo(c.dx + 11 * s, c.dy + 0)
          ..close();
        fill.color = const Color(0xFF6A1B9A);
        canvas.drawPath(cone, fill);
        canvas.drawPath(cone, ink);
        fill.color = const Color(0xFF69F0AE);
        canvas.drawCircle(c + Offset(-4 * s, -2 * s), 2.4 * s, fill);
        fill.color = const Color(0xFFE53935);
        canvas.drawCircle(c + Offset(5 * s, -3 * s), 2.1 * s, fill);

      case 'wyrmfang_lieutenant':
        // Horned ember-red drake knight helm with glowing molten eyes.
        final Path hornL = Path()
          ..moveTo(c.dx - 9 * s, c.dy - 3 * s)
          ..lineTo(c.dx - 16 * s, c.dy - 15 * s)
          ..lineTo(c.dx - 4 * s, c.dy - 10 * s)
          ..close();
        final Path hornR = Path()
          ..moveTo(c.dx + 9 * s, c.dy - 3 * s)
          ..lineTo(c.dx + 16 * s, c.dy - 15 * s)
          ..lineTo(c.dx + 4 * s, c.dy - 10 * s)
          ..close();
        fill.color = const Color(0xFF8D6E63);
        canvas.drawPath(hornL, fill);
        canvas.drawPath(hornL, ink);
        canvas.drawPath(hornR, fill);
        canvas.drawPath(hornR, ink);
        final RRect helm = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + Offset(0, 2 * s), width: 22 * s, height: 24 * s),
          Radius.circular(7 * s),
        );
        fill.color = const Color(0xFFC62828);
        canvas.drawRRect(helm, fill);
        canvas.drawRRect(helm, ink);
        fill.color = const Color(0xFF2B1B18);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + Offset(0, 1 * s), width: 15 * s, height: 6 * s),
            Radius.circular(2 * s),
          ),
          fill,
        );
        fill.color = const Color(0xFFFFCA28);
        canvas.drawCircle(c + Offset(-4 * s, 1 * s), 2.1 * s, fill);
        canvas.drawCircle(c + Offset(4 * s, 1 * s), 2.1 * s, fill);

      case 'abyssal_gatekeeper':
        // Midnight hooded sentinel with magenta visor glow & floating rune halo.
        final Paint halo = Paint()
          ..color = const Color(0x99BA68C8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * s;
        canvas.drawCircle(c, 15.5 * s, halo);
        final Path hood = Path()
          ..moveTo(c.dx, c.dy - 15 * s)
          ..lineTo(c.dx + 13 * s, c.dy + 13 * s)
          ..lineTo(c.dx - 13 * s, c.dy + 13 * s)
          ..close();
        fill.color = const Color(0xFF261C4E);
        canvas.drawPath(hood, fill);
        canvas.drawPath(hood, ink);
        fill.color = const Color(0xFF100B22);
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(0, 2 * s), width: 13 * s, height: 15 * s),
          fill,
        );
        fill.color = const Color(0xFFE040FB);
        canvas.drawCircle(c + Offset(-3.2 * s, 1 * s), 2.0 * s, fill);
        canvas.drawCircle(c + Offset(3.2 * s, 1 * s), 2.0 * s, fill);

      case 'regional_apex_sovereign':
        // Blazing royal golden crown & ivory-gold sovereign greathelm.
        final Path crown = Path()
          ..moveTo(c.dx - 12 * s, c.dy - 4 * s)
          ..lineTo(c.dx - 14 * s, c.dy - 15 * s)
          ..lineTo(c.dx - 6 * s, c.dy - 9 * s)
          ..lineTo(c.dx, c.dy - 17 * s)
          ..lineTo(c.dx + 6 * s, c.dy - 9 * s)
          ..lineTo(c.dx + 14 * s, c.dy - 15 * s)
          ..lineTo(c.dx + 12 * s, c.dy - 4 * s)
          ..close();
        fill.color = const Color(0xFFFFCA28);
        canvas.drawPath(crown, fill);
        canvas.drawPath(crown, ink);
        final RRect helm = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + Offset(0, 5 * s), width: 22 * s, height: 20 * s),
          Radius.circular(5 * s),
        );
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawRRect(helm, fill);
        canvas.drawRRect(helm, ink);
        fill.color = const Color(0xFFB71C1C);
        canvas.drawRect(
          Rect.fromCenter(center: c + Offset(0, 4 * s), width: 14 * s, height: 4.5 * s),
          fill,
        );
        fill.color = const Color(0xFFFFEE58);
        canvas.drawCircle(c + Offset(-3.8 * s, 4 * s), 1.8 * s, fill);
        canvas.drawCircle(c + Offset(3.8 * s, 4 * s), 1.8 * s, fill);

      case 'abyssal_sanctum_warden':
        // Cosmic amethyst arch-warden with tilted rune ring & twin starlight eyes.
        final Paint ring = Paint()
          ..color = const Color(0xFFEA80FC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-0.35);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 32 * s, height: 11 * s),
          ring,
        );
        canvas.restore();
        final Path body = Path()
          ..moveTo(c.dx, c.dy - 14 * s)
          ..lineTo(c.dx + 12 * s, c.dy + 1 * s)
          ..lineTo(c.dx + 7 * s, c.dy + 14 * s)
          ..lineTo(c.dx - 7 * s, c.dy + 14 * s)
          ..lineTo(c.dx - 12 * s, c.dy + 1 * s)
          ..close();
        fill.color = const Color(0xFF4A148C);
        canvas.drawPath(body, fill);
        canvas.drawPath(body, ink);
        fill.color = const Color(0xFFFF80AB);
        canvas.drawRect(
          Rect.fromCenter(center: c + Offset(0, -1 * s), width: 12 * s, height: 3.4 * s),
          fill,
        );
        fill.color = const Color(0xFFFFFFFF);
        canvas.drawCircle(c + Offset(-3.5 * s, -1 * s), 1.5 * s, fill);
        canvas.drawCircle(c + Offset(3.5 * s, -1 * s), 1.5 * s, fill);
    }
  }

  @override
  bool shouldRepaint(covariant MonsterPortraitPainter oldDelegate) =>
      oldDelegate.archetypeId != archetypeId;
}
