import 'dart:math' as math;

import 'models.dart';

/// Decision output produced by [CombatSystem.evaluateHeroAction].
class CombatAction {
  /// Creates a combat decision.
  const CombatAction({
    required this.type,
    this.targetMonsterId,
    this.skillId,
    this.moveDirection,
  });

  /// Returns an idle decision when no living enemies remain.
  factory CombatAction.idle() => const CombatAction(type: CombatActionType.idle);

  /// Chosen tactical action.
  final CombatActionType type;

  /// Target monster ID, if applicable.
  final String? targetMonsterId;

  /// Skill ID to cast when [type] is [CombatActionType.castSkill].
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
    double dt,
  );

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
    double dt,
  ) {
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

/// Tactical combat AI for backline kiting strikers (Apprentices).
class BacklineStrikerStrategy extends CombatRoleStrategy {
  /// Creates the backline striker strategy.
  const BacklineStrikerStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt,
  ) {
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
  };

  /// Evaluates the next tactical action for [hero] against [enemies].
  static CombatAction evaluateHeroAction(
    HeroEntity hero,
    List<MonsterEntity> enemies,
    double dt,
  ) {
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
    return strategy.evaluate(hero, living, dt);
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
  }) {
    if (action.type == CombatActionType.idle) {
      hero.velocity = Vector2.zero();
      return;
    }

    if (action.type == CombatActionType.drinkPotion) {
      if (hero.potions > 0) {
        hero.potions -= 1;
        final double healAmt = 40.0 * (1.0 + potionPotencyBonus);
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
        action.type == CombatActionType.kiteBackward) {
      final Vector2 dir = action.moveDirection ?? Vector2.zero();
      final Vector2 step = dir * (hero.moveSpeed * dt);
      hero.position.x = (hero.position.x + step.x).clamp(24.0, worldWidth - 24.0);
      hero.position.y = (hero.position.y + step.y).clamp(24.0, worldHeight - 24.0);
      hero.velocity = dir * hero.moveSpeed;
      return;
    }

    if (action.type == CombatActionType.castSkill && action.skillId != null) {
      final SkillDefinition? skill = skillById[action.skillId];
      if (skill != null && hero.isSkillReady(skill.id)) {
        _castSkill(
          hero: hero,
          skill: skill,
          targetMonsterId: action.targetMonsterId,
          allMonsters: allMonsters,
          warriorSkillBonus: warriorSkillBonus,
          mageSpellBonus: mageSpellBonus,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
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
      hero.attackCooldown = hero.attackInterval;
      hero.attackSwingRemaining = 0.18;
      hero.attackLungeRemaining = 0.18;
      final Vector2 dir = (target.position - hero.position).normalized();
      if (dir.length > 1e-6) {
        hero.attackDirection = dir;
      }
      events.add(
        SimulationEvent(
          type: hero.role == HeroRole.squire
              ? SimulationEventType.squireSlash
              : SimulationEventType.arcaneBolt,
          position: hero.position.clone(),
          targetPosition: target.position.clone(),
          entityId: hero.id,
        ),
      );
      _dealHeroDamage(
        attacker: hero,
        target: target,
        rawDamage: hero.effectiveAtk.toDouble(),
        events: events,
        onMonsterDefeated: onMonsterDefeated,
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
        double dmg = math.max(1.0, monster.atk - target.effectiveDef * 0.6);
        if (target.hasAegisAura) {
          dmg *= 1.0 - SkillCatalog.aegisAura.damageReduction;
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
          monster.clearAggro();
          onHeroKnockedOut(target);
        }
      }
    }
  }

  void _castSkill({
    required HeroEntity hero,
    required SkillDefinition skill,
    required String? targetMonsterId,
    required List<MonsterEntity> allMonsters,
    required double warriorSkillBonus,
    required double mageSpellBonus,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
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

    final MonsterEntity? anchor = targetMonsterId != null
        ? _findMonster(allMonsters, targetMonsterId)
        : null;
    if (anchor == null || !anchor.isAlive) {
      return;
    }

    hero.attackCooldown = hero.attackInterval * 0.7;
    hero.attackSwingRemaining = 0.22;
    hero.attackLungeRemaining = 0.18;
    final Vector2 castDir = (anchor.position - hero.position).normalized();
    if (castDir.length > 1e-6) {
      hero.attackDirection = castDir;
    }

    final Vector2 epicenter = anchor.position;
    final double spellDamage =
        hero.effectiveAtk * skill.atkMultiplier * (1.0 + mageSpellBonus);

    events.add(
      SimulationEvent(
        type: skill.id == SkillCatalog.frostNova.id
            ? SimulationEventType.frostNovaCast
            : SimulationEventType.fireballCast,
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
          events: events,
          onMonsterDefeated: onMonsterDefeated,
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
  }) {
    final bool isCrit = _random.nextDouble() < 0.12;
    final double critMult = isCrit ? 1.5 : 1.0;
    final double mitigated = math.max(1.0, rawDamage * critMult - target.def * 0.5);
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
