import 'dart:math' as math;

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
            _DrawerCard(
              child: _BuildingSheet(
                building: vm.selectedBuilding!,
                onUpgrade: vm.upgradeSelectedBuilding,
                onResearch: vm.researchSkill,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.hero when vm.selectedHero != null => _HeroSheet(
              hero: vm.selectedHero!,
              onClose: vm.clearSelection,
            ),
          SelectionType.monster when vm.selectedMonster != null =>
            _DrawerCard(
              child: _MonsterSheet(
                monster: vm.selectedMonster!,
                onPlaceBounty: vm.placeBountyOnSelectedMonster,
                onClose: vm.clearSelection,
              ),
            ),
          _ => null,
        };

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: content == null
              ? const SizedBox.shrink()
              : SafeArea(
                  top: false,
                  child: Padding(
                    key: ValueKey<String>(
                      '${vm.selectionType.name}_${vm.selectedId}',
                    ),
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: content,
                  ),
                ),
        );
      },
    );
  }
}

class _DrawerCard extends StatelessWidget {
  const _DrawerCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: child,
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

class _HeroSheet extends StatefulWidget {
  const _HeroSheet({
    required this.hero,
    required this.onClose,
  });

  final HeroSnapshot hero;
  final VoidCallback onClose;

  @override
  State<_HeroSheet> createState() => _HeroSheetState();
}

class _HeroSheetState extends State<_HeroSheet> {
  String? _selectedInfoKey;
  _DetailCardData? _cachedDetail;

  @override
  void didUpdateWidget(covariant _HeroSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hero.id != oldWidget.hero.id) {
      _selectedInfoKey = null;
      _cachedDetail = null;
      return;
    }
    _cachedDetail = _resolveSelectedDetail();
  }

  void _toggleInfo(String key) {
    setState(() {
      if (_selectedInfoKey == key) {
        _selectedInfoKey = null;
        _cachedDetail = null;
      } else {
        _selectedInfoKey = key;
        _cachedDetail = _resolveSelectedDetail();
      }
    });
  }

  void _clearInfo() {
    setState(() {
      _selectedInfoKey = null;
      _cachedDetail = null;
    });
  }

  _DetailCardData? _resolveSelectedDetail() {
    final String? key = _selectedInfoKey;
    if (key == null) {
      return null;
    }
    if (key.startsWith('status:')) {
      final String id = key.substring(7);
      for (final HeroStatusEffectSnapshot eff in widget.hero.statusEffects) {
        if (eff.id == id) {
          final String badge = eff.remainingSec != null
              ? 'Active: ${eff.remainingSec!.toStringAsFixed(1)}s'
              : (eff.isBuff ? 'Buff' : 'Status');
          return _DetailCardData(
            title: eff.name,
            badgeText: badge,
            badgeColor: eff.isBuff
                ? const Color(0xFF4DD0E1)
                : const Color(0xFFEF9A9A),
            description: eff.description,
          );
        }
      }
      // Keep the info card open with an Expired badge if the effect ended
      // while the user was still reading it.
      if (_cachedDetail != null) {
        return _DetailCardData(
          title: _cachedDetail!.title,
          badgeText: 'Expired',
          badgeColor: const Color(0xFF9E9E9E),
          description: _cachedDetail!.description,
        );
      }
    } else if (key.startsWith('skill:')) {
      final String id = key.substring(6);
      for (final HeroSkillSnapshot skill in widget.hero.skills) {
        if (skill.id == id) {
          final String badge = skill.isOnCooldown
              ? 'Cooldown: ${skill.cooldownRemainingSec.toStringAsFixed(1)}s / '
                  '${skill.cooldownTotalSec.toStringAsFixed(0)}s'
              : 'Ready';
          return _DetailCardData(
            title: skill.name,
            badgeText: badge,
            badgeColor: skill.isOnCooldown
                ? const Color(0xFFFFB74D)
                : const Color(0xFF81C784),
            description: skill.description,
          );
        }
      }
    }
    return _cachedDetail;
  }

  @override
  Widget build(BuildContext context) {
    final HeroSnapshot hero = widget.hero;
    final String classLabel =
        hero.role == HeroRole.squire ? 'Squire' : 'Apprentice';
    final double hpFrac =
        hero.maxHp > 0 ? (hero.currentHp / hero.maxHp).clamp(0.0, 1.0) : 0.0;
    final double xpFrac = hero.xpToNextLevel > 0
        ? (hero.xp / hero.xpToNextLevel).clamp(0.0, 1.0)
        : 0.0;
    final _DetailCardData? detail = _resolveSelectedDetail();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _InlineInfoCard(
              detail: detail,
              onClose: _clearInfo,
            ),
          ),
        _DrawerCard(
          child: Column(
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
                onClose: widget.onClose,
              ),
              const SizedBox(height: 6),
              Text(
                'Status: ${hero.statusText}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(color: Color(0xFFE0D6CA), fontSize: 11.5),
              ),
              const SizedBox(height: 3),
              Text(
                'Bag: ${hero.pocketGold}g • Vials: ${hero.potions}/${hero.maxPotions} • '
                'ATK ${hero.atk} / DEF ${hero.def}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(color: Color(0xFFD7CCC8), fontSize: 11.5),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 32,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(
                      width: 46,
                      child: Text(
                        'Effects:',
                        style: TextStyle(
                          color: Color(0xFFBCAAA4),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: hero.statusEffects.isEmpty
                          ? const Text(
                              'None',
                              style: TextStyle(
                                color: Color(0xFF8D7D70),
                                fontSize: 11,
                              ),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (int i = 0;
                                      i < hero.statusEffects.length;
                                      i++) ...<Widget>[
                                    if (i > 0) const SizedBox(width: 6),
                                    _StatusEffectTile(
                                      effect: hero.statusEffects[i],
                                      selected: _selectedInfoKey ==
                                          'status:${hero.statusEffects[i].id}',
                                      onTap: () => _toggleInfo(
                                        'status:${hero.statusEffects[i].id}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(
                      width: 46,
                      child: Text(
                        'Skills:',
                        style: TextStyle(
                          color: Color(0xFFBCAAA4),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: hero.skills.isEmpty
                          ? const Text(
                              'None learned yet',
                              style: TextStyle(
                                color: Color(0xFF8D7D70),
                                fontSize: 11,
                              ),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (int i = 0;
                                      i < hero.skills.length;
                                      i++) ...<Widget>[
                                    if (i > 0) const SizedBox(width: 8),
                                    _SkillCooldownTile(
                                      skill: hero.skills[i],
                                      selected: _selectedInfoKey ==
                                          'skill:${hero.skills[i].id}',
                                      onTap: () => _toggleInfo(
                                        'skill:${hero.skills[i].id}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailCardData {
  const _DetailCardData({
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    required this.description,
  });

  final String title;
  final String badgeText;
  final Color badgeColor;
  final String description;
}

class _InlineInfoCard extends StatelessWidget {
  const _InlineInfoCard({
    required this.detail,
    required this.onClose,
  });

  final _DetailCardData detail;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF519130F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: detail.badgeColor.withValues(alpha: 0.75),
          width: 1.3,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  detail.title,
                  style: const TextStyle(
                    color: Color(0xFFFFF8E1),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: detail.badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: detail.badgeColor.withValues(alpha: 0.8),
                  ),
                ),
                child: Text(
                  detail.badgeText,
                  style: TextStyle(
                    color: detail.badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onClose,
                  child: const Text(
                    'X',
                    style: TextStyle(
                      color: Color(0xFFBCAAA4),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            detail.description,
            style: const TextStyle(
              color: Color(0xFFD7CCC8),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusEffectTile extends StatelessWidget {
  const _StatusEffectTile({
    required this.effect,
    required this.selected,
    required this.onTap,
  });

  final HeroStatusEffectSnapshot effect;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = effect.isBuff
        ? const Color(0xFF4DD0E1)
        : const Color(0xFFEF9A9A);
    final Color borderColor = selected
        ? const Color(0xFFFFE082)
        : accent.withValues(alpha: 0.75);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0xFF2D241C),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: selected ? 2.0 : 1.3),
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _StatusIconPainter(effectId: effect.id),
                ),
              ),
              if (effect.remainingSec != null)
                Positioned(
                  right: 1,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xCC120E0B),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${effect.remainingSec!.ceil()}s',
                      style: const TextStyle(
                        color: Color(0xFFFFF8E1),
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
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

class _SkillCooldownTile extends StatelessWidget {
  const _SkillCooldownTile({
    required this.skill,
    required this.selected,
    required this.onTap,
  });

  final HeroSkillSnapshot skill;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool onCd = skill.isOnCooldown;
    final Color bgColor = switch (skill.id) {
      'aegis_aura' => const Color(0xFF13485E),
      'fireball' => const Color(0xFF6B2A14),
      'frost_nova' => const Color(0xFF174A6E),
      _ => const Color(0xFF3E304F),
    };
    final Color borderColor = selected
        ? const Color(0xFFFFE082)
        : (onCd ? const Color(0xFF6E6257) : const Color(0xFF80DEEA));

    final String cdLabel = skill.cooldownRemainingSec >= 1.0
        ? '${skill.cooldownRemainingSec.ceil()}'
        : skill.cooldownRemainingSec.toStringAsFixed(1);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: selected ? 2.0 : 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _SkillIconPainter(skillId: skill.id),
                ),
              ),
              if (onCd) ...<Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RadialCooldownPainter(
                      fraction: skill.cooldownFraction,
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    cdLabel,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      shadows: <Shadow>[
                        Shadow(
                          color: Color(0xFF000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RadialCooldownPainter extends CustomPainter {
  const _RadialCooldownPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final double clamped = fraction.clamp(0.0, 1.0);
    if (clamped <= 0.0) {
      return;
    }

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.sqrt(
          size.width * size.width + size.height * size.height,
        ) /
        2.0;
    final Rect circleRect = Rect.fromCircle(center: center, radius: radius);

    // Sweep clockwise from 12 o'clock (-pi/2); shrinks toward 0 as skill readies.
    const double startAngle = -math.pi / 2.0;
    final double sweepAngle = math.pi * 2.0 * clamped;

    final Paint shadowPaint = Paint()
      ..color = const Color(0xBA000000)
      ..style = PaintingStyle.fill;
    canvas.drawArc(circleRect, startAngle, sweepAngle, true, shadowPaint);

    // Crisp clock hand edge indicating remaining progress.
    if (clamped < 0.995) {
      final double edgeAngle = startAngle + sweepAngle;
      final Paint handPaint = Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        center,
        center + Offset(math.cos(edgeAngle) * radius, math.sin(edgeAngle) * radius),
        handPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialCooldownPainter oldDelegate) {
    return (oldDelegate.fraction - fraction).abs() > 0.005;
  }
}

class _SkillIconPainter extends CustomPainter {
  const _SkillIconPainter({required this.skillId});

  final String skillId;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;

    if (skillId == 'aegis_aura') {
      // Cyan kite shield + aura ring.
      stroke.color = const Color(0x8800E5FF);
      canvas.drawCircle(c, 15.0, stroke);
      final Path shield = Path()
        ..moveTo(c.dx, c.dy - 10)
        ..lineTo(c.dx + 9, c.dy - 6)
        ..lineTo(c.dx + 7, c.dy + 4)
        ..lineTo(c.dx, c.dy + 11)
        ..lineTo(c.dx - 7, c.dy + 4)
        ..lineTo(c.dx - 9, c.dy - 6)
        ..close();
      fill.color = const Color(0xFF4DD0E1);
      stroke.color = const Color(0xFFE0F7FA);
      canvas.drawPath(shield, fill);
      canvas.drawPath(shield, stroke);
      return;
    }

    if (skillId == 'fireball') {
      // Blazing orange fireball with golden core and flame tail.
      fill.color = const Color(0xFFFF5722);
      canvas.drawCircle(c + const Offset(1, 1), 11.0, fill);
      fill.color = const Color(0xFFFF9800);
      canvas.drawCircle(c, 8.0, fill);
      fill.color = const Color(0xFFFFF59D);
      canvas.drawCircle(c + const Offset(-1.5, -1.5), 4.0, fill);
      return;
    }

    if (skillId == 'frost_nova') {
      // 6-point crystalline snowflake.
      stroke.color = const Color(0xFF80D8FF);
      stroke.strokeWidth = 2.2;
      for (int i = 0; i < 3; i++) {
        final double a = (i / 3.0) * math.pi;
        final Offset d = Offset(math.cos(a) * 12.0, math.sin(a) * 12.0);
        canvas.drawLine(c - d, c + d, stroke);
      }
      fill.color = const Color(0xFFE1F5FE);
      canvas.drawCircle(c, 3.5, fill);
      return;
    }

    fill.color = const Color(0xFFCE93D8);
    canvas.drawCircle(c, 8.0, fill);
  }

  @override
  bool shouldRepaint(covariant _SkillIconPainter oldDelegate) {
    return oldDelegate.skillId != skillId;
  }
}

class _StatusIconPainter extends CustomPainter {
  const _StatusIconPainter({required this.effectId});

  final String effectId;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;

    switch (effectId) {
      case 'aegis_aura':
        final Path p = Path()
          ..moveTo(c.dx, c.dy - 7)
          ..lineTo(c.dx + 6, c.dy - 4)
          ..lineTo(c.dx + 4.5, c.dy + 3)
          ..lineTo(c.dx, c.dy + 7)
          ..lineTo(c.dx - 4.5, c.dy + 3)
          ..lineTo(c.dx - 6, c.dy - 4)
          ..close();
        fill.color = const Color(0xFF26C6DA);
        stroke.color = const Color(0xFFE0F7FA);
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 'cozy_beds':
        // Warm pillow / bed star icon.
        fill.color = const Color(0xFFFFD54F);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + const Offset(0, 2), width: 14, height: 7),
            const Radius.circular(2),
          ),
          fill,
        );
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(c + const Offset(-3.5, -3.5), 2.5, fill);
      case 'inn_rest':
        // Emerald healing cross.
        fill.color = const Color(0xFF69F0AE);
        canvas.drawRect(Rect.fromCenter(center: c, width: 12, height: 4), fill);
        canvas.drawRect(Rect.fromCenter(center: c, width: 4, height: 12), fill);
      case 'recovery_nap':
        // Amber crescent moon.
        fill.color = const Color(0xFFFFCA28);
        canvas.drawCircle(c, 6.5, fill);
        fill.color = const Color(0xFF2D241C);
        canvas.drawCircle(c + const Offset(3.0, -2.0), 5.2, fill);
      case 'rescue_transit':
        // White cart cross + wheels.
        fill.color = const Color(0xFF8D6E63);
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 14, height: 7),
          fill,
        );
        fill.color = const Color(0xFFFFFFFF);
        canvas.drawCircle(c + const Offset(-4, 5), 2.0, fill);
        canvas.drawCircle(c + const Offset(4, 5), 2.0, fill);
      case 'knocked_out':
        // Dizzy coral X / swirl.
        stroke.color = const Color(0xFFEF5350);
        stroke.strokeWidth = 2.2;
        canvas.drawLine(c + const Offset(-5, -5), c + const Offset(5, 5), stroke);
        canvas.drawLine(c + const Offset(5, -5), c + const Offset(-5, 5), stroke);
      case 'level_up_glow':
        // Gold upward chevron.
        stroke.color = const Color(0xFFFFEA00);
        stroke.strokeWidth = 2.2;
        canvas.drawLine(c + const Offset(-6, 3), c + const Offset(0, -4), stroke);
        canvas.drawLine(c + const Offset(0, -4), c + const Offset(6, 3), stroke);
      default:
        fill.color = const Color(0xFF80DEEA);
        canvas.drawCircle(c, 5.0, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _StatusIconPainter oldDelegate) {
    return oldDelegate.effectId != effectId;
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
