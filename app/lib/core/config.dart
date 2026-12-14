import 'package:flutter/foundation.dart';

/// Build-time configuration.
///
/// The API address is injected with `--dart-define=API_BASE_URL=https://…/api`.
/// When it is not provided:
///  * on the web the app talks to the server it was loaded from (`/api`),
///    which is exactly the single-deployment setup of this project;
///  * elsewhere it falls back to a local development server.
abstract final class AppConfig {
  static const String appName = 'منارة التوحيد والسنة';

  static const String _definedApiUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_definedApiUrl.isNotEmpty) return _trim(_definedApiUrl);
    if (kIsWeb) return '${Uri.base.origin}/api';
    // The Android emulator reaches the host machine through 10.0.2.2.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://localhost:8000/api';
  }

  static String _trim(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
