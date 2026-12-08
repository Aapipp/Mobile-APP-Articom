import logging
import time
from dotenv import load_dotenv
from fastapi import FastAPI, UploadFile, File, Form, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from .schemas import (
    OtpRequest,
    OtpVerifyRequest,
    AnalysisResponse,
    RecommendationRequest,
    RecommendationResponse,
)
from .services.otp_service import generate_and_send_otp, verify_otp
from .services.pdf_extractor import extract_text_from_pdf
from .services.scibert_classifier import classify_topic
from .services.sbert_similarity import find_similar_papers
from .services.info_extractor import extract_research_info
from .services.recommendation_service import get_similar_articles

load_dotenv()
logging.basicConfig(level=logging.INFO)

app = FastAPI(title="Articomm Text Mining API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {"status": "ok", "service": "Articomm API"}


@app.post("/api/v1/auth/send-otp")
def send_otp(payload: OtpRequest):
    generate_and_send_otp(payload.email)
    return {"message": "OTP sent"}


@app.post("/api/v1/auth/verify-otp")
def check_otp(payload: OtpVerifyRequest):
    if not verify_otp(payload.email, payload.otp):
        raise HTTPException(status_code=400, detail="Invalid or expired OTP")
    return {"verified": True}


@app.post("/api/v1/recommendations", response_model=RecommendationResponse)
async def recommend_similar_articles(payload: RecommendationRequest):
    if not payload.title.strip() and not (payload.abstract or "").strip():
        raise HTTPException(
            status_code=400,
            detail="Judul atau abstrak artikel diperlukan untuk mencari artikel mirip.",
        )

    result = await get_similar_articles(
        title=payload.title.strip(),
        abstract=payload.abstract,
        source_doi=payload.source_doi,
        max_results=payload.max_results,
    )
    return result


@app.post("/api/v1/analyze", response_model=AnalysisResponse)
async def analyze_pdf(
    file: UploadFile = File(...),
    deep_nlp_extraction: bool = Form(True),
    cross_reference: bool = Form(True),
):
    start = time.time()
    if not file.filename.lower().endswith(".pdf"):
        raise HTTPException(status_code=400, detail="File harus berformat PDF")

    pdf_bytes = await file.read()
    size_mb = round(len(pdf_bytes) / (1024 * 1024), 2)

    extracted = extract_text_from_pdf(pdf_bytes)
    if len(extracted["text"]) < 100:
        raise HTTPException(
            status_code=422,
            detail="PDF tidak memiliki text layer yang cukup (kemungkinan hasil scan).",
        )

    classification = classify_topic(extracted["text"])
    extractions = extract_research_info(extracted["text"]) if deep_nlp_extraction else {
        "research_topic": "-", "main_objective": "-", "algorithm_method": "-",
        "dataset_testbed": "-", "evaluation_metrics": "-"
    }
    similar = find_similar_papers(extracted["text"]) if cross_reference else []

    return {
        "processing_time_sec": round(time.time() - start, 2),
        "metadata": {
            "title": extracted["title"],
            "authors": extracted["authors"],
            "filename": file.filename,
            "file_size_mb": size_mb,
        },
        "classification": classification,
        "extractions": extractions,
        "similar_papers": similar,
    }
