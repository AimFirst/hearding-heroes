import 'package:flutter/widgets.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Inn & Cozy Tavern Recruitment Board listing rotating Tier-1 applicants with
/// rarity frames, Heroic/Signature Quirk badges, Tavern Buzz pity meter,
/// 1-slot Pin/Reserve Room, Hire, escalating Charter-scaled Refresh, and
/// inline accidental-refresh protection for unpinned Mythic visitors.
class TavernVisitorsSection extends StatefulWidget {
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
  State<TavernVisitorsSection> createState() => _TavernVisitorsSectionState();
}

class _TavernVisitorsSectionState extends State<TavernVisitorsSection> {
  bool _confirmingMythicRefresh = false;

  @override
  void didUpdateWidget(covariant TavernVisitorsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.board.hasUnpinnedMythic && _confirmingMythicRefresh) {
      _confirmingMythicRefresh = false;
    }
  }

  void _handleRefreshTap() {
    if (!widget.board.canAffordRefresh) {
      return;
    }
    if (widget.board.hasUnpinnedMythic && !_confirmingMythicRefresh) {
      setState(() {
        _confirmingMythicRefresh = true;
      });
      return;
    }
    setState(() {
      _confirmingMythicRefresh = false;
    });
    widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final TavernBoardSnapshot board = widget.board;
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
                label:
                    'Refresh (${AppFormatters.goldLabel(board.manualRefreshCost)})',
                compact: true,
                enabled: board.canAffordRefresh,
                activeColor: board.hasUnpinnedMythic
                    ? const Color(0xFF9C27B0)
                    : AppColors.sapphire,
                activeTextColor: const Color(0xFFFFFFFF),
                onTap: _handleRefreshTap,
              ),
            ],
          ),
          if (_confirmingMythicRefresh && board.hasUnpinnedMythic) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              key: const Key('tavern_mythic_refresh_warning'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF3A1636),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.rarityColor(HeroRarity.mythic)),
              ),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Unpinned Mythic waiting! Refresh anyway?',
                      style: TextStyle(
                        color: Color(0xFFFFC1EA),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GameActionButton(
                    key: const Key('tavern_mythic_refresh_cancel'),
                    label: 'Cancel',
                    compact: true,
                    enabled: true,
                    activeColor: AppColors.wellBg,
                    activeTextColor: AppColors.textPrimary,
                    onTap: () {
                      setState(() {
                        _confirmingMythicRefresh = false;
                      });
                    },
                  ),
                  const SizedBox(width: 4),
                  GameActionButton(
                    key: const Key('tavern_mythic_refresh_confirm'),
                    label: 'Refresh Anyway',
                    compact: true,
                    enabled: true,
                    activeColor: const Color(0xFFB71C1C),
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: () {
                      setState(() {
                        _confirmingMythicRefresh = false;
                      });
                      widget.onRefresh();
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          _TavernBuzzBar(
            count: board.tavernBuzzCount,
            target: board.tavernBuzzTarget,
            guaranteeLabel: board.buzzGuaranteeLabel,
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
                onHire: () => widget.onHire(board.visitors[i].id),
                onTogglePin: () => widget.onTogglePin(board.visitors[i].id),
              ),
            ],
        ],
      ),
    );
  }
}

class _TavernBuzzBar extends StatelessWidget {
  const _TavernBuzzBar({
    required this.count,
    required this.target,
    required this.guaranteeLabel,
  });

  final int count;
  final int target;
  final String guaranteeLabel;

  @override
  Widget build(BuildContext context) {
    final int safeTarget = target > 0 ? target : 10;
    final int clampedCount = count.clamp(0, safeTarget);
    final double frac = clampedCount / safeTarget;
    final bool readyNext = clampedCount >= safeTarget - 1;

    return Container(
      key: const Key('tavern_buzz_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: readyNext ? AppColors.goldHighlight : AppColors.wellBorder,
          width: readyNext ? 1.2 : 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Tavern Buzz $clampedCount/$safeTarget',
                  style: TextStyle(
                    color: readyNext
                        ? AppColors.goldHighlight
                        : AppColors.textPrimary,
                    fontSize: 9.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                readyNext
                    ? 'Next Roll: $guaranteeLabel!'
                    : 'Guaranteed: $guaranteeLabel',
                style: TextStyle(
                  color: readyNext
                      ? AppColors.goldHighlight
                      : AppColors.textSecondary,
                  fontSize: 9.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3.5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 5,
              color: const Color(0xFF1A1410),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: frac.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: readyNext
                          ? const <Color>[Color(0xFFFFCA28), Color(0xFFFF6EC7)]
                          : const <Color>[Color(0xFF8D6E63), Color(0xFFFFCA28)],
                    ),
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
    final bool isMythic = visitor.isMythic;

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
        color: isMythic ? null : cardBg,
        gradient: isMythic
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF3E183F),
                  Color(0xFF282046),
                  Color(0xFF3D2A14),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: visitor.isPinned ? AppColors.goldHighlight : rarityColor,
          width: isMythic ? 1.8 : (visitor.isPinned || isElevated ? 1.5 : 1.0),
        ),
        boxShadow: isElevated
            ? <BoxShadow>[
                BoxShadow(
                  color: rarityColor.withValues(alpha: isMythic ? 0.36 : 0.22),
                  blurRadius: isMythic ? 9 : 6,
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
              border: Border.all(
                color: rarityColor,
                width: isMythic ? 2.0 : 1.5,
              ),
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
                  visitor.mythicTitle != null
                      ? 'Lv.${visitor.startingLevel} ${visitor.classLabel} • ${visitor.mythicTitle}'
                      : 'Lv.${visitor.startingLevel} ${visitor.classLabel}',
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
                if (visitor.heroicQuirkName != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Container(
                    key: Key('tavern_quirk_${visitor.id}'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: isMythic
                          ? const Color(0x33FF6EC7)
                          : const Color(0x28FFD54F),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: rarityColor.withValues(alpha: 0.65),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '${isMythic ? '✦ ' : '★ '}${visitor.heroicQuirkName}: '
                      '${visitor.heroicQuirkSummary ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isMythic
                            ? const Color(0xFFFFD6F1)
                            : AppColors.goldHighlight,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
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
    final bool isMythic = rarity == HeroRarity.mythic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: isMythic ? null : color.withValues(alpha: 0.18),
        gradient: isMythic
            ? const LinearGradient(
                colors: <Color>[Color(0x55FF6EC7), Color(0x55FFD54F)],
              )
            : null,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.9), width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isMythic ? const Color(0xFFFFE4F5) : color,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
