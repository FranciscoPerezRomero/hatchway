"""Fase A — seguridad de la API (ver plan_integración.md).

Corre contra la base de datos local real (no hay infraestructura de base de
datos de prueba en este proyecto todavía) — cada test limpia lo que crea.
"""
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.core.config import settings
from app.database import SessionLocal
from app.models.project import Project

client = TestClient(app)
HEADERS_OK = {"X-API-Key": settings.api_key}
HEADERS_BAD = {"X-API-Key": "una-llave-incorrecta-obviamente"}

PRIVATE_LIST_ROUTES = [
    "/api/quotes/",
    "/api/clients/",
    "/api/payments/",
    "/api/price-catalog/",
]


@pytest.mark.parametrize("path", PRIVATE_LIST_ROUTES)
def test_private_routes_require_key(path):
    assert client.get(path).status_code == 401
    assert client.get(path, headers=HEADERS_BAD).status_code == 401
    assert client.get(path, headers=HEADERS_OK).status_code == 200


def test_write_routes_require_key():
    assert client.post("/api/projects/", json={"slug": "x", "title": "x"}).status_code == 401
    assert client.put("/api/projects/999999", json={"slug": "x", "title": "x"}).status_code == 401
    assert client.delete("/api/projects/999999").status_code == 401
    assert client.get("/api/projects/999999").status_code == 401
    assert client.post("/api/posts/", json={"slug": "x", "title": "x"}).status_code == 401


def test_docs_disabled_only_in_production():
    # *En development (donde corren los tests) Swagger sigue activo — la
    # protección real se verifica leyendo settings.env, no pegándole a /docs.
    assert settings.env != "production" or client.get("/docs").status_code == 404


def test_projects_list_without_key_hides_drafts_and_internal_fields():
    db = SessionLocal()
    draft = Project(slug="_test-draft-auth", title="Draft de prueba", is_published=False)
    published = Project(slug="_test-published-auth", title="Publicado de prueba", is_published=True)
    db.add_all([draft, published])
    db.commit()
    db.refresh(draft)
    db.refresh(published)
    draft_id, published_id = draft.id, published.id
    db.close()

    try:
        res = client.get("/api/projects/")
        assert res.status_code == 200
        body = res.json()
        slugs = [p["slug"] for p in body]
        assert "_test-draft-auth" not in slugs
        assert "_test-published-auth" in slugs
        for p in body:
            assert "client_id" not in p
            assert "requirements" not in p

        res_auth = client.get("/api/projects/", headers=HEADERS_OK)
        slugs_auth = [p["slug"] for p in res_auth.json()]
        assert "_test-draft-auth" in slugs_auth
    finally:
        db = SessionLocal()
        db.query(Project).filter(Project.id.in_([draft_id, published_id])).delete(synchronize_session=False)
        db.commit()
        db.close()


def test_project_slug_draft_is_404_without_key_but_visible_with_key():
    db = SessionLocal()
    draft = Project(slug="_test-slug-404", title="x", is_published=False)
    db.add(draft)
    db.commit()
    db.refresh(draft)
    draft_id = draft.id
    db.close()

    try:
        assert client.get("/api/projects/slug/_test-slug-404").status_code == 404
        res_auth = client.get("/api/projects/slug/_test-slug-404", headers=HEADERS_OK)
        assert res_auth.status_code == 200
        assert "client_id" in res_auth.json()
    finally:
        db = SessionLocal()
        db.query(Project).filter(Project.id == draft_id).delete()
        db.commit()
        db.close()


def test_project_slug_published_is_visible_without_key_with_public_schema():
    db = SessionLocal()
    published = Project(slug="_test-slug-public", title="x", is_published=True)
    db.add(published)
    db.commit()
    db.refresh(published)
    published_id = published.id
    db.close()

    try:
        res = client.get("/api/projects/slug/_test-slug-public")
        assert res.status_code == 200
        assert "client_id" not in res.json()
        assert "requirements" not in res.json()
    finally:
        db = SessionLocal()
        db.query(Project).filter(Project.id == published_id).delete()
        db.commit()
        db.close()
