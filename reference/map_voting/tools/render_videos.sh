#!/bin/zsh
# Renders the Map Voting plan videos: frames (tools/record.mjs, port 9927) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg
# here), plus a poster JPEG per video.   tools/render_videos.sh [demo...]   demos: flow motion buttons voters ending cases compare final
# The flow demo needs the Top 3 world frames first (rendered from reference/top3_show's mock-up into the scratchpad):
#   MK_PRE="<hide #cap, the NextCard and the version line>" node tools/record.mjs ../top3_show/preview/record.html seq show 8.95 25.0 <SEQ dir> 30 9927
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/map-voting-frames"
typeset -A POSTER
POSTER=(flow 450 motion 380 buttons 220 voters 200 ending 300 cases 665 compare 260 final 300)  # poster frame numbers (30 fps)
if (( $# )); then demos=("$@"); else demos=(flow motion buttons voters ending cases compare); fi
for d in $demos; do
  node tools/record.mjs preview/record.html video "$d" "$F/$d" 30 9927
  tools/mp4 "$F/$d" "videos/map_vote_$d.mp4" 30 1920 1080 3500000
  idx=$(printf "%05d" ${POSTER[$d]})
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
