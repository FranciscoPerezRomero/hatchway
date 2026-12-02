from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional


class PostBase(BaseModel):
    slug: str
    title: str
    is_published: bool = False
    published_at: Optional[datetime] = None

    excerpt: Optional[str] = None
    content: Optional[str] = None
    cover_image_url: Optional[str] = None
    tags: list[str] = []

    seo_title: Optional[str] = None
    seo_description: Optional[str] = None


class PostCreate(PostBase):
    pass


class PostResponse(PostBase):
    id: int
    created_at: datetime
    updated_at: datetime
    model_config = ConfigDict(from_attributes=True)


# ── Schema público — lo que ve el portafolio sin llave ────
# Hoy no hay campos internos en Post, pero se mantiene separado de
# PostResponse para no acoplar el contrato público a los privados.
class PostPublic(BaseModel):
    id: int
    created_at: datetime
    updated_at: datetime

    slug: str
    title: str
    is_published: bool = False
    published_at: Optional[datetime] = None

    excerpt: Optional[str] = None
    content: Optional[str] = None
    cover_image_url: Optional[str] = None
    tags: list[str] = []

    seo_title: Optional[str] = None
    seo_description: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)
