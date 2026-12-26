import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';

void main() {
  group('v0.7 Tavern Rebalance, Tavern Buzz Pity, Quirks & Mythics', () {
    test('v04_config.json parses Charter-scaled refresh costs, buzz pity & Mythic odds',
        () {
      final String raw = File('assets/data/v04_config.json').readAsStringSync();
      final GameConfig cfg = GameConfig.fromJsonString(raw);
      final TavernRecruitmentConfig trCfg = cfg.tavernRecruitment;

      expect(trCfg.buzzPityThreshold, equals(10));
      expect(trCfg.baseRefreshCostForCharter(1), equals(25));
      expect(trCfg.baseRefreshCostForCharter(2), equals(75));
      expect(trCfg.baseRefreshCostForCharter(3), equals(250));
      expect(trCfg.baseRefreshCostForCharter(4), equals(800));
      expect(trCfg.baseRefreshCostForCharter(5), equals(2500));

      expect(trCfg.buzzPityRarityForCharter(1), equals(HeroRarity.rare));
      expect(trCfg.buzzPityRarityForCharter(2), equals(HeroRarity.epic));
      expect(trCfg.buzzPityRarityForCharter(3), equals(HeroRarity.epic));
      expect(trCfg.buzzPityRarityForCharter(4), equals(HeroRarity.legendary));
      expect(trCfg.buzzPityRarityForCharter(5), equals(HeroRarity.legendary));

      expect(trCfg.tierConfig(HeroRarity.epic).hireCostMultiplier, closeTo(3.0, 1e-6));
      expect(
        trCfg.tierConfig(HeroRarity.legendary).hireCostMultiplier,
        closeTo(5.5, 1e-6),
      );
      expect(
        trCfg.tierConfig(HeroRarity.mythic).hireCostMultiplier,
        closeTo(9.0, 1e-6),
      );
      expect(
        trCfg.tierConfig(HeroRarity.mythic).statMultiplier,
        closeTo(1.30, 1e-6),
      );
      expect(trCfg.tierConfig(HeroRarity.mythic).xpBonus, closeTo(0.20, 1e-6));
      expect(trCfg.tierConfig(HeroRarity.mythic).rentBonus, closeTo(0.20, 1e-6));
      expect(trCfg.tierConfig(HeroRarity.mythic).bonusStartingLevels, equals(1));

      for (int star = 1; star <= 5; star++) {
        final double sum = trCfg
            .oddsForCharter(star)
            .values
            .fold<double>(0.0, (double a, double b) => a + b);
        expect(sum, closeTo(1.0, 1e-6), reason: 'Odds for $star★ must sum to 1.0');
      }
      expect(trCfg.oddsForCharter(1)[HeroRarity.mythic], equals(0.0));
      expect(trCfg.oddsForCharter(2)[HeroRarity.mythic], equals(0.0));
      expect(trCfg.oddsForCharter(3)[HeroRarity.mythic], closeTo(0.001, 1e-6));
      expect(trCfg.oddsForCharter(4)[HeroRarity.mythic], closeTo(0.0025, 1e-6));
      expect(trCfg.oddsForCharter(5)[HeroRarity.mythic], closeTo(0.005, 1e-6));
    });

    test('Manual refresh cost scales by Charter Star Rank and ramps 1.5x', () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      engine.treasuryGold = 50000;

      engine.charterStarRank = 3;
      expect(
        engine.tavernRecruitment.nextManualRefreshCostForCharter(3),
        equals(250),
      );
      expect(engine.refreshTavernVisitors(), isTrue);
      expect(engine.treasuryGold, equals(49750));
      expect(
        engine.tavernRecruitment.nextManualRefreshCostForCharter(3),
        equals(375),
      );

      engine.charterStarRank = 5;
      expect(
        engine.tavernRecruitment.nextManualRefreshCostForCharter(5),
        equals(3750),
      );
      engine.tavernRecruitment.tick(
        dt: 65.0,
        charterStarRank: 5,
        buildings: engine.buildings,
        classes: engine.config.classes,
      );
      expect(
        engine.tavernRecruitment.nextManualRefreshCostForCharter(5),
        equals(2500),
      );
    });

    test('Tavern Buzz pity guarantees featured tier on 10th manual refresh and resets',
        () {
      // Force all random rarity rolls to common so only pity triggers elevated tiers.
      final TavernRecruitmentConfig commonOnlyCfg = TavernRecruitmentConfig(
        visitorSlots: 3,
        maxPinnedVisitors: 1,
        rotationMinSec: 45.0,
        rotationMaxSec: 60.0,
        baseHireCost: 50,
        rosterSizeCostStep: 0.15,
        starterRosterFloor: 2,
        baseRefreshCost: 25,
        refreshCostMultiplier: 1.5,
        rarities: HeroRarityCatalog.defaults,
        buzzPityThreshold: 10,
        charterOdds: <int, Map<HeroRarity, double>>{
          for (int s = 1; s <= 5; s++)
            s: const <HeroRarity, double>{
              HeroRarity.common: 1.0,
              HeroRarity.rare: 0.0,
              HeroRarity.epic: 0.0,
              HeroRarity.legendary: 0.0,
              HeroRarity.mythic: 0.0,
            },
        },
      );
      final GameConfig base = GameConfig.defaultV04();
      final TavernRecruitmentSystem tr = TavernRecruitmentSystem(
        config: commonOnlyCfg,
        random: math.Random(42),
      );
      final Map<String, BuildingState> halls = <String, BuildingState>{
        for (final BuildingConfig b in base.buildings) b.id: b.toState(),
      };

      // 1★ pity -> Rare+
      for (int i = 1; i <= 9; i++) {
        tr.manualRefresh(
          charterStarRank: 1,
          buildings: halls,
          classes: base.classes,
        );
        expect(tr.tavernBuzzCount, equals(i));
        expect(
          tr.visitors.every((TavernVisitor v) => v.rarity == HeroRarity.common),
          isTrue,
        );
      }
      tr.manualRefresh(
        charterStarRank: 1,
        buildings: halls,
        classes: base.classes,
      );
      expect(tr.tavernBuzzCount, equals(0));
      expect(
        tr.visitors.any((TavernVisitor v) => v.rarity == HeroRarity.rare),
        isTrue,
      );

      // 3★ pity -> Epic+
      for (int i = 0; i < 10; i++) {
        tr.manualRefresh(
          charterStarRank: 3,
          buildings: halls,
          classes: base.classes,
        );
      }
      expect(tr.tavernBuzzCount, equals(0));
      expect(
        tr.visitors.any((TavernVisitor v) => v.rarity == HeroRarity.epic),
        isTrue,
      );

      // 5★ pity -> Legendary+ (never forces Mythic) with a rolled Heroic Quirk.
      for (int i = 0; i < 10; i++) {
        tr.manualRefresh(
          charterStarRank: 5,
          buildings: halls,
          classes: base.classes,
        );
      }
      expect(tr.tavernBuzzCount, equals(0));
      final TavernVisitor? guaranteedLeg = tr.visitors
          .where((TavernVisitor v) => v.rarity == HeroRarity.legendary)
          .firstOrNull;
      expect(guaranteedLeg, isNotNull);
      expect(guaranteedLeg!.heroicQuirkId, isNotNull);
      expect(
        HeroicQuirkCatalog.legendaryPool
            .any((HeroicQuirkDefinition q) => q.id == guaranteedLeg.heroicQuirkId),
        isTrue,
      );
      expect(tr.visitors.any((TavernVisitor v) => v.isMythic), isFalse);
    });

    test('All 8 Legendary Heroic Quirks apply their mechanical effects accurately',
        () {
      expect(HeroicQuirkCatalog.legendaryPool.length, equals(8));
      expect(HeroicQuirkCatalog.mythicPool.length, equals(8));

      final EconomySystem econ = EconomySystem(GameConfig.defaultV04().simulation);

      HeroEntity makeHero(String id, String quirkId, {HeroRole role = HeroRole.squire}) {
        return HeroEntity(
          id: id,
          name: 'Hero $id',
          role: role,
          aiRole: role == HeroRole.squire
              ? CombatAiRole.frontlineVanguard
              : CombatAiRole.backlineStriker,
          trait: PersonalityTrait.overconfident,
          level: 10,
          baseHp: 120,
          baseMp: 30,
          baseAtk: 20,
          baseDef: 10,
          moveSpeed: 85.0,
          attackRange: 48.0,
          kiteMinDistance: 0.0,
          attackInterval: 1.2,
          potionHpThreshold: 0.4,
          fleeHpThreshold: 0.2,
          maxPotions: 2,
          pocketGold: 500,
          position: Vector2.zero(),
          rarity: HeroRarity.legendary,
          heroicQuirkId: quirkId,
        );
      }

      // 1. Big Tipper: +25% shop sales tax.
      final HeroEntity tipper = makeHero('tip', HeroicQuirkCatalog.bigTipper.id);
      expect(
        econ.computeSalesTax(
          100,
          null,
          heroTaxMultiplier: 1.0 + tipper.quirkSalesTaxBonusMult,
        ),
        greaterThan(econ.computeSalesTax(100, null)),
      );

      // 2. Boss Slayer: +15% damage vs Elite/Boss monsters.
      final HeroEntity slayer = makeHero('slay', HeroicQuirkCatalog.bossSlayer.id);
      final HeroEntity plain = makeHero('plain', 'unknown');
      final CombatSystem combat = CombatSystem(random: math.Random(1));
      final MonsterEntity eliteA = MonsterEntity(
        id: 'e1',
        campId: 'camp_test',
        archetypeId: 'boss',
        name: 'Boss',
        level: 5,
        maxHp: 500,
        atk: 10,
        def: 2,
        moveSpeed: 40,
        attackInterval: 1.5,
        xpReward: 50,
        goldDrop: 50,
        position: Vector2(20, 0),
        isElite: true,
      );
      final MonsterEntity eliteB = MonsterEntity(
        id: 'e2',
        campId: 'camp_test',
        archetypeId: 'boss',
        name: 'Boss',
        level: 5,
        maxHp: 500,
        atk: 10,
        def: 2,
        moveSpeed: 40,
        attackInterval: 1.5,
        xpReward: 50,
        goldDrop: 50,
        position: Vector2(20, 0),
        isElite: true,
      );
      combat.executeHeroCombatAction(
        hero: slayer,
        action: const CombatAction(
          type: CombatActionType.basicAttack,
          targetMonsterId: 'e1',
        ),
        allMonsters: <MonsterEntity>[eliteA],
        skillById: const <String, SkillDefinition>{},
        worldWidth: 1600,
        worldHeight: 1600,
        dt: 0.1,
        potionPotencyBonus: 0,
        warriorSkillBonus: 0,
        mageSpellBonus: 0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
      );
      combat.executeHeroCombatAction(
        hero: plain,
        action: const CombatAction(
          type: CombatActionType.basicAttack,
          targetMonsterId: 'e2',
        ),
        allMonsters: <MonsterEntity>[eliteB],
        skillById: const <String, SkillDefinition>{},
        worldWidth: 1600,
        worldHeight: 1600,
        dt: 0.1,
        potionPotencyBonus: 0,
        warriorSkillBonus: 0,
        mageSpellBonus: 0,
        events: <SimulationEvent>[],
        onMonsterDefeated: (_, __) {},
      );
      expect(500 - eliteA.currentHp, greaterThan(500 - eliteB.currentHp));

      // 3. Homebody: +40% cottage/manor rent bonus.
      final HeroEntity homebody = makeHero('home', HeroicQuirkCatalog.homebody.id);
      expect(homebody.effectiveRentBonus, closeTo(0.15 + 0.40, 1e-6));

      // 4. Fast Sleeper: +25% recovery speed -> shorter nap.
      final RescueCartSystem cart = RescueCartSystem(
        rules: GameConfig.defaultV04().simulation,
        economy: econ,
      );
      final HeroEntity sleeper = makeHero('nap', HeroicQuirkCatalog.fastSleeper.id);
      expect(
        cart.computeNapDurationSeconds(
          heroLevel: 10,
          innBuilding: null,
          quirkRecoveryBonus: sleeper.quirkRecoverySpeedBonus,
        ),
        lessThan(cart.computeNapDurationSeconds(heroLevel: 10, innBuilding: null)),
      );

      // 5. Pack Leader: +10% ally XP aura & +5% self XP.
      final HeroEntity leader = makeHero('lead', HeroicQuirkCatalog.packLeader.id);
      expect(leader.quirkPackXpAuraBonus, closeTo(0.10, 1e-6));

      // 6. Lucky Scavenger: +20% gold drops.
      final HeroEntity scav = makeHero('scav', HeroicQuirkCatalog.luckyScavenger.id);
      expect(scav.effectiveGoldDropBonus, closeTo(0.20, 1e-6));

      // 7. Sweet Tooth: +35% bakery pastry haste & duration.
      final HeroEntity tooth = makeHero('sweet', HeroicQuirkCatalog.sweetTooth.id);
      const ItemDefinition pastry = ItemDefinition(
        id: 'sweetroll',
        name: 'Sweetroll',
        type: ItemType.pastry,
        buildingId: 'cozy_bakery',
        classReq: null,
        minLevel: 1,
        price: 20,
        hasteBonus: 0.20,
        buffDurationSec: 60.0,
      );
      int treasury = 0;
      expect(
        econ.buyPastry(
          hero: tooth,
          pastry: pastry,
          unlockedItemIds: <String>{'sweetroll'},
          bakery: null,
          smithy: null,
          getTreasury: () => treasury,
          setTreasury: (int v) => treasury = v,
        ),
        isTrue,
      );
      expect(tooth.pastryHasteBonus, closeTo(0.20 * 1.35, 1e-6));
      expect(tooth.pastryBuffRemaining, closeTo(60.0 * 1.35, 1e-6));

      // 8. Stalwart: +12% DEF.
      final HeroEntity stalwart = makeHero('stal', HeroicQuirkCatalog.stalwart.id);
      expect(stalwart.effectiveDef, greaterThan(plain.effectiveDef));
    });

    test('Mythic unique heroes enforce uniqueness, custom barks, retirement return & fallback',
        () {
      expect(MythicHeroCatalog.all.length, equals(8));
      for (final HeroRole role in HeroRole.values) {
        expect(MythicHeroCatalog.forRole(role).length, equals(2));
      }

      // Config where every roll attempts to be Mythic.
      final GameConfig base = GameConfig.defaultV04();
      final GameConfig mythicConfig = GameConfig(
        version: base.version,
        simulation: base.simulation,
        world: base.world,
        buildings: base.buildings,
        classes: base.classes,
        startingHeroes: base.startingHeroes,
        items: base.items,
        skills: base.skills,
        monsters: base.monsters,
        monsterCamps: base.monsterCamps,
        charterTiers: base.charterTiers,
        buildableCatalog: base.buildableCatalog,
        dungeons: base.dungeons,
        tavernRecruitment: TavernRecruitmentConfig(
          visitorSlots: 3,
          maxPinnedVisitors: 1,
          rotationMinSec: 45.0,
          rotationMaxSec: 60.0,
          baseHireCost: 50,
          rosterSizeCostStep: 0.15,
          starterRosterFloor: 2,
          baseRefreshCost: 25,
          refreshCostMultiplier: 1.5,
          rarities: HeroRarityCatalog.defaults,
          charterOdds: <int, Map<HeroRarity, double>>{
            for (int s = 1; s <= 5; s++)
              s: const <HeroRarity, double>{
                HeroRarity.common: 0.0,
                HeroRarity.rare: 0.0,
                HeroRarity.epic: 0.0,
                HeroRarity.legendary: 0.0,
                HeroRarity.mythic: 1.0,
              },
          },
        ),
      );
      final SimulationEngine engine = SimulationEngine.fromConfig(
        mythicConfig,
        seed: 7,
      );
      engine.charterStarRank = 5;
      engine.activeTownGridSize = 24;
      engine.treasuryGold = 500000;

      // Initial visitors must be unique Mythics matching built Guild Halls (Squire + Apprentice).
      final Set<String> initialIds = engine.tavernRecruitment.visitors
          .map((TavernVisitor v) => v.mythicId!)
          .toSet();
      expect(initialIds.length, equals(3));

      // Hire the first Mythic and ensure it is never offered again while active.
      final TavernVisitor first = engine.tavernRecruitment.visitors.first;
      final HeroEntity? hired = engine.hireTavernVisitor(first.id);
      expect(hired, isNotNull);
      expect(hired!.isMythic, isTrue);
      expect(hired.mythicDef, isNotNull);
      expect(hired.heroicQuirk, isNotNull);
      expect(engine.accountMeta.recruitedMythicIds, contains(hired.mythicId));
      expect(engine.activeMythicIds, contains(hired.mythicId));

      // Exhaust all 4 eligible Mythics (2 Squire + 2 Apprentice) -> next roll degrades to Legendary.
      for (int i = 0; i < 3; i++) {
        if (engine.tavernRecruitment.visitors.isEmpty) {
          expect(engine.refreshTavernVisitors(), isTrue);
        }
        final TavernVisitor? nextMythic = engine.tavernRecruitment.visitors
            .where((TavernVisitor v) => v.isMythic)
            .firstOrNull;
        expect(nextMythic, isNotNull);
        expect(engine.hireTavernVisitor(nextMythic!.id), isNotNull);
      }
      expect(engine.activeMythicIds.length, equals(4));
      expect(engine.refreshTavernVisitors(), isTrue);
      expect(
        engine.tavernRecruitment.visitors.every((TavernVisitor v) => !v.isMythic),
        isTrue,
      );
      expect(
        engine.tavernRecruitment.visitors
            .every((TavernVisitor v) => v.rarity == HeroRarity.legendary),
        isTrue,
      );

      // Retiring a Mythic returns them to the Tavern pool.
      final String retiredMythicId = hired.mythicId!;
      expect(engine.retireHero(hired.id), isTrue);
      expect(engine.activeMythicIds, isNot(contains(retiredMythicId)));
      expect(engine.refreshTavernVisitors(), isTrue);
      expect(
        engine.tavernRecruitment.visitors
            .any((TavernVisitor v) => v.mythicId == retiredMythicId),
        isTrue,
      );
    });

    test('SaveSnapshot schemaVersion 3 round-trips quirks, mythics, buzz & migrates v2->v3',
        () {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      const MythicHeroDefinition barnaby = MythicHeroCatalog.barnaby;
      final HeroEntity mythicHero = HeroEntity(
        id: 'hero_mythic_1',
        name: barnaby.name,
        role: barnaby.role,
        aiRole: CombatAiRole.frontlineVanguard,
        trait: barnaby.trait,
        level: 5,
        baseHp: 120,
        baseMp: 30,
        baseAtk: 12,
        baseDef: 5,
        moveSpeed: 85.0,
        attackRange: 48.0,
        kiteMinDistance: 0.0,
        attackInterval: 1.2,
        potionHpThreshold: 0.4,
        fleeHpThreshold: 0.2,
        maxPotions: 2,
        pocketGold: 80,
        position: Vector2.zero(),
        rarity: HeroRarity.mythic,
        heroicQuirkId: barnaby.signatureQuirkId,
        mythicId: barnaby.id,
      );
      engine.heroes.add(mythicHero);
      engine.accountMeta.recruitedMythicIds.add(barnaby.id);
      engine.tavernRecruitment.tavernBuzzCount = 7;

      final SaveSnapshot v3 = engine.exportSnapshot(
        saveRevision: 12,
        savedAtUtc: DateTime.utc(2026, 12, 25, 12, 0, 0),
        deviceId: 'dev-v3',
      );
      expect(v3.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));

      final SaveSnapshot? parsed =
          SaveSnapshot.tryFromJsonString(v3.toJsonString(), verifyChecksum: true);
      expect(parsed, isNotNull);

      final SimulationEngine restored =
          SimulationEngine.fromSnapshot(engine.config, parsed!);
      final HeroEntity restoredHero =
          restored.heroes.firstWhere((HeroEntity h) => h.id == 'hero_mythic_1');
      expect(restoredHero.isMythic, isTrue);
      expect(restoredHero.mythicId, equals(barnaby.id));
      expect(restoredHero.heroicQuirkId, equals(barnaby.signatureQuirkId));
      expect(restored.accountMeta.recruitedMythicIds, contains(barnaby.id));
      expect(restored.tavernRecruitment.tavernBuzzCount, equals(7));

      // Verify deterministic v2 -> v3 migration.
      final Map<String, Object?> v2Body = v3.toPayloadWithoutChecksum();
      v2Body['schemaVersion'] = 2;
      final Map<String, Object?> metaMap =
          Map<String, Object?>.from(v2Body['accountMeta']! as Map<Object?, Object?>);
      metaMap.remove('recruitedMythicIds');
      v2Body['accountMeta'] = metaMap;
      final Map<String, Object?> townMap =
          Map<String, Object?>.from(v2Body['town']! as Map<Object?, Object?>);
      final Map<String, Object?> tavernMap =
          Map<String, Object?>.from(townMap['tavern']! as Map<Object?, Object?>);
      tavernMap.remove('tavernBuzzCount');
      townMap['tavern'] = tavernMap;
      v2Body['town'] = townMap;
      v2Body['checksum'] = SaveSnapshot.computeEnvelopeChecksum(v2Body);

      final SaveSnapshot? migrated =
          SaveSnapshot.tryFromJsonMap(v2Body, verifyChecksum: true);
      expect(migrated, isNotNull);
      expect(migrated!.schemaVersion, equals(SaveSnapshot.currentSchemaVersion));
      expect(migrated.town.tavern!.tavernBuzzCount, equals(0));
      expect(migrated.accountMeta.recruitedMythicIds, isEmpty);
    });
  });
}
