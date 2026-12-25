import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart' as dom;
import 'package:herding_heroes/game/audio_service.dart';

class _FakeSfxPlayerSlot implements SfxPlayerSlot {
  _FakeSfxPlayerSlot({this.deferCompletion = false});

  final bool deferCompletion;
  final List<String> playedFiles = <String>[];
  final List<Completer<void>> pending = <Completer<void>>[];
  bool disposed = false;
  bool _busy = false;

  @override
  bool get isBusy => _busy;

  @override
  Future<void> play(String file, double volume) async {
    if (disposed || _busy) {
      return;
    }
    playedFiles.add(file);
    if (deferCompletion) {
      _busy = true;
      final Completer<void> completer = Completer<void>();
      pending.add(completer);
      try {
        await completer.future;
      } finally {
        _busy = false;
      }
    }
  }

  void completeAll() {
    for (final Completer<void> c in pending) {
      if (!c.isCompleted) {
        c.complete();
      }
    }
    pending.clear();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    completeAll();
  }
}

dom.SimulationEvent _event(dom.SimulationEventType type) {
  return dom.SimulationEvent(
    type: type,
    position: dom.Vector2(100.0, 100.0),
  );
}

void main() {
  test(
    'FlameGameAudioService keeps native SFX pool strictly bounded under sustained load',
    () async {
      DateTime now = DateTime.utc(2026, 1, 1);
      final List<_FakeSfxPlayerSlot> createdSlots = <_FakeSfxPlayerSlot>[];

      final FlameGameAudioService service = FlameGameAudioService(
        cacheLoader: (List<String> _) async {},
        clock: () => now,
        isWebOverride: false,
        sfxSlotFactory: () {
          final _FakeSfxPlayerSlot slot = _FakeSfxPlayerSlot();
          createdSlots.add(slot);
          return slot;
        },
      )..setBgmMuted(true);
      await service.init();

      final List<dom.SimulationEventType> burst = <dom.SimulationEventType>[
        dom.SimulationEventType.squireSlash,
        dom.SimulationEventType.arcaneBolt,
        dom.SimulationEventType.coinPop,
        dom.SimulationEventType.townPurchase,
        dom.SimulationEventType.potionDrink,
        dom.SimulationEventType.levelUp,
        dom.SimulationEventType.heroPromoted,
        dom.SimulationEventType.dungeonHornSounded,
        dom.SimulationEventType.dungeonCleared,
      ];

      for (int i = 0; i < 600; i++) {
        now = now.add(const Duration(milliseconds: 350));
        service.playUiClick();
        service.playEvent(_event(burst[i % burst.length]));
      }
      await Future<void>.delayed(Duration.zero);

      // 6 rapid SFX * 2 slots + 4 fanfare SFX * 1 slot = 16 max players.
      expect(createdSlots.length, lessThanOrEqualTo(16));
      final int totalPlays = createdSlots.fold<int>(
        0,
        (int sum, _FakeSfxPlayerSlot s) => sum + s.playedFiles.length,
      );
      expect(totalPlays, greaterThan(500));

      service.dispose();
      expect(
        createdSlots.every((_FakeSfxPlayerSlot s) => s.disposed),
        isTrue,
      );
    },
  );

  test(
    'FlameGameAudioService allocates up to 2 busy slots per rapid SFX and skips overflow',
    () async {
      DateTime now = DateTime.utc(2026, 1, 1);
      final List<_FakeSfxPlayerSlot> createdSlots = <_FakeSfxPlayerSlot>[];

      final FlameGameAudioService service = FlameGameAudioService(
        cacheLoader: (List<String> _) async {},
        clock: () => now,
        isWebOverride: false,
        sfxSlotFactory: () {
          final _FakeSfxPlayerSlot slot =
              _FakeSfxPlayerSlot(deferCompletion: true);
          createdSlots.add(slot);
          return slot;
        },
      )..setBgmMuted(true);
      await service.init();

      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots.length, 1);
      expect(createdSlots[0].isBusy, isTrue);

      now = now.add(const Duration(milliseconds: 200));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots.length, 2);
      expect(createdSlots[1].isBusy, isTrue);

      // 3rd overlapping trigger while both slots are busy is skipped.
      now = now.add(const Duration(milliseconds: 200));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots.length, 2);
      expect(createdSlots[0].playedFiles.length, 1);
      expect(createdSlots[1].playedFiles.length, 1);

      // Once released, the existing pool slots are reused.
      createdSlots[0].completeAll();
      createdSlots[1].completeAll();
      await Future<void>.delayed(Duration.zero);

      now = now.add(const Duration(milliseconds: 200));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots.length, 2);
      expect(
        createdSlots[0].playedFiles.length + createdSlots[1].playedFiles.length,
        3,
      );

      service.dispose();
    },
  );

  test(
    'FlameGameAudioService caps shared web SFX pool at 4 slots after unlock',
    () async {
      DateTime now = DateTime.utc(2026, 1, 1);
      final List<_FakeSfxPlayerSlot> createdSlots = <_FakeSfxPlayerSlot>[];

      final FlameGameAudioService service = FlameGameAudioService(
        cacheLoader: (List<String> _) async {},
        clock: () => now,
        isWebOverride: true,
        sfxSlotFactory: () {
          final _FakeSfxPlayerSlot slot = _FakeSfxPlayerSlot();
          createdSlots.add(slot);
          return slot;
        },
      )..setBgmMuted(true);
      await service.init();

      // Blocked until first user gesture on web.
      service.playEvent(_event(dom.SimulationEventType.coinPop));
      expect(createdSlots, isEmpty);

      service.unlockOnUserInteraction();
      final List<dom.SimulationEventType> allTypes =
          <dom.SimulationEventType>[
        dom.SimulationEventType.squireSlash,
        dom.SimulationEventType.arcaneBolt,
        dom.SimulationEventType.coinPop,
        dom.SimulationEventType.townPurchase,
        dom.SimulationEventType.potionDrink,
        dom.SimulationEventType.levelUp,
        dom.SimulationEventType.heroPromoted,
        dom.SimulationEventType.dungeonHornSounded,
        dom.SimulationEventType.dungeonCleared,
      ];
      for (final dom.SimulationEventType t in allTypes) {
        now = now.add(const Duration(milliseconds: 400));
        service.playEvent(_event(t));
      }
      service.playUiClick();
      await Future<void>.delayed(Duration.zero);

      expect(createdSlots.length, lessThanOrEqualTo(4));
      service.dispose();
    },
  );

  test(
    'FlameGameAudioService enforces throttling, muting, and post-dispose guards',
    () async {
      DateTime now = DateTime.utc(2026, 1, 1);
      final List<_FakeSfxPlayerSlot> createdSlots = <_FakeSfxPlayerSlot>[];

      final FlameGameAudioService service = FlameGameAudioService(
        cacheLoader: (List<String> _) async {},
        clock: () => now,
        isWebOverride: false,
        sfxSlotFactory: () {
          final _FakeSfxPlayerSlot slot = _FakeSfxPlayerSlot();
          createdSlots.add(slot);
          return slot;
        },
      )..setBgmMuted(true);
      await service.init();

      // Throttled inside minIntervalMs (110ms for sfx_sword_hit.wav).
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      now = now.add(const Duration(milliseconds: 40));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      await Future<void>.delayed(Duration.zero);
      expect(createdSlots.length, 1);
      expect(createdSlots[0].playedFiles.length, 1);

      // Muted SFX skips playback.
      service.setSfxMuted(true);
      now = now.add(const Duration(milliseconds: 500));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots[0].playedFiles.length, 1);

      // Unmuting resumes playback on existing slot.
      service.setSfxMuted(false);
      now = now.add(const Duration(milliseconds: 500));
      service.playEvent(_event(dom.SimulationEventType.squireSlash));
      expect(createdSlots[0].playedFiles.length, 2);

      // Dispose marks all slots disposed and blocks further playback.
      service.dispose();
      expect(createdSlots[0].disposed, isTrue);
      now = now.add(const Duration(milliseconds: 500));
      service.playEvent(_event(dom.SimulationEventType.coinPop));
      service.playUiClick();
      expect(createdSlots.length, 1);
      expect(createdSlots[0].playedFiles.length, 2);
    },
  );
}
