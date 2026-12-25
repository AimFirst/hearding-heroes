import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import '../domain/domain.dart' as dom;

/// Abstraction for tactile SFX and cozy background music playback.
abstract class GameAudioService {
  /// Preloads sound effects and starts looping town music if unmuted.
  Future<void> init();

  /// Unlocks playback after a user gesture (required by Web autoplay policies)
  /// and starts background music when eligible.
  void unlockOnUserInteraction();

  /// Triggers an appropriate tactile SFX clip for [event], throttled smoothly.
  void playEvent(dom.SimulationEvent event);

  /// Plays a crisp wooden UI tap feedback sound.
  void playUiClick();

  /// Whether looping background music is muted.
  bool get isBgmMuted;

  /// Whether tactile sound effects are muted.
  bool get isSfxMuted;

  /// Enables or mutes looping background music.
  void setBgmMuted(bool muted);

  /// Enables or mutes tactile sound effects.
  void setSfxMuted(bool muted);

  /// Releases audio resources on shutdown.
  void dispose();
}

/// Silent audio service used in headless tests or environments without audio.
class NoopGameAudioService implements GameAudioService {
  bool _bgmMuted = false;
  bool _sfxMuted = false;

  @override
  Future<void> init() async {}

  @override
  void unlockOnUserInteraction() {}

  @override
  void playEvent(dom.SimulationEvent event) {}

  @override
  void playUiClick() {}

  @override
  bool get isBgmMuted => _bgmMuted;

  @override
  bool get isSfxMuted => _sfxMuted;

  @override
  void setBgmMuted(bool muted) => _bgmMuted = muted;

  @override
  void setSfxMuted(bool muted) => _sfxMuted = muted;

  @override
  void dispose() {}
}

/// FlameAudio-backed SFX & looping BGM service with safe throttling and
/// graceful fallback when audio codecs/devices are unavailable.
class FlameGameAudioService implements GameAudioService {
  bool _initAttempted = false;
  bool _audioReady = false;
  bool _bgmMuted = false;
  bool _sfxMuted = false;
  bool _bgmStarted = false;
  bool _bgmStartPending = false;
  bool _userGestureUnlocked = !kIsWeb;
  final Map<String, DateTime> _lastPlayed = <String, DateTime>{};

  static const List<String> _sfxFiles = <String>[
    'sfx_ui_click.wav',
    'sfx_coin_chime.wav',
    'sfx_smithy_clink.wav',
    'sfx_potion_pop.wav',
    'sfx_sword_hit.wav',
    'sfx_spell_cast.wav',
    'sfx_level_up.wav',
    'sfx_promotion_fanfare.wav',
    'sfx_expedition_horn.wav',
    'sfx_dungeon_victory.wav',
  ];

  @override
  bool get isBgmMuted => _bgmMuted;

  @override
  bool get isSfxMuted => _sfxMuted;

  @override
  Future<void> init() async {
    if (_initAttempted) {
      return;
    }
    _initAttempted = true;
    try {
      await FlameAudio.audioCache.loadAll(<String>[
        'bgm_cozy_town.wav',
        ..._sfxFiles,
      ]);
      _audioReady = true;
      _startBgmIfEligible();
    } catch (err) {
      _audioReady = false;
      if (kDebugMode) {
        debugPrint('Audio init skipped: $err');
      }
    }
  }

  @override
  void unlockOnUserInteraction() {
    if (!_userGestureUnlocked) {
      _userGestureUnlocked = true;
    }
    _startBgmIfEligible();
  }

  void _startBgmIfEligible() {
    if (!_audioReady ||
        !_userGestureUnlocked ||
        _bgmMuted ||
        _bgmStarted ||
        _bgmStartPending) {
      return;
    }
    _bgmStartPending = true;
    unawaited(
      FlameAudio.bgm
          .initialize()
          .then<void>(
            (_) => FlameAudio.bgm.play('bgm_cozy_town.wav', volume: 0.22),
          )
          .then<void>(
            (_) {
              _bgmStarted = true;
            },
            onError: (Object err) {
              if (kDebugMode) {
                debugPrint('BGM start skipped: $err');
              }
            },
          )
          .whenComplete(() {
        _bgmStartPending = false;
      }),
    );
  }

  @override
  void playUiClick() {
    unlockOnUserInteraction();
    _playSfx('sfx_ui_click.wav', volume: 0.35, minIntervalMs: 60);
  }

  @override
  void playEvent(dom.SimulationEvent event) {
    switch (event.type) {
      case dom.SimulationEventType.townPurchase:
      case dom.SimulationEventType.buildingUpgraded:
      case dom.SimulationEventType.buildingConstructed:
      case dom.SimulationEventType.grandmasterWingBuilt:
      case dom.SimulationEventType.itemUnlocked:
        _playSfx('sfx_smithy_clink.wav', volume: 0.42, minIntervalMs: 120);
      case dom.SimulationEventType.potionDrink:
      case dom.SimulationEventType.pastryConsumed:
      case dom.SimulationEventType.sunbeamHealCast:
      case dom.SimulationEventType.dungeonClericRevive:
        _playSfx('sfx_potion_pop.wav', volume: 0.40, minIntervalMs: 120);
      case dom.SimulationEventType.coinPop:
      case dom.SimulationEventType.rentCollected:
      case dom.SimulationEventType.bountyClaimed:
      case dom.SimulationEventType.bossShardDrop:
      case dom.SimulationEventType.caravanTariffArrived:
      case dom.SimulationEventType.crownSealsEarned:
        _playSfx('sfx_coin_chime.wav', volume: 0.32, minIntervalMs: 140);
      case dom.SimulationEventType.squireSlash:
      case dom.SimulationEventType.scoutArrow:
        _playSfx('sfx_sword_hit.wav', volume: 0.28, minIntervalMs: 110);
      case dom.SimulationEventType.arcaneBolt:
      case dom.SimulationEventType.acolyteSmite:
      case dom.SimulationEventType.fireballCast:
      case dom.SimulationEventType.frostNovaCast:
      case dom.SimulationEventType.aegisCast:
      case dom.SimulationEventType.piercingVolleyCast:
      case dom.SimulationEventType.markedTargetCast:
      case dom.SimulationEventType.evasiveRollCast:
      case dom.SimulationEventType.hasteBlessingCast:
      case dom.SimulationEventType.sanctuaryWardCast:
      case dom.SimulationEventType.t2SkillCast:
      case dom.SimulationEventType.t3UltimateCast:
      case dom.SimulationEventType.tauntCast:
        _playSfx('sfx_spell_cast.wav', volume: 0.32, minIntervalMs: 130);
      case dom.SimulationEventType.levelUp:
      case dom.SimulationEventType.charterPromoted:
        _playSfx('sfx_level_up.wav', volume: 0.55, minIntervalMs: 200);
      case dom.SimulationEventType.heroPromoted:
      case dom.SimulationEventType.charterFounded:
      case dom.SimulationEventType.skillNodeUnlocked:
      case dom.SimulationEventType.goldenSightingDefeated:
      case dom.SimulationEventType.masteryUpgraded:
      case dom.SimulationEventType.relicDiscovered:
      case dom.SimulationEventType.relicUpgraded:
      case dom.SimulationEventType.deedTierCompleted:
      case dom.SimulationEventType.deedMilestoneClaimed:
        _playSfx('sfx_promotion_fanfare.wav', volume: 0.65, minIntervalMs: 250);
      case dom.SimulationEventType.goldenSightingSpawned:
      case dom.SimulationEventType.curioWagonArrived:
        _playSfx('sfx_level_up.wav', volume: 0.60, minIntervalMs: 250);
      case dom.SimulationEventType.heroHired:
        if (event.value >= dom.HeroRarity.epic.index) {
          _playSfx('sfx_promotion_fanfare.wav', volume: 0.55, minIntervalMs: 200);
        } else {
          _playSfx('sfx_coin_chime.wav', volume: 0.42, minIntervalMs: 140);
        }
      case dom.SimulationEventType.heroRetired:
      case dom.SimulationEventType.tavernRefreshed:
      case dom.SimulationEventType.goldenSightingEscaped:
      case dom.SimulationEventType.curioWagonDeparted:
        _playSfx('sfx_ui_click.wav', volume: 0.35, minIntervalMs: 100);
      case dom.SimulationEventType.dungeonHornSounded:
      case dom.SimulationEventType.siegeWarning:
      case dom.SimulationEventType.siegeStarted:
      case dom.SimulationEventType.siegeAlarmRung:
        _playSfx('sfx_expedition_horn.wav', volume: 0.65, minIntervalMs: 300);
      case dom.SimulationEventType.dungeonCleared:
      case dom.SimulationEventType.dungeonRoomCleared:
      case dom.SimulationEventType.apexSovereignDefeated:
      case dom.SimulationEventType.abyssalRaidCleared:
      case dom.SimulationEventType.siegeDefeated:
        _playSfx('sfx_dungeon_victory.wav', volume: 0.60, minIntervalMs: 250);
      case dom.SimulationEventType.siegeBreached:
        _playSfx('sfx_ui_click.wav', volume: 0.55, minIntervalMs: 200);
      case dom.SimulationEventType.damageNumber:
      case dom.SimulationEventType.critNumber:
      case dom.SimulationEventType.monsterSlimeSlam:
      case dom.SimulationEventType.monsterGoblinBash:
      case dom.SimulationEventType.monsterWolfClaw:
      case dom.SimulationEventType.monsterGroundSlam:
      case dom.SimulationEventType.monsterMurkyMend:
      case dom.SimulationEventType.monsterTripleSnap:
      case dom.SimulationEventType.monsterThornyBulwark:
      case dom.SimulationEventType.monsterFrostfireBreath:
      case dom.SimulationEventType.monsterDartShot:
      case dom.SimulationEventType.monsterHexBolt:
      case dom.SimulationEventType.speechBark:
      case dom.SimulationEventType.buildingMoved:
      case dom.SimulationEventType.houseBuilt:
      case dom.SimulationEventType.houseUpgraded:
      case dom.SimulationEventType.offlineCatchUp:
      case dom.SimulationEventType.skillResearched:
      case dom.SimulationEventType.heroKnockedOut:
      case dom.SimulationEventType.heroRecovered:
      case dom.SimulationEventType.dungeonFailed:
      case dom.SimulationEventType.dungeonBossSkill:
        break;
    }
  }

  void _playSfx(
    String file, {
    required double volume,
    required int minIntervalMs,
  }) {
    if (_sfxMuted || !_audioReady || !_userGestureUnlocked) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? prev = _lastPlayed[file];
    if (prev != null && now.difference(prev).inMilliseconds < minIntervalMs) {
      return;
    }
    _lastPlayed[file] = now;
    try {
      FlameAudio.play(file, volume: volume).then<void>(
        (_) {},
        onError: (Object _) {},
      );
    } catch (_) {}
  }

  @override
  void setBgmMuted(bool muted) {
    _bgmMuted = muted;
    if (!_audioReady) {
      return;
    }
    try {
      if (muted) {
        if (_bgmStarted) {
          FlameAudio.bgm.pause().then<void>((_) {}, onError: (Object _) {});
        }
      } else {
        if (_bgmStarted) {
          FlameAudio.bgm.resume().then<void>((_) {}, onError: (Object _) {});
        } else {
          _startBgmIfEligible();
        }
      }
    } catch (_) {}
  }

  @override
  void setSfxMuted(bool muted) {
    _sfxMuted = muted;
  }

  @override
  void dispose() {
    if (!_audioReady) {
      return;
    }
    try {
      if (_bgmStarted) {
        FlameAudio.bgm.stop().then<void>((_) {}, onError: (Object _) {});
        FlameAudio.bgm.dispose().then<void>((_) {}, onError: (Object _) {});
      }
    } catch (_) {}
  }
}
