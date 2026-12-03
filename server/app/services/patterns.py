"""Food pattern matching (including price-to-grams scaling like 'курица на 350₽') and learning."""

from datetime import datetime, timezone
import re
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import FoodPattern
from app.schemas import MealItemSchema


PRICE_REGEX = re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:₽|руб(?:л(?:ей|я)?)?\.?|р\.?(?=\s|$|[,;.]))", re.IGNORECASE)
YUAN_PRICE_REGEX = re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:¥|юан(?:ей|я|ь)?|cny|rmb)(?=\s|$|[,;.])", re.IGNORECASE)
GRAMS_REGEX = re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:кг|гр?\.?(?=\s|$|[,;.])|грамм(?:а|ов)?)", re.IGNORECASE)
KG_CHECK_REGEX = re.compile(r"(\d+(?:[.,]\d+)?)\s*кг", re.IGNORECASE)

_BONE_IN_KEYWORDS = ("на кости", "окороч", "голен", "крыл", "бедр", "ребр", "рульк")
_BREAST_KEYWORDS = ("грудк", "филе", "индейк")


def normalize_ru(text: str) -> str:
    """Normalize Russian text for matching (lowercase, ё -> е)."""
    return " ".join(text.lower().replace("ё", "е").split())


def extract_price_rub(text: str) -> float | None:
    """Extract ruble amount from text like 'на 350₽', '350 руб', '500р'."""
    match = PRICE_REGEX.search(normalize_ru(text))
    if not match:
        return None
    try:
        val = float(match.group(1).replace(",", "."))
        return val if val > 0 else None
    except ValueError:
        return None


def extract_price_yuan(text: str) -> float | None:
    """Extract yuan amount from text like '16.4 ¥', '12 юаней', '8 CNY'."""
    match = YUAN_PRICE_REGEX.search(normalize_ru(text))
    if not match:
        return None
    try:
        val = float(match.group(1).replace(",", "."))
        return val if val > 0 else None
    except ValueError:
        return None


def estimate_edible_grams_from_yuan(text: str, yuan: float) -> tuple[float, float, bool] | None:
    """Convert yuan price to (edible_grams, total_grams, is_bone_in) using canteen rates:
    - Chicken breast / boneless fillet: 4 CNY / 100g (100% edible)
    - Meat on the bone: 5 CNY / 100g total bone-in weight (~67% edible after bone)
    """
    if yuan <= 0:
        return None
    norm = normalize_ru(text)
    if any(kw in norm for kw in _BONE_IN_KEYWORDS):
        total_grams = round((yuan / 5.0) * 100.0, 1)
        edible_grams = round(total_grams * 0.67, 1)
        return edible_grams, total_grams, True
    if any(kw in norm for kw in _BREAST_KEYWORDS) or "куриц" in norm or "мяс" in norm:
        grams = round((yuan / 4.0) * 100.0, 1)
        return grams, grams, False
    return None


def extract_grams(text: str) -> float | None:
    """Extract weight in grams from text like '250г', '0.5 кг', '150 грамм'."""
    norm = normalize_ru(text)
    kg_match = KG_CHECK_REGEX.search(norm)
    if kg_match:
        try:
            val = float(kg_match.group(1).replace(",", "."))
            return round(val * 1000.0, 1) if val > 0 else None
        except ValueError:
            pass

    g_match = GRAMS_REGEX.search(norm)
    if g_match:
        try:
            val = float(g_match.group(1).replace(",", "."))
            return round(val, 1) if val > 0 else None
        except ValueError:
            return None
    return None


def _pattern_keywords(pattern: FoodPattern) -> list[str]:
    keywords = [normalize_ru(pattern.name)]
    for alias in pattern.aliases_json or []:
        norm = normalize_ru(alias)
        if norm and norm not in keywords:
            keywords.append(norm)
    # Also add first significant word (>= 4 chars) if multi-word
    first_word = normalize_ru(pattern.name).split(" ")[0]
    if len(first_word) >= 4 and first_word not in keywords:
        keywords.append(first_word)
    return keywords


def _matches_pattern(segment: str, pattern: FoodPattern) -> bool:
    norm_seg = normalize_ru(segment)
    for kw in _pattern_keywords(pattern):
        if kw in norm_seg:
            return True
        # Simple stem match for Russian nouns/adjectives (e.g. куриц -> курица/курицы/курицу)
        if len(kw) >= 5 and kw[:-1] in norm_seg:
            return True
    return False


def compute_grams_from_pattern(
    pattern: FoodPattern,
    price_rub: float | None = None,
    explicit_grams: float | None = None,
) -> tuple[float, float | None]:
    """Resolve grams and price for a matched pattern."""
    if explicit_grams is not None and explicit_grams > 0:
        resolved_price = price_rub
        if resolved_price is None and pattern.price_per_kg_rub:
            resolved_price = round((explicit_grams / 1000.0) * pattern.price_per_kg_rub, 1)
        return round(explicit_grams, 1), resolved_price

    if price_rub is not None and price_rub > 0:
        if pattern.price_per_kg_rub and pattern.price_per_kg_rub > 0:
            grams = (price_rub / pattern.price_per_kg_rub) * 1000.0
            return round(max(10.0, grams), 1), round(price_rub, 1)
        if pattern.default_price_rub and pattern.default_price_rub > 0:
            grams = pattern.default_grams * (price_rub / pattern.default_price_rub)
            return round(max(10.0, grams), 1), round(price_rub, 1)

    return round(pattern.default_grams, 1), pattern.default_price_rub


def build_item_from_pattern(
    pattern: FoodPattern,
    grams: float,
    price_rub: float | None = None,
) -> MealItemSchema:
    """Scale pattern nutritional density to exact grams."""
    factor = grams / 100.0
    micros = {
        k: round(v * factor, 2)
        for k, v in (pattern.micronutrients_per_100g_json or {}).items()
    }
    return MealItemSchema(
        name=pattern.name,
        grams=round(grams, 1),
        price_rub=round(price_rub, 1) if price_rub is not None else None,
        calories=round(pattern.calories_per_100g * factor, 1),
        protein=round(pattern.protein_per_100g * factor, 1),
        fat=round(pattern.fat_per_100g * factor, 1),
        carbs=round(pattern.carbs_per_100g * factor, 1),
        fiber=round(pattern.fiber_per_100g * factor, 1),
        micronutrients=micros,
        matched_pattern_id=pattern.id,
    )


def match_segment_against_patterns(
    segment: str,
    patterns: list[FoodPattern],
) -> MealItemSchema | None:
    """Match a text segment like 'курица на 350₽' against user's patterns."""
    # Sort by use_count desc, then name length desc for specificity
    ordered = sorted(patterns, key=lambda p: (p.use_count, len(p.name)), reverse=True)
    for pattern in ordered:
        if _matches_pattern(segment, pattern):
            price = extract_price_rub(segment)
            grams_explicit = extract_grams(segment)
            grams, resolved_price = compute_grams_from_pattern(
                pattern=pattern,
                price_rub=price,
                explicit_grams=grams_explicit,
            )
            return build_item_from_pattern(pattern, grams=grams, price_rub=resolved_price)
    return None


async def learn_patterns_from_items(
    db: AsyncSession,
    user_id: str,
    items: list[MealItemSchema],
) -> None:
    """Create or update FoodPattern records when a meal is confirmed with save_patterns=True."""
    result = await db.execute(select(FoodPattern).where(FoodPattern.user_id == user_id))
    existing = list(result.scalars().all())
    by_id = {p.id: p for p in existing}
    by_name = {normalize_ru(p.name): p for p in existing}

    now = datetime.now(timezone.utc)
    for item in items:
        if item.grams <= 0:
            continue
        factor = 100.0 / item.grams
        pattern: FoodPattern | None = None
        if item.matched_pattern_id and item.matched_pattern_id in by_id:
            pattern = by_id[item.matched_pattern_id]
        elif normalize_ru(item.name) in by_name:
            pattern = by_name[normalize_ru(item.name)]

        price_per_kg = (
            round((item.price_rub / item.grams) * 1000.0, 1)
            if item.price_rub and item.price_rub > 0
            else None
        )

        if pattern is not None:
            pattern.use_count += 1
            pattern.last_used_at = now
            # Smoothly adapt default portion and price per kg
            pattern.default_grams = round((pattern.default_grams * 0.7) + (item.grams * 0.3), 1)
            if item.price_rub and item.price_rub > 0:
                pattern.pricing_mode = "by_price"
                pattern.default_price_rub = round(
                    ((pattern.default_price_rub or item.price_rub) * 0.7) + (item.price_rub * 0.3), 1
                )
                if price_per_kg:
                    pattern.price_per_kg_rub = round(
                        ((pattern.price_per_kg_rub or price_per_kg) * 0.7) + (price_per_kg * 0.3), 1
                    )
        else:
            norm_name = normalize_ru(item.name)
            first_word = norm_name.split(" ")[0]
            aliases = [norm_name] + ([first_word] if len(first_word) >= 4 and first_word != norm_name else [])
            new_pattern = FoodPattern(
                user_id=user_id,
                name=item.name,
                aliases_json=aliases,
                pricing_mode="by_price" if item.price_rub else "by_grams",
                default_grams=round(item.grams, 1),
                default_price_rub=round(item.price_rub, 1) if item.price_rub else None,
                price_per_kg_rub=price_per_kg,
                calories_per_100g=round(item.calories * factor, 1),
                protein_per_100g=round(item.protein * factor, 1),
                fat_per_100g=round(item.fat * factor, 1),
                carbs_per_100g=round(item.carbs * factor, 1),
                fiber_per_100g=round(item.fiber * factor, 1),
                micronutrients_per_100g_json={
                    k: round(v * factor, 2) for k, v in item.micronutrients.items()
                },
                use_count=1,
                last_used_at=now,
            )
            db.add(new_pattern)
            by_name[norm_name] = new_pattern
