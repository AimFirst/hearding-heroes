import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'dungeon_system.dart';
import 'economy_system.dart';
import 'models.dart';
import 'skill_tree.dart';

/// Deterministic daily finite-state-machine and gate pathfinder for heroes.
class HeroAiStateMachine {
  /// Creates the hero AI state machine.
  HeroAiStateMachine({
    required this.config,
    required this.combat,
    required this.economy,
    math.Random? random,
  }) : _random = random ?? math.Random(101);

  /// Validated game configuration.
  final GameConfig config;

  /// Combat evaluator and resolver.
  final CombatSystem combat;

  /// Town shop and tax helper.
  final EconomySystem economy;

  final math.Random _random;

  static const Map<PersonalityTrait, List<String>> _barkLines =
      <PersonalityTrait, List<String>>{
    PersonalityTrait.pennyPincher: <String>[
      'Every coin counts!',
      'Is that repair fee mandatory?',
    ],
    PersonalityTrait.dramaQueen: <String>[
      'A scratch! I am mortally wounded!',
      'Fetch the cart now!',
    ],
    PersonalityTrait.overconfident: <String>[
      'This wolf cannot touch me.',
      'Too easy!',
    ],
    PersonalityTrait.foodie: <String>[
      'Craving tavern roast...',
      'I fight better on full stew.',
    ],
  };

  /// Advances [hero] by [dt] seconds across its daily schedule FSM.
  void tickHero({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required List<MonsterEntity> monsters,
    required List<MonsterCamp> camps,
    required Set<String> unlockedItemIds,
    required Set<String> researchedSkillIds,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    int? activeTownGridSize,
    int charterStarRank = 1,
    List<HeroEntity> allHeroes = const <HeroEntity>[],
    List<DungeonPortalState> dungeonPortals = const <DungeonPortalState>[],
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    if (hero.state == HeroState.dungeonCombat) {
      // Driven deterministically inside DungeonSystem chamber combat.
      return;
    }

    hero.tickTimers(dt);

    if (hero.state == HeroState.knockedOut) {
      hero.velocity = Vector2.zero();
      return;
    }

    final int gridSize = activeTownGridSize ?? config.world.townGridSize;
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final BuildingState? smithy = buildings['weapon_smithy'];
    final BuildingState? apothecary = buildings['apothecary'];
    final BuildingState? bakery = buildings['cozy_bakery'];
    final BuildingState? royalTaxOffice = buildings['royal_tax_office'];
    final BuildingState? home = hero.homeBuildingId != null
        ? buildings[hero.homeBuildingId!]
        : null;
    if (home != null) {
      hero.housingRecoveryBonus = home.housingRecoveryBonus;
    }
    final String guildId = switch (hero.role) {
      HeroRole.squire => 'warriors_hall',
      HeroRole.apprentice => 'mages_tower',
      HeroRole.scout => 'scouts_lodge',
      HeroRole.acolyte => 'acolytes_chapel',
    };
    final BuildingState? guild = buildings[guildId];

    if (inn != null) {
      hero.cozyBedsBonus = inn.totalBonus;
    }

    switch (hero.state) {
      case HeroState.restAtInn:
        _tickRestAtLodging(
          hero,
          home ?? inn,
          gridSize,
          dt,
          skillBonuses: skillBonuses,
        );
      case HeroState.shopTown:
        _tickShopTown(
          hero: hero,
          buildings: buildings,
          apothecary: apothecary,
          smithy: smithy,
          bakery: bakery,
          royalTaxOffice: royalTaxOffice,
          skillTreeTaxBonus: skillBonuses.salesTaxBonus,
          unlockedItemIds: unlockedItemIds,
          gridSize: gridSize,
          charterStarRank: charterStarRank,
          dt: dt,
          getTreasury: getTreasury,
          setTreasury: setTreasury,
          events: events,
        );
      case HeroState.trainGuild:
        _tickTrainGuild(
          hero: hero,
          buildings: buildings,
          fallbackGuild: guild,
          smithy: smithy,
          royalTaxOffice: royalTaxOffice,
          skillTreeTaxBonus: skillBonuses.salesTaxBonus,
          researchedSkillIds: researchedSkillIds,
          gridSize: gridSize,
          dt: dt,
          getTreasury: getTreasury,
          setTreasury: setTreasury,
          events: events,
        );
      case HeroState.patrolHunt:
        _tickPatrolHunt(
          hero: hero,
          buildings: buildings,
          monsters: monsters,
          camps: camps,
          unlockedItemIds: unlockedItemIds,
          researchedSkillIds: researchedSkillIds,
          gridSize: gridSize,
          charterStarRank: charterStarRank,
          allHeroes: allHeroes,
          skillBonuses: skillBonuses,
          dt: dt,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
        );
      case HeroState.returnTown:
        _tickReturnTown(hero, home ?? inn, gridSize, dt);
      case HeroState.dungeonMuster:
        _tickDungeonMuster(hero, dungeonPortals, gridSize, dt);
      case HeroState.dungeonCombat:
      case HeroState.knockedOut:
        hero.velocity = Vector2.zero();
    }

    _maybeEmitPersonalityBark(hero, events);
  }

  void _tickRestAtLodging(
    HeroEntity hero,
    BuildingState? lodging,
    int gridSize,
    double dt, {
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
  }) {
    if (lodging != null &&
        hero.insideBuildingId != lodging.id &&
        hero.position.distanceTo(lodging.position) > 14.0) {
      hero.insideBuildingId = null;
      _moveWithTownGates(hero, lodging.position, gridSize, dt);
      hero.statusText = 'Heading to ${lodging.name}';
      return;
    }

    if (lodging != null) {
      hero.insideBuildingId = lodging.id;
    }
    hero.velocity = Vector2.zero();

    if (hero.recoveryNapRemaining > 0.0) {
      hero.recoveryNapRemaining = math.max(0.0, hero.recoveryNapRemaining - dt);
      final double progress = hero.recoveryNapTotal > 0.0
          ? 1.0 - (hero.recoveryNapRemaining / hero.recoveryNapTotal)
          : 1.0;
      hero.currentHp = math.max(hero.currentHp, hero.maxHp * progress);
      hero.currentMp = math.max(hero.currentMp, hero.maxMp * progress);
      hero.statusText =
          'Recovery nap (${hero.recoveryNapRemaining.ceil()}s)';
      return;
    }

    final double regenFactor = 0.35 *
        (1.0 +
            hero.cozyBedsBonus +
            hero.housingRecoveryBonus +
            skillBonuses.potionRecoveryBonus);
    hero.heal(hero.maxHp * regenFactor * dt);
    hero.currentMp = math.min(
      hero.maxMp.toDouble(),
      hero.currentMp + hero.maxMp * regenFactor * dt,
    );
    hero.statusText = lodging != null && lodging.kind == BuildingKind.residentialLot
        ? 'Resting at ${lodging.name}'
        : 'Resting at Inn';

    if (hero.buildingVisitRemaining <= 0.0 &&
        hero.currentHp >= hero.maxHp - 0.5 &&
        hero.currentMp >= hero.maxMp - 0.5) {
      hero.currentHp = hero.maxHp.toDouble();
      hero.currentMp = hero.maxMp.toDouble();
      hero.insideBuildingId = null;
      if (lodging != null) {
        hero.position = Vector2(lodging.position.x, lodging.position.y + 44.0);
      }
      hero.shopSubStep = 0;
      hero.state = HeroState.shopTown;
      hero.statusText = 'Browsing town shops';
    }
  }

  void _tickShopTown({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required BuildingState? apothecary,
    required BuildingState? smithy,
    required BuildingState? bakery,
    required BuildingState? royalTaxOffice,
    required double skillTreeTaxBonus,
    required Set<String> unlockedItemIds,
    required int gridSize,
    required int charterStarRank,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    final ItemDefinition? potionItem = _findPotionItem(
      hero,
      unlockedItemIds,
      charterStarRank,
    );

    // Sub-step 0: Visit Apothecary if potions are needed & affordable.
    if (hero.shopSubStep == 0) {
      if (apothecary != null && hero.insideBuildingId == apothecary.id) {
        hero.velocity = Vector2.zero();
        hero.statusText = 'Shopping at Apothecary';
        if (hero.buildingVisitRemaining > 0.0) {
          return;
        }
        if (potionItem != null && economy.needsPotions(hero, potionItem)) {
          final int bought = economy.buyPotions(
            hero: hero,
            potionItem: potionItem,
            unlockedItemIds: unlockedItemIds,
            smithy: smithy,
            royalTaxOffice: royalTaxOffice,
            skillTreeTaxBonus: skillTreeTaxBonus,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
          );
          if (bought > 0) {
            events.add(
              SimulationEvent(
                type: SimulationEventType.townPurchase,
                position: apothecary.position.clone(),
                value: bought * potionItem.price,
                text: '+$bought Vial',
                entityId: hero.id,
              ),
            );
          }
        }
        hero.insideBuildingId = null;
        hero.position =
            Vector2(apothecary.position.x, apothecary.position.y + 36.0);
        hero.shopSubStep = 1;
      } else if (potionItem != null &&
          apothecary != null &&
          economy.needsPotions(hero, potionItem)) {
        if (hero.position.distanceTo(apothecary.position) > 18.0) {
          _moveWithTownGates(hero, apothecary.position, gridSize, dt);
          hero.statusText = 'Visiting Apothecary';
          return;
        }
        hero.insideBuildingId = apothecary.id;
        hero.buildingVisitRemaining = 2.0;
        hero.velocity = Vector2.zero();
        hero.statusText = 'Shopping at Apothecary';
        return;
      } else {
        hero.shopSubStep = 1;
      }
    }

    // Sub-step 1: Visit Smithy for upgraded weapon/armor unless saving for a Promotion Crest.
    final bool savingForCrest = economy.isCareerGoalEligible(hero, buildings);
    if (hero.shopSubStep == 1) {
      final ItemDefinition? upgrade = savingForCrest
          ? null
          : economy.findBestAffordableEquipment(
              hero,
              config.items,
              unlockedItemIds: unlockedItemIds,
              charterStarRank: charterStarRank,
            );
      if (smithy != null && hero.insideBuildingId == smithy.id) {
        hero.velocity = Vector2.zero();
        hero.statusText = 'Fitting gear at Smithy';
        if (hero.buildingVisitRemaining > 0.0) {
          return;
        }
        if (upgrade != null &&
            economy.buyAndEquipItem(
              hero: hero,
              item: upgrade,
              unlockedItemIds: unlockedItemIds,
              smithy: smithy,
              royalTaxOffice: royalTaxOffice,
              skillTreeTaxBonus: skillTreeTaxBonus,
              getTreasury: getTreasury,
              setTreasury: setTreasury,
            )) {
          events.add(
            SimulationEvent(
              type: SimulationEventType.townPurchase,
              position: smithy.position.clone(),
              value: upgrade.price,
              text: upgrade.name,
              entityId: hero.id,
            ),
          );
        }
        hero.insideBuildingId = null;
        hero.position = Vector2(smithy.position.x, smithy.position.y + 36.0);
        hero.shopSubStep = 2;
      } else if (upgrade != null && smithy != null) {
        if (hero.position.distanceTo(smithy.position) > 18.0) {
          _moveWithTownGates(hero, smithy.position, gridSize, dt);
          hero.statusText = 'Shopping at Smithy';
          return;
        }
        hero.insideBuildingId = smithy.id;
        hero.buildingVisitRemaining = 2.5;
        hero.velocity = Vector2.zero();
        hero.statusText = 'Fitting gear at Smithy';
        return;
      } else {
        hero.shopSubStep = 2;
      }
    }

    // Sub-step 2: Visit Cozy Bakery for haste pastry (skipped if saving for Crest).
    final ItemDefinition? pastry = bakery != null && !savingForCrest
        ? economy.findBestAffordablePastry(
            hero,
            config.items,
            unlockedItemIds: unlockedItemIds,
            charterStarRank: charterStarRank,
          )
        : null;
    if (bakery != null && hero.insideBuildingId == bakery.id) {
      hero.velocity = Vector2.zero();
      hero.statusText = 'Snack break at Cozy Bakery';
      if (hero.buildingVisitRemaining > 0.0) {
        return;
      }
      if (pastry != null &&
          economy.buyPastry(
            hero: hero,
            pastry: pastry,
            unlockedItemIds: unlockedItemIds,
            bakery: bakery,
            smithy: smithy,
            royalTaxOffice: royalTaxOffice,
            skillTreeTaxBonus: skillTreeTaxBonus,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
          )) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.pastryConsumed,
            position: bakery.position.clone(),
            value: pastry.price,
            text: pastry.name,
            entityId: hero.id,
          ),
        );
      }
      hero.insideBuildingId = null;
      hero.position = Vector2(bakery.position.x, bakery.position.y + 36.0);
    } else if (pastry != null && bakery != null) {
      if (hero.position.distanceTo(bakery.position) > 18.0) {
        _moveWithTownGates(hero, bakery.position, gridSize, dt);
        hero.statusText = 'Visiting Cozy Bakery';
        return;
      }
      hero.insideBuildingId = bakery.id;
      hero.buildingVisitRemaining = 1.6;
      hero.velocity = Vector2.zero();
      hero.statusText = 'Snack break at Cozy Bakery';
      return;
    }

    _tryClaimOrUpgradeHome(
      hero: hero,
      buildings: buildings,
      smithy: smithy,
      charterStarRank: charterStarRank,
      getTreasury: getTreasury,
      setTreasury: setTreasury,
      events: events,
    );

    hero.state = HeroState.trainGuild;
    hero.statusText = 'Checking Guild Hall';
  }

  void _tryClaimOrUpgradeHome({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required BuildingState? smithy,
    required int charterStarRank,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    if (hero.homeBuildingId == null &&
        hero.pocketGold >= EconomySystem.cottageBuildCost) {
      for (final BuildingState b in buildings.values) {
        if (b.kind == BuildingKind.residentialLot &&
            b.housingTier == HousingTier.emptyLot) {
          if (economy.claimResidentialLot(
            hero: hero,
            lot: b,
            smithy: smithy,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
          )) {
            events.add(
              SimulationEvent(
                type: SimulationEventType.houseBuilt,
                position: b.position.clone(),
                value: EconomySystem.cottageBuildCost,
                text: b.name,
                entityId: b.id,
              ),
            );
          }
          break;
        }
      }
    } else if (hero.homeBuildingId != null &&
        charterStarRank >= 4 &&
        hero.level >= 15 &&
        hero.pocketGold >= EconomySystem.manorUpgradeCost) {
      final BuildingState? home = buildings[hero.homeBuildingId];
      if (home != null &&
          home.housingTier == HousingTier.cottage &&
          economy.upgradeCottageToManor(
            hero: hero,
            lot: home,
            charterStarRank: charterStarRank,
            smithy: smithy,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
          )) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.houseUpgraded,
            position: home.position.clone(),
            value: EconomySystem.manorUpgradeCost,
            text: home.name,
            entityId: home.id,
          ),
        );
      }
    }
  }

  void _tickTrainGuild({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required BuildingState? fallbackGuild,
    required BuildingState? smithy,
    required BuildingState? royalTaxOffice,
    required double skillTreeTaxBonus,
    required Set<String> researchedSkillIds,
    required int gridSize,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    // 1. Prioritize Career Promotion Crest if hero met all requirements & gold.
    if (economy.canPurchaseCareerGoal(hero, buildings)) {
      final ClassEvolutionDefinition targetDef =
          ClassEvolutionCatalog.byId(hero.careerGoalClassId!);
      final BuildingState? specHall = targetDef.requiredBuildingId != null
          ? buildings[targetDef.requiredBuildingId!]
          : fallbackGuild;
      if (specHall != null && hero.insideBuildingId == specHall.id) {
        hero.velocity = Vector2.zero();
        hero.statusText = 'Promoting to ${targetDef.displayName}';
        if (hero.buildingVisitRemaining > 0.0) {
          return;
        }
        if (economy.buyPromotionCrest(
          hero: hero,
          buildings: buildings,
          smithy: smithy,
          royalTaxOffice: royalTaxOffice,
          skillTreeTaxBonus: skillTreeTaxBonus,
          getTreasury: getTreasury,
          setTreasury: setTreasury,
        )) {
          events.add(
            SimulationEvent(
              type: SimulationEventType.heroPromoted,
              position: specHall.position.clone(),
              value: targetDef.tier,
              text: 'PROMOTED: ${targetDef.displayName}!',
              entityId: hero.id,
            ),
          );
        }
        hero.insideBuildingId = null;
        hero.position = Vector2(specHall.position.x, specHall.position.y + 36.0);
      } else if (specHall != null) {
        if (hero.position.distanceTo(specHall.position) > 18.0) {
          _moveWithTownGates(hero, specHall.position, gridSize, dt);
          hero.statusText = 'Heading to ${specHall.name}';
          return;
        }
        hero.insideBuildingId = specHall.id;
        hero.buildingVisitRemaining = 2.4;
        hero.velocity = Vector2.zero();
        hero.statusText = 'Promoting to ${targetDef.displayName}';
        return;
      }
    }

    // 2. Otherwise check Guild Hall or Specialization Hall for unlearned skills.
    final SkillDefinition? skill = economy.findBestAffordableSkill(
      hero,
      config.skills,
      researchedSkillIds,
      buildings: buildings,
    );
    final BuildingState? skillHall =
        skill != null ? (buildings[skill.buildingId] ?? fallbackGuild) : fallbackGuild;
    if (skillHall != null && hero.insideBuildingId == skillHall.id) {
      hero.velocity = Vector2.zero();
      hero.statusText = 'Training at ${skillHall.name}';
      if (hero.buildingVisitRemaining > 0.0) {
        return;
      }
      if (skill != null &&
          economy.buySkill(
            hero: hero,
            skill: skill,
            researchedSkillIds: researchedSkillIds,
            smithy: smithy,
            royalTaxOffice: royalTaxOffice,
            skillTreeTaxBonus: skillTreeTaxBonus,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
            buildings: buildings,
          )) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.townPurchase,
            position: skillHall.position.clone(),
            value: skill.heroBuyCost,
            text: 'Learned ${skill.name}',
            entityId: hero.id,
          ),
        );
      }
      hero.insideBuildingId = null;
      hero.position = Vector2(skillHall.position.x, skillHall.position.y + 36.0);
    } else if (skill != null && skillHall != null) {
      if (hero.position.distanceTo(skillHall.position) > 18.0) {
        _moveWithTownGates(hero, skillHall.position, gridSize, dt);
        hero.statusText = 'Heading to ${skillHall.name}';
        return;
      }
      hero.insideBuildingId = skillHall.id;
      hero.buildingVisitRemaining = 3.0;
      hero.velocity = Vector2.zero();
      hero.statusText = 'Training at ${skillHall.name}';
      return;
    }

    hero.goldEarnedThisTrip = 0;
    hero.targetMonsterId = null;
    hero.targetCampId = null;
    hero.state = HeroState.patrolHunt;
    hero.statusText = 'Marching to Perimeter Wilds';
  }

  void _tickPatrolHunt({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required List<MonsterEntity> monsters,
    required List<MonsterCamp> camps,
    required Set<String> unlockedItemIds,
    required Set<String> researchedSkillIds,
    required int gridSize,
    required int charterStarRank,
    required List<HeroEntity> allHeroes,
    required SkillTreeBonuses skillBonuses,
    required double dt,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    final List<MonsterEntity> living =
        monsters.where((MonsterEntity m) => m.isAlive).toList(growable: false);

    // Check bag gold / affordable town upgrade return condition.
    double nearestDist = double.infinity;
    for (final MonsterEntity m in living) {
      final double d = hero.position.distanceTo(m.position);
      if (d < nearestDist) {
        nearestDist = d;
      }
    }
    final bool canShopNow = hero.goldEarnedThisTrip >= 15 &&
        economy.hasAnyAffordableTownPurchase(
          hero: hero,
          items: config.items,
          skills: config.skills,
          unlockedItemIds: unlockedItemIds,
          researchedSkillIds: researchedSkillIds,
          buildings: buildings,
          charterStarRank: charterStarRank,
          hasBakery: buildings.containsKey('cozy_bakery'),
        );
    if (hero.goldEarnedThisTrip >= config.simulation.bagReturnThresholdGold ||
        (canShopNow && nearestDist > 120.0)) {
      hero.targetMonsterId = null;
      hero.state = HeroState.returnTown;
      hero.statusText = 'Returning with loot';
      return;
    }

    final MonsterEntity? target = _selectHuntTarget(hero, living);
    if (target == null) {
      // Wait just outside South Gate or at nearest unlocked camp while respawning.
      final MonsterCamp? activeCamp =
          camps.where((MonsterCamp c) => c.isUnlocked).firstOrNull;
      final Vector2 south = config.world.southGateForGrid(gridSize);
      final Vector2 rallyPoint = activeCamp != null
          ? activeCamp.position
          : Vector2(south.x, south.y + 72.0);
      _moveWithTownGates(hero, rallyPoint, gridSize, dt);
      hero.statusText = 'Patrolling Perimeter Wilds';
      return;
    }

    hero.targetMonsterId = target.id;
    hero.targetCampId = target.campId;

    // If hero is still inside town and target is outside, route cleanly via gate.
    final bool heroInside =
        config.world.isInsideTownForGrid(hero.position, gridSize);
    final bool targetInside =
        config.world.isInsideTownForGrid(target.position, gridSize);
    if (heroInside != targetInside) {
      _moveWithTownGates(hero, target.position, gridSize, dt);
      hero.statusText = 'Heading toward ${target.name}';
      return;
    }

    final CombatAction action = CombatSystem.evaluateHeroAction(
      hero,
      living,
      dt,
      allies: allHeroes,
    );

    if (action.type == CombatActionType.flee) {
      hero.targetMonsterId = null;
      hero.state = HeroState.returnTown;
      hero.statusText = 'Retreating to Town';
      return;
    }

    // If moving toward a distant target outside town and the direct path cuts
    // across the walled town enclosure, steer around the nearest outside corner.
    if (action.type == CombatActionType.moveToTarget && !heroInside) {
      final Vector2? corner = _waypointAroundTownWalls(
        hero.position,
        target.position,
        config.world,
        gridSize,
      );
      if (corner != null) {
        final Vector2 prev = hero.position.clone();
        hero.position.moveToward(corner, hero.effectiveMoveSpeed * dt);
        if (dt > 1e-6) {
          hero.velocity = (hero.position - prev) * (1.0 / dt);
        }
        hero.statusText = 'Heading toward ${target.name}';
        return;
      }
    }

    final double potionBonus = buildings['apothecary']?.totalBonus ?? 0.0;
    final double warriorBonus = buildings['warriors_hall']?.totalBonus ?? 0.0;
    final double mageBonus = buildings['mages_tower']?.totalBonus ?? 0.0;
    final double scoutBonus = buildings['scouts_lodge']?.totalBonus ?? 0.0;
    final double acolyteBonus = buildings['acolytes_chapel']?.totalBonus ?? 0.0;
    final ItemDefinition? bestPotion = economy.findBestUnlockedPotion(
      hero,
      config.items,
      unlockedItemIds: unlockedItemIds,
      charterStarRank: charterStarRank,
    );

    if (action.type == CombatActionType.basicAttack ||
        action.type == CombatActionType.castSkill) {
      hero.statusText = 'Fighting ${target.name}';
    } else if (action.type == CombatActionType.castAllySkill) {
      hero.statusText = 'Supporting allies';
    } else if (action.type == CombatActionType.followAlly) {
      hero.statusText = 'Regrouping with allies';
    } else if (action.type == CombatActionType.kiteBackward) {
      hero.statusText = 'Kiting ${target.name}';
    } else if (action.type == CombatActionType.moveToTarget) {
      hero.statusText = 'Engaging ${target.name}';
    }

    combat.executeHeroCombatAction(
      hero: hero,
      action: action,
      allMonsters: monsters,
      skillById: <String, SkillDefinition>{
        for (final SkillDefinition s in config.skills) s.id: s,
      },
      worldWidth: config.world.width,
      worldHeight: config.world.height,
      dt: dt,
      potionPotencyBonus: potionBonus,
      warriorSkillBonus: warriorBonus,
      mageSpellBonus: mageBonus,
      scoutSkillBonus: scoutBonus,
      acolyteSkillBonus: acolyteBonus,
      potionBaseHeal: bestPotion?.healAmount ?? 40,
      allHeroes: allHeroes,
      skillBonuses: skillBonuses,
      events: events,
      onMonsterDefeated: onMonsterDefeated,
      onHeroKnockedOut: onHeroKnockedOut,
    );
  }

  void _tickDungeonMuster(
    HeroEntity hero,
    List<DungeonPortalState> dungeonPortals,
    int gridSize,
    double dt,
  ) {
    DungeonPortalState? targetPortal;
    for (final DungeonPortalState p in dungeonPortals) {
      if (p.config.id == hero.activeDungeonId) {
        targetPortal = p;
        break;
      }
    }
    if (targetPortal == null || targetPortal.status != DungeonStatus.mustering) {
      hero.activeDungeonId = null;
      hero.state = HeroState.returnTown;
      return;
    }
    if (hero.position.distanceTo(targetPortal.position) <= 44.0) {
      hero.velocity = Vector2.zero();
      hero.statusText = 'Ready at ${targetPortal.config.name}';
      return;
    }
    _moveWithTownGates(hero, targetPortal.position, gridSize, dt);
    hero.statusText = 'Muster: ${targetPortal.config.name}';
  }

  void _tickReturnTown(
    HeroEntity hero,
    BuildingState? lodging,
    int gridSize,
    double dt,
  ) {
    final Vector2 dest = lodging?.position ?? config.world.townCenter;
    hero.statusText = lodging != null && lodging.kind == BuildingKind.residentialLot
        ? 'Returning home'
        : 'Returning to Inn';
    if (hero.position.distanceTo(dest) <= 14.0) {
      hero.velocity = Vector2.zero();
      hero.state = HeroState.restAtInn;
      hero.insideBuildingId = lodging?.id;
      hero.buildingVisitRemaining = 2.0;
      hero.statusText = 'Resting at ${lodging?.name ?? 'Inn'}';
      return;
    }
    _moveWithTownGates(hero, dest, gridSize, dt);
  }

  MonsterEntity? _selectHuntTarget(
    HeroEntity hero,
    List<MonsterEntity> living,
  ) {
    if (living.isEmpty) {
      return null;
    }

    // 1. Priority Bounty Flag always takes precedence.
    MonsterEntity? bestBounty;
    double bestBountyDist = double.infinity;
    for (final MonsterEntity m in living) {
      if (!m.hasBountyFlag) {
        continue;
      }
      final double d = hero.position.distanceTo(m.position);
      if (d < bestBountyDist) {
        bestBountyDist = d;
        bestBounty = m;
      }
    }
    if (bestBounty != null) {
      return bestBounty;
    }

    // 2. Keep locked target if still alive.
    if (hero.targetMonsterId != null) {
      for (final MonsterEntity m in living) {
        if (m.id == hero.targetMonsterId) {
          return m;
        }
      }
    }

    // 3. Nearest level-appropriate monster (within +2 levels, fallback any).
    MonsterEntity? bestSuitable;
    double bestSuitableDist = double.infinity;
    MonsterEntity? bestAny;
    double bestAnyDist = double.infinity;
    for (final MonsterEntity m in living) {
      final double d = hero.position.distanceTo(m.position);
      if (d < bestAnyDist) {
        bestAnyDist = d;
        bestAny = m;
      }
      if (m.level <= hero.level + 2 && d < bestSuitableDist) {
        bestSuitableDist = d;
        bestSuitable = m;
      }
    }
    return bestSuitable ?? bestAny;
  }

  void _moveWithTownGates(
    HeroEntity hero,
    Vector2 destination,
    int gridSize,
    double dt,
  ) {
    final WorldConfig w = config.world;
    final bool heroInside = w.isInsideTownForGrid(hero.position, gridSize);
    final bool destInside = w.isInsideTownForGrid(destination, gridSize);
    final double speed = hero.effectiveMoveSpeed;

    Vector2 waypoint = destination;
    if (heroInside != destInside) {
      final Vector2 south = w.southGateForGrid(gridSize);
      final Vector2 east = w.eastGateForGrid(gridSize);
      final double southCost =
          hero.position.distanceTo(south) + south.distanceTo(destination);
      final double eastCost =
          hero.position.distanceTo(east) + east.distanceTo(destination);
      final bool useSouth = southCost <= eastCost;
      final Vector2 gate = useSouth ? south : east;
      // Offset 36px across the wall boundary so the hero clears the gate.
      final double crossOffset = heroInside ? 36.0 : -36.0;
      waypoint = useSouth
          ? Vector2(gate.x, gate.y + crossOffset)
          : Vector2(gate.x + crossOffset, gate.y);
    } else if (!heroInside) {
      final Vector2? corner = _waypointAroundTownWalls(
        hero.position,
        destination,
        w,
        gridSize,
      );
      if (corner != null) {
        waypoint = corner;
      }
    }

    final Vector2 prev = hero.position.clone();
    hero.position.moveToward(waypoint, speed * dt);
    if (dt > 1e-6) {
      hero.velocity = (hero.position - prev) * (1.0 / dt);
    }
  }

  /// Returns an outside-wall corner waypoint if the straight line from [from]
  /// to [to] crosses the walled town enclosure, or `null` if unobstructed.
  Vector2? _waypointAroundTownWalls(
    Vector2 from,
    Vector2 to,
    WorldConfig w,
    int gridSize,
  ) {
    final double minX = w.minXForGrid(gridSize);
    final double maxX = w.maxXForGrid(gridSize);
    final double minY = w.minYForGrid(gridSize);
    final double maxY = w.maxYForGrid(gridSize);
    if (!_segmentIntersectsRect(
      from,
      to,
      minX - 4.0,
      minY - 4.0,
      maxX + 4.0,
      maxY + 4.0,
    )) {
      return null;
    }

    const double pad = 32.0;
    if (from.y >= maxY) {
      return to.x < w.townCenter.x
          ? Vector2(minX - pad, maxY + pad)
          : Vector2(maxX + pad, maxY + pad);
    }
    if (from.y <= minY) {
      return to.x < w.townCenter.x
          ? Vector2(minX - pad, minY - pad)
          : Vector2(maxX + pad, minY - pad);
    }
    if (from.x >= maxX) {
      return to.y < w.townCenter.y
          ? Vector2(maxX + pad, minY - pad)
          : Vector2(maxX + pad, maxY + pad);
    }
    return to.y < w.townCenter.y
        ? Vector2(minX - pad, minY - pad)
        : Vector2(minX - pad, maxY + pad);
  }

  bool _segmentIntersectsRect(
    Vector2 p0,
    Vector2 p1,
    double minX,
    double minY,
    double maxX,
    double maxY,
  ) {
    final double dx = p1.x - p0.x;
    final double dy = p1.y - p0.y;
    double tMin = 0.0;
    double tMax = 1.0;

    bool clip(double p, double q) {
      if (p.abs() < 1e-9) {
        return q >= 0.0;
      }
      final double r = q / p;
      if (p < 0.0) {
        if (r > tMax) {
          return false;
        }
        if (r > tMin) {
          tMin = r;
        }
      } else {
        if (r < tMin) {
          return false;
        }
        if (r < tMax) {
          tMax = r;
        }
      }
      return true;
    }

    if (!clip(-dx, p0.x - minX)) return false;
    if (!clip(dx, maxX - p0.x)) return false;
    if (!clip(-dy, p0.y - minY)) return false;
    if (!clip(dy, maxY - p0.y)) return false;
    return tMin <= tMax;
  }

  ItemDefinition? _findPotionItem(
    HeroEntity hero,
    Set<String> unlockedItemIds,
    int charterStarRank,
  ) {
    return economy.findBestAffordablePotion(
      hero,
      config.items,
      unlockedItemIds: unlockedItemIds,
      charterStarRank: charterStarRank,
    );
  }

  void _maybeEmitPersonalityBark(HeroEntity hero, List<SimulationEvent> events) {
    if (hero.barkCooldown > 0.0) {
      return;
    }
    final bool trigger = switch (hero.trait) {
      PersonalityTrait.pennyPincher => hero.state == HeroState.shopTown,
      PersonalityTrait.dramaQueen =>
        hero.hpRatio < 0.65 || hero.state == HeroState.knockedOut,
      PersonalityTrait.overconfident => hero.state == HeroState.patrolHunt,
      PersonalityTrait.foodie => hero.state == HeroState.restAtInn,
    };
    if (!trigger) {
      return;
    }
    final List<String> lines = _barkLines[hero.trait] ?? const <String>[];
    if (lines.isEmpty) {
      return;
    }
    final String line = lines[_random.nextInt(lines.length)];
    hero.barkCooldown = 14.0 + _random.nextDouble() * 6.0;
    events.add(
      SimulationEvent(
        type: SimulationEventType.speechBark,
        position: hero.position.clone(),
        text: line,
        entityId: hero.id,
      ),
    );
  }
}
