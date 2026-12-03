"""Multimodal AI meal analyzer (Gemini API + pattern matching + deterministic Russian fallback)."""

import base64
from dataclasses import dataclass
import io
import json
import logging
import re
from PIL import Image
from pydantic import BaseModel, Field

from app.config import get_settings
from app.models import FoodPattern
from app.schemas import (
    AnalyzeMealResponse,
    MacroNutrientsSchema,
    MealItemSchema,
    MealWarningOut,
    PatternSuggestionOut,
    VitaminTargetOut,
)
from app.services.nutrition import evaluate_vitamin_warnings
from app.services.patterns import (
    estimate_edible_grams_from_yuan,
    extract_grams,
    extract_price_rub,
    extract_price_yuan,
    match_segment_against_patterns,
    normalize_ru,
)

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class FoodDBEntry:
    name: str
    keywords: tuple[str, ...]
    default_grams: float
    kcal: float
    protein: float
    fat: float
    carbs: float
    fiber: float
    micros_per_100g: dict[str, float]


# Built-in fallback food table (per 100g) covering common Russian foods and vitamin-rich foods
BUILTIN_FOODS: tuple[FoodDBEntry, ...] = (
    FoodDBEntry("Куриная грудка", ("курица", "куриная грудка", "филе куриное", "грудка"), 180.0, 113.0, 23.6, 1.9, 0.4, 0.0, {"vitamin_b12": 0.3, "potassium": 256.0, "magnesium": 29.0, "zinc": 1.0, "vitamin_a": 6.0}),
    FoodDBEntry("Курица на кости (окорочок / бедро)", ("окорочок", "окорочка", "на кости", "бедро куриное", "голень куриная", "крылья куриные"), 200.0, 215.0, 19.0, 15.0, 0.0, 0.0, {"vitamin_b12": 0.4, "zinc": 1.6, "iron": 1.0, "potassium": 220.0, "vitamin_a": 28.0}),
    FoodDBEntry("Индейка филе", ("индейка", "филе индейки"), 180.0, 115.0, 24.0, 1.6, 0.0, 0.0, {"zinc": 1.7, "potassium": 249.0, "iron": 0.9, "vitamin_a": 4.0}),
    FoodDBEntry("Говядина постная", ("говядина", "стейк", "мясо"), 180.0, 187.0, 18.9, 12.4, 0.0, 0.0, {"iron": 2.7, "zinc": 4.8, "vitamin_b12": 2.6, "potassium": 318.0}),
    FoodDBEntry("Печень говяжья", ("печень", "печенка", "говяжья печень", "куриная печень"), 150.0, 135.0, 20.4, 3.6, 3.9, 0.0, {"vitamin_a": 4970.0, "iron": 6.5, "vitamin_b12": 59.0, "folate": 290.0, "zinc": 4.0}),
    FoodDBEntry("Лосось / сёмга", ("лосось", "семга", "форель", "красная рыба"), 150.0, 208.0, 20.4, 13.4, 0.0, 0.0, {"omega3": 2.2, "vitamin_d": 11.0, "vitamin_b12": 3.2, "potassium": 363.0, "vitamin_a": 12.0}),
    FoodDBEntry("Треска / белая рыба", ("треска", "минтай", "белая рыба", "хек"), 170.0, 82.0, 17.8, 0.7, 0.0, 0.0, {"vitamin_b12": 0.9, "potassium": 413.0, "magnesium": 32.0, "vitamin_a": 12.0}),
    FoodDBEntry("Яйца куриные", ("яйцо", "яйца", "яичница", "омлет"), 120.0, 155.0, 12.6, 11.0, 0.7, 0.0, {"vitamin_a": 160.0, "vitamin_d": 2.0, "vitamin_b12": 1.1, "iron": 1.8}),
    FoodDBEntry("Творог 5%", ("творог", "сырники"), 180.0, 121.0, 17.2, 5.0, 1.8, 0.0, {"calcium": 164.0, "vitamin_a": 35.0, "vitamin_b12": 0.4}),
    FoodDBEntry("Сыр твёрдый", ("сыр", "пармезан", "чеддер", "гауда"), 40.0, 350.0, 25.0, 27.0, 0.0, 0.0, {"calcium": 720.0, "vitamin_a": 265.0, "zinc": 3.1}),
    FoodDBEntry("Гречка отварная", ("гречка", "гречневая каша"), 200.0, 110.0, 4.2, 1.1, 21.3, 2.7, {"magnesium": 51.0, "iron": 1.3, "potassium": 110.0}),
    FoodDBEntry("Рис отварной", ("рис", "рисовая каша"), 200.0, 130.0, 2.7, 0.3, 28.2, 0.4, {"magnesium": 12.0, "potassium": 35.0}),
    FoodDBEntry("Овсянка на воде", ("овсянка", "овсяная каша", "геркулес"), 250.0, 68.0, 2.4, 1.4, 12.0, 1.7, {"magnesium": 27.0, "iron": 0.9, "zinc": 0.8}),
    FoodDBEntry("Макароны отварные", ("макароны", "паста", "спагетти"), 200.0, 131.0, 5.0, 1.1, 25.0, 1.8, {"iron": 0.7, "magnesium": 18.0}),
    FoodDBEntry("Картофель отварной", ("картофель", "картошка", "пюре"), 200.0, 86.0, 2.0, 0.1, 19.7, 1.8, {"potassium": 379.0, "vitamin_c": 13.0, "magnesium": 22.0}),
    FoodDBEntry("Батат запечённый", ("батат", "сладкий картофель"), 180.0, 90.0, 2.0, 0.2, 20.7, 3.3, {"vitamin_a": 961.0, "potassium": 475.0, "vitamin_c": 19.6}),
    FoodDBEntry("Морковь свежая", ("морковь", "морковка"), 100.0, 41.0, 0.9, 0.2, 9.6, 2.8, {"vitamin_a": 835.0, "potassium": 320.0, "vitamin_c": 5.9}),
    FoodDBEntry("Тыква запечённая", ("тыква",), 180.0, 26.0, 1.0, 0.1, 6.5, 0.5, {"vitamin_a": 426.0, "potassium": 340.0, "vitamin_c": 9.0}),
    FoodDBEntry("Шпинат свежий", ("шпинат",), 80.0, 23.0, 2.9, 0.4, 3.6, 2.2, {"vitamin_a": 469.0, "folate": 194.0, "iron": 2.7, "magnesium": 79.0, "potassium": 558.0, "vitamin_c": 28.0}),
    FoodDBEntry("Огурец свежий", ("огурец", "огурцы"), 150.0, 15.0, 0.7, 0.1, 3.0, 0.5, {"potassium": 147.0, "vitamin_c": 2.8, "vitamin_a": 5.0}),
    FoodDBEntry("Помидор свежий", ("помидор", "помидоры", "томат", "томаты"), 150.0, 18.0, 0.9, 0.2, 3.9, 1.2, {"vitamin_c": 13.7, "potassium": 237.0, "vitamin_a": 42.0}),
    FoodDBEntry("Брокколи", ("брокколи",), 150.0, 34.0, 2.8, 0.4, 6.6, 2.6, {"vitamin_c": 89.2, "folate": 63.0, "potassium": 316.0, "calcium": 47.0, "vitamin_a": 31.0}),
    FoodDBEntry("Салат овощной", ("салат", "овощи"), 200.0, 45.0, 1.3, 2.5, 4.5, 2.0, {"vitamin_c": 25.0, "potassium": 220.0, "vitamin_a": 35.0}),
    FoodDBEntry("Болгарский перец", ("перец", "болгарский перец"), 120.0, 27.0, 1.0, 0.3, 6.0, 2.1, {"vitamin_c": 128.0, "vitamin_a": 157.0, "potassium": 211.0}),
    FoodDBEntry("Авокадо", ("авокадо",), 100.0, 160.0, 2.0, 14.7, 8.5, 6.7, {"potassium": 485.0, "folate": 81.0, "vitamin_e": 2.1, "magnesium": 29.0}),
    FoodDBEntry("Банан", ("банан", "бананы"), 120.0, 89.0, 1.1, 0.3, 22.8, 2.6, {"potassium": 358.0, "magnesium": 27.0, "vitamin_c": 8.7}),
    FoodDBEntry("Яблоко", ("яблоко", "яблоки"), 160.0, 52.0, 0.3, 0.2, 13.8, 2.4, {"potassium": 107.0, "vitamin_c": 4.6, "vitamin_a": 3.0}),
    FoodDBEntry("Молоко 2.5%", ("молоко",), 250.0, 52.0, 2.9, 2.5, 4.7, 0.0, {"calcium": 120.0, "vitamin_a": 32.0, "vitamin_b12": 0.4}),
    FoodDBEntry("Йогурт греческий", ("йогурт", "греческий йогурт", "кефир"), 180.0, 66.0, 8.0, 2.0, 4.0, 0.0, {"calcium": 110.0, "vitamin_b12": 0.5}),
    FoodDBEntry("Хлеб цельнозерновой", ("хлеб", "тост", "батон", "бутерброд"), 60.0, 247.0, 10.0, 3.4, 43.0, 6.8, {"magnesium": 75.0, "iron": 2.5}),
    FoodDBEntry("Миндаль / орехи", ("орехи", "миндаль", "грецкий орех", "арахис"), 30.0, 579.0, 21.2, 49.9, 21.6, 12.5, {"vitamin_e": 25.6, "magnesium": 270.0, "calcium": 269.0, "zinc": 3.1}),
    FoodDBEntry("Протеин сывороточный", ("протеин", "шейк", "коктейль"), 30.0, 390.0, 78.0, 4.5, 8.0, 0.5, {"calcium": 420.0}),
    FoodDBEntry("Борщ", ("борщ", "суп"), 300.0, 58.0, 2.4, 2.6, 6.4, 1.5, {"vitamin_a": 75.0, "potassium": 190.0, "vitamin_c": 11.0}),
    FoodDBEntry("Пельмени", ("пельмени",), 250.0, 275.0, 11.9, 13.4, 26.8, 1.2, {"iron": 1.3, "zinc": 1.8}),
    FoodDBEntry("Кофе с молоком / капучино", ("кофе", "капучино", "латте", "раф"), 250.0, 42.0, 2.1, 2.0, 3.8, 0.0, {"calcium": 85.0}),
    FoodDBEntry("Тёмный шоколад", ("шоколад",), 30.0, 546.0, 7.8, 31.3, 52.0, 7.0, {"magnesium": 146.0, "iron": 8.0}),
)


class _GeminiItemModel(BaseModel):
    name: str
    grams: float = Field(gt=0)
    price_rub: float | None = None
    calories: float = Field(ge=0)
    protein: float = Field(ge=0)
    fat: float = Field(ge=0)
    carbs: float = Field(ge=0)
    fiber: float = Field(ge=0, default=0.0)
    micronutrients: dict[str, float] = Field(default_factory=dict)
    matched_pattern_id: str | None = None


class _GeminiResponseModel(BaseModel):
    items: list[_GeminiItemModel]
    notes: str = ""
    warnings: list[str] = Field(default_factory=list)


def _prepare_image_bytes(raw_bytes: bytes) -> bytes:
    """Resize image to max 1024px RGB JPEG so Gemini calls stay fast and lightweight."""
    with Image.open(io.BytesIO(raw_bytes)) as img:
        rgb = img.convert("RGB")
        rgb.thumbnail((1024, 1024))
        out = io.BytesIO()
        rgb.save(out, format="JPEG", quality=82, optimize=True)
        return out.getvalue()


def _aggregate_items(items: list[MealItemSchema]) -> tuple[MacroNutrientsSchema, dict[str, float]]:
    totals = MacroNutrientsSchema(
        calories=round(sum(i.calories for i in items), 1),
        protein=round(sum(i.protein for i in items), 1),
        fat=round(sum(i.fat for i in items), 1),
        carbs=round(sum(i.carbs for i in items), 1),
        fiber=round(sum(i.fiber for i in items), 1),
    )
    micros: dict[str, float] = {}
    for item in items:
        for k, v in item.micronutrients.items():
            micros[k] = round(micros.get(k, 0.0) + v, 2)
    return totals, micros


def _build_pattern_suggestions(items: list[MealItemSchema]) -> list[PatternSuggestionOut]:
    suggestions: list[PatternSuggestionOut] = []
    for item in items:
        if item.grams <= 0:
            continue
        factor = 100.0 / item.grams
        price_per_kg = round((item.price_rub / item.grams) * 1000.0, 1) if item.price_rub else None
        suggestions.append(
            PatternSuggestionOut(
                name=item.name,
                pricing_mode="by_price" if item.price_rub else "by_grams",
                default_grams=round(item.grams, 1),
                default_price_rub=round(item.price_rub, 1) if item.price_rub else None,
                price_per_kg_rub=price_per_kg,
                calories_per_100g=round(item.calories * factor, 1),
                protein_per_100g=round(item.protein * factor, 1),
                fat_per_100g=round(item.fat * factor, 1),
                carbs_per_100g=round(item.carbs * factor, 1),
                fiber_per_100g=round(item.fiber * factor, 1),
                micronutrients_per_100g={
                    k: round(v * factor, 2) for k, v in item.micronutrients.items()
                },
            )
        )
    return suggestions


def _match_builtin_segment(segment: str) -> MealItemSchema | None:
    norm = normalize_ru(segment)
    best: FoodDBEntry | None = None
    best_len = 0
    for entry in BUILTIN_FOODS:
        for kw in entry.keywords:
            if kw in norm and len(kw) > best_len:
                best = entry
                best_len = len(kw)
    if best is None:
        return None

    grams = extract_grams(segment)
    price = extract_price_rub(segment)
    yuan_price = extract_price_yuan(segment)
    if grams is None:
        if yuan_price is not None:
            resolved = estimate_edible_grams_from_yuan(segment, yuan_price)
            grams = resolved[0] if resolved else best.default_grams
        # Rough fallback if user passed ruble price for chicken/meat without a learned pattern
        elif price and "кури" in norm:
            grams = round((price / 420.0) * 1000.0, 1)
        else:
            grams = best.default_grams
    elif yuan_price is not None and best.name.startswith("Курица на кости"):
        # If user gave bone-in weight (e.g. 328g), convert to edible portion (~67%)
        grams = round(grams * 0.67, 1)

    factor = grams / 100.0
    return MealItemSchema(
        name=best.name,
        grams=round(grams, 1),
        price_rub=price,
        calories=round(best.kcal * factor, 1),
        protein=round(best.protein * factor, 1),
        fat=round(best.fat * factor, 1),
        carbs=round(best.carbs * factor, 1),
        fiber=round(best.fiber * factor, 1),
        micronutrients={k: round(v * factor, 2) for k, v in best.micros_per_100g.items()},
    )


def _split_segments(text: str) -> list[str]:
    parts = re.split(r"[,;\n+]+|\s+и\s+", text.strip())
    return [p.strip() for p in parts if p.strip()]


async def _call_gemini_rest(
    *,
    api_key: str,
    model: str,
    system_instruction: str,
    user_payload_json: str,
    image_jpeg_bytes: bytes | None,
    timeout_sec: int = 22,
) -> str:
    """Call Gemini REST API via curl (HTTP/2 + system proxy aware, stdin payload for photos)."""
    import asyncio
    import os

    parts: list[dict[str, object]] = [{"text": user_payload_json}]
    if image_jpeg_bytes:
        parts.append(
            {
                "inline_data": {
                    "mime_type": "image/jpeg",
                    "data": base64.b64encode(image_jpeg_bytes).decode("ascii"),
                }
            }
        )

    body = json.dumps(
        {
            "system_instruction": {"parts": [{"text": system_instruction}]},
            "contents": [{"parts": parts}],
            "generationConfig": {
                "responseMimeType": "application/json",
                "temperature": 0.2,
            },
        },
        ensure_ascii=False,
    ).encode("utf-8")

    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
    cmd = [
        "curl",
        "-sS",
        "--max-time",
        str(timeout_sec),
        "-H",
        "Content-Type: application/json",
        "-H",
        f"x-goog-api-key: {api_key}",
        "--data-binary",
        "@-",
        url,
    ]
    proxy = (os.environ.get("HTTPS_PROXY") or os.environ.get("HTTP_PROXY") or "").strip()
    if proxy:
        cmd[1:1] = ["-x", proxy]

    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdin=asyncio.subprocess.PIPE,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    stdout_bytes, stderr_bytes = await proc.communicate(input=body)
    if proc.returncode != 0:
        err_msg = stderr_bytes.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"curl error ({proc.returncode}): {err_msg}")

    envelope = json.loads(stdout_bytes.decode("utf-8", errors="replace"))
    if "error" in envelope:
        raise RuntimeError(f"Gemini API error: {envelope['error']}")

    candidates = envelope.get("candidates") or []
    if not candidates:
        raise RuntimeError("Gemini returned no candidates")
    content_parts = (candidates[0].get("content") or {}).get("parts") or []
    for part in content_parts:
        if "text" in part and part["text"]:
            return str(part["text"])
    raise RuntimeError("Gemini candidate contained no text part")


_CANONICAL_MICRO_KEYS: dict[str, str] = {
    "vitamin_a": "vitamin_a",
    "vitamin_a_mcg": "vitamin_a",
    "vitamin_d": "vitamin_d",
    "vitamin_d_mcg": "vitamin_d",
    "vitamin_c": "vitamin_c",
    "vitamin_c_mg": "vitamin_c",
    "vitamin_e": "vitamin_e",
    "vitamin_e_mg": "vitamin_e",
    "vitamin_b12": "vitamin_b12",
    "vitamin_b12_mcg": "vitamin_b12",
    "folate": "folate",
    "folate_mcg": "folate",
    "iron": "iron",
    "iron_mg": "iron",
    "calcium": "calcium",
    "calcium_mg": "calcium",
    "magnesium": "magnesium",
    "magnesium_mg": "magnesium",
    "zinc": "zinc",
    "zinc_mg": "zinc",
    "potassium": "potassium",
    "potassium_mg": "potassium",
    "omega3": "omega3",
    "omega_3": "omega3",
    "omega3_g": "omega3",
}


def _normalize_micros(raw: dict[str, float]) -> dict[str, float]:
    out: dict[str, float] = {}
    for k, v in raw.items():
        canon = _CANONICAL_MICRO_KEYS.get(k.lower().strip())
        if canon and isinstance(v, (int, float)) and v > 0:
            out[canon] = round(float(v), 2)
    return out


async def _analyze_with_gemini(
    text: str,
    image_bytes: bytes | None,
    patterns: list[FoodPattern],
    vitamin_targets: list[VitaminTargetOut],
    api_key: str,
    model_name: str,
) -> tuple[list[MealItemSchema], str, list[str]]:
    patterns_summary = [
        {
            "id": p.id,
            "name": p.name,
            "pricing_mode": p.pricing_mode,
            "default_grams": p.default_grams,
            "default_price_rub": p.default_price_rub,
            "price_per_kg_rub": p.price_per_kg_rub,
            "per_100g": {
                "calories": p.calories_per_100g,
                "protein": p.protein_per_100g,
                "fat": p.fat_per_100g,
                "carbs": p.carbs_per_100g,
                "fiber": p.fiber_per_100g,
            },
        }
        for p in sorted(patterns, key=lambda x: x.use_count, reverse=True)[:25]
    ]
    focus_vitamins = [
        {"key": vt.vitamin_key, "title": vt.title_ru, "status": vt.status, "unit": vt.unit, "target": vt.target_amount}
        for vt in vitamin_targets
        if vt.status != "normal"
    ]

    system_instruction = (
        "Ты — ведущий клинический нутрициолог и эксперт по визуальной оценке блюд приложения NutriPulse.\n"
        "Твоя задача — максимально точно разобрать приём пищи (по тексту, фото или их комбинации) на отдельные блюда/компоненты и рассчитать вес в граммах, КБЖУ, клетчатку и 12 микронутриентов.\n\n"
        "ПРАВИЛА ТОЧНОЙ ОЦЕНКИ:\n"
        "1. ФОТОГРАФИИ ЕДЫ:\n"
        "   - Оценивай реальный вес каждого компонента в граммах по масштабу тарелки (стандартная плоская тарелка 24–26 см, глубокая миска 350–500 мл, столовая ложка ~15–20 г, вилка ~19 см, стакан 250 мл).\n"
        "   - Обязательно учитывай СПОСОБ ПРИГОТОВЛЕНИЯ и СКРЫТЫЕ ЖИРЫ: жарка на масле (+5–12 г жира к порции), панировка, фритюр, соусы (майонез, сырный, сливочный, заправка в салате), подлива, сыр.\n"
        "   - Если на фото составное блюдо (плов, паста с соусом, бургер, шаурма, пицца, рамен, боул, комплексный обед), либо разбей его на понятные части, либо дай точную суммарную оценку с учётом всех ингредиентов и соуса в поле notes.\n"
        "2. ТЕКСТ И ГОТОВЫЙ ВЕС:\n"
        "   - Все значения КБЖУ считай для ГОТОВОГО (варёного/жареного/запечённого) блюда, если пользователь явно не написал 'в сухом/сыром виде'. Помни: варёные крупы и макароны содержат ~110–140 ккал на 100 г готового веса (а не 340–360 ккал сухого!).\n"
        "   - Если указан вес продукта с НЕИСЬЕДОБНОЙ частью ('на кости', 'окорочка на кости 328г', 'крылья на кости', 'в скорлупе', 'банан/апельсин в кожуре'), вычитай кости/скорлупу/кожуру (~30–35% для окорочков и крыльев на кости, ~12% для яиц в скорлупе, ~25–30% для кожуры) и указывай в grams и КБЖУ именно СЪЕДОБНУЮ часть, пояснив это в notes.\n"
        "   - Если пользователь указал точный чистый вес ('гречка 180г') или количество ('3 яйца', '2 куска хлеба'), строго используй их.\n"
        "3. ПАТТЕРНЫ И ЦЕНЫ (В ЮАНЯХ ¥ И РУБЛЯХ ₽):\n"
        "   - ЦЕНЫ В СТОЛОВОЙ ПОЛЬЗОВАТЕЛЯ В ЮАНЯХ (¥ / юани / CNY):\n"
        "     * Куриная грудка / филе без кости стоит 4 ¥ за 100 г (100% съедобная часть, например 12 ¥ = 300 г).\n"
        "     * Мясо на кости (куриные окорочка, бёдра, голени, крылья, рёбра и др.) стоит 5 ¥ за 100 г ОБЩЕГО веса с костью (например, 16.4 ¥ = 328 г общего веса с костью → вычитаем ~33% веса кости → ~220 г съедобной части). В grams и КБЖУ записывай именно СЪЕДОБНУЮ часть (~67% от общего веса с костью), а в notes укажи общий вес с костью и сумму в юанях.\n"
        "     * Если цена указана в юанях, поле price_rub оставляй null.\n"
        "   - Также сверяйся с saved_patterns пользователя: если указана цена в рублях (например 'курица на 350₽') и в паттернах есть цена/граммы, масштабируй граммы и КБЖУ пропорционально цене и укажи matched_pattern_id. Если пользователь НЕ указывал цену в рублях, ставь price_rub: null.\n"
        "4. ФИЗИЧЕСКАЯ КОНСИСТЕНТНОСТЬ КБЖУ:\n"
        "   - Проверяй каждое блюдо: calories должны соответствовать формуле (protein * 4 + fat * 9 + carbs * 4 + fiber * 2) с погрешностью не более 8%. Не занижай жиры в ресторанной/жареной еде и выпечке.\n"
        "5. МИКРОНУТРИЕНТЫ (используй СТРОГО эти ключи без суффиксов за всю порцию блюда):\n"
        "   - vitamin_a (мкг RAE), vitamin_d (мкг), vitamin_c (мг), vitamin_e (мг), vitamin_b12 (мкг), folate (мкг), iron (мг), calcium (мг), magnesium (мг), zinc (мг), potassium (мг), omega3 (г).\n"
        "6. ФОРМАТ ОТВЕТА:\n"
        "   - В поле notes кратко (1–2 предложения на русском) поясни, как оценена порция и способ готовки (например: 'Учтена жарка на масле и сливочный соус').\n"
        "   - Отвечай СТРОГО валидным JSON по схеме: "
        "{items: [{name, grams, price_rub, calories, protein, fat, carbs, fiber, micronutrients, matched_pattern_id}], notes, warnings}."
    )

    prompt_payload = json.dumps(
        {
            "user_text": text,
            "saved_patterns": patterns_summary,
            "tracked_vitamins_focus": focus_vitamins,
        },
        ensure_ascii=False,
    )
    prepared_image = _prepare_image_bytes(image_bytes) if image_bytes else None

    candidate_models = [model_name]
    for fallback_model in ("gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-3.6-flash"):
        if fallback_model not in candidate_models:
            candidate_models.append(fallback_model)

    raw_json = ""
    last_exc: Exception | None = None
    for candidate in candidate_models:
        try:
            raw_json = (
                await _call_gemini_rest(
                    api_key=api_key,
                    model=candidate,
                    system_instruction=system_instruction,
                    user_payload_json=prompt_payload,
                    image_jpeg_bytes=prepared_image,
                )
            ).strip()
            if raw_json:
                break
        except Exception as exc:
            last_exc = exc
            logger.warning("Gemini model %s failed (%s), trying next candidate if available", candidate, exc)
    if not raw_json:
        raise last_exc or RuntimeError("Empty response from Gemini")

    if raw_json.startswith("```"):
        raw_json = re.sub(r"^```(?:json)?\s*|\s*```$", "", raw_json, flags=re.DOTALL)
    parsed = _GeminiResponseModel.model_validate_json(raw_json)
    items: list[MealItemSchema] = []
    for i in parsed.items:
        p = round(i.protein, 1)
        f = round(i.fat, 1)
        c = round(i.carbs, 1)
        fib = round(i.fiber, 1)
        cal = round(i.calories, 1)
        macro_kcal = round(p * 4.0 + f * 9.0 + c * 4.0 + fib * 2.0, 1)
        if macro_kcal > 20.0 and abs(cal - macro_kcal) / macro_kcal > 0.15:
            cal = macro_kcal
        items.append(
            MealItemSchema(
                name=i.name,
                grams=round(i.grams, 1),
                price_rub=round(i.price_rub, 1) if i.price_rub else None,
                calories=cal,
                protein=p,
                fat=f,
                carbs=c,
                fiber=fib,
                micronutrients=_normalize_micros(i.micronutrients),
                matched_pattern_id=i.matched_pattern_id,
            )
        )
    return items, parsed.notes, parsed.warnings


async def analyze_meal(
    text: str,
    image_bytes: bytes | None,
    patterns: list[FoodPattern],
    vitamin_targets: list[VitaminTargetOut],
    daily_micros_before: dict[str, float],
) -> AnalyzeMealResponse:
    """Analyze text and/or food photo into structured items, macros, micronutrients, and vitamin warnings."""
    settings = get_settings()
    has_text = bool(text and text.strip())
    has_photo = bool(image_bytes)
    if has_text and has_photo:
        input_source = "mixed"
    elif has_photo:
        input_source = "photo"
    else:
        input_source = "text"

    items: list[MealItemSchema] = []
    notes = ""
    extra_warnings: list[str] = []
    mode = "fallback"

    if settings.gemini_api_key.strip():
        try:
            items, notes, extra_warnings = await _analyze_with_gemini(
                text=text,
                image_bytes=image_bytes,
                patterns=patterns,
                vitamin_targets=vitamin_targets,
                api_key=settings.gemini_api_key.strip(),
                model_name=settings.gemini_model,
            )
            if items:
                mode = "gemini"
        except Exception as exc:
            logger.warning("Gemini analysis failed, falling back to local parser: %s", exc)
            extra_warnings.append("ИИ-сервис временно недоступен — применён локальный расчёт по базе и паттернам.")

    if not items:
        if has_photo and not settings.gemini_api_key.strip():
            extra_warnings.append(
                "Фото загружено, но на сервере не задан GEMINI_API_KEY в server/.env — добавьте ключ для распознавания блюд по фото."
            )
        pattern_hits = 0
        if has_text:
            for seg in _split_segments(text):
                matched = match_segment_against_patterns(seg, patterns)
                if matched is not None:
                    items.append(matched)
                    pattern_hits += 1
                    continue
                builtin = _match_builtin_segment(seg)
                if builtin is not None:
                    items.append(builtin)
                else:
                    grams = extract_grams(seg) or 150.0
                    price = extract_price_rub(seg)
                    items.append(
                        MealItemSchema(
                            name=seg[:80].capitalize(),
                            grams=grams,
                            price_rub=price,
                            calories=round(grams * 1.4, 1),
                            protein=round(grams * 0.08, 1),
                            fat=round(grams * 0.05, 1),
                            carbs=round(grams * 0.15, 1),
                            fiber=round(grams * 0.015, 1),
                        )
                    )
        if pattern_hits > 0 and pattern_hits == len(items):
            mode = "pattern"
            input_source = "pattern" if not has_photo else "mixed"

    if not items:
        items = [
            MealItemSchema(
                name="Блюдо (уточните состав)",
                grams=200.0,
                calories=280.0,
                protein=16.0,
                fat=10.0,
                carbs=30.0,
                fiber=3.0,
            )
        ]

    totals, micros = _aggregate_items(items)
    warnings = [MealWarningOut(level="info", message=w) for w in extra_warnings]
    warnings.extend(
        evaluate_vitamin_warnings(
            item_micros=micros,
            daily_micros_before=daily_micros_before,
            vitamin_targets=vitamin_targets,
        )
    )

    return AnalyzeMealResponse(
        items=items,
        totals=totals,
        micronutrients=micros,
        warnings=warnings,
        suggested_patterns=_build_pattern_suggestions(items),
        notes=notes,
        analysis_mode=mode,  # type: ignore[arg-type]
        input_source=input_source,  # type: ignore[arg-type]
    )
