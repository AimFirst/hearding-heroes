import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.9 Town Relics Vault, Boss Trophies & Traveling Curio Wagon', () {
    test('All 12 relics, Star Polish curve (1/2/4/7/12 -> 2.15x), and ★5 overflow work',
        () {
      expect(TownRelicCatalog.all.length, equals(12));
      expect(TownRelicCatalog.curioPool.length, equals(6));
      expect(TownRelicCatalog.starForCopies(0), equals(0));
      expect(TownRelicCatalog.starForCopies(1), equals(1));
      expect(TownRelicCatalog.starForCopies(2), equals(2));
      expect(TownRelicCatalog.starForCopies(3), equals(2));
      expect(TownRelicCatalog.starForCopies(4), equals(3));
      expect(TownRelicCatalog.starForCopies(7), equals(4));
      expect(TownRelicCatalog.starForCopies(12), equals(5));

      expect(TownRelicCatalog.multiplierForStar(1), closeTo(1.00, 1e-6));
      expect(TownRelicCatalog.multiplierForStar(2), closeTo(1.25, 1e-6));
      expect(TownRelicCatalog.multiplierForStar(3), closeTo(1.50, 1e-6));
      expect(TownRelicCatalog.multiplierForStar(4), closeTo(1.80, 1e-6));
      expect(TownRelicCatalog.multiplierForStar(5), closeTo(2.15, 1e-6));

      final RelicVaultState vault = RelicVaultState();
      final RelicAcquireResult first = vault.addRelicCopy('relic_boar_tusk');
      expect(first.isNewDiscovery, isTrue);
      expect(first.newStar, equals(1));
      for (int i = 0; i < 11; i++) {
        vault.addRelicCopy('relic_boar_tusk');
      }
      expect(vault.starOf('relic_boar_tusk'), equals(5));
      expect(vault.copiesOf('relic_boar_tusk'), equals(12));

      final RelicAcquireResult overflow = vault.addRelicCopy('relic_boar_tusk');
      expect(overflow.isOverflow, isTrue);
      expect(overflow.overflowGold, equals(TownRelicCatalog.overflowGoldReward));
      expect(vault.copiesOf('relic_boar_tusk'), equals(12));

      // Verify buying a ★5 overflow copy awards gold only (never Crown Seals).
      final SimulationEngine sim = SimulationEngine.createDefaultV04();
      sim.treasuryGold = 2000;
      expect(sim.summonOrRefreshCurioWagon(), isTrue);
      final CurioOffer offer = sim.curioWagon.offers.first;
      for (int i = 0; i < TownRelicCatalog.maxCopies; i++) {
        sim.accountMeta.relicVault.addRelicCopy(offer.relicId);
      }
      final int goldBefore = sim.treasuryGold;
      final RelicAcquireResult? boughtOverflow = sim.buyCurioOffer(offer.id);
      expect(boughtOverflow, isNotNull);
      expect(boughtOverflow!.isOverflow, isTrue);
      expect(
        sim.treasuryGold,
        equals(goldBefore - offer.price + TownRelicCatalog.overflowGoldReward),
      );
      expect(sim.accountMeta.crownSeals, equals(0));
      expect(sim.accountMeta.lifetimeCrownSealsEarned, equals(0));
    });

    test('Pedestal capacity scales 2 base + 3 Skill Tree keystones (5 max) & hot-swaps',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      expect(engine.relicPedestalCapacity, equals(2));

      final HeroEntity hero = engine.heroes.first;
      final int baseAtk = hero.effectiveAtk;

      engine.accountMeta.relicVault.addRelicCopy('relic_boar_tusk');
      engine.accountMeta.relicVault.addRelicCopy('relic_wyrmfang_banner');
      engine.accountMeta.relicVault.addRelicCopy('relic_cocoa_kettle');

      expect(engine.toggleEquipRelic('relic_boar_tusk'), isTrue);
      expect(engine.toggleEquipRelic('relic_wyrmfang_banner'), isTrue);
      // 3rd slot locked until C3_RELIC_PEDESTAL_3 is unlocked!
      expect(engine.toggleEquipRelic('relic_cocoa_kettle'), isFalse);
      expect(hero.effectiveAtk, greaterThan(baseAtk));

      // Hot-swap off & on immediately.
      expect(engine.toggleEquipRelic('relic_wyrmfang_banner'), isTrue);
      expect(hero.effectiveAtk, equals(baseAtk));
      expect(engine.toggleEquipRelic('relic_cocoa_kettle'), isTrue);

      // Unlock all 3 Relic Pedestal keystones -> 5 max slots.
      engine.accountMeta.crownSeals = 5000;
      for (final String nodeId in <String>[
        'C1_SEED_CAPITAL', 'C1_SEED_CAPITAL', 'C1_SEED_CAPITAL',
        'C2_MARKET_SAVVY', 'C2_MARKET_SAVVY', 'C2_MARKET_SAVVY',
        'C2_DRILL_SERGEANT', 'C2_DRILL_SERGEANT', 'C2_DRILL_SERGEANT',
        'C3_GRAND_MARKET',
        'C4_THRIFTY_ARCHITECT', 'C4_THRIFTY_ARCHITECT', 'C4_THRIFTY_ARCHITECT',
        'C3_RELIC_PEDESTAL_3',
        'P1_WAYFARER_BOOTS', 'P1_WAYFARER_BOOTS', 'P1_WAYFARER_BOOTS',
        'P2_CARAVAN_SLOT_3',
        'P3_RELIC_PEDESTAL_4',
        'P5_RELIC_PEDESTAL_5',
      ]) {
        expect(engine.unlockSkillNode(nodeId), isTrue, reason: 'Unlock $nodeId');
      }
      expect(engine.relicPedestalCapacity, equals(5));
    });

    test('Curio Wagon arrives, pins 1 offer across departure, summons & sells relics',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 5000;
      engine.curioWagon.timerSec = 1.0;

      // Advance past arrival delay.
      final List<SimulationEvent> events = <SimulationEvent>[];
      expect(
        engine.curioWagon.tick(
          dt: 2.0,
          charterStarRank: 1,
          plazaPos: engine.config.world.townCenter,
          events: events,
        ),
        isTrue,
      );
      expect(engine.curioWagon.isVisiting, isTrue);
      expect(engine.curioWagon.offers.length, equals(3));

      // Pin offer 0 and let wagon depart.
      final CurioOffer pinned = engine.curioWagon.offers.first;
      expect(engine.togglePinCurioOffer(pinned.id), isTrue);
      engine.curioWagon.tick(
        dt: 95.0,
        charterStarRank: 1,
        plazaPos: engine.config.world.townCenter,
        events: events,
      );
      expect(engine.curioWagon.isVisiting, isFalse);
      expect(engine.curioWagon.offers.any((CurioOffer o) => o.id == pinned.id), isTrue);

      // Early summon returns wagon & keeps pinned offer.
      expect(engine.summonOrRefreshCurioWagon(), isTrue);
      expect(engine.curioWagon.isVisiting, isTrue);
      expect(engine.curioWagon.offers.any((CurioOffer o) => o.id == pinned.id), isTrue);

      // Buy pinned offer -> relic unlocked permanently in vault.
      final RelicAcquireResult? bought = engine.buyCurioOffer(pinned.id);
      expect(bought, isNotNull);
      expect(engine.accountMeta.relicVault.ownsRelic(pinned.relicId), isTrue);

      // Vault persists across Prestige!
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.apexSovereignDefeated = true;
      expect(engine.foundNewCharter(<String>[engine.heroes.first.id]), isTrue);
      expect(engine.accountMeta.relicVault.ownsRelic(pinned.relicId), isTrue);
    });

    test('SaveSnapshot schemaVersion 5 round-trips relics & Curio Wagon and migrates v4->v5',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 5000;
      engine.accountMeta.relicVault.addRelicCopy('relic_boar_tusk');
      engine.accountMeta.relicVault.addRelicCopy('relic_boar_tusk');
      expect(engine.toggleEquipRelic('relic_boar_tusk'), isTrue);
      expect(engine.summonOrRefreshCurioWagon(), isTrue);
      engine.togglePinCurioOffer(engine.curioWagon.offers.first.id);

      final SaveSnapshot v5 = engine.exportSnapshot(
        saveRevision: 30,
        savedAtUtc: DateTime.utc(2026, 12, 25, 14, 0, 0),
        deviceId: 'dev-v5',
      );
      expect(v5.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));

      final SaveSnapshot? parsed =
          SaveSnapshot.tryFromJsonString(v5.toJsonString(), verifyChecksum: true);
      expect(parsed, isNotNull);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(engine.config, parsed!);
      expect(restored.accountMeta.relicVault.copiesOf('relic_boar_tusk'), equals(2));
      expect(restored.accountMeta.relicVault.isEquipped('relic_boar_tusk'), isTrue);
      expect(restored.curioWagon.isVisiting, isTrue);
      expect(
        restored.curioWagon.offers.any((CurioOffer o) => o.isPinned),
        isTrue,
      );

      // Verify deterministic v4 -> v5 migration.
      final Map<String, Object?> v4Body = v5.toPayloadWithoutChecksum();
      v4Body['schemaVersion'] = 4;
      final Map<String, Object?> metaMap =
          Map<String, Object?>.from(v4Body['accountMeta']! as Map<Object?, Object?>);
      metaMap.remove('relicVaultCopies');
      metaMap.remove('activeRelicIds');
      v4Body['accountMeta'] = metaMap;
      final Map<String, Object?> townMap =
          Map<String, Object?>.from(v4Body['town']! as Map<Object?, Object?>);
      townMap.remove('curioWagon');
      v4Body['town'] = townMap;
      v4Body['checksum'] = SaveSnapshot.computeEnvelopeChecksum(v4Body);

      final SaveSnapshot? migrated =
          SaveSnapshot.tryFromJsonMap(v4Body, verifyChecksum: true);
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(migrated.accountMeta.relicVaultCopies, isEmpty);
      expect(migrated.accountMeta.activeRelicIds, isEmpty);
      expect(migrated.town.curioWagon, isNull);
    });

    test('Curio Wagon relic prices stay base at 0 copies and scale steeply with owned copies',
        () {
      const TownRelicDefinition anvil = TownRelicCatalog.gildedAnvil;
      final int p0 = CurioWagonSystem.priceForRelic(anvil, 0);
      final int p1 = CurioWagonSystem.priceForRelic(anvil, 1);
      final int p3 = CurioWagonSystem.priceForRelic(anvil, 3);
      final int p6 = CurioWagonSystem.priceForRelic(anvil, 6);
      final int p11 = CurioWagonSystem.priceForRelic(anvil, 11);

      expect(p0, equals(anvil.curioBasePrice));
      expect(p1, greaterThan(p0));
      expect(p3, greaterThan(p1 * 2));
      expect(p6, greaterThan(p3 * 3));
      expect(p11, lessThanOrEqualTo(CurioWagonSystem.maxRelicOfferPrice));

      // Verify SimulationEngine feeds owned vault copy counts when rolling offers.
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 500000;
      for (final TownRelicDefinition def in TownRelicCatalog.curioPool) {
        engine.accountMeta.relicVault.addRelicCopy(def.id);
        engine.accountMeta.relicVault.addRelicCopy(def.id);
      }
      expect(engine.summonOrRefreshCurioWagon(), isTrue);
      for (final CurioOffer offer in engine.curioWagon.offers) {
        final TownRelicDefinition def = TownRelicCatalog.byId(offer.relicId)!;
        expect(
          offer.price,
          equals(CurioWagonSystem.priceForRelic(def, 2)),
        );
        expect(offer.price, greaterThan(def.curioBasePrice));
      }
    });
  });
}
