"""add price catalog breakdown and quantity-based pricing fields

Revision ID: 8f3c1a9e4d27
Revises: 3d2b531a1f27
Create Date: 2026-09-04

Agrega includes/excludes (desglose de qué incluye/no incluye un precio
fijo) y el modo de precio por cantidad (is_quantity_based/min_quantity/
max_quantity/quantity_unit) al catálogo de precios. También reescribe los
4 ítems de "Páginas web" a precio fijo con su contenido exacto (antes
eran rangos), y marca los 2 paquetes de "Fotografía" que el usuario ya
agregó directamente en producción (ids 41 y 43) como precio por cantidad
de fotos.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = '8f3c1a9e4d27'
down_revision: Union[str, Sequence[str], None] = '3d2b531a1f27'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

price_catalog_items = sa.table(
    'price_catalog_items',
    sa.column('id', sa.Integer),
    sa.column('name', sa.String),
    sa.column('price_min', sa.Numeric),
    sa.column('price_max', sa.Numeric),
    sa.column('description', sa.String),
    sa.column('includes', postgresql.ARRAY(sa.String)),
    sa.column('excludes', postgresql.ARRAY(sa.String)),
    sa.column('is_quantity_based', sa.Boolean),
    sa.column('min_quantity', sa.Integer),
    sa.column('max_quantity', sa.Integer),
    sa.column('quantity_unit', sa.String),
)


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column('price_catalog_items', sa.Column('includes', postgresql.ARRAY(sa.String()), nullable=False, server_default='{}'))
    op.add_column('price_catalog_items', sa.Column('excludes', postgresql.ARRAY(sa.String()), nullable=False, server_default='{}'))
    op.add_column('price_catalog_items', sa.Column('is_quantity_based', sa.Boolean(), nullable=False, server_default='false'))
    op.add_column('price_catalog_items', sa.Column('min_quantity', sa.Integer(), nullable=True))
    op.add_column('price_catalog_items', sa.Column('max_quantity', sa.Integer(), nullable=True))
    op.add_column('price_catalog_items', sa.Column('quantity_unit', sa.String(), nullable=True))

    # ── Páginas web → precio fijo con desglose exacto ──────────────────
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 1, price_catalog_items.c.name == 'Landing page')
        .values(
            price_min=3500, price_max=None,
            description='1 página de scroll continuo · Responsivo · WhatsApp',
            includes=[
                '1 sola página de scroll continuo',
                'Hasta 5 secciones (hero, servicios, sobre nosotros, contacto, ubicación)',
                'Diseño responsivo (celular y escritorio)',
                'Botón de WhatsApp con mensaje predefinido',
                'Formulario de contacto básico al email o WhatsApp',
                'SSL configurado',
                'Entrega en 1–2 semanas',
            ],
            excludes=[
                'Galería de fotos',
                'Integración a Google Maps',
                'SEO',
                'Google My Business',
                'Dominio y hosting',
            ],
        )
    )
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 2, price_catalog_items.c.name == 'Sitio vitrina')
        .values(
            price_min=6000, price_max=None,
            description='4-6 páginas o SPA · Galería · Código optimizado para SEO',
            includes=[
                'Todo lo de Landing page',
                '4 a 6 páginas separadas (inicio, nosotros, servicios, galería, contacto) o SPA',
                'Galería de fotos con visor',
                'Velocidad optimizada',
                'Código estructurado para que Google pueda leerlo correctamente',
                'Entrega en 1–2 semanas',
            ],
            excludes=[
                'SEO avanzado ni Google My Business',
                'Panel para editar contenido',
                'Dominio y hosting',
            ],
        )
    )
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 3, price_catalog_items.c.name == 'Sitio con funcionalidad')
        .values(
            price_min=12000, price_max=None,
            description='+ 1 funcionalidad principal · Panel básico de edición',
            includes=[
                'Todo lo del Sitio vitrina',
                'Una funcionalidad principal a elegir: reservaciones, menú dinámico, catálogo con cotización por WhatsApp, o blog con panel de edición',
                'Panel básico para que el cliente actualice esa funcionalidad sin tocar código',
                'Entrega en 2–3 semanas',
            ],
            excludes=[
                'Login de usuarios',
                'Base de datos de clientes',
                'Pagos en línea',
                'Dominio y hosting',
            ],
        )
    )
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 4, price_catalog_items.c.name == 'E-commerce')
        .values(
            name='Portal / Sistema web',
            price_min=20000, price_max=None,
            description='Login · roles · gestión a medida · panel administrativo',
            includes=[
                'Todo lo del Sitio con funcionalidad',
                'Login de usuarios (registro, acceso, recuperación de contraseña)',
                'Dos tipos de usuario: cliente y administrador',
                'Una funcionalidad de gestión a definir en diagnóstico (reparaciones, pedidos, reservas, inventario)',
                'Panel administrativo completo',
                'Base de datos en servidor',
                'Entrega en 4–6 semanas según complejidad',
            ],
            excludes=[
                'Pagos en línea (se cotiza aparte si lo necesitan)',
                'App móvil nativa',
                'Dominio y hosting',
            ],
        )
    )

    # ── Fotografía → precio por cantidad de fotos (ya agregada por el
    # usuario directamente en producción; price_min/price_max ya son
    # correctos, solo se marca el modo y el rango de cantidad) ─────────
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 41, price_catalog_items.c.name == 'Sesión fotografica básica')
        .values(is_quantity_based=True, min_quantity=15, max_quantity=20, quantity_unit='fotos')
    )
    op.execute(
        price_catalog_items.update()
        .where(price_catalog_items.c.id == 43, price_catalog_items.c.name == 'Sesión completa')
        .values(is_quantity_based=True, min_quantity=40, max_quantity=60, quantity_unit='fotos')
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_column('price_catalog_items', 'quantity_unit')
    op.drop_column('price_catalog_items', 'max_quantity')
    op.drop_column('price_catalog_items', 'min_quantity')
    op.drop_column('price_catalog_items', 'is_quantity_based')
    op.drop_column('price_catalog_items', 'excludes')
    op.drop_column('price_catalog_items', 'includes')
