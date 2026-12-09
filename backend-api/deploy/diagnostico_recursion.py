"""Diagnóstico de un solo uso para el RecursionError de alembic en el VPS.
Corre esto EN EL VPS, parado en /var/www/hatchway-api, con el venv activado:
    cd /var/www/hatchway-api && .venv/bin/python deploy/diagnostico_recursion.py
No modifica nada — solo prueba, en orden, SQL crudo, el ORM y alembic.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

print("Python:", sys.version)

print("\n--- 1) SQL crudo sin parámetros ---")
try:
    from sqlalchemy import create_engine, text
    from app.core.config import settings

    engine = create_engine(settings.database_url)
    with engine.connect() as conn:
        v = conn.exec_driver_sql("select pg_catalog.version()").scalar()
        print("OK:", v)
except Exception as e:
    print("FALLÓ:", repr(e))

print("\n--- 2) Query ORM tipada (SellifyNegocio) ---")
try:
    from sqlalchemy.orm import Session
    from app.models.sellify_negocio import SellifyNegocio
    from sqlalchemy import select

    with Session(engine) as s:
        r = s.execute(select(SellifyNegocio).limit(1)).first()
        print("OK:", r)
except Exception as e:
    print("FALLÓ:", repr(e))

print("\n--- 3) alembic (recursionlimit bajo a propósito, para ver la pila completa) ---")
try:
    sys.setrecursionlimit(200)
    from alembic.config import Config
    from alembic import command

    cfg = Config("alembic.ini")
    command.current(cfg)
    print("OK: alembic current")
except RecursionError:
    print("FALLÓ: RecursionError en alembic current (ver traceback arriba)")
except Exception as e:
    print("FALLÓ (otro error):", repr(e))
