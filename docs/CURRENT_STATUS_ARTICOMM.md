# Status Terkini Articomm

**Tanggal audit:** 9 Desember 2026. **Baseline:** [FINAL_QA_ARTICOMM.md](FINAL_QA_ARTICOMM.md) (Flutter 1.2.0+4, API 1.2.0).
**Versi saat ini:** Flutter `1.2.0+4` (`pubspec.yaml`), API `1.2.0` (`app/main.py`). Versi tidak berubah dari baseline.

Audit ini bersifat baca-saja. Tidak ada source code yang diubah, tidak ada deployment, dan tidak ada push ke GitHub. Satu-satunya berkas yang ditambahkan adalah laporan ini.

> **Pembaruan setelah tahap UI refinement:** sejumlah temuan di bawah sudah ditangani (metadata web template, logo yang belum dipakai, dokumen ARSITEKTUR_AI/RIWAYAT yang usang, label aplikasi). Status terkini dan hasil tes baru ada di [UI_REFINEMENT_ARTICOMM.md](UI_REFINEMENT_ARTICOMM.md). Temuan lain (signing release, rotasi kunci, riwayat Git Firebase, kode DocumentStatus tak terpakai, dependensi tertinggal) tetap terbuka.

## Ringkasan

- Ketiga pemeriksaan otomatis lulus dengan angka yang sama persis dengan baseline. Tidak ditemukan regresi.
- Tidak ada source yang berubah sejak baseline. Berkas kode terbaru adalah `library.py` dan `test_library.py` (09/12/2026 03:13), sedangkan baseline ditulis pukul 03:41.
- Tidak ada commit baru. `HEAD` dan `origin/main` masih `f51c887`. Seluruh pekerjaan 1.1.x–1.2.0 hanya ada di working tree: 49 berkas tracked berubah (+2.483 / −4.210 baris) dan 20 berkas belum ter-track.
- Dokumentasi tidak sepenuhnya sinkron dengan kode (`ARSITEKTUR_AI.md` dan `RIWAYAT_PERUBAHAN_ARTICOMM.md`).
- Pemeriksaan live (Clerk, Supabase, Gemini, perangkat Android, Chrome) **tidak dijalankan ulang**. Klaim live pada baseline tidak dapat dikonfirmasi atau dibantah dari audit ini.

## Hasil pengujian aktual

| Pemeriksaan | Perintah | Hasil | Baseline |
| --- | --- | --- | --- |
| Flutter analyze | `flutter analyze --no-pub` | **0 issue** | 0 issue |
| Flutter test | `flutter test --no-pub` | **14/14 lulus** | 14/14 |
| Backend unittest | `venv\Scripts\python.exe -m unittest discover -s tests -v` | **31/31 lulus** (1,257 dtk) | 31/31 |
| Konsistensi dependensi backend | `pip check` | Bersih | Bersih |

Lingkungan: Flutter 3.32.2 (stable, dirilis 4 Juni 2025), Python 3.12.10. Peringatan log pada unittest (`invalid_jwt`, `azp_mismatch`, `library_upstream_auth`, HTTP 429 Semantic Scholar) berasal dari skenario penolakan yang memang diuji.

Cakupan tes Flutter (14): startup tanpa konfigurasi Clerk, penolakan rute tanpa sesi, pemulihan workspace dan relogin memuat ulang Library cloud, viewport Android sempit dan Chrome lebar, tautan lama `/register` dan OTP, multipart resume, propagasi pesan error backend, Coba Lagi pada Artikel Mirip, penulis kosong, rekomendasi tersimpan tanpa AI, tulis bookmark/rekomendasi/hapus per ID, dan penolakan tanpa sesi.

## Perbandingan dengan baseline

| Area | Baseline | Kondisi sekarang | Status |
| --- | --- | --- | --- |
| Versi | Flutter 1.2.0+4, API 1.2.0 | Sama | Tidak berubah |
| Library Supabase + RLS | Migrasi, 4 policy, `FORCE RLS`, grant kolom | Migrasi dan `library_rls.sql` ada, isi sesuai klaim | Tidak berubah |
| Rute `/api/v1/library` | POST, GET, GET/{id}, PATCH, DELETE | Sama (`library.py`), tanpa `service_role`, token Clerk diteruskan ke PostgREST | Tidak berubah |
| Autentikasi native tanpa `azp` | Diterima jika tanpa header `Origin` | Sama (`clerk_auth.py`), `sts == active`, leeway 5 dtk | Tidak berubah |
| CORS | GET, POST, PATCH, DELETE | Sama di `main.py` | Tidak berubah |
| Model AI | `gemini-3.1-flash-lite` + `gemini-embedding-001` | Sama, cache 3.600 dtk, RPM 6 dan 12 | Tidak berubah |
| Kode Firebase/OTP/demo | Dihapus | Tidak ada referensi `firebase`, `otp`, atau `demo` di `lib/`, `android/app`, `backend app`, `web` | Tidak berubah |
| Dependensi backend | FastAPI 0.165.2, Starlette 1.10.0, python-multipart 0.0.34, PyJWT 2.15.1, cryptography 51.0.1 | Sama | Tidak berubah |
| Secret scan | 0 kebocoran di source dan `build/web` | 0 kecocokan (pola `AIza…`, `sk_test/live_`, `sb_secret_`, URI PostgreSQL berkredensial, `sb_publishable_`) di source dan 366 berkas `build/web` | Tidak berubah |
| Android APK 1.2.0+4 | Terpasang di perangkat USB | Tidak ada berkas `.apk` di `flutter_app/build` | **Tidak dapat diverifikasi** |
| Dokumentasi | Dirujuk lengkap | `ARSITEKTUR_AI.md` dan `RIWAYAT_PERUBAHAN_ARTICOMM.md` memuat info usang | **Menyimpang** (lihat temuan) |

## Perubahan dibanding commit awal (`f51c887`)

Bagian ini merangkum kondisi working tree terhadap satu-satunya commit.

**Fitur baru**
- Clerk sebagai satu-satunya jalur autentikasi (`lib/auth/`, `web/clerk_bridge.js`, `web/vendor/passkeys-web-2.4.0.js`). Login ada di Android dan web.
- Library cloud: `library.py`, `models/library_entry.dart`, `WorkspaceRepository` berbasis API (746 → 182 baris), migrasi dan tes RLS di `backend_fastapi/supabase/`.
- Layanan AI Gemini (`gemini_service.py`): resume delapan bagian, klasifikasi kategori tetap, embedding, cache, retry 503 dengan backoff + jitter, dan pemisahan 429 lokal dari 429 Google.
- Verifikasi JWT Clerk (`clerk_auth.py`) di semua endpoint AI dan Library.
- Tes baru: `test_clerk_auth.py`, `test_gemini.py`, `test_library.py`, dan penulisan ulang `widget_test.dart` (+503 baris).
- Dokumen baru: `ARSITEKTUR_AI.md`, `RIWAYAT_PERUBAHAN_ARTICOMM.md`, `FINAL_QA_ARTICOMM.md`.

**Fitur berubah**
- Pipeline rekomendasi: OpenAlex (kunci opsional) dan Semantic Scholar (opsional), diurutkan dengan cosine similarity dari embedding Gemini. Hasil disimpan di Library dan dibuka ulang tanpa memanggil Gemini.
- Ekstraksi PDF (`pdf_extractor.py`) merapikan pemenggalan kata dua kolom dan mengambil abstrak verbatim.
- UI: `home_dashboard_screen.dart` (1.079 baris, sekarang file terbesar), `analysis_result_screen.dart` (303), `upload_journal_screen.dart` (553), dan `similar_articles_section.dart` (280, dengan Coba Lagi). Layout adaptif: tab bawah untuk Android, `NavigationRail` dan dossier dua kolom untuk Chrome. Tombol sinkronisasi Library, bookmark dan hapus permanen.
- Android: `applicationId` diganti dari `com.example.articomm` ke `com.articomm.app`. `MainActivity.kt` pindah ke `com/articomm/`. `usesCleartextTraffic=false` di manifest utama dan `true` hanya di manifest debug.
- `.gitignore` diperluas (kunci, `.env.*`, `dart_defines*.json`, keystore, `venv`, cache).

**Fitur dihapus**
- Layar `login`, `register`, `otp_verification`, `splash`; `auth_service.dart`; `firebase_options.dart`; `google-services.json`; plugin Firebase di Gradle dan `pubspec`.
- Backend: `otp_service.py`, `info_extractor.py`, `sbert_similarity.py`, `scibert_classifier.py`. Dependensi lama di `requirements.txt` (kini 8 paket pin).

**Dependensi Flutter** (`pubspec.yaml`): `clerk_flutter 0.0.18-beta`, `file_picker ^8.1.2`, `google_fonts ^6.2.1`, `http ^1.2.2`, `share_plus ^10.0.2`. Tidak ada paket Firebase.

## Temuan

Tingkat: **Tinggi** memblokir produksi, **Sedang** perlu diperbaiki sebelum rilis, **Rendah** kebersihan.

### Regresi
Tidak ada regresi yang terdeteksi oleh analyze, 14 tes Flutter, dan 31 tes backend.

### Bug dan risiko

| # | Tingkat | Temuan | Bukti |
| --- | --- | --- | --- |
| 1 | Tinggi | Build `release` Android masih ditandatangani dengan kunci debug dan masih ada komentar `TODO` signing. | `android/app/build.gradle.kts`: `signingConfig = signingConfigs.getByName("debug")` |
| 2 | Tinggi | Kunci Gemini yang pernah muncul dalam percakapan belum terbukti dirotasi (baseline juga mencatat ini). Audit tidak dapat memeriksa AI Studio. | Baseline, bagian temuan tersisa |
| 3 | Sedang | Riwayat Git memuat `google-services.json` dan `firebase_options.dart` di commit `f51c887`, meski berkas tersebut sudah dihapus di working tree. Perubahan ini belum di-commit, jadi `origin/main` masih memuatnya. | `git log --all -- <berkas>` mengembalikan `f51c887` |
| 4 | Sedang | `.env` tidak ada di `backend_fastapi/` (hanya `.env.example`). Backend bergantung pada variabel environment proses yang disuplai manual dari Vault. Tanpa itu, semua endpoint AI/Library menjawab 503 dan Library tidak dapat diuji dari mesin ini. | Isi folder, `README.md` bagian Menjalankan |
| 5 | Sedang | Tes isolasi RLS (`supabase/tests/library_rls.sql`) membutuhkan koneksi administrator ke database dan tidak berjalan otomatis bersama `unittest`. Isolasi pemilik hanya terbukti lewat tes mock dan hasil live pada baseline. | Struktur `supabase/tests/` |
| 6 | Sedang | Desain cache dan rate limit bersifat per proses (memori). Dengan lebih dari satu worker, batas Gemini dan cache tidak dibagi. | `ARSITEKTUR_AI.md`, bagian Operasional lokal |
| 7 | Rendah | Metadata web masih bawaan template: `description` = "A new Flutter project." pada `index.html` dan `manifest.json`. | `web/index.html`, `web/manifest.json` |
| 8 | Rendah | Peringatan Git `LF will be replaced by CRLF` pada 9 berkas (`core.autocrlf=true`). Tidak mengubah perilaku, tetapi dapat menimbulkan diff ruang putih. | Output `git diff` |

### Dokumentasi menyimpang dari kode

| # | Berkas | Masalah |
| --- | --- | --- |
| 1 | `docs/ARSITEKTUR_AI.md` baris 3 | Menyebut build QA Flutter **1.1.1+3**, API **1.1.1**. Seharusnya 1.2.0+4 dan 1.2.0. |
| 2 | `docs/ARSITEKTUR_AI.md` baris 35 | Menyebut CORS hanya mengizinkan GET dan POST. Kode mengizinkan GET, POST, PATCH, DELETE. |
| 3 | `docs/RIWAYAT_PERUBAHAN_ARTICOMM.md` baris 14 | Menyebut "22 berkas diubah" dan "6 berkas baru". Kondisi sekarang 49 berkas tracked berubah dan 20 belum ter-track. |
| 4 | `docs/RIWAYAT_PERUBAHAN_ARTICOMM.md` baris 45 | Menyatakan berkas Firebase/OTP "masih tersimpan" dan backend "belum memverifikasi token Clerk". Keduanya sudah tidak benar. Bagian ini historis, tetapi tidak diberi penanda usang. |
| 5 | `docs/AUDIT_PRD_ARTICOMM.md` baris 34 | Menyebut `fastapi==0.115.0` dan `python-multipart==0.0.12`. Kini 0.165.2 dan 0.0.34. Dokumen berstatus audit awal, jadi wajar, tetapi PRD menautkannya tanpa catatan itu. |
| 6 | `README.md` | Memuat rujukan path internal "Vault OpenBot" yang tidak bisa dipakai kontributor lain. |

### Kode dan berkas tidak terpakai

| # | Lokasi | Keterangan |
| --- | --- | --- |
| 1 | `workspace_repository.dart`: `DocumentStatus.processing` dan `.failed`, getter `errorMessage` | `status` selalu `analyzed` dan `errorMessage` selalu `null`. Cabang `processing`/`failed` di `home_dashboard_screen.dart` tidak pernah tercapai. Komentar baris 34 juga menyebut filter Processing/Failed yang sudah tidak ada (`filters = ['All','Analyzed','Saved']`). |
| 2 | `workspace_repository.dart`: `analyzedCount` | Selalu sama dengan `totalDocuments`. |
| 3 | `ApiConstants.analyzeEndpoint` | Nama menyesatkan karena menunjuk `/api/v1/resume`. Rute tersembunyi `/api/v1/analyze` masih terdaftar di backend dan tidak dipakai Flutter. |
| 4 | `Articomm logo.svg` (akar repo, belum ter-track) | Tidak dirujuk dari `lib/`, `web/`, maupun `pubspec.yaml`. Ikon web dan Android masih bawaan template. |
| 5 | Folder `ios/`, `macos/`, `linux/`, `windows/` | `ClerkConfig.isSupported` hanya mengizinkan web dan Android, sementara registrant plugin desktop ikut berubah di working tree. Platform tersebut tidak dapat dijalankan. |
| 6 | `flutter_app/build/` (±2,9 GB, ter-ignore) | Berisi sisa `firebase_auth`, `firebase_core`, `cloud_firestore`, `google_sign_in_android`. Tidak berpengaruh pada source, hanya cache usang. |

Tidak ditemukan penanda `TODO`/`FIXME` di `lib/`, `test/`, dan `backend app` selain dua `TODO` bawaan template di `build.gradle.kts` (komentar applicationId, yang nilainya sudah diganti, dan signing release, yang belum).

### Dependensi

| Paket | Terpasang | Terbaru | Catatan |
| --- | --- | --- | --- |
| `file_picker` | 8.3.7 | 13.6.0 | Tertinggal beberapa mayor. Batas resolusi saat ini 11.0.3. |
| `share_plus` | 10.1.4 | 13.3.1 | Batas resolusi 12.0.2. |
| `google_fonts` | 6.3.2 | 9.0.0 | Dikunci oleh dependensi lain. |
| `clerk_flutter` | 0.0.18-beta | Beta | Seluruh autentikasi bergantung pada paket pra-rilis. |
| Flutter SDK | 3.32.2 | – | Berusia sekitar 18 bulan. Constraint `sdk: >=3.2.0 <4.0.0` terlalu longgar untuk versi yang benar-benar diuji. |
| Backend | `uvicorn 0.30.6`, `pydantic 2.9.2`, `PyMuPDF 1.24.10`, `python-dotenv 1.0.1` | – | Berumur lebih tua dari FastAPI/Starlette yang sudah diperbarui. Audit ini tidak menjalankan `pip-audit`, jadi tidak ada klaim kerentanan baru. |

### Pekerjaan yang belum selesai

1. Commit dan push seluruh perubahan lokal (ditunda sesuai instruksi tahap audit).
2. Signing Android release, HTTPS, origin CORS dan `CLERK_AUTHORIZED_PARTIES` produksi, timeout ingress, serta instance produksi Clerk dan Supabase Third-Party Auth.
3. Rotasi `GEMINI_API_KEY` dan keputusan pembersihan riwayat Git untuk berkas Firebase lama.
4. Belum diuji menurut baseline: ekspor/share dossier ke aplikasi eksternal Android dan Semantic Scholar dengan API key nyata.
5. Ikon, nama, dan deskripsi aplikasi final (logo SVG belum dipakai).
6. Rilis ulang dokumentasi agar sinkron dengan 1.2.0.

## Batas audit

Yang **dijalankan**: `flutter analyze`, `flutter test`, backend `unittest`, `pip check`, `flutter pub outdated`, pembacaan kode (`main.py`, `library.py`, `clerk_auth.py`, `api_service.dart`, `workspace_repository.dart`, `main.dart`, migrasi SQL, manifest, Gradle), perbandingan terhadap Git, pencarian secret dan simbol tak terpakai, serta perbandingan isi dokumen terhadap kode.

Yang **tidak dijalankan**: login Clerk nyata, panggilan Supabase/Gemini/OpenAlex, `library_rls.sql` pada database, build atau instalasi APK, uji Chrome dan Android di perangkat, dan `pip-audit`. Klaim live pada baseline (CRUD Library, isolasi dua akun, sinkronisasi Android–Chrome, lima PDF telekomunikasi) tetap berstatus "sesuai laporan baseline" dan bukan hasil audit ini. Selain itu, dua kali pencarian pola secret hanya mencakup source dan `build/web`, bukan seluruh riwayat Git.
