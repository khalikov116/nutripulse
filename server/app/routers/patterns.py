"""CRUD endpoints for learned food patterns (frequent dishes and price-to-grams habits)."""

from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_db
from app.deps import get_current_user
from app.models import FoodPattern, User
from app.schemas import FoodPatternIn, FoodPatternOut, FoodPatternUpdate
from app.services.patterns import normalize_ru

router = APIRouter(prefix="/api/v1/patterns", tags=["patterns"])


def _pattern_to_out(p: FoodPattern) -> FoodPatternOut:
    return FoodPatternOut(
        id=p.id,
        name=p.name,
        aliases=p.aliases_json or [],
        pricing_mode=p.pricing_mode,  # type: ignore[arg-type]
        default_grams=p.default_grams,
        default_price_rub=p.default_price_rub,
        price_per_kg_rub=p.price_per_kg_rub,
        calories_per_100g=p.calories_per_100g,
        protein_per_100g=p.protein_per_100g,
        fat_per_100g=p.fat_per_100g,
        carbs_per_100g=p.carbs_per_100g,
        fiber_per_100g=p.fiber_per_100g,
        micronutrients_per_100g=p.micronutrients_per_100g_json or {},
        use_count=p.use_count,
        last_used_at=p.last_used_at,
    )


@router.get("", response_model=list[FoodPatternOut])
async def list_patterns(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[FoodPatternOut]:
    res = await db.execute(
        select(FoodPattern)
        .where(FoodPattern.user_id == user.id)
        .order_by(FoodPattern.use_count.desc(), FoodPattern.last_used_at.desc())
    )
    return [_pattern_to_out(p) for p in res.scalars().all()]


@router.post("", response_model=FoodPatternOut)
async def create_pattern(
    payload: FoodPatternIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FoodPatternOut:
    price_per_kg = payload.price_per_kg_rub
    if price_per_kg is None and payload.default_price_rub:
        price_per_kg = round((payload.default_price_rub / payload.default_grams) * 1000.0, 1)

    aliases = [normalize_ru(a) for a in payload.aliases if a.strip()]
    norm_name = normalize_ru(payload.name)
    if norm_name not in aliases:
        aliases.insert(0, norm_name)

    pattern = FoodPattern(
        user_id=user.id,
        name=payload.name.strip(),
        aliases_json=aliases,
        pricing_mode=payload.pricing_mode,
        default_grams=payload.default_grams,
        default_price_rub=payload.default_price_rub,
        price_per_kg_rub=price_per_kg,
        calories_per_100g=payload.calories_per_100g,
        protein_per_100g=payload.protein_per_100g,
        fat_per_100g=payload.fat_per_100g,
        carbs_per_100g=payload.carbs_per_100g,
        fiber_per_100g=payload.fiber_per_100g,
        micronutrients_per_100g_json=payload.micronutrients_per_100g,
        use_count=1,
        last_used_at=datetime.now(timezone.utc),
    )
    db.add(pattern)
    await db.commit()
    await db.refresh(pattern)
    return _pattern_to_out(pattern)


@router.patch("/{pattern_id}", response_model=FoodPatternOut)
async def update_pattern(
    pattern_id: str,
    payload: FoodPatternUpdate,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FoodPatternOut:
    res = await db.execute(
        select(FoodPattern).where(FoodPattern.id == pattern_id, FoodPattern.user_id == user.id)
    )
    pattern = res.scalar_one_or_none()
    if pattern is None:
        raise HTTPException(status_code=404, detail="Паттерн не найден.")

    if payload.name is not None:
        pattern.name = payload.name.strip()
    if payload.aliases is not None:
        pattern.aliases_json = [normalize_ru(a) for a in payload.aliases if a.strip()]
    if payload.pricing_mode is not None:
        pattern.pricing_mode = payload.pricing_mode
    if payload.default_grams is not None:
        pattern.default_grams = payload.default_grams
    if payload.default_price_rub is not None:
        pattern.default_price_rub = payload.default_price_rub
    if payload.price_per_kg_rub is not None:
        pattern.price_per_kg_rub = payload.price_per_kg_rub
    if payload.calories_per_100g is not None:
        pattern.calories_per_100g = payload.calories_per_100g
    if payload.protein_per_100g is not None:
        pattern.protein_per_100g = payload.protein_per_100g
    if payload.fat_per_100g is not None:
        pattern.fat_per_100g = payload.fat_per_100g
    if payload.carbs_per_100g is not None:
        pattern.carbs_per_100g = payload.carbs_per_100g
    if payload.fiber_per_100g is not None:
        pattern.fiber_per_100g = payload.fiber_per_100g
    if payload.micronutrients_per_100g is not None:
        pattern.micronutrients_per_100g_json = payload.micronutrients_per_100g

    await db.commit()
    await db.refresh(pattern)
    return _pattern_to_out(pattern)


@router.delete("/{pattern_id}")
async def delete_pattern(
    pattern_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    res = await db.execute(
        select(FoodPattern).where(FoodPattern.id == pattern_id, FoodPattern.user_id == user.id)
    )
    pattern = res.scalar_one_or_none()
    if pattern is None:
        raise HTTPException(status_code=404, detail="Паттерн не найден.")
    await db.delete(pattern)
    await db.commit()
    return {"status": "deleted"}
