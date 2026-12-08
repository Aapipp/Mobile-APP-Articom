# Arsitektur AI Articomm

Build Flutter **1.2.0+4**, API **1.2.0**. Tahap UI/UX tidak mengubah kontrak API atau pipeline AI.

```mermaid
flowchart LR
    C[Clerk] --> F[Flutter]
    F -->|PDF dan Bearer JWT| A[FastAPI]
    A -->|Verifikasi tanda tangan| K[JWKS Clerk]
    A --> P[PyMuPDF]
    P -->|Teks asli| G[Gemini 3.1 Flash-Lite]
    G -->|JSON terstruktur| A
    A -->|Resume dan abstrak asli| F
    F -->|Judul, abstrak, DOI, Bearer JWT| R[FastAPI rekomendasi]
    R --> O[OpenAlex]
    R --> S[Semantic Scholar]
    R --> E[Gemini Embedding 001]
    E -->|Vektor| R
    R -->|Cosine similarity dan hingga lima tautan| F
```

## Model dan batas penggunaan

- `gemini-3.1-flash-lite` berstatus stabil dan mendukung structured output. Harga standar free tier untuk input dan output tercantum gratis. Panggilan REST `generateContent` mengirim `responseMimeType` dan `responseSchema`, termasuk enum topik. [Model resmi](https://ai.google.dev/gemini-api/docs/models/gemini-3.1-flash-lite) · [Structured outputs](https://ai.google.dev/gemini-api/docs/structured-output)
- `gemini-embedding-001` berstatus stabil dengan input teks hingga 2.048 token dan free tier untuk input standar. Articomm meminta 768 dimensi dengan tugas `SEMANTIC_SIMILARITY` melalui `batchEmbedContents` sinkron. Mode unggah pekerjaan Batch API memiliki ketentuan harga tersendiri. [Model resmi](https://ai.google.dev/gemini-api/docs/models/gemini-embedding-001) · [Embeddings](https://ai.google.dev/gemini-api/docs/embeddings)
- Google menetapkan batas per proyek berdasarkan tier dan model. Nilai aktif untuk permintaan per menit, token input per menit, dan permintaan per hari ada di dashboard AI Studio. Batas harian reset tengah malam waktu Pasifik. Harga free tier dapat diverifikasi publik, sedangkan kuota aktif proyek QA belum diperiksa. [Dokumentasi kuota](https://ai.google.dev/gemini-api/docs/rate-limits) · [Kuota aktif proyek](https://aistudio.google.com/rate-limit)
- Default batas lokal per proses adalah 6 permintaan generasi dan 12 permintaan embedding per menit, dihitung termasuk retry. Atur melalui `GEMINI_ANALYSIS_RPM` dan `GEMINI_EMBEDDING_RPM`. Satu permintaan embedding sinkron bisa memuat beberapa teks kandidat.

## Autentikasi dan CORS

Endpoint AI membutuhkan `Authorization: Bearer <token-sesi>`. FastAPI memverifikasi tanda tangan RS256 dengan JWKS dari URL HTTPS `CLERK_ISSUER/.well-known/jwks.json` tanpa mengikuti redirect. Token wajib memuat `iss` yang cocok, `sub` dan `sid` yang valid, `sts=active`, serta `iat`, `nbf`, dan `exp` yang divalidasi dengan toleransi selisih jam lima detik. Kunci publik di-cache lima menit per proses dan refresh dibatasi satu percobaan per 15 detik.

Jika token memuat `azp`, nilainya harus cocok persis dengan salah satu origin dalam `CLERK_AUTHORIZED_PARTIES`. Token native tanpa `azp` diterima pada permintaan tanpa header `Origin` setelah lolos pemeriksaan sesi. Permintaan dengan header `Origin` wajib membawa token dengan `azp` yang valid. Jika `CLERK_AUDIENCE` diisi, semua token juga wajib membawa `aud` yang cocok. Log penolakan hanya mencatat kode alasan. [Panduan verifikasi JWT Clerk](https://clerk.com/docs/guides/sessions/manual-jwt-verification)

`ARTICOMM_CORS_ORIGINS` memisahkan origin dengan koma. Origin kosong menutup akses lintas origin dari browser. Middleware mengizinkan GET, POST, PATCH, DELETE, serta header Authorization dan Content-Type. Endpoint resume memeriksa sesi sebelum membaca multipart dan membatasi keseluruhan request menjadi 25 MiB ditambah 64 KiB overhead.

[Verifikasi JWT Clerk](https://clerk.com/docs/guides/sessions/manual-jwt-verification) · [Klaim sesi Clerk](https://clerk.com/docs/guides/sessions/session-tokens)

## Endpoint QA

- `GET /health` melaporkan versi dan nama model. HTTP 200 berarti proses API tersedia.
- `POST /api/v1/resume` menerima multipart dengan field `file`. `/api/v1/analyze` adalah alias dengan kontrak respons yang sama. Respons membawa `resume` (delapan bagian), `classification` (kategori dan subtopik), `metadata` (termasuk `abstract` dan `doi`), `processing_time_sec`, `usage`, dan `cached`. Abstrak diambil dari teks PyMuPDF berdasarkan heading. Pemenggalan baris dirapikan memakai bukti kata utuh dalam PDF dan daftar kecil pola yang ditemukan pada jurnal QA. Tanda hubung yang ambigu dipertahankan. Jika batas bagian sulit dikenali, kutipan model dipakai hanya bila dapat ditemukan verbatim setelah normalisasi spasi. Abstrak yang tidak dapat dipastikan dikirim sebagai `null`.
- `POST /api/v1/recommendations` menerima JSON dengan `title`, `abstract`, `source_doi`, dan opsional `max_results` (1–5). OpenAlex dan Semantic Scholar dicari paralel. Kandidat hasil deduplikasi dan artikel sumber di-embedding dengan judul dan abstrak yang tersedia (maksimal 4.000 byte teks per artikel). Vektor dinormalisasi sebelum penghitungan cosine. Respons memuat `embedding_model`, `processing_time_sec`, `embedded_texts`, `sources_status`, `errors`, dan skor setiap hasil. HTTP 429 Semantic Scholar terlihat sebagai `rate_limited` bila OpenAlex masih memberi hasil.
- Error memakai `detail` dan, bila relevan, header `Retry-After` serta `X-Articomm-Error-Code`. HTTP 429 lokal memakai `gemini_app_rate_limit` dan HTTP 429 Google memakai `gemini_upstream_rate_limit`. File di atas batas menerima 413, file tak terbaca/scan tanpa teks memadai menerima 422, batas layanan 429, dan gangguan eksternal atau timeout menerima 502/503/504 sesuai penyebab. Flutter menggunakan pesan tersebut untuk alur **Coba Lagi**.

## Library cloud

Android dan Chrome memanggil `/api/v1/library` pada FastAPI. FastAPI memverifikasi sesi Clerk, memakai `sub` sebagai pemilik, lalu meneruskan token sesi yang sama dan `apikey` publishable ke Supabase PostgREST. Proyek Supabase harus mempercayai issuer yang sama melalui Third-Party Auth dan token sesi harus membawa `role: authenticated`. Koneksi PostgreSQL administratif hanya dipakai saat migrasi atau pemeriksaan SQL. [Integrasi Clerk resmi](https://supabase.com/docs/guides/auth/third-party/clerk)

| Metode | Endpoint | Efek |
| --- | --- | --- |
| POST | `/api/v1/library` | Simpan metadata, delapan bagian resume, klasifikasi, dan preferensi rekomendasi. UUID analisis yang sama dapat dikirim ulang tanpa duplikasi. |
| GET | `/api/v1/library?limit=50&offset=0` | Daftar dari yang terbaru, termasuk resume dan rekomendasi tersimpan. |
| GET | `/api/v1/library/{id}` | Baca satu entri milik pengguna. |
| PATCH | `/api/v1/library/{id}` | Ubah bookmark atau simpan hasil rekomendasi beserta skor. |
| DELETE | `/api/v1/library/{id}` | Hapus satu entri milik pengguna. |

PostgreSQL memeriksa `(auth.jwt()->>'sub') = clerk_user_id` untuk keempat operasi. Peran `anon` tidak diberi hak pada tabel. Detail, perubahan, dan penghapusan menyertakan filter pemilik pada FastAPI dan mengembalikan 404 jika entri tidak tersedia. Database menyimpan waktu analisis dalam `timestamptz` serta metadata dan hasil AI dalam JSONB. Preferensi bookmark dan rekomendasi dapat diubah secara terpisah. File PDF asli tidak tersimpan.

Flutter memuat Library saat sesi dibuka serta menyediakan sinkronisasi manual. Membaca entri yang sudah memiliki rekomendasi menggunakan hasil tetap di Library. Pemanggilan ulang Gemini Embedding terjadi jika rekomendasi belum tersimpan atau pengguna memilih muat ulang.

## Operasional lokal

Hash SHA-256 dari teks dan identitas model menjadi kunci cache resume serta vektor. Cache sukses disimpan di memori per proses selama satu jam, dengan maksimum 64 resume dan 512 vektor. `usage` bernilai `null` jika analisis memakai cache. Koneksi Gemini memakai timeout dan maksimal tiga percobaan dengan jeda eksponensial acak untuk kegagalan sementara. Setiap panggilan aktual memakai satu slot lokal. HTTP 429 upstream diteruskan langsung dengan waktu tunggu. Jika slot lokal menahan retry setelah 503, respons tetap 503. Batas respons keseluruhan adalah 80 detik untuk resume dan 55 detik untuk rekomendasi.

Teks PDF dikirim ke Google untuk inferensi. Flutter memakai token sesi Clerk untuk mengakses endpoint AI. Lingkungan QA memakai alamat loopback. Gunakan HTTPS, batas ukuran request dan timeout pada ingress, serta pengaturan kuota bersama bila menjalankan lebih dari satu proses produksi. Kunci Gemini disuplai ke environment backend dari Vault OpenBot. Lihat [perintah menjalankan](../README.md#menjalankan-secara-lokal-di-windows).

## Catatan untuk pengujian lima jurnal

1. Jalankan backend dan Flutter web, lalu uji `/#/login` dan masuk dengan akun uji Clerk.
2. Unggah lima PDF telekomunikasi yang memiliki text layer. Untuk setiap PDF, cocokkan delapan bagian, kategori, dan abstrak terhadap dokumen. Kutip status dan waktu dari respons `/api/v1/resume`. Ambil token nyata dari `usage.prompt_tokens`, `usage.output_tokens`, `usage.thinking_tokens`, dan `usage.total_tokens` pada permintaan pertama.
3. Catat waktu, jumlah teks baru yang di-embedding, status kedua sumber, dan urutan hasil dari `/api/v1/recommendations`. Endpoint embedding tidak melaporkan penggunaan token di kontrak Articomm. Jika QA memakai estimasi, labeli terpisah dari token generasi yang dilaporkan Gemini.
4. Unggah ulang satu PDF untuk memeriksa `cached=true`. Uji ulang tombol **Coba Lagi** saat terjadi error, dan cek tautan artikel serta pengecualian artikel sumber.

## Smoke test migrasi awal (API 1.1.0)

PDF *Millimeter-Wave Massive MIMO Testbed with Hybrid Beamforming* menghasilkan resume delapan bagian, kategori **5G/6G & MIMO**, serta abstrak asli yang diteruskan ke rekomendasi. Backend melaporkan 3,875 detik untuk generasi, 6.693 token input, 781 token output, dan total 7.474 token. Unggahan ulang dilayani dari cache dalam 0,219 detik. Pencarian artikel mirip selesai dalam 4,437 detik, meminta 11 embedding baru, dan mengembalikan lima tautan OpenAlex. Semantic Scholar terkena HTTP 429. Angka ini berasal dari satu percobaan lokal. [PDF uji](https://arxiv.org/abs/2012.01584)
