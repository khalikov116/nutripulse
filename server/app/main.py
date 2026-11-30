"""FastAPI application entrypoint for NutriPulse backend."""

from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import get_settings
from app.database import init_db
from app.routers import groups, health, meals, measurements, patterns, users, wellness


@asynccontextmanager
async def lifespan(_app: FastAPI):
    await init_db()
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title="NutriPulse API",
        version=settings.app_version,
        description="Бэкенд для нативного iOS-приложения NutriPulse: КБЖУ, витаминная диета, ИИ-анализ фото и мультиплеер.",
        lifespan=lifespan,
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.include_router(health.router)
    app.include_router(users.router)
    app.include_router(meals.router)
    app.include_router(patterns.router)
    app.include_router(groups.router)
    app.include_router(measurements.router)
    app.include_router(wellness.router)
    return app


app = create_app()
