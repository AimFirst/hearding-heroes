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
    required this.learnedSkillNames,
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
  final List<String> learnedSkillNames;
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
      weaponName: hero.equippedWeapon?.name ?? 'Training Fists',
      armorName: hero.equippedArmor?.name ?? 'Cloth Tunic',
      learnedSkillNames: hero.learnedSkills
          .map((SkillDefinition s) => s.name)
          .toList(growable: false),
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
      bountyCost: cost,
      bountyBonus: _engine.config.simulation.bountyBonusReward,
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
    if (_notifyAccumulator >= _notifyIntervalSec) {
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

  static String _formatTrait(PersonalityTrait trait) {
    return switch (trait) {
      PersonalityTrait.pennyPincher => 'Penny-Pincher',
      PersonalityTrait.dramaQueen => 'Drama Queen',
      PersonalityTrait.overconfident => 'Overconfident',
      PersonalityTrait.foodie => 'Foodie',
    };
  }
}
