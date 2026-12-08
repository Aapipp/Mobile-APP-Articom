import 'package:flutter/material.dart';
import '../core/constants/api_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../data/workspace_repository.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'upload_journal_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final int initialTab;

  const HomeDashboardScreen({super.key, this.initialTab = 0});

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final _repo = WorkspaceRepository.instance;
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  late int _navIndex;
  String _selectedTopic = 'All Topics';
  String _libraryFilter = 'All'; // All, Analyzed, Saved, Processing, Failed
  String _librarySort = 'Recent'; // Recent, Confidence, Title
  String? _busyDocId;
  bool? _backendOnline;
  bool _checkingHealth = false;

  static const List<String> _topics = [
    'All Topics',
    '5G/6G & MIMO',
    'IoT & LoRaWAN',
    'Satellite NTN',
    'Optical Systems',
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

  Future<void> _openOrProcessDocument(JournalDocument doc) async {
    if (doc.status == DocumentStatus.analyzed && doc.result != null) {
      Navigator.pushNamed(context, '/analysis-result', arguments: doc.result);
      return;
    }

    setState(() => _busyDocId = doc.id);
    final generated = await _repo.retryOrCompleteDocument(doc.id);
    if (!mounted) return;
    setState(() => _busyDocId = null);

    if (generated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Analisis selesai untuk "${doc.title}"'),
          action: SnackBarAction(
            label: 'Buka Hasil',
            textColor: AppColors.primaryFixedDim,
            onPressed: () {
              Navigator.pushNamed(
                context,
                '/analysis-result',
                arguments: generated,
              );
            },
          ),
        ),
      );
    }
  }

  void _deleteWithUndo(JournalDocument doc) {
    final removed = _repo.removeDocument(doc.id);
    if (removed == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Menghapus "${doc.title}"'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppColors.primaryFixedDim,
          onPressed: () => _repo.restoreDocument(removed.$1, removed.$2),
        ),
      ),
    );
  }

  Future<void> _pingBackend() async {
    setState(() => _checkingHealth = true);
    final ok = await ApiService().checkBackendHealth();
    if (!mounted) return;
    setState(() {
      _backendOnline = ok;
      _checkingHealth = false;
    });
  }

  Future<void> _confirmSignOut() async {
    await AuthService().signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final useRail = constraints.maxWidth >= 860;
            final tabTitles = ['Workspace', 'Corpus Library', 'Analyze PDF', 'Researcher Profile'];

            return Scaffold(
              backgroundColor: AppColors.surface,
              appBar: AppBar(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.hub_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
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
                  PopupMenuButton<WorkspaceViewMode>(
                    tooltip: 'UI State Preview (Normal / Loading / Empty / Error)',
                    icon: Icon(
                      Icons.tune_rounded,
                      color: _repo.viewMode == WorkspaceViewMode.normal
                          ? AppColors.onSurface
                          : AppColors.primary,
                    ),
                    onSelected: _repo.setViewMode,
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: WorkspaceViewMode.normal,
                        child: Text('State: Populated Corpus (Default)'),
                      ),
                      PopupMenuItem(
                        value: WorkspaceViewMode.loading,
                        child: Text('State: Skeleton Loading'),
                      ),
                      PopupMenuItem(
                        value: WorkspaceViewMode.empty,
                        child: Text('State: Empty Workspace'),
                      ),
                      PopupMenuItem(
                        value: WorkspaceViewMode.error,
                        child: Text('State: Sync Error Banner'),
                      ),
                    ],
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
                          const UploadJournalBody(),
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
    final mode = _repo.viewMode;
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
                      '${_greeting()}, ${_repo.activeUserName}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_repo.affiliation} • SciBERT & SBERT Workspace',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                StatusBadge(
                  label: _repo.isDemoSession
                      ? 'Demo Session Active'
                      : 'Workspace Synced',
                  tone: _repo.isDemoSession
                      ? BadgeTone.primary
                      : BadgeTone.success,
                  icon: Icons.verified_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Mode: Error Banner
            if (mode == WorkspaceViewMode.error) ...[
              InlineBanner(
                title: 'Sinkronisasi Korpus Tertunda',
                message:
                    'Tidak dapat memuat pembaruan riwayat dari layanan cloud. Data cache lokal tetap aman dan siap diakses.',
                tone: BadgeTone.error,
                actionLabel: 'Pulihkan Koneksi',
                onAction: () => _repo.setViewMode(WorkspaceViewMode.normal),
              ),
              const SizedBox(height: 16),
            ],

            // Mode: Loading Skeletons
            if (mode == WorkspaceViewMode.loading) ...[
              const SkeletonBlock(height: 148, borderRadius: 16),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: SkeletonBlock(height: 76)),
                  SizedBox(width: 10),
                  Expanded(child: SkeletonBlock(height: 76)),
                  SizedBox(width: 10),
                  Expanded(child: SkeletonBlock(height: 76)),
                ],
              ),
              const SizedBox(height: 20),
              const SkeletonBlock(height: 74),
              const SizedBox(height: 10),
              const SkeletonBlock(height: 74),
              const SizedBox(height: 10),
              const SkeletonBlock(height: 74),
            ] else ...[
              // Primary Action Banner
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF003DA5), AppColors.primaryContainer],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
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
                        'Extract research objectives, channel/testbed setups, evaluation metrics, and top SBERT semantic matches from any PDF paper.',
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
                        OutlinedButton.icon(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            '/analysis-result',
                            arguments: _repo.fallbackResult,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                          icon: const Icon(Icons.analytics_outlined, size: 18),
                          label: const Text('Inspect Sample Dossier'),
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
                  final avgPct =
                      '${(_repo.averageConfidence * 100).toStringAsFixed(1)}%';
                  final items = [
                    (
                      'Corpus Papers',
                      mode == WorkspaceViewMode.empty
                          ? '0'
                          : '${_repo.totalDocuments}',
                      () => _jumpToLibrary(filter: 'All'),
                    ),
                    (
                      'Analyzed',
                      mode == WorkspaceViewMode.empty
                          ? '0'
                          : '${_repo.analyzedCount}',
                      () => _jumpToLibrary(filter: 'Analyzed'),
                    ),
                    (
                      'Saved Papers',
                      mode == WorkspaceViewMode.empty
                          ? '0'
                          : '${_repo.bookmarkedCount}',
                      () => _jumpToLibrary(filter: 'Saved'),
                    ),
                    (
                      'Mean Confidence',
                      mode == WorkspaceViewMode.empty ? '—' : avgPct,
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
                        onSelected: (_) =>
                            setState(() => _selectedTopic = topic),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),

              if (mode == WorkspaceViewMode.empty || _repo.documents.isEmpty)
                EmptyStateView(
                  icon: Icons.folder_copy_outlined,
                  title: 'Your Research Corpus Is Empty',
                  description:
                      'Upload a telecommunications PDF journal or load the pre-configured IEEE/arXiv sample corpus to explore classifications.',
                  actionLabel: 'Upload First PDF',
                  onAction: () => Navigator.pushNamed(context, '/upload'),
                  secondaryLabel: 'Load Sample Corpus',
                  onSecondaryAction: _repo.resetMockCorpus,
                )
              else if (filteredDocs.isEmpty)
                EmptyStateView(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'No Manuscripts in "$_selectedTopic"',
                  description:
                      'No analyzed papers currently match this topic cluster.',
                  actionLabel: 'Show All Topics',
                  onAction: () =>
                      setState(() => _selectedTopic = 'All Topics'),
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
          ],
        ),
      ),
    );
  }

  Widget _buildLibraryTab(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filters = ['All', 'Analyzed', 'Saved', 'Processing', 'Failed'];

    var docs = _repo.viewMode == WorkspaceViewMode.empty
        ? <JournalDocument>[]
        : _repo.documents.where((doc) {
            final matchesFilter = switch (_libraryFilter) {
              'Analyzed' => doc.status == DocumentStatus.analyzed,
              'Saved' => doc.isBookmarked,
              'Processing' => doc.status == DocumentStatus.processing,
              'Failed' => doc.status == DocumentStatus.failed,
              _ => true,
            };
            if (!matchesFilter) return false;
            if (query.isEmpty) return true;
            final haystack = [
              doc.title,
              doc.authors,
              doc.category,
              doc.venueYear,
              doc.result?.algorithmMethod ?? '',
              doc.result?.datasetTestbed ?? '',
              doc.result?.subTopic ?? '',
            ].join(' ').toLowerCase();
            return haystack.contains(query);
          }).toList();

    if (_librarySort == 'Confidence') {
      docs.sort(
        (a, b) => (b.result?.confidence ?? 0).compareTo(a.result?.confidence ?? 0),
      );
    } else if (_librarySort == 'Title') {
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
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/upload'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add PDF'),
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
                hintText: 'Search e.g. "LoRaWAN", "Beamforming", "NYUSIM", "3GPP"...',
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
                      value: 'Confidence',
                      child: Text('Sort: Highest Confidence'),
                    ),
                    PopupMenuItem(value: 'Title', child: Text('Sort: Title A–Z')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (docs.isEmpty)
              EmptyStateView(
                icon: Icons.search_off_rounded,
                title: _repo.viewMode == WorkspaceViewMode.empty ||
                        _repo.documents.isEmpty
                    ? 'Library Is Currently Empty'
                    : 'No Matching Manuscripts',
                description: _repo.viewMode == WorkspaceViewMode.empty ||
                        _repo.documents.isEmpty
                    ? 'Load the sample telecommunications corpus or upload a PDF paper to populate your library.'
                    : 'Try clearing your search query or switching the status filter back to "All".',
                actionLabel: _repo.viewMode == WorkspaceViewMode.empty ||
                        _repo.documents.isEmpty
                    ? 'Restore Sample Corpus'
                    : 'Reset Search & Filters',
                onAction: () {
                  if (_repo.viewMode == WorkspaceViewMode.empty ||
                      _repo.documents.isEmpty) {
                    _repo.resetMockCorpus();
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
    final initials = _repo.activeUserName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: ResponsiveViewport(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Researcher Profile & Diagnostics',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Manage your session credentials, FastAPI backend connectivity, and UI test states.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),

            // Identity Card
            SurfaceCard(
              elevated: true,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primaryFixed,
                    child: Text(
                      initials.isEmpty ? 'AR' : initials,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _repo.activeUserName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _repo.activeUserEmail,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StatusBadge(
                              label: _repo.affiliation,
                              tone: BadgeTone.neutral,
                            ),
                            StatusBadge(
                              label: _repo.isDemoSession
                                  ? 'Demo Workspace'
                                  : 'Firebase Auth',
                              tone: BadgeTone.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionHeader(title: 'FastAPI ML Pipeline Connection'),
            const SizedBox(height: 8),
            SurfaceCard(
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
                          label: _backendOnline!
                              ? 'HTTP 200 Online'
                              : 'Unreachable',
                          tone: _backendOnline!
                              ? BadgeTone.success
                              : BadgeTone.warning,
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
                  const SizedBox(height: 12),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Automatic Local Simulation Fallback',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Keep PDF analysis interactive when FastAPI server is not running.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _repo.offlinePipelineFallback,
                    onChanged: _repo.setOfflinePipelineFallback,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionHeader(title: 'UI Resilience & State Simulator'),
            const SizedBox(height: 8),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Switch workspace state to verify loading skeletons, empty states, and error recovery banners.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in const [
                        (WorkspaceViewMode.normal, 'Populated Data'),
                        (WorkspaceViewMode.loading, 'Loading Skeleton'),
                        (WorkspaceViewMode.empty, 'Empty State'),
                        (WorkspaceViewMode.error, 'Error Banner'),
                      ])
                        ChoiceChip(
                          label: Text(entry.$2),
                          selected: _repo.viewMode == entry.$1,
                          selectedColor: AppColors.primaryFixed,
                          onSelected: (_) => _repo.setViewMode(entry.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () {
                      _repo.resetMockCorpus();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Korpus contoh berhasil di-reset ke kondisi awal.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Restore Default 5-Paper Telecom Corpus'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: _confirmSignOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign Out of Workspace'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentRow(
    BuildContext context,
    JournalDocument doc, {
    bool showDelete = false,
  }) {
    final isBusy = _busyDocId == doc.id;
    final (badgeText, badgeTone) = switch (doc.status) {
      DocumentStatus.analyzed => (
          doc.result != null
              ? '${(doc.result!.confidence * 100).toStringAsFixed(0)}% • ${doc.category}'
              : 'Analyzed',
          BadgeTone.success
        ),
      DocumentStatus.processing => ('Queued — Tap to Run', BadgeTone.primary),
      DocumentStatus.failed => ('Failed — Tap to Retry', BadgeTone.error),
    };

    return SurfaceCard(
      onTap: isBusy ? null : () => _openOrProcessDocument(doc),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: doc.status == DocumentStatus.failed
                  ? AppColors.errorContainer
                  : AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(11),
            ),
            child: isBusy
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    doc.status == DocumentStatus.failed
                        ? Icons.sync_problem_rounded
                        : Icons.picture_as_pdf_rounded,
                    color: doc.status == DocumentStatus.failed
                        ? AppColors.error
                        : AppColors.primary,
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
                  '${doc.authors} • ${doc.venueYear}',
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
                    StatusBadge(label: badgeText, tone: badgeTone),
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
                onPressed: () => _repo.toggleBookmark(doc.id),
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
                  onPressed: () => _deleteWithUndo(doc),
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
