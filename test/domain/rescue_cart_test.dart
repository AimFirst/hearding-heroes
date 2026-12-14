import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/models.dart';
import 'package:herding_heroes/domain/simulation_engine.dart';

void main() {
  test('Rescue Cart Loop: Dispatches, collects downed hero, and finishes recovery',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.position = Vector2(650.0, 1250.0);

    // Force Squire to 0 HP.
    squire.applyDamage(9999);
    expect(squire.state, equals(HeroState.knockedOut));

    // Tick engine until cart travels to hero and brings them back to Inn.
    bool reachedResting = false;
    for (int i = 0; i < 600; i++) {
      engine.tick(0.1);
      if (squire.state == HeroState.restAtInn) {
        reachedResting = true;
        break;
      }
    }

    expect(reachedResting, isTrue);
    expect(squire.currentHp, greaterThan(0));
  });

  test('Monsters de-aggro immediately when target hero is knocked out', () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    final List<MonsterEntity> nwWolves = engine.monsters
        .where((MonsterEntity m) => m.campId == 'camp_wolves_nw')
        .toList();
    expect(nwWolves.length, equals(2));

    // Place both Timber Wolves and Squire within 46px melee range, with Squire
    // above his 20% flee threshold so he stands his ground on tick 1 while both
    // wolves strike simultaneously (13 + 13 = 26 dmg >= 25 HP).
    for (final MonsterEntity wolf in nwWolves) {
      wolf.position = Vector2(300.0, 300.0);
    }
    squire.state = HeroState.patrolHunt;
    squire.potions = 0;
    squire.currentHp = 25.0;
    squire.position = Vector2(312.0, 300.0);

    engine.tick(0.1);
    expect(squire.isKnockedOut, isTrue);
    for (final MonsterEntity wolf in nwWolves) {
      expect(wolf.targetHeroId, isNull);
    }
  });

  test('Cozy Beds upgrade scales knockout recovery nap duration cleanly', () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final BuildingState inn = engine.buildings['inn_cozy_tavern']!;

    final double baseNap = engine.rescueCartSystem.computeNapDurationSeconds(
      heroLevel: 2,
      innBuilding: inn,
    );
    expect(baseNap, closeTo(20.0, 1e-6));

    // Upgrade Cozy Beds 4 times (+2.0% recovery speed).
    for (int i = 0; i < 4; i++) {
      expect(engine.upgradeBuilding('inn_cozy_tavern'), isTrue);
    }
    final double upgradedNap =
        engine.rescueCartSystem.computeNapDurationSeconds(
      heroLevel: 2,
      innBuilding: inn,
    );
    expect(upgradedNap, closeTo(20.0 / 1.02, 1e-6));
    expect(upgradedNap, lessThan(baseNap));
  });

  test('Hot Cocoa 5g fee is collected when hero has gold and waived at 0g', () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    // Prevent unrelated heroes from making shop purchases during the test window.
    for (final HeroEntity hero in engine.heroes) {
      hero.pocketGold = 0;
    }

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    final HeroEntity apprentice = engine.heroes
        .firstWhere((HeroEntity h) => h.role == HeroRole.apprentice);

    // Case 1: Hero has 20g -> pays 5g Hot Cocoa fee into Treasury.
    squire.position = Vector2(672.0, 852.0); // 180px south of Inn (1s each way)
    squire.pocketGold = 20;
    final int treasuryBeforePaid = engine.treasuryGold;
    squire.applyDamage(9999);

    for (int i = 0; i < 60 && squire.state != HeroState.restAtInn; i++) {
      engine.tick(0.1);
    }
    expect(squire.state, equals(HeroState.restAtInn));
    expect(squire.pocketGold, equals(15));
    expect(engine.treasuryGold, equals(treasuryBeforePaid + 5));

    // Case 2: Hero has 0g -> fee is waived, pocket gold never goes negative.
    apprentice.position = Vector2(672.0, 852.0);
    apprentice.pocketGold = 0;
    final int treasuryBeforeWaived = engine.treasuryGold;
    apprentice.applyDamage(9999);

    for (int i = 0; i < 60 && apprentice.state != HeroState.restAtInn; i++) {
      engine.tick(0.1);
    }
    expect(apprentice.state, equals(HeroState.restAtInn));
    expect(apprentice.pocketGold, equals(0));
    expect(engine.treasuryGold, equals(treasuryBeforeWaived));
  });
}
