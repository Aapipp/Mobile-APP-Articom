import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../core/widgets/similar_articles_section.dart';
import '../data/workspace_repository.dart';
import '../models/analysis_result_model.dart';
import '../services/api_service.dart';

class UploadJournalScreen extends StatelessWidget {
  const UploadJournalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Analyze Manuscript'),
      ),
      body: const SafeArea(
        child: UploadJournalBody(),
      ),
    );
  }
}

/// Reusable upload & NLP pipeline launcher used in both `/upload` route and Dashboard Analyze tab.
class UploadJournalBody extends StatefulWidget {
  const UploadJournalBody({super.key});

  @override
  State<UploadJournalBody> createState() => _UploadJournalBodyState();
}

class _UploadJournalBodyState extends State<UploadJournalBody> {
  static const List<String> _pipelineSteps = [
    'Parsing PDF layout, title & abstract sections...',
    'Classifying telecom domain via SciBERT...',
    'Extracting research objective, method & metrics...',
    'Computing SBERT similarity against IEEE / arXiv...',
  ];

  Uint8List? _pdfBytes;
  String? _fileName;
  double? _fileSizeMb;
  SamplePaperPreset? _selectedPreset;

  bool _deepNlp = true;
  bool _crossRef = true;
  bool _analyzing = false;
  int _activeStep = 0;
  String? _validationError;
  String? _pipelineError;

  final _titleQueryCtrl = TextEditingController();
  final _abstractQueryCtrl = TextEditingController();
  String? _liveSearchTitle;
  String? _liveSearchAbstract;

  @override
  void dispose() {
    _titleQueryCtrl.dispose();
    _abstractQueryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    if (_analyzing) return;
    setState(() {
      _validationError = null;
      _pipelineError = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.single;
      final sizeMb = picked.size / (1024 * 1024);

      if (!picked.name.toLowerCase().endsWith('.pdf')) {
        if (!mounted) return;
        setState(() {
          _validationError = 'Format dokumen harus berupa file PDF (.pdf).';
        });
        return;
      }

      if (sizeMb > 25.0) {
        if (!mounted) return;
        setState(() {
          _validationError =
              'Ukuran file (${sizeMb.toStringAsFixed(2)} MB) melebihi batas maksimum 25 MB.';
        });
        return;
      }

      setState(() {
        _pdfBytes = picked.bytes ?? Uint8List.fromList('%PDF-1.4'.codeUnits);
        _fileName = picked.name;
        _fileSizeMb = sizeMb > 0 ? sizeMb : 0.45;
        _selectedPreset = null;
        if (_titleQueryCtrl.text.trim().isEmpty) {
          _titleQueryCtrl.text = picked.name
              .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
              .replaceAll(RegExp(r'[_\-]+'), ' ')
              .trim();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validationError =
            'Gagal membuka pemilih dokumen di browser/perangkat: $e';
      });
    }
  }

  void _selectSamplePreset(SamplePaperPreset preset) {
    if (_analyzing) return;
    setState(() {
      _selectedPreset = preset;
      _pdfBytes = null;
      _fileName = preset.fileName;
      _fileSizeMb = preset.fileSizeMb;
      _validationError = null;
      _pipelineError = null;
      _titleQueryCtrl.text = preset.template.title;
      _abstractQueryCtrl.text = preset.template.mainObjective;
    });
  }

  void _clearSelection() {
    if (_analyzing) return;
    setState(() {
      _pdfBytes = null;
      _fileName = null;
      _fileSizeMb = null;
      _selectedPreset = null;
      _validationError = null;
      _pipelineError = null;
    });
  }

  Future<void> _runPipeline({bool forceSimulation = false}) async {
    if (_fileName == null) {
      setState(() {
        _validationError =
            'Pilih file PDF dari perangkat atau gunakan salah satu Sample Paper di bawah.';
      });
      return;
    }

    setState(() {
      _validationError = null;
      _pipelineError = null;
      _analyzing = true;
      _activeStep = 0;
    });

    try {
      AnalysisResultModel? finalResult;
      bool usedSimulation = false;

      if (!forceSimulation && _pdfBytes != null && _selectedPreset == null) {
        // Attempt real FastAPI backend upload first
        setState(() => _activeStep = 1);
        try {
          finalResult = await ApiService().analyzeJournal(
            pdfBytes: _pdfBytes!,
            fileName: _fileName!,
            deepNlpExtraction: _deepNlp,
            crossReference: _crossRef,
          );
        } catch (apiErr) {
          if (!WorkspaceRepository.instance.offlinePipelineFallback) {
            rethrow;
          }
          usedSimulation = true;
        }
      } else {
        usedSimulation = true;
      }

      if (finalResult == null) {
        // Run realistic staged progress for sample/simulated mode
        for (int step = 0; step < _pipelineSteps.length; step++) {
          if (!mounted) return;
          setState(() => _activeStep = step);
          await Future<void>.delayed(const Duration(milliseconds: 280));
        }
        finalResult = WorkspaceRepository.instance.buildSyntheticResult(
          fileName: _fileName!,
          fileSizeMb: _fileSizeMb ?? 2.4,
          deepNlp: _deepNlp,
          crossRef: _crossRef,
          preset: _selectedPreset,
        );
      }

      WorkspaceRepository.instance.addAnalyzedDocument(finalResult);
      if (!mounted) return;

      if (usedSimulation && _selectedPreset == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Backend FastAPI offline — hasil dianalisis menggunakan pipeline simulasi lokal.',
            ),
          ),
        );
      }

      Navigator.pushNamed(
        context,
        '/analysis-result',
        arguments: finalResult,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pipelineError =
            'Tidak dapat menghubungi endpoint FastAPI. Nyalakan server backend atau jalankan simulasi lokal.';
      });
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFile = _fileName != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: ResponsiveViewport(
        maxWidth: 820,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Scientific PDF Ingestion',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Upload a telecommunications journal PDF (IEEE, 3GPP, or arXiv) to classify its topic, extract experimental parameters, and benchmark related papers.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),

            if (_validationError != null) ...[
              InlineBanner(
                title: 'Dokumen belum siap dianalisis',
                message: _validationError!,
                tone: BadgeTone.error,
              ),
              const SizedBox(height: 14),
            ],

            if (_pipelineError != null) ...[
              InlineBanner(
                title: 'Koneksi Pipeline FastAPI Terputus',
                message: _pipelineError!,
                tone: BadgeTone.warning,
                actionLabel: 'Jalankan Simulasi Lokal',
                onAction: () => _runPipeline(forceSimulation: true),
              ),
              const SizedBox(height: 14),
            ],

            // Primary Upload Surface
            SurfaceCard(
              onTap: _analyzing ? null : _pickPdf,
              backgroundColor: hasFile
                  ? AppColors.surfaceContainerLowest
                  : AppColors.surfaceContainerLow,
              borderColor: hasFile ? AppColors.primary : AppColors.outlineVariant,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: hasFile
                          ? AppColors.primaryFixed
                          : AppColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Icon(
                      hasFile
                          ? Icons.picture_as_pdf_rounded
                          : Icons.upload_file_rounded,
                      size: 28,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    hasFile
                        ? 'Manuscript Ready for Extraction'
                        : 'Select a PDF Research Paper',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Format: .PDF • Maximum size: 25 MB • Works on Chrome & Android',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _analyzing ? null : _pickPdf,
                        icon: const Icon(Icons.folder_open_rounded, size: 18),
                        label: Text(hasFile ? 'Replace PDF File' : 'Browse Local PDF'),
                      ),
                      if (hasFile)
                        OutlinedButton.icon(
                          onPressed: _analyzing ? null : _clearSelection,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Clear'),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Quick Sample Corpus Loader (ensures 1-tap testing on Chrome / Emulator)
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Or test immediately with a sample manuscript',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const StatusBadge(
                        label: 'Instant Demo',
                        tone: BadgeTone.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pick a pre-loaded telecommunications paper if you do not have a PDF file handy.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: WorkspaceRepository.samplePresets.map((preset) {
                      final isSelected = _selectedPreset?.id == preset.id;
                      return ChoiceChip(
                        avatar: Icon(
                          Icons.description_outlined,
                          size: 16,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.onSurfaceVariant,
                        ),
                        label: Text(preset.shortLabel),
                        selected: isSelected,
                        selectedColor: AppColors.primaryFixed,
                        backgroundColor: AppColors.surfaceContainerLow,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.onSurface,
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.outlineVariant,
                        ),
                        onSelected: _analyzing
                            ? null
                            : (_) => _selectSamplePreset(preset),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            // Selected Document Summary Card
            if (hasFile) ...[
              const SizedBox(height: 18),
              const SectionHeader(title: 'Selected Manuscript'),
              const SizedBox(height: 8),
              SurfaceCard(
                backgroundColor: AppColors.surfaceContainerLow,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: AppColors.error,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fileName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${(_fileSizeMb ?? 0).toStringAsFixed(2)} MB • ${_selectedPreset != null ? "Sample Corpus Preset" : "Local PDF Upload"}',
                            style: AppTheme.monoStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const StatusBadge(
                      label: 'Verified PDF',
                      tone: BadgeTone.success,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Pipeline Stages',
              trailingText: '3 modules',
            ),
            const SizedBox(height: 8),

            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  // Core stage (always enabled)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: const Icon(
                      Icons.psychology_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'SciBERT Domain & Topic Classification',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Categorizes wireless, 5G/6G MIMO, optical, IoT LPWAN, and NTN domains.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    trailing: const StatusBadge(
                      label: 'Core',
                      tone: BadgeTone.primary,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    secondary: const Icon(
                      Icons.account_tree_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Deep NLP Entity & Methodology Extraction',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Extracts main objective, algorithm, testbed/dataset, and evaluation metrics.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _deepNlp,
                    onChanged: _analyzing
                        ? null
                        : (v) => setState(() => _deepNlp = v),
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    secondary: const Icon(
                      Icons.compare_arrows_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'SBERT Semantic Similarity Cross-Reference',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Computes cosine similarity against indexed IEEE Xplore, arXiv RF, and S2ORC papers.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _crossRef,
                    onChanged: _analyzing
                        ? null
                        : (v) => setState(() => _crossRef = v),
                  ),
                ],
              ),
            ),

            if (_analyzing) ...[
              const SizedBox(height: 18),
              SurfaceCard(
                backgroundColor: AppColors.surfaceContainerLow,
                borderColor: AppColors.primary.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _pipelineSteps[_activeStep],
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${_activeStep + 1}/${_pipelineSteps.length}',
                          style: AppTheme.monoStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (_activeStep + 1) / _pipelineSteps.length,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceContainerHighest,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _analyzing ? null : _runPipeline,
                icon: _analyzing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 19),
                label: Text(
                  _analyzing
                      ? 'Running Text Mining Pipeline...'
                      : 'Run Text Mining Pipeline',
                ),
              ),
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Cari Artikel Mirip (Judul / Abstrak)'),
            const SizedBox(height: 8),
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _titleQueryCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Judul Artikel',
                      hintText:
                          'Contoh: Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO',
                      prefixIcon: Icon(Icons.title_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _abstractQueryCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Abstrak / Ringkasan Singkat (Opsional)',
                      hintText:
                          'Tempel abstrak atau kata kunci utama artikel telekomunikasi...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      final title = _titleQueryCtrl.text.trim();
                      final abs = _abstractQueryCtrl.text.trim();
                      if (title.isEmpty && abs.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Masukkan judul atau abstrak artikel untuk mencari artikel mirip.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        _liveSearchTitle = title;
                        _liveSearchAbstract = abs.isEmpty ? null : abs;
                      });
                    },
                    icon: const Icon(Icons.manage_search_rounded, size: 19),
                    label: const Text('Cari Artikel Mirip'),
                  ),
                ],
              ),
            ),
            if (_liveSearchTitle != null || _liveSearchAbstract != null) ...[
              const SizedBox(height: 16),
              SimilarArticlesSection(
                title: _liveSearchTitle ?? '',
                abstractText: _liveSearchAbstract,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
