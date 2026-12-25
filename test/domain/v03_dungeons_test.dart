import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('Normal Ring 1 wild wolves yield 0 Boss Shards even with Bounty Flags', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final List<MonsterEntity> wolves = engine.monsters
        .where((MonsterEntity m) => m.archetypeId == 'timber_wolf')
        .toList();
    expect(wolves, isNotEmpty);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.level = 10;
    squire.state = HeroState.patrolHunt;

    for (final MonsterEntity wolf in wolves) {
      wolf.hasBountyFlag = true;
      wolf.position = squire.position + Vector2(20.0, 0.0);
      while (wolf.isAlive) {
        engine.combat.executeHeroCombatAction(
          hero: squire,
          action: CombatAction(
            type: CombatActionType.basicAttack,
            targetMonsterId: wolf.id,
          ),
          allMonsters: engine.monsters,
          skillById: const <String, SkillDefinition>{},
          worldWidth: 3200.0,
          worldHeight: 3200.0,
          dt: 0.1,
          potionPotencyBonus: 0.0,
          warriorSkillBonus: 0.0,
          mageSpellBonus: 0.0,
          events: <SimulationEvent>[],
          onMonsterDefeated: (HeroEntity killer, MonsterEntity defeated) {
            expect(defeated.bossShardDropChance, equals(0.0));
          },
        );
        squire.attackCooldown = 0.0;
      }
    }
    expect(engine.bossShards, equals(0));
  });

  test('1-Star Boar Hollow Set-Piece Dungeon explicitly musters, revives via Cleric, and pays 3 Boss Shards',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final DungeonPortalState boarPortal = engine.dungeonPortals
        .firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den');
    expect(boarPortal.isUnlocked, isTrue);
    expect(boarPortal.status, equals(DungeonStatus.idle));

    // Gear & level starter party for Lv.5 Forest Boar Alpha raid.
    for (final HeroEntity h in engine.heroes) {
      h.level = 6;
      h.insideBuildingId = null;
      h.buildingVisitRemaining = 0.0;
      h.potions = 2;
      h.currentHp = h.maxHp.toDouble();
      h.position = Vector2(boarPortal.position.x, boarPortal.position.y - 20.0);
      if (h.role == HeroRole.acolyte) {
        h.learnSkill(SkillCatalog.sunbeamHeal);
      } else if (h.role == HeroRole.squire) {
        h.learnSkill(SkillCatalog.aegisAura);
      }
    }

    final int treasuryBefore = engine.treasuryGold;
    expect(
      engine.soundExpeditionHorn('boar_alpha_den', bonusIncentiveGold: 100),
      isTrue,
    );
    expect(engine.treasuryGold, equals(treasuryBefore - 100));
    expect(boarPortal.status, equals(DungeonStatus.mustering));

    // Tick once -> heroes enter Room 1 immediately since they are at portal gate.
    engine.tick(0.1);
    expect(boarPortal.status, equals(DungeonStatus.inProgress));
    expect(boarPortal.currentRoomNumber, equals(1));
    expect(boarPortal.partyHeroIds.length, equals(4));

    // Down the Scout in Room 1 to verify inter-room Acolyte revive at 25% HP!
    final HeroEntity scout =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.scout);
    scout.applyDamage(99999);
    expect(scout.isDungeonDowned, isTrue);
    expect(scout.state, equals(HeroState.dungeonCombat)); // No mid-dungeon fleeing!

    // Simulate until Room 1 clears -> Scout should revive before Room 2 starts.
    bool sawScoutRevive = false;
    for (int i = 0; i < 1200; i++) {
      engine.tick(0.1);
      if (boarPortal.currentRoomNumber == 1 &&
          boarPortal.interRoomPauseSec > 0.0 &&
          !scout.isDungeonDowned &&
          scout.currentHp > 0.0) {
        sawScoutRevive = true;
      }
      if (boarPortal.clearCount > 0) {
        break;
      }
    }

    expect(sawScoutRevive, isTrue);
    expect(boarPortal.clearCount, equals(1));
    expect(engine.totalDungeonsCleared, equals(1));
    expect(engine.bossShards, equals(3));

    // Heroes now qualify (Lv.6 + 3 Shards + gold) for 2-Star Settled Village promotion!
    engine.treasuryGold = 3000;
    expect(engine.canPromoteCharter(), isTrue);
    expect(engine.promoteCharter(), isTrue);
    expect(engine.charterStarRank, equals(2));

    // Whispering Bog Crypt (2-Star) is now unlocked, and all portals stay outside walls.
    final DungeonPortalState bogPortal = engine.dungeonPortals
        .firstWhere((DungeonPortalState p) => p.config.id == 'mire_witch_sanctum');
    expect(bogPortal.isUnlocked, isTrue);
    expect(
      engine.config.world.isInsideTownForGrid(
        boarPortal.position,
        engine.activeTownGridSize,
      ),
      isFalse,
    );
  });

  test('Dungeon wipe awards 0 Boss Shards and Rescue Cart retrieves the party safely',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final DungeonPortalState boarPortal = engine.dungeonPortals
        .firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den');

    for (final HeroEntity h in engine.heroes) {
      h.level = 1;
      h.potions = 0;
      h.insideBuildingId = null;
      h.position = boarPortal.position.clone();
    }

    expect(engine.soundExpeditionHorn('boar_alpha_den'), isTrue);
    engine.tick(0.1);
    expect(boarPortal.status, equals(DungeonStatus.inProgress));

    // Force an instant party wipe against room enemies.
    for (final HeroEntity h in engine.heroes) {
      h.applyDamage(99999);
    }
    engine.tick(0.1);

    expect(engine.bossShards, equals(0));
    expect(boarPortal.clearCount, equals(0));
    expect(boarPortal.status, equals(DungeonStatus.cooldown));
    expect(
      engine.heroes.every((HeroEntity h) => h.isKnockedOut),
      isTrue,
    );
    expect(engine.rescueCart.queue.isNotEmpty || engine.rescueCart.targetHeroId != null, isTrue);
  });

  test('Dungeon side-scroller advances scrollDistance, updates monster facing, and bounds VFX',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV03();
    final DungeonPortalState boarPortal = engine.dungeonPortals
        .firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den');

    for (final HeroEntity h in engine.heroes) {
      h.level = 8;
      h.insideBuildingId = null;
      h.buildingVisitRemaining = 0.0;
      h.potions = 2;
      h.position = boarPortal.position.clone();
      if (h.role == HeroRole.apprentice) {
        h.learnSkill(SkillCatalog.fireball);
      }
    }

    expect(engine.soundExpeditionHorn('boar_alpha_den'), isTrue);
    engine.tick(0.1);
    expect(boarPortal.status, equals(DungeonStatus.inProgress));
    expect(boarPortal.currentRoomName, equals('Mossy Burrow Gate'));

    // Heroes face right at room entry; enemies face left.
    expect(engine.heroes.first.attackDirection.x, greaterThan(0.0));
    expect(boarPortal.roomEnemies.first.attackDirection.x, lessThan(0.0));

    bool sawVfx = false;
    bool sawInterRoomScroll = false;
    double scrollBeforeTransition = 0.0;

    for (int i = 0; i < 600; i++) {
      engine.tick(0.1);
      expect(
        boarPortal.activeEffects.length,
        lessThanOrEqualTo(DungeonPortalState.maxActiveEffects),
      );
      if (boarPortal.activeEffects.isNotEmpty) {
        sawVfx = true;
      }
      if (boarPortal.interRoomPauseSec > 0.0) {
        if (scrollBeforeTransition == 0.0) {
          scrollBeforeTransition = boarPortal.scrollDistance;
        }
        engine.tick(0.2);
        if (boarPortal.scrollDistance > scrollBeforeTransition + 20.0) {
          sawInterRoomScroll = true;
        }
        break;
      }
    }

    expect(boarPortal.elapsedAnimSec, greaterThan(0.0));
    expect(sawVfx, isTrue);
    expect(sawInterRoomScroll, isTrue);
  });

  test('Default dungeon muster time gives marching heroes ample time to arrive',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final DungeonPortalState boarPortal = engine.dungeonPortals
        .firstWhere((DungeonPortalState p) => p.config.id == 'boar_alpha_den');
    expect(boarPortal.config.musterDurationSec, equals(30.0));

    // Place hero ~1800px away across town and confirm they arrive before timeout.
    for (final HeroEntity h in engine.heroes) {
      h.level = 6;
      h.insideBuildingId = null;
      h.buildingVisitRemaining = 0.0;
      h.position = Vector2(
        engine.config.world.townCenter.x,
        engine.config.world.townCenter.y - 900.0,
      );
    }
    expect(engine.soundExpeditionHorn('boar_alpha_den'), isTrue);
    expect(boarPortal.timerSec, equals(30.0));

    bool entered = false;
    for (int i = 0; i < 300; i++) {
      engine.tick(0.1);
      if (boarPortal.status == DungeonStatus.inProgress) {
        entered = true;
        break;
      }
    }
    expect(entered, isTrue);
  });
}
