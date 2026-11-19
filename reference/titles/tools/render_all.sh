#!/bin/zsh
# Renders every scene to frames, then MP4 (30 fps, 1080p). Usage: tools/render_all.sh [scene...]
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(overview serverlist tag_FreshInk tag_BubblegumPop tag_FrostGlint tag_TidalWave tag_ToxicOoze tag_Inferno tag_GoldVolt tag_Glitch tag_HoloFoil tag_CosmicOrbit tag_Developer); fi
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30
  out="media/titles_$s.mp4"; [[ $s == tag_* ]] && out="media/title_${s#tag_}.mp4"
  tools/mp4 "media/frames/$s" "$out" 30 1920 1080 8000000
  rm -rf "media/frames/$s"
done
echo ALL_DONE
