import asyncio
import importlib.util
import os
import time
import unittest
from types import SimpleNamespace
from unittest.mock import patch

from fastapi import HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials

from app import clerk_auth
from app import main as api

ISSUER = "https://auth.example.test"
WEB_APP = "https://app.example.test"


class AuthRouteTests(unittest.TestCase):
    def test_all_ai_routes_require_authentication(self):
        async def send_request(path):
            messages = []
            content_type = (b"multipart/form-data; boundary=test"
                            if path != "/api/v1/recommendations" else b"application/json")

            async def receive():
                self.fail("Authentication must run before reading a request body")

            async def send(message):
                messages.append(message)

            await api.app({
                "type": "http", "asgi": {"version": "3.0"}, "scheme": "http",
                "method": "POST", "path": path, "raw_path": path.encode(),
                "root_path": "", "query_string": b"",
                "headers": [(b"content-type", content_type)],
            }, receive, send)
            return messages[0]["status"]

        for path in ("/api/v1/resume", "/api/v1/analyze", "/api/v1/recommendations"):
            with self.subTest(path=path):
                self.assertEqual(asyncio.run(send_request(path)), 401)

    def test_oversized_streamed_pdf_returns_413_after_auth(self):
        async def send_request():
            messages = []
            body = (
                b'--test\r\nContent-Disposition: form-data; name="file"; filename="paper.pdf"'
                b'\r\n\r\n' + b"x" * 128 + b'\r\n--test--\r\n'
            )

            async def receive():
                return {"type": "http.request", "body": body}

            async def send(message):
                messages.append(message)

            await api.app({
                "type": "http", "asgi": {"version": "3.0"}, "scheme": "http",
                "method": "POST", "path": "/api/v1/resume", "root_path": "",
                "query_string": b"",
                "headers": [(b"content-type", b"multipart/form-data; boundary=test")],
            }, receive, send)
            return messages[0]["status"]

        with patch.object(api, "_MAX_REQUEST_BYTES", 128), patch.dict(
            api.app.dependency_overrides, {clerk_auth.require_clerk_session: lambda: {}},
        ):
            self.assertEqual(asyncio.run(send_request()), 413)

    def test_jwks_failure_obeys_refresh_cooldown(self):
        jwt = SimpleNamespace(PyJWTError=ValueError)
        with patch.object(clerk_auth, "_last_attempt", {}), patch.object(
            clerk_auth, "_keysets", {},
        ), patch.object(clerk_auth._opener, "open", side_effect=OSError) as fetch:
            for _ in range(2):
                with self.assertRaises(HTTPException) as seen:
                    clerk_auth._signing_key(ISSUER, "test-key", jwt)
                self.assertEqual(seen.exception.status_code, 503)
            self.assertEqual(fetch.call_count, 1)

    def test_cors_rejects_wildcards_and_non_origins(self):
        for value in ("*", "https://*.example.test", "https://app.example.test/path",
                      "https://other@app.example.test", "https://app.example.test?"):
            with self.subTest(value=value), patch.dict(os.environ, {"ORIGINS": value}):
                with self.assertRaises(ValueError):
                    clerk_auth.configured_origins("ORIGINS")
        with patch.dict(os.environ, {"ORIGINS": f" {WEB_APP},http://127.0.0.1:8794 "}):
            self.assertEqual(clerk_auth.configured_origins("ORIGINS"),
                             [WEB_APP, "http://127.0.0.1:8794"])


@unittest.skipUnless(importlib.util.find_spec("jwt") and importlib.util.find_spec("cryptography"),
                     "PyJWT[crypto] must be installed to test signed tokens")
class ClerkTokenTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import jwt
        from cryptography.hazmat.primitives.asymmetric import rsa

        cls.jwt = jwt
        cls.signer = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        cls.other_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def setUp(self):
        settings = patch.dict(os.environ, {
            "CLERK_ISSUER": ISSUER, "CLERK_AUTHORIZED_PARTIES": WEB_APP, "CLERK_AUDIENCE": "",
        })
        settings.start()
        self.addCleanup(settings.stop)
        public_key = patch.object(clerk_auth, "_signing_key", return_value=self.signer.public_key())
        public_key.start()
        self.addCleanup(public_key.stop)

    def verify(self, *, sign_with=None, omit=(), origin=None, **changes):
        now = int(time.time())
        claims = {"iss": ISSUER, "sub": "user_test", "sid": "sess_test",
                  "iat": now - 5, "nbf": now - 5, "exp": now + 60,
                  "azp": WEB_APP, "sts": "active", **changes}
        for key in omit:
            claims.pop(key)
        token = self.jwt.encode(claims, sign_with or self.signer, algorithm="RS256",
                                headers={"kid": "test-key"})
        headers = [] if origin is None else [(b"origin", origin.encode("ascii"))]
        request = Request({"type": "http", "headers": headers})
        return clerk_auth.require_clerk_session(request, HTTPAuthorizationCredentials(
            scheme="Bearer", credentials=token,
        ))

    def test_accepts_verified_web_and_configured_native_audience(self):
        self.assertEqual(self.verify(origin=WEB_APP)["sub"], "user_test")
        with patch.dict(os.environ, {"CLERK_AUDIENCE": "articomm-api"}):
            self.assertEqual(self.verify(omit=("azp",), aud="articomm-api")["sid"], "sess_test")

    def test_accepts_native_without_azp_audience_or_origin(self):
        self.assertEqual(self.verify(omit=("azp",))["sid"], "sess_test")

    def test_rejects_missing_azp_when_origin_header_present(self):
        for origin in (WEB_APP, "", "null"):
            with self.subTest(origin=origin), self.assertLogs(clerk_auth.__name__, "WARNING") as logs:
                with self.assertRaises(HTTPException) as seen:
                    self.verify(omit=("azp",), origin=origin)
                self.assertEqual(seen.exception.status_code, 401)
                self.assertEqual([record.getMessage() for record in logs.records],
                                 ["missing_azp_with_origin"])
        with patch.dict(os.environ, {"CLERK_AUDIENCE": "articomm-api"}):
            with self.assertRaises(HTTPException) as seen:
                self.verify(omit=("azp",), origin=WEB_APP, aud="articomm-api")
            self.assertEqual(seen.exception.status_code, 401)

    def test_rejects_invalid_azp_including_when_allowlist_is_empty(self):
        for allowlist, party in ((WEB_APP, "https://other.example.test"),
                                 (WEB_APP, None), ("", WEB_APP)):
            with self.subTest(allowlist=allowlist, party=party), patch.dict(
                os.environ, {"CLERK_AUTHORIZED_PARTIES": allowlist},
            ), self.assertRaises(HTTPException) as seen:
                self.verify(azp=party)
            self.assertEqual(seen.exception.status_code, 401)

    def test_accepts_time_claims_within_clock_skew(self):
        now = int(time.time())
        self.assertEqual(self.verify(exp=now - 2)["sub"], "user_test")
        self.assertEqual(self.verify(iat=now + 2, nbf=now + 2)["sub"], "user_test")

    def test_rejects_bad_signature_issuer_time_and_session_state(self):
        now = int(time.time())
        for changes in ({"sign_with": self.other_key}, {"iss": ISSUER + ".invalid"},
                        {"exp": now - 60}, {"nbf": now + 60}, {"iat": now + 60},
                        {"sts": "pending"}):
            with self.subTest(test=list(changes)), self.assertRaises(HTTPException) as seen:
                self.verify(omit=("azp",), **changes)
            self.assertEqual(seen.exception.status_code, 401)

    def test_rejects_missing_required_session_claims(self):
        for claim in ("iss", "sub", "sid", "iat", "nbf", "exp", "sts"):
            with self.subTest(claim=claim), self.assertRaises(HTTPException) as seen:
                self.verify(omit=("azp", claim))
            self.assertEqual(seen.exception.status_code, 401)

    def test_rejects_missing_or_wrong_audience_when_configured(self):
        with patch.dict(os.environ, {"CLERK_AUDIENCE": "articomm-api"}):
            for changes in ({}, {"aud": "different"}):
                with self.subTest(changes=changes), self.assertRaises(HTTPException) as seen:
                    self.verify(omit=("azp",), **changes)
                self.assertEqual(seen.exception.status_code, 401)
