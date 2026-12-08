import 'package:flutter/foundation.dart' show kIsWeb;

/// Configuration boundary for Clerk authentication (`clerk_flutter`).
///
/// Provide `CLERK_PUBLISHABLE_KEY` via `--dart-define=CLERK_PUBLISHABLE_KEY=pk_...`
/// or `--dart-define-from-file=dart_defines.json`.
class ClerkConfig {
  static const String publishableKey =
      String.fromEnvironment('CLERK_PUBLISHABLE_KEY');

  static bool get isConfigured => publishableKey.trim().startsWith('pk_');

  /// Ready-to-use `clerk_flutter` native UI targets Android first; Web requires
  /// CORS / allowed-origin setup on Clerk Dashboard and a non-`dart:io` persistor.
  static bool get supportsNativeReadyUi => !kIsWeb;
}
