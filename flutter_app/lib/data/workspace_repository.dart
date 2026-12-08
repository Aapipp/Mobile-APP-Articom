import 'package:flutter/foundation.dart';
import '../models/analysis_result_model.dart';
import '../models/library_entry.dart';
import '../models/recommendation_model.dart';
import '../services/api_service.dart';

enum DocumentStatus { analyzed, processing, failed }

class JournalDocument {
  const JournalDocument(this.entry);

  final LibraryEntry entry;
  AnalysisResultModel get result => entry.result;
  RecommendationBatch? get recommendations => entry.recommendations;
  String get id => result.id;
  String get title => result.title;
  String get authors => result.authors ?? '';
  String get category => result.category;
  String get venueYear => result.subTopic;
  DateTime get analyzedAt => entry.analyzedAt;
  String get timeLabel => analyzedAt.toLocal().toString().split(' ').first;
  bool get isBookmarked => entry.isBookmarked;
  DocumentStatus get status => DocumentStatus.analyzed;
  String? get errorMessage => null;

  String get subtitle => [authors.trim(), venueYear.trim()]
      .where((part) => part.isNotEmpty)
      .join(' • ');
}

class WorkspaceRepository extends ChangeNotifier {
  WorkspaceRepository();

  static final WorkspaceRepository instance = WorkspaceRepository();
  final List<JournalDocument> _documents = [];
  final Set<String> _bookmarkUpdates = {};
  String? _owner;
  int _session = 0;
  int _revision = 0;
  bool loading = false;
  String? loadError;

  List<JournalDocument> get documents => List.unmodifiable(_documents);
  int get totalDocuments => _documents.length;
  int get analyzedCount => totalDocuments;
  int get bookmarkedCount => _documents.where((d) => d.isBookmarked).length;
  int get uniqueTopicsCount => _documents.map((d) => d.category).toSet().length;

  JournalDocument? document(String id) {
    for (final doc in _documents) {
      if (doc.id == id) return doc;
    }
    return null;
  }

  void setClerkWorkspaceOwner(String? accountId) {
    if (_owner == accountId) return;
    _owner = accountId;
    _session++;
    _documents.clear();
    _bookmarkUpdates.clear();
    loading = false;
    loadError = null;
  }

  Future<void> loadLibrary(ApiService api) async {
    if (_owner == null || loading) return;
    final session = _session;
    final revision = _revision;
    var refresh = false;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final entries = await api.listLibrary();
      if (session != _session) return;
      refresh = revision != _revision;
      if (!refresh) {
        _documents
          ..clear()
          ..addAll(entries.map(JournalDocument.new));
      }
    } catch (error) {
      if (session == _session) {
        loadError = error is ApiFailure
            ? error.message
            : 'Gagal memuat Library. Coba lagi.';
      }
    } finally {
      if (session == _session) {
        loading = false;
        notifyListeners();
      }
    }
    if (refresh && session == _session) await loadLibrary(api);
  }

  Future<AnalysisResultModel> saveAnalysis(
      ApiService api, AnalysisResultModel result) async {
    final session = _activeSession();
    final entry = await api.saveLibrary(result);
    _checkSession(session);
    _apply(entry);
    return entry.result;
  }

  Future<bool> toggleBookmark(ApiService api, String id) async {
    final session = _activeSession();
    final existing = _requireDocument(id);
    if (!_bookmarkUpdates.add(id)) return existing.isBookmarked;
    try {
      final updated = await api
          .updateLibrary(id, {'is_bookmarked': !existing.isBookmarked});
      _checkSession(session);
      final current = document(id);
      if (current != null) {
        _apply(LibraryEntry(
          result: current.result,
          analyzedAt: current.analyzedAt,
          isBookmarked: updated.isBookmarked,
          recommendations: current.recommendations,
        ));
      }
      return updated.isBookmarked;
    } finally {
      if (session == _session) _bookmarkUpdates.remove(id);
    }
  }

  Future<void> saveRecommendations(
      ApiService api, String id, RecommendationBatch batch) async {
    final session = _activeSession();
    _requireDocument(id);
    final updated =
        await api.updateLibrary(id, {'recommendations': batch.toJson()});
    _checkSession(session);
    final current = document(id);
    if (current != null) {
      _apply(LibraryEntry(
        result: current.result,
        analyzedAt: current.analyzedAt,
        isBookmarked: current.isBookmarked,
        recommendations: updated.recommendations,
      ));
    }
  }

  Future<void> deleteDocument(ApiService api, String id) async {
    final session = _activeSession();
    await api.deleteLibrary(id);
    _checkSession(session);
    _documents.removeWhere((doc) => doc.id == id);
    _revision++;
    notifyListeners();
  }

  int _activeSession() {
    if (_owner == null) throw const ApiFailure('Sesi Clerk tidak tersedia.');
    return _session;
  }

  void _checkSession(int session) {
    if (session != _session) {
      throw const ApiFailure('Sesi Clerk sudah berubah.');
    }
  }

  JournalDocument _requireDocument(String id) =>
      document(id) ??
      (throw const ApiFailure('Jurnal tidak ditemukan di Library.'));

  void _apply(LibraryEntry entry) {
    final index = _documents.indexWhere((doc) => doc.id == entry.result.id);
    if (index == -1) {
      _documents.insert(0, JournalDocument(entry));
    } else {
      _documents[index] = JournalDocument(entry);
    }
    _revision++;
    notifyListeners();
  }
}
