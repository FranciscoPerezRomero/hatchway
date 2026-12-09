#!/bin/bash
# Instala en /var/www/hatchway-api lo que subió deploy/subir.sh: copia los
# archivos (sin tocar .env ni .venv), aplica migraciones de Alembic y
# reinicia el servicio. Corre esto EN EL VPS, con sudo.
#
# Uso: sudo bash ~/hatchway-stage/instalar.sh
set -euo pipefail

STAGE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESTINO="/var/www/hatchway-api"
SERVICIO="hatchway-api"

if [ "$(id -u)" -ne 0 ]; then
  echo "Corre esto con sudo: sudo bash $0" >&2
  exit 1
fi

if [ ! -d "$STAGE/backend-api" ]; then
  echo "No encuentro $STAGE/backend-api — corre primero deploy/subir.sh desde tu máquina." >&2
  exit 1
fi

echo "Copiando archivos a $DESTINO (sin tocar .env ni .venv)..."
rsync -a --delete \
  --exclude=.env --exclude=.venv --exclude=venv --exclude=__pycache__ --exclude='*.pyc' \
  "$STAGE/backend-api/" "$DESTINO/"

echo "Ajustando dueño y permisos (igual que el deploy manual)..."
find "$DESTINO" -mindepth 1 -maxdepth 1 ! -name '.venv' -exec chown -R www-data:www-data {} +
find "$DESTINO" -path "$DESTINO/.venv" -prune -o -type d -exec chmod 755 {} \;
find "$DESTINO" -path "$DESTINO/.venv" -prune -o -type f -exec chmod 644 {} \;

echo "Aplicando migraciones..."
cd "$DESTINO"
.venv/bin/alembic upgrade head

echo "Reiniciando $SERVICIO..."
systemctl restart "$SERVICIO"
sleep 2

if systemctl is-active --quiet "$SERVICIO"; then
  echo "OK: $SERVICIO está corriendo."
else
  echo "FALLÓ: revisa 'journalctl -u $SERVICIO -n 50 --no-pager'" >&2
  exit 1
fi

if curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8001/ | grep -q '^200$'; then
  echo "OK: responde 200 en 127.0.0.1:8001."
else
  echo "AVISO: no respondió 200 en :8001 — revisa 'journalctl -u $SERVICIO -n 50 --no-pager'."
fi

echo
echo "Hecho. Verifica el endpoint que cambiaste con tu API key, por ejemplo:"
echo "  curl -s https://api.plicdreft.com/api/sellify/negocios -H \"X-API-Key: <tu key>\""
