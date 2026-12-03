"""Fase C.1 — router /api/sellify contra un stub de la API de admin de
Sellify (httpx.MockTransport), ver FASE_C.md sección 3.

Corre contra la base de datos local real — cada test limpia lo que crea.
"""
import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.core.config import settings
from app.database import SessionLocal
from app.models.client import Client
from app.models.sellify_negocio import SellifyNegocio
from app.services.sellify import SellifyClient, get_sellify_client

HEADERS_OK = {"X-API-Key": settings.api_key}

NEGOCIO_REMOTO = {
    "id": 7,
    "slug": "_test-cafeteria",
    "nombre": "Cafetería de prueba",
    "url": "https://_test-cafeteria.sellos.plicdreft.com",
    "plan": "basico",
    "activo": True,
    "pagado_hasta": "2027-01-01",
    "estado": "al_dia",
    "recompensas": [{"sellos": 10, "premio": "1 refresco"}],
    "horas_entre_sellos": 4,
    "tema": {},
    "datos_legales": {},
    "certificado": "listo",
    "es_demo": False,
    "created_at": "2026-12-01T18:00:00-06:00",
    "metricas": {"clientes": 0, "sellos_30d": 0, "canjes_30d": 0},
}


def _override(handler):
    def make_client():
        return SellifyClient(transport=httpx.MockTransport(handler))

    app.dependency_overrides[get_sellify_client] = make_client


@pytest.fixture(autouse=True)
def _cleanup_overrides():
    yield
    app.dependency_overrides.pop(get_sellify_client, None)


@pytest.fixture
def test_client_row():
    db = SessionLocal()
    client = Client(name="_test Sellify Client")
    db.add(client)
    db.commit()
    db.refresh(client)
    client_id = client.id
    db.close()
    yield client_id
    db = SessionLocal()
    db.query(SellifyNegocio).filter(SellifyNegocio.client_id == client_id).delete()
    db.query(Client).filter(Client.id == client_id).delete()
    db.commit()
    db.close()


client = TestClient(app)


def test_sin_api_key_da_401():
    assert client.get("/api/sellify/negocios").status_code == 401


def test_alta_feliz_con_recompensas(test_client_row):
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/api/admin/v1/negocios"
        body = httpx.Response(201, json={"negocio": NEGOCIO_REMOTO, "dueno": {"email": "lupita@correo.mx", "password_temporal": "abc123"}})
        return body

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios",
            headers=HEADERS_OK,
            json={
                "client_id": test_client_row,
                "precio_mensual": 300,
                "slug": "_test-cafeteria",
                "nombre": "Cafetería de prueba",
                "email_dueno": "lupita@correo.mx",
                "recompensas": [{"sellos": 10, "premio": "1 refresco"}],
            },
        )
        assert res.status_code == 201
        body = res.json()
        assert body["dueno"]["password_temporal"] == "abc123"
        assert body["negocio"]["slug"] == "_test-cafeteria"
        assert body["negocio"]["precio_mensual"] == 300

        db = SessionLocal()
        local = db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-cafeteria").first()
        assert local is not None
        assert local.client_id == test_client_row
        db.close()
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-cafeteria").delete()
        db.commit()
        db.close()


def test_alta_con_slug_ocupado_permite_vincular(test_client_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(409, json={"detail": {"codigo": "slug_ocupado"}})

    _override(handler)
    res = client.post(
        "/api/sellify/negocios",
        headers=HEADERS_OK,
        json={"client_id": test_client_row, "precio_mensual": 300, "slug": "demo", "nombre": "x", "email_dueno": "x@x.com"},
    )
    assert res.status_code == 409
    assert res.json()["detail"]["codigo"] == "slug_ocupado"


def test_alta_con_recompensas_invalidas_reenvia_422(test_client_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(422, json={"detail": {"codigo": "datos_invalidos", "campos": ["recompensas"]}})

    _override(handler)
    res = client.post(
        "/api/sellify/negocios",
        headers=HEADERS_OK,
        json={"client_id": test_client_row, "precio_mensual": 300, "slug": "_test-x", "nombre": "x", "email_dueno": "x@x.com", "recompensas": []},
    )
    assert res.status_code == 422
    assert res.json()["detail"]["codigo"] == "datos_invalidos"


def test_sellify_responde_401_se_traduce_a_502_mal_configurado(test_client_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(401, json={"detail": {"codigo": "token_invalido"}})

    _override(handler)
    res = client.post(
        "/api/sellify/negocios",
        headers=HEADERS_OK,
        json={"client_id": test_client_row, "precio_mensual": 300, "slug": "_test-x", "nombre": "x", "email_dueno": "x@x.com"},
    )
    assert res.status_code == 502
    assert "mal configurado" in res.json()["detail"]


def test_pago_con_sellify_caido_queda_no_sincronizado_y_el_reintento_lo_sincroniza(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-pago", precio_mensual=300)
    db.add(negocio)
    db.commit()
    db.refresh(negocio)
    negocio_id = negocio.id
    db.close()

    try:
        def handler_caido(request: httpx.Request) -> httpx.Response:
            raise httpx.ConnectError("Sellify no responde", request=request)

        _override(handler_caido)
        res = client.post(
            "/api/sellify/negocios/_test-pago/pagos",
            headers=HEADERS_OK,
            json={"amount": 300, "date": "2026-12-02", "cubre_hasta": "2027-01-02", "metodo": "transferencia"},
        )
        assert res.status_code == 201
        body = res.json()
        assert body["sincronizado"] is False
        payment_id = body["payment_id"]

        def handler_ok(request: httpx.Request) -> httpx.Response:
            return httpx.Response(200, json=NEGOCIO_REMOTO)

        _override(handler_ok)
        res2 = client.post(f"/api/sellify/pagos/{payment_id}/sincronizar", headers=HEADERS_OK)
        assert res2.status_code == 200
        assert res2.json()["sincronizado"] is True
    finally:
        from app.models.payment import Payment

        db = SessionLocal()
        db.query(Payment).filter(Payment.sellify_negocio_id == negocio_id).delete()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_vincular_negocio_existente(test_client_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/vincular",
            headers=HEADERS_OK,
            json={"slug": "_test-cafeteria", "client_id": test_client_row, "precio_mensual": 250},
        )
        assert res.status_code == 201
        assert res.json()["precio_mensual"] == 250
        assert res.json()["client"]["id"] == test_client_row
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-cafeteria").delete()
        db.commit()
        db.close()
