/// Build-time Supabase configuration injected via `--dart-define-from-file=dart_defines.json`.
///
/// Contains only non-secret client configuration (HTTPS project URL and
/// publishable key). Never supply `service_role` or secret keys to the client.
class SupabaseConfig {
  /// Creates a validated Supabase configuration snapshot.
  const SupabaseConfig({
    required this.url,
    required this.publishableKey,
  });

  /// Reads non-secret configuration from `--dart-define` / `dart_defines.json`.
  factory SupabaseConfig.fromEnvironment() {
    return const SupabaseConfig(
      url: String.fromEnvironment('SUPABASE_URL'),
      publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    );
  }

  /// HTTPS Supabase project URL (e.g. `https://<ref>.supabase.co`).
  final String url;

  /// Client-safe Supabase publishable key (`sb_publishable_...`).
  final String publishableKey;

  /// Whether both an HTTPS URL and a non-empty publishable key are configured.
  bool get isConfigured {
    final String trimmedUrl = url.trim();
    final String trimmedKey = publishableKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) {
      return false;
    }
    final Uri? parsed = Uri.tryParse(trimmedUrl);
    return parsed != null &&
        parsed.scheme == 'https' &&
        parsed.host.isNotEmpty;
  }
}
