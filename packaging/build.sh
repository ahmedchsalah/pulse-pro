#!/usr/bin/env bash
# Build a standalone Pulse Pro executable (no Python needed to run it).
set -euo pipefail

cd "$(dirname "$0")/.."

PYBIN="${PYBIN:-.venv/bin/python}"

echo "==> Using interpreter: $PYBIN"
"$PYBIN" -m pip install --quiet --upgrade pyinstaller

echo "==> Building..."
"$PYBIN" -m PyInstaller \
    --name pulse-pro \
    --onefile \
    --windowed \
    --noconfirm \
    --clean \
    --add-data "pulsepro/resources:pulsepro/resources" \
    --collect-all PySide6 \
    --hidden-import PySide6.QtCharts \
    --paths . \
    packaging/launcher.py

echo
echo "==> Done. Standalone binary:"
ls -lh dist/pulse-pro
echo "Run it with:  ./dist/pulse-pro"
