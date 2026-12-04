"""
"Connect your own AI": a person's own Gemini or OpenAI-compatible key, used for their AI requests
instead of REPSI's shared Gemini quota.

- Keys are encrypted with a key derived from SECRET_KEY and never leave the server again; the API
  shows only the last four characters.
- OpenAI-compatible endpoints must be public https URLs: private, loopback and link-local
  addresses are refused so a user cannot point the server at internal services.
- Requests through a personal key skip REPSI's quotas and shared cache (the person pays their
  provider, and their answers are not shared with anyone else).
"""
from __future__ import annotations

import base64
import hashlib
import ipaddress
import json
import socket
from datetime import datetime, timezone
from typing import Any, Optional
from urllib.parse import urlparse

import httpx
from cryptography.fernet import Fernet, InvalidToken
from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.ai import UserAiConnection

PROVIDERS = ("gemini", "openai_compatible")
DEFAULT_GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta"
TIMEOUT_SECONDS = 30.0


def _fernet() -> Fernet:
    digest = hashlib.sha256(f"repsi-ai-connection::{settings.SECRET_KEY}".encode()).digest()
    return Fernet(base64.urlsafe_b64encode(digest))


def encrypt_key(raw: str) -> str:
    return _fernet().encrypt(raw.encode()).decode()


def decrypt_key(token: str) -> str:
    try:
        return _fernet().decrypt(token.encode()).decode()
    except InvalidToken as exc:  # SECRET_KEY rotated: the user has to paste the key again
        raise HTTPException(status_code=409, detail="Your saved AI key can't be read any more. Please connect it again.") from exc


def _is_public_host(host: str) -> bool:
    try:
        infos = socket.getaddrinfo(host, 443, proto=socket.IPPROTO_TCP)
    except socket.gaierror:
        return False
    for info in infos:
        ip = ipaddress.ip_address(info[4][0])
        if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved or ip.is_multicast or ip.is_unspecified:
            return False
    return True


def validate_base_url(url: str) -> str:
    url = url.strip().rstrip("/")
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.hostname:
        raise HTTPException(status_code=400, detail="The endpoint must be an https:// URL, e.g. https://api.openai.com/v1")
    if parsed.username or parsed.password:
        raise HTTPException(status_code=400, detail="Put the key in the API key field, not in the URL.")
    if not _is_public_host(parsed.hostname):
        raise HTTPException(status_code=400, detail="That endpoint isn't reachable on the public internet.")
    return url


def get_connection(db: Session, user_id: Optional[str]) -> Optional[UserAiConnection]:
    if not user_id:
        return None
    return db.query(UserAiConnection).filter(UserAiConnection.user_id == user_id).first()


def active_connection(db: Session, user_id: Optional[str]) -> Optional[UserAiConnection]:
    row = get_connection(db, user_id)
    return row if row is not None and row.is_enabled else None


def describe(row: Optional[UserAiConnection]) -> dict[str, Any]:
    if row is None:
        return {"connected": False}
    return {
        "connected": True,
        "provider": row.provider,
        "base_url": row.base_url,
        "model": row.model,
        "key_hint": row.key_hint,
        "is_enabled": row.is_enabled,
        "last_tested_at": row.last_tested_at.isoformat() if row.last_tested_at else None,
        "last_test_ok": row.last_test_ok,
    }


def save_connection(
    db: Session,
    user_id: str,
    *,
    provider: str,
    model: str,
    api_key: Optional[str],
    base_url: Optional[str],
    is_enabled: bool = True,
) -> UserAiConnection:
    if provider not in PROVIDERS:
        raise HTTPException(status_code=400, detail="Choose Gemini or an OpenAI-compatible endpoint.")
    row = get_connection(db, user_id)
    if row is None and not api_key:
        raise HTTPException(status_code=400, detail="Paste your API key.")
    clean_url = validate_base_url(base_url) if provider == "openai_compatible" else None
    if provider == "openai_compatible" and not clean_url:
        raise HTTPException(status_code=400, detail="Enter the endpoint URL.")
    if row is None:
        row = UserAiConnection(user_id=user_id)
        db.add(row)
    row.provider, row.model, row.base_url, row.is_enabled = provider, model.strip(), clean_url, is_enabled
    if api_key:
        key = api_key.strip()
        row.api_key_encrypted = encrypt_key(key)
        row.key_hint = key[-4:]
        row.last_tested_at, row.last_test_ok = None, None
    db.commit()
    db.refresh(row)
    return row


def delete_connection(db: Session, user_id: str) -> None:
    db.query(UserAiConnection).filter(UserAiConnection.user_id == user_id).delete(synchronize_session=False)
    db.commit()


# ─── Calls ─────────────────────────────────────────────────────────────


class ProviderError(Exception):
    def __init__(self, status: str, message: str):
        super().__init__(message)
        self.status = status  # retryable | error | blocked | invalid_output


def _parse_json_text(text: str) -> dict:
    text = (text or "").strip()
    if text.startswith("```"):
        text = text.strip("`").removeprefix("json").strip()
    try:
        parsed = json.loads(text)
    except ValueError as exc:
        raise ProviderError("invalid_output", "Model did not return JSON") from exc
    if not isinstance(parsed, dict):
        raise ProviderError("invalid_output", "Model JSON was not an object")
    return parsed


def _gemini(row: UserAiConnection, key: str, system: str, prompt: str, max_tokens: int, temperature: float,
            images: Optional[list[tuple[str, str]]]) -> tuple[dict, dict]:
    parts: list[dict] = [{"text": prompt}]
    for mime, data in images or []:
        parts.append({"inline_data": {"mime_type": mime, "data": data}})
    body = {
        "systemInstruction": {"parts": [{"text": system}]},
        "contents": [{"role": "user", "parts": parts}],
        "generationConfig": {"temperature": temperature, "maxOutputTokens": max_tokens,
                             "responseMimeType": "application/json", "candidateCount": 1},
    }
    try:
        resp = httpx.post(f"{DEFAULT_GEMINI_URL}/models/{row.model}:generateContent",
                          headers={"x-goog-api-key": key, "Content-Type": "application/json"},
                          json=body, timeout=TIMEOUT_SECONDS)
    except httpx.HTTPError as exc:
        raise ProviderError("error", f"Request failed: {type(exc).__name__}") from exc
    if resp.status_code >= 400:
        raise ProviderError("error", f"Gemini HTTP {resp.status_code}")
    data = resp.json()
    cands = data.get("candidates") or []
    if not cands:
        raise ProviderError("blocked" if (data.get("promptFeedback") or {}).get("blockReason") else "error", "No answer")
    text = "".join(p.get("text", "") for p in (cands[0].get("content") or {}).get("parts", []) if not p.get("thought"))
    meta = data.get("usageMetadata") or {}
    return _parse_json_text(text), {"input": meta.get("promptTokenCount", 0), "output": meta.get("candidatesTokenCount", 0)}


def _openai(row: UserAiConnection, key: str, system: str, prompt: str, max_tokens: int, temperature: float,
            images: Optional[list[tuple[str, str]]]) -> tuple[dict, dict]:
    url = validate_base_url(row.base_url or "")  # re-checked on every call (DNS can change)
    return openai_chat(url, key, row.model, system, prompt, max_tokens, temperature, images)


def openai_chat(url: str, key: str, model: str, system: str, prompt: str, max_tokens: int, temperature: float,
                images: Optional[list[tuple[str, str]]] = None, extra_headers: Optional[dict] = None,
                ) -> tuple[dict, dict]:
    """One /chat/completions call that must return a JSON object. `url` must already be trusted."""
    user_content: Any = prompt
    if images:
        user_content = [{"type": "text", "text": prompt}] + [
            {"type": "image_url", "image_url": {"url": f"data:{mime};base64,{data}"}} for mime, data in images
        ]
    body = {
        "model": model,
        "messages": [{"role": "system", "content": system}, {"role": "user", "content": user_content}],
        "max_tokens": max_tokens,
        "temperature": temperature,
        "response_format": {"type": "json_object"},
    }
    try:
        resp = httpx.post(f"{url.rstrip('/')}/chat/completions",
                          headers={"Authorization": f"Bearer {key}", **(extra_headers or {})},
                          json=body, timeout=TIMEOUT_SECONDS, follow_redirects=False)
    except httpx.HTTPError as exc:
        raise ProviderError("error", f"Request failed: {type(exc).__name__}") from exc
    if resp.status_code >= 400:
        raise ProviderError("retryable" if resp.status_code in (402, 404, 408, 429, 500, 502, 503, 504) else "error",
                            f"Endpoint HTTP {resp.status_code}")
    try:
        data = resp.json()
        text = data["choices"][0]["message"]["content"]
    except (ValueError, KeyError, IndexError, TypeError) as exc:
        raise ProviderError("invalid_output", "Unexpected response shape") from exc
    usage = data.get("usage") or {}
    return _parse_json_text(text), {"input": usage.get("prompt_tokens", 0), "output": usage.get("completion_tokens", 0)}


def call(row: UserAiConnection, system: str, prompt: str, *, max_tokens: int = 400, temperature: float = 0.3,
         images: Optional[list[tuple[str, str]]] = None) -> tuple[dict, dict]:
    key = decrypt_key(row.api_key_encrypted)
    fn = _gemini if row.provider == "gemini" else _openai
    return fn(row, key, system, prompt, max_tokens, temperature, images)


def test_connection(db: Session, row: UserAiConnection) -> dict[str, Any]:
    ok, message = True, "Connected. Your AI answers will use this key."
    try:
        data, _ = call(row, "Reply with a JSON object.", 'Return exactly {"ok": true}.', max_tokens=40, temperature=0)
        if data.get("ok") is not True:
            ok, message = False, "The endpoint answered, but not with the expected JSON. Check the model name."
    except ProviderError as exc:
        ok, message = False, f"Couldn't use this key: {exc}"
    row.last_tested_at = datetime.now(timezone.utc).replace(tzinfo=None)
    row.last_test_ok = ok
    db.commit()
    return {"ok": ok, "message": message, **describe(row)}
