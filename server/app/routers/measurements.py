"""Body progress check-in measurements router with edema & water retention compensation."""

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_db
from app.deps import get_current_user
from app.models import BodyMeasurement, User
from app.schemas import BodyMeasurementIn, BodyMeasurementOut

router = APIRouter(prefix="/api/v1/measurements", tags=["measurements"])

EDEMA_BASE_OFFSET_KG: dict[str, float] = {
    "none": 0.0,
    "mild": 0.5,
    "moderate": 1.0,
    "strong": 1.7,
}

CONDITION_TAG_OFFSETS_KG: dict[str, float] = {
    "not_fasted": 0.5,
    "salty_food": 0.4,
    "hard_workout": 0.4,
    "poor_sleep": 0.3,
    "alcohol": 0.5,
    "creatine": 0.7,
    "cycle": 0.7,
    "illness": 0.4,
}


def estimate_water_offset_kg(weight_kg: float, edema_level: str, condition_tags: list[str]) -> float:
    """Estimate temporary water/food weight offset in kg from edema severity and context tags."""
    total = EDEMA_BASE_OFFSET_KG.get(edema_level, 0.0)
    damping = 0.5 if edema_level != "none" else 1.0
    for tag in dict.fromkeys(condition_tags):
        tag_offset = CONDITION_TAG_OFFSETS_KG.get(tag, 0.0)
        if tag == "not_fasted":
            total += tag_offset
        else:
            total += tag_offset * damping
    cap = min(2.8, round(weight_kg * 0.04, 1))
    return round(min(cap, total), 1)


def _to_out(m: BodyMeasurement) -> BodyMeasurementOut:
    tags = list(m.condition_tags_json or [])
    edema = m.edema_level or "none"
    offset = estimate_water_offset_kg(m.weight_kg, edema, tags)
    adjusted_weight = round(max(30.0, m.weight_kg - offset), 1)

    lean_mass: float | None = None
    if m.body_fat_percent is not None:
        lean_mass = round(adjusted_weight * (1.0 - m.body_fat_percent / 100.0), 1)

    return BodyMeasurementOut(
        id=m.id,
        measured_date=m.measured_date,
        measured_at=m.measured_at,
        weight_kg=m.weight_kg,
        body_fat_percent=m.body_fat_percent,
        lean_body_mass_kg=lean_mass,
        waist_cm=m.waist_cm,
        chest_cm=m.chest_cm,
        arm_cm=m.arm_cm,
        hip_cm=m.hip_cm,
        edema_level=edema,  # type: ignore[arg-type]
        condition_tags=tags,
        estimated_water_offset_kg=offset,
        adjusted_weight_kg=adjusted_weight,
        note=m.note,
    )


@router.get("", response_model=list[BodyMeasurementOut])
async def list_measurements(
    limit: int = Query(default=60, ge=1, le=365),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[BodyMeasurementOut]:
    res = await db.execute(
        select(BodyMeasurement)
        .where(BodyMeasurement.user_id == user.id)
        .order_by(BodyMeasurement.measured_date.desc(), BodyMeasurement.measured_at.desc())
        .limit(limit)
    )
    return [_to_out(m) for m in res.scalars().all()]


@router.post("", response_model=BodyMeasurementOut)
async def create_measurement(
    payload: BodyMeasurementIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> BodyMeasurementOut:
    cleaned_tags = [t for t in dict.fromkeys(payload.condition_tags) if t in CONDITION_TAG_OFFSETS_KG]
    entry = BodyMeasurement(
        user_id=user.id,
        measured_date=payload.measured_date,
        weight_kg=round(payload.weight_kg, 1),
        body_fat_percent=round(payload.body_fat_percent, 1) if payload.body_fat_percent is not None else None,
        waist_cm=round(payload.waist_cm, 1) if payload.waist_cm is not None else None,
        chest_cm=round(payload.chest_cm, 1) if payload.chest_cm is not None else None,
        arm_cm=round(payload.arm_cm, 1) if payload.arm_cm is not None else None,
        hip_cm=round(payload.hip_cm, 1) if payload.hip_cm is not None else None,
        edema_level=payload.edema_level,
        condition_tags_json=cleaned_tags,
        note=payload.note.strip(),
    )
    db.add(entry)

    offset = estimate_water_offset_kg(entry.weight_kg, entry.edema_level, cleaned_tags)
    adjusted_weight = round(max(30.0, entry.weight_kg - offset), 1)

    if payload.sync_profile:
        newer = (
            await db.execute(
                select(BodyMeasurement.id)
                .where(
                    BodyMeasurement.user_id == user.id,
                    BodyMeasurement.measured_date > payload.measured_date,
                )
                .limit(1)
            )
        ).scalar_one_or_none()
        if newer is None:
            user.weight_kg = adjusted_weight
            if entry.body_fat_percent is not None:
                user.body_fat_percent = entry.body_fat_percent

    await db.commit()
    await db.refresh(entry)
    return _to_out(entry)


@router.delete("/{measurement_id}")
async def delete_measurement(
    measurement_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    res = await db.execute(
        select(BodyMeasurement).where(
            BodyMeasurement.id == measurement_id,
            BodyMeasurement.user_id == user.id,
        )
    )
    entry = res.scalar_one_or_none()
    if entry is None:
        raise HTTPException(status_code=404, detail="Замер не найден.")
    await db.delete(entry)
    await db.commit()
    return {"status": "deleted"}
