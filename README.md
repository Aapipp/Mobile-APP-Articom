# Articomm — Mobile Scientific Literature Mining

Aplikasi mobile Flutter untuk **Text Mining (Scientific Literature Mining)** pada jurnal ilmiah bidang Telekomunikasi menggunakan **SciBERT**, **Sentence-BERT**, dan **NLP Information Extraction**.

## Struktur Folder
- `docs/PRD.md`: Product Requirements Document lengkap.
- `flutter_app/`: Source code aplikasi Flutter (5 screen migrasi dari Google Stitch + Register & OTP + Firebase Auth).
- `backend_fastapi/`: Backend Python FastAPI untuk ekstraksi PDF (PyMuPDF), OTP Email, dan pipeline ML (SciBERT, SBERT, NLP IE).

## Quick Start

### 1. Flutter App
```bash
cd flutter_app
flutter pub get
# Pasang google-services.json di android/app/ lalu jalankan:
flutter run
```

### 2. Backend FastAPI
```bash
cd backend_fastapi
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
