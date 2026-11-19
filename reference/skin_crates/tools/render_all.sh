#!/bin/zsh
# Renders every scene to frames, then MP4 (30 fps, 1080p). Usage: tools/render_all.sh [scene...]
# Needs the preview server: (cd preview && python3 -m http.server 8863 --bind 127.0.0.1)
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(single x10 types rarities spectator admin); fi
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30 | tail -1
  tools/mp4 "media/frames/$s" "media/crates_$s.mp4" 30 1920 1080 9000000 | tail -1
  rm -rf "media/frames/$s"
done
echo ALL_DONE
