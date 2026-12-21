import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/persistence/persistence.dart';

class _ThrowingKeyValueStorage implements KeyValueStorageAdapter {
  @override
  String? read(String key) => throw StateError('storage disabled');

  @override
  void write(String key, String value) => throw StateError('quota exceeded');

  @override
  void remove(String key) => throw StateError('storage disabled');
}

SaveSnapshot _buildSnapshot({
  required int treasuryGold,
  required int saveRevision,
}) {
  final SimulationEngine engine = SimulationEngine.createDefaultV04();
  engine.treasuryGold = treasuryGold;
  return engine.exportSnapshot(
    savedAtUtc: DateTime.utc(2026, 12, 20, 12, 0),
    deviceId: 'test-device',
    saveRevision: saveRevision,
  );
}

void main() {
  late InMemoryKeyValueStorage adapter;
  late KeyValueSaveStore store;

  setUp(() {
    adapter = InMemoryKeyValueStorage();
    store = KeyValueSaveStore(adapter);
  });

  test('fresh store returns empty load result', () async {
    final SaveLoadResult result = await store.load();
    expect(result.hasSnapshot, isFalse);
    expect(result.recoveredFromBackup, isFalse);
    expect(result.errorMessage, isNull);
  });

  test('save and load round-trip preserves state and verifies checksum',
      () async {
    final SaveSnapshot snapshot =
        _buildSnapshot(treasuryGold: 777, saveRevision: 3);
    await store.save(snapshot);

    final SaveLoadResult loaded = await store.load();
    expect(loaded.hasSnapshot, isTrue);
    expect(loaded.recoveredFromBackup, isFalse);
    expect(loaded.snapshot!.town.treasuryGold, 777);
    expect(loaded.snapshot!.saveRevision, 3);
  });

  test('second save rotates valid primary into backup key', () async {
    final SaveSnapshot first =
        _buildSnapshot(treasuryGold: 120, saveRevision: 1);
    final SaveSnapshot second =
        _buildSnapshot(treasuryGold: 340, saveRevision: 2);

    await store.save(first);
    await store.save(second);

    final String? primaryRaw = adapter.read(KeyValueSaveStore.primaryKey);
    final String? backupRaw = adapter.read(KeyValueSaveStore.backupKey);
    expect(primaryRaw, isNotNull);
    expect(backupRaw, isNotNull);

    final SaveSnapshot? primaryParsed =
        SaveSnapshot.tryFromJsonString(primaryRaw!, verifyChecksum: true);
    final SaveSnapshot? backupParsed =
        SaveSnapshot.tryFromJsonString(backupRaw!, verifyChecksum: true);
    expect(primaryParsed!.town.treasuryGold, 340);
    expect(backupParsed!.town.treasuryGold, 120);
  });

  test('corrupt primary recovers from backup and does not clobber valid backup',
      () async {
    final SaveSnapshot backupSnapshot =
        _buildSnapshot(treasuryGold: 500, saveRevision: 3);
    final SaveSnapshot latestSnapshot =
        _buildSnapshot(treasuryGold: 550, saveRevision: 4);
    await store.save(backupSnapshot);
    await store.save(latestSnapshot);

    // Corrupt primary slot.
    adapter.write(KeyValueSaveStore.primaryKey, '{not valid json');

    final SaveLoadResult recovered = await store.load();
    expect(recovered.hasSnapshot, isTrue);
    expect(recovered.recoveredFromBackup, isTrue);
    expect(recovered.snapshot!.town.treasuryGold, 500);

    // Saving a new snapshot while primary is corrupt must preserve valid backup.
    final SaveSnapshot replacement =
        _buildSnapshot(treasuryGold: 620, saveRevision: 5);
    await store.save(replacement);

    final String? backupRaw = adapter.read(KeyValueSaveStore.backupKey);
    expect(backupRaw, isNotNull);
    final SaveSnapshot? backupParsed =
        SaveSnapshot.tryFromJsonString(backupRaw!, verifyChecksum: true);
    expect(backupParsed!.town.treasuryGold, 500);
  });

  test('deleteAll clears saves and sync meta while preserving deviceId',
      () async {
    final String deviceId = await store.loadOrCreateDeviceId();
    await store.save(_buildSnapshot(treasuryGold: 250, saveRevision: 2));
    await store.save(_buildSnapshot(treasuryGold: 300, saveRevision: 3));
    await store.saveLastSyncedRevision(3);

    await store.deleteAll();

    expect(adapter.read(KeyValueSaveStore.primaryKey), isNull);
    expect(adapter.read(KeyValueSaveStore.backupKey), isNull);
    expect(adapter.read(KeyValueSaveStore.syncMetaKey), isNull);
    expect(await store.loadOrCreateDeviceId(), deviceId);
    expect(await store.loadLastSyncedRevision(), 0);
  });

  test('loadOrCreateDeviceId returns stable non-empty id', () async {
    final String first = await store.loadOrCreateDeviceId();
    final String second = await store.loadOrCreateDeviceId();

    expect(first, isNotEmpty);
    expect(second, first);
  });

  test('sync revision round-trips and clamps negative values to zero',
      () async {
    expect(await store.loadLastSyncedRevision(), 0);

    await store.saveLastSyncedRevision(9);
    expect(await store.loadLastSyncedRevision(), 9);

    await store.saveLastSyncedRevision(-5);
    expect(await store.loadLastSyncedRevision(), 0);
  });

  test('gracefully handles throwing storage adapter', () async {
    final KeyValueSaveStore throwingStore =
        KeyValueSaveStore(_ThrowingKeyValueStorage());
    final SaveSnapshot snapshot =
        _buildSnapshot(treasuryGold: 100, saveRevision: 1);

    await throwingStore.save(snapshot);
    final SaveLoadResult loaded = await throwingStore.load();
    expect(loaded.hasSnapshot, isFalse);
    expect(loaded.errorMessage, isNotNull);

    await throwingStore.deleteAll();
    expect(await throwingStore.loadOrCreateDeviceId(), isNotEmpty);
    expect(await throwingStore.loadLastSyncedRevision(), 0);
    await throwingStore.saveLastSyncedRevision(4);
  });
}
