"""Meal analysis (text + photo), meal logging, day summary, and 14-day history endpoints."""

import base64
from datetime import date, timedelta
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.database import get_db
from app.deps import get_current_user
from app.models import FoodPattern, MealItem, MealLog, User
from app.schemas import (
    AnalyzeMealJsonRequest,
    AnalyzeMealResponse,
    CreateMealRequest,
    DayHistoryPointOut,
    DaySummaryResponse,
    MacroNutrientsSchema,
    MealItemSchema,
    MealLogOut,
    MealType,
    VitaminPreferenceOut,
)
from app.services.ai_analyzer import analyze_meal
from app.services.nutrition import (
    build_vitamin_progress,
    calculate_adherence_score,
    calculate_daily_plan,
    calculate_streak_days,
    evaluate_vitamin_warnings,
)
from app.services.patterns import learn_patterns_from_items

router = APIRouter(prefix="/api/v1/meals", tags=["meals"])


async def _get_day_micros(db: AsyncSession, user_id: str, target_date: str) -> dict[str, float]:
    res = await db.execute(
        select(MealLog).where(MealLog.user_id == user_id, MealLog.logged_date == target_date)
    )
    micros: dict[str, float] = {}
    for meal in res.scalars().all():
        for k, v in (meal.micronutrients_json or {}).items():
            micros[k] = round(micros.get(k, 0.0) + v, 2)
    return micros


def _meal_to_out(meal: MealLog) -> MealLogOut:
    return MealLogOut(
        id=meal.id,
        logged_date=meal.logged_date,
        logged_at=meal.logged_at,
        meal_type=meal.meal_type,  # type: ignore[arg-type]
        raw_input_text=meal.raw_input_text,
        input_source=meal.input_source,  # type: ignore[arg-type]
        totals=MacroNutrientsSchema(
            calories=meal.total_calories,
            protein=meal.total_protein,
            fat=meal.total_fat,
            carbs=meal.total_carbs,
            fiber=meal.total_fiber,
        ),
        micronutrients=meal.micronutrients_json or {},
        notes=meal.notes,
        warnings=meal.ai_warnings_json or [],
        items=[
            MealItemSchema(
                id=i.id,
                name=i.name,
                grams=i.grams,
                price_rub=i.price_rub,
                calories=i.calories,
                protein=i.protein,
                fat=i.fat,
                carbs=i.carbs,
                fiber=i.fiber,
                micronutrients=i.micronutrients_json or {},
                matched_pattern_id=i.matched_pattern_id,
            )
            for i in meal.items
        ],
    )


async def _run_analysis(
    db: AsyncSession,
    user: User,
    text: str,
    image_bytes: bytes | None,
    logged_date: str | None,
) -> AnalyzeMealResponse:
    target_date = logged_date or date.today().isoformat()
    vit_out = [VitaminPreferenceOut.model_validate(v) for v in user.vitamin_preferences]
    plan = calculate_daily_plan(
        sex=user.sex,
        age=user.age,
        height_cm=user.height_cm,
        weight_kg=user.weight_kg,
        activity_level=user.activity_level,
        goal=user.goal,
        vitamin_preferences=vit_out,
        body_fat_percent=user.body_fat_percent,
        target_body_fat_percent=user.target_body_fat_percent,
        target_weight_kg=user.target_weight_kg,
        calorie_adjustment=user.calorie_adjustment,
    )
    pat_res = await db.execute(select(FoodPattern).where(FoodPattern.user_id == user.id))
    patterns = list(pat_res.scalars().all())
    day_micros = await _get_day_micros(db, user.id, target_date)

    return await analyze_meal(
        text=text,
        image_bytes=image_bytes,
        patterns=patterns,
        vitamin_targets=plan.vitamin_targets,
        daily_micros_before=day_micros,
    )


@router.post("/analyze", response_model=AnalyzeMealResponse)
async def analyze_meal_multipart(
    text: str = Form(""),
    meal_type: MealType = Form("lunch"),  # noqa: ARG001
    logged_date: str | None = Form(None),
    image: UploadFile | None = File(None),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AnalyzeMealResponse:
    image_bytes = await image.read() if image is not None else None
    if not text.strip() and not image_bytes:
        raise HTTPException(status_code=400, detail="Введите описание блюда или прикрепите фото.")
    return await _run_analysis(db, user, text=text, image_bytes=image_bytes, logged_date=logged_date)


@router.post("/analyze-json", response_model=AnalyzeMealResponse)
async def analyze_meal_json(
    payload: AnalyzeMealJsonRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AnalyzeMealResponse:
    image_bytes: bytes | None = None
    if payload.image_base64:
        try:
            image_bytes = base64.b64decode(payload.image_base64)
        except Exception as exc:
            raise HTTPException(status_code=400, detail="Некорректный формат изображения base64.") from exc
    if not payload.text.strip() and not image_bytes:
        raise HTTPException(status_code=400, detail="Введите описание блюда или прикрепите фото.")
    return await _run_analysis(
        db,
        user,
        text=payload.text,
        image_bytes=image_bytes,
        logged_date=payload.logged_date,
    )


@router.post("", response_model=MealLogOut)
async def create_meal(
    payload: CreateMealRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MealLogOut:
    total_calories = round(sum(i.calories for i in payload.items), 1)
    total_protein = round(sum(i.protein for i in payload.items), 1)
    total_fat = round(sum(i.fat for i in payload.items), 1)
    total_carbs = round(sum(i.carbs for i in payload.items), 1)
    total_fiber = round(sum(i.fiber for i in payload.items), 1)
    micros: dict[str, float] = {}
    for item in payload.items:
        for k, v in item.micronutrients.items():
            micros[k] = round(micros.get(k, 0.0) + v, 2)

    meal = MealLog(
        user_id=user.id,
        logged_date=payload.logged_date,
        meal_type=payload.meal_type,
        raw_input_text=payload.raw_input_text,
        input_source=payload.input_source,
        total_calories=total_calories,
        total_protein=total_protein,
        total_fat=total_fat,
        total_carbs=total_carbs,
        total_fiber=total_fiber,
        micronutrients_json=micros,
        notes=payload.notes,
        ai_warnings_json=payload.warnings,
    )
    for item in payload.items:
        meal.items.append(
            MealItem(
                name=item.name,
                grams=item.grams,
                price_rub=item.price_rub,
                calories=item.calories,
                protein=item.protein,
                fat=item.fat,
                carbs=item.carbs,
                fiber=item.fiber,
                micronutrients_json=item.micronutrients,
                matched_pattern_id=item.matched_pattern_id,
            )
        )
    db.add(meal)

    if payload.save_patterns:
        await learn_patterns_from_items(db, user.id, payload.items)

    await db.commit()
    stmt = select(MealLog).options(selectinload(MealLog.items)).where(MealLog.id == meal.id)
    saved = (await db.execute(stmt)).scalar_one()
    return _meal_to_out(saved)


@router.get("/day", response_model=DaySummaryResponse)
async def get_day_summary(
    date_str: str = Query(default_factory=lambda: date.today().isoformat(), alias="date"),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DaySummaryResponse:
    try:
        ref_date = date.fromisoformat(date_str)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Дата должна быть в формате YYYY-MM-DD.") from exc

    vit_out = [VitaminPreferenceOut.model_validate(v) for v in user.vitamin_preferences]
    plan = calculate_daily_plan(
        sex=user.sex,
        age=user.age,
        height_cm=user.height_cm,
        weight_kg=user.weight_kg,
        activity_level=user.activity_level,
        goal=user.goal,
        vitamin_preferences=vit_out,
        body_fat_percent=user.body_fat_percent,
        target_body_fat_percent=user.target_body_fat_percent,
        target_weight_kg=user.target_weight_kg,
        calorie_adjustment=user.calorie_adjustment,
    )

    lookback_start = (ref_date - timedelta(days=30)).isoformat()
    res = await db.execute(
        select(MealLog)
        .options(selectinload(MealLog.items))
        .where(
            MealLog.user_id == user.id,
            MealLog.logged_date >= lookback_start,
            MealLog.logged_date <= date_str,
        )
        .order_by(MealLog.logged_at.asc())
    )
    all_meals = list(res.scalars().all())
    by_date: dict[str, list[MealLog]] = {}
    for m in all_meals:
        by_date.setdefault(m.logged_date, []).append(m)

    date_scores: dict[str, int] = {}
    for d_key, day_list in by_date.items():
        day_consumed = MacroNutrientsSchema(
            calories=round(sum(x.total_calories for x in day_list), 1),
            protein=round(sum(x.total_protein for x in day_list), 1),
            fat=round(sum(x.total_fat for x in day_list), 1),
            carbs=round(sum(x.total_carbs for x in day_list), 1),
            fiber=round(sum(x.total_fiber for x in day_list), 1),
        )
        date_scores[d_key] = calculate_adherence_score(day_consumed, plan.target_macros, user.goal).total_score

    day_meals = by_date.get(date_str, [])
    totals = MacroNutrientsSchema(
        calories=round(sum(m.total_calories for m in day_meals), 1),
        protein=round(sum(m.total_protein for m in day_meals), 1),
        fat=round(sum(m.total_fat for m in day_meals), 1),
        carbs=round(sum(m.total_carbs for m in day_meals), 1),
        fiber=round(sum(m.total_fiber for m in day_meals), 1),
    )
    micros: dict[str, float] = {}
    for m in day_meals:
        for k, v in (m.micronutrients_json or {}).items():
            micros[k] = round(micros.get(k, 0.0) + v, 2)

    adherence = calculate_adherence_score(totals, plan.target_macros, user.goal)
    streak = calculate_streak_days(date_scores, reference_date=ref_date)
    vit_progress = build_vitamin_progress(micros, plan.vitamin_targets)
    day_warnings = evaluate_vitamin_warnings(
        item_micros=micros,
        daily_micros_before={},
        vitamin_targets=plan.vitamin_targets,
    )

    return DaySummaryResponse(
        date=date_str,
        meals=[_meal_to_out(m) for m in day_meals],
        totals=totals,
        targets=plan.target_macros,
        adherence=adherence,
        streak_days=streak,
        vitamin_progress=vit_progress,
        warnings=day_warnings,
    )


@router.get("/history", response_model=list[DayHistoryPointOut])
async def get_history(
    days: int = Query(default=14, ge=1, le=90),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[DayHistoryPointOut]:
    vit_out = [VitaminPreferenceOut.model_validate(v) for v in user.vitamin_preferences]
    plan = calculate_daily_plan(
        sex=user.sex,
        age=user.age,
        height_cm=user.height_cm,
        weight_kg=user.weight_kg,
        activity_level=user.activity_level,
        goal=user.goal,
        vitamin_preferences=vit_out,
        body_fat_percent=user.body_fat_percent,
        target_body_fat_percent=user.target_body_fat_percent,
        target_weight_kg=user.target_weight_kg,
        calorie_adjustment=user.calorie_adjustment,
    )
    end_date = date.today()
    start_date = end_date - timedelta(days=days - 1)
    res = await db.execute(
        select(MealLog).where(
            MealLog.user_id == user.id,
            MealLog.logged_date >= start_date.isoformat(),
            MealLog.logged_date <= end_date.isoformat(),
        )
    )
    by_date: dict[str, list[MealLog]] = {}
    for m in res.scalars().all():
        by_date.setdefault(m.logged_date, []).append(m)

    points: list[DayHistoryPointOut] = []
    for offset in range(days):
        d = (start_date + timedelta(days=offset)).isoformat()
        day_meals = by_date.get(d, [])
        consumed = MacroNutrientsSchema(
            calories=round(sum(m.total_calories for m in day_meals), 1),
            protein=round(sum(m.total_protein for m in day_meals), 1),
            fat=round(sum(m.total_fat for m in day_meals), 1),
            carbs=round(sum(m.total_carbs for m in day_meals), 1),
            fiber=round(sum(m.total_fiber for m in day_meals), 1),
        )
        score = calculate_adherence_score(consumed, plan.target_macros, user.goal).total_score
        points.append(
            DayHistoryPointOut(
                date=d,
                calories=consumed.calories,
                target_calories=plan.target_macros.calories,
                protein=consumed.protein,
                fat=consumed.fat,
                carbs=consumed.carbs,
                fiber=consumed.fiber,
                adherence_score=score,
                meals_count=len(day_meals),
            )
        )
    return points


@router.delete("/{meal_id}")
async def delete_meal(
    meal_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    res = await db.execute(select(MealLog).where(MealLog.id == meal_id, MealLog.user_id == user.id))
    meal = res.scalar_one_or_none()
    if meal is None:
        raise HTTPException(status_code=404, detail="Приём пищи не найден.")
    await db.delete(meal)
    await db.commit()
    return {"status": "deleted"}
