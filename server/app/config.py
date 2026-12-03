"""Application configuration loaded from environment / .env."""

from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Server configuration settings."""

    gemini_api_key: str = ""
    gemini_model: str = "gemini-3.5-flash-lite"
    admin_device_token: str = ""
    database_url: str = "sqlite+aiosqlite:///./nutripulse.db"
    host: str = "0.0.0.0"
    port: int = 8000
    app_version: str = "1.3.0"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return cached Settings instance."""
    return Settings()
