<#
.SYNOPSIS
    One-click lab demo launcher for PhishGuard-Stack (FastAPI backend + React frontend).
.DESCRIPTION
    Sets up backend/.venv and frontend/node_modules if missing, verifies the pre-trained
    model (backend/models/phishguard_model.joblib), starts Uvicorn (port 8000) and Vite (port 5173)
    in dedicated PowerShell windows, and polls /api/health until ready.
#>

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackendDir = Join-Path $RepoRoot "backend"
$FrontendDir = Join-Path $RepoRoot "frontend"
$VenvPython = Join-Path $BackendDir ".venv\Scripts\python.exe"
$ModelFile = Join-Path $BackendDir "models\phishguard_model.joblib"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  PhishGuard-Stack — Lab & Technical Seminar Demo Launcher" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# 1. Check Python & Node prerequisites
if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Error "Python is not installed or not on PATH. Install Python 3.11+ and retry."
}
if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    Write-Error "Node.js / npm is not installed or not on PATH. Install Node.js 18+ and retry."
}

# 2. Ensure backend virtual environment & dependencies
if (-not (Test-Path $VenvPython)) {
    Write-Host "[1/4] Creating Python virtual environment in backend\.venv..." -ForegroundColor Yellow
    python -m venv (Join-Path $BackendDir ".venv")
}
Write-Host "[1/4] Checking backend Python packages..." -ForegroundColor Yellow
& $VenvPython -c "import fastapi, uvicorn, sklearn, joblib" 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "      Installing backend requirements..." -ForegroundColor Gray
    & $VenvPython -m pip install --upgrade pip
    & $VenvPython -m pip install -r (Join-Path $BackendDir "requirements.txt")
}

# 3. Verify pre-trained model exists
if (-not (Test-Path $ModelFile)) {
    Write-Warning "Pre-trained model missing at $ModelFile. Training now (this may take a minute)..."
    Push-Location $BackendDir
    & $VenvPython "training\train_model.py"
    Pop-Location
} else {
    Write-Host "[2/4] Pre-trained PhishGuard-Stack model found ($ModelFile)." -ForegroundColor Green
}

# 4. Ensure frontend dependencies
if (-not (Test-Path (Join-Path $FrontendDir "node_modules"))) {
    Write-Host "[3/4] Installing frontend npm packages..." -ForegroundColor Yellow
    Push-Location $FrontendDir
    npm install
    Pop-Location
} else {
    Write-Host "[3/4] Frontend node_modules already present." -ForegroundColor Green
}

# 5. Launch FastAPI backend & React Vite frontend in separate windows
Write-Host "[4/4] Starting FastAPI Backend (:8000) and React Frontend (:5173)..." -ForegroundColor Yellow

$BackendCmd = "Set-Location '$BackendDir'; & '$VenvPython' -m uvicorn app.main:app --host 127.0.0.1 --port 8000"
Start-Process powershell -ArgumentList "-NoExit", "-Command", $BackendCmd

$FrontendCmd = "Set-Location '$FrontendDir'; npm run dev"
Start-Process powershell -ArgumentList "-NoExit", "-Command", $FrontendCmd

# 6. Wait for backend health check
$Healthy = $false
for ($i = 0; $i -lt 25; $i++) {
    Start-Sleep -Seconds 1
    try {
        $resp = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/health" -TimeoutSec 2
        if ($resp.status -eq "ok" -and $resp.model_ready -eq $true) {
            $Healthy = $true
            break
        }
    } catch { }
}

Write-Host ""
if ($Healthy) {
    Write-Host "READY! PhishGuard-Stack is running:" -ForegroundColor Green
} else {
    Write-Warning "Backend is still warming up — check the FastAPI PowerShell window."
}
Write-Host "  Web Dashboard    : http://localhost:5173" -ForegroundColor White
Write-Host "  Swagger API Docs : http://127.0.0.1:8000/docs" -ForegroundColor White
Write-Host "  CLI Scanner      : `"$VenvPython`" `"$RepoRoot\main.py`" <URL> --verbose" -ForegroundColor White
Write-Host "  Chrome Extension : chrome://extensions -> Developer mode -> Load unpacked -> `"$RepoRoot\extension`"" -ForegroundColor White
Write-Host "  Run Pytest (63)  : cd `"$BackendDir`"; .\.venv\Scripts\python.exe -m pytest -v" -ForegroundColor White
Write-Host "============================================================" -ForegroundColor Cyan
