import asyncio
import json
import os
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.main import recommend_similar_articles  # noqa: E402
from app.schemas import RecommendationRequest  # noqa: E402
from app.services.recommendation_service import (  # noqa: E402
    fetch_openalex_candidates,
    fetch_semantic_scholar_candidates,
    get_similar_articles,
    rank_and_merge_candidates,
    resolve_best_link,
)


class RecommendationPipelineTests(unittest.TestCase):
    def test_openalex_key_and_non_pdf_open_access_link(self):
        oa_page = "https://repository.example.org/article/beamforming"
        with patch.dict(os.environ, {"OPENALEX_API_KEY": "fixture-key"}), patch(
            "app.services.recommendation_service.urllib.request.urlopen"
        ) as fetch:
            fetch.return_value.__enter__.return_value.read.return_value = (
                json.dumps({
                    "results": [{
                        "title": "Hybrid beamforming",
                        "open_access": {"is_oa": True, "oa_url": oa_page},
                    }],
                }).encode()
            )
            items, status, error = fetch_openalex_candidates("beamforming")

        request = fetch.call_args.args[0]
        self.assertEqual(request.get_header("Authorization"), "Bearer fixture-key")
        self.assertNotIn("fixture-key", request.full_url)
        self.assertEqual((status, error), ("ok", None))
        self.assertEqual((items[0]["link_type"], items[0]["url"]), ("article_page", oa_page))

    def test_link_priority_order(self):
        self.assertEqual(
            resolve_best_link(
                "https://arxiv.org/pdf/2401.00001.pdf",
                "https://doi.org/10.1109/JSAC.2024.1",
                "https://ieeexplore.ieee.org/document/1",
            ),
            ("open_access_pdf", "https://arxiv.org/pdf/2401.00001.pdf"),
        )
        self.assertEqual(
            resolve_best_link(
                None,
                "https://doi.org/10.1109/JSAC.2024.1",
                "https://ieeexplore.ieee.org/document/1",
            ),
            ("doi", "https://doi.org/10.1109/JSAC.2024.1"),
        )
        self.assertEqual(
            resolve_best_link(
                None,
                None,
                "https://www.semanticscholar.org/paper/abc",
            ),
            ("article_page", "https://www.semanticscholar.org/paper/abc"),
        )

    def test_dedup_source_exclusion_and_max_five(self):
        source_title = "Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems"
        candidates = [
            {
                "title": "Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems",
                "abstract": "Wideband hybrid precoding at 140 GHz.",
                "doi": "10.1109/jsac.2025.001",
                "link_type": "doi",
                "url": "https://doi.org/10.1109/jsac.2025.001",
                "provider": "openalex",
            },
            {
                "title": "True-Time-Delay Hybrid Precoding for Terahertz Massive MIMO",
                "abstract": "Wideband beam squint mitigation in sub-THz MIMO arrays.",
                "doi": "10.1109/twc.2024.123",
                "link_type": "article_page",
                "url": "https://www.semanticscholar.org/paper/ttd",
                "provider": "semantic_scholar",
            },
            {
                "title": "True-Time-Delay Hybrid Precoding for Terahertz Massive MIMO!",
                "abstract": "Wideband beam squint mitigation in sub-THz MIMO arrays with hybrid beamforming.",
                "doi": "https://doi.org/10.1109/TWC.2024.123",
                "link_type": "open_access_pdf",
                "url": "https://arxiv.org/pdf/2401.11111.pdf",
                "provider": "openalex",
            },
            {
                "title": "Low-Resolution Phase Shifter Codebook for 6G MIMO",
                "abstract": "Hybrid beamforming with quantized phase shifters.",
                "doi": "10.1109/wc.2024.2",
                "link_type": "doi",
                "url": "https://doi.org/10.1109/wc.2024.2",
                "provider": "openalex",
            },
            {
                "title": "Near-Field Channel Estimation for Sub-THz XL-MIMO",
                "abstract": "Compressive sensing for wideband 6G MIMO.",
                "doi": "10.1109/jsac.2024.3",
                "link_type": "open_access_pdf",
                "url": "https://arxiv.org/pdf/2402.22222.pdf",
                "provider": "semantic_scholar",
            },
            {
                "title": "Reconfigurable Intelligent Surface Aided THz Communications",
                "abstract": "Beamforming optimization for 6G systems.",
                "doi": "10.1109/twc.2024.4",
                "link_type": "doi",
                "url": "https://doi.org/10.1109/twc.2024.4",
                "provider": "openalex",
            },
            {
                "title": "Energy-Efficient Precoding in Millimeter-Wave Massive MIMO",
                "abstract": "Power minimization in hybrid beamforming.",
                "doi": "10.1109/tvt.2024.5",
                "link_type": "article_page",
                "url": "https://example.org/paper/5",
                "provider": "semantic_scholar",
            },
            {
                "title": "Survey on LoRaWAN Spreading Factor Allocation",
                "abstract": "LPWAN IoT interference.",
                "doi": "10.1109/iot.2024.6",
                "link_type": "doi",
                "url": "https://doi.org/10.1109/iot.2024.6",
                "provider": "openalex",
            },
        ]

        with patch(
            "app.services.recommendation_service.embed_articles",
            return_value=([[1.0, 0.0]] + [[1.0, 0.0]] * 5 + [[-1.0, 0.0]], 7),
        ) as embed:
            ranked, embedded = rank_and_merge_candidates(
                source_title=source_title,
                source_abstract="Original abstract used for ranking.",
                candidates=candidates,
                source_doi="10.1109/JSAC.2025.001",
                max_results=5,
            )

        self.assertEqual(embedded, 7)
        texts = embed.call_args.args[0]
        self.assertEqual(texts[0], f"{source_title}\nOriginal abstract used for ranking.")
        self.assertIn("with hybrid beamforming.", texts[1])
        self.assertNotIn("Survey on LoRaWAN Spreading Factor Allocation", [item["title"] for item in ranked])
        self.assertEqual(len(ranked), 5)
        titles = [item["title"] for item in ranked]
        self.assertNotIn(source_title, titles)
        ttd = [item for item in ranked if "True-Time-Delay" in item["title"]]
        self.assertEqual(len(ttd), 1)
        self.assertEqual(ttd[0]["link_type"], "open_access_pdf")
        self.assertEqual(ttd[0]["url"], "https://arxiv.org/pdf/2401.11111.pdf")
        scores = [item["similarity_score"] for item in ranked]
        self.assertEqual(scores, sorted(scores, reverse=True))

    def test_partial_failure_resilience_when_one_provider_fails(self):
        oa_sample = [
            {
                "title": "Wideband Hybrid Precoding for Terahertz Massive MIMO",
                "abstract": "Terahertz beamforming efficiency.",
                "doi": "10.1109/test.100",
                "link_type": "open_access_pdf",
                "url": "https://arxiv.org/pdf/2405.00001.pdf",
                "provider": "openalex",
            }
        ]
        with patch(
            "app.services.recommendation_service.fetch_openalex_candidates",
            return_value=(oa_sample, "ok", None),
        ), patch(
            "app.services.recommendation_service.fetch_semantic_scholar_candidates",
            return_value=([], "rate_limited", "HTTP 429: rate limit"),
        ), patch(
            "app.services.recommendation_service.embed_articles",
            return_value=([[1.0, 0.0], [0.6, 0.8]], 2),
        ):
            body = asyncio.run(
                recommend_similar_articles(
                    RecommendationRequest(
                        title="Hybrid Beamforming for 6G Sub-THz Massive MIMO",
                        abstract="Channel estimation and precoding.",
                    )
                )
            )
        self.assertTrue(body["partial_failure"])
        self.assertEqual(body["sources_status"]["openalex"], "ok")
        self.assertEqual(body["sources_status"]["semantic_scholar"], "rate_limited")
        self.assertEqual(len(body["recommendations"]), 1)
        self.assertAlmostEqual(body["recommendations"][0]["similarity_score"], 0.6)
        self.assertEqual(body["embedded_texts"], 2)
        self.assertEqual(
            body["recommendations"][0]["url"],
            "https://arxiv.org/pdf/2405.00001.pdf",
        )

    def test_validation_rejects_empty_title_and_abstract(self):
        with self.assertRaises(HTTPException) as ctx:
            asyncio.run(
                recommend_similar_articles(
                    RecommendationRequest(title="   ", abstract="")
                )
            )
        self.assertEqual(ctx.exception.status_code, 400)


def run_live_smoke():
    title = "Adaptive Hybrid Beamforming for 6G Sub-THz Massive MIMO Systems"
    abstract = (
        "This paper investigates wideband hybrid precoding and true-time-delay "
        "beamforming to mitigate beam squint in 140 GHz sub-terahertz massive MIMO."
    )
    print("=== LIVE OPENALEX TEST ===")
    oa_items, oa_status, oa_err = fetch_openalex_candidates(title, limit=5)
    print("OpenAlex:", oa_status, "count:", len(oa_items), "err:", oa_err)
    for item in oa_items[:3]:
        print("  -", item["title"], "|", item["link_type"], "|", item["url"])

    print("=== LIVE SEMANTIC SCHOLAR TEST ===")
    s2_items, s2_status, s2_err = fetch_semantic_scholar_candidates(title, limit=5)
    print("Semantic Scholar:", s2_status, "count:", len(s2_items), "err:", s2_err)
    for item in s2_items[:3]:
        print("  -", item["title"], "|", item["link_type"], "|", item["url"])

    print("=== LIVE COMBINED ENDPOINT TEST ===")
    combined = asyncio.run(get_similar_articles(title=title, abstract=abstract, max_results=5))
    print(json.dumps(combined, indent=2))


if __name__ == "__main__":
    if "--live" in sys.argv:
        run_live_smoke()
    else:
        unittest.main()
