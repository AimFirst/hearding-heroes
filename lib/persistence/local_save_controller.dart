import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';
import 'save_repository.dart';

/// Coordinates debounced milestone saves, periodic dirty autosaves, and
/// lifecycle-triggered local persistence for [SimulationEngine].
class LocalSaveController {
  /// Creates a save controller observing [viewModel] and persisting to [store].
  LocalSaveController({
    required this.engine,
    required this.viewModel,
    required this.store,
    required this.deviceId,
    int initialRevision = 0,
    DateTime Function()? clock,
    this.debounceDuration = const Duration(seconds: 2),
    this.periodicInterval = const Duration(seconds: 30),
  })  : _saveRevision = initialRevision,
        _clock = clock ?? DateTime.now,
        _lastObservedMilestoneVersion = viewModel.milestoneVersion,
        _lastObservedDungeonsCleared = engine.totalDungeonsCleared,
        _lastSavedElapsedSeconds = engine.elapsedSeconds;

  /// Active pure-Dart simulation engine.
  final SimulationEngine engine;

  /// Reactive view-model broadcasting player mutations and prefs.
  final TownViewModel viewModel;

  /// Underlying local persistence store.
  final LocalSaveStore store;

  /// Stable per-installation device identifier.
  final String deviceId;

  /// Debounce window applied after high-value player mutations.
  final Duration debounceDuration;

  /// Interval between periodic dirty autosaves while active.
  final Duration periodicInterval;

  final DateTime Function() _clock;
  int _saveRevision;
  int _lastObservedMilestoneVersion;
  int _lastObservedDungeonsCleared;
  double _lastSavedElapsedSeconds;
  bool _isDirty = false;
  bool _started = false;
  bool _disposed = false;
  Timer? _debounceTimer;
  Timer? _periodicTimer;
  Future<void> _saveQueue = Future<void>.value();

  /// Completes once all currently queued save operations have finished.
  Future<void> waitForIdle() => _saveQueue;

  /// Most recently persisted local save revision number.
  int get saveRevision => _saveRevision;

  /// Whether unpersisted mutations or elapsed simulation time exist.
  bool get isDirty =>
      _isDirty ||
      engine.elapsedSeconds > _lastSavedElapsedSeconds ||
      engine.totalDungeonsCleared != _lastObservedDungeonsCleared;

  /// Computes safe non-negative offline elapsed duration between [savedAtUtc]
  /// and [nowUtc], clamping negative device clock skew to [Duration.zero].
  static Duration computeOfflineElapsed({
    required DateTime savedAtUtc,
    required DateTime nowUtc,
  }) {
    final Duration raw = nowUtc.toUtc().difference(savedAtUtc.toUtc());
    return raw.isNegative ? Duration.zero : raw;
  }

  /// Begins observing [viewModel] milestones and running the periodic timer.
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    viewModel.addListener(_onViewModelChanged);
    _periodicTimer = Timer.periodic(periodicInterval, (_) {
      if (isDirty) {
        unawaited(saveNow());
      }
    });
  }

  void _onViewModelChanged() {
    if (_disposed) {
      return;
    }
    final bool milestoneChanged =
        viewModel.milestoneVersion != _lastObservedMilestoneVersion;
    final bool dungeonChanged =
        engine.totalDungeonsCleared != _lastObservedDungeonsCleared;
    if (milestoneChanged || dungeonChanged) {
      _lastObservedMilestoneVersion = viewModel.milestoneVersion;
      _lastObservedDungeonsCleared = engine.totalDungeonsCleared;
      _isDirty = true;
      _scheduleDebouncedSave();
    }
  }

  void _scheduleDebouncedSave() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounceDuration, () {
      if (!_disposed) {
        unawaited(saveNow());
      }
    });
  }

  /// Immediately exports and atomically persists the current game state.
  /// Returns `true` when the write completes without error.
  Future<bool> saveNow({bool pendingCloudSync = false}) {
    if (_disposed) {
      return Future<bool>.value(false);
    }
    _debounceTimer?.cancel();
    _debounceTimer = null;

    final Future<bool> next = _saveQueue.then<bool>((_) async {
      if (_disposed) {
        return false;
      }
      final int nextRevision = _saveRevision + 1;
      final SaveSnapshot snapshot = engine.exportSnapshot(
        saveRevision: nextRevision,
        savedAtUtc: _clock().toUtc(),
        deviceId: deviceId,
        pendingCloudSync: pendingCloudSync,
        preferences: SavePreferencesSnapshot(
          isBgmMuted: viewModel.isBgmMuted,
          isSfxMuted: viewModel.isSfxMuted,
        ),
      );
      try {
        await store.save(snapshot);
        _saveRevision = nextRevision;
        _lastObservedMilestoneVersion = viewModel.milestoneVersion;
        _lastObservedDungeonsCleared = engine.totalDungeonsCleared;
        _lastSavedElapsedSeconds = engine.elapsedSeconds;
        _isDirty = false;
        return true;
      } catch (error) {
        if (kDebugMode) {
          debugPrint('LocalSaveController.saveNow failed: $error');
        }
        _isDirty = true;
        return false;
      }
    });
    _saveQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Resets dirty tracking and revision cursor after an external (cloud) save
  /// replaces the active simulation state in-place.
  void resetBaselineAfterExternalRestore({required int saveRevision}) {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _saveRevision = saveRevision;
    _lastObservedMilestoneVersion = viewModel.milestoneVersion;
    _lastObservedDungeonsCleared = engine.totalDungeonsCleared;
    _lastSavedElapsedSeconds = engine.elapsedSeconds;
    _isDirty = false;
  }

  /// Stops listeners and cancels pending save timers.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (_started) {
      viewModel.removeListener(_onViewModelChanged);
    }
  }
}
