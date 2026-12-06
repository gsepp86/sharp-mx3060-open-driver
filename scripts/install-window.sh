#!/bin/sh
# Install SharpPrint into the applications list, with its own launcher.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
TARGET="$DATA/sharp-mx3060"
APPS="$DATA/applications"

if [ ! -f "$ROOT/tools/sharpwindow" ]; then
    echo "error: tools/sharpwindow missing, run this from the repository." >&2
    exit 1
fi

mkdir -p "$TARGET" "$APPS"
install -m 0755 "$ROOT/tools/sharpwindow" "$TARGET/sharpwindow"

# The desktop file carries @DIR@; here it becomes the installed folder.
sed "s|@DIR@|$TARGET|g" "$ROOT/tools/sharpwindow.desktop" \
    > "$APPS/sharpprint.desktop"
chmod 0644 "$APPS/sharpprint.desktop"

if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "$APPS/sharpprint.desktop" || true
else
    echo "note: desktop-file-validate not installed (desktop-file-utils), skipped."
fi

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPS" || true
fi

if ! python3 -c "import tkinter" >/dev/null 2>&1; then
    echo "warning: python3-tk is missing: sudo apt install python3-tk" >&2
fi

echo "launcher: $APPS/sharpprint.desktop"
echo "open the applications list and look for SharpPrint,"
echo "or start it with: gtk-launch sharpprint"
