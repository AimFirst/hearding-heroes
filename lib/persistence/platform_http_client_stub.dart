import 'package:http/http.dart' as http;

/// Returns `null` on platforms without native HTTP backends (such as Web,
/// where `package:http` delegates to browser `fetch` and OS/browser TLS).
http.Client? createPlatformHttpClient() => null;
