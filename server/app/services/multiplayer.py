"""Multiplayer group leaderboard, goal-fair adherence comparison, and reactions."""

from datetime import date, timedelta
import secrets
import string
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Group, GroupMember, GroupReaction, MealLog, User, VitaminPreference
from app.schemas import (
    GroupLeaderboardOut,
    GroupSummaryOut,
    LeaderboardMemberOut,
    MacroNutrientsSchema,
    ReactionCountOut,
    ReactionEmojiType,
)
from app.services.nutrition import (
    calculate_adherence_score,
    calculate_daily_plan,
    calculate_streak_days,
)


ALLOWED_EMOJIS: tuple[ReactionEmojiType, ...] = ("🔥", "💪", "👏", "🥗")


def generate_invite_code(length: int = 6) -> str:
    alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    return "".join(secrets.choice(alphabet) for _ in range(length))


async def build_group_summary(db: AsyncSession, group: Group) -> GroupSummaryOut:
    members_res = await db.execute(select(GroupMember).where(GroupMember.group_id == group.id))
    members = members_res.scalars().all()
    return GroupSummaryOut(
        id=group.id,
        name=group.name,
        invite_code=group.invite_code,
        member_count=len(members),
        created_at=group.created_at,
    )


async def build_group_leaderboard(
    db: AsyncSession,
    group: Group,
    target_date_str: str,
    viewer_user_id: str,
) -> GroupLeaderboardOut:
    target_date = date.fromisoformat(target_date_str)
    lookback_start = (target_date - timedelta(days=30)).isoformat()

    members_res = await db.execute(
        select(User)
        .join(GroupMember, GroupMember.user_id == User.id)
        .where(GroupMember.group_id == group.id)
    )
    users = list(members_res.scalars().all())

    reactions_res = await db.execute(
        select(GroupReaction).where(
            GroupReaction.group_id == group.id,
            GroupReaction.target_date == target_date_str,
        )
    )
    reactions = list(reactions_res.scalars().all())

    leaderboard_rows: list[LeaderboardMemberOut] = []

    for user in users:
        vit_res = await db.execute(
            select(VitaminPreference).where(VitaminPreference.user_id == user.id)
        )
        vit_prefs = [(v.vitamin_key, v.status, v.custom_limit) for v in vit_res.scalars().all()]
        plan = calculate_daily_plan(
            sex=user.sex,
            age=user.age,
            height_cm=user.height_cm,
            weight_kg=user.weight_kg,
            activity_level=user.activity_level,
            goal=user.goal,
            vitamin_preferences=vit_prefs,
            body_fat_percent=user.body_fat_percent,
            target_body_fat_percent=user.target_body_fat_percent,
            target_weight_kg=user.target_weight_kg,
            calorie_adjustment=user.calorie_adjustment,
        )

        meals_res = await db.execute(
            select(MealLog).where(
                MealLog.user_id == user.id,
                MealLog.logged_date >= lookback_start,
                MealLog.logged_date <= target_date_str,
            )
        )
        meals = list(meals_res.scalars().all())

        by_date: dict[str, list[MealLog]] = {}
        for meal in meals:
            by_date.setdefault(meal.logged_date, []).append(meal)

        date_scores: dict[str, int] = {}
        for d_str, day_meals in by_date.items():
            consumed = MacroNutrientsSchema(
                calories=round(sum(m.total_calories for m in day_meals), 1),
                protein=round(sum(m.total_protein for m in day_meals), 1),
                fat=round(sum(m.total_fat for m in day_meals), 1),
                carbs=round(sum(m.total_carbs for m in day_meals), 1),
                fiber=round(sum(m.total_fiber for m in day_meals), 1),
            )
            date_scores[d_str] = calculate_adherence_score(consumed, plan.target_macros, user.goal).total_score

        today_meals = by_date.get(target_date_str, [])
        today_consumed = MacroNutrientsSchema(
            calories=round(sum(m.total_calories for m in today_meals), 1),
            protein=round(sum(m.total_protein for m in today_meals), 1),
            fat=round(sum(m.total_fat for m in today_meals), 1),
            carbs=round(sum(m.total_carbs for m in today_meals), 1),
            fiber=round(sum(m.total_fiber for m in today_meals), 1),
        )
        today_score = date_scores.get(target_date_str, 0)
        streak = calculate_streak_days(date_scores, reference_date=target_date)

        last_7_keys = [(target_date - timedelta(days=i)).isoformat() for i in range(7)]
        active_7_scores = [date_scores[k] for k in last_7_keys if k in date_scores]
        weekly_avg = round(sum(active_7_scores) / len(active_7_scores)) if active_7_scores else 0

        user_reactions: list[ReactionCountOut] = []
        for emoji in ALLOWED_EMOJIS:
            matching = [r for r in reactions if r.to_user_id == user.id and r.emoji == emoji]
            user_reactions.append(
                ReactionCountOut(
                    emoji=emoji,
                    count=len(matching),
                    reacted_by_me=any(r.from_user_id == viewer_user_id for r in matching),
                )
            )

        leaderboard_rows.append(
            LeaderboardMemberOut(
                user_id=user.id,
                display_name=user.display_name,
                goal=user.goal,  # type: ignore[arg-type]
                adherence_score=today_score,
                calories_consumed=today_consumed.calories,
                calories_target=plan.target_macros.calories,
                protein_consumed=today_consumed.protein,
                protein_target=plan.target_macros.protein,
                streak_days=streak,
                weekly_avg_score=weekly_avg,
                meals_today=len(today_meals),
                reactions=user_reactions,
            )
        )

    leaderboard_rows.sort(
        key=lambda m: (m.adherence_score, m.streak_days, m.weekly_avg_score, m.meals_today),
        reverse=True,
    )

    summary = await build_group_summary(db, group)
    return GroupLeaderboardOut(
        group=summary,
        date=target_date_str,
        members=leaderboard_rows,
    )
