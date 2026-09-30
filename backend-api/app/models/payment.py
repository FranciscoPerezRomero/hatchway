from sqlalchemy import Column, Integer, String, Date, DateTime, ForeignKey, Enum, Numeric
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
