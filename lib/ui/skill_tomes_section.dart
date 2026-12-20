import 'package:flutter/widgets.dart';

import '../state/town_view_model.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Displays Guild Hall and Specialization Hall Skill Tomes as rich cards
/// matching the Smithy's Shop Upgrade Tracks visual standard.
class GuildSkillTomesSection extends StatelessWidget {
  /// Creates the Guild Hall skill tomes section.
  const GuildSkillTomesSection({
    required this.skills,
    required this.onResearch,
    super.key,
  });

  final List<SkillResearchSnapshot> skills;
  final bool Function(String skillId) onResearch;

  @override
  Widget build(BuildContext context) {
    final int researchedCount =
        skills.where((SkillResearchSnapshot s) => s.isResearched).length;
    final double progress =
        skills.isNotEmpty ? (researchedCount / skills.length) : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionProgressHeader(
          title: 'Skill Tomes ($researchedCount/${skills.length} Researched)',
          progress: progress,
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < skills.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          _SkillTomeCard(
            skill: skills[i],
            onResearch: () => onResearch(skills[i].id),
          ),
        ],
      ],
    );
  }
}

class _SkillTomeCard extends StatelessWidget {
  const _SkillTomeCard({
    required this.skill,
    required this.onResearch,
  });

  final SkillResearchSnapshot skill;
  final VoidCallback onResearch;

  @override
  Widget build(BuildContext context) {
    final bool locked = skill.isLockedByCharter || skill.isLockedByWing;
    final Color borderColor = skill.isResearched
        ? AppColors.emerald.withValues(alpha: 0.65)
        : (skill.canAfford
            ? AppColors.goldHighlight.withValues(alpha: 0.75)
            : AppColors.wellBorder);

    final String lockSuffix = skill.isLockedByCharter
        ? ' • Needs ${skill.minCharterStar}★ Charter'
        : (skill.isLockedByWing ? ' • Needs GM Wing 4★' : '');

    final String cdLabel = skill.cooldownSec > 0
        ? '${skill.cooldownSec.toStringAsFixed(skill.cooldownSec % 1 == 0 ? 0 : 1)}s CD'
        : '';

    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SkillArtworkTile(
                skillId: skill.id,
                size: 46,
                isResearched: skill.isResearched,
                isLockedByCharter: skill.isLockedByCharter,
                isLockedByWing: skill.isLockedByWing,
                requiredCharterStar: skill.minCharterStar,
                isUltimate: skill.isUltimate,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 5,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          skill.name,
                          style: TextStyle(
                            color: locked
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (skill.isUltimate)
                          const _MiniTag(
                            label: 'ULT',
                            color: Color(0xFFFFD54F),
                            bgColor: Color(0xFF4A3410),
                          ),
                        if (cdLabel.isNotEmpty)
                          _MiniTag(
                            label: cdLabel,
                            color: AppColors.textSecondary,
                            bgColor: AppColors.wellBg,
                          ),
                        if (skill.requiredClassName != null)
                          _MiniTag(
                            label: skill.requiredClassName!,
                            color: AppColors.amethyst,
                            bgColor: const Color(0xFF2B2133),
                          ),
                      ],
                    ),
                    if (skill.description.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        skill.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.wellBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.wellBorder),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Lv.${skill.minLevel}+ • Hero ${skill.heroBuyCost}g$lockSuffix',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: locked
                          ? const Color(0xFFFFAB91)
                          : AppColors.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (skill.isResearched)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.emeraldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.emerald),
                    ),
                    child: const Text(
                      'Researched',
                      style: TextStyle(
                        color: Color(0xFFC8E6C9),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else if (skill.isLockedByCharter)
                  GameActionButton(
                    label: 'Needs ${skill.minCharterStar}★',
                    compact: true,
                    enabled: false,
                    activeColor: AppColors.sapphire,
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: onResearch,
                  )
                else if (skill.isLockedByWing)
                  GameActionButton(
                    label: 'GM Wing',
                    compact: true,
                    enabled: false,
                    activeColor: AppColors.sapphire,
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: onResearch,
                  )
                else
                  GameActionButton(
                    label: 'Research (${AppFormatters.goldLabel(skill.researchCost)})',
                    compact: true,
                    enabled: skill.canAfford,
                    activeColor: AppColors.sapphire,
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: onResearch,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
