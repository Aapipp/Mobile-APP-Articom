# UI Refinement Articomm

**Tanggal:** 9 Desember 2026. **Versi:** Flutter 1.2.0+4, API 1.2.0 (tidak berubah). **Baseline:** [CURRENT_STATUS_ARTICOMM.md](CURRENT_STATUS_ARTICOMM.md) dan [FINAL_QA_ARTICOMM.md](FINAL_QA_ARTICOMM.md).

Tidak ada deployment, push GitHub, rotasi kredensial, perubahan signing Android, atau perubahan backend.

## Perlindungan source

- Cadangan lokal sebelum perubahan: `articomm_backup_pre_ui_20261209/` (sejajar dengan folder `articomm`). Isinya `flutter_app/lib`, `test`, `web`, `android/app/src`, `pubspec.*`, `docs`, `README.md`, dan `.gitignore`.
- Tidak ada `git reset`, `clean`, `checkout`, atau `stash`. Backend FastAPI, migrasi Supabase, dan kontrak API tidak disentuh (`git status` untuk `backend_fastapi/` sama seperti saat audit).

## Perubahan desain

**Logo.** Berkas `Articomm logo.svg` ternyata berada di akar workspace (belum ter-track), bukan di direktori induk. Isinya disalin tanpa perubahan ke `flutter_app/assets/brand/articomm_logo.svg` dan didaftarkan di `pubspec.yaml`. Widget `ArticommLogo` memakainya di app bar dashboard (menggantikan ikon `hub_outlined`), layar startup Clerk, dan kartu About.
- Ikon Android: PNG semua densitas dan ikon adaptif (`mipmap-anydpi-v26`, latar `#122B51`, glyph vektor dari path SVG yang sama).
- Web: `favicon.svg`, `favicon.png`, `Icon-192/512` dan varian maskable. `manifest.json` dan `index.html` memakai nama "Articomm", deskripsi produk, dan warna tema `#122B51` (sebelumnya "A new Flutter project").
- PNG dirender dari koordinat path SVG dengan System.Drawing, bukan didesain ulang. Hasil dicek visual pada ukuran 512 px.

**Profile.** Satu halaman, tanpa navigasi baru (`profile_sections.dart`).
- Akun: foto Clerk (jika ada, `hasImage`), nama, email, tombol Account Settings, dan Sign Out. Tanpa foto akun, tampil avatar inisial. Data berasal dari sesi Clerk, tanpa mock.
- Development Team: kelas BM-5A, tiga anggota dengan nama dan NIM di samping avatar lingkaran 56 px. Foto dibaca dari `assets/team/*.jpg` hanya bila berkas ada di manifest aset, sehingga ketiadaan foto tidak menyebabkan error build. Foto akun Clerk tidak dipakai untuk anggota tim.
- About: logo, nama, tagline, versi dinamis (`package_info_plus`, mis. "Version 1.2.0 (build 4)"), deskripsi, institusi, dan Copyright © 2026 Articomm.
- Layout: lebar ≥ 720 px menempatkan Team dan About berdampingan, sempit menyusun vertikal. Subjudul halaman yang menyebut "UI test states" diganti.

**Halaman lain** (diubah proporsional).
- Dashboard: banner biru datar (gradient dan bayangan dihapus, radius 16 → 12). Komentar filter Processing/Failed yang usang dibersihkan.
- Analysis Result: resume delapan bagian menjadi accordion dalam satu kartu (bagian pertama terbuka, Expand all / Collapse all, nomor 1–8, bagian kosong ditulis miring "Tidak disebutkan dalam artikel."). Klasifikasi Topik diberi label Kategori dan Sub-topik.
- Upload PDF, Library, Similar Articles, dan state loading/empty/error: tidak dirombak karena sudah memiliki tampilan dan alur yang berfungsi (Coba Lagi, skeleton, empty state dengan aksi).

**Akun Clerk (perubahan minimal, bukan perubahan autentikasi).** `ClerkAccount` mendapat dua field opsional, `imageUrl` dan `openSettings`. Web: `clerk_bridge.js` meneruskan `imageUrl` dan menambah `openUserProfile` (memanggil `Clerk.openUserProfile()`). Android: halaman "Pengaturan akun" memakai `ClerkUserButton` resmi karena `ClerkUserProfile` tidak diekspor oleh paket. Alur login, token, dan verifikasi tidak berubah.

## Dependensi

| Paket | Versi | Catatan |
| --- | --- | --- |
| `flutter_svg` | `^2.2.3` | Sudah ada di `pubspec.lock` (2.2.3) sebagai transitif, kini langsung. |
| `package_info_plus` | `^9.0.1` | Sudah ada di lock (9.0.1) sebagai transitif, kini langsung. |

Tidak ada upgrade mayor dependensi maupun Flutter SDK.

## Berkas yang diubah atau ditambahkan

Baru: `lib/core/widgets/articomm_logo.dart`, `lib/screens/profile_sections.dart`, `assets/brand/articomm_logo.svg`, `assets/team/README.md`, `web/favicon.svg`, `android/.../res/drawable/ic_launcher_foreground.xml`, `res/mipmap-anydpi-v26/ic_launcher.xml`, `res/values/ic_launcher_background.xml`, `docs/UI_REFINEMENT_ARTICOMM.md`, `docs/screenshots/*.png`.

Diubah: `lib/auth/clerk_account.dart`, `lib/auth/clerk_workspace_native.dart`, `lib/auth/clerk_workspace_web.dart`, `lib/screens/home_dashboard_screen.dart`, `lib/screens/analysis_result_screen.dart`, `web/clerk_bridge.js`, `web/index.html`, `web/manifest.json`, `web/favicon.png`, `web/icons/Icon-*.png` (4), `android/.../AndroidManifest.xml` (label "Articomm"), `res/mipmap-*/ic_launcher.png` (5), `pubspec.yaml`, `pubspec.lock`, `test/widget_test.dart`, `README.md`, `docs/ARSITEKTUR_AI.md`, `docs/RIWAYAT_PERUBAHAN_ARTICOMM.md`, `docs/CURRENT_STATUS_ARTICOMM.md`.

## Dokumentasi yang disinkronkan

- `ARSITEKTUR_AI.md`: versi menjadi 1.2.0+4 / 1.2.0, daftar metode CORS menjadi GET, POST, PATCH, DELETE.
- `RIWAYAT_PERUBAHAN_ARTICOMM.md`: jumlah berkas usang diganti angka audit, catatan Firebase/OTP ditandai historis, bagian "UI/UX refinement" ditambahkan.
- `CURRENT_STATUS_ARTICOMM.md`: catatan pembaruan di atas ringkasan. Isi audit tidak ditulis ulang.
- `README.md`: bagian Aset UI untuk logo dan foto tim.

## Hasil pengujian

| Pemeriksaan | Hasil | Baseline |
| --- | --- | --- |
| `flutter analyze --no-pub` | 0 issue | 0 |
| `flutter test --no-pub` | **17/17 lulus** | 14/14 |
| Backend `unittest` | **31/31 lulus** | 31/31 |
| `flutter build web` (aplikasi nyata) | Berhasil. `main.dart.js` tidak memuat pola kunci (`sb_publishable_`, `AIza`, `sk_test_`) | – |
| `flutter build apk --debug` | Berhasil (`app-debug.apk`, 232 MB), resource ikon adaptif valid | – |

Tiga tes baru: Profile viewport sempit (akun, tim, About, versi "1.2.0 (build 4)", tanpa exception), Profile viewport lebar (Team dan About sejajar), dan fallback inisial saat foto tim tidak ada. Tes viewport lebar untuk halaman dossier diperbarui untuk accordion (Expand all / Collapse all). Total 14 tes lama tetap lulus.

## Screenshot

Diambil dengan Chrome headless dari build web sementara berisi data contoh (akun dan jurnal fiktif, tanpa Clerk). Build dan entrypoint sementara sudah dihapus.

- [Profile lebar](screenshots/profile-wide.png)
- [Profile sempit (500 px)](screenshots/profile-narrow.png)
- [Dashboard lebar](screenshots/overview-wide.png)
- [Analysis Result lebar](screenshots/result-wide.png)
- [Analysis Result sempit (500 px)](screenshots/result-narrow.png)

Chrome headless tidak mau membuka jendela di bawah 500 px, sehingga tampilan 360 px hanya diverifikasi lewat widget test (tanpa overflow).

## Kendala yang tersisa

1. **Pengujian live belum dilakukan.** Login Clerk nyata, Supabase, Gemini, OpenAlex, dan perangkat Android USB tidak dijalankan karena konfigurasi environment backend tidak tersedia di mesin ini. Tidak ada klaim live yang dibuat di laporan ini.
2. **Foto anggota tim belum ada.** Berkas `adlin_naufal.jpg`, `ahmad_afif.jpg`, dan `muhammad_hisyam.jpg` perlu ditambahkan sendiri ke `flutter_app/assets/team/`. Sampai itu, tampil inisial (AN, AA, MH). Jalur foto sungguhan hanya dicakup oleh logika pengecekan manifest, belum diuji dengan berkas gambar.
3. **Foto akun Clerk belum diuji dengan akun nyata.** Di Web, gambar jaringan dapat gagal karena CORS pada CanvasKit. Bila gagal, tampil avatar inisial. Tombol Account Settings belum diuji pada sesi Clerk asli di Android dan Chrome.
4. **Ikon launcher belum dilihat di perangkat.** Build APK lolos, tetapi tampilan ikon adaptif pada launcher Android belum diperiksa visual.
5. **Upload PDF, Library, dan Similar Articles tidak direfine secara visual** dan tidak difoto, karena tidak ada perubahan di sana. Kode `DocumentStatus` tak terpakai dan temuan non-UI lain dari audit tetap terbuka.
6. Perubahan masih berupa working tree lokal. Belum ada commit.
