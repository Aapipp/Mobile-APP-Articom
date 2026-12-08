# Audit & PRD Revisi Articomm

> Audit dan rencana di bawah merekam keadaan awal pada 8 Desember 2026. Keputusan implementasi aktif memakai Gemini API cloud. Lihat [PRD aktif](PRD.md) dan [arsitektur serta panduan QA](ARSITEKTUR_AI.md).

**Tanggal Audit & Perencanaan:** 8 Desember 2026  
**Ruang Lingkup:** Audit menyeluruh repositori **Articomm** (`articomm/flutter_app` dan `articomm/backend_fastapi`), inventaris agent/skill/workflow yang tersedia di lingkungan pengguna, serta PRD revisi dan rencana eksekusi menjelang demo Android (deadline besok).  
**Catatan Kepatuhan:** Dokumen ini disusun pada tahap audit & perencanaan tanpa mengubah source code aplikasi, memasang dependency baru, atau memindahkan file/agent.

---

## 1. Audit Repositori Articomm (Arsip)

### 1.1 Status Git, Branch, & Kondisi Working Tree
* **Status Git:** Folder root workspace (`articomm_project/`) maupun folder proyek (`articomm/`) **bukan repositori Git** (`git status` / `git branch` mengembalikan `fatal: not a git repository`). Karena itu, belum terdapat branch kerja, riwayat commit, maupun pelacakan diff untuk source code Flutter dan FastAPI Articomm.
* **Repositori `.git` yang terdeteksi di dalam workspace:** Hanya milik 3 proyek eksternal/pendukung:
  * `impeccable/.git`
  * `meetily/.git`
  * `articomm/flutter_app/superpowers/.git`
* **Implikasi Kolaborasi:** Sebelum pengerjaan paralel oleh 2 orang, inisialisasi Git di `articomm/` (atau `.gitignore` terukur agar `venv/`, `build/`, `.dart_tool/`, `.env`, dan file secret tidak ikut ter-commit) sangat disarankan agar penggabungan perubahan aman.

### 1.2 Ringkasan Struktur & Konfigurasi Proyek yang Diaudit
* **Dokumentasi & Aturan yang Dibaca:**
  * `articomm/README.md` — gambaran arsitektur awal (`docs/PRD.md`, `flutter_app/`, `backend_fastapi/`).
  * `articomm/flutter_app/README.md` — README bawaan template Flutter.
  * `articomm/docs/PRD.md` — PRD awal (menyebut 6 layar, Firebase Auth + OTP SMTP + Cloud Firestore).
  * `context_handoff_proyek_articomm.md` — catatan progres setup Firebase (`articomm-d5cb7`), `flutter_app`, dan `backend_fastapi`.
  * `C:\Users\AHMAD\agent-hub\AGENTS.md` — instruksi global agent (discovery skill pusat, penggunaan Context7, Playwright CLI, dan larangan baca secret / instalasi tanpa persetujuan).
* **Konfigurasi Flutter (`articomm/flutter_app/`):**
  * `pubspec.yaml`: Dart SDK `>=3.2.0 <4.0.0`. Dependency saat ini: `google_fonts`, `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`, `file_picker`, `http`, `share_plus`. **Belum ada** `clerk_flutter` dan `url_launcher`.
  * `android/app/build.gradle.kts`: `namespace = "com.articomm.app"`, `applicationId = "com.articomm.app"`, `minSdk = 23`, `ndkVersion = "27.0.12077973"`, plugin `com.google.gms.google-services`, Firebase BoM `35.2.0`.
  * `android/app/google-services.json`: Sudah ada di lokasi yang benar (`com.articomm.app`, project `articomm-d5cb7`).
  * `android/app/src/main/AndroidManifest.xml`: Hanya berisi izin standar template Flutter dan `<queries>` untuk `ACTION_PROCESS_TEXT`. **Belum ada** `<uses-permission android:name="android.permission.INTERNET"/>`, **belum ada** `android:usesCleartextTraffic="true"` (untuk koneksi HTTP lokal ke FastAPI pada Android 9+), dan **belum ada** `<queries>` `ACTION_VIEW` skema `https` untuk membuka link eksternal di Android 11+.
* **Konfigurasi Backend FastAPI (`articomm/backend_fastapi/`):**
  * `requirements.txt` & `venv/`: Paket terpasang di `venv` adalah `fastapi==0.115.0`, `uvicorn==0.30.6`, `PyMuPDF==1.24.10`, `pydantic==2.9.2`, `python-dotenv==1.0.1`, `python-multipart==0.0.12`. **Belum ada** klien HTTP (`httpx` atau `requests`) untuk memanggil API eksternal OpenAlex & Semantic Scholar.
  * File `.env`: `articomm/backend_fastapi/.env` **tidak ada** (hanya ada `.env.example` dengan variabel `SMTP_*`).

### 1.3 Penelusuran Alur Saat Ini & Status Komponen

| Alur / Komponen | Status Saat Audit | Penjelasan Teknis | Bukti File |
| :--- | :--- | :--- | :--- |
| **Splash Screen** | **Sudah Teruji (UI) / Masih Mock (Sesi)** | Animasi 3 tahap + tombol `Skip` teruji di widget test. Cek sesi membaca `WorkspaceRepository.hasActiveSession` (Firebase/Demo), **belum** cek sesi Clerk. | `articomm/flutter_app/lib/screens/splash_screen.dart` |
| **Login, Register, & OTP** | **Sudah Teruji (UI) / Baru Terlihat di Kode (Firebase/SMTP) / Belum Ada (Clerk)** | Form login, reset password sheet, registrasi, dan OTP 6-kotak (`123456` demo fallback) berjalan di widget test. Implementasi masih memakai `AuthService` (Firebase Auth + HTTP OTP FastAPI). **Login siap pakai Clerk belum ada**. | `articomm/flutter_app/lib/screens/login_screen.dart`, `register_screen.dart`, `otp_verification_screen.dart`, `services/auth_service.dart`, `articomm/backend_fastapi/app/services/otp_service.py` |
| **Home Dashboard** | **Sudah Teruji (UI) / Masih Mock (Data)** | Adaptif (`NavigationBar` mobile & `NavigationRail` desktop), 4 tab (`Overview`, `Library`, `Analyze`, `Profile`), teruji di `360×780` dan `1366×840`. Data korpus 5 paper, metrik, dan Library berasal dari list statis in-memory. | `articomm/flutter_app/lib/screens/home_dashboard_screen.dart`, `lib/data/workspace_repository.dart` |
| **Analyze / Upload PDF** | **Sudah Teruji (Simulasi) / Baru Terlihat di Kode (HTTP Upload)** | Picker PDF (`file_picker` dengan `withData: true` & `Uint8List`) aman untuk Android dan Web. Namun `ApiConstants.baseUrl` hardcoded `http://10.0.2.2:8000` (khusus emulator Android) dan otomatis *fallback* ke `buildSyntheticResult()` (mock) saat backend tidak aktif. | `articomm/flutter_app/lib/screens/upload_journal_screen.dart`, `lib/services/api_service.dart`, `lib/core/constants/api_constants.dart` |
| **Ekstraksi PDF Backend** | **Baru Terlihat di Kode** | Fungsi `extract_text_from_pdf()` membaca teks seluruh halaman dan metadata PDF menggunakan `PyMuPDF` (`fitz`). Belum diuji end-to-end melalui HTTP dengan PDF jurnal telekomunikasi asli. | `articomm/backend_fastapi/app/services/pdf_extractor.py`, `app/main.py` |
| **Klasifikasi & Resume PDF** | **Masih Mock / Placeholder** | `scibert_classifier.py` hanya mengecek keyword sederhana (`"6g"`, `"lora"`, `"fiber"`). `info_extractor.py` hanya mengambil `text[:220]` untuk `research_topic`, sedangkan 4 field lain string statis hardcoded. Belum ada field *ringkasan singkat*, *hasil utama*, dan *kesimpulan & batasan* dari isi PDF asli. | `articomm/backend_fastapi/app/services/scibert_classifier.py`, `app/services/info_extractor.py`, `app/schemas.py` |
| **Rekomendasi Artikel Mirip** | **Masih Mock / Belum Ada Integrasi Eksternal** | `sbert_similarity.py` mengembalikan 2 item hardcoded tanpa membaca teks PDF. Integrasi **OpenAlex**, **Semantic Scholar**, deduplikasi, filter artikel sumber, ranking kemiripan, dan URL open-access PDF/DOI **belum ada**. | `articomm/backend_fastapi/app/services/sbert_similarity.py`, `articomm/flutter_app/lib/models/analysis_result_model.dart` |
| **Analysis Result Screen** | **Sudah Teruji (UI Mock)** | Menampilkan status, header, skor klasifikasi, 5 parameter terpisah, dan kartu similar paper (buka bottom sheet tanpa link eksternal). Belum memakai layout **1 Card Resume 8 bagian** + **maksimal 5 link** yang dimuat progresif. | `articomm/flutter_app/lib/screens/analysis_result_screen.dart` |
| **Profile / About** | **Belum Ada (Versi Revisi)** | Tab Profile saat ini berisi info demo/Firebase, tombol test `/health`, simulator state (`Normal/Loading/Empty/Error`), dan Sign Out. **Belum ada** deskripsi aplikasi dan daftar pembuat (**Foto, Nama, NIM, Kelas**). | `articomm/flutter_app/lib/screens/home_dashboard_screen.dart` (`_buildProfileTab`) |

### 1.4 Hasil Pemeriksaan Read-Only & Daftar Blocker
Pemeriksaan dijalankan tanpa mengubah kode atau menginstal dependency:
1. **`flutter analyze` (di `articomm/flutter_app/`):** `No issues found!` (0 error, 0 warning, 0 info).
2. **`flutter test` (di `articomm/flutter_app/`):** `3/3 All tests passed!` (`test/widget_test.dart` mencakup viewport Android `360×780`, Chrome `1366×840`, dan alur OTP).
3. **Import & Route Check FastAPI (`articomm/backend_fastapi/venv/Scripts/python.exe`):** `app.main` berhasil diimpor dengan 8 route aktif (`/openapi.json`, `/docs`, `/docs/oauth2-redirect`, `/redoc`, `/health`, `/api/v1/auth/send-otp`, `/api/v1/auth/verify-otp`, `/api/v1/analyze`).
4. **`adb devices`:** Kosong (belum ada emulator atau perangkat fisik Android tersambung saat audit).

**Blocker Kritis yang Ditemukan:**
1. **Bug Startup Chrome `#/login` (Sudah Direproduksi & Diperbaiki):** Saat URL berubah ke `#/login` atau di-refresh langsung di Chrome, `AuthService` menginisialisasi `GoogleSignIn()` secara *eager* sehingga `google_sign_in_web` melempar uncaught `AssertionError` (`ClientID not set`), sementara `MaterialApp` tanpa `onGenerateInitialRoutes` menumpuk `'/'` (`SplashScreen`) di bawah `'/login'`. Hal ini membuat layar tertahan/gagal transisi bersih ke Login. **Perbaikan:** lazy-init `GoogleSignIn`, tambahkan `onGenerateInitialRoutes`, sederhanakan Splash, dan selesaikan cek sesi via `checkActiveSession()` ber-timeout.
2. **Backend Resume & Rekomendasi masih mock:** `info_extractor.py` dan `sbert_similarity.py` belum mengolah isi PDF asli maupun memanggil OpenAlex & Semantic Scholar.
3. **Izin Android & Cleartext HTTP belum ada:** `AndroidManifest.xml` belum mendeklarasikan `INTERNET`, `usesCleartextTraffic="true"` (penting jika demo memakai HTTP lokal ke laptop/emulator), dan `<queries>` `ACTION_VIEW` `https` (untuk membuka link PDF/DOI dari Android 11+).
4. **URL Backend & Info Internal Tim:** URL backend (`ApiConstants.baseUrl`), status koneksi `/health`, dan simulator masih terlihat/perlu dipisahkan agar hanya menjadi alat internal tim dan bukan elemen utama UI pengguna.
5. **Dependency Belum Terpasang:** `clerk_flutter` dan `url_launcher` belum ada di `pubspec.yaml`; klien HTTP (`httpx`) belum ada di `backend_fastapi/requirements.txt`.
6. **Konfigurasi Clerk Belum Tersedia:** Belum ada `Clerk Publishable Key` di proyek Flutter.
7. **Perangkat Demo & Git Belum Siap:** `adb devices` masih kosong dan folder `articomm/` belum di-inisialisasi Git untuk koordinasi 2 developer.

---

## 2. Inventaris Agent, Skill, Workflow, & Instruksi yang Tersedia

### 2.1 Inventaris Agent & Skill yang Ditemukan
Pemeriksaan mencakup workspace `articomm_project/`, `C:\Users\AHMAD\agent-hub`, `C:\Users\AHMAD\.agents`, `C:\Users\AHMAD\.gemini\config`, `C:\Users\AHMAD\.codex`, `C:\Users\AHMAD\.config\opencode`, `C:\Users\AHMAD\.claude`, `C:\Users\AHMAD\.hermes`, dan `D:\AHMAD\agent-hub-tools`.

| Nama / Ekosistem | Lokasi Terdeteksi | Fungsi Utama | Cara Mengaktifkan / Memakai | Tugas Articomm yang Bisa Dibantu |
| :--- | :--- | :--- | :--- | :--- |
| **Antigravity Skill Koleksi Pusat (47 Skill)** | `C:\Users\AHMAD\.agents\skills` (tertaut via junction ke `C:\Users\AHMAD\.gemini\config\skills`), diatur oleh `C:\Users\AHMAD\agent-hub\AGENTS.md` | Koleksi skill lintas-domain (Flutter, Android, API design, debugging, TDD, PDF, review) | Otomatis terbaca oleh Antigravity IDE / Codex CLI saat task cocok; cukup sebut nama skill (mis. `flutter-development`, `api-and-interface-design`) | Pengembangan Flutter & Android, desain kontrak REST API `/resume` & `/recommendations`, debugging error APK, dan review kode |
| **Plugin Terpasang Antigravity** (`android-cli-plugin`, `firebase`, `modern-web-guidance-plugin`) | `C:\Users\AHMAD\.gemini\config\plugins` | Tooling CLI Android Device Hub / emulator / Compose / Firebase | Aktif otomatis di Antigravity IDE; gunakan `android-cli` / `android-device-hub` saat menguji emulator atau perangkat Android | Mengecek emulator/HP Android, logcat, screenshot UI Android, dan build verification |
| **Impeccable (Skill + 5 Sub-Agent)** | `impeccable/.agent/skills/impeccable/SKILL.md` dan `impeccable/.claude/agents/` (`impeccable-finish-reviewer`, `impeccable-documenter`, `impeccable-asset-producer`, `impeccable-manual-edit-applier`, `impeccable-motion-reviewer`) | Audit UX/UI, polish layout, hirarki tipografi, konsistensi warna, dan hardening state UI | Rujuk langsung path `impeccable/.agent/skills/impeccable/SKILL.md` (atau panggil `/impeccable polish` / `/impeccable harden` bila command tersedia) | Memoles layar Home yang bersih, 1 Card Resume yang mudah dibaca, state loading/error rekomendasi, dan halaman Profile/About |
| **Superpowers (14 Skill Workflow)** | `articomm/flutter_app/superpowers/skills/` (`writing-plans`, `executing-plans`, `test-driven-development`, `systematic-debugging`, `verification-before-completion`, `requesting-code-review`, dll.) | Kerangka disiplin engineering: perencanaan terstruktur, TDD, root-cause debugging, dan verifikasi berbasis bukti | Rujuk `SKILL.md` yang relevan di folder tersebut dalam prompt kerja | Menyusun plan implementasi per fase, TDD untuk parser Resume & deduplikasi OpenAlex/Semantic Scholar, serta gate verifikasi sebelum demo |
| **Codex CLI (`AGENTS.md` + 47 Skill)** | `C:\Users\AHMAD\.codex\AGENTS.md` | Agent coding terminal mandiri yang membaca aturan global & 47 skill pusat | Jalankan `codex` di terminal dari folder target (`articomm/backend_fastapi` atau `articomm/flutter_app`) | Mengerjakan backend FastAPI (PyMuPDF Resume extractor + OpenAlex/Semantic Scholar + pytest) secara paralel sementara orang/sesi lain mengerjakan Flutter |
| **OpenCode & Hermes** | `C:\Users\AHMAD\.config\opencode` dan `C:\Users\AHMAD\.hermes` | Agent CLI alternatif dengan direktori skill lokal | Jalankan via CLI masing-masing (catatan: OpenCode memuat `caveman/SKILL.md` secara tetap) | Cadangan untuk task terisolasi (mis. skrip pengujian API eksternal) jika diperlukan |
| **Shared Dev Tools** | `D:\AHMAD\agent-hub-tools\node\playwright-cli.cmd`, `D:\AHMAD\agent-hub-tools\documents\Scripts\python.exe`, serta `Context7 Remote` MCP | Browser smoke test (`playwright-cli`), utility Python dokumen, dan lookup dokumentasi library versi terbaru | Panggil MCP Context7 di sesi agent untuk mengecek API terbaru `clerk_flutter`, `url_launcher`, OpenAlex, & Semantic Scholar | Memastikan integrasi `clerk_flutter` dan `url_launcher` sesuai versi SDK saat implementasi |

### 2.2 Usulan Cara Memakai & Menautkan Agent (Tanpa Mengeksekusi)
* **Prinsip Tanpa Duplikasi:** Jangan memindahkan atau menyalin folder `superpowers/` atau `impeccable/` ke lokasi lain. Keduanya sudah berada di dalam workspace `articomm_project/` dan 47 skill pusat sudah terhubung melalui `C:\Users\AHMAD\.agents\skills` serta `C:\Users\AHMAD\.gemini\config\skills`.
* **Usulan Penautan Ringan (Opsional untuk Tahap Implementasi):**
  1. Buat **satu file `articomm/AGENTS.md`** berisi 15–20 baris aturan ringkas proyek (tujuan demo, daftar 5 halaman final, palet warna yang dipertahankan, endpoint API, serta referensi ke `articomm/docs/AUDIT_PRD_ARTICOMM.md`). Dengan begitu, baik Antigravity, Codex CLI, maupun OpenCode yang dijalankan di dalam `articomm/` langsung memahami konteks tanpa perlu mengimpor folder skill baru.
  2. Tetap panggil `impeccable` dan `superpowers` melalui **path asalnya** (`../../impeccable/.agent/skills/impeccable/SKILL.md` atau `superpowers/skills/.../SKILL.md`).

### 2.3 Lokasi yang Sudah Diperiksa & Jika Ada Agent Custom Lain
* **Lokasi yang sudah diperiksa dalam sesi ini:** `articomm_project/` (termasuk `articomm/`, `impeccable/`, `meetily/`), `C:\Users\AHMAD\agent-hub`, `C:\Users\AHMAD\.agents`, `C:\Users\AHMAD\.gemini\config`, `C:\Users\AHMAD\.claude`, `C:\Users\AHMAD\.codex`, `C:\Users\AHMAD\.config\opencode`, `C:\Users\AHMAD\.hermes`, dan `D:\AHMAD\agent-hub-tools`.
* **Catatan:** Di `C:\Users\AHMAD\.claude\agents` dan `C:\Users\AHMAD\.codex\agents` tidak ditemukan file definisi agent custom tambahan; agent khusus UI berasal dari `impeccable/.claude/agents/` dan workflow engineering berasal dari `articomm/flutter_app/superpowers/skills/`.
* **Jika Anda memiliki agent buatan sendiri di lokasi lain** (misalnya di folder proyek lain pada `D:\AHMAD\Documents\...` atau repositori khusus agent pribadi), mohon berikan **path spesifik folder tersebut** (contoh: `D:\AHMAD\Documents\<nama-folder-agent>`) agar dapat dimasukkan ke daftar referensi tim.

---

## 3. PRD Revisi Articomm

### 3.1 Tujuan Produk & Prinsip Desain
* **Fokus Produk:** Aplikasi mobile Android (dan kompatibel Chrome untuk pengembangan cepat) untuk **meringkas artikel ilmiah telekomunikasi dari file PDF asli** menjadi satu kartu **Resume** terstruktur, lalu merekomendasikan **maksimal 5 artikel mirip** dari basis data literatur terbuka (**OpenAlex** dan **Semantic Scholar**).
* **Pertahankan Fondasi yang Layak:**
  * Pertahankan palet warna `AppColors` (`primary: #004AC6`, `primaryContainer: #1D4ED8`, `surface: #F8FAFF`, `surfaceContainerLow: #F1F5FD`, `onSurface: #0F172A`), tipografi (`Inter` + `JetBrains Mono` tabular), dan komponen bersama di `articomm/flutter_app/lib/core/widgets/articomm_design.dart` (`SurfaceCard`, `StatusBadge`, `InlineBanner`, `SkeletonBlock`, `ResponsiveViewport`).
  * Pertahankan kerangka `FastAPI` + `PyMuPDF` (`fitz`) di `articomm/backend_fastapi/`.
* **Aturan Ketat Pemisahan UI Pengguna vs Info Internal Tim:**
  * **Antarmuka pengguna final harus bersih dari detail teknis/developer.** Nama penyedia pencarian eksternal (*OpenAlex*, *Semantic Scholar*), skor internal (*confidence*, *similarity score*), status koneksi backend (`/health`, pengubah URL), simulator state, dan log developer **hanya untuk tim/pengembang** (mis. via log server, debug flag/build internal, atau test suite), **tidak ditampilkan pada UI pengguna**.

### 3.2 Spesifikasi Fitur Utama

#### Fitur 1 — Resume Artikel PDF (Prioritas #1)
* **Alur:** Pengguna masuk ke layar **Analyze**, memilih 1 file PDF jurnal telekomunikasi (maksimal 25 MB), lalu menekan tombol **Analisis**.
* **Pemrosesan Backend (`POST /api/v1/resume`):**
  1. Validasi file `.pdf` dan ukuran (`≤ 25 MB`).
  2. Ekstrak teks per halaman & struktur section menggunakan `PyMuPDF` (`fitz`), gunakan blok teks dari PDF dan batas heading untuk menemukan abstrak asli. Tolak dengan pesan jelas (`422`) jika PDF hasil scan tanpa text layer.
  3. Susun **8 komponen wajib** dari teks asli PyMuPDF menggunakan Gemini 3.1 Flash-Lite dengan response schema. FastAPI memvalidasi JSON dan kategori topik dengan Pydantic:
     1. **Judul** (`title`) — diambil Gemini dari judul asli yang muncul dalam teks PDF.
     2. **Ringkasan Singkat** (`short_summary`) — sintesis padat 2–4 kalimat dari Abstrak / inti kontribusi artikel.
     3. **Topik** (`topic`) — klasifikasi domain telekomunikasi (mis. *5G/6G & MIMO*, *IoT & LPWAN*, *Optical Fiber*, *Satellite NTN*, *Wireless Security*, *Network Optimization*) beserta sub-topik/kata kunci yang ditemukan di dokumen.
     4. **Masalah dan Tujuan** (`problem_and_objective`) — rumusan masalah dan tujuan penelitian yang diekstrak dari *Abstract* dan *Introduction*.
     5. **Metode** (`method`) — pendekatan, algoritma, arsitektur, atau protokol yang diusulkan dari bagian *Methodology / System Model / Proposed Approach*.
     6. **Data dan Pengujian** (`data_and_testing`) — dataset, skenario simulasi, testbed, parameter kanal/frekuensi, atau perangkat uji (*MATLAB, NS-3, DeepMIMO, USRP, 3GPP channel*, dll.).
     7. **Hasil Utama** (`key_results`) — temuan kuantitatif/kualitatif utama beserta metrik (*throughput, BER, SNR, latency, spectral efficiency, accuracy, PDR*) dari *Results / Evaluation*.
     8. **Kesimpulan dan Batasan** (`conclusion_and_limitations`) — kesimpulan utama serta keterbatasan/future work dari *Conclusion / Limitations*.
* **Tampilan UI:** Ditampilkan dalam **1 Card Resume** utuh yang terstruktur (8 bagian tertata vertikal dengan label jelas, mudah dipindai, dilengkapi tombol salin/ekspor ringkasan bila perlu).

#### Fitur 2 — Rekomendasi Artikel Mirip (OpenAlex + Semantic Scholar)
* **Pemrosesan Backend (`POST /api/v1/recommendations`):**
  * **Input:** `title`, `topic` / `keywords`, dan `abstract_or_summary` hasil ekstraksi Fitur 1.
  * **Pengambilan Kandidat Paralel (`httpx.AsyncClient` dengan timeout per sumber ~6–8 detik):**
    1. **OpenAlex Works API** (`GET https://api.openalex.org/works?search=...&per-page=12&select=id,doi,title,publication_year,primary_location,open_access,abstract_inverted_index`)
    2. **Semantic Scholar Graph API** (`GET https://api.semanticscholar.org/graph/v1/paper/search?query=...&limit=12&fields=title,year,externalIds,url,openAccessPdf,abstract,venue`)
  * **Pipeline Pembersihan & Peringkatan:**
    1. **Normalisasi:** Bersihkan judul (lowercase, hapus tanda baca/spasi ganda) dan normalisasi DOI (`https://doi.org/...` → `10.xxxx/...`).
    2. **Hapus Artikel Sumber:** Buang kandidat jika DOI sama dengan artikel sumber atau kemiripan judul terhadap artikel sumber sangat tinggi (mis. `>= 0.88` Jaccard/token ratio).
    3. **Deduplikasi Lintas Sumber:** Jika artikel yang sama muncul di OpenAlex dan Semantic Scholar (DOI sama atau judul identik/mendekati identik), gabungkan menjadi satu entri dan pertahankan metadata tautan terbaik.
    4. **Skoring Kemiripan:** Hitung skor kemiripan konten (kombinasi TF-IDF cosine / token overlap berbobot antara `(judul + topik + ringkasan sumber)` melawan `(judul + abstrak kandidat)`), urutkan menurun, lalu ambil **maksimal 5 kandidat terbaik** (hanya yang memiliki minimal 1 tautan valid).
  * **Prioritas Tautan per Artikel Rekomendasi:**
    1. **PDF Open Access** (`open_access.oa_url` / `openAccessPdf.url`) — badge label `PDF Open Access`
    2. **DOI** (`https://doi.org/<doi>`) — badge label `DOI`
    3. **Halaman Artikel** (`primary_location.landing_page_url` / `url` Semantic Scholar) — badge label `Article Page`
* **Tampilan Progresif & Tahan Gagal Parsial:**
  * Begitu `POST /api/v1/resume` selesai, **1 Card Resume langsung tampil** tanpa menunggu rekomendasi.
  * Layar Analyze memanggil `POST /api/v1/recommendations` secara asinkron di belakang layar; bagian di bawah Resume menampilkan *skeleton loading* dengan teks status ringkas untuk pengguna: **`"Mencari artikel mirip…"`** (tanpa menyebut nama penyedia pencarian *OpenAlex/Semantic Scholar*).
  * Jika **satu sumber gagal** (timeout / rate-limit 429 / error jaringan), backend tetap mengembalikan daftar artikel dari sumber yang berhasil (metadata `sources_status` hanya dicatat untuk log/diagnostik tim, tidak mengekspos nama penyedia atau skor internal ke pengguna).
  * Jika **kedua sumber gagal**, Card Resume tetap utuh dan di bagian rekomendasi muncul pesan singkat yang ramah dengan tombol **Coba Lagi**.
  * Setiap item rekomendasi (maksimal 5) ditampilkan sebagai **judul artikel mirip yang bisa diklik** (`url_launcher` mode `LaunchMode.externalApplication`, dengan prioritas URL `PDF Open Access > DOI > Halaman Artikel`) tanpa menampilkan skor kemiripan internal ataupun nama penyedia API.

#### Fitur 3 — Autentikasi Siap Pakai (Clerk)
* Gantikan alur custom Login/Register/OTP/Firebase Auth pada antarmuka dengan **komponen siap pakai dari `clerk_flutter`** (`ClerkAuth` / `ClerkAuthentication` widget).
* Pastikan pengguna bisa sign in / sign up langsung menggunakan layar bawaan Clerk yang dibungkus dalam tema warna Articomm (`AppColors`), lalu diarahkan ke **Home**.
* Tombol **Keluar** tersedia di **Profile / About** untuk mengakhiri sesi Clerk dan kembali ke layar Login.

### 3.3 Arsitektur 5 Halaman Final & Navigasi Bawah (3 Tab)

**Navigasi Bawah (Bottom Navigation Bar):** Tepat **3 tab** — **Home**, **Analyze**, **Profile**.

| # | Halaman | Fungsi & Komponen Utama |
| :---: | :--- | :--- |
| **1** | **Splash** | Cukup menampilkan **logo Articomm** secara bersih selama pengecekan sesi berlangsung (tanpa teks Stage 1/3–3/3, tanpa badge teknis, dan tanpa tombol Skip). Selesai cek sesi langsung pindah ke **Home** (jika login) atau **Login** (jika belum). |
| **2** | **Login (Clerk)** | Header ringkas brand Articomm + widget autentikasi siap pakai dari `clerk_flutter`. |
| **3** | **Home** | Halaman bersih & fokus bertema warna Articomm dengan **tombol utama `Analisis Artikel`** yang langsung mengarahkan ke tab/layar **Analyze**. |
| **4** | **Analyze** | 1) Pemilih **1 PDF telekomunikasi** + tombol **Analisis**. 2) Saat ekstraksi berjalan tampil indikator loading yang jelas. 3) Hasil utama berupa **1 Card Resume** (8 bagian dari isi PDF asli). 4) Di bawahnya tampil seksi **Artikel Mirip** dengan status **`"Mencari artikel mirip…"`** saat memuat, lalu maksimal **5 judul artikel mirip yang bisa diklik** (link prioritas `PDF Open Access > DOI > Halaman Artikel`). |
| **5** | **Profile / About** | Berisi **deskripsi singkat Articomm**, daftar pembuat (**Foto, Nama, NIM, dan Kelas** untuk setiap anggota tim), serta tombol **Keluar**. *(Catatan: status koneksi backend, pengubah URL demo, simulator, dan log developer disimpan khusus tim — tidak ditampilkan di UI ini).* |

---

#### Implementasi AI aktif

Resume dan klasifikasi menggunakan `gemini-3.1-flash-lite`. Untuk Artikel Mirip, `gemini-embedding-001` membuat vektor dari judul dan abstrak asli yang tersedia. FastAPI mengurutkan vektor kandidat OpenAlex dan Semantic Scholar dengan cosine similarity dan mengembalikan maksimal lima tautan. Detail implementasi, timeout, cache, kuota, dan pengujian tersedia di [Arsitektur AI](ARSITEKTUR_AI.md).

## 4. Hasil Audit Terstruktur dan Rencana Awal (Arsip)

### 4.1 Tabel Audit vs Target PRD Revisi

| Bagian Proyek | Kondisi Sekarang | Bukti File | Perubahan yang Dibutuhkan |
| :--- | :--- | :--- | :--- |
| **Splash & Session Routing** | Splash sudah dibersihkan menjadi logo Articomm + pengecekan sesi deterministik (`checkActiveSession`), serta `onGenerateInitialRoutes` telah dipasang untuk mencegah tumpukan route ganda saat refresh `#/login`. Cek sesi masih membaca Firebase/Demo sebelum migrasi ke Clerk. | `articomm/flutter_app/lib/screens/splash_screen.dart`, `lib/main.dart`, `lib/data/workspace_repository.dart` | Sambungkan pengecekan sesi ke Clerk pada Fase 3 dan rapikan route navigasi bawah menjadi 3 tab (**Home**, **Analyze**, **Profile**). |
| **Autentikasi (Login/Register/OTP)** | Memakai layar custom Login, Register, dan OTP 6-digit + Firebase Auth (`GoogleSignIn` kini sudah lazy-init agar Chrome aman). | `articomm/flutter_app/lib/screens/login_screen.dart`, `register_screen.dart`, `otp_verification_screen.dart`, `services/auth_service.dart`, `pubspec.yaml` | Pasang `clerk_flutter`, konfigurasikan Publishable Key Clerk, tampilkan widget autentikasi siap pakai Clerk di layar Login, dan nonaktifkan layar OTP custom dari alur utama. |
| **Home Screen** | Memuat hero banner, 4 kartu statistik mock, filter topik, daftar 5 paper mock, dan 4 tab bottom nav (`Overview`, `Library`, `Analyze`, `Profile`). | `articomm/flutter_app/lib/screens/home_dashboard_screen.dart`, `lib/data/workspace_repository.dart` | Sederhanakan menjadi **Home bersih** bertema palet `AppColors` dengan **tombol utama `Analisis Artikel`** dan navigasi bawah 3 tab (**Home**, **Analyze**, **Profile**). |
| **Analyze & Result UI** | Terpisah antara `UploadJournalScreen` (ada sample preset + fallback mock) dan `AnalysisResultScreen` (banyak card terpisah, skor internal, & bottom sheet similar paper). | `articomm/flutter_app/lib/screens/upload_journal_screen.dart`, `analysis_result_screen.dart`, `lib/models/analysis_result_model.dart`, `lib/services/api_service.dart` | Gabungkan menjadi alur **Analyze**: pilih 1 PDF → tekan **Analisis** → tampilkan **1 Card Resume (8 bagian)** dari isi PDF asli → di bawahnya tampilkan status **`"Mencari artikel mirip…"`** lalu maksimal **5 judul artikel mirip yang bisa diklik** (`url_launcher`), tanpa mengekspos nama penyedia maupun skor internal. |
| **Backend Ekstraksi & Resume** | `pdf_extractor.py` sudah membaca teks PDF asli via PyMuPDF, tetapi `info_extractor.py` & `scibert_classifier.py` masih placeholder/rule-based dangkal tanpa 8 field Resume. | `articomm/backend_fastapi/app/main.py`, `app/schemas.py`, `app/services/pdf_extractor.py`, `app/services/info_extractor.py`, `app/services/scibert_classifier.py` | Buat endpoint `POST /api/v1/resume` + parser section & ekstraktor nyata dari teks PyMuPDF yang mengisi **8 field Resume** (Judul, Ringkasan Singkat, Topik, Masalah & Tujuan, Metode, Data & Pengujian, Hasil Utama, Kesimpulan & Batasan) + `query_keywords` untuk Fitur 2. |
| **Backend Rekomendasi Eksternal** | `sbert_similarity.py` mengembalikan 2 item statis hardcoded. | `articomm/backend_fastapi/app/services/sbert_similarity.py`, `articomm/backend_fastapi/requirements.txt` | Tambahkan endpoint `POST /api/v1/recommendations` dengan klien HTTP async (`httpx`) ke **OpenAlex** & **Semantic Scholar**, deduplikasi, filter artikel sumber, ranking kemiripan, prioritas link (`OA PDF > DOI > Article Page`), max 5 hasil, dan logging status per sumber khusus tim. |
| **Profile / About** | Berisi info akun demo/Firebase, UI state simulator, dan test `/health` (elemen developer masih tampil di UI) tanpa profil tim pembuat. | `articomm/flutter_app/lib/screens/home_dashboard_screen.dart` (`_buildProfileTab`) | Ubah menjadi halaman **Profile / About** bersih berisi: **deskripsi Articomm**, biodata pembuat (**Foto, Nama, NIM, Kelas**), dan tombol **Keluar**. Pindahkan/hapus status koneksi backend, simulator, dan log developer dari UI pengguna (khusus tim via `--dart-define`/debug). |
| **Konfigurasi Android & Jaringan** | `AndroidManifest.xml` belum punya izin `INTERNET`, `usesCleartextTraffic`, dan `<queries>` `https`. `ApiConstants.baseUrl` hardcoded `10.0.2.2`. | `articomm/flutter_app/android/app/src/main/AndroidManifest.xml`, `lib/core/constants/api_constants.dart` | Tambahkan izin `INTERNET`, `android:usesCleartextTraffic="true"`, `<queries>` `ACTION_VIEW` `https`, serta dukung `--dart-define=API_BASE_URL=...` agar bisa diarahkan ke IP laptop saat demo Android tanpa membocorkan panel dev ke UI pengguna. |

### 4.2 Alur Pengguna End-to-End (Target Revisi)
1. **Splash:** Aplikasi dibuka → Splash menampilkan **logo Articomm** selama mengecek sesi Clerk → jika belum login ke **Login (Clerk)**; jika sudah login ke **Home**.
2. **Login (Clerk):** Pengguna masuk atau mendaftar melalui antarmuka siap pakai Clerk → berhasil masuk → diarahkan ke **Home**.
3. **Home:** Pengguna melihat tampilan bersih Articomm dengan navigasi bawah 3 tab (**Home**, **Analyze**, **Profile**) dan menekan tombol utama **Analisis Artikel** → berpindah ke **Analyze**.
4. **Analyze — Langkah 1 (Resume):** Pengguna memilih 1 file PDF artikel telekomunikasi dari penyimpanan HP → menekan **Analisis** → *loading state* berjalan → **1 Card Resume** tampil dengan 8 poin hasil ekstraksi PDF asli.
5. **Analyze — Langkah 2 (Rekomendasi Progresif):** Saat Card Resume sudah bisa dibaca, di bawahnya tampil status **`"Mencari artikel mirip…"`** → setelah selesai, tampil maksimal **5 judul artikel mirip yang bisa diklik** (prioritas PDF Open Access → DOI → halaman artikel, tanpa nama penyedia atau skor internal). Mengetuk salah satu judul membuka artikel/PDF di browser/PDF viewer perangkat Android.
6. **Profile / About:** Dari navigasi bawah tab **Profile**, pengguna melihat deskripsi Articomm, **Foto, Nama, NIM, dan Kelas** setiap pembuat, serta tombol **Keluar** untuk mengakhiri sesi dan kembali ke Login.

### 4.3 Kriteria Lulus Demo di Android
Demo pada perangkat/emulator Android dinyatakan **LULUS** jika seluruh poin berikut terbukti saat dijalankan langsung:
- [ ] **Splash → Clerk Auth:** Splash hanya menampilkan logo Articomm saat cek sesi lalu cepat berpindah tanpa tertahan; layar Login Clerk tampil rapi dan user berhasil sign-in hingga masuk ke Home (serta tombol **Keluar** kembali ke Login).
- [ ] **Home Bersih & Navigasi 3 Tab:** Navigasi bawah tepat 3 tab (**Home**, **Analyze**, **Profile**); Home bersih dengan tombol utama **Analisis Artikel** tanpa kartu dummy maupun kontrol developer.
- [ ] **Resume dari PDF Asli (Fitur 1):** Memilih 1 PDF artikel telekomunikasi asli dari penyimpanan Android, menekan **Analisis**, dan dalam waktu wajar tampil **1 Card Resume** yang isinya benar-benar berasal dari PDF tersebut (bukan teks template/hardcoded), lengkap semua **8 bagian** (Judul, Ringkasan Singkat, Topik, Masalah & Tujuan, Metode, Data & Pengujian, Hasil Utama, Kesimpulan & Batasan).
- [ ] **Rekomendasi Progresif & Link Aktif (Fitur 2):** Card Resume sudah tampil sementara bagian bawah menunjukkan status **`"Mencari artikel mirip…"`**; kemudian maksimal **5 judul artikel mirip** muncul (bebas duplikat, tidak mengandung artikel sumber, tanpa skor internal/nama penyedia), dan mengetuk judul membuka PDF Open Access / DOI / halaman artikel di browser Android.
- [ ] **Ketahanan Gagal Parsial:** Jika salah satu sumber gagal/timeout di backend, hasil dari sumber lain tetap muncul tanpa merusak Card Resume dan tanpa menampilkan error teknis mentah ke pengguna.
- [ ] **Profile / About Lengkap:** Menampilkan deskripsi Articomm, **Foto, Nama, NIM, dan Kelas** tiap pembuat secara rapi tanpa overflow di layar HP, serta tombol **Keluar** yang berfungsi.
- [ ] **Verifikasi Teknis:** `flutter analyze` bebas error, `flutter test` lulus, dan endpoint backend lulus pada minimal 2 PDF telekomunikasi berbeda.

### 4.4 Urutan Implementasi Berdasarkan Dependensi & Deadline Besok

| Urutan | Fase & Target | Ketergantungan | Estimasi Fokus |
| :---: | :--- | :--- | :--- |
| **Fase 1 (Prioritas #1)** | **Backend `POST /api/v1/resume` nyata + Flutter layar Analyze menampilkan 1 Card Resume (8 bagian) dari 1 PDF asli** + update `AndroidManifest.xml` (`INTERNET`, `usesCleartextTraffic`) + URL backend fleksibel. | Tidak bergantung pada Clerk maupun API eksternal. **Harus selesai pertama** agar jalur inti PDF → Resume sudah hidup untuk demo. | Pagi / Blok 1 |
| **Fase 2** | **Backend `POST /api/v1/recommendations` (OpenAlex + Semantic Scholar, dedup, filter sumber, ranking, prioritas link OA PDF → DOI → URL, `sources_status`) + Flutter progressive fetch + `url_launcher` + `<queries>` HTTPS**. | Bergantung pada output `title`, `topic/keywords`, dan `short_summary` dari Fase 1. | Siang / Blok 2 |
| **Fase 3** | **Integrasi Login siap pakai Clerk (`clerk_flutter`)** di `main.dart`, `Splash`, `Login`, dan tombol Sign Out di `Profile/About`. | Butuh `Clerk Publishable Key` dari dashboard Clerk dan penyesuaian dependency `pubspec.yaml`. | Sore / Blok 3 |
| **Fase 4** | **Penyederhanaan Home & Halaman Profile/About** (deskripsi aplikasi + aset **Foto, Nama, NIM, Kelas** seluruh pembuat, mempertahankan palet warna `AppColors`). | Butuh file foto anggota tim, daftar Nama, NIM, Kelas, serta teks deskripsi final. | Malam / Blok 4 |
| **Fase 5** | **Integrasi & Uji Demo Android Real-Device / Emulator** (`flutter analyze`, `flutter test`, build APK / `flutter run`, uji 2–3 PDF telekomunikasi nyata, uji klik link & partial failure). | Seluruh Fase 1–4 selesai dan backend FastAPI aktif pada jaringan yang terjangkau HP Android. | Final / Sebelum Demo |

### 4.5 Pembagian Tugas 2 Orang + Pemanfaatan Agent

| Pemilik | Lingkup Tugas Utama | Fase Terkait | Agent & Skill yang Dipakai (Dari Lokasi Asalnya) |
| :--- | :--- | :--- | :--- |
| **Orang 1 (Backend FastAPI, Ekstraksi PDF, & API Rekomendasi)** | 1. Implementasi parser & ekstraktor 8-bagian Resume nyata di `pdf_extractor.py` + `info_extractor.py` + `scibert_classifier.py` (`POST /api/v1/resume`).<br>2. Implementasi klien async **OpenAlex + Semantic Scholar**, deduplikasi, filter artikel sumber, scoring kemiripan, prioritas link (`OA PDF > DOI > URL`), dan `sources_status` (`POST /api/v1/recommendations`).<br>3. Tambahkan tes otomatis endpoint memakai PDF telekomunikasi asli + mock test partial failure. | Fase 1 (Backend), Fase 2 (Backend), Fase 5 (Run server `--host 0.0.0.0 --port 8000` & uji endpoint) | • **Codex CLI** (`C:\Users\AHMAD\.codex\AGENTS.md`) atau sesi Antigravity paralel<br>• Skill: `api-and-interface-design`, `pdf`, `test-driven-development`, `systematic-debugging`<br>• `Context7 Remote` MCP untuk cek detail parameter OpenAlex & Semantic Scholar |
| **Orang 2 (Flutter UI, Clerk Auth, & Android Integration)** | 1. Update `AndroidManifest.xml` & URL backend via `--dart-define` (`ApiConstants`, khusus konfigurasi build/tim).<br>2. Rombak layar **Analyze** agar mengirim PDF ke `/resume`, merender **1 Card Resume (8 bagian)**, lalu memanggil `/recommendations` secara progresif dengan status `"Mencari artikel mirip…"` + maks 5 judul artikel mirip yang bisa diklik (`url_launcher`).<br>3. Pasang & hubungkan `clerk_flutter` di **Splash** & **Login**.<br>4. Rapikan navigasi bawah 3 tab (**Home**, **Analyze**, **Profile**): **Home** bersih dengan tombol utama **Analisis Artikel** dan **Profile/About** lengkap dengan deskripsi Articomm, **Foto, Nama, NIM, Kelas** pembuat, serta tombol **Keluar** (tanpa log/simulator dev).<br>5. Jalankan `flutter analyze`, `flutter test`, dan demo di Android. | Fase 1 (Flutter/Android), Fase 2 (Flutter), Fase 3 (Clerk), Fase 4 (Home & Profile/About), Fase 5 (Demo Android) | • **Antigravity IDE** + `impeccable` (`impeccable/.agent/skills/impeccable/SKILL.md`) untuk polish visual & anti-slop<br>• Skill: `flutter-development`, `android-development`, `verification-before-completion`<br>• Plugin: `android-cli-plugin` (`android-device-hub`) untuk tes HP/emulator Android<br>• `Context7 Remote` MCP untuk dokumentasi versi `clerk_flutter` & `url_launcher` |

---

## 5. Ringkasan Temuan Terpenting & 3 Perubahan Pertama yang Diusulkan

### Ringkasan Temuan Terpenting
1. **Fondasi UI & Android Build Sudah Sehat, tetapi Logika Inti Masih Mock:** `flutter analyze` (`0` isu) dan `flutter test` (`3/3` lulus di `360×780` & `1366×840`) sudah bersih, serta konfigurasi Android Gradle (`com.articomm.app`, `minSdk 23`) sudah terpasang. Namun, `info_extractor.py` dan `sbert_similarity.py` di FastAPI serta `WorkspaceRepository` di Flutter masih berupa placeholder/mock.
2. **Kesenjangan Utama Terhadap PRD Revisi:** Belum ada `POST /api/v1/resume` (8 komponen dari isi PDF asli), belum ada integrasi **OpenAlex & Semantic Scholar** (`POST /api/v1/recommendations`), belum ada `clerk_flutter` maupun `url_launcher`, `AndroidManifest.xml` belum memiliki izin `INTERNET`/`usesCleartextTraffic`/`<queries>` `https`, dan halaman Profile belum memuat data **Foto, Nama, NIM, Kelas** pembuat.
3. **Agent & Skill Sudah Tersedia Lengkap Tanpa Perlu Dipindah:** 47 skill pusat (`C:\Users\AHMAD\.agents\skills`), `impeccable` (`impeccable/.agent/skills/impeccable/`), `superpowers` (`articomm/flutter_app/superpowers/skills/`), plugin Android (`C:\Users\AHMAD\.gemini\config\plugins\android-cli-plugin`), dan Codex CLI siap dipakai paralel oleh 2 orang dari lokasi asalnya.

### Tiga Perubahan Pertama yang Diusulkan (Urutan Eksekusi Segera)
1. **Perubahan #1 (Prioritas Utama — Jalur Inti PDF → 1 Card Resume):** Bangun endpoint `POST /api/v1/resume` di `backend_fastapi` berbasis `PyMuPDF` + parser section akademik yang benar-benar mengisi 8 field Resume dari teks PDF asli, lalu sambungkan tombol **Analisis** di layar **Analyze** Flutter agar langsung menampilkan **1 Card Resume** dari respons backend (tanpa jatuh diam-diam ke hasil mock).
2. **Perubahan #2 (Membuka Jalur Jaringan & Link Android):** Perbarui `articomm/flutter_app/android/app/src/main/AndroidManifest.xml` (`INTERNET`, `android:usesCleartextTraffic="true"`, `<queries>` `ACTION_VIEW` `https`), tambahkan `url_launcher` di `pubspec.yaml`, dan buat URL backend FastAPI dapat dikonfigurasi saat runtime (untuk IP laptop saat demo Android fisik).
3. **Perubahan #3 (Rekomendasi Progresif OpenAlex + Semantic Scholar):** Tambahkan `httpx` di `backend_fastapi` dan buat endpoint `POST /api/v1/recommendations` yang mengambil kandidat dari OpenAlex & Semantic Scholar secara paralel, menghapus duplikat & artikel sumber, mengurutkan maks 5 hasil dengan prioritas tautan (`PDF Open Access > DOI > Halaman Artikel`), lalu muat secara progresif di bawah Card Resume pada layar Analyze.
