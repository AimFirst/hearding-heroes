import '../domain/domain.dart';

/// Outcome returned when loading the local kingdom save from disk.
class SaveLoadResult {
  /// Creates a save load result.
  const SaveLoadResult({
    this.snapshot,
    this.recoveredFromBackup = false,
    this.errorMessage,
  });

  /// Validated snapshot restored from storage, or `null` for a fresh town.
  final SaveSnapshot? snapshot;

  /// Whether [snapshot] was recovered from the `.bak` fallback slot after the
  /// primary save was missing or corrupted.
  final bool recoveredFromBackup;

  /// Optional diagnostic summary when fallback or failure occurred.
  final String? errorMessage;

  /// Whether a usable save snapshot was loaded.
  bool get hasSnapshot => snapshot != null;
}

/// Abstract local storage contract decoupling domain & state layers from disk I/O.
abstract interface class LocalSaveStore {
  /// Loads and validates the active local kingdom save, falling back to backup.
  Future<SaveLoadResult> load();

  /// Atomically persists [snapshot] to local storage.
  Future<void> save(SaveSnapshot snapshot);

  /// Deletes all locally persisted kingdom save files.
  Future<void> deleteAll();

  /// Returns a stable per-install device identifier, creating one if absent.
  Future<String> loadOrCreateDeviceId();

  /// Loads the last cloud `save_revision` known to be synced on this device (`0` if never synced).
  Future<int> loadLastSyncedRevision();

  /// Atomically persists the last cloud `save_revision` synced on this device.
  Future<void> saveLastSyncedRevision(int revision);
}
