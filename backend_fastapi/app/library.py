"""Library access using the caller's verified Clerk session and PostgreSQL RLS."""

import json
import logging
import os
from dataclasses import dataclass
from datetime import datetime
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, ConfigDict, Field, ValidationError, model_validator

from .clerk_auth import require_clerk_session
from .schemas import ArticleResume, ClassificationResult, PaperMetadata, RecommendationResponse

router = APIRouter(prefix="/api/v1/library", tags=["Library"])
_bearer = HTTPBearer(auto_error=False)
_logger = logging.getLogger(__name__)
_max_response_bytes = 16 * 1024 * 1024


class LibraryCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    id: UUID = Field(default_factory=uuid4)
    metadata: PaperMetadata
    classification: ClassificationResult
    resume: ArticleResume
    processing_time_sec: float = Field(default=0, ge=0, allow_inf_nan=False)
    cross_reference_enabled: bool = True


class LibraryEntry(LibraryCreate):
    analyzed_at: datetime
    is_bookmarked: bool
    recommendations: RecommendationResponse | None = None


class LibraryPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")

    is_bookmarked: bool | None = None
    recommendations: RecommendationResponse | None = None

    @model_validator(mode="after")
    def nonempty_patch(self):
        if self.is_bookmarked is None and self.recommendations is None:
            raise ValueError("Kirim bookmark atau hasil rekomendasi.")
        return self


class _NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


_opener = build_opener(_NoRedirect())


@dataclass(frozen=True)
class LibraryStorage:
    owner: str
    token: str

    def rows(self, method, *, entry_id=None, payload=None, limit=None, offset=None):
        base = os.getenv("SUPABASE_URL", "").strip().rstrip("/")
        key = os.getenv("SUPABASE_PUBLISHABLE_KEY", "").strip()
        try:
            parts = urlsplit(base)
            if (
                parts.scheme != "https" or not parts.hostname or parts.username is not None
                or parts.path or parts.query or parts.fragment or not key.startswith("sb_publishable_")
            ):
                raise ValueError
        except ValueError:
            raise HTTPException(503, "Konfigurasi penyimpanan Library belum tersedia.") from None

        # PostgREST treats double quotes in eq filters literally, so send the raw value.
        filters = {"clerk_user_id": f"eq.{self.owner}"}
        if method == "POST":
            filters = {"on_conflict": "clerk_user_id,id"}
        if entry_id is not None:
            filters["id"] = f"eq.{entry_id}"
        if limit is not None:
            filters.update(order="analyzed_at.desc,id.desc", limit=limit, offset=offset)
        headers = {
            "apikey": key, "Authorization": f"Bearer {self.token}",
            "Accept": "application/json", "Content-Type": "application/json",
            "Prefer": "return=representation",
        }
        if method == "POST":
            headers["Prefer"] += ",resolution=ignore-duplicates"
        request = Request(
            f"{base}/rest/v1/articomm_library?{urlencode(filters)}",
            data=json.dumps(payload, allow_nan=False).encode() if payload is not None else None,
            headers=headers, method=method,
        )
        try:
            with _opener.open(request, timeout=10) as response:
                raw = response.read(_max_response_bytes + 1)
                if len(raw) > _max_response_bytes:
                    raise ValueError("oversized representation")
                rows = json.loads(raw)
            if not isinstance(rows, list) or any(
                not isinstance(row, dict) or row.get("clerk_user_id") != self.owner
                for row in rows
            ):
                raise ValueError("invalid representation")
            return [
                LibraryEntry.model_validate({key: value for key, value in row.items()
                                             if key != "clerk_user_id"})
                for row in rows
            ]
        except HTTPError as error:
            if error.code in (401, 403):
                _logger.warning("library_upstream_auth")
                raise HTTPException(503, "Supabase menolak sesi Clerk untuk Library.",
                                    headers={"X-Articomm-Error-Code": "library_upstream_auth"}) from None
            raise HTTPException(502, "Penyimpanan Library menolak permintaan.") from None
        except (URLError, TimeoutError):
            raise HTTPException(503, "Penyimpanan Library sedang tidak dapat dihubungi.") from None
        except (ValueError, TypeError, ValidationError):
            raise HTTPException(502, "Respons penyimpanan Library tidak valid.") from None


def storage(
    claims: dict = Depends(require_clerk_session),
    bearer: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> LibraryStorage:
    if bearer is None:
        raise HTTPException(401, "Sesi Clerk diperlukan.")
    if claims.get("role") != "authenticated":
        _logger.warning("library_clerk_role_missing")
        raise HTTPException(503, "Sesi Clerk belum memiliki akses penyimpanan Library.",
                            headers={"X-Articomm-Error-Code": "library_clerk_role_missing"})
    return LibraryStorage(claims["sub"], bearer.credentials)


def _entry(rows):
    if not rows:
        raise HTTPException(404, "Jurnal tidak ditemukan di Library.")
    return rows[0]


@router.post("", status_code=201, response_model=LibraryEntry)
def create_entry(data: LibraryCreate, db: LibraryStorage = Depends(storage)):
    payload = data.model_dump(mode="json")
    payload["clerk_user_id"] = db.owner
    rows = db.rows("POST", payload=payload)
    return _entry(rows or db.rows("GET", entry_id=data.id))


@router.get("", response_model=list[LibraryEntry])
def list_entries(
    db: LibraryStorage = Depends(storage),
    limit: int = Query(50, ge=1, le=100),
    offset: int = Query(0, ge=0),
):
    return db.rows("GET", limit=limit, offset=offset)


@router.get("/{entry_id}", response_model=LibraryEntry)
def get_entry(entry_id: UUID, db: LibraryStorage = Depends(storage)):
    return _entry(db.rows("GET", entry_id=entry_id))


@router.patch("/{entry_id}", response_model=LibraryEntry)
def patch_entry(entry_id: UUID, data: LibraryPatch, db: LibraryStorage = Depends(storage)):
    return _entry(db.rows("PATCH", entry_id=entry_id, payload=data.model_dump(
        mode="json", exclude_none=True,
    )))


@router.delete("/{entry_id}", status_code=204)
def delete_entry(entry_id: UUID, db: LibraryStorage = Depends(storage)):
    _entry(db.rows("DELETE", entry_id=entry_id))
    return Response(status_code=204)
