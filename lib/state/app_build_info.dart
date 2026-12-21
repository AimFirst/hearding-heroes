/// Validated application version and build number metadata injected at compile
/// time via `--dart-define=APP_VERSION=...` and `--dart-define=APP_BUILD_NUMBER=...`.
///
/// Falls back cleanly to [defaultVersion] and [defaultBuildNumber] for local
/// runs where CI metadata is not supplied.
class AppBuildInfo {
  /// Creates a build metadata snapshot.
  const AppBuildInfo({
    required this.version,
    required this.buildNumber,
  });

  /// Default semantic version fallback when `APP_VERSION` is unset or invalid.
  static const String defaultVersion = '0.1.0';

  /// Default build label fallback when `APP_BUILD_NUMBER` is unset or invalid.
  static const String defaultBuildNumber = 'dev';

  /// Maximum safe numeric build number matching Android/Google Play limits.
  static const int maxNumericBuildNumber = 2100000000;

  static final RegExp _versionPattern =
      RegExp(r'^[0-9]+(?:\.[0-9]+){1,2}(?:-[0-9A-Za-z.-]+)?$');
  static final RegExp _digitsOnlyPattern = RegExp(r'^[0-9]+$');
  static final RegExp _buildLabelPattern =
      RegExp(r'^[0-9A-Za-z][0-9A-Za-z._-]*$');

  /// Cached compile-time build metadata instance for zero per-frame allocations.
  static final AppBuildInfo current = AppBuildInfo.fromEnvironment();

  /// Reads version and build metadata from `--dart-define` environment values.
  factory AppBuildInfo.fromEnvironment() {
    return AppBuildInfo.parse(
      rawVersion: const String.fromEnvironment('APP_VERSION'),
      rawBuildNumber: const String.fromEnvironment('APP_BUILD_NUMBER'),
    );
  }

  /// Parses and sanitizes [rawVersion] and [rawBuildNumber] with safe fallbacks.
  factory AppBuildInfo.parse({
    required String rawVersion,
    required String rawBuildNumber,
  }) {
    String cleanedVersion = rawVersion.trim();
    if (cleanedVersion.startsWith('v') || cleanedVersion.startsWith('V')) {
      cleanedVersion = cleanedVersion.substring(1);
    }

    String cleanedBuild = rawBuildNumber.trim();
    if (cleanedBuild.isEmpty) {
      final int plusIndex = cleanedVersion.indexOf('+');
      if (plusIndex >= 0) {
        cleanedBuild = cleanedVersion.substring(plusIndex + 1).trim();
        cleanedVersion = cleanedVersion.substring(0, plusIndex).trim();
      }
    }

    final String version = cleanedVersion.length <= 32 &&
            _versionPattern.hasMatch(cleanedVersion)
        ? cleanedVersion
        : defaultVersion;

    final String buildNumber = _sanitizeBuildNumber(cleanedBuild);

    return AppBuildInfo(
      version: version,
      buildNumber: buildNumber,
    );
  }

  static String _sanitizeBuildNumber(String raw) {
    if (raw.isEmpty || raw.length > 16) {
      return defaultBuildNumber;
    }
    if (_digitsOnlyPattern.hasMatch(raw)) {
      final int? parsed = int.tryParse(raw);
      if (parsed == null || parsed < 1 || parsed > maxNumericBuildNumber) {
        return defaultBuildNumber;
      }
      return parsed.toString();
    }
    if (_buildLabelPattern.hasMatch(raw)) {
      return raw;
    }
    return defaultBuildNumber;
  }

  /// Semantic version string without leading `v` (for example `0.5.0`).
  final String version;

  /// Build number or fallback label (for example `142` or `dev`).
  final String buildNumber;

  /// Compact HUD ribbon badge (for example `v0.5.0+142`).
  String get shortBadge => 'v$version+$buildNumber';

  /// Full Settings popover label (for example `Version 0.5.0 (Build 142)`).
  String get fullLabel => 'Version $version (Build $buildNumber)';

  /// Whether [buildNumber] is a positive numeric CI/store build number.
  bool get isNumericBuild => int.tryParse(buildNumber) != null;
}
