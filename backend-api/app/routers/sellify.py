import logging
from calendar import monthrange
from datetime import date
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from sqlalchemy.orm import Session

from app.core.auth import require_api_key
from app.database import get_db
from app.models.client import Client
from app.models.payment import Payment
from app.models.sellify_negocio import SellifyNegocio
from app.schemas.client import ClientResponse
from app.schemas.sellify import (
    SellifyNegocioCreate,
    SellifyNegocioPatch,
    SellifyNegocioVincular,
    SellifyPagoCreate,
    SellifyResetPassword,
    SellifyUsuarioCreate,
    SellifyUsuarioEmail,
    SellifyUsuarioResponse,
)
from app.services.sellify import SellifyClient, SellifyError, get_sellify_client

logger = logging.getLogger("hatchway.sellify")

router = APIRouter(prefix="/api/sellify", tags=["sellify"], dependencies=[Depends(require_api_key)])

_MESES = [
    "enero", "febrero", "marzo", "abril", "mayo", "junio",
    "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre",
]

_TIPOS_LOGO = {"image/png", "image/jpeg", "image/webp"}
_EXT_A_TIPO = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp"}
MAX_LOGO = 2 * 1024 * 1024

_TIPOS_SELLO = {"image/png", "image/webp"}
MAX_SELLO = 1 * 1024 * 1024


def _tipo_logo(archivo: UploadFile) -> str:
    """415 local (sin llamar a Sellify) si el tipo no es png/jpeg/webp — ni
    por Content-Type ni por extensión cuando llega como octet-stream."""
    tipo = archivo.content_type
    if not tipo or tipo == "application/octet-stream":
        tipo = _EXT_A_TIPO.get(Path(archivo.filename or "").suffix.lower())
    if tipo not in _TIPOS_LOGO:
        raise HTTPException(status_code=415, detail={"codigo": "logo_formato_no_soportado"})
    return tipo


def _tipo_sello(archivo: UploadFile) -> str:
    """Igual que _tipo_logo pero el sello solo acepta png/webp (contrato v1.4)."""
    tipo = archivo.content_type
    if not tipo or tipo == "application/octet-stream":
        tipo = _EXT_A_TIPO.get(Path(archivo.filename or "").suffix.lower())
    if tipo not in _TIPOS_SELLO:
        raise HTTPException(status_code=415, detail={"codigo": "sello_formato_no_soportado"})
    return tipo


def _etiqueta_pago(fecha: date) -> str:
    return f"Sellito – {_MESES[fecha.month - 1]} {fecha.year}"


def _sellify_fields(body, *, extra_exclude: frozenset[str] = frozenset()) -> dict:
    """Separa lo que se reenvía a Sellify de los campos locales de Hatchway.
    `email_dueno` se reenvía en la creación (Sellify lo requiere), pero no en
    el PATCH (Sellify no lo acepta ahí) — ver `actualizar_negocio`."""
    local_keys = {"client_id", "nuevo_cliente", "precio_mensual", "notas"} | extra_exclude
    return body.model_dump(exclude=local_keys, exclude_none=True)


def _get_local_negocio(db: Session, slug: str) -> SellifyNegocio:
    negocio = db.query(SellifyNegocio).filter(SellifyNegocio.slug == slug).first()
    if negocio is None:
        raise HTTPException(status_code=404, detail="Negocio no vinculado en Hatchway")
    return negocio


def _merge(remoto: dict, local: SellifyNegocio, db: Session) -> dict:
    client = db.query(Client).filter(Client.id == local.client_id).first()
    return {
        **remoto,
        "client": ClientResponse.model_validate(client).model_dump(mode="json"),
        "precio_mensual": float(local.precio_mensual),
        "notas": local.notas,
        "email_dueno": local.email_dueno,
    }


@router.get("/negocios")
def listar_negocios(db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    locales = db.query(SellifyNegocio).all()
    if not locales:
        return []
    try:
        remotos = {n["slug"]: n for n in sellify.listar_negocios()}
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)

    negocios = []
    for local in locales:
        remoto = remotos.get(local.slug)
        if remoto is None:
            logger.warning("El negocio local '%s' ya no existe en Sellify", local.slug)
            continue
        negocios.append(_merge(remoto, local, db))
    return negocios


@router.get("/negocios/{slug}")
def obtener_negocio(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.obtener_negocio(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)

    pagos = db.query(Payment).filter(Payment.sellify_negocio_id == local.id).order_by(Payment.created_at.desc()).all()
    data = _merge(remoto, local, db)
    data["pagos"] = [
        {
            "id": p.id,
            "amount": float(p.amount),
            "status": p.status,
            "date": p.date,
            "cubre_hasta": p.cubre_hasta,
            "metodo": p.metodo,
            "referencia": p.referencia,
            "sincronizado": p.sincronizado,
            "created_at": p.created_at,
        }
        for p in pagos
    ]
    return data


@router.post("/negocios", status_code=201)
def crear_negocio(
    body: SellifyNegocioCreate,
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    if body.client_id is not None:
        client = db.query(Client).filter(Client.id == body.client_id).first()
        if client is None:
            raise HTTPException(status_code=404, detail="Client not found")
    elif body.nuevo_cliente is not None:
        client = Client(**body.nuevo_cliente.model_dump())
        db.add(client)
        db.flush()
    else:
        raise HTTPException(status_code=422, detail="Se requiere client_id o nuevo_cliente")

    # Se calcula ya (client.id/created_at ya están poblados tras el flush,
    # sin necesitar un refresh de DB) para que la respuesta con las
    # credenciales nunca dependa de que el guardado local más abajo tenga
    # éxito — esa contraseña temporal no se puede volver a leer si se pierde.
    client_data = ClientResponse.model_validate(client).model_dump(mode="json")

    try:
        resultado = sellify.crear_negocio(_sellify_fields(body))
    except SellifyError as e:
        db.rollback()
        raise HTTPException(status_code=e.status_code, detail=e.detail)

    negocio_remoto = resultado["negocio"]
    local = SellifyNegocio(client_id=client.id, slug=negocio_remoto["slug"], precio_mensual=body.precio_mensual, email_dueno=body.email_dueno)
    db.add(local)
    try:
        db.commit()
    except Exception:
        # El negocio ya existe en Sellify aunque la escritura local falle —
        # las credenciales no se pueden recuperar después, así que se
        # devuelven igual. Un reintento daría 409 slug_ocupado; la app debe
        # ofrecer entonces "vincular negocio existente" (ver FASE_C.md).
        db.rollback()
        logger.error("Negocio '%s' creado en Sellify pero falló el guardado local", negocio_remoto["slug"], exc_info=True)

    return {
        "negocio": {**negocio_remoto, "client": client_data, "precio_mensual": body.precio_mensual, "notas": None, "email_dueno": body.email_dueno},
        "dueno": resultado["dueno"],
    }


@router.post("/negocios/vincular", status_code=201)
def vincular_negocio(
    body: SellifyNegocioVincular,
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    existente = db.query(SellifyNegocio).filter(SellifyNegocio.slug == body.slug).first()
    if existente is not None:
        raise HTTPException(status_code=409, detail="El negocio ya está vinculado en Hatchway")

    client = db.query(Client).filter(Client.id == body.client_id).first()
    if client is None:
        raise HTTPException(status_code=404, detail="Client not found")

    try:
        remoto = sellify.obtener_negocio(body.slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)

    local = SellifyNegocio(client_id=client.id, slug=body.slug, precio_mensual=body.precio_mensual)
    db.add(local)
    db.commit()
    return _merge(remoto, local, db)


@router.patch("/negocios/{slug}")
def actualizar_negocio(
    slug: str,
    body: SellifyNegocioPatch,
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    local = _get_local_negocio(db, slug)

    sellify_fields = _sellify_fields(body, extra_exclude=frozenset({"email_dueno"}))
    remoto = None
    if sellify_fields:
        try:
            remoto = sellify.actualizar_negocio(slug, sellify_fields)
        except SellifyError as e:
            raise HTTPException(status_code=e.status_code, detail=e.detail)

    if body.precio_mensual is not None:
        local.precio_mensual = body.precio_mensual
    if body.notas is not None:
        local.notas = body.notas
    if body.email_dueno is not None:
        local.email_dueno = body.email_dueno
    if body.client_id is not None:
        if db.query(Client).filter(Client.id == body.client_id).first() is None:
            raise HTTPException(status_code=404, detail="Client not found")
        local.client_id = body.client_id
    db.commit()

    if remoto is None:
        try:
            remoto = sellify.obtener_negocio(slug)
        except SellifyError as e:
            raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.post("/negocios/{slug}/pagos", status_code=201)
def registrar_pago(
    slug: str,
    body: SellifyPagoCreate,
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    local = _get_local_negocio(db, slug)

    payment = Payment(
        client_id=local.client_id,
        sellify_negocio_id=local.id,
        label=_etiqueta_pago(body.date),
        amount=body.amount,
        status="pagado",
        date=body.date,
        cubre_hasta=body.cubre_hasta,
        metodo=body.metodo,
        referencia=body.referencia,
        sincronizado=True,
    )
    db.add(payment)
    db.commit()
    db.refresh(payment)

    try:
        sellify.registrar_pago(slug, {"pagado_hasta": body.cubre_hasta.isoformat(), "referencia": f"hatchway-payment-{payment.id}"})
    except SellifyError as e:
        payment.sincronizado = False
        db.commit()
        return {
            "payment_id": payment.id,
            "sincronizado": False,
            "aviso": f"El pago se guardó en Hatchway pero Sellify no respondió ({e.detail}). Usa reintentar sincronización.",
        }

    return {"payment_id": payment.id, "sincronizado": True}


@router.post("/pagos/{payment_id}/sincronizar")
def sincronizar_pago(payment_id: int, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    payment = db.query(Payment).filter(Payment.id == payment_id, Payment.sellify_negocio_id.isnot(None)).first()
    if payment is None:
        raise HTTPException(status_code=404, detail="Pago no encontrado")
    if payment.sincronizado:
        return {"payment_id": payment.id, "sincronizado": True}

    local = db.query(SellifyNegocio).filter(SellifyNegocio.id == payment.sellify_negocio_id).first()
    try:
        sellify.registrar_pago(local.slug, {"pagado_hasta": payment.cubre_hasta.isoformat(), "referencia": f"hatchway-payment-{payment.id}"})
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)

    payment.sincronizado = True
    db.commit()
    return {"payment_id": payment.id, "sincronizado": True}


@router.post("/negocios/{slug}/activar")
def activar_negocio(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.activar_negocio(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.post("/negocios/{slug}/desactivar")
def desactivar_negocio(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.desactivar_negocio(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.post("/negocios/{slug}/usuarios", status_code=201)
def crear_usuario(slug: str, body: SellifyUsuarioCreate, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    _get_local_negocio(db, slug)
    try:
        return sellify.crear_usuario(slug, body.model_dump())
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)


@router.post("/negocios/{slug}/usuarios/reset-password")
def resetear_password(slug: str, body: SellifyResetPassword, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    _get_local_negocio(db, slug)
    try:
        return sellify.resetear_password(slug, body.model_dump(exclude_none=True))
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)


@router.get("/negocios/{slug}/usuarios", response_model=list[SellifyUsuarioResponse])
def listar_usuarios(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    _get_local_negocio(db, slug)
    try:
        return sellify.listar_usuarios(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)


@router.post("/negocios/{slug}/usuarios/desactivar", response_model=SellifyUsuarioResponse)
def desactivar_usuario(slug: str, body: SellifyUsuarioEmail, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    _get_local_negocio(db, slug)
    try:
        return sellify.desactivar_usuario(slug, body.email)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)


@router.post("/negocios/{slug}/usuarios/activar", response_model=SellifyUsuarioResponse)
def activar_usuario(slug: str, body: SellifyUsuarioEmail, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    _get_local_negocio(db, slug)
    try:
        return sellify.activar_usuario(slug, body.email)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)


@router.post("/negocios/{slug}/certificado", status_code=202)
def emitir_certificado(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.emitir_certificado(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.put("/negocios/{slug}/logo")
def subir_logo(
    slug: str,
    archivo: UploadFile = File(...),
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    local = _get_local_negocio(db, slug)
    tipo = _tipo_logo(archivo)
    datos = archivo.file.read(MAX_LOGO + 1)
    if len(datos) > MAX_LOGO:
        raise HTTPException(status_code=413, detail={"codigo": "logo_muy_grande"})
    try:
        remoto = sellify.subir_logo(slug, datos, tipo)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.delete("/negocios/{slug}/logo")
def quitar_logo(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.borrar_logo(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.put("/negocios/{slug}/sello")
def subir_sello(
    slug: str,
    archivo: UploadFile = File(...),
    db: Session = Depends(get_db),
    sellify: SellifyClient = Depends(get_sellify_client),
):
    local = _get_local_negocio(db, slug)
    tipo = _tipo_sello(archivo)
    datos = archivo.file.read(MAX_SELLO + 1)
    if len(datos) > MAX_SELLO:
        raise HTTPException(status_code=413, detail={"codigo": "sello_muy_grande"})
    try:
        remoto = sellify.subir_sello(slug, datos, tipo)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


@router.delete("/negocios/{slug}/sello")
def quitar_sello(slug: str, db: Session = Depends(get_db), sellify: SellifyClient = Depends(get_sellify_client)):
    local = _get_local_negocio(db, slug)
    try:
        remoto = sellify.borrar_sello(slug)
    except SellifyError as e:
        raise HTTPException(status_code=e.status_code, detail=e.detail)
    return _merge(remoto, local, db)


def _mas_un_mes(d: date) -> date:
    year = d.year + (d.month // 12)
    month = d.month % 12 + 1
    day = min(d.day, monthrange(year, month)[1])
    return date(year, month, day)


def sugerir_cubre_hasta(pagado_hasta: date | None, hoy: date | None = None) -> date:
    """`max(pagado_hasta actual, hoy) + 1 mes` (mismo día del mes
    siguiente) — ver FASE_C.md sección 3."""
    hoy = hoy or date.today()
    base = max(pagado_hasta, hoy) if pagado_hasta else hoy
    return _mas_un_mes(base)
