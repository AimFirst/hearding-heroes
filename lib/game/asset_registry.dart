import 'dart:ui' as ui;

import 'package:flame/flame.dart';
import 'package:flutter/services.dart';

/// Pre-caches sprite images and GLSL [ui.FragmentProgram] shaders once at boot
/// so hot `update`/`render` loops perform zero disk I/O or shader compilation.
class GameAssetRegistry {
  /// Preloaded sprites keyed by relative path under `assets/sprites/`.
  final Map<String, ui.Image> sprites = <String, ui.Image>{};

  /// Rotating cyan shield rune shader (`assets/shaders/glow_aura.frag`).
  ui.FragmentProgram? glowAuraProgram;

  /// Frost Nova ice-tint shader (`assets/shaders/ice_tint.frag`).
  ui.FragmentProgram? iceTintProgram;

  /// Damage hit-flash shader (`assets/shaders/hit_flash.frag`).
  ui.FragmentProgram? hitFlashProgram;

  /// Public read-only list of all preloaded sprite keys relative to `assets/sprites/`.
  static const List<String> spriteKeys = _spriteKeys;

  static const List<String> _spriteKeys = <String>[
    'buildings/inn_cozy_tavern.png',
    'buildings/weapon_smithy.png',
    'buildings/apothecary.png',
    'buildings/warriors_hall.png',
    'buildings/mages_tower.png',
    'buildings/scouts_lodge.png',
    'buildings/acolytes_chapel.png',
    'buildings/cozy_bakery.png',
    'buildings/hero_cottage.png',
    'buildings/hero_manor.png',
    'buildings/enchanters_workshop.png',
    'buildings/gate_watchtower.png',
    'buildings/bounty_hall.png',
    'buildings/royal_pavilion.png',
    'buildings/arcane_observatory.png',
    'buildings/paladin_barracks.png',
    'buildings/berserker_pit.png',
    'buildings/archery_range.png',
    'buildings/shadow_guild.png',
    'buildings/runic_forge.png',
    'buildings/grand_cathedral.png',
    'buildings/monastery.png',
    'buildings/guild_training_yard.png',
    'buildings/grand_marketplace.png',
    'buildings/royal_tax_office.png',
    'buildings/rescue_cart.png',
    'environment/plaza_well.png',
    'environment/dungeon_portal.png',
    'environment/tree_oak.png',
    'environment/tree_pine.png',
    'environment/prop_boulder_mossy.png',
    'environment/prop_bush_berries.png',
    'environment/prop_stump_mushrooms.png',
    'environment/camp_goblin_tent.png',
    'environment/camp_wolf_den.png',
    'environment/camp_slime_pool.png',
    'environment/camp_moss_golem_ruins.png',
    'environment/camp_shaman_hut.png',
    'environment/camp_hydra_nest.png',
    'environment/camp_dreadknight_citadel.png',
    'environment/camp_wyrm_roost.png',
    'heroes/squire_body.png',
    'heroes/squire_headgear.png',
    'heroes/apprentice_body.png',
    'heroes/apprentice_headgear.png',
    'heroes/scout_body.png',
    'heroes/acolyte_body.png',
    'heroes/wpn_sword.png',
    'heroes/wpn_staff.png',
    'monsters/forest_slime.png',
    'monsters/thorn_goblin.png',
    'monsters/timber_wolf.png',
    'monsters/moss_golem.png',
    'monsters/mire_lurker_shaman.png',
    'monsters/deep_swamp_hydra.png',
    'monsters/briar_dreadknight.png',
    'monsters/glacial_wyrm.png',
    'monsters/forest_boar_alpha.png',
    'monsters/golden_slime.png',
    'monsters/gilded_goblin.png',
  ];

  /// Loads all available sprites and GLSL shaders without failing if optional
  /// sprites are absent (falling back to procedural Canvas artwork).
  Future<void> loadAll() async {
    Set<String>? bundledAssets;
    try {
      final AssetManifest manifest =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      bundledAssets = manifest.listAssets().toSet();
    } catch (_) {
      bundledAssets = null;
    }

    // Flame.images defaults to prefix 'assets/images/'; point to 'assets/sprites/'.
    Flame.images.prefix = 'assets/sprites/';
    final List<Future<void>> tasks = <Future<void>>[
      for (final String key in _spriteKeys)
        if (bundledAssets == null ||
            bundledAssets.contains('assets/sprites/$key'))
          _tryLoadSprite(key),
      _tryLoadShader('assets/shaders/glow_aura.frag')
          .then((ui.FragmentProgram? p) => glowAuraProgram = p),
      _tryLoadShader('assets/shaders/ice_tint.frag')
          .then((ui.FragmentProgram? p) => iceTintProgram = p),
      _tryLoadShader('assets/shaders/hit_flash.frag')
          .then((ui.FragmentProgram? p) => hitFlashProgram = p),
    ];
    await Future.wait<void>(tasks);
  }

  Future<void> _tryLoadSprite(String key) async {
    try {
      final ui.Image img = await Flame.images.load(key);
      sprites[key] = img;
    } catch (_) {
      // Graceful fallback to procedural Canvas shapes when an image is absent.
    }
  }

  /// Returns a preloaded sprite for [key], or `null` to trigger Canvas fallback.
  ui.Image? sprite(String key) => sprites[key];

  Future<ui.FragmentProgram?> _tryLoadShader(String assetPath) async {
    try {
      return await ui.FragmentProgram.fromAsset(assetPath);
    } catch (_) {
      return null;
    }
  }
}

/// No-op asset registry for headless tests, relying on procedural Canvas
/// fallbacks without performing asset bundle or shader loading.
class NoopGameAssetRegistry extends GameAssetRegistry {
  @override
  Future<void> loadAll() async {}
}
