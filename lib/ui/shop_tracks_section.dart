import 'package:flutter/widgets.dart';

import '../state/town_view_model.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Displays Majesty-style sequential shop upgrade tracks grouped by class and
/// item slot (`Bronze → Reinforced → Iron → Steel → Mithril`), with interactive
/// tier artwork nodes and a live detail/unlock bar for the selected tier.
class ShopUpgradeTracksSection extends StatefulWidget {
  /// Creates the shop upgrade tracks section.
  const ShopUpgradeTracksSection({
    required this.tracks,
    required this.unlockedCount,
    required this.totalCount,
    required this.onUnlockItem,
    super.key,
  });

  final List<ShopUpgradeTrackSnapshot> tracks;
  final int unlockedCount;
  final int totalCount;
  final bool Function(String itemId) onUnlockItem;

  @override
  State<ShopUpgradeTracksSection> createState() =>
      _ShopUpgradeTracksSectionState();
}

class _ShopUpgradeTracksSectionState extends State<ShopUpgradeTracksSection> {
  final Map<String, String> _selectedTierByTrackId = <String, String>{};

  BuildingItemUnlockSnapshot _focusedTierFor(ShopUpgradeTrackSnapshot track) {
    final String? chosenId = _selectedTierByTrackId[track.trackId];
    if (chosenId != null) {
      for (final BuildingItemUnlockSnapshot t in track.tiers) {
        if (t.id == chosenId) {
          return t;
        }
      }
    }
    return track.nextTier ?? track.tiers.last;
  }

  void _selectTier(String trackId, String itemId) {
    setState(() {
      _selectedTierByTrackId[trackId] = itemId;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double progress = widget.totalCount > 0
        ? (widget.unlockedCount / widget.totalCount).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'Shop Stock (${widget.unlockedCount}/${widget.totalCount} Unlocked)',
              style: const TextStyle(
                color: AppColors.goldHighlight,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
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
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < widget.tracks.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          _TrackCard(
            track: widget.tracks[i],
            focusedTier: _focusedTierFor(widget.tracks[i]),
            onSelectTier: (String itemId) =>
                _selectTier(widget.tracks[i].trackId, itemId),
            onUnlockItem: (String itemId) {
              final bool ok = widget.onUnlockItem(itemId);
              if (ok) {
                // Advance focus cleanly to the next tier in the track.
                final ShopUpgradeTrackSnapshot track = widget.tracks[i];
                for (int idx = 0; idx < track.tiers.length; idx++) {
                  if (track.tiers[idx].id == itemId &&
                      idx + 1 < track.tiers.length) {
                    _selectTier(track.trackId, track.tiers[idx + 1].id);
                    break;
                  }
                }
              }
            },
          ),
        ],
      ],
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.track,
    required this.focusedTier,
    required this.onSelectTier,
    required this.onUnlockItem,
  });

  final ShopUpgradeTrackSnapshot track;
  final BuildingItemUnlockSnapshot focusedTier;
  final void Function(String itemId) onSelectTier;
  final void Function(String itemId) onUnlockItem;

  @override
  Widget build(BuildContext context) {
    final bool allDone = track.isFullyUnlocked;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: track.hasImmediatelyUnlockableTier
              ? AppColors.goldHighlight.withValues(alpha: 0.75)
              : (allDone
                  ? AppColors.emerald.withValues(alpha: 0.55)
                  : AppColors.wellBorder),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (track.classReq != null) ...<Widget>[
                EntityAvatar.hero(role: track.classReq!, size: 22),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: allDone ? AppColors.emeraldBg : AppColors.wellBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: allDone ? AppColors.emerald : AppColors.wellBorder,
                  ),
                ),
                child: Text(
                  allDone
                      ? 'Complete ✓'
                      : '${track.unlockedCount}/${track.tiers.length}',
                  style: TextStyle(
                    color: allDone
                        ? const Color(0xFFC8E6C9)
                        : AppColors.textSecondary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < track.tiers.length; i++) ...<Widget>[
                  if (i > 0)
                    Container(
                      width: 18,
                      height: 3.5,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: track.tiers[i - 1].isUnlocked
                            ? AppColors.emerald
                            : const Color(0xFF473C32),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  _TierNode(
                    tier: track.tiers[i],
                    selected: track.tiers[i].id == focusedTier.id,
                    onTap: () => onSelectTier(track.tiers[i].id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          _FocusedTierDetail(
            tier: focusedTier,
            onUnlock: () => onUnlockItem(focusedTier.id),
          ),
        ],
      ),
    );
  }
}

class _TierNode extends StatelessWidget {
  const _TierNode({
    required this.tier,
    required this.selected,
    required this.onTap,
  });

  final BuildingItemUnlockSnapshot tier;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool dimmed = !tier.isUnlocked && !tier.isPrerequisiteMet;
    return ItemArtworkTile(
      itemId: tier.id,
      itemType: tier.type,
      role: tier.classReq,
      tierIndex: tier.tierIndex,
      size: 44,
      isUnlocked: tier.isUnlocked,
      isSelected: selected,
      isLockedByCharter: !tier.isUnlocked && !tier.isCharterMet,
      requiredCharterStar: tier.minCharterStar,
      showTierBadge: true,
      dimmed: dimmed || (!tier.isUnlocked && !tier.isCharterMet),
      onTap: onTap,
    );
  }
}

class _FocusedTierDetail extends StatelessWidget {
  const _FocusedTierDetail({
    required this.tier,
    required this.onUnlock,
  });

  final BuildingItemUnlockSnapshot tier;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final String metaLine = 'Lv.${tier.minLevel}+ • Hero ${tier.heroBuyCost}g'
        '${tier.lockReason != null ? ' • ${tier.lockReason}' : ''}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${tier.name} • ${tier.statSummary}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tier.isCharterMet && tier.isPrerequisiteMet
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  metaLine,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tier.lockReason == null
                        ? AppColors.textMuted
                        : const Color(0xFFFFAB91),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (tier.isUnlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.emeraldBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.emerald),
              ),
              child: const Text(
                'Unlocked',
                style: TextStyle(
                  color: Color(0xFFC8E6C9),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else if (!tier.isCharterMet)
            GameActionButton(
              label: 'Needs ${tier.minCharterStar}★',
              compact: true,
              enabled: false,
              activeColor: AppColors.sapphire,
              activeTextColor: const Color(0xFFFFFFFF),
              onTap: onUnlock,
            )
          else if (!tier.isPrerequisiteMet)
            GameActionButton(
              label: 'Locked',
              compact: true,
              enabled: false,
              activeColor: AppColors.sapphire,
              activeTextColor: const Color(0xFFFFFFFF),
              onTap: onUnlock,
            )
          else
            GameActionButton(
              label: 'Unlock (${AppFormatters.commaInt(tier.unlockCost)}g)',
              compact: true,
              enabled: tier.canUnlock,
              activeColor: AppColors.sapphire,
              activeTextColor: const Color(0xFFFFFFFF),
              onTap: onUnlock,
            ),
        ],
      ),
    );
  }
}
