"""
Reads the Fast2SMS account that sends the WhatsApp codes: the wallet, and how many messages arrived.
Sending lives in app/services/otp.py. Docs: https://docs.fast2sms.com/reference/wallet-balance and
/reference/whatsapp-logs-summary (at most 30 days a call; it gives no price per message).
"""
from __future__ import annotations

import logging
import time
from datetime import date, datetime, timedelta, timezone
from typing import Optional

import httpx
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.platform_usage import WalletReading

logger = logging.getLogger(__name__)

BASE_URL = "https://www.fast2sms.com/dev"
PROVIDER = "fast2sms"
_TIMEOUT = 8.0
_FRESH = timedelta(minutes=10)
_MAX_DAYS = 30
_cache: dict = {}  # key -> (until, value or Fast2SmsError)


class Fast2SmsError(Exception):
    """The message is shown to the super admin; it never holds the key."""


def configured() -> bool:
    return bool(settings.FAST2SMS_API_KEY.strip())


def reset_cache() -> None:
    _cache.clear()


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _call(method: str, path: str, params: Optional[dict] = None) -> dict:
    if not configured():
        raise Fast2SmsError("The Fast2SMS key isn't set on the server.")
    try:
        res = httpx.request(method, f"{BASE_URL}/{path}", params=params, timeout=_TIMEOUT,
                            headers={"authorization": settings.FAST2SMS_API_KEY.strip()})
        body = res.json()
    except httpx.HTTPError as exc:
        raise Fast2SmsError("Fast2SMS didn't answer. Try again in a few minutes.") from exc
    except ValueError as exc:
        raise Fast2SmsError("Fast2SMS sent an answer we couldn't read.") from exc
    if res.status_code in (401, 403):
        raise Fast2SmsError("Fast2SMS refused the key. Check FAST2SMS_API_KEY on the server.")
    # "return" or "success" comes as true or as "true", depending on the page.
    ok = str(body.get("return", body.get("success", ""))).lower() if isinstance(body, dict) else ""
    if res.status_code != 200 or ok != "true":
        logger.warning("Fast2SMS %s answered HTTP %s", path, res.status_code)
        raise Fast2SmsError(f"Fast2SMS couldn't give this number (HTTP {res.status_code}).")
    return body


# ─── Wallet ───────────────────────────────────────────────────────────────

def last_reading(db: Session) -> Optional[WalletReading]:
    return (db.query(WalletReading).filter(WalletReading.provider == PROVIDER)
            .order_by(WalletReading.created_at.desc()).first())


def read_wallet(db: Session) -> WalletReading:
    """Asks Fast2SMS for the balance and keeps it. Raises Fast2SmsError."""
    try:
        balance = float(str(_call("POST", "wallet").get("wallet")).replace(",", ""))
    except ValueError as exc:
        raise Fast2SmsError("Fast2SMS sent a balance we couldn't read.") from exc
    now, row = _now(), last_reading(db)
    if row is None or abs(row.balance_inr - balance) >= 0.0001:
        row = WalletReading(provider=PROVIDER, balance_inr=balance, checked_at=now, created_at=now)
        db.add(row)
    row.checked_at = now
    db.commit()
    return row


def wallet(db: Session, force: bool = False) -> dict:
    """The balance, asked for again when the last reading is old. A failure keeps the last reading and says why."""
    row, error = last_reading(db), None
    if configured() and (force or row is None or _now() - row.checked_at > _FRESH):
        until, failed = _cache.get("wallet", (0.0, None))
        if failed is not None and until > time.monotonic() and not force:
            error = str(failed)
        else:
            try:
                row = read_wallet(db)
                _cache.pop("wallet", None)
            except Fast2SmsError as exc:
                error = str(exc)
                _cache["wallet"] = (time.monotonic() + 120, exc)
    return {"balance_inr": row.balance_inr if row else None, "checked_at": row.checked_at if row else None, "error": error}


def wallet_spend(db: Session, start: datetime, end: datetime) -> Optional[float]:
    """What left the wallet between readings in [start, end). A top-up is not negative spending.
    None when there was no reading yet, so it is never mistaken for zero."""
    rows = (db.query(WalletReading.balance_inr).filter(WalletReading.provider == PROVIDER, WalletReading.created_at >= start,
                                                      WalletReading.created_at < end).order_by(WalletReading.created_at).all())
    before = (db.query(WalletReading.balance_inr).filter(WalletReading.provider == PROVIDER, WalletReading.created_at < start)
              .order_by(WalletReading.created_at.desc()).first())
    balances = ([before[0]] if before else []) + [b for (b,) in rows]
    if not balances:
        return None
    return round(sum(max(0.0, a - b) for a, b in zip(balances, balances[1:])), 2)


# ─── Delivery ─────────────────────────────────────────────────────────────

def _summary(start: date, end: date) -> dict:
    data = _call("GET", "whatsapp_summary", {"from": start.isoformat(), "to": end.isoformat()}).get("data")
    if isinstance(data, list):
        data = data[0] if data else {}
    if not isinstance(data, dict):
        raise Fast2SmsError("Fast2SMS sent an answer we couldn't read.")
    try:
        return {k: int(float(data.get(k) or 0)) for k in ("sent", "accepted", "delivered", "read", "failed", "rejected", "pending")}
    except (TypeError, ValueError) as exc:
        raise Fast2SmsError("Fast2SMS sent an answer we couldn't read.") from exc


def whatsapp_totals(start: date, end: date) -> dict:
    """Fast2SMS's own count for the days start..end, both included. Each message is in one group only.
    Kept for ten minutes, a failure for two. Raises Fast2SmsError."""
    key = (start, end)
    until, kept = _cache.get(key, (0.0, None))
    if kept is not None and until > time.monotonic():
        if isinstance(kept, Fast2SmsError):
            raise kept
        return kept
    try:
        total: dict[str, int] = {}
        at = start
        while at <= end:
            to = min(end, at + timedelta(days=_MAX_DAYS - 1))
            for k, v in _summary(at, to).items():
                total[k] = total.get(k, 0) + v
            at = to + timedelta(days=1)
    except Fast2SmsError as exc:
        _cache[key] = (time.monotonic() + 120, exc)
        raise
    if len(_cache) > 200:
        _cache.clear()
    value = {"total": sum(total.values()), "read": total["read"], "delivered": total["delivered"] + total["read"],
             "on_the_way": total["sent"] + total["accepted"] + total["pending"], "failed": total["failed"] + total["rejected"]}
    _cache[key] = (time.monotonic() + 600, value)
    return value
