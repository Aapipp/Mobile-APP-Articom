class SimilarPaper {
  final String title;
  final String source;
  final int year;
  final double similarityScore;
  final String abstractExcerpt;
  final List<String> sharedKeywords;

  const SimilarPaper({
    required this.title,
    required this.source,
    required this.year,
    required this.similarityScore,
    this.abstractExcerpt =
        'Evaluates spectral efficiency, channel estimation overhead, and link-level reliability under realistic 3GPP propagation channels.',
    this.sharedKeywords = const ['Channel Modeling', 'Spectral Efficiency', 'SNR'],
  });

  factory SimilarPaper.fromJson(Map<String, dynamic> json) {
    final kwRaw = json['shared_keywords'];
    final keywords = kwRaw is List
        ? kwRaw.map((e) => e.toString()).toList()
        : const <String>['Telecom NLP', 'SBERT Embedding', 'Signal Processing'];

    return SimilarPaper(
      title: json['title']?.toString() ?? 'Untitled Related Paper',
      source: json['source']?.toString() ?? 'IEEE Xplore',
      year: (json['year'] as num?)?.toInt() ?? 2024,
      similarityScore: ((json['similarity_score'] as num?) ?? 0.0).toDouble(),
      abstractExcerpt: json['abstract_excerpt']?.toString() ??
          'Demonstrates semantic alignment in methodology, propagation modeling, and system-level evaluation metrics within telecommunications literature.',
      sharedKeywords: keywords,
    );
  }
}

class AnalysisResultModel {
  final String id;
  final double processingTimeSec;
  final String title;
  final String authors;
  final String filename;
  final double fileSizeMb;
  final String modelName;
  final String category;
  final String subTopic;
  final double confidence;
  final String researchTopic;
  final String mainObjective;
  final String algorithmMethod;
  final String datasetTestbed;
  final String evaluationMetrics;
  final List<SimilarPaper> similarPapers;
  final bool deepNlpEnabled;
  final bool crossReferenceEnabled;

  const AnalysisResultModel({
    this.id = 'doc-default',
    required this.processingTimeSec,
    required this.title,
    required this.authors,
    required this.filename,
    required this.fileSizeMb,
    required this.modelName,
    required this.category,
    required this.subTopic,
    required this.confidence,
    required this.researchTopic,
    required this.mainObjective,
    required this.algorithmMethod,
    required this.datasetTestbed,
    required this.evaluationMetrics,
    required this.similarPapers,
    this.deepNlpEnabled = true,
    this.crossReferenceEnabled = true,
  });

  factory AnalysisResultModel.fromJson(Map<String, dynamic> json) {
    final meta = (json['metadata'] as Map<String, dynamic>?) ?? {};
    final cls = (json['classification'] as Map<String, dynamic>?) ?? {};
    final ext = (json['extractions'] as Map<String, dynamic>?) ?? {};
    final sims = (json['similar_papers'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SimilarPaper.fromJson)
        .toList();

    return AnalysisResultModel(
      id: json['id']?.toString() ?? 'doc-${DateTime.now().millisecondsSinceEpoch}',
      processingTimeSec: ((json['processing_time_sec'] as num?) ?? 1.8).toDouble(),
      title: meta['title']?.toString() ?? 'Untitled Paper',
      authors: meta['authors']?.toString() ?? 'Unknown Authors',
      filename: meta['filename']?.toString() ?? 'document.pdf',
      fileSizeMb: ((meta['file_size_mb'] as num?) ?? 1.0).toDouble(),
      modelName: cls['model']?.toString() ?? 'SciBERT + SBERT',
      category: cls['category']?.toString() ?? 'Wireless Communications',
      subTopic: cls['sub_topic']?.toString() ?? 'General Telecommunications',
      confidence: ((cls['confidence'] as num?) ?? 0.88).toDouble(),
      researchTopic: ext['research_topic']?.toString() ?? '-',
      mainObjective: ext['main_objective']?.toString() ?? '-',
      algorithmMethod: ext['algorithm_method']?.toString() ?? '-',
      datasetTestbed: ext['dataset_testbed']?.toString() ?? '-',
      evaluationMetrics: ext['evaluation_metrics']?.toString() ?? '-',
      similarPapers: sims,
    );
  }
}
