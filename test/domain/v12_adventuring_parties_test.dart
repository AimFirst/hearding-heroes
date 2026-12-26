import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v1.2b Cozy Adventuring Parties', () {
    test('setHeroParty & cycleHeroParty enforce 1..4 bounds and max 4 members', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      while (engine.heroes.length < 5) {
        engine.heroes.add(
          HeroEntity.createSquire(
            id: 'extra_${engine.heroes.length + 1}',
            name: 'Extra ${engine.heroes.length + 1}',
            position: engine.config.world.townCenter.clone(),
          ),
        );
      }

      // Invalid party IDs rejected.
      expect(engine.setHeroParty(engine.heroes[0].id, 0), isFalse);
      expect(engine.setHeroParty(engine.heroes[0].id, 5), isFalse);

      // Fill Party 1 to 4/4; 5th hero rejected.
      for (int i = 0; i < 4; i++) {
        expect(engine.setHeroParty(engine.heroes[i].id, 1), isTrue);
      }
      expect(engine.setHeroParty(engine.heroes[4].id, 1), isFalse);

      // Cycling hero #5 skips full Party 1 and lands on Party 2.
      expect(engine.cycleHeroParty(engine.heroes[4].id), equals(2));
      expect(engine.heroes[4].partyId, equals(2));

      // Moving back to Solo clears partyId cleanly.
      expect(engine.setHeroParty(engine.heroes[0].id, null), isTrue);
      expect(engine.heroes[0].partyId, isNull);
    });

    test('Shared Target Anchor pulls squadmate to partner camp', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity lead = engine.heroes[0];
      final HeroEntity mate = engine.heroes[1];
      engine.setHeroParty(lead.id, 1);
      engine.setHeroParty(mate.id, 1);

      final MonsterEntity wolf = engine.monsters.firstWhere(
        (MonsterEntity m) => m.archetypeId == 'timber_wolf',
      );
      final MonsterEntity slime = engine.monsters.firstWhere(
        (MonsterEntity m) => m.archetypeId == 'forest_slime',
      );

      lead.insideBuildingId = null;
      lead.state = HeroState.patrolHunt;
      lead.position = wolf.position.clone() + Vector2(30, 0);
      lead.targetMonsterId = wolf.id;
      lead.targetCampId = wolf.campId;

      // Place mate right next to a slime far away; mate should still anchor to wolf's camp.
      mate.insideBuildingId = null;
      mate.state = HeroState.patrolHunt;
      mate.position = slime.position.clone() + Vector2(20, 0);
      mate.targetMonsterId = null;
      mate.targetCampId = null;

      engine.heroAi.tickHero(
        hero: mate,
        buildings: engine.buildings,
        monsters: engine.monsters,
        camps: engine.camps,
        unlockedItemIds: engine.unlockedItemIds,
        researchedSkillIds: engine.researchedSkillIds,
        dt: 0.1,
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
        activeTownGridSize: engine.activeTownGridSize,
        charterStarRank: engine.charterStarRank,
        allHeroes: engine.heroes,
      );
      expect(mate.targetCampId, equals(wolf.campId));
    });

    test('Gate Rally waits up to 12s for ready squadmate, skips KO, never deadlocks', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity lead = engine.heroes[0];
      final HeroEntity mate = engine.heroes[1];
      engine.setHeroParty(lead.id, 1);
      engine.setHeroParty(mate.id, 1);

      lead.insideBuildingId = null;
      lead.position = engine.config.world.townCenter.clone();
      lead.state = HeroState.patrolHunt;

      mate.insideBuildingId = 'inn_cozy_tavern';
      mate.state = HeroState.shopTown;
      mate.recoveryNapRemaining = 0.0;

      // After 1.0s, lead should still be rallying inside town.
      for (int i = 0; i < 10; i++) {
        engine.heroAi.tickHero(
          hero: lead,
          buildings: engine.buildings,
          monsters: engine.monsters,
          camps: engine.camps,
          unlockedItemIds: engine.unlockedItemIds,
          researchedSkillIds: engine.researchedSkillIds,
          dt: 0.1,
          getTreasury: () => engine.treasuryGold,
          setTreasury: (int v) => engine.treasuryGold = v,
          events: <SimulationEvent>[],
          onMonsterDefeated: (_, __) {},
          activeTownGridSize: engine.activeTownGridSize,
          charterStarRank: engine.charterStarRank,
          allHeroes: engine.heroes,
        );
      }
      expect(lead.statusText, contains('Waiting for Crimson'));
      expect(lead.partyRallyWaitSec, greaterThan(0.5));

      // Advance past 12.0s cap: lead departs regardless.
      for (int i = 0; i < 120; i++) {
        engine.heroAi.tickHero(
          hero: lead,
          buildings: engine.buildings,
          monsters: engine.monsters,
          camps: engine.camps,
          unlockedItemIds: engine.unlockedItemIds,
          researchedSkillIds: engine.researchedSkillIds,
          dt: 0.1,
          getTreasury: () => engine.treasuryGold,
          setTreasury: (int v) => engine.treasuryGold = v,
          events: <SimulationEvent>[],
          onMonsterDefeated: (_, __) {},
          activeTownGridSize: engine.activeTownGridSize,
          charterStarRank: engine.charterStarRank,
          allHeroes: engine.heroes,
        );
      }
      expect(lead.statusText, isNot(contains('Waiting for Crimson')));

      // When squadmate is KO'd, a fresh hero does NOT wait at the gate.
      lead.partyRallyWaitSec = 0.0;
      lead.position = engine.config.world.townCenter.clone();
      mate.state = HeroState.knockedOut;
      engine.heroAi.tickHero(
        hero: lead,
        buildings: engine.buildings,
        monsters: engine.monsters,
        camps: engine.camps,
        unlockedItemIds: engine.unlockedItemIds,
        researchedSkillIds: engine.researchedSkillIds,
        dt: 0.1,
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
        activeTownGridSize: engine.activeTownGridSize,
        charterStarRank: engine.charterStarRank,
        allHeroes: engine.heroes,
      );
      expect(lead.partyRallyWaitSec, equals(0.0));
    });

    test('Squad Synergy grants +5% DEF when nearby & persists partyId', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity a = engine.heroes[0]..insideBuildingId = null;
      final HeroEntity b = engine.heroes[1]..insideBuildingId = null;
      final int soloDef = a.effectiveDef;

      engine.setHeroParty(a.id, 3);
      engine.setHeroParty(b.id, 3);
      a.position = Vector2(1600, 1600);
      b.position = Vector2(1660, 1600);
      engine.tick(0.01);
      expect(a.partySynergyDefBonus,
          closeTo(AdventuringPartyCatalog.partySynergyDefBonus, 1e-6));
      expect(a.effectiveDef, greaterThanOrEqualTo(soloDef));

      // Moving apart removes synergy bonus.
      b.position = Vector2(2100, 2100);
      engine.tick(0.01);
      expect(a.partySynergyDefBonus, equals(0.0));

      // SaveSnapshot preserves partyId cleanly.
      final String rawV04 = File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig config = GameConfig.fromJsonString(rawV04);
      final SaveSnapshot snap = engine.exportSnapshot(
        saveRevision: 1,
        savedAtUtc: DateTime.utc(2026, 12, 25),
        deviceId: 'party-test',
      );
      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(config, snap);
      expect(restored.heroes[0].partyId, equals(3));
      expect(restored.heroes[1].partyId, equals(3));
    });

    test('Synced Town Return recalls nearby squadmates with >=55% bag', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final HeroEntity a = engine.heroes[0]
        ..insideBuildingId = null
        ..state = HeroState.patrolHunt
        ..position = Vector2(2050, 1600)
        ..goldEarnedThisTrip = engine.config.simulation.bagReturnThresholdGold;
      final HeroEntity b = engine.heroes[1]
        ..insideBuildingId = null
        ..state = HeroState.patrolHunt
        ..position = Vector2(2110, 1600)
        ..goldEarnedThisTrip =
            (engine.config.simulation.bagReturnThresholdGold * 0.60).round();
      engine.setHeroParty(a.id, 1);
      engine.setHeroParty(b.id, 1);

      engine.heroAi.tickHero(
        hero: a,
        buildings: engine.buildings,
        monsters: engine.monsters,
        camps: engine.camps,
        unlockedItemIds: engine.unlockedItemIds,
        researchedSkillIds: engine.researchedSkillIds,
        dt: 0.1,
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
        activeTownGridSize: engine.activeTownGridSize,
        charterStarRank: engine.charterStarRank,
        allHeroes: engine.heroes,
      );
      expect(a.state, equals(HeroState.returnTown));
      expect(b.state, equals(HeroState.returnTown));
      expect(b.statusText, equals('Returning with squad'));
    });

    test('Party-First Anchoring binds Acolyte & Striker to own party vanguard', () {
      final HeroEntity nonPartyTank = HeroEntity.createSquire(
        id: 'other_tank',
        name: 'Stranger Tank',
        position: Vector2(2100, 1600),
      )..state = HeroState.patrolHunt;
      final HeroEntity partyTank = HeroEntity.createSquire(
        id: 'party_tank',
        name: 'Squad Tank',
        position: Vector2(2190, 1600),
      )
        ..partyId = 2
        ..state = HeroState.patrolHunt;
      final HeroEntity partyAcolyte = HeroEntity.createAcolyte(
        id: 'party_acolyte',
        name: 'Squad Healer',
        position: Vector2(2050, 1600),
      )
        ..partyId = 2
        ..state = HeroState.patrolHunt;
      final HeroEntity partyScout = HeroEntity.createScout(
        id: 'party_scout',
        name: 'Squad Scout',
        position: Vector2(2000, 1600),
      )
        ..partyId = 2
        ..state = HeroState.patrolHunt;
      final MonsterEntity farMob = MonsterEntity.createTimberWolf(
        position: Vector2(2450, 1600),
      );

      final CombatAction healAct = CombatSystem.evaluateHeroAction(
        partyAcolyte,
        <MonsterEntity>[farMob],
        0.1,
        allies: <HeroEntity>[nonPartyTank, partyTank, partyAcolyte],
      );
      expect(healAct.type, equals(CombatActionType.followAlly));
      expect(healAct.targetHeroId, equals(partyTank.id));

      final CombatAction scoutAct = CombatSystem.evaluateHeroAction(
        partyScout,
        <MonsterEntity>[farMob],
        0.1,
        allies: <HeroEntity>[nonPartyTank, partyTank, partyScout],
      );
      expect(scoutAct.type, equals(CombatActionType.followAlly));
      expect(scoutAct.targetHeroId, equals(partyTank.id));
    });

    test('Pace-Matching March throttles fast Scout far ahead of trailing squadmate', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final MonsterEntity farMob = engine.monsters.firstWhere(
        (MonsterEntity m) => m.archetypeId == 'timber_wolf',
      );
      final HeroEntity scout = HeroEntity.createScout(
        id: 'pace_scout',
        name: 'Fast Scout',
        position: farMob.position + Vector2(-320, 0),
      )
        ..partyId = 4
        ..state = HeroState.patrolHunt
        ..targetMonsterId = farMob.id
        ..targetCampId = farMob.campId;
      final HeroEntity mage = HeroEntity.createApprentice(
        id: 'pace_mage',
        name: 'Slow Mage',
        position: farMob.position + Vector2(-460, 0),
      )
        ..partyId = 4
        ..state = HeroState.patrolHunt
        ..targetMonsterId = farMob.id
        ..targetCampId = farMob.campId;
      final Vector2 startPos = scout.position.clone();
      final double fullStep = scout.effectiveMoveSpeed * 0.1;

      engine.heroAi.tickHero(
        hero: scout,
        buildings: engine.buildings,
        monsters: engine.monsters,
        camps: engine.camps,
        unlockedItemIds: engine.unlockedItemIds,
        researchedSkillIds: engine.researchedSkillIds,
        dt: 0.1,
        getTreasury: () => engine.treasuryGold,
        setTreasury: (int v) => engine.treasuryGold = v,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
        activeTownGridSize: engine.activeTownGridSize,
        charterStarRank: engine.charterStarRank,
        allHeroes: <HeroEntity>[scout, mage],
      );
      final double moved = scout.position.distanceTo(startPos);
      expect(moved, lessThan(fullStep * 0.6));
    });
  });
}
