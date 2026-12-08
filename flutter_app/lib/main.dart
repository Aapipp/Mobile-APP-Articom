import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'data/workspace_repository.dart';
import 'models/analysis_result_model.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/otp_verification_screen.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/upload_journal_screen.dart';
import 'screens/analysis_result_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase belum dikonfigurasi pada platform ini: $e');
  }
  runApp(const ArticommApp());
}

class ArticommApp extends StatelessWidget {
  final String initialRoute;

  const ArticommApp({super.key, this.initialRoute = '/splash'});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Articomm — Telecom Literature Mining',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: initialRoute,
      onGenerateInitialRoutes: _onGenerateInitialRoutes,
      onGenerateRoute: _onGenerateRoute,
      onUnknownRoute: (settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => const HomeDashboardScreen(),
      ),
    );
  }

  static List<Route<dynamic>> _onGenerateInitialRoutes(String initialRouteName) {
    final normalized = (initialRouteName.isEmpty || initialRouteName == '/')
        ? '/splash'
        : initialRouteName;
    return [_onGenerateRoute(RouteSettings(name: normalized))];
  }

  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
      case '/splash':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const SplashScreen(),
        );
      case '/login':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const LoginScreen(),
        );
      case '/register':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const RegisterScreen(),
        );
      case '/otp':
        final args = settings.arguments;
        final otpArgs = args is OtpRouteArgs
            ? args
            : const OtpRouteArgs(
                name: 'Researcher',
                email: 'researcher@telecom-lab.ac.id',
                password: 'demo-password',
                affiliation: 'Wireless & RF Systems Lab',
                isDemoOtp: true,
              );
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => OtpVerificationScreen.fromArgs(otpArgs),
        );
      case '/home':
        final initialTab = settings.arguments is int ? settings.arguments as int : 0;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => HomeDashboardScreen(initialTab: initialTab),
        );
      case '/upload':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const UploadJournalScreen(),
        );
      case '/analysis-result':
        final arg = settings.arguments;
        final result = arg is AnalysisResultModel
            ? arg
            : WorkspaceRepository.instance.fallbackResult;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AnalysisResultScreen(result: result),
        );
      default:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const SplashScreen(),
        );
    }
  }
}
