import asyncio
import io
import json
import os
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit
from uuid import UUID

from fastapi import HTTPException, Request

from app import library
from app.clerk_auth import require_clerk_session
from app.main import app

ENTRY = UUID("15c592d6-7520-403f-8e95-e3978ba6e5bc")
SAMPLE = {
    "id": str(ENTRY),
    "metadata": {"title": "Paper", "authors": None, "filename": "paper.pdf",
                 "file_size_mb": 1, "abstract": "Abstract", "doi": None},
    "classification": {"model": "gemini", "category": "IoT & LPWAN", "sub_topic": "LoRa"},
    "resume": {"title": "Paper", "short_summary": "Summary", "topic": "LoRa",
               "problem_and_objective": "Objective", "method": None,
               "data_and_testing": None, "key_results": None,
               "conclusion_and_limitations": None},
}


async def request(method, path="", *, token=None, body=None):
    headers = []
    if token is not None:
        headers.append((b"authorization", f"Bearer {token}".encode()))
    if body is not None:
        headers.append((b"content-type", b"application/json"))
    messages = []

    async def receive():
        return {"type": "http.request", "body": json.dumps(body).encode() if body else b""}

    async def send(message):
        messages.append(message)

    await app({"type": "http", "asgi": {"version": "3.0"}, "scheme": "http",
               "root_path": "", "query_string": b"", "method": method,
               "path": "/api/v1/library" + path, "headers": headers}, receive, send)
    raw = b"".join(message.get("body", b"") for message in messages)
    return messages[0]["status"], json.loads(raw) if raw else None


class LibraryRoutesTests(unittest.TestCase):
    def test_routes_require_clerk_session(self):
        for method, path in (("GET", ""), ("GET", f"/{ENTRY}"), ("POST", ""),
                             ("PATCH", f"/{ENTRY}"), ("DELETE", f"/{ENTRY}")):
            with self.subTest(method=method, path=path):
                self.assertEqual(asyncio.run(request(method, path))[0], 401)

    def test_forwards_verified_token_and_filters_by_owner_for_every_operation(self):
        committed = {}

        def postgrest(outbound, timeout):
            query = parse_qs(urlsplit(outbound.full_url).query)
            headers = dict(outbound.header_items())
            self.assertEqual(headers["Apikey"], "sb_publishable_test")
            owner = headers["Authorization"].removeprefix("Bearer ")
            self.assertIn(owner, ("account_a", "account_b"))
            method = outbound.method
            if method == "POST":
                data = json.loads(outbound.data)
                self.assertEqual(data["clerk_user_id"], owner)
                key = (owner, data["id"])
                existing = committed.get(key)
                if existing is not None:
                    return io.BytesIO(b"[]")
                row = dict(data, analyzed_at="2026-12-09T00:00:00Z", is_bookmarked=False)
                committed[key] = row
                return io.BytesIO(json.dumps([row]).encode())
            self.assertEqual(query["clerk_user_id"], [f"eq.{owner}"])
            identifier = query.get("id", [""])[0].removeprefix("eq.")
            keys = [key for key in committed if key[0] == owner and
                    (not identifier or key[1] == identifier)]
            rows = []
            for key in keys:
                row = committed[key]
                if method == "PATCH":
                    row.update(json.loads(outbound.data))
                if method == "DELETE":
                    del committed[key]
                rows.append(row)
            return io.BytesIO(json.dumps(rows).encode())

        def test_session(incoming: Request):
            return {"sub": incoming.headers["authorization"].split()[1], "role": "authenticated"}

        with (
            patch.dict(app.dependency_overrides, {require_clerk_session: test_session}),
            patch.dict(os.environ, {"SUPABASE_URL": "https://test.supabase.co",
                                    "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_test"}),
            patch.object(library._opener, "open", side_effect=postgrest),
        ):
            def call(method, path="", owner="account_a", body=None):
                return asyncio.run(request(method, path, token=owner, body=body))

            status, result = call("POST", body=SAMPLE)
            self.assertEqual(status, 201)
            self.assertNotIn("clerk_user_id", result)
            self.assertEqual(call("POST", body=SAMPLE)[0], 201)
            self.assertEqual(call("POST", body={**SAMPLE, "clerk_user_id": "account_b"})[0], 422)
            self.assertEqual(call("GET", owner="account_b"), (200, []))
            self.assertEqual(call("GET", f"/{ENTRY}", owner="account_b")[0], 404)
            self.assertEqual(call("PATCH", f"/{ENTRY}", owner="account_b",
                                  body={"is_bookmarked": True})[0], 404)
            self.assertEqual(call("DELETE", f"/{ENTRY}", owner="account_b")[0], 404)
            self.assertTrue(call("PATCH", f"/{ENTRY}", body={"is_bookmarked": True})[1]["is_bookmarked"])
            self.assertTrue(call("GET")[1][0]["is_bookmarked"])
            self.assertEqual(call("DELETE", f"/{ENTRY}"), (204, None))
            self.assertEqual(call("GET"), (200, []))

    def test_upstream_denial_does_not_expose_response_body(self):
        error = HTTPError("https://test.supabase.co", 401, "", {}, io.BytesIO(b"private"))
        with (
            patch.dict(os.environ, {"SUPABASE_URL": "https://test.supabase.co",
                                    "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_test"}),
            patch.object(library._opener, "open", side_effect=error),
        ):
            with self.assertRaises(HTTPException) as seen:
                library.LibraryStorage("account_a", "token").rows("GET")
            self.assertEqual(seen.exception.status_code, 503)
            self.assertEqual(seen.exception.headers["X-Articomm-Error-Code"], "library_upstream_auth")
            self.assertNotIn("private", seen.exception.detail)

    def test_missing_clerk_role_never_reaches_storage(self):
        with (
            patch.dict(app.dependency_overrides, {require_clerk_session: lambda: {"sub": "account_a"}}),
            patch.object(library._opener, "open") as upstream,
        ):
            status, _ = asyncio.run(request("GET", token="account_a"))
            self.assertEqual(status, 503)
            upstream.assert_not_called()
