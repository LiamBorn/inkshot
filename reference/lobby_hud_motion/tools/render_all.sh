#!/bin/zsh
# Renders every scene to frames, then MP4 (30 fps, 1080p). Usage: tools/render_all.sh [scene...]
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(open hover events spawn back vote); fi
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30 after
  tools/mp4 "media/frames/$s" "media/lobby_hud_$s.mp4" 30 1920 1080 14000000
done
echo ALL_DONE
