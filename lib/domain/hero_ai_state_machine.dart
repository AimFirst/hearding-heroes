import 'dart:math' as math;

import 'combat_system.dart';
import 'config.dart';
import 'economy_system.dart';
import 'models.dart';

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
    required Set<String> researchedSkillIds,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
  }) {
    hero.tickTimers(dt);

    if (hero.state == HeroState.knockedOut) {
      hero.velocity = Vector2.zero();
      return;
    }

    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final BuildingState? smithy = buildings['weapon_smithy'];
    final BuildingState? apothecary = buildings['apothecary'];
    final String guildId =
        hero.role == HeroRole.squire ? 'warriors_hall' : 'mages_tower';
    final BuildingState? guild = buildings[guildId];

    if (inn != null) {
      hero.cozyBedsBonus = inn.totalBonus;
    }

    switch (hero.state) {
      case HeroState.restAtInn:
        _tickRestAtInn(hero, inn, dt);
      case HeroState.shopTown:
        _tickShopTown(
          hero: hero,
          apothecary: apothecary,
          smithy: smithy,
          dt: dt,
          getTreasury: getTreasury,
          setTreasury: setTreasury,
          events: events,
        );
      case HeroState.trainGuild:
        _tickTrainGuild(
          hero: hero,
          guild: guild,
          smithy: smithy,
          researchedSkillIds: researchedSkillIds,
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
          researchedSkillIds: researchedSkillIds,
          dt: dt,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
        );
      case HeroState.returnTown:
        _tickReturnTown(hero, inn, dt);
      case HeroState.knockedOut:
        hero.velocity = Vector2.zero();
    }

    _maybeEmitPersonalityBark(hero, events);
  }

  void _tickRestAtInn(HeroEntity hero, BuildingState? inn, double dt) {
    if (inn != null &&
        hero.insideBuildingId != inn.id &&
        hero.position.distanceTo(inn.position) > 14.0) {
      hero.insideBuildingId = null;
      _moveWithTownGates(hero, inn.position, dt);
      hero.statusText = 'Heading to Inn';
      return;
    }

    if (inn != null) {
      hero.insideBuildingId = inn.id;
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

    final double regenFactor = 0.35 * (1.0 + hero.cozyBedsBonus);
    hero.heal(hero.maxHp * regenFactor * dt);
    hero.currentMp = math.min(
      hero.maxMp.toDouble(),
      hero.currentMp + hero.maxMp * regenFactor * dt,
    );
    hero.statusText = 'Resting at Inn';

    if (hero.buildingVisitRemaining <= 0.0 &&
        hero.currentHp >= hero.maxHp - 0.5 &&
        hero.currentMp >= hero.maxMp - 0.5) {
      hero.currentHp = hero.maxHp.toDouble();
      hero.currentMp = hero.maxMp.toDouble();
      hero.insideBuildingId = null;
      if (inn != null) {
        hero.position = Vector2(inn.position.x, inn.position.y + 44.0);
      }
      hero.shopSubStep = 0;
      hero.state = HeroState.shopTown;
      hero.statusText = 'Browsing town shops';
    }
  }

  void _tickShopTown({
    required HeroEntity hero,
    required BuildingState? apothecary,
    required BuildingState? smithy,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    final ItemDefinition? potionItem = _findPotionItem();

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
            smithy: smithy,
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
          _moveWithTownGates(hero, apothecary.position, dt);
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

    // Sub-step 1: Visit Smithy for upgraded weapon/armor if affordable.
    final ItemDefinition? upgrade =
        economy.findBestAffordableEquipment(hero, config.items);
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
            smithy: smithy,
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
    } else if (upgrade != null && smithy != null) {
      if (hero.position.distanceTo(smithy.position) > 18.0) {
        _moveWithTownGates(hero, smithy.position, dt);
        hero.statusText = 'Shopping at Smithy';
        return;
      }
      hero.insideBuildingId = smithy.id;
      hero.buildingVisitRemaining = 2.5;
      hero.velocity = Vector2.zero();
      hero.statusText = 'Fitting gear at Smithy';
      return;
    }

    hero.state = HeroState.trainGuild;
    hero.statusText = 'Checking Guild Hall';
  }

  void _tickTrainGuild({
    required HeroEntity hero,
    required BuildingState? guild,
    required BuildingState? smithy,
    required Set<String> researchedSkillIds,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    final SkillDefinition? skill = economy.findBestAffordableSkill(
      hero,
      config.skills,
      researchedSkillIds,
    );
    if (guild != null && hero.insideBuildingId == guild.id) {
      hero.velocity = Vector2.zero();
      hero.statusText = 'Training at ${guild.name}';
      if (hero.buildingVisitRemaining > 0.0) {
        return;
      }
      if (skill != null &&
          economy.buySkill(
            hero: hero,
            skill: skill,
            researchedSkillIds: researchedSkillIds,
            smithy: smithy,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
          )) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.townPurchase,
            position: guild.position.clone(),
            value: skill.heroBuyCost,
            text: 'Learned ${skill.name}',
            entityId: hero.id,
          ),
        );
      }
      hero.insideBuildingId = null;
      hero.position = Vector2(guild.position.x, guild.position.y + 36.0);
    } else if (skill != null && guild != null) {
      if (hero.position.distanceTo(guild.position) > 18.0) {
        _moveWithTownGates(hero, guild.position, dt);
        hero.statusText = 'Heading to ${guild.name}';
        return;
      }
      hero.insideBuildingId = guild.id;
      hero.buildingVisitRemaining = 3.0;
      hero.velocity = Vector2.zero();
      hero.statusText = 'Training at ${guild.name}';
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
    required Set<String> researchedSkillIds,
    required double dt,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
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
          researchedSkillIds: researchedSkillIds,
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
      // Wait just outside South Gate or at nearest camp while monsters respawn.
      final Vector2 rallyPoint = camps.isNotEmpty
          ? camps.first.position
          : Vector2(config.world.southGate.x, config.world.southGate.y + 72.0);
      _moveWithTownGates(hero, rallyPoint, dt);
      hero.statusText = 'Patrolling Perimeter Wilds';
      return;
    }

    hero.targetMonsterId = target.id;
    hero.targetCampId = target.campId;

    // If hero is still inside town and target is outside, route cleanly via gate.
    final bool heroInside = config.world.isInsideTown(hero.position);
    final bool targetInside = config.world.isInsideTown(target.position);
    if (heroInside != targetInside) {
      _moveWithTownGates(hero, target.position, dt);
      hero.statusText = 'Heading toward ${target.name}';
      return;
    }

    final CombatAction action = CombatSystem.evaluateHeroAction(
      hero,
      living,
      dt,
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
      );
      if (corner != null) {
        final Vector2 prev = hero.position.clone();
        hero.position.moveToward(corner, hero.moveSpeed * dt);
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

    if (action.type == CombatActionType.basicAttack ||
        action.type == CombatActionType.castSkill) {
      hero.statusText = 'Fighting ${target.name}';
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
      events: events,
      onMonsterDefeated: onMonsterDefeated,
    );
  }

  void _tickReturnTown(HeroEntity hero, BuildingState? inn, double dt) {
    final Vector2 dest = inn?.position ?? config.world.townCenter;
    hero.statusText = 'Returning to Inn';
    if (hero.position.distanceTo(dest) <= 14.0) {
      hero.velocity = Vector2.zero();
      hero.state = HeroState.restAtInn;
      hero.insideBuildingId = inn?.id;
      hero.buildingVisitRemaining = 2.0;
      hero.statusText = 'Resting at Inn';
      return;
    }
    _moveWithTownGates(hero, dest, dt);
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

  void _moveWithTownGates(HeroEntity hero, Vector2 destination, double dt) {
    final WorldConfig w = config.world;
    final bool heroInside = w.isInsideTown(hero.position);
    final bool destInside = w.isInsideTown(destination);

    Vector2 waypoint = destination;
    if (heroInside != destInside) {
      final Vector2 south = w.southGate;
      final Vector2 east = w.eastGate;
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
      );
      if (corner != null) {
        waypoint = corner;
      }
    }

    final Vector2 prev = hero.position.clone();
    hero.position.moveToward(waypoint, hero.moveSpeed * dt);
    if (dt > 1e-6) {
      hero.velocity = (hero.position - prev) * (1.0 / dt);
    }
  }

  /// Returns an outside-wall corner waypoint if the straight line from [from]
  /// to [to] crosses the walled town enclosure, or `null` if unobstructed.
  Vector2? _waypointAroundTownWalls(Vector2 from, Vector2 to, WorldConfig w) {
    if (!_segmentIntersectsRect(
      from,
      to,
      w.townMinX - 4.0,
      w.townMinY - 4.0,
      w.townMaxX + 4.0,
      w.townMaxY + 4.0,
    )) {
      return null;
    }

    const double pad = 32.0;
    if (from.y >= w.townMaxY) {
      return to.x < w.townCenter.x
          ? Vector2(w.townMinX - pad, w.townMaxY + pad)
          : Vector2(w.townMaxX + pad, w.townMaxY + pad);
    }
    if (from.y <= w.townMinY) {
      return to.x < w.townCenter.x
          ? Vector2(w.townMinX - pad, w.townMinY - pad)
          : Vector2(w.townMaxX + pad, w.townMinY - pad);
    }
    if (from.x >= w.townMaxX) {
      return to.y < w.townCenter.y
          ? Vector2(w.townMaxX + pad, w.townMinY - pad)
          : Vector2(w.townMaxX + pad, w.townMaxY + pad);
    }
    return to.y < w.townCenter.y
        ? Vector2(w.townMinX - pad, w.townMinY - pad)
        : Vector2(w.townMinX - pad, w.townMaxY + pad);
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

  ItemDefinition? _findPotionItem() {
    for (final ItemDefinition item in config.items) {
      if (item.type == ItemType.consumable) {
        return item;
      }
    }
    return null;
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
