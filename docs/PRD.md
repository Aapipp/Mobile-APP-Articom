# PRD — Articomm (Mobile Scientific Literature Mining)

## 1. Ringkasan Produk
**Articomm** adalah aplikasi mobile berbasis Flutter untuk analisis jurnal ilmiah bidang telekomunikasi berformat PDF menggunakan pipeline **Text Mining**:
1. **SciBERT** — Scientific Topic Classification.
2. **Sentence-BERT (SBERT)** — Semantic Similarity Analysis.
3. **NLP Information Extraction** — Ekstraksi topik, tujuan, metodologi/algoritma, dataset/testbed, dan metrik evaluasi.

## 2. Arsitektur
- **Frontend:** Flutter (Dart), Firebase Auth (Email/Password + Google OAuth), Cloud Firestore.
- **Backend:** Python FastAPI + PyMuPDF + SMTP OTP + ML Pipeline (SciBERT, SBERT, IE).

## 3. Daftar Screen
1. `SplashScreen` (Session check & branding Articomm)
2. `LoginScreen` (Email/Password + Google OAuth + Forgot Password)
3. `RegisterScreen` & `OtpVerificationScreen` (Registrasi + 6-digit OTP Email)
4. `HomeDashboardScreen` (Hero card, statistik, shortcuts, recent activity, bottom nav)
5. `UploadJournalScreen` (File picker PDF max 25MB, validasi, toggle pipeline)
6. `AnalysisResultScreen` (Hasil klasifikasi SciBERT, parameter NLP IE, similar papers SBERT, export)
