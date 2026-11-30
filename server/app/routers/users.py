"""User profile, BMI, daily nutrition targets, and vitamin preferences endpoints."""

from fastapi import APIRouter, Depends
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.database import get_db
from app.deps import get_current_user
from app.models import User, VitaminPreference
from app.schemas import UserMeResponse, UserProfileIn, UserProfileOut, VitaminPreferenceOut
from app.services.nutrition import calculate_daily_plan

router = APIRouter(prefix="/api/v1/users", tags=["users"])


def _build_user_me(user: User) -> UserMeResponse:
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
    profile_out = UserProfileOut(
        id=user.id,
        display_name=user.display_name,
        sex=user.sex,  # type: ignore[arg-type]
        age=user.age,
        height_cm=user.height_cm,
        weight_kg=user.weight_kg,
        activity_level=user.activity_level,  # type: ignore[arg-type]
        goal=user.goal,  # type: ignore[arg-type]
        body_fat_percent=user.body_fat_percent,
        target_body_fat_percent=user.target_body_fat_percent,
        target_weight_kg=user.target_weight_kg,
        calorie_adjustment=user.calorie_adjustment,
        vitamin_preferences=vit_out,
    )
    return UserMeResponse(profile=profile_out, plan=plan)


@router.get("/me", response_model=UserMeResponse)
async def get_me(user: User = Depends(get_current_user)) -> UserMeResponse:
    return _build_user_me(user)


@router.post("/profile", response_model=UserMeResponse)
async def upsert_profile(
    payload: UserProfileIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserMeResponse:
    user.display_name = payload.display_name.strip()
    user.sex = payload.sex
    user.age = payload.age
    user.height_cm = payload.height_cm
    user.weight_kg = payload.weight_kg
    user.activity_level = payload.activity_level
    user.goal = payload.goal
    user.body_fat_percent = payload.body_fat_percent
    user.target_body_fat_percent = payload.target_body_fat_percent
    user.target_weight_kg = payload.target_weight_kg
    user.calorie_adjustment = payload.calorie_adjustment

    await db.execute(delete(VitaminPreference).where(VitaminPreference.user_id == user.id))
    for vp in payload.vitamin_preferences:
        db.add(
            VitaminPreference(
                user_id=user.id,
                vitamin_key=vp.vitamin_key,
                status=vp.status,
                custom_limit=vp.custom_limit,
            )
        )
    await db.commit()

    stmt = (
        select(User)
        .options(selectinload(User.vitamin_preferences))
        .where(User.id == user.id)
        .execution_options(populate_existing=True)
    )
    refreshed = (await db.execute(stmt)).scalar_one()
    return _build_user_me(refreshed)
