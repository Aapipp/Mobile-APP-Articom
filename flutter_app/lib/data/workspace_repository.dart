import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/analysis_result_model.dart';

enum WorkspaceViewMode { normal, loading, empty, error }

enum DocumentStatus { analyzed, processing, failed }

class JournalDocument {
  final String id;
  final String title;
  final String authors;
  final String category;
  final String venueYear;
  final String timeLabel;
  final DocumentStatus status;
  final bool isBookmarked;
  final String? errorMessage;
  final AnalysisResultModel? result;

  const JournalDocument({
    required this.id,
    required this.title,
    required this.authors,
    required this.category,
    required this.venueYear,
    required this.timeLabel,
    required this.status,
    this.isBookmarked = false,
    this.errorMessage,
    this.result,
  });

  JournalDocument copyWith({
    DocumentStatus? status,
    bool? isBookmarked,
    String? timeLabel,
    String? errorMessage,
    AnalysisResultModel? result,
  }) {
    return JournalDocument(
      id: id,
      title: title,
      authors: authors,
      category: category,
      venueYear: venueYear,
      timeLabel: timeLabel ?? this.timeLabel,
      status: status ?? this.status,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      errorMessage: errorMessage,
      result: result ?? this.result,
    );
  }
}

class SamplePaperPreset {
  final String id;
  final String shortLabel;
  final String fileName;
  final double fileSizeMb;
  final AnalysisResultModel template;

  const SamplePaperPreset({
    required this.id,
    required this.shortLabel,
    required this.fileName,
    required this.fileSizeMb,
    required this.template,
  });
}

class WorkspaceRepository extends ChangeNotifier {
  WorkspaceRepository._() {
    _documents = _buildInitialCorpus();
  }

  static final WorkspaceRepository instance = WorkspaceRepository._();

  late List<JournalDocument> _documents;
  WorkspaceViewMode _viewMode = WorkspaceViewMode.normal;
  bool _offlinePipelineFallback = true;

  bool _isDemoSession = false;
  String _demoUserName = 'Ahmad Afif';
  String _demoUserEmail = 'researcher@telecom-lab.ac.id';
  String _demoAffiliation = 'Wireless & RF Systems Lab';

  List<JournalDocument> get documents => List.unmodifiable(_documents);
  WorkspaceViewMode get viewMode => _viewMode;
  bool get offlinePipelineFallback => _offlinePipelineFallback;
  bool get isDemoSession => _isDemoSession;
  String get affiliation => _demoAffiliation;

  User? get _firebaseUser {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  bool get hasActiveSession => _firebaseUser != null || _isDemoSession;

  /// Deterministic bounded session check so Splash never stalls on Web or cold boot.
  Future<bool> checkActiveSession() async {
    if (_isDemoSession || _firebaseUser != null) {
      return true;
    }
    try {
      final user = await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(milliseconds: 600));
      return user != null || _isDemoSession;
    } catch (_) {
      return _isDemoSession || _firebaseUser != null;
    }
  }

  String get activeUserName {
    final fbName = _firebaseUser?.displayName?.trim();
    if (fbName != null && fbName.isNotEmpty) return fbName;
    if (_isDemoSession) return _demoUserName;
    final fbEmail = _firebaseUser?.email;
    if (fbEmail != null && fbEmail.contains('@')) {
      return fbEmail.split('@').first;
    }
    return 'Researcher';
  }

  String get activeUserEmail {
    final fbEmail = _firebaseUser?.email;
    if (fbEmail != null && fbEmail.isNotEmpty) return fbEmail;
    return _demoUserEmail;
  }

  int get totalDocuments => _documents.length;

  int get analyzedCount =>
      _documents.where((d) => d.status == DocumentStatus.analyzed).length;

  int get bookmarkedCount => _documents.where((d) => d.isBookmarked).length;

  int get uniqueTopicsCount =>
      _documents.map((d) => d.category).toSet().length;

  double get averageConfidence {
    final analyzed = _documents
        .where((d) => d.status == DocumentStatus.analyzed && d.result != null)
        .toList();
    if (analyzed.isEmpty) return 0.0;
    final sum = analyzed.fold<double>(
      0.0,
      (acc, item) => acc + item.result!.confidence,
    );
    return sum / analyzed.length;
  }

  AnalysisResultModel get fallbackResult =>
      _documents.firstWhere((d) => d.result != null).result!;

  void setViewMode(WorkspaceViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setOfflinePipelineFallback(bool enabled) {
    _offlinePipelineFallback = enabled;
    notifyListeners();
  }

  void startDemoSession({
    String? name,
    String? email,
    String? affiliation,
  }) {
    _isDemoSession = true;
    if (name != null && name.trim().isNotEmpty) {
      _demoUserName = name.trim();
    }
    if (email != null && email.trim().isNotEmpty) {
      _demoUserEmail = email.trim();
    }
    if (affiliation != null && affiliation.trim().isNotEmpty) {
      _demoAffiliation = affiliation.trim();
    }
    notifyListeners();
  }

  void clearSession() {
    _isDemoSession = false;
    notifyListeners();
  }

  void toggleBookmark(String docId) {
    final idx = _documents.indexWhere((d) => d.id == docId);
    if (idx == -1) return;
    _documents[idx] = _documents[idx].copyWith(
      isBookmarked: !_documents[idx].isBookmarked,
    );
    notifyListeners();
  }

  bool isResultBookmarked(AnalysisResultModel target) {
    final match = _documents.where(
      (d) => d.id == target.id || d.title == target.title,
    );
    if (match.isEmpty) return false;
    return match.first.isBookmarked;
  }

  bool toggleResultBookmark(AnalysisResultModel target) {
    final idx = _documents.indexWhere(
      (d) => d.id == target.id || d.title == target.title,
    );
    if (idx != -1) {
      final nextState = !_documents[idx].isBookmarked;
      _documents[idx] = _documents[idx].copyWith(isBookmarked: nextState);
      notifyListeners();
      return nextState;
    }
    final newDoc = JournalDocument(
      id: target.id,
      title: target.title,
      authors: target.authors,
      category: target.category,
      venueYear: '${target.subTopic} • 2026',
      timeLabel: 'Just now',
      status: DocumentStatus.analyzed,
      isBookmarked: true,
      result: target,
    );
    _documents.insert(0, newDoc);
    notifyListeners();
    return true;
  }

  void addAnalyzedDocument(AnalysisResultModel result) {
    final existingIdx = _documents.indexWhere(
      (d) => d.id == result.id || d.filenameMatch(result.filename),
    );
    final entry = JournalDocument(
      id: result.id,
      title: result.title,
      authors: result.authors,
      category: result.category,
      venueYear: '${result.subTopic} • Just analyzed',
      timeLabel: 'Just now',
      status: DocumentStatus.analyzed,
      isBookmarked: existingIdx != -1 ? _documents[existingIdx].isBookmarked : false,
      result: result,
    );
    if (existingIdx != -1) {
      _documents[existingIdx] = entry;
    } else {
      _documents.insert(0, entry);
    }
    if (_viewMode == WorkspaceViewMode.empty) {
      _viewMode = WorkspaceViewMode.normal;
    }
    notifyListeners();
  }

  (int, JournalDocument)? removeDocument(String id) {
    final idx = _documents.indexWhere((d) => d.id == id);
    if (idx == -1) return null;
    final removed = _documents.removeAt(idx);
    notifyListeners();
    return (idx, removed);
  }

  void restoreDocument(int index, JournalDocument doc) {
    final safeIdx = index.clamp(0, _documents.length);
    _documents.insert(safeIdx, doc);
    notifyListeners();
  }

  Future<AnalysisResultModel?> retryOrCompleteDocument(String id) async {
    final idx = _documents.indexWhere((d) => d.id == id);
    if (idx == -1) return null;
    final current = _documents[idx];
    _documents[idx] = current.copyWith(
      status: DocumentStatus.processing,
      timeLabel: 'Running pipeline...',
      errorMessage: null,
    );
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 900));

    final generated = current.result ??
        buildSyntheticResult(
          fileName: '${current.id}.pdf',
          fileSizeMb: 3.18,
          deepNlp: true,
          crossRef: true,
          overrideTitle: current.title,
          overrideAuthors: current.authors,
          overrideCategory: current.category,
        );

    final updatedIdx = _documents.indexWhere((d) => d.id == id);
    if (updatedIdx != -1) {
      _documents[updatedIdx] = _documents[updatedIdx].copyWith(
        status: DocumentStatus.analyzed,
        timeLabel: 'Completed just now',
        errorMessage: null,
        result: generated,
      );
      notifyListeners();
    }
    return generated;
  }

  void resetMockCorpus() {
    _documents = _buildInitialCorpus();
    _viewMode = WorkspaceViewMode.normal;
    notifyListeners();
  }

  static const List<SamplePaperPreset> samplePresets = [
    SamplePaperPreset(
      id: 'sample-6g-mimo',
      shortLabel: '6G Sub-THz MIMO',
      fileName: 'IEEE_JSAC_6G_SubTHz_Hybrid_Beamforming.pdf',
      fileSizeMb: 3.42,
      template: _paper6gMimo,
    ),
    SamplePaperPreset(
      id: 'sample-lorawan-adr',
      shortLabel: 'LoRaWAN Urban ADR',
      fileName: 'LoRaWAN_Dense_Gateway_ADR_Optimization.pdf',
      fileSizeMb: 2.15,
      template: _paperLoraWan,
    ),
    SamplePaperPreset(
      id: 'sample-optical-dsp',
      shortLabel: '800G Optical DSP',
      fileName: 'JLT_800G_Coherent_Probabilistic_Shaping.pdf',
      fileSizeMb: 4.08,
      template: _paperOptical800g,
    ),
  ];

  AnalysisResultModel buildSyntheticResult({
    required String fileName,
    required double fileSizeMb,
    required bool deepNlp,
    required bool crossRef,
    SamplePaperPreset? preset,
    String? overrideTitle,
    String? overrideAuthors,
    String? overrideCategory,
  }) {
    final base = preset?.template ?? _inferTemplateFromFilename(fileName);
    final cleanTitle = overrideTitle ??
        (preset != null
            ? base.title
            : _humanizeFilename(fileName, fallback: base.title));

    return AnalysisResultModel(
      id: 'doc-${DateTime.now().millisecondsSinceEpoch}',
      processingTimeSec: deepNlp && crossRef ? 1.9 : 1.1,
      title: cleanTitle,
      authors: overrideAuthors ?? base.authors,
      filename: fileName,
      fileSizeMb: fileSizeMb,
      modelName: crossRef ? 'SciBERT + SBERT v2.4' : 'SciBERT Classifier v2.4',
      category: overrideCategory ?? base.category,
      subTopic: base.subTopic,
      confidence: base.confidence,
      researchTopic: deepNlp ? base.researchTopic : 'Deep NLP extraction disabled for this run.',
      mainObjective: deepNlp ? base.mainObjective : 'Enable Deep NLP Extraction to parse research objectives.',
      algorithmMethod: deepNlp ? base.algorithmMethod : 'Skipped (pipeline fast mode)',
      datasetTestbed: deepNlp ? base.datasetTestbed : 'Skipped (pipeline fast mode)',
      evaluationMetrics: deepNlp ? base.evaluationMetrics : 'Skipped (pipeline fast mode)',
      similarPapers: crossRef ? base.similarPapers : const [],
      deepNlpEnabled: deepNlp,
      crossReferenceEnabled: crossRef,
    );
  }

  static AnalysisResultModel _inferTemplateFromFilename(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('lora') || lower.contains('iot') || lower.contains('lpwan')) {
      return _paperLoraWan;
    }
    if (lower.contains('optic') || lower.contains('fiber') || lower.contains('wdm')) {
      return _paperOptical800g;
    }
    if (lower.contains('leo') || lower.contains('sat') || lower.contains('ntn')) {
      return _paperLeoNtn;
    }
    return _paper6gMimo;
  }

  static String _humanizeFilename(String fileName, {required String fallback}) {
    final withoutExt = fileName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
    final cleaned = withoutExt
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length < 6) return fallback;
    return cleaned;
  }

  static const AnalysisResultModel _paper6gMimo = AnalysisResultModel(
    id: 'doc-6g-mimo',
    processingTimeSec: 1.7,
    title: 'Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems',
    authors: 'R. Pratama, L. Chen, M. Al-Mansoor, K. Watanabe',
    filename: 'IEEE_JSAC_6G_SubTHz_Hybrid_Beamforming.pdf',
    fileSizeMb: 3.42,
    modelName: 'SciBERT + SBERT v2.4',
    category: '5G/6G & MIMO',
    subTopic: 'Sub-THz Hybrid Precoding & Beam Squint Mitigation',
    confidence: 0.964,
    researchTopic: 'Wideband hybrid precoding and true-time-delay (TTD) beamfocusing at 140 GHz.',
    mainObjective:
        'Minimize beam squint loss across 8 GHz contiguous bandwidth while keeping RF chain power consumption under 1.8 W.',
    algorithmMethod:
        ' Manifold-optimized alternating minimization coupled with 2-bit phase-shifter codebook and sparse TTD routing.',
    datasetTestbed:
        'NYUSIM 3GPP TR 38.901 indoor hotspot channel traces (140 GHz, 256×16 UPA, 10,000 Monte Carlo realizations).',
    evaluationMetrics:
        'Spectral Efficiency (34.8 bps/Hz at 10 dB SNR), Energy Efficiency (+41.2% vs OMP), NMSE (-23.4 dB).',
    similarPapers: [
      SimilarPaper(
        title: 'True-Time-Delay Hybrid Precoding for Terahertz Ultra-Massive MIMO',
        source: 'IEEE Trans. Wireless Commun.',
        year: 2024,
        similarityScore: 0.93,
        abstractExcerpt:
            'Addresses wideband beam split in THz arrays via grouped TTD networks and low-complexity convex relaxation.',
        sharedKeywords: ['Sub-THz', 'Beam Squint', 'TTD Array', 'Spectral Efficiency'],
      ),
      SimilarPaper(
        title: 'Low-Resolution Codebook Design for 3GPP Rel-19 ExtremeMIMO',
        source: 'arXiv:2408.11902 [eess.SP]',
        year: 2025,
        similarityScore: 0.88,
        abstractExcerpt:
            'Benchmarks discrete phase-shifter quantization losses in dense urban microcells.',
        sharedKeywords: ['Quantized Phase', '3GPP Rel-19', 'Hybrid Precoding'],
      ),
      SimilarPaper(
        title: 'Near-Field Spherical-Wave Channel Estimation in XL-MIMO',
        source: 'IEEE JSAC (S2ORC)',
        year: 2024,
        similarityScore: 0.82,
        abstractExcerpt:
            'Formulates polar-domain compressive sensing for radiative near-field user localization and beamforming.',
        sharedKeywords: ['XL-MIMO', 'Polar Domain', 'NMSE'],
      ),
    ],
  );

  static const AnalysisResultModel _paperLoraWan = AnalysisResultModel(
    id: 'doc-lorawan',
    processingTimeSec: 1.5,
    title: 'Packet Collision & ADR Optimization in Dense Urban LoRaWAN Gateways',
    authors: 'A. Nugroho, S. Hartono, D. Kusuma',
    filename: 'LoRaWAN_Dense_Gateway_ADR_Optimization.pdf',
    fileSizeMb: 2.15,
    modelName: 'SciBERT + SBERT v2.4',
    category: 'IoT & LoRaWAN',
    subTopic: 'LPWAN MAC Layer & Adaptive Data Rate (SF7–SF12)',
    confidence: 0.938,
    researchTopic: 'Capture-effect-aware Spreading Factor (SF) allocation and transmit power control.',
    mainObjective:
        'Improve packet delivery ratio (PDR) and battery lifetime for 5,000+ co-located Class-A end-nodes under Rayleigh shadowing.',
    algorithmMethod:
        'Collision-Aware Gradient ADR (CAG-ADR) with multi-gateway SNR aggregation and duty-cycle fairness constraint.',
    datasetTestbed:
        'NS-3 LoRaWAN module + 14-day empirical RSSI/SNR telemetry from 4 campus 923 MHz AS923 gateways.',
    evaluationMetrics:
        'Packet Delivery Ratio (91.6% vs 74.2% standard ADR), Energy per Delivered Payload (18.4 mJ), Jain Fairness (0.94).',
    similarPapers: [
      SimilarPaper(
        title: 'Exploiting Inter-SF Imperfect Orthogonality in High-Density LoRa Networks',
        source: 'IEEE Internet of Things Journal',
        year: 2024,
        similarityScore: 0.91,
        abstractExcerpt:
            'Models co-SF and inter-SF SIR thresholds to optimize spreading factor assignments in multi-gateway deployments.',
        sharedKeywords: ['LoRaWAN', 'Spreading Factor', 'PDR', 'AS923'],
      ),
      SimilarPaper(
        title: 'Reinforcement Learning Assisted ADR for Mobile LPWAN Sensors',
        source: 'arXiv:2402.07419 [cs.NI]',
        year: 2024,
        similarityScore: 0.85,
        abstractExcerpt:
            'Applies lightweight contextual bandits at the network server to track rapid path-loss fluctuations.',
        sharedKeywords: ['Adaptive Data Rate', 'NS-3', 'Energy per Bit'],
      ),
    ],
  );

  static const AnalysisResultModel _paperLeoNtn = AnalysisResultModel(
    id: 'doc-leo-ntn',
    processingTimeSec: 2.1,
    title: 'Graph-Guided Handover Minimization in 3GPP Rel-18 LEO Non-Terrestrial Networks',
    authors: 'H. Park, F. Santoso, E. Lindqvist',
    filename: '3GPP_Rel18_LEO_NTN_Conditional_Handover.pdf',
    fileSizeMb: 2.89,
    modelName: 'SciBERT + SBERT v2.4',
    category: 'Satellite NTN',
    subTopic: 'LEO Ephemeris Conditional Handover (CHO) & Doppler Compensation',
    confidence: 0.912,
    researchTopic: 'Predictive beam-to-beam and inter-satellite handover triggering at Ka-band.',
    mainObjective:
        'Reduce ping-pong handovers and radio link failures (RLF) caused by 7.56 km/s orbital velocity.',
    algorithmMethod:
        'Time-Expanded Bipartite Graph Matching combined with ephemeris-assisted RSRP/elevation angle thresholds.',
    datasetTestbed:
        'System-level 5G-NTN simulator (Starlink-like 550 km shell, 53° inclination, Earth-moving beams, 3GPP TR 38.821).',
    evaluationMetrics:
        'Handover Failure Rate (0.42%), Ping-Pong Rate (-58% vs A3 event), Signalling Overhead (-31.5%).',
    similarPapers: [
      SimilarPaper(
        title: 'Elevation-Aware Conditional Handover in 5G NR Non-Terrestrial Networks',
        source: 'IEEE Commun. Mag.',
        year: 2024,
        similarityScore: 0.90,
        abstractExcerpt:
            'Evaluates time-based and location-based CHO triggers standardized in 3GPP Release 18.',
        sharedKeywords: ['3GPP Rel-18', 'Conditional Handover', 'LEO Ephemeris'],
      ),
      SimilarPaper(
        title: 'Doppler Pre-Compensation for Ku/Ka-Band Direct-to-Cell LEO Links',
        source: 'IEEE Trans. Veh. Technol.',
        year: 2023,
        similarityScore: 0.83,
        abstractExcerpt:
            'Characterizes residual frequency offset under GNSS-free UE scenarios.',
        sharedKeywords: ['Ka-Band', 'Doppler Shift', 'Radio Link Failure'],
      ),
    ],
  );

  static const AnalysisResultModel _paperOptical800g = AnalysisResultModel(
    id: 'doc-optical-800g',
    processingTimeSec: 1.8,
    title: 'Probabilistic Constellation Shaping in 800G Coherent Optical Fiber Links',
    authors: 'M. Yoshida, T. Wijaya, C. Meyer',
    filename: 'JLT_800G_Coherent_Probabilistic_Shaping.pdf',
    fileSizeMb: 4.08,
    modelName: 'SciBERT + SBERT v2.4',
    category: 'Optical Systems',
    subTopic: 'PCS-64QAM & Kerr Nonlinearity Mitigation in C+L Band',
    confidence: 0.947,
    researchTopic: 'Short-blocklength distribution matching and carrier phase recovery for 130 GBaud coherent transceivers.',
    mainObjective:
        'Extend unregenerated transmission reach over standard single-mode fiber (SSMF) with low DSP gate complexity.',
    algorithmMethod:
        'Enumerate Sphere Shaping (ESS, N=128) paired with pilot-aided blind phase search (PA-BPS) and soft-decision LDPC.',
    datasetTestbed:
        'Recirculating loop testbed (12 × 80 km SSMF, EDFA noise figure 4.8 dB, 160 GSa/s real-time oscilloscope).',
    evaluationMetrics:
        'Generalized Mutual Information (10.84 bits/4D-sym), Net Q-factor Margin (+1.35 dB at 960 km), Pre-FEC BER (1.8×10⁻²).',
    similarPapers: [
      SimilarPaper(
        title: 'Nonlinear-Tolerant Sphere Shaping for 800G/1.6T Coherent WDM Transmission',
        source: 'IEEE/OSA J. Lightwave Technol.',
        year: 2024,
        similarityScore: 0.94,
        abstractExcerpt:
            'Demonstrates kurtosis-limited constellation shaping gains across multi-span SSMF links.',
        sharedKeywords: ['PCS-64QAM', 'Sphere Shaping', 'GMI', 'Coherent DSP'],
      ),
    ],
  );

  static List<JournalDocument> _buildInitialCorpus() {
    return [
      const JournalDocument(
        id: 'doc-6g-mimo',
        title: 'Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems',
        authors: 'R. Pratama, L. Chen et al.',
        category: '5G/6G & MIMO',
        venueYear: 'IEEE JSAC • 2025',
        timeLabel: '2h ago',
        status: DocumentStatus.analyzed,
        isBookmarked: true,
        result: _paper6gMimo,
      ),
      const JournalDocument(
        id: 'doc-lorawan',
        title: 'Packet Collision & ADR Optimization in Dense Urban LoRaWAN Gateways',
        authors: 'A. Nugroho, S. Hartono, D. Kusuma',
        category: 'IoT & LoRaWAN',
        venueYear: 'IEEE IoT Journal • 2024',
        timeLabel: 'Yesterday',
        status: DocumentStatus.analyzed,
        isBookmarked: true,
        result: _paperLoraWan,
      ),
      const JournalDocument(
        id: 'doc-leo-ntn',
        title: 'Graph-Guided Handover Minimization in 3GPP Rel-18 LEO Non-Terrestrial Networks',
        authors: 'H. Park, F. Santoso, E. Lindqvist',
        category: 'Satellite NTN',
        venueYear: 'IEEE TWC • 2025',
        timeLabel: '3d ago',
        status: DocumentStatus.analyzed,
        isBookmarked: false,
        result: _paperLeoNtn,
      ),
      const JournalDocument(
        id: 'doc-optical-800g',
        title: 'Probabilistic Constellation Shaping in 800G Coherent Optical Fiber Links',
        authors: 'M. Yoshida, T. Wijaya, C. Meyer',
        category: 'Optical Systems',
        venueYear: 'J. Lightwave Technol. • Queued',
        timeLabel: 'Stage 2/3 • SciBERT queued',
        status: DocumentStatus.processing,
        isBookmarked: false,
        result: _paperOptical800g,
      ),
      const JournalDocument(
        id: 'doc-ris-noma',
        title: 'RIS-Assisted NOMA Channel Estimation Under Imperfect Hardware CSI',
        authors: 'B. Santika, Y. Zhou',
        category: '5G/6G & MIMO',
        venueYear: 'arXiv RF • Parse interrupted',
        timeLabel: 'Retry available',
        status: DocumentStatus.failed,
        errorMessage: 'Koneksi ke worker ekstraksi PDF sempat terputus pada halaman 9.',
        isBookmarked: false,
      ),
    ];
  }
}

extension _JournalMatchExt on JournalDocument {
  bool filenameMatch(String candidate) {
    final resFile = result?.filename;
    return resFile != null && resFile.toLowerCase() == candidate.toLowerCase();
  }
}
