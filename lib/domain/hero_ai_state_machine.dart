import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'dungeon_system.dart';
import 'economy_system.dart';
import 'models.dart';
import 'skill_tree.dart';
import 'town_layout.dart';
import 'town_navigation.dart';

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

  static const double _doorwayArrivalRadius = 20.0;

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
    double extraSalesTaxBonus = 0.0,
    double bagThresholdMultiplier = 1.0,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    if (hero.state == HeroState.dungeonCombat) {
      // Driven deterministically inside DungeonSystem chamber combat.
      return;
    }

    hero.tickTimers(dt);

    if (hero.state == HeroState.knockedOut) {
      hero.partyRallyWaitSec = 0.0;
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

    // Automatically rally eligible heroes to defend against an active Frontier Siege.
    final MonsterEntity? siegeTarget = _findActiveSiegeTarget(hero, monsters);
    if (siegeTarget != null &&
        !hero.isCarriedByCart &&
        !hero.isInDungeon &&
        hero.recoveryNapRemaining <= 0.0) {
      final bool shouldRally = switch (hero.state) {
        HeroState.shopTown || HeroState.trainGuild => hero.hpRatio >= 0.40,
        HeroState.returnTown => hero.hpRatio >= 0.55,
        HeroState.restAtInn => hero.hpRatio >= 0.70,
        _ => false,
      };
      if (shouldRally) {
        if (hero.isInsideBuilding) {
          final BuildingState? curBuilding = buildings[hero.insideBuildingId!];
          if (curBuilding != null) {
            _exitBuilding(hero, curBuilding);
          } else {
            hero.insideBuildingId = null;
          }
        }
        hero.buildingVisitRemaining = 0.0;
        hero.state = HeroState.patrolHunt;
        hero.targetMonsterId = siegeTarget.id;
        hero.statusText = 'Defending town!';
      }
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
          skillTreeTaxBonus: skillBonuses.salesTaxBonus + extraSalesTaxBonus,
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
          skillTreeTaxBonus: skillBonuses.salesTaxBonus + extraSalesTaxBonus,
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
          bagThresholdMultiplier: bagThresholdMultiplier,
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

  Vector2 _doorwayFor(BuildingState building) {
    final String? pid = building.plotId;
    if (pid != null) {
      final TownPlot? plot = TownLayoutCatalog.byId(pid);
      if (plot != null) {
        return plot.doorwayPosition(
          config.world.townCenter.x,
          config.world.townCenter.y,
        );
      }
    }
    final double halfH = building.padHeight > 0.0
        ? building.padHeight / 2.0
        : (building.footprintHeightTiles * config.world.tileSize) / 2.0;
    return Vector2(building.position.x, building.position.y + halfH + 8.0);
  }

  void _enterBuilding(HeroEntity hero, BuildingState building) {
    final Vector2 door = _doorwayFor(building);
    hero.position = door;
    hero.insideBuildingId = building.id;
    hero.velocity = Vector2.zero();
    building.doorGlowRemaining = 0.45;
  }

  void _exitBuilding(HeroEntity hero, BuildingState building) {
    hero.insideBuildingId = null;
    hero.position = _doorwayFor(building);
    hero.doorTransitionRemaining = 0.28;
    building.doorGlowRemaining = 0.45;
  }

  void _tickRestAtLodging(
    HeroEntity hero,
    BuildingState? lodging,
    int gridSize,
    double dt, {
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
  }) {
    final Vector2? door = lodging != null ? _doorwayFor(lodging) : null;
    if (lodging != null &&
        door != null &&
        hero.insideBuildingId != lodging.id &&
        hero.position.distanceTo(door) > _doorwayArrivalRadius) {
      hero.insideBuildingId = null;
      _moveWithTownGates(hero, door, gridSize, dt);
      hero.statusText = 'Heading to ${lodging.name}';
      return;
    }

    if (lodging != null && hero.insideBuildingId != lodging.id) {
      _enterBuilding(hero, lodging);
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
            hero.quirkRecoverySpeedBonus +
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
      if (lodging != null) {
        _exitBuilding(hero, lodging);
      } else {
        hero.insideBuildingId = null;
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
        _exitBuilding(hero, apothecary);
        hero.shopSubStep = 1;
      } else if (potionItem != null &&
          apothecary != null &&
          economy.needsPotions(hero, potionItem)) {
        final Vector2 door = _doorwayFor(apothecary);
        if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
          _moveWithTownGates(hero, door, gridSize, dt);
          hero.statusText = 'Visiting Apothecary';
          return;
        }
        _enterBuilding(hero, apothecary);
        hero.buildingVisitRemaining = 2.0;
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
        _exitBuilding(hero, smithy);
        hero.shopSubStep = 2;
      } else if (upgrade != null && smithy != null) {
        final Vector2 door = _doorwayFor(smithy);
        if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
          _moveWithTownGates(hero, door, gridSize, dt);
          hero.statusText = 'Shopping at Smithy';
          return;
        }
        _enterBuilding(hero, smithy);
        hero.buildingVisitRemaining = 2.5;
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
      _exitBuilding(hero, bakery);
    } else if (pastry != null && bakery != null) {
      final Vector2 door = _doorwayFor(bakery);
      if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
        _moveWithTownGates(hero, door, gridSize, dt);
        hero.statusText = 'Visiting Cozy Bakery';
        return;
      }
      _enterBuilding(hero, bakery);
      hero.buildingVisitRemaining = 1.6;
      hero.statusText = 'Snack break at Cozy Bakery';
      return;
    }

    // Sub-step 3: Visit Enchanter's Workshop for an upgraded Charm.
    final BuildingState? enchanter = buildings['enchanters_workshop'];
    final ItemDefinition? charm = enchanter != null && !savingForCrest
        ? economy.findBestAffordableCharm(
            hero,
            config.items,
            unlockedItemIds: unlockedItemIds,
            charterStarRank: charterStarRank,
          )
        : null;
    if (enchanter != null && hero.insideBuildingId == enchanter.id) {
      hero.velocity = Vector2.zero();
      hero.statusText = 'Attuning charm at Enchanter';
      if (hero.buildingVisitRemaining > 0.0) {
        return;
      }
      if (charm != null &&
          economy.buyCharm(
            hero: hero,
            charm: charm,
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
            position: enchanter.position.clone(),
            value: charm.price,
            text: charm.name,
            entityId: hero.id,
          ),
        );
      }
      _exitBuilding(hero, enchanter);
    } else if (charm != null && enchanter != null) {
      final Vector2 door = _doorwayFor(enchanter);
      if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
        _moveWithTownGates(hero, door, gridSize, dt);
        hero.statusText = "Visiting Enchanter's Workshop";
        return;
      }
      _enterBuilding(hero, enchanter);
      hero.buildingVisitRemaining = 1.8;
      hero.statusText = 'Attuning charm at Enchanter';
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
        _exitBuilding(hero, specHall);
      } else if (specHall != null) {
        final Vector2 door = _doorwayFor(specHall);
        if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
          _moveWithTownGates(hero, door, gridSize, dt);
          hero.statusText = 'Heading to ${specHall.name}';
          return;
        }
        _enterBuilding(hero, specHall);
        hero.buildingVisitRemaining = 2.4;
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
      _exitBuilding(hero, skillHall);
    } else if (skill != null && skillHall != null) {
      final Vector2 door = _doorwayFor(skillHall);
      if (hero.position.distanceTo(door) > _doorwayArrivalRadius) {
        _moveWithTownGates(hero, door, gridSize, dt);
        hero.statusText = 'Heading to ${skillHall.name}';
        return;
      }
      _enterBuilding(hero, skillHall);
      hero.buildingVisitRemaining = 3.0;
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
    required double bagThresholdMultiplier,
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
    final bool siegeActive =
        living.any((MonsterEntity m) => m.isSiegeBoss || m.isSiegeUnit);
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
          hasEnchanter: buildings.containsKey('enchanters_workshop'),
        );
    final double effectiveBagThreshold =
        config.simulation.bagReturnThresholdGold * bagThresholdMultiplier;
    if (!siegeActive &&
        (hero.goldEarnedThisTrip >= effectiveBagThreshold ||
            (canShopNow && nearestDist > 120.0))) {
      hero.targetMonsterId = null;
      hero.state = HeroState.returnTown;
      hero.statusText = 'Returning with loot';
      // Synced Town Return: nearby squadmates with >=55% bag return together.
      if (hero.partyId != null) {
        final double syncMinGold =
            effectiveBagThreshold * AdventuringPartyCatalog.syncedReturnBagRatio;
        for (final HeroEntity mate in allHeroes) {
          if (mate.id == hero.id ||
              mate.partyId != hero.partyId ||
              mate.isKnockedOut ||
              mate.state != HeroState.patrolHunt) {
            continue;
          }
          if (hero.position.distanceTo(mate.position) <=
                  AdventuringPartyCatalog.syncedReturnRadiusPx &&
              mate.goldEarnedThisTrip >= syncMinGold) {
            mate.targetMonsterId = null;
            mate.state = HeroState.returnTown;
            mate.statusText = 'Returning with squad';
          }
        }
      }
      return;
    }

    final MonsterEntity? target = _selectHuntTarget(hero, living, allHeroes);
    if (target == null) {
      // Spread idle heroes across level-appropriate unlocked camps while respawning.
      MonsterCamp? activeCamp;
      double bestScore = double.infinity;
      for (final MonsterCamp c in camps) {
        if (!c.isUnlocked) {
          continue;
        }
        final int campLevel = config.monsters[c.monsterId]?.level ?? 1;
        final double levelGap = (campLevel - hero.level).abs().toDouble();
        final double hashSpread = ((hero.id.hashCode ^ c.id.hashCode) & 0x7) * 0.45;
        final double score = levelGap + hashSpread;
        if (score < bestScore) {
          bestScore = score;
          activeCamp = c;
        }
      }
      final Vector2 south = config.world.southGateForGrid(gridSize);
      final Vector2 rallyPoint = activeCamp != null
          ? activeCamp.position
          : Vector2(south.x, south.y + 72.0);
      _moveWithTownGates(
        hero,
        rallyPoint,
        gridSize,
        dt,
        followScenicTrail: activeCamp != null,
      );
      hero.statusText = 'Patrolling Perimeter Wilds';
      return;
    }

    hero.targetMonsterId = target.id;
    hero.targetCampId = target.campId;

    // If hero is still inside town and target is outside, briefly rally at the
    // gate for ready squadmates (capped at 5s) before crossing via the gate.
    final bool heroInside =
        config.world.isInsideTownForGrid(hero.position, gridSize);
    final bool targetInside =
        config.world.isInsideTownForGrid(target.position, gridSize);
    if (hero.partyId != null && !siegeActive && heroInside && !targetInside) {
      bool mateAlreadyOut = false;
      bool matePreparing = false;
      for (final HeroEntity other in allHeroes) {
        if (other.id == hero.id ||
            other.partyId != hero.partyId ||
            other.isKnockedOut ||
            other.isInDungeon) {
          continue;
        }
        if (other.state == HeroState.patrolHunt &&
            !config.world.isInsideTownForGrid(other.position, gridSize)) {
          mateAlreadyOut = true;
          break;
        }
        if (other.state == HeroState.shopTown ||
            other.state == HeroState.trainGuild ||
            (other.state == HeroState.restAtInn &&
                other.recoveryNapRemaining <= 0.0)) {
          matePreparing = true;
        }
      }
      if (!mateAlreadyOut &&
          matePreparing &&
          hero.partyRallyWaitSec < AdventuringPartyCatalog.gateRallyMaxSec) {
        hero.partyRallyWaitSec += dt;
        final CardinalGate gate = TownNavigation.chooseBestGate(
          hero.position,
          target.position,
          config.world,
          gridSize,
        );
        final double half = config.world.halfExtentForGrid(gridSize);
        final Vector2 center = config.world.townCenter;
        final double inset = math.max(48.0, half - 38.0);
        final Vector2 waitPoint = switch (gate) {
          CardinalGate.north => Vector2(center.x, center.y - inset),
          CardinalGate.south => Vector2(center.x, center.y + inset),
          CardinalGate.east => Vector2(center.x + inset, center.y),
          CardinalGate.west => Vector2(center.x - inset, center.y),
        };
        final AdventuringPartyDefinition? partyDef =
            AdventuringPartyCatalog.byId(hero.partyId);
        if (hero.position.distanceTo(waitPoint) > 24.0) {
          _moveWithTownGates(hero, waitPoint, gridSize, dt);
        } else {
          hero.velocity = Vector2.zero();
        }
        hero.statusText =
            'Waiting for ${partyDef?.shortName ?? 'party'} squad';
        return;
      }
    }
    // Pace-Matching March: when traveling outside combat, faster squadmates
    // slow down so slower trailing squadmates stay in a cohesive pack.
    double marchSpeedScale = 1.0;
    if (hero.partyId != null && !siegeActive && !heroInside) {
      final double targetDist = hero.position.distanceTo(target.position);
      if (targetDist > math.max(hero.effectiveAttackRange + 40.0, 140.0)) {
        for (final HeroEntity mate in allHeroes) {
          if (mate.id == hero.id ||
              mate.partyId != hero.partyId ||
              mate.isKnockedOut ||
              mate.state != HeroState.patrolHunt ||
              mate.isInsideBuilding) {
            continue;
          }
          final double mateDistToHero = hero.position.distanceTo(mate.position);
          final double mateDistToTarget =
              mate.position.distanceTo(target.position);
          if (mateDistToHero >
                  AdventuringPartyCatalog.paceMatchLeadThresholdPx &&
              mateDistToHero <= 340.0 &&
              mateDistToTarget > targetDist + 25.0) {
            marchSpeedScale = AdventuringPartyCatalog.paceMatchSpeedFactor;
            break;
          }
        }
      }
    }

    if (heroInside != targetInside) {
      _moveWithTownGates(
        hero,
        target.position,
        gridSize,
        dt,
        followScenicTrail: true,
        speedScale: marchSpeedScale,
      );
      hero.statusText = 'Heading toward ${target.name}';
      return;
    }

    final CombatAction action = CombatSystem.evaluateHeroAction(
      hero,
      living,
      dt,
      allies: allHeroes,
      worldWidth: config.world.width,
      worldHeight: config.world.height,
      world: config.world,
      activeTownGridSize: gridSize,
    );

    if (action.type == CombatActionType.flee) {
      hero.targetMonsterId = null;
      hero.state = HeroState.returnTown;
      hero.statusText = 'Retreating to Town';
      return;
    }

    // If moving toward a distant target outside town and the direct path cuts
    // across the walled town enclosure, route cleanly around outside corners.
    if (action.type == CombatActionType.moveToTarget && !heroInside) {
      final List<Vector2> outerRoute = TownNavigation.computeOutsideRoute(
        hero.position,
        target.position,
        config.world,
        gridSize,
      );
      if (outerRoute.length > 1) {
        final Vector2 corner = outerRoute.first;
        final Vector2 prev = hero.position.clone();
        hero.position.moveToward(
          corner,
          hero.effectiveMoveSpeed * marchSpeedScale * dt,
        );
        hero.position = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: hero.position,
          world: config.world,
          gridSize: gridSize,
          allowGatePassage: false,
        );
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

    final double effCombatDt =
        action.type == CombatActionType.moveToTarget ? dt * marchSpeedScale : dt;
    combat.executeHeroCombatAction(
      hero: hero,
      action: action,
      allMonsters: monsters,
      skillById: <String, SkillDefinition>{
        for (final SkillDefinition s in config.skills) s.id: s,
      },
      worldWidth: config.world.width,
      worldHeight: config.world.height,
      dt: effCombatDt,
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
      world: config.world,
      activeTownGridSize: gridSize,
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
    _moveWithTownGates(
      hero,
      targetPortal.position,
      gridSize,
      dt,
      followScenicTrail: true,
      isDungeonRoad: true,
    );
    hero.statusText = 'Muster: ${targetPortal.config.name}';
  }

  void _tickReturnTown(
    HeroEntity hero,
    BuildingState? lodging,
    int gridSize,
    double dt,
  ) {
    final Vector2 dest =
        lodging != null ? _doorwayFor(lodging) : config.world.townCenter;
    hero.statusText = lodging != null && lodging.kind == BuildingKind.residentialLot
        ? 'Returning home'
        : 'Returning to Inn';
    if (hero.position.distanceTo(dest) <= _doorwayArrivalRadius) {
      if (lodging != null) {
        _enterBuilding(hero, lodging);
      } else {
        hero.velocity = Vector2.zero();
        hero.insideBuildingId = null;
      }
      hero.state = HeroState.restAtInn;
      hero.partyRallyWaitSec = 0.0;
      hero.buildingVisitRemaining = 2.0;
      hero.statusText = 'Resting at ${lodging?.name ?? 'Inn'}';
      return;
    }
    _moveWithTownGates(hero, dest, gridSize, dt);
  }

  MonsterEntity? _findActiveSiegeTarget(
    HeroEntity hero,
    List<MonsterEntity> monsters,
  ) {
    MonsterEntity? boss;
    MonsterEntity? nearestEscort;
    double bestDist = double.infinity;
    for (final MonsterEntity m in monsters) {
      if (!m.isAlive) {
        continue;
      }
      if (m.isSiegeBoss) {
        boss = m;
        break;
      }
      if (m.isSiegeUnit) {
        final double d = hero.position.distanceTo(m.position);
        if (d < bestDist) {
          bestDist = d;
          nearestEscort = m;
        }
      }
    }
    return boss ?? nearestEscort;
  }

  MonsterEntity? _selectHuntTarget(
    HeroEntity hero,
    List<MonsterEntity> living,
    List<HeroEntity> allHeroes,
  ) {
    if (living.isEmpty) {
      return null;
    }

    // 1. Frontier Siege invaders always take top defense priority (preferring
    //    any bounty-flagged siege unit first).
    MonsterEntity? bestSiege;
    bool bestSiegeBounty = false;
    double bestSiegeDist = double.infinity;
    for (final MonsterEntity m in living) {
      if (!m.isSiegeBoss && !m.isSiegeUnit) {
        continue;
      }
      final double d = hero.position.distanceTo(m.position);
      final bool isBounty = m.hasBountyFlag;
      if (bestSiege == null ||
          (isBounty && !bestSiegeBounty) ||
          (isBounty == bestSiegeBounty && d < bestSiegeDist)) {
        bestSiege = m;
        bestSiegeBounty = isBounty;
        bestSiegeDist = d;
      }
    }
    if (bestSiege != null) {
      return bestSiege;
    }

    // 2. Priority Bounty Flag on wilds targets.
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

    // 2.5. Shared Target Anchor for Cozy Adventuring Parties: join a living
    //      squadmate's active camp/target so the party roams together.
    if (hero.partyId != null) {
      MonsterEntity? mateExactTarget;
      MonsterEntity? mateCampTarget;
      double bestMateCampDist = double.infinity;
      for (final HeroEntity mate in allHeroes) {
        if (mate.id == hero.id ||
            mate.partyId != hero.partyId ||
            mate.isKnockedOut ||
            mate.state != HeroState.patrolHunt) {
          continue;
        }
        if (mate.targetMonsterId != null) {
          for (final MonsterEntity m in living) {
            if (m.id == mate.targetMonsterId) {
              mateExactTarget ??= m;
              break;
            }
          }
        }
        if (mate.targetCampId != null) {
          for (final MonsterEntity m in living) {
            if (m.campId != mate.targetCampId) {
              continue;
            }
            final double d = hero.position.distanceTo(m.position);
            if (d < bestMateCampDist) {
              bestMateCampDist = d;
              mateCampTarget = m;
            }
          }
        }
      }
      if (mateCampTarget != null) {
        return mateCampTarget;
      }
      if (mateExactTarget != null) {
        return mateExactTarget;
      }
    }

    // 3. Keep locked target if still alive and either already close or not
    //    heavily dogpiled by distant heroes.
    MonsterEntity? lockedTarget;
    if (hero.targetMonsterId != null) {
      for (final MonsterEntity m in living) {
        if (m.id == hero.targetMonsterId) {
          final double lockDist = hero.position.distanceTo(m.position);
          if (lockDist <= 180.0) {
            return m;
          }
          int otherLockers = 0;
          for (final HeroEntity other in allHeroes) {
            if (other.id != hero.id &&
                !other.isKnockedOut &&
                other.state == HeroState.patrolHunt &&
                other.targetMonsterId == m.id) {
              otherLockers += 1;
            }
          }
          if (otherLockers < 2) {
            return m;
          }
          lockedTarget = m;
          break;
        }
      }
    }

    // 4. Scored wilds selection: prefer level-appropriate mobs and spread
    //    large rosters across multiple camps instead of dogpiling one target.
    MonsterEntity? bestTarget;
    double bestScore = double.infinity;
    double lockedScore = double.infinity;
    for (final MonsterEntity m in living) {
      final double dist = hero.position.distanceTo(m.position);
      final int underLevel = (hero.level - 3) - m.level;
      final int overLevel = m.level - (hero.level + 3);
      final double levelPenalty = (underLevel > 0 ? underLevel * 380.0 : 0.0) +
          (overLevel > 0 ? overLevel * 520.0 : 0.0);

      int sameMonsterCount = 0;
      int sameCampCount = 0;
      bool mateTargetingCamp = false;
      for (final HeroEntity other in allHeroes) {
        if (other.id == hero.id ||
            other.isKnockedOut ||
            other.state != HeroState.patrolHunt) {
          continue;
        }
        final bool sameParty =
            hero.partyId != null && other.partyId == hero.partyId;
        if (sameParty) {
          if (other.targetCampId == m.campId) {
            mateTargetingCamp = true;
          }
          continue;
        }
        if (other.targetMonsterId == m.id) {
          sameMonsterCount += 1;
        }
        if (other.targetCampId == m.campId) {
          sameCampCount += 1;
        }
      }
      final double crowdPenalty = sameMonsterCount * 420.0 +
          sameCampCount * (m.isElite ? 90.0 : 220.0);
      final double cohesionBonus = mateTargetingCamp ? -220.0 : 0.0;
      final double score = dist + levelPenalty + crowdPenalty + cohesionBonus;
      if (lockedTarget != null && m.id == lockedTarget.id) {
        lockedScore = score;
      }
      if (score < bestScore) {
        bestScore = score;
        bestTarget = m;
      }
    }
    if (lockedTarget != null &&
        bestTarget != null &&
        bestTarget.id != lockedTarget.id &&
        bestScore + 180.0 >= lockedScore) {
      return lockedTarget;
    }
    return bestTarget;
  }

  void _moveWithTownGates(
    HeroEntity hero,
    Vector2 destination,
    int gridSize,
    double dt, {
    bool followScenicTrail = false,
    bool isDungeonRoad = false,
    double speedScale = 1.0,
  }) {
    final double speed = hero.effectiveMoveSpeed * speedScale;
    final Vector2 waypoint = followScenicTrail
        ? TownNavigation.trailFollowingWaypoint(
            from: hero.position,
            destination: destination,
            world: config.world,
            gridSize: gridSize,
            isDungeonRoad: isDungeonRoad,
          )
        : TownNavigation.computeNextMoveWaypoint(
            from: hero.position,
            to: destination,
            world: config.world,
            gridSize: gridSize,
          );
    final Vector2 prev = hero.position.clone();
    final Vector2 candidate = hero.position.clone()
      ..moveToward(waypoint, speed * dt);
    hero.position = TownNavigation.resolveWallCollision(
      prevPos: prev,
      desiredPos: candidate,
      world: config.world,
      gridSize: gridSize,
      allowGatePassage: true,
    );
    if (dt > 1e-6) {
      hero.velocity = (hero.position - prev) * (1.0 / dt);
    }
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
    final List<String> lines =
        (hero.mythicDef != null && hero.mythicDef!.customBarks.isNotEmpty)
            ? hero.mythicDef!.customBarks
            : (_barkLines[hero.trait] ?? const <String>[]);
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
