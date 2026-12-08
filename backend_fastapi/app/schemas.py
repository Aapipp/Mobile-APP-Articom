from enum import Enum
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints
from typing import Annotated

NonEmpty = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]


class TopicCategory(str, Enum):
    WIRELESS = "5G/6G & MIMO"
    IOT = "IoT & LPWAN"
    OPTICAL = "Optical Fiber"
    SATELLITE = "Satellite & NTN"
    SECURITY = "Wireless Security"
    NETWORK = "Network Optimization"
    SIGNAL = "Signal Processing & PHY Modeling"
    OTHER = "Other Telecommunications"
    OUTSIDE = "Outside Telecommunications"


class ArticleResume(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: NonEmpty
    short_summary: NonEmpty
    topic: NonEmpty
    problem_and_objective: NonEmpty
    method: NonEmpty | None
    data_and_testing: NonEmpty | None
    key_results: NonEmpty | None
    conclusion_and_limitations: NonEmpty | None


class GeminiAnalysis(ArticleResume):
    category: TopicCategory
    abstract_excerpt: NonEmpty | None
    authors: NonEmpty | None
    doi: NonEmpty | None


class PaperMetadata(BaseModel):
    title: str
    authors: str | None
    filename: str
    file_size_mb: float
    abstract: str | None
    doi: str | None


class ClassificationResult(BaseModel):
    model: str
    category: TopicCategory
    sub_topic: str


class TokenUsage(BaseModel):
    prompt_tokens: int | None = None
    output_tokens: int | None = None
    thinking_tokens: int | None = None
    total_tokens: int | None = None


class AnalysisResponse(BaseModel):
    id: UUID
    processing_time_sec: float
    cached: bool
    usage: TokenUsage | None
    metadata: PaperMetadata
    classification: ClassificationResult
    resume: ArticleResume


class RecommendationRequest(BaseModel):
    title: str = Field(default="", max_length=1000)
    abstract: str | None = Field(default=None, max_length=30000)
    source_doi: str | None = Field(default=None, max_length=512)
    max_results: int = Field(default=5, ge=1, le=5)


class RecommendationItem(BaseModel):
    title: str
    url: str
    link_type: str
    provider: str
    similarity_score: float = Field(ge=-1, le=1)
    year: int | None = None
    authors: list[str] = Field(default_factory=list)


class RecommendationResponse(BaseModel):
    embedding_model: str
    processing_time_sec: float
    embedded_texts: int
    recommendations: list[RecommendationItem] = Field(max_length=5)
    partial_failure: bool
    sources_status: dict[str, str]
    errors: dict[str, str]
