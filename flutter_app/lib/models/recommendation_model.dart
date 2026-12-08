class RecommendedArticle {
  final String title;
  final String url;

  // Team-log-only metadata (never exposed on user-facing UI)
  final String linkType;
  final String provider;
  final double similarityScore;
  final int? year;
  final List<String> authors;

  const RecommendedArticle({
    required this.title,
    required this.url,
    required this.linkType,
    required this.provider,
    required this.similarityScore,
    this.year,
    this.authors = const [],
  });

  factory RecommendedArticle.fromJson(Map<String, dynamic> json) {
    return RecommendedArticle(
      title: json['title'] as String,
      url: json['url'] as String,
      linkType: json['link_type'] as String,
      provider: json['provider'] as String,
      similarityScore: (json['similarity_score'] as num).toDouble(),
      year: json['year'] as int?,
      authors: (json['authors'] as List?)?.cast<String>() ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'link_type': linkType,
        'provider': provider,
        'similarity_score': similarityScore,
        'year': year,
        'authors': authors,
      };
}

class RecommendationBatch {
  final List<RecommendedArticle> items;
  final bool partialFailure;
  final Map<String, String> sourcesStatus;
  final Map<String, String> errors;
  final String embeddingModel;
  final double processingTimeSec;
  final int embeddedTexts;

  const RecommendationBatch({
    required this.items,
    required this.partialFailure,
    required this.sourcesStatus,
    required this.errors,
    this.embeddingModel = '',
    this.processingTimeSec = 0,
    this.embeddedTexts = 0,
  });

  factory RecommendationBatch.fromJson(Map<String, dynamic> json) {
    final rawList = (json['recommendations'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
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
      embeddingModel: json['embedding_model'] as String? ?? '',
      processingTimeSec: (json['processing_time_sec'] as num?)?.toDouble() ?? 0,
      embeddedTexts: json['embedded_texts'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'recommendations': items.map((item) => item.toJson()).toList(),
        'partial_failure': partialFailure,
        'sources_status': sourcesStatus,
        'errors': errors,
        'embedding_model': embeddingModel,
        'processing_time_sec': processingTimeSec,
        'embedded_texts': embeddedTexts,
      };
}
