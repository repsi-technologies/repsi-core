"""Reads a payment proof screenshot (UPI/bank app) and checks it against what the member owes.

The screenshot goes only to the AI provider (REPSI's or the person's own connected key) and is never
used to approve anything: the result fills the form for the member and gives the gym owner flags to
look at. When AI is not set up the proof is accepted as before, with no flags.
"""
import base64
import json
import re
from datetime import date
from typing import Any, Optional

from sqlalchemy.orm import Session

from app.core.storage import detect_mime_type
from app.services import ai_age, ai_core
from app.services.finance_ops import money

PROOF_SYSTEM = (
    "You read a screenshot of a payment (Google Pay, PhonePe, Paytm, BHIM, another payment app, a bank app "
    "or a bank statement). Extract only what is printed on it. The UTR / UPI reference / transaction ID "
    "is usually 12 digits for UPI; a bank reference may have letters. Do not guess: use null for "
    "anything you can't read. If the image is not a payment receipt, set is_payment to false.\n"
    'Reply as {"is_payment": bool, "utr": str|null, "amount": number|null, "paid_on": "YYYY-MM-DD"|null, '
    '"status": "success"|"pending"|"failed"|null, "payee": str|null}'
)

_IMAGE_TYPES = ("image/png", "image/jpeg", "image/webp")


def clean_ref(value: Any) -> Optional[str]:
    text = re.sub(r"[^A-Za-z0-9]", "", str(value or ""))[:40]
    return text.upper() if len(text) >= 6 else None


def _validate(raw: dict) -> dict:
    amount = raw.get("amount")
    try:
        amount = round(float(str(amount).replace(",", "").replace("₹", "")), 2) if amount is not None else None
    except ValueError:
        amount = None
    if amount is not None and not (0 < amount <= 10_000_000):
        amount = None
    paid_on = raw.get("paid_on")
    try:
        paid_on = date.fromisoformat(str(paid_on)).isoformat() if paid_on else None
    except ValueError:
        paid_on = None
    status = raw.get("status") if raw.get("status") in ("success", "pending", "failed") else None
    return {
        "is_payment": bool(raw.get("is_payment", True)),
        "utr": clean_ref(raw.get("utr")),
        "amount": amount,
        "paid_on": paid_on,
        "status": status,
        "payee": ai_core.clean_text(raw.get("payee"), 80) or None,
    }


def read_proof(db: Session, ctx: ai_core.AiContext, file_bytes: bytes) -> dict:
    """What the screenshot says: utr, amount, paid_on, status, payee (each may be None).
    `read` is False when nothing could be read (not an image, AI off or unavailable)."""
    mime = detect_mime_type(file_bytes)
    empty = {"read": False, "is_payment": None, "utr": None, "amount": None, "paid_on": None, "status": None,
             "payee": None}
    if mime not in _IMAGE_TYPES:
        return {**empty, "notice": "Only photos and screenshots can be read automatically."}
    result = ai_core.run(
        db, ctx, "payment_proof_read",
        system=PROOF_SYSTEM,
        prompt="Read the payment details on this screenshot.",
        validate=_validate, fallback=lambda: {}, max_tokens=200, temperature=0.0,
        images=[(mime, base64.b64encode(file_bytes).decode())],
    )
    if result.age_block:
        return {**empty, "notice": f"{ai_age.PHOTO_REASONS[result.age_block]} Type the UTR and amount instead."}
    if not result.ai:
        return {**empty, "notice": result.notice}
    data = result.data
    return {**empty, **data, "read": bool(data.get("utr") or data.get("amount")), "notice": None}


def flags_for(read: dict, *, claimed_amount: float, owed: Optional[float], currency: str = "INR", typed_ref: Optional[str],
              ref_used_in: Optional[str]) -> list[dict]:
    """Things the reviewer should look at. Never blocks the proof: a misread must not stop a payment."""
    out: list[dict] = []

    def flag(code: str, message: str) -> None:
        out.append({"code": code, "message": message})

    if not read.get("read"):
        if read.get("is_payment") is False:
            flag("not_a_receipt", "The attachment doesn't look like a payment receipt.")
        return out
    if read.get("is_payment") is False:
        flag("not_a_receipt", "The attachment doesn't look like a payment receipt.")
    if read.get("status") in ("pending", "failed"):
        flag("payment_not_successful", f"The screenshot shows the payment as {read['status']}.")
    amount = read.get("amount")
    if amount is not None:
        if owed is not None and abs(amount - owed) > 0.5:
            flag("amount_differs_from_dues", f"Screenshot shows {money(amount, currency)} but the dues are {money(owed, currency)}.")
        elif abs(amount - claimed_amount) > 0.5:
            flag("amount_differs_from_entered", f"Screenshot shows {money(amount, currency)}; the member entered {money(claimed_amount, currency)}.")
    utr = read.get("utr")
    typed = clean_ref(typed_ref)
    if utr and typed and utr != typed:
        flag("utr_differs", f"Screenshot UTR {utr} doesn't match the entered {typed}.")
    if ref_used_in:
        flag("utr_already_used", f"UTR {utr} was already used for another {ref_used_in} in this gym.")
    return out


def to_json(read: dict, flags: list[dict]) -> str:
    keep = {k: read.get(k) for k in ("read", "utr", "amount", "paid_on", "status", "payee")}
    return json.dumps({"read": keep, "flags": flags})


def from_json(raw: Optional[str]) -> Optional[dict]:
    if not raw:
        return None
    try:
        value = json.loads(raw)
    except ValueError:
        return None
    return value if isinstance(value, dict) else None
