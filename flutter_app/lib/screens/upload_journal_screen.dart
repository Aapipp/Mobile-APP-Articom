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
  const UploadJournalScreen({super.key, required this.api});

  final ApiService api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Analyze Manuscript'),
      ),
      body: SafeArea(
        child: UploadJournalBody(api: api),
      ),
    );
  }
}

/// Reusable upload & NLP pipeline launcher used in both `/upload` route and Dashboard Analyze tab.
class UploadJournalBody extends StatefulWidget {
  const UploadJournalBody({super.key, required this.api});

  final ApiService api;

  @override
  State<UploadJournalBody> createState() => _UploadJournalBodyState();
}

class _UploadJournalBodyState extends State<UploadJournalBody> {
  Uint8List? _pdfBytes;
  String? _fileName;
  double? _fileSizeMb;

  bool _crossRef = true;
  bool _analyzing = false;
  String? _validationError;
  String? _pipelineError;
  AnalysisResultModel? _pendingSave;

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

      if (!mounted) return;
      final bytes = picked.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _validationError = 'Isi file PDF tidak dapat dibaca.');
        return;
      }
      setState(() {
        _pdfBytes = bytes;
        _pendingSave = null;
        _fileName = picked.name;
        _fileSizeMb = sizeMb;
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

  void _clearSelection() {
    if (_analyzing) return;
    setState(() {
      _pdfBytes = null;
      _pendingSave = null;
      _fileName = null;
      _fileSizeMb = null;
      _validationError = null;
      _pipelineError = null;
    });
  }

  Future<void> _runPipeline() async {
    if (_analyzing) return;
    final bytes = _pdfBytes;
    final name = _fileName;
    if (bytes == null || name == null) {
      setState(() => _validationError = 'Pilih file PDF dari perangkat.');
      return;
    }

    setState(() {
      _validationError = null;
      _pipelineError = null;
      _analyzing = true;
    });

    try {
      final result = _pendingSave ??
          await widget.api.analyzeJournal(
            pdfBytes: bytes,
            fileName: name,
            crossReference: _crossRef,
          );
      if (!mounted) return;
      _pendingSave = result;
      final saved =
          await WorkspaceRepository.instance.saveAnalysis(widget.api, result);
      if (!mounted) return;
      _pendingSave = null;
      Navigator.pushNamed(context, '/analysis-result', arguments: saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pipelineError = error is ApiFailure
            ? error.message
            : 'Analisis PDF gagal. Coba lagi.';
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
                title: _pendingSave == null
                    ? 'Analisis PDF gagal'
                    : 'Resume belum tersimpan di Library',
                message: _pipelineError!,
                tone: BadgeTone.warning,
                actionLabel: 'Coba Lagi',
                onAction: _runPipeline,
              ),
              if (_pendingSave != null)
                TextButton(
                  onPressed: _analyzing
                      ? null
                      : () => Navigator.pushNamed(
                            context,
                            '/analysis-result',
                            arguments: _pendingSave,
                          ),
                  child: const Text('Lihat Resume'),
                ),
              const SizedBox(height: 14),
            ],

            // Primary Upload Surface
            SurfaceCard(
              onTap: _analyzing ? null : _pickPdf,
              backgroundColor: hasFile
                  ? AppColors.surfaceContainerLowest
                  : AppColors.surfaceContainerLow,
              borderColor:
                  hasFile ? AppColors.primary : AppColors.outlineVariant,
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
                        label: Text(
                            hasFile ? 'Replace PDF File' : 'Browse Local PDF'),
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
                            '${_fileSizeMb!.toStringAsFixed(2)} MB',
                            style: AppTheme.monoStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const StatusBadge(
                      label: 'PDF terpilih',
                      tone: BadgeTone.success,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Analisis dan rekomendasi',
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
                      'Klasifikasi topik dengan Gemini',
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
                  const ListTile(
                    leading: Icon(Icons.account_tree_outlined,
                        color: AppColors.primary),
                    title: Text('Resume artikel 8 bagian'),
                    subtitle: Text(
                        'Teks PDF dikirim ke Gemini untuk membuat resume.'),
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
                      'Artikel mirip dengan Gemini Embedding',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Urutkan hingga lima artikel dari OpenAlex dan Semantic Scholar.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _crossRef,
                    onChanged: _analyzing || _pendingSave != null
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
                            'Gemini sedang menganalisis teks PDF…',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: const LinearProgressIndicator(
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
                  _analyzing ? 'Menganalisis PDF…' : 'Analisis PDF',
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
                api: widget.api,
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
