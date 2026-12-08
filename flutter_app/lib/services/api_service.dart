import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../models/analysis_result_model.dart';
import '../models/library_entry.dart';
import '../models/recommendation_model.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class ApiService {
  ApiService({this.getToken, http.Client Function()? createClient})
      : _createClient = createClient ?? http.Client.new;

  final http.Client Function() _createClient;
  final Future<String?> Function()? getToken;

  Future<AnalysisResultModel> analyzeJournal({
    required Uint8List pdfBytes,
    required String fileName,
    required bool crossReference,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(ApiConstants.analyzeEndpoint),
    )..files.add(
        http.MultipartFile.fromBytes('file', pdfBytes, filename: fileName));

    return _send(
      request,
      const Duration(seconds: 90),
      (body) => AnalysisResultModel.fromJson(body as Map<String, dynamic>,
          crossReference: crossReference),
    );
  }

  Future<RecommendationBatch> fetchRecommendations({
    required String title,
    String? abstractText,
    String? sourceDoi,
    int maxResults = 5,
  }) {
    final request = http.Request(
      'POST',
      Uri.parse(ApiConstants.recommendationsEndpoint),
    )
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({
        'title': title.trim(),
        'abstract': abstractText?.trim(),
        'source_doi': sourceDoi?.trim(),
        'max_results': maxResults.clamp(1, 5),
      });
    return _send(request, const Duration(seconds: 60),
        (body) => RecommendationBatch.fromJson(body as Map<String, dynamic>));
  }

  Future<List<LibraryEntry>> listLibrary() async {
    const pageSize = 50;
    final entries = <LibraryEntry>[];
    for (var offset = 0;; offset += pageSize) {
      final page = await _libraryRequest(
        'GET',
        (body) => (body as List)
            .cast<Map<String, dynamic>>()
            .map(LibraryEntry.fromJson)
            .toList(),
        query: {'limit': '$pageSize', 'offset': '$offset'},
      );
      entries.addAll(page);
      if (page.length < pageSize) return entries;
    }
  }

  Future<LibraryEntry> saveLibrary(AnalysisResultModel result) =>
      _libraryRequest('POST', _decodeEntry, body: result.toLibraryJson());

  Future<LibraryEntry> updateLibrary(String id, Map<String, dynamic> changes) =>
      _libraryRequest('PATCH', _decodeEntry, id: id, body: changes);

  Future<void> deleteLibrary(String id) =>
      _libraryRequest('DELETE', (_) {}, id: id);

  LibraryEntry _decodeEntry(Object? body) =>
      LibraryEntry.fromJson(body as Map<String, dynamic>);

  Future<T> _libraryRequest<T>(
    String method,
    T Function(Object?) decode, {
    String? id,
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) {
    final suffix = id == null ? '' : '/${Uri.encodeComponent(id)}';
    final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/library$suffix')
        .replace(queryParameters: query);
    final request = http.Request(method, uri);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _send(request, const Duration(seconds: 15), decode);
  }

  Future<T> _send<T>(
    http.BaseRequest request,
    Duration timeout,
    T Function(Object?) decode,
  ) async {
    final token = await _requireToken();
    request.headers['Authorization'] = 'Bearer $token';
    request.followRedirects = false;
    final client = _createClient();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String? detail;
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body is Map && body['detail'] is String) {
            detail = body['detail'] as String;
          }
        } on FormatException {
          // A non-JSON gateway error still has a useful HTTP status.
        }
        throw ApiFailure(
            detail ?? 'Backend mengembalikan HTTP ${response.statusCode}.');
      }
      return decode(response.statusCode == 204
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes)));
    } on TimeoutException {
      throw const ApiFailure('Backend melewati batas waktu respons.');
    } on http.ClientException {
      throw const ApiFailure('Tidak dapat terhubung ke backend Articomm.');
    } on FormatException {
      throw const ApiFailure('Format respons backend Articomm tidak valid.');
    } on TypeError {
      throw const ApiFailure('Format respons backend Articomm tidak valid.');
    } finally {
      client.close();
    }
  }

  Future<String> _requireToken() async {
    final String? token;
    try {
      token = await getToken?.call().timeout(const Duration(seconds: 10));
    } catch (_) {
      throw const ApiFailure('Sesi Clerk tidak dapat diperiksa. Coba lagi.');
    }
    if (token == null || token.isEmpty) {
      throw const ApiFailure('Sesi Clerk tidak tersedia. Silakan masuk ulang.');
    }
    return token;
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
