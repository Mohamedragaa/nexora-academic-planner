$ErrorActionPreference = "Stop"

Write-Host "Generating platform folders (Android, iOS, Web, Windows)..." -ForegroundColor Cyan
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error "Flutter was not found in PATH. Configure Flutter's bin folder first."
  exit 1
}

flutter create --platforms=android,ios,web,windows .
if ($LASTEXITCODE -ne 0) {
  Write-Error "flutter create failed. Save the complete terminal output."
  exit $LASTEXITCODE
}

flutter pub get
if ($LASTEXITCODE -ne 0) {
  Write-Error "flutter pub get failed. Save the complete terminal output."
  exit $LASTEXITCODE
}

Write-Host "Setup finished. Next run: flutter analyze" -ForegroundColor Green
