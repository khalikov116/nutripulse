"""SQLAlchemy 2.0 ORM models for NutriPulse."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, JSON, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def _uuid() -> str:
    return str(uuid.uuid4())


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    """Registered device/user profile."""

    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    device_token: Mapped[str] = mapped_column(String(128), unique=True, index=True)
    display_name: Mapped[str] = mapped_column(String(80), default="Атлет")
    sex: Mapped[str] = mapped_column(String(16), default="male")
    age: Mapped[int] = mapped_column(Integer, default=28)
    height_cm: Mapped[float] = mapped_column(Float, default=178.0)
    weight_kg: Mapped[float] = mapped_column(Float, default=75.0)
    activity_level: Mapped[str] = mapped_column(String(24), default="moderate")
    goal: Mapped[str] = mapped_column(String(16), default="maintain")
    body_fat_percent: Mapped[float | None] = mapped_column(Float, nullable=True, default=None)
    target_body_fat_percent: Mapped[float | None] = mapped_column(Float, nullable=True, default=None)
    target_weight_kg: Mapped[float | None] = mapped_column(Float, nullable=True, default=None)
    calorie_adjustment: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    vitamin_preferences: Mapped[list["VitaminPreference"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    food_patterns: Mapped[list["FoodPattern"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    meals: Mapped[list["MealLog"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    measurements: Mapped[list["BodyMeasurement"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    wellness_logs: Mapped[list["DailyWellness"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )


class VitaminPreference(Base):
    """Per-user vitamin status (normal / deficient / excess) and optional custom limit."""

    __tablename__ = "vitamin_preferences"
    __table_args__ = (UniqueConstraint("user_id", "vitamin_key", name="uq_user_vitamin"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    vitamin_key: Mapped[str] = mapped_column(String(32))
    status: Mapped[str] = mapped_column(String(16), default="normal")
    custom_limit: Mapped[float | None] = mapped_column(Float, nullable=True)

    user: Mapped["User"] = relationship(back_populates="vitamin_preferences")


class FoodPattern(Base):
    """Learned frequent food / price-to-grams pattern for a user."""

    __tablename__ = "food_patterns"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(120))
    aliases_json: Mapped[list[str]] = mapped_column(JSON, default=list)
    pricing_mode: Mapped[str] = mapped_column(String(16), default="by_grams")
    default_grams: Mapped[float] = mapped_column(Float, default=100.0)
    default_price_rub: Mapped[float | None] = mapped_column(Float, nullable=True)
    price_per_kg_rub: Mapped[float | None] = mapped_column(Float, nullable=True)
    calories_per_100g: Mapped[float] = mapped_column(Float, default=0.0)
    protein_per_100g: Mapped[float] = mapped_column(Float, default=0.0)
    fat_per_100g: Mapped[float] = mapped_column(Float, default=0.0)
    carbs_per_100g: Mapped[float] = mapped_column(Float, default=0.0)
    fiber_per_100g: Mapped[float] = mapped_column(Float, default=0.0)
    micronutrients_per_100g_json: Mapped[dict[str, float]] = mapped_column(JSON, default=dict)
    use_count: Mapped[int] = mapped_column(Integer, default=1)
    last_used_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    user: Mapped["User"] = relationship(back_populates="food_patterns")


class MealLog(Base):
    """Logged meal entry for a specific calendar date."""

    __tablename__ = "meal_logs"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    logged_date: Mapped[str] = mapped_column(String(10), index=True)
    logged_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    meal_type: Mapped[str] = mapped_column(String(16), default="lunch")
    raw_input_text: Mapped[str] = mapped_column(Text, default="")
    input_source: Mapped[str] = mapped_column(String(16), default="text")
    total_calories: Mapped[float] = mapped_column(Float, default=0.0)
    total_protein: Mapped[float] = mapped_column(Float, default=0.0)
    total_fat: Mapped[float] = mapped_column(Float, default=0.0)
    total_carbs: Mapped[float] = mapped_column(Float, default=0.0)
    total_fiber: Mapped[float] = mapped_column(Float, default=0.0)
    micronutrients_json: Mapped[dict[str, float]] = mapped_column(JSON, default=dict)
    notes: Mapped[str] = mapped_column(Text, default="")
    ai_warnings_json: Mapped[list[str]] = mapped_column(JSON, default=list)

    user: Mapped["User"] = relationship(back_populates="meals")
    items: Mapped[list["MealItem"]] = relationship(
        back_populates="meal", cascade="all, delete-orphan"
    )


class MealItem(Base):
    """Individual dish/ingredient inside a logged meal."""

    __tablename__ = "meal_items"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    meal_id: Mapped[str] = mapped_column(ForeignKey("meal_logs.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(160))
    grams: Mapped[float] = mapped_column(Float, default=100.0)
    price_rub: Mapped[float | None] = mapped_column(Float, nullable=True)
    calories: Mapped[float] = mapped_column(Float, default=0.0)
    protein: Mapped[float] = mapped_column(Float, default=0.0)
    fat: Mapped[float] = mapped_column(Float, default=0.0)
    carbs: Mapped[float] = mapped_column(Float, default=0.0)
    fiber: Mapped[float] = mapped_column(Float, default=0.0)
    micronutrients_json: Mapped[dict[str, float]] = mapped_column(JSON, default=dict)
    matched_pattern_id: Mapped[str | None] = mapped_column(String(36), nullable=True)

    meal: Mapped["MealLog"] = relationship(back_populates="items")


class Group(Base):
    """Private multiplayer challenge group."""

    __tablename__ = "groups"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    name: Mapped[str] = mapped_column(String(80))
    invite_code: Mapped[str] = mapped_column(String(12), unique=True, index=True)
    owner_user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class GroupMember(Base):
    """Membership linking users to private groups."""

    __tablename__ = "group_members"
    __table_args__ = (UniqueConstraint("group_id", "user_id", name="uq_group_member"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    group_id: Mapped[str] = mapped_column(ForeignKey("groups.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    joined_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class GroupReaction(Base):
    """Emoji reactions between members on a given day."""

    __tablename__ = "group_reactions"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    group_id: Mapped[str] = mapped_column(ForeignKey("groups.id", ondelete="CASCADE"), index=True)
    from_user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    to_user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    target_date: Mapped[str] = mapped_column(String(10), index=True)
    emoji: Mapped[str] = mapped_column(String(16))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)


class BodyMeasurement(Base):
    """Intermediate body progress check-in (weight, body fat %, circumferences)."""

    __tablename__ = "body_measurements"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    measured_date: Mapped[str] = mapped_column(String(10), index=True)
    measured_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    weight_kg: Mapped[float] = mapped_column(Float)
    body_fat_percent: Mapped[float | None] = mapped_column(Float, nullable=True)
    waist_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    chest_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    arm_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    hip_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    edema_level: Mapped[str] = mapped_column(String(16), default="none")
    condition_tags_json: Mapped[list[str]] = mapped_column(JSON, default=list)
    note: Mapped[str] = mapped_column(Text, default="")

    user: Mapped["User"] = relationship(back_populates="measurements")


class DailyWellness(Base):
    """Daily Apple Watch / pedometer activity, sleep, wellbeing, and posture warm-up check-in."""

    __tablename__ = "daily_wellness"
    __table_args__ = (UniqueConstraint("user_id", "log_date", name="uq_user_wellness_date"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    log_date: Mapped[str] = mapped_column(String(10), index=True)
    steps: Mapped[int] = mapped_column(Integer, default=0)
    active_calories: Mapped[float] = mapped_column(Float, default=0.0)
    sleep_hours: Mapped[float | None] = mapped_column(Float, nullable=True)
    sleep_quality: Mapped[int | None] = mapped_column(Integer, nullable=True)
    resting_hr: Mapped[int | None] = mapped_column(Integer, nullable=True)
    energy_level: Mapped[int | None] = mapped_column(Integer, nullable=True)
    mood_level: Mapped[int | None] = mapped_column(Integer, nullable=True)
    stress_level: Mapped[int | None] = mapped_column(Integer, nullable=True)
    back_comfort: Mapped[int | None] = mapped_column(Integer, nullable=True)
    muscle_soreness: Mapped[bool] = mapped_column(Boolean, default=False)
    salty_or_late_meal: Mapped[bool] = mapped_column(Boolean, default=False)
    stretch_sessions_done: Mapped[int] = mapped_column(Integer, default=0)
    source: Mapped[str] = mapped_column(String(32), default="manual")
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    user: Mapped["User"] = relationship(back_populates="wellness_logs")
