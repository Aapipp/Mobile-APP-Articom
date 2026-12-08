class RecommendedArticle {
  final String title;
  final String url;

  // Team-log-only metadata (never exposed on user-facing UI)
  final String linkType;
  final String provider;
  final double similarityScore;

  const RecommendedArticle({
    required this.title,
    required this.url,
    required this.linkType,
    required this.provider,
    required this.similarityScore,
  });

  factory RecommendedArticle.fromJson(Map<String, dynamic> json) {
    return RecommendedArticle(
      title: json['title']?.toString() ?? 'Untitled Article',
      url: json['url']?.toString() ?? '',
      linkType: json['link_type']?.toString() ?? 'article_page',
      provider: json['provider']?.toString() ?? 'unknown',
      similarityScore: ((json['similarity_score'] as num?) ?? 0.0).toDouble(),
    );
  }
}

class RecommendationBatch {
  final List<RecommendedArticle> items;
  final bool partialFailure;
  final Map<String, String> sourcesStatus;
  final Map<String, String> errors;

  const RecommendationBatch({
    required this.items,
    required this.partialFailure,
    required this.sourcesStatus,
    required this.errors,
  });

  factory RecommendationBatch.fromJson(Map<String, dynamic> json) {
    final rawList = (json['recommendations'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(RecommendedArticle.fromJson)
        .where((item) => item.url.isNotEmpty)
        .take(5)
        .toList();

    final statusRaw = (json['sources_status'] as Map<String, dynamic>?) ?? {};
    final errorsRaw = (json['errors'] as Map<String, dynamic>?) ?? {};

    return RecommendationBatch(
      items: rawList,
      partialFailure: json['partial_failure'] == true,
      sourcesStatus: statusRaw.map((k, v) => MapEntry(k, v.toString())),
      errors: errorsRaw.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}
