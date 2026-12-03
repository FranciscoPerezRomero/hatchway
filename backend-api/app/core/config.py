from pydantic_settings import BaseSettings, SettingsConfigDict

# *Usamos pydantic (Valida y traduce a objeto python)
class Settings(BaseSettings):
    database_url: str
    cloudinary_cloud_name: str
    cloudinary_api_key: str
    cloudinary_api_secret: str
    api_key: str
    env: str = "development"
    # *Fase C — admin API de Sellify. Valores por defecto para que Hatchway
    # siga funcionando mientras la Fase B no esté desplegada (ver
    # FASE_C.md); SellifyClient traduce cualquier fallo de conexión a 502.
    sellify_admin_url: str = "http://127.0.0.1:8050/api/admin/v1"
    sellify_admin_token: str = ""
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8")


settings = Settings()