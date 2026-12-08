# PRD Articomm

Articomm membantu pengguna membaca dan membandingkan artikel ilmiah telekomunikasi dari PDF di Android dan Chrome. Pengguna masuk lewat Clerk, memilih PDF, membaca dan mengekspor resume, menyimpan hasil di Library, kemudian membuka hingga lima artikel terkait.

## Resume artikel

- Terima satu PDF hingga 25 MiB. PyMuPDF membaca teks asli. PDF rusak atau tanpa cukup teks menerima pesan yang dapat ditindaklanjuti. Pemenggalan kata di akhir baris dirapikan dan tanda hubung pada kata majemuk dipertahankan bila ada bukti atau bentuknya ambigu.
- Gemini 3.1 Flash-Lite menyusun JSON dengan skema tetap. Pydantic memvalidasi hasil dan kategori topik yang ditentukan backend. Gemini memilih kategori berdasarkan tujuan, metode, dan hasil utama penelitian. Data yang tidak tercantum tidak diisi dengan tebakan.
- Tampilkan delapan bagian dalam satu kartu. Bagian yang tidak disebutkan di artikel diberi keterangan sesuai data yang tersedia.

1. Judul
2. Ringkasan Singkat
3. Topik
4. Masalah dan Tujuan
5. Metode
6. Data dan Pengujian
7. Hasil Utama
8. Kesimpulan dan Batasan

## Artikel mirip

- Tampilkan resume segera setelah tersedia dan muat rekomendasi secara terpisah.
- Gunakan judul dan abstrak asli yang tersedia. Ambil kandidat dari OpenAlex dan Semantic Scholar, saring artikel sumber, dan gabungkan duplikat.
- Gemini Embedding 001 menghasilkan vektor teks. Urutkan kandidat dengan cosine similarity dan tampilkan hingga lima tautan. Urutan preferensi tautan adalah PDF akses terbuka, DOI, lalu halaman artikel.
- Jika satu sumber gagal, tampilkan hasil yang tersedia. Jika layanan gagal menghasilkan rekomendasi, sediakan pesan dan tombol **Coba Lagi**.

## Infrastruktur

Clerk adalah penyedia autentikasi aplikasi. FastAPI menerima token Bearer dengan tanda tangan JWT Clerk yang valid, issuer yang sesuai, masa aktif, serta authorized party atau audience yang dikonfigurasi. CORS hanya mengizinkan origin yang ditetapkan. Pemeriksaan kesehatan tersedia tanpa sesi. FastAPI mengelola ekstraksi PDF, kredensial Gemini, cache sementara, batas permintaan lokal, timeout, dan percobaan ulang dengan jeda eksponensial dan jitter. Batas lokal dan penolakan kuota dari penyedia dilaporkan terpisah. Lihat [arsitektur dan kontrak API](ARSITEKTUR_AI.md) serta [audit awal](AUDIT_PRD_ARTICOMM.md).

## Library cloud

- Setelah analisis, simpan metadata PDF, resume delapan bagian, klasifikasi, dan waktu analisis. Tambahkan rekomendasi terurut beserta skor similarity ketika tersedia. File PDF tidak disimpan di cloud.
- Muat Library saat masuk atau membuka aplikasi dengan sesi aktif. Data akun yang sama tersedia di Android dan Chrome. Perubahan bookmark dan penghapusan disimpan melalui FastAPI. Logout membersihkan state lokal.
- Buka resume dan rekomendasi tersimpan tanpa permintaan Gemini. Cari rekomendasi ketika belum tersimpan atau saat pengguna memilih muat ulang.
- PostgreSQL menerapkan RLS untuk baca, buat, ubah, dan hapus. Setiap baris diikat pada `sub` dari token Clerk yang diverifikasi.
