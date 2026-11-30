"""End-to-end API integration tests (profile, Vitamin A alert, pattern learning, multiplayer)."""

from datetime import date
import pytest
from httpx import ASGITransport, AsyncClient

from app.config import get_settings
from app.database import Base, create_engine_and_session, get_db
from app.main import create_app


@pytest.fixture
async def client(tmp_path, monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", "")
    get_settings.cache_clear()

    db_path = tmp_path / "test_nutripulse.db"
    engine, session_factory = create_engine_and_session(f"sqlite+aiosqlite:///{db_path}")
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    app = create_app()

    async def override_get_db():
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db] = override_get_db
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as ac:
        yield ac
    await engine.dispose()


async def test_full_user_vitamin_pattern_and_multiplayer_flow(client: AsyncClient):
    today = date.today().isoformat()
    h_alex = {"X-Device-Token": "device-alex-111"}
    h_anna = {"X-Device-Token": "device-anna-222"}

    # 1. Health check
    health = await client.get("/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"

    # 2. Alex sets profile (cut) with Vitamin A excess, body fat %, and calorie adjustment
    resp = await client.post(
        "/api/v1/users/profile",
        headers=h_alex,
        json={
            "display_name": "Алекс",
            "sex": "male",
            "age": 27,
            "height_cm": 180,
            "weight_kg": 82,
            "activity_level": "moderate",
            "goal": "cut",
            "body_fat_percent": 18.0,
            "target_body_fat_percent": 12.0,
            "calorie_adjustment": -150,
            "vitamin_preferences": [{"vitamin_key": "vitamin_a", "status": "excess"}],
        },
    )
    assert resp.status_code == 200
    alex_data = resp.json()
    assert alex_data["plan"]["bmi"]["value"] == 25.3
    assert alex_data["profile"]["body_fat_percent"] == 18.0
    assert alex_data["profile"]["target_body_fat_percent"] == 12.0
    assert alex_data["profile"]["calorie_adjustment"] == -150
    assert alex_data["plan"]["bmr_formula"] == "katch_mcardle"
    assert alex_data["plan"]["body_composition"]["lean_body_mass_kg"] == 67.2
    assert alex_data["plan"]["target_macros"]["calories"] == alex_data["plan"]["auto_target_calories"] - 150
    vit_a = next(v for v in alex_data["plan"]["vitamin_targets"] if v["vitamin_key"] == "vitamin_a")
    assert vit_a["status"] == "excess"
    assert vit_a["target_amount"] < 900

    # 3. Analyze liver -> triggers Vitamin A excess warning
    liver_analysis = await client.post(
        "/api/v1/meals/analyze-json",
        headers=h_alex,
        json={"text": "печень 150г", "meal_type": "lunch", "logged_date": today},
    )
    assert liver_analysis.status_code == 200
    warnings = liver_analysis.json()["warnings"]
    assert any(w["vitamin_key"] == "vitamin_a" and w["level"] == "alert" for w in warnings)

    # 4. Save a chicken pattern by price (350₽ -> 450g)
    pat_resp = await client.post(
        "/api/v1/patterns",
        headers=h_alex,
        json={
            "name": "Курица из любимого кафе",
            "aliases": ["курица"],
            "pricing_mode": "by_price",
            "default_grams": 450.0,
            "default_price_rub": 350.0,
            "calories_per_100g": 120.0,
            "protein_per_100g": 24.0,
            "fat_per_100g": 2.0,
            "carbs_per_100g": 0.5,
            "fiber_per_100g": 0.0,
        },
    )
    assert pat_resp.status_code == 200
    pat_id = pat_resp.json()["id"]

    # 5. Analyze "курица на 700₽" -> should scale to 900g via learned pattern!
    chicken_analysis = await client.post(
        "/api/v1/meals/analyze-json",
        headers=h_alex,
        json={"text": "курица на 700₽", "meal_type": "dinner", "logged_date": today},
    )
    assert chicken_analysis.status_code == 200
    c_data = chicken_analysis.json()
    assert c_data["analysis_mode"] == "pattern"
    assert c_data["items"][0]["matched_pattern_id"] == pat_id
    assert c_data["items"][0]["grams"] == 900.0
    assert c_data["items"][0]["price_rub"] == 700.0

    # 6. Alex logs a balanced day hitting his cut target
    cut_cal = alex_data["plan"]["target_macros"]["calories"]
    cut_p = alex_data["plan"]["target_macros"]["protein"]
    cut_f = alex_data["plan"]["target_macros"]["fat"]
    cut_c = alex_data["plan"]["target_macros"]["carbs"]
    cut_fib = alex_data["plan"]["target_macros"]["fiber"]

    log_alex = await client.post(
        "/api/v1/meals",
        headers=h_alex,
        json={
            "logged_date": today,
            "meal_type": "lunch",
            "raw_input_text": "Дневной рацион",
            "input_source": "text",
            "save_patterns": False,
            "items": [
                {
                    "name": "Курица с гречкой",
                    "grams": 600,
                    "calories": cut_cal,
                    "protein": cut_p,
                    "fat": cut_f,
                    "carbs": cut_c,
                    "fiber": cut_fib,
                }
            ],
        },
    )
    assert log_alex.status_code == 200

    # 7. Anna creates profile (bulk) & logs half her goal; both join same private group
    anna_prof = (
        await client.post(
            "/api/v1/users/profile",
            headers=h_anna,
            json={
                "display_name": "Анна",
                "sex": "female",
                "age": 24,
                "height_cm": 168,
                "weight_kg": 56,
                "activity_level": "active",
                "goal": "bulk",
                "vitamin_preferences": [],
            },
        )
    ).json()

    bulk_cal = anna_prof["plan"]["target_macros"]["calories"]
    await client.post(
        "/api/v1/meals",
        headers=h_anna,
        json={
            "logged_date": today,
            "meal_type": "breakfast",
            "raw_input_text": "Овсянка",
            "input_source": "text",
            "save_patterns": False,
            "items": [
                {
                    "name": "Овсянка с протеином",
                    "grams": 300,
                    "calories": bulk_cal * 0.45,
                    "protein": 40,
                    "fat": 15,
                    "carbs": 120,
                    "fiber": 10,
                }
            ],
        },
    )

    grp = (
        await client.post("/api/v1/groups", headers=h_alex, json={"name": "Фитнес-чат"})
    ).json()
    invite_code = grp["invite_code"]

    join_res = await client.post("/api/v1/groups/join", headers=h_anna, json={"invite_code": invite_code})
    assert join_res.status_code == 200
    assert join_res.json()["member_count"] == 2

    lb = (
        await client.get(f"/api/v1/groups/{grp['id']}/leaderboard?date={today}", headers=h_alex)
    ).json()
    assert len(lb["members"]) == 2
    assert lb["members"][0]["display_name"] == "Алекс"
    assert lb["members"][0]["adherence_score"] >= 95
    assert lb["members"][0]["streak_days"] == 1
    assert lb["members"][1]["display_name"] == "Анна"

    # 8. Anna sends 🔥 reaction to Alex
    alex_id = lb["members"][0]["user_id"]
    react_res = await client.post(
        f"/api/v1/groups/{grp['id']}/reactions",
        headers=h_anna,
        json={"to_user_id": alex_id, "emoji": "🔥", "date": today},
    )
    assert react_res.status_code == 200

    lb_after = (
        await client.get(f"/api/v1/groups/{grp['id']}/leaderboard?date={today}", headers=h_alex)
    ).json()
    fire_rx = next(r for r in lb_after["members"][0]["reactions"] if r["emoji"] == "🔥")
    assert fire_rx["count"] == 1


async def test_body_measurements_checkin_and_profile_sync(client: AsyncClient):
    headers = {"X-Device-Token": "device-meas-333"}
    await client.post(
        "/api/v1/users/profile",
        headers=headers,
        json={
            "display_name": "Артур",
            "sex": "male",
            "age": 27,
            "height_cm": 180,
            "weight_kg": 82.0,
            "activity_level": "moderate",
            "goal": "recomp",
            "body_fat_percent": 20.0,
            "target_body_fat_percent": 14.0,
        },
    )

    m1 = await client.post(
        "/api/v1/measurements",
        headers=headers,
        json={
            "measured_date": "2026-11-01",
            "weight_kg": 82.0,
            "body_fat_percent": 20.0,
            "waist_cm": 88.0,
            "note": "Старт",
            "sync_profile": True,
        },
    )
    assert m1.status_code == 200
    assert m1.json()["lean_body_mass_kg"] == 65.6

    m2 = await client.post(
        "/api/v1/measurements",
        headers=headers,
        json={
            "measured_date": "2026-11-29",
            "weight_kg": 80.5,
            "body_fat_percent": 17.5,
            "waist_cm": 84.5,
            "note": "Через 4 недели",
            "sync_profile": True,
        },
    )
    assert m2.status_code == 200
    assert m2.json()["lean_body_mass_kg"] == 66.4

    # Profile synced to latest check-in
    me = (await client.get("/api/v1/users/me", headers=headers)).json()
    assert me["profile"]["weight_kg"] == 80.5
    assert me["profile"]["body_fat_percent"] == 17.5

    listed = (await client.get("/api/v1/measurements", headers=headers)).json()
    assert len(listed) == 2
    assert listed[0]["measured_date"] == "2026-11-29"
    assert listed[1]["measured_date"] == "2026-11-01"

    del_res = await client.delete(f"/api/v1/measurements/{listed[1]['id']}", headers=headers)
    assert del_res.status_code == 200
    listed_after = (await client.get("/api/v1/measurements", headers=headers)).json()
    assert len(listed_after) == 1

    # Check-in with moderate edema + salty food + not fasted compensates water spike in profile sync
    edema_res = await client.post(
        "/api/v1/measurements",
        headers=headers,
        json={
            "measured_date": "2026-11-30",
            "weight_kg": 81.8,
            "body_fat_percent": 17.5,
            "edema_level": "moderate",
            "condition_tags": ["salty_food", "not_fasted"],
            "note": "Утром после солёного ужина",
            "sync_profile": True,
        },
    )
    assert edema_res.status_code == 200
    edema_data = edema_res.json()
    assert edema_data["estimated_water_offset_kg"] == 1.7  # 1.0 + 0.5 (not_fasted) + 0.4*0.5 (salty)
    assert edema_data["adjusted_weight_kg"] == 80.1
    me_after_edema = (await client.get("/api/v1/users/me", headers=headers)).json()
    assert me_after_edema["profile"]["weight_kg"] == 80.1


async def test_daily_wellness_upsert_and_watch_shortcut_merge(client: AsyncClient):
    headers = {"X-Device-Token": "device-well-444"}
    today = date.today().isoformat()

    # Manual wellbeing entry
    r1 = await client.post(
        "/api/v1/wellness/day",
        headers=headers,
        json={
            "log_date": today,
            "energy_level": 4,
            "mood_level": 5,
            "stress_level": 2,
            "back_comfort": 3,
            "salty_or_late_meal": True,
            "source": "manual",
        },
    )
    assert r1.status_code == 200

    # Watch shortcut updates steps, active_calories, sleep without wiping mood/stress
    r2 = await client.post(
        "/api/v1/wellness/day",
        headers=headers,
        json={
            "log_date": today,
            "steps": 11400,
            "active_calories": 760.0,
            "sleep_hours": 6.2,
            "resting_hr": 61,
            "source": "watch_shortcut",
        },
    )
    assert r2.status_code == 200
    data = r2.json()
    assert data["steps"] == 11400
    assert data["active_calories"] == 760.0
    assert data["sleep_hours"] == 6.2
    assert data["mood_level"] == 5
    assert data["stress_level"] == 2
    assert data["salty_or_late_meal"] is True

    fetched = (await client.get(f"/api/v1/wellness/day?date={today}", headers=headers)).json()
    assert fetched["steps"] == 11400
    assert fetched["back_comfort"] == 3
