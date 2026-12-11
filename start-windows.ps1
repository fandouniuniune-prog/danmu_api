<#
  弹幕 API 本地一键启动（Windows）

  用法：
    powershell -ExecutionPolicy Bypass -File .\start-windows.ps1
  或在文件管理器里右键「使用 PowerShell 运行」。

  首次运行会 npm install，可能要几分钟；依赖已存在则直接启动。
  停止：Ctrl + C
#>

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

function Write-Step($msg) { Write-Host "[danmu] $msg" -ForegroundColor Cyan }

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    throw '未检测到 Node.js，请先安装 18 以上版本：https://nodejs.org/'
}
$nodeVersion = (& node -v).Trim()
Write-Step "Node $nodeVersion"

if (-not (Test-Path 'node_modules')) {
    Write-Step '首次运行，正在安装依赖（可能需要几分钟）...'
    & npm install
    if ($LASTEXITCODE -ne 0) { throw 'npm install 失败' }
}
else {
    Write-Step '依赖已存在，跳过 npm install'
}

if (-not (Test-Path 'config/.env')) {
    Copy-Item 'config/.env.example' 'config/.env'
    Write-Step '已从 config/.env.example 生成 config/.env（改完保存会自动热加载）'
}

$port = if ($env:DANMU_API_PORT) { $env:DANMU_API_PORT } else { '9321' }

$lanIp = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    Select-Object -First 1).IPAddress

Write-Host ''
Write-Step "本机访问：  http://127.0.0.1:$port/87654321"
if ($lanIp) { Write-Step "局域网访问：http://${lanIp}:$port/87654321" }
Write-Step '默认 token 87654321，建议对外使用前改成自己的'
Write-Step '按 Ctrl + C 停止'
Write-Host ''

& node ./danmu_api/server.js
