import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'key_value_save_store.dart';
import 'save_repository.dart';

/// Browser `window.localStorage` adapter with an in-memory fallback cache so
/// strict privacy modes or quota errors never interrupt gameplay.
class _BrowserLocalStorageAdapter implements KeyValueStorageAdapter {
  final InMemoryKeyValueStorage _fallback = InMemoryKeyValueStorage();

  @override
  String? read(String key) {
    try {
      return web.window.localStorage.getItem(key) ?? _fallback.read(key);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('localStorage read failed, using memory cache: $error');
      }
      return _fallback.read(key);
    }
  }

  @override
  void write(String key, String value) {
    _fallback.write(key, value);
    try {
      web.window.localStorage.setItem(key, value);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('localStorage write failed, kept in memory cache: $error');
      }
    }
  }

  @override
  void remove(String key) {
    _fallback.remove(key);
    try {
      web.window.localStorage.removeItem(key);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('localStorage remove failed: $error');
      }
    }
  }
}

/// Creates a `window.localStorage`-backed [KeyValueSaveStore] on Web.
LocalSaveStore createLocalSaveStore() =>
    KeyValueSaveStore(_BrowserLocalStorageAdapter());
