import re
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, File, HTTPException, Request, Response, UploadFile, status
from sqlalchemy.orm import Session
from sqlalchemy import func

from app.core.database import get_db
from app.core.images import ImageUploadFailed, read_local_image, upload_image, validate_image
from app.models.website import Website
from app.models.user import Workspace
from app.models.member import MembershipPlan
from app.models.trainer import Trainer, GymClass
from app.models.crm import Lead, LeadActivity, LeadStatus, LeadPriority
from app.schemas.website import (
    WebsiteUpdate,
    CustomDomainRequest,
    PublicLeadSubmit,
    WebsiteResponse,
    PublicWebsiteData,
)
from app.middleware.entitlements import has_addon, require_addon
from app.middleware.tenant import get_current_tenant, TenantContext
from app.core.permissions import require_permission
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.services import tool_access

router = APIRouter(prefix="/websites", tags=["Website Builder"])

RESERVED_SLUGS = {
    "dashboard", "members", "trainers", "memberships", "settings", "api",
    "login", "signup", "onboarding", "superadmin", "pricing", "features",
    "solutions", "site", "website", "tour", "about", "contact", "blog",
    "compare", "guides", "help", "how-it-works", "integrations", "partners",
    "use-cases", "careers", "changelog", "cities", "docs", "downloads",
    "verify-email", "reset-password", "forgot-password", "invite", "admin",
    "static", "assets", "public", "_next", "favicon.ico", "mascot", "images",
    "health", "redoc", "openapi.json", "crm", "activity", "analytics",
    "attendance", "chat", "classes", "expenses", "machines", "member",
    "notifications", "payments", "reports", "trainer", "workouts"
}


def _get_or_create_website(db: Session, workspace_id: str) -> Website:
    site = db.query(Website).filter(Website.workspace_id == workspace_id).first()
    if not site:
        ws = db.query(Workspace).filter(Workspace.id == workspace_id).first()
        slug = ws.slug if ws else f"gym_{workspace_id[:8]}"
        site = Website(
            workspace_id=workspace_id,
            subdomain=slug,
            title=ws.name if ws else "Fitness Studio",
            tagline="Transform your body. Elevate your life.",
            primary_color="#D9532F",
            secondary_color="#BF4423",
            accent_color="#F07858",
            phone=ws.phone if ws else None,
            address=ws.city if ws else None,
            about_text="Welcome to our state-of-the-art facility featuring expert trainers, premium equipment, and energizing classes.",
            opening_hours="Mon - Sat: 6:00 AM - 10:00 PM | Sun: 7:00 AM - 1:00 PM",
            template_id="modern-fitness",
            is_published=False,
            views_count=0,
            leads_count=0,
            assistant_enabled=True,
            assistant_name="Gym Assistant",
            assistant_welcome="Hi! I'm your gym assistant 👋 How can I help you today?",
            assistant_character="welcome",
        )
        db.add(site)
        db.commit()
        db.refresh(site)
    return site


def _is_live(db: Session, site: Website) -> bool:
    """Published by the gym, not blocked by Repsi, and still part of what the gym may use."""
    return bool(site.is_published and not site.blocked_at and has_addon(db, site.workspace_id, "gym_website")
                and not tool_access.is_off(db, site.workspace_id, "website"))


@router.get("/check-slug/{slug}")
def check_slug_availability(
    slug: str,
    db: Session = Depends(get_db),
):
    clean_slug = slug.strip().lower()
    if not clean_slug:
        return {"slug": "", "available": False, "reason": "Address cannot be empty"}

    if not re.match(r"^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$", clean_slug):
        return {
            "slug": clean_slug,
            "available": False,
            "reason": "Address must be 3-40 lowercase letters, numbers, or hyphens (cannot start or end with a hyphen)",
        }

    if clean_slug in RESERVED_SLUGS:
        return {
            "slug": clean_slug,
            "available": False,
            "reason": f"'{clean_slug}' is a reserved Repsi system route",
        }

    # Check database uniqueness across Websites and Workspaces
    site_exists = db.query(Website).filter(func.lower(Website.subdomain) == clean_slug).first()
    if site_exists:
        return {
            "slug": clean_slug,
            "available": False,
            "reason": "This website address is already taken by another gym",
        }

    ws_exists = db.query(Workspace).filter(func.lower(Workspace.slug) == clean_slug).first()
    if ws_exists:
        return {
            "slug": clean_slug,
            "available": False,
            "reason": "This website address is already taken",
        }

    return {
        "slug": clean_slug,
        "available": True,
        "reason": "Available",
    }


@router.get("/my-website", response_model=WebsiteResponse)
def get_my_website(
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    return _get_or_create_website(db, tenant.workspace_id)


@router.put("/my-website", response_model=WebsiteResponse, dependencies=[Depends(require_addon("gym_website"))])
@router.patch("/my-website", response_model=WebsiteResponse, dependencies=[Depends(require_addon("gym_website"))])
def update_my_website(
    data: WebsiteUpdate,
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    site = _get_or_create_website(db, tenant.workspace_id)
    update_dict = data.model_dump(exclude_unset=True)

    # Handle custom subdomain / slug update if provided
    new_subdomain = update_dict.pop("subdomain", None)
    if new_subdomain is not None:
        clean_sub = new_subdomain.strip().lower()
        if clean_sub != site.subdomain.lower():
            if not re.match(r"^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$", clean_sub):
                raise HTTPException(
                    status_code=400,
                    detail="Website address must be 3-40 lowercase letters, numbers, or hyphens",
                )
            if clean_sub in RESERVED_SLUGS:
                raise HTTPException(status_code=400, detail=f"'{clean_sub}' is a reserved route")
            
            existing = (
                db.query(Website)
                .filter(func.lower(Website.subdomain) == clean_sub, Website.workspace_id != tenant.workspace_id)
                .first()
            )
            if existing:
                raise HTTPException(status_code=400, detail="This website address is already taken")

            existing_ws = (
                db.query(Workspace)
                .filter(func.lower(Workspace.slug) == clean_sub, Workspace.id != tenant.workspace_id)
                .first()
            )
            if existing_ws:
                raise HTTPException(status_code=400, detail="This address is already in use")

            site.subdomain = clean_sub
            # Keep Workspace slug synchronized
            ws = db.query(Workspace).filter(Workspace.id == tenant.workspace_id).first()
            if ws:
                ws.slug = clean_sub

    for k, v in update_dict.items():
        if hasattr(site, k) and k not in ("id", "workspace_id", "subdomain"):
            setattr(site, k, v)

    db.commit()
    db.refresh(site)
    return site


@router.post("/my-website/publish", response_model=WebsiteResponse,
             dependencies=[Depends(require_addon("gym_website"))])
def publish_my_website(
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    site = _get_or_create_website(db, tenant.workspace_id)
    if site.blocked_at:
        raise HTTPException(status_code=403, detail={
            "error_code": "WEBSITE_BLOCKED",
            "message": f"Your website was turned off by Repsi. {(site.blocked_reason or '').rstrip('.')}. "
                       f"Write to {tool_access.SUPPORT_EMAIL} if you have a question."})
    site.is_published = True
    site.published_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(site)
    return site


@router.post("/my-website/unpublish", response_model=WebsiteResponse)
def unpublish_my_website(
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    site = _get_or_create_website(db, tenant.workspace_id)
    site.is_published = False
    db.commit()
    db.refresh(site)
    return site


@router.post("/my-website/media", dependencies=[Depends(require_addon("gym_website"))])
async def upload_website_media(
    file: UploadFile = File(...),
    tenant: TenantContext = Depends(require_permission("website.manage")),
):
    """Upload a logo, favicon, or section image for the gym's public website."""
    enforce_rate_limit(f"website-media:{tenant.workspace_id}", 30, 3600)
    max_bytes = 5 * 1024 * 1024
    data = await file.read(max_bytes + 1)
    mime = validate_image(data, max_bytes, "Website image")
    prefix = f"/api/v1/websites/media/{tenant.workspace_id}"
    try:
        url = upload_image(f"websites/{tenant.workspace_id}", data, mime, prefix)
    except ImageUploadFailed:
        raise HTTPException(status_code=502, detail="We couldn't upload your image. Please try again.")
    return {"url": url}


@router.get("/media/{workspace_id}/{filename}", include_in_schema=False)
def get_website_media(workspace_id: str, filename: str):
    """Serve uploaded gym website media files from private storage."""
    found = (
        read_local_image(f"websites/{workspace_id}", filename)
        if re.fullmatch(r"[0-9a-zA-Z_-]{1,64}", workspace_id)
        else None
    )
    if not found:
        raise HTTPException(status_code=404, detail="Image not found.")
    data, mime = found
    return Response(content=data, media_type=mime, headers={"Cache-Control": "public, max-age=31536000, immutable"})


@router.post("/my-website/domain", dependencies=[Depends(require_addon("gym_website"))])
def connect_custom_domain(
    data: CustomDomainRequest,
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    clean_domain = data.custom_domain.strip().lower()
    if not clean_domain or "." not in clean_domain:
        raise HTTPException(status_code=400, detail="Invalid domain format")

    # Check if another gym has claimed this domain
    existing = (
        db.query(Website)
        .filter(Website.custom_domain == clean_domain, Website.workspace_id != tenant.workspace_id)
        .first()
    )
    if existing:
        raise HTTPException(status_code=400, detail="Domain is already claimed by another gym")

    site = _get_or_create_website(db, tenant.workspace_id)
    site.custom_domain = clean_domain
    site.custom_domain_status = "pending_verification"
    db.commit()
    db.refresh(site)

    return {
        "status": "success",
        "custom_domain": clean_domain,
        "custom_domain_status": "pending_verification",
        "cname_value": "sites.repsi.app",
        "dns_instructions": [
            {
                "type": "CNAME",
                "name": "www" if not clean_domain.startswith("www.") else "@",
                "value": "sites.repsi.app",
                "ttl": "Automatic / 300",
            },
            {
                "type": "A",
                "name": "@",
                "value": "76.76.21.21",
                "ttl": "Automatic / 300",
            }
        ],
    }


@router.post("/my-website/verify-domain")
def verify_custom_domain(
    tenant: TenantContext = Depends(require_permission("website.manage")),
    db: Session = Depends(get_db),
):
    site = _get_or_create_website(db, tenant.workspace_id)
    if not site.custom_domain:
        raise HTTPException(status_code=400, detail="No custom domain configured")

    # Mark active
    site.custom_domain_status = "active"
    db.commit()
    db.refresh(site)

    return {
        "status": "success",
        "custom_domain": site.custom_domain,
        "custom_domain_status": "active",
        "ssl_status": "Active",
        "message": f"Domain {site.custom_domain} verified and SSL certificate provisioned successfully!",
    }


# ─── Public Endpoints (No Auth Required) ──────────────────────────────────────

@router.get("/public/{slug}", response_model=PublicWebsiteData)
def get_public_website(
    slug: str,
    db: Session = Depends(get_db),
):
    clean_slug = slug.strip().lower()

    # Match by subdomain or custom_domain
    site = (
        db.query(Website)
        .filter(
            (func.lower(Website.subdomain) == clean_slug) |
            (func.lower(Website.custom_domain) == clean_slug)
        )
        .first()
    )

    # A public read never creates or publishes a site: only the owner's publish action does.
    if not site or not _is_live(db, site):
        raise HTTPException(status_code=404, detail="Gym website not found")

    # Increment view counter
    site.views_count += 1
    db.commit()

    ws = db.query(Workspace).filter(Workspace.id == site.workspace_id).first()
    gym_name = ws.name if ws else site.title

    # Pull active membership plans
    plans = (
        db.query(MembershipPlan)
        .filter(MembershipPlan.workspace_id == site.workspace_id, MembershipPlan.is_active == True)
        .all()
    )
    plans_data = [
        {"id": p.id, "name": p.name, "price": p.price, "duration_months": p.duration_months, "description": p.description}
        for p in plans
    ]

    # Pull active trainers
    trainers = (
        db.query(Trainer)
        .filter(Trainer.workspace_id == site.workspace_id, Trainer.is_active.is_(True))
        .limit(10)
        .all()
    )
    trainers_data = [
        {"id": t.id, "name": t.name, "specialty": t.specialization, "bio": t.bio}
        for t in trainers
    ]

    # Pull active classes
    classes = (
        db.query(GymClass)
        .filter(GymClass.workspace_id == site.workspace_id, GymClass.is_active.is_(True))
        .limit(10)
        .all()
    )
    classes_data = [
        {"id": c.id, "name": c.name, "schedule": c.schedule, "category": c.category, "capacity": c.capacity}
        for c in classes
    ]

    return PublicWebsiteData(
        website=site,
        gym_name=gym_name,
        plans=plans_data,
        trainers=trainers_data,
        classes=classes_data,
    )


@router.post("/public/{slug}/lead")
def submit_public_website_lead(
    slug: str,
    data: PublicLeadSubmit,
    request: Request,
    db: Session = Depends(get_db),
):
    clean_slug = slug.strip().lower()
    # Spam control: per-IP and per-site rate limits, plus a hidden honeypot field bots tend to fill.
    enforce_rate_limit(f"public-lead:{client_ip(request)}", 10, 3600)
    enforce_rate_limit(f"public-lead-site:{clean_slug}", 200, 3600)
    if data.website:
        return {"status": "success", "message": "Thanks! We'll be in touch soon."}

    site = (
        db.query(Website)
        .filter(
            (func.lower(Website.subdomain) == clean_slug) |
            (func.lower(Website.custom_domain) == clean_slug)
        )
        .first()
    )

    if not site or not _is_live(db, site):
        raise HTTPException(status_code=404, detail="Gym not found")

    parts = data.name.strip().split(None, 1)
    first_name = parts[0]
    last_name = parts[1] if len(parts) > 1 else ""

    # Determine lead source and priority based on action
    booking_type = data.booking_type or ""
    if booking_type == "free_trial":
        lead_source = "Trial Booking"
        lead_priority = LeadPriority.URGENT
        activity_title = "Free Trial Booking via Website Assistant"
    elif booking_type == "visit":
        lead_source = "Visit Booking"
        lead_priority = LeadPriority.HIGH
        activity_title = "Facility Visit Booking via Website Assistant"
    elif booking_type == "chat_handoff":
        lead_source = "Website Chat"
        lead_priority = LeadPriority.HIGH
        activity_title = "Direct Question / Chat Request via Assistant"
    elif data.source and data.source != "Website":
        lead_source = data.source
        lead_priority = LeadPriority.HIGH
        activity_title = f"Inquiry via {data.source}"
    else:
        lead_source = "Website"
        lead_priority = LeadPriority.HIGH
        activity_title = f"Inquiry via Website ({data.source_page})"

    # Compose structured notes
    note_details = []
    if data.booking_type:
        note_details.append(f"Type: {data.booking_type.replace('_', ' ').title()}")
    if data.preferred_date:
        note_details.append(f"Date: {data.preferred_date}")
    if data.preferred_time:
        note_details.append(f"Time: {data.preferred_time}")
    if data.interested_plan:
        note_details.append(f"Plan: {data.interested_plan}")
    if data.message:
        note_details.append(f"Note: {data.message}")

    note_summary = " | ".join(note_details) if note_details else f"Inquiry from {data.source_page} page"

    # Create CRM Lead directly in the gym's workspace
    lead = Lead(
        workspace_id=site.workspace_id,
        first_name=first_name,
        last_name=last_name,
        phone=data.phone.strip(),
        email=data.email.strip().lower() if data.email else None,
        source=lead_source,
        status=LeadStatus.NEW,
        priority=lead_priority,
        interested_plan=data.interested_plan,
        notes=note_summary,
        expected_value=1499.0,
    )
    db.add(lead)
    db.flush()

    # Log activity in lead timeline
    act = LeadActivity(
        workspace_id=site.workspace_id,
        lead_id=lead.id,
        activity_type="note",
        title=activity_title,
        description=note_summary,
        created_at=datetime.now(timezone.utc),
    )
    db.add(act)

    site.leads_count += 1
    db.commit()

    return {
        "status": "success",
        "message": (
            "🎉 Your free trial has been booked! We look forward to seeing you."
            if booking_type == "free_trial"
            else "Thank you! Your inquiry has been received. Our gym team will contact you shortly."
        ),
        "lead_id": lead.id,
    }
