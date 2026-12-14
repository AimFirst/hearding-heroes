import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  test('Offline Catch-Up caps overnight housing tribute at 8 hours', () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();

    // Add 1 Cottage (40g/hr) + 1 Manor (80g/hr) alongside base Inn (20g/hr) = 140g/hr.
    final BuildingState cottage = BuildingState(
      id: 'lot_cottage',
      name: "Gerald's Cottage",
      footprintWidthTiles: 1,
      footprintHeightTiles: 1,
      position: Vector2(1408.0, 1536.0),
      kind: BuildingKind.residentialLot,
      housingTier: HousingTier.cottage,
      ownerHeroId: 'hero_1',
      upgradeId: 'garden_upkeep',
      upgradeName: 'Garden Upkeep',
      upgradeDescription: 'Garden bonus',
      upgradeBaseCost: 45,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    );
    final BuildingState manor = BuildingState(
      id: 'lot_manor',
      name: "Pippa's Manor",
      footprintWidthTiles: 1,
      footprintHeightTiles: 1,
      position: Vector2(1408.0, 1600.0),
      kind: BuildingKind.residentialLot,
      housingTier: HousingTier.manor,
      ownerHeroId: 'hero_2',
      upgradeId: 'garden_upkeep',
      upgradeName: 'Garden Upkeep',
      upgradeDescription: 'Garden bonus',
      upgradeBaseCost: 45,
      upgradeCostMultiplier: 1.12,
      upgradeBonusPerLevel: 0.005,
    );
    engine.buildings[cottage.id] = cottage;
    engine.buildings[manor.id] = manor;

    final int treasuryAtStart = engine.treasuryGold;
    final OfflineCatchUpReport report8h =
        engine.applyOfflineAbsence(const Duration(hours: 8));
    // 8 * (20 + 40 + 80) = 1120g
    expect(report8h.housingTributeGold, equals(1120));
    expect(report8h.cappedSeconds, equals(8 * 3600.0));
    expect(engine.treasuryGold, equals(treasuryAtStart + 1120));

    // A 14-hour absence yields the exact same 8-hour capped tribute.
    final OfflineCatchUpReport report14h =
        engine.applyOfflineAbsence(const Duration(hours: 14));
    expect(report14h.housingTributeGold, equals(1120));
    expect(report14h.cappedSeconds, equals(8 * 3600.0));
  });

  test('Offline absence >= 30 minutes activates 10-minute Well-Rested +25% XP & Gold',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV02();

    // 10 minutes away -> tribute only, no Well-Rested aura.
    final OfflineCatchUpReport shortReport =
        engine.applyOfflineAbsence(const Duration(minutes: 10));
    expect(shortReport.wellRestedActivated, isFalse);
    expect(engine.isWellRested, isFalse);

    // 45 minutes away -> activates 600s Well-Rested aura.
    final OfflineCatchUpReport longReport =
        engine.applyOfflineAbsence(const Duration(minutes: 45));
    expect(longReport.wellRestedActivated, isTrue);
    expect(engine.wellRestedRemainingSec, closeTo(600.0, 1e-6));

    // Kill a Forest Slime (10g base, 18 XP base) -> receives +25% (13g, 23 XP).
    final HeroEntity hero = engine.heroes.first
      ..state = HeroState.patrolHunt
      ..pocketGold = 0
      ..xp = 0;
    final MonsterEntity slime = engine.monsters.firstWhere(
      (MonsterEntity m) => m.archetypeId == 'forest_slime',
    );
    slime.currentHp = 1.0;
    hero.position = slime.position + Vector2(20, 0);
    hero.targetMonsterId = slime.id;

    for (int i = 0; i < 30 && slime.isAlive; i++) {
      engine.tick(0.1);
    }
    expect(slime.isAlive, isFalse);
    expect(hero.pocketGold, equals(13));
    expect(hero.xp, equals(23));

    // After 10 minutes active play, Well-Rested expires cleanly.
    for (int i = 0; i < 605; i++) {
      engine.tick(1.0);
    }
    expect(engine.isWellRested, isFalse);
  });
}
