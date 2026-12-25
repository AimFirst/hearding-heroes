import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';

void main() {
  test('HeroSnapshot exposes learned skills with live decreasing cooldown fractions',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    squire.buildingVisitRemaining = 10.0;
    squire.learnSkill(SkillCatalog.aegisAura);
    squire.skillCooldowns[SkillCatalog.aegisAura.id] = 6.0;
    vm.selectHero(squire.id);

    final HeroSnapshot? snap1 = vm.selectedHero;
    expect(snap1, isNotNull);
    expect(snap1!.skills.length, equals(1));
    expect(snap1.skills.first.id, equals('aegis_aura'));
    expect(snap1.skills.first.isOnCooldown, isTrue);
    expect(snap1.skills.first.cooldownTotalSec, closeTo(12.0, 1e-6));
    expect(snap1.skills.first.cooldownRemainingSec, closeTo(6.0, 1e-6));
    expect(snap1.skills.first.cooldownFraction, closeTo(0.5, 1e-6));
    expect(snap1.skills.first.description, isNotEmpty);

    // Tick 3 seconds forward (hero resting at Inn ticks skillCooldowns down).
    for (int i = 0; i < 30; i++) {
      engine.tick(0.1);
    }

    final HeroSnapshot snap2 = vm.selectedHero!;
    expect(snap2.skills.first.cooldownRemainingSec, closeTo(3.0, 1e-6));
    expect(snap2.skills.first.cooldownFraction, closeTo(0.25, 1e-6));

    // Tick remaining 3+ seconds until ready.
    for (int i = 0; i < 35; i++) {
      engine.tick(0.1);
    }
    final HeroSnapshot snap3 = vm.selectedHero!;
    expect(snap3.skills.first.isOnCooldown, isFalse);
    expect(snap3.skills.first.cooldownFraction, equals(0.0));
  });

  test('HeroSnapshot reports active status effects across buff, knockout, transit, and nap',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    vm.selectHero(squire.id);

    // Upgrade Cozy Beds and activate Aegis Aura.
    expect(engine.upgradeBuilding('inn_cozy_tavern'), isTrue);
    squire.aegisBuffRemaining = 4.0;

    final HeroSnapshot activeSnap = vm.selectedHero!;
    final List<String> activeIds = activeSnap.statusEffects
        .map((HeroStatusEffectSnapshot e) => e.id)
        .toList();
    expect(activeIds, contains('aegis_aura'));
    expect(activeIds, contains('cozy_beds'));
    expect(activeIds, contains('inn_rest'));

    final HeroStatusEffectSnapshot aegis = activeSnap.statusEffects
        .firstWhere((HeroStatusEffectSnapshot e) => e.id == 'aegis_aura');
    expect(aegis.isBuff, isTrue);
    expect(aegis.remainingSec, closeTo(4.0, 1e-6));
    expect(aegis.description, isNotEmpty);

    // Knock hero out far from Inn -> knocked_out effect.
    squire.position = Vector2(672.0, 900.0);
    squire.applyDamage(9999);
    final HeroSnapshot koSnap = vm.selectedHero!;
    expect(
      koSnap.statusEffects.any((HeroStatusEffectSnapshot e) => e.id == 'knocked_out'),
      isTrue,
    );

    // Tick until Rescue Cart picks up hero -> rescue_transit effect.
    bool sawTransit = false;
    bool sawRecoveryNap = false;
    for (int i = 0; i < 60; i++) {
      engine.tick(0.1);
      final List<String> ids = vm.selectedHero!.statusEffects
          .map((HeroStatusEffectSnapshot e) => e.id)
          .toList();
      if (ids.contains('rescue_transit')) {
        sawTransit = true;
      }
      if (ids.contains('recovery_nap')) {
        sawRecoveryNap = true;
        break;
      }
    }
    expect(sawTransit, isTrue);
    expect(sawRecoveryNap, isTrue);
  });

  test('HeroSnapshot populates weapon, armor, and potion slots with Apothecary scaling',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    vm.selectHero(squire.id);

    // Initial starter gear & 0 potions.
    final HeroSnapshot starter = vm.selectedHero!;
    expect(starter.weaponSlot.isPopulated, isFalse);
    expect(starter.weaponSlot.name, equals('Training Blade'));
    expect(starter.weaponSlot.badgeText, equals('Starter'));
    expect(starter.armorSlot.isPopulated, isFalse);
    expect(starter.armorSlot.name, equals('Cloth Tunic'));
    expect(starter.potionSlot.isPopulated, isFalse);
    expect(starter.potionSlot.badgeText, equals('0/2'));
    expect(starter.potionSlot.description, contains('40 HP'));

    // Equip Bronze Sword + Bronze Buckler + 2 potions + upgrade Apothecary 10x (+5%).
    squire.equippedWeapon = engine.config.items
        .firstWhere((ItemDefinition i) => i.id == 'wpn_bronze_sword');
    squire.equippedArmor = engine.config.items
        .firstWhere((ItemDefinition i) => i.id == 'arm_bronze_buckler');
    squire.potions = 2;
    engine.treasuryGold = 5000;
    for (int i = 0; i < 10; i++) {
      expect(engine.upgradeBuilding('apothecary'), isTrue);
    }

    final HeroSnapshot geared = vm.selectedHero!;
    expect(geared.weaponSlot.isPopulated, isTrue);
    expect(geared.weaponSlot.itemId, equals('wpn_bronze_sword'));
    expect(geared.weaponSlot.name, equals('Bronze Sword'));
    expect(geared.weaponSlot.badgeText, equals('+4 ATK'));
    expect(geared.armorSlot.isPopulated, isTrue);
    expect(geared.armorSlot.itemId, equals('arm_bronze_buckler'));
    expect(geared.armorSlot.badgeText, equals('+25 HP • +2 DEF'));
    expect(geared.potionSlot.isPopulated, isTrue);
    expect(geared.potionSlot.badgeText, equals('2/2'));
    // 40 * 1.05 = 42 HP
    expect(geared.potionSlot.description, contains('42 HP'));
  });

  test('BuildingSnapshot.occupants lists heroes currently inside the building',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    vm.selectBuilding('inn_cozy_tavern');
    final BuildingSnapshot innSnap = vm.selectedBuilding!;
    expect(innSnap.occupants.length, equals(4));

    // Tick 3 seconds until starter heroes leave the Inn for town shops.
    for (int i = 0; i < 30; i++) {
      engine.tick(0.1);
    }
    expect(vm.selectedBuilding!.occupants, isEmpty);
  });

  test('MonsterSnapshot exposes Chilled, Priority Bounty, and In Combat status effects',
      () {
    final SimulationEngine engine = SimulationEngine.createDefault();
    final TownViewModel vm = TownViewModel(engine);

    final HeroEntity squire =
        engine.heroes.firstWhere((HeroEntity h) => h.role == HeroRole.squire);
    final MonsterEntity wolf = engine.monsters
        .firstWhere((MonsterEntity m) => m.archetypeId == 'timber_wolf');

    wolf.applySlow(0.6, 3.0);
    wolf.hasBountyFlag = true;
    wolf.targetHeroId = squire.id;
    vm.selectMonster(wolf.id);

    final MonsterSnapshot snap = vm.selectedMonster!;
    final List<String> ids =
        snap.statusEffects.map((StatusEffectSnapshot e) => e.id).toList();
    expect(ids, containsAll(<String>['frost_slow', 'bounty_marked', 'engaged']));

    final StatusEffectSnapshot slow =
        snap.statusEffects.firstWhere((StatusEffectSnapshot e) => e.id == 'frost_slow');
    expect(slow.name, equals('Chilled'));
    expect(slow.remainingSec, closeTo(3.0, 1e-6));
    expect(slow.description, contains('60%'));

    final StatusEffectSnapshot engaged =
        snap.statusEffects.firstWhere((StatusEffectSnapshot e) => e.id == 'engaged');
    expect(engaged.description, contains(squire.name));
  });

  test('BuildingSnapshot exposes itemTracks, bulk upgrade quotes, roster & settings',
      () {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 5000;
    final TownViewModel vm = TownViewModel(engine);

    vm.selectBuilding('weapon_smithy');
    final BuildingSnapshot snap1 = vm.selectedBuilding!;
    expect(snap1.itemTracks, isNotEmpty);

    final ShopUpgradeTrackSnapshot squireWeapons = snap1.itemTracks.firstWhere(
      (ShopUpgradeTrackSnapshot t) => t.trackId == 'weapon_smithy:weapon:squire',
    );
    expect(squireWeapons.tiers.length, equals(5));
    expect(squireWeapons.tiers[0].canUnlock, isTrue);
    expect(squireWeapons.tiers[1].isPrerequisiteMet, isFalse);
    expect(squireWeapons.tiers[1].lockReason, contains('Bronze Sword'));

    // Batch mode x5 quotes and upgrades 5 levels cleanly.
    vm.setUpgradeBatchMode(UpgradeBatchMode.x5);
    final BuildingSnapshot snap5 = vm.selectedBuilding!;
    expect(snap5.batchMode, equals(UpgradeBatchMode.x5));
    expect(snap5.batchUpgradeLevels, equals(5));
    expect(snap5.canAffordBatchUpgrade, isTrue);
    expect(vm.upgradeSelectedBuildingWithBatch(), isTrue);
    expect(engine.buildings['weapon_smithy']!.upgradeLevel, equals(5));

    // Settings toggles and auto-closes on selection change.
    vm.toggleSettings();
    expect(vm.isSettingsOpen, isTrue);
    vm.openHeroRoster();
    expect(vm.isSettingsOpen, isFalse);
    expect(vm.selectionType, equals(SelectionType.heroRoster));
    expect(vm.rosterHeroes.length, equals(engine.heroes.length));

    // Selecting hero defaults camera follow to them until manually moved.
    final int seqBefore = vm.cameraFocusSeq;
    final HeroEntity targetHero = engine.heroes.first;
    vm.selectHero(targetHero.id, focusCamera: true);
    expect(vm.selectionType, equals(SelectionType.hero));
    expect(vm.followedHeroId, equals(targetHero.id));
    expect(vm.isFollowingSelectedHero, isTrue);
    expect(vm.cameraFocusSeq, equals(seqBefore + 1));
    expect(vm.cameraFocusTarget, equals(targetHero.position));

    vm.stopFollowingHero();
    expect(vm.isFollowingSelectedHero, isFalse);
    expect(vm.followedHeroId, isNull);
    vm.resumeFollowingSelectedHero();
    expect(vm.followedHeroId, equals(targetHero.id));
    vm.requestCameraRecenter();
    expect(vm.isFollowingSelectedHero, isFalse);

    // Roster order remains stable across building visits, resting, KO, and level-ups.
    final List<String> baselineOrder =
        vm.rosterHeroes.map((HeroSnapshot h) => h.id).toList(growable: false);
    final HeroEntity first = engine.heroes.first;
    final HeroEntity last = engine.heroes.last;
    first.state = HeroState.restAtInn;
    first.insideBuildingId = 'inn_cozy_tavern';
    last.level = 20;
    expect(
      vm.rosterHeroes.map((HeroSnapshot h) => h.id).toList(growable: false),
      equals(baselineOrder),
    );
    first.state = HeroState.knockedOut;
    expect(
      vm.rosterHeroes.map((HeroSnapshot h) => h.id).toList(growable: false),
      equals(baselineOrder),
    );

    // Apothecary and Cozy Bakery each expose 5 sequential unlockable tiers.
    vm.selectBuilding('apothecary');
    final ShopUpgradeTrackSnapshot potionTrack =
        vm.selectedBuilding!.itemTracks.single;
    expect(potionTrack.tiers.length, equals(5));

    engine.charterStarRank = 2;
    engine.activeTownGridSize = 12;
    engine.treasuryGold = 5000;
    final (int, int)? bakeryTile = engine.findFirstOpenTile(2, 2);
    expect(bakeryTile, isNotNull);
    expect(
      engine.constructBuilding('cozy_bakery', bakeryTile!.$1, bakeryTile.$2),
      isNotNull,
    );
    vm.selectBuilding('cozy_bakery');
    final ShopUpgradeTrackSnapshot pastryTrack =
        vm.selectedBuilding!.itemTracks.single;
    expect(pastryTrack.tiers.length, equals(5));
  });
}
