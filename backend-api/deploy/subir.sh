#!/bin/bash
# Sube backend-api/ al VPS por SSH (rsync) a una carpeta de staging —
# NO toca el servicio en vivo ni /var/www/hatchway-api. Ese paso lo hace
# instalar.sh, ya en el VPS, con sudo.
#
# Uso: deploy/subir.sh usuario@host [--dry-run]
# Ejemplo: deploy/subir.sh root@134.199.230.2
#
# Nunca sube .env, .venv/venv ni __pycache__ (igual que .gitignore) — el
# .env del VPS tiene los secretos reales y nunca debe sobreescribirse con
# el .env local de desarrollo.
set -euo pipefail

if [ -z "${1:-}" ]; then
  echo "Uso: $0 usuario@host [--dry-run]" >&2
  echo "Ejemplo: $0 root@134.199.230.2" >&2
  exit 1
fi

DESTINO="$1"
RUTA_REMOTA="hatchway-stage"
AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Una sola conexión SSH reusada por rsync y ssh — sin esto, cada llamada abre
# su propia conexión y pide la contraseña de nuevo (hasta 3-4 veces).
CONTROL="/tmp/hatchway-deploy-$$.sock"
SSH_COMPARTIDO=(ssh -o ControlMaster=auto -o "ControlPath=$CONTROL" -o ControlPersist=60)
cleanup() { "${SSH_COMPARTIDO[@]}" -O exit "$DESTINO" >/dev/null 2>&1 || true; }
trap cleanup EXIT

FLAGS_RSYNC=(-az --delete -e "${SSH_COMPARTIDO[*]}" --exclude=.env --exclude=.venv --exclude=venv --exclude=__pycache__ --exclude='*.pyc' --exclude=tests)
if [ "${2:-}" = "--dry-run" ]; then
  FLAGS_RSYNC+=(--dry-run -v)
  echo "*** DRY RUN — no se sube nada de verdad, solo muestra qué cambiaría ***"
fi

echo "Preparando $DESTINO:~/$RUTA_REMOTA (te va a pedir la contraseña una sola vez)..."
"${SSH_COMPARTIDO[@]}" "$DESTINO" "mkdir -p $RUTA_REMOTA"

echo "Subiendo backend-api/ ..."
rsync "${FLAGS_RSYNC[@]}" "$AQUI/" "$DESTINO:$RUTA_REMOTA/backend-api/"
rsync -az -e "${SSH_COMPARTIDO[*]}" "$AQUI/deploy/instalar.sh" "$DESTINO:$RUTA_REMOTA/instalar.sh"

echo
echo "Listo. Ahora, en el VPS, corre:"
echo "  sudo bash ~/$RUTA_REMOTA/instalar.sh"
