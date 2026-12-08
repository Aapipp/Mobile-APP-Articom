import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../core/widgets/similar_articles_section.dart';
import '../data/workspace_repository.dart';
import '../models/analysis_result_model.dart';
import '../services/api_service.dart';

class AnalysisResultScreen extends StatelessWidget {
  final AnalysisResultModel result;

  final ApiService api;
  final bool showProcessingMetadata;

  const AnalysisResultScreen({
    super.key,
    required this.result,
    required this.api,
    this.showProcessingMetadata = false,
  });

  String _formatSummaryReport() {
    return [
      'Articomm • Resume Artikel',
      if (result.authors != null) result.authors!,
      '${result.filename} (${result.fileSizeMb.toStringAsFixed(2)} MB)',
      result.modelName,
      for (final (label, value) in result.resumeSections)
        '$label\n${value ?? 'Tidak disebutkan dalam artikel.'}',
    ].join('\n\n');
  }

  String _formatBibTex() {
    String escape(String value) => value
        .replaceAll(r'\', r'\textbackslash{}')
        .replaceAll('{', r'\{')
        .replaceAll('}', r'\}');
    final slug = result.title
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.isNotEmpty)
        .take(4)
        .join('-');
    return [
      '@article{${slug.isEmpty ? 'articomm' : slug},',
      '  title = {${escape(result.title)}},',
      if (result.authors != null) '  author = {${escape(result.authors!)}},',
      if (result.sourceDoi != null) '  doi = {${escape(result.sourceDoi!)}},',
      '}',
    ].join('\n');
  }

  Future<void> _copyText(
      BuildContext context, String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin ke clipboard')),
    );
  }

  Future<void> _exportReport(BuildContext context) async {
    final summary = _formatSummaryReport();
    try {
      await Share.share(summary, subject: 'Articomm — ${result.title}');
    } catch (_) {
      if (!context.mounted) return;
      await _copyText(context, 'Ringkasan analisis', summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = WorkspaceRepository.instance;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final document = repo.document(result.id);
        final isSaved = document?.isBookmarked ?? false;

        return Scaffold(
          backgroundColor: AppColors.surface,
          appBar: AppBar(
            title: const Text('Analysis Dossier'),
            actions: [
              IconButton(
                tooltip: isSaved ? 'Remove from Saved' : 'Save to Library',
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isSaved ? AppColors.primary : AppColors.onSurface,
                ),
                onPressed: document == null
                    ? null
                    : () async {
                        final String message;
                        try {
                          final nowSaved =
                              await repo.toggleBookmark(api, result.id);
                          message = nowSaved
                              ? 'Paper disimpan ke koleksi Saved di Library.'
                              : 'Paper dihapus dari koleksi Saved.';
                        } on ApiFailure catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(error.message)),
                            );
                          }
                          return;
                        }
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(message)));
                      },
              ),
              IconButton(
                tooltip: 'Copy BibTeX Citation',
                icon: const Icon(Icons.format_quote_rounded),
                onPressed: () =>
                    _copyText(context, 'Sitasi BibTeX', _formatBibTex()),
              ),
              IconButton(
                tooltip: 'Export / Share Summary',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () => _exportReport(context),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 860;

                return SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: ResponsiveViewport(
                    maxWidth: 1080,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildDossierHeader(context),
                        const SizedBox(height: 18),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: _buildResume(context)),
                              const SizedBox(width: 20),
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildClassificationPanel(context),
                                    if (result.crossReferenceEnabled) ...[
                                      const SizedBox(height: 20),
                                      _buildRecommendations(),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _buildResume(context),
                          const SizedBox(height: 20),
                          _buildClassificationPanel(context),
                          if (result.crossReferenceEnabled) ...[
                            const SizedBox(height: 20),
                            _buildRecommendations(),
                          ],
                        ],
                        const SizedBox(height: 24),
                        _buildFooterActions(context),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildDossierHeader(BuildContext context) {
    return SurfaceCard(
      elevated: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showProcessingMetadata) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label:
                      'Processed in ${result.processingTimeSec.toStringAsFixed(1)}s',
                  tone: BadgeTone.success,
                  icon: Icons.bolt_rounded,
                ),
                StatusBadge(
                  label: result.modelName,
                  tone: BadgeTone.primary,
                ),
                Text(
                  '${result.filename} • ${result.fileSizeMb.toStringAsFixed(2)} MB',
                  style: AppTheme.monoStyle(fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Text(
            result.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (result.authors != null) ...[
            const SizedBox(height: 8),
            Text(result.authors!,
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }

  Widget _buildRecommendations() => SimilarArticlesSection(
        api: api,
        title: result.title,
        abstractText: result.abstractText,
        sourceDoi: result.sourceDoi,
        savedBatch:
            WorkspaceRepository.instance.document(result.id)?.recommendations,
        onFetched: WorkspaceRepository.instance.document(result.id) == null
            ? null
            : (batch) => WorkspaceRepository.instance
                .saveRecommendations(api, result.id, batch),
      );

  Widget _buildClassificationPanel(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Klasifikasi Topik'),
          const SizedBox(height: 12),
          Text('Kategori', style: theme.bodySmall),
          const SizedBox(height: 6),
          StatusBadge(label: result.category, tone: BadgeTone.primary),
          const SizedBox(height: 14),
          Text('Sub-topik', style: theme.bodySmall),
          const SizedBox(height: 4),
          Text(result.subTopic, style: theme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildResume(BuildContext context) =>
      ResumeAccordion(sections: result.resumeSections);
  Widget _buildFooterActions(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        OutlinedButton.icon(
          onPressed: () => Navigator.pushReplacementNamed(context, '/upload'),
          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
          label: const Text('Analyze Another Paper'),
        ),
        ElevatedButton.icon(
          onPressed: () => _exportReport(context),
          icon: const Icon(Icons.ios_share_rounded, size: 18),
          label: const Text('Export Dossier Summary'),
        ),
        TextButton.icon(
          onPressed: () =>
              Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false),
          icon: const Icon(Icons.home_outlined, size: 18),
          label: const Text('Back to Workspace'),
        ),
      ],
    );
  }
}

/// Eight-section resume as an expandable accordion inside a single surface.
class ResumeAccordion extends StatefulWidget {
  const ResumeAccordion({super.key, required this.sections});

  final List<(String, String?)> sections;

  @override
  State<ResumeAccordion> createState() => _ResumeAccordionState();
}

class _ResumeAccordionState extends State<ResumeAccordion> {
  final Set<int> _open = {0};

  bool get _allOpen => _open.length == widget.sections.length;

  void _toggle(int index) => setState(() {
        if (!_open.remove(index)) _open.add(index);
      });

  void _toggleAll() => setState(() {
        if (_allOpen) {
          _open.clear();
        } else {
          _open.addAll(List.generate(widget.sections.length, (i) => i));
        }
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Resume Artikel', style: theme.titleMedium),
                ),
                TextButton(
                  onPressed: _toggleAll,
                  child: Text(_allOpen ? 'Collapse all' : 'Expand all'),
                ),
              ],
            ),
          ),
          for (var i = 0; i < widget.sections.length; i++) ...[
            const Divider(height: 1),
            _AccordionItem(
              index: i + 1,
              label: widget.sections[i].$1,
              value: widget.sections[i].$2,
              open: _open.contains(i),
              onToggle: () => _toggle(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccordionItem extends StatelessWidget {
  const _AccordionItem({
    required this.index,
    required this.label,
    required this.value,
    required this.open,
    required this.onToggle,
  });

  final int index;
  final String label;
  final String? value;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final missing = value == null || value!.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        '$index',
                        style: AppTheme.monoStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    Expanded(child: Text(label, style: theme.titleSmall)),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(40, 0, 16, 16),
                  child: SelectableText(
                    missing ? 'Tidak disebutkan dalam artikel.' : value!,
                    style: missing
                        ? theme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          )
                        : theme.bodyMedium,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
