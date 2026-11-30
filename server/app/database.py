"""Async SQLAlchemy engine, session factory, and SQLite WAL configuration."""

from collections.abc import AsyncGenerator
from sqlalchemy import event, text
from sqlalchemy.ext.asyncio import AsyncEngine, AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase

from app.config import get_settings


class Base(DeclarativeBase):
    """Declarative base for ORM models."""


def _configure_sqlite_pragma(dbapi_connection, _connection_record) -> None:
    cursor = dbapi_connection.cursor()
    cursor.execute("PRAGMA journal_mode=WAL;")
    cursor.execute("PRAGMA foreign_keys=ON;")
    cursor.execute("PRAGMA synchronous=NORMAL;")
    cursor.close()


def create_engine_and_session(database_url: str | None = None) -> tuple[AsyncEngine, async_sessionmaker[AsyncSession]]:
    """Create an async SQLAlchemy engine and session maker."""
    url = database_url or get_settings().database_url
    engine = create_async_engine(url, echo=False, future=True)
    if url.startswith("sqlite"):
        event.listen(engine.sync_engine, "connect", _configure_sqlite_pragma)
    session_factory = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)
    return engine, session_factory


engine, AsyncSessionLocal = create_engine_and_session()


async def _ensure_user_columns(conn) -> None:
    """Idempotently add new User columns for existing SQLite databases."""
    res = await conn.execute(text("PRAGMA table_info(users)"))
    existing = {row[1] for row in res.fetchall()}
    migrations = {
        "body_fat_percent": "ALTER TABLE users ADD COLUMN body_fat_percent FLOAT",
        "target_body_fat_percent": "ALTER TABLE users ADD COLUMN target_body_fat_percent FLOAT",
        "target_weight_kg": "ALTER TABLE users ADD COLUMN target_weight_kg FLOAT",
        "calorie_adjustment": "ALTER TABLE users ADD COLUMN calorie_adjustment INTEGER NOT NULL DEFAULT 0",
    }
    for col_name, ddl in migrations.items():
        if col_name not in existing:
            await conn.execute(text(ddl))


async def _ensure_measurement_columns(conn) -> None:
    """Idempotently add new BodyMeasurement columns for existing SQLite databases."""
    res = await conn.execute(text("PRAGMA table_info(body_measurements)"))
    existing = {row[1] for row in res.fetchall()}
    if not existing:
        return
    migrations = {
        "edema_level": "ALTER TABLE body_measurements ADD COLUMN edema_level VARCHAR(16) NOT NULL DEFAULT 'none'",
        "condition_tags_json": "ALTER TABLE body_measurements ADD COLUMN condition_tags_json JSON NOT NULL DEFAULT '[]'",
    }
    for col_name, ddl in migrations.items():
        if col_name not in existing:
            await conn.execute(text(ddl))


async def init_db(target_engine: AsyncEngine | None = None) -> None:
    """Create all database tables if they do not exist and apply light migrations."""
    import app.models  # noqa: F401

    eng = target_engine or engine
    async with eng.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        if eng.url.drivername.startswith("sqlite"):
            await _ensure_user_columns(conn)
            await _ensure_measurement_columns(conn)


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """FastAPI dependency yielding an async DB session."""
    async with AsyncSessionLocal() as session:
        yield session
