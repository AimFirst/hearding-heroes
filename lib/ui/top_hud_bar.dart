import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';

/// Fixed top HUD bar displaying Town Charter rank, Treasury gold, Boss Shards,
/// active/resting hero counts, speed controls (`II`, `1x`, `2x`), and quick
/// Build / Rearrange / Offline catch-up controls.
class TopHudBar extends StatelessWidget {
  /// Creates the top HUD bar.
  const TopHudBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Consumer<TownViewModel>(
        builder: (BuildContext context, TownViewModel vm, Widget? child) {
          final OfflineCatchUpReport? report = vm.pendingOfflineReport;
          return SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xEE211B16),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: const Color(0xFF7D6242), width: 1.5),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final Widget currencyStrip = SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _CharterBadge(
                              starRank: vm.charterStarRank,
                              canPromote: vm.canPromoteCharter,
                              onTap: vm.openCharterSheet,
                            ),
                            const SizedBox(width: 5),
                            _GoldPill(gold: vm.treasuryGold),
                            const SizedBox(width: 4),
                            _ShardPill(shards: vm.bossShards),
                            const SizedBox(width: 4),
                            _CrownSealPill(
                              seals: vm.crownSeals,
                              onTap: vm.openSkillTree,
                            ),
                          ],
                        ),
                      );

                      if (constraints.maxWidth < 360.0) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            currencyStrip,
                            const SizedBox(height: 5),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _HeroesPill(
                                    activeCount: vm.activeHeroCount,
                                    restingCount: vm.restingHeroCount,
                                    popCap: vm.populationCap,
                                    textAlign: TextAlign.left,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _SpeedControls(
                                  timeScale: vm.timeScale,
                                  onSelect: vm.setTimeScale,
                                ),
                                const SizedBox(width: 4),
                                _HomeRecenterButton(
                                  onTap: vm.requestCameraRecenter,
                                ),
                              ],
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: <Widget>[
                          Flexible(
                            fit: FlexFit.loose,
                            child: currencyStrip,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: _HeroesPill(
                              activeCount: vm.activeHeroCount,
                              restingCount: vm.restingHeroCount,
                              popCap: vm.populationCap,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _SpeedControls(
                            timeScale: vm.timeScale,
                            onSelect: vm.setTimeScale,
                          ),
                          const SizedBox(width: 4),
                          _HomeRecenterButton(
                            onTap: vm.requestCameraRecenter,
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _ToolbarChip(
                          label: vm.canPromoteCharter ? 'Charter ★' : 'Charter',
                          active: vm.selectionType == SelectionType.charter,
                          enabled: true,
                          highlightReady: vm.canPromoteCharter,
                          onTap: vm.openCharterSheet,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: vm.hasActiveDungeon ? 'Dungeons!' : 'Dungeons',
                          active: vm.selectionType == SelectionType.dungeonList ||
                              vm.selectionType == SelectionType.dungeon,
                          enabled: true,
                          highlightReady: vm.hasActiveDungeon,
                          onTap: vm.openDungeonList,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: 'Build',
                          active: vm.selectionType == SelectionType.buildCatalog ||
                              vm.pendingBuildBlueprintId != null,
                          enabled: true,
                          onTap: vm.openBuildCatalog,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: vm.canRearrangeLayout
                              ? (vm.isRearrangeMode ? 'Done Moving' : 'Rearrange')
                              : 'Rearrange (2★)',
                          active: vm.isRearrangeMode,
                          enabled: vm.canRearrangeLayout,
                          onTap: vm.toggleRearrangeMode,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: vm.isBgmMuted ? '♪ Off' : '♪ On',
                          active: !vm.isBgmMuted,
                          enabled: true,
                          onTap: vm.toggleBgmMute,
                        ),
                        const SizedBox(width: 5),
                        _ToolbarChip(
                          label: vm.isSfxMuted ? 'SFX Off' : 'SFX On',
                          active: !vm.isSfxMuted,
                          enabled: true,
                          onTap: vm.toggleSfxMute,
                        ),
                        const SizedBox(width: 6),
                        if (vm.totalPassiveGoldPerMin > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xDD1F2A1E),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF81C784)),
                            ),
                            child: Text(
                              '+${vm.totalPassiveGoldPerMin}g/m',
                              style: const TextStyle(
                                color: Color(0xFFA5D6A7),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        if (vm.wellRestedRemainingSec > 0) ...<Widget>[
                          const SizedBox(width: 6),
                          _WellRestedBadge(
                            seconds: vm.wellRestedRemainingSec,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xDD25202A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Color(vm.currentBiome.ambientAccentHex)
                                  .withValues(alpha: 0.75),
                            ),
                          ),
                          child: Text(
                            'FR ${vm.frontierRank} • ${vm.currentBiome.displayName}',
                            style: const TextStyle(
                              color: Color(0xFFFFF8E1),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: 'Skill Tree',
                          active: vm.isSkillTreeOpen,
                          enabled: true,
                          highlightReady: vm.hasAffordableSkillNode,
                          onTap: vm.openSkillTree,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarChip(
                          label: vm.canFoundNewCharter ? 'Prestige ★' : 'Prestige',
                          active: vm.selectionType == SelectionType.prestige,
                          enabled: true,
                          highlightReady: vm.canFoundNewCharter,
                          onTap: vm.openPrestigeSheet,
                        ),
                      ],
                    ),
                  ),
                ),
                if (report != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: _OfflineReportBanner(
                      report: report,
                      onDismiss: vm.dismissOfflineReport,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CharterBadge extends StatelessWidget {
  const _CharterBadge({
    required this.starRank,
    required this.canPromote,
    required this.onTap,
  });

  final int starRank;
  final bool canPromote;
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
            color: canPromote
                ? const Color(0xFF4F3B12)
                : const Color(0xFF33271D),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: canPromote
                  ? const Color(0xFFFFEA70)
                  : const Color(0xFF9C7B4C),
              width: canPromote ? 1.6 : 1.0,
            ),
          ),
          child: Text(
            '$starRank★',
            style: const TextStyle(
              color: Color(0xFFFFE082),
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShardPill extends StatelessWidget {
  const _ShardPill({required this.shards});

  final int shards;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2B2133),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF9575CD)),
      ),
      child: Text(
        '$shards◆',
        style: const TextStyle(
          color: Color(0xFFE1BEE7),
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
        ),
      ),
    );
  }
}

class _CrownSealPill extends StatelessWidget {
  const _CrownSealPill({
    required this.seals,
    required this.onTap,
  });

  final int seals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF2E2138),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFCE93D8)),
          ),
          child: Text(
            '$seals♛',
            style: const TextStyle(
              color: Color(0xFFF3E5F5),
              fontWeight: FontWeight.w900,
              fontSize: 11.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarChip extends StatelessWidget {
  const _ToolbarChip({
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
    this.highlightReady = false,
  });

  final String label;
  final bool active;
  final bool enabled;
  final bool highlightReady;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 4),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFFD99335)
                : (highlightReady
                    ? const Color(0xEE4A3712)
                    : (enabled
                        ? const Color(0xDD282019)
                        : const Color(0xAA211B16))),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active || highlightReady
                  ? const Color(0xFFFFE082)
                  : (enabled
                      ? const Color(0xFF7D6242)
                      : const Color(0xFF473C32)),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? const Color(0xFF1E1710)
                  : (enabled
                      ? const Color(0xFFFFF8E1)
                      : const Color(0xFF8C7B6B)),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _WellRestedBadge extends StatelessWidget {
  const _WellRestedBadge({required this.seconds});

  final double seconds;

  @override
  Widget build(BuildContext context) {
    final int mins = (seconds / 60.0).floor();
    final int secs = (seconds % 60.0).floor();
    final String secStr = secs.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xEE1B3B2B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF69F0AE)),
      ),
      child: Text(
        'Well-Rested +25% ($mins:$secStr)',
        style: const TextStyle(
          color: Color(0xFFB9F6CA),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _OfflineReportBanner extends StatelessWidget {
  const _OfflineReportBanner({
    required this.report,
    required this.onDismiss,
  });

  final OfflineCatchUpReport report;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final int mins = (report.cappedSeconds / 60.0).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xF0251E18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD54F), width: 1.4),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Welcome Back, Mayor!',
                  style: TextStyle(
                    color: Color(0xFFFFE082),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${mins}m away • +${report.housingTributeGold}g housing tribute'
                  '${report.wellRestedActivated ? ' • Well-Rested +25% XP/Gold!' : ''}',
                  style: const TextStyle(
                    color: Color(0xFFF5EFE6),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onDismiss,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF3E3125),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: Color(0xFFFFE082),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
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
    required this.popCap,
    this.textAlign = TextAlign.center,
  });

  final int activeCount;
  final int restingCount;
  final int popCap;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$activeCount/$popCap • $restingCount Rest',
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: const TextStyle(
        color: Color(0xFFF5EFE6),
        fontSize: 11,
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
