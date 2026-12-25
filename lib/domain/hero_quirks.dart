import 'models.dart';

/// Immutable definition for a Heroic Quirk (rolled on Legendary recruits) or a
/// bespoke Signature Quirk carried by a Mythic unique hero (GDD §4.8).
class HeroicQuirkDefinition {
  /// Creates a heroic quirk definition.
  const HeroicQuirkDefinition({
    required this.id,
    required this.name,
    required this.description,
    this.isMythicSignature = false,
    this.salesTaxBonusMult = 0.0,
    this.eliteBossDamageBonus = 0.0,
    this.rentBonus = 0.0,
    this.recoverySpeedBonus = 0.0,
    this.allyInnRecoveryAura = 0.0,
    this.packXpAuraBonus = 0.0,
    this.goldDropBonus = 0.0,
    this.pastryPotencyBonus = 0.0,
    this.defBonus = 0.0,
  });

  /// Canonical quirk identifier.
  final String id;

  /// Human-readable display title (e.g. `Big Tipper`).
  final String name;

  /// Concise player-facing summary of mechanical bonuses.
  final String description;

  /// Whether this quirk is exclusive to a named Mythic unique hero.
  final bool isMythicSignature;

  /// Additive sales tax multiplier on purchases made by this hero (`0.25` = `+25%`).
  final double salesTaxBonusMult;

  /// Additive damage bonus against Elites and Dungeon/Apex bosses (`0.15` = `+15%`).
  final double eliteBossDamageBonus;

  /// Additive Cottage/Manor rent tribute fraction (`0.40` = `+40%`).
  final double rentBonus;

  /// Additive recovery speed fraction for naps & Inn regen (`0.25` = `+25%`).
  final double recoverySpeedBonus;

  /// Recovery speed aura granted to allies recovering at the Inn (`0.10` = `+10%`).
  final double allyInnRecoveryAura;

  /// XP aura granted to nearby allies within `240px` (`0.10` = `+10%`; self gains `+5%`).
  final double packXpAuraBonus;

  /// Additive monster gold drop bonus (`0.20` = `+20%`).
  final double goldDropBonus;

  /// Additive Cozy Bakery pastry haste & duration bonus (`0.35` = `+35%`).
  final double pastryPotencyBonus;

  /// Additive Defense multiplier (`0.12` = `+12%`).
  final double defBonus;
}

/// Canonical catalog of all 8 Legendary Heroic Quirks and 8 Mythic Signature
/// Quirks specified in GDD §4.8.
class HeroicQuirkCatalog {
  HeroicQuirkCatalog._();

  // ---------------- 8 Legendary General Heroic Quirks ----------------

  /// `+25%` sales tax generated from shop & training purchases.
  static const HeroicQuirkDefinition bigTipper = HeroicQuirkDefinition(
    id: 'big_tipper',
    name: 'Big Tipper',
    description: '+25% shop sales tax generated.',
    salesTaxBonusMult: 0.25,
  );

  /// `+15%` damage dealt to Perimeter Elites and Dungeon/Apex bosses.
  static const HeroicQuirkDefinition bossSlayer = HeroicQuirkDefinition(
    id: 'boss_slayer',
    name: 'Boss Slayer',
    description: '+15% damage vs Elites & Bosses.',
    eliteBossDamageBonus: 0.15,
  );

  /// `+40%` Cottage and Manor rent tribute.
  static const HeroicQuirkDefinition homebody = HeroicQuirkDefinition(
    id: 'homebody',
    name: 'Homebody',
    description: '+40% Cottage & Manor rent tribute.',
    rentBonus: 0.40,
  );

  /// `+25%` Inn and knockout recovery speed.
  static const HeroicQuirkDefinition fastSleeper = HeroicQuirkDefinition(
    id: 'fast_sleeper',
    name: 'Fast Sleeper',
    description: '+25% Inn & knockout recovery speed.',
    recoverySpeedBonus: 0.25,
  );

  /// `+10%` XP to nearby allies and `+5%` self XP.
  static const HeroicQuirkDefinition packLeader = HeroicQuirkDefinition(
    id: 'pack_leader',
    name: 'Pack Leader',
    description: '+10% XP to nearby allies & +5% self XP.',
    packXpAuraBonus: 0.10,
  );

  /// `+20%` gold dropped by defeated monsters.
  static const HeroicQuirkDefinition luckyScavenger = HeroicQuirkDefinition(
    id: 'lucky_scavenger',
    name: 'Lucky Scavenger',
    description: '+20% monster gold drops.',
    goldDropBonus: 0.20,
  );

  /// `+35%` Cozy Bakery pastry haste and buff duration.
  static const HeroicQuirkDefinition sweetTooth = HeroicQuirkDefinition(
    id: 'sweet_tooth',
    name: 'Sweet Tooth',
    description: '+35% Bakery pastry haste & duration.',
    pastryPotencyBonus: 0.35,
  );

  /// `+12%` effective Defense.
  static const HeroicQuirkDefinition stalwart = HeroicQuirkDefinition(
    id: 'stalwart',
    name: 'Stalwart',
    description: '+12% Defense.',
    defBonus: 0.12,
  );

  /// Rollable pool for newly spawned Legendary Tavern visitors.
  static const List<HeroicQuirkDefinition> legendaryPool =
      <HeroicQuirkDefinition>[
    bigTipper,
    bossSlayer,
    homebody,
    fastSleeper,
    packLeader,
    luckyScavenger,
    sweetTooth,
    stalwart,
  ];

  // ---------------- 8 Mythic Unique Signature Quirks ----------------

  static const HeroicQuirkDefinition sigHearthwardenCocoa =
      HeroicQuirkDefinition(
    id: 'sig_hearthwarden_cocoa',
    name: "Hearthwarden's Cocoa",
    description: '+12% DEF, +20% self recovery & +10% ally Inn recovery.',
    isMythicSignature: true,
    defBonus: 0.12,
    recoverySpeedBonus: 0.20,
    allyInnRecoveryAura: 0.10,
  );

  static const HeroicQuirkDefinition sigVanguardOath = HeroicQuirkDefinition(
    id: 'sig_vanguard_oath',
    name: "Vanguard's Oath",
    description: '+18% Elite/Boss damage & +10% DEF.',
    isMythicSignature: true,
    eliteBossDamageBonus: 0.18,
    defBonus: 0.10,
  );

  static const HeroicQuirkDefinition sigStarlightArchive =
      HeroicQuirkDefinition(
    id: 'sig_starlight_archive',
    name: 'Starlight Archive',
    description: '+12% nearby ally XP aura & +15% Elite/Boss damage.',
    isMythicSignature: true,
    packXpAuraBonus: 0.12,
    eliteBossDamageBonus: 0.15,
  );

  static const HeroicQuirkDefinition sigGildedAlchemy = HeroicQuirkDefinition(
    id: 'sig_gilded_alchemy',
    name: 'Gilded Alchemy',
    description: '+30% shop sales tax & +20% monster gold drops.',
    isMythicSignature: true,
    salesTaxBonusMult: 0.30,
    goldDropBonus: 0.20,
  );

  static const HeroicQuirkDefinition sigSwiftPilferer = HeroicQuirkDefinition(
    id: 'sig_swift_pilferer',
    name: 'Swift Pilferer',
    description: '+28% monster gold drops & +15% Elite/Boss damage.',
    isMythicSignature: true,
    goldDropBonus: 0.28,
    eliteBossDamageBonus: 0.15,
  );

  static const HeroicQuirkDefinition sigWindrunnerCraving =
      HeroicQuirkDefinition(
    id: 'sig_windrunner_craving',
    name: "Windrunner's Craving",
    description: '+40% Bakery pastry potency & +20% recovery speed.',
    isMythicSignature: true,
    pastryPotencyBonus: 0.40,
    recoverySpeedBonus: 0.20,
  );

  static const HeroicQuirkDefinition sigHearthblessing = HeroicQuirkDefinition(
    id: 'sig_hearthblessing',
    name: 'Hearthblessing',
    description: '+45% Cottage/Manor rent & +15% ally Inn recovery.',
    isMythicSignature: true,
    rentBonus: 0.45,
    allyInnRecoveryAura: 0.15,
  );

  static const HeroicQuirkDefinition sigRadiantTithe = HeroicQuirkDefinition(
    id: 'sig_radiant_tithe',
    name: 'Radiant Tithe',
    description: '+30% shop sales tax & +12% nearby ally XP aura.',
    isMythicSignature: true,
    salesTaxBonusMult: 0.30,
    packXpAuraBonus: 0.12,
  );

  /// All 8 bespoke Mythic signature quirks.
  static const List<HeroicQuirkDefinition> mythicPool = <HeroicQuirkDefinition>[
    sigHearthwardenCocoa,
    sigVanguardOath,
    sigStarlightArchive,
    sigGildedAlchemy,
    sigSwiftPilferer,
    sigWindrunnerCraving,
    sigHearthblessing,
    sigRadiantTithe,
  ];

  /// Complete catalog of both Legendary and Mythic quirks.
  static const List<HeroicQuirkDefinition> all = <HeroicQuirkDefinition>[
    ...legendaryPool,
    ...mythicPool,
  ];

  static final Map<String, HeroicQuirkDefinition> _byId =
      <String, HeroicQuirkDefinition>{
    for (final HeroicQuirkDefinition q in all) q.id: q,
  };

  /// Looks up a quirk definition by [id], returning `null` if absent/unknown.
  static HeroicQuirkDefinition? byId(String? id) {
    if (id == null || id.isEmpty) {
      return null;
    }
    return _byId[id];
  }
}

/// Handcrafted named Tier-1 Mythic unique hero definition (GDD §4.8).
class MythicHeroDefinition {
  /// Creates a Mythic unique hero definition.
  const MythicHeroDefinition({
    required this.id,
    required this.name,
    required this.title,
    required this.role,
    required this.trait,
    required this.signatureQuirkId,
    required this.auraColorHex,
    required this.customBarks,
  });

  /// Canonical unique identifier preventing duplicate recruitment.
  final String id;

  /// Handcrafted hero name.
  final String name;

  /// Short legendary subtitle shown on Tavern and Hero sheets.
  final String title;

  /// Tier-1 base archetype (evolves normally down either Tier-2/Tier-3 branch).
  final HeroRole role;

  /// Base cosmetic personality trait.
  final PersonalityTrait trait;

  /// Bespoke signature quirk ID from [HeroicQuirkCatalog.mythicPool].
  final String signatureQuirkId;

  /// Signature world aura tint color (ARGB hex).
  final int auraColorHex;

  /// Custom speech-bubble bark lines replacing generic trait barks.
  final List<String> customBarks;
}

/// Canonical roster of 8 unique named Tier-1 Mythic heroes (`2` per base class).
class MythicHeroCatalog {
  MythicHeroCatalog._();

  static const MythicHeroDefinition barnaby = MythicHeroDefinition(
    id: 'mythic_barnaby',
    name: 'Sir Barnaby the Unyielding',
    title: 'Shield of the First Hearth',
    role: HeroRole.squire,
    trait: PersonalityTrait.overconfident,
    signatureQuirkId: 'sig_hearthwarden_cocoa',
    auraColorHex: 0xFFFFB74D,
    customBarks: <String>[
      'Hold the line—cocoa awaits!',
      'Not a scratch upon this hearth!',
    ],
  );

  static const MythicHeroDefinition astrid = MythicHeroDefinition(
    id: 'mythic_astrid',
    name: 'Lady Astrid Ironheart',
    title: 'Breaker of Sieges',
    role: HeroRole.squire,
    trait: PersonalityTrait.pennyPincher,
    signatureQuirkId: 'sig_vanguard_oath',
    auraColorHex: 0xFF80DEEA,
    customBarks: <String>[
      'Steel is dear; victory is free.',
      'Step aside—the gate stands firm!',
    ],
  );

  static const MythicHeroDefinition lyra = MythicHeroDefinition(
    id: 'mythic_lyra',
    name: 'Lyra Starweaver',
    title: 'Keeper of Astral Ink',
    role: HeroRole.apprentice,
    trait: PersonalityTrait.dramaQueen,
    signatureQuirkId: 'sig_starlight_archive',
    auraColorHex: 0xFFE040FB,
    customBarks: <String>[
      'The constellations favor us!',
      'Dust on my star-cloak? Outrageous!',
    ],
  );

  static const MythicHeroDefinition thaddeus = MythicHeroDefinition(
    id: 'mythic_thaddeus',
    name: 'Archon Thaddeus Emberquill',
    title: 'Grand Alchemist',
    role: HeroRole.apprentice,
    trait: PersonalityTrait.pennyPincher,
    signatureQuirkId: 'sig_gilded_alchemy',
    auraColorHex: 0xFFFF8A65,
    customBarks: <String>[
      'Every spark turns lead to gold!',
      'A fine bargain for rare ash.',
    ],
  );

  static const MythicHeroDefinition pippin = MythicHeroDefinition(
    id: 'mythic_pippin',
    name: 'Pippin Quickfinger',
    title: 'Phantom of the Wilds',
    role: HeroRole.scout,
    trait: PersonalityTrait.overconfident,
    signatureQuirkId: 'sig_swift_pilferer',
    auraColorHex: 0xFF69F0AE,
    customBarks: <String>[
      'Blink and you missed the loot!',
      'My pouch always finds more coin.',
    ],
  );

  static const MythicHeroDefinition vespera = MythicHeroDefinition(
    id: 'mythic_vespera',
    name: 'Vespera Dawnarrow',
    title: 'Wind of the Meadow',
    role: HeroRole.scout,
    trait: PersonalityTrait.foodie,
    signatureQuirkId: 'sig_windrunner_craving',
    auraColorHex: 0xFFFFD180,
    customBarks: <String>[
      'Sweetrolls fuel the swiftest arrow!',
      'Follow the breeze to the clearing.',
    ],
  );

  static const MythicHeroDefinition aurelia = MythicHeroDefinition(
    id: 'mythic_aurelia',
    name: 'Sister Aurelia of the Hearth',
    title: 'Saint of Warm Fires',
    role: HeroRole.acolyte,
    trait: PersonalityTrait.foodie,
    signatureQuirkId: 'sig_hearthblessing',
    auraColorHex: 0xFFFFF176,
    customBarks: <String>[
      'May every cottage glow with warmth.',
      'A warm pie heals faster than pride!',
    ],
  );

  static const MythicHeroDefinition julian = MythicHeroDefinition(
    id: 'mythic_julian',
    name: 'Brother Julian Suncrest',
    title: 'Voice of the Charter',
    role: HeroRole.acolyte,
    trait: PersonalityTrait.dramaQueen,
    signatureQuirkId: 'sig_radiant_tithe',
    auraColorHex: 0xFFFF80AB,
    customBarks: <String>[
      'By royal grace, rise again!',
      'Do my vestments still shimmer?',
    ],
  );

  /// Complete roster of all 8 unique Tier-1 Mythic legends.
  static const List<MythicHeroDefinition> all = <MythicHeroDefinition>[
    barnaby,
    astrid,
    lyra,
    thaddeus,
    pippin,
    vespera,
    aurelia,
    julian,
  ];

  static final Map<String, MythicHeroDefinition> _byId =
      <String, MythicHeroDefinition>{
    for (final MythicHeroDefinition m in all) m.id: m,
  };

  /// Looks up a Mythic hero definition by [id], or returns `null`.
  static MythicHeroDefinition? byId(String? id) {
    if (id == null || id.isEmpty) {
      return null;
    }
    return _byId[id];
  }

  /// Returns all Mythic unique definitions matching [role].
  static List<MythicHeroDefinition> forRole(HeroRole role) {
    return all
        .where((MythicHeroDefinition m) => m.role == role)
        .toList(growable: false);
  }
}
