import 'package:flutter/material.dart';
import '../auth/clerk_account.dart';
import '../core/constants/api_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../core/widgets/articomm_logo.dart';
import '../data/workspace_repository.dart';
import '../services/api_service.dart';
import 'profile_sections.dart';
import 'upload_journal_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final int initialTab;
  final ClerkAccount clerkAccount;
  final ApiService api;
  final bool showFastApiConnection;

  const HomeDashboardScreen({
    super.key,
    this.initialTab = 0,
    required this.clerkAccount,
    required this.api,
    this.showFastApiConnection = false,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final _repo = WorkspaceRepository.instance;
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  late int _navIndex;
  String _selectedTopic = 'All Topics';
  String _libraryFilter = 'All'; // All, Analyzed, Saved
  String _librarySort = 'Recent'; // Recent, Confidence, Title
  bool? _backendOnline;
  bool _checkingHealth = false;
  bool _signingOut = false;

  String get _activeUserName => widget.clerkAccount.name;

  List<String> get _topics => [
        'All Topics',
        ...(_repo.documents
            .map((document) => document.category)
            .toSet()
            .toList()
          ..sort()),
      ];

  @override
  void initState() {
    super.initState();
    _navIndex = widget.initialTab.clamp(0, 3);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  void _jumpToLibrary({String filter = 'All', bool focusSearch = false}) {
    setState(() {
      _libraryFilter = filter;
      _navIndex = 1;
    });
    if (focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _openDocument(JournalDocument doc) {
    Navigator.pushNamed(context, '/analysis-result', arguments: doc.result);
  }

  Future<void> _deleteDocument(JournalDocument doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus jurnal?'),
        content: Text('"${doc.title}" akan dihapus dari Library akun ini.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repo.deleteDocument(widget.api, doc.id);
    } on ApiFailure catch (error) {
      _libraryMessage(error.message);
      return;
    }
    _libraryMessage('Jurnal dihapus dari Library.');
  }

  Future<void> _toggleBookmark(JournalDocument doc) async {
    try {
      await _repo.toggleBookmark(widget.api, doc.id);
    } on ApiFailure catch (error) {
      _libraryMessage(error.message);
    }
  }

  void _libraryMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _pingBackend() async {
    setState(() => _checkingHealth = true);
    final ok = await widget.api.checkBackendHealth();
    if (!mounted) return;
    setState(() {
      _backendOnline = ok;
      _checkingHealth = false;
    });
  }

  Future<void> _confirmSignOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await widget.clerkAccount.signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat keluar. Coba lagi.')),
      );
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final useRail = constraints.maxWidth >= 860;
            final tabTitles = [
              'Workspace',
              'Corpus Library',
              'Analyze PDF',
              'Researcher Profile'
            ];

            return Scaffold(
              backgroundColor: AppColors.surface,
              appBar: AppBar(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ArticommLogo(size: 32),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Articomm',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            tabTitles[_navIndex],
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: 'Search manuscripts',
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => _jumpToLibrary(focusSearch: true),
                  ),
                  IconButton(
                    tooltip: 'New PDF Upload',
                    icon: const Icon(Icons.upload_file_rounded),
                    onPressed: () => Navigator.pushNamed(context, '/upload'),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              body: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (useRail) ...[
                    NavigationRail(
                      selectedIndex: _navIndex,
                      onDestinationSelected: (idx) =>
                          setState(() => _navIndex = idx),
                      labelType: NavigationRailLabelType.all,
                      backgroundColor: AppColors.surfaceContainerLowest,
                      indicatorColor: AppColors.primaryFixed,
                      selectedIconTheme:
                          const IconThemeData(color: AppColors.primary),
                      selectedLabelTextStyle: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      unselectedLabelTextStyle: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: Text('Overview'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.library_books_outlined),
                          selectedIcon: Icon(Icons.library_books_rounded),
                          label: Text('Library'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.auto_awesome_outlined),
                          selectedIcon: Icon(Icons.auto_awesome_rounded),
                          label: Text('Analyze'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: Text('Profile'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: SafeArea(
                      top: false,
                      child: IndexedStack(
                        index: _navIndex,
                        children: [
                          _buildOverviewTab(context),
                          _buildLibraryTab(context),
                          UploadJournalBody(api: widget.api),
                          _buildProfileTab(context),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: useRail
                  ? null
                  : NavigationBar(
                      selectedIndex: _navIndex,
                      onDestinationSelected: (idx) =>
                          setState(() => _navIndex = idx),
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: 'Overview',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.library_books_outlined),
                          selectedIcon: Icon(Icons.library_books_rounded),
                          label: 'Library',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.auto_awesome_outlined),
                          selectedIcon: Icon(Icons.auto_awesome_rounded),
                          label: 'Analyze',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: 'Profile',
                        ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }

  Widget _buildOverviewTab(BuildContext context) {
    final filteredDocs = _repo.documents.where((d) {
      if (_selectedTopic == 'All Topics') return true;
      return d.category == _selectedTopic;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: ResponsiveViewport(
        maxWidth: 980,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Greeting & Session Status
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_greeting()}, $_activeUserName',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Gemini Research Workspace',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const StatusBadge(
                  label: 'Clerk session',
                  tone: BadgeTone.success,
                  icon: Icons.verified_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Primary Action Banner
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mine Telecommunications Literature',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: const Text(
                      'Ringkas artikel telekomunikasi dalam delapan bagian dan temukan hingga lima artikel terkait.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.onPrimaryContainer,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.pushNamed(context, '/upload'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                        ),
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: const Text('Upload PDF Manuscript'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Structured Workspace Telemetry Strip (clickable -> filters Library)
            LayoutBuilder(
              builder: (context, box) {
                final items = [
                  (
                    'Corpus Papers',
                    '${_repo.totalDocuments}',
                    () => _jumpToLibrary(filter: 'All'),
                  ),
                  (
                    'Analyzed',
                    '${_repo.analyzedCount}',
                    () => _jumpToLibrary(filter: 'Analyzed'),
                  ),
                  (
                    'Saved Papers',
                    '${_repo.bookmarkedCount}',
                    () => _jumpToLibrary(filter: 'Saved'),
                  ),
                  (
                    'Topics',
                    '${_repo.uniqueTopicsCount}',
                    () => _jumpToLibrary(filter: 'Analyzed'),
                  ),
                ];

                final isCompact = box.maxWidth < 560;
                if (isCompact) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _TelemetryTile(data: items[0])),
                          const SizedBox(width: 10),
                          Expanded(child: _TelemetryTile(data: items[1])),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _TelemetryTile(data: items[2])),
                          const SizedBox(width: 10),
                          Expanded(child: _TelemetryTile(data: items[3])),
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: _TelemetryTile(data: items[i])),
                    ],
                  ],
                );
              },
            ),

            const SizedBox(height: 24),
            SectionHeader(
              title: 'Recent Manuscripts',
              actionLabel: 'Open Full Library →',
              onAction: () => _jumpToLibrary(filter: 'All'),
            ),
            const SizedBox(height: 10),

            // Topic Domain Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _topics.map((topic) {
                  final selected = _selectedTopic == topic;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(topic),
                      selected: selected,
                      selectedColor: AppColors.primaryFixed,
                      backgroundColor: AppColors.surfaceContainerLowest,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                      ),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.outlineVariant,
                      ),
                      onSelected: (_) => setState(() => _selectedTopic = topic),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            if (_repo.documents.isEmpty)
              EmptyStateView(
                icon: Icons.folder_copy_outlined,
                title: 'Your Research Corpus Is Empty',
                description:
                    'Upload a telecommunications journal PDF to start your research corpus.',
                actionLabel: 'Upload First PDF',
                onAction: () => Navigator.pushNamed(context, '/upload'),
              )
            else if (filteredDocs.isEmpty)
              EmptyStateView(
                icon: Icons.filter_alt_off_outlined,
                title: 'No Manuscripts in "$_selectedTopic"',
                description:
                    'No analyzed papers currently match this topic cluster.',
                actionLabel: 'Show All Topics',
                onAction: () => setState(() => _selectedTopic = 'All Topics'),
              )
            else
              Column(
                children: filteredDocs
                    .map((doc) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _buildDocumentRow(context, doc),
                        ))
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLibraryTab(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filters = ['All', 'Analyzed', 'Saved'];

    final docs = _repo.documents.where((doc) {
      final matchesFilter = switch (_libraryFilter) {
        'Analyzed' => doc.status == DocumentStatus.analyzed,
        'Saved' => doc.isBookmarked,
        _ => true,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      final haystack = [
        doc.title,
        doc.authors,
        doc.category,
        doc.venueYear,
        doc.result.algorithmMethod ?? '',
        doc.result.datasetTestbed ?? '',
        doc.result.subTopic,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();

    if (_librarySort == 'Title') {
      docs.sort((a, b) => a.title.compareTo(b.title));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: ResponsiveViewport(
        maxWidth: 980,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Corpus Library',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Search by title, author, algorithm, or testbed across your analyzed papers.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sinkronkan Library',
                  onPressed: _repo.loading
                      ? null
                      : () => _repo.loadLibrary(widget.api),
                  icon: const Icon(Icons.sync_rounded),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/upload'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add PDF'),
                ),
              ],
            ),
            if (_repo.loading) const LinearProgressIndicator(),
            if (_repo.loadError case final message?)
              Row(
                children: [
                  Expanded(child: Text(message)),
                  TextButton(
                    onPressed: () => _repo.loadLibrary(widget.api),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            const SizedBox(height: 16),

            // Search Bar
            TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText:
                    'Search e.g. "LoRaWAN", "Beamforming", "NYUSIM", "3GPP"...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Status Filters + Sort Selector
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: filters.map((f) {
                    final selected = _libraryFilter == f;
                    return ChoiceChip(
                      label: Text(f),
                      selected: selected,
                      selectedColor: AppColors.primaryFixed,
                      backgroundColor: AppColors.surfaceContainerLowest,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                      ),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.outlineVariant,
                      ),
                      onSelected: (_) => setState(() => _libraryFilter = f),
                    );
                  }).toList(),
                ),
                PopupMenuButton<String>(
                  initialValue: _librarySort,
                  onSelected: (v) => setState(() => _librarySort = v),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sort_rounded, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Sort: $_librarySort',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'Recent', child: Text('Sort: Recent')),
                    PopupMenuItem(
                        value: 'Title', child: Text('Sort: Title A–Z')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (docs.isEmpty)
              EmptyStateView(
                icon: Icons.search_off_rounded,
                title: _repo.documents.isEmpty
                    ? 'Library Is Currently Empty'
                    : 'No Matching Manuscripts',
                description: _repo.documents.isEmpty
                    ? 'Upload a PDF paper to populate your library.'
                    : 'Try clearing your search query or switching the status filter back to "All".',
                actionLabel: _repo.documents.isEmpty
                    ? 'Upload PDF'
                    : 'Reset Search & Filters',
                onAction: () {
                  if (_repo.documents.isEmpty) {
                    Navigator.pushNamed(context, '/upload');
                  } else {
                    _searchCtrl.clear();
                    setState(() => _libraryFilter = 'All');
                  }
                },
              )
            else
              Column(
                children: docs
                    .map(
                      (doc) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildDocumentRow(
                          context,
                          doc,
                          showDelete: true,
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileTab(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: ResponsiveViewport(
        maxWidth: 980,
        child: LayoutBuilder(
          builder: (context, box) {
            final sideBySide = box.maxWidth >= 720;
            const team = DevelopmentTeamCard();
            const about = AboutCard();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Researcher Profile & Diagnostics',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Manage your account, check backend connectivity, and learn about Articomm.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                AccountCard(
                  account: widget.clerkAccount,
                  signingOut: _signingOut,
                  onSignOut: _confirmSignOut,
                ),
                if (widget.showFastApiConnection) ...[
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'FastAPI ML Pipeline Connection'),
                  const SizedBox(height: 8),
                  _buildBackendCard(context),
                ],
                const SizedBox(height: 20),
                if (sideBySide)
                  const IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: team),
                        SizedBox(width: 16),
                        Expanded(child: about),
                      ],
                    ),
                  )
                else ...const [team, SizedBox(height: 16), about],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackendCard(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Configured API Endpoint',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ApiConstants.baseUrl,
                      style: AppTheme.monoStyle(
                        fontSize: 12.5,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_backendOnline != null)
                StatusBadge(
                  label: _backendOnline! ? 'HTTP 200 Online' : 'Unreachable',
                  tone: _backendOnline! ? BadgeTone.success : BadgeTone.warning,
                ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _checkingHealth ? null : _pingBackend,
            icon: _checkingHealth
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.network_check_rounded, size: 18),
            label: Text(
              _checkingHealth
                  ? 'Checking /health...'
                  : 'Test FastAPI /health Connection',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentRow(
    BuildContext context,
    JournalDocument doc, {
    bool showDelete = false,
  }) {
    return SurfaceCard(
      onTap: () => _openDocument(doc),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.picture_as_pdf_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  doc.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (doc.errorMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    doc.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(label: doc.category, tone: BadgeTone.success),
                    Text(
                      doc.timeLabel,
                      style: AppTheme.monoStyle(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: doc.isBookmarked ? 'Saved' : 'Save paper',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  doc.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 20,
                  color: doc.isBookmarked
                      ? AppColors.primary
                      : AppColors.onSurfaceVariant,
                ),
                onPressed: () => _toggleBookmark(doc),
              ),
              if (showDelete)
                IconButton(
                  tooltip: 'Remove from Library',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: AppColors.outline,
                  ),
                  onPressed: () => _deleteDocument(doc),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TelemetryTile extends StatelessWidget {
  final (String, String, VoidCallback) data;

  const _TelemetryTile({required this.data});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: data.$3,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  data.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const Icon(
                Icons.north_east_rounded,
                size: 14,
                color: AppColors.outline,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data.$2,
            style: AppTheme.tabularStyle(
              fontSize: 22,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
