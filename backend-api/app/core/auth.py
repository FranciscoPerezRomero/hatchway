import secrets
from fastapi import Header, HTTPException
from app.core.config import settings


def require_api_key(x_api_key: str | None = Header(default=None)) -> None:
    """Protege rutas privadas — toda la API salvo la lectura pública de
    projects/posts que consume el portafolio."""
    if not x_api_key or not secrets.compare_digest(x_api_key, settings.api_key):
        raise HTTPException(status_code=401, detail="API key inválida")


def optional_api_key(x_api_key: str | None = Header(default=None)) -> bool:
    """Para rutas con dos comportamientos (ver projects/posts): True si viene
    una llave válida, False si no — nunca lanza 401."""
    return bool(x_api_key) and secrets.compare_digest(x_api_key, settings.api_key)
