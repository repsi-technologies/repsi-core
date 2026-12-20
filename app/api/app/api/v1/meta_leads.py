"""Instagram and Facebook ad leads: connect a Page, import a leads file, receive Meta's webhook."""
import hmac
import json
from html import escape
from typing import Optional

from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, Header, HTTPException, Query, Request, UploadFile
from fastapi.responses import HTMLResponse, PlainTextResponse
from sqlalchemy.orm import Session

from app.api.v1.crm import require_crm_access
from app.core.config import settings
from app.core.database import SessionLocal, get_db
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.middleware.entitlements import require_addon
from app.middleware.tenant import TenantContext
from app.models.meta_leads import MetaLeadPage
from app.models.user import Workspace
from app.services import meta_leads as svc

router = APIRouter(prefix="/crm/instagram", tags=["CRM"], dependencies=[Depends(require_addon("sales_crm"))])
public_router = APIRouter(prefix="/integrations/meta", tags=["CRM"])

MAX_FILE_BYTES = 2 * 1024 * 1024
MANAGERS = ("OWNER", "ADMIN")


def _manager(tenant: TenantContext = Depends(require_crm_access)) -> TenantContext:
    if tenant.role not in MANAGERS:
        raise HTTPException(status_code=403, detail="Only the gym owner or an admin can connect Instagram.")
    return tenant


def _configured() -> None:
    if not svc.is_configured():
        raise HTTPException(status_code=503, detail="Connecting Instagram isn't open yet. You can upload your leads file instead.")


@router.get("")
def status(tenant: TenantContext = Depends(require_crm_access), db: Session = Depends(get_db)):
    pages = db.query(MetaLeadPage).filter_by(workspace_id=tenant.workspace_id).order_by(MetaLeadPage.page_name).all()
    return {
        "can_connect": svc.is_configured(),
        "can_manage": tenant.role in MANAGERS,
        "pages": [{"id": p.id, "page_name": p.page_name, "instagram_username": p.instagram_username, "status": p.status,
                   "last_lead_at": p.last_lead_at.isoformat() if p.last_lead_at else None} for p in pages],
    }


@router.post("/connect")
def connect(tenant: TenantContext = Depends(_manager), db: Session = Depends(get_db)):
    _configured()
    enforce_rate_limit(f"meta-connect:{tenant.workspace_id}", 10, 600)
    return {"url": svc.start_connect(db, tenant.workspace_id, tenant.user_id)}


@router.post("/sync")
def sync(tenant: TenantContext = Depends(_manager), db: Session = Depends(get_db)):
    """Fetch the last 90 days of leads now."""
    _configured()
    enforce_rate_limit(f"meta-sync:{tenant.workspace_id}", 5, 600)
    added, failed = 0, []
    for page in db.query(MetaLeadPage).filter_by(workspace_id=tenant.workspace_id).all():
        name = page.page_name
        try:
            added += svc.sync_recent(db, page)
        except svc.MetaError:
            db.rollback()
            failed.append(name)
    return {"added": added, "failed": failed}


@router.post("/import")
def import_leads(file: UploadFile = File(...), tenant: TenantContext = Depends(require_crm_access), db: Session = Depends(get_db)):
    enforce_rate_limit(f"meta-import:{tenant.workspace_id}", 20, 600)
    raw = file.file.read(MAX_FILE_BYTES + 1)
    if len(raw) > MAX_FILE_BYTES:
        raise HTTPException(status_code=413, detail="This file is larger than 2 MB. Download a shorter date range from Meta.")
    try:
        return svc.import_file(db, tenant.workspace_id, raw)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from None


@router.delete("/{page_row_id}")
def disconnect(page_row_id: str, tenant: TenantContext = Depends(_manager), db: Session = Depends(get_db)):
    page = db.query(MetaLeadPage).filter_by(id=page_row_id, workspace_id=tenant.workspace_id).first()
    if page is None:
        raise HTTPException(status_code=404, detail="Page not found")
    svc.disconnect(db, page)
    return {"status": "disconnected"}


# --- screens the owner sees in the browser while connecting (no REPSI session: one-time links only) ---

_HEADERS = {
    "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'",
    "Cache-Control": "no-store",
    "Referrer-Policy": "no-referrer",
}
_STYLE = """
body{font:16px/1.5 system-ui,sans-serif;color:#111;background:#f5f5f5;margin:0;padding:48px 20px}
main{max-width:460px;margin:auto;background:#fff;border:1px solid #d6d6d6;padding:28px}
h1{font-size:24px;line-height:1.2;margin:0 0 12px}
label{display:flex;gap:12px;align-items:center;border:1px solid #d6d6d6;padding:14px;margin:0 0 8px}
input[type=checkbox]{width:20px;height:20px;accent-color:#111}
small{display:block;color:#595959}
button{font:600 16px system-ui,sans-serif;width:100%;min-height:48px;margin-top:12px;border:0;background:#111;color:#fff;cursor:pointer}
"""


def _html(title: str, body: str, code: int = 200) -> HTMLResponse:
    return HTMLResponse(status_code=code, headers=_HEADERS, content=(
        '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        f"<title>{escape(title)} - REPSI</title><style>{_STYLE}</style></head><body><main><h1>{escape(title)}</h1>{body}</main></body></html>"))


def _expired() -> HTMLResponse:
    return _html("This link has expired", "<p>Go back to REPSI, open CRM and choose Connect Instagram again.</p>", 400)


def _page_choice(page: dict, checked: bool) -> str:
    handle = f"<small>Instagram: @{escape(page['instagram'])}</small>" if page["instagram"] else ""
    tick = " checked" if checked else ""
    return (f'<label><input type="checkbox" name="page_id" value="{escape(page["id"])}"{tick}>'
            f"<span>{escape(page['name'])}{handle}</span></label>")


@public_router.get("/callback", response_class=HTMLResponse, include_in_schema=False)
def callback(request: Request, state: str = "", code: str = "", db: Session = Depends(get_db)):
    enforce_rate_limit(f"meta-callback:{client_ip(request)}", 30, 600)
    if not code or not svc.is_configured():
        return _html("Instagram wasn't connected", "<p>Nothing was changed. You can close this tab and try again from REPSI.</p>")
    try:
        found = svc.finish_sign_in(db, state, code)
    except (svc.MetaError, KeyError):
        db.rollback()
        return _html("Instagram wasn't connected", "<p>Meta didn't respond as expected. Go back to REPSI and try again.</p>", 502)
    if found is None:
        return _expired()
    session, confirm_token, pages = found
    if not pages:
        return _html("No Facebook Page found",
                     "<p>Instagram ads run through a Facebook Page. Link your Instagram account to a Page you manage, "
                     "allow REPSI to see it, then try again.</p>")
    gym = db.get(Workspace, session.workspace_id)
    name = gym.name if gym else "your gym"
    choices = "".join(_page_choice(p, len(pages) == 1) for p in pages)
    # Naming the gym matters: it is how an owner who was sent someone else's link notices.
    return _html(f"Send ad leads to {name}?", (
        "<p>People who answer your lead ads on the Pages you tick will appear in the CRM of "
        f"<strong>{escape(name)}</strong>. Its staff will see their names and contact details. "
        "If this isn't your gym, close this tab.</p>"
        f'<form method="post" action="confirm"><input type="hidden" name="token" value="{escape(confirm_token)}">'
        f'{choices}<button type="submit">Connect</button></form>'))


def _sync_in_background(page_row_ids: list[str]) -> None:
    with SessionLocal() as db:
        for row_id in page_row_ids:
            page = db.get(MetaLeadPage, row_id)
            if page is None:
                continue
            try:
                svc.sync_recent(db, page)
            except svc.MetaError as exc:
                db.rollback()
                svc.logger.warning("First Meta sync failed: %s", exc)


@public_router.post("/confirm", response_class=HTMLResponse, include_in_schema=False)
def confirm(request: Request, background: BackgroundTasks, token: str = Form(""), page_id: list[str] = Form(default=[]),
            db: Session = Depends(get_db)):
    enforce_rate_limit(f"meta-confirm:{client_ip(request)}", 30, 600)
    if not page_id:
        return _html("No Page was chosen", "<p>Use your browser's back button and tick at least one Page.</p>", 400)
    result = svc.confirm_pages(db, token, page_id)
    if result is None:
        return _expired()
    connected, failed = result
    note = ""
    if failed:
        note = f"<p>Couldn't connect: {escape(', '.join(failed))}. You need to be an admin of the Page who can run its ads.</p>"
    if not connected:
        return _html("Instagram wasn't connected", note or "<p>Go back to REPSI and try again.</p>", 400)
    background.add_task(_sync_in_background, [p.id for p in connected])
    return _html("Instagram is connected", (
        "<p>New ad leads will appear in your CRM within a few minutes. Leads from the last 90 days are being added now.</p>"
        f"{note}<p>You can close this tab.</p>"))


# --- webhook ------------------------------------------------------------------------------------------

@public_router.get("/webhook", response_class=PlainTextResponse, include_in_schema=False)
def verify_webhook(mode: str = Query("", alias="hub.mode"), challenge: str = Query("", alias="hub.challenge"),
                   verify_token: str = Query("", alias="hub.verify_token")):
    ok = svc.is_configured() and hmac.compare_digest(verify_token.encode(), settings.META_WEBHOOK_VERIFY_TOKEN.encode())
    if mode != "subscribe" or not ok:
        raise HTTPException(status_code=403, detail="Forbidden")
    return PlainTextResponse(challenge)


@public_router.post("/webhook", include_in_schema=False)
async def receive_webhook(request: Request, x_hub_signature_256: Optional[str] = Header(None), db: Session = Depends(get_db)):
    """The HMAC over the raw body is the authentication."""
    raw = await request.body()
    if len(raw) > 256 * 1024:
        raise HTTPException(status_code=413, detail="Payload too large")
    if not svc.valid_signature(raw, x_hub_signature_256):
        raise HTTPException(status_code=401, detail="Invalid signature")
    try:
        payload = json.loads(raw)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid payload") from None
    if not isinstance(payload, dict) or payload.get("object") != "page":
        return {"queued": 0}
    return {"queued": svc.receive_webhook(db, payload)}
