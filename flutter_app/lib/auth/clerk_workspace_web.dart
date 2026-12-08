import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'clerk_account.dart';

@JS('articommClerk.initialize')
external JSPromise<JSAny?> _initialize(JSString publishableKey);

@JS('articommClerk.subscribe')
external JSFunction _subscribe(JSFunction callback);

@JS('articommClerk.mountSignIn')
external void _mountSignIn(JSObject element);

@JS('articommClerk.unmountSignIn')
external void _unmountSignIn(JSObject element);

@JS('articommClerk.signOut')
external JSPromise<JSAny?> _signOut();

@JS('articommClerk.openUserProfile')
external void _openUserProfile();

@JS('articommClerk.getToken')
external JSPromise<JSString?> _getToken();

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

class _ClerkWorkspaceState extends State<ClerkWorkspace> {
  JSFunction? _unsubscribe;
  ClerkAccount? _account;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    try {
      await _initialize(
        widget.publishableKey.toJS,
      ).toDart.timeout(const Duration(seconds: 35));
      if (!mounted) return;
      _unsubscribe = _subscribe(_sessionChanged.toJS);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _sessionChanged(
    JSString? id,
    JSString? name,
    JSString? email,
    JSString? imageUrl,
  ) {
    if (!mounted) return;
    setState(() {
      _ready = true;
      _account = id == null
          ? null
          : ClerkAccount(
              id: id.toDart,
              name: name?.toDart ?? 'Researcher',
              email: email?.toDart ?? '',
              imageUrl: imageUrl?.toDart,
              openSettings: (_) async => _openUserProfile(),
              getToken: () async => (await _getToken().toDart)?.toDart,
              signOut: () async {
                await _signOut().toDart.timeout(const Duration(seconds: 15));
              },
            );
    });
  }

  @override
  void dispose() {
    _unsubscribe?.callAsFunction();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return ClerkStartup(failed: _failed);
    return widget.builder(_account, const _ClerkSignIn(), const []);
  }
}

class _ClerkSignIn extends StatefulWidget {
  const _ClerkSignIn();

  @override
  State<_ClerkSignIn> createState() => _ClerkSignInState();
}

class _ClerkSignInState extends State<_ClerkSignIn> {
  JSObject? _element;
  bool _failed = false;

  @override
  void dispose() {
    final element = _element;
    if (element != null) _unmountSignIn(element);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const ClerkStartup(failed: true);
    return Scaffold(
      body: SafeArea(
        child: HtmlElementView.fromTagName(
          tagName: 'div',
          onElementCreated: (element) {
            if (!mounted) return;
            try {
              final host = element as JSObject;
              _mountSignIn(host);
              _element = host;
            } catch (_) {
              setState(() => _failed = true);
            }
          },
        ),
      ),
    );
  }
}
