import 'dart:math' as math;

import 'config.dart';
import 'dungeon_system.dart';
import 'models.dart';
import 'skill_tree.dart';
import 'town_navigation.dart';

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
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  });

  /// Returns `true` when [hero] should kite away from [closest] rather than
  /// standing ground to cast or finish off a weak threat.
  bool shouldKiteEnemy(
    HeroEntity hero,
    MonsterEntity closest,
    double closestDist,
  ) {
    final double kiteDist = hero.effectiveKiteMinDistance;
    if (kiteDist <= 0.0 || hero.kiteCooldownRemaining > 0.0) {
      return false;
    }
    final double triggerDist = kiteDist * 0.80;
    if (closestDist >= triggerDist) {
      return false;
    }
    final double estHit = math.max(
      1.0,
      hero.effectiveAtk * (100.0 / (100.0 + closest.def * 3.0)),
    );
    if (closest.currentHp <= estHit * 2.0 && hero.hpRatio >= 0.45) {
      return false;
    }
    final double estEnemyHit = math.max(
      1.0,
      closest.atk * (100.0 / (100.0 + hero.effectiveDef * 4.0)),
    );
    if (!closest.isElite &&
        !closest.isSiegeBoss &&
        estEnemyHit <= hero.maxHp * 0.08 &&
        hero.hpRatio >= 0.50) {
      return false;
    }
    return true;
  }

  /// Picks a world- and wall-safe unit kiting vector away from nearby threats,
  /// returning `null` if the hero is cornered and should stand ground.
  Vector2? computeSafeKiteDirection({
    required HeroEntity hero,
    required MonsterEntity closest,
    required List<MonsterEntity> livingEnemies,
    required double kiteDist,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final double threatRadius = math.max(kiteDist * 1.4, 96.0);
    double sumX = 0.0;
    double sumY = 0.0;
    for (final MonsterEntity enemy in livingEnemies) {
      final double d = hero.position.distanceTo(enemy.position);
      if (d > threatRadius) {
        continue;
      }
      final double weight = 1.0 / math.max(12.0, d);
      final Vector2 diff = hero.position - enemy.position;
      if (diff.length > 1e-6) {
        final Vector2 u = diff.normalized();
        sumX += u.x * weight;
        sumY += u.y * weight;
      }
    }
    Vector2 away = Vector2(sumX, sumY).normalized();
    if (away.length <= 1e-6) {
      away = (hero.position - closest.position).normalized();
    }
    if (away.length <= 1e-6) {
      away = Vector2(0.0, -1.0);
    }
    if (worldWidth == null || worldHeight == null) {
      return away;
    }

    const List<double> candidateAngles = <double>[
      0.0,
      math.pi / 4.0,
      -math.pi / 4.0,
      math.pi / 2.0,
      -math.pi / 2.0,
      (2.0 * math.pi) / 3.0,
      -(2.0 * math.pi) / 3.0,
    ];
    const double probeDist = 48.0;
    final bool checkTownWall = world != null &&
        activeTownGridSize != null &&
        !world.isInsideTownForGrid(hero.position, activeTownGridSize);
    final double closestCurrentDist = hero.position.distanceTo(closest.position);

    Vector2? bestDir;
    double bestScore = double.negativeInfinity;
    for (final double angle in candidateAngles) {
      final double cosA = math.cos(angle);
      final double sinA = math.sin(angle);
      final double cx = away.x * cosA - away.y * sinA;
      final double cy = away.x * sinA + away.y * cosA;
      final Vector2 probe = Vector2(
        hero.position.x + cx * probeDist,
        hero.position.y + cy * probeDist,
      );
      if (probe.x < 52.0 ||
          probe.x > worldWidth - 52.0 ||
          probe.y < 52.0 ||
          probe.y > worldHeight - 52.0) {
        continue;
      }
      if (checkTownWall &&
          probe.x > world.minXForGrid(activeTownGridSize) - 28.0 &&
          probe.x < world.maxXForGrid(activeTownGridSize) + 28.0 &&
          probe.y > world.minYForGrid(activeTownGridSize) - 28.0 &&
          probe.y < world.maxYForGrid(activeTownGridSize) + 28.0) {
        continue;
      }
      if (probe.distanceTo(closest.position) < closestCurrentDist + 8.0) {
        continue;
      }

      final double alignment = (cx * away.x + cy * away.y) * 2.0;
      final double edgeClear = math.min(
        math.min(probe.x, worldWidth - probe.x),
        math.min(probe.y, worldHeight - probe.y),
      );
      final double clearanceBonus = math.min(edgeClear, 160.0) / 160.0;
      double crowdPenalty = 0.0;
      for (final MonsterEntity e in livingEnemies) {
        if (e.id == closest.id) {
          continue;
        }
        if (probe.distanceTo(e.position) < kiteDist * 0.9 &&
            probe.distanceTo(e.position) < hero.position.distanceTo(e.position)) {
          crowdPenalty += 1.5;
        }
      }
      final double score = alignment + clearanceBonus - crowdPenalty;
      if (score > bestScore) {
        bestScore = score;
        bestDir = Vector2(cx, cy);
      }
    }
    return bestDir;
  }

  /// Returns the first ready non-ally skill whose required range reaches [dist],
  /// prioritizing higher-tier ultimates and specialization skills cleanly.
  SkillDefinition? selectReadyOffensiveSkill(
    HeroEntity hero,
    double distToTarget,
  ) {
    SkillDefinition? best;
    for (final SkillDefinition skill in hero.learnedSkills) {
      if (skill.targetsAlly || !hero.isSkillReady(skill.id)) {
        continue;
      }
      if (skill.id == SkillCatalog.aegisAura.id ||
          skill.id == SkillCatalog.evasiveRoll.id) {
        continue;
      }
      final double maxCastDist = math.max(
        hero.effectiveAttackRange,
        skill.aoeRadiusPx > 0.0 ? skill.aoeRadiusPx : hero.effectiveAttackRange,
      );
      if (distToTarget > maxCastDist + 8.0) {
        continue;
      }
      if (best == null ||
          (skill.isUltimate && !best.isUltimate) ||
          skill.atkMultiplier > best.atkMultiplier) {
        best = skill;
      }
    }
    return best;
  }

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

/// Tactical combat AI for frontline vanguards (Squire, Paladin, Templar, Spellblade, Arcane Knight).
class FrontlineVanguardStrategy extends CombatRoleStrategy {
  /// Creates the frontline vanguard strategy.
  const FrontlineVanguardStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (allowFlee && hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }
    if (hero.isSkillReady(SkillCatalog.holyBastion.id) &&
        !hero.hasBarrierShield &&
        dist <= 150.0) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: SkillCatalog.holyBastion.id,
      );
    }
    if (hero.isSkillReady(SkillCatalog.ironBulwark.id) &&
        !hero.hasBarrierShield &&
        dist <= 150.0) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: SkillCatalog.ironBulwark.id,
      );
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
    if (hero.isSkillReady(SkillCatalog.tauntSlam.id) && dist <= 110.0) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: SkillCatalog.tauntSlam.id,
      );
    }
    final SkillDefinition? offensive = selectReadyOffensiveSkill(hero, dist);
    if (offensive != null) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: offensive.id,
      );
    }
    if (dist <= hero.effectiveAttackRange) {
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

/// Tactical combat AI for close-range flanking DPS & off-healers
/// (Berserker, Juggernaut Marauder, Treasure Hunter, Shadow Assassin, Battle Monk, Divine Brawler).
class MeleeBruiserStrategy extends CombatRoleStrategy {
  /// Creates the melee bruiser strategy.
  const MeleeBruiserStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (allowFlee && hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }

    // Off-healer Monk / Brawler checks Sunbeam Heal when an ally drops low.
    if (hero.isSkillReady(SkillCatalog.sunbeamHeal.id)) {
      final List<HeroEntity> pool = allies.isNotEmpty ? allies : <HeroEntity>[hero];
      HeroEntity? injured;
      double lowest = 0.55;
      for (final HeroEntity ally in pool) {
        if (!ally.isKnockedOut &&
            !ally.isDungeonDowned &&
            ally.hpRatio < lowest &&
            hero.position.distanceTo(ally.position) <= 200.0) {
          lowest = ally.hpRatio;
          injured = ally;
        }
      }
      if (injured != null) {
        return CombatAction(
          type: CombatActionType.castAllySkill,
          targetHeroId: injured.id,
          skillId: SkillCatalog.sunbeamHeal.id,
        );
      }
    }

    final SkillDefinition? offensive = selectReadyOffensiveSkill(hero, dist);
    if (offensive != null) {
      return CombatAction(
        type: CombatActionType.castSkill,
        targetMonsterId: target.id,
        skillId: offensive.id,
      );
    }
    if (dist <= hero.effectiveAttackRange) {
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

/// Tactical combat AI for backline kiting strikers (Apprentice, Archmage, Elementalist, Scout, Sharpshooter, Hawkeye).
class BacklineStrikerStrategy extends CombatRoleStrategy {
  /// Creates the backline striker strategy.
  const BacklineStrikerStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (allowFlee && hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }

    // Step back if a real threat closes inside the kiting safety buffer and
    // there is safe open space (never back into corners or kite weak mobs).
    MonsterEntity closest = target;
    double closestDist = dist;
    for (final MonsterEntity enemy in livingEnemies) {
      final double d = hero.position.distanceTo(enemy.position);
      if (d < closestDist) {
        closest = enemy;
        closestDist = d;
      }
    }
    if (shouldKiteEnemy(hero, closest, closestDist)) {
      final Vector2? safeAway = computeSafeKiteDirection(
        hero: hero,
        closest: closest,
        livingEnemies: livingEnemies,
        kiteDist: hero.effectiveKiteMinDistance,
        worldWidth: worldWidth,
        worldHeight: worldHeight,
        world: world,
        activeTownGridSize: activeTownGridSize,
      );
      if (safeAway != null) {
        if (hero.isSkillReady(SkillCatalog.evasiveRoll.id)) {
          return CombatAction(
            type: CombatActionType.castSkill,
            targetMonsterId: closest.id,
            skillId: SkillCatalog.evasiveRoll.id,
            moveDirection: safeAway,
          );
        }
        return CombatAction(
          type: CombatActionType.kiteBackward,
          targetMonsterId: closest.id,
          moveDirection: safeAway,
        );
      }
    }

    if (dist <= hero.effectiveAttackRange) {
      if (hero.isSkillReady(SkillCatalog.arcaneWard.id) &&
          !hero.hasBarrierShield &&
          closestDist <= 140.0) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.arcaneWard.id,
        );
      }
      int nearbyCount = 0;
      for (final MonsterEntity enemy in livingEnemies) {
        if (hero.position.distanceTo(enemy.position) <= hero.effectiveAttackRange) {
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
      if (hero.isSkillReady(SkillCatalog.snareTrap.id) &&
          closestDist <= 130.0 &&
          !target.isSlowed) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.snareTrap.id,
        );
      }
      if (hero.isSkillReady(SkillCatalog.markedTarget.id) && !target.isMarked) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: SkillCatalog.markedTarget.id,
        );
      }
      final SkillDefinition? offensive = selectReadyOffensiveSkill(hero, dist);
      if (offensive != null) {
        return CombatAction(
          type: CombatActionType.castSkill,
          targetMonsterId: target.id,
          skillId: offensive.id,
        );
      }
      return CombatAction(
        type: CombatActionType.basicAttack,
        targetMonsterId: target.id,
      );
    }

    // Party-First Anchoring: when advancing outside attack range, stay right
    // behind a living Frontline Vanguard / Melee Bruiser squadmate.
    if (hero.partyId != null && dist > hero.effectiveAttackRange) {
      HeroEntity? squadTank;
      double bestTankDist = double.infinity;
      for (final HeroEntity ally in allies) {
        if (ally.id == hero.id ||
            ally.partyId != hero.partyId ||
            ally.isKnockedOut ||
            ally.isDungeonDowned ||
            ally.isInsideBuilding ||
            ally.isCarriedByCart) {
          continue;
        }
        if (ally.aiRole != CombatAiRole.frontlineVanguard &&
            ally.aiRole != CombatAiRole.meleeBruiser) {
          continue;
        }
        final double dToHero = hero.position.distanceTo(ally.position);
        final double allyDistToTarget = ally.position.distanceTo(target.position);
        if (dToHero <= 280.0 &&
            dToHero > 115.0 &&
            allyDistToTarget + 10.0 < dist &&
            dToHero < bestTankDist) {
          bestTankDist = dToHero;
          squadTank = ally;
        }
      }
      if (squadTank != null) {
        return CombatAction(
          type: CombatActionType.followAlly,
          targetHeroId: squadTank.id,
          moveDirection: (squadTank.position - hero.position).normalized(),
        );
      }
    }

    final Vector2 dir = (target.position - hero.position).normalized();
    return CombatAction(
      type: CombatActionType.moveToTarget,
      targetMonsterId: target.id,
      moveDirection: dir,
    );
  }
}

/// Tactical combat AI for backline healers and buffers (Acolyte, High Cleric, Saint of Dawn).
class BacklineSupportStrategy extends CombatRoleStrategy {
  /// Creates the backline support strategy.
  const BacklineSupportStrategy();

  @override
  CombatAction evaluate(
    HeroEntity hero,
    List<MonsterEntity> livingEnemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final MonsterEntity target = selectNearestEnemy(hero, livingEnemies);
    final double dist = hero.position.distanceTo(target.position);

    if (hero.hpRatio < hero.potionHpThreshold && hero.potions > 0) {
      return const CombatAction(type: CombatActionType.drinkPotion);
    }
    if (allowFlee && hero.hpRatio < hero.fleeHpThreshold && hero.potions == 0) {
      return const CombatAction(type: CombatActionType.flee);
    }

    // 1. Prioritize healing skills (Dawn Benediction, Radiant Revival, Sunbeam Heal).
    final List<HeroEntity> nearbyAllies = allies
        .where(
          (HeroEntity a) =>
              !a.isKnockedOut &&
              !a.isDungeonDowned &&
              !a.isInsideBuilding &&
              !a.isCarriedByCart &&
              hero.position.distanceTo(a.position) <= 260.0,
        )
        .toList(growable: false);
    final List<HeroEntity> healPool =
        nearbyAllies.isNotEmpty ? nearbyAllies : <HeroEntity>[hero];

    HeroEntity? mostInjured;
    double lowestRatio = 0.65;
    int injuredAlliesCount = 0;
    HeroEntity? debuffedAlly;
    for (final HeroEntity ally in healPool) {
      if (ally.hpRatio < 0.78) {
        injuredAlliesCount++;
      }
      if (debuffedAlly == null && (ally.isStunned || ally.isSlowed)) {
        debuffedAlly = ally;
      }
      if (ally.hpRatio < lowestRatio) {
        lowestRatio = ally.hpRatio;
        mostInjured = ally;
      }
    }
    if (hero.isSkillReady(SkillCatalog.groupMend.id) &&
        (injuredAlliesCount >= 2 || mostInjured != null)) {
      return CombatAction(
        type: CombatActionType.castAllySkill,
        targetHeroId: (mostInjured ?? healPool.first).id,
        skillId: SkillCatalog.groupMend.id,
      );
    }
    if (hero.isSkillReady(SkillCatalog.purifyingLight.id) &&
        (debuffedAlly != null || mostInjured != null)) {
      return CombatAction(
        type: CombatActionType.castAllySkill,
        targetHeroId: (debuffedAlly ?? mostInjured!).id,
        skillId: SkillCatalog.purifyingLight.id,
      );
    }
    if (mostInjured != null) {
      for (final String healId in <String>[
        SkillCatalog.dawnBenediction.id,
        SkillCatalog.radiantCleanse.id,
        SkillCatalog.sunbeamHeal.id,
      ]) {
        if (hero.isSkillReady(healId)) {
          return CombatAction(
            type: CombatActionType.castAllySkill,
            targetHeroId: mostInjured.id,
            skillId: healId,
          );
        }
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
    if (shouldKiteEnemy(hero, closest, closestDist)) {
      final Vector2? safeAway = computeSafeKiteDirection(
        hero: hero,
        closest: closest,
        livingEnemies: livingEnemies,
        kiteDist: hero.effectiveKiteMinDistance,
        worldWidth: worldWidth,
        worldHeight: worldHeight,
        world: world,
        activeTownGridSize: activeTownGridSize,
      );
      if (safeAway != null) {
        return CombatAction(
          type: CombatActionType.kiteBackward,
          targetMonsterId: closest.id,
          moveDirection: safeAway,
        );
      }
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

    // 4. Trail a squadmate vanguard tightly (95px leash) when in a party,
    //    else trail any nearby frontline companion (130px leash).
    HeroEntity? vanguard;
    double leashPx = 130.0;
    if (hero.partyId != null) {
      for (final HeroEntity a in nearbyAllies) {
        if (a.id != hero.id &&
            a.partyId == hero.partyId &&
            (a.state == HeroState.patrolHunt ||
                a.state == HeroState.dungeonCombat)) {
          if (vanguard == null ||
              a.aiRole == CombatAiRole.frontlineVanguard ||
              (vanguard.aiRole != CombatAiRole.frontlineVanguard &&
                  a.aiRole == CombatAiRole.meleeBruiser)) {
            vanguard = a;
            leashPx = 95.0;
          }
        }
      }
    }
    if (vanguard == null) {
      for (final HeroEntity a in nearbyAllies) {
        if (a.id != hero.id &&
            (a.state == HeroState.patrolHunt ||
                a.state == HeroState.dungeonCombat)) {
          vanguard = a;
          break;
        }
      }
    }
    if (vanguard != null && hero.position.distanceTo(vanguard.position) > leashPx) {
      final Vector2 followDir =
          (vanguard.position - hero.position).normalized();
      return CombatAction(
        type: CombatActionType.followAlly,
        targetHeroId: vanguard.id,
        moveDirection: followDir,
      );
    }

    if (dist <= hero.effectiveAttackRange) {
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
    CombatAiRole.meleeBruiser: MeleeBruiserStrategy(),
    CombatAiRole.backlineStriker: BacklineStrikerStrategy(),
    CombatAiRole.backlineSupport: BacklineSupportStrategy(),
  };

  /// Maximum continuous duration of a single kiting reposition burst.
  static const double maxKiteBurstSec = 0.75;

  /// Cooldown before kiting again after completing a kiting burst.
  static const double kiteCooldownSec = 2.8;

  /// Cooldown before kiting again after being blocked by a wall or corner.
  static const double cornerBlockedKiteCooldownSec = 3.5;

  /// Evaluates the next tactical action for [hero] against [enemies].
  static CombatAction evaluateHeroAction(
    HeroEntity hero,
    List<MonsterEntity> enemies,
    double dt, {
    List<HeroEntity> allies = const <HeroEntity>[],
    bool allowFlee = true,
    double? worldWidth,
    double? worldHeight,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    if (hero.isKnockedOut || hero.isDungeonDowned || hero.isStunned) {
      return CombatAction.idle();
    }
    final List<MonsterEntity> living =
        enemies.where((MonsterEntity m) => m.isAlive).toList(growable: false);
    if (living.isEmpty) {
      return CombatAction.idle();
    }
    final CombatRoleStrategy strategy =
        _strategies[hero.aiRole] ?? const FrontlineVanguardStrategy();
    return strategy.evaluate(
      hero,
      living,
      dt,
      allies: allies,
      allowFlee: allowFlee,
      worldWidth: worldWidth,
      worldHeight: worldHeight,
      world: world,
      activeTownGridSize: activeTownGridSize,
    );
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
    SkillTreeBonuses skillBonuses = const SkillTreeBonuses(),
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
    bool emitInDungeon = false,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    if (action.type != CombatActionType.kiteBackward) {
      hero.kiteDurationSec = 0.0;
    }

    if (action.type == CombatActionType.idle) {
      hero.velocity = Vector2.zero();
      return;
    }

    if (action.type == CombatActionType.drinkPotion) {
      if (hero.potions > 0) {
        hero.potions -= 1;
        final double healAmt = potionBaseHeal *
            (1.0 + potionPotencyBonus + skillBonuses.potionRecoveryBonus);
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
      final Vector2 prev = hero.position.clone();
      final Vector2 step = dir * (speed * dt);
      Vector2 candidate = Vector2(
        (hero.position.x + step.x).clamp(24.0, worldWidth - 24.0),
        (hero.position.y + step.y).clamp(24.0, worldHeight - 24.0),
      );
      if (world != null && activeTownGridSize != null) {
        candidate = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: candidate,
          world: world,
          gridSize: activeTownGridSize,
          allowGatePassage: false,
        );
      }
      hero.position = candidate;
      if (action.type == CombatActionType.kiteBackward) {
        final double actualMoved = hero.position.distanceTo(prev);
        final double expectedStep = speed * dt;
        hero.kiteDurationSec += dt;
        if (expectedStep > 1e-4 && actualMoved < expectedStep * 0.35) {
          hero.kiteDurationSec = 0.0;
          hero.kiteCooldownRemaining = cornerBlockedKiteCooldownSec;
        } else if (hero.kiteDurationSec >= maxKiteBurstSec) {
          hero.kiteDurationSec = 0.0;
          hero.kiteCooldownRemaining = kiteCooldownSec;
        }
      }
      if (dt > 1e-6) {
        hero.velocity = (hero.position - prev) * (1.0 / dt);
      } else {
        hero.velocity = dir * speed;
      }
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
          allHeroes: allHeroes,
          acolyteSkillBonus: acolyteSkillBonus,
          skillBonuses: skillBonuses,
          events: events,
          emitInDungeon: emitInDungeon,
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
          allHeroes: allHeroes,
          worldWidth: worldWidth,
          worldHeight: worldHeight,
          warriorSkillBonus: warriorSkillBonus,
          mageSpellBonus: mageSpellBonus,
          scoutSkillBonus: scoutSkillBonus,
          acolyteSkillBonus: acolyteSkillBonus,
          skillBonuses: skillBonuses,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
          emitInDungeon: emitInDungeon,
          world: world,
          activeTownGridSize: activeTownGridSize,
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
        extraCritChance: hero.critChanceBonus +
            (hero.role == HeroRole.scout ? scoutSkillBonus * 0.5 : 0.0),
        allMonsters: allMonsters,
        events: events,
        onMonsterDefeated: onMonsterDefeated,
        onHeroKnockedOut: onHeroKnockedOut,
        emitInDungeon: emitInDungeon,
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
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    const double aggroRadius = 210.0;
    const double leashRadius = 360.0;

    for (final MonsterEntity monster in monsters) {
      if (!monster.isAlive) {
        continue;
      }
      monster.tickTimers(dt);
      final double monsterAttackRange = math.max(46.0, monster.attackRangePx);

      // Validate current target lock; allow monsters to pursue fleeing heroes
      // until they cross inside town walls or exceed the leash radius.
      HeroEntity? target = _findHero(heroes, monster.targetHeroId);
      final bool targetInsideTown = target != null &&
          world != null &&
          activeTownGridSize != null &&
          world.isInsideTownForGrid(target.position, activeTownGridSize);
      final bool validTargetState = target != null &&
          (target.state == HeroState.patrolHunt ||
              target.state == HeroState.returnTown);
      final bool exceededLeash = !monster.isSiegeUnit &&
          monster.position.distanceTo(monster.homePosition) > leashRadius;
      if (target == null ||
          target.isKnockedOut ||
          !validTargetState ||
          targetInsideTown ||
          exceededLeash) {
        monster.clearAggro();
        target = null;
      }

      // Clean proximity targeting: engage closest outdoor hero (patrolling or retreating).
      if (target == null) {
        double bestDist = aggroRadius;
        for (final HeroEntity hero in heroes) {
          if (hero.isKnockedOut ||
              (hero.state != HeroState.patrolHunt &&
                  hero.state != HeroState.returnTown)) {
            continue;
          }
          if (world != null &&
              activeTownGridSize != null &&
              world.isInsideTownForGrid(hero.position, activeTownGridSize)) {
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
        // Return calmly to camp anchor around town walls.
        if (monster.position.distanceTo(monster.homePosition) > 4.0) {
          Vector2 waypoint = monster.homePosition;
          if (world != null && activeTownGridSize != null) {
            final List<Vector2> outer = TownNavigation.computeOutsideRoute(
              monster.position,
              monster.homePosition,
              world,
              activeTownGridSize,
            );
            if (outer.isNotEmpty) {
              waypoint = outer.first;
            }
          }
          final Vector2 dir = (waypoint - monster.position).normalized();
          if (dir.length > 1e-6) {
            monster.attackDirection = dir;
          }
          final Vector2 prev = monster.position.clone();
          final Vector2 candidate = monster.position.clone()
            ..moveToward(waypoint, monster.effectiveMoveSpeed * dt);
          monster.position = (world != null && activeTownGridSize != null)
              ? TownNavigation.resolveWallCollision(
                  prevPos: prev,
                  desiredPos: candidate,
                  world: world,
                  gridSize: activeTownGridSize,
                  allowGatePassage: false,
                )
              : candidate;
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
        Vector2 waypoint = target.position;
        if (world != null && activeTownGridSize != null) {
          final List<Vector2> outer = TownNavigation.computeOutsideRoute(
            monster.position,
            target.position,
            world,
            activeTownGridSize,
          );
          if (outer.isNotEmpty) {
            waypoint = outer.first;
          }
        }
        final Vector2 dir = (waypoint - monster.position).normalized();
        if (dir.length > 1e-6) {
          monster.attackDirection = dir;
        }
        final Vector2 prev = monster.position.clone();
        final Vector2 candidate = monster.position.clone()
          ..moveToward(waypoint, monster.effectiveMoveSpeed * dt);
        monster.position = (world != null && activeTownGridSize != null)
            ? TownNavigation.resolveWallCollision(
                prevPos: prev,
                desiredPos: candidate,
                world: world,
                gridSize: activeTownGridSize,
                allowGatePassage: false,
              )
            : candidate;
      } else if (monster.attackCooldown <= 0.0) {
        monster.attackCooldown = monster.attackInterval;
        monster.attackLungeRemaining = 0.20;
        final Vector2 dir = (target.position - monster.position).normalized();
        if (dir.length > 1e-6) {
          monster.attackDirection = dir;
        }
        final SimulationEventType attackEventType = monsterAttackRange > 60.0
            ? (monster.archetypeId == 'thorn_goblin'
                ? SimulationEventType.monsterDartShot
                : SimulationEventType.monsterHexBolt)
            : switch (monster.archetypeId) {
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

  /// Updates living monsters inside an active Set-Piece Dungeon room against
  /// [standingParty], including Boss signature mechanics.
  void tickDungeonEnemies({
    required DungeonPortalState portal,
    required List<MonsterEntity> enemies,
    required List<HeroEntity> standingParty,
    required MonsterEntity? Function(String archetypeId, Vector2 pos)
        summonBuilder,
    required double dt,
    required List<SimulationEvent> events,
    bool emitInDungeon = false,
    int bossFuryStacks = 0,
  }) {
    if (standingParty.isEmpty) {
      return;
    }
    final List<MonsterEntity> addedSummons = <MonsterEntity>[];
    final double furyDmgMult = 1.0 + bossFuryStacks * 0.15;
    final double furySpeedMult = math.max(0.55, 1.0 - bossFuryStacks * 0.06);

    for (final MonsterEntity monster in enemies) {
      if (!monster.isAlive) {
        continue;
      }
      monster.tickTimers(dt);
      final double monsterAttackRange = math.max(48.0, monster.attackRangePx);
      final bool applyFury = monster.isElite && bossFuryStacks > 0;

      HeroEntity? target = _findHero(standingParty, monster.targetHeroId);
      if (target == null || target.isDungeonDowned || target.isKnockedOut) {
        double bestDist = double.infinity;
        for (final HeroEntity candidate in standingParty) {
          if (candidate.isDungeonDowned || candidate.isKnockedOut) {
            continue;
          }
          final double d = monster.position.distanceTo(candidate.position);
          if (d < bestDist) {
            bestDist = d;
            target = candidate;
          }
        }
        monster.targetHeroId = target?.id;
      }
      if (target == null) {
        continue;
      }

      final double distToHero = monster.position.distanceTo(target.position);
      if (monster.signatureSkillId != null &&
          monster.signatureCooldown <= 0.0 &&
          distToHero <= 160.0) {
        final bool handledBoss = _executeDungeonBossSkill(
          portal: portal,
          boss: monster,
          primaryTarget: target,
          standingParty: standingParty,
          enemies: enemies,
          addedSummons: addedSummons,
          summonBuilder: summonBuilder,
          events: events,
          emitInDungeon: emitInDungeon,
        );
        if (handledBoss) {
          continue;
        }
        _executeMonsterSignatureSkill(
          monster: monster,
          primaryTarget: target,
          monsters: enemies,
          heroes: standingParty,
          events: events,
          onHeroKnockedOut: (_) {},
          emitInDungeon: emitInDungeon,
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
        final double enrageRate = monster.hasEnraged ? 0.8 : 1.0;
        monster.attackCooldown =
            monster.attackInterval * enrageRate * (applyFury ? furySpeedMult : 1.0);
        monster.attackLungeRemaining = 0.20;
        final Vector2 dir = (target.position - monster.position).normalized();
        if (dir.length > 1e-6) {
          monster.attackDirection = dir;
        }
        final SimulationEventType attackEventType = monsterAttackRange > 60.0
            ? (monster.archetypeId == 'thorn_goblin'
                ? SimulationEventType.monsterDartShot
                : SimulationEventType.monsterHexBolt)
            : switch (monster.archetypeId) {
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
          atkMultiplier:
              (monster.hasEnraged ? 1.4 : 1.0) * (applyFury ? furyDmgMult : 1.0),
          events: events,
          onHeroKnockedOut: (_) {},
          emitInDungeon: emitInDungeon,
        );
      }
    }

    if (addedSummons.isNotEmpty) {
      enemies.addAll(addedSummons);
    }
  }

  bool _executeDungeonBossSkill({
    required DungeonPortalState portal,
    required MonsterEntity boss,
    required HeroEntity primaryTarget,
    required List<HeroEntity> standingParty,
    required List<MonsterEntity> enemies,
    required List<MonsterEntity> addedSummons,
    required MonsterEntity? Function(String archetypeId, Vector2 pos)
        summonBuilder,
    required List<SimulationEvent> events,
    bool emitInDungeon = false,
  }) {
    final String skillId = boss.signatureSkillId ?? '';
    boss.attackLungeRemaining = 0.24;
    final Vector2 dir = (primaryTarget.position - boss.position).normalized();
    if (dir.length > 1e-6) {
      boss.attackDirection = dir;
    }
    switch (skillId) {
      case 'wild_charge':
        boss.signatureCooldown = boss.signatureCooldownSec;
        boss.attackCooldown = boss.attackInterval * 0.9;
        boss.position.moveToward(primaryTarget.position, 44.0);
        primaryTarget.stunRemaining = math.max(primaryTarget.stunRemaining, 1.5);
        _dealMonsterDamage(
          monster: boss,
          target: primaryTarget,
          atkMultiplier: 1.35,
          events: events,
          onHeroKnockedOut: (_) {},
          emitInDungeon: emitInDungeon,
        );
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: 'WILD CHARGE!',
            entityId: boss.id,
          ),
        );
        return true;
      case 'toxic_cauldron':
        boss.signatureCooldown = boss.signatureCooldownSec;
        boss.attackCooldown = boss.attackInterval;
        for (final HeroEntity h in standingParty) {
          if (!h.isDungeonDowned && !h.isKnockedOut) {
            h.applySlow(0.30, 3.0);
            _dealMonsterDamage(
              monster: boss,
              target: h,
              atkMultiplier: 0.85,
              events: events,
              onHeroKnockedOut: (_) {},
              emitInDungeon: emitInDungeon,
            );
          }
        }
        if (enemies.length + addedSummons.length < 4) {
          final MonsterEntity? add = summonBuilder(
            'forest_slime',
            Vector2(boss.position.x - 24.0, boss.position.y + 24.0),
          );
          if (add != null) {
            addedSummons.add(add);
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: 'TOXIC CAULDRON!',
            entityId: boss.id,
          ),
        );
        return true;
      case 'cleave_swipe':
        boss.signatureCooldown = boss.signatureCooldownSec;
        boss.attackCooldown = boss.attackInterval;
        boss.applyThorns(0.20, 4.0);
        for (final HeroEntity h in standingParty) {
          if (!h.isDungeonDowned &&
              !h.isKnockedOut &&
              boss.position.distanceTo(h.position) <= 105.0) {
            _dealMonsterDamage(
              monster: boss,
              target: h,
              atkMultiplier: 1.25,
              events: events,
              onHeroKnockedOut: (_) {},
              emitInDungeon: emitInDungeon,
            );
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: 'CLEAVE & MOLTEN SCALES!',
            entityId: boss.id,
          ),
        );
        return true;
      case 'shadow_nova':
        boss.signatureCooldown = boss.signatureCooldownSec;
        boss.attackCooldown = boss.attackInterval;
        for (final HeroEntity h in standingParty) {
          if (!h.isDungeonDowned && !h.isKnockedOut) {
            h.applySlow(0.45, 2.5);
            _dealMonsterDamage(
              monster: boss,
              target: h,
              atkMultiplier: 1.15,
              events: events,
              onHeroKnockedOut: (_) {},
              emitInDungeon: emitInDungeon,
            );
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: 'SHADOW NOVA!',
            entityId: boss.id,
          ),
        );
        return true;
      case 'apex_sovereign_wrath':
        boss.signatureCooldown = boss.signatureCooldownSec;
        if (!boss.hasEnraged &&
            boss.maxHp > 0 &&
            (boss.currentHp / boss.maxHp) < 0.25) {
          boss.hasEnraged = true;
          events.add(
            SimulationEvent(
              type: SimulationEventType.dungeonBossSkill,
              position: portal.position.clone(),
              text: 'SOVEREIGN ENRAGE!',
              entityId: boss.id,
            ),
          );
        }
        final double enrageMult = boss.hasEnraged ? 1.4 : 1.0;
        boss.attackCooldown = boss.attackInterval * (boss.hasEnraged ? 0.8 : 1.0);
        final bool useMeteorSlam = boss.voidAuraStacks.isEven;
        boss.voidAuraStacks += 1;
        for (final HeroEntity h in standingParty) {
          if (!h.isDungeonDowned && !h.isKnockedOut) {
            if (!useMeteorSlam) {
              h.stunRemaining = math.max(h.stunRemaining, 1.2);
              h.applySlow(0.40, 3.0);
            }
            _dealMonsterDamage(
              monster: boss,
              target: h,
              atkMultiplier: (useMeteorSlam ? 1.35 : 1.05) * enrageMult,
              events: events,
              onHeroKnockedOut: (_) {},
              emitInDungeon: emitInDungeon,
            );
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: useMeteorSlam ? 'METEOR SLAM!' : 'ROYAL ROAR!',
            entityId: boss.id,
          ),
        );
        return true;
      case 'abyssal_void_aura':
        boss.signatureCooldown = boss.signatureCooldownSec;
        boss.attackCooldown = boss.attackInterval;
        boss.voidAuraStacks = math.min(10, boss.voidAuraStacks + 1);
        final double voidMult = 1.0 + boss.voidAuraStacks * 0.15;
        for (final HeroEntity h in standingParty) {
          if (!h.isDungeonDowned && !h.isKnockedOut) {
            h.applySlow(0.35, 2.5);
            _dealMonsterDamage(
              monster: boss,
              target: h,
              atkMultiplier: voidMult,
              events: events,
              onHeroKnockedOut: (_) {},
              emitInDungeon: emitInDungeon,
            );
          }
        }
        events.add(
          SimulationEvent(
            type: SimulationEventType.dungeonBossSkill,
            position: portal.position.clone(),
            text: 'VOID AURA x${boss.voidAuraStacks}!',
            entityId: boss.id,
          ),
        );
        return true;
      default:
        return false;
    }
  }

  void _dealMonsterDamage({
    required MonsterEntity monster,
    required HeroEntity target,
    required double atkMultiplier,
    required List<SimulationEvent> events,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
    bool emitInDungeon = false,
  }) {
    if (target.isKnockedOut || target.isDungeonDowned) {
      return;
    }
    final double raw = monster.atk * atkMultiplier;
    final double mitigation = 100.0 / (100.0 + target.effectiveDef * 4.0);
    double dmg = math.max(1.0, raw * mitigation);
    if (target.hasAegisAura) {
      dmg *= 1.0 - SkillCatalog.aegisAura.damageReduction;
    }
    if (target.hasSanctuaryWard) {
      dmg *= 1.0 - SkillCatalog.sanctuaryWard.damageReduction;
    }
    final int roundedDmg = math.max(1, dmg.round());
    target.applyDamage(roundedDmg.toDouble());
    if (!target.isInDungeon || emitInDungeon) {
      events.add(
        SimulationEvent(
          type: SimulationEventType.damageNumber,
          position: target.position.clone(),
          value: roundedDmg,
          text: '$roundedDmg',
          entityId: target.id,
        ),
      );
    }
    if (target.isKnockedOut) {
      if (monster.targetHeroId == target.id) {
        monster.clearAggro();
      }
      onHeroKnockedOut(target);
    } else if (target.isDungeonDowned && monster.targetHeroId == target.id) {
      monster.clearAggro();
    }
  }

  void _executeMonsterSignatureSkill({
    required MonsterEntity monster,
    required HeroEntity primaryTarget,
    required List<MonsterEntity> monsters,
    required List<HeroEntity> heroes,
    required List<SimulationEvent> events,
    required void Function(HeroEntity downedHero) onHeroKnockedOut,
    bool emitInDungeon = false,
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
      case 'hamstring_lunge':
        monster.position.moveToward(primaryTarget.position, 28.0);
        primaryTarget.applySlow(0.40, 2.5);
        _dealMonsterDamage(
          monster: monster,
          target: primaryTarget,
          atkMultiplier: 1.25,
          events: events,
          onHeroKnockedOut: onHeroKnockedOut,
          emitInDungeon: emitInDungeon,
        );
        events.add(
          SimulationEvent(
            type: SimulationEventType.monsterWolfClaw,
            position: monster.position.clone(),
            targetPosition: primaryTarget.position.clone(),
            entityId: monster.id,
          ),
        );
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
              !hero.isDungeonDowned &&
              (hero.state == HeroState.patrolHunt ||
                  hero.state == HeroState.dungeonCombat) &&
              monster.position.distanceTo(hero.position) <= slamRadius) {
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 1.2,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
              emitInDungeon: emitInDungeon,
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
              !hero.isDungeonDowned &&
              (hero.state == HeroState.patrolHunt ||
                  hero.state == HeroState.dungeonCombat) &&
              monster.position.distanceTo(hero.position) <= cleaveRadius) {
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 0.9,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
              emitInDungeon: emitInDungeon,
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
              !hero.isDungeonDowned &&
              (hero.state == HeroState.patrolHunt ||
                  hero.state == HeroState.dungeonCombat) &&
              monster.position.distanceTo(hero.position) <= breathRadius) {
            hero.applySlow(0.35, 3.0);
            _dealMonsterDamage(
              monster: monster,
              target: hero,
              atkMultiplier: 1.25,
              events: events,
              onHeroKnockedOut: onHeroKnockedOut,
              emitInDungeon: emitInDungeon,
            );
          }
        }
    }
  }

  void _castAllySkill({
    required HeroEntity caster,
    required SkillDefinition skill,
    required HeroEntity targetHero,
    required List<HeroEntity> allHeroes,
    required double acolyteSkillBonus,
    required SkillTreeBonuses skillBonuses,
    required List<SimulationEvent> events,
    bool emitInDungeon = false,
  }) {
    caster.velocity = Vector2.zero();
    caster.skillCooldowns[skill.id] =
        skill.cooldownSec * (1.0 - skillBonuses.cooldownReduction).clamp(0.4, 1.0);
    caster.attackCooldown = caster.effectiveAttackInterval * 0.7;
    caster.attackSwingRemaining = 0.22;
    caster.attackLungeRemaining = 0.18;
    final Vector2 dir = (targetHero.position - caster.position).normalized();
    if (dir.length > 1e-6) {
      caster.attackDirection = dir;
    }

    final double specMysticBonus = skill.requiredClassId != null
        ? skillBonuses.mysticSkillPotencyBonus
        : 0.0;
    final double totalHealBonus =
        acolyteSkillBonus + skillBonuses.magicHealBonus + specMysticBonus;

    if (skill.healAmount > 0) {
      final int healAmt = (skill.healAmount * (1.0 + totalHealBonus)).round();
      final List<HeroEntity> recipients = skill.isPartyAoe
          ? allHeroes
              .where(
                (HeroEntity a) =>
                    !a.isKnockedOut &&
                    !a.isDungeonDowned &&
                    !a.isInsideBuilding &&
                    caster.position.distanceTo(a.position) <= 260.0,
              )
              .toList(growable: false)
          : <HeroEntity>[targetHero];
      for (final HeroEntity recipient in recipients) {
        recipient.heal(healAmt.toDouble());
        if (skill.cleansesDebuffs) {
          recipient.slowRemaining = 0.0;
          recipient.slowMultiplier = 0.0;
          recipient.stunRemaining = 0.0;
        }
        if (skill.damageReduction > 0.0 && skill.durationSec > 0.0) {
          recipient.sanctuaryBuffRemaining = math.max(
            recipient.sanctuaryBuffRemaining,
            skill.durationSec * (1.0 + acolyteSkillBonus),
          );
        }
      }
      if (!caster.isInDungeon || emitInDungeon) {
        events.add(
          SimulationEvent(
            type: skill.requiredClassId != null
                ? (skill.isUltimate
                    ? SimulationEventType.t3UltimateCast
                    : SimulationEventType.t2SkillCast)
                : SimulationEventType.sunbeamHealCast,
            position: caster.position.clone(),
            targetPosition: targetHero.position.clone(),
            value: healAmt,
            text: skill.isPartyAoe ? 'PARTY +$healAmt' : '+$healAmt',
            entityId: targetHero.id,
          ),
        );
      }
      return;
    }

    if (skill.id == SkillCatalog.blessingOfHaste.id) {
      targetHero.hasteBuffRemaining = skill.durationSec * (1.0 + acolyteSkillBonus);
      targetHero.hasteMultiplier = skill.hasteBonus;
      if (!caster.isInDungeon || emitInDungeon) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.hasteBlessingCast,
            position: caster.position.clone(),
            targetPosition: targetHero.position.clone(),
            entityId: targetHero.id,
          ),
        );
      }
      return;
    }

    if (skill.id == SkillCatalog.sanctuaryWard.id) {
      targetHero.sanctuaryBuffRemaining =
          skill.durationSec * (1.0 + acolyteSkillBonus);
      if (!caster.isInDungeon || emitInDungeon) {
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
  }

  void _castSkill({
    required HeroEntity hero,
    required SkillDefinition skill,
    required CombatAction action,
    required List<MonsterEntity> allMonsters,
    required List<HeroEntity> allHeroes,
    required double worldWidth,
    required double worldHeight,
    required double warriorSkillBonus,
    required double mageSpellBonus,
    required double scoutSkillBonus,
    required double acolyteSkillBonus,
    required SkillTreeBonuses skillBonuses,
    required List<SimulationEvent> events,
    required void Function(HeroEntity killer, MonsterEntity defeated)
        onMonsterDefeated,
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
    bool emitInDungeon = false,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    hero.velocity = Vector2.zero();
    hero.skillCooldowns[skill.id] =
        skill.cooldownSec * (1.0 - skillBonuses.cooldownReduction).clamp(0.4, 1.0);

    if (skill.shieldRatio > 0.0) {
      final double shieldScale = 1.0 + skillBonuses.shieldPotencyBonus;
      hero.barrierShieldHp = math.max(
        hero.barrierShieldHp,
        hero.maxHp * skill.shieldRatio * shieldScale,
      );
      if (skill.damageReduction > 0.0 && skill.durationSec > 0.0) {
        hero.sanctuaryBuffRemaining = math.max(
          hero.sanctuaryBuffRemaining,
          skill.durationSec * (1.0 + warriorSkillBonus),
        );
      }
      if (skill.atkMultiplier <= 0.0) {
        hero.attackLungeRemaining = 0.20;
        if (!hero.isInDungeon || emitInDungeon) {
          events.add(
            SimulationEvent(
              type: SimulationEventType.t2SkillCast,
              position: hero.position.clone(),
              text: skill.name,
              entityId: hero.id,
            ),
          );
        }
        return;
      }
    }

    if (skill.id == SkillCatalog.aegisAura.id) {
      hero.aegisBuffRemaining = skill.durationSec * (1.0 + warriorSkillBonus);
      hero.attackLungeRemaining = 0.20;
      if (!hero.isInDungeon || emitInDungeon) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.aegisCast,
            position: hero.position.clone(),
            entityId: hero.id,
          ),
        );
      }
      return;
    }

    if (skill.id == SkillCatalog.evasiveRoll.id) {
      final Vector2 away = action.moveDirection ?? Vector2(0.0, -1.0);
      const double tumbleDist = 62.0;
      final Vector2 prev = hero.position.clone();
      Vector2 candidate = Vector2(
        (hero.position.x + away.x * tumbleDist).clamp(24.0, worldWidth - 24.0),
        (hero.position.y + away.y * tumbleDist).clamp(24.0, worldHeight - 24.0),
      );
      if (world != null && activeTownGridSize != null) {
        candidate = TownNavigation.resolveWallCollision(
          prevPos: prev,
          desiredPos: candidate,
          world: world,
          gridSize: activeTownGridSize,
          allowGatePassage: false,
        );
      }
      hero.position = candidate;
      hero.evasiveBuffRemaining = skill.durationSec * (1.0 + scoutSkillBonus);
      hero.kiteCooldownRemaining = math.max(hero.kiteCooldownRemaining, 1.5);
      hero.attackLungeRemaining = 0.18;
      if (!hero.isInDungeon || emitInDungeon) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.evasiveRollCast,
            position: hero.position.clone(),
            entityId: hero.id,
          ),
        );
      }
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
    final bool isPhysical =
        hero.role == HeroRole.squire || hero.role == HeroRole.scout;
    final double specBonus = skill.requiredClassId != null
        ? (isPhysical
            ? skillBonuses.martialSkillPotencyBonus
            : skillBonuses.mysticSkillPotencyBonus)
        : 0.0;
    final double roleScale = switch (hero.role) {
      HeroRole.squire => 1.0 + warriorSkillBonus + specBonus,
      HeroRole.scout => 1.0 + scoutSkillBonus + specBonus,
      HeroRole.apprentice =>
        1.0 + mageSpellBonus + skillBonuses.magicHealBonus + specBonus,
      HeroRole.acolyte =>
        1.0 + acolyteSkillBonus + skillBonuses.magicHealBonus + specBonus,
    };
    final double spellDamage = hero.effectiveAtk * skill.atkMultiplier * roleScale;

    if (skill.bonusGoldOnHit > 0) {
      hero.pocketGold += skill.bonusGoldOnHit;
      hero.goldEarnedThisTrip += skill.bonusGoldOnHit;
    }

    if (skill.damageAmp > 0.0 && skill.durationSec > 0.0) {
      anchor.applyMarked(skill.damageAmp, skill.durationSec);
    }

    // Ki Palm Strike & Celestial Flurry also restore HP to caster/party.
    if (skill.healAmount > 0) {
      final int healAmt = (skill.healAmount * (1.0 + acolyteSkillBonus)).round();
      if (skill.isPartyAoe) {
        for (final HeroEntity ally in allHeroes) {
          if (!ally.isKnockedOut &&
              !ally.isDungeonDowned &&
              !ally.isInsideBuilding &&
              hero.position.distanceTo(ally.position) <= 220.0) {
            ally.heal(healAmt.toDouble());
          }
        }
      } else {
        hero.heal(healAmt.toDouble());
      }
    }

    if (skill.tauntsEnemies) {
      final double tauntRadius = math.max(90.0, skill.aoeRadiusPx);
      for (final MonsterEntity enemy in allMonsters) {
        if (enemy.isAlive &&
            hero.position.distanceTo(enemy.position) <= tauntRadius) {
          enemy.targetHeroId = hero.id;
        }
      }
      if (!hero.isInDungeon || emitInDungeon) {
        events.add(
          SimulationEvent(
            type: SimulationEventType.tauntCast,
            position: hero.position.clone(),
            radius: tauntRadius,
            text: skill.name,
            entityId: hero.id,
          ),
        );
      }
    }

    final SimulationEventType castType;
    if (skill.id == SkillCatalog.markedTarget.id) {
      castType = SimulationEventType.markedTargetCast;
    } else if (skill.id == SkillCatalog.frostNova.id) {
      castType = SimulationEventType.frostNovaCast;
    } else if (skill.id == SkillCatalog.piercingVolley.id) {
      castType = SimulationEventType.piercingVolleyCast;
    } else if (skill.isUltimate) {
      castType = SimulationEventType.t3UltimateCast;
    } else if (skill.requiredClassId != null) {
      castType = SimulationEventType.t2SkillCast;
    } else {
      castType = SimulationEventType.fireballCast;
    }

    if (!hero.isInDungeon || emitInDungeon) {
      events.add(
        SimulationEvent(
          type: castType,
          position: hero.position.clone(),
          targetPosition: epicenter.clone(),
          radius: skill.aoeRadiusPx,
          text: skill.name,
          entityId: hero.id,
        ),
      );
    }

    final double extraCrit = hero.critChanceBonus +
        (hero.role == HeroRole.scout ? scoutSkillBonus * 0.5 : 0.0);

    // Chain Lightning targets up to `chainTargets` enemies near epicenter.
    if (skill.chainTargets > 0) {
      final List<MonsterEntity> targets = allMonsters
          .where(
            (MonsterEntity e) =>
                e.isAlive && epicenter.distanceTo(e.position) <= skill.aoeRadiusPx + 8.0,
          )
          .toList()
        ..sort(
          (MonsterEntity a, MonsterEntity b) => epicenter
              .distanceTo(a.position)
              .compareTo(epicenter.distanceTo(b.position)),
        );
      for (final MonsterEntity enemy in targets.take(skill.chainTargets)) {
        _dealHeroDamage(
          attacker: hero,
          target: enemy,
          rawDamage: spellDamage,
          extraCritChance: extraCrit,
          allMonsters: allMonsters,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
          emitInDungeon: emitInDungeon,
          world: world,
          activeTownGridSize: activeTownGridSize,
        );
      }
      return;
    }

    final double radius = math.max(24.0, skill.aoeRadiusPx + 8.0);
    for (final MonsterEntity enemy in allMonsters.toList()) {
      if (!enemy.isAlive) {
        continue;
      }
      if (epicenter.distanceTo(enemy.position) <= radius || enemy.id == anchor.id) {
        if (skill.slowMultiplier > 0.0 && skill.durationSec > 0.0) {
          enemy.applySlow(skill.slowMultiplier, skill.durationSec);
        }
        _dealHeroDamage(
          attacker: hero,
          target: enemy,
          rawDamage: spellDamage,
          extraCritChance: extraCrit,
          allMonsters: allMonsters,
          events: events,
          onMonsterDefeated: onMonsterDefeated,
          onHeroKnockedOut: onHeroKnockedOut,
          emitInDungeon: emitInDungeon,
          world: world,
          activeTownGridSize: activeTownGridSize,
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
    List<MonsterEntity> allMonsters = const <MonsterEntity>[],
    void Function(HeroEntity downedHero)? onHeroKnockedOut,
    bool emitInDungeon = false,
    WorldConfig? world,
    int? activeTownGridSize,
  }) {
    final bool isCrit =
        _random.nextDouble() < (0.12 + extraCritChance).clamp(0.0, 0.65);
    final double critMult = isCrit ? 1.5 : 1.0;
    final double markMult = target.isMarked ? (1.0 + target.markedDamageAmp) : 1.0;
    final double eliteMult = target.isElite
        ? (1.0 +
            attacker.quirkEliteBossDamageBonus +
            attacker.relicBossDamageBonus +
            attacker.deedBossDamageBonus +
            attacker.skillTreeBossDamageBonus)
        : 1.0;
    final double mitigation = 100.0 / (100.0 + target.def * 3.0);
    final double mitigated = math.max(
      1.0,
      rawDamage * critMult * markMult * eliteMult * mitigation,
    );
    final int finalDamage = math.max(1, mitigated.round());
    target.applyDamage(finalDamage.toDouble());

    // Camp pack aggro: attacking a wilds monster alerts up to 2 nearby idle campmates.
    if (!attacker.isInDungeon && target.campId.isNotEmpty) {
      int alerted = 0;
      for (final MonsterEntity mate in allMonsters) {
        if (mate.id == target.id ||
            !mate.isAlive ||
            mate.campId != target.campId ||
            mate.targetHeroId != null) {
          continue;
        }
        if (mate.position.distanceTo(target.position) <= 185.0) {
          mate.targetHeroId = attacker.id;
          alerted++;
          if (alerted >= 2) {
            break;
          }
        }
      }
    }

    if (!attacker.isInDungeon || emitInDungeon) {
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
    }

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
