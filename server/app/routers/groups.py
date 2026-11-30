"""Multiplayer private groups, invite codes, fair adherence leaderboard, and reactions."""

from datetime import date
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_db
from app.deps import get_current_user
from app.models import Group, GroupMember, GroupReaction, User
from app.schemas import (
    GroupCreateIn,
    GroupJoinIn,
    GroupLeaderboardOut,
    GroupReactionIn,
    GroupSummaryOut,
)
from app.services.multiplayer import (
    build_group_leaderboard,
    build_group_summary,
    generate_invite_code,
)

router = APIRouter(prefix="/api/v1/groups", tags=["groups"])


@router.post("", response_model=GroupSummaryOut)
async def create_group(
    payload: GroupCreateIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> GroupSummaryOut:
    code = generate_invite_code()
    while (await db.execute(select(Group).where(Group.invite_code == code))).scalar_one_or_none() is not None:
        code = generate_invite_code()

    group = Group(
        name=payload.name.strip(),
        invite_code=code,
        owner_user_id=user.id,
    )
    db.add(group)
    await db.flush()
    db.add(GroupMember(group_id=group.id, user_id=user.id))
    await db.commit()
    await db.refresh(group)
    return await build_group_summary(db, group)


@router.post("/join", response_model=GroupSummaryOut)
async def join_group(
    payload: GroupJoinIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> GroupSummaryOut:
    code = payload.invite_code.strip().upper()
    res = await db.execute(select(Group).where(Group.invite_code == code))
    group = res.scalar_one_or_none()
    if group is None:
        raise HTTPException(status_code=404, detail="Группа с таким кодом не найдена.")

    existing = (
        await db.execute(
            select(GroupMember).where(
                GroupMember.group_id == group.id,
                GroupMember.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if existing is None:
        db.add(GroupMember(group_id=group.id, user_id=user.id))
        await db.commit()

    return await build_group_summary(db, group)


@router.get("", response_model=list[GroupSummaryOut])
async def list_my_groups(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[GroupSummaryOut]:
    res = await db.execute(
        select(Group)
        .join(GroupMember, GroupMember.group_id == Group.id)
        .where(GroupMember.user_id == user.id)
        .order_by(Group.created_at.desc())
    )
    groups = list(res.scalars().all())
    return [await build_group_summary(db, g) for g in groups]


@router.get("/{group_id}/leaderboard", response_model=GroupLeaderboardOut)
async def get_leaderboard(
    group_id: str,
    date_str: str = Query(default_factory=lambda: date.today().isoformat(), alias="date"),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> GroupLeaderboardOut:
    try:
        date.fromisoformat(date_str)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Некорректная дата.") from exc

    group = (await db.execute(select(Group).where(Group.id == group_id))).scalar_one_or_none()
    if group is None:
        raise HTTPException(status_code=404, detail="Группа не найдена.")

    member = (
        await db.execute(
            select(GroupMember).where(
                GroupMember.group_id == group.id,
                GroupMember.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if member is None:
        raise HTTPException(status_code=403, detail="Вы не состоите в этой группе.")

    return await build_group_leaderboard(db, group, target_date_str=date_str, viewer_user_id=user.id)


@router.post("/{group_id}/reactions")
async def toggle_reaction(
    group_id: str,
    payload: GroupReactionIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    member = (
        await db.execute(
            select(GroupMember).where(
                GroupMember.group_id == group_id,
                GroupMember.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if member is None:
        raise HTTPException(status_code=403, detail="Вы не состоите в этой группе.")

    existing = (
        await db.execute(
            select(GroupReaction).where(
                GroupReaction.group_id == group_id,
                GroupReaction.from_user_id == user.id,
                GroupReaction.to_user_id == payload.to_user_id,
                GroupReaction.target_date == payload.date,
                GroupReaction.emoji == payload.emoji,
            )
        )
    ).scalar_one_or_none()

    if existing is not None:
        await db.delete(existing)
        await db.commit()
        return {"status": "removed"}

    db.add(
        GroupReaction(
            group_id=group_id,
            from_user_id=user.id,
            to_user_id=payload.to_user_id,
            target_date=payload.date,
            emoji=payload.emoji,
        )
    )
    await db.commit()
    return {"status": "added"}
