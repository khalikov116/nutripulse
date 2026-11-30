"""Shared FastAPI dependencies (device-token authentication & user lookup)."""

from fastapi import Depends, Header
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.database import get_db
from app.models import User


async def get_current_user(
    x_device_token: str = Header(..., alias="X-Device-Token", min_length=4, max_length=128),
    db: AsyncSession = Depends(get_db),
) -> User:
    """Resolve user by X-Device-Token header, creating a default profile if new."""
    stmt = (
        select(User)
        .options(selectinload(User.vitamin_preferences))
        .where(User.device_token == x_device_token)
    )
    res = await db.execute(stmt)
    user = res.scalar_one_or_none()
    if user is None:
        user = User(device_token=x_device_token)
        db.add(user)
        await db.commit()
        await db.refresh(user)
        res = await db.execute(stmt)
        user = res.scalar_one()
    return user
