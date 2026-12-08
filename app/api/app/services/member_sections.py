"""Member sections: the built-in categories plus the ones a gym owner creates.

`members.member_category` holds the section key. Built-ins can't be renamed or archived;
custom sections are archived (hidden from pickers) instead of deleted. Any section can carry a monthly
fee (`fee_amount`); for a built-in it lives on a row with the built-in's key that is never listed itself.
"""
import re
from typing import Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.member_section import MemberSection

BUILTIN_SECTIONS = (
    ("general", "General", False),
    ("hosteller", "Hosteller", True),
    ("day_scholar", "Day scholar", False),
    ("staff", "Staff", False),
)
BUILTIN_KEYS = {k for k, _, _ in BUILTIN_SECTIONS}
KEY_PATTERN = r"^[a-z0-9_]{2,30}$"


def _custom(db: Session, workspace_id: str, include_archived: bool = False):
    q = db.query(MemberSection).filter(MemberSection.workspace_id == workspace_id,
                                       MemberSection.key.notin_(BUILTIN_KEYS))
    if not include_archived:
        q = q.filter(MemberSection.is_active == True)  # noqa: E712
    return q.order_by(MemberSection.sort_order, MemberSection.created_at).all()


def _builtin_fees(db: Session, workspace_id: str) -> dict[str, Optional[float]]:
    rows = db.query(MemberSection).filter(MemberSection.workspace_id == workspace_id,
                                          MemberSection.key.in_(BUILTIN_KEYS)).all()
    return {r.key: r.fee_amount for r in rows}


def section_dict(s: MemberSection) -> dict:
    return {"key": s.key, "label": s.label, "fee_exempt": bool(s.fee_exempt), "builtin": False,
            "is_active": bool(s.is_active), "fee_amount": s.fee_amount}


def list_sections(db: Session, workspace_id: str, include_archived: bool = False) -> list[dict]:
    fees = _builtin_fees(db, workspace_id)
    out = [
        {"key": k, "label": label, "fee_exempt": exempt, "builtin": True, "is_active": True, "fee_amount": fees.get(k)}
        for k, label, exempt in BUILTIN_SECTIONS
    ]
    out += [section_dict(s) for s in _custom(db, workspace_id, include_archived)]
    return out


def set_builtin_fee(db: Session, workspace_id: str, key: str, fee_amount: Optional[float]) -> dict:
    """Sets (or clears, with None) the monthly fee of a built-in section."""
    label, exempt = next((lbl, ex) for k, lbl, ex in BUILTIN_SECTIONS if k == key)
    row = db.query(MemberSection).filter(MemberSection.workspace_id == workspace_id, MemberSection.key == key).first()
    if row is None:
        row = MemberSection(workspace_id=workspace_id, key=key, label=label, fee_exempt=exempt, sort_order=-1)
        db.add(row)
    row.fee_amount = fee_amount
    db.flush()
    return {"key": key, "label": label, "fee_exempt": exempt, "builtin": True, "is_active": True, "fee_amount": fee_amount}


def section_fee(db: Session, workspace_id: str, key: Optional[str]) -> Optional[float]:
    """The monthly fee set for this section, or None when the plan price applies."""
    if not key:
        return None
    row = db.query(MemberSection.fee_amount).filter(
        MemberSection.workspace_id == workspace_id, MemberSection.key == key).first()
    return float(row[0]) if row and row[0] is not None else None


def _slug(label: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", label.strip().lower()).strip("_")[:30]


def create_section(db: Session, workspace_id: str, label: str, fee_exempt: bool,
                   fee_amount: Optional[float] = None) -> MemberSection:
    label = " ".join(label.split())
    if len(label) < 2:
        raise HTTPException(status_code=422, detail="Give the section a name of at least 2 letters.")
    base = _slug(label)
    if len(base) < 2:
        raise HTTPException(status_code=422, detail="Use letters or numbers in the section name.")
    taken = {s.key for s in _custom(db, workspace_id, include_archived=True)} | BUILTIN_KEYS
    labels = {s["label"].lower() for s in list_sections(db, workspace_id)}
    if label.lower() in labels:
        raise HTTPException(status_code=409, detail=f'A section called "{label}" already exists.')
    key, n = base, 2
    while key in taken:
        suffix = f"_{n}"
        key, n = base[: 30 - len(suffix)] + suffix, n + 1
    count = len(_custom(db, workspace_id, include_archived=True))
    section = MemberSection(workspace_id=workspace_id, key=key, label=label, fee_exempt=fee_exempt, sort_order=count,
                            fee_amount=None if fee_exempt else fee_amount)
    db.add(section)
    db.commit()
    db.refresh(section)
    return section


def get_custom(db: Session, workspace_id: str, key: str) -> MemberSection:
    if key in BUILTIN_KEYS:
        raise HTTPException(status_code=422, detail="Built-in sections can't be changed.")
    section = db.query(MemberSection).filter(MemberSection.workspace_id == workspace_id, MemberSection.key == key).first()
    if section is None:
        raise HTTPException(status_code=404, detail="Section not found.")
    return section


def validate_section(db: Session, workspace_id: str, key: Optional[str]) -> Optional[str]:
    """The key if it names a built-in or an active section of this gym; 422 otherwise."""
    if key is None:
        return None
    if key in BUILTIN_KEYS:
        return key
    exists = db.query(MemberSection.id).filter(
        MemberSection.workspace_id == workspace_id, MemberSection.key == key, MemberSection.is_active == True  # noqa: E712
    ).first()
    if not exists:
        raise HTTPException(status_code=422, detail=f"Unknown section: {key}")
    return key


def fee_exempt_default(db: Session, workspace_id: str, key: Optional[str]) -> bool:
    for k, _, exempt in BUILTIN_SECTIONS:
        if k == key:
            return exempt
    section = db.query(MemberSection).filter(MemberSection.workspace_id == workspace_id, MemberSection.key == key).first()
    return bool(section and section.fee_exempt)


def resolve_label(db: Session, workspace_id: str, raw: str) -> Optional[str]:
    """Section key for a CSV value given as a key or a label (case-insensitive); None if unknown."""
    value = (raw or "").strip().lower()
    for s in list_sections(db, workspace_id):
        if value in (s["key"], s["label"].lower()):
            return s["key"]
    return None
