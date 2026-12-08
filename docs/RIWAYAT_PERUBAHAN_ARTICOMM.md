# Riwayat Perubahan Articomm

## Stabilisasi dan keamanan (API 1.1.1, Flutter 1.1.1+3)

- FastAPI memverifikasi token sesi Clerk sebelum menerima unggahan. Origin CORS dan authorized party atau audience dikonfigurasi melalui environment.
- HTTP 503 mendapat retry eksponensial dengan jitter dan tetap dihitung dalam batas lokal. HTTP 429 lokal dan 429 dari Gemini dilaporkan terpisah.
- Artikel Mirip menghentikan indikator muat dan menyediakan **Coba Lagi** saat terjadi exception. Library menghilangkan pemisah kosong jika artikel tidak mencantumkan penulis.
- Ekstraksi PyMuPDF merapikan pemenggalan akhir baris. Prompt Gemini mengutamakan kontribusi riset dan bukti yang tercantum dalam PDF.
- Berkas, dependensi, dan Gradle Firebase serta implementasi OTP/demo lokal yang nonaktif dihapus. Catatan historis tahap sebelum stabilisasi tetap di bawah.
- Namespace Android pada `MainActivity` diselaraskan dengan manifest setelah uji di perangkat menemukan crash saat startup.
- Hasil pengujian dan status deployment ada di [laporan final QA](FINAL_QA_ARTICOMM.md).


Status per 9 Desember 2026. Catatan ini merangkum commit awal di GitHub (`f51c887`) serta seluruh perubahan lokal yang belum di-commit: angka awal catatan ini (22 berkas diubah, 6 baru) sudah usang. Per audit 9 Desember 2026, working tree memuat 49 berkas tracked berubah dan 20 berkas belum ter-track, lalu bertambah oleh tahap UI refinement di bawah.

## Revisi Gemini API (9 Desember 2026)

- Backend **1.1.0** membaca PDF dengan PyMuPDF dan memanggil Gemini 3.1 Flash-Lite untuk resume delapan bagian serta klasifikasi berdasarkan kategori tetap.
- OpenAlex dan Semantic Scholar menyediakan kandidat. Gemini Embedding 001 memberi vektor untuk judul dan abstrak asli. Cosine similarity menghasilkan maksimal lima artikel.
- Flutter **1.1.0+2** menampilkan resume, kategori, dan artikel mirip yang dimuat terpisah. Kegagalan dapat dicoba ulang. Korpus contoh, simulasi, dan confidence sintetis dihapus.
- Endpoint OTP lama dinonaktifkan dari API. Alur sesi workspace menggunakan Clerk.
- [Kontrak API, pengaturan model, dan langkah QA](ARSITEKTUR_AI.md).

Bagian berikut merekam kondisi sebelum revisi Gemini API.

## Status proyek

| Bagian | Status |
| --- | --- |
| GitHub | Proyek inti `articomm/` terhubung ke [Mobile-APP-Articom](https://github.com/Aapipp/Mobile-APP-Articom). Commit awal `f51c887` sudah ada di `main`. |
| Clerk | Masuk, daftar, dan keluar di aplikasi sekarang melalui Clerk. Formulir masuk serta daftar resmi Clerk sudah tampil di Chrome dengan konfigurasi development proyek. |
| OpenAlex | Pencarian nyata berhasil di backend dan di bagian **Artikel Mirip** pada Chrome. |
| Semantic Scholar | Backend sudah memanggil API pencarian. Panggilan tanpa kunci pada uji terbaru terkena batas permintaan HTTP 429. |
| Publikasi | Perubahan Clerk dan Artikel Mirip masih lokal. Saat diperiksa, `main` dan referensi lokal `origin/main` sama-sama menunjuk ke commit awal. |

## Commit awal dan GitHub

- Repo GitHub berisi aplikasi Flutter, backend FastAPI, dan dokumentasi Articomm. Commit awal menambahkan aturan abaikan Git untuk konfigurasi lokal dan hasil kerja yang dihasilkan otomatis.
- Folder `impeccable/` dan `meetily/` berada di luar repo Articomm. APK, hasil build, lingkungan Python, dan konfigurasi berisi kunci lokal juga berada di luar isi commit awal.

## Autentikasi Clerk

- Aplikasi memakai SDK Clerk Flutter di Android dan SDK JavaScript Clerk di web. Flutter memuat jalur yang sesuai untuk platform yang sedang berjalan.
- Saat pengguna belum memiliki sesi aktif, halaman aplikasi meminta login Clerk. Tautan lama seperti `/register` dan `/otp` juga diarahkan ke jalur Clerk. Pendaftaran tersedia dari tautan pada template Clerk.
- Jalur Firebase dan demo sudah dilepas dari alur masuk aplikasi (`main.dart`). Berkas Firebase lama (`login_screen.dart`, `register_screen.dart`, `otp_verification_screen.dart`, `splash_screen.dart`, `auth_service.dart`, `firebase_options.dart`) dan endpoint OTP lama masih tersimpan di repo sebagai kode nonaktif. Backend jurnal juga belum memverifikasi token Clerk. *(Catatan historis: berkas Firebase/OTP sudah dihapus dari working tree pada 1.1.1 dan backend memverifikasi token Clerk sejak 1.1.1. Berkas Firebase lama masih ada di riwayat commit `f51c887`.)*
- Aplikasi menampilkan pesan konfigurasi bila Publishable Key belum tersedia atau formatnya salah. Inisialisasi Clerk Android yang gagal juga menampilkan pesan, sehingga pengguna dapat mengetahui penyebab layar login tidak muncul.
- Navigasi dibuat ulang saat akun berubah. Dokumen sementara dalam memori dibersihkan saat akun berganti atau sesi berakhir, termasuk saat pengguna keluar di luar tombol **Sign Out**. Unggahan yang selesai setelah layar ditutup juga dicegah menyimpan hasil ke sesi berikutnya.
- Dashboard memakai tata letak Articomm yang sudah ada. Sapaan dan profil membaca nama serta email dari Clerk. Profil menampilkan label Clerk, dan tombol keluar dinonaktifkan sementara permintaan diproses.
- Build Web memuat skrip Passkeys beserta lisensinya supaya plugin Flutter yang mendaftar sebelum `main()` bisa berjalan. Build Android memakai Firebase BoM yang sudah dikelola FlutterFire agar tetap kompatibel dengan minimum Android SDK 23. Cache Kotlin diabaikan oleh Git.

## Artikel Mirip

- Flutter memakai endpoint `POST /api/v1/recommendations` yang menggabungkan hasil OpenAlex dan Semantic Scholar. Backend memakai logika yang sudah ada untuk mengecualikan artikel sumber, menggabungkan duplikat, dan menampilkan hingga lima artikel sesuai urutan kemiripan.
- OpenAlex kini mendukung `OPENALEX_API_KEY` opsional di backend melalui header Bearer. Pengaturan sebelumnya, `OPENALEX_MAILTO`, diganti di contoh konfigurasi. Tautan OpenAlex yang berupa halaman artikel dicatat sebagai halaman artikel. PDF akses terbuka mendapat prioritas, disusul DOI dan halaman artikel.
- Integrasi Semantic Scholar memakai `SEMANTIC_SCHOLAR_API_KEY` bila tersedia. Pesan HTTP 429 disesuaikan agar berlaku baik untuk akses dengan maupun tanpa kunci.
- Flutter memberi backend waktu hingga 20 detik. Hasil yang tersedia tetap ditampilkan ketika satu sumber gagal. Bila pencarian gagal dan tidak ada hasil yang bisa ditampilkan, muncul tombol **Coba Lagi**.

## Daftar berkas perubahan lokal

Path dihitung dari akar repo `articomm/`. Berkas yang dihasilkan Flutter dicatat karena muncul dalam perubahan Git.

| Berkas | Perubahan |
| --- | --- |
| `backend_fastapi/.env.example` | Mencontohkan konfigurasi kunci OpenAlex untuk backend. |
| `backend_fastapi/app/services/recommendation_service.py` | Mendukung kunci OpenAlex opsional, membedakan PDF dari halaman artikel, dan memperjelas pesan batas permintaan Semantic Scholar. |
| `backend_fastapi/tests/test_recommendations.py` | Menambah tes header autentikasi OpenAlex dan klasifikasi tautan halaman akses terbuka. |
| `flutter_app/README.md` | Menjelaskan konfigurasi Clerk dan cara menjalankannya di web serta Android. |
| `flutter_app/android/.gitignore` | Mengabaikan cache `.kotlin/`. |
| `flutter_app/android/app/build.gradle.kts` | Melepas deklarasi BoM Firebase yang duplikat. |
| `flutter_app/lib/auth/clerk_account.dart` | Menyediakan model akun dan tampilan status saat autentikasi dimulai. |
| `flutter_app/lib/auth/clerk_workspace_native.dart` | Menyiapkan SDK dan template Clerk untuk Android. |
| `flutter_app/lib/auth/clerk_workspace_web.dart` | Menjembatani sesi Clerk JavaScript dengan Flutter dan menampilkan template di web. |
| `flutter_app/lib/core/constants/clerk_config.dart` | Memeriksa format Publishable Key dan dukungan platform. |
| `flutter_app/lib/core/widgets/similar_articles_section.dart` | Menawarkan coba lagi ketika sumber gagal dan hasil kosong. |
| `flutter_app/lib/data/workspace_repository.dart` | Memisahkan pemilik sesi dan membersihkan data sementara ketika sesi berubah. |
| `flutter_app/lib/main.dart` | Menjadikan Clerk satu-satunya jalur masuk dan melindungi rute workspace. |
| `flutter_app/lib/screens/home_dashboard_screen.dart` | Mengambil data profil dan menangani keluar melalui Clerk. |
| `flutter_app/lib/screens/upload_journal_screen.dart` | Memastikan layar masih aktif sebelum menyimpan hasil analisis. |
| `flutter_app/lib/services/api_service.dart` | Menyesuaikan batas waktu pencarian rekomendasi. |
| `flutter_app/linux/flutter/generated_plugin_registrant.cc`, `flutter_app/linux/flutter/generated_plugins.cmake` | Registrasi plugin yang dihasilkan Flutter untuk Linux. |
| `flutter_app/macos/Flutter/GeneratedPluginRegistrant.swift` | Registrasi plugin yang dihasilkan Flutter untuk macOS. |
| `flutter_app/windows/flutter/generated_plugin_registrant.cc`, `flutter_app/windows/flutter/generated_plugins.cmake` | Registrasi plugin yang dihasilkan Flutter untuk Windows. |
| `flutter_app/pubspec.yaml`, `flutter_app/pubspec.lock` | Menambahkan Clerk Flutter dan mencatat versi dependensinya. |
| `flutter_app/test/widget_test.dart` | Menguji rute tanpa sesi, konfigurasi, sesi yang berakhir, dan alur jurnal dengan akun simulasi. |
| `flutter_app/web/index.html` | Memuat skrip Passkeys dan penghubung Clerk sebelum Flutter. |
| `flutter_app/web/clerk_bridge.js` | Memuat SDK Clerk JavaScript, menampilkan template, menerima status sesi, dan menangani keluar. |
| `flutter_app/web/vendor/passkeys-web-2.4.0.js`, `flutter_app/web/vendor/passkeys-web-NOTICE.txt` | Menyertakan skrip Passkeys dan catatan lisensi. |

## Hasil pengujian dan pekerjaan tersisa

Catatan: hasil tes di tabel berikut merangkum laporan sesi Dev/QA sebelumnya (tidak dijalankan ulang saat penyusunan file ini).

| Pemeriksaan | Hasil terakhir |
| --- | --- |
| `flutter analyze --no-pub` | Bersih. |
| `flutter test --no-pub` | 7 tes lulus. |
| Tes backend `unittest` | 5 tes lulus, termasuk kasus satu sumber gagal. |
| Build Web | Berhasil, termasuk build dengan konfigurasi Clerk development. |
| Build Android | Build debug berhasil pada tahap integrasi Clerk. Alur login di perangkat Android belum diuji. |
| Clerk di Chrome | Template masuk tampil dan bertahan saat halaman dimuat ulang. Formulir daftar terakses. Rute unggah tanpa sesi meminta login. Simulasi juga menguji pemulihan sesi dan keluar. Masuk, refresh, dan keluar dengan akun nyata belum diuji sampai tuntas. |
| Artikel Mirip di Chrome | Pencarian `Massive MIMO beamforming` menampilkan lima artikel OpenAlex dari backend nyata. Tautan artikel pertama membuka tab baru. Login pada pengujian ini memakai sesi simulasi. |
| Semantic Scholar | HTTP 429 tanpa kunci. Pengujian hasil artikel nyata menunggu `SEMANTIC_SCHOLAR_API_KEY` melalui Vault OpenBot atau konfigurasi lokal backend. |

Konfigurasi Clerk memakai `CLERK_PUBLISHABLE_KEY` saat build Flutter. Kunci Semantic Scholar dan OpenAlex dipakai di backend. Nilai kunci proyek tidak dicantumkan dalam catatan ini.
# Library cloud 1.2.0

- Tambah endpoint CRUD Library di FastAPI dengan otorisasi Clerk dan penerusan token sesi terverifikasi ke Supabase PostgREST.
- Tambah migrasi PostgreSQL, kebijakan RLS per pemilik, dan skrip uji dua identitas yang membatalkan fixture setelah verifikasi.
- Flutter memuat Library akun saat sesi dibuka, menyimpan analisis dan rekomendasi, serta menyinkronkan bookmark dan penghapusan. Resume tersimpan dapat dibuka kembali dan logout hanya mengosongkan state lokal.


# UI/UX refinement (Flutter 1.2.0+4, API 1.2.0)

Versi tidak berubah. Backend FastAPI, Clerk (alur login dan verifikasi token), Supabase/RLS, Gemini, OpenAlex, Semantic Scholar, dan kontrak API tidak diubah.

- Logo asli `Articomm logo.svg` disalin ke `flutter_app/assets/brand/articomm_logo.svg` dan dipakai di app bar, layar startup, dan kartu About. Ikon launcher Android (PNG semua densitas dan ikon adaptif), ikon dan favicon Web dibuat dari geometri SVG yang sama.
- Profile: foto, nama, email, pengaturan akun, dan Sign Out dari akun Clerk. Ditambah Development Team (kelas BM-5A, tiga slot foto dengan fallback inisial) dan About (versi dinamis dari `package_info_plus`). Viewport lebar menampilkan Team dan About berdampingan, viewport sempit menyusunnya vertikal.
- Resume delapan bagian menjadi accordion dengan tombol Expand all / Collapse all. Panel Klasifikasi Topik memberi label Kategori dan Sub-topik.
- Banner dashboard memakai warna biru datar tanpa gradient dan bayangan.
- Dependensi langsung baru: `flutter_svg ^2.2.3` dan `package_info_plus ^9.0.1`. Keduanya sudah ada di `pubspec.lock` sebagai dependensi transitif, jadi tidak ada upgrade versi.
- Laporan lengkap: [UI_REFINEMENT_ARTICOMM.md](UI_REFINEMENT_ARTICOMM.md).
