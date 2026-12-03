from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.routers import projects
from app.routers import images
from app.routers import posts
from app.routers import price_catalog
from app.routers import quotes
from app.routers import clients
from app.routers import payments
from app.routers import sellify

# *En producción se apaga Swagger/ReDoc/OpenAPI — documentan rutas de
# escritura y no tienen por qué ser públicos.
_is_prod = settings.env == "production"
app = FastAPI(
    docs_url=None if _is_prod else "/docs",
    redoc_url=None if _is_prod else "/redoc",
    openapi_url=None if _is_prod else "/openapi.json",
)

# *CORS — solo el portafolio necesita esto (la app de escritorio no es un
# navegador, no aplica CORS). Nunca con credenciales + wildcard.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["https://plicdreft.com", "https://www.plicdreft.com"],
    allow_credentials=False,
    allow_methods=["GET"],
    allow_headers=["*"],
)

# *Routers
app.include_router(projects.router)
app.include_router(images.router)
app.include_router(posts.router)
app.include_router(price_catalog.router)
app.include_router(quotes.router)
app.include_router(clients.router)
app.include_router(payments.router)
app.include_router(sellify.router)

# *Endpoint root
@app.get("/")
def root():
    return {"message": "Hatchway API"}

