import 'dart:io';

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Returns a platform-native [http.Client] so OS-level Network.framework /
/// BoringSSL negotiates hybrid post-quantum TLS (`X25519MLKEM768`) where
/// supported (iOS/macOS via `cupertino_http`, Android via `cronet_http`).
///
/// Returns `null` on desktop platforms without native HTTP backends or in
/// headless unit tests, letting Supabase fall back to the default client.
http.Client? createPlatformHttpClient() {
  if (kIsWeb) {
    return null;
  }
  try {
    if (Platform.isIOS || Platform.isMacOS) {
      return CupertinoClient.defaultSessionConfiguration();
    }
    if (Platform.isAndroid) {
      return CronetClient.defaultCronetEngine();
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Platform HTTP client unavailable, using default: $error');
    }
  }
  return null;
}
