import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'hcaptcha_widget.dart';
import 'ui_theme.dart';

const String _hcaptchaScriptId = 'hh-hcaptcha-api-script';
const String _hcaptchaScriptUrl =
    'https://js.hcaptcha.com/1/api.js?render=explicit';

@JS('hcaptcha')
external _HCaptchaApi get _hcaptchaApi;

extension type _HCaptchaApi._(JSObject _) implements JSObject {
  external JSString render(
    web.HTMLElement container,
    _HCaptchaRenderOptions options,
  );
  external void reset(JSString widgetId);
  external void remove(JSString widgetId);
}

extension type _HCaptchaRenderOptions._(JSObject _) implements JSObject {
  external factory _HCaptchaRenderOptions({
    required JSString sitekey,
    required JSString theme,
    required JSString size,
    required JSFunction callback,
    @JS('expired-callback') required JSFunction expiredCallback,
    @JS('error-callback') required JSFunction errorCallback,
  });
}

/// Builds the Flutter Web hCaptcha widget rendered explicitly via `HtmlElementView`.
Widget buildPlatformHCaptcha({
  required String siteKey,
  required ValueChanged<String?> onTokenChanged,
  HCaptchaController? controller,
  ValueChanged<String>? onError,
}) {
  return _WebHCaptchaView(
    siteKey: siteKey,
    controller: controller,
    onTokenChanged: onTokenChanged,
    onError: onError,
  );
}

class _WebHCaptchaView extends StatefulWidget {
  const _WebHCaptchaView({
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
  State<_WebHCaptchaView> createState() => _WebHCaptchaViewState();
}

class _WebHCaptchaViewState extends State<_WebHCaptchaView> {
  web.HTMLDivElement? _container;
  JSString? _widgetId;
  Timer? _pollTimer;
  int _pollAttempts = 0;
  bool _invalidSiteKey = false;
  bool _disposed = false;

  late final JSFunction _onSuccessJs;
  late final JSFunction _onExpiredJs;
  late final JSFunction _onErrorJs;

  @override
  void initState() {
    super.initState();
    _invalidSiteKey = !HCaptchaTokenValidator.isValidSiteKey(widget.siteKey);
    widget.controller?.attachResetListener(_handleReset);

    _onSuccessJs = ((JSString token) {
      if (_disposed) {
        return;
      }
      final String raw = token.toDart;
      if (HCaptchaTokenValidator.isValidToken(raw)) {
        widget.onTokenChanged(raw);
      } else {
        widget.onTokenChanged(null);
        widget.onError?.call('Received an invalid verification token.');
      }
    }).toJS;

    _onExpiredJs = (() {
      if (_disposed) {
        return;
      }
      widget.onTokenChanged(null);
    }).toJS;

    _onErrorJs = ((JSAny? _) {
      if (_disposed) {
        return;
      }
      widget.onTokenChanged(null);
      widget.onError?.call(
        'hCaptcha failed to verify. Check your connection and try again.',
      );
    }).toJS;

    if (!_invalidSiteKey) {
      _ensureScriptLoaded();
    }
  }

  @override
  void didUpdateWidget(covariant _WebHCaptchaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detachResetListener(_handleReset);
      widget.controller?.attachResetListener(_handleReset);
    }
  }

  void _ensureScriptLoaded() {
    final web.Element? existing =
        web.document.getElementById(_hcaptchaScriptId);
    if (existing != null) {
      return;
    }
    final web.HTMLScriptElement script = web.HTMLScriptElement()
      ..id = _hcaptchaScriptId
      ..src = _hcaptchaScriptUrl
      ..async = true
      ..defer = true;
    web.document.head?.appendChild(script);
  }

  void _onElementCreated(Object element) {
    if (_disposed || _invalidSiteKey) {
      return;
    }
    final web.HTMLDivElement div = element as web.HTMLDivElement;
    div.style.display = 'flex';
    div.style.justifyContent = 'center';
    div.style.alignItems = 'center';
    div.style.width = '100%';
    div.style.height = '100%';
    _container = div;
    _startRenderPoll();
  }

  void _startRenderPoll() {
    _pollTimer?.cancel();
    _pollAttempts = 0;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 100), (Timer t) {
      if (_disposed || _widgetId != null) {
        t.cancel();
        return;
      }
      _pollAttempts += 1;
      final web.HTMLDivElement? div = _container;
      final bool apiReady = globalContext.hasProperty('hcaptcha'.toJS).toDart;
      if (div != null && div.isConnected && apiReady) {
        t.cancel();
        _renderInto(div);
        return;
      }
      if (_pollAttempts >= 100) {
        t.cancel();
        widget.onError?.call(
          'Unable to load hCaptcha. Please disable blockers or try again.',
        );
      }
    });
  }

  void _renderInto(web.HTMLDivElement div) {
    try {
      final _HCaptchaRenderOptions options = _HCaptchaRenderOptions(
        sitekey: widget.siteKey.trim().toJS,
        theme: 'dark'.toJS,
        size: 'normal'.toJS,
        callback: _onSuccessJs,
        expiredCallback: _onExpiredJs,
        errorCallback: _onErrorJs,
      );
      _widgetId = _hcaptchaApi.render(div, options);
    } catch (_) {
      widget.onError?.call(
        'Failed to initialize hCaptcha widget. Check allowed sitekey domains.',
      );
    }
  }

  void _handleReset() {
    if (_disposed) {
      return;
    }
    widget.onTokenChanged(null);
    final JSString? id = _widgetId;
    if (id != null && globalContext.hasProperty('hcaptcha'.toJS).toDart) {
      try {
        _hcaptchaApi.reset(id);
      } catch (_) {
        // Safe to ignore if the DOM node was already detached.
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    widget.controller?.detachResetListener(_handleReset);
    final JSString? id = _widgetId;
    _widgetId = null;
    if (id != null && globalContext.hasProperty('hcaptcha'.toJS).toDart) {
      try {
        _hcaptchaApi.remove(id);
      } catch (_) {
        // Safe to ignore during teardown.
      }
    }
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
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 304,
          height: 78,
          child: HtmlElementView.fromTagName(
            tagName: 'div',
            onElementCreated: _onElementCreated,
          ),
        ),
      ),
    );
  }
}
