/// Build-time Supabase configuration injected via `--dart-define-from-file=dart_defines.json`.
///
/// Contains only non-secret client configuration (HTTPS project URL,
/// publishable key, and optional public hCaptcha sitekey). Never supply
/// `service_role`, secret keys, or the hCaptcha secret to the client.
class SupabaseConfig {
  /// Creates a validated Supabase configuration snapshot.
  const SupabaseConfig({
    required this.url,
    required this.publishableKey,
    this.hcaptchaSiteKey = '',
  });

  /// Reads non-secret configuration from `--dart-define` / `dart_defines.json`.
  factory SupabaseConfig.fromEnvironment() {
    return const SupabaseConfig(
      url: String.fromEnvironment('SUPABASE_URL'),
      publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      hcaptchaSiteKey: String.fromEnvironment('HCAPTCHA_SITE_KEY'),
    );
  }

  /// HTTPS Supabase project URL (e.g. `https://<ref>.supabase.co`).
  final String url;

  /// Client-safe Supabase publishable key (`sb_publishable_...`).
  final String publishableKey;

  /// Public hCaptcha sitekey for Auth bot protection. Never put the hCaptcha
  /// secret here — that belongs exclusively in the Supabase Dashboard.
  final String hcaptchaSiteKey;

  /// Whether a non-empty public hCaptcha sitekey is configured.
  bool get hasHcaptchaSiteKey => hcaptchaSiteKey.trim().isNotEmpty;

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
