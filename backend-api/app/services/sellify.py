import logging
from typing import Any, Optional

import httpx

from app.core.config import settings

logger = logging.getLogger("hatchway.sellify")


class SellifyError(Exception):
    """Error ya traducido a lo que la app de escritorio debe mostrar —
    nunca se reenvía un 401 de Sellify tal cual (se confundiría con la API
    key de Hatchway)."""

    def __init__(self, status_code: int, detail: Any):
        self.status_code = status_code
        self.detail = detail
        super().__init__(str(detail))


class SellifyClient:
    """Cliente síncrono hacia la API de admin de Sellify (ver FASE_C.md
    sección 2). `transport` solo se usa en tests, para inyectar un
    httpx.MockTransport que simula las respuestas del contrato."""

    def __init__(self, transport: Optional[httpx.BaseTransport] = None):
        self._client = httpx.Client(
            base_url=settings.sellify_admin_url,
            headers={"Authorization": f"Bearer {settings.sellify_admin_token}"},
            timeout=10.0,
            transport=transport,
        )

    def close(self) -> None:
        self._client.close()

    def _request(self, method: str, path: str, **kwargs) -> Any:
        try:
            resp = self._client.request(method, path, **kwargs)
        except httpx.RequestError:
            raise SellifyError(502, "Sellify no responde")

        if resp.status_code in (401, 503):
            logger.error("Sellify respondió %s en %s %s — revisar SELLIFY_ADMIN_TOKEN", resp.status_code, method, path)
            raise SellifyError(502, "Sellify mal configurado")

        if resp.status_code >= 400:
            try:
                detail = resp.json().get("detail", resp.text)
            except ValueError:
                detail = resp.text
            raise SellifyError(resp.status_code, detail)

        return resp.json() if resp.content else None

    # -- negocios ---------------------------------------------------------
    def salud(self) -> Any:
        return self._request("GET", "/salud")

    def listar_negocios(self) -> list[dict]:
        return self._request("GET", "/negocios")

    def obtener_negocio(self, slug: str) -> dict:
        return self._request("GET", f"/negocios/{slug}")

    def crear_negocio(self, data: dict) -> dict:
        return self._request("POST", "/negocios", json=data)

    def actualizar_negocio(self, slug: str, data: dict) -> dict:
        return self._request("PATCH", f"/negocios/{slug}", json=data)

    def registrar_pago(self, slug: str, data: dict) -> dict:
        return self._request("POST", f"/negocios/{slug}/pago", json=data)

    def activar_negocio(self, slug: str) -> dict:
        return self._request("POST", f"/negocios/{slug}/activar")

    def desactivar_negocio(self, slug: str) -> dict:
        return self._request("POST", f"/negocios/{slug}/desactivar")

    def crear_usuario(self, slug: str, data: dict) -> dict:
        return self._request("POST", f"/negocios/{slug}/usuarios", json=data)

    def resetear_password(self, slug: str, data: dict) -> dict:
        return self._request("POST", f"/negocios/{slug}/usuarios/reset-password", json=data)

    def listar_usuarios(self, slug: str) -> list[dict]:
        return self._request("GET", f"/negocios/{slug}/usuarios")

    def desactivar_usuario(self, slug: str, email: str) -> dict:
        return self._request("POST", f"/negocios/{slug}/usuarios/desactivar", json={"email": email})

    def activar_usuario(self, slug: str, email: str) -> dict:
        return self._request("POST", f"/negocios/{slug}/usuarios/activar", json={"email": email})

    def emitir_certificado(self, slug: str) -> dict:
        return self._request("POST", f"/negocios/{slug}/certificado")

    def subir_logo(self, slug: str, datos: bytes, content_type: str) -> dict:
        # content= (no json= ni files=): el header de abajo sobrescribe el
        # Content-Type por defecto del cliente solo para esta petición.
        return self._request(
            "PUT", f"/negocios/{slug}/logo", content=datos, headers={"Content-Type": content_type}, timeout=30
        )

    def borrar_logo(self, slug: str) -> dict:
        return self._request("DELETE", f"/negocios/{slug}/logo")

    def subir_sello(self, slug: str, datos: bytes, content_type: str) -> dict:
        return self._request(
            "PUT", f"/negocios/{slug}/sello", content=datos, headers={"Content-Type": content_type}, timeout=30
        )

    def borrar_sello(self, slug: str) -> dict:
        return self._request("DELETE", f"/negocios/{slug}/sello")


def get_sellify_client() -> SellifyClient:
    return SellifyClient()
