"""App FastAPI, lifespan y middlewares."""

from fastapi import FastAPI
from prometheus_client import make_asgi_app

from lester.serving.routers import health

app = FastAPI(title="Lester", version="0.1.0")
app.include_router(health.router)
app.mount("/metrics", make_asgi_app())
