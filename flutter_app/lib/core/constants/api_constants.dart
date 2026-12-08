import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  static const String _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Defaults to loopback on Web (Chrome) and 10.0.2.2 on Android Emulator.
  /// Override via `--dart-define=API_BASE_URL=http://<LAPTOP-IP>:8000` for physical Android.
  static String get baseUrl {
    final trimmed = _configuredBaseUrl.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
    return kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';
  }

  static String get analyzeEndpoint => '$baseUrl/api/v1/analyze';
  static String get recommendationsEndpoint => '$baseUrl/api/v1/recommendations';
  static String get sendOtpEndpoint => '$baseUrl/api/v1/auth/send-otp';
  static String get verifyOtpEndpoint => '$baseUrl/api/v1/auth/verify-otp';
}
