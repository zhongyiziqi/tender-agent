# 用 NSSM 把后端注册为 Windows 服务（开机自启、崩溃自动拉起）。
# 前置：从 https://nssm.cc/download 下载 nssm.exe，放到 C:\nssm\nssm.exe（或改下面的 $nssm）。
# 用法（管理员 PowerShell）： Set-ExecutionPolicy -Scope Process Bypass -Force; .\install-service.ps1
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$nssm = "C:\nssm\nssm.exe"
$vp = "$root\.venv\Scripts\python.exe"

if (-not (Test-Path $nssm)) { throw "未找到 $nssm，请先下载 NSSM。" }
if (-not (Test-Path $vp)) { throw "未找到 $vp，请先运行 setup-server.ps1。" }

& $nssm install TenderAgent $vp
& $nssm set TenderAgent AppParameters "-m uvicorn app.main:app --host 0.0.0.0 --port 8000"
& $nssm set TenderAgent AppDirectory $root
& $nssm set TenderAgent AppStdout "$root\data\service-out.log"
& $nssm set TenderAgent AppStderr "$root\data\service-err.log"
& $nssm set TenderAgent AppStdoutCreationDisposition 4
& $nssm set TenderAgent AppStderrCreationDisposition 4
& $nssm set TenderAgent AppRotateFiles 1
& $nssm set TenderAgent AppRotateBytes 10485760
& $nssm set TenderAgent AppEnvironmentExtra "PYTHONUNBUFFERED=1"
& $nssm start TenderAgent

Write-Host "服务 TenderAgent 已安装并启动。日志：$root\data\service-*.log" -ForegroundColor Green
