#!/usr/bin/env bash
set -euo pipefail

CLEAN=0
if [[ "${1:-}" == "--clean" ]]; then
  CLEAN=1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GUI_SCRIPT="$REPO_ROOT/tools/future_predictor_modern_gui.py"
DIST_DIR="$REPO_ROOT/dist"
BUILD_DIR="$REPO_ROOT/build"
SPEC_FILE="$REPO_ROOT/JuliaFuturePredictorGUI.spec"
APP_DIR="$DIST_DIR/JuliaFuturePredictorGUI"
ARCHIVE_PATH="$DIST_DIR/JuliaFuturePredictorGUI-linux-x86_64.tar.gz"
ICON_SOURCE="$REPO_ROOT/tools/linux/julia_future_predictor_gui.svg"
INSTALL_SCRIPT_SOURCE="$REPO_ROOT/tools/install_linux_desktop.sh"

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "This script is intended to run on Linux." >&2
  exit 1
fi

if [[ ! -f "$GUI_SCRIPT" ]]; then
  echo "GUI script not found: $GUI_SCRIPT" >&2
  exit 1
fi

if [[ "$CLEAN" -eq 1 ]]; then
  echo "Cleaning previous build artifacts..."
  rm -rf "$DIST_DIR" "$BUILD_DIR" "$SPEC_FILE"
fi

echo "Installing/updating PyInstaller in current Python environment..."
python3 -m pip install --upgrade pip pyinstaller

echo "Building Linux GUI bundle..."
python3 -m PyInstaller --noconfirm --clean --windowed --name JuliaFuturePredictorGUI "$GUI_SCRIPT"

if [[ ! -d "$APP_DIR" ]]; then
  echo "Build completed but output folder not found at: $APP_DIR" >&2
  exit 1
fi

if [[ -f "$ICON_SOURCE" ]]; then
  cp "$ICON_SOURCE" "$APP_DIR/julia_future_predictor_gui.svg"
fi

if [[ -f "$INSTALL_SCRIPT_SOURCE" ]]; then
  cp "$INSTALL_SCRIPT_SOURCE" "$APP_DIR/install_linux_desktop.sh"
  chmod +x "$APP_DIR/install_linux_desktop.sh"
fi

echo "Creating tar.gz deployment bundle..."
tar -C "$DIST_DIR" -czf "$ARCHIVE_PATH" "JuliaFuturePredictorGUI"

echo "Build complete."
echo "App folder: $APP_DIR"
echo "Deployment archive: $ARCHIVE_PATH"
echo "Optional desktop launcher install: bash tools/install_linux_desktop.sh"
