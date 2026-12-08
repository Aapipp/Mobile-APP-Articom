import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../data/workspace_repository.dart';
import '../services/auth_service.dart';

class OtpRouteArgs {
  final String name;
  final String email;
  final String password;
  final String affiliation;
  final bool isDemoOtp;

  const OtpRouteArgs({
    required this.name,
    required this.email,
    required this.password,
    this.affiliation = 'Wireless & RF Systems',
    this.isDemoOtp = false,
  });
}

class OtpVerificationScreen extends StatefulWidget {
  final String name;
  final String email;
  final String password;
  final String affiliation;
  final bool isDemoOtp;

  const OtpVerificationScreen({
    super.key,
    required this.name,
    required this.email,
    required this.password,
    this.affiliation = 'Wireless & RF Systems',
    this.isDemoOtp = false,
  });

  factory OtpVerificationScreen.fromArgs(OtpRouteArgs args) {
    return OtpVerificationScreen(
      name: args.name,
      email: args.email,
      password: args.password,
      affiliation: args.affiliation,
      isDemoOtp: args.isDemoOtp,
    );
  }

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const int _otpLength = 6;
  static const String _demoCode = '123456';

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  final _authService = AuthService();

  bool _loading = false;
  late bool _demoMode;
  String? _errorText;
  int _secondsRemaining = 45;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _demoMode = widget.isDemoOtp;
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(_otpLength, (_) => FocusNode());
    _startTimer();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    setState(() => _secondsRemaining = 45);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  String get _enteredOtp => _controllers.map((c) => c.text).join();

  void _fillCode(String code) {
    final digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    for (int i = 0; i < _otpLength; i++) {
      _controllers[i].text = i < digits.length ? digits[i] : '';
    }
    setState(() => _errorText = null);
    if (digits.length >= _otpLength) {
      _focusNodes.last.requestFocus();
    }
  }

  void _onDigitChanged(int index, String value) {
    setState(() => _errorText = null);
    if (value.length > 1) {
      // Handle multi-digit paste cleanly across all 6 boxes
      _fillCode(value);
      return;
    }
    if (value.isNotEmpty && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  Future<void> _resendCode() async {
    setState(() {
      _errorText = null;
      _loading = true;
    });
    try {
      final sent = await _authService.sendEmailOtp(widget.email);
      if (!mounted) return;
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Kode OTP baru dikirim ke ${widget.email}'
                : 'Mode simulasi aktif — gunakan kode OTP $_demoCode',
          ),
        ),
      );
      if (!sent) setState(() => _demoMode = true);
    } catch (_) {
      if (!mounted) return;
      _startTimer();
      setState(() => _demoMode = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backend SMTP offline — kode simulasi 123456 siap digunakan.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyAndCreate() async {
    final code = _enteredOtp;
    if (code.length != _otpLength) {
      setState(() => _errorText = 'Masukkan lengkap 6 digit kode verifikasi.');
      return;
    }

    setState(() {
      _errorText = null;
      _loading = true;
    });

    try {
      bool otpValid = false;
      if (_demoMode && code == _demoCode) {
        otpValid = true;
      } else {
        try {
          otpValid = await _authService.verifyEmailOtp(widget.email, code);
        } catch (_) {
          // Allow demo code fallback if backend dropped mid-verification
          if (code == _demoCode) {
            otpValid = true;
            _demoMode = true;
          } else {
            setState(() {
              _demoMode = true;
              _errorText =
                  'Server OTP tidak terjangkau. Gunakan kode simulasi 123456 untuk melanjutkan.';
            });
            return;
          }
        }
      }

      if (!otpValid) {
        if (!mounted) return;
        setState(() {
          _errorText = _demoMode
              ? 'Kode OTP tidak sesuai. Untuk mode simulasi, masukkan 123456.'
              : 'Kode OTP tidak valid atau sudah kedaluwarsa.';
        });
        return;
      }

      // Register in Firebase if available; otherwise activate verified Demo Workspace session
      try {
        await _authService.registerWithEmail(
          widget.name,
          widget.email,
          widget.password,
        );
      } catch (_) {
        WorkspaceRepository.instance.startDemoSession(
          name: widget.name,
          email: widget.email,
          affiliation: widget.affiliation,
        );
      }

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timerFormatted =
        '00:${_secondsRemaining.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Email Verification'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SurfaceCard(
                    elevated: true,
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primaryFixed,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.mark_email_unread_outlined,
                                color: AppColors.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Enter 6-digit OTP',
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  Text(
                                    'Sent to ${widget.email}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        if (_demoMode) ...[
                          InlineBanner(
                            title: 'Mode Verifikasi Simulasi Aktif',
                            message:
                                'Gunakan kode $_demoCode untuk menguji pembuatan akun tanpa SMTP backend.',
                            tone: BadgeTone.primary,
                            actionLabel: 'Isi Otomatis 123456',
                            onAction: () => _fillCode(_demoCode),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 6-box OTP input grid (scales cleanly down to 320px width)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final boxWidth =
                                ((constraints.maxWidth - 40) / 6).clamp(38.0, 54.0);
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(_otpLength, (idx) {
                                return SizedBox(
                                  width: boxWidth,
                                  child: TextField(
                                    controller: _controllers[idx],
                                    focusNode: _focusNodes[idx],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: AppTheme.monoStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSurface,
                                    ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(6),
                                    ],
                                    decoration: const InputDecoration(
                                      counterText: '',
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                    onChanged: (val) => _onDigitChanged(idx, val),
                                  ),
                                );
                              }),
                            );
                          },
                        ),

                        if (_errorText != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _errorText!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.error,
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _loading ? null : _verifyAndCreate,
                            icon: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.verified_outlined, size: 18),
                            label: Text(
                              _loading
                                  ? 'Verifying...'
                                  : 'Verify & Continue',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text.rich(
                              TextSpan(
                                text: _secondsRemaining > 0
                                    ? 'Resend in '
                                    : 'Didn\'t receive code?',
                                style: Theme.of(context).textTheme.bodySmall,
                                children: [
                                  if (_secondsRemaining > 0)
                                    TextSpan(
                                      text: timerFormatted,
                                      style: AppTheme.monoStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: (_secondsRemaining == 0 && !_loading)
                                  ? _resendCode
                                  : null,
                              child: const Text('Resend OTP'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          Navigator.pushReplacementNamed(context, '/register');
                        }
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Change email address'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
