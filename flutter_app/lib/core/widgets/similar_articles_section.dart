import 'package:flutter/material.dart';
import '../../models/recommendation_model.dart';
import '../../services/api_service.dart';
import '../theme/app_colors.dart';
import '../utils/external_link_opener.dart';
import 'articomm_design.dart';

/// Displays at most 5 clickable similar-article titles fetched asynchronously.
/// Keeps provider names, similarity scores, and technical error details strictly
/// in debug team logs (`debugPrint`).
class SimilarArticlesSection extends StatefulWidget {
  final String title;
  final String? abstractText;
  final String? sourceDoi;
  final bool autoFetch;

  const SimilarArticlesSection({
    super.key,
    required this.title,
    this.abstractText,
    this.sourceDoi,
    this.autoFetch = true,
  });

  @override
  State<SimilarArticlesSection> createState() => _SimilarArticlesSectionState();
}

class _SimilarArticlesSectionState extends State<SimilarArticlesSection> {
  final _api = ApiService();

  bool _loading = false;
  bool _hasError = false;
  bool _hasFetched = false;
  List<RecommendedArticle> _items = const [];
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    if (widget.autoFetch && _hasValidInput) {
      _loadRecommendations();
    }
  }

  @override
  void didUpdateWidget(covariant SimilarArticlesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoFetch &&
        (oldWidget.title != widget.title ||
            oldWidget.abstractText != widget.abstractText ||
            oldWidget.sourceDoi != widget.sourceDoi) &&
        _hasValidInput) {
      _loadRecommendations();
    }
  }

  bool get _hasValidInput =>
      widget.title.trim().isNotEmpty ||
      (widget.abstractText ?? '').trim().isNotEmpty;

  Future<void> _loadRecommendations() async {
    if (!_hasValidInput) return;
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _hasError = false;
    });

    try {
      final batch = await _api.fetchRecommendations(
        title: widget.title,
        abstractText: widget.abstractText,
        sourceDoi: widget.sourceDoi,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _items = batch.items.take(5).toList();
        _hasFetched = true;
        _loading = false;
      });
    } catch (e) {
      debugPrint('[Articomm Team Log] SimilarArticlesSection error: $e');
      if (!mounted || token != _requestToken) return;
      setState(() {
        _hasError = true;
        _hasFetched = true;
        _loading = false;
      });
    }
  }

  Future<void> _handleOpenArticle(RecommendedArticle article) async {
    final opened = await openExternalLink(article.url);
    if (!mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka tautan artikel di perangkat ini.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Artikel Mirip'),
        const SizedBox(height: 8),
        if (_loading)
          SurfaceCard(
            backgroundColor: AppColors.surfaceContainerLow,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Mencari artikel mirip…',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const SkeletonBlock(height: 40),
                const SizedBox(height: 8),
                const SkeletonBlock(height: 40),
              ],
            ),
          )
        else if (_hasError)
          SurfaceCard(
            backgroundColor: AppColors.surfaceContainerLowest,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 20,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Rekomendasi artikel mirip belum dapat dimuat.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _loadRecommendations,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          )
        else if (_hasFetched && _items.isEmpty)
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Belum ditemukan artikel mirip yang sesuai.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < _items.length; i++) ...[
                  if (i > 0) const Divider(),
                  InkWell(
                    onTap: () => _handleOpenArticle(_items[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.article_outlined,
                            size: 19,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _items[i].title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: AppColors.primary,
                                    decoration: TextDecoration.underline,
                                    decorationColor:
                                        AppColors.primary.withValues(alpha: 0.45),
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Icon(
                            Icons.open_in_new_rounded,
                            size: 17,
                            color: AppColors.onSurfaceVariant,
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
    );
  }
}
