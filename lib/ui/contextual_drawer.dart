import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';

/// Bottom contextual inspection sheet displaying details and actions for the
/// currently tapped Building, Hero, or Monster.
class ContextualDrawer extends StatelessWidget {
  /// Creates the bottom contextual inspection drawer.
  const ContextualDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        final Widget? content = switch (vm.selectionType) {
          SelectionType.building when vm.selectedBuilding != null =>
            _BuildingSheet(
              building: vm.selectedBuilding!,
              onUpgrade: vm.upgradeSelectedBuilding,
              onResearch: vm.researchSkill,
              onClose: vm.clearSelection,
            ),
          SelectionType.hero when vm.selectedHero != null => _HeroSheet(
              hero: vm.selectedHero!,
              onClose: vm.clearSelection,
            ),
          SelectionType.monster when vm.selectedMonster != null =>
            _MonsterSheet(
              monster: vm.selectedMonster!,
              onPlaceBounty: vm.placeBountyOnSelectedMonster,
              onClose: vm.clearSelection,
            ),
          _ => null,
        };

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: content == null
              ? const SizedBox.shrink()
              : SafeArea(
                  top: false,
                  child: Container(
                    key: ValueKey<String>(
                      '${vm.selectionType.name}_${vm.selectedId}',
                    ),
                    margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xF2231C16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF8C6E4B),
                        width: 1.5,
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x88000000),
                          blurRadius: 12,
                          offset: Offset(0, -3),
                        ),
                      ],
                    ),
                    child: content,
                  ),
                ),
        );
      },
    );
  }
}

class _BuildingSheet extends StatelessWidget {
  const _BuildingSheet({
    required this.building,
    required this.onUpgrade,
    required this.onResearch,
    required this.onClose,
  });

  final BuildingSnapshot building;
  final VoidCallback onUpgrade;
  final bool Function(String skillId) onResearch;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _HeaderRow(
          badgeLabel: 'T',
          badgeColor: const Color(0xFFFFB74D),
          title: building.name,
          subtitle: '${building.upgradeName} • Lv.${building.upgradeLevel}',
          onClose: onClose,
        ),
        const SizedBox(height: 6),
        Text(
          building.upgradeDescription,
          style: const TextStyle(color: Color(0xFFD7CCC8), fontSize: 11.5),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Bonus: +${building.currentBonusPercent.toStringAsFixed(1)}% '
                '→ +${building.nextBonusPercent.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: Color(0xFFA5D6A7),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _ActionButton(
              label: 'Upgrade (${building.nextUpgradeCost}g)',
              enabled: building.canAffordUpgrade,
              activeColor: const Color(0xFFD99335),
              activeTextColor: const Color(0xFF1F160D),
              onTap: onUpgrade,
            ),
          ],
        ),
        if (building.skills.isNotEmpty) ...<Widget>[
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(vertical: 8),
            color: const Color(0xFF544333),
          ),
          const Text(
            'Guild Hall Skill Tomes',
            style: TextStyle(
              color: Color(0xFFFFE082),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          for (final SkillResearchSnapshot skill in building.skills)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${skill.name} (Lv.${skill.minLevel}+ • Hero ${skill.heroBuyCost}g)',
                      style: const TextStyle(
                        color: Color(0xFFF5EFE6),
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  if (skill.isResearched)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E5C3E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF66BB6A)),
                      ),
                      child: const Text(
                        'Researched',
                        style: TextStyle(
                          color: Color(0xFFC8E6C9),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    _ActionButton(
                      label: 'Research (${skill.researchCost}g)',
                      enabled: skill.canAfford,
                      activeColor: const Color(0xFF4C86C6),
                      activeTextColor: const Color(0xFFFFFFFF),
                      onTap: () => onResearch(skill.id),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _HeroSheet extends StatelessWidget {
  const _HeroSheet({
    required this.hero,
    required this.onClose,
  });

  final HeroSnapshot hero;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final String classLabel =
        hero.role == HeroRole.squire ? 'Squire' : 'Apprentice';
    final double hpFrac =
        hero.maxHp > 0 ? (hero.currentHp / hero.maxHp).clamp(0.0, 1.0) : 0.0;
    final double xpFrac = hero.xpToNextLevel > 0
        ? (hero.xp / hero.xpToNextLevel).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _HeaderRow(
          badgeLabel: hero.role == HeroRole.squire ? 'S' : 'A',
          badgeColor: hero.role == HeroRole.squire
              ? const Color(0xFF64B5F6)
              : const Color(0xFFCE93D8),
          title: hero.name,
          subtitle: 'Lv.${hero.level} $classLabel • ${hero.traitLabel}',
          onClose: onClose,
        ),
        const SizedBox(height: 6),
        Text(
          'Status: ${hero.statusText}',
          style: const TextStyle(
            color: Color(0xFFFFE082),
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatBar(
                label: 'HP ${hero.currentHp}/${hero.maxHp}',
                fraction: hpFrac,
                color: const Color(0xFF66BB6A),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatBar(
                label: 'XP ${hero.xp}/${hero.xpToNextLevel}',
                fraction: xpFrac,
                color: const Color(0xFFFFCA28),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Gear: ${hero.weaponName}, ${hero.armorName}',
          style: const TextStyle(color: Color(0xFFE0D6CA), fontSize: 11.5),
        ),
        const SizedBox(height: 3),
        Text(
          'Bag: ${hero.pocketGold}g • Vials: ${hero.potions}/${hero.maxPotions} • '
          'ATK ${hero.atk} / DEF ${hero.def}',
          style: const TextStyle(color: Color(0xFFD7CCC8), fontSize: 11.5),
        ),
        if (hero.learnedSkillNames.isNotEmpty) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            'Skills: ${hero.learnedSkillNames.join(', ')}',
            style: const TextStyle(color: Color(0xFF80DEEA), fontSize: 11.5),
          ),
        ],
      ],
    );
  }
}

class _MonsterSheet extends StatelessWidget {
  const _MonsterSheet({
    required this.monster,
    required this.onPlaceBounty,
    required this.onClose,
  });

  final MonsterSnapshot monster;
  final VoidCallback onPlaceBounty;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final double hpFrac = monster.maxHp > 0
        ? (monster.currentHp / monster.maxHp).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _HeaderRow(
          badgeLabel: 'M',
          badgeColor: const Color(0xFFEF9A9A),
          title: monster.name,
          subtitle:
              'Lv.${monster.level} • ATK ${monster.atk} • DEF ${monster.def}',
          onClose: onClose,
        ),
        const SizedBox(height: 6),
        _StatBar(
          label: 'HP ${monster.currentHp}/${monster.maxHp}'
              '${monster.isSlowed ? ' (Chilled)' : ''}',
          fraction: hpFrac,
          color: const Color(0xFFEF5350),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Reward: ${monster.xpReward} XP • ${monster.goldDrop}g',
                style:
                    const TextStyle(color: Color(0xFFD7CCC8), fontSize: 11.5),
              ),
            ),
            if (monster.hasBountyFlag)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF5D3A1A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFFB74D)),
                ),
                child: Text(
                  'Bounty Active (+${monster.bountyBonus}g)',
                  style: const TextStyle(
                    color: Color(0xFFFFCC80),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )
            else
              _ActionButton(
                label: 'Place Bounty Flag (${monster.bountyCost}g)',
                enabled: monster.canAffordBounty,
                activeColor: const Color(0xFFE68A2E),
                activeTextColor: const Color(0xFF1F160D),
                onTap: onPlaceBounty,
              ),
          ],
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.badgeLabel,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  final String badgeLabel;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: badgeColor, width: 1.4),
          ),
          child: Text(
            badgeLabel,
            style: TextStyle(
              color: badgeColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFFFF8E1),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFFD7CCC8),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onClose,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF362C23),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'X',
                style: TextStyle(
                  color: Color(0xFFBCAAA4),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.enabled,
    required this.activeColor,
    required this.activeTextColor,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final Color activeColor;
  final Color activeTextColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: enabled ? activeColor : const Color(0xFF42372C),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: enabled
                  ? const Color(0xFFFFE082)
                  : const Color(0xFF5D5043),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: enabled ? activeTextColor : const Color(0xFF9E8D7B),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.fraction,
    required this.color,
  });

  final String label;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFF5EFE6),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 7,
          decoration: BoxDecoration(
            color: const Color(0xFF3E342C),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
