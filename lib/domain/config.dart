import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';

/// Core simulation tuning parameters loaded from `v01_config.json`.
class SimulationRulesConfig {
  /// Creates simulation rules config.
  const SimulationRulesConfig({
    required this.startingTreasuryGold,
    required this.baseSalesTaxCut,
    required this.xpCurveBase,
    required this.xpCurveExponent,
    required this.bagReturnThresholdGold,
    required this.hotCocoaRecoveryFee,
    required this.baseNapSecondsPerLevel,
    required this.rescueCartSpeedPxPerSec,
    required this.bountyFlagCost,
    required this.bountyBonusReward,
  });

  final int startingTreasuryGold;
  final double baseSalesTaxCut;
  final int xpCurveBase;
  final double xpCurveExponent;
  final int bagReturnThresholdGold;
  final int hotCocoaRecoveryFee;
  final double baseNapSecondsPerLevel;
  final double rescueCartSpeedPxPerSec;
  final int bountyFlagCost;
  final int bountyBonusReward;
}

/// Unified `1600 x 1600` world geometry and camera bounds config.
class WorldConfig {
  /// Creates world geometry config.
  const WorldConfig({
    required this.width,
    required this.height,
    required this.townCenter,
    required this.townGridSize,
    required this.tileSize,
    required this.southGate,
    required this.eastGate,
    required this.cameraStart,
    required this.minZoom,
    required this.maxZoom,
  });

  final double width;
  final double height;
  final Vector2 townCenter;
  final int townGridSize;
  final double tileSize;
  final Vector2 southGate;
  final Vector2 eastGate;
  final Vector2 cameraStart;
  final double minZoom;
  final double maxZoom;

  /// Half-width of the walled town enclosure in logical units.
  double get townHalfExtent => (townGridSize * tileSize) / 2.0;

  /// Minimum X coordinate of the town enclosure.
  double get townMinX => townCenter.x - townHalfExtent;

  /// Maximum X coordinate of the town enclosure.
  double get townMaxX => townCenter.x + townHalfExtent;

  /// Minimum Y coordinate of the town enclosure.
  double get townMinY => townCenter.y - townHalfExtent;

  /// Maximum Y coordinate of the town enclosure.
  double get townMaxY => townCenter.y + townHalfExtent;

  /// Returns `true` when [point] lies inside the walled town interior.
  bool isInsideTown(Vector2 point) {
    return point.x >= townMinX &&
        point.x <= townMaxX &&
        point.y >= townMinY &&
        point.y <= townMaxY;
  }
}

/// Building blueprint configuration.
class BuildingConfig {
  /// Creates a building blueprint config.
  const BuildingConfig({
    required this.id,
    required this.name,
    required this.footprintWidthTiles,
    required this.footprintHeightTiles,
    required this.position,
    required this.upgradeId,
    required this.upgradeName,
    required this.upgradeDescription,
    required this.upgradeBaseCost,
    required this.upgradeCostMultiplier,
    required this.upgradeBonusPerLevel,
    this.guildClass,
  });

  final String id;
  final String name;
  final int footprintWidthTiles;
  final int footprintHeightTiles;
  final Vector2 position;
  final HeroRole? guildClass;
  final String upgradeId;
  final String upgradeName;
  final String upgradeDescription;
  final int upgradeBaseCost;
  final double upgradeCostMultiplier;
  final double upgradeBonusPerLevel;

  /// Instantiates a mutable [BuildingState] from this config.
  BuildingState toState() {
    return BuildingState(
      id: id,
      name: name,
      footprintWidthTiles: footprintWidthTiles,
      footprintHeightTiles: footprintHeightTiles,
      position: position.clone(),
      guildClass: guildClass,
      upgradeId: upgradeId,
      upgradeName: upgradeName,
      upgradeDescription: upgradeDescription,
      upgradeBaseCost: upgradeBaseCost,
      upgradeCostMultiplier: upgradeCostMultiplier,
      upgradeBonusPerLevel: upgradeBonusPerLevel,
    );
  }
}

/// Base class tuning profile loaded from `v01_config.json`.
class HeroClassConfig {
  /// Creates a hero class profile.
  const HeroClassConfig({
    required this.role,
    required this.displayName,
    required this.aiRole,
    required this.baseHp,
    required this.baseMp,
    required this.baseAtk,
    required this.baseDef,
    required this.moveSpeedPxPerSec,
    required this.attackRangePx,
    required this.kiteMinDistancePx,
    required this.attackIntervalSec,
    required this.potionHpThreshold,
    required this.fleeHpThreshold,
    required this.maxPotions,
  });

  final HeroRole role;
  final String displayName;
  final CombatAiRole aiRole;
  final int baseHp;
  final int baseMp;
  final int baseAtk;
  final int baseDef;
  final double moveSpeedPxPerSec;
  final double attackRangePx;
  final double kiteMinDistancePx;
  final double attackIntervalSec;
  final double potionHpThreshold;
  final double fleeHpThreshold;
  final int maxPotions;
}

/// Starting hero roster entry loaded from `v01_config.json`.
class StartingHeroConfig {
  /// Creates a starting hero config entry.
  const StartingHeroConfig({
    required this.id,
    required this.name,
    required this.heroClass,
    required this.level,
    required this.pocketGold,
    required this.trait,
  });

  final String id;
  final String name;
  final HeroRole heroClass;
  final int level;
  final int pocketGold;
  final PersonalityTrait trait;
}

/// Monster archetype definition loaded from `v01_config.json`.
class MonsterArchetypeConfig {
  /// Creates a monster archetype config.
  const MonsterArchetypeConfig({
    required this.id,
    required this.name,
    required this.level,
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.moveSpeedPxPerSec,
    required this.attackIntervalSec,
    required this.xpReward,
    required this.goldDrop,
  });

  final String id;
  final String name;
  final int level;
  final int maxHp;
  final int atk;
  final int def;
  final double moveSpeedPxPerSec;
  final double attackIntervalSec;
  final int xpReward;
  final int goldDrop;
}

/// Monster camp placement and respawn config.
class MonsterCampConfig {
  /// Creates a monster camp config.
  const MonsterCampConfig({
    required this.id,
    required this.monsterId,
    required this.position,
    required this.spawnCount,
    required this.respawnDelaySec,
  });

  final String id;
  final String monsterId;
  final Vector2 position;
  final int spawnCount;
  final double respawnDelaySec;
}

/// Strongly-typed, schema-validated configuration for Herding Heroes v0.1.
class GameConfig {
  /// Creates a validated game configuration.
  const GameConfig({
    required this.version,
    required this.simulation,
    required this.world,
    required this.buildings,
    required this.classes,
    required this.startingHeroes,
    required this.items,
    required this.skills,
    required this.monsters,
    required this.monsterCamps,
  });

  final String version;
  final SimulationRulesConfig simulation;
  final WorldConfig world;
  final List<BuildingConfig> buildings;
  final Map<HeroRole, HeroClassConfig> classes;
  final List<StartingHeroConfig> startingHeroes;
  final List<ItemDefinition> items;
  final List<SkillDefinition> skills;
  final Map<String, MonsterArchetypeConfig> monsters;
  final List<MonsterCampConfig> monsterCamps;

  /// Parses and validates a JSON string from `assets/data/v01_config.json`.
  factory GameConfig.fromJsonString(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Root v01_config.json must be a JSON object.');
    }
    return GameConfig.fromJson(decoded);
  }

  /// Parses and validates a decoded JSON map, clamping numeric bounds safely.
  factory GameConfig.fromJson(Map<String, Object?> json) {
    final String version = _reqString(json, 'version');
    final Map<String, Object?> simMap = _reqMap(json, 'simulation');
    final Map<String, Object?> worldMap = _reqMap(json, 'world');

    final double minZoom = _reqDouble(worldMap, 'minZoom', min: 0.25, max: 1.5);
    final double maxZoom =
        _reqDouble(worldMap, 'maxZoom', min: minZoom, max: 4.0);

    final SimulationRulesConfig simulation = SimulationRulesConfig(
      startingTreasuryGold: _reqInt(simMap, 'startingTreasuryGold', min: 0),
      baseSalesTaxCut: _reqDouble(simMap, 'baseSalesTaxCut', min: 0.0, max: 0.9),
      xpCurveBase: _reqInt(simMap, 'xpCurveBase', min: 1),
      xpCurveExponent: _reqDouble(simMap, 'xpCurveExponent', min: 1.0, max: 5.0),
      bagReturnThresholdGold:
          _reqInt(simMap, 'bagReturnThresholdGold', min: 1),
      hotCocoaRecoveryFee: _reqInt(simMap, 'hotCocoaRecoveryFee', min: 0),
      baseNapSecondsPerLevel:
          _reqDouble(simMap, 'baseNapSecondsPerLevel', min: 0.5, max: 120.0),
      rescueCartSpeedPxPerSec:
          _reqDouble(simMap, 'rescueCartSpeedPxPerSec', min: 20.0, max: 2000.0),
      bountyFlagCost: _reqInt(simMap, 'bountyFlagCost', min: 0),
      bountyBonusReward: _reqInt(simMap, 'bountyBonusReward', min: 0),
    );

    final WorldConfig world = WorldConfig(
      width: _reqDouble(worldMap, 'width', min: 256.0, max: 10000.0),
      height: _reqDouble(worldMap, 'height', min: 256.0, max: 10000.0),
      townCenter: _reqVector2(worldMap, 'townCenter'),
      townGridSize: _reqInt(worldMap, 'townGridSize', min: 2, max: 64),
      tileSize: _reqDouble(worldMap, 'tileSize', min: 16.0, max: 256.0),
      southGate: _reqVector2(worldMap, 'southGate'),
      eastGate: _reqVector2(worldMap, 'eastGate'),
      cameraStart: _reqVector2(worldMap, 'cameraStart'),
      minZoom: minZoom,
      maxZoom: maxZoom,
    );

    final List<BuildingConfig> buildings = _reqList(json, 'buildings')
        .map(_parseBuilding)
        .toList(growable: false);

    final Map<String, Object?> classesMap = _reqMap(json, 'classes');
    final Map<HeroRole, HeroClassConfig> classes = <HeroRole, HeroClassConfig>{};
    for (final MapEntry<String, Object?> entry in classesMap.entries) {
      final HeroRole role = _parseHeroRole(entry.key);
      final Map<String, Object?> clsMap = _asMap(entry.value, 'classes.${entry.key}');
      classes[role] = HeroClassConfig(
        role: role,
        displayName: _reqString(clsMap, 'displayName'),
        aiRole: _parseAiRole(_reqString(clsMap, 'aiRole')),
        baseHp: _reqInt(clsMap, 'baseHp', min: 1),
        baseMp: _reqInt(clsMap, 'baseMp', min: 0),
        baseAtk: _reqInt(clsMap, 'baseAtk', min: 1),
        baseDef: _reqInt(clsMap, 'baseDef', min: 0),
        moveSpeedPxPerSec:
            _reqDouble(clsMap, 'moveSpeedPxPerSec', min: 10.0, max: 1000.0),
        attackRangePx:
            _reqDouble(clsMap, 'attackRangePx', min: 10.0, max: 1000.0),
        kiteMinDistancePx:
            _optDouble(clsMap, 'kiteMinDistancePx', defaultValue: 0.0, min: 0.0),
        attackIntervalSec:
            _reqDouble(clsMap, 'attackIntervalSec', min: 0.1, max: 10.0),
        potionHpThreshold:
            _reqDouble(clsMap, 'potionHpThreshold', min: 0.0, max: 0.99),
        fleeHpThreshold:
            _reqDouble(clsMap, 'fleeHpThreshold', min: 0.0, max: 0.99),
        maxPotions: _reqInt(clsMap, 'maxPotions', min: 0, max: 20),
      );
    }

    final List<StartingHeroConfig> startingHeroes = _reqList(json, 'startingHeroes')
        .map((Object? item) {
      final Map<String, Object?> m = _asMap(item, 'startingHeroes[]');
      return StartingHeroConfig(
        id: _reqString(m, 'id'),
        name: _reqString(m, 'name'),
        heroClass: _parseHeroRole(_reqString(m, 'heroClass')),
        level: _reqInt(m, 'level', min: 1, max: 99),
        pocketGold: _reqInt(m, 'pocketGold', min: 0),
        trait: _parseTrait(_reqString(m, 'trait')),
      );
    }).toList(growable: false);

    final List<ItemDefinition> items =
        _reqList(json, 'items').map(_parseItem).toList(growable: false);
    final List<SkillDefinition> skills =
        _reqList(json, 'skills').map(_parseSkill).toList(growable: false);

    final Map<String, Object?> monstersMap = _reqMap(json, 'monsters');
    final Map<String, MonsterArchetypeConfig> monsters =
        <String, MonsterArchetypeConfig>{};
    for (final MapEntry<String, Object?> entry in monstersMap.entries) {
      final Map<String, Object?> m = _asMap(entry.value, 'monsters.${entry.key}');
      monsters[entry.key] = MonsterArchetypeConfig(
        id: entry.key,
        name: _reqString(m, 'name'),
        level: _reqInt(m, 'level', min: 1, max: 99),
        maxHp: _reqInt(m, 'maxHp', min: 1),
        atk: _reqInt(m, 'atk', min: 0),
        def: _reqInt(m, 'def', min: 0),
        moveSpeedPxPerSec:
            _reqDouble(m, 'moveSpeedPxPerSec', min: 5.0, max: 1000.0),
        attackIntervalSec:
            _reqDouble(m, 'attackIntervalSec', min: 0.1, max: 10.0),
        xpReward: _reqInt(m, 'xpReward', min: 0),
        goldDrop: _reqInt(m, 'goldDrop', min: 0),
      );
    }

    final List<MonsterCampConfig> camps = _reqList(json, 'monsterCamps')
        .map((Object? item) {
      final Map<String, Object?> m = _asMap(item, 'monsterCamps[]');
      final String monsterId = _reqString(m, 'monsterId');
      if (!monsters.containsKey(monsterId)) {
        throw FormatException('Unknown monsterId "$monsterId" in monsterCamps.');
      }
      return MonsterCampConfig(
        id: _reqString(m, 'id'),
        monsterId: monsterId,
        position: _reqVector2(m, 'position'),
        spawnCount: _reqInt(m, 'spawnCount', min: 1, max: 20),
        respawnDelaySec:
            _reqDouble(m, 'respawnDelaySec', min: 0.5, max: 600.0),
      );
    }).toList(growable: false);

    return GameConfig(
      version: version,
      simulation: simulation,
      world: world,
      buildings: buildings,
      classes: classes,
      startingHeroes: startingHeroes,
      items: items,
      skills: skills,
      monsters: monsters,
      monsterCamps: camps,
    );
  }

  /// Built-in default v0.1 configuration matching `assets/data/v01_config.json`.
  factory GameConfig.defaultV01() {
    return GameConfig(
      version: '0.1.0',
      simulation: const SimulationRulesConfig(
        startingTreasuryGold: 250,
        baseSalesTaxCut: 0.25,
        xpCurveBase: 100,
        xpCurveExponent: 1.65,
        bagReturnThresholdGold: 60,
        hotCocoaRecoveryFee: 5,
        baseNapSecondsPerLevel: 10.0,
        rescueCartSpeedPxPerSec: 180.0,
        bountyFlagCost: 25,
        bountyBonusReward: 25,
      ),
      world: WorldConfig(
        width: 1600.0,
        height: 1600.0,
        townCenter: Vector2(800.0, 800.0),
        townGridSize: 8,
        tileSize: 64.0,
        southGate: Vector2(800.0, 1056.0),
        eastGate: Vector2(1056.0, 800.0),
        cameraStart: Vector2(800.0, 1000.0),
        minZoom: 0.6,
        maxZoom: 1.8,
      ),
      buildings: <BuildingConfig>[
        BuildingConfig(
          id: 'inn_cozy_tavern',
          name: 'Inn & Cozy Tavern',
          footprintWidthTiles: 3,
          footprintHeightTiles: 3,
          position: Vector2(672.0, 672.0),
          upgradeId: 'cozy_beds',
          upgradeName: 'Cozy Beds',
          upgradeDescription: '+0.5% HP/MP & knockout recovery speed per level',
          upgradeBaseCost: 40,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'weapon_smithy',
          name: 'Weapon & Armor Smithy',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(672.0, 928.0),
          upgradeId: 'master_anvil',
          upgradeName: 'Master Anvil',
          upgradeDescription: '+0.5% shop sales tax cut per level',
          upgradeBaseCost: 50,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'apothecary',
          name: 'Alchemy Apothecary',
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(928.0, 672.0),
          upgradeId: 'potent_distilling',
          upgradeName: 'Potent Distilling',
          upgradeDescription: '+0.5% potion healing potency per level',
          upgradeBaseCost: 45,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'warriors_hall',
          name: "Warrior's Hall",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(928.0, 864.0),
          guildClass: HeroRole.squire,
          upgradeId: 'shield_drills',
          upgradeName: 'Shield Drills',
          upgradeDescription: '+0.5% warrior skill potency per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
        BuildingConfig(
          id: 'mages_tower',
          name: "Mage's Tower",
          footprintWidthTiles: 2,
          footprintHeightTiles: 2,
          position: Vector2(928.0, 992.0),
          guildClass: HeroRole.apprentice,
          upgradeId: 'mana_condenser',
          upgradeName: 'Mana Condenser',
          upgradeDescription: '+0.5% spell damage per level',
          upgradeBaseCost: 55,
          upgradeCostMultiplier: 1.12,
          upgradeBonusPerLevel: 0.005,
        ),
      ],
      classes: const <HeroRole, HeroClassConfig>{
        HeroRole.squire: HeroClassConfig(
          role: HeroRole.squire,
          displayName: 'Squire',
          aiRole: CombatAiRole.frontlineVanguard,
          baseHp: 120,
          baseMp: 30,
          baseAtk: 12,
          baseDef: 5,
          moveSpeedPxPerSec: 85.0,
          attackRangePx: 48.0,
          kiteMinDistancePx: 0.0,
          attackIntervalSec: 1.2,
          potionHpThreshold: 0.40,
          fleeHpThreshold: 0.20,
          maxPotions: 2,
        ),
        HeroRole.apprentice: HeroClassConfig(
          role: HeroRole.apprentice,
          displayName: 'Apprentice',
          aiRole: CombatAiRole.backlineStriker,
          baseHp: 75,
          baseMp: 60,
          baseAtk: 15,
          baseDef: 2,
          moveSpeedPxPerSec: 80.0,
          attackRangePx: 192.0,
          kiteMinDistancePx: 72.0,
          attackIntervalSec: 1.4,
          potionHpThreshold: 0.50,
          fleeHpThreshold: 0.30,
          maxPotions: 2,
        ),
      },
      startingHeroes: const <StartingHeroConfig>[
        StartingHeroConfig(
          id: 'hero_1',
          name: 'Gerald the Bold',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.overconfident,
        ),
        StartingHeroConfig(
          id: 'hero_2',
          name: 'Bramwell Coppercoin',
          heroClass: HeroRole.squire,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.pennyPincher,
        ),
        StartingHeroConfig(
          id: 'hero_3',
          name: 'Pippa Sparkwhistle',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.dramaQueen,
        ),
        StartingHeroConfig(
          id: 'hero_4',
          name: 'Toby Crumbcatcher',
          heroClass: HeroRole.apprentice,
          level: 1,
          pocketGold: 35,
          trait: PersonalityTrait.foodie,
        ),
      ],
      items: const <ItemDefinition>[
        ItemDefinition(
          id: 'potion_minor_hp',
          name: 'Minor Health Vial',
          type: ItemType.consumable,
          buildingId: 'apothecary',
          classReq: null,
          minLevel: 1,
          price: 15,
          healAmount: 40,
        ),
        ItemDefinition(
          id: 'wpn_bronze_sword',
          name: 'Bronze Sword',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 1,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'wpn_oak_staff',
          name: 'Oak Staff',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 1,
          price: 45,
          atkBonus: 4,
        ),
        ItemDefinition(
          id: 'arm_bronze_buckler',
          name: 'Bronze Buckler',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 2,
          price: 65,
          hpBonus: 25,
          defBonus: 2,
        ),
        ItemDefinition(
          id: 'arm_apprentice_robe',
          name: 'Apprentice Robe',
          type: ItemType.armor,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 2,
          price: 65,
          hpBonus: 15,
          defBonus: 1,
          mpBonus: 10,
        ),
        ItemDefinition(
          id: 'wpn_reinf_blade',
          name: 'Reinforced Blade',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.squire,
          minLevel: 4,
          price: 140,
          atkBonus: 9,
        ),
        ItemDefinition(
          id: 'wpn_runed_wand',
          name: 'Runed Wand',
          type: ItemType.weapon,
          buildingId: 'weapon_smithy',
          classReq: HeroRole.apprentice,
          minLevel: 4,
          price: 140,
          atkBonus: 9,
        ),
      ],
      skills: SkillCatalog.all,
      monsters: const <String, MonsterArchetypeConfig>{
        'forest_slime': MonsterArchetypeConfig(
          id: 'forest_slime',
          name: 'Forest Slime',
          level: 1,
          maxHp: 45,
          atk: 6,
          def: 1,
          moveSpeedPxPerSec: 40.0,
          attackIntervalSec: 1.2,
          xpReward: 18,
          goldDrop: 10,
        ),
        'thorn_goblin': MonsterArchetypeConfig(
          id: 'thorn_goblin',
          name: 'Thorn Goblin',
          level: 3,
          maxHp: 65,
          atk: 10,
          def: 2,
          moveSpeedPxPerSec: 55.0,
          attackIntervalSec: 1.5,
          xpReward: 32,
          goldDrop: 18,
        ),
        'timber_wolf': MonsterArchetypeConfig(
          id: 'timber_wolf',
          name: 'Wild Timber Wolf',
          level: 5,
          maxHp: 110,
          atk: 16,
          def: 4,
          moveSpeedPxPerSec: 75.0,
          attackIntervalSec: 1.0,
          xpReward: 55,
          goldDrop: 28,
        ),
      },
      monsterCamps: <MonsterCampConfig>[
        MonsterCampConfig(
          id: 'camp_slimes_1',
          monsterId: 'forest_slime',
          position: Vector2(650.0, 1250.0),
          spawnCount: 2,
          respawnDelaySec: 8.0,
        ),
        MonsterCampConfig(
          id: 'camp_goblins_1',
          monsterId: 'thorn_goblin',
          position: Vector2(950.0, 1250.0),
          spawnCount: 2,
          respawnDelaySec: 12.0,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_nw',
          monsterId: 'timber_wolf',
          position: Vector2(300.0, 300.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
        ),
        MonsterCampConfig(
          id: 'camp_wolves_se',
          monsterId: 'timber_wolf',
          position: Vector2(1300.0, 1300.0),
          spawnCount: 2,
          respawnDelaySec: 18.0,
        ),
      ],
    );
  }

  static BuildingConfig _parseBuilding(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'buildings[]');
    final Map<String, Object?> fp = _reqMap(m, 'footprintTiles');
    final Map<String, Object?> upg = _reqMap(m, 'microUpgrade');
    final Object? guildRaw = m['guildClass'];
    return BuildingConfig(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      footprintWidthTiles: _reqInt(fp, 'width', min: 1, max: 8),
      footprintHeightTiles: _reqInt(fp, 'height', min: 1, max: 8),
      position: _reqVector2(m, 'position'),
      guildClass: guildRaw is String ? _parseHeroRole(guildRaw) : null,
      upgradeId: _reqString(upg, 'id'),
      upgradeName: _reqString(upg, 'name'),
      upgradeDescription: _reqString(upg, 'description'),
      upgradeBaseCost: _reqInt(upg, 'baseCost', min: 1),
      upgradeCostMultiplier:
          _reqDouble(upg, 'costMultiplier', min: 1.0, max: 5.0),
      upgradeBonusPerLevel:
          _reqDouble(upg, 'bonusPerLevel', min: 0.0, max: 1.0),
    );
  }

  static ItemDefinition _parseItem(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'items[]');
    final Object? classRaw = m['classReq'];
    return ItemDefinition(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      type: _parseItemType(_reqString(m, 'type')),
      buildingId: _reqString(m, 'buildingId'),
      classReq: classRaw is String ? _parseHeroRole(classRaw) : null,
      minLevel: _reqInt(m, 'minLevel', min: 1, max: 99),
      price: _reqInt(m, 'price', min: 0),
      healAmount: _optInt(m, 'healAmount', defaultValue: 0, min: 0),
      atkBonus: _optInt(m, 'atkBonus', defaultValue: 0, min: 0),
      hpBonus: _optInt(m, 'hpBonus', defaultValue: 0, min: 0),
      defBonus: _optInt(m, 'defBonus', defaultValue: 0, min: 0),
      mpBonus: _optInt(m, 'mpBonus', defaultValue: 0, min: 0),
    );
  }

  static SkillDefinition _parseSkill(Object? raw) {
    final Map<String, Object?> m = _asMap(raw, 'skills[]');
    return SkillDefinition(
      id: _reqString(m, 'id'),
      name: _reqString(m, 'name'),
      buildingId: _reqString(m, 'buildingId'),
      classReq: _parseHeroRole(_reqString(m, 'classReq')),
      researchCost: _reqInt(m, 'researchCost', min: 0),
      heroBuyCost: _reqInt(m, 'heroBuyCost', min: 0),
      minLevel: _reqInt(m, 'minLevel', min: 1, max: 99),
      cooldownSec: _reqDouble(m, 'cooldownSec', min: 0.1, max: 120.0),
      durationSec: _reqDouble(m, 'durationSec', min: 0.0, max: 120.0),
      damageReduction:
          _optDouble(m, 'damageReduction', defaultValue: 0.0, min: 0.0, max: 0.9),
      atkMultiplier:
          _optDouble(m, 'atkMultiplier', defaultValue: 0.0, min: 0.0, max: 20.0),
      aoeRadiusPx:
          _optDouble(m, 'aoeRadiusPx', defaultValue: 0.0, min: 0.0, max: 500.0),
      slowMultiplier:
          _optDouble(m, 'slowMultiplier', defaultValue: 0.0, min: 0.0, max: 0.9),
    );
  }

  static HeroRole _parseHeroRole(String raw) {
    return switch (raw) {
      'squire' => HeroRole.squire,
      'apprentice' => HeroRole.apprentice,
      _ => throw FormatException('Unknown HeroRole "$raw".'),
    };
  }

  static CombatAiRole _parseAiRole(String raw) {
    return switch (raw) {
      'frontlineVanguard' => CombatAiRole.frontlineVanguard,
      'backlineStriker' => CombatAiRole.backlineStriker,
      _ => throw FormatException('Unknown CombatAiRole "$raw".'),
    };
  }

  static PersonalityTrait _parseTrait(String raw) {
    return switch (raw) {
      'pennyPincher' => PersonalityTrait.pennyPincher,
      'dramaQueen' => PersonalityTrait.dramaQueen,
      'overconfident' => PersonalityTrait.overconfident,
      'foodie' => PersonalityTrait.foodie,
      _ => throw FormatException('Unknown PersonalityTrait "$raw".'),
    };
  }

  static ItemType _parseItemType(String raw) {
    return switch (raw) {
      'consumable' => ItemType.consumable,
      'weapon' => ItemType.weapon,
      'armor' => ItemType.armor,
      _ => throw FormatException('Unknown ItemType "$raw".'),
    };
  }

  static Map<String, Object?> _reqMap(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    return _asMap(value, key);
  }

  static Map<String, Object?> _asMap(Object? value, String label) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw FormatException('Expected object for "$label".');
  }

  static List<Object?> _reqList(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    if (value is List<Object?>) {
      return value;
    }
    throw FormatException('Expected list for "$key".');
  }

  static String _reqString(Map<String, Object?> parent, String key) {
    final Object? value = parent[key];
    if (value is String && value.isNotEmpty) {
      return value;
    }
    throw FormatException('Expected non-empty string for "$key".');
  }

  static int _reqInt(
    Map<String, Object?> parent,
    String key, {
    int? min,
    int? max,
  }) {
    final Object? value = parent[key];
    if (value is! num) {
      throw FormatException('Expected integer for "$key".');
    }
    int result = value.round();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static int _optInt(
    Map<String, Object?> parent,
    String key, {
    required int defaultValue,
    int? min,
  }) {
    final Object? value = parent[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is! num) {
      throw FormatException('Expected integer for "$key".');
    }
    final int parsed = value.round();
    return min != null ? math.max(min, parsed) : parsed;
  }

  static double _reqDouble(
    Map<String, Object?> parent,
    String key, {
    double? min,
    double? max,
  }) {
    final Object? value = parent[key];
    if (value is! num) {
      throw FormatException('Expected number for "$key".');
    }
    double result = value.toDouble();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static double _optDouble(
    Map<String, Object?> parent,
    String key, {
    required double defaultValue,
    double? min,
    double? max,
  }) {
    final Object? value = parent[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is! num) {
      throw FormatException('Expected number for "$key".');
    }
    double result = value.toDouble();
    if (min != null) {
      result = math.max(min, result);
    }
    if (max != null) {
      result = math.min(max, result);
    }
    return result;
  }

  static Vector2 _reqVector2(Map<String, Object?> parent, String key) {
    final Map<String, Object?> m = _reqMap(parent, key);
    return Vector2(
      _reqDouble(m, 'x', min: 0.0, max: 10000.0),
      _reqDouble(m, 'y', min: 0.0, max: 10000.0),
    );
  }
}
