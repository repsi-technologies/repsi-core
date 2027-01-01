"""What super admins publish on repsi.app (the blog) and what visitors send from it. Platform-wide, not tenant-owned."""
from sqlalchemy import Column, DateTime, Index, Integer, JSON, String, Text

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid


class BlogPost(Base, TimestampMixin):
    __tablename__ = "blog_posts"
    __table_args__ = (Index("ix_blog_posts_status_published", "status", "published_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    slug = Column(String(120), nullable=False, unique=True)
    title = Column(String(160), nullable=False)
    summary = Column(String(400), nullable=False, default="")
    body = Column(Text, nullable=False, default="")  # Markdown; shown as text, never as HTML
    category = Column(String(60), nullable=False, default="Gym business")
    tags = Column(JSON, nullable=False, default=list)
    cover_url = Column(String(500), nullable=True)
    author_name = Column(String(120), nullable=False, default="Repsi")
    status = Column(String(20), nullable=False, default="draft")  # draft | published
    # Published posts with a later time stay hidden until then: that is how a post is scheduled.
    published_at = Column(DateTime, nullable=True)
    seo_title = Column(String(160), nullable=True)
    seo_description = Column(String(320), nullable=True)
    views = Column(Integer, nullable=False, default=0, server_default="0")
    created_by_user_id = Column(String(64), nullable=True)
    updated_by_user_id = Column(String(64), nullable=True)


class SiteMessage(Base, TimestampMixin):
    """A form sent from repsi.app by someone who may not have an account."""
    __tablename__ = "site_messages"
    __table_args__ = (Index("ix_site_messages_status_created", "status", "created_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    kind = Column(String(20), nullable=False)  # partner | career
    name = Column(String(120), nullable=False)
    email = Column(String(255), nullable=False)
    phone = Column(String(40), nullable=True)
    subject = Column(String(160), nullable=False, default="")
    details = Column(JSON, nullable=False, default=dict)  # the form's other answers, label -> text
    status = Column(String(20), nullable=False, default="new")  # new | contacted | closed
    note = Column(Text, nullable=True)
    handled_by_user_id = Column(String(64), nullable=True)
