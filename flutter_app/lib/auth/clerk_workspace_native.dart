import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import 'clerk_account.dart';

class ClerkWorkspace extends StatefulWidget {
  const ClerkWorkspace({
    super.key,
    required this.publishableKey,
    required this.builder,
  });

  final String publishableKey;
  final ClerkAppBuilder builder;

  @override
  State<ClerkWorkspace> createState() => _ClerkWorkspaceState();
}

Future<void> _openSettings(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Pengaturan akun')),
        body: const SafeArea(
          child: ClerkErrorListener(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: ClerkUserButton(),
            ),
          ),
        ),
      ),
    ));

class _ClerkWorkspaceState extends State<ClerkWorkspace> {
  late final Future<ClerkAuthState> _initialization;
  ClerkAuthState? _auth;

  @override
  void initState() {
    super.initState();
    _initialization = ClerkAuthState.create(
      config: ClerkAuthConfig(publishableKey: widget.publishableKey),
    ).then((auth) {
      if (mounted) {
        _auth = auth;
      } else {
        auth.terminate();
      }
      return auth;
    });
  }

  @override
  void dispose() {
    _auth?.terminate();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ClerkAuthState>(
      future: _initialization,
      builder: (context, snapshot) {
        final auth = snapshot.data;
        if (auth == null) return ClerkStartup(failed: snapshot.hasError);

        return ClerkAuth(
          authState: auth,
          child: ClerkAuthBuilder(
            builder: (context, state) {
              if (state.isNotAvailable) {
                return widget.builder(
                  null,
                  const ClerkStartup(failed: true),
                  const [],
                );
              }
              final user = state.session?.isActive == true ? state.user : null;
              final email = user?.email ?? '';
              final name = [user?.firstName, user?.lastName]
                  .whereType<String>()
                  .where((part) => part.isNotEmpty)
                  .join(' ');
              final account = user == null
                  ? null
                  : ClerkAccount(
                      id: user.id,
                      name: name.isEmpty ? user.username ?? 'Researcher' : name,
                      email: email,
                      signOut: state.signOut,
                      imageUrl: user.hasImage == true ? user.imageUrl : null,
                      openSettings: _openSettings,
                      getToken: () async => state.session?.isActive == true
                          ? (await state.sessionToken()).jwt
                          : null,
                    );
              return widget.builder(
                account,
                const Scaffold(
                  body: SafeArea(
                    child: ClerkErrorListener(child: ClerkAuthentication()),
                  ),
                ),
                ClerkSdkLocalizations.localizationsDelegates,
              );
            },
          ),
        );
      },
    );
  }
}
