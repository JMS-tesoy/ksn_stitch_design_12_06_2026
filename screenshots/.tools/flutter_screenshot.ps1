$ErrorActionPreference = 'Stop'

$toolsPath = $PSScriptRoot
$screenshotsPath = Split-Path -Parent $toolsPath
$projectRoot = Split-Path -Parent $screenshotsPath
$timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss-fff'
$outputPath = Join-Path $screenshotsPath "home_$timestamp.png"
$suffix = 1
while (Test-Path -LiteralPath $outputPath) {
  $outputPath = Join-Path $screenshotsPath "home_${timestamp}_$suffix.png"
  $suffix++
}

Push-Location $projectRoot
try {
  flutter screenshot -o $outputPath
  if ($LASTEXITCODE -ne 0) {
    throw "Flutter screenshot failed with exit code $LASTEXITCODE."
  }
} finally {
  Pop-Location
}

Write-Host "Saved screenshot to $outputPath"
