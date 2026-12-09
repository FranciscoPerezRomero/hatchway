from pydantic import BaseModel, ConfigDict
from datetime import date, datetime
from typing import Optional, Literal


class PaymentBase(BaseModel):
    client_id: int
    project_id: Optional[int] = None
    sellify_negocio_id: Optional[int] = None
    label: Optional[str] = None
    amount: float
    status: Literal["pagado", "pendiente"] = "pendiente"
    date: Optional[date] = None


class PaymentCreate(PaymentBase):
    pass


class PaymentResponse(PaymentBase):
    id: int
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)
