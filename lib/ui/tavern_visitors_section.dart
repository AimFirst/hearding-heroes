import 'package:flutter/widgets.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Inn & Cozy Tavern Recruitment Board listing rotating Tier-1 applicants with
/// rarity frames, 1-slot Pin/Reserve Room, Hire, and escalating Refresh controls.
class TavernVisitorsSection extends StatelessWidget {
  /// Creates the Tavern Visitors recruitment section.
  const TavernVisitorsSection({
    required this.board,
    required this.onHire,
    required this.onTogglePin,
    required this.onRefresh,
    super.key,
  });

  /// Read-only board snapshot for the Inn.
  final TavernBoardSnapshot board;

  /// Invoked with visitor ID when tapping **Hire**.
  final bool Function(String visitorId) onHire;

  /// Invoked with visitor ID when tapping **Pin** / **Pinned**.
  final bool Function(String visitorId) onTogglePin;

  /// Invoked when tapping **Refresh**.
  final bool Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final int secondsLeft = board.refreshTimerSec.ceil().clamp(0, 600);
    final String slotsText = board.openSlots > 0
        ? '${board.openSlots} open (${board.rosterCount}/${board.populationCap})'
        : 'Roster full (${board.rosterCount}/${board.populationCap})';

    return Container(
      key: const Key('tavern_visitors_section'),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.brassBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Tavern Visitors',
                      style: TextStyle(
                        color: AppColors.goldHighlight,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '$slotsText • Next arrival: ${secondsLeft}s',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              GameActionButton(
                key: const Key('tavern_refresh_button'),
                label: 'Refresh (${AppFormatters.goldLabel(board.manualRefreshCost)})',
                compact: true,
                enabled: board.canAffordRefresh,
                activeColor: AppColors.sapphire,
                activeTextColor: const Color(0xFFFFFFFF),
                onTap: onRefresh,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (board.visitors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No applicants waiting right now. New heroes arrive soon!',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                ),
              ),
            )
          else
            for (int i = 0; i < board.visitors.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 6),
              _VisitorCard(
                visitor: board.visitors[i],
                rosterFull: board.openSlots <= 0,
                onHire: () => onHire(board.visitors[i].id),
                onTogglePin: () => onTogglePin(board.visitors[i].id),
              ),
            ],
        ],
      ),
    );
  }
}

class _VisitorCard extends StatelessWidget {
  const _VisitorCard({
    required this.visitor,
    required this.rosterFull,
    required this.onHire,
    required this.onTogglePin,
  });

  final TavernVisitorSnapshot visitor;
  final bool rosterFull;
  final VoidCallback onHire;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    final Color rarityColor = AppColors.rarityColor(visitor.rarity);
    final Color cardBg = AppColors.rarityBgColor(visitor.rarity);
    final bool isElevated = visitor.rarity != HeroRarity.common;

    final List<String> bonuses = <String>[
      if (visitor.statBonusPercent > 0) '+${visitor.statBonusPercent}% Stats',
      if (visitor.xpBonusPercent > 0) '+${visitor.xpBonusPercent}% XP',
      if (visitor.rentBonusPercent > 0) '+${visitor.rentBonusPercent}% Rent',
    ];
    final String bonusLine = bonuses.isEmpty
        ? visitor.traitLabel
        : '${visitor.traitLabel} • ${bonuses.join(' • ')}';

    final String hireLabel = rosterFull
        ? 'Full'
        : 'Hire (${AppFormatters.goldLabel(visitor.hireCost)})';

    return Container(
      key: Key('tavern_visitor_${visitor.id}'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: visitor.isPinned ? AppColors.goldHighlight : rarityColor,
          width: visitor.isPinned || isElevated ? 1.5 : 1.0,
        ),
        boxShadow: isElevated
            ? <BoxShadow>[
                BoxShadow(
                  color: rarityColor.withValues(alpha: 0.22),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: rarityColor, width: 1.5),
            ),
            child: EntityAvatar.hero(role: visitor.role, size: 36),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        visitor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _RarityPill(
                      rarity: visitor.rarity,
                      label: visitor.rarityLabel,
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  'Lv.${visitor.startingLevel} ${visitor.classLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: rarityColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  bonusLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              GameActionButton(
                key: Key('tavern_hire_${visitor.id}'),
                label: hireLabel,
                compact: true,
                enabled: visitor.canHire,
                activeColor: AppColors.amberFill,
                activeTextColor: AppColors.amberText,
                onTap: onHire,
              ),
              const SizedBox(height: 4),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: Key('tavern_pin_${visitor.id}'),
                  onTap: onTogglePin,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: visitor.isPinned
                          ? const Color(0xFF4F3B12)
                          : AppColors.wellBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: visitor.isPinned
                            ? AppColors.goldHighlight
                            : AppColors.wellBorder,
                      ),
                    ),
                    child: Text(
                      visitor.isPinned ? 'Pinned ★' : 'Pin',
                      style: TextStyle(
                        color: visitor.isPinned
                            ? AppColors.goldHighlight
                            : AppColors.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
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

class _RarityPill extends StatelessWidget {
  const _RarityPill({
    required this.rarity,
    required this.label,
  });

  final HeroRarity rarity;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.rarityColor(rarity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.8), width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
