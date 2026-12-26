from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api.auth import router as auth_router
from app.api.health import router
from app.api.offers import router as offers_router
from app.database.connection import engine


@asynccontextmanager
async def lifespan(app: FastAPI):
    yield
    engine.dispose()


app = FastAPI(
    title="Fresh Guard AI",
    version="0.1.0",
    description="Shipment monitoring and trade management.",
    lifespan=lifespan,
)
app.include_router(router)
app.include_router(auth_router)
app.include_router(offers_router)
