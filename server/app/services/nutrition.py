"""Core nutrition math: BMI, BMR/TDEE, macros, fiber, vitamin diet engine, adherence & streaks."""

from dataclasses import dataclass
from datetime import date, timedelta
from typing import Iterable

from app.schemas import (
    AdherenceBreakdownOut,
    BMIResultOut,
    BodyCompositionOut,
    DailyNutritionPlanOut,
    GoalForecastOut,
    MacroNutrientsSchema,
    MealWarningOut,
    VitaminPreferenceOut,
    VitaminProgressOut,
    VitaminTargetOut,
)


ACTIVITY_MULTIPLIERS: dict[str, float] = {
    "sedentary": 1.2,
    "light": 1.375,
    "moderate": 1.55,
    "active": 1.725,
    "very_active": 1.9,
}


@dataclass(frozen=True)
class VitaminSpec:
    key: str
    title_ru: str
    unit: str
    symbol: str
    rdi_male: float
    rdi_female: float
    upper_limit: float
    excess_ratio: float
    deficient_ratio: float
    avoid_on_excess: tuple[str, ...]
    prefer_on_excess: tuple[str, ...]
    prefer_on_deficient: tuple[str, ...]
    note_normal: str
    note_excess: str
    note_deficient: str


VITAMIN_SPECS: tuple[VitaminSpec, ...] = (
    VitaminSpec(
        key="vitamin_a",
        title_ru="Витамин A",
        unit="мкг",
        symbol="eye.fill",
        rdi_male=900.0,
        rdi_female=700.0,
        upper_limit=3000.0,
        excess_ratio=0.61,  # ~550 мкг М / ~430-450 мкг Ж
        deficient_ratio=1.30,
        avoid_on_excess=(
            "Говяжья и куриная печень, паштеты",
            "Морковь, батат, тыква в больших объёмах",
            "Шпинат, щавель и концентрированный рыбий жир / БАДы с ретинолом",
        ),
        prefer_on_excess=(
            "Куриная грудка, индейка, белая рыба (треска, минтай)",
            "Гречка, белый/бурый рис, овсянка",
            "Огурцы, цветная капуста, кабачки, яблоки, творог 2–5%",
        ),
        prefer_on_deficient=(
            "Морковь, тыква, батат, шпинат",
            "Яичный желток, сливочное масло, печень трески (умеренно)",
        ),
        note_normal="Поддерживайте стандартную дневную норму ретинола и бета-каротина.",
        note_excess="Потолок снижен: исключаем печень и ярко-оранжевые овощи с высоким каротином, делаем упор на птицу, крупы и светлые овощи.",
        note_deficient="Добавьте источники бета-каротина (морковь, тыква, шпинат) с каплей масла для усвоения.",
    ),
    VitaminSpec(
        key="vitamin_d",
        title_ru="Витамин D",
        unit="мкг",
        symbol="sun.max.fill",
        rdi_male=15.0,
        rdi_female=15.0,
        upper_limit=100.0,
        excess_ratio=0.60,
        deficient_ratio=1.50,
        avoid_on_excess=(
            "Добавки с D3 и рыбий жир",
            "Жирная морская рыба и печень трески каждый день",
            "Обогащённые молочные продукты",
        ),
        prefer_on_excess=(
            "Нежирное мясо (курица, индейка), белая рыба",
            "Крупы, овощи, фрукты, бобовые",
        ),
        prefer_on_deficient=(
            "Лосось, скумбрия, сельдь",
            "Яичный желток, обогащённое молоко и йогурт",
        ),
        note_normal="Стандартная профилактическая норма 15 мкг (600 МЕ) в сутки.",
        note_excess="Ограничьте добавки D3, печень трески и ежедневную жирную рыбу.",
        note_deficient="Включите жирную морскую рыбу 2–3 раза в неделю и яйца.",
    ),
    VitaminSpec(
        key="vitamin_c",
        title_ru="Витамин C",
        unit="мг",
        symbol="leaf.fill",
        rdi_male=90.0,
        rdi_female=75.0,
        upper_limit=2000.0,
        excess_ratio=0.70,
        deficient_ratio=1.40,
        avoid_on_excess=(
            "Шиповник, облепиха, болгарский перец в больших порциях",
            "Цитрусовые соки и шипучие таблетки с аскорбинкой",
        ),
        prefer_on_excess=(
            "Бананы, груши, огурцы, кабачки",
            "Крупы, птица, молочные продукты",
        ),
        prefer_on_deficient=(
            "Болгарский перец, киви, брокколи, чёрная смородина",
            "Апельсины, клубника, свежая зелень",
        ),
        note_normal="Антиоксидантная поддержка иммунитета и синтеза коллагена.",
        note_excess="Сократите цитрусовые, сладкий перец и витаминные комплексы.",
        note_deficient="Добавьте свежий болгарский перец, киви, брокколи или ягоды.",
    ),
    VitaminSpec(
        key="vitamin_e",
        title_ru="Витамин E",
        unit="мг",
        symbol="drop.fill",
        rdi_male=15.0,
        rdi_female=15.0,
        upper_limit=1000.0,
        excess_ratio=0.65,
        deficient_ratio=1.35,
        avoid_on_excess=(
            "Подсолнечное масло, семечки, миндаль, фундук в избытке",
            "Зародыши пшеницы и капсулы с токоферолом",
        ),
        prefer_on_excess=(
            "Постное мясо, рыба, творог",
            "Крупы, яблоки, огурцы, томаты",
        ),
        prefer_on_deficient=(
            "Миндаль, грецкий орех, авокадо",
            "Оливковое масло первого отжима, шпинат",
        ),
        note_normal="Стандартная норма токоферола из орехов и растительных масел.",
        note_excess="Уменьшите порции орехов, семечек и рафинированных масел.",
        note_deficient="Добавьте горсть орехов, авокадо или 1 ст. л. оливкового масла.",
    ),
    VitaminSpec(
        key="vitamin_b12",
        title_ru="Витамин B12",
        unit="мкг",
        symbol="bolt.heart.fill",
        rdi_male=2.4,
        rdi_female=2.4,
        upper_limit=50.0,
        excess_ratio=0.70,
        deficient_ratio=1.50,
        avoid_on_excess=(
            "Печень, почки и морепродукты (мидии, устрицы)",
            "Энергетики и комплексы группы B",
        ),
        prefer_on_excess=(
            "Растительные гарниры, бобовые, овощи",
            "Куриная грудка умеренными порциями, крупы",
        ),
        prefer_on_deficient=(
            "Говядина, лосось, тунец, скумбрия",
            "Яйца, сыр, творог, кисломолочные продукты",
        ),
        note_normal="Необходим для нервной системы и кроветворения.",
        note_excess="Временно откажитесь от субпродуктов, энергетиков и инъекций/БАДов B12.",
        note_deficient="Увеличьте долю рыбы, мяса, яиц и молочных продуктов.",
    ),
    VitaminSpec(
        key="folate",
        title_ru="Фолиевая кислота (B9)",
        unit="мкг",
        symbol="sparkles",
        rdi_male=400.0,
        rdi_female=400.0,
        upper_limit=1000.0,
        excess_ratio=0.70,
        deficient_ratio=1.35,
        avoid_on_excess=(
            "Печень, обогащённые сухие завтраки и добавки фолиевой кислоты",
            "Большие порции шпината и нута",
        ),
        prefer_on_excess=(
            "Рис, картофель, курица, белая рыба",
            "Огурцы, яблоки, творог",
        ),
        prefer_on_deficient=(
            "Шпинат, руккола, брокколи, спаржа",
            "Чечевица, нут, авокадо",
        ),
        note_normal="Поддерживает деление клеток и обмен аминокислот.",
        note_excess="Уберите синтетические добавки B9 и обогащённые хлопья.",
        note_deficient="Ешьте больше тёмно-зелёных салатов, брокколи и чечевицы.",
    ),
    VitaminSpec(
        key="iron",
        title_ru="Железо (Fe)",
        unit="мг",
        symbol="shield.lefthalf.filled",
        rdi_male=8.0,
        rdi_female=18.0,
        upper_limit=45.0,
        excess_ratio=0.65,
        deficient_ratio=1.30,
        avoid_on_excess=(
            "Красное мясо, говяжья печень, кровяная колбаса",
            "Витамин C в момент приёма мяса (усиливает всасывание)",
            "Добавки железа и гематоген",
        ),
        prefer_on_excess=(
            "Куриная грудка, белая рыба, творог, сыр",
            "Чай или кофе после еды слегка снижают усвоение железа",
        ),
        prefer_on_deficient=(
            "Говядина, индейка, гречка, чечевица",
            "Сочетайте с витамином C (перец, зелень) для лучшего усвоения",
        ),
        note_normal="Баланс гемового и растительного железа для транспорта кислорода.",
        note_excess="Ограничьте красное мясо и субпродукты, отдайте предпочтение птице, рыбе и молочным продуктам.",
        note_deficient="Добавьте говядину, гречку и чечевицу в сочетании со свежими овощами.",
    ),
    VitaminSpec(
        key="calcium",
        title_ru="Кальций (Ca)",
        unit="мг",
        symbol="figure.stand",
        rdi_male=1000.0,
        rdi_female=1000.0,
        upper_limit=2500.0,
        excess_ratio=0.65,
        deficient_ratio=1.25,
        avoid_on_excess=(
            "Твёрдые сыры, творог и молоко в больших объёмах",
            "Антациды и добавки с кальцием",
        ),
        prefer_on_excess=(
            "Мясо, птица, рыба, крупы, овощи и фрукты",
            "Достаточное питьё воды в течение дня",
        ),
        prefer_on_deficient=(
            "Творог, натуральный йогурт, кефир, пармезан",
            "Сардины, брокколи, кунжут, миндаль",
        ),
        note_normal="Оптимальный уровень для здоровья костей и мышечных сокращений.",
        note_excess="Снизьте долю твёрдых сыров и молочки, уберите добавки кальция.",
        note_deficient="Добавьте творог, кефир, брокколи или рыбу с мягкими костями.",
    ),
    VitaminSpec(
        key="magnesium",
        title_ru="Магний (Mg)",
        unit="мг",
        symbol="waveform.path.ecg",
        rdi_male=420.0,
        rdi_female=320.0,
        upper_limit=750.0,
        excess_ratio=0.70,
        deficient_ratio=1.30,
        avoid_on_excess=(
            "Добавки магния (цитрат/малат) и минеральная вода с высоким Mg",
        ),
        prefer_on_excess=(
            "Обычный сбалансированный рацион без БАДов магния",
        ),
        prefer_on_deficient=(
            "Гречка, овсянка, тыквенные семечки, миндаль",
            "Шпинат, авокадо, тёмный шоколад 70%+",
        ),
        note_normal="Поддерживает нервную систему, сон и восстановление мышц.",
        note_excess="Отмените добавки магния; из обычной пищи избыток возникает редко.",
        note_deficient="Включите гречку, овсянку, орехи, тыквенные семечки и зелень.",
    ),
    VitaminSpec(
        key="zinc",
        title_ru="Цинк (Zn)",
        unit="мг",
        symbol="atom",
        rdi_male=11.0,
        rdi_female=8.0,
        upper_limit=40.0,
        excess_ratio=0.70,
        deficient_ratio=1.35,
        avoid_on_excess=(
            "Устрицы, красное мясо и печень ежедневно",
            "Таблетки с цинком",
        ),
        prefer_on_excess=(
            "Белая рыба, птица, крупы, овощи",
        ),
        prefer_on_deficient=(
            "Говядина, индейка, тыквенные семечки, нут",
            "Яйца, цельнозерновой хлеб, сыр",
        ),
        note_normal="Участвует в иммунитете и синтезе белка.",
        note_excess="Уберите добавки цинка и ограничьте морепродукты/печень.",
        note_deficient="Добавьте тыквенные семечки, индейку, яйца или нут.",
    ),
    VitaminSpec(
        key="potassium",
        title_ru="Калий (K)",
        unit="мг",
        symbol="bolt.fill",
        rdi_male=3400.0,
        rdi_female=2600.0,
        upper_limit=6000.0,
        excess_ratio=0.65,
        deficient_ratio=1.20,
        avoid_on_excess=(
            "Сухофрукты (курага, изюм), бананы, печёный картофель с кожурой",
            "Томатная паста, авокадо и заменители соли с калием",
        ),
        prefer_on_excess=(
            "Белый рис, макароны, огурцы, яблоки, груши",
            "Курица, индейка, яйца, творог",
        ),
        prefer_on_deficient=(
            "Картофель, бананы, авокадо, шпинат",
            "Фасоль, лосось, курага",
        ),
        note_normal="Важен для водно-солевого баланса и работы сердца.",
        note_excess="Ограничьте бананы, картофель, сухофрукты и томатные соусы; выбирайте рис, яблоки, огурцы и птицу.",
        note_deficient="Добавьте бананы, запечённый картофель, авокадо и зелень.",
    ),
    VitaminSpec(
        key="omega3",
        title_ru="Омега-3 (EPA+DHA)",
        unit="г",
        symbol="fish.fill",
        rdi_male=1.6,
        rdi_female=1.1,
        upper_limit=5.0,
        excess_ratio=0.65,
        deficient_ratio=1.40,
        avoid_on_excess=(
            "Капсулы рыбьего жира, льняное масло в больших дозах",
        ),
        prefer_on_excess=(
            "Постное мясо и белая рыба (треска, хек)",
        ),
        prefer_on_deficient=(
            "Лосось, скумбрия, сельдь, форель",
            "Грецкие орехи, семена чиа и льна",
        ),
        note_normal="Поддерживает сосуды, мозг и снижает воспаление.",
        note_excess="Приостановите приём рыбьего жира и масляных капсул.",
        note_deficient="Добавьте жирную рыбу 2–3 раза в неделю или семена чиа/грецкий орех.",
    ),
)

VITAMIN_SPEC_MAP: dict[str, VitaminSpec] = {spec.key: spec for spec in VITAMIN_SPECS}


def calculate_bmi(weight_kg: float, height_cm: float) -> BMIResultOut:
    """Calculate Body Mass Index and healthy weight range in kg."""
    height_m = max(0.5, height_cm / 100.0)
    bmi = round(weight_kg / (height_m * height_m), 1)
    if bmi < 18.5:
        category = "Дефицит массы"
    elif bmi < 25.0:
        category = "Норма"
    elif bmi < 30.0:
        category = "Избыточная масса"
    elif bmi < 35.0:
        category = "Ожирение I степени"
    elif bmi < 40.0:
        category = "Ожирение II степени"
    else:
        category = "Ожирение III степени"

    healthy_min = round(18.5 * height_m * height_m, 1)
    healthy_max = round(24.9 * height_m * height_m, 1)
    return BMIResultOut(
        value=bmi,
        category=category,
        healthy_weight_min_kg=healthy_min,
        healthy_weight_max_kg=healthy_max,
    )


def build_vitamin_targets(
    sex: str,
    preferences: Iterable[tuple[str, str, float | None]],
) -> list[VitaminTargetOut]:
    """Compute personalized daily targets and diet rules for all 12 tracked nutrients."""
    pref_map: dict[str, tuple[str, float | None]] = {
        key: (status, custom_limit) for key, status, custom_limit in preferences
    }
    results: list[VitaminTargetOut] = []
    for spec in VITAMIN_SPECS:
        base_rdi = spec.rdi_male if sex == "male" else spec.rdi_female
        status, custom_limit = pref_map.get(spec.key, ("normal", None))
        if status == "excess":
            if custom_limit is not None and custom_limit > 0:
                target_amount = round(custom_limit, 1)
            else:
                target_amount = round(base_rdi * spec.excess_ratio, 1)
            upper_limit = target_amount
            note = spec.note_excess
            avoid = list(spec.avoid_on_excess)
            prefer = list(spec.prefer_on_excess)
        elif status == "deficient":
            target_amount = round(min(spec.upper_limit * 0.8, base_rdi * spec.deficient_ratio), 1)
            upper_limit = spec.upper_limit
            note = spec.note_deficient
            avoid = []
            prefer = list(spec.prefer_on_deficient)
        else:
            target_amount = round(base_rdi, 1)
            upper_limit = spec.upper_limit
            note = spec.note_normal
            avoid = []
            prefer = list(spec.prefer_on_deficient[:1])

        results.append(
            VitaminTargetOut(
                vitamin_key=spec.key,
                title_ru=spec.title_ru,
                unit=spec.unit,
                symbol=spec.symbol,
                status=status,  # type: ignore[arg-type]
                base_rdi=base_rdi,
                target_amount=target_amount,
                upper_limit=upper_limit,
                dietary_note=note,
                foods_to_avoid=avoid,
                foods_to_prefer=prefer,
            )
        )
    return results


def calculate_goal_forecast(
    weight_kg: float,
    tdee: float,
    target_calories: float,
    goal: str,
    body_composition: BodyCompositionOut | None = None,
    target_weight_kg: float | None = None,
    reference_date: date | None = None,
) -> GoalForecastOut:
    """Estimate weekly fat/muscle/weight pace and target achievement date."""
    ref = reference_date or date.today()
    daily_delta = round(target_calories - tdee, 0)
    raw_weekly_kg = round((daily_delta * 7.0) / 7700.0, 2)

    if goal == "recomp" and -450 <= daily_delta <= 50:
        weekly_muscle = 0.12
        weekly_fat = round(min(-0.15, raw_weekly_kg - 0.08), 2)
        weekly_weight = round(weekly_fat + weekly_muscle, 2)
    elif daily_delta > 0:
        weekly_muscle = round(min(0.25, raw_weekly_kg * 0.55), 2)
        weekly_fat = round(max(0.0, raw_weekly_kg - weekly_muscle), 2)
        weekly_weight = raw_weekly_kg
    else:
        weekly_muscle = 0.0
        weekly_fat = raw_weekly_kg
        weekly_weight = raw_weekly_kg

    # Case A: Body fat % target
    if body_composition is not None and body_composition.target_body_fat_percent is not None:
        current_bf = body_composition.body_fat_percent
        target_bf = body_composition.target_body_fat_percent
        if abs(current_bf - target_bf) <= 0.3:
            return GoalForecastOut(
                status="achieved",
                headline=f"Цель {target_bf:.1f}% жира уже достигнута!",
                estimated_weeks=0.0,
                estimated_date=ref.isoformat(),
                weekly_weight_change_kg=weekly_weight,
                weekly_fat_change_kg=weekly_fat,
                weekly_muscle_change_kg=weekly_muscle,
                daily_calorie_delta=daily_delta,
                advice="Поддерживайте текущую норму калорий и силовые тренировки для удержания формы.",
            )

        fat = body_composition.fat_mass_kg
        lean = body_composition.lean_body_mass_kg
        want_lower_bf = target_bf < current_bf
        reached_weeks: float | None = None
        for week in range(1, 157):
            prev_bf = (fat / (fat + lean)) * 100.0
            fat = max(1.0, fat + weekly_fat)
            lean = max(20.0, lean + weekly_muscle)
            next_bf = (fat / (fat + lean)) * 100.0
            if (want_lower_bf and next_bf <= target_bf) or (not want_lower_bf and next_bf >= target_bf):
                denom = abs(prev_bf - next_bf)
                frac = abs(prev_bf - target_bf) / denom if denom > 1e-6 else 1.0
                reached_weeks = round((week - 1) + min(1.0, max(0.0, frac)), 1)
                break

        if reached_weeks is None:
            hint = (
                "Чтобы снижать % жира, уменьшите норму на 200–350 ккал или выберите цель «Снижение» / «Рекомпозиция»."
                if want_lower_bf
                else "Чтобы набрать массу и повысить % жира, добавьте +250–350 ккал к дневной норме."
            )
            return GoalForecastOut(
                status="adjust_calories",
                headline="При текущих калориях цель по % жира не достигается",
                weekly_weight_change_kg=weekly_weight,
                weekly_fat_change_kg=weekly_fat,
                weekly_muscle_change_kg=weekly_muscle,
                daily_calorie_delta=daily_delta,
                advice=hint,
            )

        est_date = (ref + timedelta(days=round(reached_weeks * 7))).isoformat()
        advice = (
            "При рекомпозиции с силовыми тренировками жир уходит, а мышцы растут (~+0.5 кг/мес) — срок короче, чем на обычной сушке."
            if goal == "recomp"
            else "Держите высокий белок и темп без резких срывов, чтобы сохранить максимум мышц."
        )
        return GoalForecastOut(
            status="on_track",
            headline=f"До {target_bf:.1f}% жира: ~{round(reached_weeks)} нед.",
            estimated_weeks=reached_weeks,
            estimated_date=est_date,
            weekly_weight_change_kg=weekly_weight,
            weekly_fat_change_kg=weekly_fat,
            weekly_muscle_change_kg=weekly_muscle,
            daily_calorie_delta=daily_delta,
            advice=advice,
        )

    # Case B: Target weight
    if target_weight_kg is not None:
        delta_kg = round(target_weight_kg - weight_kg, 1)
        if abs(delta_kg) <= 0.3:
            return GoalForecastOut(
                status="achieved",
                headline=f"Целевой вес {target_weight_kg:.1f} кг достигнут!",
                estimated_weeks=0.0,
                estimated_date=ref.isoformat(),
                weekly_weight_change_kg=weekly_weight,
                weekly_fat_change_kg=weekly_fat,
                weekly_muscle_change_kg=weekly_muscle,
                daily_calorie_delta=daily_delta,
                advice="Переходите в режим поддержания или рекомпозиции, чтобы зафиксировать результат.",
            )

        if (delta_kg < 0 and weekly_weight >= -0.04) or (delta_kg > 0 and weekly_weight <= 0.04):
            hint = (
                "Для снижения веса нужен дефицит хотя бы −200…−400 ккал от TDEE."
                if delta_kg < 0
                else "Для набора веса нужен профицит +200…+400 ккал к TDEE."
            )
            return GoalForecastOut(
                status="adjust_calories",
                headline="Калорийность не ведёт к целевому весу",
                weekly_weight_change_kg=weekly_weight,
                weekly_fat_change_kg=weekly_fat,
                weekly_muscle_change_kg=weekly_muscle,
                daily_calorie_delta=daily_delta,
                advice=hint,
            )

        weeks = round(min(156.0, abs(delta_kg) / abs(weekly_weight)), 1)
        est_date = (ref + timedelta(days=round(weeks * 7))).isoformat()
        advice = (
            "При наборе с профицитом ~10–12% и силовыми тренировками ~50–55% прироста приходится на мышцы."
            if delta_kg > 0
            else "Комфортный темп снижения веса — около 0.3–0.6 кг в неделю без потери мышц."
        )
        return GoalForecastOut(
            status="on_track",
            headline=f"До {target_weight_kg:.1f} кг: ~{round(weeks)} нед.",
            estimated_weeks=weeks,
            estimated_date=est_date,
            weekly_weight_change_kg=weekly_weight,
            weekly_fat_change_kg=weekly_fat,
            weekly_muscle_change_kg=weekly_muscle,
            daily_calorie_delta=daily_delta,
            advice=advice,
        )

    # Case C: No explicit target yet
    if goal == "recomp":
        headline = f"Рекомпозиция: {weekly_fat:+.2f} кг жира и +{weekly_muscle:.2f} кг мышц/нед"
        advice = "Укажите желаемый % жира в Профиле, чтобы увидеть точную дату достижения цели."
    elif abs(weekly_weight) < 0.05:
        headline = "Режим поддержания текущей формы"
        advice = "Укажите желаемый % жира или целевой вес в Профиле для расчёта срока."
    else:
        monthly = round(weekly_weight * 4.3, 1)
        sign = "+" if monthly > 0 else ""
        headline = f"Прогноз темпа: {sign}{monthly:.1f} кг за месяц"
        advice = "Укажите желаемый % жира или целевой вес в Профиле, чтобы увидеть дату достижения цели."

    return GoalForecastOut(
        status="no_target",
        headline=headline,
        weekly_weight_change_kg=weekly_weight,
        weekly_fat_change_kg=weekly_fat,
        weekly_muscle_change_kg=weekly_muscle,
        daily_calorie_delta=daily_delta,
        advice=advice,
    )


def calculate_daily_plan(
    sex: str,
    age: int,
    height_cm: float,
    weight_kg: float,
    activity_level: str,
    goal: str,
    vitamin_preferences: list[VitaminPreferenceOut] | Iterable[tuple[str, str, float | None]],
    body_fat_percent: float | None = None,
    target_body_fat_percent: float | None = None,
    target_weight_kg: float | None = None,
    calorie_adjustment: int = 0,
    reference_date: date | None = None,
) -> DailyNutritionPlanOut:
    """Compute BMI, BMR (Katch-McArdle if body fat known, else Mifflin-St Jeor), TDEE, adjusted КБЖУ + fiber, forecast, and vitamin plan."""
    bmi = calculate_bmi(weight_kg=weight_kg, height_cm=height_cm)

    body_composition: BodyCompositionOut | None = None
    bmr_formula = "mifflin_st_jeor"
    if body_fat_percent is not None and 3.0 <= body_fat_percent <= 65.0:
        fat_mass = round(weight_kg * (body_fat_percent / 100.0), 1)
        lean_mass = round(max(20.0, weight_kg - fat_mass), 1)
        bmr = max(900.0, round(370.0 + 21.6 * lean_mass, 0))
        bmr_formula = "katch_mcardle"

        comp_target_weight: float | None = None
        fat_delta: float | None = None
        valid_target_bf: float | None = None
        if target_body_fat_percent is not None and 3.0 <= target_body_fat_percent <= 65.0:
            valid_target_bf = round(target_body_fat_percent, 1)
            comp_target_weight = round(lean_mass / (1.0 - valid_target_bf / 100.0), 1)
            fat_delta = round(comp_target_weight - weight_kg, 1)

        body_composition = BodyCompositionOut(
            body_fat_percent=round(body_fat_percent, 1),
            target_body_fat_percent=valid_target_bf,
            fat_mass_kg=fat_mass,
            lean_body_mass_kg=lean_mass,
            target_weight_kg=comp_target_weight,
            fat_delta_kg=fat_delta,
        )
    else:
        bmr_base = (10.0 * weight_kg) + (6.25 * height_cm) - (5.0 * age)
        bmr = bmr_base + (5.0 if sex == "male" else -161.0)
        bmr = max(900.0, round(bmr, 0))

    multiplier = ACTIVITY_MULTIPLIERS.get(activity_level, 1.55)
    tdee = round(bmr * multiplier, 0)

    if goal == "cut":
        auto_target_calories = max(round(bmr * 1.05, 0), round(tdee * 0.82, 0))
    elif goal == "recomp":
        auto_target_calories = max(round(bmr * 1.05, 0), round(tdee * 0.92, 0))
    elif goal == "bulk":
        auto_target_calories = round(tdee * 1.12, 0)
    else:
        auto_target_calories = tdee

    clamped_adj = max(-1500, min(1500, int(calorie_adjustment)))
    target_calories = max(1000.0, round(auto_target_calories + clamped_adj, 0))

    if body_composition is not None:
        lbm = body_composition.lean_body_mass_kg
        lbm_factor = {"cut": 2.3, "recomp": 2.5, "maintain": 2.0, "bulk": 2.1}.get(goal, 2.0)
        protein_g = round(lbm * lbm_factor, 0)
        max_prot_pct = 0.40 if goal == "recomp" else 0.38
        protein_g = min(protein_g, round((target_calories * max_prot_pct) / 4.0, 0))
        effective_weight = lbm / 0.82
    else:
        # Adjust effective protein weight when BMI > 30 so targets remain realistic
        height_m = max(0.5, height_cm / 100.0)
        max_ref_weight = 25.0 * height_m * height_m
        effective_weight = weight_kg
        if bmi.value > 30.0:
            effective_weight = max_ref_weight + 0.35 * (weight_kg - max_ref_weight)

        protein_factor = {"cut": 2.0, "recomp": 2.2, "maintain": 1.6, "bulk": 1.8}.get(goal, 1.6)
        protein_g = round(effective_weight * protein_factor, 0)
        max_prot_pct = 0.38 if goal == "recomp" else 0.35
        protein_g = min(protein_g, round((target_calories * max_prot_pct) / 4.0, 0))

    fat_factor = 0.85 if goal == "recomp" else 0.9
    fat_g = round(effective_weight * fat_factor, 0)
    min_fat = round((target_calories * 0.20) / 9.0, 0)
    max_fat = round((target_calories * (0.32 if goal == "recomp" else 0.35)) / 9.0, 0)
    fat_g = max(min_fat, min(fat_g, max_fat))

    remaining_kcal = max(200.0, target_calories - (protein_g * 4.0) - (fat_g * 9.0))
    carbs_g = max(50.0, round(remaining_kcal / 4.0, 0))
    fiber_g = max(25.0, round((target_calories / 1000.0) * 14.0, 1))

    goal_forecast = calculate_goal_forecast(
        weight_kg=weight_kg,
        tdee=tdee,
        target_calories=target_calories,
        goal=goal,
        body_composition=body_composition,
        target_weight_kg=target_weight_kg,
        reference_date=reference_date,
    )

    pref_tuples: list[tuple[str, str, float | None]] = []
    for p in vitamin_preferences:
        if isinstance(p, tuple):
            pref_tuples.append(p)
        else:
            pref_tuples.append((p.vitamin_key, p.status, p.custom_limit))

    vitamin_targets = build_vitamin_targets(sex=sex, preferences=pref_tuples)
    return DailyNutritionPlanOut(
        bmi=bmi,
        bmr=bmr,
        tdee=tdee,
        auto_target_calories=auto_target_calories,
        calorie_adjustment=clamped_adj,
        bmr_formula=bmr_formula,  # type: ignore[arg-type]
        body_composition=body_composition,
        goal_forecast=goal_forecast,
        target_macros=MacroNutrientsSchema(
            calories=target_calories,
            protein=protein_g,
            fat=fat_g,
            carbs=carbs_g,
            fiber=fiber_g,
        ),
        vitamin_targets=vitamin_targets,
    )


def evaluate_vitamin_warnings(
    item_micros: dict[str, float],
    daily_micros_before: dict[str, float],
    vitamin_targets: list[VitaminTargetOut],
) -> list[MealWarningOut]:
    """Generate warnings when a meal contributes significantly to an 'excess' vitamin or pushes over limit."""
    warnings: list[MealWarningOut] = []
    for target in vitamin_targets:
        added = item_micros.get(target.vitamin_key, 0.0)
        before = daily_micros_before.get(target.vitamin_key, 0.0)
        after = before + added

        if target.status == "excess":
            cap = max(target.target_amount, 0.001)
            if after > cap and (added > 0 or before > cap):
                warnings.append(
                    MealWarningOut(
                        level="alert",
                        vitamin_key=target.vitamin_key,
                        message=(
                            f"Превышение по «{target.title_ru}» (режим снижения): "
                            f"{round(after, 1)} / {round(cap, 1)} {target.unit}. "
                            f"Лучше заменить часть порции на: {target.foods_to_prefer[0] if target.foods_to_prefer else 'легкие продукты'}."
                        ),
                    )
                )
            elif added >= cap * 0.30:
                warnings.append(
                    MealWarningOut(
                        level="warning",
                        vitamin_key=target.vitamin_key,
                        message=(
                            f"Высокое содержание «{target.title_ru}» (+{round(added, 1)} {target.unit}, "
                            f"{round(added / cap * 100)}% от вашего сниженного лимита {round(cap, 1)} {target.unit})."
                        ),
                    )
                )
        elif after > target.upper_limit and added > 0:
            warnings.append(
                MealWarningOut(
                    level="alert",
                    vitamin_key=target.vitamin_key,
                    message=(
                        f"Внимание: {target.title_ru} выше безопасного верхнего порога "
                        f"({round(after, 1)} > {round(target.upper_limit, 1)} {target.unit})."
                    ),
                )
            )
    return warnings


def build_vitamin_progress(
    daily_micros: dict[str, float],
    vitamin_targets: list[VitaminTargetOut],
) -> list[VitaminProgressOut]:
    """Compute progress rows for each tracked vitamin."""
    rows: list[VitaminProgressOut] = []
    for target in vitamin_targets:
        consumed = round(daily_micros.get(target.vitamin_key, 0.0), 1)
        denom = max(target.target_amount, 0.001)
        ratio = round(consumed / denom, 3)
        limit = target.target_amount if target.status == "excess" else target.upper_limit
        is_over = consumed > limit
        rows.append(
            VitaminProgressOut(
                vitamin_key=target.vitamin_key,
                title_ru=target.title_ru,
                unit=target.unit,
                status=target.status,
                consumed=consumed,
                target_amount=target.target_amount,
                upper_limit=target.upper_limit,
                ratio=ratio,
                is_over_limit=is_over,
            )
        )
    return rows


def _band_score(actual: float, target: float, tolerance: float = 0.08, penalty_slope: float = 180.0) -> int:
    if target <= 0:
        return 100
    diff_ratio = abs(actual - target) / target
    if diff_ratio <= tolerance:
        return 100
    return max(0, min(100, round(100.0 - (diff_ratio - tolerance) * penalty_slope)))


def calculate_adherence_score(
    consumed: MacroNutrientsSchema,
    target: MacroNutrientsSchema,
    goal: str,
) -> AdherenceBreakdownOut:
    """Goal-fair adherence score (0..100) comparing consumed macros to personal goal targets."""
    if consumed.calories <= 0 and consumed.protein <= 0 and consumed.carbs <= 0 and consumed.fat <= 0:
        return AdherenceBreakdownOut(
            total_score=0,
            calories_score=0,
            protein_score=0,
            balance_score=0,
            fiber_score=0,
        )

    cal_target = max(target.calories, 1.0)
    cal_diff = (consumed.calories - cal_target) / cal_target
    if abs(cal_diff) <= 0.08:
        calories_score = 100
    elif goal == "cut" and -0.18 <= cal_diff < -0.08:
        # On a cut, slightly under calories is penalized gently
        calories_score = max(75, round(100.0 - abs(cal_diff + 0.08) * 140.0))
    elif goal == "recomp" and -0.12 <= cal_diff < -0.08:
        calories_score = max(82, round(100.0 - abs(cal_diff + 0.08) * 120.0))
    elif goal == "bulk" and 0.08 < cal_diff <= 0.18:
        # On a bulk, slightly over calories is penalized gently
        calories_score = max(75, round(100.0 - abs(cal_diff - 0.08) * 140.0))
    else:
        calories_score = max(0, min(100, round(100.0 - (abs(cal_diff) - 0.08) * 175.0)))

    prot_ratio = consumed.protein / max(target.protein, 1.0)
    if 0.90 <= prot_ratio <= 1.40:
        protein_score = 100
    elif prot_ratio < 0.90:
        protein_score = max(0, round((prot_ratio / 0.90) * 100.0))
    else:
        protein_score = max(60, round(100.0 - (prot_ratio - 1.40) * 80.0))

    fat_score = _band_score(consumed.fat, target.fat, tolerance=0.15, penalty_slope=140.0)
    carbs_score = _band_score(consumed.carbs, target.carbs, tolerance=0.15, penalty_slope=140.0)
    balance_score = round((fat_score + carbs_score) / 2.0)

    fiber_ratio = consumed.fiber / max(target.fiber, 1.0)
    if fiber_ratio >= 0.85:
        fiber_score = 100
    else:
        fiber_score = max(0, round((fiber_ratio / 0.85) * 100.0))

    total = round(
        calories_score * 0.45
        + protein_score * 0.25
        + balance_score * 0.20
        + fiber_score * 0.10
    )
    return AdherenceBreakdownOut(
        total_score=max(0, min(100, total)),
        calories_score=calories_score,
        protein_score=protein_score,
        balance_score=balance_score,
        fiber_score=fiber_score,
    )


def calculate_streak_days(
    date_to_score: dict[str, int],
    reference_date: date,
    threshold: int = 80,
) -> int:
    """Count consecutive days (ending at reference_date or yesterday) with adherence >= threshold."""
    streak = 0
    today_key = reference_date.isoformat()
    cursor = reference_date
    if date_to_score.get(today_key, 0) < threshold:
        cursor = reference_date - timedelta(days=1)

    while True:
        key = cursor.isoformat()
        if date_to_score.get(key, 0) >= threshold:
            streak += 1
            cursor -= timedelta(days=1)
        else:
            break
    return streak
