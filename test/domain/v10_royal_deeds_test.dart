import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v1.0 Royal Deeds (Achievements) & Crown Seal Milestones', () {
    test('Catalog has 16 deeds x 5 tiers (80 max points) and hard-capped bonuses',
        () {
      expect(RoyalDeedCatalog.all.length, equals(16));
      expect(RoyalDeedCatalog.maxDeedPoints, equals(80));
      expect(RoyalDeedCatalog.milestones.length, equals(7));

      final RoyalDeedsState state = RoyalDeedsState();
      for (final RoyalDeedDefinition d in RoyalDeedCatalog.all) {
        expect(d.tierThresholds.length, equals(5));
        expect(d.tierBonuses.length, equals(5));
        state.setMax(d.id, d.tierThresholds.last * 10);
      }
      expect(state.totalDeedPoints, equals(80));

      final RoyalDeedBonuses b = state.computeBonuses();
      expect(b.squireAtkBonus, closeTo(0.03, 1e-6));
      expect(b.scoutAtkBonus, closeTo(0.03, 1e-6));
      expect(b.apprenticeAtkBonus, closeTo(0.03, 1e-6));
      expect(b.acolyteAtkHealBonus, closeTo(0.03, 1e-6));
      expect(b.globalAtkBonus, closeTo(0.03, 1e-6));
      expect(b.globalHpDefBonus, closeTo(0.03, 1e-6));
      expect(b.eliteBossDamageBonus, closeTo(0.05, 1e-6));
      expect(b.goldDropBonus, closeTo(0.05, 1e-6));
      expect(b.globalXpBonus, closeTo(0.06, 1e-6));
      expect(b.salesTaxBonus, closeTo(0.03, 1e-6));
      expect(b.rentBonus, closeTo(0.03, 1e-6));
      expect(b.recoverySpeedBonus, closeTo(0.03, 1e-6));
      expect(b.passiveGoldBonus, closeTo(0.03, 1e-6));
      expect(b.tavernRefreshDiscount, closeTo(0.10, 1e-6));
      expect(b.tavernLuckBonus, closeTo(0.02, 1e-6));
    });

    test('Idempotent Crown Seal milestones cannot be double-claimed or skipped', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      expect(engine.claimDeedMilestone('deed_ms_5'), equals(0));
      expect(engine.crownSeals, equals(0));

      engine.accountMeta.royalDeeds.setMax('deed_dungeons_cleared', 150);
      expect(engine.accountMeta.royalDeeds.totalDeedPoints, equals(5));

      final int firstClaim = engine.claimDeedMilestone('deed_ms_5');
      expect(firstClaim, equals(10));
      expect(engine.crownSeals, equals(10));
      expect(engine.accountMeta.lifetimeCrownSealsEarned, equals(10));

      // Double-claim returns 0 cleanly.
      expect(engine.claimDeedMilestone('deed_ms_5'), equals(0));
      expect(engine.crownSeals, equals(10));
      expect(engine.claimDeedMilestone('deed_ms_12'), equals(0));
    });

    test('Tavern refresh discount & luck apply safely (keeping 1★ Legendary 0%)', () {
      final TavernRecruitmentConfig cfg = GameConfig.defaultV04().tavernRecruitment;
      final TavernRecruitmentSystem tr = TavernRecruitmentSystem(
        config: cfg,
        random: math.Random(123),
      );
      expect(
        tr.nextManualRefreshCostForCharter(3, discountRatio: 0.10),
        equals(225),
      );
      // At 1★, luck shifts Common -> Rare/Epic only, NEVER spawning Legendary/Mythic.
      for (int i = 0; i < 400; i++) {
        final HeroRarity r = tr.rollRarity(1, luckBonus: 0.02);
        expect(r.index, lessThan(HeroRarity.legendary.index));
      }
    });

    test('Gameplay hooks increment deeds, sync hero bonuses & persist across Prestige',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 10000;
      final HeroEntity squire = engine.heroes.first;
      final int bareAtk = squire.effectiveAtk;

      // Hiring increments deed_heroes_hired (reaching Bronze at 2 hires -> -2% discount).
      final TavernVisitor v1 = engine.tavernRecruitment.visitors[0];
      final TavernVisitor v2 = engine.tavernRecruitment.visitors[1];
      expect(engine.hireTavernVisitor(v1.id), isNotNull);
      expect(engine.hireTavernVisitor(v2.id), isNotNull);
      expect(engine.accountMeta.royalDeeds.countOf('deed_heroes_hired'), equals(2));
      expect(engine.activeDeedBonuses.tavernRefreshDiscount, closeTo(0.02, 1e-6));

      // Cross Squire kill deed Mythic threshold and verify ATK bonus syncs.
      engine.accountMeta.royalDeeds.setMax('deed_squire_kills', 12000);
      engine.accountMeta.royalDeeds.setMax('deed_total_kills', 50000);
      engine.accountMeta.royalDeeds.setMax('deed_dungeons_cleared', 1);
      engine.refreshTavernVisitors();
      // Force bonus sync via prestige carryover or tier trigger.
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.apexSovereignDefeated = true;
      expect(engine.foundNewCharter(<String>[squire.id]), isTrue);

      final HeroEntity migrated = engine.heroes.first;
      expect(engine.accountMeta.royalDeeds.countOf('deed_squire_kills'), equals(12000));
      expect(migrated.deedAtkBonus, closeTo(0.06, 1e-6));
      expect(migrated.effectiveAtk, greaterThan(bareAtk));
    });

    test('SaveSnapshot schemaVersion 6 round-trips deeds & migrates v5->v6', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.accountMeta.royalDeeds.setMax('deed_squire_kills', 200);
      engine.accountMeta.royalDeeds.setMax('deed_dungeons_cleared', 20);
      engine.accountMeta.unlockedCapstoneIds.add('templarVanguard');
      expect(engine.claimDeedMilestone('deed_ms_5'), equals(10));

      final SaveSnapshot v6 = engine.exportSnapshot(
        saveRevision: 40,
        savedAtUtc: DateTime.utc(2026, 12, 25, 15, 0, 0),
        deviceId: 'dev-v6',
      );
      expect(v6.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));

      final SaveSnapshot? parsed =
          SaveSnapshot.tryFromJsonString(v6.toJsonString(), verifyChecksum: true);
      expect(parsed, isNotNull);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(engine.config, parsed!);
      expect(restored.accountMeta.royalDeeds.countOf('deed_squire_kills'), equals(200));
      expect(
        restored.accountMeta.royalDeeds.claimedMilestoneIds,
        contains('deed_ms_5'),
      );
      expect(restored.accountMeta.unlockedCapstoneIds, contains('templarVanguard'));
      expect(restored.claimDeedMilestone('deed_ms_5'), equals(0));

      // Verify deterministic v5 -> v6 migration.
      final Map<String, Object?> v5Body = v6.toPayloadWithoutChecksum();
      v5Body['schemaVersion'] = 5;
      final Map<String, Object?> metaMap =
          Map<String, Object?>.from(v5Body['accountMeta']! as Map<Object?, Object?>);
      metaMap.remove('deedCounters');
      metaMap.remove('claimedDeedMilestones');
      metaMap.remove('unlockedCapstoneIds');
      v5Body['accountMeta'] = metaMap;
      v5Body['checksum'] = SaveSnapshot.computeEnvelopeChecksum(v5Body);

      final SaveSnapshot? migrated =
          SaveSnapshot.tryFromJsonMap(v5Body, verifyChecksum: true);
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(migrated.accountMeta.deedCounters, isEmpty);
      expect(migrated.accountMeta.claimedDeedMilestones, isEmpty);
      expect(migrated.accountMeta.unlockedCapstoneIds, isEmpty);
    });
  });
}
