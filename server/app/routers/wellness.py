"""Daily wellness, Apple Watch / pedometer activity, sleep, wellbeing, and warm-up sessions router."""

from datetime import date, datetime, timedelta, timezone
from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_db
from app.deps import get_current_user
from app.models import DailyWellness, User
from app.schemas import DailyWellnessIn, DailyWellnessOut

router = APIRouter(prefix="/api/v1/wellness", tags=["wellness"])


def _to_out(row: DailyWellness) -> DailyWellnessOut:
    return DailyWellnessOut(
        id=row.id,
        log_date=row.log_date,
        steps=row.steps,
        active_calories=row.active_calories,
        sleep_hours=row.sleep_hours,
        sleep_quality=row.sleep_quality,
        resting_hr=row.resting_hr,
        energy_level=row.energy_level,
        mood_level=row.mood_level,
        stress_level=row.stress_level,
        back_comfort=row.back_comfort,
        muscle_soreness=row.muscle_soreness,
        salty_or_late_meal=row.salty_or_late_meal,
        stretch_sessions_done=row.stretch_sessions_done,
        source=row.source,
        updated_at=row.updated_at,
    )


@router.get("/day", response_model=DailyWellnessOut)
async def get_wellness_day(
    date_str: str = Query(default_factory=lambda: date.today().isoformat(), alias="date"),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DailyWellnessOut:
    res = await db.execute(
        select(DailyWellness).where(
            DailyWellness.user_id == user.id,
            DailyWellness.log_date == date_str,
        )
    )
    row = res.scalar_one_or_none()
    if row is None:
        return DailyWellnessOut(
            id="",
            log_date=date_str,
            steps=0,
            active_calories=0.0,
            muscle_soreness=False,
            salty_or_late_meal=False,
            stretch_sessions_done=0,
            source="manual",
            updated_at=datetime.now(timezone.utc),
        )
    return _to_out(row)


@router.post("/day", response_model=DailyWellnessOut)
async def upsert_wellness_day(
    payload: DailyWellnessIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DailyWellnessOut:
    res = await db.execute(
        select(DailyWellness).where(
            DailyWellness.user_id == user.id,
            DailyWellness.log_date == payload.log_date,
        )
    )
    row = res.scalar_one_or_none()
    is_shortcut = payload.source == "watch_shortcut"

    if row is None:
        row = DailyWellness(
            user_id=user.id,
            log_date=payload.log_date,
            steps=payload.steps or 0,
            active_calories=round(payload.active_calories or 0.0, 1),
            sleep_hours=round(payload.sleep_hours, 2) if payload.sleep_hours is not None else None,
            sleep_quality=payload.sleep_quality,
            resting_hr=payload.resting_hr,
            energy_level=payload.energy_level,
            mood_level=payload.mood_level,
            stress_level=payload.stress_level,
            back_comfort=payload.back_comfort,
            muscle_soreness=bool(payload.muscle_soreness) if payload.muscle_soreness is not None else False,
            salty_or_late_meal=bool(payload.salty_or_late_meal) if payload.salty_or_late_meal is not None else False,
            stretch_sessions_done=payload.stretch_sessions_done or 0,
            source=payload.source,
        )
        db.add(row)
    else:
        if payload.steps is not None and (not is_shortcut or payload.steps > 0):
            row.steps = payload.steps
        if payload.active_calories is not None and (not is_shortcut or payload.active_calories > 0):
            row.active_calories = round(payload.active_calories, 1)
        if payload.sleep_hours is not None:
            row.sleep_hours = round(payload.sleep_hours, 2)
        elif not is_shortcut:
            row.sleep_hours = None
        if payload.sleep_quality is not None or not is_shortcut:
            row.sleep_quality = payload.sleep_quality if payload.sleep_quality is not None else row.sleep_quality
        if payload.resting_hr is not None:
            row.resting_hr = payload.resting_hr
        elif not is_shortcut:
            row.resting_hr = None

        if not is_shortcut:
            row.energy_level = payload.energy_level
            row.mood_level = payload.mood_level
            row.stress_level = payload.stress_level
            row.back_comfort = payload.back_comfort
            if payload.muscle_soreness is not None:
                row.muscle_soreness = payload.muscle_soreness
            if payload.salty_or_late_meal is not None:
                row.salty_or_late_meal = payload.salty_or_late_meal
            if payload.stretch_sessions_done is not None:
                row.stretch_sessions_done = payload.stretch_sessions_done
        else:
            if payload.energy_level is not None:
                row.energy_level = payload.energy_level
            if payload.mood_level is not None:
                row.mood_level = payload.mood_level
            if payload.stress_level is not None:
                row.stress_level = payload.stress_level
            if payload.back_comfort is not None:
                row.back_comfort = payload.back_comfort
            if payload.muscle_soreness is not None:
                row.muscle_soreness = payload.muscle_soreness
            if payload.salty_or_late_meal is not None:
                row.salty_or_late_meal = payload.salty_or_late_meal
            if payload.stretch_sessions_done is not None:
                row.stretch_sessions_done = max(row.stretch_sessions_done, payload.stretch_sessions_done)

        row.source = payload.source

    await db.commit()
    await db.refresh(row)
    return _to_out(row)


@router.get("/history", response_model=list[DailyWellnessOut])
async def get_wellness_history(
    days: int = Query(default=14, ge=1, le=90),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DailyWellnessOut]:
    start_date = (date.today() - timedelta(days=days - 1)).isoformat()
    res = await db.execute(
        select(DailyWellness)
        .where(
            DailyWellness.user_id == user.id,
            DailyWellness.log_date >= start_date,
        )
        .order_by(DailyWellness.log_date.desc())
    )
    return [_to_out(r) for r in res.scalars().all()]
