class AnalysisResultModel {
  const AnalysisResultModel({
    required this.id,
    required this.processingTimeSec,
    required this.title,
    required this.authors,
    required this.filename,
    required this.fileSizeMb,
    required this.modelName,
    required this.category,
    required this.subTopic,
    required this.shortSummary,
    required this.mainObjective,
    required this.algorithmMethod,
    required this.datasetTestbed,
    required this.keyResults,
    required this.conclusionAndLimitations,
    required this.abstractText,
    required this.sourceDoi,
    this.crossReferenceEnabled = true,
  });

  final String id;
  final double processingTimeSec;
  final String title;
  final String? authors;
  final String filename;
  final double fileSizeMb;
  final String modelName;
  final String category;
  final String subTopic;
  final String shortSummary;
  final String mainObjective;
  final String? algorithmMethod;
  final String? datasetTestbed;
  final String? keyResults;
  final String? conclusionAndLimitations;
  final String? abstractText;
  final String? sourceDoi;
  final bool crossReferenceEnabled;

  List<(String, String?)> get resumeSections => [
        ('Judul', title),
        ('Ringkasan Singkat', shortSummary),
        ('Topik', '$category • $subTopic'),
        ('Masalah dan Tujuan', mainObjective),
        ('Metode', algorithmMethod),
        ('Data dan Pengujian', datasetTestbed),
        ('Hasil Utama', keyResults),
        ('Kesimpulan dan Batasan', conclusionAndLimitations),
      ];

  factory AnalysisResultModel.fromJson(
    Map<String, dynamic> json, {
    bool crossReference = true,
  }) {
    final meta = json['metadata'] as Map<String, dynamic>;
    final cls = json['classification'] as Map<String, dynamic>;
    final resume = json['resume'] as Map<String, dynamic>;

    return AnalysisResultModel(
      id: json['id'] as String? ??
          'doc-${DateTime.now().microsecondsSinceEpoch}',
      processingTimeSec: (json['processing_time_sec'] as num).toDouble(),
      title: resume['title'] as String,
      authors: meta['authors'] as String?,
      filename: meta['filename'] as String,
      fileSizeMb: (meta['file_size_mb'] as num).toDouble(),
      modelName: cls['model'] as String,
      category: cls['category'] as String,
      subTopic: resume['topic'] as String,
      shortSummary: resume['short_summary'] as String,
      mainObjective: resume['problem_and_objective'] as String,
      algorithmMethod: resume['method'] as String?,
      datasetTestbed: resume['data_and_testing'] as String?,
      keyResults: resume['key_results'] as String?,
      conclusionAndLimitations: resume['conclusion_and_limitations'] as String?,
      abstractText: meta['abstract'] as String?,
      sourceDoi: meta['doi'] as String?,
      crossReferenceEnabled: crossReference,
    );
  }

  Map<String, dynamic> toLibraryJson() => {
        'id': id,
        'processing_time_sec': processingTimeSec,
        'cross_reference_enabled': crossReferenceEnabled,
        'metadata': {
          'title': title,
          'authors': authors,
          'filename': filename,
          'file_size_mb': fileSizeMb,
          'abstract': abstractText,
          'doi': sourceDoi,
        },
        'classification': {
          'model': modelName,
          'category': category,
          'sub_topic': subTopic,
        },
        'resume': {
          'title': title,
          'short_summary': shortSummary,
          'topic': subTopic,
          'problem_and_objective': mainObjective,
          'method': algorithmMethod,
          'data_and_testing': datasetTestbed,
          'key_results': keyResults,
          'conclusion_and_limitations': conclusionAndLimitations,
        },
      };
}
