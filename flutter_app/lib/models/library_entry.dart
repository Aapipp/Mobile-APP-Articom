import 'analysis_result_model.dart';
import 'recommendation_model.dart';

class LibraryEntry {
  const LibraryEntry({
    required this.result,
    required this.analyzedAt,
    required this.isBookmarked,
    this.recommendations,
  });

  final AnalysisResultModel result;
  final DateTime analyzedAt;
  final bool isBookmarked;
  final RecommendationBatch? recommendations;

  factory LibraryEntry.fromJson(Map<String, dynamic> json) {
    final recommendations = json['recommendations'] as Map<String, dynamic>?;
    return LibraryEntry(
      result: AnalysisResultModel.fromJson(json,
          crossReference: json['cross_reference_enabled'] as bool),
      analyzedAt: DateTime.parse(json['analyzed_at'] as String),
      isBookmarked: json['is_bookmarked'] as bool,
      recommendations: recommendations == null
          ? null
          : RecommendationBatch.fromJson(recommendations),
    );
  }
}
