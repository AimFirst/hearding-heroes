import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'hcaptcha_widget.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Builds the mobile/macOS hCaptcha widget backed by a lazy `webview_flutter` overlay.
Widget buildPlatformHCaptcha({
  required String siteKey,
  required ValueChanged<String?> onTokenChanged,
  HCaptchaController? controller,
  ValueChanged<String>? onError,
}) {
  return _IoHCaptchaView(
    siteKey: siteKey,
    controller: controller,
    onTokenChanged: onTokenChanged,
    onError: onError,
  );
}

class _IoHCaptchaView extends StatefulWidget {
  const _IoHCaptchaView({
    required this.siteKey,
    required this.onTokenChanged,
    this.controller,
    this.onError,
  });

  final String siteKey;
  final HCaptchaController? controller;
  final ValueChanged<String?> onTokenChanged;
  final ValueChanged<String>? onError;

  @override
  State<_IoHCaptchaView> createState() => _IoHCaptchaViewState();
}

class _IoHCaptchaViewState extends State<_IoHCaptchaView> {
  static const String _baseUrl = 'https://aimfirst.github.io/';
  static const String _bridgeChannelName = 'HCaptchaBridge';

  bool _verified = false;
  bool _invalidSiteKey = false;
  OverlayEntry? _challengeOverlay;

  bool get _supportsWebView {
    final bool supportedOs =
        Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
    return supportedOs && WebViewPlatform.instance != null;
  }

  @override
  void initState() {
    super.initState();
    _invalidSiteKey = !HCaptchaTokenValidator.isValidSiteKey(widget.siteKey);
    widget.controller?.attachResetListener(_handleReset);
  }

  @override
  void didUpdateWidget(covariant _IoHCaptchaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detachResetListener(_handleReset);
      widget.controller?.attachResetListener(_handleReset);
    }
  }

  void _handleReset() {
    _closeOverlay();
    if (!mounted) {
      return;
    }
    setState(() => _verified = false);
  }

  void _openChallenge() {
    if (_invalidSiteKey || !_supportsWebView || _challengeOverlay != null) {
      return;
    }
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      widget.onError?.call('Unable to open verification challenge overlay.');
      return;
    }
    final WebViewController webController = _createWebController();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext context) {
        return _ChallengeOverlay(
          webController: webController,
          onClose: _closeOverlay,
        );
      },
    );
    _challengeOverlay = entry;
    overlay.insert(entry);
  }

  WebViewController _createWebController() {
    final String safeSiteKey = widget.siteKey.trim();
    final WebViewController controller = WebViewController();
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF1A1512))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) {
            return _isAllowedNavigationUrl(request.url)
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? false) {
              _closeOverlay();
              widget.onTokenChanged(null);
              widget.onError?.call(
                'Unable to load hCaptcha. Check your connection and try again.',
              );
            }
          },
        ),
      )
      ..addJavaScriptChannel(
        _bridgeChannelName,
        onMessageReceived: _handleBridgeMessage,
      )
      ..loadHtmlString(_buildChallengeHtml(safeSiteKey), baseUrl: _baseUrl);
    return controller;
  }

  bool _isAllowedNavigationUrl(String rawUrl) {
    if (rawUrl == 'about:blank') {
      return true;
    }
    final Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.scheme != 'https') {
      return false;
    }
    final String host = uri.host.toLowerCase();
    return host == 'aimfirst.github.io' ||
        host == 'hcaptcha.com' ||
        host.endsWith('.hcaptcha.com');
  }

  void _handleBridgeMessage(JavaScriptMessage message) {
    try {
      final Object? decoded = jsonDecode(message.message);
      if (decoded is! Map<Object?, Object?>) {
        return;
      }
      final Object? type = decoded['type'];
      if (type == 'token') {
        final Object? rawToken = decoded['token'];
        if (rawToken is String && HCaptchaTokenValidator.isValidToken(rawToken)) {
          _closeOverlay();
          if (mounted) {
            setState(() => _verified = true);
          }
          widget.onTokenChanged(rawToken);
        } else {
          widget.onTokenChanged(null);
          widget.onError?.call('Received an invalid verification token.');
        }
        return;
      }
      if (type == 'expired') {
        if (mounted) {
          setState(() => _verified = false);
        }
        widget.onTokenChanged(null);
        return;
      }
      if (type == 'error') {
        if (mounted) {
          setState(() => _verified = false);
        }
        widget.onTokenChanged(null);
        widget.onError?.call('hCaptcha verification failed. Please retry.');
      }
    } catch (_) {
      widget.onTokenChanged(null);
      widget.onError?.call('Invalid verification response.');
    }
  }

  String _buildChallengeHtml(String safeSiteKey) {
    final String escapedKey = const HtmlEscape(HtmlEscapeMode.attribute)
        .convert(safeSiteKey);
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <script src="https://js.hcaptcha.com/1/api.js" async defer></script>
  <style>
    html, body {
      margin: 0;
      padding: 12px;
      background-color: #1A1512;
      color: #F4E9D8;
      font-family: -apple-system, BlinkMacSystemFont, sans-serif;
      display: flex;
      justify-content: center;
      align-items: center;
      min-height: 92vh;
      box-sizing: border-box;
    }
  </style>
</head>
<body>
  <div class="h-captcha"
       data-sitekey="$escapedKey"
       data-theme="dark"
       data-callback="onHCaptchaSuccess"
       data-expired-callback="onHCaptchaExpired"
       data-error-callback="onHCaptchaError"></div>
  <script>
    function postEvent(payload) {
      if (window.$_bridgeChannelName && window.$_bridgeChannelName.postMessage) {
        window.$_bridgeChannelName.postMessage(JSON.stringify(payload));
      }
    }
    function onHCaptchaSuccess(token) {
      postEvent({ type: 'token', token: token });
    }
    function onHCaptchaExpired() {
      postEvent({ type: 'expired' });
    }
    function onHCaptchaError() {
      postEvent({ type: 'error' });
    }
  </script>
</body>
</html>
''';
  }

  void _closeOverlay() {
    final OverlayEntry? entry = _challengeOverlay;
    _challengeOverlay = null;
    entry?.remove();
  }

  @override
  void dispose() {
    _closeOverlay();
    widget.controller?.detachResetListener(_handleReset);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_invalidSiteKey) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.wellBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFFEF9A9A)),
        ),
        child: const Text(
          'Invalid hCaptcha sitekey configuration.',
          style: TextStyle(color: Color(0xFFEF9A9A), fontSize: 10),
        ),
      );
    }

    if (!_supportsWebView) {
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

    if (_verified) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.emeraldBg.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.emeraldText.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                '✓ Verification Complete',
                style: TextStyle(
                  color: AppColors.emeraldText,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  setState(() => _verified = false);
                  widget.onTokenChanged(null);
                  _openChallenge();
                },
                child: const Text(
                  'Redo',
                  style: TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return GameActionButton(
      label: 'Verify Human (hCaptcha)',
      compact: true,
      enabled: true,
      activeColor: AppColors.cardBg,
      activeTextColor: AppColors.goldHighlight,
      onTap: _openChallenge,
    );
  }
}

class _ChallengeOverlay extends StatelessWidget {
  const _ChallengeOverlay({
    required this.webController,
    required this.onClose,
  });

  final WebViewController webController;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double cardWidth = (screen.width - 28).clamp(260.0, 340.0);
    final double cardHeight = (screen.height - 64).clamp(360.0, 520.0);
    return ColoredBox(
      color: const Color(0xCC0A0806),
      child: Center(
        child: Container(
          width: cardWidth,
          height: cardHeight,
          decoration: BoxDecoration(
            color: AppColors.panelBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.brassBorder, width: 1.5),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
                child: Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Human Verification',
                        style: TextStyle(
                          color: AppColors.goldHighlight,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onClose,
                        child: Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF352A21),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Text(
                            '×',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(12),
                  ),
                  child: WebViewWidget(controller: webController),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
