import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/persistence/file_save_store.dart';
import 'package:herding_heroes/persistence/persistence.dart';
import 'package:herding_heroes/state/town_view_model.dart';
import 'package:herding_heroes/ui/hcaptcha_widget.dart';

class _FakeCloudSaveStore implements CloudSaveStore {
  final StreamController<CloudAccountInfo?> _authController =
      StreamController<CloudAccountInfo?>.broadcast();

  CloudAccountInfo? account;
  CloudSaveSummary? remoteSummary;
  SaveSnapshot? remoteSnapshot;
  bool shouldThrowNetwork = false;
  CloudAuthException? authErrorToThrow;
  bool deleteCalled = false;
  String? siteKey;
  String? lastSignUpCaptchaToken;
  String? lastSignInCaptchaToken;
  Exception? pushErrorToThrow;
  final List<int> pushedExpectedRevisions = <int>[];

  @override
  bool get isConfigured => true;

  @override
  String? get hcaptchaSiteKey => siteKey;

  @override
  CloudAccountInfo? get currentAccount => account;

  @override
  Stream<CloudAccountInfo?> get authStateChanges => _authController.stream;

  @override
  Future<CloudAccountInfo> signUpWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    lastSignUpCaptchaToken = captchaToken;
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    if (authErrorToThrow != null) {
      throw authErrorToThrow!;
    }
    final CloudAccountInfo info = CloudAccountInfo(
      userId: 'user-123',
      email: email.trim(),
    );
    account = info;
    _authController.add(info);
    return info;
  }

  @override
  Future<CloudAccountInfo> signInWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    lastSignInCaptchaToken = captchaToken;
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    if (authErrorToThrow != null) {
      throw authErrorToThrow!;
    }
    final CloudAccountInfo info = CloudAccountInfo(
      userId: 'user-123',
      email: email.trim(),
    );
    account = info;
    _authController.add(info);
    return info;
  }

  @override
  Future<void> signOut() async {
    account = null;
    _authController.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    deleteCalled = true;
    remoteSummary = null;
    remoteSnapshot = null;
    account = null;
    _authController.add(null);
  }

  @override
  Future<CloudSaveSummary?> fetchSummary() async {
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    return remoteSummary;
  }

  @override
  Future<SaveSnapshot?> downloadSave() async {
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    return remoteSnapshot;
  }

  @override
  Future<CloudPushResult> pushSave({
    required SaveSnapshot snapshot,
    required int expectedRevision,
  }) async {
    if (shouldThrowNetwork) {
      throw const SocketException('offline');
    }
    if (pushErrorToThrow != null) {
      throw pushErrorToThrow!;
    }
    pushedExpectedRevisions.add(expectedRevision);
    final int currentRev = remoteSummary?.saveRevision ?? 0;
    if (currentRev != expectedRevision) {
      return CloudPushResult.conflict(remote: remoteSummary!);
    }
    final int nextRev = currentRev + 1;
    final DateTime now = DateTime.utc(2026, 12, 21, 5, 0, nextRev);
    remoteSnapshot = snapshot;
    remoteSummary = CloudSaveSummary(
      schemaVersion: snapshot.schemaVersion,
      saveRevision: nextRev,
      frontierRank: snapshot.accountMeta.frontierRank,
      charterStarRank: snapshot.town.charterStarRank,
      crownSeals: snapshot.accountMeta.crownSeals,
      playtimeSeconds: snapshot.town.elapsedSeconds,
      deviceId: snapshot.deviceId,
      updatedAtUtc: now,
    );
    return CloudPushResult.ok(saveRevision: nextRev, updatedAtUtc: now);
  }

  Future<void> dispose() => _authController.close();
}

void main() {
  late Directory tempDir;
  late FileSaveStore localStore;
  late _FakeCloudSaveStore cloudStore;
  late SimulationEngine engine;
  late TownViewModel viewModel;
  late LocalSaveController localController;
  late SyncCoordinator coordinator;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hh_sync_test_');
    localStore = FileSaveStore(directoryProvider: () async => tempDir);
    cloudStore = _FakeCloudSaveStore();
    engine = SimulationEngine.createDefaultV04();
    viewModel = TownViewModel(engine);
    localController = LocalSaveController(
      engine: engine,
      viewModel: viewModel,
      store: localStore,
      deviceId: 'device-a',
      periodicInterval: const Duration(hours: 1),
    )..start();
    coordinator = SyncCoordinator(
      engine: engine,
      viewModel: viewModel,
      localStore: localStore,
      localSaveController: localController,
      cloudStore: cloudStore,
      deviceId: 'device-a',
      milestoneDebounce: const Duration(seconds: 60),
      periodicSyncInterval: const Duration(hours: 1),
    )..start();
  });

  tearDown(() async {
    coordinator.dispose();
    localController.dispose();
    await cloudStore.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Email + password sign-up pushes initial save (rev 0 -> 1) and incremental update (rev 1 -> 2)', () async {
    expect(coordinator.status, CloudSyncStatus.signedOut);

    final bool created = await coordinator.signUpWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );
    expect(created, isTrue);
    expect(coordinator.isSignedIn, isTrue);
    expect(coordinator.status, CloudSyncStatus.synced);
    expect(cloudStore.pushedExpectedRevisions, <int>[0]);
    expect(cloudStore.remoteSummary?.saveRevision, 1);
    expect(await localStore.loadLastSyncedRevision(), 1);

    // Mutate state and sync incrementally.
    engine.treasuryGold = 9999;
    engine.elapsedSeconds = 120.0;
    await coordinator.syncNow();
    expect(cloudStore.pushedExpectedRevisions, <int>[0, 1]);
    expect(cloudStore.remoteSummary?.saveRevision, 2);
    expect(await localStore.loadLastSyncedRevision(), 2);
    expect(cloudStore.remoteSnapshot?.town.treasuryGold, 9999);
  });

  test('CloudAuthException surfaces user-friendly message without signing in', () async {
    cloudStore.authErrorToThrow =
        const CloudAuthException('Invalid login credentials.');
    final bool ok = await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'wrong-password',
    );
    expect(ok, isFalse);
    expect(coordinator.isSignedIn, isFalse);
    expect(coordinator.statusMessage, 'Invalid login credentials.');
  });

  test('Fresh device fast-forward pulls newer cloud save and bumps worldGeneration', () async {
    final SimulationEngine otherEngine = SimulationEngine.createDefaultV04();
    otherEngine.treasuryGold = 42000;
    otherEngine.charterStarRank = 3;
    otherEngine.activeTownGridSize = otherEngine.currentCharter.gridSize;
    otherEngine.accountMeta.crownSeals = 180;
    final SaveSnapshot cloudSnap = otherEngine.exportSnapshot(
      saveRevision: 5,
      savedAtUtc: DateTime.utc(2026, 12, 21, 4, 0, 0),
      deviceId: 'device-b',
      preferences: const SavePreferencesSnapshot(
        isBgmMuted: true,
        isSfxMuted: true,
      ),
    );
    cloudStore.remoteSnapshot = cloudSnap;
    cloudStore.remoteSummary = CloudSaveSummary(
      schemaVersion: 1,
      saveRevision: 5,
      frontierRank: 1,
      charterStarRank: 3,
      crownSeals: 180,
      playtimeSeconds: 0.0,
      deviceId: 'device-b',
      updatedAtUtc: DateTime.utc(2026, 12, 21, 4, 0, 0),
    );

    final int prevWorldGen = engine.worldGeneration;
    await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );

    expect(coordinator.status, CloudSyncStatus.synced);
    expect(coordinator.activeConflict, isNull);
    expect(engine.treasuryGold, 42000);
    expect(engine.charterStarRank, 3);
    expect(engine.crownSeals, 180);
    expect(engine.worldGeneration, greaterThan(prevWorldGen));
    expect(viewModel.isBgmMuted, isTrue);
    expect(viewModel.isSfxMuted, isTrue);
    expect(await localStore.loadLastSyncedRevision(), 5);
  });

  test('Diverged conflict never silently overwrites and supports both resolutions', () async {
    // Establish baseline synced at rev 1.
    await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );
    expect(await localStore.loadLastSyncedRevision(), 1);

    // Local device advances offline.
    engine.treasuryGold = 5555;
    engine.elapsedSeconds = 45.0;

    // Another device advances cloud to rev 2.
    final SimulationEngine remoteEngine = SimulationEngine.createDefaultV04();
    remoteEngine.treasuryGold = 8888;
    cloudStore.remoteSnapshot = remoteEngine.exportSnapshot(
      saveRevision: 2,
      savedAtUtc: DateTime.utc(2026, 12, 21, 4, 30, 0),
      deviceId: 'device-b',
    );
    cloudStore.remoteSummary = CloudSaveSummary(
      schemaVersion: 1,
      saveRevision: 2,
      frontierRank: 1,
      charterStarRank: 1,
      crownSeals: 0,
      playtimeSeconds: 300.0,
      deviceId: 'device-b',
      updatedAtUtc: DateTime.utc(2026, 12, 21, 4, 30, 0),
    );

    await coordinator.syncNow();
    expect(coordinator.status, CloudSyncStatus.conflict);
    expect(coordinator.activeConflict, isNotNull);
    // Neither side overwritten silently.
    expect(engine.treasuryGold, 5555);
    expect(cloudStore.remoteSnapshot!.town.treasuryGold, 8888);

    // Resolve by keeping local save (force push over rev 2 -> rev 3).
    await coordinator.resolveConflictKeepLocal();
    expect(coordinator.activeConflict, isNull);
    expect(coordinator.status, CloudSyncStatus.synced);
    expect(cloudStore.remoteSummary!.saveRevision, 3);
    expect(cloudStore.remoteSnapshot!.town.treasuryGold, 5555);

    // Trigger a second conflict and resolve by loading cloud save.
    engine.treasuryGold = 1111;
    engine.elapsedSeconds = 90.0;
    final SimulationEngine newerRemote = SimulationEngine.createDefaultV04();
    newerRemote.treasuryGold = 77777;
    cloudStore.remoteSnapshot = newerRemote.exportSnapshot(
      saveRevision: 4,
      savedAtUtc: DateTime.utc(2026, 12, 21, 5, 0, 0),
      deviceId: 'device-b',
    );
    cloudStore.remoteSummary = CloudSaveSummary(
      schemaVersion: 1,
      saveRevision: 4,
      frontierRank: 1,
      charterStarRank: 1,
      crownSeals: 0,
      playtimeSeconds: 600.0,
      deviceId: 'device-b',
      updatedAtUtc: DateTime.utc(2026, 12, 21, 5, 0, 0),
    );

    await coordinator.syncNow();
    expect(coordinator.status, CloudSyncStatus.conflict);
    await coordinator.resolveConflictUseCloud();
    expect(coordinator.activeConflict, isNull);
    expect(coordinator.status, CloudSyncStatus.synced);
    expect(engine.treasuryGold, 77777);
    expect(await localStore.loadLastSyncedRevision(), 4);
  });

  test('Offline push sets pendingCloudSync locally and retries cleanly when back online', () async {
    await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );

    engine.treasuryGold = 3333;
    engine.elapsedSeconds = 60.0;
    cloudStore.shouldThrowNetwork = true;
    await coordinator.onAppBackgrounded();

    expect(coordinator.status, CloudSyncStatus.offlinePending);
    final SaveLoadResult localPending = await localStore.load();
    expect(localPending.snapshot!.pendingCloudSync, isTrue);

    cloudStore.shouldThrowNetwork = false;
    await coordinator.syncNow();
    expect(coordinator.status, CloudSyncStatus.synced);
    expect(cloudStore.remoteSummary!.saveRevision, 2);
    expect(cloudStore.remoteSnapshot!.town.treasuryGold, 3333);
    final SaveLoadResult localSynced = await localStore.load();
    expect(localSynced.snapshot!.pendingCloudSync, isFalse);
  });

  test('deleteCloudAccount removes cloud account, resets sync cursor, and keeps local save', () async {
    await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );
    engine.treasuryGold = 6543;
    await localController.saveNow();

    final bool deleted = await coordinator.deleteCloudAccount();
    expect(deleted, isTrue);
    expect(cloudStore.deleteCalled, isTrue);
    expect(coordinator.isSignedIn, isFalse);
    expect(coordinator.status, CloudSyncStatus.signedOut);
    expect(await localStore.loadLastSyncedRevision(), 0);

    final SaveLoadResult localAfterDelete = await localStore.load();
    expect(localAfterDelete.snapshot!.town.treasuryGold, 6543);
  });

  test('Forwards captchaToken on sign-up and sign-in and exposes requiresCaptcha', () async {
    expect(coordinator.requiresCaptcha, isFalse);
    cloudStore.siteKey = '10000000-ffff-ffff-ffff-000000000001';
    expect(coordinator.requiresCaptcha, isTrue);
    expect(coordinator.hcaptchaSiteKey, '10000000-ffff-ffff-ffff-000000000001');

    final bool signedUp = await coordinator.signUpWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
      captchaToken: 'tok_signup_123',
    );
    expect(signedUp, isTrue);
    expect(cloudStore.lastSignUpCaptchaToken, 'tok_signup_123');

    await coordinator.signOut();
    final bool signedIn = await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
      captchaToken: 'tok_signin_456',
    );
    expect(signedIn, isTrue);
    expect(cloudStore.lastSignInCaptchaToken, 'tok_signin_456');
  });

  test('Rate-limit error from server maps cleanly to cooldown state on conflict push', () async {
    await coordinator.signInWithEmailPassword(
      email: 'mayor@example.com',
      password: 'password123',
    );

    final SimulationEngine localEngine = SimulationEngine.createDefaultV04();
    cloudStore.remoteSummary = CloudSaveSummary(
      schemaVersion: 1,
      saveRevision: 2,
      frontierRank: 1,
      charterStarRank: 1,
      crownSeals: 0,
      playtimeSeconds: 10.0,
      deviceId: 'device-b',
      updatedAtUtc: DateTime.utc(2026, 12, 21, 5, 0, 0),
    );
    engine.treasuryGold = 5000;
    engine.elapsedSeconds = 60.0;
    await coordinator.syncNow();
    expect(coordinator.status, CloudSyncStatus.conflict);

    cloudStore.pushErrorToThrow = const FormatException(
      'Cloud save rate limit exceeded; please wait a few seconds before saving again.',
    );
    await coordinator.resolveConflictKeepLocal();
    expect(coordinator.status, CloudSyncStatus.offlinePending);
    expect(
      coordinator.statusMessage,
      'Saved locally — cloud sync is cooling down and will retry shortly.',
    );
    expect(localEngine.treasuryGold, greaterThanOrEqualTo(0));
  });

  test('SupabaseConfig.hasHcaptchaSiteKey and HCaptchaTokenValidator edge cases', () {
    const SupabaseConfig withoutCaptcha = SupabaseConfig(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test',
    );
    expect(withoutCaptcha.isConfigured, isTrue);
    expect(withoutCaptcha.hasHcaptchaSiteKey, isFalse);

    const SupabaseConfig withCaptcha = SupabaseConfig(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test',
      hcaptchaSiteKey: '10000000-ffff-ffff-ffff-000000000001',
    );
    expect(withCaptcha.hasHcaptchaSiteKey, isTrue);

    expect(
      HCaptchaTokenValidator.isValidSiteKey('10000000-ffff-ffff-ffff-000000000001'),
      isTrue,
    );
    expect(HCaptchaTokenValidator.isValidSiteKey('short'), isFalse);
    expect(HCaptchaTokenValidator.isValidSiteKey('bad"key<script>'), isFalse);

    expect(HCaptchaTokenValidator.isValidToken('P1_eyJhbGciOi.abc-123'), isTrue);
    expect(HCaptchaTokenValidator.isValidToken(''), isFalse);
    expect(HCaptchaTokenValidator.isValidToken('bad token!'), isFalse);
    expect(
      HCaptchaTokenValidator.isValidToken(
        'a' * (HCaptchaTokenValidator.maxTokenLength + 1),
      ),
      isFalse,
    );
  });
}
