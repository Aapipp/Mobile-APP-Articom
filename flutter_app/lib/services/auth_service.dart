import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../data/workspace_repository.dart';

class AuthService {
  FirebaseAuth? get _authOrNull {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  GoogleSignIn? _googleSignIn;

  User? get currentUser => _authOrNull?.currentUser;

  Future<UserCredential> signInWithEmail(String email, String password) async {
    final auth = _authOrNull;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message: 'Layanan autentikasi belum siap di perangkat ini.',
      );
    }
    return await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    final auth = _authOrNull;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message: 'Layanan autentikasi belum siap di perangkat ini.',
      );
    }
    final cred = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user?.updateDisplayName(name.trim());
    return cred;
  }

  Future<UserCredential?> signInWithGoogle() async {
    final auth = _authOrNull;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message: 'Layanan autentikasi belum siap di perangkat ini.',
      );
    }
    if (kIsWeb) {
      throw FirebaseAuthException(
        code: 'google-web-unconfigured',
        message:
            'Google Sign-In Web belum dikonfigurasi. Gunakan Email/Password atau Mode Demo.',
      );
    }
    _googleSignIn ??= GoogleSignIn();
    final GoogleSignInAccount? googleUser = await _googleSignIn!.signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    return await auth.signInWithCredential(credential);
  }

  Future<void> sendPasswordReset(String email) async {
    final auth = _authOrNull;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message: 'Layanan autentikasi belum siap di perangkat ini.',
      );
    }
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<bool> sendEmailOtp(String email) async {
    final res = await http
        .post(
          Uri.parse(ApiConstants.sendOtpEndpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim()}),
        )
        .timeout(const Duration(seconds: 4));
    return res.statusCode == 200;
  }

  Future<bool> verifyEmailOtp(String email, String otp) async {
    final res = await http
        .post(
          Uri.parse(ApiConstants.verifyOtpEndpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim(), 'otp': otp.trim()}),
        )
        .timeout(const Duration(seconds: 4));
    return res.statusCode == 200;
  }

  Future<void> signOut() async {
    WorkspaceRepository.instance.clearSession();
    try {
      await _googleSignIn?.signOut();
    } catch (_) {}
    try {
      await _authOrNull?.signOut();
    } catch (_) {}
  }

  static String readableError(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'user-not-found' || 'invalid-credential' || 'wrong-password' =>
          'Email atau password tidak sesuai. Periksa kembali kredensial Anda.',
        'invalid-email' => 'Format alamat email tidak valid.',
        'email-already-in-use' =>
          'Email ini sudah terdaftar. Silakan masuk melalui halaman Sign In.',
        'weak-password' => 'Password terlalu lemah (minimal 6 karakter).',
        'network-request-failed' =>
          'Koneksi jaringan terputus. Periksa internet Anda atau gunakan mode Demo.',
        'operation-not-allowed' =>
          'Metode login ini belum diaktifkan pada Firebase Console (articomm-d5cb7).',
        _ => error.message ?? 'Autentikasi gagal (${error.code}).',
      };
    }
    return 'Tidak dapat terhubung ke server. Pastikan layanan aktif atau coba lagi.';
  }
}
