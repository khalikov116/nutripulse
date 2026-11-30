"""Pydantic v2 request and response schemas for NutriPulse API."""

from datetime import datetime
from typing import Literal
from pydantic import BaseModel, ConfigDict, Field


SexType = Literal["male", "female"]
ActivityType = Literal["sedentary", "light", "moderate", "active", "very_active"]
GoalType = Literal["cut", "maintain", "bulk", "recomp"]
VitaminStatusType = Literal["normal", "deficient", "excess"]
MealType = Literal["breakfast", "lunch", "dinner", "snack"]
InputSourceType = Literal["text", "photo", "pattern", "mixed"]
PricingModeType = Literal["by_price", "by_grams", "by_unit"]
ReactionEmojiType = Literal["🔥", "💪", "👏", "🥗"]
EdemaLevelType = Literal["none", "mild", "moderate", "strong"]


class MacroNutrientsSchema(BaseModel):
    calories: float = 0.0
    protein: float = 0.0
    fat: float = 0.0
    carbs: float = 0.0
    fiber: float = 0.0


class VitaminPreferenceIn(BaseModel):
    vitamin_key: str
    status: VitaminStatusType = "normal"
    custom_limit: float | None = None


class VitaminPreferenceOut(VitaminPreferenceIn):
    model_config = ConfigDict(from_attributes=True)


class VitaminTargetOut(BaseModel):
    vitamin_key: str
    title_ru: str
    unit: str
    symbol: str
    status: VitaminStatusType
    base_rdi: float
    target_amount: float
    upper_limit: float
    dietary_note: str
    foods_to_avoid: list[str]
    foods_to_prefer: list[str]


class BMIResultOut(BaseModel):
    value: float
    category: str
    healthy_weight_min_kg: float
    healthy_weight_max_kg: float


class BodyCompositionOut(BaseModel):
    body_fat_percent: float
    target_body_fat_percent: float | None = None
    fat_mass_kg: float
    lean_body_mass_kg: float
    target_weight_kg: float | None = None
    fat_delta_kg: float | None = None


class GoalForecastOut(BaseModel):
    status: Literal["on_track", "achieved", "adjust_calories", "no_target"]
    headline: str
    estimated_weeks: float | None = None
    estimated_date: str | None = None
    weekly_weight_change_kg: float = 0.0
    weekly_fat_change_kg: float = 0.0
    weekly_muscle_change_kg: float = 0.0
    daily_calorie_delta: float = 0.0
    advice: str


class DailyNutritionPlanOut(BaseModel):
    bmi: BMIResultOut
    bmr: float
    tdee: float
    auto_target_calories: float
    calorie_adjustment: int = 0
    bmr_formula: Literal["mifflin_st_jeor", "katch_mcardle"] = "mifflin_st_jeor"
    body_composition: BodyCompositionOut | None = None
    goal_forecast: GoalForecastOut | None = None
    target_macros: MacroNutrientsSchema
    vitamin_targets: list[VitaminTargetOut]


class UserProfileIn(BaseModel):
    display_name: str = Field(min_length=1, max_length=80)
    sex: SexType = "male"
    age: int = Field(ge=12, le=110, default=28)
    height_cm: float = Field(ge=100, le=250, default=178.0)
    weight_kg: float = Field(ge=30, le=300, default=75.0)
    activity_level: ActivityType = "moderate"
    goal: GoalType = "maintain"
    body_fat_percent: float | None = Field(default=None, ge=3.0, le=65.0)
    target_body_fat_percent: float | None = Field(default=None, ge=3.0, le=65.0)
    target_weight_kg: float | None = Field(default=None, ge=30.0, le=300.0)
    calorie_adjustment: int = Field(default=0, ge=-1500, le=1500)
    vitamin_preferences: list[VitaminPreferenceIn] = Field(default_factory=list)


class UserProfileOut(BaseModel):
    id: str
    display_name: str
    sex: SexType
    age: int
    height_cm: float
    weight_kg: float
    activity_level: ActivityType
    goal: GoalType
    body_fat_percent: float | None = None
    target_body_fat_percent: float | None = None
    target_weight_kg: float | None = None
    calorie_adjustment: int = 0
    vitamin_preferences: list[VitaminPreferenceOut]


class UserMeResponse(BaseModel):
    profile: UserProfileOut
    plan: DailyNutritionPlanOut


class MealItemSchema(BaseModel):
    id: str | None = None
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


class MealWarningOut(BaseModel):
    level: Literal["info", "warning", "alert"] = "warning"
    vitamin_key: str | None = None
    message: str


class PatternSuggestionOut(BaseModel):
    name: str
    pricing_mode: PricingModeType = "by_grams"
    default_grams: float
    default_price_rub: float | None = None
    price_per_kg_rub: float | None = None
    calories_per_100g: float
    protein_per_100g: float
    fat_per_100g: float
    carbs_per_100g: float
    fiber_per_100g: float = 0.0
    micronutrients_per_100g: dict[str, float] = Field(default_factory=dict)


class AnalyzeMealJsonRequest(BaseModel):
    text: str = ""
    image_base64: str | None = None
    meal_type: MealType = "lunch"
    logged_date: str | None = None


class AnalyzeMealResponse(BaseModel):
    items: list[MealItemSchema]
    totals: MacroNutrientsSchema
    micronutrients: dict[str, float]
    warnings: list[MealWarningOut] = Field(default_factory=list)
    suggested_patterns: list[PatternSuggestionOut] = Field(default_factory=list)
    notes: str = ""
    analysis_mode: Literal["gemini", "pattern", "fallback"] = "fallback"
    input_source: InputSourceType = "text"


class CreateMealRequest(BaseModel):
    logged_date: str = Field(pattern=r"^\d{4}-\d{2}-\d{2}$")
    meal_type: MealType = "lunch"
    raw_input_text: str = ""
    input_source: InputSourceType = "text"
    items: list[MealItemSchema] = Field(min_length=1)
    notes: str = ""
    warnings: list[str] = Field(default_factory=list)
    save_patterns: bool = True


class MealLogOut(BaseModel):
    id: str
    logged_date: str
    logged_at: datetime
    meal_type: MealType
    raw_input_text: str
    input_source: InputSourceType
    totals: MacroNutrientsSchema
    micronutrients: dict[str, float]
    notes: str
    warnings: list[str]
    items: list[MealItemSchema]


class AdherenceBreakdownOut(BaseModel):
    total_score: int
    calories_score: int
    protein_score: int
    balance_score: int
    fiber_score: int


class VitaminProgressOut(BaseModel):
    vitamin_key: str
    title_ru: str
    unit: str
    status: VitaminStatusType
    consumed: float
    target_amount: float
    upper_limit: float
    ratio: float
    is_over_limit: bool


class DaySummaryResponse(BaseModel):
    date: str
    meals: list[MealLogOut]
    totals: MacroNutrientsSchema
    targets: MacroNutrientsSchema
    adherence: AdherenceBreakdownOut
    streak_days: int
    vitamin_progress: list[VitaminProgressOut]
    warnings: list[MealWarningOut]


class DayHistoryPointOut(BaseModel):
    date: str
    calories: float
    target_calories: float
    protein: float
    fat: float
    carbs: float
    fiber: float
    adherence_score: int
    meals_count: int


class FoodPatternIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    aliases: list[str] = Field(default_factory=list)
    pricing_mode: PricingModeType = "by_grams"
    default_grams: float = Field(gt=0, default=150.0)
    default_price_rub: float | None = Field(default=None, gt=0)
    price_per_kg_rub: float | None = Field(default=None, gt=0)
    calories_per_100g: float = Field(ge=0)
    protein_per_100g: float = Field(ge=0)
    fat_per_100g: float = Field(ge=0)
    carbs_per_100g: float = Field(ge=0)
    fiber_per_100g: float = Field(ge=0, default=0.0)
    micronutrients_per_100g: dict[str, float] = Field(default_factory=dict)


class FoodPatternUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    aliases: list[str] | None = None
    pricing_mode: PricingModeType | None = None
    default_grams: float | None = Field(default=None, gt=0)
    default_price_rub: float | None = Field(default=None, gt=0)
    price_per_kg_rub: float | None = Field(default=None, gt=0)
    calories_per_100g: float | None = Field(default=None, ge=0)
    protein_per_100g: float | None = Field(default=None, ge=0)
    fat_per_100g: float | None = Field(default=None, ge=0)
    carbs_per_100g: float | None = Field(default=None, ge=0)
    fiber_per_100g: float | None = Field(default=None, ge=0)
    micronutrients_per_100g: dict[str, float] | None = None


class FoodPatternOut(BaseModel):
    id: str
    name: str
    aliases: list[str]
    pricing_mode: PricingModeType
    default_grams: float
    default_price_rub: float | None
    price_per_kg_rub: float | None
    calories_per_100g: float
    protein_per_100g: float
    fat_per_100g: float
    carbs_per_100g: float
    fiber_per_100g: float
    micronutrients_per_100g: dict[str, float]
    use_count: int
    last_used_at: datetime


class GroupCreateIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)


class GroupJoinIn(BaseModel):
    invite_code: str = Field(min_length=4, max_length=12)


class GroupSummaryOut(BaseModel):
    id: str
    name: str
    invite_code: str
    member_count: int
    created_at: datetime


class ReactionCountOut(BaseModel):
    emoji: ReactionEmojiType
    count: int
    reacted_by_me: bool


class LeaderboardMemberOut(BaseModel):
    user_id: str
    display_name: str
    goal: GoalType
    adherence_score: int
    calories_consumed: float
    calories_target: float
    protein_consumed: float
    protein_target: float
    streak_days: int
    weekly_avg_score: int
    meals_today: int
    reactions: list[ReactionCountOut]


class GroupLeaderboardOut(BaseModel):
    group: GroupSummaryOut
    date: str
    members: list[LeaderboardMemberOut]


class GroupReactionIn(BaseModel):
    to_user_id: str
    emoji: ReactionEmojiType
    date: str = Field(pattern=r"^\d{4}-\d{2}-\d{2}$")


class BodyMeasurementIn(BaseModel):
    measured_date: str = Field(pattern=r"^\d{4}-\d{2}-\d{2}$")
    weight_kg: float = Field(ge=30.0, le=300.0)
    body_fat_percent: float | None = Field(default=None, ge=3.0, le=65.0)
    waist_cm: float | None = Field(default=None, ge=40.0, le=200.0)
    chest_cm: float | None = Field(default=None, ge=50.0, le=200.0)
    arm_cm: float | None = Field(default=None, ge=15.0, le=80.0)
    hip_cm: float | None = Field(default=None, ge=50.0, le=200.0)
    edema_level: EdemaLevelType = "none"
    condition_tags: list[str] = Field(default_factory=list)
    note: str = Field(default="", max_length=280)
    sync_profile: bool = True


class BodyMeasurementOut(BaseModel):
    id: str
    measured_date: str
    measured_at: datetime
    weight_kg: float
    body_fat_percent: float | None = None
    lean_body_mass_kg: float | None = None
    waist_cm: float | None = None
    chest_cm: float | None = None
    arm_cm: float | None = None
    hip_cm: float | None = None
    edema_level: EdemaLevelType = "none"
    condition_tags: list[str] = Field(default_factory=list)
    estimated_water_offset_kg: float = 0.0
    adjusted_weight_kg: float
    note: str


class DailyWellnessIn(BaseModel):
    log_date: str = Field(pattern=r"^\d{4}-\d{2}-\d{2}$")
    steps: int | None = Field(default=None, ge=0, le=200000)
    active_calories: float | None = Field(default=None, ge=0.0, le=10000.0)
    sleep_hours: float | None = Field(default=None, ge=0.0, le=24.0)
    sleep_quality: int | None = Field(default=None, ge=1, le=5)
    resting_hr: int | None = Field(default=None, ge=30, le=220)
    energy_level: int | None = Field(default=None, ge=1, le=5)
    mood_level: int | None = Field(default=None, ge=1, le=5)
    stress_level: int | None = Field(default=None, ge=1, le=5)
    back_comfort: int | None = Field(default=None, ge=1, le=5)
    muscle_soreness: bool | None = None
    salty_or_late_meal: bool | None = None
    stretch_sessions_done: int | None = Field(default=None, ge=0, le=50)
    source: str = Field(default="manual", max_length=32)


class DailyWellnessOut(BaseModel):
    id: str
    log_date: str
    steps: int = 0
    active_calories: float = 0.0
    sleep_hours: float | None = None
    sleep_quality: int | None = None
    resting_hr: int | None = None
    energy_level: int | None = None
    mood_level: int | None = None
    stress_level: int | None = None
    back_comfort: int | None = None
    muscle_soreness: bool = False
    salty_or_late_meal: bool = False
    stretch_sessions_done: int = 0
    source: str = "manual"
    updated_at: datetime


class HealthResponse(BaseModel):
    status: str
    gemini_configured: bool
    version: str
