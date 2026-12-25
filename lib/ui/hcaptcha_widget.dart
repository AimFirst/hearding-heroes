import 'package:flutter/widgets.dart';

import 'hcaptcha_widget_stub.dart'
    if (dart.library.js_interop) 'hcaptcha_widget_web.dart'
    if (dart.library.io) 'hcaptcha_widget_io.dart' as platform;

/// Validation helpers for public hCaptcha sitekeys and single-use tokens.
class HCaptchaTokenValidator {
  HCaptchaTokenValidator._();

  static final RegExp _siteKeyPattern = RegExp(r'^[A-Za-z0-9_-]{8,128}$');
  static final RegExp _tokenPattern = RegExp(r'^[A-Za-z0-9._-]+$');

  /// Maximum accepted hCaptcha response token length.
  static const int maxTokenLength = 8192;

  /// Returns whether [value] looks like a safe public hCaptcha sitekey.
  static bool isValidSiteKey(String value) {
    return _siteKeyPattern.hasMatch(value.trim());
  }

  /// Returns whether [value] is a syntactically valid hCaptcha response token.
  static bool isValidToken(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > maxTokenLength) {
      return false;
    }
    return _tokenPattern.hasMatch(trimmed);
  }
}

/// Imperative controller allowing parent modals to reset an [HCaptchaWidget].
class HCaptchaController {
  VoidCallback? _resetListener;

  /// Attaches an internal reset callback from the active platform widget.
  void attachResetListener(VoidCallback listener) {
    _resetListener = listener;
  }

  /// Detaches the listener if it matches [listener].
  void detachResetListener(VoidCallback listener) {
    if (_resetListener == listener) {
      _resetListener = null;
    }
  }

  /// Clears any completed verification state and resets the widget challenge.
  void reset() {
    _resetListener?.call();
  }
}

/// Builder signature allowing widget tests to inject a deterministic stub.
typedef HCaptchaWidgetBuilder = Widget Function({
  required String siteKey,
  required HCaptchaController controller,
  required ValueChanged<String?> onTokenChanged,
  ValueChanged<String>? onError,
});

/// Cross-platform hCaptcha verification widget supporting Web (explicit JS API)
/// and Android/iOS/macOS (`webview_flutter`).
class HCaptchaWidget extends StatelessWidget {
  /// Creates an hCaptcha verification widget for the given public [siteKey].
  const HCaptchaWidget({
    required this.siteKey,
    required this.onTokenChanged,
    this.controller,
    this.onError,
    super.key,
  });

  /// Public hCaptcha sitekey (never pass the hCaptcha secret to clients).
  final String siteKey;

  /// Invoked with a validated token on success, or `null` when expired/reset.
  final ValueChanged<String?> onTokenChanged;

  /// Optional controller used to reset the single-use challenge after submit.
  final HCaptchaController? controller;

  /// Optional callback invoked when the challenge cannot load or errors out.
  final ValueChanged<String>? onError;

  @override
  Widget build(BuildContext context) {
    return platform.buildPlatformHCaptcha(
      siteKey: siteKey,
      controller: controller,
      onTokenChanged: onTokenChanged,
      onError: onError,
    );
  }
}
