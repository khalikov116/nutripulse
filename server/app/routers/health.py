"""Health check and protected system telemetry router."""

import os
from pathlib import Path
import secrets
import shutil
import socket

from fastapi import APIRouter, Header, HTTPException
from pydantic import BaseModel

from app.config import get_settings
from app.schemas import HealthResponse

router = APIRouter(tags=["health"])

_GIB_BYTES = 1024.0 ** 3
_GIB_KIB = 1024.0 ** 2


class TemperatureSensorOut(BaseModel):
    name: str
    label: str
    temp_c: float


class BatteryStatusOut(BaseModel):
    capacity_percent: int | None = None
    status: str | None = None


class SystemStatusResponse(BaseModel):
    hostname: str
    uptime_seconds: float | None = None
    load_avg_1m: float | None = None
    load_avg_5m: float | None = None
    load_avg_15m: float | None = None
    memory_total_gb: float | None = None
    memory_available_gb: float | None = None
    disk_total_gb: float
    disk_free_gb: float
    temperatures: list[TemperatureSensorOut]
    max_temp_c: float | None = None
    battery: BatteryStatusOut | None = None


def _read_text(path: Path) -> str | None:
    try:
        return path.read_text(encoding="utf-8", errors="ignore").strip()
    except OSError:
        return None


def _parse_millidegrees(raw: str | None) -> float | None:
    if not raw:
        return None
    try:
        return round(int(raw) / 1000.0, 1)
    except ValueError:
        return None


def _collect_temperatures(sys_class_dir: Path) -> list[TemperatureSensorOut]:
    sensors: list[TemperatureSensorOut] = []
    hwmon_root = sys_class_dir / "hwmon"
    if hwmon_root.is_dir():
        for hwmon_dir in sorted(hwmon_root.glob("hwmon*")):
            chip_name = _read_text(hwmon_dir / "name") or hwmon_dir.name
            for temp_file in sorted(hwmon_dir.glob("temp*_input")):
                temp_c = _parse_millidegrees(_read_text(temp_file))
                if temp_c is None:
                    continue
                base = temp_file.name.removesuffix("_input")
                label = _read_text(hwmon_dir / f"{base}_label") or base
                sensors.append(TemperatureSensorOut(name=chip_name, label=label, temp_c=temp_c))

    if sensors:
        return sensors

    thermal_root = sys_class_dir / "thermal"
    if thermal_root.is_dir():
        for zone_dir in sorted(thermal_root.glob("thermal_zone*")):
            temp_c = _parse_millidegrees(_read_text(zone_dir / "temp"))
            if temp_c is None:
                continue
            zone_type = _read_text(zone_dir / "type") or zone_dir.name
            sensors.append(TemperatureSensorOut(name="thermal", label=zone_type, temp_c=temp_c))
    return sensors


def _collect_battery(sys_class_dir: Path) -> BatteryStatusOut | None:
    power_root = sys_class_dir / "power_supply"
    if not power_root.is_dir():
        return None
    for bat_dir in sorted(power_root.glob("BAT*")):
        if not bat_dir.is_dir():
            continue
        cap_raw = _read_text(bat_dir / "capacity")
        capacity: int | None = None
        if cap_raw is not None:
            try:
                capacity = int(cap_raw)
            except ValueError:
                capacity = None
        status = _read_text(bat_dir / "status")
        return BatteryStatusOut(capacity_percent=capacity, status=status)
    return None


def _collect_meminfo(proc_dir: Path) -> tuple[float | None, float | None]:
    raw = _read_text(proc_dir / "meminfo")
    if not raw:
        return None, None
    values_kb: dict[str, int] = {}
    for line in raw.splitlines():
        if ":" not in line:
            continue
        key, rest = line.split(":", 1)
        parts = rest.strip().split()
        if not parts:
            continue
        try:
            values_kb[key.strip()] = int(parts[0])
        except ValueError:
            continue
    total = round(values_kb["MemTotal"] / _GIB_KIB, 2) if "MemTotal" in values_kb else None
    avail = round(values_kb["MemAvailable"] / _GIB_KIB, 2) if "MemAvailable" in values_kb else None
    return total, avail


def _collect_uptime(proc_dir: Path) -> float | None:
    raw = _read_text(proc_dir / "uptime")
    if not raw:
        return None
    first = raw.split()[0]
    try:
        return round(float(first), 1)
    except ValueError:
        return None


def collect_system_status(
    sys_class_dir: Path = Path("/sys/class"),
    proc_dir: Path = Path("/proc"),
) -> SystemStatusResponse:
    """Collect host temperatures, battery, RAM, disk, uptime, and load average."""
    temps = _collect_temperatures(sys_class_dir)
    max_temp = max((t.temp_c for t in temps), default=None)
    battery = _collect_battery(sys_class_dir)
    mem_total, mem_avail = _collect_meminfo(proc_dir)
    uptime = _collect_uptime(proc_dir)

    load_1m: float | None = None
    load_5m: float | None = None
    load_15m: float | None = None
    try:
        l1, l5, l15 = os.getloadavg()
        load_1m, load_5m, load_15m = round(l1, 2), round(l5, 2), round(l15, 2)
    except OSError:
        pass

    disk = shutil.disk_usage("/")
    return SystemStatusResponse(
        hostname=socket.gethostname(),
        uptime_seconds=uptime,
        load_avg_1m=load_1m,
        load_avg_5m=load_5m,
        load_avg_15m=load_15m,
        memory_total_gb=mem_total,
        memory_available_gb=mem_avail,
        disk_total_gb=round(disk.total / _GIB_BYTES, 2),
        disk_free_gb=round(disk.free / _GIB_BYTES, 2),
        temperatures=temps,
        max_temp_c=max_temp,
        battery=battery,
    )


@router.get("/health", response_model=HealthResponse)
async def health_check() -> HealthResponse:
    settings = get_settings()
    return HealthResponse(
        status="ok",
        gemini_configured=bool(settings.gemini_api_key.strip()),
        version=settings.app_version,
    )


@router.get("/api/v1/system/status", response_model=SystemStatusResponse)
async def system_status(
    x_device_token: str | None = Header(default=None, alias="X-Device-Token"),
) -> SystemStatusResponse:
    settings = get_settings()
    expected = settings.admin_device_token.strip()
    if not expected or not x_device_token or not secrets.compare_digest(x_device_token, expected):
        raise HTTPException(status_code=403, detail="Доступ к системному мониторингу запрещён.")
    return collect_system_status()
