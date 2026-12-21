import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/persistence/file_save_store.dart';
import 'package:herding_heroes/persistence/persistence.dart';
import 'package:herding_heroes/state/town_view_model.dart';

void main() {
  late Directory tempDir;
  late FileSaveStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hh_save_store_test_');
    store = FileSaveStore(directoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SaveSnapshot buildSnapshot({required int revision, required int gold}) {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = gold;
    return engine.exportSnapshot(
      saveRevision: revision,
      savedAtUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
      deviceId: 'test-device',
    );
  }

  test('Atomic save and load round-trip leaves no staging temp files', () async {
    await store.save(buildSnapshot(revision: 1, gold: 321));
    final SaveLoadResult loaded = await store.load();
    expect(loaded.hasSnapshot, isTrue);
    expect(loaded.recoveredFromBackup, isFalse);
    expect(loaded.snapshot!.saveRevision, 1);
    expect(loaded.snapshot!.town.treasuryGold, 321);

    final File tmp = File('${tempDir.path}/${FileSaveStore.tempFileName}');
    expect(await tmp.exists(), isFalse);
  });

  test('Rotates backup and recovers cleanly when primary save is corrupted', () async {
    await store.save(buildSnapshot(revision: 1, gold: 500));
    await store.save(buildSnapshot(revision: 2, gold: 900));

    final File primary = File('${tempDir.path}/${FileSaveStore.primaryFileName}');
    await primary.writeAsString('{corrupted truncated json');

    final SaveLoadResult recovered = await store.load();
    expect(recovered.hasSnapshot, isTrue);
    expect(recovered.recoveredFromBackup, isTrue);
    expect(recovered.snapshot!.saveRevision, 1);
    expect(recovered.snapshot!.town.treasuryGold, 500);

    // Subsequent save must not overwrite the valid backup with the corrupted file.
    await store.save(buildSnapshot(revision: 3, gold: 1200));
    final SaveLoadResult fresh = await store.load();
    expect(fresh.recoveredFromBackup, isFalse);
    expect(fresh.snapshot!.saveRevision, 3);
    expect(fresh.snapshot!.town.treasuryGold, 1200);
  });

  test('Concurrent saves serialize safely without corruption', () async {
    await Future.wait<void>(<Future<void>>[
      store.save(buildSnapshot(revision: 1, gold: 100)),
      store.save(buildSnapshot(revision: 2, gold: 200)),
      store.save(buildSnapshot(revision: 3, gold: 300)),
      store.save(buildSnapshot(revision: 4, gold: 400)),
    ]);

    final SaveLoadResult loaded = await store.load();
    expect(loaded.hasSnapshot, isTrue);
    expect(loaded.snapshot!.saveRevision, 4);
    expect(loaded.snapshot!.town.treasuryGold, 400);
  });

  test('loadOrCreateDeviceId returns stable identifier across calls', () async {
    final String first = await store.loadOrCreateDeviceId();
    final String second = await store.loadOrCreateDeviceId();
    expect(first, isNotEmpty);
    expect(second, first);
  });

  test('LocalSaveController debounces milestones, increments revisions, and guards clock skew', () async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    final LocalSaveController controller = LocalSaveController(
      engine: engine,
      viewModel: vm,
      store: store,
      deviceId: 'ctrl-device',
      debounceDuration: const Duration(milliseconds: 40),
      periodicInterval: const Duration(seconds: 60),
    )..start();

    try {
      // Negative clock skew clamps cleanly to Duration.zero.
      final Duration skew = LocalSaveController.computeOfflineElapsed(
        savedAtUtc: DateTime.utc(2026, 12, 20, 22, 0, 0),
        nowUtc: DateTime.utc(2026, 12, 20, 21, 0, 0),
      );
      expect(skew, Duration.zero);

      vm.toggleBgmMute();
      final Stopwatch waitTimer = Stopwatch()..start();
      while (controller.saveRevision < 1 &&
          waitTimer.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await controller.waitForIdle();

      expect(controller.saveRevision, 1);
      final SaveLoadResult afterDebounce = await store.load();
      expect(afterDebounce.hasSnapshot, isTrue);
      expect(afterDebounce.snapshot!.preferences.isBgmMuted, isTrue);

      engine.treasuryGold = 777;
      final bool saved = await controller.saveNow();
      expect(saved, isTrue);
      expect(controller.saveRevision, 2);

      final SaveLoadResult afterManual = await store.load();
      expect(afterManual.snapshot!.saveRevision, 2);
      expect(afterManual.snapshot!.town.treasuryGold, 777);
    } finally {
      controller.dispose();
      await controller.waitForIdle();
    }
  });

  test('LocalSaveController serializes concurrent saveNow calls without revision collision', () async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    final LocalSaveController controller = LocalSaveController(
      engine: engine,
      viewModel: vm,
      store: store,
      deviceId: 'ctrl-device',
      periodicInterval: const Duration(seconds: 60),
    )..start();

    try {
      final List<bool> results = await Future.wait<bool>(<Future<bool>>[
        controller.saveNow(),
        controller.saveNow(),
      ]);
      expect(results, <bool>[true, true]);
      expect(controller.saveRevision, 2);

      final SaveLoadResult loaded = await store.load();
      expect(loaded.hasSnapshot, isTrue);
      expect(loaded.snapshot!.saveRevision, 2);
    } finally {
      controller.dispose();
      await controller.waitForIdle();
    }
  });
}
