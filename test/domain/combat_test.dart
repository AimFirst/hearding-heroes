import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/combat_system.dart';
import 'package:herding_heroes/domain/models.dart';
import 'package:herding_heroes/domain/simulation_engine.dart';

void main() {
  test('Tactical Combat: Apprentice kites and casts Frost Nova', () {
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 4)
      ..learnSkill(SkillCatalog.frostNova);
    final MonsterEntity wolf = MonsterEntity.createTimberWolf();

    // Apprentice positioned at 50px (inside 72px kite threshold).
    apprentice.position = Vector2(0, 0);
    wolf.position = Vector2(50, 0);

    final CombatAction action =
        CombatSystem.evaluateHeroAction(apprentice, <MonsterEntity>[wolf], 0.1);
    expect(action.type, equals(CombatActionType.kiteBackward));

    // Force distance to 120px and test Frost Nova trigger.
    wolf.position = Vector2(120, 0);
    final CombatAction castAction =
        CombatSystem.evaluateHeroAction(apprentice, <MonsterEntity>[wolf], 0.1);
    expect(castAction.type, equals(CombatActionType.castSkill));
    expect(castAction.skillId, equals('frost_nova'));
  });

  test('Frost Nova applies 60% slow debuff for 3 seconds then expires', () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 4)
      ..learnSkill(SkillCatalog.frostNova)
      ..position = Vector2(0, 0);
    final MonsterEntity wolf = MonsterEntity.createTimberWolf()
      ..position = Vector2(120, 0);

    final CombatAction castAction =
        CombatSystem.evaluateHeroAction(apprentice, <MonsterEntity>[wolf], 0.1);
    expect(castAction.type, equals(CombatActionType.castSkill));
    expect(castAction.skillId, equals('frost_nova'));

    final List<SimulationEvent> events = <SimulationEvent>[];
    combat.executeHeroCombatAction(
      hero: apprentice,
      action: castAction,
      allMonsters: <MonsterEntity>[wolf],
      skillById: const <String, SkillDefinition>{
        'frost_nova': SkillCatalog.frostNova,
      },
      worldWidth: 1600.0,
      worldHeight: 1600.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );

    expect(wolf.isSlowed, isTrue);
    expect(wolf.effectiveMoveSpeed, closeTo(75.0 * 0.4, 1e-6));

    // Advance 3.1s to verify debuff expires cleanly.
    wolf.tickTimers(3.1);
    expect(wolf.isSlowed, isFalse);
    expect(wolf.effectiveMoveSpeed, closeTo(75.0, 1e-6));
  });

  test('Squire Vanguard engages melee, casts Aegis Aura, drinks potion, and flees',
      () {
    final HeroEntity squire = HeroEntity.createSquire(level: 2)
      ..learnSkill(SkillCatalog.aegisAura)
      ..position = Vector2(0, 0);
    final MonsterEntity goblin = MonsterEntity.createThornGoblin()
      ..position = Vector2(36, 0);

    // Full HP with Aegis Aura ready -> casts Aegis Aura immediately.
    final CombatAction castAction =
        CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[goblin], 0.1);
    expect(castAction.type, equals(CombatActionType.castSkill));
    expect(castAction.skillId, equals('aegis_aura'));

    // With Aegis Aura active, performs melee basic attack within 48px.
    squire.aegisBuffRemaining = 5.0;
    final CombatAction meleeAction =
        CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[goblin], 0.1);
    expect(meleeAction.type, equals(CombatActionType.basicAttack));

    // Below 40% HP with 1 potion -> drinks potion.
    squire.potions = 1;
    squire.currentHp = squire.maxHp * 0.35;
    final CombatAction potionAction =
        CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[goblin], 0.1);
    expect(potionAction.type, equals(CombatActionType.drinkPotion));

    // Below 20% HP with 0 potions -> flees.
    squire.potions = 0;
    squire.currentHp = squire.maxHp * 0.15;
    final CombatAction fleeAction =
        CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[goblin], 0.1);
    expect(fleeAction.type, equals(CombatActionType.flee));
  });

  test('Apprentice casts Fireball at range and flees below 30% HP with 0 potions',
      () {
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 2)
      ..learnSkill(SkillCatalog.fireball)
      ..position = Vector2(0, 0);
    final MonsterEntity goblin = MonsterEntity.createThornGoblin()
      ..position = Vector2(140, 0);

    final CombatAction fireballAction = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[goblin],
      0.1,
    );
    expect(fireballAction.type, equals(CombatActionType.castSkill));
    expect(fireballAction.skillId, equals('fireball'));

    // Below 30% HP with 0 potions -> flees.
    apprentice.potions = 0;
    apprentice.currentHp = apprentice.maxHp * 0.25;
    final CombatAction fleeAction = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[goblin],
      0.1,
    );
    expect(fleeAction.type, equals(CombatActionType.flee));
  });

  test('Hero exiting South Gate toward NW Timber Wolf routes around wall without oscillating',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);

    // Clear inner Slime/Goblin camps so Squire targets NW Timber Wolf (300, 300).
    engine.monsters.removeWhere(
      (MonsterEntity m) => m.campId != 'camp_wolves_nw',
    );
    final MonsterEntity nwWolf = engine.monsters.first;

    // Test from just inside South Gate, 0.1px outside South Gate, and 0.1px outside East Gate.
    for (final Vector2 startPos in <Vector2>[
      Vector2(800.0, 1045.0),
      Vector2(800.0, 1056.1),
      Vector2(1056.1, 800.0),
    ]) {
      squire.state = HeroState.patrolHunt;
      squire.currentHp = squire.maxHp.toDouble();
      squire.position = startPos.clone();

      bool exitedTown = false;
      for (int i = 0; i < 250; i++) {
        engine.tick(0.1);
        final bool inside = engine.config.world.isInsideTown(squire.position);
        if (!inside) {
          exitedTown = true;
        } else if (exitedTown) {
          fail(
            'Hero from $startPos re-entered town wall at ${squire.position}',
          );
        }
        if (squire.position.distanceTo(nwWolf.position) < 80.0) {
          break;
        }
      }

      expect(exitedTown, isTrue);
      expect(squire.position.distanceTo(nwWolf.position), lessThan(80.0));
    }
  });

  test('Every hero attack, skill, and monster attack emits distinct VFX events and lunge timers',
      () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity squire = HeroEntity.createSquire()
      ..position = Vector2(100, 100);
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 4)
      ..learnSkill(SkillCatalog.fireball)
      ..position = Vector2(100, 220);

    final MonsterEntity slime = MonsterEntity.createForestSlime()
      ..position = Vector2(130, 100);
    final MonsterEntity goblin = MonsterEntity.createThornGoblin()
      ..position = Vector2(130, 100);
    final MonsterEntity wolf = MonsterEntity.createTimberWolf()
      ..position = Vector2(130, 100);

    // 1. Squire basic attack emits squireSlash and sets lunge + recoil.
    final List<SimulationEvent> events = <SimulationEvent>[];
    final CombatAction squireAction =
        CombatSystem.evaluateHeroAction(squire, <MonsterEntity>[slime], 0.1);
    combat.executeHeroCombatAction(
      hero: squire,
      action: squireAction,
      allMonsters: <MonsterEntity>[slime],
      skillById: const <String, SkillDefinition>{},
      worldWidth: 1600.0,
      worldHeight: 1600.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );
    expect(squire.attackLungeRemaining, greaterThan(0.0));
    expect(slime.hitRecoilRemaining, greaterThan(0.0));
    expect(
      events.any(
        (SimulationEvent e) =>
            e.type == SimulationEventType.squireSlash &&
            e.targetPosition == slime.position,
      ),
      isTrue,
    );

    // 2. Apprentice basic attack (when skills are on cooldown) emits arcaneBolt.
    events.clear();
    apprentice.skillCooldowns[SkillCatalog.fireball.id] = 5.0;
    final CombatAction boltAction = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[wolf],
      0.1,
    );
    expect(boltAction.type, equals(CombatActionType.basicAttack));
    combat.executeHeroCombatAction(
      hero: apprentice,
      action: boltAction,
      allMonsters: <MonsterEntity>[wolf],
      skillById: const <String, SkillDefinition>{
        'fireball': SkillCatalog.fireball,
      },
      worldWidth: 1600.0,
      worldHeight: 1600.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );
    expect(
      events.any(
        (SimulationEvent e) =>
            e.type == SimulationEventType.arcaneBolt &&
            e.targetPosition == wolf.position,
      ),
      isTrue,
    );

    // 3. Fireball emits fireballCast with both caster origin and target epicenter.
    events.clear();
    apprentice.skillCooldowns[SkillCatalog.fireball.id] = 0.0;
    final CombatAction fbAction = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[wolf],
      0.1,
    );
    combat.executeHeroCombatAction(
      hero: apprentice,
      action: fbAction,
      allMonsters: <MonsterEntity>[wolf],
      skillById: const <String, SkillDefinition>{
        'fireball': SkillCatalog.fireball,
      },
      worldWidth: 1600.0,
      worldHeight: 1600.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );
    expect(
      events.any(
        (SimulationEvent e) =>
            e.type == SimulationEventType.fireballCast &&
            e.position == apprentice.position &&
            e.targetPosition == wolf.position,
      ),
      isTrue,
    );

    // 4. Each monster archetype emits its own attack animation event & lunge.
    squire.state = HeroState.patrolHunt;
    squire.currentHp = 999.0;
    for (final (MonsterEntity monster, SimulationEventType expectedType) in <(
      MonsterEntity,
      SimulationEventType,
    )>[
      (slime, SimulationEventType.monsterSlimeSlam),
      (goblin, SimulationEventType.monsterGoblinBash),
      (wolf, SimulationEventType.monsterWolfClaw),
    ]) {
      events.clear();
      monster.attackCooldown = 0.0;
      monster.position = Vector2(125, 100);
      combat.tickMonsters(
        monsters: <MonsterEntity>[monster],
        heroes: <HeroEntity>[squire],
        dt: 0.1,
        events: events,
        onHeroKnockedOut: (_) {},
      );
      expect(monster.attackLungeRemaining, greaterThan(0.0));
      expect(
        events.any(
          (SimulationEvent e) =>
              e.type == expectedType && e.targetPosition == squire.position,
        ),
        isTrue,
      );
    }
  });

  test('Outdoor heroes and monsters separate cleanly without stacking on top of each other',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final List<MonsterEntity> slimes = engine.monsters
        .where((MonsterEntity m) => m.campId == 'camp_slimes_1')
        .toList();
    expect(slimes.length, equals(2));

    // Stack 2 outdoor heroes and 2 slimes at the exact same coordinate.
    final HeroEntity h1 = engine.heroes[0];
    final HeroEntity h2 = engine.heroes[1];
    h1
      ..insideBuildingId = null
      ..state = HeroState.patrolHunt
      ..position = Vector2(650.0, 1250.0);
    h2
      ..insideBuildingId = null
      ..state = HeroState.patrolHunt
      ..position = Vector2(650.0, 1250.0);
    for (final MonsterEntity s in slimes) {
      s.position = Vector2(650.0, 1250.0);
    }

    for (int i = 0; i < 10; i++) {
      engine.tick(0.1);
    }

    expect(h1.position.distanceTo(h2.position), greaterThanOrEqualTo(26.0));
    expect(
      slimes[0].position.distanceTo(slimes[1].position),
      greaterThanOrEqualTo(26.0),
    );
    for (final HeroEntity h in <HeroEntity>[h1, h2]) {
      expect(engine.config.world.isInsideTown(h.position), isFalse);
      for (final MonsterEntity s in slimes) {
        if (s.isAlive) {
          expect(h.position.distanceTo(s.position), greaterThanOrEqualTo(26.0));
        }
      }
    }
  });

  test('Strong Apprentice does not kite a Timber Wolf it can quickly defeat', () {
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 10)
      ..position = Vector2(500.0, 500.0);
    final MonsterEntity wolf = MonsterEntity.createTimberWolf()
      ..position = Vector2(536.0, 500.0); // Well inside 57.6px trigger distance.

    final CombatAction action = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[wolf],
      0.1,
      worldWidth: 3200.0,
      worldHeight: 3200.0,
    );
    expect(action.type, equals(CombatActionType.basicAttack));
  });

  test('Cornered Acolyte and Apprentice stand ground and attack instead of stalling',
      () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity acolyte = HeroEntity.createAcolyte(level: 3)
      ..position = Vector2(24.0, 3176.0)
      ..state = HeroState.patrolHunt;
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 3)
      ..position = Vector2(36.0, 3164.0)
      ..state = HeroState.patrolHunt;
    final MonsterEntity w1 = MonsterEntity.createTimberWolf(id: 'cw1')
      ..position = Vector2(24.0, 3130.0);
    final MonsterEntity w2 = MonsterEntity.createTimberWolf(id: 'cw2')
      ..position = Vector2(72.0, 3176.0);
    final List<MonsterEntity> wolves = <MonsterEntity>[w1, w2];
    final double totalHpBefore = w1.currentHp + w2.currentHp;

    for (int i = 0; i < 40; i++) {
      for (final HeroEntity hero in <HeroEntity>[acolyte, apprentice]) {
        hero.tickTimers(0.1);
        final CombatAction action = CombatSystem.evaluateHeroAction(
          hero,
          wolves,
          0.1,
          allies: <HeroEntity>[acolyte, apprentice],
          worldWidth: 3200.0,
          worldHeight: 3200.0,
        );
        expect(action.type, isNot(equals(CombatActionType.kiteBackward)));
        combat.executeHeroCombatAction(
          hero: hero,
          action: action,
          allMonsters: wolves,
          skillById: const <String, SkillDefinition>{},
          worldWidth: 3200.0,
          worldHeight: 3200.0,
          dt: 0.1,
          potionPotencyBonus: 0.0,
          warriorSkillBonus: 0.0,
          mageSpellBonus: 0.0,
          events: <SimulationEvent>[],
          onMonsterDefeated: (_, __) {},
        );
      }
      expect(acolyte.currentHp, greaterThanOrEqualTo(0.0));
      expect(apprentice.currentHp, greaterThanOrEqualTo(0.0));
    }

    expect(w1.currentHp + w2.currentHp, lessThan(totalHpBefore));
  });

  test('Border kiting steers into open space and ends burst so hero lands attacks',
      () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity apprentice = HeroEntity.createApprentice(level: 1)
      ..position = Vector2(60.0, 1600.0)
      ..state = HeroState.patrolHunt;
    // Strong wolf that does threaten Lv.1 Apprentice so kiting triggers.
    final MonsterEntity wolf = MonsterEntity(
      id: 'fast_wolf',
      archetypeId: 'timber_wolf',
      campId: 'c1',
      name: 'Timber Wolf',
      level: 3,
      maxHp: 220,
      atk: 24,
      def: 4,
      moveSpeed: 96.0,
      attackInterval: 1.2,
      xpReward: 40,
      goldDrop: 20,
      position: Vector2(96.0, 1600.0),
    );

    final CombatAction firstAction = CombatSystem.evaluateHeroAction(
      apprentice,
      <MonsterEntity>[wolf],
      0.05,
      worldWidth: 3200.0,
      worldHeight: 3200.0,
    );
    expect(firstAction.type, equals(CombatActionType.kiteBackward));
    expect(firstAction.moveDirection, isNotNull);
    // Must deflect away from left world border (not straight left).
    expect(firstAction.moveDirection!.x, greaterThanOrEqualTo(-0.05));

    bool landedAttack = false;
    final double hpBefore = wolf.currentHp;
    for (int i = 0; i < 40; i++) {
      apprentice.tickTimers(0.05);
      final CombatAction action = CombatSystem.evaluateHeroAction(
        apprentice,
        <MonsterEntity>[wolf],
        0.05,
        worldWidth: 3200.0,
        worldHeight: 3200.0,
      );
      if (action.type == CombatActionType.basicAttack) {
        landedAttack = true;
      }
      combat.executeHeroCombatAction(
        hero: apprentice,
        action: action,
        allMonsters: <MonsterEntity>[wolf],
        skillById: const <String, SkillDefinition>{},
        worldWidth: 3200.0,
        worldHeight: 3200.0,
        dt: 0.05,
        potionPotencyBonus: 0.0,
        warriorSkillBonus: 0.0,
        mageSpellBonus: 0.0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
      );
      wolf.position.moveToward(apprentice.position, wolf.moveSpeed * 0.05);
    }

    expect(landedAttack, isTrue);
    expect(wolf.currentHp, lessThan(hpBefore));
  });
}
