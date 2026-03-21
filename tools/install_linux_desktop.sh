#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_DIR="$REPO_ROOT/dist/JuliaFuturePredictorGUI"
APP_BINARY="$APP_DIR/JuliaFuturePredictorGUI"
DESKTOP_TEMPLATE="$REPO_ROOT/tools/linux/JuliaFuturePredictorGUI.desktop.in"
ICON_SOURCE="$REPO_ROOT/tools/linux/julia_future_predictor_gui.svg"

INSTALL_ROOT="${HOME}/.local/opt/JuliaFuturePredictorGUI"
INSTALL_BIN="$INSTALL_ROOT/JuliaFuturePredictorGUI"
ICON_TARGET="${HOME}/.local/share/icons/hicolor/scalable/apps/julia_future_predictor_gui.svg"
DESKTOP_TARGET="${HOME}/.local/share/applications/julia-future-predictor-gui.desktop"

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "This installer is intended to run on Linux." >&2
  exit 1
fi

if [[ ! -x "$APP_BINARY" ]]; then
  echo "Built app binary not found: $APP_BINARY" >&2
  echo "Run: bash tools/build_gui_linux.sh --clean" >&2
  exit 1
fi

if [[ ! -f "$DESKTOP_TEMPLATE" ]]; then
  echo "Desktop template not found: $DESKTOP_TEMPLATE" >&2
  exit 1
fi

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "Icon source not found: $ICON_SOURCE" >&2
  exit 1
fi

echo "Installing app into $INSTALL_ROOT ..."
rm -rf "$INSTALL_ROOT"
mkdir -p "$INSTALL_ROOT"
cp -a "$APP_DIR/." "$INSTALL_ROOT/"

mkdir -p "$(dirname "$ICON_TARGET")"
cp "$ICON_SOURCE" "$ICON_TARGET"

mkdir -p "$(dirname "$DESKTOP_TARGET")"
sed \
  -e "s|__EXEC_PATH__|$INSTALL_BIN|g" \
  -e "s|__ICON_PATH__|$ICON_TARGET|g" \
  "$DESKTOP_TEMPLATE" > "$DESKTOP_TARGET"
chmod 644 "$DESKTOP_TARGET"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "${HOME}/.local/share/applications" >/dev/null 2>&1 || true
fi

echo "Desktop integration installed."
echo "Menu entry: Julia Future Predictor GUI"
echo "Binary: $INSTALL_BIN"
echo "Desktop file: $DESKTOP_TARGET"
