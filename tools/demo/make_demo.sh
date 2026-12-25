#!/bin/zsh
# Rebuilds docs/demo.gif. The panel in the clip is drawn by the app's own
# Panel.swift / ShotStore.swift; everything around it comes from main.swift.
# Needs macOS 26 or later (Liquid Glass), a Retina display and ffmpeg (brew install ffmpeg).
#   ./tools/demo/make_demo.sh [out.gif]
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:-docs/demo.gif}"
WORK=build/demo
command -v ffmpeg >/dev/null || { echo "Needs ffmpeg: brew install ffmpeg" >&2; exit 1; }
mkdir -p "$WORK"
swiftc -O -swift-version 5 \
  Sources/Panel.swift Sources/BoardChrome.swift Sources/Prefs.swift Sources/ShotStore.swift Sources/AppInfo.swift Sources/MenuBarIcon.swift \
  Sources/ScreencaptureSettings.swift Sources/Sweep.swift \
  tools/demo/samples.swift tools/demo/main.swift \
  -framework AppKit -framework Carbon -framework QuickLookThumbnailing \
  -module-cache-path "$WORK/cache" -o "$WORK/boarddemo"

# Drawn at 2x and scaled down, so text looks like a Retina recording.
"$WORK/boarddemo" tools/demo/assets "$WORK" \
  | ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 2560x1600 -r 25 -i - \
      -vf scale=1120:700:flags=lanczos -c:v ffv1 -pix_fmt bgr0 "$WORK/clip.mkv"
ffmpeg -v error -y -i "$WORK/clip.mkv" -filter_complex \
  "split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  "$OUT"
echo "Wrote $OUT ($(du -h "$OUT" | cut -f1 | tr -d ' '); stills in $WORK)"
