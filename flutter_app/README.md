# Articomm Flutter

Workspace Flutter untuk mengunggah PDF telekomunikasi, membaca dan mengekspor resume delapan bagian, menyimpan hasil di Library, dan membuka artikel ilmiah terkait. Clerk menangani login, pendaftaran, dan keluar.

Jalankan [backend lokal](../README.md#menjalankan-secara-lokal-di-windows) terlebih dahulu. Untuk konfigurasi Flutter, gunakan publishable key instance Clerk pengembangan dari Vault atau salinan lokal `dart_defines.json` berdasarkan `dart_defines.example.json`. Set `API_BASE_URL` ke `http://127.0.0.1:8793` untuk backend QA.

```powershell
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8794 --dart-define-from-file=dart_defines.json
flutter analyze --no-pub
flutter test --no-pub
```

Web memakai alamat loopback dan emulator Android memakai `10.0.2.2` saat `API_BASE_URL` kosong, dengan port default 8000. Untuk pengujian Android, aktifkan Native API dan ikuti [pengaturan audience sesi Android](../README.md#konfigurasi-sesi-android). Gunakan hanya publishable key Clerk pada proses build Flutter.

Resume dan klasifikasi memakai Gemini 3.1 Flash-Lite melalui FastAPI. Artikel Mirip dimuat setelah resume menggunakan Gemini Embedding 001 dan cosine similarity. Layar menampilkan pesan API dan tombol **Coba Lagi** jika analisis atau rekomendasi gagal. Lihat [kontrak API dan panduan QA](../docs/ARSITEKTUR_AI.md).
