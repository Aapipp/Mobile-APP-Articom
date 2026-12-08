import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/articomm_design.dart';
import '../services/auth_service.dart';
import 'otp_verification_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _authService = AuthService();

  static const List<String> _labs = [
    'Wireless & RF Systems',
    '5G/6G Mobile Networks',
    'Optical Communications',
    'IoT & LPWAN Telemetry',
  ];

  String _selectedLab = _labs.first;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _acceptedTerms = true;
  bool _loading = false;
  String? _offlineOtpNotice;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  int _passwordStrength(String value) {
    if (value.isEmpty) return 0;
    int score = 0;
    if (value.length >= 6) score++;
    if (value.length >= 10) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[0-9]').hasMatch(value)) {
      score++;
    }
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    return score.clamp(1, 4);
  }

  void _openOtpScreen({required bool isDemoOtp}) {
    Navigator.pushNamed(
      context,
      '/otp',
      arguments: OtpRouteArgs(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
        affiliation: _selectedLab,
        isDemoOtp: isDemoOtp,
      ),
    );
  }

  Future<void> _handleRegister() async {
    setState(() => _offlineOtpNotice = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Setujui ketentuan penggunaan akademik untuk melanjutkan.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final otpSent = await _authService.sendEmailOtp(_emailCtrl.text);
      if (!mounted) return;
      if (otpSent) {
        _openOtpScreen(isDemoOtp: false);
      } else {
        setState(() {
          _offlineOtpNotice =
              'Server SMTP OTP mengembalikan respons non-200. Anda tetap dapat menguji alur verifikasi memakai kode OTP simulasi.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _offlineOtpNotice =
            'Backend FastAPI OTP belum aktif di alamat saat ini. Lanjutkan dengan kode OTP simulasi (123456) untuk menguji verifikasi akun.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final passScore = _passwordStrength(_passCtrl.text);
    final (strengthLabel, strengthColor) = switch (passScore) {
      0 => ('Minimal 6 karakter', AppColors.outline),
      1 => ('Weak', AppColors.error),
      2 => ('Fair', AppColors.warning),
      3 => ('Good', AppColors.primary),
      _ => ('Strong', AppColors.success),
    };

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Create Research Account'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Join Articomm Workspace',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Set up your researcher profile and verify your institutional email with a 6-digit OTP.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),

                  if (_offlineOtpNotice != null) ...[
                    InlineBanner(
                      title: 'SMTP Backend Offline — Mode Simulasi Siap',
                      message: _offlineOtpNotice!,
                      tone: BadgeTone.warning,
                      actionLabel: 'Lanjut ke Layar OTP (Demo 123456)',
                      onAction: () => _openOtpScreen(isDemoOtp: true),
                    ),
                    const SizedBox(height: 16),
                  ],

                  SurfaceCard(
                    elevated: true,
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Full Name',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: 'e.g. Ahmad Afif',
                              prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                            ),
                            validator: (val) {
                              if ((val ?? '').trim().length < 2) {
                                return 'Masukkan nama lengkap Anda.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Primary Research Focus',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _labs.map((lab) {
                              final selected = _selectedLab == lab;
                              return ChoiceChip(
                                label: Text(lab),
                                selected: selected,
                                selectedColor: AppColors.primaryFixed,
                                backgroundColor: AppColors.surfaceContainerLow,
                                labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight:
                                      selected ? FontWeight.w600 : FontWeight.w500,
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.onSurfaceVariant,
                                ),
                                side: BorderSide(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.outlineVariant,
                                ),
                                onSelected: (_) => setState(() => _selectedLab = lab),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Institutional Email',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: 'researcher@telecom-institute.edu',
                              prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
                            ),
                            validator: (val) {
                              final v = (val ?? '').trim();
                              if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                                return 'Masukkan alamat email yang valid.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Password',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _passCtrl,
                            obscureText: _obscurePass,
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Minimum 6 characters',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePass
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => _obscurePass = !_obscurePass),
                              ),
                            ),
                            validator: (val) {
                              if ((val ?? '').length < 6) {
                                return 'Password minimal 6 karakter.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: passScore / 4,
                                    minHeight: 4,
                                    backgroundColor: AppColors.surfaceContainerHigh,
                                    color: strengthColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                strengthLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: strengthColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          Text(
                            'Confirm Password',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _confirmCtrl,
                            obscureText: _obscureConfirm,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) {
                              if (!_loading) _handleRegister();
                            },
                            decoration: InputDecoration(
                              hintText: 'Re-enter password',
                              prefixIcon:
                                  const Icon(Icons.verified_user_outlined, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirm
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => _obscureConfirm = !_obscureConfirm),
                              ),
                            ),
                            validator: (val) {
                              if (val != _passCtrl.text) {
                                return 'Konfirmasi password belum cocok.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),

                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () =>
                                setState(() => _acceptedTerms = !_acceptedTerms),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _acceptedTerms,
                                      activeColor: AppColors.primary,
                                      onChanged: (v) =>
                                          setState(() => _acceptedTerms = v ?? false),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'I confirm uploaded PDF manuscripts are used strictly for academic literature review and citation analysis.',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _loading ? null : _handleRegister,
                              icon: _loading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.mark_email_read_outlined, size: 18),
                              label: Text(
                                _loading
                                    ? 'Sending OTP...'
                                    : 'Send OTP & Continue',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Already have an account?',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else {
                            Navigator.pushReplacementNamed(context, '/login');
                          }
                        },
                        child: const Text('Sign In'),
                      ),
                    ],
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
