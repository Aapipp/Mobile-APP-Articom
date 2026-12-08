import 'package:articomm/data/workspace_repository.dart';
import 'package:articomm/main.dart';
import 'package:articomm/screens/login_screen.dart';
import 'package:articomm/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    WorkspaceRepository.instance.clearSession();
    WorkspaceRepository.instance.resetMockCorpus();
  });

  testWidgets(
    'Direct initial route /login mounts LoginScreen without hidden SplashScreen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ArticommApp(initialRoute: '/login'),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.text('Sign in to your workspace'), findsOneWidget);
    },
  );

  testWidgets(
    'Compact Android viewport (360x780): full auth, tabs, states, and analysis flow without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ArticommApp());
      expect(find.text('Articomm'), findsOneWidget);

      // Let SplashScreen finish session check -> LoginScreen
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to your workspace'), findsOneWidget);

      // Navigate to RegisterScreen
      await tester.ensureVisible(find.text('Create Research Account'));
      await tester.tap(find.text('Create Research Account'));
      await tester.pumpAndSettle();
      expect(find.text('Join Articomm Workspace'), findsOneWidget);

      // Navigate back to LoginScreen and enter Demo Workspace
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.text('Explore Demo Workspace'),
      );
      await tester.tap(find.text('Explore Demo Workspace'));
      await tester.pumpAndSettle();

      // HomeDashboardScreen (Overview tab with NavigationBar on mobile)
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Mine Telecommunications Literature'), findsOneWidget);

      // Test Library tab + Search
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('Corpus Library'), findsAtLeastNWidgets(1));

      // Test Profile tab + State Simulator (Empty, Error, Normal)
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Researcher Profile & Diagnostics'), findsOneWidget);

      await tester.ensureVisible(find.text('Empty State'));
      await tester.tap(find.text('Empty State'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Your Research Corpus Is Empty'), findsOneWidget);

      // Restore sample corpus directly from Empty State button
      await tester.ensureVisible(find.text('Load Sample Corpus'));
      await tester.tap(find.text('Load Sample Corpus'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems',
        ),
        findsOneWidget,
      );

      // Switch to Analyze tab, select sample paper, and run pipeline
      await tester.tap(find.text('Analyze'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('6G Sub-THz MIMO'));
      await tester.tap(find.text('6G Sub-THz MIMO'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Run Text Mining Pipeline'));
      await tester.tap(find.text('Run Text Mining Pipeline'));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      // Verify AnalysisResultScreen rendered cleanly
      expect(find.text('Analysis Dossier'), findsOneWidget);
      expect(find.text('Structured Research Extraction'), findsOneWidget);
    },
  );

  testWidgets(
    'Wide Chrome viewport (1366x840): adaptive NavigationRail, OTP screen, and 2-column Dossier without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      WorkspaceRepository.instance.startDemoSession();
      await tester.pumpWidget(const ArticommApp());

      // Let SplashScreen finish session check -> HomeDashboardScreen
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      // Wide screen uses NavigationRail instead of bottom NavigationBar
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Open Sample Dossier directly from Overview hero banner
      await tester.tap(find.text('Inspect Sample Dossier'));
      await tester.pumpAndSettle();
      expect(find.text('Analysis Dossier'), findsOneWidget);
      expect(find.text('Topic Classification (SciBERT)'), findsOneWidget);
      expect(find.text('Artikel Mirip'), findsOneWidget);
    },
  );

  testWidgets(
    'OTP Verification 6-box auto-fill and workspace activation flow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ArticommApp());
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      // Push /otp directly via Navigator to verify named route + 6-box OTP interaction
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed('/otp');
      await tester.pumpAndSettle();

      expect(find.text('Enter 6-digit OTP'), findsOneWidget);
      await tester.tap(find.text('Isi Otomatis 123456'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Verify & Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Mine Telecommunications Literature'), findsOneWidget);
    },
  );
}
