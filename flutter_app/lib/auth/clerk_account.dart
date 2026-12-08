import 'package:flutter/material.dart';
import '../core/widgets/articomm_logo.dart';

class ClerkAccount {
  const ClerkAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.signOut,
    required this.getToken,
    this.imageUrl,
    this.openSettings,
  });

  final String id;
  final String name;
  final String email;
  final Future<void> Function() signOut;
  final Future<String?> Function() getToken;

  /// Clerk profile photo; null when the user has not uploaded one.
  final String? imageUrl;

  /// Opens Clerk account management; null when unavailable.
  final Future<void> Function(BuildContext context)? openSettings;
}

typedef ClerkAppBuilder = Widget Function(
  ClerkAccount? account,
  Widget login,
  Iterable<LocalizationsDelegate<dynamic>> delegates,
);

class ClerkStartup extends StatelessWidget {
  const ClerkStartup({super.key, this.failed = false, this.errorMessage});

  final bool failed;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Colors.white,
        child: Center(
          child: failed || errorMessage != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    errorMessage ??
                        'Login Clerk tidak tersedia. Periksa koneksi, lalu buka ulang aplikasi.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black87, fontSize: 16),
                  ),
                )
              : const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ArticommLogo(size: 56),
                    SizedBox(height: 20),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        semanticsLabel: 'Memeriksa sesi Clerk',
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
