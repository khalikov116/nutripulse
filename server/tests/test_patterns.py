"""Tests for Russian pattern matching and price-to-grams scaling."""

from app.models import FoodPattern
from app.services.patterns import (
    compute_grams_from_pattern,
    estimate_edible_grams_from_yuan,
    extract_grams,
    extract_price_rub,
    extract_price_yuan,
    match_segment_against_patterns,
)


def test_extract_price_and_grams():
    assert extract_price_rub("курица на 350₽") == 350.0
    assert extract_price_rub("курица 450 руб") == 450.0
    assert extract_price_rub("курица 299.5р") == 299.5
    assert extract_price_yuan("окорочка на 16.4 ¥") == 16.4
    assert extract_price_yuan("грудка 12 юаней") == 12.0
    assert extract_grams("гречка 150г") == 150.0
    assert extract_grams("рис 0.5 кг") == 500.0

    breast = estimate_edible_grams_from_yuan("куриная грудка на 12 юаней", 12.0)
    assert breast == (300.0, 300.0, False)

    bone_in = estimate_edible_grams_from_yuan("мясо на кости на 16.4 ¥", 16.4)
    assert bone_in == (219.8, 328.0, True)


def test_price_pattern_scaling():
    chicken = FoodPattern(
        id="pat-chicken",
        user_id="u1",
        name="Курица из столовой",
        aliases_json=["курица", "грудка"],
        pricing_mode="by_price",
        default_grams=350.0,
        default_price_rub=350.0,
        price_per_kg_rub=1000.0,
        calories_per_100g=120.0,
        protein_per_100g=23.0,
        fat_per_100g=2.5,
        carbs_per_100g=0.5,
        fiber_per_100g=0.0,
        micronutrients_per_100g_json={"vitamin_a": 5.0},
        use_count=5,
    )

    grams_500, resolved_price = compute_grams_from_pattern(chicken, price_rub=500.0)
    assert grams_500 == 500.0
    assert resolved_price == 500.0

    matched = match_segment_against_patterns("курица на 525₽", [chicken])
    assert matched is not None
    assert matched.matched_pattern_id == "pat-chicken"
    assert matched.grams == 525.0
    assert matched.price_rub == 525.0
    assert matched.calories == 630.0
    assert matched.protein == 120.8
