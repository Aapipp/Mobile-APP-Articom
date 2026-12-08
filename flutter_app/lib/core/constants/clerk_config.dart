import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Configuration boundary for Clerk authentication (`clerk_flutter`).
///
/// Provide `CLERK_PUBLISHABLE_KEY` via `--dart-define=CLERK_PUBLISHABLE_KEY=pk_...`
/// or `--dart-define-from-file=dart_defines.json`.
class ClerkConfig {
  static const String publishableKey =
      String.fromEnvironment('CLERK_PUBLISHABLE_KEY');

  static bool get isConfigured => RegExp(r'^pk_(test|live)_[A-Za-z0-9+/=]+$')
      .hasMatch(publishableKey.trim());

  static bool get isSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;
}
