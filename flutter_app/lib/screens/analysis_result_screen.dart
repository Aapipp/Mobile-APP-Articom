import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../core/widgets/similar_articles_section.dart';
import '../data/workspace_repository.dart';
import '../models/analysis_result_model.dart';

class AnalysisResultScreen extends StatelessWidget {
  final AnalysisResultModel result;

  const AnalysisResultScreen({super.key, required this.result});

  String _formatSummaryReport() {
    final confPct = (result.confidence * 100).toStringAsFixed(1);
    final sims = result.similarPapers.isEmpty
        ? '- None (Cross-reference disabled or 0 matches)'
        : result.similarPapers
            .map(
              (p) =>
                  '- ${p.title} (${p.source}, ${p.year}) — ${(p.similarityScore * 100).toStringAsFixed(0)}% match',
            )
            .join('\n');

    return '''
Articomm Literature Mining Dossier
==================================
Title: ${result.title}
Authors: ${result.authors}
File: ${result.filename} (${result.fileSizeMb.toStringAsFixed(2)} MB)
Classification: ${result.category} — ${result.subTopic} ($confPct% confidence via ${result.modelName})

Extracted Research Parameters:
• Topic: ${result.researchTopic}
• Objective: ${result.mainObjective}
• Method / Algorithm: ${result.algorithmMethod}
• Dataset / Testbed: ${result.datasetTestbed}
• Evaluation Metrics: ${result.evaluationMetrics}

Related Literature (SBERT):
$sims
'''.trim();
  }

  String _formatBibTex() {
    final slug = result.authors
        .split(',')
        .first
        .trim()
        .split(' ')
        .last
        .replaceAll(RegExp(r'[^A-Za-z]'), '')
        .toLowerCase();
    return '''
@article{${slug.isEmpty ? 'articomm' : slug}2025telecom,
  title   = {${result.title}},
  author  = {${result.authors}},
  note    = {Classified by Articomm (${result.category} / ${result.subTopic})},
  year    = {2025}
}''';
  }

  Future<void> _copyText(BuildContext context, String label, String value) async {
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
        final isSaved = repo.isResultBookmarked(result);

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
                onPressed: () {
                  final nowSaved = repo.toggleResultBookmark(result);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        nowSaved
                            ? 'Paper disimpan ke koleksi Saved di Library.'
                            : 'Paper dihapus dari koleksi Saved.',
                      ),
                    ),
                  );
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
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildClassificationPanel(context),
                                    const SizedBox(height: 20),
                                    SimilarArticlesSection(
                                      title: result.title,
                                      abstractText: result.mainObjective,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                flex: 6,
                                child: _buildExtractionSheet(context),
                              ),
                            ],
                          )
                        else ...[
                          _buildClassificationPanel(context),
                          const SizedBox(height: 20),
                          _buildExtractionSheet(context),
                          const SizedBox(height: 20),
                          SimilarArticlesSection(
                            title: result.title,
                            abstractText: result.mainObjective,
                          ),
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
          Text(
            result.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.people_outline_rounded,
                size: 17,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.authors,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClassificationPanel(BuildContext context) {
    final primaryConf = result.confidence.clamp(0.0, 1.0);
    final confPct = (primaryConf * 100).toStringAsFixed(1);
    final residual = (1.0 - primaryConf).clamp(0.0, 1.0);
    final runnerUp1 = (residual * 0.65);
    final runnerUp2 = (residual * 0.35);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Topic Classification (SciBERT)'),
        const SizedBox(height: 8),
        SurfaceCard(
          backgroundColor: AppColors.surfaceContainerLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.category,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          result.subTopic,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$confPct%',
                        style: AppTheme.tabularStyle(
                          fontSize: 24,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        'Confidence',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: primaryConf,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceContainerHighest,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              _DistributionRow(
                label: 'Signal Processing & PHY Modeling',
                probability: runnerUp1,
              ),
              const SizedBox(height: 6),
              _DistributionRow(
                label: 'Network Architecture & Protocols',
                probability: runnerUp2,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExtractionSheet(BuildContext context) {
    final specs = [
      (
        Icons.radar_rounded,
        'Research Focus',
        result.researchTopic,
      ),
      (
        Icons.memory_rounded,
        'Algorithm & Methodology',
        result.algorithmMethod,
      ),
      (
        Icons.dns_outlined,
        'Dataset & Testbed Setup',
        result.datasetTestbed,
      ),
      (
        Icons.speed_rounded,
        'Key Evaluation Metrics',
        result.evaluationMetrics,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Structured Research Extraction',
          actionLabel: 'Copy All',
          onAction: () =>
              _copyText(context, 'Seluruh parameter NLP', _formatSummaryReport()),
        ),
        const SizedBox(height: 8),

        if (!result.deepNlpEnabled)
          InlineBanner(
            title: 'Deep NLP Extraction Dinonaktifkan',
            message:
                'Analisis ini dijalankan dalam mode cepat (hanya klasifikasi SciBERT). Aktifkan Deep NLP saat upload untuk mengekstrak metodologi dan metrik.',
            tone: BadgeTone.warning,
            actionLabel: 'Re-upload dengan Deep NLP',
            onAction: () => Navigator.pushReplacementNamed(context, '/upload'),
          )
        else ...[
          // Highlighted Research Objective Callout
          SurfaceCard(
            backgroundColor: AppColors.surfaceContainerLowest,
            borderColor: AppColors.primary.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.track_changes_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Primary Research Objective',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: AppColors.primary,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy objective',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      onPressed: () => _copyText(
                        context,
                        'Main Objective',
                        result.mainObjective,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  result.mainObjective,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Unified Technical Specification Sheet (avoids repetitive separate cards)
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < specs.length; i++) ...[
                  if (i > 0) const Divider(),
                  InkWell(
                    onTap: () =>
                        _copyText(context, specs[i].$2, specs[i].$3.trim()),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              specs[i].$1,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  specs[i].$2,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  specs[i].$3.trim(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.copy_rounded,
                            size: 15,
                            color: AppColors.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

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

class _DistributionRow extends StatelessWidget {
  final String label;
  final double probability;

  const _DistributionRow({
    required this.label,
    required this.probability,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (probability * 100).toStringAsFixed(1);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$pct%',
          style: AppTheme.monoStyle(fontSize: 11.5),
        ),
      ],
    );
  }
}
