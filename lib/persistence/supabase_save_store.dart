import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/domain.dart';
import 'cloud_save_repository.dart';

/// Supabase-backed implementation of [CloudSaveStore] using Email OTP auth,
/// owner-scoped `public.player_saves` RLS, and the `upsert_player_save` RPC.
class SupabaseSaveStore implements CloudSaveStore {
  /// Creates a Supabase cloud save adapter wrapping [client].
  SupabaseSaveStore(this._client);

  final SupabaseClient _client;

  static const String _tableName = 'player_saves';
  static const String _upsertRpcName = 'upsert_player_save';
  static const String _deleteFunctionName = 'delete-account';

  @override
  bool get isConfigured => true;

  @override
  CloudAccountInfo? get currentAccount => _toAccountInfo(_client.auth.currentUser);

  @override
  Stream<CloudAccountInfo?> get authStateChanges {
    return _client.auth.onAuthStateChange.map(
      (AuthState state) => _toAccountInfo(state.session?.user),
    );
  }

  CloudAccountInfo? _toAccountInfo(User? user) {
    if (user == null) {
      return null;
    }
    return CloudAccountInfo(
      userId: user.id,
      email: user.email ?? '',
    );
  }

  @override
  Future<void> sendEmailOtp(String email) async {
    final String normalized = email.trim();
    if (normalized.isEmpty || !normalized.contains('@')) {
      throw const FormatException('Please enter a valid email address.');
    }
    await _client.auth.signInWithOtp(
      email: normalized,
      shouldCreateUser: true,
    );
  }

  @override
  Future<CloudAccountInfo> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    final String normalizedEmail = email.trim();
    final String normalizedToken = token.trim();
    if (normalizedEmail.isEmpty || normalizedToken.length < 6) {
      throw const FormatException('Enter your email and the 6-digit code.');
    }
    final AuthResponse response = await _client.auth.verifyOTP(
      email: normalizedEmail,
      token: normalizedToken,
      type: OtpType.email,
    );
    final CloudAccountInfo? info = _toAccountInfo(response.user);
    if (info == null) {
      throw StateError('Verification succeeded without an active user session.');
    }
    return info;
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  Future<void> deleteAccount() async {
    final FunctionResponse response = await _client.functions.invoke(
      _deleteFunctionName,
      method: HttpMethod.post,
    );
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Account deletion failed (HTTP ${response.status}).');
    }
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Local sign-out after deleteAccount note: $error');
      }
    }
  }

  @override
  Future<CloudSaveSummary?> fetchSummary() async {
    final User? user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    final PostgrestMap? row = await _client
        .from(_tableName)
        .select(
          'schema_version, save_revision, frontier_rank, charter_star_rank, '
          'crown_seals, playtime_seconds, device_id, updated_at',
        )
        .eq('user_id', user.id)
        .maybeSingle();
    if (row == null) {
      return null;
    }
    return _parseSummary(row);
  }

  @override
  Future<SaveSnapshot?> downloadSave() async {
    final User? user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    final PostgrestMap? row = await _client
        .from(_tableName)
        .select('payload')
        .eq('user_id', user.id)
        .maybeSingle();
    if (row == null) {
      return null;
    }
    final Object? payload = row['payload'];
    if (payload is! Map<Object?, Object?>) {
      return null;
    }
    return SaveSnapshot.tryFromJsonMap(payload, verifyChecksum: true);
  }

  @override
  Future<CloudPushResult> pushSave({
    required SaveSnapshot snapshot,
    required int expectedRevision,
  }) async {
    final Map<String, Object?> payload = snapshot.toJson();
    final Object? raw = await _client.rpc<Object?>(
      _upsertRpcName,
      params: <String, Object?>{
        'p_expected_revision': expectedRevision,
        'p_schema_version': snapshot.schemaVersion,
        'p_frontier_rank': snapshot.accountMeta.frontierRank,
        'p_charter_star_rank': snapshot.town.charterStarRank,
        'p_crown_seals': snapshot.accountMeta.crownSeals,
        'p_playtime_seconds': snapshot.town.elapsedSeconds,
        'p_device_id': snapshot.deviceId,
        'p_payload': payload,
      },
    );
    if (raw is! Map<Object?, Object?>) {
      throw StateError('Unexpected upsert_player_save response format.');
    }
    final String status = _readString(raw['status']);
    if (status == 'ok') {
      final int rev = _readInt(raw['save_revision'], fallback: expectedRevision + 1);
      final DateTime updatedAt = _readDateTime(raw['updated_at']);
      return CloudPushResult.ok(
        saveRevision: rev,
        updatedAtUtc: updatedAt,
      );
    }
    final Object? remoteRaw = raw['remote'];
    if (status == 'conflict' && remoteRaw is Map<Object?, Object?>) {
      return CloudPushResult.conflict(remote: _parseSummary(remoteRaw));
    }
    throw StateError('Cloud save upsert failed with status: $status');
  }

  CloudSaveSummary _parseSummary(Map<Object?, Object?> row) {
    return CloudSaveSummary(
      schemaVersion: _readInt(row['schema_version'], fallback: 1),
      saveRevision: _readInt(row['save_revision'], fallback: 1),
      frontierRank: _readInt(row['frontier_rank'], fallback: 1),
      charterStarRank: _readInt(row['charter_star_rank'], fallback: 1),
      crownSeals: _readInt(row['crown_seals'], fallback: 0),
      playtimeSeconds: _readDouble(row['playtime_seconds'], fallback: 0.0),
      deviceId: _readString(row['device_id'], fallback: 'unknown'),
      updatedAtUtc: _readDateTime(row['updated_at']),
    );
  }
}

int _readInt(Object? raw, {required int fallback}) {
  if (raw is int) {
    return raw;
  }
  if (raw is num && raw.isFinite) {
    return raw.round();
  }
  return fallback;
}

double _readDouble(Object? raw, {required double fallback}) {
  if (raw is num && raw.isFinite) {
    return raw.toDouble();
  }
  return fallback;
}

String _readString(Object? raw, {String fallback = ''}) {
  return raw is String ? raw : fallback;
}

DateTime _readDateTime(Object? raw) {
  if (raw is String) {
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed.toUtc();
    }
  }
  return DateTime.now().toUtc();
}
