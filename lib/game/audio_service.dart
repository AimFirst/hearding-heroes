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

/// Reusable single-channel SFX playback slot backed by an underlying player.
abstract class SfxPlayerSlot {
  /// Whether this slot is currently executing an asynchronous play sequence.
  bool get isBusy;

  /// Plays [file] at [volume], reusing the underlying player without leaking.
  Future<void> play(String file, double volume);

  /// Releases all resources held by this slot.
  Future<void> dispose();
}

class _FlameSfxPlayerSlot implements SfxPlayerSlot {
  _FlameSfxPlayerSlot() {
    _player = AudioPlayer()
      ..audioCache = FlameAudio.audioCache
      // Disable FramePositionUpdater so low-latency SFX players never register
      // per-frame SchedulerBinding callbacks or MethodChannel polling on Android.
      ..positionUpdater = null;
  }

  static final AudioContext _sfxAudioContext = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();

  late final AudioPlayer _player;
  bool _initialized = false;
  bool _busy = false;
  bool _disposed = false;
  String? _loadedFile;

  @override
  bool get isBusy => _busy;

  @override
  Future<void> play(String file, double volume) async {
    if (_disposed || _busy) {
      return;
    }
    _busy = true;
    try {
      if (!_initialized) {
        await _player.setAudioContext(_sfxAudioContext);
        await _player.setPlayerMode(PlayerMode.lowLatency);
        await _player.setReleaseMode(ReleaseMode.stop);
        _initialized = true;
      }
      if (_disposed) {
        return;
      }
      if (_loadedFile != file) {
        await _player.setSource(AssetSource(file));
        _loadedFile = file;
      }
      if (_disposed) {
        return;
      }
      // On Android, SoundPoolPlayer does not emit completion callbacks, so stop()
      // resets playing/streamId while keeping the decoded soundId cached.
      await _player.stop();
      await _player.setVolume(volume);
      await _player.resume();
    } finally {
      _busy = false;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    try {
      await _player.dispose();
    } catch (_) {}
  }
}

/// FlameAudio-backed SFX & looping BGM service with bounded reusable player
/// pools, safe throttling, and graceful fallback when audio is unavailable.
class FlameGameAudioService implements GameAudioService {
  /// Creates a pooled audio service with optional test doubles.
  FlameGameAudioService({
    SfxPlayerSlot Function()? sfxSlotFactory,
    Future<void> Function(List<String> files)? cacheLoader,
    DateTime Function()? clock,
    bool? isWebOverride,
  })  : _sfxSlotFactory = sfxSlotFactory ?? _FlameSfxPlayerSlot.new,
        _cacheLoader = cacheLoader ?? FlameAudio.audioCache.loadAll,
        _clock = clock ?? DateTime.now,
        _isWeb = isWebOverride ?? kIsWeb {
    _userGestureUnlocked = !_isWeb;
  }

  final SfxPlayerSlot Function() _sfxSlotFactory;
  final Future<void> Function(List<String> files) _cacheLoader;
  final DateTime Function() _clock;
  final bool _isWeb;

  bool _initAttempted = false;
  bool _audioReady = false;
  bool _bgmMuted = false;
  bool _sfxMuted = false;
  bool _bgmStarted = false;
  bool _bgmStartPending = false;
  bool _disposed = false;
  late bool _userGestureUnlocked;

  final Map<String, DateTime> _lastPlayed = <String, DateTime>{};
  final Map<String, List<SfxPlayerSlot>> _sfxPools =
      <String, List<SfxPlayerSlot>>{};
  final Map<String, int> _sfxCursors = <String, int>{};
  final List<SfxPlayerSlot> _webSfxPool = <SfxPlayerSlot>[];
  int _webSfxCursor = 0;

  static const int _maxWebSfxSlots = 4;

  static const Set<String> _rapidSfxFiles = <String>{
    'sfx_ui_click.wav',
    'sfx_coin_chime.wav',
    'sfx_smithy_clink.wav',
    'sfx_potion_pop.wav',
    'sfx_sword_hit.wav',
    'sfx_spell_cast.wav',
  };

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
    if (_initAttempted || _disposed) {
      return;
    }
    _initAttempted = true;
    try {
      await _cacheLoader(<String>[
        'bgm_cozy_town.wav',
        ..._sfxFiles,
      ]);
      if (_disposed) {
        return;
      }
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
    if (_disposed) {
      return;
    }
    if (!_userGestureUnlocked) {
      _userGestureUnlocked = true;
    }
    _startBgmIfEligible();
  }

  void _startBgmIfEligible() {
    if (_disposed ||
        !_audioReady ||
        !_userGestureUnlocked ||
        _bgmMuted ||
        _bgmStarted ||
        _bgmStartPending) {
      return;
    }
    _bgmStartPending = true;
    // Disable FramePositionUpdater so looping BGM never polls getCurrentPosition
    // over a MethodChannel on every frame.
    FlameAudio.bgm.audioPlayer.positionUpdater = null;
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
      case dom.SimulationEventType.festivalStarted:
      case dom.SimulationEventType.contractClaimed:
        _playSfx('sfx_promotion_fanfare.wav', volume: 0.65, minIntervalMs: 250);
      case dom.SimulationEventType.goldenSightingSpawned:
      case dom.SimulationEventType.curioWagonArrived:
      case dom.SimulationEventType.contractCompleted:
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
      case dom.SimulationEventType.watchtowerVolley:
        _playSfx('sfx_sword_hit.wav', volume: 0.42, minIntervalMs: 140);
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

  SfxPlayerSlot? _acquireSfxSlot(String file) {
    if (_isWeb) {
      for (int i = 0; i < _webSfxPool.length; i++) {
        final int idx = (_webSfxCursor + i) % _webSfxPool.length;
        final SfxPlayerSlot slot = _webSfxPool[idx];
        if (!slot.isBusy) {
          _webSfxCursor = (idx + 1) % _webSfxPool.length;
          return slot;
        }
      }
      if (_webSfxPool.length < _maxWebSfxSlots) {
        final SfxPlayerSlot created = _sfxSlotFactory();
        _webSfxPool.add(created);
        _webSfxCursor = 0;
        return created;
      }
      return null;
    }

    final List<SfxPlayerSlot> pool =
        _sfxPools.putIfAbsent(file, () => <SfxPlayerSlot>[]);
    final int maxSlots = _rapidSfxFiles.contains(file) ? 2 : 1;
    if (pool.isNotEmpty) {
      final int start = _sfxCursors[file] ?? 0;
      for (int i = 0; i < pool.length; i++) {
        final int idx = (start + i) % pool.length;
        final SfxPlayerSlot slot = pool[idx];
        if (!slot.isBusy) {
          _sfxCursors[file] = (idx + 1) % pool.length;
          return slot;
        }
      }
    }
    if (pool.length < maxSlots) {
      final SfxPlayerSlot created = _sfxSlotFactory();
      pool.add(created);
      _sfxCursors[file] = 0;
      return created;
    }
    return null;
  }

  void _playSfx(
    String file, {
    required double volume,
    required int minIntervalMs,
  }) {
    if (_disposed || _sfxMuted || !_audioReady || !_userGestureUnlocked) {
      return;
    }
    final DateTime now = _clock();
    final DateTime? prev = _lastPlayed[file];
    if (prev != null && now.difference(prev).inMilliseconds < minIntervalMs) {
      return;
    }
    final SfxPlayerSlot? slot = _acquireSfxSlot(file);
    if (slot == null) {
      return;
    }
    _lastPlayed[file] = now;
    unawaited(
      slot.play(file, volume).then<void>(
        (_) {},
        onError: (Object _) {},
      ),
    );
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
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final List<SfxPlayerSlot> pool in _sfxPools.values) {
      for (final SfxPlayerSlot slot in pool) {
        unawaited(slot.dispose().then<void>((_) {}, onError: (Object _) {}));
      }
    }
    _sfxPools.clear();
    _sfxCursors.clear();
    for (final SfxPlayerSlot slot in _webSfxPool) {
      unawaited(slot.dispose().then<void>((_) {}, onError: (Object _) {}));
    }
    _webSfxPool.clear();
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
