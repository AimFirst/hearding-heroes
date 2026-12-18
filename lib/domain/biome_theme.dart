import 'dart:math' as math;

/// Deterministic rotating visual biome themes for Frontier charters.
enum BiomeId {
  sunlitMeadow,
  autumnHighlands,
  whisperingMire,
  frostpeakPass,
  cinderWastes,
}

/// Pure-Dart visual palette and monster skin mapping for a frontier biome.
class BiomeTheme {
  /// Creates an immutable biome theme definition.
  const BiomeTheme({
    required this.id,
    required this.displayName,
    required this.subtitle,
    required this.badgeTitle,
    required this.baseTerrainHex,
    required this.sunlitClearingHex,
    required this.shadeGroveHex,
    required this.tuftDarkHex,
    required this.tuftBrightHex,
    required this.flowerHexes,
    required this.trailOuterHex,
    required this.trailMidHex,
    required this.trailInnerHex,
    required this.trailCenterHex,
    required this.courtyardMortarHex,
    required this.stoneTonesHex,
    required this.wallFrontHex,
    required this.wallTopHex,
    required this.wallMerlonHex,
    required this.towerRoofHex,
    required this.treeTintHex,
    required this.ambientAccentHex,
    required this.monsterSkinNames,
  });

  /// Biome identifier.
  final BiomeId id;

  /// Human-readable biome display name.
  final String displayName;

  /// Flavor summary describing this biome's landscape.
  final String subtitle;

  /// Account-wide badge title earned upon founding a charter in this biome.
  final String badgeTitle;

  final int baseTerrainHex;
  final int sunlitClearingHex;
  final int shadeGroveHex;
  final int tuftDarkHex;
  final int tuftBrightHex;
  final List<int> flowerHexes;
  final int trailOuterHex;
  final int trailMidHex;
  final int trailInnerHex;
  final int trailCenterHex;
  final int courtyardMortarHex;
  final List<int> stoneTonesHex;
  final int wallFrontHex;
  final int wallTopHex;
  final int wallMerlonHex;
  final int towerRoofHex;
  final int treeTintHex;
  final int ambientAccentHex;

  /// Maps mechanical monster archetype IDs to localized biome skin names.
  final Map<String, String> monsterSkinNames;

  /// Returns the localized skin name for [archetypeId], or [fallbackName] if
  /// not mapped.
  String skinNameFor(String archetypeId, String fallbackName) {
    return monsterSkinNames[archetypeId] ?? fallbackName;
  }
}

/// Canonical 5-biome deterministic rotation catalog from GDD §7.3 & §7.4.
class BiomeCatalog {
  BiomeCatalog._();

  /// Sunlit Meadow — Run 1 launch biome.
  static const BiomeTheme sunlitMeadow = BiomeTheme(
    id: BiomeId.sunlitMeadow,
    displayName: 'Sunlit Meadow',
    subtitle: 'Rolling green clearings, daisies & cozy cobblestone roads',
    badgeTitle: 'Sunlit Meadow Pioneer',
    baseTerrainHex: 0xFF72AA5C,
    sunlitClearingHex: 0x3895CC72,
    shadeGroveHex: 0x2E4E7F3E,
    tuftDarkHex: 0xFF538642,
    tuftBrightHex: 0xFF8CC46D,
    flowerHexes: <int>[0xFFFFF8E1, 0xFFFFD54F, 0xFFE1BEE7],
    trailOuterHex: 0x558F7648,
    trailMidHex: 0xFFB5965E,
    trailInnerHex: 0xFFD9BE87,
    trailCenterHex: 0xFFE6CE9B,
    courtyardMortarHex: 0xFFCBB894,
    stoneTonesHex: <int>[0xFFD6C7A9, 0xFFC2B295, 0xFFDFD2B6, 0xFFB8A88D],
    wallFrontHex: 0xFF726D68,
    wallTopHex: 0xFFB8B0A5,
    wallMerlonHex: 0xFFCEC7BC,
    towerRoofHex: 0xFFD15638,
    treeTintHex: 0x00000000,
    ambientAccentHex: 0xFFFFE082,
    monsterSkinNames: <String, String>{
      'forest_slime': 'Forest Slime',
      'thorn_goblin': 'Thorn Goblin',
      'timber_wolf': 'Wild Timber Wolf',
      'moss_golem': 'Moss Golem',
      'mire_lurker_shaman': 'Mire Lurker Shaman',
      'deep_swamp_hydra': 'Deep Swamp Hydra',
      'briar_dreadknight': 'Briar Dreadknight',
      'glacial_wyrm': 'Glacial Wyrm',
      'regional_apex_sovereign': 'Regional Apex Sovereign',
      'abyssal_sanctum_warden': 'Abyssal Sanctum Warden',
    },
  );

  /// Autumn Highlands — Run 2 golden-leaf highland crags.
  static const BiomeTheme autumnHighlands = BiomeTheme(
    id: BiomeId.autumnHighlands,
    displayName: 'Autumn Highlands',
    subtitle: 'Golden-leaf canopies, breezy crags & amber trails',
    badgeTitle: 'Highland Maple Warden',
    baseTerrainHex: 0xFFA68948,
    sunlitClearingHex: 0x38E0B15A,
    shadeGroveHex: 0x3073582B,
    tuftDarkHex: 0xFF7D622A,
    tuftBrightHex: 0xFFC99E49,
    flowerHexes: <int>[0xFFFF7043, 0xFFFFCA28, 0xFFFFE0B2],
    trailOuterHex: 0x55755534,
    trailMidHex: 0xFF9C7248,
    trailInnerHex: 0xFFC49A6C,
    trailCenterHex: 0xFFD8B284,
    courtyardMortarHex: 0xFFD1B38A,
    stoneTonesHex: <int>[0xFFDCC39E, 0xFFC4A882, 0xFFE3CEA8, 0xFFB89A72],
    wallFrontHex: 0xFF6E6257,
    wallTopHex: 0xFFB5A696,
    wallMerlonHex: 0xFFCBBBA9,
    towerRoofHex: 0xFFB8432E,
    treeTintHex: 0x55E67E22,
    ambientAccentHex: 0xFFFFB74D,
    monsterSkinNames: <String, String>{
      'forest_slime': 'Amber Sap Slime',
      'thorn_goblin': 'Crag Raider Goblin',
      'timber_wolf': 'Highland Dire Wolf',
      'moss_golem': 'Granite Cairn Golem',
      'mire_lurker_shaman': 'Gale-Totem Mystic',
      'deep_swamp_hydra': 'Crestback Drake',
      'briar_dreadknight': 'Ochre Oathbreaker',
      'glacial_wyrm': 'Stormcrest Dragon',
      'regional_apex_sovereign': 'Highland Crown Sovereign',
      'abyssal_sanctum_warden': 'Abyssal Sanctum Warden',
    },
  );

  /// Whispering Mire — Run 3 bioluminescent misty marshes.
  static const BiomeTheme whisperingMire = BiomeTheme(
    id: BiomeId.whisperingMire,
    displayName: 'Whispering Mire',
    subtitle: 'Bioluminescent misty marshes, lily pools & bog stones',
    badgeTitle: 'Mist-Mire Pathfinder',
    baseTerrainHex: 0xFF47725E,
    sunlitClearingHex: 0x3858A889,
    shadeGroveHex: 0x38284B3C,
    tuftDarkHex: 0xFF2D5343,
    tuftBrightHex: 0xFF66A88D,
    flowerHexes: <int>[0xFF64FFDA, 0xFFB2DFDB, 0xFFCE93D8],
    trailOuterHex: 0x55364E46,
    trailMidHex: 0xFF647B6F,
    trailInnerHex: 0xFF8CA193,
    trailCenterHex: 0xFFA2B6A8,
    courtyardMortarHex: 0xFF9EA99D,
    stoneTonesHex: <int>[0xFFAEB9AC, 0xFF96A396, 0xFFBCC7B8, 0xFF8A978A],
    wallFrontHex: 0xFF4E5B56,
    wallTopHex: 0xFF8E9C96,
    wallMerlonHex: 0xFFA4B2AC,
    towerRoofHex: 0xFF4A7C7E,
    treeTintHex: 0x4826A69A,
    ambientAccentHex: 0xFF64FFDA,
    monsterSkinNames: <String, String>{
      'forest_slime': 'Bog Blob',
      'thorn_goblin': 'Mire Dartling',
      'timber_wolf': 'Marsh Stalker',
      'moss_golem': 'Peat Colossus',
      'mire_lurker_shaman': 'Bog Witch',
      'deep_swamp_hydra': 'Elder Bog Hydra',
      'briar_dreadknight': 'Thorn Sovereign',
      'glacial_wyrm': 'Mire Basilisk',
      'regional_apex_sovereign': 'Mireheart Apex Sovereign',
      'abyssal_sanctum_warden': 'Abyssal Sanctum Warden',
    },
  );

  /// Frostpeak Pass — Run 4 snow-covered pine groves & glacial drifts.
  static const BiomeTheme frostpeakPass = BiomeTheme(
    id: BiomeId.frostpeakPass,
    displayName: 'Frostpeak Pass',
    subtitle: 'Snow-covered pine groves, glacial drifts & slate battlements',
    badgeTitle: 'Frostpeak Trailblazer',
    baseTerrainHex: 0xFF8FB4C9,
    sunlitClearingHex: 0x45D9F1FA,
    shadeGroveHex: 0x305D8099,
    tuftDarkHex: 0xFF5D8196,
    tuftBrightHex: 0xFFBFE2F2,
    flowerHexes: <int>[0xFFFFFFFF, 0xFFE1F5FE, 0xFFB3E5FC],
    trailOuterHex: 0x555F788C,
    trailMidHex: 0xFF8FA7BA,
    trailInnerHex: 0xFFBCCFD9,
    trailCenterHex: 0xFFD9E6EE,
    courtyardMortarHex: 0xFFB5C4CE,
    stoneTonesHex: <int>[0xFFC7D3DB, 0xFFAAB8C2, 0xFFD6E0E7, 0xFF9AA9B5],
    wallFrontHex: 0xFF5A6B78,
    wallTopHex: 0xFFAAB9C4,
    wallMerlonHex: 0xFFC8D4DC,
    towerRoofHex: 0xFF3F7CAC,
    treeTintHex: 0x50B3E5FC,
    ambientAccentHex: 0xFF80D8FF,
    monsterSkinNames: <String, String>{
      'forest_slime': 'Frost Sprite',
      'thorn_goblin': 'Snow Imp',
      'timber_wolf': 'Dire Frosthound',
      'moss_golem': 'Glacial Golem',
      'mire_lurker_shaman': 'Frost Hexer',
      'deep_swamp_hydra': 'Hoarfrost Drake',
      'briar_dreadknight': 'Frostbound Warden',
      'glacial_wyrm': 'Ancient Glacial Wyrm',
      'regional_apex_sovereign': 'Frostpeak Apex Sovereign',
      'abyssal_sanctum_warden': 'Abyssal Sanctum Warden',
    },
  );

  /// Cinder Wastes — Run 5 obsidian plateaus & amber lava rivulets.
  static const BiomeTheme cinderWastes = BiomeTheme(
    id: BiomeId.cinderWastes,
    displayName: 'Cinder Wastes',
    subtitle: 'Obsidian plateaus, amber ember rivulets & basalt bastions',
    badgeTitle: 'Cinderforge Sovereign',
    baseTerrainHex: 0xFF5C4742,
    sunlitClearingHex: 0x35B85D3B,
    shadeGroveHex: 0x38332421,
    tuftDarkHex: 0xFF3B2B28,
    tuftBrightHex: 0xFF8C5343,
    flowerHexes: <int>[0xFFFF6E40, 0xFFFFAB40, 0xFFFFD54F],
    trailOuterHex: 0x553B2722,
    trailMidHex: 0xFF6B4C41,
    trailInnerHex: 0xFF8F6B5A,
    trailCenterHex: 0xFFA8836E,
    courtyardMortarHex: 0xFF87736B,
    stoneTonesHex: <int>[0xFF7D6B64, 0xFF685852, 0xFF8F7D76, 0xFF594A45],
    wallFrontHex: 0xFF3D3432,
    wallTopHex: 0xFF736561,
    wallMerlonHex: 0xFF8A7A75,
    towerRoofHex: 0xFFD84315,
    treeTintHex: 0x55BF360C,
    ambientAccentHex: 0xFFFF8A65,
    monsterSkinNames: <String, String>{
      'forest_slime': 'Cinder Wisp',
      'thorn_goblin': 'Ash Slinger',
      'timber_wolf': 'Magma Jackal',
      'moss_golem': 'Obsidian Crusher',
      'mire_lurker_shaman': 'Ember Acolyte',
      'deep_swamp_hydra': 'Lavaback Wyvern',
      'briar_dreadknight': 'Ashen Paladin',
      'glacial_wyrm': 'Sunfire Wyrm',
      'regional_apex_sovereign': 'Cindercrest Apex Sovereign',
      'abyssal_sanctum_warden': 'Abyssal Sanctum Warden',
    },
  );

  /// Fixed deterministic sequential rotation cycle across Frontier Ranks.
  static const List<BiomeTheme> rotationOrder = <BiomeTheme>[
    sunlitMeadow,
    autumnHighlands,
    whisperingMire,
    frostpeakPass,
    cinderWastes,
  ];

  /// Returns the deterministic biome theme for [frontierRank] (`1`-indexed).
  static BiomeTheme forFrontierRank(int frontierRank) {
    final int idx = (math.max(1, frontierRank) - 1) % rotationOrder.length;
    return rotationOrder[idx];
  }

  /// Looks up a [BiomeTheme] by [id].
  static BiomeTheme byId(BiomeId id) {
    for (final BiomeTheme theme in rotationOrder) {
      if (theme.id == id) {
        return theme;
      }
    }
    return sunlitMeadow;
  }
}
