"""Tests for BMI, BMR/TDEE, fiber, vitamin excess diet engine, and goal-fair adherence scoring."""

from datetime import date, timedelta
from app.schemas import MacroNutrientsSchema
from app.services.nutrition import (
    calculate_adherence_score,
    calculate_bmi,
    calculate_daily_plan,
    calculate_streak_days,
    evaluate_vitamin_warnings,
)


def test_bmi_categories():
    under = calculate_bmi(50, 175)
    assert under.value == 16.3
    assert under.category == "Дефицит массы"

    normal = calculate_bmi(72, 178)
    assert normal.value == 22.7
    assert normal.category == "Норма"
    assert normal.healthy_weight_min_kg < 72 < normal.healthy_weight_max_kg

    over = calculate_bmi(90, 178)
    assert over.category == "Избыточная масса"


def test_daily_plan_cut_maintain_bulk_and_fiber():
    cut = calculate_daily_plan("male", 28, 180, 82, "moderate", "cut", [])
    maintain = calculate_daily_plan("male", 28, 180, 82, "moderate", "maintain", [])
    bulk = calculate_daily_plan("male", 28, 180, 82, "moderate", "bulk", [])

    assert cut.target_macros.calories < maintain.target_macros.calories < bulk.target_macros.calories
    assert cut.target_macros.fiber >= 25.0
    assert bulk.target_macros.fiber >= cut.target_macros.fiber


def test_vitamin_a_excess_reduces_ceiling_and_gives_diet_guidance():
    plan = calculate_daily_plan(
        sex="male",
        age=30,
        height_cm=178,
        weight_kg=76,
        activity_level="moderate",
        goal="maintain",
        vitamin_preferences=[("vitamin_a", "excess", None)],
    )
    vit_a = next(v for v in plan.vitamin_targets if v.vitamin_key == "vitamin_a")
    assert vit_a.status == "excess"
    assert vit_a.target_amount < vit_a.base_rdi
    assert any("печень" in item.lower() for item in vit_a.foods_to_avoid)
    assert any("куриная грудка" in item.lower() for item in vit_a.foods_to_prefer)

    warnings = evaluate_vitamin_warnings(
        item_micros={"vitamin_a": 1200.0},
        daily_micros_before={},
        vitamin_targets=plan.vitamin_targets,
    )
    assert len(warnings) == 1
    assert warnings[0].level == "alert"
    assert warnings[0].vitamin_key == "vitamin_a"


def test_goal_fair_adherence_and_streak():
    cut_target = MacroNutrientsSchema(calories=2000, protein=150, fat=65, carbs=200, fiber=28)
    bulk_target = MacroNutrientsSchema(calories=3100, protein=160, fat=90, carbs=410, fiber=43)

    cut_hit = calculate_adherence_score(
        MacroNutrientsSchema(calories=1980, protein=152, fat=64, carbs=198, fiber=27),
        cut_target,
        "cut",
    )
    bulk_hit = calculate_adherence_score(
        MacroNutrientsSchema(calories=3120, protein=162, fat=88, carbs=415, fiber=41),
        bulk_target,
        "bulk",
    )
    assert cut_hit.total_score >= 95
    assert bulk_hit.total_score >= 95

    today = date(2026, 11, 28)
    scores = {
        today.isoformat(): 92,
        (today - timedelta(days=1)).isoformat(): 85,
        (today - timedelta(days=2)).isoformat(): 81,
        (today - timedelta(days=3)).isoformat(): 60,
    }
    assert calculate_streak_days(scores, reference_date=today) == 3


def test_body_fat_katch_mcardle_and_calorie_adjustment():
    plan = calculate_daily_plan(
        sex="male",
        age=28,
        height_cm=180,
        weight_kg=80,
        activity_level="moderate",
        goal="cut",
        vitamin_preferences=[],
        body_fat_percent=20.0,
        target_body_fat_percent=12.0,
        calorie_adjustment=-250,
    )
    assert plan.bmr_formula == "katch_mcardle"
    assert plan.body_composition is not None
    assert plan.body_composition.fat_mass_kg == 16.0
    assert plan.body_composition.lean_body_mass_kg == 64.0
    # Target weight at 12% BF keeping 64kg LBM: 64 / 0.88 = 72.7 kg
    assert plan.body_composition.target_weight_kg == 72.7
    assert plan.body_composition.fat_delta_kg == -7.3
    assert plan.bmr == 1752.0  # 370 + 21.6 * 64
    assert plan.calorie_adjustment == -250
    assert plan.target_macros.calories == max(1000.0, plan.auto_target_calories - 250)

    floor_plan = calculate_daily_plan(
        sex="female",
        age=25,
        height_cm=160,
        weight_kg=50,
        activity_level="sedentary",
        goal="cut",
        vitamin_preferences=[],
        calorie_adjustment=-1500,
    )
    assert floor_plan.target_macros.calories == 1000.0


async def test_sqlite_migration_adds_new_user_columns(tmp_path):
    import sqlite3
    from app.database import create_engine_and_session, init_db

    db_file = tmp_path / "legacy.db"
    raw = sqlite3.connect(db_file)
    raw.execute(
        """
        CREATE TABLE users (
            id VARCHAR(36) PRIMARY KEY,
            device_token VARCHAR(128) UNIQUE,
            display_name VARCHAR(80),
            sex VARCHAR(16),
            age INTEGER,
            height_cm FLOAT,
            weight_kg FLOAT,
            activity_level VARCHAR(24),
            goal VARCHAR(16),
            created_at DATETIME,
            updated_at DATETIME
        )
        """
    )
    raw.commit()
    raw.close()

    eng, _ = create_engine_and_session(f"sqlite+aiosqlite:///{db_file}")
    await init_db(eng)
    await eng.dispose()

    raw = sqlite3.connect(db_file)
    cols = {row[1] for row in raw.execute("PRAGMA table_info(users)").fetchall()}
    raw.close()
    assert {"body_fat_percent", "target_body_fat_percent", "target_weight_kg", "calorie_adjustment"}.issubset(cols)


def test_recomposition_and_goal_forecasts():
    ref = date(2026, 11, 30)
    recomp = calculate_daily_plan(
        sex="male",
        age=27,
        height_cm=180,
        weight_kg=80,
        activity_level="moderate",
        goal="recomp",
        vitamin_preferences=[],
        body_fat_percent=20.0,
        target_body_fat_percent=14.0,
        reference_date=ref,
    )
    assert round(recomp.auto_target_calories) == round(recomp.tdee * 0.92)
    assert recomp.target_macros.protein >= 150
    assert recomp.goal_forecast is not None
    assert recomp.goal_forecast.status == "on_track"
    assert recomp.goal_forecast.weekly_fat_change_kg < 0
    assert recomp.goal_forecast.weekly_muscle_change_kg > 0
    assert recomp.goal_forecast.estimated_weeks is not None and recomp.goal_forecast.estimated_weeks > 0
    assert recomp.goal_forecast.estimated_date is not None

    bulk_plan = calculate_daily_plan(
        sex="male",
        age=25,
        height_cm=178,
        weight_kg=70,
        activity_level="moderate",
        goal="bulk",
        vitamin_preferences=[],
        target_weight_kg=76.0,
        reference_date=ref,
    )
    assert bulk_plan.goal_forecast is not None
    assert bulk_plan.goal_forecast.status == "on_track"
    assert bulk_plan.goal_forecast.weekly_muscle_change_kg > 0
    assert bulk_plan.goal_forecast.estimated_weeks is not None

    mismatch = calculate_daily_plan(
        sex="male",
        age=27,
        height_cm=180,
        weight_kg=85,
        activity_level="moderate",
        goal="cut",
        vitamin_preferences=[],
        body_fat_percent=22.0,
        target_body_fat_percent=12.0,
        calorie_adjustment=900,
        reference_date=ref,
    )
    assert mismatch.goal_forecast is not None
    assert mismatch.goal_forecast.status == "adjust_calories"
