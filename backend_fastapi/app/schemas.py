from pydantic import BaseModel, Field
from typing import Dict, List, Optional


class OtpRequest(BaseModel):
    email: str


class OtpVerifyRequest(BaseModel):
    email: str
    otp: str


class PaperMetadata(BaseModel):
    title: str
    authors: str
    filename: str
    file_size_mb: float


class ClassificationResult(BaseModel):
    model: str
    category: str
    sub_topic: str
    confidence: float


class ExtractionResult(BaseModel):
    research_topic: str
    main_objective: str
    algorithm_method: str
    dataset_testbed: str
    evaluation_metrics: str


class SimilarPaper(BaseModel):
    title: str
    source: str
    year: int
    similarity_score: float


class AnalysisResponse(BaseModel):
    processing_time_sec: float
    metadata: PaperMetadata
    classification: ClassificationResult
    extractions: ExtractionResult
    similar_papers: List[SimilarPaper]


class RecommendationRequest(BaseModel):
    title: str = ""
    abstract: Optional[str] = None
    source_doi: Optional[str] = None
    max_results: int = Field(default=5, ge=1, le=5)


class RecommendationItem(BaseModel):
    title: str
    url: str
    link_type: str
    provider: str
    similarity_score: float


class RecommendationResponse(BaseModel):
    recommendations: List[RecommendationItem]
    partial_failure: bool
    sources_status: Dict[str, str]
    errors: Dict[str, str]
