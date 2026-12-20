"""Leads from Instagram and Facebook lead ads into a gym's CRM.

Live: the owner connects their Page (OAuth), Meta calls our webhook with a lead id, a job fetches the answers.
By hand: the owner uploads the leads file downloaded from Meta Ads Manager.
Docs: developers.facebook.com/docs/marketing-api/guides/lead-ads/retrieving. Never log tokens or lead answers.
"""
import base64
import csv
import hashlib
import hmac
import io
import json
import logging
import re
import secrets
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Optional
from urllib.parse import urlencode

import httpx
from cryptography.fernet import Fernet, InvalidToken
from sqlalchemy import func, or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.crm import Lead, LeadActivity, LeadStatus
from app.models.meta_leads import MetaConnectSession, MetaLeadPage, MetaLeadRecord

logger = logging.getLogger(__name__)

SCOPES = ("pages_show_list", "pages_read_engagement", "pages_manage_metadata", "pages_manage_ads", "leads_retrieval",
          "ads_management")
SESSION_MINUTES = 15
MAX_ATTEMPTS = 8
SYNC_DAYS = 90
MAX_IMPORT_ROWS = 2000
_FIELDS = "id,created_time,form_id,field_data"
_EXTRA_FIELDS = _FIELDS + ",ad_name,campaign_name,platform"
_EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


class MetaError(RuntimeError):
    """Safe to log: holds Meta's error code, never a token."""

    def __init__(self, message: str, code: int = 0):
        super().__init__(message)
        self.code = code

    @property
    def needs_reconnect(self) -> bool:
        return self.code in (10, 190, 200)


def is_configured() -> bool:
    return bool(settings.META_APP_ID and settings.META_APP_SECRET and settings.META_WEBHOOK_VERIFY_TOKEN)


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _utc(value: datetime) -> datetime:
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def _hash(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def _fernet() -> Fernet:
    return Fernet(base64.urlsafe_b64encode(hashlib.sha256(f"repsi-meta-leads::{settings.SECRET_KEY}".encode()).digest()))


def _encrypt(raw: str) -> str:
    return _fernet().encrypt(raw.encode()).decode()


def _decrypt(value: str) -> str:
    try:
        return _fernet().decrypt(value.encode()).decode()
    except InvalidToken as exc:  # SECRET_KEY changed
        raise MetaError("Saved connection can't be read", 190) from exc


# --- Graph API --------------------------------------------------------------------------------------

_client_for_tests: Optional[httpx.Client] = None


def set_client_for_tests(client: Optional[httpx.Client]) -> None:
    global _client_for_tests
    _client_for_tests = client


def _graph(method: str, path: str, token: Optional[str] = None, **params) -> dict:
    if token:
        params["access_token"] = token
        params["appsecret_proof"] = hmac.new(settings.META_APP_SECRET.encode(), token.encode(), hashlib.sha256).hexdigest()
    url = f"https://graph.facebook.com/{settings.META_GRAPH_VERSION}/{path}"
    kw = {"data": params} if method == "POST" else {"params": params}
    try:
        if _client_for_tests is not None:
            resp = _client_for_tests.request(method, url, **kw)
        else:
            with httpx.Client(timeout=15.0) as client:
                resp = client.request(method, url, **kw)
        data = resp.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise MetaError(f"Meta unreachable: {type(exc).__name__}") from None
    if resp.status_code >= 400 or not isinstance(data, dict) or "error" in data:
        err = data.get("error") if isinstance(data, dict) else None
        code = int(err.get("code") or 0) if isinstance(err, dict) else 0
        raise MetaError(f"Meta request failed: HTTP {resp.status_code}, code {code}", code)
    return data


# --- connect ----------------------------------------------------------------------------------------

def start_connect(db: Session, workspace_id: str, user_id: str) -> str:
    """Meta's sign-in address for this gym."""
    db.query(MetaConnectSession).filter(MetaConnectSession.expires_at < _now()).delete(synchronize_session=False)
    state = secrets.token_urlsafe(32)
    db.add(MetaConnectSession(workspace_id=workspace_id, user_id=user_id, state_hash=_hash(state),
                              expires_at=_now() + timedelta(minutes=SESSION_MINUTES)))
    db.commit()
    return f"https://www.facebook.com/{settings.META_GRAPH_VERSION}/dialog/oauth?" + urlencode({
        "client_id": settings.META_APP_ID, "redirect_uri": settings.META_REDIRECT_URL, "state": state,
        "response_type": "code", "scope": ",".join(SCOPES)})


def _live_session(db: Session, column, secret: str) -> Optional[MetaConnectSession]:
    row = db.query(MetaConnectSession).filter(column == _hash(secret)).first() if secret else None
    return row if row is not None and _utc(row.expires_at) > _now() else None


def finish_sign_in(db: Session, state: str, code: str) -> Optional[tuple[MetaConnectSession, str, list[dict]]]:
    """Swap Meta's code for the list of Pages. Nothing is connected until the owner confirms on the next screen."""
    row = _live_session(db, MetaConnectSession.state_hash, state)
    if row is None:
        return None
    row.state_hash = None  # one use
    db.commit()
    app = {"client_id": settings.META_APP_ID, "client_secret": settings.META_APP_SECRET}
    short = _graph("GET", "oauth/access_token", redirect_uri=settings.META_REDIRECT_URL, code=code, **app)["access_token"]
    # Page tokens made from a long-lived user token keep working after the owner closes the browser.
    user_token = _graph("GET", "oauth/access_token", grant_type="fb_exchange_token", fb_exchange_token=short, **app)["access_token"]
    rows = _graph("GET", "me/accounts", user_token, fields="id,name,access_token,instagram_business_account{username}", limit=100)
    pages = [{"id": str(p["id"]), "name": str(p.get("name") or "Page")[:255], "token": p["access_token"],
              "instagram": ((p.get("instagram_business_account") or {}).get("username") or None)}
             for p in rows.get("data", []) if p.get("access_token")]
    confirm = secrets.token_urlsafe(32)
    row.confirm_hash, row.pages_encrypted = _hash(confirm), _encrypt(json.dumps(pages))
    db.commit()
    return row, confirm, pages


def confirm_pages(db: Session, confirm: str, page_ids: list[str]) -> Optional[tuple[list[MetaLeadPage], list[str]]]:
    """Connect the chosen Pages. Returns (connected, names that failed), or None for a used or expired link."""
    row = _live_session(db, MetaConnectSession.confirm_hash, confirm)
    if row is None:
        return None
    pages = [p for p in json.loads(_decrypt(row.pages_encrypted)) if p["id"] in set(page_ids)]
    workspace_id, user_id = row.workspace_id, row.user_id
    db.delete(row)
    db.commit()
    connected, failed = [], []
    for p in pages:
        try:
            _graph("POST", f"{p['id']}/subscribed_apps", p["token"], subscribed_fields="leadgen")
        except MetaError as exc:
            logger.warning("Meta page subscribe failed: %s", exc)
            failed.append(p["name"])
            continue
        page = db.query(MetaLeadPage).filter_by(workspace_id=workspace_id, page_id=p["id"]).first()
        if page is None:
            page = MetaLeadPage(workspace_id=workspace_id, page_id=p["id"])
            db.add(page)
        page.page_name, page.instagram_username = p["name"], p["instagram"]
        page.access_token_encrypted, page.status, page.connected_by_id = _encrypt(p["token"]), "active", user_id
        db.commit()
        connected.append(page)
    return connected, failed


def disconnect(db: Session, page: MetaLeadPage) -> None:
    shared = db.query(MetaLeadPage).filter(MetaLeadPage.page_id == page.page_id, MetaLeadPage.id != page.id).count()
    if not shared:
        try:
            _graph("DELETE", f"{page.page_id}/subscribed_apps", _decrypt(page.access_token_encrypted))
        except MetaError as exc:  # already removed on Meta's side
            logger.info("Meta unsubscribe: %s", exc)
    db.delete(page)
    db.commit()


# --- receive ----------------------------------------------------------------------------------------

def valid_signature(raw: bytes, header: Optional[str]) -> bool:
    if not header or not settings.META_APP_SECRET:
        return False
    digest = hmac.new(settings.META_APP_SECRET.encode(), raw, hashlib.sha256).hexdigest()
    return hmac.compare_digest(f"sha256={digest}".encode(), header.strip().encode())


def _queue(db: Session, workspace_id: str, external_id: str, page_id: Optional[str]) -> Optional[MetaLeadRecord]:
    """A new record, or None when this gym already has the lead."""
    if db.query(MetaLeadRecord.id).filter_by(workspace_id=workspace_id, external_id=external_id).first():
        return None
    record = MetaLeadRecord(workspace_id=workspace_id, external_id=external_id, page_id=page_id)
    try:
        with db.begin_nested():
            db.add(record)
    except IntegrityError:  # the same lead arrived twice at once
        return None
    return record


def receive_webhook(db: Session, payload: dict) -> int:
    queued = 0
    for entry in payload.get("entry") or []:
        for change in entry.get("changes") or []:
            value = change.get("value") or {}
            lead_id, page_id = str(value.get("leadgen_id") or ""), str(value.get("page_id") or entry.get("id") or "")
            if change.get("field") != "leadgen" or not lead_id.isdigit() or not page_id:
                continue
            for page in db.query(MetaLeadPage).filter_by(page_id=page_id).all():
                queued += _queue(db, page.workspace_id, lead_id, page_id) is not None
    db.commit()
    return queued


@dataclass
class AdLead:
    answers: list[tuple[str, str]] = field(default_factory=list)  # (question, answer)
    platform: str = ""
    ad: str = ""
    campaign: str = ""


def _from_graph(data: dict) -> AdLead:
    answers = [(str(f.get("name") or ""), ", ".join(str(v) for v in f.get("values") or [])) for f in data.get("field_data") or []]
    return AdLead(answers, str(data.get("platform") or ""), str(data.get("ad_name") or ""), str(data.get("campaign_name") or ""))


_NAME_KEYS = {"full_name", "name", "full name", "your_name"}
_PHONE_KEYS = {"phone_number", "phone", "mobile", "mobile_number", "whatsapp_number", "phone number", "work_phone_number"}
_EMAIL_KEYS = {"email", "email_address", "work_email", "email address"}


def save_lead(db: Session, workspace_id: str, ad: AdLead) -> str:
    """Add the lead, or note the new enquiry on the open lead with the same number or email. Does not commit."""
    name = first = last = phone = email = ""
    extra: list[str] = []
    for question, answer in ad.answers:
        key, answer = question.strip().lower(), answer.strip()
        if not answer:
            continue
        if key in _NAME_KEYS:
            name = answer
        elif key in ("first_name", "first name"):
            first = answer
        elif key in ("last_name", "last name"):
            last = answer
        elif key in _PHONE_KEYS and not phone:
            phone = "".join(c for c in answer if c.isdigit() or c == "+")[:50]
        elif key in _EMAIL_KEYS and not email and _EMAIL.match(answer) and len(answer) <= 255:
            email = answer.lower()
        else:
            extra.append(f"{question.replace('_', ' ').strip().capitalize()}: {answer}")
    if not (first or last) and name:
        first, _, last = name.partition(" ")
    source = "Facebook" if ad.platform.lower() in ("fb", "facebook") else "Instagram"
    head = [f"{label}: {value}" for label, value in (("Ad", ad.ad), ("Campaign", ad.campaign)) if value]
    text = "\n".join(head + extra)[:4000]

    same = []
    if phone:
        same.append(Lead.phone == phone)
        digits = phone.lstrip("+")
        if len(digits) >= 10:  # gyms often type the number without +91
            same.append(Lead.phone == digits[-10:])
    if email:
        same.append(func.lower(Lead.email) == email)
    lead = None
    if same:
        lead = (db.query(Lead)
                .filter(Lead.workspace_id == workspace_id, Lead.status.notin_((LeadStatus.CONVERTED, LeadStatus.LOST)), or_(*same))
                .first())
    ad_name = "an Instagram ad" if source == "Instagram" else "a Facebook ad"
    title = f"Answered {ad_name}" if lead else f"Lead from {ad_name}"
    if lead is None:
        lead = Lead(workspace_id=workspace_id, first_name=(first or f"{source} lead")[:100], last_name=last[:100], phone=phone,
                    email=email or None, source=source, notes=text or None)
        db.add(lead)
        db.flush()
    db.add(LeadActivity(workspace_id=workspace_id, lead_id=lead.id, activity_type="note", title=title, description=text or None))
    return lead.id


def _with_fields(path: str, token: str, **params) -> dict:
    """Ask for the ad's name too, and again without it if this app may not read that (code 100)."""
    try:
        return _graph("GET", path, token, fields=_EXTRA_FIELDS, **params)
    except MetaError as exc:
        if exc.code != 100:
            raise
        return _graph("GET", path, token, fields=_FIELDS, **params)


def _finish(db: Session, record: MetaLeadRecord, page: Optional[MetaLeadPage], ad: AdLead) -> None:
    record.lead_id = save_lead(db, record.workspace_id, ad)
    record.status = "done"
    if page is not None:
        page.last_lead_at = _now()
    db.commit()


def drain(db: Session, limit: int = 100) -> dict:
    """Job: fetch the answers of leads Meta announced. Retries for about four hours."""
    if not is_configured():
        return {"skipped": "Meta app is not configured"}
    counts = {"added": 0, "retry": 0, "failed": 0}
    due = (db.query(MetaLeadRecord.id)
           .filter(MetaLeadRecord.status == "pending", MetaLeadRecord.next_attempt_at <= _now())
           .order_by(MetaLeadRecord.next_attempt_at).limit(limit).all())
    for (record_id,) in due:
        record = db.get(MetaLeadRecord, record_id)
        page = db.query(MetaLeadPage).filter_by(workspace_id=record.workspace_id, page_id=record.page_id).first()
        if page is None:  # disconnected meanwhile
            record.status = "failed"
            counts["failed"] += 1
            db.commit()
            continue
        try:
            data = _with_fields(record.external_id, _decrypt(page.access_token_encrypted))
        except MetaError as exc:
            record.attempts += 1
            record.next_attempt_at = _now() + timedelta(minutes=2 ** record.attempts)
            if record.attempts >= MAX_ATTEMPTS:
                record.status = "failed"
            if exc.needs_reconnect:
                page.status = "reconnect"
            counts["failed" if record.status == "failed" else "retry"] += 1
            logger.warning("Meta lead fetch failed: %s", exc)
            db.commit()
            continue
        _finish(db, record, page, _from_graph(data))
        counts["added"] += 1
    return counts


def sync_recent(db: Session, page: MetaLeadPage) -> int:
    """Leads of the last 90 days from every form on the Page. Also recovers any missed webhook."""
    added = 0
    since = int((_now() - timedelta(days=SYNC_DAYS)).timestamp())
    recent = json.dumps([{"field": "time_created", "operator": "GREATER_THAN", "value": since}])
    try:
        token = _decrypt(page.access_token_encrypted)
        for form in _graph("GET", f"{page.page_id}/leadgen_forms", token, fields="id", limit=50).get("data", []):
            params = {"limit": 100, "filtering": recent}
            for _ in range(10):  # at most 1,000 leads per form
                data = _with_fields(f"{form['id']}/leads", token, **params)
                for item in data.get("data", []):
                    record = _queue(db, page.workspace_id, str(item["id"]), page.page_id)
                    if record is not None:
                        _finish(db, record, page, _from_graph(item))
                        added += 1
                paging = data.get("paging") or {}
                if not paging.get("next"):
                    break
                params["after"] = paging["cursors"]["after"]
    except MetaError as exc:
        if exc.needs_reconnect:
            page.status = "reconnect"
            db.commit()
        raise
    page.status = "active"
    db.commit()
    return added


# --- leads file from Ads Manager --------------------------------------------------------------------

_META_COLUMNS = {"id", "created_time", "ad_id", "ad_name", "adset_id", "adset_name", "campaign_id", "campaign_name", "form_id",
                 "form_name", "is_organic", "platform", "lead_status", "inbox_url"}
_CONTACT_KEYS = _PHONE_KEYS | _EMAIL_KEYS


def import_file(db: Session, workspace_id: str, raw: bytes) -> dict:
    """Read the CSV that Meta Ads Manager or Meta Business Suite downloads (often UTF-16 with tabs)."""
    encoding = "utf-16" if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig"
    try:
        text = raw.decode(encoding)
    except UnicodeDecodeError:
        raise ValueError("This file can't be read. Upload the CSV file you downloaded from Meta.") from None
    head = text.split("\n", 1)[0]
    reader = csv.DictReader(io.StringIO(text), delimiter="\t" if head.count("\t") > head.count(",") else ",")
    if not {(c or "").strip().lower() for c in reader.fieldnames or []} & _CONTACT_KEYS:
        raise ValueError("This file has no phone number or email column. Upload the leads CSV you downloaded from Meta.")
    try:
        rows = list(reader)
    except csv.Error:
        raise ValueError("This file can't be read. Upload the CSV file you downloaded from Meta.") from None
    if len(rows) > MAX_IMPORT_ROWS:
        raise ValueError(f"This file has more than {MAX_IMPORT_ROWS:,} leads. Download a shorter date range from Meta.")
    counts = {"added": 0, "already_added": 0, "skipped": 0}
    for row in rows:
        clean = {(k or "").strip().lower(): v.strip() for k, v in row.items() if isinstance(v, str)}
        # Meta writes "p:+91..." and "l:123" so spreadsheets keep the digits.
        clean = {k: re.sub(r"^(p|l|ag|as|c|f):(?=[+\d])", "", v) for k, v in clean.items()}
        contact = next((clean[k] for k in sorted(_CONTACT_KEYS) if clean.get(k)), "")
        if not contact or any("<test lead" in v.lower() for v in clean.values()):
            counts["skipped"] += 1
            continue
        given = clean.get("id", "")
        external = given if given.isdigit() else "file-" + _hash(contact + clean.get("created_time", ""))[:40]
        record = _queue(db, workspace_id, external, None)
        if record is None:
            counts["already_added"] += 1
            continue
        answers = [(k, v) for k, v in clean.items() if k and k not in _META_COLUMNS]
        _finish(db, record, None, AdLead(answers, clean.get("platform", ""), clean.get("ad_name", ""), clean.get("campaign_name", "")))
        counts["added"] += 1
    return counts
