import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('GameConfig.fromJsonString parses v03_config.json cleanly', () {
    final String rawJson = File('assets/data/v03_config.json').readAsStringSync();
    final GameConfig config = GameConfig.fromJsonString(rawJson);

    expect(config.version, equals('0.3.0'));
    expect(config.dungeons.length, equals(4));
    expect(config.dungeons.first.id, equals('boar_alpha_den'));
    expect(config.dungeons.first.requiredCharterStar, equals(1));
    expect(config.dungeons.first.bossShardReward, equals(3));

    // 4 v0.2 blueprints + 8 Class Specialization Halls = 12 buildables.
    expect(config.buildableCatalog.length, equals(12));
    // 9 starter skills + 16 Tier 2/3 specialization skills = 25 skills.
    expect(config.skills.length, equals(25));
  });

  test('Player assigns Career Goal and Lv.10 / Lv.20 hero autonomously buys Promotion Crest',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final HeroEntity app = engine.heroes
        .firstWhere((HeroEntity h) => h.role == HeroRole.apprentice);
    expect(app.classId, equals(HeroClassId.apprentice));
    expect(app.aiRole, equals(CombatAiRole.backlineStriker));

    // Selecting Spellblade sets goal; hero cannot promote before Charter 3★ & building Runic Forge.
    expect(engine.setHeroCareerGoal(app.id, HeroClassId.spellblade), isTrue);
    expect(app.careerGoalClassId, equals(HeroClassId.spellblade));

    app.level = 10;
    app.pocketGold = 500;
    expect(engine.economy.canPurchaseCareerGoal(app, engine.buildings), isFalse);

    // Promote Town Charter to 3-Star and construct Runic Forge (3x3).
    engine.charterStarRank = 3;
    engine.activeTownGridSize = 16;
    engine.treasuryGold = 5000;
    final (int, int)? forgeSlot = engine.findFirstOpenTile(3, 3);
    expect(forgeSlot, isNotNull);
    final BuildingState? forge =
        engine.constructBuilding('runic_forge', forgeSlot!.$1, forgeSlot.$2);
    expect(forge, isNotNull);
    expect(forge!.kind, equals(BuildingKind.specializationHall));

    // Now hero fulfills goal autonomously during trainGuild phase.
    expect(engine.economy.canPurchaseCareerGoal(app, engine.buildings), isTrue);
    app.state = HeroState.trainGuild;
    for (int i = 0; i < 80 && app.classId != HeroClassId.spellblade; i++) {
      engine.tick(0.1);
    }

    expect(app.classId, equals(HeroClassId.spellblade));
    expect(app.classDisplayName, equals('Spellblade'));
    expect(app.classTier, equals(2));
    // Apprentice (backlineStriker) promoted into Spellblade switches AI role to melee Vanguard!
    expect(app.aiRole, equals(CombatAiRole.frontlineVanguard));
    expect(app.effectiveAttackRange, closeTo(54.0, 1e-6));
    expect(app.careerGoalClassId, isNull);
    expect(app.pocketGold, lessThan(500));

    // Tier-3 Capstone Arcane Knight is blocked until 4-Star Charter + Grandmaster Wing!
    expect(engine.upgradeToGrandmasterWing(forge.id), isFalse);
    expect(engine.setHeroCareerGoal(app.id, HeroClassId.arcaneKnight), isTrue);
    app.level = 20;
    app.pocketGold = 1200;
    expect(engine.economy.canPurchaseCareerGoal(app, engine.buildings), isFalse);

    // Tier-3 skill ArcaneNova Slash cannot be researched until Grandmaster Wing built.
    expect(engine.researchSkill(SkillCatalog.arcaneNovaSlash.id), isFalse);

    engine.charterStarRank = 4;
    expect(engine.upgradeToGrandmasterWing(forge.id), isTrue);
    expect(forge.hasGrandmasterWing, isTrue);

    expect(engine.researchSkill(SkillCatalog.arcaneNovaSlash.id), isTrue);
    expect(engine.economy.canPurchaseCareerGoal(app, engine.buildings), isTrue);

    app.state = HeroState.trainGuild;
    for (int i = 0; i < 120 && app.classId != HeroClassId.arcaneKnight; i++) {
      engine.tick(0.1);
    }
    expect(app.classId, equals(HeroClassId.arcaneKnight));
    expect(app.classTier, equals(3));
  });

  test('MeleeBruiserStrategy closes into melee and off-heals allies for Battle Monk',
      () {
    final HeroEntity monk = HeroEntity.createAcolyte(
      id: 'monk_1',
      level: 10,
      position: Vector2(400.0, 400.0),
    );
    monk.classId = HeroClassId.battleMonk;
    monk.aiRole = CombatAiRole.meleeBruiser;
    monk.learnSkill(SkillCatalog.sunbeamHeal);
    monk.learnSkill(SkillCatalog.kiPalmStrike);

    final HeroEntity woundedTank = HeroEntity.createSquire(
      id: 'tank_1',
      position: Vector2(440.0, 410.0),
    );
    woundedTank.currentHp = woundedTank.maxHp * 0.4;

    final MonsterEntity wolf = MonsterEntity.createTimberWolf(
      position: Vector2(445.0, 400.0),
    );

    // With wounded ally below 55% HP, Battle Monk heals first.
    final CombatAction healAct = CombatSystem.evaluateHeroAction(
      monk,
      <MonsterEntity>[wolf],
      0.1,
      allies: <HeroEntity>[monk, woundedTank],
    );
    expect(healAct.type, equals(CombatActionType.castAllySkill));
    expect(healAct.skillId, equals(SkillCatalog.sunbeamHeal.id));

    // Once tank is healed, Battle Monk casts Ki Palm Strike in melee range.
    monk.skillCooldowns[SkillCatalog.sunbeamHeal.id] = 6.0;
    woundedTank.currentHp = woundedTank.maxHp.toDouble();
    final CombatAction strikeAct = CombatSystem.evaluateHeroAction(
      monk,
      <MonsterEntity>[wolf],
      0.1,
      allies: <HeroEntity>[monk, woundedTank],
    );
    expect(strikeAct.type, equals(CombatActionType.castSkill));
    expect(strikeAct.skillId, equals(SkillCatalog.kiPalmStrike.id));
  });
}
