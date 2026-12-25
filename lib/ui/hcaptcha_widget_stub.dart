import 'package:flutter/widgets.dart';

import 'hcaptcha_widget.dart';
import 'ui_theme.dart';

/// Fallback hCaptcha implementation for unsupported build targets.
Widget buildPlatformHCaptcha({
  required String siteKey,
  required ValueChanged<String?> onTokenChanged,
  HCaptchaController? controller,
  ValueChanged<String>? onError,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.wellBg,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppColors.brassBorder.withValues(alpha: 0.6)),
    ),
    child: const Text(
      'Human verification (hCaptcha) is available on Web, Android, iOS, and macOS.',
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 10,
        height: 1.35,
      ),
    ),
  );
}
