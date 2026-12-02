from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import Optional
from app.database import get_db
from app.models.post import Post
from app.schemas.post import PostCreate, PostResponse, PostPublic
from app.core.auth import require_api_key, optional_api_key

router = APIRouter(prefix="/api/posts", tags=["posts"])


# *Listado — sin llave: solo publicados, schema público. Con llave: todo.
@router.get("/")
def get_posts(
    is_published: Optional[bool] = Query(None),
    db: Session = Depends(get_db),
    authorized: bool = Depends(optional_api_key),
):
    query = db.query(Post)
    if authorized:
        if is_published is not None:
            query = query.filter(Post.is_published == is_published)
    else:
        query = query.filter(Post.is_published == True)
    posts = query.order_by(Post.created_at.desc()).all()
    if authorized:
        return [PostResponse.model_validate(p) for p in posts]
    return [PostPublic.model_validate(p) for p in posts]


# *Obtener post por slug — antes de /{post_id}. Sin llave: 404 si no publicado.
@router.get("/slug/{slug}")
def get_post_by_slug(slug: str, db: Session = Depends(get_db), authorized: bool = Depends(optional_api_key)):
    post = db.query(Post).filter(Post.slug == slug).first()
    if post is None or (not authorized and not post.is_published):
        raise HTTPException(status_code=404, detail="Post not found")
    if authorized:
        return PostResponse.model_validate(post)
    return PostPublic.model_validate(post)


# *Obtener post por ID — siempre requiere llave
@router.get("/{post_id}", response_model=PostResponse, dependencies=[Depends(require_api_key)])
def get_post(post_id: int, db: Session = Depends(get_db)):
    post = db.query(Post).filter(Post.id == post_id).first()
    if post is None:
        raise HTTPException(status_code=404, detail="Post not found")
    return post


# *Crear post — siempre requiere llave
@router.post("/", response_model=PostResponse, dependencies=[Depends(require_api_key)])
def create_post(post: PostCreate, db: Session = Depends(get_db)):
    existing = db.query(Post).filter(Post.slug == post.slug).first()
    if existing:
        raise HTTPException(status_code=409, detail="Slug already exists")
    db_post = Post(**post.model_dump())
    db.add(db_post)
    db.commit()
    db.refresh(db_post)
    return db_post


# *Actualizar post — siempre requiere llave
@router.put("/{post_id}", response_model=PostResponse, dependencies=[Depends(require_api_key)])
def update_post(post_id: int, post: PostCreate, db: Session = Depends(get_db)):
    db_post = db.query(Post).filter(Post.id == post_id).first()
    if db_post is None:
        raise HTTPException(status_code=404, detail="Post not found")
    for key, value in post.model_dump(exclude_unset=True).items():
        setattr(db_post, key, value)
    db.commit()
    db.refresh(db_post)
    return db_post


# *Eliminar post — siempre requiere llave
@router.delete("/{post_id}", dependencies=[Depends(require_api_key)])
def delete_post(post_id: int, db: Session = Depends(get_db)):
    db_post = db.query(Post).filter(Post.id == post_id).first()
    if db_post is None:
        raise HTTPException(status_code=404, detail="Post not found")
    db.delete(db_post)
    db.commit()
    return {"message": "Post deleted"}
