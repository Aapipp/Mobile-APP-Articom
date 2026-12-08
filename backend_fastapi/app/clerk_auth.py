"""Verification of Clerk session tokens on protected API routes."""
import json
import logging
import os
import time
from threading import Lock
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, build_opener

from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

_bearer = HTTPBearer(auto_error=False)
_logger = logging.getLogger(__name__)
_lock = Lock()
_keysets = {}
_last_attempt = {}
_keyset_ttl = 300
_refresh_interval = 15


class _NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


_opener = build_opener(_NoRedirect())


def _origin(value: str, *, https_only: bool = False) -> bool:
    parts = urlsplit(value)
    return (
        "*" not in value
        and parts.scheme in ({"https"} if https_only else {"http", "https"})
        and bool(parts.hostname)
        and parts.username is None
        and value == f"{parts.scheme}://{parts.netloc}"
        and not any(char.isspace() for char in value)
    )


def configured_origins(name: str) -> list[str]:
    origins = [value.strip() for value in os.getenv(name, "").split(",") if value.strip()]
    if any(not _origin(value) for value in origins):
        raise ValueError(f"{name} hanya menerima origin HTTP(S) yang persis, tanpa wildcard.")
    return origins


def _signing_key(issuer: str, kid: str, jwt):
    with _lock:
        now = time.monotonic()
        fetched, keys = _keysets.get(issuer, (-_keyset_ttl, {}))
        fresh = now - fetched < _keyset_ttl
        if fresh and kid in keys:
            return keys[kid]
        if now - _last_attempt.get(issuer, -_refresh_interval) < _refresh_interval:
            if fresh:
                return None
            raise HTTPException(503, "Kunci verifikasi Clerk belum tersedia.", headers={
                "Retry-After": str(_refresh_interval),
            })
        _last_attempt[issuer] = now

    try:
        with _opener.open(f"{issuer}/.well-known/jwks.json", timeout=4) as response:
            raw = response.read(64 * 1024 + 1)
        if len(raw) > 64 * 1024:
            raise ValueError("JWKS too large")
        keys = {
            entry["kid"]: jwt.PyJWK.from_dict(entry, algorithm="RS256").key
            for entry in json.loads(raw)["keys"]
            if entry.get("kty") == "RSA"
            and entry.get("use", "sig") == "sig"
            and entry.get("alg", "RS256") == "RS256"
        }
        if not keys:
            raise ValueError("JWKS contains no supported signing key")
    except (OSError, ValueError, TypeError, KeyError, AttributeError, jwt.PyJWTError):
        raise HTTPException(503, "Kunci verifikasi Clerk tidak tersedia.") from None
    with _lock:
        _keysets[issuer] = (time.monotonic(), keys)
    return keys.get(kid)


def _unauthorized(reason: str) -> HTTPException:
    _logger.warning("%s", reason)
    return HTTPException(
        401, "Sesi Clerk tidak valid atau kedaluwarsa. Silakan masuk ulang.",
        headers={"WWW-Authenticate": "Bearer"},
    )


def require_clerk_session(
    request: Request,
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> dict:
    if credentials is None:
        raise _unauthorized("missing_bearer")
    if len(credentials.credentials) > 8192:
        raise _unauthorized("invalid_jwt")

    issuer = os.getenv("CLERK_ISSUER", "").strip()
    audience = os.getenv("CLERK_AUDIENCE", "").strip()
    try:
        authorized_parties = configured_origins("CLERK_AUTHORIZED_PARTIES")
        if not _origin(issuer, https_only=True):
            raise ValueError("missing or invalid issuer")
    except ValueError:
        raise HTTPException(503, "Konfigurasi verifikasi Clerk belum lengkap.") from None

    try:
        import jwt
        from cryptography.hazmat.primitives.asymmetric import rsa
    except ImportError:
        raise HTTPException(503, "Dependensi verifikasi Clerk belum terpasang.") from None

    token = credentials.credentials
    try:
        header = jwt.get_unverified_header(token)
        kid = header.get("kid")
        if header.get("alg") != "RS256" or not isinstance(kid, str) or not kid:
            raise _unauthorized("invalid_jwt")
        signing_key = _signing_key(issuer, kid, jwt)
        if not isinstance(signing_key, rsa.RSAPublicKey) or signing_key.key_size < 2048:
            raise _unauthorized("invalid_signing_key")
        claims = jwt.decode(
            token, signing_key, algorithms=["RS256"], issuer=issuer,
            audience=audience or None, leeway=5,
            options={"require": ["iss", "sub", "sid", "iat", "nbf", "exp"],
                     "verify_aud": bool(audience)},
        )
    except (jwt.PyJWTError, ValueError, TypeError, OverflowError):
        raise _unauthorized("invalid_jwt") from None

    if claims["iss"] != issuer or any(
        not isinstance(claims[name], str) or not claims[name].strip()
        for name in ("sub", "sid")
    ):
        raise _unauthorized("invalid_session_claims")
    if claims.get("sts") != "active":
        raise _unauthorized("inactive_session")
    if "azp" in claims:
        party = claims["azp"]
        if not isinstance(party, str) or party not in authorized_parties:
            raise _unauthorized("azp_mismatch")
    elif "origin" in request.headers:
        raise _unauthorized("missing_azp_with_origin")
    return claims
