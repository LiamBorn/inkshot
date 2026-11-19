#!/bin/zsh
# mm-lobby: renders the lobby-side matchmaking videos and stills (copied from reference/lobby_hud_new/tools/render_videos.sh,
# 2026-10-20). Frames: tools/lobby/record.mjs (port 9991 video, 9992 stills, each run under tools/lock.sh chrome) ->
# H.264 MP4 via tools/mp4 (AVFoundation; no ffmpeg here), a poster JPEG per video, the phone still and the states sheet.
#   tools/lobby/render_videos.sh [demo...]      demos: mm_spawn mm_gamemodes mm_banner   (stills always)
set -e
cd "$(dirname "$0")/../.."
F="${TMPDIR:-/tmp}/mm-lobby-frames"
typeset -A POSTER
POSTER=(mm_spawn 9.6 mm_gamemodes 8.4 mm_banner 12.3)
if (( $# )); then demos=("$@"); else demos=(mm_spawn mm_gamemodes mm_banner); fi
mkdir -p videos
for d in $demos; do
  tools/lock.sh chrome node tools/lobby/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/$d.mp4" 30 1920 1080 4000000
  idx=$(printf "%05d" $(( ${POSTER[$d]} * 30 )) )
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
tools/lock.sh chrome node tools/lobby/record.mjs phone phone 0.5 1.2 videos/mm_phone.jpg
tools/lock.sh chrome node tools/lobby/record.mjs still states 0.5 videos/mm_states.jpg
ls -la videos/mm_spawn* videos/mm_gamemodes* videos/mm_banner* videos/mm_phone.jpg videos/mm_states.jpg videos/poster_mm_*
echo ALL_DONE
