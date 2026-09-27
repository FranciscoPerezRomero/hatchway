from sqlalchemy import Column, Integer, String, Boolean, Numeric
from sqlalchemy.dialects.postgresql import ARRAY
from app.database import Base


class PriceCatalogItem(Base):
    __tablename__ = "price_catalog_items"

    id = Column(Integer, primary_key=True, autoincrement=True)
    category = Column(String, nullable=False)
    name = Column(String, nullable=False)
    description = Column(String, nullable=True)

    # *Precio de pago único — price_max nulo = precio fijo (salvo
    # is_quantity_based, ver abajo, donde price_min/price_max son los
    # extremos del rango de cantidad, no un rango de precio libre)
    price_min = Column(Numeric(10, 2), nullable=False)
    price_max = Column(Numeric(10, 2), nullable=True)

    # *Precio recurrente opcional (ej. mensualidad de un plan)
    recurring_price_min = Column(Numeric(10, 2), nullable=True)
    recurring_price_max = Column(Numeric(10, 2), nullable=True)
    recurring_label = Column(String, nullable=True)

    # *Desglose de contenido de un precio fijo — se copia como snapshot al
    # ítem de la cotización, así editar el catálogo después no altera
    # cotizaciones ya creadas.
    includes = Column(ARRAY(String), nullable=False, server_default="{}")
    excludes = Column(ARRAY(String), nullable=False, server_default="{}")

    # *Precio variable según cantidad (ej. paquetes de fotos): price_min es
    # el precio en min_quantity, price_max el precio en max_quantity, y la
    # UI interpola linealmente entre ambos según la cantidad elegida.
    is_quantity_based = Column(Boolean, nullable=False, default=False)
    min_quantity = Column(Integer, nullable=True)
    max_quantity = Column(Integer, nullable=True)
    quantity_unit = Column(String, nullable=True)

    is_recommended = Column(Boolean, nullable=False, default=False)
    is_active = Column(Boolean, nullable=False, default=True)
    order = Column(Integer, nullable=False, default=0)
