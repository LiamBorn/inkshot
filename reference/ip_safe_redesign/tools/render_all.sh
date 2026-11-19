#!/bin/zsh
# Renders every scene to frames, then MP4 (30 fps, 1080p). Usage: tools/render_all.sh [scene...]
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(squid options wall respawn paint hide words gadgets); fi
i=0
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30
  tools/mp4 "media/frames/$s" "media/redesign_$s.mp4" 30 1920 1080 10000000
  echo "MP4_DONE $s"
done
echo ALL_DONE
