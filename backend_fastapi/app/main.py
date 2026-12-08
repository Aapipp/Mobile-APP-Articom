import asyncio
import logging
import time
from threading import Lock
from uuid import uuid4

import fitz
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import ValidationError
from starlette.datastructures import UploadFile as MultipartFile
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.formparsers import MultiPartException

from .clerk_auth import configured_origins, require_clerk_session
from .library import router as library_router
from .schemas import AnalysisResponse, ArticleResume, RecommendationRequest, RecommendationResponse
from .services.gemini_service import ANALYSIS_MODEL, EMBEDDING_MODEL, AIError, analyze_text
from .services.pdf_extractor import extract_text_from_pdf
from .services.recommendation_service import get_similar_articles, normalize_doi

load_dotenv()
logging.basicConfig(level=logging.INFO)

API_VERSION = "1.2.0"
MAX_PDF_BYTES = 25 * 1024 * 1024
_MAX_REQUEST_BYTES = MAX_PDF_BYTES + 64 * 1024
_RESUME_FORM_SCHEMA = {
    "requestBody": {"required": True, "content": {"multipart/form-data": {"schema": {
        "type": "object",
        "required": ["file"],
        "properties": {"file": {"type": "string", "format": "binary"}},
    }}}},
}
_pdf_lock = Lock()

app = FastAPI(title="Articomm API", version=API_VERSION)
app.add_middleware(
    CORSMiddleware,
    allow_origins=configured_origins("ARTICOMM_CORS_ORIGINS"),
    allow_methods=["GET", "POST", "PATCH", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
    expose_headers=["Retry-After", "X-Articomm-Error-Code"],
)
app.include_router(library_router)


@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "Articomm API",
        "version": API_VERSION,
        "analysis_model": ANALYSIS_MODEL,
        "embedding_model": EMBEDDING_MODEL,
    }


def _ai_http_error(error: AIError) -> HTTPException:
    headers = {}
    if error.retry_after:
        headers["Retry-After"] = str(error.retry_after)
    if error.code:
        headers["X-Articomm-Error-Code"] = error.code
    return HTTPException(status_code=error.status, detail=str(error), headers=headers)


@app.post(
    "/api/v1/recommendations", response_model=RecommendationResponse,
    dependencies=[Depends(require_clerk_session)],
    openapi_extra={"requestBody": {"required": True, "content": {
        "application/json": {"schema": RecommendationRequest.model_json_schema()},
    }}},
)
async def recommendations(request: Request):
    if request.headers.get("content-type", "").partition(";")[0].strip().lower() != "application/json":
        raise HTTPException(415, "Kirim judul dan abstrak sebagai JSON.")
    body = bytearray()
    async for chunk in request.stream():
        if len(body) + len(chunk) > 512 * 1024:
            raise HTTPException(413, "Permintaan artikel mirip terlalu besar.")
        body.extend(chunk)
    try:
        payload = RecommendationRequest.model_validate_json(body)
    except ValidationError:
        raise HTTPException(422, "Data pencarian artikel mirip tidak valid.") from None
    return await recommend_similar_articles(payload)


async def recommend_similar_articles(payload: RecommendationRequest):
    title = payload.title.strip()
    if not title and not (payload.abstract or "").strip():
        raise HTTPException(status_code=400, detail="Judul atau abstrak artikel diperlukan.")
    try:
        return await asyncio.wait_for(get_similar_articles(
            title=title,
            abstract=payload.abstract,
            source_doi=payload.source_doi,
            max_results=payload.max_results,
        ), timeout=55)
    except AIError as error:
        raise _ai_http_error(error) from None
    except TimeoutError:
        raise HTTPException(504, "Pencarian artikel mirip melewati batas waktu.") from None


def _analyze_pdf_bytes(pdf_bytes: bytes):
    # PyMuPDF only supports one thread at a time in the same process.
    with _pdf_lock:
        try:
            extracted = extract_text_from_pdf(pdf_bytes)
        except ValueError as error:
            raise AIError(422, str(error)) from None
        except (fitz.FileDataError, fitz.mupdf.FzErrorBase, RuntimeError):
            raise AIError(422, "PDF rusak atau tidak dapat dibaca.") from None
    if len(extracted) < 100:
        raise AIError(422, "Teks PDF terlalu sedikit. Untuk PDF hasil scan, jalankan OCR terlebih dahulu.")
    return analyze_text(extracted)


@app.post("/api/v1/analyze", response_model=AnalysisResponse, include_in_schema=False,
          dependencies=[Depends(require_clerk_session)])
@app.post("/api/v1/resume", response_model=AnalysisResponse, openapi_extra=_RESUME_FORM_SCHEMA,
          dependencies=[Depends(require_clerk_session)])
async def resume_pdf(request: Request):
    # Authenticate before request.form() reads or spools the multipart body.
    if request.headers.get("content-type", "").partition(";")[0].strip().lower() != "multipart/form-data":
        raise HTTPException(415, "Kirim PDF dengan multipart/form-data.")
    try:
        content_length = int(request.headers.get("content-length", "0"))
    except ValueError:
        raise HTTPException(400, "Ukuran permintaan tidak valid.") from None
    if content_length > _MAX_REQUEST_BYTES:
        raise HTTPException(413, "Ukuran PDF melebihi batas 25 MB.")

    received = 0

    async def receive():
        nonlocal received
        message = await request.receive()
        received += len(message.get("body", b""))
        if received > _MAX_REQUEST_BYTES:
            raise MultiPartException("PDF request too large")
        return message

    bounded_request = Request(request.scope, receive)
    try:
        async with bounded_request.form(max_files=1, max_fields=0) as form:
            file = form.get("file")
            if not isinstance(file, MultipartFile):
                raise HTTPException(422, "Field file PDF wajib disertakan.")
            return await analyze_pdf(file)
    except (StarletteHTTPException, MultiPartException):
        if received > _MAX_REQUEST_BYTES:
            raise HTTPException(413, "Ukuran PDF melebihi batas 25 MB.") from None
        raise


async def analyze_pdf(file: UploadFile):
    start = time.monotonic()
    filename = file.filename or ""
    if not filename.lower().endswith(".pdf"):
        raise HTTPException(400, "File harus berformat PDF.")
    pdf_bytes = await file.read(MAX_PDF_BYTES + 1)
    if len(pdf_bytes) > MAX_PDF_BYTES:
        raise HTTPException(413, "Ukuran PDF melebihi batas 25 MB.")
    if not pdf_bytes:
        raise HTTPException(422, "File PDF kosong.")

    try:
        result, usage, cached = await asyncio.wait_for(
            asyncio.to_thread(_analyze_pdf_bytes, pdf_bytes), timeout=80,
        )
    except AIError as error:
        raise _ai_http_error(error) from None
    except TimeoutError:
        raise HTTPException(504, "Analisis PDF melewati batas waktu.") from None

    return {
        "id": uuid4(),
        "processing_time_sec": round(time.monotonic() - start, 3),
        "cached": cached,
        "usage": usage,
        "metadata": {
            "title": result.title,
            "authors": result.authors,
            "filename": filename,
            "file_size_mb": round(len(pdf_bytes) / (1024 * 1024), 2),
            "abstract": result.abstract_excerpt,
            "doi": normalize_doi(result.doi),
        },
        "classification": {
            "model": ANALYSIS_MODEL,
            "category": result.category,
            "sub_topic": result.topic,
        },
        "resume": ArticleResume.model_validate(result.model_dump(include=set(ArticleResume.model_fields))),
    }
