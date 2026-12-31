# 生产启动脚本：不使用 --reload，监听 0.0.0.0:8000。
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
& "$root\.venv\Scripts\python.exe" -m uvicorn app.main:app --host 0.0.0.0 --port 8000
