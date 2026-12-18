import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/town_view_model.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Thumb-friendly bottom navigation dock exposing the 5 primary town menus
/// (`Build`, `Dungeons`, `Charter`, `Skills`, `Prestige`) with large mobile
/// hit targets and glowing readiness indicator dots.
///
/// Automatically hides whenever a contextual drawer, placement bar, or docked
/// dungeon side-scroller occupies the bottom of the viewport.
class BottomActionDock extends StatelessWidget {
  /// Creates the bottom action dock.
  const BottomActionDock({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        final bool hidden = vm.selectionType != SelectionType.none ||
            vm.isRearrangeMode ||
            vm.pendingBuildBlueprintId != null ||
            (vm.shouldShowDockedDungeonScroller &&
                vm.activeInProgressDungeon != null);
        if (hidden) {
          return const SizedBox.shrink();
        }

        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xF52A211A),
                  Color(0xF51A140F),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.brassBorder, width: 1.5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 12,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _DockButton(
                    emblem: HudEmblem.build,
                    label: 'Build',
                    accentColor: const Color(0xFF81C784),
                    showDot: vm.hasAffordableBuild,
                    dotColor: const Color(0xFF69F0AE),
                    onTap: vm.openBuildCatalog,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _DockButton(
                    emblem: HudEmblem.dungeons,
                    label: 'Dungeons',
                    accentColor: const Color(0xFFFFB74D),
                    showDot: vm.hasActiveDungeon,
                    dotColor: const Color(0xFFFFD54F),
                    onTap: vm.openDungeonList,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _DockButton(
                    emblem: HudEmblem.charter,
                    label: 'Charter',
                    badgeText: '${vm.charterStarRank}★',
                    accentColor: const Color(0xFFFFD54F),
                    showDot: vm.canPromoteCharter,
                    dotColor: const Color(0xFFFFEA00),
                    highlight: vm.canPromoteCharter,
                    onTap: vm.openCharterSheet,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _DockButton(
                    emblem: HudEmblem.skills,
                    label: 'Skills',
                    accentColor: const Color(0xFF64B5F6),
                    showDot: vm.hasAffordableSkillNode,
                    dotColor: const Color(0xFF40C4FF),
                    onTap: vm.openSkillTree,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _DockButton(
                    emblem: HudEmblem.prestige,
                    label: 'Prestige',
                    accentColor: AppColors.amethyst,
                    showDot: vm.canFoundNewCharter,
                    dotColor: const Color(0xFFFFEA00),
                    highlight: vm.canFoundNewCharter,
                    onTap: vm.openPrestigeSheet,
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

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.emblem,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.badgeText,
    this.showDot = false,
    this.dotColor = AppColors.goldHighlight,
    this.highlight = false,
  });

  final HudEmblem emblem;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final String? badgeText;
  final bool showDot;
  final Color dotColor;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: highlight
                  ? <Color>[
                      const Color(0xFF5E4518),
                      const Color(0xFF3E2C0E),
                    ]
                  : <Color>[
                      const Color(0xFF3B2F25),
                      const Color(0xFF281F18),
                    ],
            ),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: highlight
                  ? AppColors.goldHighlight
                  : AppColors.brassBorder.withValues(alpha: 0.7),
              width: highlight ? 1.5 : 1.1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 21,
                      height: 21,
                      child: CustomPaint(
                        painter: HudIconPainter(
                          emblem: emblem,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          color: highlight
                              ? AppColors.goldHighlight
                              : AppColors.textPrimary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeText != null)
                Positioned(
                  left: 1,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 0.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE617120E),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.7),
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 7.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              if (showDot)
                Positioned(
                  right: 1,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF1A140F),
                        width: 1.0,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: dotColor.withValues(alpha: 0.7),
                          blurRadius: 4,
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
