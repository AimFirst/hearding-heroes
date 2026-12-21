import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/domain.dart';
import 'save_repository.dart';

/// Two-slot atomic local JSON save store backed by `path_provider`.
///
/// Writes stage to `save_v1.tmp`, flush to disk, rotate the previous verified
/// save to `save_v1.bak.json`, and atomically rename `save_v1.tmp` into place.
class FileSaveStore implements LocalSaveStore {
  /// Creates a file-backed save store.
  ///
  /// Supply [directoryProvider] in unit tests to isolate reads/writes inside a
  /// temporary directory without platform channels.
  FileSaveStore({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  /// Primary save filename inside the application support directory.
  static const String primaryFileName = 'save_v1.json';

  /// Backup save filename holding the previous verified snapshot.
  static const String backupFileName = 'save_v1.bak.json';

  /// Staging file written and flushed before atomic rename.
  static const String tempFileName = 'save_v1.tmp';

  /// Staging file used while rotating the backup copy.
  static const String backupTempFileName = 'save_v1.bak.tmp';

  /// Stable device identifier filename.
  static const String deviceIdFileName = 'device_id.txt';

  /// Local sync cursor metadata filename.
  static const String syncMetaFileName = 'sync_meta.json';

  final Future<Directory> Function() _directoryProvider;
  Future<void> _serialQueue = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final Future<T> next = _serialQueue.then<T>((_) => action());
    _serialQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<Directory> _ensureDir() async {
    final Directory dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  File _fileIn(Directory dir, String name) =>
      File('${dir.path}${Platform.pathSeparator}$name');

  @override
  Future<SaveLoadResult> load() {
    return _enqueue<SaveLoadResult>(() async {
      try {
        final Directory dir = await _ensureDir();
        final File primary = _fileIn(dir, primaryFileName);
        final File backup = _fileIn(dir, backupFileName);

        String? primaryError;
        if (await primary.exists()) {
          final String raw = await primary.readAsString();
          final SaveSnapshot? parsed =
              SaveSnapshot.tryFromJsonString(raw, verifyChecksum: true);
          if (parsed != null) {
            return SaveLoadResult(snapshot: parsed);
          }
          primaryError = 'Primary save failed schema or checksum validation.';
          if (kDebugMode) {
            debugPrint('FileSaveStore: $primaryError');
          }
        }

        if (await backup.exists()) {
          final String rawBak = await backup.readAsString();
          final SaveSnapshot? parsedBak =
              SaveSnapshot.tryFromJsonString(rawBak, verifyChecksum: true);
          if (parsedBak != null) {
            return SaveLoadResult(
              snapshot: parsedBak,
              recoveredFromBackup: true,
              errorMessage: primaryError ?? 'Primary save missing; loaded backup.',
            );
          }
          return const SaveLoadResult(
            errorMessage: 'Both primary and backup saves failed validation.',
          );
        }

        return SaveLoadResult(errorMessage: primaryError);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('FileSaveStore.load failed: $error');
        }
        return SaveLoadResult(errorMessage: error.toString());
      }
    });
  }

  @override
  Future<void> save(SaveSnapshot snapshot) {
    return _enqueue<void>(() async {
      final Directory dir = await _ensureDir();
      final File primary = _fileIn(dir, primaryFileName);
      final File backup = _fileIn(dir, backupFileName);
      final File temp = _fileIn(dir, tempFileName);
      final File backupTemp = _fileIn(dir, backupTempFileName);

      final String encoded = snapshot.toJsonString();
      await temp.writeAsString(encoded, flush: true);

      // Rotate previous primary save to backup only if it passes integrity checks
      // so a corrupted primary file never overwrites a known-good backup.
      if (await primary.exists()) {
        try {
          final String existingRaw = await primary.readAsString();
          final SaveSnapshot? existingValid = SaveSnapshot.tryFromJsonString(
            existingRaw,
            verifyChecksum: true,
          );
          if (existingValid != null) {
            await backupTemp.writeAsString(existingRaw, flush: true);
            await _replaceFile(backupTemp, backup);
          }
        } catch (error) {
          if (kDebugMode) {
            debugPrint('FileSaveStore: backup rotation skipped: $error');
          }
        }
      }

      await _replaceFile(temp, primary);
    });
  }

  @override
  Future<void> deleteAll() {
    return _enqueue<void>(() async {
      final Directory dir = await _ensureDir();
      for (final String name in const <String>[
        primaryFileName,
        backupFileName,
        tempFileName,
        backupTempFileName,
        syncMetaFileName,
      ]) {
        final File f = _fileIn(dir, name);
        if (await f.exists()) {
          await f.delete();
        }
      }
    });
  }

  @override
  Future<String> loadOrCreateDeviceId() {
    return _enqueue<String>(() async {
      final Directory dir = await _ensureDir();
      final File file = _fileIn(dir, deviceIdFileName);
      if (await file.exists()) {
        final String existing = (await file.readAsString()).trim();
        if (existing.isNotEmpty) {
          return existing;
        }
      }
      final String generated = _generateDeviceId();
      final File tmp = _fileIn(dir, '$deviceIdFileName.tmp');
      await tmp.writeAsString(generated, flush: true);
      await _replaceFile(tmp, file);
      return generated;
    });
  }

  @override
  Future<int> loadLastSyncedRevision() {
    return _enqueue<int>(() async {
      try {
        final Directory dir = await _ensureDir();
        final File file = _fileIn(dir, syncMetaFileName);
        if (!await file.exists()) {
          return 0;
        }
        final Object? decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<Object?, Object?>) {
          final Object? rev = decoded['lastSyncedRevision'];
          if (rev is int && rev >= 0) {
            return rev;
          }
        }
        return 0;
      } catch (error) {
        if (kDebugMode) {
          debugPrint('FileSaveStore.loadLastSyncedRevision failed: $error');
        }
        return 0;
      }
    });
  }

  @override
  Future<void> saveLastSyncedRevision(int revision) {
    return _enqueue<void>(() async {
      final Directory dir = await _ensureDir();
      final File file = _fileIn(dir, syncMetaFileName);
      final File tmp = _fileIn(dir, '$syncMetaFileName.tmp');
      final int safeRev = math.max(0, revision);
      final String encoded = jsonEncode(<String, Object?>{
        'lastSyncedRevision': safeRev,
      });
      await tmp.writeAsString(encoded, flush: true);
      await _replaceFile(tmp, file);
    });
  }

  Future<void> _replaceFile(File source, File target) async {
    try {
      await source.rename(target.path);
    } on FileSystemException {
      if (await target.exists()) {
        await target.delete();
      }
      await source.rename(target.path);
    }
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
