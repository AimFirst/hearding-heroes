import 'package:flutter/foundation.dart';

import '../domain/domain.dart';

/// Currently inspected entity category in the bottom contextual drawer.
enum SelectionType {
  none,
  building,
  hero,
  monster,
}

/// Read-only snapshot of a Guild Hall skill tome for UI rendering.
class SkillResearchSnapshot {
  /// Creates a skill research snapshot.
  const SkillResearchSnapshot({
    required this.id,
    required this.name,
    required this.minLevel,
    required this.researchCost,
    required this.heroBuyCost,
    required this.isResearched,
    required this.canAfford,
  });

  final String id;
  final String name;
  final int minLevel;
  final int researchCost;
  final int heroBuyCost;
  final bool isResearched;
  final bool canAfford;
}

/// Read-only snapshot of a hero currently inside a town building.
class BuildingOccupantSnapshot {
  /// Creates a building occupant snapshot.
  const BuildingOccupantSnapshot({
    required this.heroId,
    required this.name,
    required this.role,
    required this.level,
    required this.hpFraction,
    required this.statusText,
  });

  /// Unique hero identifier used to open their inspection card on tap.
  final String heroId;

  /// Hero display name.
  final String name;

  /// Hero class archetype (`squire` or `apprentice`).
  final HeroRole role;

  /// Current hero level.
  final int level;

  /// HP ratio in `[0.0, 1.0]`.
  final double hpFraction;

  /// Current activity inside the building.
  final String statusText;
}

/// Read-only snapshot of a town building and its micro-upgrade state.
class BuildingSnapshot {
  /// Creates a building snapshot.
  const BuildingSnapshot({
    required this.id,
    required this.name,
    required this.upgradeName,
    required this.upgradeDescription,
    required this.upgradeLevel,
    required this.nextUpgradeCost,
    required this.currentBonusPercent,
    required this.nextBonusPercent,
    required this.canAffordUpgrade,
    required this.skills,
    required this.occupants,
  });

  final String id;
  final String name;
  final String upgradeName;
  final String upgradeDescription;
  final int upgradeLevel;
  final int nextUpgradeCost;
  final double currentBonusPercent;
  final double nextBonusPercent;
  final bool canAffordUpgrade;
  final List<SkillResearchSnapshot> skills;
  final List<BuildingOccupantSnapshot> occupants;
}

/// Read-only snapshot of an active status effect impacting a hero or monster.
class StatusEffectSnapshot {
  /// Creates a status effect snapshot.
  const StatusEffectSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.isBuff,
    this.remainingSec,
    this.totalSec,
  });

  final String id;
  final String name;
  final String description;
  final bool isBuff;
  final double? remainingSec;
  final double? totalSec;

  /// Remaining fraction in `[0.0, 1.0]`, or `null` for untimed effects.
  double? get remainingFraction {
    final double? rem = remainingSec;
    final double? tot = totalSec;
    if (rem == null || tot == null || tot <= 0.0) {
      return null;
    }
    return (rem / tot).clamp(0.0, 1.0);
  }
}

/// Alias preserving backwards compatibility for hero status effect consumers.
typedef HeroStatusEffectSnapshot = StatusEffectSnapshot;

/// Read-only snapshot of a learned hero skill and its live cooldown.
class HeroSkillSnapshot {
  /// Creates a hero skill snapshot.
  const HeroSkillSnapshot({
    required this.id,
    required this.name,
    required this.description,
    required this.cooldownTotalSec,
    required this.cooldownRemainingSec,
  });

  final String id;
  final String name;
  final String description;
  final double cooldownTotalSec;
  final double cooldownRemainingSec;

  /// Remaining cooldown fraction in `[0.0, 1.0]` (`0.0` = ready).
  double get cooldownFraction {
    if (cooldownTotalSec <= 0.0) {
      return 0.0;
    }
    return (cooldownRemainingSec / cooldownTotalSec).clamp(0.0, 1.0);
  }

  /// Whether this skill is currently cooling down.
  bool get isOnCooldown => cooldownRemainingSec > 0.05;
}

/// Read-only snapshot of an equipped gear slot or consumable pouch on a hero.
class HeroItemSlotSnapshot {
  /// Creates a hero loadout slot snapshot.
  const HeroItemSlotSnapshot({
    required this.slotId,
    required this.itemId,
    required this.name,
    required this.badgeText,
    required this.description,
    required this.isPopulated,
    this.count,
    this.maxCount,
  });

  /// Slot identifier (`weapon`, `armor`, or `potion`).
  final String slotId;

  /// Catalog item ID when equipped/stocked, or `null` for starter gear.
  final String? itemId;

  /// Human-readable item or starter gear title.
  final String name;

  /// Short stat/quantity pill text shown in the info card.
  final String badgeText;

  /// Detailed item description shown on tap.
  final String description;

  /// Whether upgraded gear is equipped or at least 1 vial is carried.
  final bool isPopulated;

  /// Current stack count for consumables.
  final int? count;

  /// Maximum stack capacity for consumables.
  final int? maxCount;
}

/// Read-only snapshot of an autonomous hero for the inspection drawer.
class HeroSnapshot {
  /// Creates a hero snapshot.
  const HeroSnapshot({
    required this.id,
    required this.name,
    required this.role,
    required this.traitLabel,
    required this.level,
    required this.xp,
    required this.xpToNextLevel,
    required this.currentHp,
    required this.maxHp,
    required this.currentMp,
    required this.maxMp,
    required this.atk,
    required this.def,
    required this.pocketGold,
    required this.potions,
    required this.maxPotions,
    required this.weaponName,
    required this.armorName,
    required this.weaponSlot,
    required this.armorSlot,
    required this.potionSlot,
    required this.learnedSkillNames,
    required this.skills,
    required this.statusEffects,
    required this.state,
    required this.statusText,
  });

  final String id;
  final String name;
  final HeroRole role;
  final String traitLabel;
  final int level;
  final int xp;
  final int xpToNextLevel;
  final int currentHp;
  final int maxHp;
  final int currentMp;
  final int maxMp;
  final int atk;
  final int def;
  final int pocketGold;
  final int potions;
  final int maxPotions;
  final String weaponName;
  final String armorName;
  final HeroItemSlotSnapshot weaponSlot;
  final HeroItemSlotSnapshot armorSlot;
  final HeroItemSlotSnapshot potionSlot;
  final List<String> learnedSkillNames;
  final List<HeroSkillSnapshot> skills;
  final List<HeroStatusEffectSnapshot> statusEffects;
  final HeroState state;
  final String statusText;
}

/// Read-only snapshot of a Ring 1 monster for the inspection drawer.
class MonsterSnapshot {
  /// Creates a monster snapshot.
  const MonsterSnapshot({
    required this.id,
    required this.name,
    required this.level,
    required this.currentHp,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.xpReward,
    required this.goldDrop,
    required this.hasBountyFlag,
    required this.isSlowed,
    required this.statusEffects,
    required this.bountyCost,
    required this.bountyBonus,
    required this.canAffordBounty,
  });

  final String id;
  final String name;
  final int level;
  final int currentHp;
  final int maxHp;
  final int atk;
  final int def;
  final int xpReward;
  final int goldDrop;
  final bool hasBountyFlag;
  final bool isSlowed;
  final List<StatusEffectSnapshot> statusEffects;
  final int bountyCost;
  final int bountyBonus;
  final bool canAffordBounty;
}

/// Narrow, throttled reactive view-model bridging [SimulationEngine] to Flutter UI.
class TownViewModel extends ChangeNotifier {
  /// Creates a view-model bound to [engine].
  TownViewModel(this._engine);

  final SimulationEngine _engine;

  SelectionType _selectionType = SelectionType.none;
  String? _selectedId;
  double _notifyAccumulator = 0.0;
  int _cameraResetSeq = 0;

  static const double _notifyIntervalSec = 0.1; // ~10 Hz UI refresh rate
  static const double _heroInspectIntervalSec = 0.05; // ~20 Hz smooth clock sweep

  /// Current Treasury gold balance.
  int get treasuryGold => _engine.treasuryGold;

  /// Current simulation speed (`0.0`, `1.0`, or `2.0`).
  double get timeScale => _engine.timeScale;

  /// Number of heroes currently active (not knocked out and not napping).
  int get activeHeroCount {
    return _engine.heroes.where((HeroEntity h) {
      return !h.isKnockedOut &&
          h.recoveryNapRemaining <= 0.0 &&
          !h.isCarriedByCart;
    }).length;
  }

  /// Number of heroes recovering from knockout or awaiting rescue.
  int get restingHeroCount {
    return _engine.heroes.where((HeroEntity h) {
      return h.isKnockedOut ||
          h.recoveryNapRemaining > 0.0 ||
          h.isCarriedByCart;
    }).length;
  }

  /// Current selection category.
  SelectionType get selectionType => _selectionType;

  /// Current selected entity ID, or `null`.
  String? get selectedId => _selectedId;

  /// Monotonically increasing token observed by the Flame camera for recentering.
  int get cameraResetSeq => _cameraResetSeq;

  /// Returns a read-only snapshot of the currently selected building, if any.
  BuildingSnapshot? get selectedBuilding {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return null;
    }
    final BuildingState? b = _engine.buildings[_selectedId];
    if (b == null) {
      return null;
    }
    final List<SkillResearchSnapshot> skills = _engine.config.skills
        .where((SkillDefinition s) => s.buildingId == b.id)
        .map((SkillDefinition s) {
      final bool researched = _engine.researchedSkillIds.contains(s.id);
      return SkillResearchSnapshot(
        id: s.id,
        name: s.name,
        minLevel: s.minLevel,
        researchCost: s.researchCost,
        heroBuyCost: s.heroBuyCost,
        isResearched: researched,
        canAfford: !researched && _engine.treasuryGold >= s.researchCost,
      );
    }).toList(growable: false);

    final List<BuildingOccupantSnapshot> occupants = _engine.heroes
        .where((HeroEntity h) => h.insideBuildingId == b.id)
        .map(
          (HeroEntity h) => BuildingOccupantSnapshot(
            heroId: h.id,
            name: h.name,
            role: h.role,
            level: h.level,
            hpFraction: h.hpRatio,
            statusText: h.statusText,
          ),
        )
        .toList(growable: false);

    return BuildingSnapshot(
      id: b.id,
      name: b.name,
      upgradeName: b.upgradeName,
      upgradeDescription: b.upgradeDescription,
      upgradeLevel: b.upgradeLevel,
      nextUpgradeCost: b.nextUpgradeCost,
      currentBonusPercent: b.totalBonus * 100.0,
      nextBonusPercent: b.nextBonus * 100.0,
      canAffordUpgrade: _engine.treasuryGold >= b.nextUpgradeCost,
      skills: skills,
      occupants: occupants,
    );
  }

  /// Returns a read-only snapshot of the currently selected hero, if any.
  HeroSnapshot? get selectedHero {
    if (_selectionType != SelectionType.hero || _selectedId == null) {
      return null;
    }
    HeroEntity? hero;
    for (final HeroEntity h in _engine.heroes) {
      if (h.id == _selectedId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      return null;
    }
    final HeroEntity resolvedHero = hero;
    final List<HeroSkillSnapshot> skills = resolvedHero.learnedSkills
        .map(
          (SkillDefinition s) => HeroSkillSnapshot(
            id: s.id,
            name: s.name,
            description: _describeSkill(s),
            cooldownTotalSec: s.cooldownSec,
            cooldownRemainingSec: resolvedHero.skillCooldowns[s.id] ?? 0.0,
          ),
        )
        .toList(growable: false);

    final List<HeroStatusEffectSnapshot> statusEffects =
        _collectHeroStatusEffects(hero);
    final HeroItemSlotSnapshot weaponSlot = _buildWeaponSlot(hero);
    final HeroItemSlotSnapshot armorSlot = _buildArmorSlot(hero);
    final HeroItemSlotSnapshot potionSlot = _buildPotionSlot(hero);

    return HeroSnapshot(
      id: hero.id,
      name: hero.name,
      role: hero.role,
      traitLabel: _formatTrait(hero.trait),
      level: hero.level,
      xp: hero.xp,
      xpToNextLevel: hero.xpToNextLevel,
      currentHp: hero.currentHp.round(),
      maxHp: hero.maxHp,
      currentMp: hero.currentMp.round(),
      maxMp: hero.maxMp,
      atk: hero.effectiveAtk,
      def: hero.effectiveDef,
      pocketGold: hero.pocketGold,
      potions: hero.potions,
      maxPotions: hero.maxPotions,
      weaponName: weaponSlot.name,
      armorName: armorSlot.name,
      weaponSlot: weaponSlot,
      armorSlot: armorSlot,
      potionSlot: potionSlot,
      learnedSkillNames: hero.learnedSkills
          .map((SkillDefinition s) => s.name)
          .toList(growable: false),
      skills: skills,
      statusEffects: statusEffects,
      state: hero.state,
      statusText: hero.statusText,
    );
  }

  /// Returns a read-only snapshot of the currently selected monster, if any.
  MonsterSnapshot? get selectedMonster {
    if (_selectionType != SelectionType.monster || _selectedId == null) {
      return null;
    }
    MonsterEntity? monster;
    for (final MonsterEntity m in _engine.monsters) {
      if (m.id == _selectedId && m.isAlive) {
        monster = m;
        break;
      }
    }
    if (monster == null) {
      return null;
    }
    final int cost = _engine.config.simulation.bountyFlagCost;
    final int bountyBonus = _engine.config.simulation.bountyBonusReward;
    return MonsterSnapshot(
      id: monster.id,
      name: monster.name,
      level: monster.level,
      currentHp: monster.currentHp.round(),
      maxHp: monster.maxHp,
      atk: monster.atk,
      def: monster.def,
      xpReward: monster.xpReward,
      goldDrop: monster.goldDrop,
      hasBountyFlag: monster.hasBountyFlag,
      isSlowed: monster.isSlowed,
      statusEffects: _collectMonsterStatusEffects(monster, bountyBonus),
      bountyCost: cost,
      bountyBonus: bountyBonus,
      canAffordBounty:
          !monster.hasBountyFlag && _engine.treasuryGold >= cost,
    );
  }

  /// Called by the Flame game loop after each frame update; throttles UI
  /// notifications to ~10 Hz and clears selection if a selected monster dies.
  void onSimulationTick(double rawDt) {
    if (_selectionType == SelectionType.monster && selectedMonster == null) {
      _selectionType = SelectionType.none;
      _selectedId = null;
      _notifyAccumulator = 0.0;
      notifyListeners();
      return;
    }
    _notifyAccumulator += rawDt;
    final double interval =
        (_selectionType == SelectionType.hero ||
                _selectionType == SelectionType.monster)
            ? _heroInspectIntervalSec
            : _notifyIntervalSec;
    if (_notifyAccumulator >= interval) {
      _notifyAccumulator = 0.0;
      notifyListeners();
    }
  }

  /// Selects a building by [buildingId].
  void selectBuilding(String buildingId) {
    _selectionType = SelectionType.building;
    _selectedId = buildingId;
    notifyListeners();
  }

  /// Selects a hero by [heroId].
  void selectHero(String heroId) {
    _selectionType = SelectionType.hero;
    _selectedId = heroId;
    notifyListeners();
  }

  /// Selects a monster by [monsterId].
  void selectMonster(String monsterId) {
    _selectionType = SelectionType.monster;
    _selectedId = monsterId;
    notifyListeners();
  }

  /// Clears the current drawer selection.
  void clearSelection() {
    if (_selectionType == SelectionType.none) {
      return;
    }
    _selectionType = SelectionType.none;
    _selectedId = null;
    notifyListeners();
  }

  /// Sets the simulation speed multiplier (`0.0`, `1.0`, `2.0`).
  void setTimeScale(double scale) {
    _engine.setTimeScale(scale);
    notifyListeners();
  }

  /// Upgrades the currently selected building if Treasury gold is sufficient.
  bool upgradeSelectedBuilding() {
    if (_selectionType != SelectionType.building || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.upgradeBuilding(_selectedId!);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Researches [skillId] at a Guild Hall if Treasury gold is sufficient.
  bool researchSkill(String skillId) {
    final bool ok = _engine.researchSkill(skillId);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Places a Priority Bounty Flag on the currently selected monster.
  bool placeBountyOnSelectedMonster() {
    if (_selectionType != SelectionType.monster || _selectedId == null) {
      return false;
    }
    final bool ok = _engine.placeBountyFlag(_selectedId!);
    if (ok) {
      notifyListeners();
    }
    return ok;
  }

  /// Triggers the Flame camera to recenter on the South Town Gate.
  void requestCameraRecenter() {
    _cameraResetSeq += 1;
    notifyListeners();
  }

  List<StatusEffectSnapshot> _collectMonsterStatusEffects(
    MonsterEntity monster,
    int bountyBonus,
  ) {
    final List<StatusEffectSnapshot> effects = <StatusEffectSnapshot>[];
    if (monster.isSlowed) {
      final int pct = (monster.slowMultiplier * 100.0).round();
      effects.add(
        StatusEffectSnapshot(
          id: 'frost_slow',
          name: 'Chilled',
          description:
              'Movement speed reduced by $pct% by Frost Nova.',
          isBuff: false,
          remainingSec: monster.slowRemaining,
          totalSec: SkillCatalog.frostNova.durationSec,
        ),
      );
    }
    if (monster.hasBountyFlag) {
      effects.add(
        StatusEffectSnapshot(
          id: 'bounty_marked',
          name: 'Priority Bounty',
          description:
              'Targeted by a Sovereign Bounty Flag. Heroes prioritize this '
              'monster for a +${bountyBonus}g kill bonus.',
          isBuff: false,
        ),
      );
    }
    if (monster.targetHeroId != null) {
      String targetName = 'a hero';
      for (final HeroEntity h in _engine.heroes) {
        if (h.id == monster.targetHeroId) {
          targetName = h.name;
          break;
        }
      }
      effects.add(
        StatusEffectSnapshot(
          id: 'engaged',
          name: 'In Combat',
          description: 'Actively attacking $targetName.',
          isBuff: false,
        ),
      );
    }
    return effects;
  }

  List<HeroStatusEffectSnapshot> _collectHeroStatusEffects(HeroEntity hero) {
    final List<HeroStatusEffectSnapshot> effects = <HeroStatusEffectSnapshot>[];
    if (hero.hasAegisAura) {
      final double warriorBonus =
          _engine.buildings['warriors_hall']?.totalBonus ?? 0.0;
      final double totalDur =
          SkillCatalog.aegisAura.durationSec * (1.0 + warriorBonus);
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'aegis_aura',
          name: 'Aegis Aura',
          description:
              'Reduces incoming combat damage by 35% while the cyan rune barrier holds.',
          isBuff: true,
          remainingSec: hero.aegisBuffRemaining,
          totalSec: totalDur,
        ),
      );
    }
    if (hero.levelUpPulseRemaining > 0.0) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'level_up_glow',
          name: 'Level Up Surge',
          description:
              'Recently leveled up! HP and MP were restored to full with boosted stats.',
          isBuff: true,
          remainingSec: hero.levelUpPulseRemaining,
          totalSec: 1.2,
        ),
      );
    }
    if (hero.isCarriedByCart) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'rescue_transit',
          name: 'Rescue Cart Transit',
          description:
              'Safely stowed in the invulnerable Inn Rescue Cart en route back to town.',
          isBuff: true,
        ),
      );
    } else if (hero.isKnockedOut) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'knocked_out',
          name: 'Knocked Out',
          description:
              'Surrendered at 0 HP. Monsters ignore this hero until the Inn Rescue Cart arrives.',
          isBuff: false,
        ),
      );
    }
    if (hero.recoveryNapRemaining > 0.0) {
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'recovery_nap',
          name: 'Recovery Nap',
          description:
              'Resting in an Inn bed with hot cocoa, recovering from knockout.',
          isBuff: false,
          remainingSec: hero.recoveryNapRemaining,
          totalSec: hero.recoveryNapTotal,
        ),
      );
    } else if (hero.state == HeroState.restAtInn && !hero.isKnockedOut) {
      effects.add(
        const HeroStatusEffectSnapshot(
          id: 'inn_rest',
          name: 'Inn Recovery',
          description:
              'Relaxing at the Inn & Cozy Tavern while HP and MP regenerate.',
          isBuff: true,
        ),
      );
    }
    if (hero.cozyBedsBonus > 0.0) {
      final String pct = (hero.cozyBedsBonus * 100.0).toStringAsFixed(1);
      effects.add(
        HeroStatusEffectSnapshot(
          id: 'cozy_beds',
          name: 'Cozy Beds Blessing',
          description:
              'Inn upgrade grants +$pct% max HP/MP and faster knockout recovery.',
          isBuff: true,
        ),
      );
    }
    return effects;
  }

  HeroItemSlotSnapshot _buildWeaponSlot(HeroEntity hero) {
    final ItemDefinition? wpn = hero.equippedWeapon;
    if (wpn == null) {
      final String starterName =
          hero.role == HeroRole.squire ? 'Training Blade' : 'Wooden Twig';
      return HeroItemSlotSnapshot(
        slotId: 'weapon',
        itemId: null,
        name: starterName,
        badgeText: 'Starter',
        description:
            'Basic starter gear (+0 ATK). Hero will purchase stronger weapons '
            'from the Weapon & Armor Smithy once enough loot is gathered.',
        isPopulated: false,
      );
    }
    return HeroItemSlotSnapshot(
      slotId: 'weapon',
      itemId: wpn.id,
      name: wpn.name,
      badgeText: '+${wpn.atkBonus} ATK',
      description:
          'Equipped Smithy weapon granting +${wpn.atkBonus} ATK '
          '(Lv.${wpn.minLevel}+ tier, worth ${wpn.price}g).',
      isPopulated: true,
    );
  }

  HeroItemSlotSnapshot _buildArmorSlot(HeroEntity hero) {
    final ItemDefinition? arm = hero.equippedArmor;
    if (arm == null) {
      return const HeroItemSlotSnapshot(
        slotId: 'armor',
        itemId: null,
        name: 'Cloth Tunic',
        badgeText: 'Starter',
        description:
            'Simple traveler tunic (+0 DEF). Armor upgrades unlock at Lv.2+ '
            'in the Weapon & Armor Smithy.',
        isPopulated: false,
      );
    }
    final List<String> stats = <String>[
      if (arm.hpBonus > 0) '+${arm.hpBonus} HP',
      if (arm.defBonus > 0) '+${arm.defBonus} DEF',
      if (arm.mpBonus > 0) '+${arm.mpBonus} MP',
    ];
    return HeroItemSlotSnapshot(
      slotId: 'armor',
      itemId: arm.id,
      name: arm.name,
      badgeText: stats.join(' • '),
      description:
          'Equipped Smithy armor granting ${stats.join(', ')} '
          '(Lv.${arm.minLevel}+ tier, worth ${arm.price}g).',
      isPopulated: true,
    );
  }

  HeroItemSlotSnapshot _buildPotionSlot(HeroEntity hero) {
    final double apothecaryBonus =
        _engine.buildings['apothecary']?.totalBonus ?? 0.0;
    final int healAmt = (40.0 * (1.0 + apothecaryBonus)).round();
    final int triggerPct = (hero.potionHpThreshold * 100.0).round();
    return HeroItemSlotSnapshot(
      slotId: 'potion',
      itemId: 'potion_minor_hp',
      name: 'Minor Health Vial',
      badgeText: '${hero.potions}/${hero.maxPotions}',
      description:
          'Restores $healAmt HP automatically in combat when HP drops below '
          '$triggerPct%. Restocked at the Alchemy Apothecary for 15g each.',
      isPopulated: hero.potions > 0,
      count: hero.potions,
      maxCount: hero.maxPotions,
    );
  }

  static String _describeSkill(SkillDefinition s) {
    if (s.id == SkillCatalog.aegisAura.id) {
      final int pct = (s.damageReduction * 100).round();
      return 'Projects a rotating rune barrier reducing incoming damage by '
          '$pct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.fireball.id) {
      final int pct = (s.atkMultiplier * 100).round();
      return 'Launches a blazing orb dealing $pct% ATK AoE damage in a '
          '${s.aoeRadiusPx.toStringAsFixed(0)}px radius '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    if (s.id == SkillCatalog.frostNova.id) {
      final int dmgPct = (s.atkMultiplier * 100).round();
      final int slowPct = (s.slowMultiplier * 100).round();
      return 'Erupts an icy burst dealing $dmgPct% ATK AoE damage in an '
          '${s.aoeRadiusPx.toStringAsFixed(0)}px radius and slowing enemies '
          'by $slowPct% for ${s.durationSec.toStringAsFixed(0)}s '
          '(${s.cooldownSec.toStringAsFixed(0)}s CD).';
    }
    return 'Active class skill (${s.cooldownSec.toStringAsFixed(0)}s cooldown).';
  }

  static String _formatTrait(PersonalityTrait trait) {
    return switch (trait) {
      PersonalityTrait.pennyPincher => 'Penny-Pincher',
      PersonalityTrait.dramaQueen => 'Drama Queen',
      PersonalityTrait.overconfident => 'Overconfident',
      PersonalityTrait.foodie => 'Foodie',
    };
  }
}
