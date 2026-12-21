import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/domain.dart';
import 'save_repository.dart';

/// Synchronous string key-value storage backend used by [KeyValueSaveStore].
abstract interface class KeyValueStorageAdapter {
  /// Returns the stored string for [key], or `null` if absent.
  String? read(String key);

  /// Persists [value] under [key].
  void write(String key, String value);

  /// Removes any value stored under [key].
  void remove(String key);
}

/// In-memory [KeyValueStorageAdapter] for headless unit tests and restricted
/// browser privacy contexts where persistent storage is unavailable.
class InMemoryKeyValueStorage implements KeyValueStorageAdapter {
  final Map<String, String> _values = <String, String>{};

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String value) => _values[key] = value;

  @override
  void remove(String key) {
    _values.remove(key);
  }
}

/// Two-slot key-value [LocalSaveStore] matching [FileSaveStore] backup and
/// validation semantics without importing `dart:io` or `package:web`.
class KeyValueSaveStore implements LocalSaveStore {
  /// Creates a key-value save store backed by [_storage].
  KeyValueSaveStore(this._storage);

  /// Primary save key.
  static const String primaryKey = 'herding_heroes.save_v1';

  /// Backup save key holding the previous verified snapshot.
  static const String backupKey = 'herding_heroes.save_v1.bak';

  /// Stable device identifier key.
  static const String deviceIdKey = 'herding_heroes.device_id';

  /// Local sync cursor metadata key.
  static const String syncMetaKey = 'herding_heroes.sync_meta';

  final KeyValueStorageAdapter _storage;
  Future<void> _serialQueue = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final Future<T> next = _serialQueue.then<T>((_) => action());
    _serialQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  @override
  Future<SaveLoadResult> load() {
    return _enqueue<SaveLoadResult>(() async {
      try {
        String? primaryError;
        final String? primaryRaw = _storage.read(primaryKey);
        if (primaryRaw != null) {
          final SaveSnapshot? parsed = SaveSnapshot.tryFromJsonString(
            primaryRaw,
            verifyChecksum: true,
          );
          if (parsed != null) {
            return SaveLoadResult(snapshot: parsed);
          }
          primaryError = 'Primary save failed schema or checksum validation.';
          if (kDebugMode) {
            debugPrint('KeyValueSaveStore: $primaryError');
          }
        }

        final String? backupRaw = _storage.read(backupKey);
        if (backupRaw != null) {
          final SaveSnapshot? parsedBak = SaveSnapshot.tryFromJsonString(
            backupRaw,
            verifyChecksum: true,
          );
          if (parsedBak != null) {
            return SaveLoadResult(
              snapshot: parsedBak,
              recoveredFromBackup: true,
              errorMessage:
                  primaryError ?? 'Primary save missing; loaded backup.',
            );
          }
          return const SaveLoadResult(
            errorMessage: 'Both primary and backup saves failed validation.',
          );
        }

        return SaveLoadResult(errorMessage: primaryError);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.load failed: $error');
        }
        return SaveLoadResult(errorMessage: error.toString());
      }
    });
  }

  @override
  Future<void> save(SaveSnapshot snapshot) {
    return _enqueue<void>(() async {
      final String encoded = snapshot.toJsonString();
      try {
        // Rotate previous primary save to backup only if it passes integrity
        // checks so a corrupted primary never overwrites a known-good backup.
        final String? existingRaw = _storage.read(primaryKey);
        if (existingRaw != null) {
          final SaveSnapshot? existingValid = SaveSnapshot.tryFromJsonString(
            existingRaw,
            verifyChecksum: true,
          );
          if (existingValid != null) {
            _storage.write(backupKey, existingRaw);
          }
        }
        _storage.write(primaryKey, encoded);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.save failed: $error');
        }
      }
    });
  }

  @override
  Future<void> deleteAll() {
    return _enqueue<void>(() async {
      try {
        _storage.remove(primaryKey);
        _storage.remove(backupKey);
        _storage.remove(syncMetaKey);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.deleteAll failed: $error');
        }
      }
    });
  }

  @override
  Future<String> loadOrCreateDeviceId() {
    return _enqueue<String>(() async {
      try {
        final String? existing = _storage.read(deviceIdKey)?.trim();
        if (existing != null && existing.isNotEmpty) {
          return existing;
        }
        final String generated = _generateDeviceId();
        _storage.write(deviceIdKey, generated);
        return generated;
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.loadOrCreateDeviceId failed: $error');
        }
        return _generateDeviceId();
      }
    });
  }

  @override
  Future<int> loadLastSyncedRevision() {
    return _enqueue<int>(() async {
      try {
        final String? raw = _storage.read(syncMetaKey);
        if (raw == null) {
          return 0;
        }
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<Object?, Object?>) {
          final Object? rev = decoded['lastSyncedRevision'];
          if (rev is int && rev >= 0) {
            return rev;
          }
        }
        return 0;
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.loadLastSyncedRevision failed: $error');
        }
        return 0;
      }
    });
  }

  @override
  Future<void> saveLastSyncedRevision(int revision) {
    return _enqueue<void>(() async {
      try {
        final int safeRev = math.max(0, revision);
        final String encoded = jsonEncode(<String, Object?>{
          'lastSyncedRevision': safeRev,
        });
        _storage.write(syncMetaKey, encoded);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('KeyValueSaveStore.saveLastSyncedRevision failed: $error');
        }
      }
    });
  }

  String _generateDeviceId() {
    final math.Random rng = math.Random.secure();
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < 16; i++) {
      final int byte = rng.nextInt(256);
      buf.write(byte.toRadixString(16).padLeft(2, '0'));
      if (i == 3 || i == 5 || i == 7 || i == 9) {
        buf.write('-');
      }
    }
    return buf.toString();
  }
}
