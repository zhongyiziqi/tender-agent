# 在服务器上运行一次：创建 venv、安装依赖、准备数据目录。
# 用法（管理员 PowerShell）： Set-ExecutionPolicy -Scope Process Bypass -Force; .\setup-server.ps1
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$python = Get-Command python -ErrorAction SilentlyContinue
if ($null -eq $python) {
    throw "未找到 Python。请先安装 Python 3.11（勾选 Add to PATH）。"
}
Write-Host "使用 Python: $($python.Source)"

if (-not (Test-Path "$root\.venv")) {
    & $python.Source -m venv "$root\.venv"
}
$vp = "$root\.venv\Scripts\python.exe"
& $vp -m pip install --upgrade pip
& $vp -m pip install -e .

if (-not (Test-Path "$root\.env")) {
    Copy-Item "$root\.env.example" "$root\.env"
    Write-Host "已生成 .env，请编辑填入 LLM_API_KEY 等配置后重新启动。" -ForegroundColor Yellow
}

New-Item -ItemType Directory -Force -Path "$root\data" | Out-Null
Write-Host "依赖安装完成。" -ForegroundColor Green
