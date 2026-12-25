import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';

/// Live 2D side-scroller viewport anchored at the bottom of the screen while
/// a Set-Piece Dungeon expedition is in progress.
class DungeonSideScrollerView extends StatefulWidget {
  /// Creates a 2D side-scroller dungeon view.
  const DungeonSideScrollerView({
    required this.dungeon,
    required this.onSelectHero,
    required this.onOpenList,
    required this.onClose,
    this.liveSnapshotProvider,
    this.frameListenable,
    this.sprites,
    this.isDocked = false,
    super.key,
  });

  /// Latest dungeon snapshot passed by the parent drawer.
  final DungeonPortalSnapshot dungeon;

  /// Optional live snapshot lookup evaluated inside `paint()` for 60 FPS motion.
  final DungeonPortalSnapshot? Function()? liveSnapshotProvider;

  /// Optional frame pulse triggering canvas repaints without widget rebuilds.
  final Listenable? frameListenable;

  /// Preloaded sprite images keyed by relative path under `assets/sprites/`.
  final Map<String, ui.Image>? sprites;

  /// Invoked when the player taps a hero on the side-scroller stage or footer.
  final void Function(String heroId) onSelectHero;

  /// Invoked when the player taps the compact `All` dungeon list button.
  final VoidCallback onOpenList;

  /// Invoked when the player dismisses/minimizes the dungeon view.
  final VoidCallback onClose;

  /// Whether this view is auto-docked while nothing else is selected.
  final bool isDocked;

  @override
  State<DungeonSideScrollerView> createState() =>
      _DungeonSideScrollerViewState();
}

class _DungeonSideScrollerViewState extends State<DungeonSideScrollerView> {
  final _SideScrollerPaintCache _paintCache = _SideScrollerPaintCache();
  Size _viewportSize = const Size(380.0, 148.0);

  void _handleViewportTap(TapUpDetails details) {
    final DungeonPortalSnapshot snap =
        widget.liveSnapshotProvider?.call() ?? widget.dungeon;
    if (snap.party.isEmpty) {
      return;
    }
    final Offset tap = details.localPosition;
    String? bestHeroId;
    double bestDist = 28.0;
    for (final DungeonPartyMemberSnapshot member in snap.party) {
      final Offset pos = _SideScrollerGeometry.projectToViewport(
        member.posX,
        member.posY,
        _viewportSize,
        snap,
      );
      final double dist = (tap - pos).distance;
      if (dist <= bestDist) {
        bestDist = dist;
        bestHeroId = member.heroId;
      }
    }
    if (bestHeroId != null) {
      widget.onSelectHero(bestHeroId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DungeonPortalSnapshot d = widget.dungeon;
    final Color accent = Color(d.accentColorHex);
    DungeonEnemySnapshot? bossEnemy;
    for (final DungeonEnemySnapshot e in d.roomEnemies) {
      if (e.isBoss) {
        bossEnemy = e;
        break;
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xF2231C16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: 0.72),
          width: 1.5,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 14,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(d, accent),
          const SizedBox(height: 6),
          SizedBox(
            height: 148,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  _viewportSize = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: _handleViewportTap,
                      child: CustomPaint(
                        key: const ValueKey<String>(
                          'dungeon_side_scroller_canvas',
                        ),
                        size: _viewportSize,
                        painter: _DungeonSideScrollerPainter(
                          fallbackDungeon: d,
                          liveSnapshotProvider: widget.liveSnapshotProvider,
                          repaint: widget.frameListenable,
                          sprites: widget.sprites,
                          cache: _paintCache,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          _buildFooter(d, bossEnemy),
        ],
      ),
    );
  }

  Widget _buildHeader(DungeonPortalSnapshot d, Color accent) {
    final String roomTitle =
        'Room ${d.currentRoomNumber}/${d.totalRooms}'
        '${d.currentRoomName.isNotEmpty ? ' • ${d.currentRoomName}' : ''}';

    return Row(
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: accent, width: 1.2),
          ),
          child: Text(
            widget.isDocked ? '⚔' : 'D',
            style: TextStyle(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                d.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFFFF8E1),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                roomTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFFFE082),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        _RoomProgressPips(
          currentRoom: d.currentRoomNumber,
          totalRooms: d.totalRooms,
          accent: accent,
        ),
        const SizedBox(width: 6),
        _HeaderMiniButton(
          label: 'All',
          onTap: widget.onOpenList,
        ),
        const SizedBox(width: 4),
        _HeaderMiniButton(
          label: 'X',
          onTap: widget.onClose,
        ),
      ],
    );
  }

  Widget _buildFooter(
    DungeonPortalSnapshot d,
    DungeonEnemySnapshot? bossEnemy,
  ) {
    return Row(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < d.party.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 5),
                  _PartyStatusChip(
                    member: d.party[i],
                    onTap: () => widget.onSelectHero(d.party[i].heroId),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        if (bossEnemy != null)
          _EnemySummaryPill(
            label:
                'BOSS ${bossEnemy.currentHp}/${bossEnemy.maxHp}',
            fraction: bossEnemy.maxHp > 0
                ? (bossEnemy.currentHp / bossEnemy.maxHp).clamp(0.0, 1.0)
                : 0.0,
            isBoss: true,
          )
        else
          _EnemySummaryPill(
            label: d.roomEnemies.isEmpty
                ? 'Cleared'
                : '${d.roomEnemies.length} ${d.roomEnemies.length == 1 ? 'Foe' : 'Foes'}',
            fraction: d.roomEnemies.isEmpty ? 0.0 : 1.0,
            isBoss: false,
          ),
      ],
    );
  }
}

class _RoomProgressPips extends StatelessWidget {
  const _RoomProgressPips({
    required this.currentRoom,
    required this.totalRooms,
    required this.accent,
  });

  final int currentRoom;
  final int totalRooms;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final int count = math.max(1, totalRooms);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 1; i <= count; i++) ...<Widget>[
          if (i > 1)
            Container(
              width: 5,
              height: 1.5,
              color: i <= currentRoom
                  ? accent.withValues(alpha: 0.85)
                  : const Color(0xFF4E4034),
            ),
          Container(
            width: 14,
            height: 14,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < currentRoom
                  ? const Color(0xFF2E5C3E)
                  : (i == currentRoom
                      ? accent.withValues(alpha: 0.28)
                      : const Color(0xFF2B221B)),
              border: Border.all(
                color: i < currentRoom
                    ? const Color(0xFF66BB6A)
                    : (i == currentRoom ? accent : const Color(0xFF544333)),
                width: i == currentRoom ? 1.4 : 1.0,
              ),
            ),
            child: Text(
              i == count ? '♛' : '$i',
              style: TextStyle(
                color: i <= currentRoom
                    ? const Color(0xFFFFF8E1)
                    : const Color(0xFF8C7B6B),
                fontSize: i == count ? 8 : 8.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _HeaderMiniButton extends StatelessWidget {
  const _HeaderMiniButton({
    required this.label,
    required this.onTap,
  });

  final String label;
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
            color: const Color(0xFF3A3027),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0xFF6E5943)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFFFFE082),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _PartyStatusChip extends StatelessWidget {
  const _PartyStatusChip({
    required this.member,
    required this.onTap,
  });

  final DungeonPartyMemberSnapshot member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color roleColor = switch (member.role) {
      HeroRole.squire => const Color(0xFF64B5F6),
      HeroRole.apprentice => const Color(0xFFCE93D8),
      HeroRole.scout => const Color(0xFF81C784),
      HeroRole.acolyte => const Color(0xFFFFD54F),
    };
    final double hp = member.hpFraction.clamp(0.0, 1.0);
    final Color hpColor = member.isDowned
        ? const Color(0xFFEF5350)
        : (hp > 0.5
            ? const Color(0xFF66BB6A)
            : (hp > 0.25 ? const Color(0xFFFFB74D) : const Color(0xFFEF5350)));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: member.isDowned
                ? const Color(0xFF3A1F1F)
                : const Color(0xFF2D241C),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: member.isDowned
                  ? const Color(0xFFEF5350)
                  : roleColor.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: roleColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      member.name.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFFF8E1),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              if (member.isDowned)
                const Text(
                  'DOWN',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFEF9A9A),
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                  ),
                )
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 4,
                    child: Stack(
                      children: <Widget>[
                        const ColoredBox(
                          color: Color(0xFF1A1410),
                          child: SizedBox.expand(),
                        ),
                        FractionallySizedBox(
                          widthFactor: hp,
                          child: ColoredBox(
                            color: hpColor,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EnemySummaryPill extends StatelessWidget {
  const _EnemySummaryPill({
    required this.label,
    required this.fraction,
    required this.isBoss,
  });

  final String label;
  final double fraction;
  final bool isBoss;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 112),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: isBoss ? const Color(0xFF3E1F1B) : const Color(0xFF2B221B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isBoss ? const Color(0xFFFF7043) : const Color(0xFF6E5943),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isBoss ? const Color(0xFFFFCCBC) : const Color(0xFFD7CCC8),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (isBoss) ...<Widget>[
            const SizedBox(height: 2),
            SizedBox(
              width: 72,
              height: 3.5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: Stack(
                  children: <Widget>[
                    const ColoredBox(
                      color: Color(0xFF1F1210),
                      child: SizedBox.expand(),
                    ),
                    FractionallySizedBox(
                      widthFactor: fraction.clamp(0.0, 1.0),
                      child: const ColoredBox(
                        color: Color(0xFFFF7043),
                        child: SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SideScrollerGeometry {
  static double groundTop(Size size) => size.height * 0.50;
  static double groundBottom(Size size) => size.height * 0.90;

  static Offset projectToViewport(
    double posX,
    double posY,
    Size size,
    DungeonPortalSnapshot d,
  ) {
    final double cw = d.chamberWidth > 0 ? d.chamberWidth : 360.0;
    final double ch = d.chamberHeight > 0 ? d.chamberHeight : 240.0;
    const double padX = 24.0;
    final double gTop = groundTop(size);
    final double gBottom = groundBottom(size);
    final double nx = (posX / cw).clamp(0.04, 0.96);
    final double ny = (posY / ch).clamp(0.0, 1.0);
    return Offset(
      padX + nx * math.max(1.0, size.width - padX * 2),
      gTop + 10.0 + ny * math.max(1.0, gBottom - gTop - 16.0),
    );
  }
}

class _DungeonThemePalette {
  const _DungeonThemePalette({
    required this.wallTop,
    required this.wallBottom,
    required this.archFar,
    required this.pillarMid,
    required this.torchGlow,
    required this.floorTop,
    required this.floorBottom,
    required this.floorTrim,
    required this.floorSeam,
    required this.moteColor,
  });

  final Color wallTop;
  final Color wallBottom;
  final Color archFar;
  final Color pillarMid;
  final Color torchGlow;
  final Color floorTop;
  final Color floorBottom;
  final Color floorTrim;
  final Color floorSeam;
  final Color moteColor;

  static _DungeonThemePalette forDungeon(DungeonPortalSnapshot d) {
    switch (d.id) {
      case 'boar_alpha_den':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF172219),
          wallBottom: Color(0xFF263827),
          archFar: Color(0xFF1E2D1F),
          pillarMid: Color(0xFF344733),
          torchGlow: Color(0xFFFFB74D),
          floorTop: Color(0xFF473A2C),
          floorBottom: Color(0xFF2F261D),
          floorTrim: Color(0xFF5A6B47),
          floorSeam: Color(0xFF261E17),
          moteColor: Color(0xFFA5D6A7),
        );
      case 'mire_witch_sanctum':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF141D22),
          wallBottom: Color(0xFF1F3033),
          archFar: Color(0xFF182529),
          pillarMid: Color(0xFF2A3E3F),
          torchGlow: Color(0xFF69F0AE),
          floorTop: Color(0xFF2F3B36),
          floorBottom: Color(0xFF1E2723),
          floorTrim: Color(0xFF4DB6AC),
          floorSeam: Color(0xFF161D1A),
          moteColor: Color(0xFF80CBC4),
        );
      case 'wyrmfang_citadel':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF231312),
          wallBottom: Color(0xFF3A1F1A),
          archFar: Color(0xFF2C1715),
          pillarMid: Color(0xFF4A2A22),
          torchGlow: Color(0xFFFF7043),
          floorTop: Color(0xFF4A332D),
          floorBottom: Color(0xFF2E1E1A),
          floorTrim: Color(0xFFD86843),
          floorSeam: Color(0xFF211412),
          moteColor: Color(0xFFFFAB91),
        );
      case 'abyssal_gate':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF131324),
          wallBottom: Color(0xFF21203B),
          archFar: Color(0xFF191930),
          pillarMid: Color(0xFF2E2C4D),
          torchGlow: Color(0xFFB388FF),
          floorTop: Color(0xFF2D2B42),
          floorBottom: Color(0xFF1B1A2B),
          floorTrim: Color(0xFF7E57C2),
          floorSeam: Color(0xFF13121F),
          moteColor: Color(0xFFD1C4E9),
        );
      case 'regional_apex_citadel':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF231B12),
          wallBottom: Color(0xFF3B2D1B),
          archFar: Color(0xFF2E2316),
          pillarMid: Color(0xFF524028),
          torchGlow: Color(0xFFFFD54F),
          floorTop: Color(0xFF544530),
          floorBottom: Color(0xFF33291D),
          floorTrim: Color(0xFFFFCA28),
          floorSeam: Color(0xFF241C14),
          moteColor: Color(0xFFFFE082),
        );
      case 'abyssal_sanctum':
        return const _DungeonThemePalette(
          wallTop: Color(0xFF190F24),
          wallBottom: Color(0xFF2E1B42),
          archFar: Color(0xFF221433),
          pillarMid: Color(0xFF3F2659),
          torchGlow: Color(0xFFE040FB),
          floorTop: Color(0xFF362247),
          floorBottom: Color(0xFF1E1329),
          floorTrim: Color(0xFFBA68C8),
          floorSeam: Color(0xFF140C1C),
          moteColor: Color(0xFFF3E5F5),
        );
      default:
        return const _DungeonThemePalette(
          wallTop: Color(0xFF191822),
          wallBottom: Color(0xFF2B2838),
          archFar: Color(0xFF201E2B),
          pillarMid: Color(0xFF3A3548),
          torchGlow: Color(0xFFFFB74D),
          floorTop: Color(0xFF423A32),
          floorBottom: Color(0xFF29231E),
          floorTrim: Color(0xFF7D6242),
          floorSeam: Color(0xFF1D1814),
          moteColor: Color(0xFFFFE082),
        );
    }
  }
}

class _SideScrollerPaintCache {
  final Paint fill = Paint();
  final Paint stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final Paint outline = Paint()
    ..color = const Color(0xFF1B120C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final Paint shadow = Paint()..color = const Color(0x66000000);
  final Paint sprite = Paint()..filterQuality = FilterQuality.medium;
  final Paint flash = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(
      Color(0xFFFFFFFF),
      BlendMode.srcATop,
    );
  final Paint ice = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(
      Color(0x9933C4FF),
      BlendMode.srcATop,
    );
  final Paint hpBg = Paint()..color = const Color(0xCC14110E);
  final Paint hpFill = Paint();
  final Paint auraRing = Paint()
    ..color = const Color(0xBB00E5FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;
  final Paint auraDome = Paint()
    ..color = const Color(0x2200E5FF)
    ..style = PaintingStyle.fill;
}

class _StageActor {
  const _StageActor({
    required this.sortY,
    this.hero,
    this.enemy,
  });

  final double sortY;
  final DungeonPartyMemberSnapshot? hero;
  final DungeonEnemySnapshot? enemy;
}

class _DungeonSideScrollerPainter extends CustomPainter {
  _DungeonSideScrollerPainter({
    required this.fallbackDungeon,
    required this.liveSnapshotProvider,
    required this.sprites,
    required this.cache,
    super.repaint,
  });

  final DungeonPortalSnapshot fallbackDungeon;
  final DungeonPortalSnapshot? Function()? liveSnapshotProvider;
  final Map<String, ui.Image>? sprites;
  final _SideScrollerPaintCache cache;

  @override
  void paint(Canvas canvas, Size size) {
    final DungeonPortalSnapshot d =
        liveSnapshotProvider?.call() ?? fallbackDungeon;
    final _DungeonThemePalette palette = _DungeonThemePalette.forDungeon(d);
    final double gTop = _SideScrollerGeometry.groundTop(size);
    final double gBottom = _SideScrollerGeometry.groundBottom(size);

    _paintParallaxBackdrop(canvas, size, gTop, d, palette);
    _paintFloor(canvas, size, gTop, gBottom, d, palette);
    _paintDepthSortedEntities(canvas, size, d);
    _paintVfxLayer(canvas, size, d);
    _paintStageOverlays(canvas, size, d, palette);
  }

  void _paintParallaxBackdrop(
    Canvas canvas,
    Size size,
    double gTop,
    DungeonPortalSnapshot d,
    _DungeonThemePalette palette,
  ) {
    final Rect wallRect = Rect.fromLTWH(0, 0, size.width, gTop + 2);
    cache.fill.shader = ui.Gradient.linear(
      Offset.zero,
      Offset(0, gTop),
      <Color>[palette.wallTop, palette.wallBottom],
    );
    canvas.drawRect(wallRect, cache.fill);
    cache.fill.shader = null;

    // Far parallax arches (0.3x scroll speed).
    const double farSpacing = 84.0;
    final double farOffset = (d.scrollDistance * 0.30) % farSpacing;
    cache.fill.color = palette.archFar;
    for (double x = -farSpacing - farOffset;
        x < size.width + farSpacing;
        x += farSpacing) {
      final RRect arch = RRect.fromRectAndCorners(
        Rect.fromLTWH(x + 14.0, 12.0, 44.0, gTop - 12.0),
        topLeft: const Radius.circular(22.0),
        topRight: const Radius.circular(22.0),
      );
      canvas.drawRRect(arch, cache.fill);
    }

    // Mid parallax stone pillars + flickering wall torches (0.65x scroll speed).
    const double midSpacing = 112.0;
    final double midOffset = (d.scrollDistance * 0.65) % midSpacing;
    final double flicker = 0.85 + 0.15 * math.sin(d.elapsedAnimSec * 11.0);
    for (double x = -midSpacing - midOffset;
        x < size.width + midSpacing;
        x += midSpacing) {
      final double px = x + 36.0;
      cache.fill.color = palette.pillarMid;
      canvas.drawRect(Rect.fromLTWH(px - 8.0, 0.0, 16.0, gTop), cache.fill);
      cache.fill.color = palette.wallTop.withValues(alpha: 0.45);
      canvas.drawRect(Rect.fromLTWH(px + 3.0, 0.0, 5.0, gTop), cache.fill);

      // Wall sconce & torch flame.
      final double ty = gTop * 0.46;
      cache.fill.color = palette.torchGlow.withValues(alpha: 0.18 * flicker);
      canvas.drawCircle(Offset(px, ty - 2.0), 17.0 * flicker, cache.fill);
      cache.fill.color = const Color(0xFF4E342E);
      canvas.drawRect(Rect.fromLTWH(px - 2.0, ty, 4.0, 9.0), cache.fill);
      cache.fill.color = palette.torchGlow;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(px, ty - 3.0),
          width: 6.5 * flicker,
          height: 9.5 * flicker,
        ),
        cache.fill,
      );
      cache.fill.color = const Color(0xFFFFF8E1);
      canvas.drawCircle(Offset(px, ty - 1.5), 2.0, cache.fill);
    }

    // Right-side chamber exit archway (glows brighter when room is clear).
    final bool roomCleared =
        d.interRoomPauseSec > 0.0 || d.roomEnemies.isEmpty;
    final double gateX = size.width - 28.0;
    cache.fill.color = palette.pillarMid;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(gateX - 18.0, gTop - 44.0, 32.0, 44.0),
        topLeft: const Radius.circular(16.0),
        topRight: const Radius.circular(16.0),
      ),
      cache.fill,
    );
    cache.fill.color = roomCleared
        ? palette.torchGlow.withValues(alpha: 0.42)
        : const Color(0xFF0A080C);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(gateX - 12.0, gTop - 37.0, 20.0, 37.0),
        topLeft: const Radius.circular(10.0),
        topRight: const Radius.circular(10.0),
      ),
      cache.fill,
    );

    // Subtle drifting ambient dungeon motes.
    for (int i = 0; i < 6; i++) {
      final double mx =
          ((i * 73.0 - d.scrollDistance * 0.45 + d.elapsedAnimSec * 10.0) %
              size.width);
      final double my =
          12.0 + ((i * 29.0 + math.sin(d.elapsedAnimSec * 2.0 + i) * 7.0) % (gTop - 16.0));
      cache.fill.color = palette.moteColor.withValues(alpha: 0.28);
      canvas.drawCircle(Offset(mx, my), 1.6, cache.fill);
    }
  }

  void _paintFloor(
    Canvas canvas,
    Size size,
    double gTop,
    double gBottom,
    DungeonPortalSnapshot d,
    _DungeonThemePalette palette,
  ) {
    // Walkable corridor plane.
    final Rect floorRect =
        Rect.fromLTWH(0, gTop, size.width, size.height - gTop);
    cache.fill.shader = ui.Gradient.linear(
      Offset(0, gTop),
      Offset(0, size.height),
      <Color>[palette.floorTop, palette.floorBottom],
    );
    canvas.drawRect(floorRect, cache.fill);
    cache.fill.shader = null;

    // Top stone curb trim.
    cache.fill.color = palette.floorTrim.withValues(alpha: 0.72);
    canvas.drawRect(Rect.fromLTWH(0, gTop, size.width, 3.0), cache.fill);

    // Scrolling diagonal stone seams (1.0x scroll speed).
    const double tileStep = 42.0;
    final double tileOffset = d.scrollDistance % tileStep;
    cache.stroke
      ..color = palette.floorSeam.withValues(alpha: 0.65)
      ..strokeWidth = 1.3;
    for (double x = -tileStep - tileOffset;
        x < size.width + tileStep;
        x += tileStep) {
      canvas.drawLine(
        Offset(x, gTop + 3.0),
        Offset(x - 16.0, gBottom + 14.0),
        cache.stroke,
      );
    }
    final double midY = gTop + (gBottom - gTop) * 0.52;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), cache.stroke);
  }

  void _paintDepthSortedEntities(
    Canvas canvas,
    Size size,
    DungeonPortalSnapshot d,
  ) {
    final List<_StageActor> actors = <_StageActor>[
      for (final DungeonPartyMemberSnapshot m in d.party)
        _StageActor(sortY: m.posY, hero: m),
      for (final DungeonEnemySnapshot e in d.roomEnemies)
        _StageActor(sortY: e.posY, enemy: e),
    ]..sort((_StageActor a, _StageActor b) => a.sortY.compareTo(b.sortY));

    for (final _StageActor actor in actors) {
      if (actor.hero != null) {
        _paintHero(canvas, size, d, actor.hero!);
      } else if (actor.enemy != null) {
        _paintEnemy(canvas, size, d, actor.enemy!);
      }
    }
  }

  void _paintHero(
    Canvas canvas,
    Size size,
    DungeonPortalSnapshot d,
    DungeonPartyMemberSnapshot m,
  ) {
    final Offset base = _SideScrollerGeometry.projectToViewport(
      m.posX,
      m.posY,
      size,
      d,
    );

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: base + const Offset(0, 12.0), width: 22.0, height: 6.5),
      cache.shadow,
    );

    // Active defensive / buff auras.
    if (m.hasBarrierShield) {
      canvas.drawCircle(base, 19.0, cache.auraDome);
      canvas.drawCircle(base, 19.0, cache.auraRing);
    }
    if (m.hasAegisAura) {
      cache.auraRing.color = const Color(0xBB00E5FF);
      canvas.drawOval(
        Rect.fromCenter(center: base + const Offset(0, 11.0), width: 32.0, height: 12.0),
        cache.auraRing,
      );
    }
    if (m.hasSanctuaryWard) {
      cache.stroke
        ..color = const Color(0xBBFFD54F)
        ..strokeWidth = 2.0;
      canvas.drawOval(
        Rect.fromCenter(center: base, width: 28.0, height: 34.0),
        cache.stroke,
      );
    }
    if (m.hasHasteBuff) {
      cache.fill.color = const Color(0xFFFFEE58);
      for (int i = 0; i < 3; i++) {
        final double a = d.elapsedAnimSec * 6.0 + i * (math.pi * 2 / 3);
        canvas.drawCircle(
          Offset(base.dx + math.cos(a) * 12.0, base.dy + 4.0 + math.sin(a) * 4.0),
          1.8,
          cache.fill,
        );
      }
    }

    final bool isMoving =
        (m.velX * m.velX + m.velY * m.velY) > 16.0 && !m.isDowned;
    final double bounceY =
        isMoving ? math.sin(d.elapsedAnimSec * 16.0).abs() * -3.5 : 0.0;

    double lungeX = 0.0;
    double lungeY = 0.0;
    double attackTilt = 0.0;
    if (m.attackLungeRemaining > 0.0 && !m.isDowned) {
      final double t = (1.0 - m.attackLungeRemaining / 0.18).clamp(0.0, 1.0);
      final double pulse = math.sin(t * math.pi);
      if (m.role == HeroRole.squire) {
        lungeX = m.attackDirX * 9.0 * pulse;
        lungeY = m.attackDirY * 5.0 * pulse;
        attackTilt = 0.15 * pulse;
      } else {
        lungeX = -m.attackDirX * 3.5 * pulse;
        lungeY = -3.0 * pulse;
        attackTilt = -0.09 * pulse;
      }
    }

    double shakeX = 0.0;
    if (m.hitRecoilRemaining > 0.0 && !m.isDowned) {
      final double s = (m.hitRecoilRemaining / 0.14).clamp(0.0, 1.0);
      shakeX = math.sin(d.elapsedAnimSec * 65.0) * 2.8 * s;
    }

    canvas.save();
    canvas.translate(base.dx + lungeX + shakeX, base.dy + bounceY + lungeY);

    if (m.isDowned) {
      canvas.translate(0.0, 6.0);
      canvas.rotate(-0.45);
    } else {
      if (m.facingLeft) {
        canvas.scale(-1.0, 1.0);
      }
      if (attackTilt != 0.0) {
        canvas.rotate(attackTilt);
      }
    }

    final Paint activePaint =
        m.hitFlashRemaining > 0.0 ? cache.flash : cache.sprite;

    // Tier 2 / Tier 3 Evolution Cape.
    if (!m.isDowned && m.classTier >= 2) {
      cache.fill.color = m.classTier >= 3
          ? const Color(0xFFFFB300)
          : const Color(0xFF8E24AA);
      final Path cape = Path()
        ..moveTo(-7.0, -2.0)
        ..lineTo(7.0, -2.0)
        ..lineTo(10.5, 14.0)
        ..lineTo(-10.5, 14.0)
        ..close();
      canvas.drawPath(cape, cache.fill);
      canvas.drawPath(cape, cache.outline);
    }

    _drawHeroBody(canvas, m, activePaint);
    _drawHeroHeadgear(canvas, m, activePaint);
    _drawHeroWeapon(canvas, m, activePaint);

    canvas.restore();

    if (m.isDowned) {
      // Dizzy stars + surrender flag.
      for (int i = 0; i < 3; i++) {
        final double a = d.elapsedAnimSec * 5.0 + i * (math.pi * 2 / 3);
        cache.fill.color = const Color(0xFFFFEE58);
        canvas.drawCircle(
          Offset(base.dx + math.cos(a) * 9.0, base.dy - 17.0 + math.sin(a) * 3.0),
          2.0,
          cache.fill,
        );
      }
      cache.fill.color = const Color(0xFF795548);
      canvas.drawRect(
        Rect.fromLTWH(base.dx + 7.0, base.dy - 16.0, 1.8, 15.0),
        cache.fill,
      );
      cache.fill.color = const Color(0xFFFFFFFF);
      canvas.drawRect(
        Rect.fromLTWH(base.dx + 8.8, base.dy - 16.0, 9.0, 6.0),
        cache.fill,
      );
    } else {
      if (m.isStunned) {
        for (int i = 0; i < 3; i++) {
          final double a = d.elapsedAnimSec * 7.0 + i * (math.pi * 2 / 3);
          cache.fill.color = const Color(0xFFFFCA28);
          canvas.drawCircle(
            Offset(base.dx + math.cos(a) * 8.0, base.dy - 21.0 + math.sin(a) * 2.5),
            1.8,
            cache.fill,
          );
        }
      }
      _drawMiniHpBar(
        canvas,
        centerX: base.dx,
        topY: base.dy - 26.0,
        ratio: m.hpFraction,
        isEnemy: false,
      );
    }
  }

  void _drawHeroBody(
    Canvas canvas,
    DungeonPartyMemberSnapshot m,
    Paint activePaint,
  ) {
    final String key = switch (m.role) {
      HeroRole.squire => 'heroes/squire_body.png',
      HeroRole.apprentice => 'heroes/apprentice_body.png',
      HeroRole.scout => 'heroes/scout_body.png',
      HeroRole.acolyte => 'heroes/acolyte_body.png',
    };
    final ui.Image? img = sprites?[key];
    if (img != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      const Rect dst = Rect.fromLTWH(-14.0, -19.0, 28.0, 36.0);
      canvas.drawImageRect(img, src, dst, activePaint);
      return;
    }

    cache.fill.color = switch (m.role) {
      HeroRole.squire => const Color(0xFF2B6CB0),
      HeroRole.apprentice => const Color(0xFF7B42BC),
      HeroRole.scout => const Color(0xFF2E7D32),
      HeroRole.acolyte => const Color(0xFFFFF5DF),
    };
    final RRect tunic = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-8.0, -2.0, 16.0, 15.0),
      const Radius.circular(5.0),
    );
    canvas.drawRRect(tunic, cache.fill);
    canvas.drawRRect(tunic, cache.outline);
    if (m.role == HeroRole.acolyte) {
      cache.fill.color = const Color(0xFFE6A82E);
      canvas.drawRect(const Rect.fromLTWH(-2.2, -1.5, 4.4, 14.0), cache.fill);
    }
    cache.fill.color = const Color(0xFFFFDBB8);
    canvas.drawCircle(const Offset(0.0, -9.0), 8.0, cache.fill);
    canvas.drawCircle(const Offset(0.0, -9.0), 8.0, cache.outline);
  }

  void _drawHeroHeadgear(
    Canvas canvas,
    DungeonPartyMemberSnapshot m,
    Paint activePaint,
  ) {
    final String? key = switch (m.role) {
      HeroRole.squire => 'heroes/squire_headgear.png',
      HeroRole.apprentice => 'heroes/apprentice_headgear.png',
      HeroRole.scout || HeroRole.acolyte => null,
    };
    final Map<String, ui.Image>? spriteMap = sprites;
    final ui.Image? img =
        (key != null && spriteMap != null) ? spriteMap[key] : null;
    if (img != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      final Rect dst = m.role == HeroRole.squire
          ? const Rect.fromLTWH(-10.5, -24.0, 21.0, 20.0)
          : const Rect.fromLTWH(-12.0, -26.5, 24.0, 20.0);
      canvas.drawImageRect(img, src, dst, activePaint);
      return;
    }

    switch (m.role) {
      case HeroRole.squire:
        cache.fill.color = const Color(0xFFB0BEC5);
        final RRect helm = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-8.0, -18.5, 16.0, 9.5),
          const Radius.circular(4.0),
        );
        canvas.drawRRect(helm, cache.fill);
        canvas.drawRRect(helm, cache.outline);
        cache.fill.color = const Color(0xFF1E88E5);
        canvas.drawOval(const Rect.fromLTWH(-3.0, -24.0, 7.0, 6.0), cache.fill);
      case HeroRole.apprentice:
        final Path hat = Path()
          ..moveTo(-11.0, -13.0)
          ..lineTo(0.0, -27.0)
          ..lineTo(11.0, -13.0)
          ..close();
        cache.fill.color = const Color(0xFF5E35B1);
        canvas.drawPath(hat, cache.fill);
        canvas.drawPath(hat, cache.outline);
        cache.fill.color = const Color(0xFFFFD54F);
        canvas.drawRect(const Rect.fromLTWH(-8.0, -15.5, 16.0, 2.5), cache.fill);
      case HeroRole.scout:
        if (sprites?['heroes/scout_body.png'] != null) {
          return;
        }
        final Path hood = Path()
          ..moveTo(-9.5, -11.5)
          ..quadraticBezierTo(0.0, -22.5, 9.0, -12.0)
          ..close();
        cache.fill.color = const Color(0xFF2E7D32);
        canvas.drawPath(hood, cache.fill);
        canvas.drawPath(hood, cache.outline);
      case HeroRole.acolyte:
        if (sprites?['heroes/acolyte_body.png'] != null) {
          return;
        }
        cache.fill.color = const Color(0xFFFFCA28);
        canvas.drawRect(const Rect.fromLTWH(-6.5, -14.5, 13.0, 2.2), cache.fill);
    }
  }

  void _drawHeroWeapon(
    Canvas canvas,
    DungeonPartyMemberSnapshot m,
    Paint activePaint,
  ) {
    final bool isSwinging = m.attackSwingRemaining > 0.0;
    final double swingProgress = isSwinging
        ? (1.0 - m.attackSwingRemaining / 0.18).clamp(0.0, 1.0)
        : 0.0;
    final double angleRad = isSwinging
        ? (m.role == HeroRole.squire
            ? (0.96 - 2.27 * swingProgress)
            : (0.15 - 0.55 * math.sin(swingProgress * math.pi)))
        : 0.15;

    canvas.save();
    canvas.translate(8.5, isSwinging && m.role != HeroRole.squire ? 0.0 : 3.0);
    canvas.rotate(angleRad);

    final String? key = switch (m.role) {
      HeroRole.squire => 'heroes/wpn_sword.png',
      HeroRole.apprentice => 'heroes/wpn_staff.png',
      HeroRole.scout || HeroRole.acolyte => null,
    };
    final Map<String, ui.Image>? spriteMap = sprites;
    final ui.Image? img =
        (key != null && spriteMap != null) ? spriteMap[key] : null;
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
        const Rect.fromLTWH(-4.5, -18.5, 14.0, 21.0),
        activePaint,
      );
    } else if (m.role == HeroRole.squire) {
      cache.fill.color = m.hasEquippedWeapon
          ? const Color(0xFFCFD8DC)
          : const Color(0xFFBCAAA4);
      canvas.drawRect(const Rect.fromLTWH(-2.0, -15.0, 4.0, 14.0), cache.fill);
      canvas.drawRect(const Rect.fromLTWH(-2.0, -15.0, 4.0, 14.0), cache.outline);
      cache.fill.color = const Color(0xFFFFCA28);
      canvas.drawRect(const Rect.fromLTWH(-4.5, -3.0, 9.0, 2.4), cache.fill);
    } else if (m.role == HeroRole.scout) {
      cache.stroke
        ..color = const Color(0xFF8D6E63)
        ..strokeWidth = 2.4;
      canvas.drawArc(
        const Rect.fromLTWH(-4.5, -14.0, 9.5, 20.0),
        -math.pi / 2.2,
        math.pi * 0.9,
        false,
        cache.stroke,
      );
      cache.stroke
        ..color = const Color(0xFFFFF8E1)
        ..strokeWidth = 1.0;
      canvas.drawLine(
        const Offset(-0.5, -12.0),
        const Offset(-0.5, 4.5),
        cache.stroke,
      );
    } else if (m.role == HeroRole.acolyte) {
      cache.fill.color = const Color(0xFF8D6E63);
      canvas.drawRect(const Rect.fromLTWH(-1.5, -14.0, 3.0, 15.0), cache.fill);
      cache.fill.color = const Color(0xFFFFCA28);
      canvas.drawCircle(const Offset(0.0, -16.0), 3.8, cache.fill);
      canvas.drawCircle(const Offset(0.0, -16.0), 3.8, cache.outline);
    } else {
      cache.fill.color = const Color(0xFF8D6E63);
      canvas.drawRect(const Rect.fromLTWH(-1.5, -15.0, 3.0, 17.0), cache.fill);
      cache.fill.color = const Color(0xFF26C6DA);
      canvas.drawCircle(const Offset(0.0, -17.0), 3.5, cache.fill);
      canvas.drawCircle(const Offset(0.0, -17.0), 3.5, cache.outline);
    }

    canvas.restore();
  }

  void _paintEnemy(
    Canvas canvas,
    Size size,
    DungeonPortalSnapshot d,
    DungeonEnemySnapshot e,
  ) {
    final Offset base = _SideScrollerGeometry.projectToViewport(
      e.posX,
      e.posY,
      size,
      d,
    );
    final double vScale = e.isBoss
        ? e.visualScale.clamp(1.25, 1.85)
        : e.visualScale.clamp(0.85, 1.35);

    canvas.drawOval(
      Rect.fromCenter(
        center: base + Offset(0, 11.0 * vScale),
        width: 22.0 * vScale,
        height: 6.5 * vScale,
      ),
      cache.shadow,
    );

    if (e.hasThorns) {
      cache.stroke
        ..color = const Color(0xFF66BB6A)
        ..strokeWidth = 2.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: base + Offset(0, 9.0 * vScale),
          width: 28.0 * vScale,
          height: 11.0 * vScale,
        ),
        cache.stroke,
      );
    }

    if (e.hasEnraged) {
      cache.stroke
        ..color = const Color(0xCCFF3D00)
        ..strokeWidth = 2.2;
      canvas.drawCircle(base, 17.0 * vScale, cache.stroke);
    }

    if (e.isMarked) {
      cache.stroke
        ..color = const Color(0xFFE53935)
        ..strokeWidth = 1.8;
      canvas.drawCircle(base, 15.0 * vScale, cache.stroke);
    }

    final double wobbleSpeed = e.isSlowed ? 2.5 : 6.0;
    final double wobble = math.sin(d.elapsedAnimSec * wobbleSpeed);
    double scaleX = 1.0 + (e.archetypeId == 'forest_slime' ? wobble * 0.07 : 0.0);
    double scaleY = 1.0 - (e.archetypeId == 'forest_slime' ? wobble * 0.07 : 0.0);
    final double bobY = e.archetypeId == 'forest_slime' ? 0.0 : -wobble.abs() * 1.8;

    double lungeX = 0.0;
    double lungeY = 0.0;
    if (e.attackLungeRemaining > 0.0) {
      final double t = (1.0 - e.attackLungeRemaining / 0.20).clamp(0.0, 1.0);
      final double pulse = math.sin(t * math.pi);
      lungeX = e.attackDirX * 10.0 * pulse;
      lungeY = e.attackDirY * 6.0 * pulse;
      scaleX += 0.10 * pulse;
      scaleY -= 0.07 * pulse;
    }

    double shakeX = 0.0;
    if (e.hitRecoilRemaining > 0.0) {
      final double s = (e.hitRecoilRemaining / 0.14).clamp(0.0, 1.0);
      shakeX = math.sin(d.elapsedAnimSec * 65.0) * 3.0 * s;
      scaleX += 0.08 * s;
      scaleY -= 0.08 * s;
    }

    final Paint activePaint = e.hitFlashRemaining > 0.0
        ? cache.flash
        : (e.isSlowed ? cache.ice : cache.sprite);

    canvas.save();
    canvas.translate(base.dx + lungeX + shakeX, base.dy + bobY + lungeY);
    if (!e.facingLeft) {
      canvas.scale(-1.0, 1.0);
    }
    canvas.scale(scaleX * vScale, scaleY * vScale);

    final ui.Image? sprite = sprites?['monsters/${e.archetypeId}.png'];
    if (sprite != null) {
      final Rect src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final double drawSize = switch (e.archetypeId) {
        'forest_boar_alpha' ||
        'mire_witch_matron' ||
        'wyrmfang_lieutenant' ||
        'abyssal_gatekeeper' ||
        'regional_apex_sovereign' ||
        'abyssal_sanctum_warden' =>
          38.0,
        'deep_swamp_hydra' || 'glacial_wyrm' => 36.0,
        'timber_wolf' ||
        'moss_golem' ||
        'mire_lurker_shaman' ||
        'briar_dreadknight' =>
          32.0,
        _ => 28.0,
      };
      canvas.drawImageRect(
        sprite,
        src,
        Rect.fromCenter(center: Offset.zero, width: drawSize, height: drawSize),
        activePaint,
      );
    } else {
      _paintEnemyProcedural(canvas, e);
    }

    canvas.restore();

    if (e.isBoss) {
      final double crownY = base.dy - 19.0 * vScale;
      final Path crown = Path()
        ..moveTo(base.dx - 6.0, crownY)
        ..lineTo(base.dx - 3.5, crownY - 6.0)
        ..lineTo(base.dx, crownY - 2.0)
        ..lineTo(base.dx + 3.5, crownY - 6.0)
        ..lineTo(base.dx + 6.0, crownY)
        ..close();
      cache.fill.color = const Color(0xFFFFCA28);
      canvas.drawPath(crown, cache.fill);
      canvas.drawPath(crown, cache.outline);
    }

    final double ratio = e.maxHp > 0 ? (e.currentHp / e.maxHp).clamp(0.0, 1.0) : 0.0;
    _drawMiniHpBar(
      canvas,
      centerX: base.dx,
      topY: base.dy - 18.0 * vScale - (e.isBoss ? 8.0 : 0.0),
      ratio: ratio,
      isEnemy: true,
      width: e.isBoss ? 36.0 : 24.0,
    );
  }

  void _paintEnemyProcedural(Canvas canvas, DungeonEnemySnapshot e) {
    if (e.hitFlashRemaining > 0.0) {
      cache.fill.color = const Color(0xFFFFFFFF);
      canvas.drawCircle(Offset.zero, 12.0, cache.fill);
      cache.fill.color = const Color(0xFFFFFFFF);
      canvas.drawCircle(Offset.zero, 12.0, cache.outline);
      return;
    }

    switch (e.archetypeId) {
      case 'forest_boar_alpha':
        cache.fill.color = const Color(0xFF5D4037);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 28.0, height: 20.0),
          cache.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 28.0, height: 20.0),
          cache.outline,
        );
        // Ivory tusks facing left.
        cache.fill.color = const Color(0xFFFFF8E1);
        final Path tusk = Path()
          ..moveTo(-11.0, 2.0)
          ..lineTo(-18.0, -3.0)
          ..lineTo(-12.0, -2.0)
          ..close();
        canvas.drawPath(tusk, cache.fill);
        cache.fill.color = const Color(0xFFFF5252);
        canvas.drawCircle(const Offset(-8.0, -3.0), 1.8, cache.fill);
      case 'mire_witch_matron':
        cache.fill.color = const Color(0xFF2E7D32);
        final Path cloak = Path()
          ..moveTo(0.0, -10.0)
          ..lineTo(-10.0, 12.0)
          ..lineTo(10.0, 12.0)
          ..close();
        canvas.drawPath(cloak, cache.fill);
        canvas.drawPath(cloak, cache.outline);
        cache.fill.color = const Color(0xFFA5D6A7);
        canvas.drawCircle(const Offset(0.0, -9.0), 6.0, cache.fill);
        final Path hat = Path()
          ..moveTo(-10.0, -12.0)
          ..lineTo(0.0, -25.0)
          ..lineTo(10.0, -12.0)
          ..close();
        cache.fill.color = const Color(0xFF4A148C);
        canvas.drawPath(hat, cache.fill);
        canvas.drawPath(hat, cache.outline);
      case 'wyrmfang_lieutenant':
        cache.fill.color = const Color(0xFFD84315);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 22.0, height: 24.0),
            const Radius.circular(6.0),
          ),
          cache.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 22.0, height: 24.0),
            const Radius.circular(6.0),
          ),
          cache.outline,
        );
        cache.fill.color = const Color(0xFFFFCA28);
        canvas.drawCircle(const Offset(-4.0, -5.0), 2.0, cache.fill);
        canvas.drawCircle(const Offset(4.0, -5.0), 2.0, cache.fill);
      case 'abyssal_gatekeeper':
      case 'abyssal_sanctum_warden':
        cache.fill.color = e.archetypeId == 'abyssal_sanctum_warden'
            ? const Color(0xFF6A1B9A)
            : const Color(0xFF311B92);
        final Path shroud = Path()
          ..moveTo(0.0, -15.0)
          ..lineTo(-13.0, 12.0)
          ..lineTo(13.0, 12.0)
          ..close();
        canvas.drawPath(shroud, cache.fill);
        canvas.drawPath(shroud, cache.outline);
        cache.fill.color = const Color(0xFFE040FB);
        canvas.drawCircle(const Offset(-3.5, -5.0), 2.0, cache.fill);
        canvas.drawCircle(const Offset(3.5, -5.0), 2.0, cache.fill);
      case 'regional_apex_sovereign':
        cache.fill.color = const Color(0xFFFFB300);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 26.0, height: 26.0),
            const Radius.circular(7.0),
          ),
          cache.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 26.0, height: 26.0),
            const Radius.circular(7.0),
          ),
          cache.outline,
        );
        cache.fill.color = const Color(0xFFD50000);
        canvas.drawCircle(const Offset(0.0, 0.0), 4.0, cache.fill);
      case 'moss_golem':
        cache.fill.color = const Color(0xFF78909C);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 24.0, height: 22.0),
            const Radius.circular(6.0),
          ),
          cache.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 24.0, height: 22.0),
            const Radius.circular(6.0),
          ),
          cache.outline,
        );
        cache.fill.color = const Color(0xFF66BB6A);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, -8.0), width: 17, height: 6),
          cache.fill,
        );
      case 'mire_lurker_shaman':
        cache.fill.color = const Color(0xFF26A69A);
        canvas.drawCircle(Offset.zero, 11.0, cache.fill);
        canvas.drawCircle(Offset.zero, 11.0, cache.outline);
        cache.fill.color = const Color(0xFFFFD54F);
        canvas.drawCircle(const Offset(-8.0, -8.0), 3.2, cache.fill);
      case 'deep_swamp_hydra':
        cache.fill.color = const Color(0xFF1B5E20);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 4.0), width: 24.0, height: 14.0),
          cache.fill,
        );
        for (final double hx in <double>[-8.0, 0.0, 8.0]) {
          canvas.drawCircle(Offset(hx, -6.0), 5.0, cache.fill);
          canvas.drawCircle(Offset(hx, -6.0), 5.0, cache.outline);
        }
      case 'briar_dreadknight':
        cache.fill.color = const Color(0xFF4A148C);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 19.0, height: 22.0),
            const Radius.circular(5.0),
          ),
          cache.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 19.0, height: 22.0),
            const Radius.circular(5.0),
          ),
          cache.outline,
        );
      case 'glacial_wyrm':
        cache.fill.color = const Color(0xFF29B6F6);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 26.0, height: 18.0),
          cache.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 26.0, height: 18.0),
          cache.outline,
        );
      default:
        cache.fill.color = e.isSlowed
            ? const Color(0xFF4FC3F7)
            : switch (e.archetypeId) {
                'forest_slime' => const Color(0xFF4CAF50),
                'thorn_goblin' => const Color(0xFF7CB342),
                _ => const Color(0xFF90A4AE),
              };
        canvas.drawCircle(Offset.zero, 11.0, cache.fill);
        canvas.drawCircle(Offset.zero, 11.0, cache.outline);
    }
  }

  void _drawMiniHpBar(
    Canvas canvas, {
    required double centerX,
    required double topY,
    required double ratio,
    required bool isEnemy,
    double width = 24.0,
  }) {
    const double height = 3.5;
    final double left = centerX - width / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, topY, width, height),
        const Radius.circular(1.8),
      ),
      cache.hpBg,
    );
    final double clamped = ratio.clamp(0.0, 1.0);
    cache.hpFill.color = isEnemy
        ? const Color(0xFFEF5350)
        : (clamped > 0.5
            ? const Color(0xFF66BB6A)
            : (clamped > 0.25
                ? const Color(0xFFFFB74D)
                : const Color(0xFFEF5350)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, topY, width * clamped, height),
        const Radius.circular(1.8),
      ),
      cache.hpFill,
    );
  }

  void _paintVfxLayer(
    Canvas canvas,
    Size size,
    DungeonPortalSnapshot d,
  ) {
    for (final DungeonVfxSnapshot fx in d.activeEffects) {
      final Offset start = _SideScrollerGeometry.projectToViewport(
        fx.startX,
        fx.startY,
        size,
        d,
      );
      final Offset end = _SideScrollerGeometry.projectToViewport(
        fx.endX,
        fx.endY,
        size,
        d,
      );
      final double t = fx.progress.clamp(0.0, 1.0);
      final double alpha = (1.0 - t).clamp(0.0, 1.0);
      final Color col = Color(fx.colorHex);

      switch (fx.kind) {
        case DungeonVfxKind.slashArc:
          final Offset mid = Offset.lerp(start, end, 0.72)!;
          final double angle = (end - start).direction;
          cache.stroke
            ..color = col.withValues(alpha: alpha)
            ..strokeWidth = 2.6;
          canvas.drawArc(
            Rect.fromCenter(center: mid, width: 26.0, height: 26.0),
            angle - 0.85,
            1.7,
            false,
            cache.stroke,
          );
        case DungeonVfxKind.arrow:
        case DungeonVfxKind.arcaneBolt:
        case DungeonVfxKind.holySmite:
          final Offset head = Offset.lerp(start, end, t)!;
          final Offset tail =
              Offset.lerp(start, end, math.max(0.0, t - 0.25))!;
          cache.stroke
            ..color = col.withValues(alpha: alpha)
            ..strokeWidth = fx.kind == DungeonVfxKind.arrow ? 2.0 : 3.0;
          canvas.drawLine(tail, head, cache.stroke);
          cache.fill.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
          canvas.drawCircle(head, 2.5, cache.fill);
        case DungeonVfxKind.fireball:
          if (t < 0.55) {
            final Offset orb = Offset.lerp(start, end, t / 0.55)!;
            cache.fill.color = col;
            canvas.drawCircle(orb, 5.5, cache.fill);
            cache.fill.color = const Color(0xFFFFEE58);
            canvas.drawCircle(orb, 2.8, cache.fill);
          } else {
            final double bt = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
            cache.fill.color = col.withValues(alpha: (1.0 - bt) * 0.45);
            canvas.drawCircle(end, 10.0 + 22.0 * bt, cache.fill);
            cache.stroke
              ..color = const Color(0xFFFFCC80).withValues(alpha: 1.0 - bt)
              ..strokeWidth = 2.2;
            canvas.drawCircle(end, 10.0 + 22.0 * bt, cache.stroke);
          }
        case DungeonVfxKind.frostNova:
          cache.fill.color = col.withValues(alpha: alpha * 0.28);
          canvas.drawCircle(end, 12.0 + 28.0 * t, cache.fill);
          cache.stroke
            ..color = const Color(0xFFB3E5FC).withValues(alpha: alpha)
            ..strokeWidth = 2.0;
          canvas.drawCircle(end, 12.0 + 28.0 * t, cache.stroke);
        case DungeonVfxKind.healBurst:
          cache.fill.color = col.withValues(alpha: alpha * 0.30);
          canvas.drawCircle(end, 10.0 + 10.0 * t, cache.fill);
          if (fx.text.isNotEmpty) {
            _drawFloatingLabel(
              canvas,
              text: fx.text,
              pos: end + Offset(0, -14.0 - 16.0 * t),
              color: col.withValues(alpha: alpha),
              fontSize: 10.5,
            );
          }
        case DungeonVfxKind.aegisRing:
          cache.stroke
            ..color = col.withValues(alpha: alpha)
            ..strokeWidth = 2.0;
          canvas.drawCircle(start, 10.0 + 12.0 * t, cache.stroke);
        case DungeonVfxKind.bossSkill:
          cache.fill.color = col.withValues(alpha: alpha * 0.16);
          canvas.drawRect(
            Rect.fromLTWH(0, 0, size.width, size.height),
            cache.fill,
          );
          if (fx.text.isNotEmpty) {
            _drawFloatingLabel(
              canvas,
              text: fx.text,
              pos: Offset(size.width * 0.5, 22.0 - 4.0 * t),
              color: col.withValues(alpha: alpha),
              fontSize: 11.5,
            );
          }
        case DungeonVfxKind.damageEnemy:
        case DungeonVfxKind.critEnemy:
        case DungeonVfxKind.damageHero:
          if (fx.text.isNotEmpty) {
            _drawFloatingLabel(
              canvas,
              text: fx.text,
              pos: start + Offset(0, -14.0 - 18.0 * t),
              color: col.withValues(alpha: alpha),
              fontSize: fx.kind == DungeonVfxKind.critEnemy ? 12.5 : 10.0,
            );
          }
        case DungeonVfxKind.statusBanner:
          if (fx.text.isNotEmpty) {
            _drawFloatingLabel(
              canvas,
              text: fx.text,
              pos: Offset(start.dx, math.max(18.0, start.dy - 22.0 - 12.0 * t)),
              color: col.withValues(alpha: alpha),
              fontSize: 11.0,
            );
          }
      }
    }
  }

  void _drawFloatingLabel(
    Canvas canvas, {
    required String text,
    required Offset pos,
    required Color color,
    required double fontSize,
  }) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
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
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  void _paintStageOverlays(
    Canvas canvas,
    Size size,
    DungeonPortalSnapshot d,
    _DungeonThemePalette palette,
  ) {
    if (d.interRoomPauseSec > 0.0) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: 'ROOM ${d.currentRoomNumber} CLEARED  →  ADVANCING',
          style: const TextStyle(
            color: Color(0xFFFFF8E1),
            fontSize: 10.0,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double boxW = math.min(size.width - 20.0, tp.width + 18.0);
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, 18.0),
          width: boxW,
          height: 20.0,
        ),
        const Radius.circular(10.0),
      );
      cache.fill.color = const Color(0xCC1B140E);
      canvas.drawRRect(pill, cache.fill);
      cache.stroke
        ..color = palette.torchGlow.withValues(alpha: 0.85)
        ..strokeWidth = 1.2;
      canvas.drawRRect(pill, cache.stroke);
      tp.paint(
        canvas,
        Offset(size.width * 0.5 - tp.width / 2, 18.0 - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DungeonSideScrollerPainter oldDelegate) =>
      oldDelegate.fallbackDungeon != fallbackDungeon ||
      oldDelegate.sprites != sprites;
}
