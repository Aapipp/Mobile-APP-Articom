import asyncio
import io
import json
import os
import unittest
from collections import OrderedDict, defaultdict, deque
from urllib.error import HTTPError
from unittest.mock import MagicMock, patch

import fitz
from fastapi import HTTPException, UploadFile

from app.main import analyze_pdf
from app.services import gemini_service as gemini
from app.services.pdf_extractor import find_pdf_abstract, restore_line_break_words


ABSTRACT = "We designed a 28 GHz hybrid precoding testbed and evaluated spectral efficiency."
PAPER = (
    f"Hybrid precoding at 28 GHz\nAbstract—{ABSTRACT}\n"
    "Index Terms—MIMO, hybrid precoding\nI. Introduction\n"
    "The system uses a 64-element array and eight RF chains."
)
OUTPUT = {
    "title": "Hybrid precoding at 28 GHz",
    "short_summary": "Pengujian precoding hibrida memakai array 64 elemen.",
    "topic": "Hybrid precoding",
    "problem_and_objective": "Menguji efisiensi spektral.",
    "method": "Hybrid precoding",
    "data_and_testing": "Pengujian pada 28 GHz.",
    "key_results": None,
    "conclusion_and_limitations": None,
    "category": "5G/6G & MIMO",
    "abstract_excerpt": "This ungrounded paraphrase must never become the abstract.",
    "authors": None,
    "doi": None,
}


def generation(output):
    return {
        "candidates": [{"finishReason": "STOP", "content": {"parts": [{"text": json.dumps(output)}]}}],
        "usageMetadata": {"promptTokenCount": 200, "candidatesTokenCount": 50,
                          "thoughtsTokenCount": 20, "totalTokenCount": 270},
    }


def pdf_bytes():
    with fitz.open() as doc:
        page = doc.new_page()
        page.insert_text((54, 54), PAPER.replace("—", ": "))
        return doc.tobytes()


class GeminiTests(unittest.TestCase):
    def setUp(self):
        for cache in (gemini._analysis_cache, gemini._embedding_cache):
            patcher = patch.object(cache, "data", OrderedDict())
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_pdf_resume_schema_usage_abstract_and_cache(self):
        data = pdf_bytes()
        with patch.object(gemini, "_post", return_value=generation(OUTPUT)) as post:
            first = asyncio.run(analyze_pdf(UploadFile(io.BytesIO(data), filename="paper.pdf")))
            second = asyncio.run(analyze_pdf(UploadFile(io.BytesIO(data), filename="renamed.pdf")))
        self.assertEqual(first["metadata"]["abstract"], ABSTRACT)
        self.assertEqual(first["metadata"]["filename"], "paper.pdf")
        self.assertEqual(second["metadata"]["filename"], "renamed.pdf")
        self.assertEqual(len(first["resume"].model_dump()), 8)
        self.assertEqual(first["classification"]["category"], "5G/6G & MIMO")
        self.assertEqual(first["usage"].total_tokens, 270)
        self.assertFalse(first["cached"])
        self.assertTrue(second["cached"])
        self.assertIsNone(second["usage"])
        self.assertEqual(post.call_count, 1)
        body = post.call_args.args[2]
        self.assertIn(ABSTRACT, body["contents"][0]["parts"][0]["text"])
        prompt = body["systemInstruction"]["parts"][0]["text"]
        self.assertIn("primary contribution", prompt)
        self.assertIn("background, baseline, or testbed", prompt)
        self.assertIn("Do not infer datasets", prompt)
        schema = body["generationConfig"]["responseSchema"]
        self.assertIn("category", schema["required"])
        self.assertIn("5G/6G & MIMO", schema["properties"]["category"]["enum"])

    def test_wrapped_abstract_uses_document_evidence_and_preserves_compounds(self):
        text = (
            "Abstract—We are miti-\ngating channel loss in a non-\ncritical scenario with a "
            "real-\ntime beamformer and better archi-\ntectures. "
            "The system uses soft\u00adhyphenated language, and re\u00ad\npeated tests.\n"
            "Index Terms—MIMO\nI. Introduction\n"
            "We discuss these architectures and a real-time implementation."
        )
        result = find_pdf_abstract(restore_line_break_words(text))
        self.assertIn("mitigating", result)
        self.assertIn("non-critical", result)
        self.assertIn("real-time", result)
        self.assertIn("architectures", result)
        self.assertIn("repeated tests", result)

    def test_invalid_topic_is_rejected_and_not_cached(self):
        with patch.object(gemini, "_post", return_value=generation({**OUTPUT, "category": "invented"})) as post:
            for _ in range(2):
                with self.assertRaises(gemini.AIError) as error:
                    gemini.analyze_text(PAPER)
                self.assertEqual(error.exception.status, 502)
        self.assertEqual(post.call_count, 2)

    def test_invalid_pdf_has_actionable_422(self):
        with self.assertRaises(HTTPException) as error:
            asyncio.run(analyze_pdf(UploadFile(io.BytesIO(b"not a pdf"), filename="test.pdf")))
        self.assertEqual(error.exception.status_code, 422)

    def test_embedding_normalizes_and_caches_in_input_order(self):
        with patch.object(gemini, "EMBEDDING_DIMENSIONS", 2), patch.object(
            gemini, "_post", return_value={"embeddings": [{"values": [3, 4]}, {"values": [0, 2]}]},
        ) as post:
            vectors, count = gemini.embed_articles(["title\nabstract", "candidate\nabstract"])
            cached, second_count = gemini.embed_articles(["candidate\nabstract", "title\nabstract"])
        self.assertEqual(vectors, [[0.6, 0.8], [0, 1]])
        self.assertEqual(cached, vectors[::-1])
        self.assertEqual((count, second_count), (2, 0))
        self.assertEqual(post.call_count, 1)

    def test_provider_503_is_retried_with_backoff(self):
        error = HTTPError("https://example.test", 503, "Unavailable", {}, io.BytesIO(b"{}"))
        response = MagicMock()
        response.__enter__.return_value.read.return_value = b'{"ok":true}'
        with patch.dict(os.environ, {"GEMINI_API_KEY": "fixture"}), patch.object(
            gemini, "_reserve_request",
        ) as reserve, patch.object(
            gemini._opener, "open", side_effect=[error, response],
        ) as request, patch.object(gemini.time, "sleep") as sleep:
            result = gemini._post(gemini.ANALYSIS_MODEL, "generateContent", {}, timeout=1)
        self.assertEqual(result, {"ok": True})
        self.assertEqual((reserve.call_count, request.call_count, sleep.call_count), (2, 2, 1))

    def test_exhausted_503_retries_preserve_status_and_count_each_attempt(self):
        errors = [
            HTTPError("https://example.test", 503, "Unavailable", {}, io.BytesIO(b"{}"))
            for _ in range(3)
        ]
        with patch.dict(os.environ, {"GEMINI_API_KEY": "fixture", "GEMINI_ANALYSIS_RPM": "3"}), patch.object(
            gemini, "_requests", defaultdict(deque),
        ) as counts, patch.object(
            gemini._opener, "open", side_effect=errors,
        ) as request, patch.object(gemini.time, "sleep") as sleep, patch.object(
            gemini.random, "uniform", side_effect=lambda low, high: high,
        ):
            with self.assertRaises(gemini.AIError) as caught:
                gemini._post(gemini.ANALYSIS_MODEL, "generateContent", {}, timeout=1)
        self.assertEqual((caught.exception.status, caught.exception.code), (503, "gemini_unavailable"))
        self.assertEqual(len(counts["generateContent"]), request.call_count)
        self.assertEqual(request.call_count, 3)
        self.assertEqual([call.args[0] for call in sleep.call_args_list], [0.8, 1.6])

    def test_retry_blocked_by_local_budget_preserves_upstream_503(self):
        error = HTTPError("https://example.test", 503, "Unavailable", {}, io.BytesIO(b"{}"))
        with patch.dict(os.environ, {"GEMINI_API_KEY": "fixture", "GEMINI_ANALYSIS_RPM": "1"}), patch.object(
            gemini, "_requests", defaultdict(deque),
        ), patch.object(
            gemini._opener, "open", side_effect=error,
        ) as request, patch.object(gemini.time, "sleep"):
            with self.assertRaises(gemini.AIError) as upstream:
                gemini._post(gemini.ANALYSIS_MODEL, "generateContent", {}, timeout=1)
            with self.assertRaises(gemini.AIError) as local:
                gemini._post(gemini.ANALYSIS_MODEL, "generateContent", {}, timeout=1)
        self.assertEqual((upstream.exception.status, upstream.exception.code), (503, "gemini_unavailable"))
        self.assertEqual((local.exception.status, local.exception.code), (429, "gemini_app_rate_limit"))
        self.assertEqual(request.call_count, 1)

    def test_429_preserves_retry_after_and_does_not_block_for_long_wait(self):
        error = HTTPError("https://example.test", 429, "Too Many Requests",
                          {"Retry-After": "60"}, io.BytesIO(b"{}"))
        with patch.dict(os.environ, {"GEMINI_API_KEY": "fixture"}), patch.object(
            gemini, "_reserve_request",
        ), patch.object(gemini._opener, "open", side_effect=error) as request:
            with self.assertRaises(gemini.AIError) as caught:
                gemini._post(gemini.ANALYSIS_MODEL, "generateContent", {}, timeout=1)
        self.assertEqual((caught.exception.status, caught.exception.retry_after), (429, 60))
        self.assertEqual(request.call_count, 1)
        self.assertEqual(caught.exception.code, "gemini_upstream_rate_limit")

    def test_rate_limit_is_enforced_per_operation(self):
        with patch.dict(os.environ, {"GEMINI_ANALYSIS_RPM": "1"}), patch.object(
            gemini, "_requests", defaultdict(deque),
        ):
            gemini._reserve_request("generateContent")
            gemini._reserve_request("batchEmbedContents")
            with self.assertRaises(gemini.AIError) as caught:
                gemini._reserve_request("generateContent")
        self.assertEqual(caught.exception.status, 429)


if __name__ == "__main__":
    unittest.main()
