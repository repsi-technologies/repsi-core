"""The repsi.app blog and the forms visitors send from the website: public routes, and the super admin side."""
import re
import unicodedata
from datetime import datetime, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, File, HTTPException, Query, Request, Response, UploadFile
from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator
from sqlalchemy import func, or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.images import ImageUploadFailed, read_local_image, upload_image, validate_image
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.models.site_content import BlogPost, SiteMessage
from app.services import site_traffic
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(tags=["Website content"])
admin_router = APIRouter(prefix="/superadmin", tags=["Super Admin: website content"])

IMAGE_PREFIX = "/api/v1/blog/images"
MAX_IMAGE = 5 * 1024 * 1024
_SLUG = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _iso(value: Optional[datetime]) -> Optional[str]:
    """Stored in UTC without a zone; the Z stops a browser reading it as local time."""
    return f"{value.isoformat(timespec='seconds')}Z" if value else None


def slugify(text: str) -> str:
    plain = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "-", plain.lower()).strip("-")[:100].strip("-")


def _live(q):
    return q.filter(BlogPost.status == "published", BlogPost.published_at <= _now())


def _card(p: BlogPost) -> dict:
    return {"slug": p.slug, "title": p.title, "summary": p.summary, "category": p.category, "tags": p.tags or [],
            "cover_url": p.cover_url, "author_name": p.author_name, "published_at": _iso(p.published_at),
            "updated_at": _iso(p.updated_at), "read_minutes": max(1, round(len((p.body or "").split()) / 200))}


# ─── Public ───────────────────────────────────────────────────────────────

@router.get("/blog/posts")
def list_posts(response: Response, category: Optional[str] = Query(default=None, max_length=60),
               search: Optional[str] = Query(default=None, max_length=100), page: int = Query(default=1, ge=1),
               page_size: int = Query(default=24, ge=1, le=100), db: Session = Depends(get_db)):
    q = _live(db.query(BlogPost))
    categories = [c for (c,) in _live(db.query(BlogPost.category)).distinct().order_by(BlogPost.category)]
    if category:
        q = q.filter(BlogPost.category == category)
    if search and search.strip():
        word = search.strip().lower().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        q = q.filter(or_(*(func.lower(c).like(f"%{word}%", escape="\\") for c in (BlogPost.title, BlogPost.summary, BlogPost.body))))
    total = q.count()
    rows = q.order_by(BlogPost.published_at.desc(), BlogPost.id).offset((page - 1) * page_size).limit(page_size).all()
    response.headers["Cache-Control"] = "public, max-age=60"
    return {"items": [_card(p) for p in rows], "total": total, "categories": categories}


@router.get("/blog/posts/{slug}")
def read_post(slug: str, response: Response, db: Session = Depends(get_db)):
    post = _live(db.query(BlogPost)).filter(BlogPost.slug == slug).first()
    if post is None:
        raise HTTPException(status_code=404, detail="This post isn't here. It may have been moved or taken down.")
    related = (_live(db.query(BlogPost)).filter(BlogPost.id != post.id)
               .order_by((BlogPost.category == post.category).desc(), BlogPost.published_at.desc()).limit(3).all())
    response.headers["Cache-Control"] = "public, max-age=60"
    return {**_card(post), "body": post.body, "seo_title": post.seo_title, "seo_description": post.seo_description,
            "related": [_card(r) for r in related]}


@router.post("/blog/posts/{slug}/view", status_code=204)
def count_view(slug: str, request: Request, db: Session = Depends(get_db)):
    """Counts a reader, without storing who. The same address counts once an hour for each post."""
    try:
        enforce_rate_limit(f"blog-view:{slug}:{client_ip(request)}", 1, 3600)
    except HTTPException:
        return
    _live(db.query(BlogPost)).filter(BlogPost.slug == slug).update(
        {BlogPost.views: BlogPost.views + 1, BlogPost.updated_at: BlogPost.updated_at}, synchronize_session=False)
    db.commit()


@router.get("/blog/images/{filename}")
def blog_image(filename: str):
    found = read_local_image("blog", filename)
    if found is None:
        raise HTTPException(status_code=404, detail="Image not found.")
    return Response(content=found[0], media_type=found[1], headers={"Cache-Control": "public, max-age=31536000, immutable"})


class SiteMessageIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    kind: Literal["partner", "career"]
    name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    phone: Optional[str] = Field(default=None, max_length=40)
    subject: str = Field(default="", max_length=160)
    details: dict[str, str] = Field(default_factory=dict)

    @field_validator("details")
    @classmethod
    def small(cls, v: dict[str, str]) -> dict[str, str]:
        if len(v) > 12 or any(len(k) > 60 or len(t) > 4000 for k, t in v.items()):
            raise ValueError("That is too long to send. Please shorten it.")
        return {k: t for k, t in v.items() if t.strip()}


@router.post("/site/messages", status_code=201)
def send_site_message(body: SiteMessageIn, request: Request, db: Session = Depends(get_db)):
    enforce_rate_limit(f"site-message:{client_ip(request)}", 5, 3600)
    db.add(SiteMessage(**body.model_dump()))
    db.commit()
    return {"status": "received"}


async def _raw(request: Request) -> bytes:
    got = b""
    async for part in request.stream():
        got += part
        if len(got) > site_traffic.MAX_BYTES:
            break
    return got


@router.post("/site/event", status_code=204)
def count_site_event(request: Request, raw: bytes = Depends(_raw), db: Session = Depends(get_db)):
    """A page opened or a button pressed on repsi.app, as JSON in a plain-text body (that is what sendBeacon can send
    to another address without asking first). Always 204: a visitor's browser has nothing to do about a failure."""
    site_traffic.count(db, raw, client_ip(request), request.headers.get("user-agent", ""))


# ─── Super admin: blog ────────────────────────────────────────────────────

class PostIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    title: str = Field(min_length=3, max_length=160)
    slug: Optional[str] = Field(default=None, max_length=120)
    summary: str = Field(default="", max_length=400)
    body: str = Field(default="", max_length=100_000)
    category: str = Field(default="Gym business", min_length=2, max_length=60)
    tags: list[str] = Field(default_factory=list, max_length=10)
    cover_url: Optional[str] = Field(default=None, max_length=500)
    author_name: str = Field(default="Repsi", min_length=2, max_length=120)
    status: Literal["draft", "published"] = "draft"
    published_at: Optional[datetime] = None
    seo_title: Optional[str] = Field(default=None, max_length=160)
    seo_description: Optional[str] = Field(default=None, max_length=320)

    @field_validator("slug")
    @classmethod
    def slug_shape(cls, v: Optional[str]) -> Optional[str]:
        if v and not _SLUG.match(v):
            raise ValueError("The web address may only use small letters, numbers and single dashes.")
        return v or None

    @field_validator("cover_url")
    @classmethod
    def cover_shape(cls, v: Optional[str]) -> Optional[str]:
        if v and not (v.startswith("https://") or re.fullmatch(re.escape(IMAGE_PREFIX) + r"/[0-9a-f]{32}\.(png|jpg|webp)", v)):
            raise ValueError("The cover picture must be uploaded here or start with https://")
        return v or None

    @field_validator("tags")
    @classmethod
    def tidy_tags(cls, v: list[str]) -> list[str]:
        return list(dict.fromkeys(t.strip()[:40] for t in v if t.strip()))

    @field_validator("published_at")
    @classmethod
    def to_utc(cls, v: Optional[datetime]) -> Optional[datetime]:
        return v.astimezone(timezone.utc).replace(tzinfo=None) if v and v.tzinfo else v


def _admin_out(p: BlogPost) -> dict:
    state = p.status
    if p.status == "published" and p.published_at and p.published_at > _now():
        state = "scheduled"
    return {**_card(p), "id": p.id, "body": p.body, "status": p.status, "state": state, "views": p.views,
            "seo_title": p.seo_title, "seo_description": p.seo_description, "created_at": _iso(p.created_at)}


def _post(db: Session, post_id: str) -> BlogPost:
    post = db.get(BlogPost, post_id)
    if post is None:
        raise HTTPException(status_code=404, detail="This post no longer exists.")
    return post


def _fill(db: Session, post: BlogPost, body: PostIn, ctx: AdminContext) -> None:
    if body.status == "published" and len(body.body) < 50:
        raise HTTPException(status_code=422, detail="Write at least a few lines before publishing.")
    data = body.model_dump()
    asked = data.pop("slug")
    slug = asked or post.slug or slugify(body.title)
    if not slug:  # a title in Tamil or Hindi has no plain letters to build an address from
        raise HTTPException(status_code=422, detail="Type a web address for this post in English letters, for example gym-renewals.")
    taken = lambda s: db.query(BlogPost.id).filter(BlogPost.slug == s, BlogPost.id != (post.id or "")).first() is not None  # noqa: E731
    if taken(slug):
        if asked:
            raise HTTPException(status_code=409, detail="Another post already uses this web address.")
        slug = next(s for s in (f"{slug}-{n}" for n in range(2, 1000)) if not taken(s))
    when = data.pop("published_at")
    for key, value in data.items():
        setattr(post, key, value)
    post.slug = slug
    post.published_at = when or post.published_at or (_now() if body.status == "published" else None)
    post.updated_by_user_id = ctx.id


def _save(db: Session, post: BlogPost, ctx: AdminContext, action: str, before: Optional[dict] = None) -> dict:
    try:
        db.flush()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="Another post already uses this web address.") from exc
    audit(db, ctx, action, resource_type="blog_post", resource_id=post.id, before=before,
          after={"title": post.title, "slug": post.slug, "status": post.status})
    db.commit()
    db.refresh(post)
    return _admin_out(post)


@admin_router.get("/blog")
def admin_posts(ctx: AdminContext = Depends(require("content.read")), db: Session = Depends(get_db)):
    return [_admin_out(p) for p in db.query(BlogPost).order_by(BlogPost.updated_at.desc(), BlogPost.id).limit(500)]


@admin_router.post("/blog", status_code=201)
def create_post(body: PostIn, ctx: AdminContext = Depends(require("content.write")), db: Session = Depends(get_db)):
    post = BlogPost(created_by_user_id=ctx.id)
    _fill(db, post, body, ctx)
    db.add(post)
    return _save(db, post, ctx, "BLOG_POST_CREATED")


@admin_router.put("/blog/{post_id}")
def update_post(post_id: str, body: PostIn, ctx: AdminContext = Depends(require("content.write")), db: Session = Depends(get_db)):
    post = _post(db, post_id)
    before = {"title": post.title, "slug": post.slug, "status": post.status}
    _fill(db, post, body, ctx)
    return _save(db, post, ctx, "BLOG_POST_UPDATED", before)


@admin_router.delete("/blog/{post_id}", status_code=204)
def delete_post(post_id: str, ctx: AdminContext = Depends(require("content.write")), db: Session = Depends(get_db)):
    post = _post(db, post_id)
    if post.status == "published":
        raise HTTPException(status_code=409, detail="Take the post off the website first, then delete it.")
    audit(db, ctx, "BLOG_POST_DELETED", resource_type="blog_post", resource_id=post.id, before={"title": post.title, "slug": post.slug})
    db.delete(post)
    db.commit()


@admin_router.post("/blog/images", status_code=201)
async def add_image(file: UploadFile = File(...), ctx: AdminContext = Depends(require("content.write"))):
    data = await file.read(MAX_IMAGE + 1)
    mime = validate_image(data, MAX_IMAGE, "The picture")
    try:
        return {"url": upload_image("blog", data, mime, IMAGE_PREFIX)}
    except ImageUploadFailed as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc


# ─── Super admin: inbox ───────────────────────────────────────────────────

class MessageUpdate(BaseModel):
    status: Optional[Literal["new", "contacted", "closed"]] = None
    note: Optional[str] = Field(default=None, max_length=2000)


def _message_out(m: SiteMessage) -> dict:
    return {"id": m.id, "kind": m.kind, "name": m.name, "email": m.email, "phone": m.phone, "subject": m.subject,
            "details": m.details or {}, "status": m.status, "note": m.note, "created_at": _iso(m.created_at)}


@admin_router.get("/inbox")
def inbox(status: Optional[Literal["new", "contacted", "closed"]] = None,
          ctx: AdminContext = Depends(require("support.read")), db: Session = Depends(get_db)):
    q = db.query(SiteMessage)
    if status:
        q = q.filter(SiteMessage.status == status)
    return [_message_out(m) for m in q.order_by(SiteMessage.created_at.desc(), SiteMessage.id).limit(500)]


@admin_router.patch("/inbox/{message_id}")
def update_message(message_id: str, body: MessageUpdate, ctx: AdminContext = Depends(require("support.write")),
                   db: Session = Depends(get_db)):
    message = db.get(SiteMessage, message_id)
    if message is None:
        raise HTTPException(status_code=404, detail="This message no longer exists.")
    for key, value in body.model_dump(exclude_unset=True, exclude_none=True).items():
        setattr(message, key, value)
    message.handled_by_user_id = ctx.id
    audit(db, ctx, "SITE_MESSAGE_UPDATED", resource_type="site_message", resource_id=message.id, after={"status": message.status})
    db.commit()
    return _message_out(message)


@admin_router.delete("/inbox/{message_id}", status_code=204)
def delete_message(message_id: str, ctx: AdminContext = Depends(require("support.write")), db: Session = Depends(get_db)):
    """Removes someone's details for good, for example when they ask for it."""
    message = db.get(SiteMessage, message_id)
    if message is None:
        raise HTTPException(status_code=404, detail="This message no longer exists.")
    audit(db, ctx, "SITE_MESSAGE_DELETED", resource_type="site_message", resource_id=message.id)
    db.delete(message)
    db.commit()
