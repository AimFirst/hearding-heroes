import 'dart:math' as math;

import 'models.dart';

/// Decision output produced by [CombatSystem.evaluateHeroAction].
class CombatAction {
  /// Creates a combat decision.
  const CombatAction({
    required this.type,
    this.targetMonsterId,
    this.targetHeroId,
    this.skillId,
    this.moveDirection,
  });

  /// Returns an idle decision when no living enemies remain.
  factory CombatAction.idle() => const CombatAction(type: CombatActionType.idle);

  /// Chosen tactical action.
  final CombatActionType type;

  /// Target monster ID, if applicable.
  final String? targetMonsterId;

  /// Target allied hero ID for support heals/buffs, if applicable.
  final String? targetHeroId;

  /// Skill ID to cast when [type] is [CombatActionType.castSkill] or
  /// [CombatActionType.castAllySkill].
  final String? skillId;

  /// Normalized movement direction when moving or kiting.
  final Vector2? moveDirection;
}

/// Polymorphic strategy contract for hero combat AI roles (OCP/LSP).
abstract class CombatRoleStrategy {
  /// Const base constructor for role strategies.
  const CombatRoleStrategy();

  /// Evaluates the hero's immediate combat action against [livingEnemies].
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
  });

  /// Picks the nearest living enemy (prioritizing [hero.targetMonsterId] if valid).
  MonsterEntity selectNearestEnemy(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
  ) {
    if (hero.targetMonsterId != null) {
      for (final MonsterEntity enemy in livingEnemies) {
        if (enemy.id == hero.targetMonsterId && enemy.isAlive) {
          return enemy;
        }
      }
    }
    MonsterEntity best = livingEnemies.first;
    double bestDist = hero.position.distanceTo(best.position);
    for (int i = 1; i < livingEnemies.length; i++) {
      final MonsterEntity candidate = livingEnemies[i];
      final double d = hero.position.distanceTo(candidate.position);
      if (d < bestDist) {
        best = candidate;
        bestDist = d;
      }
    }
    return best;
  }
}

/// Tactical combat AI for frontline vanguards (Squires).
class FrontlineVanguardStrategy extends CombatRoleStrategy {
  /// Creates the frontline vanguard strategy.
  const FrontlineVanguardStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }
    if (hero.isSkillReady(SkillCatalog.aegisAura.id) &&
        !hero.hasAegisAura &&
        dist <= 140.0) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: SkillCatalog.aegisAura.id,
      );
    }
    if (dist <= hero.attackRange) {
      return CombatAction(
        type: CombatActionType.basicAttack,
        targetMonsterId: target.id,
      );
    }
    final Vector2 dir = (target.position - hero.position).normalized();
    return CombatAction(
      type: CombatActionType.moveToTarget,
      targetMonsterId: target.id,
      moveDirection: dir,
    );
  }
}

/// Tactical combat AI for backline kiting strikers (Apprentices & Scouts).
class BacklineStrikerStrategy extends CombatRoleStrategy {
  /// Creates the backline striker strategy.
  const BacklineStrikerStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }

    // Step back if any enemy closes inside the kiting safety buffer (72px).
    MonsterEntity closest = target;
    double closestDist = dist;
    for (final MonsterEntity enemy in livingEnemies) {
      final double d = hero.position.distanceTo(enemy.position);
      if (d < closestDist) {
        closest = enemy;
        closestDist = d;
      }
    }
    if (hero.kiteMinDistance > 0.0 && closestDist < hero.kiteMinDistance) {
      Vector2 away = (hero.position - closest.position).normalized();
      if (away.length <= 1e-6) {
        away = Vector2(0.0, -1.0);
      }
      if (hero.isSkillReady(SkillCatalog.evasiveRoll.id)) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: closest.id,
          skillId: SkillCatalog.evasiveRoll.id,
          moveDirection: away,
        );
      }
      return CombatAction(
        type: CombatActionType.kiteBackward,
        targetMonsterId: closest.id,
        moveDirection: away,
      );
    }

    if (dist <= hero.attackRange) {
      int nearbyCount = 0;
      for (final MonsterEntity enemy in livingEnemies) {
        if (hero.position.distanceTo(enemy.position) <= hero.attackRange) {
          nearbyCount++;
        }
      }
      if (hero.isSkillReady(SkillCatalog.frostNova.id) &&
          (nearbyCount >= 2 || !target.isSlowed)) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.frostNova.id,
        );
      }
      if (hero.isSkillReady(SkillCatalog.fireball.id)) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.fireball.id,
        );
      }
      if (hero.isSkillReady(SkillCatalog.markedTarget.id) && !target.isMarked) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.markedTarget.id,
        );
      }
      if (hero.isSkillReady(SkillCatalog.piercingVolley.id)) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.piercingVolley.id,
        );
      }
      return CombatAction(
        type: CombatActionType.basicAttack,
        targetMonsterId: target.id,
      );
    }

    final Vector2 dir = (target.position - hero.position).normalized();
    return CombatAction(
      type: CombatActionType.moveToTarget,
      targetMonsterId: target.id,
      moveDirection: dir,
    );
  }
}

/// Tactical combat AI for backline healers and buffers (Acolytes).
class BacklineSupportStrategy extends CombatRoleStrategy {
  /// Creates the backline support strategy.
  const BacklineSupportStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }

    // 1. Prioritize Sunbeam Heal for any active ally (including self) below 65% HP.
    final List<HeroEntity> nearbyAllies = allies
        .where(
          (HeroEntity a) =>
              !a.isKnockedOut &&
              !a.isInsideBuilding &&
              !a.isCarriedByCart &&
              hero.position.distanceTo(a.position) <= 230.0,
        )
        .toList(growable: false);
    final List<HeroEntity> healPool =
        nearbyAllies.isNotEmpty ? nearbyAllies : <HeroEntity>[hero];

    if (hero.isSkillReady(SkillCatalog.sunbeamHeal.id)) {
      HeroEntity? mostInjured;
      double lowestRatio = 0.65;
      for (final HeroEntity ally in healPool) {
        if (ally.hpRatio < lowestRatio) {
          lowestRatio = ally.hpRatio;
          mostInjured = ally;
        }
      }
      if (mostInjured != null) {
        return CombatAction(
          type: CombatActionType.castAllySkill,
          targetHeroId: mostInjured.id,
          skillId: SkillCatalog.sunbeamHeal.id,
        );
      }
    }

    // 2. Keep backline kiting distance if enemy gets inside 64px.
    MonsterEntity closest = target;
    double closestDist = dist;
    for (final MonsterEntity enemy in livingEnemies) {
      final double d = hero.position.distanceTo(enemy.position);
      if (d < closestDist) {
        closest = enemy;
        closestDist = d;
      }
    }
    if (hero.kiteMinDistance > 0.0 && closestDist < hero.kiteMinDistance) {
      Vector2 away = (hero.position - closest.position).normalized();
      if (away.length <= 1e-6) {
        away = Vector2(0.0, -1.0);
      }
      return CombatAction(
        type: CombatActionType.kiteBackward,
        targetMonsterId: closest.id,
        moveDirection: away,
      );
    }

    // 3. Cast Sanctuary Ward or Blessing of Haste on an active combat ally.
    if (hero.isSkillReady(SkillCatalog.sanctuaryWard.id)) {
      HeroEntity? needsWard;
      for (final HeroEntity ally in healPool) {
        if (!ally.hasSanctuaryWard && ally.hpRatio < 0.80) {
          needsWard = ally;
          break;
        }
      }
      if (needsWard != null) {
        return CombatAction(
          type: CombatActionType.castAllySkill,
          targetHeroId: needsWard.id,
          skillId: SkillCatalog.sanctuaryWard.id,
        );
      }
    }
    if (hero.isSkillReady(SkillCatalog.blessingOfHaste.id)) {
      HeroEntity? needsHaste;
      for (final HeroEntity ally in healPool) {
        if (ally.id != hero.id && !ally.hasHasteBuff) {
          needsHaste = ally;
          break;
        }
      }
      needsHaste ??= !hero.hasHasteBuff ? hero : null;
      if (needsHaste != null) {
        return CombatAction(
          type: CombatActionType.castAllySkill,
          targetHeroId: needsHaste.id,
          skillId: SkillCatalog.blessingOfHaste.id,
        );
      }
    }

    // 4. Trail a frontline companion if far behind, else smite nearest enemy.
    HeroEntity? vanguard;
    for (final HeroEntity a in nearbyAllies) {
      if (a.id != hero.id && a.state == HeroState.patrolHunt) {
        vanguard = a;
        break;
      }
    }
    if (vanguard != null && hero.position.distanceTo(vanguard.position) > 130.0) {
      final Vector2 followDir =
          (vanguard.position - hero.position).normalized();
      return CombatAction(
        type: CombatActionType.followAlly,
        targetHeroId: vanguard.id,
        moveDirection: followDir,
      );
    }

    if (dist <= hero.attackRange) {
      return CombatAction(
        type: CombatActionType.basicAttack,
        targetMonsterId: target.id,
      );
    }

    final Vector2 dir = (target.position - hero.position).normalized();
    return CombatAction(
      type: CombatActionType.moveToTarget,
      targetMonsterId: target.id,
      moveDirection: dir,
    );
  }
}

/// Deterministic role-based combat evaluator and damage resolver.
class CombatSystem {
  /// Creates a combat system with optional deterministic RNG.
  CombatSystem({math.Random? random}) : _random = random ?? math.Random(42);

  final math.Random _random;

  static const Map<CombatAiRole, CombatRoleStrategy> _strategies =
      <CombatAiRole, CombatRoleStrategy>{
    CombatAiRole.frontlineVanguard: FrontlineVanguardStrategy(),
    CombatAiRole.backlineStriker: BacklineStrikerStrategy(),
    CombatAiRole.backlineSupport: BacklineSupportStrategy(),
  };

  /// Evaluates the next tactical action for [hero] against [enemies].
  static CombatAction evaluateHeroAction(
    HeroEntity hero,
    List<MonsterEntity> enemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
  }) {
    if (hero.isKnockedOut) {
      return CombatAction.idle();
    }
    final List<MonsterEntity> living =
        enemies.where((MonsterEntity m) => m.isAlive).toList(growable: false);
    if (living.isEmpty) {
      return CombatAction.idle();
    }
    final CombatRoleStrategy strategy =
        _strategies[hero.aiRole] ?? const FrontlineVanguardStrategy();
    return strategy.evaluate(hero, living, dt, allies: allies);
  }

  /// Executes a hero's basic attack or skill action and emits visual events.
  void executeHeroCombatAction({
    required HeroEntity hero,
    required CombatAction action,
    required List<MonsterEntity> allMonsters,
    required Map<String, SkillDefinition> skillById,
    required double worldWidth,
    required double worldHeight,
    required double dt,
    required double potionPotencyBonus,
    required double warriorSkillBonus,
    required double mageSpellBonus,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    List<HeroEntity> allHeroes = const <HeroEntity>[],
    double scoutSkillBonus = 0.0,
    double acolyteSkillBonus = 0.0,
    int potionBaseHeal = 40,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    if (action.type == CombatActionType.idle) {
      hero.velocity = Vector2.zero();
      return;
    }

    if (action.type == CombatActionType.drinkPotion) {
      if (hero.potions > 0) {
        hero.potions -= 1;
        final double healAmt = potionBaseHeal * (1.0 + potionPotencyBonus);
        hero.heal(healAmt);
        events.add(
          SimulationEvent(
            type: SimulationEventType.potionDrink,
            position: hero.position.clone(),
            value: healAmt.round(),
            text: '+${healAmt.round()}',
            entityId: hero.id,
          ),
        );
      }
      return;
    }

    if (action.type == CombatActionType.moveToTarget ||
        action.type == CombatActionType.kiteBackward ||
        action.type == CombatActionType.followAlly) {
      final Vector2 dir = action.moveDirection ?? Vector2.zero();
      final double speed = hero.effectiveMoveSpeed;
      final Vector2 step = dir * (speed * dt);
      hero.position.x = (hero.position.x + step.x).clamp(24.0, worldWidth - 24.0);
      hero.position.y = (hero.position.y + step.y).clamp(24.0, worldHeight - 24.0);
      hero.velocity = dir * speed;
      return;
    }

    if (action.type == CombatActionType.castAllySkill &&
        action.skillId != null) {
      final SkillDefinition? skill = skillById[action.skillId];
      if (skill != null && hero.isSkillReady(skill.id)) {
        _castAllySkill(
          caster: hero,
          skill: skill,
          targetHero: _findHero(allHeroes, action.targetHeroId) ?? hero,
          acolyteSkillBonus: acolyteSkillBonus,
          events: events,
        );
        return;
      }
    }

    if (action.type == CombatActionType.castSkill && action.skillId != null) {
      final SkillDefinition? skill = skillById[action.skillId];
      if (skill != null && hero.isSkillReady(skill.id)) {
        _castSkill(
          hero: hero,
          skill: skill,
          action: action,
          allMonsters: allMonsters,
          worldWidth: worldWidth,
          worldHeight: worldHeight,
          warriorSkillBonus: warriorSkillBonus,
          mageSpellBonus: mageSpellBonus,
          scoutSkillBonus: scoutSkillBonus,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
        );
        return;
      }
    }

    if (action.type == CombatActionType.basicAttack &&
        action.targetMonsterId != null) {
      hero.velocity = Vector2.zero();
      if (hero.attackCooldown > 0.0) {
        return;
      }
      final MonsterEntity? target =
          _findMonster(allMonsters, action.targetMonsterId!);
      if (target == null || !target.isAlive) {
        return;
      }
      hero.attackCooldown = hero.effectiveAttackInterval;
      hero.attackSwingRemaining = 0.18;
      hero.attackLungeRemaining = 0.18;
      final Vector2 dir = (target.position - hero.position).normalized();
      if (dir.length > 1e-6) {
        hero.attackDirection = dir;
      }
      final SimulationEventType attackType = switch (hero.role) {
        HeroRole.squire => SimulationEventType.squireSlash,
        HeroRole.apprentice => SimulationEventType.arcaneBolt,
        HeroRole.scout => SimulationEventType.scoutArrow,
        HeroRole.acolyte => SimulationEventType.acolyteSmite,
      };
      events.add(
        SimulationEvent(
          type: attackType,
          position: hero.position.clone(),
          targetPosition: target.position.clone(),
          entityId: hero.id,
        ),
      );
      _dealHeroDamage(
        attacker: hero,
        target: target,
        rawDamage: hero.effectiveAtk.toDouble(),
        extraCritChance: hero.role == HeroRole.scout ? scoutSkillBonus * 0.5 : 0.0,
        events: events,
        onMonsterDefeated: onMonsterDefeated,
        onHeroKnockedOut: onHeroKnockedOut,
      );
    }
  }

  /// Updates all living monsters' proximity targeting, pursuit, and attacks.
  void tickMonsters({
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required double dt,
    required List<SimulationEvent> events,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
  }) {
    const double aggroRadius = 210.0;
    const double leashRadius = 320.0;
    const double monsterAttackRange = 46.0;

    for (final MonsterEntity monster in monsters) {
      if (!monster.isAlive) {
        continue;
      }
      monster.tickTimers(dt);

      // Validate current target lock; immediately de-aggro on knockout.
      HeroEntity? target = _findHero(heroes, monster.targetHeroId);
      if (target == null ||
          target.isKnockedOut ||
          target.state != HeroState.patrolHunt ||
          monster.position.distanceTo(monster.homePosition) > leashRadius) {
        monster.clearAggro();
        target = null;
      }

      // Clean proximity targeting: engage closest patrolling hero within aggro range.
      if (target == null) {
        double bestDist = aggroRadius;
        for (final HeroEntity hero in heroes) {
          if (hero.isKnockedOut || hero.state != HeroState.patrolHunt) {
            continue;
          }
          final double d = monster.position.distanceTo(hero.position);
          if (d <= bestDist) {
            bestDist = d;
            target = hero;
          }
        }
        if (target != null) {
          monster.targetHeroId = target.id;
        }
      }

      if (target == null) {
        // Return calmly to camp anchor.
        if (monster.position.distanceTo(monster.homePosition) > 4.0) {
          final Vector2 dir =
              (monster.homePosition - monster.position).normalized();
          if (dir.length > 1e-6) {
            monster.attackDirection = dir;
          }
          monster.position.moveToward(
            monster.homePosition,
            monster.effectiveMoveSpeed * dt,
          );
        }
        continue;
      }

      final double distToHero = monster.position.distanceTo(target.position);
      if (monster.signatureSkillId != null &&
          monster.signatureCooldown <= 0.0 &&
          distToHero <= 120.0) {
        _executeMonsterSignatureSkill(
          monster: monster,
          primaryTarget: target,
          monsters: monsters,
          heroes: heroes,
          events: events,
          onHeroKnockedOut: onHeroKnockedOut,
        );
        continue;
      }

      if (distToHero > monsterAttackRange) {
        final Vector2 dir = (target.position - monster.position).normalized();
        if (dir.length > 1e-6) {
          monster.attackDirection = dir;
        }
        monster.position.moveToward(
          target.position,
          monster.effectiveMoveSpeed * dt,
        );
      } else if (monster.attackCooldown <= 0.0) {
        monster.attackCooldown = monster.attackInterval;
        monster.attackLungeRemaining = 0.20;
        final Vector2 dir = (target.position - monster.position).normalized();
        if (dir.length > 1e-6) {
          monster.attackDirection = dir;
        }
        final SimulationEventType attackEventType = switch (monster.archetypeId) {
          'forest_slime' => SimulationEventType.monsterSlimeSlam,
          'thorn_goblin' => SimulationEventType.monsterGoblinBash,
          'moss_golem' => SimulationEventType.monsterGroundSlam,
          'deep_swamp_hydra' => SimulationEventType.monsterTripleSnap,
          'glacial_wyrm' => SimulationEventType.monsterFrostfireBreath,
          _ => SimulationEventType.monsterWolfClaw,
        };
        events.add(
          SimulationEvent(
            type: attackEventType,
            position: monster.position.clone(),
            targetPosition: target.position.clone(),
            entityId: monster.id,
          ),
        );
        _dealMonsterDamage(
          monster: monster,
          target: target,
          atkMultiplier: 1.0,
          events: events,
          onHeroKnockedOut: onHeroKnockedOut,
        );
      }
    }
  }

  void _dealMonsterDamage({
    required MonsterEntity monster,
    required HeroEntity target,
    required double atkMultiplier,
    required List<SimulationEvent> events,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
  }) {
    if (target.isKnockedOut) {
      return;
    }
    double dmg = math.max(
      1.0,
      monster.atk * atkMultiplier - target.effectiveDef * 0.6,
    );
    if (target.hasAegisAura) {
      dmg *= 1.0 - SkillCatalog.aegisAura.damageReduction;
    }
    if (target.hasSanctuaryWard) {
      dmg *= 1.0 - SkillCatalog.sanctuaryWard.damageReduction;
    }
    final int roundedDmg = math.max(1, dmg.round());
    target.applyDamage(roundedDmg.toDouble());
    events.add(
      SimulationEvent(
        type: SimulationEventType.damageNumber,
        position: target.position.clone(),
        value: roundedDmg,
        text: '$roundedDmg',
        entityId: target.id,
      ),
    );
    if (target.isKnockedOut) {
      if (monster.targetHeroId == target.id) {
        monster.clearAggro();
      }
      onHeroKnockedOut(target);
    }
  }

  void _executeMonsterSignatureSkill({
    required MonsterEntity monster,
    required HeroEntity primaryTarget,
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required List<SimulationEvent> events,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
  }) {
    monster.signatureCooldown = monster.signatureCooldownSec;
    monster.attackCooldown = monster.attackInterval * 0.8;
    monster.attackLungeRemaining = 0.24;
    final Vector2 dir = (primaryTarget.position - monster.position).normalized();
    if (dir.length > 1e-6) {
      monster.attackDirection = dir;
    }

    final String skillId = monster.signatureSkillId ?? '';
    switch (skillId) {
      case 'ground_slam':
        const double slamRadius = 68.0;
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterGroundSlam,
            position: monster.position.clone(),
            targetPosition: primaryTarget.position.clone(),
            radius: slamRadius,
            entityId: monster.id,
          ),
        );
        for (final HeroEntity hero in heroes) {
          if (!hero.isKnockedOut &&
              hero.state == HeroState.patrolHunt &&
              monster.position.distanceTo(hero.position) <= slamRadius) {
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 1.2,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
            );
          }
        }
      case 'murky_mend':
        MonsterEntity? patient;
        double lowestRatio = 0.95;
        for (final MonsterEntity ally in monsters) {
          if (!ally.isAlive ||
              monster.position.distanceTo(ally.position) > 200.0) {
            continue;
          }
          final double r = ally.currentHp / ally.maxHp;
          if (r < lowestRatio) {
            lowestRatio = r;
            patient = ally;
          }
        }
        patient ??= monster;
        const int healAmt = 45;
        patient.heal(healAmt.toDouble());
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterMurkyMend,
            position: monster.position.clone(),
            targetPosition: patient.position.clone(),
            value: healAmt,
            text: '+$healAmt',
            entityId: patient.id,
          ),
        );
      case 'triple_snap':
        const double cleaveRadius = 82.0;
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterTripleSnap,
            position: monster.position.clone(),
            targetPosition: primaryTarget.position.clone(),
            radius: cleaveRadius,
            entityId: monster.id,
          ),
        );
        int hits = 0;
        for (final HeroEntity hero in heroes) {
          if (!hero.isKnockedOut &&
              hero.state == HeroState.patrolHunt &&
              monster.position.distanceTo(hero.position) <= cleaveRadius) {
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 0.9,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
            );
            hits++;
            if (hits >= 3) {
              break;
            }
          }
        }
      case 'thorny_bulwark':
        monster.applyThorns(0.25, 4.0);
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterThornyBulwark,
            position: monster.position.clone(),
            radius: 36.0,
            entityId: monster.id,
          ),
        );
      case 'frostfire_breath':
        const double breathRadius = 96.0;
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterFrostfireBreath,
            position: monster.position.clone(),
            targetPosition: primaryTarget.position.clone(),
            radius: breathRadius,
            entityId: monster.id,
          ),
        );
        for (final HeroEntity hero in heroes) {
          if (!hero.isKnockedOut &&
              hero.state == HeroState.patrolHunt &&
              monster.position.distanceTo(hero.position) <= breathRadius) {
            hero.applySlow(0.35, 3.0);
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 1.25,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
            );
          }
        }
    }
  }

  void _castAllySkill({
    required HeroEntity caster,
    required SkillDefinition skill,
    required HeroEntity targetHero,
    required double acolyteSkillBonus,
    required List<SimulationEvent> events,
  }) {
    caster.velocity = Vector2.zero();
    caster.skillCooldowns[skill.id] = skill.cooldownSec;
    caster.attackCooldown = caster.effectiveAttackInterval * 0.7;
    caster.attackSwingRemaining = 0.22;
    caster.attackLungeRemaining = 0.18;
    final Vector2 dir = (targetHero.position - caster.position).normalized();
    if (dir.length > 1e-6) {
      caster.attackDirection = dir;
    }

    if (skill.id == SkillCatalog.sunbeamHeal.id) {
      final int healAmt = (skill.healAmount * (1.0 + acolyteSkillBonus)).round();
      targetHero.heal(healAmt.toDouble());
      events.add(
        SimulationEvent(
          type: SimulationEventType.sunbeamHealCast,
          position: caster.position.clone(),
          targetPosition: targetHero.position.clone(),
          value: healAmt,
          text: '+$healAmt',
          entityId: targetHero.id,
        ),
      );
      return;
    }

    if (skill.id == SkillCatalog.blessingOfHaste.id) {
      targetHero.hasteBuffRemaining = skill.durationSec * (1.0 + acolyteSkillBonus);
      targetHero.hasteMultiplier = skill.hasteBonus;
      events.add(
        SimulationEvent(
          type: SimulationEventType.hasteBlessingCast,
          position: caster.position.clone(),
          targetPosition: targetHero.position.clone(),
          entityId: targetHero.id,
        ),
      );
      return;
    }

    if (skill.id == SkillCatalog.sanctuaryWard.id) {
      targetHero.sanctuaryBuffRemaining =
          skill.durationSec * (1.0 + acolyteSkillBonus);
      events.add(
        SimulationEvent(
          type: SimulationEventType.sanctuaryWardCast,
          position: caster.position.clone(),
          targetPosition: targetHero.position.clone(),
          entityId: targetHero.id,
        ),
      );
    }
  }

  void _castSkill({
    required HeroEntity hero,
    required SkillDefinition skill,
    required CombatAction action,
    required List<MonsterEntity> allMonsters,
    required double worldWidth,
    required double worldHeight,
    required double warriorSkillBonus,
    required double mageSpellBonus,
    required double scoutSkillBonus,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    hero.velocity = Vector2.zero();
    hero.skillCooldowns[skill.id] = skill.cooldownSec;

    if (skill.id == SkillCatalog.aegisAura.id) {
      hero.aegisBuffRemaining = skill.durationSec * (1.0 + warriorSkillBonus);
      hero.attackLungeRemaining = 0.20;
      events.add(
        SimulationEvent(
          type: SimulationEventType.aegisCast,
          position: hero.position.clone(),
          entityId: hero.id,
        ),
      );
      return;
    }

    if (skill.id == SkillCatalog.evasiveRoll.id) {
      final Vector2 away = action.moveDirection ?? Vector2(0.0, -1.0);
      const double tumbleDist = 62.0;
      hero.position.x =
          (hero.position.x + away.x * tumbleDist).clamp(24.0, worldWidth - 24.0);
      hero.position.y =
          (hero.position.y + away.y * tumbleDist).clamp(24.0, worldHeight - 24.0);
      hero.evasiveBuffRemaining = skill.durationSec * (1.0 + scoutSkillBonus);
      hero.attackLungeRemaining = 0.18;
      events.add(
        SimulationEvent(
          type: SimulationEventType.evasiveRollCast,
          position: hero.position.clone(),
          entityId: hero.id,
        ),
      );
      return;
    }

    final MonsterEntity? anchor = action.targetMonsterId != null
        ? _findMonster(allMonsters, action.targetMonsterId!)
        : null;
    if (anchor == null || !anchor.isAlive) {
      return;
    }

    hero.attackCooldown = hero.effectiveAttackInterval * 0.7;
    hero.attackSwingRemaining = 0.22;
    hero.attackLungeRemaining = 0.18;
    final Vector2 castDir = (anchor.position - hero.position).normalized();
    if (castDir.length > 1e-6) {
      hero.attackDirection = castDir;
    }

    final Vector2 epicenter = anchor.position;
    final double roleScale = hero.role == HeroRole.scout
        ? (1.0 + scoutSkillBonus)
        : (1.0 + mageSpellBonus);
    final double spellDamage = hero.effectiveAtk * skill.atkMultiplier * roleScale;

    if (skill.id == SkillCatalog.markedTarget.id) {
      anchor.applyMarked(skill.damageAmp, skill.durationSec);
      events.add(
        SimulationEvent(
          type: SimulationEventType.markedTargetCast,
          position: hero.position.clone(),
          targetPosition: epicenter.clone(),
          entityId: anchor.id,
        ),
      );
      _dealHeroDamage(
        attacker: hero,
        target: anchor,
        rawDamage: spellDamage,
        extraCritChance: scoutSkillBonus * 0.5,
        events: events,
        onMonsterDefeated: onMonsterDefeated,
        onHeroKnockedOut: onHeroKnockedOut,
      );
      return;
    }

    final SimulationEventType castType = switch (skill.id) {
      'frost_nova' => SimulationEventType.frostNovaCast,
      'piercing_volley' => SimulationEventType.piercingVolleyCast,
      _ => SimulationEventType.fireballCast,
    };

    events.add(
      SimulationEvent(
        type: castType,
        position: hero.position.clone(),
        targetPosition: epicenter.clone(),
        radius: skill.aoeRadiusPx,
        entityId: hero.id,
      ),
    );

    for (final MonsterEntity enemy in allMonsters.toList()) {
      if (!enemy.isAlive) {
        continue;
      }
      final double dist = epicenter.distanceTo(enemy.position);
      if (dist <= skill.aoeRadiusPx + 8.0) {
        if (skill.slowMultiplier > 0.0 && skill.durationSec > 0.0) {
          enemy.applySlow(skill.slowMultiplier, skill.durationSec);
        }
        _dealHeroDamage(
          attacker: hero,
          target: enemy,
          rawDamage: spellDamage,
          extraCritChance:
              hero.role == HeroRole.scout ? scoutSkillBonus * 0.5 : 0.0,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
        );
      }
    }
  }

  void _dealHeroDamage({
    required HeroEntity attacker,
    required MonsterEntity target,
    required double rawDamage,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    double extraCritChance = 0.0,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
  }) {
    final bool isCrit =
        _random.nextDouble() < (0.12 + extraCritChance).clamp(0.0, 0.65);
    final double critMult = isCrit ? 1.5 : 1.0;
    final double markMult = target.isMarked ? (1.0 + target.markedDamageAmp) : 1.0;
    final double mitigated =
        math.max(1.0, rawDamage * critMult * markMult - target.def * 0.5);
    final int finalDamage = math.max(1, mitigated.round());
    target.applyDamage(finalDamage.toDouble());

    events.add(
      SimulationEvent(
        type: isCrit
            ? SimulationEventType.critNumber
            : SimulationEventType.damageNumber,
        position: target.position.clone(),
        value: finalDamage,
        text: isCrit ? '$finalDamage!' : '$finalDamage',
        entityId: target.id,
      ),
    );

    // Thorny Bulwark reflects a portion of damage back at close attackers.
    if (target.isAlive && target.hasThorns && !attacker.isKnockedOut) {
      final int reflected =
          math.max(1, (finalDamage * target.thornsReflectRatio).round());
      attacker.applyDamage(reflected.toDouble());
      events.add(
        SimulationEvent(
          type: SimulationEventType.damageNumber,
          position: attacker.position.clone(),
          value: reflected,
          text: '$reflected',
          entityId: attacker.id,
        ),
      );
      if (attacker.isKnockedOut) {
        onHeroKnockedOut?.call(attacker);
      }
    }

    if (!target.isAlive) {
      onMonsterDefeated(attacker, target);
    }
  }

  MonsterEntity? _findMonster(List<MonsterEntity> monsters, String id) {
    for (final MonsterEntity m in monsters) {
      if (m.id == id) {
        return m;
      }
    }
    return null;
  }

  HeroEntity? _findHero(List<HeroEntity> heroes, String? id) {
    if (id == null) {
      return null;
    }
    for (final HeroEntity h in heroes) {
      if (h.id == id) {
        return h;
      }
    }
    return null;
  }
}
