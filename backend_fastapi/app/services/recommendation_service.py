import asyncio
import json
import logging
import math
import os
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Dict, List, Optional, Tuple

from .gemini_service import AIError, EMBEDDING_MODEL, embed_articles

logger = logging.getLogger("articomm.recommendations")

_STOPWORDS = {
    "a", "an", "and", "are", "as", "at", "be", "by", "for", "from", "has",
    "in", "into", "is", "it", "its", "of", "on", "or", "that", "the", "their",
    "this", "to", "using", "via", "with", "based", "towards", "toward",
    "analysis", "study", "system", "systems", "approach", "method", "paper",
}

_LINK_PRIORITY = {
    "open_access_pdf": 3,
    "doi": 2,
    "article_page": 1,
}


def normalize_doi(raw_doi: Optional[str]) -> Optional[str]:
    if not raw_doi:
        return None
    cleaned = raw_doi.strip().lower()
    cleaned = re.sub(r"^https?://(dx\.)?doi\.org/", "", cleaned)
    cleaned = re.sub(r"^doi:\s*", "", cleaned)
    return cleaned or None


def normalize_title(title: Optional[str]) -> str:
    if not title:
        return ""
    lowered = re.sub(r"[^a-z0-9\s]", " ", title.lower())
    return re.sub(r"\s+", " ", lowered).strip()


def _tokenize(text: Optional[str]) -> List[str]:
    if not text:
        return []
    tokens = re.findall(r"[a-z0-9]{2,}", text.lower())
    return [t for t in tokens if t not in _STOPWORDS]


def _jaccard(a: List[str], b: List[str]) -> float:
    set_a, set_b = set(a), set(b)
    if not set_a or not set_b:
        return 0.0
    return len(set_a & set_b) / len(set_a | set_b)


def _is_valid_http_url(url: Optional[str]) -> bool:
    if not url or not isinstance(url, str):
        return False
    u = url.strip()
    return u.startswith("https://") or u.startswith("http://")


def resolve_best_link(
    oa_pdf_url: Optional[str],
    doi_url: Optional[str],
    landing_url: Optional[str],
) -> Optional[Tuple[str, str]]:
    """Priority: 1) Open Access PDF, 2) DOI URL, 3) Article landing page."""
    if _is_valid_http_url(oa_pdf_url):
        return ("open_access_pdf", oa_pdf_url.strip())
    if _is_valid_http_url(doi_url):
        return ("doi", doi_url.strip())
    if _is_valid_http_url(landing_url):
        return ("article_page", landing_url.strip())
    return None


def _reconstruct_openalex_abstract(inverted_index: Optional[dict]) -> str:
    if not isinstance(inverted_index, dict) or not inverted_index:
        return ""
    positions: List[Tuple[int, str]] = []
    for word, idx_list in inverted_index.items():
        if not isinstance(idx_list, list):
            continue
        for pos in idx_list:
            if isinstance(pos, int):
                positions.append((pos, word))
    if not positions:
        return ""
    positions.sort(key=lambda item: item[0])
    return " ".join(word for _, word in positions)


def _build_search_query(title: str, abstract: Optional[str]) -> str:
    clean_title = re.sub(r"\s+", " ", (title or "").strip())
    if len(clean_title) >= 12:
        # Keep query focused (OpenAlex & Semantic Scholar work best with concise terms)
        words = clean_title.split()
        return " ".join(words[:14])
    tokens = _tokenize(f"{clean_title} {abstract or ''}")
    return " ".join(tokens[:12])


def fetch_openalex_candidates(
    query: str, limit: int = 12, timeout: float = 8.0
) -> Tuple[List[dict], str, Optional[str]]:
    """Fetch paper candidates from OpenAlex Works API without raising."""
    if not query.strip():
        return [], "skipped", "Empty query"

    params = {
        "search": query,
        "per-page": str(limit),
        "select": "id,doi,title,publication_year,primary_location,best_oa_location,open_access,abstract_inverted_index,authorships",
    }
    url = f"https://api.openalex.org/works?{urllib.parse.urlencode(params)}"
    headers = {"User-Agent": "ArticommResearchApp/1.0"}
    api_key = (os.getenv("OPENALEX_API_KEY") or "").strip()
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    req = urllib.request.Request(url, headers=headers)

    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        results = payload.get("results") or []
        candidates: List[dict] = []
        for item in results:
            title = (item.get("title") or "").strip()
            if not title:
                continue

            best_oa = item.get("best_oa_location") or {}
            primary_loc = item.get("primary_location") or {}
            open_access = item.get("open_access") or {}

            oa_pdf = best_oa.get("pdf_url") or primary_loc.get("pdf_url")
            norm_doi = normalize_doi(item.get("doi"))
            doi_url = f"https://doi.org/{norm_doi}" if norm_doi else None
            landing = (
                primary_loc.get("landing_page_url")
                or best_oa.get("landing_page_url")
                or (open_access.get("oa_url") if open_access.get("is_oa") else None)
                or item.get("id")
            )

            best_link = resolve_best_link(oa_pdf, doi_url, landing)
            if not best_link:
                continue

            abstract_text = _reconstruct_openalex_abstract(
                item.get("abstract_inverted_index")
            )
            candidates.append(
                {
                    "title": title,
                    "abstract": abstract_text,
                    "doi": norm_doi,
                    "year": item.get("publication_year"),
                    "authors": [
                        name for authorship in (item.get("authorships") or [])
                        if (name := (authorship.get("author") or {}).get("display_name"))
                    ],
                    "link_type": best_link[0],
                    "url": best_link[1],
                    "provider": "openalex",
                }
            )
        return candidates, "ok", None
    except urllib.error.HTTPError as e:
        status = "rate_limited" if e.code == 429 else "error"
        return [], status, f"HTTP {e.code}: {e.reason}"
    except Exception as e:
        return [], "error", f"{type(e).__name__}: {e}"


def fetch_semantic_scholar_candidates(
    query: str, limit: int = 12, timeout: float = 8.0
) -> Tuple[List[dict], str, Optional[str]]:
    """Fetch paper candidates from Semantic Scholar Graph API without raising."""
    if not query.strip():
        return [], "skipped", "Empty query"

    params = {
        "query": query,
        "limit": str(limit),
        "fields": "title,year,externalIds,url,openAccessPdf,abstract,venue,authors",
    }
    url = f"https://api.semanticscholar.org/graph/v1/paper/search?{urllib.parse.urlencode(params)}"
    headers = {"User-Agent": "ArticommResearchApp/1.0"}
    api_key = (os.getenv("SEMANTIC_SCHOLAR_API_KEY") or "").strip()
    if api_key:
        headers["x-api-key"] = api_key

    last_status = "error"
    last_err: Optional[str] = None

    for attempt in range(2):
        req = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                payload = json.loads(resp.read().decode("utf-8"))
            results = payload.get("data") or []
            candidates: List[dict] = []
            for item in results:
                title = (item.get("title") or "").strip()
                if not title:
                    continue

                ext_ids = item.get("externalIds") or {}
                norm_doi = normalize_doi(ext_ids.get("DOI"))
                doi_url = f"https://doi.org/{norm_doi}" if norm_doi else None
                oa_pdf = (item.get("openAccessPdf") or {}).get("url")
                landing = item.get("url")

                best_link = resolve_best_link(oa_pdf, doi_url, landing)
                if not best_link:
                    continue

                candidates.append(
                    {
                        "title": title,
                        "abstract": (item.get("abstract") or "").strip(),
                        "doi": norm_doi,
                        "year": item.get("year"),
                        "authors": [author["name"] for author in (item.get("authors") or [])
                                    if author.get("name")],
                        "link_type": best_link[0],
                        "url": best_link[1],
                        "provider": "semantic_scholar",
                    }
                )
            return candidates, "ok", None
        except urllib.error.HTTPError as e:
            if e.code == 429:
                last_status = "rate_limited"
                last_err = "HTTP 429: Semantic Scholar rate limit exceeded"
                if attempt == 0:
                    time.sleep(1.2)
                    continue
            else:
                last_status = "error"
                last_err = f"HTTP {e.code}: {e.reason}"
            break
        except Exception as e:
            last_status = "error"
            last_err = f"{type(e).__name__}: {e}"
            break

    return [], last_status, last_err


def _article_text(title: str, abstract: Optional[str]) -> str:
    text = "\n".join(part.strip() for part in (title, abstract or "") if part.strip())
    # Keep the input comfortably within the text embedding model's token budget.
    return text.encode("utf-8")[:4000].decode("utf-8", errors="ignore")


def _is_source_article(
    source_title_norm: str,
    source_title_tokens: List[str],
    source_doi_norm: Optional[str],
    cand: dict,
) -> bool:
    cand_doi = normalize_doi(cand.get("doi"))
    if source_doi_norm and cand_doi and source_doi_norm == cand_doi:
        return True

    cand_title_norm = normalize_title(cand.get("title"))
    if not cand_title_norm:
        return True
    if source_title_norm and cand_title_norm == source_title_norm:
        return True

    if source_title_tokens:
        cand_tokens = _tokenize(cand.get("title"))
        if _jaccard(source_title_tokens, cand_tokens) >= 0.85:
            return True
    return False


def _merge_candidates(
    source_title: str, candidates: List[dict], source_doi: Optional[str]
) -> List[dict]:
    src_title_norm = normalize_title(source_title)
    src_title_tokens = _tokenize(source_title)
    src_doi_norm = normalize_doi(source_doi)

    deduped: List[dict] = []
    doi_index: Dict[str, int] = {}
    title_index: Dict[str, int] = {}

    for cand in candidates:
        if _is_source_article(src_title_norm, src_title_tokens, src_doi_norm, cand):
            continue

        norm_t = normalize_title(cand.get("title"))
        norm_d = normalize_doi(cand.get("doi"))
        existing_idx = None
        if norm_d and norm_d in doi_index:
            existing_idx = doi_index[norm_d]
        elif norm_t in title_index:
            existing_idx = title_index[norm_t]

        if existing_idx is not None:
            prev = deduped[existing_idx]
            prev_prio = _LINK_PRIORITY.get(prev.get("link_type", ""), 0)
            cand_prio = _LINK_PRIORITY.get(cand.get("link_type", ""), 0)
            if cand_prio > prev_prio:
                prev["link_type"] = cand["link_type"]
                prev["url"] = cand["url"]
            if len(cand.get("abstract") or "") > len(prev.get("abstract") or ""):
                prev["abstract"] = cand["abstract"]
            title_index[norm_t] = existing_idx
            if norm_d:
                doi_index[norm_d] = existing_idx
            if not prev.get("doi") and norm_d:
                prev["doi"] = norm_d
            if prev.get("provider") != cand.get("provider"):
                prev["provider"] = f"{prev['provider']}+{cand['provider']}"
            continue

        entry = dict(cand)
        entry["doi"] = norm_d
        idx = len(deduped)
        deduped.append(entry)
        title_index[norm_t] = idx
        if norm_d:
            doi_index[norm_d] = idx

    return deduped


def rank_and_merge_candidates(
    source_title: str,
    source_abstract: Optional[str],
    candidates: List[dict],
    source_doi: Optional[str] = None,
    max_results: int = 5,
) -> tuple[List[dict], int]:
    deduped = _merge_candidates(source_title, candidates, source_doi)
    if not deduped:
        return [], 0
    texts = [_article_text(source_title, source_abstract)]
    texts.extend(_article_text(item["title"], item.get("abstract")) for item in deduped)
    vectors, embedded_count = embed_articles(texts)
    source = vectors[0]
    scored = []
    for entry, vector in zip(deduped, vectors[1:], strict=True):
        # Vectors are L2 normalized by embed_articles, so their dot product is cosine.
        cosine = math.fsum(a * b for a, b in zip(source, vector, strict=True))
        scored.append({
            "title": entry["title"],
            "url": entry["url"],
            "link_type": entry["link_type"],
            "provider": entry["provider"],
            "year": entry.get("year"),
            "authors": entry.get("authors") or [],
            "similarity_score": max(-1.0, min(1.0, cosine)),
        })
    scored.sort(
        key=lambda item: (item["similarity_score"], _LINK_PRIORITY[item["link_type"]]),
        reverse=True,
    )
    return scored[:max(1, min(max_results, 5))], embedded_count


async def get_similar_articles(
    title: str,
    abstract: Optional[str] = None,
    source_doi: Optional[str] = None,
    max_results: int = 5,
) -> dict:
    """Query OpenAlex & Semantic Scholar in parallel with partial-failure resilience."""
    start = time.monotonic()
    query = _build_search_query(title, abstract)
    if not query:
        raise AIError(400, "Judul atau abstrak tidak memuat kata yang dapat dicari.")

    (oa_items, oa_status, oa_err), (s2_items, s2_status, s2_err) = await asyncio.gather(
        asyncio.to_thread(fetch_openalex_candidates, query),
        asyncio.to_thread(fetch_semantic_scholar_candidates, query),
    )

    sources_status = {
        "openalex": oa_status,
        "semantic_scholar": s2_status,
    }
    errors: Dict[str, str] = {}
    if oa_err:
        errors["openalex"] = oa_err
        logger.warning("OpenAlex lookup issue: %s", oa_err)
    if s2_err:
        errors["semantic_scholar"] = s2_err
        logger.warning("Semantic Scholar lookup issue: %s", s2_err)

    if oa_status != "ok" and s2_status != "ok":
        if oa_status == "rate_limited" or s2_status == "rate_limited":
            raise AIError(429, "Sumber artikel sedang dibatasi (HTTP 429). Coba lagi nanti.", 30)
        raise AIError(502, "OpenAlex dan Semantic Scholar tidak dapat dihubungi.")

    merged, embedded_count = await asyncio.to_thread(
        rank_and_merge_candidates,
        source_title=title,
        source_abstract=abstract,
        candidates=[*oa_items, *s2_items],
        source_doi=source_doi,
        max_results=max_results,
    )

    partial_failure = bool(errors)
    logger.info(
        "Recommendations status=%s count=%d ranked=%s",
        sources_status,
        len(merged),
        [(m["provider"], m["link_type"], m["similarity_score"]) for m in merged],
    )

    return {
        "embedding_model": EMBEDDING_MODEL,
        "processing_time_sec": round(time.monotonic() - start, 3),
        "embedded_texts": embedded_count,
        "recommendations": merged,
        "partial_failure": partial_failure,
        "sources_status": sources_status,
        "errors": errors,
    }
