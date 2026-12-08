import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../models/analysis_result_model.dart';
import '../models/recommendation_model.dart';

class ApiService {
  /// Web- and Android-compatible multipart upload using PDF bytes (no dart:io dependency).
  Future<AnalysisResultModel> analyzeJournal({
    required Uint8List pdfBytes,
    required String fileName,
    required bool deepNlpExtraction,
    required bool crossReference,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(ApiConstants.analyzeEndpoint),
    );
    request.fields['deep_nlp_extraction'] = deepNlpExtraction.toString();
    request.fields['cross_reference'] = crossReference.toString();
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        pdfBytes,
        filename: fileName,
      ),
    );

    final streamedResponse = await request.send().timeout(
          const Duration(seconds: 12),
        );
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return AnalysisResultModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } else {
      throw Exception(
        'Server mengembalikan status ${response.statusCode}.',
      );
    }
  }

  /// Queries OpenAlex + Semantic Scholar via backend `/api/v1/recommendations`.
  /// Provider names, similarity scores, and technical errors stay in team debug logs only.
  Future<RecommendationBatch> fetchRecommendations({
    required String title,
    String? abstractText,
    String? sourceDoi,
    int maxResults = 5,
  }) async {
    final res = await http
        .post(
          Uri.parse(ApiConstants.recommendationsEndpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'title': title.trim(),
            'abstract': abstractText?.trim(),
            'source_doi': sourceDoi?.trim(),
            'max_results': maxResults.clamp(1, 5),
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      debugPrint(
        '[Articomm Team Log] Recommendations HTTP ${res.statusCode}: ${res.body}',
      );
      throw Exception('HTTP ${res.statusCode}');
    }

    final batch = RecommendationBatch.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
    debugPrint(
      '[Articomm Team Log] Recommendations sources=${batch.sourcesStatus} '
      'errors=${batch.errors} ranked=${batch.items.map((e) => '${e.provider}:${e.linkType}:${e.similarityScore}').toList()}',
    );
    return batch;
  }

  Future<bool> checkBackendHealth() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiConstants.baseUrl}/health'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
