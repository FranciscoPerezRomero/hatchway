from datetime import date, datetime
from typing import Any, Optional

from pydantic import BaseModel, ConfigDict

from app.schemas.client import ClientCreate, ClientResponse


class SellifyNegocioCreate(BaseModel):
    """Body de POST /api/sellify/negocios. `client_id`/`nuevo_cliente` y
    `precio_mensual` son locales de Hatchway; el resto de los campos
    (slug, nombre, email_dueno, recompensas o premio/meta_sellos,
    horas_entre_sellos, plan, pagado_hasta, tema, datos_legales) se
    reenvían a Sellify tal cual — ver FASE_C.md sección 2."""

    model_config = ConfigDict(extra="allow")

    client_id: Optional[int] = None
    nuevo_cliente: Optional[ClientCreate] = None
    precio_mensual: float
    email_dueno: Optional[str] = None


class SellifyNegocioVincular(BaseModel):
    slug: str
    client_id: int
    precio_mensual: float


class SellifyNegocioPatch(BaseModel):
    """Body de PATCH /api/sellify/negocios/{slug}. Igual que en create:
    los campos locales se separan, el resto se reenvía a Sellify."""

    model_config = ConfigDict(extra="allow")

    precio_mensual: Optional[float] = None
    notas: Optional[str] = None
    client_id: Optional[int] = None
    email_dueno: Optional[str] = None


class SellifyPagoCreate(BaseModel):
    amount: float
    date: date
    cubre_hasta: date
    metodo: Optional[str] = None
    referencia: Optional[str] = None


class SellifyUsuarioCreate(BaseModel):
    email: str
    rol: str = "cajero"


class SellifyResetPassword(BaseModel):
    email: str
    password: Optional[str] = None


class SellifyUsuarioEmail(BaseModel):
    email: str


class SellifyUsuarioResponse(BaseModel):
    email: str
    rol: str
    activo: bool
    debe_cambiar_password: bool
    created_at: datetime


class SellifyPaymentResponse(BaseModel):
    id: int
    amount: float
    status: str
    date: Optional[date] = None
    cubre_hasta: Optional[date] = None
    metodo: Optional[str] = None
    referencia: Optional[str] = None
    sincronizado: bool
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)


class SellifyNegocioLocal(BaseModel):
    """Lo que Hatchway sabe de un negocio, para fusionar con la respuesta
    (siempre un dict, el contrato de Sellify puede variar) de la API de
    admin de Sellify."""

    id: int
    slug: str
    client: ClientResponse
    precio_mensual: float
    notas: Optional[str] = None
    model_config = ConfigDict(from_attributes=True)
