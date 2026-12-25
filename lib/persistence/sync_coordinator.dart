import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';
import 'cloud_save_repository.dart';
import 'local_save_controller.dart';
import 'save_repository.dart';

/// Coordinates optional cloud authentication, throttled cloud pushes,
/// background sync retries, and non-destructive conflict resolution.
class SyncCoordinator extends ChangeNotifier {
  /// Creates a sync coordinator bridging [localStore], [localSaveController],
  /// and [cloudStore].
  SyncCoordinator({
    required this.engine,
    required this.viewModel,
    required this.localStore,
    required this.localSaveController,
    required this.cloudStore,
    required this.deviceId,
    bool initialPendingCloudSync = false,
    DateTime Function()? clock,
    this.milestoneDebounce = const Duration(seconds: 5),
    this.periodicSyncInterval = const Duration(minutes: 4),
  })  : _clock = clock ?? DateTime.now,
        _pendingLocalChanges = initialPendingCloudSync,
        _lastObservedMilestoneVersion = viewModel.milestoneVersion,
        _lastObservedDungeonsCleared = engine.totalDungeonsCleared,
        _account = cloudStore.currentAccount,
        _status = !cloudStore.isConfigured
            ? CloudSyncStatus.disabled
            : (cloudStore.currentAccount == null
                ? CloudSyncStatus.signedOut
                : (initialPendingCloudSync
                    ? CloudSyncStatus.offlinePending
                    : CloudSyncStatus.idle));

  /// Active pure-Dart simulation engine.
  final SimulationEngine engine;

  /// Reactive view-model broadcasting player mutations.
  final TownViewModel viewModel;

  /// Local atomic file store.
  final LocalSaveStore localStore;

  /// Local autosave coordinator.
  final LocalSaveController localSaveController;

  /// Remote cloud storage & auth adapter.
  final CloudSaveStore cloudStore;

  /// Stable per-install device identifier.
  final String deviceId;

  /// Debounce window before pushing high-value milestones to the cloud.
  final Duration milestoneDebounce;

  /// Periodic background dirty push interval while signed in.
  final Duration periodicSyncInterval;

  final DateTime Function() _clock;
  StreamSubscription<CloudAccountInfo?>? _authSub;
  Timer? _milestoneTimer;
  Timer? _periodicTimer;

  CloudAccountInfo? _account;
  CloudSyncStatus _status;
  DateTime? _lastSyncedAtUtc;
  String? _statusMessage;
  CloudConflictState? _activeConflict;
  bool _isCloudModalOpen = false;
  Future<void>? _activeSyncFuture;
  bool _pendingLocalChanges;
  int _lastObservedMilestoneVersion;
  int _lastObservedDungeonsCleared;
  bool _started = false;
  bool _disposed = false;

  /// Whether cloud sync is configured in this build.
  bool get isConfigured => cloudStore.isConfigured;

  /// Public hCaptcha sitekey for Auth bot protection, or `null` when disabled.
  String? get hcaptchaSiteKey => cloudStore.hcaptchaSiteKey;

  /// Whether email/password sign-in and sign-up require an hCaptcha token.
  bool get requiresCaptcha => (hcaptchaSiteKey ?? '').trim().isNotEmpty;

  /// Currently signed-in account, or `null` when playing as a guest.
  CloudAccountInfo? get account => _account;

  /// Whether a cloud account session is active.
  bool get isSignedIn => _account != null;

  /// Current high-level cloud synchronization status.
  CloudSyncStatus get status => _status;

  /// UTC timestamp of the most recent successful cloud push or pull.
  DateTime? get lastSyncedAtUtc => _lastSyncedAtUtc;

  /// Human-readable status or error message for the Cloud Save modal.
  String? get statusMessage => _statusMessage;

  /// Active diverged conflict awaiting explicit player resolution, if any.
  CloudConflictState? get activeConflict => _activeConflict;

  /// Whether the Settings Cloud Save modal is currently open.
  bool get isCloudModalOpen => _isCloudModalOpen;

  /// Concise label shown on the Settings popover tile.
  String get shortStatusLabel => switch (_status) {
        CloudSyncStatus.disabled => 'Local Only',
        CloudSyncStatus.signedOut => 'Guest',
        CloudSyncStatus.idle => 'Signed In',
        CloudSyncStatus.syncing => 'Syncing…',
        CloudSyncStatus.synced => 'Synced',
        CloudSyncStatus.conflict => 'Conflict!',
        CloudSyncStatus.offlinePending => 'Pending',
        CloudSyncStatus.error => 'Retry',
      };

  /// Opens the Cloud Save modal.
  void openCloudModal() {
    _isCloudModalOpen = true;
    notifyListeners();
  }

  /// Closes the Cloud Save modal.
  void closeCloudModal() {
    if (!_isCloudModalOpen) {
      return;
    }
    _isCloudModalOpen = false;
    notifyListeners();
  }

  /// Starts listening to auth state, milestones, and periodic sync timers.
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    viewModel.addListener(_onViewModelChanged);

    if (!cloudStore.isConfigured) {
      return;
    }
    _authSub = cloudStore.authStateChanges.listen((CloudAccountInfo? next) {
      if (_disposed) {
        return;
      }
      final bool wasSignedIn = _account != null;
      _account = next;
      if (next == null) {
        _activeConflict = null;
        _milestoneTimer?.cancel();
        _status = CloudSyncStatus.signedOut;
        _statusMessage = null;
      } else if (!wasSignedIn) {
        _status = CloudSyncStatus.idle;
        unawaited(syncNow());
      }
      notifyListeners();
    });

    _periodicTimer = Timer.periodic(periodicSyncInterval, (_) {
      if (isSignedIn && _hasUnsyncedLocalChanges() && _activeConflict == null) {
        unawaited(syncNow());
      }
    });

    if (isSignedIn) {
      unawaited(syncNow());
    }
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
      _pendingLocalChanges = true;
      if (isSignedIn && _activeConflict == null) {
        _milestoneTimer?.cancel();
        _milestoneTimer = Timer(milestoneDebounce, () {
          if (!_disposed && isSignedIn && _activeConflict == null) {
            unawaited(syncNow());
          }
        });
      }
    }
  }

  bool _hasUnsyncedLocalChanges() =>
      _pendingLocalChanges || localSaveController.isDirty;

  bool _hasMeaningfulLocalProgress() =>
      localSaveController.saveRevision > 0 ||
      engine.elapsedSeconds > 15.0 ||
      viewModel.milestoneVersion > 0 ||
      engine.charterStarRank > 1 ||
      engine.frontierRank > 1;

  SaveSnapshot _exportCurrentSnapshot({required bool pendingCloudSync}) {
    final int rev =
        localSaveController.saveRevision > 0 ? localSaveController.saveRevision : 1;
    return engine.exportSnapshot(
      saveRevision: rev,
      savedAtUtc: _clock().toUtc(),
      deviceId: deviceId,
      pendingCloudSync: pendingCloudSync,
      preferences: SavePreferencesSnapshot(
        isBgmMuted: viewModel.isBgmMuted,
        isSfxMuted: viewModel.isSfxMuted,
      ),
    );
  }

  /// Creates a new cloud account with [email] and [password] and triggers initial sync.
  Future<bool> signUpWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    if (!cloudStore.isConfigured) {
      _statusMessage = 'Cloud sync is not configured in this build.';
      notifyListeners();
      return false;
    }
    try {
      final CloudAccountInfo info = await cloudStore.signUpWithEmailPassword(
        email: email,
        password: password,
        captchaToken: captchaToken,
      );
      _account = info;
      if (_activeSyncFuture == null) {
        _status = CloudSyncStatus.idle;
      }
      _statusMessage = 'Account created as ${info.email}';
      notifyListeners();
      await syncNow();
      return true;
    } catch (error) {
      _statusMessage = _friendlyError(error);
      notifyListeners();
      return false;
    }
  }

  /// Signs in with [email] and [password] and triggers initial sync.
  Future<bool> signInWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    if (!cloudStore.isConfigured) {
      _statusMessage = 'Cloud sync is not configured in this build.';
      notifyListeners();
      return false;
    }
    try {
      final CloudAccountInfo info = await cloudStore.signInWithEmailPassword(
        email: email,
        password: password,
        captchaToken: captchaToken,
      );
      _account = info;
      if (_activeSyncFuture == null) {
        _status = CloudSyncStatus.idle;
      }
      _statusMessage = 'Signed in as ${info.email}';
      notifyListeners();
      await syncNow();
      return true;
    } catch (error) {
      _statusMessage = _friendlyError(error);
      notifyListeners();
      return false;
    }
  }

  /// Signs out locally while keeping the device's local save intact.
  Future<void> signOut() async {
    _milestoneTimer?.cancel();
    _activeConflict = null;
    await cloudStore.signOut();
    _account = null;
    _status = cloudStore.isConfigured
        ? CloudSyncStatus.signedOut
        : CloudSyncStatus.disabled;
    _statusMessage = 'Signed out. Local save remains on this device.';
    notifyListeners();
  }

  /// Deletes the cloud account and cascades cloud save deletion, leaving the
  /// device's local save intact.
  Future<bool> deleteCloudAccount() async {
    if (!isSignedIn) {
      return false;
    }
    try {
      _milestoneTimer?.cancel();
      await cloudStore.deleteAccount();
      await localStore.saveLastSyncedRevision(0);
      _account = null;
      _activeConflict = null;
      _lastSyncedAtUtc = null;
      _status = CloudSyncStatus.signedOut;
      _statusMessage = 'Cloud account deleted. Your local save is safe.';
      notifyListeners();
      return true;
    } catch (error) {
      _statusMessage = _friendlyError(error);
      notifyListeners();
      return false;
    }
  }

  /// Best-effort cloud push invoked when the app moves to background.
  Future<void> onAppBackgrounded() async {
    if (!isSignedIn || _activeConflict != null) {
      return;
    }
    if (_hasUnsyncedLocalChanges()) {
      await syncNow();
    }
  }

  /// Runs a full optimistic-concurrency cloud sync cycle. If a sync is already
  /// in flight, awaits that active cycle instead of dropping the caller early.
  Future<void> syncNow() {
    if (_disposed || !cloudStore.isConfigured || !isSignedIn) {
      return Future<void>.value();
    }
    final Future<void>? existing = _activeSyncFuture;
    if (existing != null) {
      return existing;
    }
    final Future<void> run = _performSyncNow();
    _activeSyncFuture = run;
    return run;
  }

  Future<void> _performSyncNow() async {
    _milestoneTimer?.cancel();
    _status = CloudSyncStatus.syncing;
    _statusMessage = null;
    notifyListeners();

    try {
      final int lastSyncedRev = await localStore.loadLastSyncedRevision();
      final CloudSaveSummary? remote = await cloudStore.fetchSummary();
      final bool localUnsynced = _hasUnsyncedLocalChanges();

      if (remote == null) {
        await _pushWithExpectedRevision(0);
        return;
      }

      if (remote.saveRevision > lastSyncedRev) {
        final bool isFreshDevice =
            lastSyncedRev == 0 && !_hasMeaningfulLocalProgress();
        if (isFreshDevice || !localUnsynced) {
          await _pullRemoteSave(remote);
          return;
        }
        _activeConflict = CloudConflictState(
          localSnapshot: _exportCurrentSnapshot(pendingCloudSync: true),
          remoteSummary: remote,
        );
        _status = CloudSyncStatus.conflict;
        _statusMessage = 'Local and cloud saves differ. Choose which to keep.';
        return;
      }

      if (remote.saveRevision == lastSyncedRev) {
        if (localUnsynced) {
          await _pushWithExpectedRevision(remote.saveRevision);
        } else {
          _status = CloudSyncStatus.synced;
          _lastSyncedAtUtc ??= remote.updatedAtUtc;
        }
        return;
      }

      // Remote revision is behind lastSyncedRev (e.g., server reset/recreated).
      _activeConflict = CloudConflictState(
        localSnapshot: _exportCurrentSnapshot(pendingCloudSync: true),
        remoteSummary: remote,
      );
      _status = CloudSyncStatus.conflict;
      _statusMessage = 'Cloud save version changed. Choose which to keep.';
    } catch (error) {
      if (kDebugMode) {
        debugPrint('SyncCoordinator.syncNow failed: $error');
      }
      _pendingLocalChanges = true;
      await localSaveController.saveNow(pendingCloudSync: true);
      _status = CloudSyncStatus.offlinePending;
      _statusMessage = 'Offline — saved locally and will sync when back online.';
    } finally {
      _activeSyncFuture = null;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Resolves an active conflict by uploading this device's save over cloud.
  Future<void> resolveConflictKeepLocal() async {
    final CloudConflictState? conflict = _activeConflict;
    if (conflict == null || !isSignedIn || _activeSyncFuture != null) {
      return;
    }
    final Completer<void> lock = Completer<void>();
    _activeSyncFuture = lock.future;
    _status = CloudSyncStatus.syncing;
    _statusMessage = null;
    notifyListeners();
    try {
      await _pushWithExpectedRevision(conflict.remoteSummary.saveRevision);
    } catch (error) {
      _pendingLocalChanges = true;
      await localSaveController.saveNow(pendingCloudSync: true);
      _status = CloudSyncStatus.offlinePending;
      _statusMessage = _friendlyError(error);
    } finally {
      _activeSyncFuture = null;
      lock.complete();
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Resolves an active conflict by downloading and applying the cloud save.
  Future<void> resolveConflictUseCloud() async {
    final CloudConflictState? conflict = _activeConflict;
    if (conflict == null || !isSignedIn || _activeSyncFuture != null) {
      return;
    }
    final Completer<void> lock = Completer<void>();
    _activeSyncFuture = lock.future;
    _status = CloudSyncStatus.syncing;
    _statusMessage = null;
    notifyListeners();
    try {
      await _pullRemoteSave(conflict.remoteSummary);
    } catch (error) {
      _status = CloudSyncStatus.error;
      _statusMessage = _friendlyError(error);
    } finally {
      _activeSyncFuture = null;
      lock.complete();
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  Future<void> _pushWithExpectedRevision(int expectedRevision) async {
    final SaveSnapshot snapshot = _exportCurrentSnapshot(pendingCloudSync: false);
    final CloudPushResult result = await cloudStore.pushSave(
      snapshot: snapshot,
      expectedRevision: expectedRevision,
    );
    if (result.isOk) {
      final int newCloudRev = result.saveRevision ?? (expectedRevision + 1);
      await localStore.saveLastSyncedRevision(newCloudRev);
      _pendingLocalChanges = false;
      _activeConflict = null;
      _lastSyncedAtUtc = result.updatedAtUtc ?? _clock().toUtc();
      await localSaveController.saveNow(pendingCloudSync: false);
      _status = CloudSyncStatus.synced;
      _statusMessage = null;
      return;
    }
    final CloudSaveSummary? remote = result.remoteConflictSummary;
    if (remote != null) {
      _activeConflict = CloudConflictState(
        localSnapshot: snapshot,
        remoteSummary: remote,
      );
      _status = CloudSyncStatus.conflict;
      _statusMessage = 'Another device updated your cloud save.';
    }
  }

  Future<void> _pullRemoteSave(CloudSaveSummary remoteSummary) async {
    final SaveSnapshot? remote = await cloudStore.downloadSave();
    if (remote == null) {
      _status = CloudSyncStatus.error;
      _statusMessage = 'Cloud save could not be validated. Local save kept.';
      return;
    }
    engine.restoreFromSnapshot(remote);
    viewModel.applyRestoredPreferences(
      isBgmMuted: remote.preferences.isBgmMuted,
      isSfxMuted: remote.preferences.isSfxMuted,
    );
    viewModel.notifyExternalStateChange();

    final SaveSnapshot cleanLocal = SaveSnapshot(
      schemaVersion: remote.schemaVersion,
      saveRevision: remoteSummary.saveRevision,
      savedAtUtc: remote.savedAtUtc,
      deviceId: deviceId,
      pendingCloudSync: false,
      accountMeta: remote.accountMeta,
      town: remote.town,
      preferences: remote.preferences,
    );
    await localStore.save(cleanLocal);
    await localStore.saveLastSyncedRevision(remoteSummary.saveRevision);
    localSaveController.resetBaselineAfterExternalRestore(
      saveRevision: remoteSummary.saveRevision,
    );
    _lastObservedMilestoneVersion = viewModel.milestoneVersion;
    _lastObservedDungeonsCleared = engine.totalDungeonsCleared;
    _pendingLocalChanges = false;
    _activeConflict = null;
    _lastSyncedAtUtc = remoteSummary.updatedAtUtc;
    _status = CloudSyncStatus.synced;
    _statusMessage = 'Loaded latest cloud save.';
  }

  String _friendlyError(Object error) {
    if (error is CloudAuthException) {
      return error.message;
    }
    final String raw = error.toString();
    if (raw.contains('Cloud save rate limit exceeded')) {
      return 'Saved locally — cloud sync is cooling down and will retry shortly.';
    }
    if (raw.startsWith('FormatException: ')) {
      return raw.substring('FormatException: '.length);
    }
    if (raw.startsWith('StateError: ')) {
      return raw.substring('StateError: '.length);
    }
    return 'Unable to reach cloud save right now. Try again shortly.';
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _milestoneTimer?.cancel();
    _periodicTimer?.cancel();
    unawaited(_authSub?.cancel());
    if (_started) {
      viewModel.removeListener(_onViewModelChanged);
    }
    super.dispose();
  }
}
