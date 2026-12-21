import '../domain/domain.dart';

/// Read-only identity metadata for the currently signed-in cloud account.
class CloudAccountInfo {
  /// Creates an account info summary.
  const CloudAccountInfo({
    required this.userId,
    required this.email,
  });

  /// Stable Supabase Auth user UUID.
  final String userId;

  /// Verified email address for display purposes.
  final String email;
}

/// Lightweight remote save summary columns stored alongside `payload` in Postgres.
class CloudSaveSummary {
  /// Creates a cloud save summary.
  const CloudSaveSummary({
    required this.schemaVersion,
    required this.saveRevision,
    required this.frontierRank,
    required this.charterStarRank,
    required this.crownSeals,
    required this.playtimeSeconds,
    required this.deviceId,
    required this.updatedAtUtc,
  });

  final int schemaVersion;
  final int saveRevision;
  final int frontierRank;
  final int charterStarRank;
  final int crownSeals;
  final double playtimeSeconds;
  final String deviceId;
  final DateTime updatedAtUtc;
}

/// Outcome status returned by [CloudSaveStore.pushSave].
enum CloudPushStatus {
  ok,
  conflict,
}

/// Result of an optimistic compare-and-swap cloud save push.
class CloudPushResult {
  /// Creates a push result.
  const CloudPushResult._({
    required this.status,
    this.saveRevision,
    this.updatedAtUtc,
    this.remoteConflictSummary,
  });

  /// Successful push advancing the cloud `save_revision`.
  const CloudPushResult.ok({
    required int saveRevision,
    required DateTime updatedAtUtc,
  }) : this._(
          status: CloudPushStatus.ok,
          saveRevision: saveRevision,
          updatedAtUtc: updatedAtUtc,
        );

  /// Rejected push because another device updated the cloud row first.
  const CloudPushResult.conflict({
    required CloudSaveSummary remote,
  }) : this._(
          status: CloudPushStatus.conflict,
          remoteConflictSummary: remote,
        );

  final CloudPushStatus status;
  final int? saveRevision;
  final DateTime? updatedAtUtc;
  final CloudSaveSummary? remoteConflictSummary;

  /// Whether the push succeeded without conflict.
  bool get isOk => status == CloudPushStatus.ok;
}

/// Side-by-side comparison payload shown when local and cloud saves diverge.
class CloudConflictState {
  /// Creates a cloud conflict state snapshot.
  const CloudConflictState({
    required this.localSnapshot,
    required this.remoteSummary,
  });

  final SaveSnapshot localSnapshot;
  final CloudSaveSummary remoteSummary;
}

/// High-level state of optional cloud synchronization.
enum CloudSyncStatus {
  disabled,
  signedOut,
  idle,
  syncing,
  synced,
  conflict,
  offlinePending,
  error,
}

/// Abstract cloud auth and save-sync contract decoupling orchestration from Supabase.
abstract interface class CloudSaveStore {
  /// Whether cloud credentials are configured for this build.
  bool get isConfigured;

  /// Currently signed-in account, or `null` when playing as a guest.
  CloudAccountInfo? get currentAccount;

  /// Broadcast stream emitting account changes on sign-in, refresh, or sign-out.
  Stream<CloudAccountInfo?> get authStateChanges;

  /// Sends a passwordless Email OTP code to [email].
  Future<void> sendEmailOtp(String email);

  /// Verifies the 6-digit email OTP [token] for [email] and opens a session.
  Future<CloudAccountInfo> verifyEmailOtp({
    required String email,
    required String token,
  });

  /// Signs out of the cloud account on this device without deleting local data.
  Future<void> signOut();

  /// Deletes the remote cloud account and cascades removal of cloud saves.
  Future<void> deleteAccount();

  /// Fetches remote save summary metadata, or `null` if no cloud save exists.
  Future<CloudSaveSummary?> fetchSummary();

  /// Downloads and validates the full remote [SaveSnapshot], or `null` if missing/corrupt.
  Future<SaveSnapshot?> downloadSave();

  /// Atomically pushes [snapshot] using optimistic compare-and-swap on [expectedRevision].
  Future<CloudPushResult> pushSave({
    required SaveSnapshot snapshot,
    required int expectedRevision,
  });
}

/// Safe guest-only implementation used when Supabase build defines are absent.
class NoopCloudSaveStore implements CloudSaveStore {
  /// Creates a disabled cloud save store that performs zero network calls.
  const NoopCloudSaveStore();

  @override
  bool get isConfigured => false;

  @override
  CloudAccountInfo? get currentAccount => null;

  @override
  Stream<CloudAccountInfo?> get authStateChanges =>
      const Stream<CloudAccountInfo?>.empty();

  @override
  Future<void> sendEmailOtp(String email) {
    throw UnsupportedError('Cloud sync is not configured in this build.');
  }

  @override
  Future<CloudAccountInfo> verifyEmailOtp({
    required String email,
    required String token,
  }) {
    throw UnsupportedError('Cloud sync is not configured in this build.');
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<CloudSaveSummary?> fetchSummary() async => null;

  @override
  Future<SaveSnapshot?> downloadSave() async => null;

  @override
  Future<CloudPushResult> pushSave({
    required SaveSnapshot snapshot,
    required int expectedRevision,
  }) {
    throw UnsupportedError('Cloud sync is not configured in this build.');
  }
}
