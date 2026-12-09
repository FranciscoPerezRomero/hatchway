# Pendientes de Hatchway — estado al 2026-12-02

> **Para:** el agente que trabaja en `~/Projects/hatchway`.
> **Plan de referencia (fuente de verdad):** `~/Projects/lealtadProgram/PLAN_INTEGRACION_HATCHWAY.md`.
> Este documento solo dice **qué falta** y **en qué orden**. Los detalles técnicos están en el plan.

---

## Resumen

| Fase | Estado en el repo | Estado en producción | Siguiente paso |
|---|---|---|---|
| **A** Seguridad (API key) | ✅ Hecha (commit `22362b7`) | ✅ Verificada 2026-12-02 | Quitar `client_id`/`requirements` de `/api/projects/` |
| **B** API admin de Sellify | ✅ Hecha (repo Sellify) | ⏳ Pendiente de desplegar | Contrato final: plan v1.1 |
| **C** Módulo "Sellos" | ❌ No iniciada | — | **Seguir [`FASE_C.md`](FASE_C.md)** (v2, varias recompensas) |
| **D** Reportes | ❌ No iniciada | — | 4. Después de C |

---

## 1. URGENTE — Desplegar la Fase A

### Evidencia (verificado desde internet el 2026-12-02, solo forma de las respuestas)

| Ruta pública en `https://api.plicdreft.com` | Hoy | Debe ser |
|---|---|---|
| `GET /api/clients/` | `200` — **1 cliente real con nombre, email y teléfono expuesto** | `401` |
| `GET /api/payments/` | `200` | `401` |
| `GET /api/price-catalog/` | `200` — catálogo completo (64 ítems) | `401` |
| `GET /api/quotes/` | `401` | `401` ✅ |
| `GET /api/projects/` | `200` con `client_id`, `requirements`, `is_published` en la respuesta | `200` **sin** esos campos |

Conclusión: el VPS corre código anterior al commit `22362b7` (o una mezcla). El código del repo está bien;
falta el despliegue.

### Pasos (los ejecuta el usuario en el VPS; el agente prepara los comandos exactos)

Seguir **A.3** del plan. Puntos que no deben saltarse:

1. Confirmar **qué código corre** en `/var/www/hatchway-api` (¿git? ¿rsync? ¿qué commit?) antes de tocar nada,
   y documentar el método de despliegue en `CLAUDE.md` para la próxima vez.
2. `.env` del servidor: `API_KEY=<openssl rand -hex 32>` y `ENV=production`.
3. Instalar dependencias nuevas (`requirements.txt` cambió) y reiniciar `hatchway-api`.
4. Nginx **vivo** (`/etc/nginx/sites-enabled/plicdreft-api`, no el del repo): respaldar el archivo, quitar los
   `add_header Access-Control-*` y el `if ($request_method = OPTIONS)`, `nginx -t && systemctl reload nginx`.
5. Instalar la nueva app de escritorio y capturar la llave en el diálogo de conexión.
6. **Verificar** (todos deben dar lo esperado):
   ```bash
   for p in api/clients/ api/payments/ api/price-catalog/ api/quotes/; do
     printf '%-22s ' $p; curl -s -o /dev/null -w '%{http_code}\n' https://api.plicdreft.com/$p   # 401
   done
   curl -s https://api.plicdreft.com/api/projects/ | grep -c -E '"client_id"|"requirements"'   # 0
   ```
   y abrir `https://plicdreft.com` para confirmar que proyectos y posts se siguen viendo.

**Después de desplegar:** el cliente que estuvo expuesto sigue siendo dato personal que se publicó. No hay
forma de "despublicarlo", pero conviene anotarlo (fecha y alcance) por si alguna vez se pregunta.

---

## 2. Revisar: otra aplicación en `api.plicdreft.com`

`https://api.plicdreft.com/openapi.json` **no es Hatchway**: documenta otra API (rutas `/psychologist/*`,
`/emotions/`, `/appointments/`, `/emergency/panic-button`, `/auth/register/student`…). Parece que el Nginx
vivo manda `/` a otro servicio y `/api/*` a Hatchway.

Tareas:
1. Leer `/etc/nginx/sites-enabled/plicdreft-api` y listar qué `location` va a qué puerto/servicio.
2. Identificar ese servicio (`ss -ltnp`, `systemctl list-units --type=service`) y preguntarle al usuario si sigue en uso.
3. Si **no** se usa: proponer apagarlo (no apagarlo sin confirmación).
   Si **sí** se usa: maneja datos de salud (categoría sensible en la LFPDPPP) y deja `/openapi.json` público
   y `/auth/register/student` abierto: avisar al usuario.
4. Asegurarse de que el `ENV=production` de Hatchway realmente oculta `/docs` de **Hatchway** (puede estar en
   otra ruta que la del otro servicio).

---

## 3. Limpieza del repo

- `pantalla.pdf` (4 MB) en la raíz: sacarlo del repo (`git rm --cached`) salvo que el usuario diga que va ahí.
- `plan_integración.md` en la raíz es una **copia** del plan que ya está desactualizada (falta el cambio de
  marca a "Sellito" y la sección del QR). Borrarla y referenciar la ruta canónica:
  `~/Projects/lealtadProgram/PLAN_INTEGRACION_HATCHWAY.md`.
- Correr los tests de `backend-api/tests/` y dejar en `CLAUDE.md` cómo correrlos.

---

## 4. Fase C — qué se puede adelantar sin esperar a la Fase B

La API de admin de Sellify (Fase B) ya está implementada (contrato **v1.1** en el plan: revisar la
sección "Cambios v1.1", hay nombres de campos que cambiaron). Mientras se despliega, se puede avanzar en lo que **no**
depende de ella. Orden sugerido:

1. **C.3 QR y cartel** — totalmente independiente. Basta un `SellifyNegocio` de ejemplo con `url`, `nombre`,
   `premio`, `meta_sellos` y `tema`. Incluye los 4 formatos (cartel A5, calcomanía, imagen, **QR solo SVG+PNG**)
   y el test que decodifica el QR.
2. **C.1 modelo y migración**: tabla `sellify_negocios` y columnas nuevas de `Payment`.
3. **C.1 cliente HTTP y router** contra un stub: `httpx.MockTransport`/`respx` con las respuestas del contrato
   (sección "Fase B" del plan). Tests: alta, `409 slug_ocupado`, Sellify caído → `sincronizado=false`, reintento.
4. **C.2 pantallas Flutter** con datos del stub.

**No** desplegar la Fase C a producción hasta que:
- la Fase A esté desplegada y verificada (punto 1), y
- el agente de Sellify avise que la Fase B está en producción (con el token `SELLIFY_ADMIN_TOKEN` configurado).

Si el contrato de la Fase B cambia durante su desarrollo, se actualizará en `PLAN_INTEGRACION_HATCHWAY.md`
(sección "Fase B") y se avisará. **Recordatorio de marca:** todo texto visible dice **"Sellito"**, no "Sellify".

---

## 5. Fase D — Reportes

Sin cambios respecto al plan. Empezar cuando la Fase C funcione con datos reales.

---

## Checklist

- [ ] Fase A desplegada; los 5 checks del punto 1 dan lo esperado; portafolio funciona
- [ ] Método de despliegue documentado en `CLAUDE.md`
- [ ] Otra app en `api.plicdreft.com` identificada y decisión del usuario tomada
- [ ] `pantalla.pdf` y `plan_integración.md` fuera del repo
- [ ] C.3 QR y cartel (con test de decodificación)
- [ ] C.1 modelo, migración, cliente HTTP, router y tests con stub
- [ ] C.2 pantallas Flutter
- [ ] Fase C probada contra la Fase B real (local o VPS)
- [ ] Fase C desplegada
- [ ] Fase D reportes


# Plan: Hatchway como panel de administración de Sellify

> **Para:** el agente que trabaja en el repo `~/Projects/hatchway`.
> **Versión:** 1.1 — 2026-12-02 (Fase B implementada; contrato ajustado, ver "Cambios v1.1")
> **Objetivo:** que el alta de negocios de Sellify, sus pagos y su gestión se hagan desde Hatchway
> (app de escritorio Flutter + API FastAPI), en lugar del CLI de Sellify.

---

## 0. Contexto en 1 minuto

**Sellify** es un SaaS de tarjetas de lealtad digitales (sellos) para negocios locales. **Su marca pública es
"Sellito"**: usar "Sellito" en todo texto visible (UI de Hatchway, carteles, mensajes de WhatsApp). "Sellify"
queda solo como nombre interno (repo, servicios, base de datos, variables `SELLIFY_*`). Cada negocio vive en
`https://<slug>.sellos.plicdreft.com`. Ya está en producción en el mismo VPS que Hatchway:

| | Hatchway | Sellify |
|---|---|---|
| Repo | `~/Projects/hatchway` | `~/Projects/lealtadProgram/sellify` |
| Backend | FastAPI, SQLAlchemy **síncrono**, Alembic | FastAPI, SQLAlchemy **async**, Alembic |
| Proceso | `hatchway-api.service`, `127.0.0.1:8001`, usuario `www-data` | `sellify-api.service`, `127.0.0.1:8050`, usuario `sellify` |
| BD | Postgres 17, base `hatchway` | Postgres 17 (mismo cluster), base `sellify`, aislada |
| Dominio | `api.plicdreft.com` | `sellos.plicdreft.com`, `*.sellos.plicdreft.com` |

Hoy los negocios de Sellify se dan de alta con un CLI (`python -m app.cli crear-negocio ...`) que escribe
directo en la base de Sellify. Este plan lo reemplaza por: **Flutter → API de Hatchway → API de admin de Sellify**.

**Reglas de arquitectura (no negociables):**
1. Hatchway **nunca** se conecta a la base `sellify`. Solo habla con la API de admin de Sellify.
2. La API de admin de Sellify solo es accesible desde `127.0.0.1`. La app Flutter **nunca** la llama directo.
3. La contraseña temporal del dueño de un negocio **nunca** se guarda en Hatchway: se muestra una sola vez.
4. **La Fase A (seguridad) se completa y despliega antes que la Fase C.** Sin ella, cualquiera en internet
   podría crear negocios o marcar pagos en Sellify a través de Hatchway.

---

## Orden y responsables

| Fase | Qué | Quién | Depende de |
|---|---|---|---|
| **A** | Cerrar la API de Hatchway con llave | Agente de Hatchway | — (**urgente, empezar ya**) |
| **B** | API de admin en Sellify | Agente de Sellify | — (en paralelo con A) |
| **C** | Módulo "Sellos" en Hatchway (backend + Flutter) | Agente de Hatchway | A desplegada; B para pruebas reales |
| **D** | Reportes con ingresos recurrentes | Agente de Hatchway | C |

La Fase C puede empezar contra un stub del contrato de la sección B mientras B se termina.

---

## Fase A — Seguridad de la API de Hatchway (URGENTE)

### Problema actual (verificado el 2026-12-01)

- `app/main.py` no tiene ninguna autenticación. Todas las rutas aceptan GET/POST/PUT/DELETE de cualquiera.
- `GET https://api.plicdreft.com/api/quotes/` responde `200` con las cotizaciones **desde internet**.
  Lo mismo `/api/clients/` y `/api/payments/` (vacíos hoy, pero tendrán datos personales: LFPDPPP).
- `GET /api/projects/` sin filtro devuelve **borradores** y campos privados (`client_id`, `requirements`).
- CORS `allow_origins=["*"]` en FastAPI **y** `add_header Access-Control-Allow-Origin *` en Nginx.
- Swagger (`/docs`, `/openapi.json`) es público y documenta todas las rutas de escritura.

### A.1 Backend

1. **Config:** agregar `api_key: str` a `Settings` (`app/core/config.py`), leída de `.env` como `API_KEY`.
   Generar con `openssl rand -hex 32`. Agregar `.env.example` con el nombre de la variable (sin valor).
2. **Dependencia** `app/core/auth.py`:
   ```python
   from fastapi import Header, HTTPException
   import secrets
   from app.core.config import settings

   def require_api_key(x_api_key: str | None = Header(default=None)) -> None:
       if not x_api_key or not secrets.compare_digest(x_api_key, settings.api_key):
           raise HTTPException(status_code=401, detail="API key inválida")
   ```
3. **Rutas protegidas** (agregar `dependencies=[Depends(require_api_key)]` en el `APIRouter`):
   `quotes`, `clients`, `payments`, `price_catalog`, `images`, y el futuro `sellify`.
4. **Rutas públicas que usa el portafolio** (`~/Projects/plicdreft_portfolio`). Verificado con grep: solo usa
   - `GET /api/projects`, `GET /api/projects/slug/{slug}`, `GET /api/projects/slug/{slug}/adjacent`
   - `GET /api/posts`, `GET /api/posts/slug/{slug}`

   Para `projects` y `posts`, separar en dos routers o usar una dependencia opcional:
   - **Sin llave:** forzar `is_published == True` (ignorar el query param) y responder con un schema
     **público** (`ProjectPublic`, `PostPublic`) que **excluya** `client_id`, `requirements` y cualquier campo
     interno. Un slug no publicado → `404`.
   - **Con llave válida:** comportamiento actual (todos los estados, schema completo).
   - `GET /{id}`, `POST`, `PUT`, `DELETE` de projects/posts: siempre requieren llave.
5. **CORS** en `main.py`: `allow_origins=["https://plicdreft.com", "https://www.plicdreft.com"]`,
   `allow_methods=["GET"]`. La app de escritorio no es un navegador: no necesita CORS.
6. **Swagger:** `FastAPI(docs_url=None, redoc_url=None, openapi_url=None)` cuando `settings.env == "production"`
   (agregar `env: str = "development"`).
7. **Tests** (no existen hoy; crear `backend-api/tests/` con pytest + `TestClient`):
   - Cada ruta privada responde `401` sin header y con llave incorrecta.
   - `GET /api/projects` sin llave no devuelve borradores ni `client_id`/`requirements`.
   - `GET /api/projects/slug/<borrador>` sin llave → `404`.
   - Con llave, todo funciona como antes.

### A.2 App Flutter (`desktop-app-flutter/`)

1. Guardar la llave **en el equipo**, no compilada en el binario (el instalador se puede descompilar):
   agregar `flutter_secure_storage` (en Windows usa DPAPI).
2. Pantalla/diálogo **"Conexión"**: pide la llave en el primer arranque o tras un `401`, la valida con una
   llamada (`GET /api/clients/`) y la guarda.
3. En `lib/api/api_client.dart` (`buildDio()`): `InterceptorsWrapper` que agrega `X-API-Key` a cada request,
   y ante `401` abre el diálogo de conexión.

### A.3 Despliegue (el usuario corre los comandos en el VPS)

1. Agregar `API_KEY=...` y `ENV=production` a `/var/www/hatchway-api/.env`.
2. Desplegar el backend y reiniciar: `systemctl restart hatchway-api`.
3. **Nginx:** en el archivo **vivo** `/etc/nginx/sites-enabled/plicdreft-api` (difiere del
   `nginx-hatchway.conf` del repo porque certbot le agregó el bloque 443), quitar las 3 líneas
   `add_header Access-Control-*` y el `if ($request_method = OPTIONS)`. CORS lo maneja FastAPI.
   Respaldar el archivo antes, luego `nginx -t && systemctl reload nginx`.
4. Instalar la nueva versión de la app de escritorio y capturar la llave.
5. **Verificar:**
   ```bash
   curl -s -o /dev/null -w '%{http_code}\n' https://api.plicdreft.com/api/quotes/          # 401
   curl -s -o /dev/null -w '%{http_code}\n' https://api.plicdreft.com/api/projects          # 200
   curl -s https://api.plicdreft.com/api/projects | grep -c client_id                        # 0
   curl -s -o /dev/null -w '%{http_code}\n' https://api.plicdreft.com/docs                  # 404
   ```
   Y revisar a mano que el portafolio (`https://plicdreft.com`) siga mostrando proyectos y posts.

**Criterio de terminado:** los 4 curls dan lo esperado, el portafolio funciona igual, la app de escritorio
funciona con la llave, y los tests pasan.

---

## Fase B — API de admin de Sellify (contrato)

> La implementa el agente de Sellify. Se documenta aquí porque **es el contrato** contra el que se programa la Fase C.

- **Base URL:** `http://127.0.0.1:8050/api/admin/v1` (solo localhost; Nginx responde `404` a `/api/admin/` desde fuera).
- **Auth:** header `Authorization: Bearer <SELLIFY_ADMIN_TOKEN>` (token distinto a la llave de Hatchway).
  Token incorrecto o ausente → `401 token_invalido`. Si Sellify no tiene token configurado → `503 admin_deshabilitada`.
- Validación: cualquier campo inválido o desconocido → `422` con `{"detail":{"codigo":"datos_invalidos","campos":[...]}}`.
- **Formato de error** (igual que el resto de Sellify): `{"detail": {"codigo": "<codigo>", ...extra}}`.
- **No depende del `Host`** (a diferencia del resto de la API de Sellify).
- Fechas `YYYY-MM-DD`; timestamps ISO 8601 con zona.

### Objeto `Negocio`

```json
{
  "id": 7,
  "slug": "cafeteria-lupita",
  "nombre": "Cafetería Lupita",
  "url": "https://cafeteria-lupita.sellos.plicdreft.com",
  "plan": "basico",                     // basico | pro | premium
  "activo": true,
  "pagado_hasta": "2027-01-01",         // null si nunca ha pagado
  "estado": "al_dia",                   // al_dia | por_vencer | vencido | inactivo | demo
  "premio": "1 capuchino gratis",
  "meta_sellos": 10,                    // 1–50
  "horas_entre_sellos": 4,              // 0–168
  "tema": {"color_primario": "#6B3A2A", "color_secundario": "#F5E6D3", "color_texto": "#2C1810",
           "icono_sello": "☕", "texto_bienvenida": "..."},   // todos opcionales; colores #RRGGBB, icono ≤ 8 chars, bienvenida ≤ 200
  "datos_legales": {"responsable": "...", "domicilio": "...", "contacto": "..."},
  "certificado": "listo",               // ninguno | pendiente | listo | error
  "es_demo": false,
  "created_at": "2026-12-01T18:00:00-06:00",
  "metricas": {"clientes": 42, "sellos_30d": 310, "canjes_30d": 18}   // clientes = total histórico
}
```

**`estado`** (calculado por Sellify, zona `America/Mexico_City`):
`demo` si es el negocio demo · `inactivo` si `activo=false` · `vencido` si `pagado_hasta` es `null` o `< hoy` ·
`por_vencer` si `pagado_hasta <= hoy+5` · si no, `al_dia`.
Sellify desactiva solo un negocio **7 días** después de vencido (tarea diaria 03:00). Desactivado: los clientes
ven su tarjeta pero el panel no da sellos.

### Endpoints

| Método | Ruta | Body | Respuesta | Errores |
|---|---|---|---|---|
| GET | `/salud` | — | `{"estado":"ok"}` | |
| GET | `/negocios` | — | `Negocio[]` | |
| GET | `/negocios/{slug}` | — | `Negocio` | 404 `negocio_no_encontrado` |
| POST | `/negocios` | ver abajo | **201** `{negocio, dueno:{email, password_temporal}}` | 409 `slug_ocupado`, 422 `datos_invalidos` |
| PATCH | `/negocios/{slug}` | parcial: `nombre, premio, meta_sellos, horas_entre_sellos, plan, pagado_hasta, tema, datos_legales` | `Negocio` | 404, 422 |
| POST | `/negocios/{slug}/pago` | `{"pagado_hasta":"2027-02-01","referencia":"hatchway-payment-123"}` | `Negocio` | 404, 422 |
| POST | `/negocios/{slug}/activar` | — | `Negocio` | 404 |
| POST | `/negocios/{slug}/desactivar` | — | `Negocio` | 404 |
| POST | `/negocios/{slug}/usuarios` | `{"email":"...","rol":"cajero"}` | **201** `{email, rol, password_temporal}` | 409 `email_ocupado` |
| POST | `/negocios/{slug}/usuarios/reset-password` | `{"email":"..."}` | `{email, password_temporal}` | 404 `usuario_no_encontrado` |
| POST | `/negocios/{slug}/certificado` | — | **202** `Negocio` (reintenta emitir HTTPS) | 404 |

**`POST /negocios` body:**
```json
{
  "slug": "cafeteria-lupita",           // ^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?$
  "nombre": "Cafetería Lupita",
  "premio": "1 capuchino gratis",
  "email_dueno": "lupita@correo.mx",
  "meta_sellos": 10,                    // opcional, default 10
  "horas_entre_sellos": 4,              // opcional, default 4
  "plan": "basico",                     // opcional
  "pagado_hasta": "2027-01-01",         // opcional
  "tema": { ... },                      // opcional, mismos campos que en Negocio (icono_sello, texto_bienvenida…)
  "datos_legales": { ... }              // opcional pero recomendado (aviso de privacidad)
}
```

**Semántica importante:**
- `POST /pago` es **idempotente y nunca reduce la fecha**: `pagado_hasta = max(actual, enviado)` y reactiva
  el negocio si estaba inactivo. Reintentar con la misma `referencia` no tiene efecto extra.
- `POST /negocios` crea el negocio, el usuario dueño (que debe cambiar su contraseña al entrar) y **encola**
  el certificado HTTPS: responde con `certificado: "pendiente"`. Pasa a `listo` en ~10–60 s.
  **Hasta que esté `listo`, la URL del negocio no abre.** Hatchway debe consultar `GET /negocios/{slug}`
  cada ~5 s (máx. 2 min) y mostrar el estado.
- `password_temporal` solo viene en la respuesta de creación/reset. No hay forma de volver a leerla.
- `PATCH` **fusiona** `tema` y `datos_legales` con lo existente (mandar solo `{"tema":{"color_texto":"#000000"}}`
  no borra los demás colores). Mandar un campo con `null` → `422`. `PATCH pagado_hasta` **sí** puede bajar la
  fecha: es la vía para corregir un pago registrado por error (a diferencia de `POST /pago`).
- `certificado: "ninguno"` = nunca se pidió por la API (negocios creados con el CLI sin certificado). La app
  debe mostrar un botón "Activar HTTPS" que llame a `POST /negocios/{slug}/certificado`. Los certificados que ya
  existían en el VPS (p. ej. `demo`) aparecen como `listo`.
- El slug es **inmutable** (está en la URL de los QR impresos): no se puede cambiar por `PATCH`.
- No hay `DELETE` de negocios en v1 (los datos de clientes finales tienen obligaciones legales). Se desactiva.
- **El QR y el cartel los genera Hatchway** (sección C.3), no Sellify. El QR codifica `negocio.url` tal cual
  la devuelve esta API: Hatchway **no** debe construir la URL a mano.

### Cambios v1.1 respecto a v1.0 (para quien ya empezó la Fase C)

1. `tema.icono` → **`tema.icono_sello`**; `tema.bienvenida` → **`tema.texto_bienvenida`**.
2. `certificado` agrega el valor **`ninguno`**.
3. `PATCH` acepta `pagado_hasta` (puede bajar) y fusiona `tema`/`datos_legales`.
4. Errores de auth: `401 token_invalido`, `503 admin_deshabilitada`. Nginx bloquea con `404`, no `403`.
5. Ya no hay endpoints de cartel (el QR/cartel es de Hatchway, C.3).

### Configuración en el VPS

- Sellify: `SELLIFY_ADMIN_TOKEN=<openssl rand -hex 32>` en `/srv/sellify/backend/.env`.
- Hatchway: el **mismo valor** en su `.env` como `SELLIFY_ADMIN_TOKEN`, y
  `SELLIFY_ADMIN_URL=http://127.0.0.1:8050/api/admin/v1`.
- Prueba desde el VPS: `curl -s -H "Authorization: Bearer $TOKEN" http://127.0.0.1:8050/api/admin/v1/salud`.

---

## Fase C — Módulo "Sellos" en Hatchway

> **⚠️ Reemplazada por [`FASE_C.md`](FASE_C.md) (2026-12-02):** agrega varias recompensas por negocio y el
> contrato v1.2. Lo de abajo queda solo como historial; si hay diferencias, manda `FASE_C.md`.

### C.1 Backend de Hatchway

**Config** (`.env`): `SELLIFY_ADMIN_URL=http://127.0.0.1:8050/api/admin/v1`, `SELLIFY_ADMIN_TOKEN=...`.

**Cliente HTTP** `app/services/sellify.py`: `httpx.Client` **síncrono** (Hatchway es síncrono), timeout 10 s,
header `Authorization`. Traducir errores:
- Sellify caído / timeout → `502` con `{"detail":"Sellify no responde"}`.
- `4xx` de Sellify → reenviar el mismo status y `detail` (la app muestra el `codigo`).

**Modelo nuevo** `app/models/sellify_negocio.py` (migración Alembic):
```
sellify_negocios
  id               PK
  client_id        FK clients.id, ON DELETE RESTRICT, NOT NULL
  slug             TEXT UNIQUE NOT NULL     -- llave hacia Sellify
  precio_mensual   NUMERIC(10,2) NOT NULL   -- lo que se le cobra a ESTE negocio
  notas            TEXT NULL
  created_at       TIMESTAMP
```
Hatchway guarda solo lo **comercial** (a quién pertenece, cuánto paga). Estado, vencimiento, plan y
métricas son de Sellify y se leen en vivo; no duplicarlos.

**Cambios a `Payment`** (misma migración):
```
  sellify_negocio_id   FK sellify_negocios.id, ON DELETE SET NULL, NULL
  cubre_hasta          DATE NULL      -- hasta qué fecha extiende el servicio este pago
  metodo               TEXT NULL      -- transferencia | efectivo | otro
  referencia           TEXT NULL      -- p. ej. clave de rastreo SPEI
  sincronizado         BOOLEAN NOT NULL DEFAULT true   -- false si Sellify no respondió
```

**Router** `app/routers/sellify.py`, prefix `/api/sellify`, **protegido con `require_api_key`**:

| Método | Ruta | Hace |
|---|---|---|
| GET | `/negocios` | Lista de Sellify + datos locales (`client`, `precio_mensual`) unidos por `slug` |
| GET | `/negocios/{slug}` | Igual, un negocio + sus `Payment` |
| POST | `/negocios` | Body: datos de Sellify + `client_id` (o `nuevo_cliente`) + `precio_mensual`. Llama a Sellify; si responde 201, guarda `sellify_negocios`. Devuelve `{negocio, dueno}` **sin persistir la contraseña**. Si la escritura local falla tras crear en Sellify, devolver igualmente las credenciales y loguear el error (el slug ya existe en Sellify; un reintento daría 409 → permitir "vincular negocio existente"). |
| POST | `/negocios/vincular` | `{slug, client_id, precio_mensual}`: vincula un negocio que ya existe en Sellify (los creados con el CLI, p. ej. `demo`) |
| PATCH | `/negocios/{slug}` | Reenvía a Sellify; `precio_mensual`/`notas`/`client_id` se guardan local |
| POST | `/negocios/{slug}/pagos` | Body `{amount, date, cubre_hasta, metodo, referencia}`. Crea `Payment(status="pagado", label="Sellos – <mes año>")` y llama `POST /pago` de Sellify con `referencia="hatchway-payment-<id>"`. Si Sellify falla → guarda con `sincronizado=false` y responde 200 con aviso. |
| POST | `/pagos/{payment_id}/sincronizar` | Reintenta el `POST /pago` de un pago con `sincronizado=false` |
| POST | `/negocios/{slug}/activar` · `/desactivar` | Reenvía |
| POST | `/negocios/{slug}/usuarios` · `/usuarios/reset-password` | Reenvía (devuelve contraseña temporal, no persistir) |
| POST | `/negocios/{slug}/certificado` | Reenvía |

**Regla de `cubre_hasta`:** sugerirlo en la app como `max(pagado_hasta actual, hoy) + 1 mes` (mismo día del
mes siguiente). El usuario puede editarlo (p. ej. pago de 3 meses).

**Borrar o editar un pago ya sincronizado no revierte Sellify.** La app debe advertirlo; para corregir, se
edita el vencimiento con un nuevo pago o se desactiva el negocio.

**Tests:** con `httpx.MockTransport` o `respx` simulando Sellify: alta feliz, `409 slug_ocupado`, Sellify caído
en pago (`sincronizado=false`) y reintento, `401` sin llave.

### C.2 App Flutter

Seguir los patrones existentes: `lib/api/*_api.dart` (Dio), `lib/state/*_store.dart` (provider),
`lib/screens/`, `lib/models/`.

1. **`lib/api/sellify_api.dart`**, **`lib/models/sellify_negocio.dart`**, **`lib/state/sellify_store.dart`**.
2. **Sidebar:** nuevo ítem **"Sellos"**.
3. **`sellos_screen.dart` (lista):** tarjetas o tabla con nombre, cliente, chip de estado (colores:
   al día verde, por vencer ámbar, vencido rojo, inactivo gris, demo azul), `pagado_hasta`, precio,
   clientes / sellos 30 d. Filtro por estado. Botón **"Nuevo negocio"**.
4. **Asistente "Nuevo negocio"** (3 pasos):
   1. **Cliente:** elegir existente o crear uno (nombre, teléfono, correo).
   2. **Negocio:** nombre → slug autogenerado (minúsculas, sin acentos, espacios → `-`, validar regex,
      vista previa `https://<slug>.sellos.plicdreft.com`), premio, meta (10), horas (4), plan, precio mensual,
      colores (3 color pickers) + emoji, texto de bienvenida, datos legales (responsable, domicilio, contacto).
   3. **Primer pago (opcional):** monto, método, referencia, `cubre_hasta`.
5. **Resultado del alta (pantalla clave para la venta):**
   - URL del negocio + estado del certificado (spinner "Activando HTTPS…" hasta `listo`; si `error`, botón reintentar).
   - Credenciales del dueño: correo + contraseña temporal, botón **Copiar** y botón **"Enviar por WhatsApp"**
     (`url_launcher` con `https://wa.me/<tel>?text=...` prellenado con URL del panel `/panel`, correo y contraseña).
   - Aviso visible: *"Esta contraseña no se volverá a mostrar."*
   - Vista previa del QR y botón **Cartel** (abre la pantalla de C.3), habilitado cuando `certificado == "listo"`.
6. **`sello_detail_screen.dart`** con pestañas:
   - **Resumen:** estado, vencimiento, métricas, URL (abrir), activar/desactivar (con confirmación).
   - **Configuración:** editar los campos de Sellify + precio/notas.
   - **Pagos:** historial, botón **"Registrar pago"** (monto prellenado con `precio_mensual`, `cubre_hasta`
     sugerido), badge "No sincronizado" con botón reintentar.
   - **Accesos:** crear cajero, resetear contraseña (misma pantalla de credenciales que el alta).
   - **QR y cartel:** ver C.3.
7. **`client_detail_screen.dart`:** si el cliente tiene negocios de Sellify, sección "Sellos" con enlace al detalle.

### C.3 QR y cartel (se generan en Hatchway, sin llamar a Sellify)

Reutilizar lo que ya existe: los paquetes `pdf` y `printing` (los usa `lib/services/quote_pdf_service.dart`).
El QR se dibuja con `pw.BarcodeWidget(barcode: Barcode.qrCode(...))`, que ya viene con `pdf`:
**no agregar dependencias** para el PDF. En pantalla se puede mostrar con `PdfPreview` de `printing`.

**Servicio** `lib/services/sellify_cartel_service.dart`, modelado igual que `quote_pdf_service.dart`:
`Future<Uint8List> generarCartel(SellifyNegocio n, FormatoCartel f)`.

**Contenido del QR — reglas que no se pueden romper:**
- Codifica **exactamente** `negocio.url` de la API (p. ej. `https://cafeteria-lupita.sellos.plicdreft.com`),
  sin ruta, query ni parámetros. Es lo que el cliente final escanea para obtener su tarjeta; si la URL
  cambia, todos los carteles impresos dejan de servir.
- Corrección de errores **nivel M** (`BarcodeQRCorrectionLevel.medium`): aguanta rayones y reflejos sin hacer el código muy denso.
- **Módulos negros sobre fondo blanco**, siempre. Los colores del negocio van en el marco y los textos,
  **nunca** en el QR (un QR café sobre beige falla en cámaras baratas).
- **Zona en blanco de al menos 4 módulos** alrededor del QR (sin texto, bordes ni imagen encima).
- **Sin logo encima del QR** en v1.
- Tamaño mínimo impreso: **5 cm** de lado en el cartel y **3 cm** en la calcomanía.

**Formatos** (selector en la pantalla):

| Formato | Medida | Uso |
|---|---|---|
| Cartel | A5 vertical (148 × 210 mm) | Mostrador / pared. QR de 9–10 cm |
| Calcomanía | 6 × 6 cm, 6 por hoja carta | Caja registradora, mesas |
| Imagen | PNG 1080 × 1350 px (`Printing.raster`) | Estados de WhatsApp, Instagram, mandar al dueño |
| **QR solo** | **SVG** (vectorial) + **PNG 2000 × 2000 px** | Diseños personalizados en Canva, Illustrator, imprenta |

**QR solo:** solo el código, negro sobre fondo **blanco** (no transparente: en
diseños con fondo oscuro un PNG transparente deja de leerse), con la zona en blanco de 4 módulos ya incluida
para que el diseñador no la recorte. El SVG se genera con `Barcode.qrCode().toSvg(url, ...)` del paquete
`barcode` (ya es dependencia transitiva de `pdf`; declararlo explícito en `pubspec.yaml` para importarlo).
Nombre de archivo: `qr-<slug>.svg` / `qr-<slug>.png`. Junto a los botones de descarga, una nota:
*"Al diseñar: no cambies los colores del QR, no le pongas nada encima, imprímelo de al menos 3 cm."*

**Diseño del cartel A5** (de arriba abajo): emoji/ícono + nombre del negocio (color primario) ·
"Junta **{meta_sellos}** sellos y llévate **{premio}**" · QR grande centrado · "Escanea con la cámara de tu
celular" · URL en texto pequeño (respaldo si el QR no se puede leer) · pie: "Tarjeta digital por Sellito".
Fondo `color_secundario`, textos `color_texto`, con el recuadro blanco del QR intacto.

**Acciones:** Imprimir (`Printing.layoutPdf`), Guardar PDF/PNG (`file_picker`), Compartir PNG por WhatsApp.

**Protecciones:**
- Si `certificado != "listo"`, mostrar aviso *"El HTTPS aún no está activo: el QR abrirá un error."* y
  deshabilitar Imprimir (se puede previsualizar).
- Si el negocio está `inactivo`, mostrar aviso antes de imprimir.
- **Test** (`test/sellify_cartel_test.dart`): generar el PDF de un negocio de ejemplo, rasterizarlo y
  decodificar el QR (p. ej. con el paquete `zxing2`, solo en `dev_dependencies`): debe dar exactamente `negocio.url`.
- **Prueba manual obligatoria** antes de entregar el primer cartel: imprimir y escanearlo con un iPhone y
  un Android de gama baja.

> El comando `cartel` del CLI de Sellify sigue existiendo como respaldo. Su diseño puede ser distinto;
> el oficial para entregar a clientes es el de Hatchway.

**Criterio de terminado de la Fase C:** desde la app de escritorio se puede dar de alta un negocio nuevo,
ver su certificado pasar a `listo`, abrir su URL, entregar credenciales por WhatsApp, generar e imprimir
el cartel con un QR que abre la URL correcta al escanearlo,
registrar un pago que extiende `pagado_hasta` en Sellify, y vincular el negocio `demo` existente.
El CLI de Sellify queda solo como respaldo.

---

## Fase D — Reportes

En `reports_screen.dart` (y en el PDF de reportes, si aplica), sección **"Sellos"**:
- **MRR:** suma de `precio_mensual` de negocios con estado `al_dia` o `por_vencer`.
- Conteo por estado; lista de **por vencer** y **vencidos** (para cobrar).
- Cobrado en el mes (pagos con `sellify_negocio_id`), separado de los pagos de proyectos.

---

## Cobro: proceso operativo (para diseñar la UI)

Sin pasarela de pago por ahora (presupuesto $0):
- **Transferencia SPEI** (principal, $0 de comisión): el negocio pone su **slug como concepto**. El usuario
  confirma en su banco y registra el pago en Hatchway con la clave de rastreo como `referencia`.
- **Efectivo:** se registra al cobrar, `metodo="efectivo"`.
- **A futuro** (>15 negocios): ligas de Mercado Pago (~3.5% + IVA) con webhook → registro automático.
  No implementar ahora, pero no cerrar la puerta: `metodo` es texto libre.

Sellify ya le muestra al dueño un aviso en su panel 5 días antes de vencer.

---

## Lo que NO entra en este plan

- Borrado de negocios o de clientes finales de Sellify.
- Que los dueños de negocio usen Hatchway (Hatchway es solo para el administrador).
- Facturación CFDI.
- Editar datos de clientes finales (consumidores) de Sellify desde Hatchway.


# Fase C — Módulo "Sellos" en Hatchway (v2, con varias recompensas)

> **Para:** el agente que trabaja en `~/Projects/hatchway`.
> **Fecha:** 2026-12-02. Este documento **reemplaza** la sección "Fase C" de
> `PLAN_INTEGRACION_HATCHWAY.md`. El resto del plan (Fase A, contrato de la Fase B, Fase D, cobro) sigue vigente.
> **Marca:** todo texto visible dice **"Sellito"**. "Sellify" es solo el nombre interno (código, variables, rutas).

---

## 0. Qué cambió respecto al plan

| # | Cambio | Impacto en Hatchway |
|---|---|---|
| 1 | Contrato v1.1 (ya publicado): `tema.icono_sello`, `tema.texto_bienvenida`, certificado `ninguno`, errores `401 token_invalido` / `503 admin_deshabilitada`, `PATCH` acepta `pagado_hasta` | Usar estos nombres desde el inicio |
| 2 | **Nuevo: varias recompensas por negocio** (sección 1) | Editor de recompensas en el alta y en Configuración; el cartel las lista |
| 3 | La Fase A ya está en producción (verificado 2026-12-02: `401` en clients/payments/price-catalog/quotes, `/docs` en `404`) | Ya no bloquea la Fase C |
| 4 | Pendiente de la Fase A: `/api/projects/` público todavía **incluye** `client_id` y `requirements` (vacíos hoy) | Quitarlos del schema público antes de la Fase C |

**Qué no cambió:** el número de sellos **ya se elige por negocio** (1 a 50, campo `meta_sellos`). Lo nuevo
son los premios intermedios.

---

## 1. Recompensas escalonadas

### Cómo funciona para el cliente final

Una sola tarjeta, con premios en el camino. Ejemplo de "Cafetería Lupita":

```
 ●  ●  ○  ○  ○  ○  ○  ○  ○  ○
       ▲                    ▲
  2 sellos: sticker    10 sellos: refresco   ← la última es la "meta"
```

- Al llegar a **2** sellos, el sticker queda **disponible**. El cajero lo entrega y lo marca como
  canjeado. **No se descuentan sellos**: el cliente sigue sumando hacia el 10.
- Al llegar a **10** (la meta), canjea el refresco: se descuentan 10 sellos y empieza una vuelta nueva,
  con todos los premios intermedios disponibles otra vez.
- Cada premio intermedio se puede canjear **una vez por vuelta**.
- Si el cliente canjea la meta sin haber reclamado un premio intermedio, ese premio se pierde en esa
  vuelta. El panel del cajero avisa antes de canjear la meta.

Se eligió este modelo ("escalera") en lugar de un catálogo de puntos (gastar 2 sellos en un sticker
**o** juntar 10 para el refresco) porque es lo que pide el ejemplo del dueño, se entiende de un vistazo en
la tarjeta y el cajero no tiene que preguntar "¿qué quieres canjear?".

### Reglas (las valida Sellify; Hatchway debe validarlas también en el formulario)

- De **1 a 5** recompensas por negocio.
- `sellos`: enteros de **1 a 50**, **estrictamente crecientes**, sin repetidos.
- `premio`: texto de **1 a 80** caracteres.
- La **última** recompensa es la meta: su `sellos` **es** `meta_sellos` y su `premio` **es** `premio`.
  Esos dos campos se mantienen en el objeto para compatibilidad, pero en el alta y la edición se manda
  `recompensas`.
- Un negocio con una sola recompensa funciona exactamente igual que hoy.

### Cambiar las recompensas de un negocio que ya opera

Se puede, pero afecta a tarjetas que ya están a medias. La app debe mostrar esta confirmación antes de
guardar: *"Los clientes conservan sus sellos. Si bajas la meta, quienes ya la alcanzaron podrán canjear de
inmediato."*

---

## 2. Contrato de la API de admin (adiciones v1.2)

Esto lo implementa el agente de Sellify como **Fase B.2**. Mientras no esté en producción, Hatchway trabaja
contra el stub con estas respuestas.

### Objeto `Negocio` (campos nuevos o cambiados)

```jsonc
{
  "slug": "cafeteria-lupita",
  "meta_sellos": 10,                       // = recompensas[-1].sellos (solo lectura en la práctica)
  "premio": "1 refresco",                  // = recompensas[-1].premio
  "recompensas": [                         // NUEVO, siempre presente, ordenado por sellos
    { "sellos": 2,  "premio": "1 sticker" },
    { "sellos": 10, "premio": "1 refresco" }
  ],
  "metricas": { "clientes": 41, "sellos_30d": 220, "canjes_30d": 18 }  // canjes incluye intermedios
  // ...resto igual que v1.1
}
```

### `POST /negocios` y `PATCH /negocios/{slug}`

- Aceptan `recompensas` (lista completa; en el `PATCH` **reemplaza** la lista, no se fusiona).
- Para compatibilidad, siguen aceptando `premio` + `meta_sellos` sin `recompensas` (equivale a una sola
  recompensa). Mandar `recompensas` **junto con** `premio` o `meta_sellos` → `422 datos_invalidos`.
- Lista inválida (vacía, más de 5, no creciente, fuera de 1–50, premio vacío o de más de 80) →
  `422 datos_invalidos`.

**Ejemplo de alta:**
```json
{
  "slug": "cafeteria-lupita",
  "nombre": "Cafetería Lupita",
  "email_dueno": "lupita@correo.mx",
  "recompensas": [
    { "sellos": 2,  "premio": "1 sticker" },
    { "sellos": 10, "premio": "1 refresco" }
  ],
  "horas_entre_sellos": 4,
  "tema": { "color_primario": "#6B3A2A", "icono_sello": "☕" }
}
```

### Lo que hace Sellify por su lado (para que Hatchway sepa qué esperar; no lo implementa Hatchway)

- La tarjeta del cliente dibuja una marca en cada sello con premio y muestra cuáles están disponibles.
- El panel del cajero muestra un botón por premio disponible; canjear la meta pide confirmación si queda un
  intermedio sin reclamar.
- Cada canje queda en el historial con el premio que se entregó.
- El cartel del CLI y la página pública listan todas las recompensas.

---

## 3. C.1 Backend de Hatchway

**Config** (`.env`): `SELLIFY_ADMIN_URL=http://127.0.0.1:8050/api/admin/v1` y `SELLIFY_ADMIN_TOKEN=...`
(el mismo valor que tiene Sellify en su `.env`; el usuario lo copia, nunca va al repo).

**Cliente HTTP** `app/services/sellify.py`: `httpx.Client` **síncrono** (Hatchway es síncrono),
timeout 10 s, header `Authorization: Bearer <token>`. Traducción de errores:
- Sellify caído o timeout → `502 {"detail": "Sellify no responde"}`.
- `4xx` de Sellify → mismo status y mismo `detail` (la app muestra el `codigo`).
- `401`/`503` de Sellify → loguear como error de configuración (token mal copiado o no puesto) y responder
  `502` con `{"detail": "Sellify mal configurado"}`. No reenviar un `401` a la app de escritorio, que lo
  confundiría con su propia API key.

**Modelo nuevo** `app/models/sellify_negocio.py` (migración Alembic):
```
sellify_negocios
  id               PK
  client_id        FK clients.id, ON DELETE RESTRICT, NOT NULL
  slug             TEXT UNIQUE NOT NULL     -- llave hacia Sellify
  precio_mensual   NUMERIC(10,2) NOT NULL   -- lo que se le cobra a ESTE negocio
  notas            TEXT NULL
  created_at       TIMESTAMP
```
Hatchway guarda solo lo **comercial**. Estado, vencimiento, plan, recompensas y métricas son de Sellify y se
leen en vivo; **no duplicarlos**.

**Cambios a `Payment`** (misma migración):
```
  sellify_negocio_id   FK sellify_negocios.id, ON DELETE SET NULL, NULL
  cubre_hasta          DATE NULL      -- hasta qué fecha extiende el servicio este pago
  metodo               TEXT NULL      -- transferencia | efectivo | otro
  referencia           TEXT NULL      -- p. ej. clave de rastreo SPEI
  sincronizado         BOOLEAN NOT NULL DEFAULT true   -- false si Sellify no respondió
```

**Router** `app/routers/sellify.py`, prefix `/api/sellify`, **protegido con `require_api_key`**:

| Método | Ruta | Hace |
|---|---|---|
| GET | `/negocios` | Lista de Sellify + datos locales (`client`, `precio_mensual`) unidos por `slug` |
| GET | `/negocios/{slug}` | Igual, un negocio + sus `Payment` |
| POST | `/negocios` | Body: datos de Sellify (con `recompensas`) + `client_id` (o `nuevo_cliente`) + `precio_mensual`. Llama a Sellify; si da 201, guarda `sellify_negocios`. Devuelve `{negocio, dueno}` **sin persistir la contraseña** |
| POST | `/negocios/vincular` | `{slug, client_id, precio_mensual}`: vincula un negocio que ya existe en Sellify (p. ej. `demo`) |
| PATCH | `/negocios/{slug}` | Campos de Sellify → se reenvían; `precio_mensual`, `notas`, `client_id` → local |
| POST | `/negocios/{slug}/pagos` | `{amount, date, cubre_hasta, metodo, referencia}`. Crea `Payment(status="pagado", label="Sellito – <mes año>")` y llama `POST /pago` con `referencia="hatchway-payment-<id>"`. Si Sellify falla → `sincronizado=false`, responde 200 con aviso |
| POST | `/pagos/{payment_id}/sincronizar` | Reintenta un pago con `sincronizado=false` |
| POST | `/negocios/{slug}/activar` · `/desactivar` | Reenvía |
| POST | `/negocios/{slug}/usuarios` · `/usuarios/reset-password` | Reenvía (devuelve contraseña temporal; **no persistir**) |
| POST | `/negocios/{slug}/certificado` | Reenvía |

**Alta con falla a medias:** si Sellify crea el negocio pero falla la escritura local, devolver igualmente
las credenciales (no se pueden recuperar después) y loguear el error. Un reintento daría `409 slug_ocupado`:
la app ofrece entonces "Vincular negocio existente".

**Regla de `cubre_hasta`:** la app sugiere `max(pagado_hasta actual, hoy) + 1 mes` (mismo día del mes
siguiente); el usuario puede editarla (p. ej. pago de 3 meses). Sellify nunca reduce la fecha con `/pago`.

**Borrar o editar un pago ya sincronizado no revierte Sellify.** La app lo advierte. Para corregir:
`PATCH` con `pagado_hasta`.

**Tests** (`httpx.MockTransport` o `respx` simulando Sellify):
- alta feliz con 2 recompensas y alta con `premio`/`meta_sellos` (formato viejo);
- `409 slug_ocupado` → la respuesta permite vincular;
- `422` de recompensas inválidas se reenvía con su `codigo`;
- Sellify caído en un pago → `sincronizado=false`, y el reintento lo pasa a `true`;
- Sellify responde `401` → Hatchway responde `502 "Sellify mal configurado"`;
- sin API key de Hatchway → `401`.

---

## 4. C.2 App Flutter

Seguir los patrones existentes: `lib/api/*_api.dart` (Dio), `lib/state/*_store.dart` (provider),
`lib/screens/`, `lib/models/`.

1. `lib/api/sellify_api.dart`, `lib/models/sellify_negocio.dart` (con `List<Recompensa> recompensas`),
   `lib/state/sellify_store.dart`.
2. **Sidebar:** nuevo ítem **"Sellos"**.
3. **Lista (`sellos_screen.dart`):** nombre, cliente, chip de estado (al día verde, por vencer ámbar,
   vencido rojo, inactivo gris, demo azul), `pagado_hasta`, precio, clientes y sellos de 30 días.
   Filtro por estado. Botón **"Nuevo negocio"**.
4. **Asistente "Nuevo negocio"** (3 pasos):
   1. **Cliente:** elegir uno existente o crearlo (nombre, teléfono, correo).
   2. **Negocio:** nombre → slug autogenerado (minúsculas, sin acentos, espacios → `-`, validar con la regex,
      vista previa `https://<slug>.sellos.plicdreft.com`), **editor de recompensas**, horas entre sellos (4),
      plan, precio mensual, colores (3 selectores) + emoji, texto de bienvenida, datos legales.
   3. **Primer pago (opcional):** monto, método, referencia, `cubre_hasta`.
5. **Editor de recompensas** (widget reutilizable, `recompensas_editor.dart`):
   - Arranca con **una fila**: `10 sellos → [premio]`.
   - Cada fila: número de sellos + texto del premio + botón quitar. Botón **"Agregar premio intermedio"**
     (oculto al llegar a 5).
   - Se ordena solo por número de sellos. Errores en línea: repetido, fuera de 1–50, premio vacío.
   - Debajo, **vista previa de la tarjeta**: `meta_sellos` círculos con una marca y el nombre del premio en
     cada sello que tiene recompensa. Es lo que convence al dueño en la venta.
   - Atajos opcionales (botones de plantilla): "Solo meta (10)", "Cada 5 (5 y 10)", "Bienvenida (2 y 10)".
6. **Resultado del alta** (pantalla clave para la venta):
   - URL del negocio + estado del certificado (spinner "Activando HTTPS…" consultando cada 5 s hasta
     `listo`; si `error`, botón **Reintentar**).
   - Credenciales del dueño: correo + contraseña temporal, botón **Copiar** y botón **"Enviar por WhatsApp"**
     (`https://wa.me/52<tel>?text=...` con la URL del panel `/panel`, el correo y la contraseña).
   - Aviso visible: *"Esta contraseña no se volverá a mostrar."*
   - Vista previa del QR y botón **Cartel** (pantalla de C.3), habilitado cuando `certificado == "listo"`.
7. **Detalle (`sello_detail_screen.dart`)**, con pestañas:
   - **Resumen:** estado, vencimiento, métricas, recompensas, URL (abrir), activar/desactivar con confirmación.
   - **Configuración:** campos de Sellify (con el mismo editor de recompensas y la confirmación de la
     sección 1) + precio y notas.
   - **Pagos:** historial, **"Registrar pago"** (monto prellenado con `precio_mensual`, `cubre_hasta`
     sugerido), badge "No sincronizado" con reintento.
   - **Accesos:** crear cajero y resetear contraseña (misma pantalla de credenciales que el alta).
   - **QR y cartel:** ver C.3.
8. **`client_detail_screen.dart`:** si el cliente tiene negocios de Sellito, sección "Sellos" con enlace al detalle.

---

## 5. C.3 QR y cartel (se generan en Hatchway, sin llamar a Sellify)

Reutilizar `pdf` y `printing` (ya los usa `lib/services/quote_pdf_service.dart`). El QR se dibuja con
`pw.BarcodeWidget(barcode: Barcode.qrCode(...))`: **no agregar dependencias** para el PDF.

**Servicio** `lib/services/sellify_cartel_service.dart`:
`Future<Uint8List> generarCartel(SellifyNegocio n, FormatoCartel f)`.

**Reglas del QR (no se pueden romper):**
- Codifica **exactamente** `negocio.url`, sin ruta, query ni parámetros. Si cambia, todos los carteles
  impresos dejan de servir.
- Corrección de errores **nivel M**.
- **Negro sobre blanco** siempre. Los colores del negocio van en el marco y los textos, nunca en el QR.
- **Zona en blanco de 4 módulos** alrededor, sin nada encima. **Sin logo** sobre el QR.
- Tamaño mínimo impreso: **5 cm** en el cartel y **3 cm** en la calcomanía.

**Formatos:**

| Formato | Medida | Uso |
|---|---|---|
| Cartel | A5 vertical (148 × 210 mm) | Mostrador o pared. QR de 9–10 cm |
| Calcomanía | 6 × 6 cm, 6 por hoja carta | Caja, mesas |
| Imagen | PNG 1080 × 1350 px (`Printing.raster`) | Estados de WhatsApp, Instagram |
| **QR solo** | **SVG** + **PNG 2000 × 2000 px** | Diseños propios (Canva, Illustrator, imprenta) |

**QR solo:** fondo **blanco** (no transparente), con la zona en blanco ya incluida. SVG con
`Barcode.qrCode().toSvg(url, ...)` del paquete `barcode` (declararlo explícito en `pubspec.yaml`).
Archivos: `qr-<slug>.svg` y `qr-<slug>.png`. Nota junto a los botones: *"Al diseñar: no cambies los colores
del QR, no le pongas nada encima, imprímelo de al menos 3 cm."*

**Texto de recompensas en el cartel y la imagen:**
- **Una** recompensa: "Junta **10** sellos y llévate **1 refresco**".
- **Varias:** título "Junta sellos y gana" y una línea por premio: "**2** sellos → 1 sticker",
  "**10** sellos → 1 refresco" (la meta en negritas o más grande). Con 4–5 premios, reducir la fuente;
  **nunca** achicar el QR por debajo de 9 cm para que quepa el texto.
- Calcomanía: solo el QR, el nombre y "Escanea para tu tarjeta" (no caben las recompensas).

**Diseño del cartel A5** (de arriba abajo): emoji + nombre del negocio (color primario) · bloque de
recompensas · QR centrado · "Escanea con la cámara de tu celular" · URL en texto pequeño · pie:
"Tarjeta digital por Sellito". Fondo `color_secundario`, textos `color_texto`, recuadro blanco del QR intacto.

**Acciones:** Imprimir (`Printing.layoutPdf`), Guardar PDF/PNG (`file_picker`), Compartir PNG por WhatsApp.

**Protecciones:**
- `certificado != "listo"` → aviso *"El HTTPS aún no está activo: el QR abrirá un error."* e Imprimir
  deshabilitado (la vista previa sí se permite).
- Negocio `inactivo` → aviso antes de imprimir.
- **Test** `test/sellify_cartel_test.dart`: generar el PDF de un negocio con **1** y con **5** recompensas,
  rasterizar y decodificar el QR (`zxing2` en `dev_dependencies`): debe dar exactamente `negocio.url`, y
  con 5 recompensas el QR no debe medir menos de 9 cm.
- **Prueba manual obligatoria** antes del primer cartel entregado: imprimir y escanear con un iPhone y un
  Android de gama baja.

---

## 6. Orden de trabajo

| Paso | Quién | Depende de |
|---|---|---|
| 0. Quitar `client_id`/`requirements` de `/api/projects/` público | Hatchway | — |
| 1. C.3 QR y cartel (con 1 y con varias recompensas) | Hatchway | — |
| 2. C.1 modelo, migración, cliente HTTP, router y tests con stub (contrato v1.2) | Hatchway | — |
| 3. C.2 pantallas Flutter con el stub, incluido el editor de recompensas | Hatchway | 2 |
| 4. **B.2** recompensas en Sellify (modelo, canje, tarjeta, panel, admin API v1.2) | Sellify | — |
| 5. Desplegar la Fase B en el VPS (token en los dos `.env`) | Usuario | — |
| 6. Probar la Fase C contra la Fase B real | Hatchway + usuario | 3, 4, 5 |
| 7. Desplegar la Fase C | Usuario | 6 |

**Si B.2 se retrasa**, la Fase C puede salir a producción igual: el editor se limita a una sola fila y se
manda `premio` + `meta_sellos` (formato v1.1). Hatchway detecta el soporte viendo si la respuesta de
`GET /negocios` trae el campo `recompensas`.

---

## 7. Criterio de terminado

Desde la app de escritorio se puede:

- [ ] Dar de alta un negocio con **2 o más recompensas** y ver la vista previa de la tarjeta
- [ ] Ver su certificado pasar a `listo` y abrir su URL
- [ ] Entregar las credenciales del dueño por WhatsApp
- [ ] Generar e imprimir el cartel con todas las recompensas y un QR que abre la URL correcta
- [ ] Descargar el QR solo en SVG y PNG
- [ ] Cambiar las recompensas de un negocio existente (con la confirmación)
- [ ] Registrar un pago que extiende `pagado_hasta` en Sellify, y reintentar uno no sincronizado
- [ ] Vincular el negocio `demo` existente
- [ ] Crear un cajero y resetear una contraseña

El CLI de Sellify queda solo como respaldo.

