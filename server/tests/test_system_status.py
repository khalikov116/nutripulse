"""Unit and API tests for protected system telemetry endpoint."""

from pathlib import Path
from httpx import ASGITransport, AsyncClient
import pytest

from app.config import get_settings
from app.main import create_app
from app.routers.health import collect_system_status


@pytest.fixture
async def system_client(monkeypatch):
    def _make(token: str | None):
        if token is None:
            monkeypatch.delenv("ADMIN_DEVICE_TOKEN", raising=False)
            monkeypatch.setenv("ADMIN_DEVICE_TOKEN", "")
        else:
            monkeypatch.setenv("ADMIN_DEVICE_TOKEN", token)
        get_settings.cache_clear()
        app = create_app()
        return AsyncClient(transport=ASGITransport(app=app), base_url="http://test")

    yield _make
    get_settings.cache_clear()


async def test_system_status_forbidden_when_token_unset(system_client):
    async with system_client(None) as ac:
        resp = await ac.get("/api/v1/system/status", headers={"X-Device-Token": "any-token"})
        assert resp.status_code == 403


async def test_system_status_forbidden_on_missing_or_wrong_token(system_client):
    async with system_client("secret-admin-token") as ac:
        resp_missing = await ac.get("/api/v1/system/status")
        assert resp_missing.status_code == 403

        resp_wrong = await ac.get("/api/v1/system/status", headers={"X-Device-Token": "wrong"})
        assert resp_wrong.status_code == 403


async def test_system_status_ok_with_valid_token(system_client):
    async with system_client("secret-admin-token") as ac:
        resp = await ac.get("/api/v1/system/status", headers={"X-Device-Token": "secret-admin-token"})
        assert resp.status_code == 200
        body = resp.json()
        assert "hostname" in body
        assert body["disk_total_gb"] > 0
        assert body["disk_free_gb"] >= 0
        assert isinstance(body["temperatures"], list)


def test_collect_system_status_parses_linux_hwmon_battery_and_proc(tmp_path: Path):
    sys_class = tmp_path / "sys_class"
    hwmon0 = sys_class / "hwmon" / "hwmon0"
    hwmon1 = sys_class / "hwmon" / "hwmon1"
    bat0 = sys_class / "power_supply" / "BAT0"
    proc = tmp_path / "proc"

    hwmon0.mkdir(parents=True)
    hwmon1.mkdir(parents=True)
    bat0.mkdir(parents=True)
    proc.mkdir(parents=True)

    (hwmon0 / "name").write_text("coretemp\n", encoding="utf-8")
    (hwmon0 / "temp1_label").write_text("Package id 0\n", encoding="utf-8")
    (hwmon0 / "temp1_input").write_text("54500\n", encoding="utf-8")

    (hwmon1 / "name").write_text("nvme\n", encoding="utf-8")
    (hwmon1 / "temp1_label").write_text("Composite\n", encoding="utf-8")
    (hwmon1 / "temp1_input").write_text("41000\n", encoding="utf-8")

    (bat0 / "capacity").write_text("80\n", encoding="utf-8")
    (bat0 / "status").write_text("Charging\n", encoding="utf-8")

    (proc / "meminfo").write_text(
        "MemTotal:       16777216 kB\nMemFree:         2097152 kB\nMemAvailable:   14680064 kB\n",
        encoding="utf-8",
    )
    (proc / "uptime").write_text("3661.52 12000.00\n", encoding="utf-8")

    status = collect_system_status(sys_class_dir=sys_class, proc_dir=proc)

    assert status.max_temp_c == 54.5
    assert len(status.temperatures) == 2
    assert status.temperatures[0].name == "coretemp"
    assert status.temperatures[0].label == "Package id 0"
    assert status.temperatures[0].temp_c == 54.5
    assert status.temperatures[1].name == "nvme"
    assert status.temperatures[1].temp_c == 41.0
    assert status.battery is not None
    assert status.battery.capacity_percent == 80
    assert status.battery.status == "Charging"
    assert status.memory_total_gb == 16.0
    assert status.memory_available_gb == 14.0
    assert status.uptime_seconds == 3661.5
