param(
    [switch]$Clean
)

$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$guiScript = Join-Path $repoRoot "tools\future_predictor_modern_gui.py"
$distDir = Join-Path $repoRoot "dist"
$buildDir = Join-Path $repoRoot "build"
$specFile = Join-Path $repoRoot "future_predictor_modern_gui.spec"

if (-not (Test-Path $guiScript)) {
    throw "GUI script not found at $guiScript"
}

if ($Clean) {
    Write-Host "Cleaning old PyInstaller artifacts..."
    if (Test-Path $distDir) { Remove-Item -Recurse -Force $distDir }
    if (Test-Path $buildDir) { Remove-Item -Recurse -Force $buildDir }
    if (Test-Path $specFile) { Remove-Item -Force $specFile }
}

Write-Host "Installing PyInstaller in current Python environment..."
python -m pip install --upgrade pip pyinstaller

Write-Host "Building Windows executable..."
python -m PyInstaller --noconfirm --clean --windowed --name JuliaFuturePredictorGUI "$guiScript"

$exePath = Join-Path $distDir "JuliaFuturePredictorGUI\JuliaFuturePredictorGUI.exe"
if (Test-Path $exePath) {
    Write-Host "Build complete. Executable: $exePath"
} else {
    Write-Warning "Build finished but executable was not found at expected location."
}
