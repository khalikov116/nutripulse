@echo off
cd /d "%~dp0"

if not exist ".env" if exist ".env.example" (
  copy ".env.example" ".env" >nul
)

where uv >nul 2>nul
if errorlevel 1 (
  echo Installing uv...
  powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
  set "PATH=%USERPROFILE%\.local\bin;%PATH%"
)

uv run --python 3.12 uvicorn app.main:app --host 0.0.0.0 --port 8000
pause
