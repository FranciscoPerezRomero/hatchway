from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import Optional
from app.database import get_db
from app.models.project import Project
from app.schemas.project import ProjectCreate, ProjectResponse, ProjectPublic, AdjacentResponse, AdjacentProject
from app.core.auth import require_api_key, optional_api_key

router = APIRouter(prefix="/api/projects", tags=["projects"])


# *Listado — sin llave: solo publicados, schema público (sin client_id ni
# requirements). Con llave válida: todo, como antes (admin).
@router.get("/")
def get_projects(
    is_published: Optional[bool] = Query(None),
    is_featured: Optional[bool] = Query(None),
    project_type: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    authorized: bool = Depends(optional_api_key),
):
    query = db.query(Project)
    if authorized:
        if is_published is not None:
            query = query.filter(Project.is_published == is_published)
    else:
        query = query.filter(Project.is_published == True)
    if is_featured is not None:
        query = query.filter(Project.is_featured == is_featured)
    if project_type:
        query = query.filter(Project.project_type == project_type)
    projects = query.order_by(Project.order.asc()).all()
    if authorized:
        return [ProjectResponse.model_validate(p) for p in projects]
    return [ProjectPublic.model_validate(p) for p in projects]


# *Proyectos adyacentes para navegación prev/next — antes de /{project_id}
@router.get("/slug/{slug}/adjacent", response_model=AdjacentResponse)
def get_adjacent_projects(slug: str, db: Session = Depends(get_db)):
    current = (
        db.query(Project)
        .filter(Project.slug == slug, Project.is_published == True)
        .first()
    )
    if current is None:
        raise HTTPException(status_code=404, detail="Project not found")

    prev_project = (
        db.query(Project)
        .filter(Project.is_published == True, Project.order < current.order)
        .order_by(Project.order.desc())
        .first()
    )
    next_project = (
        db.query(Project)
        .filter(Project.is_published == True, Project.order > current.order)
        .order_by(Project.order.asc())
        .first()
    )

    return AdjacentResponse(
        prev=AdjacentProject(title=prev_project.title, slug=prev_project.slug) if prev_project else None,
        next=AdjacentProject(title=next_project.title, slug=next_project.slug) if next_project else None,
    )


# *Obtener proyecto por slug — antes de /{project_id}. Sin llave: 404 si no
# está publicado (no revela que existe un borrador con ese slug).
@router.get("/slug/{slug}")
def get_project_by_slug(slug: str, db: Session = Depends(get_db), authorized: bool = Depends(optional_api_key)):
    project = db.query(Project).filter(Project.slug == slug).first()
    if project is None or (not authorized and not project.is_published):
        raise HTTPException(status_code=404, detail="Project not found")
    if authorized:
        return ProjectResponse.model_validate(project)
    return ProjectPublic.model_validate(project)


# *Obtener proyecto por ID — siempre requiere llave (vista de administración)
@router.get("/{project_id}", response_model=ProjectResponse, dependencies=[Depends(require_api_key)])
def get_project(project_id: int, db: Session = Depends(get_db)):
    project = db.query(Project).filter(Project.id == project_id).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Project not found")
    return project


# *Crear proyecto — siempre requiere llave
@router.post("/", response_model=ProjectResponse, dependencies=[Depends(require_api_key)])
def create_project(project: ProjectCreate, db: Session = Depends(get_db)):
    existing = db.query(Project).filter(Project.slug == project.slug).first()
    if existing:
        raise HTTPException(status_code=409, detail="Slug already exists")
    db_project = Project(**project.model_dump())
    db.add(db_project)
    db.commit()
    db.refresh(db_project)
    return db_project


# *Actualizar proyecto — siempre requiere llave
@router.put("/{project_id}", response_model=ProjectResponse, dependencies=[Depends(require_api_key)])
def update_project(project_id: int, project: ProjectCreate, db: Session = Depends(get_db)):
    db_project = db.query(Project).filter(Project.id == project_id).first()
    if db_project is None:
        raise HTTPException(status_code=404, detail="Project not found")
    for key, value in project.model_dump(exclude_unset=True).items():
        setattr(db_project, key, value)
    db.commit()
    db.refresh(db_project)
    return db_project


# *Eliminar proyecto — siempre requiere llave
@router.delete("/{project_id}", dependencies=[Depends(require_api_key)])
def delete_project(project_id: int, db: Session = Depends(get_db)):
    db_project = db.query(Project).filter(Project.id == project_id).first()
    if db_project is None:
        raise HTTPException(status_code=404, detail="Project not found")
    db.delete(db_project)
    db.commit()
    return {"message": "Project deleted"}
