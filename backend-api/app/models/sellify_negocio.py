from sqlalchemy import Column, Integer, String, Text, Numeric, DateTime, ForeignKey
from datetime import datetime, timezone
from app.database import Base


class SellifyNegocio(Base):
    """Vínculo local entre un negocio de Sellify (identificado por su slug)
    y un cliente de Hatchway. Solo guarda lo comercial — estado, vencimiento,
    plan, recompensas y métricas viven en Sellify y se leen en vivo (ver
    FASE_C.md sección 3)."""

    __tablename__ = "sellify_negocios"

    id = Column(Integer, primary_key=True, autoincrement=True)
    client_id = Column(Integer, ForeignKey("clients.id", ondelete="RESTRICT"), nullable=False)
    slug = Column(String, unique=True, nullable=False)
    precio_mensual = Column(Numeric(10, 2), nullable=False)
    notas = Column(Text, nullable=True)
    email_dueno = Column(String, nullable=True)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc))
