import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('Scout uses kiting, Marked Target (+25% dmg amp), and Piercing Volley',
      () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity scout = HeroEntity.createScout(level: 4)
      ..learnSkill(SkillCatalog.markedTarget)
      ..learnSkill(SkillCatalog.piercingVolley)
      ..learnSkill(SkillCatalog.evasiveRoll)
      ..position = Vector2(0.0, 0.0);
    final MonsterEntity golem = MonsterEntity.createMossGolem()
      ..position = Vector2(130.0, 0.0);

    // 1. At range with Marked Target ready -> casts Marked Target.
    final CombatAction markAction = CombatSystem.evaluateHeroAction(
      scout,
      <MonsterEntity>[golem],
      0.1,
    );
    expect(markAction.type, equals(CombatActionType.castSkill));
    expect(markAction.skillId, equals('marked_target'));

    final List<SimulationEvent> events = <SimulationEvent>[];
    combat.executeHeroCombatAction(
      hero: scout,
      action: markAction,
      allMonsters: <MonsterEntity>[golem],
      skillById: <String, SkillDefinition>{
        for (final SkillDefinition s in SkillCatalog.allV02) s.id: s,
      },
      worldWidth: 3200.0,
      worldHeight: 3200.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );
    expect(golem.isMarked, isTrue);
    expect(golem.markedDamageAmp, closeTo(0.25, 1e-6));

    // 2. Next action with Marked active -> casts Piercing Volley.
    final CombatAction volleyAction = CombatSystem.evaluateHeroAction(
      scout,
      <MonsterEntity>[golem],
      0.1,
    );
    expect(volleyAction.type, equals(CombatActionType.castSkill));
    expect(volleyAction.skillId, equals('piercing_volley'));

    // 3. When enemy closes inside 72px kite buffer -> uses Evasive Roll tumble.
    golem.position = Vector2(40.0, 0.0);
    final CombatAction rollAction = CombatSystem.evaluateHeroAction(
      scout,
      <MonsterEntity>[golem],
      0.1,
    );
    expect(rollAction.type, equals(CombatActionType.castSkill));
    expect(rollAction.skillId, equals('evasive_roll'));
  });

  test('Acolyte heals injured allies with Sunbeam Heal and casts Sanctuary Ward / Haste',
      () {
    final CombatSystem combat = CombatSystem();
    final HeroEntity acolyte = HeroEntity.createAcolyte(level: 4)
      ..learnSkill(SkillCatalog.sunbeamHeal)
      ..learnSkill(SkillCatalog.sanctuaryWard)
      ..learnSkill(SkillCatalog.blessingOfHaste)
      ..position = Vector2(100.0, 100.0);
    final HeroEntity squire = HeroEntity.createSquire(level: 4)
      ..position = Vector2(150.0, 100.0);
    squire.currentHp = squire.maxHp * 0.45;
    final MonsterEntity wolf = MonsterEntity.createTimberWolf()
      ..position = Vector2(210.0, 100.0);

    final double hpBefore = squire.currentHp;
    final CombatAction healAction = CombatSystem.evaluateHeroAction(
      acolyte,
      <MonsterEntity>[wolf],
      0.1,
      allies: <HeroEntity>[squire, acolyte],
    );
    expect(healAction.type, equals(CombatActionType.castAllySkill));
    expect(healAction.skillId, equals('sunbeam_heal'));
    expect(healAction.targetHeroId, equals(squire.id));

    final List<SimulationEvent> events = <SimulationEvent>[];
    combat.executeHeroCombatAction(
      hero: acolyte,
      action: healAction,
      allMonsters: <MonsterEntity>[wolf],
      allHeroes: <HeroEntity>[squire, acolyte],
      skillById: <String, SkillDefinition>{
        for (final SkillDefinition s in SkillCatalog.allV02) s.id: s,
      },
      worldWidth: 3200.0,
      worldHeight: 3200.0,
      dt: 0.1,
      potionPotencyBonus: 0.0,
      warriorSkillBonus: 0.0,
      mageSpellBonus: 0.0,
      events: events,
      onMonsterDefeated: (_, __) {},
    );
    expect(squire.currentHp, greaterThan(hpBefore));

    // With Sunbeam Heal on cooldown and ally < 80% HP -> casts Sanctuary Ward.
    squire.currentHp = squire.maxHp * 0.72;
    final CombatAction wardAction = CombatSystem.evaluateHeroAction(
      acolyte,
      <MonsterEntity>[wolf],
      0.1,
      allies: <HeroEntity>[squire, acolyte],
    );
    expect(wardAction.type, equals(CombatActionType.castAllySkill));
    expect(wardAction.skillId, equals('sanctuary_ward'));

    // Next -> Blessing of Haste.
    squire.sanctuaryBuffRemaining = 5.0;
    final CombatAction hasteAction = CombatSystem.evaluateHeroAction(
      acolyte,
      <MonsterEntity>[wolf],
      0.1,
      allies: <HeroEntity>[squire, acolyte],
    );
    expect(hasteAction.type, equals(CombatActionType.castAllySkill));
    expect(hasteAction.skillId, equals('blessing_of_haste'));
  });

  test('Ring 2 & 3 monsters execute signature skills and Elites drop Boss Shards',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();
    final HeroEntity squire = engine.heroes.first
      ..state = HeroState.patrolHunt
      ..level = 20
      ..position = Vector2(200.0, 200.0);
    squire.currentHp = squire.maxHp.toDouble();

    // 1. Mire Lurker Shaman casts Murky Mend to heal an injured Hydra ally.
    final MonsterEntity hydra = MonsterEntity.createDeepSwampHydra()
      ..position = Vector2(230.0, 200.0)
      ..currentHp = 400.0;
    final MonsterEntity shaman = MonsterEntity.createMireLurkerShaman()
      ..position = Vector2(260.0, 200.0)
      ..signatureCooldown = 0.0;

    final List<SimulationEvent> events = <SimulationEvent>[];
    engine.combat.tickMonsters(
      monsters: <MonsterEntity>[hydra, shaman],
      heroes: <HeroEntity>[squire],
      dt: 0.1,
      events: events,
      onHeroKnockedOut: (_) {},
    );
    expect(hydra.currentHp, closeTo(445.0, 1e-6));
    expect(
      events.any(
        (SimulationEvent e) => e.type == SimulationEventType.monsterMurkyMend,
      ),
      isTrue,
    );

    // 2. Briar Dreadknight activates Thorny Bulwark & Glacial Wyrm breathes Frostfire.
    final MonsterEntity knight = MonsterEntity.createBriarDreadknight()
      ..position = Vector2(230.0, 200.0)
      ..signatureCooldown = 0.0;
    final MonsterEntity wyrm = MonsterEntity.createGlacialWyrm()
      ..position = Vector2(240.0, 200.0)
      ..signatureCooldown = 0.0;

    events.clear();
    engine.combat.tickMonsters(
      monsters: <MonsterEntity>[knight, wyrm],
      heroes: <HeroEntity>[squire],
      dt: 0.1,
      events: events,
      onHeroKnockedOut: (_) {},
    );
    expect(knight.hasThorns, isTrue);
    expect(squire.isSlowed, isTrue);
    expect(wyrm.visualScale, equals(1.4));
    expect(hydra.visualScale, equals(1.35));

    // 3. Defeating Glacial Wyrm (100% Boss Shard chance) awards 2 Boss Shards.
    engine.bossShards = 0;
    engine.monsters.add(wyrm);
    wyrm.currentHp = 1.0;
    squire.position = wyrm.position + Vector2(20, 0);
    squire.targetMonsterId = wyrm.id;
    for (int i = 0; i < 40 && wyrm.isAlive; i++) {
      engine.tick(0.1);
    }
    expect(wyrm.isAlive, isFalse);
    expect(engine.bossShards, greaterThanOrEqualTo(2));
  });
}
