import 'package:flutter/foundation.dart';

/// Runtime application configuration. Override API_BASE_URL per environment:
/// flutter run --dart-define=API_BASE_URL=https://api.example.com
class AppConfig {
  AppConfig._();

  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const webDevelopmentApiBaseUrl = 'http://localhost:4000';
  static const androidEmulatorApiBaseUrl = 'http://10.0.2.2:4000';

  static Uri get apiBaseUri {
    if (apiBaseUrl.isNotEmpty) {
      final uri = Uri.parse(apiBaseUrl);
      if (kReleaseMode && (uri.scheme != 'https' || uri.host.isEmpty)) {
        throw StateError(
          'API_BASE_URL must be an HTTPS URL for release builds.',
        );
      }
      return uri;
    }
    if (kReleaseMode) {
      throw StateError(
        'Set API_BASE_URL to an HTTPS backend URL for release builds.',
      );
    }
    if (kIsWeb) return Uri.parse(webDevelopmentApiBaseUrl);
    if (defaultTargetPlatform == TargetPlatform.android) {
      return Uri.parse(androidEmulatorApiBaseUrl);
    }
    return Uri.parse(webDevelopmentApiBaseUrl);
  }
}
