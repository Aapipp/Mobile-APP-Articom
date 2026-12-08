import 'package:flutter/material.dart';
import 'auth/clerk_account.dart';
import 'auth/clerk_workspace_native.dart'
    if (dart.library.js_interop) 'auth/clerk_workspace_web.dart';
import 'core/constants/clerk_config.dart';
import 'core/theme/app_theme.dart';
import 'data/workspace_repository.dart';
import 'models/analysis_result_model.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/upload_journal_screen.dart';
import 'screens/analysis_result_screen.dart';
import 'services/api_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!ClerkConfig.isSupported) {
    runApp(const ClerkStartup(
      errorMessage: 'Login Clerk tersedia di Android dan web.',
    ));
    return;
  }
  if (!ClerkConfig.isConfigured) {
    runApp(const ClerkStartup(
      errorMessage:
          'Login Clerk belum dikonfigurasi. Atur Publishable Key Clerk yang valid.',
    ));
    return;
  }
  runApp(
    ClerkWorkspace(
      publishableKey: ClerkConfig.publishableKey.trim(),
      builder: (account, login, delegates) => ArticommApp(
        clerkAccount: account,
        clerkLogin: login,
        localizationsDelegates: delegates,
      ),
    ),
  );
}

class ArticommApp extends StatefulWidget {
  final String initialRoute;
  final ClerkAccount? clerkAccount;
  final Widget clerkLogin;
  final Iterable<LocalizationsDelegate<dynamic>> localizationsDelegates;
  final ApiService? api;

  const ArticommApp({
    super.key,
    this.initialRoute = '/login',
    this.clerkAccount,
    required this.clerkLogin,
    this.localizationsDelegates = const [],
    this.api,
  });

  @override
  State<ArticommApp> createState() => _ArticommAppState();
}

class _ArticommAppState extends State<ArticommApp> {
  ClerkAccount? get clerkAccount => widget.clerkAccount;

  @override
  void initState() {
    super.initState();
    _syncClerkWorkspace();
  }

  @override
  void didUpdateWidget(ArticommApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clerkAccount?.id != clerkAccount?.id) {
      _syncClerkWorkspace();
    }
  }

  void _syncClerkWorkspace() {
    final account = clerkAccount;
    final repo = WorkspaceRepository.instance;
    repo.setClerkWorkspaceOwner(account?.id);
    if (account == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && clerkAccount?.id == account.id) {
        repo.loadLibrary(widget.api ?? ApiService(getToken: account.getToken));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      key: ValueKey(clerkAccount?.id),
      title: 'Articomm — Telecom Literature Mining',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      localizationsDelegates: widget.localizationsDelegates,
      initialRoute: widget.initialRoute,
      onGenerateInitialRoutes: _onGenerateInitialRoutes,
      onGenerateRoute: _onGenerateRoute,
    );
  }

  List<Route<dynamic>> _onGenerateInitialRoutes(String initialRouteName) {
    return [_onGenerateRoute(const RouteSettings(name: '/home'))];
  }

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final account = clerkAccount;
    if (account == null) {
      return MaterialPageRoute(
        settings: const RouteSettings(name: '/login'),
        builder: (_) => widget.clerkLogin,
      );
    }
    final api = widget.api ?? ApiService(getToken: account.getToken);
    switch (settings.name) {
      case '/upload':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => UploadJournalScreen(api: api),
        );
      case '/analysis-result':
        final arg = settings.arguments;
        if (arg is! AnalysisResultModel) {
          return _onGenerateRoute(const RouteSettings(name: '/upload'));
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AnalysisResultScreen(result: arg, api: api),
        );
      case '/home':
      default:
        final initialTab = settings.name == '/home' && settings.arguments is int
            ? settings.arguments as int
            : 0;
        return MaterialPageRoute(
          settings: const RouteSettings(name: '/home'),
          builder: (_) => HomeDashboardScreen(
            initialTab: initialTab,
            clerkAccount: account,
            api: api,
          ),
        );
    }
  }
}
