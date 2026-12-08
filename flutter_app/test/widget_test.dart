import 'dart:convert';

import 'package:articomm/models/analysis_result_model.dart';
import 'package:articomm/models/library_entry.dart';
import 'package:articomm/models/recommendation_model.dart';
import 'package:articomm/screens/analysis_result_screen.dart';
import 'package:articomm/screens/home_dashboard_screen.dart';
import 'package:articomm/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:articomm/auth/clerk_account.dart';
import 'package:articomm/core/widgets/articomm_logo.dart';
import 'package:articomm/screens/profile_sections.dart';
import 'package:articomm/data/workspace_repository.dart';
import 'package:articomm/main.dart' as articomm;
import 'package:articomm/main.dart' show ArticommApp;
import 'package:articomm/core/widgets/similar_articles_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:file_picker/file_picker.dart';

const _login = Scaffold(body: Text('Clerk template'));

final _account = ClerkAccount(
  id: 'fixture-account',
  name: 'Clerk Test',
  email: 'test@example.test',
  signOut: () async {},
  getToken: () async => 'clerk-test-token',
);

const _originalAbstract = 'We measured the beamforming array.';
const _documentId = '27e6a89e-652b-49c8-aa25-d6f4d03edc0a';
final _emptyLibrary = ApiService(
  getToken: () async => 'clerk-test-token',
  createClient: () => MockClient((_) async => http.Response('[]', 200)),
);
const _resumeJson = <String, dynamic>{
  'id': _documentId,
  'processing_time_sec': 1.2,
  'metadata': {
    'title': 'Beamforming measurement',
    'authors': 'Test Author',
    'filename': 'session-only.pdf',
    'file_size_mb': 1,
    'abstract': _originalAbstract,
    'doi': '10.1234/example',
  },
  'classification': {
    'model': 'gemini-3.1-flash-lite',
    'category': '5G/6G & MIMO',
    'sub_topic': 'Hybrid beamforming',
  },
  'resume': {
    'title': 'Beamforming measurement',
    'short_summary': 'We conducted a measurement.',
    'topic': 'Hybrid beamforming',
    'problem_and_objective': 'Measure array throughput.',
    'method': 'Bench measurement',
    'data_and_testing': 'Indoor array',
    'key_results': 'Throughput increased.',
    'conclusion_and_limitations': null,
  },
};

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PackageInfo.setMockInitialValues(
      appName: 'Articomm',
      packageName: 'com.articomm.app',
      version: '1.2.0',
      buildNumber: '4',
      buildSignature: '',
    );
  });

  setUp(() {
    WorkspaceRepository.instance.setClerkWorkspaceOwner(null);
  });

  testWidgets('Startup explains missing Clerk configuration', (tester) async {
    articomm.main();
    await tester.pumpAndSettle();
    expect(find.textContaining('Login Clerk'), findsOneWidget);
  });

  testWidgets('Clerk requires a session for a direct workspace link', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ArticommApp(
        initialRoute: '/home',
        clerkLogin: _login,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clerk template'), findsOneWidget);
    expect(find.text('Mine Telecommunications Literature'), findsNothing);
  });

  testWidgets('Clerk restores the workspace when opening the login route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ArticommApp(
        initialRoute: '/login',
        clerkLogin: _login,
        clerkAccount: _account,
        api: _emptyLibrary,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clerk template'), findsNothing);
    expect(find.text('Mine Telecommunications Literature'), findsOneWidget);
    expect(find.textContaining('Clerk Test'), findsOneWidget);
  });

  testWidgets('Clerk clears local Library and reloads cloud data after relogin',
      (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final account = ClerkAccount(
      id: 'external-session-test',
      name: 'Clerk Test',
      email: '',
      signOut: () async {},
      getToken: () async => 'clerk-test-token',
    );
    var reads = 0;
    final api = ApiService(
      getToken: account.getToken,
      createClient: () => MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/library');
        reads++;
        return http.Response(
            jsonEncode([
              {
                ..._resumeJson,
                'cross_reference_enabled': false,
                'analyzed_at': '2026-12-09T06:00:00Z',
                'is_bookmarked': false,
              }
            ]),
            200);
      }),
    );
    Widget app(ClerkAccount? user) => ArticommApp(
          clerkAccount: user,
          clerkLogin: _login,
          api: api,
        );
    final repository = WorkspaceRepository.instance;

    await tester.pumpWidget(app(account));
    await tester.pumpAndSettle();
    final result =
        AnalysisResultModel.fromJson(_resumeJson, crossReference: false);
    expect(repository.documents.any((document) => document.id == result.id),
        isTrue);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushReplacementNamed('/unknown');
    await tester.pumpAndSettle();
    expect(find.text('Mine Telecommunications Literature'), findsOneWidget);

    await tester.pumpWidget(app(null));
    await tester.pumpAndSettle();
    expect(find.text('Clerk template'), findsOneWidget);
    expect(repository.documents.any((document) => document.id == result.id),
        isFalse);

    await tester.pumpWidget(app(account));
    await tester.pumpAndSettle();
    expect(repository.documents.any((document) => document.id == result.id),
        isTrue);
    expect(reads, 2);
    await tester.pumpWidget(app(null));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Compact Android viewport: workspace tabs, states, and analysis flow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ArticommApp(
            clerkLogin: _login, clerkAccount: _account, api: _emptyLibrary),
      );
      await tester.pumpAndSettle();

      // HomeDashboardScreen (Overview tab with NavigationBar on mobile)
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Mine Telecommunications Literature'), findsOneWidget);

      // Test Library tab + Search
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('Corpus Library'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Researcher Profile & Diagnostics'), findsOneWidget);

      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Your Research Corpus Is Empty'), findsOneWidget);
      expect(find.text('Load Sample Corpus'), findsNothing);

      await tester.tap(find.text('Analyze'));
      await tester.pumpAndSettle();
      expect(find.text('Browse Local PDF'), findsOneWidget);
      await tester.ensureVisible(find.text('Analisis PDF'));
      await tester.tap(find.text('Analisis PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih file PDF dari perangkat.'), findsOneWidget);
      expect(WorkspaceRepository.instance.documents, isEmpty);
    },
  );

  testWidgets(
    'Wide Chrome viewport: adaptive NavigationRail and two-column dossier',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ArticommApp(
            clerkLogin: _login, clerkAccount: _account, api: _emptyLibrary),
      );
      await tester.pumpAndSettle();

      // Wide screen uses NavigationRail instead of bottom NavigationBar
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final result =
          AnalysisResultModel.fromJson(_resumeJson, crossReference: false);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed('/analysis-result', arguments: result);
      await tester.pumpAndSettle();
      expect(find.byType(AnalysisResultScreen), findsOneWidget);
      expect(find.text('Klasifikasi Topik'), findsOneWidget);
      expect(find.textContaining('Processed in'), findsNothing);
      expect(find.text('gemini-3.1-flash-lite'), findsNothing);
      expect(find.textContaining('session-only.pdf'), findsNothing);
      for (final (label, _) in result.resumeSections) {
        expect(find.text(label), findsOneWidget);
      }
      // Accordion: only the first section is open until the user expands all.
      expect(find.text('Beamforming measurement'), findsAtLeastNWidgets(1));
      expect(find.text('Measure array throughput.'), findsNothing);
      expect(find.text('Tidak disebutkan dalam artikel.'), findsNothing);
      await tester.tap(find.text('Expand all'));
      await tester.pumpAndSettle();
      expect(find.text('Measure array throughput.'), findsOneWidget);
      expect(find.text('Tidak disebutkan dalam artikel.'), findsOneWidget);
      await tester.tap(find.text('Collapse all'));
      await tester.pumpAndSettle();
      expect(find.text('Measure array throughput.'), findsNothing);
      expect(find.text('Artikel Mirip'), findsNothing);
    },
  );

  testWidgets('Profile on a compact viewport lists account, team, and about',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ArticommApp(
        clerkLogin: _login, clerkAccount: _account, api: _emptyLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Clerk Test'), findsAtLeastNWidgets(1));
    expect(find.text('test@example.test'), findsOneWidget);
    expect(find.text('Sign Out of Workspace'), findsOneWidget);
    expect(find.text('Account Settings'), findsNothing);
    expect(find.text('FastAPI ML Pipeline Connection'), findsNothing);
    expect(find.text('Configured API Endpoint'), findsNothing);
    expect(find.text('Test FastAPI /health Connection'), findsNothing);

    await tester.ensureVisible(find.text('Development Team'));
    expect(find.text('Class BM-5A'), findsOneWidget);
    for (final member in developmentTeam) {
      await tester.ensureVisible(find.text(member.name));
      expect(find.text(member.name), findsOneWidget);
      expect(find.text(member.nim), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Copyright © 2026 Articomm'));
    expect(find.text('AI-Powered Academic Research Assistant'),
        findsAtLeastNWidgets(1));
    expect(find.text('Version 1.2.0 (build 4)'), findsOneWidget);
    expect(find.text('Politeknik Negeri Jakarta'), findsOneWidget);
    expect(find.text('Jurusan Teknik Elektro'), findsOneWidget);
    expect(find.text('Program Studi Broadband Multimedia'), findsOneWidget);
    expect(find.text(AboutCard.description), findsOneWidget);
    expect(find.byType(ArticommLogo), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile on a wide viewport places team and about side by side',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ArticommApp(
        clerkLogin: _login, clerkAccount: _account, api: _emptyLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    final team = tester.getTopLeft(find.byType(DevelopmentTeamCard));
    final about = tester.getTopLeft(find.byType(AboutCard));
    expect(about.dy, team.dy);
    expect(about.dx, greaterThan(team.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Missing team photo files fall back to initials', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DevelopmentTeamCard(bundle: _EmptyAssetBundle())),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(InitialsAvatar), findsNWidgets(3));
    expect(find.text('AN'), findsOneWidget);
    expect(find.text('AA'), findsOneWidget);
    expect(find.text('MH'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bundled team photos render in DevelopmentTeamCard',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DevelopmentTeamCard()),
    ));
    await tester.pumpAndSettle();

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(3));
    expect(
      images.map((img) => (img.image as AssetImage).assetName).toList(),
      [
        'assets/team/adlin_naufal.jpg',
        'assets/team/ahmad_afif.jpg',
        'assets/team/muhammad_hisyam.jpg',
      ],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Hidden FastAPI connection and processing metadata remain toggleable',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: HomeDashboardScreen(
        initialTab: 3,
        clerkAccount: _account,
        api: _emptyLibrary,
        showFastApiConnection: true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('FastAPI ML Pipeline Connection'), findsOneWidget);
    expect(find.text('Test FastAPI /health Connection'), findsOneWidget);

    final result =
        AnalysisResultModel.fromJson(_resumeJson, crossReference: false);
    await tester.pumpWidget(MaterialApp(
      home: AnalysisResultScreen(
        result: result,
        api: _emptyLibrary,
        showProcessingMetadata: true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Processed in 1.2s'), findsOneWidget);
    expect(find.text('gemini-3.1-flash-lite'), findsOneWidget);
    expect(find.text('session-only.pdf • 1.00 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Legacy registration and OTP links require Clerk',
      (tester) async {
    await tester.pumpWidget(const ArticommApp(clerkLogin: _login));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final path in ['/register', '/otp', '/upload', '/analysis-result']) {
      navigator.pushReplacementNamed(path);
      await tester.pumpAndSettle();
      expect(find.text('Clerk template'), findsOneWidget);
      expect(find.text('Mine Telecommunications Literature'), findsNothing);
    }
  });
  test('Resume sends PDF multipart and recommendation sends original abstract',
      () async {
    final api = ApiService(
        getToken: _account.getToken,
        createClient: () => MockClient((request) async {
              expect(
                  request.headers['authorization'], 'Bearer clerk-test-token');
              expect(request.followRedirects, isFalse);
              if (request.url.path == '/api/v1/resume') {
                expect(request.method, 'POST');
                expect(request.headers['content-type'],
                    startsWith('multipart/form-data'));
                expect(request.body, contains('filename="paper.pdf"'));
                return http.Response(jsonEncode(_resumeJson), 200);
              }
              expect(request.url.path, '/api/v1/recommendations');
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['abstract'], _originalAbstract);
              expect(body['source_doi'], '10.1234/example');
              return http.Response(
                  jsonEncode({
                    'recommendations': [],
                    'partial_failure': true,
                    'sources_status': {
                      'openalex': 'ok',
                      'semantic_scholar': 'rate_limited'
                    },
                    'errors': {'semantic_scholar': 'HTTP 429'},
                  }),
                  200);
            }));
    final result = await api.analyzeJournal(
      pdfBytes: Uint8List.fromList([65, 66]),
      fileName: 'paper.pdf',
      crossReference: true,
    );
    expect(result.resumeSections, hasLength(8));
    final batch = await api.fetchRecommendations(
      title: result.title,
      abstractText: result.abstractText,
      sourceDoi: result.sourceDoi,
    );
    expect(batch.partialFailure, isTrue);
    expect(batch.errors['semantic_scholar'], 'HTTP 429');
  });

  test('Cloud failures propagate their actual backend message', () async {
    final api = ApiService(
        getToken: _account.getToken,
        createClient: () => MockClient((request) async => http.Response(
            '{"detail":"Kuota Gemini tercapai (HTTP 429)."}', 429)));
    final failure = throwsA(isA<ApiFailure>().having(
      (e) => e.message,
      'message',
      'Kuota Gemini tercapai (HTTP 429).',
    ));
    await expectLater(
        api.analyzeJournal(
          pdfBytes: Uint8List.fromList([65]),
          fileName: 'paper.pdf',
          crossReference: true,
        ),
        failure);
    await expectLater(api.fetchRecommendations(title: 'A paper'), failure);
  });
  testWidgets('Artikel Mirip stops loading and can retry after an exception',
      (tester) async {
    var requests = 0;
    final api = ApiService(
      getToken: _account.getToken,
      createClient: () => MockClient((request) async {
        if (++requests == 1) throw StateError('unhandled provider exception');
        return http.Response('{"recommendations":[]}', 200);
      }),
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SimilarArticlesSection(title: 'A paper', api: api)),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Coba Lagi'), findsOneWidget);
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Coba Lagi'), findsNothing);
    expect(find.text('Belum ditemukan artikel mirip yang sesuai.'),
        findsOneWidget);
  });

  test('Library omits separators for missing authors', () {
    final result = AnalysisResultModel.fromJson({
      ..._resumeJson,
      'metadata': {
        ..._resumeJson['metadata'] as Map<String, dynamic>,
        'authors': null
      },
    }, crossReference: false);
    final document = JournalDocument(LibraryEntry(
        result: result, analyzedAt: DateTime.utc(2026), isBookmarked: false));
    expect(document.subtitle, 'Hybrid beamforming');
  });

  testWidgets('Stored recommendations display without calling AI',
      (tester) async {
    final api =
        ApiService(createClient: () => throw StateError('No HTTP expected'));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: SimilarArticlesSection(
        title: 'A paper',
        api: api,
        savedBatch: const RecommendationBatch(
            items: [
              RecommendedArticle(
                  title: 'Stored candidate',
                  url: 'https://example.test/paper',
                  linkType: 'doi',
                  provider: 'openalex',
                  similarityScore: 0.9),
            ],
            partialFailure: false,
            sourcesStatus: {},
            errors: {}),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Stored candidate'), findsOneWidget);
  });

  test('Library writes bookmark and recommendations and deletes by ID',
      () async {
    final requests = <String>[];
    final api = ApiService(
      getToken: () async => 'test-token',
      createClient: () => MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer test-token');
        requests.add(request.method);
        final base = {
          ..._resumeJson,
          'cross_reference_enabled': true,
          'analyzed_at': '2026-12-09T06:00:00Z',
          'is_bookmarked': false,
        };
        if (request.method == 'POST') {
          expect(request.url.path, '/api/v1/library');
          expect(jsonDecode(request.body)['id'], _documentId);
          return http.Response(jsonEncode(base), 201);
        }
        expect(request.url.path, '/api/v1/library/$_documentId');
        if (request.method == 'PATCH') {
          return http.Response(
              jsonEncode({...base, ...jsonDecode(request.body) as Map}), 200);
        }
        return http.Response('', 204);
      }),
    );
    final repo = WorkspaceRepository()..setClerkWorkspaceOwner('account');
    await repo.saveAnalysis(api, AnalysisResultModel.fromJson(_resumeJson));
    expect(await repo.toggleBookmark(api, _documentId), isTrue);
    await repo.saveRecommendations(
        api,
        _documentId,
        const RecommendationBatch(
          items: [
            RecommendedArticle(
                title: 'Candidate',
                url: 'https://example.test',
                linkType: 'doi',
                provider: 'openalex',
                similarityScore: 0.9)
          ],
          partialFailure: false,
          sourcesStatus: {},
          errors: {},
        ));
    expect(repo.documents.single.isBookmarked, isTrue);
    expect(repo.documents.single.recommendations?.items.single.similarityScore,
        0.9);
    await repo.deleteDocument(api, _documentId);
    expect(repo.documents, isEmpty);
    expect(requests, ['POST', 'PATCH', 'PATCH', 'DELETE']);
    repo.dispose();
  });

  test('Protected requests without a Clerk session never reach the backend',
      () async {
    final api = ApiService(
      getToken: () async => null,
      createClient: () => throw StateError('HTTP must not start'),
    );
    await expectLater(
        api.fetchRecommendations(title: 'A paper'), throwsA(isA<ApiFailure>()));
  });

  testWidgets(
      'Upload Coba Lagi saves pending resume to Library without calling Gemini again',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FilePicker.platform = _FakeFilePicker(
      PlatformFile(
        name: 'qa_retry.pdf',
        size: 16,
        bytes: Uint8List.fromList(List.filled(16, 65)),
      ),
    );

    var resumeCalls = 0;
    var libraryPostCalls = 0;
    final api = ApiService(
      getToken: _account.getToken,
      createClient: () => MockClient((request) async {
        if (request.url.path == '/api/v1/library' && request.method == 'GET') {
          return http.Response('[]', 200);
        }
        if (request.url.path == '/api/v1/resume' && request.method == 'POST') {
          resumeCalls++;
          return http.Response(jsonEncode(_resumeJson), 200);
        }
        if (request.url.path == '/api/v1/library' && request.method == 'POST') {
          libraryPostCalls++;
          if (libraryPostCalls == 1) {
            return http.Response(
              jsonEncode({
                'detail': 'Konfigurasi penyimpanan Library belum tersedia.'
              }),
              503,
            );
          }
          return http.Response(
            jsonEncode({
              ..._resumeJson,
              'cross_reference_enabled': true,
              'analyzed_at': '2026-12-09T06:00:00Z',
              'is_bookmarked': false,
            }),
            201,
          );
        }
        if (request.url.path == '/api/v1/recommendations') {
          return http.Response(
            jsonEncode({
              'embedding_model': 'gemini-embedding-001',
              'processing_time_sec': 0.2,
              'embedded_texts': 2,
              'recommendations': [],
              'partial_failure': false,
              'sources_status': {'openalex': 'ok'},
              'errors': {},
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/library/$_documentId' &&
            request.method == 'PATCH') {
          return http.Response(
            jsonEncode({
              ..._resumeJson,
              'cross_reference_enabled': true,
              'analyzed_at': '2026-12-09T06:00:00Z',
              'is_bookmarked': false,
              'recommendations': jsonDecode(request.body)['recommendations'],
            }),
            200,
          );
        }
        throw StateError(
            'Unexpected request: ${request.method} ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      ArticommApp(
        clerkLogin: _login,
        clerkAccount: _account,
        api: api,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Analyze'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse Local PDF'));
    await tester.pumpAndSettle();
    expect(find.text('qa_retry.pdf'), findsOneWidget);

    await tester.ensureVisible(find.text('Analisis PDF'));
    await tester.tap(find.text('Analisis PDF'));
    await tester.pumpAndSettle();

    expect(resumeCalls, 1);
    expect(libraryPostCalls, 1);
    expect(find.text('Resume belum tersimpan di Library'), findsOneWidget);
    expect(find.text('Konfigurasi penyimpanan Library belum tersedia.'),
        findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('Lihat Resume'), findsOneWidget);

    await tester.ensureVisible(find.text('Coba Lagi'));
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(resumeCalls, 1);
    expect(libraryPostCalls, 2);
    expect(find.byType(AnalysisResultScreen), findsOneWidget);
    expect(
        WorkspaceRepository.instance.documents.any((d) => d.id == _documentId),
        isTrue);
  });
}

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this._file);

  final PlatformFile _file;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([_file]);
}

class _EmptyAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    throw FlutterError('Missing asset: $key');
  }
}
