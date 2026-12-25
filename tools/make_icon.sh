#!/bin/zsh
# Makes Resources/AppIcon.icns from Resources/AppIcon-preview.png (1024 px,
# transparent margin included). AppIcon.svg is the editable artwork: export it
# over the PNG first if you change it.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=Resources/AppIcon-preview.png
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/AppIcon.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$SRC" --out "$work/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$SRC" --out "$work/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$work/AppIcon.iconset" -o Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"
