#!/bin/zsh
# 2026-10-27 edit (XP Feed + NewCrossHair): renders the three new videos the same way as render_videos.sh
# (frames from tools/record.mjs on port 9961 -> H.264 via tools/mp4) plus a poster each.
#   tools/render_polish.sh [crosshair xpfeed polish polishfinal]   (polish / polishfinal = the full HUD with no captions;
#   polishfinal = the finished look with every recommended pick)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/final-gameplay-hud-frames"
typeset -A POSTER OUT CAPS
POSTER=(crosshair 5.97 xpfeed 6.9 polish 10.82 polishfinal 10.36)
OUT=(crosshair polish_crosshair xpfeed polish_xp_feed polish polish_look polishfinal polish_final)
CAPS=(crosshair captions xpfeed captions polish none polishfinal none)
if (( $# )); then demos=("$@"); else demos=(crosshair xpfeed polish polishfinal); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 ${CAPS[$d]}
  tools/mp4 "$F/$d" "videos/${OUT[$d]}.mp4" 30 1920 1080 3500000
  idx=$(awk -v t=${POSTER[$d]} 'BEGIN { printf "%05d", int(t * 30 + 0.5) }')
  cp "$F/$d/f${idx}.jpg" "videos/poster_${OUT[$d]}.jpg"
  rm -rf "$F/$d"
done
ls -la videos/polish_* videos/poster_polish_*
echo ALL_DONE
