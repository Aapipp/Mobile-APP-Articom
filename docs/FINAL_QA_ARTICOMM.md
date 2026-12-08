# Final QA Articomm

**Build Flutter 1.2.0+4 · API 1.2.0 · 9 Desember 2026.** Perubahan tersedia di working tree lokal. Seluruh alur inti Chrome, Android USB, penyimpanan Library persisten di Supabase PostgreSQL dengan integrasi resmi Clerk Third-Party Auth + RLS, sinkronisasi dua arah Android–Chrome, serta isolasi dua akun telah lulus uji live lokal. Deployment produksi masih memerlukan penyiapan lingkungan produksi (signing Android release, HTTPS, rotasi kunci Gemini, dan konfigurasi instance produksi Clerk/Supabase).

## Perubahan

- **Penyimpanan Library persisten (Supabase PostgreSQL + Clerk Third-Party Auth):**
  - Skema tabel `public.articomm_library` dimigrasikan melalui [20261209000100_articomm_library.sql](../backend_fastapi/supabase/migrations/20261209000100_articomm_library.sql) dengan `ENABLE` + `FORCE ROW LEVEL SECURITY`, pencabutan seluruh hak `public`/`anon`, hak `SELECT`/`INSERT`/`DELETE` untuk `authenticated`, serta `UPDATE` khusus kolom `is_bookmarked` dan `recommendations`.
  - Seluruh empat policy RLS memeriksa `(select auth.jwt()->>'sub') = clerk_user_id`. File PDF asli tidak disimpan di cloud.
  - FastAPI ([library.py](../backend_fastapi/app/library.py)) menyediakan `POST/GET /api/v1/library` dan `GET/PATCH/DELETE /api/v1/library/{id}`, memverifikasi JWT Clerk + klaim `role=authenticated`, lalu meneruskan JWT Clerk terverifikasi ke Supabase PostgREST memakai `SUPABASE_PUBLISHABLE_KEY` tanpa bypass `service_role`.
  - Flutter memuat Library dari cloud saat login/startup, menyimpan hasil analisis dan 5 rekomendasi beserta `similarity_score`, membuka ulang jurnal tersimpan tanpa memanggil Gemini API, mendukung tombol sinkronisasi, bookmark persisten, hapus permanen, dan memastikan logout hanya mengosongkan state memori lokal.
  - CORS backend ([main.py](../backend_fastapi/app/main.py)) diperluas ke `GET, POST, PATCH, DELETE` untuk origin persis yang dikonfigurasi.
- **Perbaikan autentikasi native Android & build APK:**
  - [clerk_auth.py](../backend_fastapi/app/clerk_auth.py) menerima token sesi Clerk native tanpa `azp` bila request tidak membawa header `Origin` setelah lulus validasi tanda tangan RS256, issuer, `sub`, `sid`, waktu (`leeway=5` detik), dan `sts == "active"`. Permintaan browser dengan `Origin` tetap wajib membawa `azp` valid.
  - Selama QA live ditemukan APK debug awal masih membawa cache Dart lama sebelum fitur Library Supabase (`kernel_blob.bin` belum memuat `/api/v1/library`). APK debug `1.2.0+4` dibangun ulang secara bersih setelah membersihkan cache build Flutter dan dipasang ulang ke perangkat Android USB.
- **Stabilisasi & pembersihan sebelumnya (API 1.1.1 / Flutter 1.1.1+3):**
  - Retry HTTP 503 Gemini memakai maksimal 3 percobaan dengan exponential backoff + jitter; batas lokal (`gemini_app_rate_limit`) dipisahkan dari batas Google (`gemini_upstream_rate_limit`).
  - Artikel Mirip dan unggahan berhenti memuat serta menyediakan **Coba Lagi** saat error; metadata Library menghilangkan bullet kosong saat penulis tidak ada.
  - PyMuPDF merapikan pemenggalan kata dua kolom sambil menjaga kata majemuk; abstrak diambil verbatim dari teks PDF.
  - Kode Firebase, OTP lokal, demo login, dan placeholder lama telah dihapus.

## Pengujian

| Pemeriksaan | Status | Bukti & Ringkasan |
| --- | --- | --- |
| Backend `unittest` | **LULUS** | 31/31 lulus (JWT RS256, `azp`/`aud`/`Origin`, CORS, streaming 413, retry 503, pemenggalan PDF, rute Library, validasi `role=authenticated`, dan isolasi pemilik) |
| Flutter `analyze --no-pub` | **LULUS** | Bersih (0 issue) |
| Flutter `test --no-pub` | **LULUS** | 18/18 lulus, termasuk Profile/Team/About, accordion 8 bagian, relogin memuat ulang Library cloud, buka rekomendasi tersimpan tanpa AI, retry **Coba Lagi** simpan ke Library tanpa memanggil Gemini ulang, bookmark, hapus per ID, dan penolakan tanpa sesi |
| JWT Clerk & Third-Party Auth live | **LULUS** | Token sesi terbaru dua akun uji Clerk membawa `role: "authenticated"`, `sts: "active"`, `sub`, `sid`, dan `iss` instance proyek |
| CRUD Library live lewat FastAPI | **LULUS** | Akun A: `POST /api/v1/library` (`201`), `GET /api/v1/library/{id}` (`200`, 219 ms tanpa Gemini), `GET /api/v1/library` (`200`), `PATCH` bookmark + rekomendasi `similarity_score: 0.9123` (`200`), `DELETE` (`204`), `GET` pasca-hapus (`404`) |
| Isolasi 2 akun & RLS live (tanpa service role) | **LULUS** | FastAPI Akun B: `GET /library` tidak melihat baris A, `GET/PATCH/DELETE /{id_A}` mengembalikan `404`. PostgREST langsung: JWT A melihat `1` baris (`200`), JWT B melihat `0` baris (`200`), akses `anon` tanpa JWT ditolak `401`, percobaan `POST` dengan `clerk_user_id` milik A memakai JWT B ditolak `403` oleh RLS |
| Persistensi pasca-restart backend | **LULUS** | FastAPI dihentikan lalu dijalankan ulang (proses baru); `GET /api/v1/library/{id}` tetap `200` dengan 8 bagian resume, bookmark `true`, dan `similarity_score: 0.9123` utuh |
| Chrome (akun uji & akun nyata) | **LULUS** | Buka jurnal tersimpan menampilkan 8 bagian resume + 5 Artikel Mirip dengan **0 panggilan** `/api/v1/resume` atau `/api/v1/recommendations`; logout lalu login ulang memulihkan Library cloud tanpa kehilangan data; hapus jurnal via dialog UI mengirim `DELETE 204` dan mengosongkan daftar |
| Android USB (`1.2.0+4` clean rebuild) | **LULUS** | Login Clerk nyata, unggah `Articomm-QA-1.1.1-LoRaWAN.pdf` (`POST /resume 200`, `POST /library 201`, `POST /recommendations 200`, `PATCH /library/{id} 200`), `am force-stop` lalu buka ulang tetap memuat `Corpus Papers 1`, buka ulang dossier menampilkan 8 bagian resume + 5 Artikel Mirip dengan **0 panggilan Gemini** |
| Sinkronisasi dua arah Android ↔ Chrome | **LULUS** | Jurnal yang dianalisis di Android langsung muncul di Chrome saat masuk dengan akun Google yang sama (`GET /library 200`); bookmark di Chrome (`PATCH 200`, `Saved Papers 1`) tersinkron kembali ke Android (`Saved Papers 1`) |
| Secret scan (source + `build/web`) | **LULUS** | 0 kebocoran kredensial Gemini, `SUPABASE_DB_URL`, secret key, atau publishable key di kode Flutter maupun hasil build Web. Dua blob riwayat Git lama masih memuat konfigurasi klien Firebase lawas |
| Audit dependensi backend | **LULUS (catatan)** | FastAPI 0.165.2, Starlette 1.10.0, python-multipart 0.0.34, PyJWT 2.15.1, cryptography 51.0.1 terpasang; `pip check` bersih. Advisori `python-dotenv` hanya berlaku pada fungsi tulis `.env` yang tidak dipakai aplikasi |

### Lima PDF telekomunikasi melalui layanan AI asli

Pengujian pipeline AI terhadap lima jurnal arXiv telekomunikasi tetap menjadi acuan regresi model (`gemini-3.1-flash-lite` + `gemini-embedding-001`):

| arXiv | Kategori | Resume (detik) | Token generasi | Rekomendasi (detik) | Teks yang di-embedding |
| --- | --- | ---: | ---: | ---: | ---: |
| 1609.05078v2 | 5G/6G & MIMO | 3,593 | 16.119 | 4,407 | 11 |
| 2508.10588v1 | IoT & LPWAN | 3,609 | 13.818 | 4,578 | 11 |
| 2002.11797v1 | Signal Processing & PHY Modeling | 4,375 | 8.949 | 3,953 | 13 |
| 2608.01668v1 | Satellite & NTN | 3,656 | 11.044 | 3,625 | 12 |
| 1504.02980v1 | Wireless Security | 4,329 | 9.553 | 3,125 | 19 |

- Total token generasi tercatat **59.483 token**; cache hit ulang memakan `0,093` detik tanpa panggilan Gemini baru.
- OpenAlex aktif di seluruh pengujian; Semantic Scholar tetap opsional (mengembalikan HTTP `429` saat tanpa API key).

## Temuan tersisa & gerbang produksi

- **Lingkungan produksi:** Rilis publik membutuhkan signing Android release (non-debug), HTTPS, origin CORS & `CLERK_AUTHORIZED_PARTIES` produksi persis, timeout ingress, serta konfigurasi instance produksi Clerk + Supabase Third-Party Auth (termasuk `CLERK_AUDIENCE` bila diperlukan).
- **Rotasi kredensial:** Kunci `GEMINI_API_KEY` yang sempat muncul di percakapan sebelumnya wajib dirotasi di Google AI Studio sebelum produksi.
- **Belum diuji:** Ekspor/share dossier ke aplikasi eksternal Android, kuota Semantic Scholar dengan API key nyata (sumber tetap opsional), serta pemasangan ulang APK debug `1.2.0+4` hasil build pasca UI refinement ke perangkat Android USB dan uji ulang sinkronisasi Android–Chrome di perangkat fisik setelah pembaruan UI Kiro (dilewati sesuai permintaan pengguna saat perangkat USB belum tersambung; APK siap pasang tersedia di `flutter_app/build/app/outputs/flutter-apk/app-debug.apk`).

## Pemulihan & Verifikasi Pasca UI Refinement (9 Desember 2026)

- **Akar masalah yang diselesaikan:**
  - `SUPABASE_URL` di `backend_fastapi/.env` sempat kosong (sementara `SUPABASE_PUBLISHABLE_KEY` sudah cocok dengan Vault dan `GEMINI_API_KEY` lokal aktif tetap dipertahankan), sehingga endpoint `/api/v1/library` mengembalikan HTTP `503` (`"Konfigurasi penyimpanan Library belum tersedia."`). Nilai `SUPABASE_URL` dipulihkan dari Vault OpenBot tanpa mengubah skema database, RLS, maupun desain UI Kiro.
  - Ditemukan konflik proses lama pada port `8793` dan `8794` serta hasil `build/web` dan `app-debug.apk` pasca UI refinement yang belum menyertakan `--dart-define-from-file=dart_defines.json`.
  - [start-dev.ps1](../start-dev.ps1) diperkuat agar `-RestartExisting` menghentikan wrapper proses `python.exe` dan menunggu port benar-benar bebas, membersihkan override environment shell sebelum menjalankan `uvicorn` agar `.env` selalu terbaca bersih, serta memasang `adb reverse tcp:8793 tcp:8793` otomatis bila perangkat USB terhubung.
  - [upload_journal_screen.dart](../flutter_app/lib/screens/upload_journal_screen.dart) ditambah penjagaan re-entry `if (_analyzing) return;` pada `_runPipeline`, dan [widget_test.dart](../flutter_app/test/widget_test.dart) ditambah widget test untuk membuktikan tombol **Coba Lagi** menyimpan resume yang sudah ada ke Library tanpa memanggil Gemini ulang.
- **Verifikasi live terbaru (`API 1.2.0` / `Flutter 1.2.0+4`):**
  - `start-dev.ps1 -CheckOnly` dan `start-dev.ps1 -RestartExisting` lulus (`0` error), backend `8793` dan Flutter Web `8794` aktif tanpa konflik.
  - Rebuild `flutter build web --no-pub --dart-define-from-file=dart_defines.json` dan `flutter build apk --debug --no-pub --dart-define-from-file=dart_defines.json` berhasil; kedua artefak terverifikasi memuat `127.0.0.1:8793`, publishable key Clerk proyek, fitur UI Kiro (`Development Team`, `Expand all`), rute `/api/v1/library`, dan **0** kebocoran secret (satu kecocokan pola `sk_test_` di `build/web` hanya berasal dari simbol Skia `ps_mask_test_bit` di `skwasm.js.symbols:3318`).
  - Uji API & RLS live (tanpa `service_role`, memakai JWT dua akun uji Clerk ber-klaim `role: "authenticated"`): `POST /api/v1/resume` (`200`, `IoT & LPWAN`), `POST /api/v1/library` (`201`), retry idempoten `POST /api/v1/library` (`201`, simulasi **Coba Lagi** tanpa Gemini), `POST /api/v1/recommendations` (`200`, 5 hasil OpenAlex, skor tertinggi `0.9137`), `PATCH /api/v1/library/{id}` (`200`, `is_bookmarked: true` + 5 rekomendasi), `GET /api/v1/library/{id}` (`200`), isolasi FastAPI akun B (`GET` list `200 []`, `GET/PATCH/DELETE` `404`), isolasi langsung PostgREST RLS (`JWT A` melihat `1` baris, `JWT B` `GET/PATCH/DELETE` `200 []`, spoof `POST` ke `clerk_user_id` milik A ditolak `403`, akses `anon` ditolak `401`), persistensi lintas restart backend (`200`), persistensi logout–relogin (`200`), serta hapus permanen (`DELETE 204`, `GET 404`, PostgREST `200 []`).
  - Uji Chrome live (`http://127.0.0.1:8794` dengan UI Kiro aktif): menampilkan sesi tersinkron (`Corpus Papers 1`, `Saved Papers 1`), tab Profile (`Development Team` `Class BM-5A`, `About Version 1.2.0 (build 4)`, logo Articomm SVG), buka ulang jurnal tersimpan dengan accordion 8 bagian (`Expand all`/`Collapse all`) + 5 Artikel Mirip dengan **0 panggilan** `/api/v1/resume` atau `/api/v1/recommendations`, toggle bookmark (`PATCH 200`), serta siklus penuh akun uji baru (`Sign Out` -> `Sign up` -> unggah `Articomm-QA-LoRaWAN.pdf` -> bookmark -> muat ulang halaman -> `Sign Out` -> `Sign in` ulang -> hapus permanen via dialog UI `DELETE 204` -> muat ulang halaman `Corpus Papers 0`).
  - Seluruh data uji sementara sudah dibersihkan; satu jurnal LoRaWAN pada akun utama tetap utuh dan ter-bookmark.
- **Catatan data uji:** Seluruh baris uji milik akun tes sudah dibersihkan melalui `DELETE /api/v1/library/{id}` (`204`). Satu jurnal LoRaWAN hasil uji pada akun utama pengguna tetap dibiarkan di Library agar dapat dicek langsung di perangkat.
- **Dokumentasi:** Setup dan kontrak lengkap tersedia di [README](../README.md), [PRD](PRD.md), [Arsitektur AI](ARSITEKTUR_AI.md), dan [Riwayat Perubahan](RIWAYAT_PERUBAHAN_ARTICOMM.md).

Tidak ada push ke GitHub atau deployment pada tahap ini.
