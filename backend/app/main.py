import asyncio
import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api.auth import router as auth_router
from app.api.monitoring import router as monitoring_router
from app.api.health import router
from app.api.offers import router as offers_router
from app.api.import_requests import router as requests_router
from app.api.notifications import router as notifications_router
from app.api.shipments import router as shipments_router
from app.services.shipments import scheduler
from app.database.connection import engine


async def monitor_queue(stop):
    from app.monitor_worker import consume
    while not stop.is_set():
        try:
            await asyncio.to_thread(consume, stop=stop)
        except Exception:
            logging.getLogger(__name__).exception("Monitoring queue unavailable")
        try:
            await asyncio.wait_for(stop.wait(), timeout=5)
        except asyncio.TimeoutError:
            pass


@asynccontextmanager
async def lifespan(app: FastAPI):
    stop = asyncio.Event()
    worker = asyncio.create_task(scheduler(stop))
    monitor = None if os.getenv("FG_TEST_SCHEMA") else asyncio.create_task(monitor_queue(stop))
    try:
        yield
    finally:
        stop.set()
        await worker
        if monitor:
            await monitor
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
app.include_router(requests_router)
app.include_router(notifications_router)
app.include_router(shipments_router)
app.include_router(monitoring_router)
