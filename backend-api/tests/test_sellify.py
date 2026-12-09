"""Fase C.1 — router /api/sellify contra un stub de la API de admin de
Sellify (httpx.MockTransport), ver FASE_C.md sección 3.

Corre contra la base de datos local real — cada test limpia lo que crea.
"""
import json

import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.core.config import settings
from app.database import SessionLocal
from app.models.client import Client
from app.models.sellify_negocio import SellifyNegocio
from app.routers.sellify import MAX_LOGO, MAX_SELLO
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


@pytest.fixture
def test_negocio_row(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-logo", precio_mensual=300)
    db.add(negocio)
    db.commit()
    db.refresh(negocio)
    negocio_id = negocio.id
    db.close()
    yield "_test-logo"
    db = SessionLocal()
    db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
    db.commit()
    db.close()


def _con_logo(logo):
    return {**NEGOCIO_REMOTO, "logo": logo}


def _con_sello(sello):
    return {**NEGOCIO_REMOTO, "sello": sello}


def test_subir_logo_feliz_reenvia_los_mismos_bytes_y_content_type(test_negocio_row):
    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido["content"] = request.content
        recibido["content_type"] = request.headers.get("content-type")
        return httpx.Response(200, json=_con_logo("https://_test-logo.sellos.plicdreft.com/logos/_test-logo/abc123.webp"))

    _override(handler)
    datos = b"\x89PNG\r\n\x1a\nfalso-pero-no-importa-para-el-mock"
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.png", datos, "image/png")},
    )
    assert res.status_code == 200
    assert res.json()["logo"].endswith("abc123.webp")
    assert recibido["content"] == datos
    assert recibido["content_type"] == "image/png"


def test_subir_logo_deduce_tipo_de_la_extension_si_llega_como_octet_stream(test_negocio_row):
    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido["content_type"] = request.headers.get("content-type")
        return httpx.Response(200, json=_con_logo("https://_test-logo.sellos.plicdreft.com/logos/_test-logo/x.webp"))

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.webp", b"contenido-de-prueba", "application/octet-stream")},
    )
    assert res.status_code == 200
    assert recibido["content_type"] == "image/webp"


def test_subir_logo_gif_da_415_local_sin_llamar_a_sellify(test_negocio_row):
    llamado = {"veces": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        llamado["veces"] += 1
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.gif", b"GIF89a", "image/gif")},
    )
    assert res.status_code == 415
    assert res.json()["detail"]["codigo"] == "logo_formato_no_soportado"
    assert llamado["veces"] == 0


def test_subir_logo_muy_grande_da_413_local_sin_llamar_a_sellify(test_negocio_row):
    llamado = {"veces": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        llamado["veces"] += 1
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    datos = b"x" * (MAX_LOGO + 2)
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.png", datos, "image/png")},
    )
    assert res.status_code == 413
    assert res.json()["detail"]["codigo"] == "logo_muy_grande"
    assert llamado["veces"] == 0


def test_subir_logo_invalido_de_sellify_se_reenvia_tal_cual(test_negocio_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(422, json={"detail": {"codigo": "logo_invalido"}})

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.png", b"no-es-una-imagen-real", "image/png")},
    )
    assert res.status_code == 422
    assert res.json()["detail"]["codigo"] == "logo_invalido"


def test_subir_logo_con_sellify_caido_da_502(test_negocio_row):
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("Sellify no responde", request=request)

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        headers=HEADERS_OK,
        files={"archivo": ("logo.png", b"datos", "image/png")},
    )
    assert res.status_code == 502


def test_quitar_logo_devuelve_logo_null(test_negocio_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=_con_logo(None))

    _override(handler)
    res = client.delete("/api/sellify/negocios/_test-logo/logo", headers=HEADERS_OK)
    assert res.status_code == 200
    assert res.json()["logo"] is None


def test_subir_logo_sin_api_key_da_401(test_negocio_row):
    res = client.put(
        "/api/sellify/negocios/_test-logo/logo",
        files={"archivo": ("logo.png", b"datos", "image/png")},
    )
    assert res.status_code == 401


def test_sin_api_key_da_401():
    assert client.get("/api/sellify/negocios").status_code == 401


def test_subir_sello_feliz_reenvia_los_mismos_bytes_y_content_type(test_negocio_row):
    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido["content"] = request.content
        recibido["content_type"] = request.headers.get("content-type")
        return httpx.Response(200, json=_con_sello("https://_test-logo.sellos.plicdreft.com/logos/_test-logo/sello-abc123.webp"))

    _override(handler)
    datos = b"\x89PNG\r\n\x1a\nfalso-pero-no-importa-para-el-mock"
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.png", datos, "image/png")},
    )
    assert res.status_code == 200
    assert res.json()["sello"].endswith("sello-abc123.webp")
    assert recibido["content"] == datos
    assert recibido["content_type"] == "image/png"


def test_subir_sello_deduce_tipo_de_la_extension_si_llega_como_octet_stream(test_negocio_row):
    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido["content_type"] = request.headers.get("content-type")
        return httpx.Response(200, json=_con_sello("https://_test-logo.sellos.plicdreft.com/logos/_test-logo/sello-x.webp"))

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.webp", b"contenido-de-prueba", "application/octet-stream")},
    )
    assert res.status_code == 200
    assert recibido["content_type"] == "image/webp"


def test_subir_sello_jpeg_da_415_local_sin_llamar_a_sellify(test_negocio_row):
    """El sello (a diferencia del logo) no acepta jpeg, solo png/webp."""
    llamado = {"veces": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        llamado["veces"] += 1
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.jpg", b"datos", "image/jpeg")},
    )
    assert res.status_code == 415
    assert res.json()["detail"]["codigo"] == "sello_formato_no_soportado"
    assert llamado["veces"] == 0


def test_subir_sello_muy_grande_da_413_local_sin_llamar_a_sellify(test_negocio_row):
    llamado = {"veces": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        llamado["veces"] += 1
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    datos = b"x" * (MAX_SELLO + 2)
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.png", datos, "image/png")},
    )
    assert res.status_code == 413
    assert res.json()["detail"]["codigo"] == "sello_muy_grande"
    assert llamado["veces"] == 0


def test_subir_sello_rechazado_por_plan_se_reenvia_tal_cual(test_negocio_row):
    """Un negocio Básico intentando poner sello personalizado: 422 requiere_plan."""

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(422, json={"detail": {"codigo": "requiere_plan", "funcion": "sello_personalizado", "plan_minimo": "pro"}})

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.png", b"datos", "image/png")},
    )
    assert res.status_code == 422
    assert res.json()["detail"]["codigo"] == "requiere_plan"
    assert res.json()["detail"]["plan_minimo"] == "pro"


def test_subir_sello_con_sellify_caido_da_502(test_negocio_row):
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("Sellify no responde", request=request)

    _override(handler)
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        headers=HEADERS_OK,
        files={"archivo": ("sello.png", b"datos", "image/png")},
    )
    assert res.status_code == 502


def test_quitar_sello_devuelve_sello_null(test_negocio_row):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=_con_sello(None))

    _override(handler)
    res = client.delete("/api/sellify/negocios/_test-logo/sello", headers=HEADERS_OK)
    assert res.status_code == 200
    assert res.json()["sello"] is None


def test_subir_sello_sin_api_key_da_401(test_negocio_row):
    res = client.put(
        "/api/sellify/negocios/_test-logo/sello",
        files={"archivo": ("sello.png", b"datos", "image/png")},
    )
    assert res.status_code == 401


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
        assert body["negocio"]["email_dueno"] == "lupita@correo.mx"

        db = SessionLocal()
        local = db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-cafeteria").first()
        assert local is not None
        assert local.client_id == test_client_row
        assert local.email_dueno == "lupita@correo.mx"
        db.close()
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-cafeteria").delete()
        db.commit()
        db.close()


def test_alta_con_guardado_local_fallido_igual_devuelve_las_credenciales():
    """Regresión: si el slug ya está ocupado localmente (negocio huérfano de
    un intento anterior), `db.commit()` del guardado local falla — pero la
    contraseña temporal de Sellify no se puede volver a leer, así que la
    respuesta debe traerla igual (antes, un `db.refresh(client)` sobre un
    cliente nuevo nunca comiteado tumbaba la request con un 500)."""
    db = SessionLocal()
    cliente_huerfano = Client(name="_test Cliente Huérfano")
    db.add(cliente_huerfano)
    db.flush()
    huerfano = SellifyNegocio(client_id=cliente_huerfano.id, slug="_test-slug-duplicado", precio_mensual=100, email_dueno="otro@correo.mx")
    db.add(huerfano)
    db.commit()
    db.close()

    def handler(request: httpx.Request) -> httpx.Response:
        remoto = {**NEGOCIO_REMOTO, "slug": "_test-slug-duplicado"}
        return httpx.Response(201, json={"negocio": remoto, "dueno": {"email": "nueva@correo.mx", "password_temporal": "xyz789"}})

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios",
            headers=HEADERS_OK,
            json={
                "nuevo_cliente": {"name": "_test Cliente Nuevo Duplicado"},
                "precio_mensual": 300,
                "slug": "_test-slug-duplicado",
                "nombre": "Negocio duplicado",
                "email_dueno": "nueva@correo.mx",
            },
        )
        assert res.status_code == 201
        body = res.json()
        assert body["dueno"]["password_temporal"] == "xyz789"
        assert body["negocio"]["email_dueno"] == "nueva@correo.mx"
        assert body["negocio"]["client"]["name"] == "_test Cliente Nuevo Duplicado"
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.slug == "_test-slug-duplicado").delete()
        db.query(Client).filter(Client.name.in_(["_test Cliente Huérfano", "_test Cliente Nuevo Duplicado"])).delete(synchronize_session=False)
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


def test_patch_email_dueno_se_guarda_local_y_no_se_reenvia_a_sellify(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-email-dueno", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    llamadas = []

    def handler(request: httpx.Request) -> httpx.Response:
        llamadas.append(request)
        return httpx.Response(200, json=NEGOCIO_REMOTO)

    _override(handler)
    try:
        res = client.patch(
            "/api/sellify/negocios/_test-email-dueno",
            headers=HEADERS_OK,
            json={"email_dueno": "actualizado@correo.mx"},
        )
        assert res.status_code == 200
        assert res.json()["email_dueno"] == "actualizado@correo.mx"
        # Sellify no acepta email_dueno en su PATCH — no debió reenviarse.
        assert len(llamadas) == 1
        assert llamadas[0].method == "GET"

        db = SessionLocal()
        local = db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).first()
        assert local.email_dueno == "actualizado@correo.mx"
        db.close()
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_listar_usuarios_reenvia_la_lista_tal_cual(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    usuarios = [
        {"email": "duena@correo.mx", "rol": "dueno", "activo": True, "debe_cambiar_password": False, "created_at": "2026-12-01T18:00:00-06:00"},
        {"email": "cajero@correo.mx", "rol": "cajero", "activo": True, "debe_cambiar_password": True, "created_at": "2026-12-05T10:00:00-06:00"},
    ]

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/api/admin/v1/negocios/_test-usuarios/usuarios"
        assert request.method == "GET"
        return httpx.Response(200, json=usuarios)

    _override(handler)
    try:
        res = client.get("/api/sellify/negocios/_test-usuarios/usuarios", headers=HEADERS_OK)
        assert res.status_code == 200
        body = res.json()
        assert len(body) == 2
        assert body[0]["email"] == "duena@correo.mx"
        assert body[0]["rol"] == "dueno"
        assert body[1]["debe_cambiar_password"] is True
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_listar_usuarios_404_si_el_negocio_no_esta_vinculado():
    res = client.get("/api/sellify/negocios/_test-no-existe/usuarios", headers=HEADERS_OK)
    assert res.status_code == 404


def test_desactivar_usuario_reenvia_el_correo_y_devuelve_el_usuario(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios-2", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/api/admin/v1/negocios/_test-usuarios-2/usuarios/desactivar"
        assert json.loads(request.content) == {"email": "cajero@correo.mx"}
        return httpx.Response(
            200,
            json={"email": "cajero@correo.mx", "rol": "cajero", "activo": False, "debe_cambiar_password": False, "created_at": "2026-12-05T10:00:00-06:00"},
        )

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/_test-usuarios-2/usuarios/desactivar",
            headers=HEADERS_OK,
            json={"email": "cajero@correo.mx"},
        )
        assert res.status_code == 200
        assert res.json()["activo"] is False
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_desactivar_usuario_ultimo_dueno_se_reenvia_tal_cual(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios-3", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(409, json={"detail": {"codigo": "ultimo_dueno"}})

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/_test-usuarios-3/usuarios/desactivar",
            headers=HEADERS_OK,
            json={"email": "duena@correo.mx"},
        )
        assert res.status_code == 409
        assert res.json()["detail"]["codigo"] == "ultimo_dueno"
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_activar_usuario_reenvia_el_correo(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios-4", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/api/admin/v1/negocios/_test-usuarios-4/usuarios/activar"
        return httpx.Response(
            200,
            json={"email": "cajero@correo.mx", "rol": "cajero", "activo": True, "debe_cambiar_password": False, "created_at": "2026-12-05T10:00:00-06:00"},
        )

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/_test-usuarios-4/usuarios/activar",
            headers=HEADERS_OK,
            json={"email": "cajero@correo.mx"},
        )
        assert res.status_code == 200
        assert res.json()["activo"] is True
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_reset_password_con_password_se_reenvia_y_responde_sin_temporal(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios-5", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido.update(json.loads(request.content))
        return httpx.Response(
            200,
            json={
                "email": "duena@correo.mx",
                "password_temporal": None,
                "usuario": {"email": "duena@correo.mx", "rol": "dueno", "activo": True, "debe_cambiar_password": False, "created_at": "2026-12-01T18:00:00-06:00"},
            },
        )

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/_test-usuarios-5/usuarios/reset-password",
            headers=HEADERS_OK,
            json={"email": "duena@correo.mx", "password": "unaClaveSegura123"},
        )
        assert res.status_code == 200
        assert recibido == {"email": "duena@correo.mx", "password": "unaClaveSegura123"}
        assert res.json()["password_temporal"] is None
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()


def test_reset_password_sin_password_no_manda_el_campo_en_null(test_client_row):
    db = SessionLocal()
    negocio = SellifyNegocio(client_id=test_client_row, slug="_test-usuarios-6", precio_mensual=300)
    db.add(negocio)
    db.commit()
    negocio_id = negocio.id
    db.close()

    recibido = {}

    def handler(request: httpx.Request) -> httpx.Response:
        recibido.update(json.loads(request.content))
        return httpx.Response(
            200,
            json={
                "email": "cajero@correo.mx",
                "password_temporal": "abc123",
                "usuario": {"email": "cajero@correo.mx", "rol": "cajero", "activo": True, "debe_cambiar_password": True, "created_at": "2026-12-01T18:00:00-06:00"},
            },
        )

    _override(handler)
    try:
        res = client.post(
            "/api/sellify/negocios/_test-usuarios-6/usuarios/reset-password",
            headers=HEADERS_OK,
            json={"email": "cajero@correo.mx"},
        )
        assert res.status_code == 200
        assert "password" not in recibido
        assert res.json()["password_temporal"] == "abc123"
    finally:
        db = SessionLocal()
        db.query(SellifyNegocio).filter(SellifyNegocio.id == negocio_id).delete()
        db.commit()
        db.close()
