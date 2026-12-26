import 'dart:math' as math;

import 'biome_theme.dart';
import 'bounty_board_system.dart';
import 'combat_system.dart';
import 'config.dart';
import 'curio_wagon_system.dart';
import 'dungeon_system.dart';
import 'economy_system.dart';
import 'frontier_siege_system.dart';
import 'golden_wilds_system.dart';
import 'hero_ai_state_machine.dart';
import 'models.dart';
import 'offline_catchup_system.dart';
import 'prestige_system.dart';
import 'rescue_cart_system.dart';
import 'royal_deeds.dart';
import 'save_snapshot.dart';
import 'skill_tree.dart';
import 'tavern_recruitment_system.dart';
import 'town_festival_system.dart';
import 'town_layout.dart';
import 'town_navigation.dart';

/// Diagnostic status of requirements for the next Town Charter promotion.
class CharterProgressStatus {
  /// Creates a Charter promotion readiness summary.
  const CharterProgressStatus({
    required this.nextTier,
    required this.goldReady,
    required this.shardsReady,
    required this.heroesReady,
    required this.cottagesReady,
    required this.qualifyingHeroCount,
    required this.builtCottageCount,
  });

  final CharterTierConfig nextTier;
  final bool goldReady;
  final bool shardsReady;
  final bool heroesReady;
  final bool cottagesReady;
  final int qualifyingHeroCount;
  final int builtCottageCount;

  /// Whether every prerequisite for promoting to [nextTier] is satisfied.
  bool get canPromote =>
      goldReady && shardsReady && heroesReady && cottagesReady;
}

/// Pure-Dart deterministic simulation engine orchestrating town economy,
/// Town Charter progression, housing, autonomous hero FSMs, Perimeter Wilds
/// rings, combat, offline catch-up, and the Rescue Cart.
class SimulationEngine {
  /// Constructs a simulation engine from a validated [config].
  SimulationEngine._({
    required this.config,
    required math.Random random,
    AccountMetaState? accountMeta,
  })  : _random = random,
        accountMeta = accountMeta ?? AccountMetaState(),
        treasuryGold = config.simulation.startingTreasuryGold +
            (accountMeta?.skillTree.computeBonuses().seedCapitalGold ?? 0),
        activeTownGridSize = config.world.townGridSize,
        economy = EconomySystem(config.simulation),
        combat = CombatSystem(random: random),
        offlineCatchUp = const OfflineCatchUpSystem() {
    rescueCartSystem = RescueCartSystem(
      rules: config.simulation,
      economy: economy,
    );
    heroAi = HeroAiStateMachine(
      config: config,
      combat: combat,
      economy: economy,
      random: random,
    );
    dungeonSystem = DungeonSystem(
      config: config,
      combat: combat,
    );
    tavernRecruitment = TavernRecruitmentSystem(
      config: config.tavernRecruitment,
      random: random,
    );
    goldenWilds = GoldenWildsSystem(random: random);
    curioWagon = CurioWagonSystem(random: random);
    frontierSiege = FrontierSiegeSystem(random: random);
    bountyBoard = BountyBoardSystem(random: random);
    townFestivals = TownFestivalSystem();

    for (int i = 0; i < config.buildings.length; i++) {
      final BuildingConfig b = config.buildings[i];
      final BuildingState state = b.toState();
      _bindStarterPlot(state);
      // Stagger initial payouts so floating +Xg indicators cascade organically.
      state.passiveIncomeTimerSec = 4.0 + (i % 5) * 1.5;
      buildings[b.id] = state;
    }
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;
    rescueCart = RescueCartEntity(
      innPosition: innPos,
      speed: config.simulation.rescueCartSpeedPxPerSec,
    );

    for (int i = 0; i < config.startingHeroes.length; i++) {
      final StartingHeroConfig sh = config.startingHeroes[i];
      final HeroClassConfig? cls = config.classes[sh.heroClass];
      if (cls == null) {
        continue;
      }
      final double offsetX = (i.isEven ? -1.0 : 1.0) * 18.0;
      final double offsetY = (i < 2 ? -1.0 : 1.0) * 14.0;
      heroes.add(
        HeroEntity(
          id: sh.id,
          name: sh.name,
          role: sh.heroClass,
          aiRole: cls.aiRole,
          trait: sh.trait,
          level: sh.level,
          baseHp: cls.baseHp,
          baseMp: cls.baseMp,
          baseAtk: cls.baseAtk,
          baseDef: cls.baseDef,
          moveSpeed: cls.moveSpeedPxPerSec,
          attackRange: cls.attackRangePx,
          kiteMinDistance: cls.kiteMinDistancePx,
          attackInterval: cls.attackIntervalSec,
          potionHpThreshold: cls.potionHpThreshold,
          fleeHpThreshold: cls.fleeHpThreshold,
          maxPotions: cls.maxPotions,
          pocketGold: sh.pocketGold,
          xpCurveBase: config.simulation.xpCurveBase,
          xpCurveExponent: config.simulation.xpCurveExponent,
          position: Vector2(innPos.x + offsetX, innPos.y + offsetY),
          insideBuildingId: inn?.id,
          buildingVisitRemaining: 0.8 + i * 0.4,
          barkCooldown: 3.0 + i * 2.5,
          rarity: sh.rarity,
          rarityStatMultiplier:
              config.tavernRecruitment.tierConfig(sh.rarity).statMultiplier,
          rarityXpBonus: config.tavernRecruitment.tierConfig(sh.rarity).xpBonus,
          rarityRentBonus:
              config.tavernRecruitment.tierConfig(sh.rarity).rentBonus,
        ),
      );
    }

    tavernRecruitment.rollInitialVisitors(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: config.classes,
      existingHeroNames: heroes.map((HeroEntity h) => h.name),
      excludedMythicIds: activeMythicIds,
    );
    goldenWilds.resetForNewCharter();
    curioWagon.resetForNewCharter();
    frontierSiege.resetForNewCharter();
    bountyBoard.reset();
    townFestivals.reset();

    for (final MonsterCampConfig c in config.monsterCamps) {
      final bool unlocked = c.requiredCharterStar <= charterStarRank;
      final MonsterCamp camp = MonsterCamp(
        id: c.id,
        monsterId: c.monsterId,
        position: c.position,
        spawnCount: c.spawnCount,
        respawnDelaySec: c.respawnDelaySec,
        ring: c.ring,
        requiredCharterStar: c.requiredCharterStar,
        isUnlocked: unlocked,
      );
      camps.add(camp);
      if (unlocked) {
        _spawnCampWave(camp);
      }
    }

    for (final DungeonConfig d in config.dungeons) {
      dungeonPortals.add(
        DungeonPortalState(
          config: d,
          isUnlocked: d.requiredCharterStar <= charterStarRank &&
              (!d.requiresApexDefeated || apexSovereignDefeated),
        ),
      );
    }
    _syncHeroSkillBonuses();
  }

  /// Creates a simulation engine from a parsed [GameConfig].
  factory SimulationEngine.fromConfig(
    GameConfig config, {
    int seed = 42,
    AccountMetaState? accountMeta,
  }) {
    return SimulationEngine._(
      config: config,
      random: math.Random(seed),
      accountMeta: accountMeta,
    );
  }

  /// Creates a simulation engine with built-in default v0.1 tuning.
  factory SimulationEngine.createDefault({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV01(),
      seed: seed,
    );
  }

  /// Creates a simulation engine with built-in default v0.2 tuning.
  factory SimulationEngine.createDefaultV02({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV02(),
      seed: seed,
    );
  }

  /// Creates a simulation engine with built-in default v0.3 tuning
  /// (Class Evolutions + Set-Piece Dungeons).
  factory SimulationEngine.createDefaultV03({int seed = 42}) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV03(),
      seed: seed,
    );
  }

  /// Creates a simulation engine with built-in default v0.4 tuning
  /// (Prestige, Pioneer Caravan, Biome Themes & Radial Skill Tree).
  factory SimulationEngine.createDefaultV04({
    int seed = 42,
    AccountMetaState? accountMeta,
  }) {
    return SimulationEngine.fromConfig(
      GameConfig.defaultV04(),
      seed: seed,
      accountMeta: accountMeta,
    );
  }

  /// Hydrates a [SimulationEngine] from a validated [snapshot] and [config],
  /// re-hydrating immutable stats/definitions from config and normalizing any
  /// transient mid-combat, mid-dungeon, or Rescue Cart state.
  factory SimulationEngine.fromSnapshot(
    GameConfig config,
    SaveSnapshot snapshot, {
    int seed = 42,
  }) {
    final AccountMetaState meta = _buildAccountMetaFromSnapshot(snapshot);
    return SimulationEngine._hydrated(
      config: config,
      random: math.Random(seed),
      accountMeta: meta,
      snapshot: snapshot,
    );
  }

  static AccountMetaState _buildAccountMetaFromSnapshot(SaveSnapshot snapshot) {
    final AccountMetaSnapshot metaSnap = snapshot.accountMeta;
    final Map<String, int> validRanks = <String, int>{'ROOT_STANDARD': 1};
    for (final MapEntry<String, int> entry in metaSnap.skillTreeRanks.entries) {
      final SkillNodeDefinition? def = SkillTreeCatalog.byId(entry.key);
      if (def == null) {
        continue;
      }
      if (entry.key == 'ROOT_STANDARD') {
        validRanks[entry.key] = 1;
      } else {
        validRanks[entry.key] = entry.value.clamp(0, def.maxRank);
      }
    }
    final AccountMetaState meta = AccountMetaState(
      frontierRank: math.max(1, metaSnap.frontierRank),
      crownSeals: math.max(0, metaSnap.crownSeals),
      lifetimeCrownSealsEarned: math.max(0, metaSnap.lifetimeCrownSealsEarned),
      lifetimeDungeonsCleared: math.max(0, metaSnap.lifetimeDungeonsCleared),
      totalAbyssalClears: math.max(0, metaSnap.totalAbyssalClears),
      skillTree: RoyalSkillTreeState(initialRanks: validRanks),
    );
    for (final PreservedLandmarkSnapshot l in metaSnap.preservedLandmarks) {
      meta.preservedLandmarks.add(
        PreservedCharterLandmark(
          frontierRank: l.frontierRank,
          biomeId: l.biomeId,
          townTitle: l.townTitle,
          cottagesBuilt: l.cottagesBuilt,
          townValuation: l.townValuation,
          crownSealsAwarded: l.crownSealsAwarded,
          pioneerNames: List<String>.from(l.pioneerNames),
          passiveTributePerMin: l.passiveTributePerMin,
        ),
      );
    }
    meta.unlockedBiomeBadges
      ..addAll(metaSnap.unlockedBiomeIds)
      ..add(meta.currentBiome.id);
    for (final String mId in metaSnap.recruitedMythicIds) {
      if (MythicHeroCatalog.byId(mId) != null) {
        meta.recruitedMythicIds.add(mId);
      }
    }
    meta.starlightPolish = math.max(0, metaSnap.starlightPolish);
    meta.relicVault.replaceState(
      copies: metaSnap.relicVaultCopies,
      activeIds: metaSnap.activeRelicIds,
      maxSlots: meta.skillTree.computeBonuses().relicPedestalCapacity,
    );
    meta.royalDeeds.replaceState(
      savedCounters: metaSnap.deedCounters,
      savedClaimedMilestones: metaSnap.claimedDeedMilestones,
    );
    meta.unlockedCapstoneIds.addAll(metaSnap.unlockedCapstoneIds);
    return meta;
  }

  SimulationEngine._hydrated({
    required this.config,
    required math.Random random,
    required this.accountMeta,
    required SaveSnapshot snapshot,
  })  : _random = random,
        treasuryGold = math.max(0, snapshot.town.treasuryGold),
        activeTownGridSize = config.world.townGridSize,
        economy = EconomySystem(config.simulation),
        combat = CombatSystem(random: random),
        offlineCatchUp = const OfflineCatchUpSystem() {
    rescueCartSystem = RescueCartSystem(
      rules: config.simulation,
      economy: economy,
    );
    heroAi = HeroAiStateMachine(
      config: config,
      combat: combat,
      economy: economy,
      random: random,
    );
    dungeonSystem = DungeonSystem(
      config: config,
      combat: combat,
    );
    tavernRecruitment = TavernRecruitmentSystem(
      config: config.tavernRecruitment,
      random: random,
    );
    goldenWilds = GoldenWildsSystem(random: random);
    curioWagon = CurioWagonSystem(random: random);
    frontierSiege = FrontierSiegeSystem(random: random);
    bountyBoard = BountyBoardSystem(random: random);
    townFestivals = TownFestivalSystem();
    rescueCart = RescueCartEntity(
      innPosition: config.world.townCenter,
      speed: config.simulation.rescueCartSpeedPxPerSec,
    );
    _applySnapshotState(snapshot);
  }

  /// Replaces the live engine state in-place from a validated [snapshot]
  /// (used when pulling a newer cloud save at runtime). Bumps [worldGeneration]
  /// and [layoutVersion] so Flame components cleanly re-sync.
  void restoreFromSnapshot(SaveSnapshot snapshot) {
    final AccountMetaState nextMeta = _buildAccountMetaFromSnapshot(snapshot);
    accountMeta.frontierRank = nextMeta.frontierRank;
    accountMeta.crownSeals = nextMeta.crownSeals;
    accountMeta.lifetimeCrownSealsEarned = nextMeta.lifetimeCrownSealsEarned;
    accountMeta.lifetimeDungeonsCleared = nextMeta.lifetimeDungeonsCleared;
    accountMeta.totalAbyssalClears = nextMeta.totalAbyssalClears;
    accountMeta.skillTree.replaceRanks(nextMeta.skillTree.ranks);
    accountMeta.preservedLandmarks
      ..clear()
      ..addAll(nextMeta.preservedLandmarks);
    accountMeta.unlockedBiomeBadges
      ..clear()
      ..addAll(nextMeta.unlockedBiomeBadges);
    accountMeta.recruitedMythicIds
      ..clear()
      ..addAll(nextMeta.recruitedMythicIds);
    accountMeta.starlightPolish = nextMeta.starlightPolish;
    accountMeta.relicVault.replaceState(
      copies: nextMeta.relicVault.copiesByRelicId,
      activeIds: nextMeta.relicVault.activeRelicIds,
      maxSlots: nextMeta.skillTree.computeBonuses().relicPedestalCapacity,
    );
    accountMeta.royalDeeds.replaceState(
      savedCounters: nextMeta.royalDeeds.counters,
      savedClaimedMilestones: nextMeta.royalDeeds.claimedMilestoneIds,
    );
    accountMeta.unlockedCapstoneIds
      ..clear()
      ..addAll(nextMeta.unlockedCapstoneIds);
    goldenWilds.resetForNewCharter();
    curioWagon.resetForNewCharter();
    frontierSiege.resetForNewCharter();
    bountyBoard.reset();
    townFestivals.reset();

    _pendingEvents.clear();
    unlockedItemIds.clear();
    researchedSkillIds.clear();
    buildings.clear();
    heroes.clear();
    camps.clear();
    monsters.clear();
    dungeonPortals.clear();
    lastOfflineReport = null;

    _applySnapshotState(snapshot);
    layoutVersion += 1;
    worldGeneration += 1;
  }

  void _applySnapshotState(SaveSnapshot snapshot) {
    final TownSaveSnapshot town = snapshot.town;
    treasuryGold = math.max(0, town.treasuryGold);
    bossShards = math.max(0, town.bossShards);
    charterStarRank = town.charterStarRank.clamp(1, 5);
    activeTownGridSize = currentCharter.gridSize;
    totalDungeonsCleared = math.max(0, town.totalDungeonsCleared);
    apexSovereignDefeated = town.apexSovereignDefeated;
    abyssalClearsThisRun = math.max(0, town.abyssalClearsThisRun);
    wellRestedRemainingSec = town.wellRestedRemainingSec.clamp(
      0.0,
      OfflineCatchUpSystem.wellRestedDurationSec,
    );
    elapsedSeconds = math.max(0.0, town.elapsedSeconds);
    timeScale = town.timeScale.clamp(0.0, 4.0);
    _nextBuildingSeq = math.max(1, town.nextBuildingSeq);
    _nextHeroSeq = math.max(100, town.nextHeroSeq);

    final Map<String, ItemDefinition> itemsById = <String, ItemDefinition>{
      for (final ItemDefinition item in config.items) item.id: item,
    };
    final Map<String, SkillDefinition> skillsById = <String, SkillDefinition>{
      for (final SkillDefinition skill in config.skills) skill.id: skill,
    };
    for (final String itemId in town.unlockedItemIds) {
      if (itemsById.containsKey(itemId)) {
        unlockedItemIds.add(itemId);
      }
    }
    for (final String skillId in town.researchedSkillIds) {
      if (skillsById.containsKey(skillId)) {
        researchedSkillIds.add(skillId);
      }
    }

    // Re-hydrate buildings by ID / blueprint ID.
    final Map<String, BuildingConfig> startersById = <String, BuildingConfig>{
      for (final BuildingConfig b in config.buildings) b.id: b,
    };
    final Map<String, BuildingBlueprintConfig> blueprintsById =
        <String, BuildingBlueprintConfig>{
      for (final BuildingBlueprintConfig bp in config.buildableCatalog)
        bp.id: bp,
    };
    final Set<String> occupiedPlots = <String>{};

    for (final BuildingSaveSnapshot bs in town.buildings) {
      if (buildings.containsKey(bs.id)) {
        continue;
      }
      BuildingState? state;
      final BuildingConfig? starterCfg = startersById[bs.id];
      if (starterCfg != null) {
        state = starterCfg.toState();
      } else {
        final BuildingBlueprintConfig? bp = blueprintsById[bs.blueprintId];
        if (bp == null) {
          continue;
        }
        state = bp.toState(
          instanceId: bs.id,
          position: Vector2(bs.posX, bs.posY),
        );
      }

      if (bs.name.isNotEmpty) {
        state.name = bs.name;
      }
      state.upgradeLevel = math.max(0, bs.upgradeLevel);
      state.hasGrandmasterWing =
          state.kind == BuildingKind.specializationHall && bs.hasGrandmasterWing;
      if (state.kind == BuildingKind.residentialLot) {
        state.housingTier = bs.housingTier;
        state.ownerHeroId =
            bs.housingTier == HousingTier.emptyLot ? null : bs.ownerHeroId;
      } else {
        state.housingTier = HousingTier.emptyLot;
        state.ownerHeroId = null;
      }
      state.rentTimerSec = bs.rentTimerSec.clamp(0.0, 3600.0);
      state.passiveIncomeTimerSec = bs.passiveIncomeTimerSec.clamp(0.0, 3600.0);

      final String? plotId = bs.plotId;
      final TownPlot? plot =
          plotId != null ? TownLayoutCatalog.byId(plotId) : null;
      if (plot != null && occupiedPlots.add(plot.id)) {
        final Vector2 pos = plot.worldPosition(
          config.world.townCenter.x,
          config.world.townCenter.y,
        );
        state.plotId = plot.id;
        state.position.x = pos.x;
        state.position.y = pos.y;
        state.padWidth = plot.padWidth;
        state.padHeight = plot.padHeight;
      } else {
        state.position.x = bs.posX;
        state.position.y = bs.posY;
      }

      buildings[state.id] = state;
      final int? suffix = _parseTrailingSeq(state.id);
      if (suffix != null && suffix >= _nextBuildingSeq) {
        _nextBuildingSeq = suffix + 1;
      }
    }

    // Guarantee all mandatory starter buildings exist.
    for (int i = 0; i < config.buildings.length; i++) {
      final BuildingConfig b = config.buildings[i];
      if (!buildings.containsKey(b.id)) {
        final BuildingState state = b.toState();
        _bindStarterPlot(state);
        if (state.plotId != null && occupiedPlots.contains(state.plotId)) {
          state.plotId = null;
          state.position.x = b.position.x;
          state.position.y = b.position.y;
        } else if (state.plotId != null) {
          occupiedPlots.add(state.plotId!);
        }
        state.passiveIncomeTimerSec = 4.0 + (i % 5) * 1.5;
        buildings[b.id] = state;
      }
    }

    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;
    rescueCart
      ..position = innPos.clone()
      ..state = RescueCartState.idleAtInn
      ..targetHeroId = null
      ..queue.clear();

    // Re-hydrate heroes, normalizing transient outdoor/combat/dungeon state.
    final SkillTreeBonuses bonuses = skillBonuses;
    final double cozyBonus = inn?.totalBonus ?? 0.0;
    final Set<String> seenHeroIds = <String>{};

    for (int i = 0; i < town.heroes.length; i++) {
      final HeroSaveSnapshot hs = town.heroes[i];
      if (!seenHeroIds.add(hs.id)) {
        continue;
      }
      final HeroClassConfig? cls = config.classes[hs.role];
      if (cls == null) {
        continue;
      }
      final ClassEvolutionDefinition rawClassDef =
          ClassEvolutionCatalog.byId(hs.classId);
      final HeroClassId validClassId = rawClassDef.baseRole == hs.role
          ? hs.classId
          : ClassEvolutionCatalog.starterForRole(hs.role).id;
      final ClassEvolutionDefinition validClassDef =
          ClassEvolutionCatalog.byId(validClassId);

      HeroClassId? validGoal;
      if (hs.careerGoalClassId != null) {
        final ClassEvolutionDefinition goalDef =
            ClassEvolutionCatalog.byId(hs.careerGoalClassId!);
        if (goalDef.parentClassId == validClassId) {
          validGoal = hs.careerGoalClassId;
        }
      }

      ItemDefinition? weapon;
      if (hs.equippedWeaponId != null) {
        final ItemDefinition? cand = itemsById[hs.equippedWeaponId!];
        if (cand != null &&
            cand.type == ItemType.weapon &&
            (cand.classReq == null || cand.classReq == hs.role)) {
          weapon = cand;
        }
      }
      ItemDefinition? armor;
      if (hs.equippedArmorId != null) {
        final ItemDefinition? cand = itemsById[hs.equippedArmorId!];
        if (cand != null &&
            cand.type == ItemType.armor &&
            (cand.classReq == null || cand.classReq == hs.role)) {
          armor = cand;
        }
      }
      ItemDefinition? charm;
      if (hs.equippedCharmId != null) {
        final ItemDefinition? cand = itemsById[hs.equippedCharmId!];
        if (cand != null && cand.type == ItemType.charm) {
          charm = cand;
        }
      }

      String? homeBuildingId;
      double homeRecoveryBonus = 0.0;
      if (hs.homeBuildingId != null) {
        final BuildingState? lot = buildings[hs.homeBuildingId!];
        if (lot != null &&
            lot.kind == BuildingKind.residentialLot &&
            lot.housingTier != HousingTier.emptyLot &&
            lot.ownerHeroId == hs.id) {
          homeBuildingId = lot.id;
          homeRecoveryBonus = lot.housingRecoveryBonus;
        }
      }

      final BuildingState? restBuilding =
          homeBuildingId != null ? buildings[homeBuildingId] : inn;
      final Vector2 restPos = restBuilding?.position ?? innPos;
      final double offsetX = (i.isEven ? -1.0 : 1.0) * 18.0;
      final double offsetY = (i < 2 ? -1.0 : 1.0) * 14.0;

      final HeroEntity hero = HeroEntity(
        id: hs.id,
        name: hs.name,
        role: hs.role,
        aiRole: validClassDef.aiRole,
        trait: hs.trait,
        level: math.max(1, hs.level),
        xp: math.max(0, hs.xp),
        baseHp: cls.baseHp,
        baseMp: cls.baseMp,
        baseAtk: cls.baseAtk,
        baseDef: cls.baseDef,
        moveSpeed: cls.moveSpeedPxPerSec,
        attackRange: cls.attackRangePx,
        kiteMinDistance: cls.kiteMinDistancePx,
        attackInterval: cls.attackIntervalSec,
        potionHpThreshold: cls.potionHpThreshold,
        fleeHpThreshold: cls.fleeHpThreshold,
        maxPotions: cls.maxPotions,
        potions: hs.potions.clamp(0, cls.maxPotions),
        pocketGold: math.max(0, hs.pocketGold),
        equippedWeapon: weapon,
        equippedArmor: armor,
        equippedCharm: charm,
        partyId: hs.partyId,
        xpCurveBase: config.simulation.xpCurveBase,
        xpCurveExponent: config.simulation.xpCurveExponent,
        position: Vector2(restPos.x + offsetX, restPos.y + offsetY),
        state: HeroState.restAtInn,
        insideBuildingId: restBuilding?.id,
        homeBuildingId: homeBuildingId,
        housingRecoveryBonus: homeRecoveryBonus,
        cozyBedsBonus: cozyBonus,
        buildingVisitRemaining: 0.8 + (i % 4) * 0.4,
        barkCooldown: 3.0 + (i % 4) * 2.5,
        pioneerStars: hs.pioneerStars.clamp(0, 5),
        lifetimeKills: math.max(0, hs.lifetimeKills),
        heirloomAtkBonus: math.max(0, hs.heirloomAtkBonus),
        highestWeaponAtkThisRun: math.max(
          math.max(0, hs.highestWeaponAtkThisRun),
          weapon?.atkBonus ?? 0,
        ),
        rarity: hs.rarity,
        rarityStatMultiplier:
            config.tavernRecruitment.tierConfig(hs.rarity).statMultiplier,
        rarityXpBonus: config.tavernRecruitment.tierConfig(hs.rarity).xpBonus,
        rarityRentBonus:
            config.tavernRecruitment.tierConfig(hs.rarity).rentBonus,
        heroicQuirkId: HeroicQuirkCatalog.byId(hs.heroicQuirkId) != null
            ? hs.heroicQuirkId
            : null,
        mythicId: MythicHeroCatalog.byId(hs.mythicId) != null
            ? hs.mythicId
            : null,
        weaponMasteryRank:
            hs.weaponMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
        armorMasteryRank:
            hs.armorMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
        classId: validClassId,
      )
        ..careerGoalClassId = validGoal
        ..skillTreePhysicalAtkBonus = bonuses.physicalAtkBonus
        ..skillTreeMagicBonus = bonuses.magicHealBonus
        ..skillTreeHpDefBonus = bonuses.hpDefBonus
        ..skillTreeSpeedBonus = bonuses.speedBonus;

      for (final String skillId in hs.learnedSkillIds) {
        final SkillDefinition? skill = skillsById[skillId];
        if (skill != null && skill.classReq == hs.role) {
          hero.learnSkill(skill);
        }
      }

      hero.currentHp = hs.currentHp;
      hero.currentMp = hs.currentMp;

      if (hs.wasKnockedOut || hs.recoveryNapRemaining > 0.0) {
        final double baseNap = math.min(300.0, hero.level * 10.0);
        final double speedMult = 1.0 + cozyBonus + homeRecoveryBonus;
        final double fallbackNap = baseNap / math.max(0.1, speedMult);
        final double remaining = hs.recoveryNapRemaining > 0.0
            ? hs.recoveryNapRemaining
            : fallbackNap;
        hero.recoveryNapRemaining = remaining;
        hero.recoveryNapTotal = math.max(hs.recoveryNapTotal, remaining);
        hero.needsHotCocoaFee = hs.needsHotCocoaFee || hs.wasKnockedOut;
        hero.statusText = 'Resting after rescue';
      }

      heroes.add(hero);
      final int? suffix = _parseTrailingSeq(hero.id);
      if (suffix != null && suffix >= _nextHeroSeq) {
        _nextHeroSeq = suffix + 1;
      }
    }

    // Clear dangling residential lot ownership if owner hero is missing.
    final Map<String, HeroEntity> heroesById = <String, HeroEntity>{
      for (final HeroEntity h in heroes) h.id: h,
    };
    for (final BuildingState b in buildings.values) {
      if (b.kind == BuildingKind.residentialLot &&
          b.housingTier != HousingTier.emptyLot) {
        final HeroEntity? owner =
            b.ownerHeroId != null ? heroesById[b.ownerHeroId!] : null;
        if (owner == null || owner.homeBuildingId != b.id) {
          b.ownerHeroId = null;
          b.housingTier = HousingTier.emptyLot;
        }
      }
    }

    // Guarantee at least the default starting roster if save had zero valid heroes.
    if (heroes.isEmpty) {
      for (int i = 0; i < config.startingHeroes.length; i++) {
        final StartingHeroConfig sh = config.startingHeroes[i];
        final HeroClassConfig? cls = config.classes[sh.heroClass];
        if (cls == null) {
          continue;
        }
        final double offsetX = (i.isEven ? -1.0 : 1.0) * 18.0;
        final double offsetY = (i < 2 ? -1.0 : 1.0) * 14.0;
        heroes.add(
          HeroEntity(
            id: sh.id,
            name: sh.name,
            role: sh.heroClass,
            aiRole: cls.aiRole,
            trait: sh.trait,
            level: sh.level,
            baseHp: cls.baseHp,
            baseMp: cls.baseMp,
            baseAtk: cls.baseAtk,
            baseDef: cls.baseDef,
            moveSpeed: cls.moveSpeedPxPerSec,
            attackRange: cls.attackRangePx,
            kiteMinDistance: cls.kiteMinDistancePx,
            attackInterval: cls.attackIntervalSec,
            potionHpThreshold: cls.potionHpThreshold,
            fleeHpThreshold: cls.fleeHpThreshold,
            maxPotions: cls.maxPotions,
            pocketGold: sh.pocketGold,
            xpCurveBase: config.simulation.xpCurveBase,
            xpCurveExponent: config.simulation.xpCurveExponent,
            position: Vector2(innPos.x + offsetX, innPos.y + offsetY),
            insideBuildingId: inn?.id,
            cozyBedsBonus: cozyBonus,
            buildingVisitRemaining: 0.8 + i * 0.4,
            barkCooldown: 3.0 + i * 2.5,
          ),
        );
      }
    }

    for (final MonsterCampConfig c in config.monsterCamps) {
      final bool unlocked = c.requiredCharterStar <= charterStarRank;
      camps.add(
        MonsterCamp(
          id: c.id,
          monsterId: c.monsterId,
          position: c.position,
          spawnCount: c.spawnCount,
          respawnDelaySec: c.respawnDelaySec,
          ring: c.ring,
          requiredCharterStar: c.requiredCharterStar,
          isUnlocked: unlocked,
        ),
      );
    }

    final Map<String, DungeonPortalSaveSnapshot> savedPortalsById =
        <String, DungeonPortalSaveSnapshot>{
      for (final DungeonPortalSaveSnapshot p in town.dungeonPortals) p.id: p,
    };
    for (final DungeonConfig d in config.dungeons) {
      final DungeonPortalState portal = DungeonPortalState(
        config: d,
        isUnlocked: d.requiredCharterStar <= charterStarRank &&
            (!d.requiresApexDefeated || apexSovereignDefeated),
      );
      final DungeonPortalSaveSnapshot? saved = savedPortalsById[d.id];
      if (saved != null) {
        portal.clearCount = math.max(0, saved.clearCount);
        if (saved.cooldownRemainingSec > 0.0) {
          portal.status = DungeonStatus.cooldown;
          portal.timerSec = saved.cooldownRemainingSec;
        }
      }
      dungeonPortals.add(portal);
    }

    final Set<String> excludedMythics = activeMythicIds;
    final TavernRecruitmentSaveSnapshot? savedTavern = town.tavern;
    if (savedTavern != null && savedTavern.visitors.isNotEmpty) {
      tavernRecruitment.restoreState(
        restoredVisitors: savedTavern.visitors
            .map(
              (TavernVisitorSaveSnapshot vs) => TavernVisitor(
                id: vs.id,
                name: vs.name,
                role: vs.role,
                trait: vs.trait,
                rarity: vs.rarity,
                isPinned: vs.isPinned,
                heroicQuirkId: vs.heroicQuirkId,
                mythicId: vs.mythicId,
              ),
            )
            .toList(growable: false),
        savedRefreshTimerSec: savedTavern.refreshTimerSec,
        savedRotationDurationSec: savedTavern.currentRotationDurationSec,
        savedManualRefreshCount: savedTavern.manualRefreshCount,
        savedNextVisitorSeq: savedTavern.nextVisitorSeq,
        savedTavernBuzzCount: savedTavern.tavernBuzzCount,
        charterStarRank: charterStarRank,
        buildings: buildings,
        classes: config.classes,
        existingHeroNames: heroes.map((HeroEntity h) => h.name),
        excludedMythicIds: excludedMythics,
      );
    } else {
      tavernRecruitment.rollInitialVisitors(
        charterStarRank: charterStarRank,
        buildings: buildings,
        classes: config.classes,
        existingHeroNames: heroes.map((HeroEntity h) => h.name),
        excludedMythicIds: excludedMythics,
      );
    }

    final CurioWagonSaveSnapshot? savedCurio = town.curioWagon;
    if (savedCurio != null) {
      curioWagon.restoreState(
        savedIsVisiting: savedCurio.isVisiting,
        savedTimerSec: savedCurio.timerSec,
        savedManualSummonCount: savedCurio.manualSummonCount,
        savedNextOfferSeq: savedCurio.nextOfferSeq,
        savedOffers: savedCurio.offers
            .map(
              (CurioOfferSaveSnapshot o) => CurioOffer(
                id: o.id,
                relicId: o.relicId,
                price: o.price,
                isPinned: o.isPinned,
                isPurchased: o.isPurchased,
              ),
            )
            .toList(growable: false),
      );
    } else {
      curioWagon.resetForNewCharter();
    }

    final FrontierSiegeSaveSnapshot? savedSiege = town.siege;
    if (savedSiege != null) {
      frontierSiege.restoreState(
        savedSiegeRank: savedSiege.siegeRank,
        savedSiegesDefeatedThisRun: savedSiege.siegesDefeatedThisRun,
        savedNextSiegeTimerSec: savedSiege.nextSiegeTimerSec,
        savedTownRattledRemainingSec: savedSiege.townRattledRemainingSec,
      );
    } else {
      frontierSiege.resetForNewCharter();
    }

    final BountyBoardSaveSnapshot? savedBoard = town.bountyBoard;
    if (savedBoard != null) {
      bountyBoard.restoreState(
        savedContracts: savedBoard.contracts
            .map(
              (BountyContractSaveSnapshot c) => WantedContract(
                id: c.id,
                title: c.title,
                description: c.description,
                kind: c.kind,
                targetCount: c.targetCount,
                progress: c.progress,
                rewardGold: c.rewardGold,
                rewardBossShards: c.rewardBossShards,
                rewardStarlightPolish: c.rewardStarlightPolish,
                rewardHeroStipend: c.rewardHeroStipend,
                charterStarTier: c.charterStarTier,
              ),
            )
            .toList(growable: false),
        savedCompletedCount: savedBoard.completedCount,
      );
    } else {
      bountyBoard.reset();
    }
    if (buildings.containsKey('bounty_hall')) {
      bountyBoard.ensurePopulated(charterStarRank);
    }

    final TownFestivalSaveSnapshot? savedFestival = town.festival;
    if (savedFestival != null) {
      final Map<TownFestivalKind, double> cds = <TownFestivalKind, double>{};
      savedFestival.cooldownsRemaining.forEach((String k, double v) {
        for (final TownFestivalKind kind in TownFestivalKind.values) {
          if (kind.name == k) {
            cds[kind] = v;
            break;
          }
        }
      });
      townFestivals.restoreState(
        savedActiveFestival: savedFestival.activeFestival,
        savedActiveRemainingSec: savedFestival.activeRemainingSec,
        savedActiveTotalSec: savedFestival.activeTotalSec,
        savedCooldowns: cds,
      );
    } else {
      townFestivals.reset();
    }

    _ensureCampsOutsideWalls();
    for (final MonsterCamp camp in camps) {
      if (camp.isUnlocked) {
        _spawnCampWave(camp);
      }
    }
    _syncHeroSkillBonuses();
  }

  /// Exports a pure read-only, integrity-checked [SaveSnapshot] of current
  /// simulation state without mutating the running engine.
  SaveSnapshot exportSnapshot({
    required int saveRevision,
    required DateTime savedAtUtc,
    required String deviceId,
    SavePreferencesSnapshot preferences = const SavePreferencesSnapshot(),
    bool pendingCloudSync = false,
  }) {
    // Refund any active dungeon incentive gold in the exported snapshot so
    // restarting mid-raid never loses player Treasury gold.
    int refundedIncentives = 0;
    final List<DungeonPortalSaveSnapshot> portalSnapshots =
        <DungeonPortalSaveSnapshot>[];
    for (final DungeonPortalState p in dungeonPortals) {
      double cooldownRemaining = 0.0;
      if (p.status == DungeonStatus.mustering ||
          p.status == DungeonStatus.inProgress) {
        refundedIncentives += math.max(0, p.bonusIncentiveGold);
      } else if (p.status == DungeonStatus.cooldown) {
        cooldownRemaining = math.max(0.0, p.timerSec);
      }
      portalSnapshots.add(
        DungeonPortalSaveSnapshot(
          id: p.config.id,
          clearCount: math.max(0, p.clearCount),
          cooldownRemainingSec: cooldownRemaining,
        ),
      );
    }

    final List<BuildingSaveSnapshot> buildingSnapshots = buildings.values
        .map(
          (BuildingState b) => BuildingSaveSnapshot(
            id: b.id,
            blueprintId: _resolveBlueprintIdFor(b),
            name: b.name,
            plotId: b.plotId,
            posX: b.position.x,
            posY: b.position.y,
            upgradeLevel: math.max(0, b.upgradeLevel),
            housingTier: b.housingTier,
            ownerHeroId: b.ownerHeroId,
            hasGrandmasterWing: b.hasGrandmasterWing,
            rentTimerSec: math.max(0.0, b.rentTimerSec),
            passiveIncomeTimerSec: math.max(0.0, b.passiveIncomeTimerSec),
          ),
        )
        .toList(growable: false);

    final List<HeroSaveSnapshot> heroSnapshots = heroes
        .map(
          (HeroEntity h) => HeroSaveSnapshot(
            id: h.id,
            name: h.name,
            role: h.role,
            classId: h.classId,
            careerGoalClassId: h.careerGoalClassId,
            trait: h.trait,
            level: math.max(1, h.level),
            xp: math.max(0, h.xp),
            pocketGold: math.max(0, h.pocketGold),
            potions: math.max(0, h.potions),
            equippedWeaponId: h.equippedWeapon?.id,
            equippedArmorId: h.equippedArmor?.id,
            equippedCharmId: h.equippedCharm?.id,
            partyId: h.partyId,
            learnedSkillIds: h.learnedSkills
                .map((SkillDefinition s) => s.id)
                .toList(growable: false),
            homeBuildingId: h.homeBuildingId,
            pioneerStars: h.pioneerStars.clamp(0, 5),
            lifetimeKills: math.max(0, h.lifetimeKills),
            heirloomAtkBonus: math.max(0, h.heirloomAtkBonus),
            highestWeaponAtkThisRun: math.max(0, h.highestWeaponAtkThisRun),
            currentHp: math.max(0.0, h.currentHp),
            currentMp: math.max(0.0, h.currentMp),
            recoveryNapRemaining: math.max(0.0, h.recoveryNapRemaining),
            recoveryNapTotal: math.max(0.0, h.recoveryNapTotal),
            needsHotCocoaFee: h.needsHotCocoaFee,
            wasKnockedOut: h.isKnockedOut || h.isCarriedByCart,
            rarity: h.rarity,
            heroicQuirkId: h.heroicQuirkId,
            mythicId: h.mythicId,
            weaponMasteryRank:
                h.weaponMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
            armorMasteryRank:
                h.armorMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
          ),
        )
        .toList(growable: false);

    final TavernRecruitmentSaveSnapshot tavernSnapshot =
        TavernRecruitmentSaveSnapshot(
      visitors: tavernRecruitment.visitors
          .map(
            (TavernVisitor v) => TavernVisitorSaveSnapshot(
              id: v.id,
              name: v.name,
              role: v.role,
              trait: v.trait,
              rarity: v.rarity,
              isPinned: v.isPinned,
              heroicQuirkId: v.heroicQuirkId,
              mythicId: v.mythicId,
            ),
          )
          .toList(growable: false),
      refreshTimerSec: math.max(0.0, tavernRecruitment.refreshTimerSec),
      currentRotationDurationSec: math.max(
        1.0,
        tavernRecruitment.currentRotationDurationSec,
      ),
      manualRefreshCount: math.max(0, tavernRecruitment.manualRefreshCount),
      nextVisitorSeq: math.max(1, tavernRecruitment.nextVisitorSeq),
      tavernBuzzCount: math.max(0, tavernRecruitment.tavernBuzzCount),
    );

    final List<String> sortedItems = unlockedItemIds.toList()..sort();
    final List<String> sortedSkills = researchedSkillIds.toList()..sort();

    final AccountMetaSnapshot metaSnapshot = AccountMetaSnapshot(
      frontierRank: math.max(1, accountMeta.frontierRank),
      crownSeals: math.max(0, accountMeta.crownSeals),
      lifetimeCrownSealsEarned: math.max(0, accountMeta.lifetimeCrownSealsEarned),
      lifetimeDungeonsCleared: math.max(0, accountMeta.lifetimeDungeonsCleared),
      totalAbyssalClears: math.max(0, accountMeta.totalAbyssalClears),
      skillTreeRanks: Map<String, int>.from(accountMeta.skillTree.ranks),
      preservedLandmarks: accountMeta.preservedLandmarks
          .map(
            (PreservedCharterLandmark l) => PreservedLandmarkSnapshot(
              frontierRank: l.frontierRank,
              biomeId: l.biomeId,
              townTitle: l.townTitle,
              cottagesBuilt: l.cottagesBuilt,
              townValuation: l.townValuation,
              crownSealsAwarded: l.crownSealsAwarded,
              pioneerNames: List<String>.from(l.pioneerNames),
              passiveTributePerMin: l.passiveTributePerMin,
            ),
          )
          .toList(growable: false),
      unlockedBiomeIds:
          accountMeta.unlockedBiomeBadges.toList(growable: false),
      recruitedMythicIds:
          (accountMeta.recruitedMythicIds.toList()..sort()),
      starlightPolish: math.max(0, accountMeta.starlightPolish),
      relicVaultCopies:
          Map<String, int>.from(accountMeta.relicVault.copiesByRelicId),
      activeRelicIds:
          List<String>.from(accountMeta.relicVault.activeRelicIds),
      deedCounters: Map<String, int>.from(accountMeta.royalDeeds.counters),
      claimedDeedMilestones:
          (accountMeta.royalDeeds.claimedMilestoneIds.toList()..sort()),
      unlockedCapstoneIds:
          (accountMeta.unlockedCapstoneIds.toList()..sort()),
    );

    final CurioWagonSaveSnapshot curioSnapshot = CurioWagonSaveSnapshot(
      isVisiting: curioWagon.isVisiting,
      timerSec: math.max(0.0, curioWagon.timerSec),
      manualSummonCount: math.max(0, curioWagon.manualSummonCount),
      nextOfferSeq: math.max(1, curioWagon.nextOfferSeq),
      offers: curioWagon.offers
          .map(
            (CurioOffer o) => CurioOfferSaveSnapshot(
              id: o.id,
              relicId: o.relicId,
              price: math.max(0, o.price),
              isPinned: o.isPinned,
              isPurchased: o.isPurchased,
            ),
          )
          .toList(growable: false),
    );

    final FrontierSiegeSaveSnapshot siegeSnapshot = FrontierSiegeSaveSnapshot(
      siegeRank: math.max(1, frontierSiege.siegeRank),
      siegesDefeatedThisRun: math.max(0, frontierSiege.siegesDefeatedThisRun),
      nextSiegeTimerSec: frontierSiege.phase == SiegePhase.dormant
          ? frontierSiege.timerSec
              .clamp(15.0, FrontierSiegeSystem.breachRespawnMaxSec)
          : FrontierSiegeSystem.initialGraceSec,
      townRattledRemainingSec: math.max(0.0, frontierSiege.townRattledRemainingSec),
    );

    final BountyBoardSaveSnapshot bountySnapshot = BountyBoardSaveSnapshot(
      contracts: bountyBoard.contracts
          .map(
            (WantedContract c) => BountyContractSaveSnapshot(
              id: c.id,
              title: c.title,
              description: c.description,
              kind: c.kind,
              targetCount: c.targetCount,
              progress: c.progress,
              rewardGold: c.rewardGold,
              rewardBossShards: c.rewardBossShards,
              rewardStarlightPolish: c.rewardStarlightPolish,
              rewardHeroStipend: c.rewardHeroStipend,
              charterStarTier: c.charterStarTier,
            ),
          )
          .toList(growable: false),
      completedCount: bountyBoard.completedCount,
    );

    final TownFestivalSaveSnapshot festivalSnapshot = TownFestivalSaveSnapshot(
      activeFestival: townFestivals.activeFestival,
      activeRemainingSec: townFestivals.activeRemainingSec,
      activeTotalSec: townFestivals.activeTotalSec,
      cooldownsRemaining: <String, double>{
        for (final MapEntry<TownFestivalKind, double> e
            in townFestivals.cooldownsRemaining.entries)
          e.key.name: e.value,
      },
    );

    final TownSaveSnapshot townSnapshot = TownSaveSnapshot(
      treasuryGold: math.max(0, treasuryGold) + refundedIncentives,
      bossShards: math.max(0, bossShards),
      charterStarRank: charterStarRank.clamp(1, 5),
      activeTownGridSize: activeTownGridSize,
      totalDungeonsCleared: math.max(0, totalDungeonsCleared),
      apexSovereignDefeated: apexSovereignDefeated,
      abyssalClearsThisRun: math.max(0, abyssalClearsThisRun),
      wellRestedRemainingSec: wellRestedRemainingSec.clamp(
        0.0,
        OfflineCatchUpSystem.wellRestedDurationSec,
      ),
      elapsedSeconds: math.max(0.0, elapsedSeconds),
      timeScale: timeScale.clamp(0.0, 4.0),
      unlockedItemIds: sortedItems,
      researchedSkillIds: sortedSkills,
      nextBuildingSeq: math.max(1, _nextBuildingSeq),
      nextHeroSeq: math.max(100, _nextHeroSeq),
      buildings: buildingSnapshots,
      heroes: heroSnapshots,
      dungeonPortals: portalSnapshots,
      tavern: tavernSnapshot,
      curioWagon: curioSnapshot,
      siege: siegeSnapshot,
      bountyBoard: bountySnapshot,
      festival: festivalSnapshot,
    );

    return SaveSnapshot(
      saveRevision: math.max(1, saveRevision),
      savedAtUtc: savedAtUtc.toUtc(),
      deviceId: deviceId,
      pendingCloudSync: pendingCloudSync,
      accountMeta: metaSnapshot,
      town: townSnapshot,
      preferences: preferences,
    );
  }

  String _resolveBlueprintIdFor(BuildingState building) {
    for (final BuildingConfig b in config.buildings) {
      if (b.id == building.id) {
        return b.id;
      }
    }
    String? bestMatch;
    for (final BuildingBlueprintConfig bp in config.buildableCatalog) {
      if (building.id == bp.id || building.id.startsWith('${bp.id}_')) {
        if (bestMatch == null || bp.id.length > bestMatch.length) {
          bestMatch = bp.id;
        }
      }
    }
    return bestMatch ?? building.id;
  }

  static int? _parseTrailingSeq(String id) {
    final int idx = id.lastIndexOf('_');
    if (idx < 0 || idx + 1 >= id.length) {
      return null;
    }
    return int.tryParse(id.substring(idx + 1));
  }

  /// Immutable configuration driving this simulation.
  final GameConfig config;

  /// Account-wide meta-progression state persisting across Prestiges.
  final AccountMetaState accountMeta;

  /// Prestige valuation & Pioneer Caravan evaluator.
  final PrestigeSystem prestigeSystem = const PrestigeSystem();

  final math.Random _random;

  /// Economy helper.
  late final EconomySystem economy;

  /// Combat system.
  late final CombatSystem combat;

  /// Offline catch-up helper.
  final OfflineCatchUpSystem offlineCatchUp;

  /// Rescue Cart system.
  late final RescueCartSystem rescueCartSystem;

  /// Hero AI state machine.
  late final HeroAiStateMachine heroAi;

  /// Set-Piece Dungeon raid coordinator.
  late final DungeonSystem dungeonSystem;

  /// Inn Tavern Recruitment Board managing rotating Tier-1 visitors & rarity.
  late final TavernRecruitmentSystem tavernRecruitment;

  /// Periodic Golden Wilds rare sightings rewarding Starlight Polish.
  late final GoldenWildsSystem goldenWilds;

  /// Periodic Traveling Curio Wagon parked at the Plaza selling Town Relics.
  late final CurioWagonSystem curioWagon;

  /// Escalating Town-Gate Frontier Siege boss system.
  late final FrontierSiegeSystem frontierSiege;

  /// Rotating Charter 3★–5★ Bounty Hall Wanted Contracts system.
  late final BountyBoardSystem bountyBoard;

  /// Royal Festival Pavilion timed town-wide buff system.
  late final TownFestivalSystem townFestivals;

  /// Active living Frontier Siege boss entity, if any.
  MonsterEntity? get activeSiegeBoss {
    final String? id = frontierSiege.activeBossId;
    if (id == null) {
      return null;
    }
    for (final MonsterEntity m in monsters) {
      if (m.id == id && m.isAlive) {
        return m;
      }
    }
    return null;
  }

  /// Rings the free Town Alarm Bell to rally healthy heroes out of buildings
  /// to defend against an active Frontier Siege boss.
  bool soundSiegeAlarm() {
    final MonsterEntity? boss = activeSiegeBoss;
    if (boss == null) {
      return false;
    }
    int rallied = 0;
    for (final HeroEntity h in heroes) {
      if (h.isKnockedOut ||
          h.isInDungeon ||
          h.isCarriedByCart ||
          h.recoveryNapRemaining > 0.0 ||
          h.hpRatio < 0.65) {
        continue;
      }
      if (h.isInsideBuilding) {
        final BuildingState? curBuilding = buildings[h.insideBuildingId!];
        h.insideBuildingId = null;
        h.buildingVisitRemaining = 0.0;
        if (curBuilding != null) {
          final String? plotId = curBuilding.plotId;
          final TownPlot? plot =
              plotId != null ? TownLayoutCatalog.byId(plotId) : null;
          h.position = plot != null
              ? plot.doorwayPosition(
                  config.world.townCenter.x,
                  config.world.townCenter.y,
                )
              : curBuilding.position.clone();
          h.doorTransitionRemaining = 0.28;
          curBuilding.doorGlowRemaining = 0.45;
        }
      }
      h.state = HeroState.patrolHunt;
      h.targetMonsterId = boss.id;
      h.statusText = 'Defending ${FrontierSiegeSystem.gateLabel(frontierSiege.targetGate)}!';
      rallied++;
    }
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.siegeAlarmRung,
        position: config.world.gatePositionForGrid(
          frontierSiege.targetGate,
          activeTownGridSize,
        ),
        value: rallied,
        text: rallied > 0
            ? 'Alarm Bell! $rallied hero${rallied == 1 ? '' : 'es'} rallying!'
            : 'Alarm Bell rung!',
        entityId: boss.id,
      ),
    );
    return true;
  }

  /// Aggregated bonuses from all currently equipped active Town Relics.
  TownRelicBonuses get activeRelicBonuses =>
      accountMeta.relicVault.computeActiveBonuses();

  /// Hard-capped permanent bonuses from completed Royal Deeds (GDD §8.7).
  RoyalDeedBonuses get activeDeedBonuses =>
      accountMeta.royalDeeds.computeBonuses();

  /// Maximum active Relic Pedestal slots (`2` base + `3` Skill Tree = `5`).
  int get relicPedestalCapacity => skillBonuses.relicPedestalCapacity;

  /// Account-persistent Starlight Polish currency (`>= 0`).
  int get starlightPolish => accountMeta.starlightPolish;

  /// Currently active living Golden Wilds sighting monster, if any.
  MonsterEntity? get activeGoldenSighting {
    final String? id = goldenWilds.activeMonsterId;
    if (id == null) {
      return null;
    }
    for (final MonsterEntity m in monsters) {
      if (m.id == id && m.isAlive) {
        return m;
      }
    }
    return null;
  }

  /// Player's Town Treasury gold (`>= 0`).
  int treasuryGold;

  /// Player's Boss Shards earned from Set-Piece Dungeons & rare Perimeter Elites.
  int bossShards = 0;

  /// Cumulative number of victorious Set-Piece Dungeon expeditions.
  int totalDungeonsCleared = 0;

  /// Whether the 5-Star Regional Apex Sovereign has been vanquished this run.
  bool apexSovereignDefeated = false;

  /// Abyssal Sanctum Warden clears completed during this Charter run.
  int abyssalClearsThisRun = 0;

  /// Incremented on every Prestige reset so Flame components cleanly re-sync.
  int worldGeneration = 0;

  /// Current Town Charter star rank (`1..5`).
  int charterStarRank = 1;

  /// Active square town enclosure grid size (`8`, `12`, `16`, `20`, or `24`).
  int activeTownGridSize;

  /// Incremented whenever the town wall or building layout changes so renderers
  /// re-bake static terrain/wall pictures cleanly.
  int layoutVersion = 0;

  /// Remaining duration in seconds of the `+25%` XP/Gold `Well-Rested` aura.
  double wellRestedRemainingSec = 0.0;

  /// Latest offline catch-up summary awaiting UI acknowledgment, if any.
  OfflineCatchUpReport? lastOfflineReport;

  /// Current simulation speed multiplier (`0.0` paused, `1.0`, or `2.0`).
  double timeScale = 1.0;

  /// Elapsed simulated seconds.
  double elapsedSeconds = 0.0;

  /// Pre-placed and player-constructed town buildings keyed by building ID.
  final Map<String, BuildingState> buildings = <String, BuildingState>{};

  /// Active hero roster.
  final List<HeroEntity> heroes = <HeroEntity>[];

  /// Active Perimeter Wilds monster camps.
  final List<MonsterCamp> camps = <MonsterCamp>[];

  /// Active monsters currently alive on the field.
  final List<MonsterEntity> monsters = <MonsterEntity>[];

  /// Set-Piece Dungeon Portals situated across the Perimeter Wilds.
  final List<DungeonPortalState> dungeonPortals = <DungeonPortalState>[];

  /// Invulnerable Inn Rescue Cart state.
  late final RescueCartEntity rescueCart;

  /// Shop item IDs manually unlocked by the player with Treasury gold.
  final Set<String> unlockedItemIds = <String>{};

  /// Skill IDs researched by the player at Guild Halls.
  final Set<String> researchedSkillIds = <String>{};

  final List<SimulationEvent> _pendingEvents = <SimulationEvent>[];
  final List<HeroEntity> _sepHeroes = <HeroEntity>[];
  final List<MonsterEntity> _sepMonsters = <MonsterEntity>[];
  final List<double> _sepOffsetX = <double>[];
  final List<double> _sepOffsetY = <double>[];
  int _nextMonsterSeq = 1;
  int _nextBuildingSeq = 1;
  int _nextHeroSeq = 100;
  double _landmarkTributeTimerSec = 10.0;
  double _caravanTariffTimerSec = 90.0;

  /// Active infinite Frontier Prestige rank (`1, 2, 3...`).
  int get frontierRank => accountMeta.frontierRank;

  /// Active rotating visual biome theme for this Frontier.
  BiomeTheme get currentBiome => accountMeta.currentBiome;

  /// Spendable Crown Seals meta-currency.
  int get crownSeals => accountMeta.crownSeals;

  /// Account-wide Radial Royal Guild Skill Tree state.
  RoyalSkillTreeState get skillTree => accountMeta.skillTree;

  /// Computed gameplay modifiers from all invested Skill Tree nodes.
  SkillTreeBonuses get skillBonuses => accountMeta.skillTree.computeBonuses();

  /// Current Pioneer Caravan capacity (`2..5`).
  int get pioneerCaravanCapacity => skillBonuses.caravanSlotCapacity;

  /// Number of migrated Pioneer heroes currently residing in town.
  int get pioneerCount =>
      heroes.where((HeroEntity h) => h.isPioneer).length;

  /// Deterministic Town Valuation for Crown Seals prestige scaling.
  int get townValuation => prestigeSystem.computeTownValuation(
        treasuryGold: treasuryGold,
        buildings: buildings,
        heroes: heroes,
        catalog: config.buildableCatalog,
      );

  /// Evaluates Crown Seal payouts and readiness for Founding a New Charter.
  PrestigePreview evaluatePrestige() => prestigeSystem.evaluatePrestige(
        meta: accountMeta,
        charterStarRank: charterStarRank,
        apexSovereignDefeated: apexSovereignDefeated,
        builtCottages: builtHousingCount,
        townValuation: townValuation,
        abyssalClearsThisRun: abyssalClearsThisRun,
      );

  /// Whether the town has reached 5-Star Charter and defeated the Apex Sovereign.
  bool get canFoundNewCharter => evaluatePrestige().canFoundNewCharter;

  /// Current Town Charter tier definition.
  CharterTierConfig get currentCharter {
    for (final CharterTierConfig tier in config.charterTiers) {
      if (tier.starRank == charterStarRank) {
        return tier;
      }
    }
    return config.charterTiers.first;
  }

  /// Next Town Charter tier definition, or `null` at 5-Star Royal Charter.
  CharterTierConfig? get nextCharter {
    for (final CharterTierConfig tier in config.charterTiers) {
      if (tier.starRank == charterStarRank + 1) {
        return tier;
      }
    }
    return null;
  }

  /// Whether the active Well-Rested return bonus (`+25%` XP/Gold) is active.
  bool get isWellRested => wellRestedRemainingSec > 0.0;

  /// Number of built Hero Cottages and Two-Story Manors currently in town.
  int get builtHousingCount => buildings.values
      .where(
        (BuildingState b) =>
            b.kind == BuildingKind.residentialLot &&
            b.housingTier != HousingTier.emptyLot,
      )
      .length;

  /// Combined passive Treasury gold per minute across all town buildings.
  int get totalPassiveGoldPerMin {
    double sum = 0.0;
    for (final BuildingState b in buildings.values) {
      sum += b.effectivePassiveGoldPerMin;
    }
    return sum.round();
  }

  /// Advances the simulation using [rawDt] scaled by [timeScale].
  /// Sub-steps large frames so movement & combat stay deterministic.
  void stepWithTimeScale(double rawDt) {
    if (timeScale <= 0.0 || rawDt <= 0.0) {
      return;
    }
    double remaining = (rawDt * timeScale).clamp(0.0, 0.25);
    const double maxStep = 0.05;
    while (remaining > 1e-6) {
      final double step = math.min(maxStep, remaining);
      tick(step);
      remaining -= step;
    }
  }

  /// Advances the simulation deterministically by exactly [dt] seconds.
  void tick(double dt) {
    if (dt <= 0.0) {
      return;
    }
    elapsedSeconds += dt;
    if (wellRestedRemainingSec > 0.0) {
      wellRestedRemainingSec = math.max(0.0, wellRestedRemainingSec - dt);
    }

    // 0b. Advance active Town Festivals and sync Enchanter, Festival & Party bonuses.
    townFestivals.tick(dt);
    final double enchanterPotency =
        buildings['enchanters_workshop']?.totalBonus ?? 0.0;
    final double feastHpBonus = townFestivals.maxHpBonus;
    final double valorAtkBonus = townFestivals.atkBonus;
    final double valorSpeedBonus = townFestivals.speedBonus;
    for (final HeroEntity h in heroes) {
      h.charmPotencyBonus = enchanterPotency;
      h.festivalMaxHpBonus = feastHpBonus;
      h.festivalAtkBonus = valorAtkBonus;
      h.festivalSpeedBonus = valorSpeedBonus;
      h.partySynergyDefBonus = _hasNearbySquadmate(h)
          ? AdventuringPartyCatalog.partySynergyDefBonus
          : 0.0;
    }

    // 1. Advance all heroes' daily FSMs and combat actions.
    final SkillTreeBonuses baseBonuses = skillBonuses;
    final TownRelicBonuses rBonuses = activeRelicBonuses;
    final RoyalDeedBonuses dBonuses = activeDeedBonuses;
    final SkillTreeBonuses bonuses = SkillTreeBonuses(
      physicalAtkBonus: baseBonuses.physicalAtkBonus,
      hpDefBonus: baseBonuses.hpDefBonus,
      speedBonus: baseBonuses.speedBonus,
      martialSkillPotencyBonus: baseBonuses.martialSkillPotencyBonus,
      magicHealBonus: baseBonuses.magicHealBonus,
      cooldownReduction: baseBonuses.cooldownReduction,
      potionRecoveryBonus: baseBonuses.potionRecoveryBonus +
          rBonuses.recoverySpeedBonus +
          dBonuses.recoverySpeedBonus,
      mysticSkillPotencyBonus: baseBonuses.mysticSkillPotencyBonus,
      seedCapitalGold: baseBonuses.seedCapitalGold,
      salesTaxBonus: baseBonuses.salesTaxBonus +
          rBonuses.salesTaxBonus +
          dBonuses.salesTaxBonus,
      globalXpBonus: baseBonuses.globalXpBonus +
          rBonuses.xpBonus +
          dBonuses.globalXpBonus,
      microUpgradeCostDiscount: baseBonuses.microUpgradeCostDiscount,
      lootGoldBonus: baseBonuses.lootGoldBonus +
          rBonuses.goldDropBonus +
          dBonuses.goldDropBonus,
      caravanSlotCapacity: baseBonuses.caravanSlotCapacity,
      relicPedestalCapacity: baseBonuses.relicPedestalCapacity,
      veteranMentorshipPerPioneer: baseBonuses.veteranMentorshipPerPioneer,
      heirloomEnchantUnlocked: baseBonuses.heirloomEnchantUnlocked,
    );
    for (final HeroEntity hero in heroes) {
      final int eventStart = _pendingEvents.length;
      heroAi.tickHero(
        hero: hero,
        buildings: buildings,
        monsters: monsters,
        camps: camps,
        unlockedItemIds: unlockedItemIds,
        researchedSkillIds: researchedSkillIds,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) {
          final int next = math.max(0, val);
          final int delta = next - treasuryGold;
          treasuryGold = next;
          if (delta > 0) {
            _incrementDeed('deed_tax_gold', delta);
            _recordContractSalesTax(delta);
          }
        },
        events: _pendingEvents,
        onMonsterDefeated: _handleMonsterDefeated,
        activeTownGridSize: activeTownGridSize,
        charterStarRank: charterStarRank,
        allHeroes: heroes,
        dungeonPortals: dungeonPortals,
        skillBonuses: bonuses,
        extraSalesTaxBonus: townFestivals.salesTaxBonus,
        bagThresholdMultiplier: townFestivals.bagThresholdMultiplier,
        onHeroKnockedOut: _handleHeroKnockedOut,
      );
      for (int i = eventStart; i < _pendingEvents.length; i++) {
        final SimulationEvent ev = _pendingEvents[i];
        if (ev.type == SimulationEventType.townPurchase ||
            ev.type == SimulationEventType.pastryConsumed) {
          _incrementDeed('deed_items_sold', 1);
        } else if (ev.type == SimulationEventType.houseBuilt ||
            ev.type == SimulationEventType.houseUpgraded) {
          _incrementDeed('deed_cottages_built', 1);
        } else if (ev.type == SimulationEventType.heroPromoted &&
            hero.classTier >= 3) {
          if (accountMeta.unlockedCapstoneIds.add(hero.classId.name)) {
            _setMaxDeed(
              'deed_capstones_unlocked',
              accountMeta.unlockedCapstoneIds.length,
            );
          }
        }
      }
    }

    // 1b. Advance Set-Piece Dungeon musters & multi-room combat.
    if (dungeonPortals.isNotEmpty) {
      final double trainingYardXp =
          buildings['guild_training_yard']?.totalBonus ?? 0.0;
      dungeonSystem.tick(
        portals: dungeonPortals,
        heroes: heroes,
        buildings: buildings,
        charterStarRank: charterStarRank,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        onShardsEarned: (int gained) => bossShards += math.max(0, gained),
        onDungeonCleared: () {
          totalDungeonsCleared += 1;
          accountMeta.lifetimeDungeonsCleared += 1;
          _setMaxDeed(
            'deed_dungeons_cleared',
            accountMeta.lifetimeDungeonsCleared,
          );
          _recordContractDungeonCleared();
        },
        onDungeonMonsterDefeated: _recordMonsterKillDeeds,
        onHeroKnockedOut: _handleHeroKnockedOut,
        events: _pendingEvents,
        unlockedItemIds: unlockedItemIds,
        isWellRested: isWellRested,
        apexSovereignDefeated: apexSovereignDefeated,
        enemyStatMultiplier: accountMeta.enemyStatMultiplier,
        enemyRewardMultiplier: accountMeta.enemyRewardMultiplier,
        monsterNameResolver: currentBiome.skinNameFor,
        skillBonuses: bonuses,
        globalXpMultiplier:
            1.0 + bonuses.globalXpBonus + trainingYardXp + townFestivals.xpBonus,
        onCrownSealsEarned: (int gainedSeals) {
          accountMeta.crownSeals += math.max(0, gainedSeals);
          accountMeta.lifetimeCrownSealsEarned += math.max(0, gainedSeals);
        },
        onSpecialDungeonCleared: (DungeonConfig clearedConfig) {
          if (clearedConfig.tier == DungeonTier.apexSovereign) {
            apexSovereignDefeated = true;
            for (final DungeonPortalState portal in dungeonPortals) {
              if (!portal.isUnlocked &&
                  portal.config.requiredCharterStar <= charterStarRank &&
                  portal.config.requiresApexDefeated) {
                portal.isUnlocked = true;
              }
            }
          } else if (clearedConfig.tier == DungeonTier.abyssalEndgame) {
            abyssalClearsThisRun += 1;
            accountMeta.totalAbyssalClears += 1;
          }
          _handleDungeonRelicDrop(clearedConfig);
        },
      );
    }

    // 2. Advance monsters and handle any hero knockouts.
    combat.tickMonsters(
      monsters: monsters,
      heroes: heroes,
      dt: dt,
      events: _pendingEvents,
      onHeroKnockedOut: _handleHeroKnockedOut,
      world: config.world,
      activeTownGridSize: activeTownGridSize,
    );

    // 3. Remove slain monsters, tick unlocked camp respawns & Golden Wilds.
    monsters.removeWhere((MonsterEntity m) => !m.isAlive);
    _tickMonsterCamps(dt);
    goldenWilds.tick(
      dt: dt,
      charterStarRank: charterStarRank,
      enemyStatMultiplier: accountMeta.enemyStatMultiplier,
      enemyRewardMultiplier: accountMeta.enemyRewardMultiplier,
      world: config.world,
      activeTownGridSize: activeTownGridSize,
      monsters: monsters,
      heroes: heroes,
      events: _pendingEvents,
    );
    final bool wasSiegeActive = frontierSiege.phase == SiegePhase.active;
    frontierSiege.tick(
      dt: dt,
      enemyStatMultiplier: accountMeta.enemyStatMultiplier,
      enemyRewardMultiplier: accountMeta.enemyRewardMultiplier,
      world: config.world,
      activeTownGridSize: activeTownGridSize,
      monsters: monsters,
      heroes: heroes,
      getTreasury: () => treasuryGold,
      setTreasury: (int val) => treasuryGold = math.max(0, val),
      events: _pendingEvents,
      gateWatchtower: buildings['gate_watchtower'],
      charterStarRank: charterStarRank,
      onSiegeTargetDefeated: (MonsterEntity defeated) {
        if (defeated.isSiegeBoss) {
          _awardSiegeVictory(defeated);
        }
      },
    );
    if (!wasSiegeActive && frontierSiege.phase == SiegePhase.active) {
      soundSiegeAlarm();
    }

    // 4. Advance the invulnerable Inn Rescue Cart.
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    if (inn != null) {
      rescueCartSystem.tick(
        cart: rescueCart,
        heroes: heroes,
        innBuilding: inn,
        buildings: buildings,
        dt: dt,
        getTreasury: () => treasuryGold,
        setTreasury: (int val) => treasuryGold = math.max(0, val),
        events: _pendingEvents,
        skillTreeRecoveryBonus: bonuses.potionRecoveryBonus,
        world: config.world,
        activeTownGridSize: activeTownGridSize,
      );
    }

    // 5. Collect building passive gold income & recruit heroes up to pop cap.
    for (final BuildingState b in buildings.values) {
      if (b.doorGlowRemaining > 0.0) {
        b.doorGlowRemaining = math.max(0.0, b.doorGlowRemaining - dt);
      }
    }
    _tickBuildingPassiveIncome(dt);
    tavernRecruitment.tick(
      dt: dt,
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: config.classes,
      existingHeroNames: heroes.map((HeroEntity h) => h.name),
      excludedMythicIds: activeMythicIds,
      luckBonus: dBonuses.tavernLuckBonus,
    );
    curioWagon.tick(
      dt: dt,
      charterStarRank: charterStarRank,
      plazaPos: config.world.townCenter,
      events: _pendingEvents,
      ownedCopiesOf: accountMeta.relicVault.copiesOf,
    );

    // 6. Prevent outdoor heroes and monsters from stacking on top of each other.
    _resolveEntitySeparation(dt);
  }

  /// Sets simulation speed (`0.0`, `1.0`, or `2.0`).
  void setTimeScale(double scale) {
    timeScale = scale.clamp(0.0, 4.0);
  }

  /// Evaluates all prerequisites for promoting to the next Town Charter rank.
  CharterProgressStatus? evaluateNextCharter() {
    final CharterTierConfig? next = nextCharter;
    if (next == null) {
      return null;
    }
    final int qualifying = heroes
        .where((HeroEntity h) => h.level >= next.requiredHeroLevel)
        .length;
    final int cottages = builtHousingCount;
    return CharterProgressStatus(
      nextTier: next,
      goldReady: treasuryGold >= next.goldCost,
      shardsReady: bossShards >= next.bossShardCost,
      heroesReady: qualifying >= next.requiredHeroCount,
      cottagesReady: cottages >= next.requiredCottages,
      qualifyingHeroCount: qualifying,
      builtCottageCount: cottages,
    );
  }

  /// Returns `true` when every cost and milestone prerequisite for the next
  /// Town Charter promotion is satisfied.
  bool canPromoteCharter() {
    return evaluateNextCharter()?.canPromote ?? false;
  }

  /// Manually promotes the Town Charter to the next star rank, expanding town
  /// walls, unlocking Perimeter Wilds rings, and updating camp clearances.
  bool promoteCharter() {
    final CharterProgressStatus? status = evaluateNextCharter();
    if (status == null || !status.canPromote) {
      return false;
    }
    final CharterTierConfig next = status.nextTier;
    treasuryGold -= next.goldCost;
    bossShards -= next.bossShardCost;
    charterStarRank = next.starRank;
    activeTownGridSize = next.gridSize;
    layoutVersion += 1;

    _ensureCampsOutsideWalls();
    for (final MonsterCamp camp in camps) {
      if (!camp.isUnlocked && camp.requiredCharterStar <= charterStarRank) {
        camp.isUnlocked = true;
        _spawnCampWave(camp);
      }
    }
    for (final DungeonPortalState portal in dungeonPortals) {
      if (!portal.isUnlocked &&
          portal.config.requiredCharterStar <= charterStarRank &&
          (!portal.config.requiresApexDefeated || apexSovereignDefeated)) {
        portal.isUnlocked = true;
      }
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.charterPromoted,
        position: config.world.townCenter.clone(),
        value: charterStarRank,
        text: '$charterStarRank★ ${next.title}!',
      ),
    );
    return true;
  }

  void _bindStarterPlot(BuildingState state) {
    final TownPlot? starterPlot = TownLayoutCatalog.starterPlotFor(state.id);
    if (starterPlot == null) {
      return;
    }
    final Vector2 pos = starterPlot.worldPosition(
      config.world.townCenter.x,
      config.world.townCenter.y,
    );
    state.plotId = starterPlot.id;
    state.position.x = pos.x;
    state.position.y = pos.y;
    state.padWidth = starterPlot.padWidth;
    state.padHeight = starterPlot.padHeight;
  }

  /// Returns all curated building plots unlocked at the current Charter rank.
  List<TownPlot> unlockedPlots() => TownLayoutCatalog.unlockedPlots(
        charterStarRank: charterStarRank,
        gridSize: activeTownGridSize,
        tileSize: config.world.tileSize,
      );

  /// Returns whether [plotId] currently hosts a building.
  bool isPlotOccupied(String plotId, {String? ignoreBuildingId}) {
    for (final BuildingState existing in buildings.values) {
      if (existing.id == ignoreBuildingId) {
        continue;
      }
      if (existing.plotId == plotId) {
        return true;
      }
    }
    return false;
  }

  /// Returns all unlocked unoccupied plots that fit [blueprintId].
  List<TownPlot> availablePlotsForBlueprint(String blueprintId) {
    final BuildingBlueprintConfig? bp = _blueprintById(blueprintId);
    if (bp == null) {
      return const <TownPlot>[];
    }
    return unlockedPlots()
        .where(
          (TownPlot p) =>
              p.acceptsBuildingSize(
                bp.footprintWidthTiles,
                bp.footprintHeightTiles,
                kind: bp.kind,
              ) &&
              !isPlotOccupied(p.id),
        )
        .toList(growable: false);
  }

  /// Returns all unlocked unoccupied plots eligible for moving [buildingId].
  List<TownPlot> availablePlotsForBuildingMove(String buildingId) {
    final BuildingState? b = buildings[buildingId];
    if (b == null) {
      return const <TownPlot>[];
    }
    return unlockedPlots()
        .where(
          (TownPlot p) =>
              p.acceptsBuildingSize(
                b.footprintWidthTiles,
                b.footprintHeightTiles,
                kind: b.kind,
              ) &&
              !isPlotOccupied(p.id, ignoreBuildingId: buildingId),
        )
        .toList(growable: false);
  }

  /// Finds an open curated plot matching [blueprintId] or [movingBuildingId]
  /// containing [worldPoint], if any.
  TownPlot? findOpenPlotAtWorldPoint(
    Vector2 worldPoint, {
    String? blueprintId,
    String? movingBuildingId,
  }) {
    final List<TownPlot> candidates;
    if (blueprintId != null) {
      candidates = availablePlotsForBlueprint(blueprintId);
    } else if (movingBuildingId != null) {
      candidates = availablePlotsForBuildingMove(movingBuildingId);
    } else {
      return null;
    }
    final Vector2 c = config.world.townCenter;
    for (final TownPlot p in candidates) {
      if (p.containsWorldPoint(c.x, c.y, worldPoint, padding: 14.0)) {
        return p;
      }
    }
    return null;
  }

  /// Returns the front doorway stoop world position for [building].
  Vector2 doorwayForBuilding(BuildingState building) {
    final String? pid = building.plotId;
    if (pid != null) {
      final TownPlot? plot = TownLayoutCatalog.byId(pid);
      if (plot != null) {
        return plot.doorwayPosition(
          config.world.townCenter.x,
          config.world.townCenter.y,
        );
      }
    }
    final double halfH = building.padHeight > 0.0
        ? building.padHeight / 2.0
        : (building.footprintHeightTiles * config.world.tileSize) / 2.0;
    return Vector2(building.position.x, building.position.y + halfH + 8.0);
  }

  BuildingBlueprintConfig? _blueprintById(String blueprintId) {
    for (final BuildingBlueprintConfig candidate in config.buildableCatalog) {
      if (candidate.id == blueprintId) {
        return candidate;
      }
    }
    return null;
  }

  /// Converts a building's center coordinate into top-left grid coordinates
  /// `(gridX, gridY)` relative to the current active town bounds.
  (int, int) gridOriginFor(BuildingState building) {
    final String? pid = building.plotId;
    if (pid != null) {
      final TownPlot? plot = TownLayoutCatalog.byId(pid);
      if (plot != null) {
        return plot.gridOrigin(
          townCenterX: config.world.townCenter.x,
          townCenterY: config.world.townCenter.y,
          gridSize: activeTownGridSize,
          tileSize: config.world.tileSize,
        );
      }
    }
    final WorldConfig w = config.world;
    final double minX = w.minXForGrid(activeTownGridSize);
    final double minY = w.minYForGrid(activeTownGridSize);
    final double left =
        building.position.x - (building.footprintWidthTiles * w.tileSize) / 2.0;
    final double top =
        building.position.y - (building.footprintHeightTiles * w.tileSize) / 2.0;
    return (
      ((left - minX) / w.tileSize).round(),
      ((top - minY) / w.tileSize).round(),
    );
  }

  TownPlot? _findMatchingPlotForTile({
    required int gridX,
    required int gridY,
    required int widthTiles,
    required int heightTiles,
    BuildingKind? kind,
    String? ignoreBuildingId,
  }) {
    if (gridX < 0 ||
        gridY < 0 ||
        gridX + widthTiles > activeTownGridSize ||
        gridY + heightTiles > activeTownGridSize) {
      return null;
    }
    final WorldConfig w = config.world;
    final double minX = w.minXForGrid(activeTownGridSize);
    final double minY = w.minYForGrid(activeTownGridSize);
    final Vector2 tileCenter = Vector2(
      minX + (gridX + widthTiles / 2.0) * w.tileSize,
      minY + (gridY + heightTiles / 2.0) * w.tileSize,
    );

    TownPlot? exactMatch;
    TownPlot? rectMatch;
    for (final TownPlot plot in unlockedPlots()) {
      if (!plot.acceptsBuildingSize(widthTiles, heightTiles, kind: kind)) {
        continue;
      }
      if (isPlotOccupied(plot.id, ignoreBuildingId: ignoreBuildingId)) {
        continue;
      }
      final (int, int) origin = plot.gridOrigin(
        townCenterX: w.townCenter.x,
        townCenterY: w.townCenter.y,
        gridSize: activeTownGridSize,
        tileSize: w.tileSize,
      );
      if (origin.$1 == gridX && origin.$2 == gridY) {
        exactMatch = plot;
        break;
      }
      if (rectMatch == null &&
          plot.containsWorldPoint(
            w.townCenter.x,
            w.townCenter.y,
            tileCenter,
            padding: 16.0,
          )) {
        rectMatch = plot;
      }
    }
    return exactMatch ?? rectMatch;
  }

  /// Checks whether a [widthTiles] x [heightTiles] building fits on an open
  /// curated plot inside the active town enclosure at `(gridX, gridY)`.
  bool canPlaceFootprint({
    required int gridX,
    required int gridY,
    required int widthTiles,
    required int heightTiles,
    String? ignoreBuildingId,
  }) {
    return _findMatchingPlotForTile(
          gridX: gridX,
          gridY: gridY,
          widthTiles: widthTiles,
          heightTiles: heightTiles,
          ignoreBuildingId: ignoreBuildingId,
        ) !=
        null;
  }

  /// Finds the grid origin `(gridX, gridY)` of the first unlocked unoccupied
  /// curated plot able to fit a [widthTiles] x [heightTiles] building.
  (int, int)? findFirstOpenTile(int widthTiles, int heightTiles) {
    final WorldConfig w = config.world;
    for (final TownPlot plot in unlockedPlots()) {
      if (!plot.acceptsBuildingSize(widthTiles, heightTiles)) {
        continue;
      }
      if (isPlotOccupied(plot.id)) {
        continue;
      }
      return plot.gridOrigin(
        townCenterX: w.townCenter.x,
        townCenterY: w.townCenter.y,
        gridSize: activeTownGridSize,
        tileSize: w.tileSize,
      );
    }
    return null;
  }

  /// Effective maximum allowed count for [bp] at the current Charter rank.
  int maxCountForBlueprint(BuildingBlueprintConfig bp) =>
      bp.maxCountForCharter(charterStarRank);

  /// Constructs a building from `config.buildableCatalog` on curated [plotId].
  /// Returns the created [BuildingState] or `null` if blocked/unaffordable.
  BuildingState? constructBuildingOnPlot(String blueprintId, String plotId) {
    final BuildingBlueprintConfig? bp = _blueprintById(blueprintId);
    if (bp == null ||
        charterStarRank < bp.requiredCharterStar ||
        !isBlueprintUnlockedBySkillTree(bp)) {
      return null;
    }
    if (treasuryGold < bp.buildCost) {
      return null;
    }

    final int maxAllowed = maxCountForBlueprint(bp);
    final int existingCount = buildings.values
        .where(
          (BuildingState b) =>
              b.id == bp.id || b.id.startsWith('${bp.id}_'),
        )
        .length;
    if (!bp.isRepeatable && existingCount >= maxAllowed) {
      return null;
    }
    if (existingCount >= maxAllowed) {
      return null;
    }

    final TownPlot? plot = TownLayoutCatalog.byId(plotId);
    if (plot == null ||
        plot.requiredCharterStar > charterStarRank ||
        !plot.fitsInsideGrid(activeTownGridSize, tileSize: config.world.tileSize) ||
        !plot.acceptsBuildingSize(
          bp.footprintWidthTiles,
          bp.footprintHeightTiles,
          kind: bp.kind,
        ) ||
        isPlotOccupied(plot.id)) {
      return null;
    }

    final Vector2 center = plot.worldPosition(
      config.world.townCenter.x,
      config.world.townCenter.y,
    );
    final String instanceId =
        bp.isRepeatable ? '${bp.id}_${_nextBuildingSeq++}' : bp.id;
    final BuildingState created = bp.toState(
      instanceId: instanceId,
      position: center,
    )
      ..plotId = plot.id
      ..padWidth = plot.padWidth
      ..padHeight = plot.padHeight;

    treasuryGold -= bp.buildCost;
    buildings[created.id] = created;
    if (created.id == 'bounty_hall') {
      bountyBoard.ensurePopulated(charterStarRank);
    }
    layoutVersion += 1;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingConstructed,
        position: center.clone(),
        value: bp.buildCost,
        text: created.name,
        entityId: created.id,
      ),
    );
    return created;
  }

  /// Constructs a building from `config.buildableCatalog` at grid `(gridX, gridY)`
  /// by matching an unlocked unoccupied curated plot.
  BuildingState? constructBuilding(
    String blueprintId,
    int gridX,
    int gridY,
  ) {
    final BuildingBlueprintConfig? bp = _blueprintById(blueprintId);
    if (bp == null) {
      return null;
    }
    final TownPlot? plot = _findMatchingPlotForTile(
      gridX: gridX,
      gridY: gridY,
      widthTiles: bp.footprintWidthTiles,
      heightTiles: bp.footprintHeightTiles,
      kind: bp.kind,
    );
    if (plot == null) {
      return null;
    }
    return constructBuildingOnPlot(blueprintId, plot.id);
  }

  /// Relocates [buildingId] to curated [plotId] during Layout Rearrange Mode
  /// (`2-Star+` Settled Village charter unlock). Returns `true` on success.
  bool moveBuildingToPlot(String buildingId, String plotId) {
    if (charterStarRank < 2) {
      return false;
    }
    final BuildingState? b = buildings[buildingId];
    if (b == null) {
      return false;
    }
    final TownPlot? plot = TownLayoutCatalog.byId(plotId);
    if (plot == null ||
        plot.requiredCharterStar > charterStarRank ||
        !plot.fitsInsideGrid(activeTownGridSize, tileSize: config.world.tileSize) ||
        !plot.acceptsBuildingSize(
          b.footprintWidthTiles,
          b.footprintHeightTiles,
          kind: b.kind,
        ) ||
        isPlotOccupied(plot.id, ignoreBuildingId: buildingId)) {
      return false;
    }
    final Vector2 center = plot.worldPosition(
      config.world.townCenter.x,
      config.world.townCenter.y,
    );
    b.plotId = plot.id;
    b.padWidth = plot.padWidth;
    b.padHeight = plot.padHeight;
    b.position.x = center.x;
    b.position.y = center.y;
    layoutVersion += 1;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingMoved,
        position: b.position.clone(),
        text: b.name,
        entityId: b.id,
      ),
    );
    return true;
  }

  /// Relocates [buildingId] to grid `(gridX, gridY)` during Layout Rearrange Mode
  /// (`2-Star+` Settled Village charter unlock) via curated plots.
  bool moveBuilding(String buildingId, int gridX, int gridY) {
    if (charterStarRank < 2) {
      return false;
    }
    final BuildingState? b = buildings[buildingId];
    if (b == null) {
      return false;
    }
    final TownPlot? plot = _findMatchingPlotForTile(
      gridX: gridX,
      gridY: gridY,
      widthTiles: b.footprintWidthTiles,
      heightTiles: b.footprintHeightTiles,
      kind: b.kind,
      ignoreBuildingId: buildingId,
    );
    if (plot == null) {
      return false;
    }
    return moveBuildingToPlot(buildingId, plot.id);
  }

  /// Upgrades an occupied Cottage to a `Two-Story Manor` (4-Star, Lv.15+ owner).
  bool upgradeCottageToManor(String buildingId) {
    final BuildingState? lot = buildings[buildingId];
    if (lot == null || lot.ownerHeroId == null) {
      return false;
    }
    HeroEntity? owner;
    for (final HeroEntity h in heroes) {
      if (h.id == lot.ownerHeroId) {
        owner = h;
        break;
      }
    }
    if (owner == null) {
      return false;
    }
    final bool ok = economy.upgradeCottageToManor(
      hero: owner,
      lot: lot,
      charterStarRank: charterStarRank,
      smithy: buildings['weapon_smithy'],
      getTreasury: () => treasuryGold,
      setTreasury: (int val) => treasuryGold = math.max(0, val),
    );
    if (ok) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.houseUpgraded,
          position: lot.position.clone(),
          value: EconomySystem.manorUpgradeCost,
          text: lot.name,
          entityId: lot.id,
        ),
      );
    }
    return ok;
  }

  /// Applies [elapsed] offline absence rewards (8-hour overnight tribute cap
  /// and 10-minute `Well-Rested` `+25%` XP/Gold bonus when absent >= 30 min).
  OfflineCatchUpReport applyOfflineAbsence(Duration elapsed) {
    final OfflineCatchUpReport report = offlineCatchUp.calculateAndApply(
      elapsed: elapsed,
      buildings: buildings,
      heroes: heroes,
    );
    treasuryGold += report.housingTributeGold;
    if (report.wellRestedActivated) {
      wellRestedRemainingSec = math.max(
        wellRestedRemainingSec,
        report.wellRestedDurationSec,
      );
    }
    if (report.housingTributeGold > 0 || report.wellRestedActivated) {
      lastOfflineReport = report;
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.offlineCatchUp,
          position: config.world.townCenter.clone(),
          value: report.housingTributeGold,
          text: report.wellRestedActivated
              ? 'Well-Rested! +${report.housingTributeGold}g'
              : '+${report.housingTributeGold}g Tribute',
        ),
      );
    }
    return report;
  }

  /// Clears the stored offline catch-up banner report.
  void clearOfflineReport() {
    lastOfflineReport = null;
  }

  /// Whether [bp]'s optional Royal Guild Skill Tree prerequisite is unlocked.
  bool isBlueprintUnlockedBySkillTree(BuildingBlueprintConfig bp) {
    final String? nodeId = bp.requiredSkillNodeId;
    if (nodeId == null) {
      return true;
    }
    return skillTree.hasUnlockedNode(nodeId);
  }

  /// Whether [buildingId]'s optional Grandmaster Wing Skill Tree prerequisite
  /// is unlocked.
  bool isGrandmasterWingUnlockedBySkillTree(String buildingId) {
    for (final BuildingBlueprintConfig bp in config.buildableCatalog) {
      if (bp.id == buildingId) {
        final String? nodeId = bp.requiredWingSkillNodeId;
        return nodeId == null || skillTree.hasUnlockedNode(nodeId);
      }
    }
    return true;
  }

  /// Upper cap on bulk building micro-upgrades purchased in a single action.
  static const int maxBulkUpgradeLevels = 100;

  /// Quotes the cost and resulting stats of upgrading [buildingId] by
  /// [exactLevels], or as many affordable levels as possible when `null` (`Max`).
  BuildingBulkUpgradeQuote quoteBuildingUpgrade(
    String buildingId, {
    required int? exactLevels,
  }) {
    final BuildingState? building = buildings[buildingId];
    if (building == null) {
      return const BuildingBulkUpgradeQuote(
        levels: 0,
        totalCost: 0,
        nextBonusPercent: 0.0,
        nextPassiveGoldPerMin: 0,
        canAfford: false,
      );
    }
    final double discount = skillBonuses.microUpgradeCostDiscount;
    if (exactLevels != null) {
      final int targetCount = exactLevels.clamp(1, maxBulkUpgradeLevels);
      int totalCost = 0;
      for (int i = 0; i < targetCount; i++) {
        totalCost +=
            building.upgradeCostForLevel(building.upgradeLevel + i, discount);
      }
      final int targetLevel = building.upgradeLevel + targetCount;
      return BuildingBulkUpgradeQuote(
        levels: targetCount,
        totalCost: totalCost,
        nextBonusPercent: building.bonusForLevel(targetLevel) * 100.0,
        nextPassiveGoldPerMin:
            building.passiveGoldPerMinForLevel(targetLevel).round(),
        canAfford: treasuryGold >= totalCost,
      );
    }

    int count = 0;
    int totalCost = 0;
    while (count < maxBulkUpgradeLevels) {
      final int nextCost = building.upgradeCostForLevel(
        building.upgradeLevel + count,
        discount,
      );
      if (totalCost + nextCost > treasuryGold) {
        break;
      }
      totalCost += nextCost;
      count += 1;
    }
    if (count == 0) {
      final int firstCost =
          building.upgradeCostForLevel(building.upgradeLevel, discount);
      final int nextLevel = building.upgradeLevel + 1;
      return BuildingBulkUpgradeQuote(
        levels: 0,
        totalCost: firstCost,
        nextBonusPercent: building.bonusForLevel(nextLevel) * 100.0,
        nextPassiveGoldPerMin:
            building.passiveGoldPerMinForLevel(nextLevel).round(),
        canAfford: false,
      );
    }
    final int targetLevel = building.upgradeLevel + count;
    return BuildingBulkUpgradeQuote(
      levels: count,
      totalCost: totalCost,
      nextBonusPercent: building.bonusForLevel(targetLevel) * 100.0,
      nextPassiveGoldPerMin:
          building.passiveGoldPerMinForLevel(targetLevel).round(),
      canAfford: true,
    );
  }

  /// Purchases [exactLevels] micro-upgrade tiers (or max affordable up to
  /// [maxBulkUpgradeLevels] when `null`) for [buildingId]. Returns the number
  /// of levels purchased (`0` if unaffordable or invalid).
  int upgradeBuildingBulk(String buildingId, {int? exactLevels}) {
    final BuildingState? building = buildings[buildingId];
    if (building == null) {
      return 0;
    }
    final BuildingBulkUpgradeQuote quote = quoteBuildingUpgrade(
      buildingId,
      exactLevels: exactLevels,
    );
    if (!quote.canAfford || quote.levels <= 0) {
      return 0;
    }
    treasuryGold = math.max(0, treasuryGold - quote.totalCost);
    building.upgradeLevel += quote.levels;

    if (building.id == 'inn_cozy_tavern') {
      for (final HeroEntity h in heroes) {
        h.cozyBedsBonus = building.totalBonus;
      }
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.buildingUpgraded,
        position: building.position.clone(),
        value: building.upgradeLevel,
        text: '${building.upgradeName} Lv.${building.upgradeLevel}',
        entityId: building.id,
      ),
    );
    return quote.levels;
  }

  /// Purchases the next infinite micro-upgrade tier for [buildingId] if
  /// Treasury funds are sufficient (applying `C4_THRIFTY_ARCHITECT` discount).
  bool upgradeBuilding(String buildingId) {
    return upgradeBuildingBulk(buildingId, exactLevels: 1) > 0;
  }

  /// Assigns a Tier-2 or Tier-3 [targetClassId] Career Goal for [heroId].
  /// The hero saves their pocket gold to purchase the Promotion Crest once
  /// level and Specialization Hall prerequisites are met.
  bool setHeroCareerGoal(String heroId, HeroClassId targetClassId) {
    HeroEntity? hero;
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      return false;
    }
    final ClassEvolutionDefinition def =
        ClassEvolutionCatalog.byId(targetClassId);
    if (def.parentClassId != hero.classId) {
      return false;
    }
    hero.careerGoalClassId = targetClassId;
    return true;
  }

  /// Constructs the 4-Star Grandmaster Wing on a Class Specialization Hall,
  /// enabling Level 20 Tier-3 Capstone promotions and ultimate skill tomes.
  bool upgradeToGrandmasterWing(String buildingId) {
    if (charterStarRank < 4) {
      return false;
    }
    if (!isGrandmasterWingUnlockedBySkillTree(buildingId)) {
      return false;
    }
    final BuildingState? b = buildings[buildingId];
    if (b == null ||
        b.kind != BuildingKind.specializationHall ||
        b.hasGrandmasterWing ||
        treasuryGold < b.grandmasterWingCost) {
      return false;
    }
    treasuryGold -= b.grandmasterWingCost;
    b.hasGrandmasterWing = true;
    layoutVersion += 1;
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.grandmasterWingBuilt,
        position: b.position.clone(),
        value: b.grandmasterWingCost,
        text: '${b.name}: Grandmaster Wing!',
        entityId: b.id,
      ),
    );
    return true;
  }

  /// Sounds the Expedition Horn for Set-Piece Dungeon [dungeonId] with an
  /// optional [bonusIncentiveGold] Treasury reward pool.
  bool soundExpeditionHorn(
    String dungeonId, {
    int bonusIncentiveGold = 0,
  }) {
    for (final DungeonPortalState portal in dungeonPortals) {
      if (portal.config.id == dungeonId) {
        return dungeonSystem.soundExpeditionHorn(
          portal: portal,
          allPortals: dungeonPortals,
          heroes: heroes,
          charterStarRank: charterStarRank,
          getTreasury: () => treasuryGold,
          setTreasury: (int val) => treasuryGold = math.max(0, val),
          events: _pendingEvents,
          bonusIncentiveGold: bonusIncentiveGold,
          apexSovereignDefeated: apexSovereignDefeated,
        );
      }
    }
    return false;
  }

  /// Spends Crown Seals to unlock or rank up [nodeId] in the Royal Guild Skill Tree.
  bool unlockSkillNode(String nodeId) {
    final int? spent = skillTree.upgradeNode(nodeId, accountMeta.crownSeals);
    if (spent == null) {
      return false;
    }
    accountMeta.crownSeals = math.max(0, accountMeta.crownSeals - spent);
    _syncHeroSkillBonuses();
    final SkillNodeDefinition? node = SkillTreeCatalog.byId(nodeId);
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.skillNodeUnlocked,
        position: config.world.townCenter.clone(),
        value: spent,
        text: '${node?.name ?? nodeId} Lv.${skillTree.rankOf(nodeId)}',
        entityId: nodeId,
      ),
    );
    return true;
  }

  /// Executes the Prestige ritual (`Found a New Charter`) at 5-Star Charter
  /// after defeating the Regional Apex Sovereign:
  /// - Awards scaled Crown Seals & archives the town as a preserved landmark.
  /// - Migrates up to [pioneerCaravanCapacity] selected heroes with +1 Pioneer
  ///   Star (capped at 5), retained class evolution & learned Guild Hall skills,
  ///   reset to Level 1 with empty gear.
  /// - Advances `frontierRank` +1, rotates to the next biome, and resets town state.
  bool foundNewCharter(List<String> selectedPioneerHeroIds) {
    final PrestigePreview preview = evaluatePrestige();
    if (!preview.canFoundNewCharter) {
      return false;
    }

    final SkillTreeBonuses bonuses = skillBonuses;
    final List<PioneerRecord> pioneers = prestigeSystem.buildPioneerCaravan(
      heroes: heroes,
      selectedHeroIds: selectedPioneerHeroIds,
      capacity: bonuses.caravanSlotCapacity,
      heirloomEnchantUnlocked: bonuses.heirloomEnchantUnlocked,
    );

    final int awardedSeals = preview.totalProjectedSeals;
    accountMeta.crownSeals += awardedSeals;
    accountMeta.lifetimeCrownSealsEarned += awardedSeals;
    accountMeta.preservedLandmarks.add(
      PreservedCharterLandmark(
        frontierRank: accountMeta.frontierRank,
        biomeId: accountMeta.currentBiome.id,
        townTitle: currentCharter.title,
        cottagesBuilt: preview.builtCottages,
        townValuation: preview.townValuation,
        crownSealsAwarded: awardedSeals,
        pioneerNames:
            pioneers.map((PioneerRecord p) => p.name).toList(growable: false),
      ),
    );

    accountMeta.frontierRank += 1;
    accountMeta.unlockedBiomeBadges.add(accountMeta.currentBiome.id);

    // Reset run-scoped town state.
    treasuryGold = config.simulation.startingTreasuryGold + bonuses.seedCapitalGold;
    bossShards = 0;
    totalDungeonsCleared = 0;
    charterStarRank = 1;
    activeTownGridSize = config.world.townGridSize;
    apexSovereignDefeated = false;
    abyssalClearsThisRun = 0;
    wellRestedRemainingSec = 0.0;
    lastOfflineReport = null;
    unlockedItemIds.clear();
    researchedSkillIds.clear();
    _nextMonsterSeq = 1;
    _nextBuildingSeq = 1;
    _nextHeroSeq = 100;
    _landmarkTributeTimerSec = 10.0;
    _caravanTariffTimerSec = 90.0;

    buildings.clear();
    for (int i = 0; i < config.buildings.length; i++) {
      final BuildingConfig b = config.buildings[i];
      final BuildingState state = b.toState();
      _bindStarterPlot(state);
      state.passiveIncomeTimerSec = 4.0 + (i % 5) * 1.5;
      buildings[b.id] = state;
    }

    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;
    rescueCart.position = innPos.clone();
    rescueCart.state = RescueCartState.idleAtInn;
    rescueCart.targetHeroId = null;
    rescueCart.queue.clear();

    // Rebuild hero roster: migrated Pioneer Caravan champions + rookie recruits.
    heroes.clear();
    for (int i = 0; i < pioneers.length; i++) {
      final PioneerRecord p = pioneers[i];
      final HeroClassConfig? cls = config.classes[p.role];
      if (cls == null) {
        continue;
      }
      final double offsetX = (i.isEven ? -1.0 : 1.0) * 18.0;
      final double offsetY = (i < 2 ? -1.0 : 1.0) * 14.0;
      final HeroEntity migrated = HeroEntity(
        id: 'pioneer_${accountMeta.frontierRank}_${i + 1}',
        name: p.name,
        role: p.role,
        aiRole: p.aiRole,
        trait: p.trait,
        level: 1,
        baseHp: cls.baseHp,
        baseMp: cls.baseMp,
        baseAtk: cls.baseAtk,
        baseDef: cls.baseDef,
        moveSpeed: cls.moveSpeedPxPerSec,
        attackRange: cls.attackRangePx,
        kiteMinDistance: cls.kiteMinDistancePx,
        attackInterval: cls.attackIntervalSec,
        potionHpThreshold: cls.potionHpThreshold,
        fleeHpThreshold: cls.fleeHpThreshold,
        maxPotions: cls.maxPotions,
        pocketGold: 60,
        xpCurveBase: config.simulation.xpCurveBase,
        xpCurveExponent: config.simulation.xpCurveExponent,
        position: Vector2(innPos.x + offsetX, innPos.y + offsetY),
        insideBuildingId: inn?.id,
        buildingVisitRemaining: 0.8 + i * 0.4,
        barkCooldown: 3.0 + i * 2.5,
        pioneerStars: p.pioneerStars,
        lifetimeKills: p.lifetimeKills,
        heirloomAtkBonus: p.heirloomAtkBonus,
        rarity: p.rarity,
        rarityStatMultiplier:
            config.tavernRecruitment.tierConfig(p.rarity).statMultiplier,
        rarityXpBonus: config.tavernRecruitment.tierConfig(p.rarity).xpBonus,
        rarityRentBonus:
            config.tavernRecruitment.tierConfig(p.rarity).rentBonus,
        heroicQuirkId: p.heroicQuirkId,
        mythicId: p.mythicId,
        weaponMasteryRank:
            p.weaponMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
        armorMasteryRank:
            p.armorMasteryRank.clamp(0, GearMasteryCatalog.maxRank),
        classId: p.classId,
      );
      for (final SkillDefinition skill in p.learnedSkills) {
        migrated.learnSkill(skill);
      }
      migrated.currentHp = migrated.maxHp.toDouble();
      migrated.currentMp = migrated.maxMp.toDouble();
      heroes.add(migrated);
    }

    // Pad with Level-1 starters only if fewer than starterRosterFloor Pioneers
    // migrated so the settlement is never soft-locked at launch (GDD §4.8).
    final int targetInitialCount = config.tavernRecruitment.starterRosterFloor;
    for (int i = 0;
        heroes.length < targetInitialCount && i < config.startingHeroes.length;
        i++) {
      final StartingHeroConfig sh = config.startingHeroes[i];
      final HeroClassConfig? cls = config.classes[sh.heroClass];
      if (cls == null) {
        continue;
      }
      final int idx = heroes.length;
      final double offsetX = (idx.isEven ? -1.0 : 1.0) * 18.0;
      final double offsetY = (idx < 2 ? -1.0 : 1.0) * 14.0;
      heroes.add(
        HeroEntity(
          id: 'hero_f${accountMeta.frontierRank}_${idx + 1}',
          name: sh.name,
          role: sh.heroClass,
          aiRole: cls.aiRole,
          trait: sh.trait,
          level: sh.level,
          baseHp: cls.baseHp,
          baseMp: cls.baseMp,
          baseAtk: cls.baseAtk,
          baseDef: cls.baseDef,
          moveSpeed: cls.moveSpeedPxPerSec,
          attackRange: cls.attackRangePx,
          kiteMinDistance: cls.kiteMinDistancePx,
          attackInterval: cls.attackIntervalSec,
          potionHpThreshold: cls.potionHpThreshold,
          fleeHpThreshold: cls.fleeHpThreshold,
          maxPotions: cls.maxPotions,
          pocketGold: sh.pocketGold,
          xpCurveBase: config.simulation.xpCurveBase,
          xpCurveExponent: config.simulation.xpCurveExponent,
          position: Vector2(innPos.x + offsetX, innPos.y + offsetY),
          insideBuildingId: inn?.id,
          buildingVisitRemaining: 0.8 + idx * 0.4,
          barkCooldown: 3.0 + idx * 2.5,
          rarity: sh.rarity,
          rarityStatMultiplier:
              config.tavernRecruitment.tierConfig(sh.rarity).statMultiplier,
          rarityXpBonus: config.tavernRecruitment.tierConfig(sh.rarity).xpBonus,
          rarityRentBonus:
              config.tavernRecruitment.tierConfig(sh.rarity).rentBonus,
        ),
      );
    }

    tavernRecruitment.rollInitialVisitors(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: config.classes,
      existingHeroNames: heroes.map((HeroEntity h) => h.name),
      excludedMythicIds: activeMythicIds,
    );
    goldenWilds.resetForNewCharter();
    curioWagon.resetForNewCharter();
    frontierSiege.resetForNewCharter();
    bountyBoard.reset();
    townFestivals.reset();

    monsters.clear();
    camps.clear();
    for (final MonsterCampConfig c in config.monsterCamps) {
      final bool unlocked = c.requiredCharterStar <= charterStarRank;
      final MonsterCamp camp = MonsterCamp(
        id: c.id,
        monsterId: c.monsterId,
        position: c.position,
        spawnCount: c.spawnCount,
        respawnDelaySec: c.respawnDelaySec,
        ring: c.ring,
        requiredCharterStar: c.requiredCharterStar,
        isUnlocked: unlocked,
      );
      camps.add(camp);
      if (unlocked) {
        _spawnCampWave(camp);
      }
    }

    dungeonPortals.clear();
    for (final DungeonConfig d in config.dungeons) {
      dungeonPortals.add(
        DungeonPortalState(
          config: d,
          isUnlocked: d.requiredCharterStar <= charterStarRank &&
              (!d.requiresApexDefeated || apexSovereignDefeated),
        ),
      );
    }

    _syncHeroSkillBonuses();
    layoutVersion += 1;
    worldGeneration += 1;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.charterFounded,
        position: config.world.townCenter.clone(),
        value: awardedSeals,
        text: 'Frontier Rank $frontierRank • ${currentBiome.displayName}!',
      ),
    );
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.crownSealsEarned,
        position: config.world.townCenter.clone(),
        value: awardedSeals,
        text: '+$awardedSeals♛ Crown Seals!',
      ),
    );
    return true;
  }

  void _syncHeroSkillBonuses() {
    final SkillTreeBonuses b = skillBonuses;
    final TownRelicBonuses r = activeRelicBonuses;
    final RoyalDeedBonuses d = activeDeedBonuses;
    for (final HeroEntity h in heroes) {
      final int prevMaxHp = h.maxHp;
      h.skillTreePhysicalAtkBonus = b.physicalAtkBonus;
      h.skillTreeMagicBonus = b.magicHealBonus;
      h.skillTreeHpDefBonus = b.hpDefBonus;
      h.skillTreeSpeedBonus = b.speedBonus;
      h.relicAtkBonus = r.heroAtkBonus;
      h.relicHpDefBonus = r.heroDefHpBonus;
      h.relicBossDamageBonus = r.bossDamageBonus;
      h.deedAtkBonus = d.classAtkBonusFor(h.role);
      h.deedHpDefBonus = d.globalHpDefBonus;
      h.deedBossDamageBonus = d.eliteBossDamageBonus;
      h.skillTreeBossDamageBonus = b.bossDamageBonus;
      h.skillTreeCritChanceBonus = b.critChanceBonus;
      h.skillTreeShieldPotencyBonus = b.shieldPotencyBonus;
      if (h.maxHp > prevMaxHp && !h.isKnockedOut && !h.isDungeonDowned) {
        h.currentHp += (h.maxHp - prevMaxHp).toDouble();
      } else if (h.currentHp > h.maxHp) {
        h.currentHp = h.maxHp.toDouble();
      }
    }
  }

  void _incrementDeed(String deedId, [int delta = 1]) {
    final int newTier = accountMeta.royalDeeds.increment(deedId, delta);
    if (newTier > 0) {
      _onDeedTierReached(deedId, newTier);
    }
  }

  void _setMaxDeed(String deedId, int value) {
    final int newTier = accountMeta.royalDeeds.setMax(deedId, value);
    if (newTier > 0) {
      _onDeedTierReached(deedId, newTier);
    }
  }

  void _onDeedTierReached(String deedId, int newTier) {
    final RoyalDeedDefinition? def = RoyalDeedCatalog.byId(deedId);
    final String label = RoyalDeedCatalog.tierLabel(
      RoyalDeedCatalog.rankFromInt(newTier),
    );
    _syncHeroSkillBonuses();
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.deedTierCompleted,
        position: config.world.townCenter.clone(),
        value: newTier,
        text: 'Deed $label: ${def?.name ?? deedId}!',
        entityId: deedId,
      ),
    );
  }

  void _recordMonsterKillDeeds(HeroEntity killer, MonsterEntity defeated) {
    _incrementDeed('deed_total_kills', 1);
    final String classDeedId = switch (killer.role) {
      HeroRole.squire => 'deed_squire_kills',
      HeroRole.scout => 'deed_scout_kills',
      HeroRole.apprentice => 'deed_apprentice_kills',
      HeroRole.acolyte => 'deed_acolyte_kills',
    };
    _incrementDeed(classDeedId, 1);
    if (defeated.isElite) {
      _incrementDeed('deed_elite_kills', 1);
    }
    if (defeated.isSiegeBoss) {
      _awardSiegeVictory(defeated);
    }

    if (buildings.containsKey('bounty_hall')) {
      final List<WantedContract> done = bountyBoard.recordMonsterSlain(
        ring: defeated.ring,
        isEliteOrBoss: defeated.isElite || defeated.isSiegeBoss,
      );
      _emitCompletedContracts(done);
    }

    if (defeated.isGoldenSighting) {
      _incrementDeed('deed_golden_wilds', 1);
    }
  }

  /// Idempotently claims a completed Royal Deed Crown Seal milestone.
  /// Returns the Crown Seals awarded (`0` if already claimed or ineligible).
  int claimDeedMilestone(String milestoneId) {
    final int gained = accountMeta.royalDeeds.claimMilestone(milestoneId);
    if (gained <= 0) {
      return 0;
    }
    accountMeta.crownSeals += gained;
    accountMeta.lifetimeCrownSealsEarned += gained;
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.deedMilestoneClaimed,
        position: config.world.townCenter.clone(),
        value: gained,
        text: '+$gained Crown Seals!',
        entityId: milestoneId,
      ),
    );
    return gained;
  }

  void _handleDungeonRelicDrop(DungeonConfig clearedConfig) {
    final TownRelicDefinition? relic =
        TownRelicCatalog.forDungeon(clearedConfig.id);
    if (relic == null) {
      return;
    }
    final bool owned = accountMeta.relicVault.ownsRelic(relic.id);
    if (owned && _random.nextDouble() >= 0.30) {
      return;
    }
    final RelicAcquireResult res =
        accountMeta.relicVault.addRelicCopy(relic.id);
    if (res.isOverflow) {
      treasuryGold += res.overflowGold;
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.relicUpgraded,
          position: clearedConfig.position.clone(),
          value: res.overflowGold,
          text: 'Max Relic! +${res.overflowGold}g',
          entityId: relic.id,
        ),
      );
      return;
    }
    _syncHeroSkillBonuses();
    _setMaxDeed(
      'deed_relics_discovered',
      accountMeta.relicVault.copiesByRelicId.length,
    );
    _pendingEvents.add(
      SimulationEvent(
        type: res.isNewDiscovery
            ? SimulationEventType.relicDiscovered
            : SimulationEventType.relicUpgraded,
        position: clearedConfig.position.clone(),
        value: res.newStar,
        text: res.isNewDiscovery
            ? 'Relic: ${relic.name}!'
            : (res.leveledStar
                ? '${relic.name} ★${res.newStar}!'
                : '+1 ${relic.name} Copy'),
        entityId: relic.id,
      ),
    );
  }

  /// Hot-swaps [relicId] onto or off an active Relic Pedestal (`2..5` slots).
  bool toggleEquipRelic(String relicId) {
    final bool ok = accountMeta.relicVault
        .toggleEquipRelic(relicId, relicPedestalCapacity);
    if (ok) {
      _syncHeroSkillBonuses();
    }
    return ok;
  }

  /// Purchases [offerId] from the Traveling Curio Wagon using Treasury gold.
  RelicAcquireResult? buyCurioOffer(String offerId) {
    if (!curioWagon.isVisiting) {
      return null;
    }
    final CurioOffer? offer = curioWagon.findOffer(offerId);
    if (offer == null || treasuryGold < offer.price) {
      return null;
    }
    final TownRelicDefinition? relic = TownRelicCatalog.byId(offer.relicId);
    if (relic == null) {
      return null;
    }
    treasuryGold -= offer.price;
    curioWagon.markPurchased(offerId);
    final RelicAcquireResult res =
        accountMeta.relicVault.addRelicCopy(relic.id);
    if (res.isOverflow) {
      treasuryGold += res.overflowGold;
    }
    _syncHeroSkillBonuses();
    _setMaxDeed(
      'deed_relics_discovered',
      accountMeta.relicVault.copiesByRelicId.length,
    );
    _pendingEvents.add(
      SimulationEvent(
        type: res.isNewDiscovery
            ? SimulationEventType.relicDiscovered
            : SimulationEventType.relicUpgraded,
        position: config.world.townCenter.clone(),
        value: res.isOverflow ? res.overflowGold : res.newStar,
        text: res.isOverflow
            ? 'Max Relic! +${res.overflowGold}g'
            : (res.isNewDiscovery
                ? 'Acquired ${relic.name}!'
                : '${relic.name} (${res.totalCopies}/12)'),
        entityId: relic.id,
      ),
    );
    return res;
  }

  /// Toggles the 1-slot Pin lock on [offerId] in the Traveling Curio Wagon.
  bool togglePinCurioOffer(String offerId) {
    return curioWagon.togglePin(offerId);
  }

  /// Pays Charter-scaled Treasury gold to summon or refresh the Curio Wagon.
  bool summonOrRefreshCurioWagon() {
    final int cost = curioWagon.nextSummonOrRefreshCost(charterStarRank);
    if (treasuryGold < cost) {
      return false;
    }
    treasuryGold -= cost;
    curioWagon.summonOrRefresh(
      charterStarRank: charterStarRank,
      plazaPos: config.world.townCenter,
      events: _pendingEvents,
      ownedCopiesOf: accountMeta.relicVault.copiesOf,
    );
    return true;
  }

  /// Cancels an active dungeon muster before entry and refunds incentive gold.
  bool cancelDungeonMuster(String dungeonId) {
    for (final DungeonPortalState portal in dungeonPortals) {
      if (portal.config.id == dungeonId) {
        return dungeonSystem.cancelMuster(
          portal: portal,
          heroes: heroes,
          getTreasury: () => treasuryGold,
          setTreasury: (int val) => treasuryGold = math.max(0, val),
        );
      }
    }
    return false;
  }

  /// Returns `true` when [itemId] has been unlocked for sale by the player.
  bool isItemUnlocked(String itemId) => unlockedItemIds.contains(itemId);

  /// Returns all configured items in the same sequential upgrade track as
  /// [item], ordered from lowest tier to highest tier.
  List<ItemDefinition> itemsInTrackFor(ItemDefinition item) {
    final String key = item.trackKey;
    final List<ItemDefinition> track = config.items
        .where((ItemDefinition candidate) => candidate.trackKey == key)
        .toList(growable: false)
      ..sort(ItemDefinition.compareTierOrder);
    return track;
  }

  /// Returns the immediately preceding tier item required before [item] can
  /// be unlocked, or `null` if [item] is the first tier in its track.
  ItemDefinition? prerequisiteItemFor(ItemDefinition item) {
    final List<ItemDefinition> track = itemsInTrackFor(item);
    for (int i = 0; i < track.length; i++) {
      if (track[i].id == item.id) {
        return i > 0 ? track[i - 1] : null;
      }
    }
    return null;
  }

  /// Returns `true` when [item]'s immediately preceding track tier is already
  /// unlocked (or when [item] is tier 1 of its track).
  bool isItemPrerequisiteMet(ItemDefinition item) {
    final ItemDefinition? prev = prerequisiteItemFor(item);
    return prev == null || unlockedItemIds.contains(prev.id);
  }

  /// Returns `true` when [item]'s host building is built in town, the Town
  /// Charter satisfies `item.minCharterStar`, and the previous tier in the
  /// same upgrade track is unlocked.
  bool areItemUnlockRequirementsMet(ItemDefinition item) {
    return buildings.containsKey(item.buildingId) &&
        charterStarRank >= item.minCharterStar &&
        isItemPrerequisiteMet(item);
  }

  /// Returns `true` when [itemId] is currently locked, all building & Charter
  /// requirements are satisfied, and Treasury gold covers `unlockCost`.
  bool canUnlockItem(String itemId) {
    if (unlockedItemIds.contains(itemId)) {
      return false;
    }
    final ItemDefinition? item = _findItemDefinition(itemId);
    if (item == null || !areItemUnlockRequirementsMet(item)) {
      return false;
    }
    return treasuryGold >= item.unlockCost;
  }

  /// Manually unlocks [itemId] for sale at its host building using Treasury
  /// gold. Returns `false` if already unlocked, requirements are unmet, or
  /// Treasury funds are insufficient.
  bool unlockItem(String itemId) {
    if (unlockedItemIds.contains(itemId)) {
      return false;
    }
    final ItemDefinition? item = _findItemDefinition(itemId);
    if (item == null ||
        !areItemUnlockRequirementsMet(item) ||
        treasuryGold < item.unlockCost) {
      return false;
    }
    final BuildingState? hostBuilding = buildings[item.buildingId];
    if (hostBuilding == null) {
      return false;
    }
    treasuryGold -= item.unlockCost;
    unlockedItemIds.add(item.id);
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.itemUnlocked,
        position: hostBuilding.position.clone(),
        value: item.unlockCost,
        text: 'Unlocked ${item.name}',
        entityId: item.id,
      ),
    );
    return true;
  }

  ItemDefinition? _findItemDefinition(String itemId) {
    for (final ItemDefinition item in config.items) {
      if (item.id == itemId) {
        return item;
      }
    }
    return null;
  }

  /// Researches a Guild Hall or Specialization Hall skill tome using Treasury gold.
  bool researchSkill(String skillId) {
    if (researchedSkillIds.contains(skillId)) {
      return false;
    }
    SkillDefinition? skill;
    for (final SkillDefinition s in config.skills) {
      if (s.id == skillId) {
        skill = s;
        break;
      }
    }
    if (skill == null ||
        charterStarRank < skill.minCharterStar ||
        treasuryGold < skill.researchCost) {
      return false;
    }
    final BuildingState? guild = buildings[skill.buildingId];
    if (guild == null) {
      return false;
    }
    if (skill.requiresGrandmasterWing && !guild.hasGrandmasterWing) {
      return false;
    }
    treasuryGold -= skill.researchCost;
    researchedSkillIds.add(skill.id);

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.skillResearched,
        position: guild.position.clone(),
        value: skill.researchCost,
        text: 'Researched ${skill.name}',
        entityId: skill.id,
      ),
    );
    return true;
  }

  /// Spends [bountyFlagCost] from Treasury to place a Priority Bounty Flag on
  /// an active living monster. Returns `true` on success.
  bool placeBountyFlag(String monsterId) {
    final int cost = config.simulation.bountyFlagCost;
    if (treasuryGold < cost) {
      return false;
    }
    for (final MonsterEntity monster in monsters) {
      if (monster.id == monsterId && monster.isAlive && !monster.hasBountyFlag) {
        treasuryGold -= cost;
        monster.hasBountyFlag = true;
        return true;
      }
    }
    return false;
  }

  /// Returns and clears all pending visual events since the last drain.
  List<SimulationEvent> drainEvents() {
    if (_pendingEvents.isEmpty) {
      return const <SimulationEvent>[];
    }
    final List<SimulationEvent> copy = List<SimulationEvent>.from(_pendingEvents);
    _pendingEvents.clear();
    return copy;
  }

  /// Assigns [heroId] to Cozy Adventuring Party [partyId] (`1..4`), or `null`
  /// for solo play. Enforces max `4` heroes per party.
  bool setHeroParty(String heroId, int? partyId) {
    if (partyId != null &&
        (partyId < 1 || partyId > AdventuringPartyCatalog.maxPartyCount)) {
      return false;
    }
    HeroEntity? target;
    int membersInParty = 0;
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        target = h;
      } else if (partyId != null && h.partyId == partyId) {
        membersInParty += 1;
      }
    }
    if (target == null) {
      return false;
    }
    if (partyId != null && membersInParty >= AdventuringPartyCatalog.maxPartySize) {
      return false;
    }
    target.partyId = partyId;
    target.partyRallyWaitSec = 0.0;
    return true;
  }

  /// Cycles [heroId]'s party assignment (`null -> 1 -> 2 -> 3 -> 4 -> null`),
  /// skipping full parties.
  int? cycleHeroParty(String heroId) {
    HeroEntity? target;
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        target = h;
        break;
      }
    }
    if (target == null) {
      return null;
    }
    final int start = target.partyId ?? 0;
    for (int step = 1; step <= AdventuringPartyCatalog.maxPartyCount + 1; step++) {
      final int candidate =
          (start + step) % (AdventuringPartyCatalog.maxPartyCount + 1);
      final int? nextId = candidate == 0 ? null : candidate;
      if (setHeroParty(heroId, nextId)) {
        return nextId;
      }
    }
    return target.partyId;
  }

  bool _hasNearbySquadmate(HeroEntity hero) {
    final int? pid = hero.partyId;
    if (pid == null || hero.isKnockedOut || hero.isInsideBuilding) {
      return false;
    }
    for (final HeroEntity other in heroes) {
      if (other.id == hero.id ||
          other.partyId != pid ||
          other.isKnockedOut ||
          other.isInsideBuilding) {
        continue;
      }
      if (hero.position.distanceTo(other.position) <=
          AdventuringPartyCatalog.partySynergyRadiusPx) {
        return true;
      }
    }
    return false;
  }

  /// Claims a completed Bounty Hall Wanted Contract, awarding gold, Boss
  /// Shards, and Starlight Polish, and rolling a replacement contract.
  bool claimBountyContract(String contractId) {
    final BuildingState? hall = buildings['bounty_hall'];
    if (hall == null) {
      return false;
    }
    final ContractClaimReward? reward = bountyBoard.claimContract(
      contractId,
      charterStarRank: charterStarRank,
      ledgerBonus: hall.totalBonus,
    );
    if (reward == null) {
      return false;
    }
    treasuryGold += reward.gold;
    bossShards += reward.bossShards;
    accountMeta.starlightPolish += reward.starlightPolish;
    if (reward.heroStipend > 0) {
      for (final HeroEntity h in heroes) {
        h.pocketGold += reward.heroStipend;
      }
    }
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.contractClaimed,
        position: hall.position.clone(),
        value: reward.gold,
        text: 'Contract Claimed! +${reward.gold}g'
            '${reward.heroStipend > 0 ? ' +${reward.heroStipend}g/hero' : ''}'
            '${reward.bossShards > 0 ? ' +${reward.bossShards}◆' : ''}'
            '${reward.starlightPolish > 0 ? ' +${reward.starlightPolish}✦' : ''}',
        entityId: hall.id,
      ),
    );
    return true;
  }

  /// Pays Treasury gold to reroll all incomplete Bounty Hall contracts.
  bool rerollBountyContracts() {
    final BuildingState? hall = buildings['bounty_hall'];
    if (hall == null) {
      return false;
    }
    final int cost = bountyBoard.rerollCostForCharter(charterStarRank);
    if (treasuryGold < cost) {
      return false;
    }
    final int replaced =
        bountyBoard.rerollIncompleteContracts(charterStarRank: charterStarRank);
    if (replaced <= 0) {
      return false;
    }
    treasuryGold -= cost;
    return true;
  }

  /// Launches a timed Town Festival at the Royal Festival Pavilion.
  bool startTownFestival(TownFestivalKind kind) {
    final BuildingState? pavilion = buildings['royal_pavilion'];
    if (pavilion == null) {
      return false;
    }
    if (!townFestivals.canStart(
      kind,
      treasuryGold: treasuryGold,
      bossShards: bossShards,
      hasPavilion: true,
    )) {
      return false;
    }
    final TownFestivalDefinition def = TownFestivalCatalog.byKind(kind);
    treasuryGold -= def.goldCost;
    bossShards -= def.bossShardCost;
    townFestivals.startFestival(kind, durationBonus: pavilion.totalBonus);
    if (def.summonsGoldenWilds && activeGoldenSighting == null) {
      goldenWilds.spawnSighting(
        charterStarRank: charterStarRank,
        enemyStatMultiplier: accountMeta.enemyStatMultiplier,
        enemyRewardMultiplier: accountMeta.enemyRewardMultiplier,
        world: config.world,
        activeTownGridSize: activeTownGridSize,
        monsters: monsters,
        events: _pendingEvents,
      );
    }
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.festivalStarted,
        position: pavilion.position.clone(),
        value: def.goldCost,
        text: '${def.name} Begun!',
        entityId: pavilion.id,
      ),
    );
    return true;
  }

  void _awardSiegeVictory(MonsterEntity defeated) {
    final SiegeVictoryReward? reward =
        frontierSiege.notifyBossDefeated(defeated.id);
    if (reward == null) {
      return;
    }
    bossShards += reward.shardReward;
    treasuryGold += reward.treasuryReward;
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.siegeDefeated,
        position: defeated.position.clone(),
        value: reward.defeatedRank,
        text:
            'Siege R${reward.defeatedRank} Repelled! +${reward.shardReward}◆ +${reward.treasuryReward}g',
        entityId: defeated.id,
      ),
    );
    if (buildings.containsKey('bounty_hall')) {
      _emitCompletedContracts(bountyBoard.recordSiegeDefeated());
    }
  }

  void _recordContractSalesTax(int delta) {
    if (!buildings.containsKey('bounty_hall')) {
      return;
    }
    _emitCompletedContracts(bountyBoard.recordSalesTaxEarned(delta));
  }

  void _recordContractDungeonCleared() {
    if (!buildings.containsKey('bounty_hall')) {
      return;
    }
    _emitCompletedContracts(bountyBoard.recordDungeonCleared());
  }

  void _emitCompletedContracts(List<WantedContract> done) {
    final BuildingState? hall = buildings['bounty_hall'];
    if (hall == null || done.isEmpty) {
      return;
    }
    for (final WantedContract c in done) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.contractCompleted,
          position: hall.position.clone(),
          value: c.rewardGold,
          text: 'Contract Ready: ${c.title}!',
          entityId: hall.id,
        ),
      );
    }
  }

  void _handleMonsterDefeated(HeroEntity killer, MonsterEntity defeated) {
    killer.lifetimeKills += 1;
    _recordMonsterKillDeeds(killer, defeated);
    final SkillTreeBonuses bonuses = skillBonuses;
    final RoyalDeedBonuses dBonuses = activeDeedBonuses;
    final int bountyBonus =
        defeated.hasBountyFlag ? config.simulation.bountyBonusReward : 0;
    final double wrMult = isWellRested
        ? (1.0 + OfflineCatchUpSystem.wellRestedBonusMultiplier)
        : 1.0;
    final double goldMult = wrMult *
        (1.0 +
            killer.effectiveGoldDropBonus +
            bonuses.lootGoldBonus +
            activeRelicBonuses.goldDropBonus +
            dBonuses.goldDropBonus +
            townFestivals.goldDropBonus);
    final int adjustedDrop = (defeated.goldDrop * goldMult).round();
    final int totalGold = adjustedDrop + bountyBonus;

    killer.pocketGold += totalGold;
    killer.goldEarnedThisTrip += totalGold;
    killer.targetMonsterId = null;

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.coinPop,
        position: defeated.position.clone(),
        value: totalGold,
        text: '+${totalGold}g',
        entityId: killer.id,
      ),
    );

    if (bountyBonus > 0) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.bountyClaimed,
          position: defeated.position.clone(),
          value: bountyBonus,
          text: 'BOUNTY +${bountyBonus}g!',
          entityId: killer.id,
        ),
      );
    }

    if (defeated.isSiegeBoss) {
      _awardSiegeVictory(defeated);
    }

    if (buildings.containsKey('bounty_hall')) {
      final List<WantedContract> done = bountyBoard.recordMonsterSlain(
        ring: defeated.ring,
        isEliteOrBoss: defeated.isElite || defeated.isSiegeBoss,
      );
      _emitCompletedContracts(done);
    }

    if (defeated.isGoldenSighting) {
      final int polishGained = math.max(1, defeated.starlightPolishReward);
      accountMeta.starlightPolish += polishGained;
      goldenWilds.notifyDefeated(defeated.id);
      killer.gildedFortuneRemaining =
          GoldenWildsSystem.gildedFortuneDurationSec;
      for (final HeroEntity ally in heroes) {
        if (ally.id != killer.id &&
            !ally.isKnockedOut &&
            !ally.isInsideBuilding &&
            defeated.position.distanceTo(ally.position) <= 220.0) {
          ally.gildedFortuneRemaining =
              GoldenWildsSystem.gildedFortuneDurationSec;
        }
      }
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.goldenSightingDefeated,
          position: defeated.position.clone(),
          value: polishGained,
          text: '+$polishGained Starlight Polish!',
          entityId: killer.id,
        ),
      );
    }

    final double shardChance = defeated.bossShardDropChance.clamp(0.0, 1.0);
    if (shardChance > 0.0 && _random.nextDouble() < shardChance) {
      final int gained = math.max(1, defeated.bossShardDropCount);
      bossShards += gained;
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.bossShardDrop,
          position: defeated.position.clone(),
          value: gained,
          text: '+$gained Boss Shard${gained > 1 ? 's' : ''}!',
          entityId: killer.id,
        ),
      );
    }

    final double trainingYardXp =
        buildings['guild_training_yard']?.totalBonus ?? 0.0;
    final double mentorshipBonus = killer.isPioneer
        ? 0.0
        : pioneerCount * bonuses.veteranMentorshipPerPioneer;
    double packXpBonus = killer.quirkPackXpAuraBonus > 0.0 ? 0.05 : 0.0;
    double maxAllyPackAura = 0.0;
    for (final HeroEntity ally in heroes) {
      if (ally.id != killer.id &&
          !ally.isKnockedOut &&
          !ally.isInsideBuilding &&
          ally.quirkPackXpAuraBonus > maxAllyPackAura &&
          killer.position.distanceTo(ally.position) <= 240.0) {
        maxAllyPackAura = ally.quirkPackXpAuraBonus;
      }
    }
    packXpBonus += maxAllyPackAura;
    if (killer.partyId != null && _hasNearbySquadmate(killer)) {
      packXpBonus += AdventuringPartyCatalog.partySynergyXpBonus;
    }
    final double xpMult = wrMult *
        killer.effectiveXpMultiplier *
        (1.0 +
            bonuses.globalXpBonus +
            activeRelicBonuses.xpBonus +
            dBonuses.globalXpBonus +
            trainingYardXp +
            mentorshipBonus +
            packXpBonus +
            townFestivals.xpBonus);
    final int adjustedXp = (defeated.xpReward * xpMult).round();
    final bool leveledUp = killer.grantXp(adjustedXp);
    if (leveledUp) {
      _pendingEvents.add(
        SimulationEvent(
          type: SimulationEventType.levelUp,
          position: killer.position.clone(),
          value: killer.level,
          text: 'LEVEL UP!',
          entityId: killer.id,
        ),
      );
    }
  }

  void _handleHeroKnockedOut(HeroEntity downedHero) {
    // Immediately clear aggro on all monsters locked onto this downed hero.
    for (final MonsterEntity m in monsters) {
      if (m.targetHeroId == downedHero.id) {
        m.clearAggro();
      }
    }
    rescueCartSystem.enqueueHero(rescueCart, downedHero.id);
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.heroKnockedOut,
        position: downedHero.position.clone(),
        entityId: downedHero.id,
      ),
    );
  }

  void _tickMonsterCamps(double dt) {
    for (final MonsterCamp camp in camps) {
      if (!camp.isUnlocked) {
        continue;
      }
      final int aliveCount = monsters
          .where((MonsterEntity m) => m.campId == camp.id && m.isAlive)
          .length;
      if (aliveCount >= camp.spawnCount) {
        camp.respawnTimer = camp.respawnDelaySec;
        continue;
      }
      camp.respawnTimer -= dt;
      if (camp.respawnTimer <= 0.0) {
        if (aliveCount == 0) {
          _spawnCampWave(camp);
          camp.respawnTimer = camp.respawnDelaySec;
        } else {
          _spawnCampMonster(camp, aliveCount);
          camp.respawnTimer = aliveCount + 1 >= camp.spawnCount
              ? camp.respawnDelaySec
              : (camp.respawnDelaySec * 0.55).clamp(3.0, 20.0);
        }
      }
    }
  }

  void _ensureCampsOutsideWalls() {
    final WorldConfig w = config.world;
    final double half = w.halfExtentForGrid(activeTownGridSize);
    const double margin = 130.0;
    final double requiredExtent = half + margin;

    for (final MonsterCamp camp in camps) {
      final double dx = camp.position.x - w.townCenter.x;
      final double dy = camp.position.y - w.townCenter.y;
      final double maxAbs = math.max(dx.abs(), dy.abs());
      if (maxAbs < requiredExtent) {
        if (maxAbs <= 1e-3) {
          camp.position.x = w.townCenter.x;
          camp.position.y =
              (w.townCenter.y + requiredExtent).clamp(80.0, w.height - 80.0);
        } else {
          final double scale = requiredExtent / maxAbs;
          camp.position.x =
              (w.townCenter.x + dx * scale).clamp(80.0, w.width - 80.0);
          camp.position.y =
              (w.townCenter.y + dy * scale).clamp(80.0, w.height - 80.0);
        }
        for (final MonsterEntity m in monsters) {
          if (m.campId == camp.id) {
            m.homePosition.x = camp.position.x;
            m.homePosition.y = camp.position.y;
            if (w.isInsideTownForGrid(m.position, activeTownGridSize)) {
              m.position.x = camp.position.x;
              m.position.y = camp.position.y;
            }
          }
        }
      }
    }

    for (final DungeonPortalState portal in dungeonPortals) {
      final double dx = portal.position.x - w.townCenter.x;
      final double dy = portal.position.y - w.townCenter.y;
      final double maxAbs = math.max(dx.abs(), dy.abs());
      if (maxAbs < requiredExtent + 40.0) {
        final double pushExtent = requiredExtent + 40.0;
        if (maxAbs <= 1e-3) {
          portal.position.x = w.townCenter.x;
          portal.position.y =
              (w.townCenter.y + pushExtent).clamp(96.0, w.height - 96.0);
        } else {
          final double scale = pushExtent / maxAbs;
          portal.position.x =
              (w.townCenter.x + dx * scale).clamp(96.0, w.width - 96.0);
          portal.position.y =
              (w.townCenter.y + dy * scale).clamp(96.0, w.height - 96.0);
        }
      }
    }
  }

  void _tickBuildingPassiveIncome(double dt) {
    final TownRelicBonuses rBonuses = activeRelicBonuses;
    final RoyalDeedBonuses dBonuses = activeDeedBonuses;
    for (final BuildingState b in buildings.values) {
      final double perMin = b.effectivePassiveGoldPerMin;
      if (perMin <= 0.0) {
        continue;
      }
      b.passiveIncomeTimerSec -= dt;
      if (b.passiveIncomeTimerSec <= 0.0) {
        b.passiveIncomeTimerSec = 10.0;
        double pioneerRentScale =
            1.0 + rBonuses.passiveGoldBonus + dBonuses.passiveGoldBonus;
        if (frontierSiege.isTownRattled) {
          pioneerRentScale *= (1.0 - FrontierSiegeSystem.townRattledPenalty);
        }
        if (b.kind == BuildingKind.residentialLot && b.ownerHeroId != null) {
          pioneerRentScale += rBonuses.rentBonus + dBonuses.rentBonus;
          for (final HeroEntity h in heroes) {
            if (h.id == b.ownerHeroId) {
              pioneerRentScale += h.effectiveRentBonus;
              break;
            }
          }
        }
        final int payout = math.max(1, ((perMin / 6.0) * pioneerRentScale).round());
        treasuryGold += payout;
        _pendingEvents.add(
          SimulationEvent(
            type: SimulationEventType.rentCollected,
            position: b.position.clone(),
            value: payout,
            text: '+${payout}g',
            entityId: b.id,
          ),
        );
      }
    }

    // Passive tributes from preserved 5-Star Charter landmarks.
    final int landmarkPerMin = accountMeta.landmarkTributeGoldPerMin;
    if (landmarkPerMin > 0) {
      _landmarkTributeTimerSec -= dt;
      if (_landmarkTributeTimerSec <= 0.0) {
        _landmarkTributeTimerSec = 10.0;
        final int payout = math.max(1, (landmarkPerMin / 6.0).round());
        treasuryGold += payout;
        _pendingEvents.add(
          SimulationEvent(
            type: SimulationEventType.rentCollected,
            position: config.world.townCenter.clone(),
            value: payout,
            text: '+${payout}g Tribute',
          ),
        );
      }
    }

    // 4-Star Grand Marketplace Traveling Merchant Caravan lump-sum tariff.
    final BuildingState? marketplace = buildings['grand_marketplace'];
    if (charterStarRank >= 4 && marketplace != null) {
      _caravanTariffTimerSec -= dt;
      if (_caravanTariffTimerSec <= 0.0) {
        _caravanTariffTimerSec = 90.0;
        final int tariff = 300 + marketplace.upgradeLevel * 30;
        treasuryGold += tariff;
        _pendingEvents.add(
          SimulationEvent(
            type: SimulationEventType.caravanTariffArrived,
            position: marketplace.position.clone(),
            value: tariff,
            text: 'Merchant Caravan +${tariff}g!',
            entityId: marketplace.id,
          ),
        );
      }
    }
  }

  /// Returns the Starlight Polish cost to advance [heroId]'s [slot] mastery by
  /// `+1` rank, or `null` if hero is missing or already at Rank 5.
  int? masteryUpgradeCost(String heroId, MasterySlot slot) {
    final HeroEntity? hero = _findHeroById(heroId);
    if (hero == null) {
      return null;
    }
    final int rank = slot == MasterySlot.weapon
        ? hero.weaponMasteryRank
        : hero.armorMasteryRank;
    return GearMasteryCatalog.upgradeCost(rank);
  }

  /// Returns `true` when [heroId]'s [slot] mastery can be upgraded immediately.
  bool canUpgradeHeroMastery(String heroId, MasterySlot slot) {
    final int? cost = masteryUpgradeCost(heroId, slot);
    return cost != null && accountMeta.starlightPolish >= cost;
  }

  /// Spends account-persistent **Starlight Polish** to upgrade [heroId]'s
  /// permanent [slot] (`weapon` or `armor`) Mastery rank by `+1`.
  bool upgradeHeroMastery(String heroId, MasterySlot slot) {
    final HeroEntity? hero = _findHeroById(heroId);
    if (hero == null) {
      return false;
    }
    final int currentRank = slot == MasterySlot.weapon
        ? hero.weaponMasteryRank
        : hero.armorMasteryRank;
    final int? cost = GearMasteryCatalog.upgradeCost(currentRank);
    if (cost == null || accountMeta.starlightPolish < cost) {
      return false;
    }
    accountMeta.starlightPolish -= cost;
    final int nextRank = currentRank + 1;
    if (slot == MasterySlot.weapon) {
      hero.weaponMasteryRank = nextRank;
    } else {
      hero.armorMasteryRank = nextRank;
      hero.currentHp = math.min(hero.currentHp, hero.maxHp.toDouble());
    }
    final GearMasteryTier tier = GearMasteryCatalog.byRank(nextRank);
    final String label = slot == MasterySlot.weapon ? 'Weapon' : 'Armor';
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.masteryUpgraded,
        position: hero.position.clone(),
        value: nextRank,
        text: '${tier.title} $label!',
        entityId: hero.id,
      ),
    );
    return true;
  }

  HeroEntity? _findHeroById(String heroId) {
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        return h;
      }
    }
    return null;
  }

  /// Returns the set of named Mythic unique hero IDs currently on the active
  /// roster (enforcing strict uniqueness; retiring returns them to the pool).
  Set<String> get activeMythicIds {
    final Set<String> ids = <String>{};
    for (final HeroEntity h in heroes) {
      final String? mId = h.mythicId;
      if (mId != null) {
        ids.add(mId);
      }
    }
    return ids;
  }

  /// Computes the Treasury gold hiring fee for [visitor] at current roster size.
  int hireCostForVisitor(TavernVisitor visitor) {
    return tavernRecruitment.computeHireCost(
      rarity: visitor.rarity,
      currentRosterCount: heroes.length,
    );
  }

  /// Computes the starting level of [visitor] (Training Yard Lv. 5 + rarity bonus).
  int startingLevelForVisitor(TavernVisitor visitor) {
    return tavernRecruitment.startingLevelFor(
      visitor.rarity,
      charterStarRank: charterStarRank,
      hasTrainingYard: buildings.containsKey('guild_training_yard'),
    );
  }

  /// Returns `true` when [visitorId] can be hired immediately.
  bool canHireVisitor(String visitorId) {
    if (heroes.length >= currentCharter.populationCap) {
      return false;
    }
    final TavernVisitor? visitor = tavernRecruitment.findById(visitorId);
    if (visitor == null) {
      return false;
    }
    return treasuryGold >= hireCostForVisitor(visitor);
  }

  /// Hires [visitorId] from the Inn Visitor Board into the town roster.
  /// Returns the newly spawned [HeroEntity], or `null` if blocked/unaffordable.
  HeroEntity? hireTavernVisitor(String visitorId) {
    if (heroes.length >= currentCharter.populationCap) {
      return null;
    }
    final TavernVisitor? visitor = tavernRecruitment.findById(visitorId);
    if (visitor == null) {
      return null;
    }
    final HeroClassConfig? cls = config.classes[visitor.role];
    if (cls == null) {
      return null;
    }
    final int cost = hireCostForVisitor(visitor);
    if (treasuryGold < cost) {
      return null;
    }

    treasuryGold = math.max(0, treasuryGold - cost);
    tavernRecruitment.takeVisitor(visitorId);

    final int seq = _nextHeroSeq++;
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final Vector2 innPos = inn?.position ?? config.world.townCenter;
    final int startLevel = startingLevelForVisitor(visitor);
    final HeroRarityTierConfig tier =
        config.tavernRecruitment.tierConfig(visitor.rarity);
    final SkillTreeBonuses bonuses = skillBonuses;

    final HeroEntity recruit = HeroEntity(
      id: 'hero_recruit_$seq',
      name: visitor.name,
      role: visitor.role,
      aiRole: cls.aiRole,
      trait: visitor.trait,
      level: startLevel,
      baseHp: cls.baseHp,
      baseMp: cls.baseMp,
      baseAtk: cls.baseAtk,
      baseDef: cls.baseDef,
      moveSpeed: cls.moveSpeedPxPerSec,
      attackRange: cls.attackRangePx,
      kiteMinDistance: cls.kiteMinDistancePx,
      attackInterval: cls.attackIntervalSec,
      potionHpThreshold: cls.potionHpThreshold,
      fleeHpThreshold: cls.fleeHpThreshold,
      maxPotions: cls.maxPotions,
      pocketGold: 50,
      xpCurveBase: config.simulation.xpCurveBase,
      xpCurveExponent: config.simulation.xpCurveExponent,
      position: innPos.clone(),
      insideBuildingId: inn?.id,
      buildingVisitRemaining: 1.5,
      cozyBedsBonus: inn?.totalBonus ?? 0.0,
      rarity: visitor.rarity,
      rarityStatMultiplier: tier.statMultiplier,
      rarityXpBonus: tier.xpBonus,
      rarityRentBonus: tier.rentBonus,
      heroicQuirkId: visitor.heroicQuirkId,
      mythicId: visitor.mythicId,
    )
      ..skillTreePhysicalAtkBonus = bonuses.physicalAtkBonus
      ..skillTreeMagicBonus = bonuses.magicHealBonus
      ..skillTreeHpDefBonus = bonuses.hpDefBonus
      ..skillTreeSpeedBonus = bonuses.speedBonus;
    recruit.currentHp = recruit.maxHp.toDouble();
    recruit.currentMp = recruit.maxMp.toDouble();
    heroes.add(recruit);
    if (visitor.mythicId != null) {
      accountMeta.recruitedMythicIds.add(visitor.mythicId!);
      _setMaxDeed(
        'deed_mythics_discovered',
        accountMeta.recruitedMythicIds.length,
      );
    }
    _incrementDeed('deed_heroes_hired', 1);
    if (visitor.rarity.index >= HeroRarity.legendary.index) {
      _incrementDeed('deed_legendaries_hired', 1);
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.heroHired,
        position: innPos.clone(),
        value: visitor.rarity.index,
        text: 'Welcome, ${recruit.name}!',
        entityId: recruit.id,
      ),
    );
    return recruit;
  }

  /// Toggles the 1-slot Pin / Reserve Room lock on [visitorId].
  bool togglePinTavernVisitor(String visitorId) {
    return tavernRecruitment.togglePin(visitorId);
  }

  /// Pays Charter-scaled Treasury gold to manually refresh all unpinned Tavern
  /// visitors. Cost escalates by `refreshCostMultiplier` (`1.5x`) and resets on
  /// the next natural 45–60s rotation. Advances the `0/10` Tavern Buzz pity bar.
  bool refreshTavernVisitors() {
    final RoyalDeedBonuses dBonuses = activeDeedBonuses;
    final int cost = tavernRecruitment.nextManualRefreshCostForCharter(
      charterStarRank,
      discountRatio: dBonuses.tavernRefreshDiscount,
    );
    if (treasuryGold < cost) {
      return false;
    }
    treasuryGold = math.max(0, treasuryGold - cost);
    tavernRecruitment.manualRefresh(
      charterStarRank: charterStarRank,
      buildings: buildings,
      classes: config.classes,
      existingHeroNames: heroes.map((HeroEntity h) => h.name),
      excludedMythicIds: activeMythicIds,
      luckBonus: dBonuses.tavernLuckBonus,
    );
    final Vector2 innPos =
        buildings['inn_cozy_tavern']?.position ?? config.world.townCenter;
    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.tavernRefreshed,
        position: innPos.clone(),
        value: cost,
        text: 'New visitors arrived!',
      ),
    );
    return true;
  }

  /// Returns a user-facing reason if [heroId] cannot currently be retired, or
  /// `null` when cozy retirement is permitted.
  String? retireBlockedReason(String heroId) {
    HeroEntity? hero;
    for (final HeroEntity h in heroes) {
      if (h.id == heroId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      return 'Hero not found';
    }
    if (heroes.length <= 1) {
      return 'Last hero in town';
    }
    if (hero.activeDungeonId != null ||
        hero.state == HeroState.dungeonMuster ||
        hero.state == HeroState.dungeonCombat) {
      return 'On a Dungeon raid';
    }
    return null;
  }

  /// Returns `true` when [heroId] may safely retire to the countryside.
  bool canRetireHero(String heroId) => retireBlockedReason(heroId) == null;

  /// Gracefully retires [heroId], freeing their population slot, vacating any
  /// owned Cottage/Manor back to an empty lot, clearing monster aggro, and
  /// removing them from the Inn Rescue Cart queue.
  bool retireHero(String heroId) {
    if (!canRetireHero(heroId)) {
      return false;
    }
    final int idx = heroes.indexWhere((HeroEntity h) => h.id == heroId);
    if (idx < 0) {
      return false;
    }
    final HeroEntity hero = heroes.removeAt(idx);
    final Vector2 farewellPos = hero.isInsideBuilding
        ? (buildings[hero.insideBuildingId]?.position ?? hero.position)
        : hero.position;

    // Vacate owned Cottage or Manor cleanly.
    bool vacatedHome = false;
    for (final BuildingState b in buildings.values) {
      if (b.kind == BuildingKind.residentialLot && b.ownerHeroId == heroId) {
        b.housingTier = HousingTier.emptyLot;
        b.ownerHeroId = null;
        b.name = 'Hero Residential Lot';
        b.rentTimerSec = 60.0;
        vacatedHome = true;
      }
    }
    if (vacatedHome) {
      layoutVersion += 1;
    }

    // Clear any monster aggro locked onto the departing hero.
    for (final MonsterEntity m in monsters) {
      if (m.targetHeroId == heroId) {
        m.clearAggro();
      }
    }

    // Clean up any pending or active Rescue Cart dispatch for this hero.
    rescueCart.queue.removeWhere((String id) => id == heroId);
    if (rescueCart.targetHeroId == heroId) {
      rescueCart.targetHeroId = null;
      if (rescueCart.state == RescueCartState.dispatchedToHero ||
          rescueCart.state == RescueCartState.returningToInn) {
        final Vector2 innPos =
            buildings['inn_cozy_tavern']?.position ?? config.world.townCenter;
        rescueCart.state = rescueCart.position.distanceTo(innPos) <= 12.0
            ? RescueCartState.idleAtInn
            : RescueCartState.returningToInn;
      }
    }

    _pendingEvents.add(
      SimulationEvent(
        type: SimulationEventType.heroRetired,
        position: farewellPos.clone(),
        text: 'Happy trails from ${hero.name.split(' ').first}!',
        entityId: hero.id,
      ),
    );
    return true;
  }

  void _spawnCampWave(MonsterCamp camp) {
    for (int i = 0; i < camp.spawnCount; i++) {
      _spawnCampMonster(camp, i);
    }
  }

  void _spawnCampMonster(MonsterCamp camp, int slotIndex) {
    final MonsterArchetypeConfig? arch = config.monsters[camp.monsterId];
    if (arch == null) {
      return;
    }
    final double statMult = accountMeta.enemyStatMultiplier;
    final double rewardMult = accountMeta.enemyRewardMultiplier;
    final String displayName = currentBiome.skinNameFor(arch.id, arch.name);
    final int count = math.max(1, camp.spawnCount);
    final double angle =
        ((slotIndex % count) * (math.pi * 2.0 / count)) +
            (_random.nextDouble() - 0.5) * 0.6;
    final double radius = 26.0 + (slotIndex % 3) * 10.0;
    final Vector2 spawnPos = Vector2(
      (camp.position.x + math.cos(angle) * radius)
          .clamp(32.0, config.world.width - 32.0),
      (camp.position.y + math.sin(angle) * radius)
          .clamp(32.0, config.world.height - 32.0),
    );
    monsters.add(
      MonsterEntity(
        id: '${camp.id}_${_nextMonsterSeq++}',
        archetypeId: arch.id,
        campId: camp.id,
        name: displayName,
        level: arch.level,
        maxHp: math.max(1, (arch.maxHp * statMult).round()),
        atk: math.max(1, (arch.atk * statMult).round()),
        def: arch.def,
        moveSpeed: arch.moveSpeedPxPerSec,
        attackInterval: arch.attackIntervalSec,
        xpReward: math.max(1, (arch.xpReward * rewardMult).round()),
        goldDrop: math.max(1, (arch.goldDrop * rewardMult).round()),
        position: spawnPos,
        homePosition: camp.position,
        ring: arch.ring,
        visualScale: arch.visualScale,
        isElite: arch.isElite,
        signatureSkillId: arch.signatureSkillId,
        signatureCooldownSec: arch.signatureCooldownSec,
        attackRangePx: arch.attackRangePx,
        bossShardDropChance: arch.bossShardDropChance,
        bossShardDropCount: arch.bossShardDropCount,
      ),
    );
  }

  void _resolveEntitySeparation(double dt) {
    const double heroHeroMinSep = 28.0;
    const double monsterMonsterMinSep = 32.0;
    const double heroMonsterMinSep = 32.0;
    final double maxHeroSepStep = 56.0 * dt;
    final double pairHeroPushCap = 110.0 * dt;
    final double maxMonsterPush = 180.0 * dt;

    final double cx = config.world.townCenter.x;
    final double cy = config.world.townCenter.y;
    final double minX = config.world.minXForGrid(activeTownGridSize);
    final double maxX = config.world.maxXForGrid(activeTownGridSize);
    final double minY = config.world.minYForGrid(activeTownGridSize);
    final double maxY = config.world.maxYForGrid(activeTownGridSize);

    bool isInGateCorridor(HeroEntity h) {
      final bool nearNsGate = (h.position.x - cx).abs() <= 44.0 &&
          ((h.position.y - minY).abs() <= 60.0 ||
              (h.position.y - maxY).abs() <= 60.0);
      final bool nearEwGate = (h.position.y - cy).abs() <= 44.0 &&
          ((h.position.x - minX).abs() <= 60.0 ||
              (h.position.x - maxX).abs() <= 60.0);
      return nearNsGate || nearEwGate;
    }

    _sepHeroes.clear();
    for (int i = 0; i < heroes.length; i++) {
      final HeroEntity h = heroes[i];
      if (!h.isInsideBuilding && !h.isCarriedByCart && !h.isInDungeon) {
        _sepHeroes.add(h);
      }
    }
    _sepMonsters.clear();
    for (int i = 0; i < monsters.length; i++) {
      final MonsterEntity m = monsters[i];
      if (m.isAlive) {
        _sepMonsters.add(m);
      }
    }

    final int heroCount = _sepHeroes.length;
    final int monsterCount = _sepMonsters.length;
    while (_sepOffsetX.length < heroCount) {
      _sepOffsetX.add(0.0);
      _sepOffsetY.add(0.0);
    }
    for (int i = 0; i < heroCount; i++) {
      _sepOffsetX[i] = 0.0;
      _sepOffsetY[i] = 0.0;
    }

    // Hero vs. Hero accumulation pass (skip separation inside narrow gate
    // archways so entering and exiting heroes never deadlock face-to-face).
    const double townHeroMinSep = 18.0;
    for (int i = 0; i < heroCount; i++) {
      final HeroEntity a = _sepHeroes[i];
      if (isInGateCorridor(a)) {
        continue;
      }
      final bool aInsideTown =
          config.world.isInsideTownForGrid(a.position, activeTownGridSize);
      for (int j = i + 1; j < heroCount; j++) {
        final HeroEntity b = _sepHeroes[j];
        if ((a.isKnockedOut && b.isKnockedOut) || isInGateCorridor(b)) {
          continue;
        }
        final bool eitherInTown = aInsideTown ||
            config.world.isInsideTownForGrid(b.position, activeTownGridSize);
        final double minSep = eitherInTown ? townHeroMinSep : heroHeroMinSep;
        final double dx = b.position.x - a.position.x;
        final double dy = b.position.y - a.position.y;
        final double dist = math.sqrt(dx * dx + dy * dy);
        if (dist >= minSep) {
          continue;
        }

        final double nx;
        final double ny;
        if (dist <= 1e-3) {
          final double tieAngle = (i + 1) * 1.7 + j * 0.9;
          nx = math.cos(tieAngle);
          ny = math.sin(tieAngle);
        } else {
          nx = dx / dist;
          ny = dy / dist;
        }

        final double shareA =
            a.isKnockedOut ? 0.0 : (b.isKnockedOut ? 1.0 : 0.5);
        final double shareB =
            b.isKnockedOut ? 0.0 : (a.isKnockedOut ? 1.0 : 0.5);
        final double overlap = minSep - dist;

        if (eitherInTown) {
          final double aVelLen = a.velocity.length;
          final double bVelLen = b.velocity.length;
          final bool aMoving = !a.isKnockedOut && aVelLen > 5.0;
          final bool bMoving = !b.isKnockedOut && bVelLen > 5.0;

          if (aMoving && bMoving) {
            final double uAx = a.velocity.x / aVelLen;
            final double uAy = a.velocity.y / aVelLen;
            final double uBx = b.velocity.x / bVelLen;
            final double uBy = b.velocity.y / bVelLen;
            final double sameDirDot = uAx * uBx + uAy * uBy;
            if (sameDirDot < 0.5) {
              // Crossing at an intersection or passing head-on in narrow
              // lanes/stoops: apply zero radial pushback and only a gentle
              // strictly perpendicular keep-right sidestep.
              final double lat = math.min(overlap, 20.0 * dt) * 0.5;
              _sepOffsetX[i] += -uAy * lat;
              _sepOffsetY[i] += uAx * lat;
              _sepOffsetX[j] += -uBy * lat;
              _sepOffsetY[j] += uBx * lat;
            } else {
              final double pushMag = math.min(overlap, 42.0 * dt);
              _sepOffsetX[i] -= nx * pushMag * 0.5;
              _sepOffsetY[i] -= ny * pushMag * 0.5;
              _sepOffsetX[j] += nx * pushMag * 0.5;
              _sepOffsetY[j] += ny * pushMag * 0.5;
            }
          } else if (aMoving || bMoving) {
            final int moverIdx = aMoving ? i : j;
            final int stillIdx = aMoving ? j : i;
            final HeroEntity mover = aMoving ? a : b;
            final HeroEntity still = aMoving ? b : a;
            final double moverVelLen = aMoving ? aVelLen : bVelLen;
            final double uX = mover.velocity.x / moverVelLen;
            final double uY = mover.velocity.y / moverVelLen;
            final double lat = math.min(overlap, 16.0 * dt) * 0.5;
            _sepOffsetX[moverIdx] += -uY * lat;
            _sepOffsetY[moverIdx] += uX * lat;
            if (!still.isKnockedOut) {
              final double stillPush = math.min(overlap, 28.0 * dt);
              final double sign = aMoving ? 1.0 : -1.0;
              _sepOffsetX[stillIdx] += nx * stillPush * sign;
              _sepOffsetY[stillIdx] += ny * stillPush * sign;
            }
          } else {
            final double pushMag = math.min(overlap, 28.0 * dt);
            _sepOffsetX[i] -= nx * pushMag * shareA;
            _sepOffsetY[i] -= ny * pushMag * shareA;
            _sepOffsetX[j] += nx * pushMag * shareB;
            _sepOffsetY[j] += ny * pushMag * shareB;
          }
          continue;
        }

        final double pushMag = math.min(overlap, pairHeroPushCap);

        _sepOffsetX[i] -= nx * pushMag * shareA;
        _sepOffsetY[i] -= ny * pushMag * shareA;
        _sepOffsetX[j] += nx * pushMag * shareB;
        _sepOffsetY[j] += ny * pushMag * shareB;

        // Keep-right passing sidestep: when heroes are closing on each other,
        // nudge each onto opposite sides of the avenue/lane instead of
        // symmetrically stalling head-on.
        final double closing = (a.velocity.x - b.velocity.x) * nx +
            (a.velocity.y - b.velocity.y) * ny;
        if (closing > 4.0) {
          final double tx = ny;
          final double ty = -nx;
          final double tangentMag = pushMag * 0.9;
          _sepOffsetX[i] -= tx * tangentMag * shareA;
          _sepOffsetY[i] -= ty * tangentMag * shareA;
          _sepOffsetX[j] += tx * tangentMag * shareB;
          _sepOffsetY[j] += ty * tangentMag * shareB;
        }
      }
    }

    // Hero application pass: strip any backward component while actively moving
    // so friendly crowds steer laterally instead of halting forward progress.
    for (int i = 0; i < heroCount; i++) {
      final HeroEntity h = _sepHeroes[i];
      if (h.isKnockedOut) {
        continue;
      }
      double sx = _sepOffsetX[i];
      double sy = _sepOffsetY[i];
      if (sx * sx + sy * sy <= 1e-10) {
        continue;
      }
      final double velLen = h.velocity.length;
      if (velLen > 5.0) {
        final double ux = h.velocity.x / velLen;
        final double uy = h.velocity.y / velLen;
        final double dot = sx * ux + sy * uy;
        if (dot < 0.0) {
          sx -= dot * ux;
          sy -= dot * uy;
          final double redirect = (-dot) * 0.45;
          sx += -uy * redirect;
          sy += ux * redirect;
        }
      }
      final double cap = (velLen > 5.0 &&
              config.world.isInsideTownForGrid(h.position, activeTownGridSize))
          ? 24.0 * dt
          : maxHeroSepStep;
      final double mag = math.sqrt(sx * sx + sy * sy);
      if (mag > cap && mag > 1e-9) {
        final double scale = cap / mag;
        sx *= scale;
        sy *= scale;
      }
      _applyClampedOffset(h.position, sx, sy);
    }

    // Monster vs. Monster
    for (int i = 0; i < monsterCount; i++) {
      for (int j = i + 1; j < monsterCount; j++) {
        _separatePair(
          _sepMonsters[i].position,
          _sepMonsters[j].position,
          minDist: monsterMonsterMinSep,
          maxPush: maxMonsterPush,
          shareA: 0.5,
          shareB: 0.5,
          tieAngle: (i + 2) * 1.3 + j * 1.1,
        );
      }
    }

    // Hero vs. Monster (keeps melee units cleanly face-to-face inside 46px
    // range while preventing monsters from body-blocking fleeing heroes).
    for (int i = 0; i < heroCount; i++) {
      final HeroEntity h = _sepHeroes[i];
      final double shareH;
      final double shareM;
      if (h.isKnockedOut) {
        shareH = 0.0;
        shareM = 1.0;
      } else if (h.state == HeroState.patrolHunt) {
        shareH = 0.5;
        shareM = 0.5;
      } else {
        shareH = 0.0;
        shareM = 0.5;
      }
      for (int j = 0; j < monsterCount; j++) {
        final MonsterEntity m = _sepMonsters[j];
        _separatePair(
          h.position,
          m.position,
          minDist: heroMonsterMinSep,
          maxPush: maxMonsterPush,
          shareA: shareH,
          shareB: shareM,
          tieAngle: (i + 1) * 2.1 + j * 0.7,
        );
      }
    }
  }

  void _separatePair(
    Vector2 posA,
    Vector2 posB, {
    required double minDist,
    required double maxPush,
    required double shareA,
    required double shareB,
    required double tieAngle,
  }) {
    final double dx = posB.x - posA.x;
    final double dy = posB.y - posA.y;
    final double dist = math.sqrt(dx * dx + dy * dy);
    if (dist >= minDist) {
      return;
    }

    final double nx;
    final double ny;
    if (dist <= 1e-3) {
      nx = math.cos(tieAngle);
      ny = math.sin(tieAngle);
    } else {
      nx = dx / dist;
      ny = dy / dist;
    }

    final double overlap = minDist - dist;
    final double totalPush = math.min(overlap, maxPush);
    if (shareA > 0.0) {
      _applyClampedOffset(posA, -nx * totalPush * shareA, -ny * totalPush * shareA);
    }
    if (shareB > 0.0) {
      _applyClampedOffset(posB, nx * totalPush * shareB, ny * totalPush * shareB);
    }
  }

  void _applyClampedOffset(Vector2 pos, double ox, double oy) {
    final Vector2 desired = Vector2(pos.x + ox, pos.y + oy);
    final Vector2 safe = TownNavigation.resolveWallCollision(
      prevPos: pos,
      desiredPos: desired,
      world: config.world,
      gridSize: activeTownGridSize,
      allowGatePassage: false,
    );
    final bool wasInsideTown =
        config.world.isInsideTownForGrid(pos, activeTownGridSize);
    final bool isInsideTown =
        config.world.isInsideTownForGrid(safe, activeTownGridSize);
    if (isInsideTown != wasInsideTown) {
      return;
    }
    if (isInsideTown) {
      final double cx = config.world.townCenter.x;
      final double cy = config.world.townCenter.y;
      final bool wasInWell =
          (pos.x - cx).abs() < 22.0 && (pos.y - cy).abs() < 22.0;
      final bool isInWell =
          (safe.x - cx).abs() < 22.0 && (safe.y - cy).abs() < 22.0;
      if (!wasInWell && isInWell) {
        return;
      }
    }
    pos.x = safe.x;
    pos.y = safe.y;
  }
}
