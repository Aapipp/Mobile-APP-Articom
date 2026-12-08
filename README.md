# Articomm

Articomm merangkum artikel ilmiah telekomunikasi dari PDF dan mencari artikel terkait. Flutter memakai Clerk untuk masuk dan mengelola sesi. Backend FastAPI memakai PyMuPDF untuk membaca teks, Gemini untuk resume dan klasifikasi, serta Gemini Embedding untuk mengurutkan hasil OpenAlex dan Semantic Scholar. Library menyimpan hasil di Supabase PostgreSQL, tanpa menyimpan file PDF.

- [PRD](docs/PRD.md)
- [Arsitektur Gemini dan panduan QA](docs/ARSITEKTUR_AI.md)
- [Laporan final QA](docs/FINAL_QA_ARTICOMM.md)
- [Konfigurasi Flutter](flutter_app/README.md)

## Jalan cepat (start-dev.ps1)

Dari akar repositori:

```powershell
.\start-dev.ps1 -Configure        # sekali saja: isi kunci yang belum ada lewat input tersembunyi
.\start-dev.ps1 -RestartExisting  # periksa konfigurasi dan port, lalu jalankan backend (8793) dan Flutter Web (8794)
.\start-dev.ps1 -CheckOnly        # hanya memeriksa konfigurasi
```

Konfigurasi backend permanen ada di `backend_fastapi/.env` (di-ignore Git, dibaca otomatis oleh `app/main.py`; contoh di `.env.example`). Konfigurasi Flutter ada di `flutter_app/dart_defines.json` (juga di-ignore Git). Skrip tidak pernah mencetak nilai rahasia. Origin CORS dan `CLERK_AUTHORIZED_PARTIES` harus memuat origin yang persis dipakai di browser (`http://127.0.0.1:8794` dan `http://localhost:8794` berbeda).
## Menjalankan secara lokal di Windows

Di PowerShell, dari akar repositori, jalankan backend dengan Python 3.12 dan paket di `backend_fastapi/requirements.txt`. Jika belum ada lingkungan Python proyek, buat `venv` dan pasang paket tersebut terlebih dahulu.

```powershell
Set-Location backend_fastapi
.\venv\Scripts\python.exe -m pip install -r requirements.txt
$env:CLERK_ISSUER = 'https://<Frontend API Clerk pada Dashboard>'
$env:CLERK_AUTHORIZED_PARTIES = 'http://127.0.0.1:8794'
$env:ARTICOMM_CORS_ORIGINS = 'http://127.0.0.1:8794'
$geminiKeyPath = '<path GEMINI_API_KEY dari Vault OpenBot>'
$env:GEMINI_API_KEY = (Get-Content -Raw -LiteralPath $geminiKeyPath).Trim()
$env:SUPABASE_URL = (Get-Content -Raw -LiteralPath '<path SUPABASE_URL dari Vault OpenBot>').Trim()
$env:SUPABASE_PUBLISHABLE_KEY = (Get-Content -Raw -LiteralPath '<path SUPABASE_PUBLISHABLE_KEY dari Vault OpenBot>').Trim()
try {
    .\venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8793
} finally {
    Remove-Item Env:GEMINI_API_KEY, Env:SUPABASE_URL, Env:SUPABASE_PUBLISHABLE_KEY
}
```

[Swagger lokal](http://127.0.0.1:8793/docs) mendokumentasikan endpoint. Klik **Authorize** dan gunakan token sesi Clerk singkat dari akun uji pada instance yang sama untuk memanggil endpoint AI. Flutter mengirim token sesi segar sendiri. `GET /health` menampilkan versi API dan nama kedua model. Gunakan terminal lain untuk menjalankan Flutter.

```powershell
Set-Location flutter_app
$clerkKeyPath = '<path CLERK_PUBLISHABLE_KEY dari Vault OpenBot>'
$clerkKey = (Get-Content -Raw -LiteralPath $clerkKeyPath).Trim()
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 8794 --dart-define=API_BASE_URL=http://127.0.0.1:8793 "--dart-define=CLERK_PUBLISHABLE_KEY=$clerkKey"
```

Buka `http://127.0.0.1:8794/#/login`. Masuk dengan akun uji di instance Clerk yang sesuai sebelum mengunggah PDF. Gunakan hanya publishable key Clerk di Flutter. `GEMINI_API_KEY` dibaca dari environment proses backend. `OPENALEX_API_KEY` dan `SEMANTIC_SCHOLAR_API_KEY` bersifat opsional di backend.

## Konfigurasi sesi Android

Aktifkan Native API di instance Clerk. Backend menerima token sesi native tanpa `azp` jika request tidak membawa header `Origin` dan token lulus seluruh pemeriksaan sesi. `CLERK_AUDIENCE` bersifat opsional. Jika diisi, token Web dan Android harus membawa klaim `aud` yang cocok.

Untuk perangkat USB dengan build debug, jalankan `adb reverse tcp:8793 tcp:8793` dan gunakan `API_BASE_URL=http://127.0.0.1:8793`. Gunakan HTTPS untuk pengujian build release dan produksi.

## Menyiapkan Library cloud

1. Aktifkan integrasi **Supabase** di dashboard Clerk untuk menambahkan `role: authenticated` pada token sesi standar. Di Supabase, buka **Authentication → Third-Party Auth**, tambahkan Clerk, lalu masukkan domain Clerk dari instance yang sama. Masuk ulang agar aplikasi mendapat token baru. [Panduan resmi Supabase](https://supabase.com/docs/guides/auth/third-party/clerk)
2. Terapkan [migrasi Library](backend_fastapi/supabase/migrations/20261209000100_articomm_library.sql) pada proyek PostgreSQL Articomm. Uji [kebijakan akses](backend_fastapi/supabase/tests/library_rls.sql) memakai koneksi administrator. Gunakan `SUPABASE_DB_URL` dari Vault untuk langkah migrasi dan verifikasi SQL saja.
3. Setelah masuk dengan akun Clerk yang sama, Android dan Chrome memuat Library dari FastAPI. Gunakan tombol sinkronisasi pada Library untuk mengambil perubahan dari perangkat lain. Keluar hanya mengosongkan state lokal. Penghapusan permanen dilakukan lewat tombol hapus jurnal.

## Aset UI

Logo ada di `flutter_app/assets/brand/`. Foto anggota tim opsional: letakkan `adlin_naufal.jpg`, `ahmad_afif.jpg`, dan `muhammad_hisyam.jpg` di `flutter_app/assets/team/`. Tanpa berkas tersebut, halaman Profile menampilkan avatar inisial.

## Tes lokal

```powershell
# Dari backend_fastapi
.\venv\Scripts\python.exe -m unittest discover -s tests -v
# Dari flutter_app
flutter analyze --no-pub
flutter test --no-pub
```
