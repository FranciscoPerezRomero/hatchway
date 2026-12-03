from sqlalchemy import Column, Integer, String, Date, DateTime, ForeignKey, Enum, Numeric, Boolean
from datetime import datetime, timezone
from app.database import Base


class Payment(Base):
    __tablename__ = "payments"

    id = Column(Integer, primary_key=True, autoincrement=True)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc))

    # *Un pago siempre pertenece a un cliente; opcionalmente a uno de sus
    # proyectos (pago general del cliente vs. pago de un proyecto puntual).
    client_id = Column(Integer, ForeignKey("clients.id", ondelete="CASCADE"), nullable=False)
    project_id = Column(Integer, ForeignKey("projects.id", ondelete="SET NULL"), nullable=True)

    label = Column(String, nullable=True)
    amount = Column(Numeric(10, 2), nullable=False)
    status = Column(
        Enum("pagado", "pendiente", name="payment_status_enum"),
        nullable=False,
        default="pendiente",
    )
    date = Column(Date, nullable=True)

    # *Pagos del módulo "Sellos" (Sellito) — ver FASE_C.md sección 3.
    sellify_negocio_id = Column(Integer, ForeignKey("sellify_negocios.id", ondelete="SET NULL"), nullable=True)
    cubre_hasta = Column(Date, nullable=True)
    metodo = Column(Enum("transferencia", "efectivo", "otro", name="payment_metodo_enum"), nullable=True)
    referencia = Column(String, nullable=True)
    # False si Sellify no respondió al registrar el pago (ver SellifyClient) —
    # la app debe ofrecer reintentar vía POST /pagos/{id}/sincronizar.
    sincronizado = Column(Boolean, nullable=False, default=True)
