#!/bin/zsh
# Renders plan videos from the 3-D scenes: frames (tools/record3d.mjs, headless Chrome) -> H.264 MP4 (kit/mp4) + poster.
#   tools/render3d.sh <port 9369|9370> <demo[:posterSeconds]> ...
# The bitrate keeps each file under ~11 MB (an artifact file must stay under 15 MB). Resumes a stalled render (6 tries).
set -e
cd "$(dirname "$0")/.."
PORT=$1; shift
F="${TMPDIR:-/tmp}/inspect-frames-$PORT"
for spec in "$@"; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-3}
  ok=0
  for attempt in 1 2 3 4 5 6; do
    start=0; (( attempt > 1 )) && start=$(ls "$F/$demo" 2>/dev/null | wc -l | tr -d ' ')
    if node tools/record3d.mjs preview/scenes/_page.html video "$demo" "$F/$demo" 30 $PORT $start; then ok=1; break; fi
    echo "render of $demo stalled at frame $(ls "$F/$demo" 2>/dev/null | wc -l | tr -d ' '); restarting"
    pkill -9 -f "remote-debugging-port=$PORT" 2>/dev/null || true; sleep 2
  done
  (( ok )) || { echo "render of $demo FAILED"; exit 1; }
  n=$(ls "$F/$demo" | grep -c jpg); br=$(( 11000000 * 8 * 30 / (n > 0 ? n : 1) )); (( br > 5000000 )) && br=5000000
  kit/mp4 "$F/$demo" "videos/$demo.mp4" 30 1920 1080 $br
  idx=$(awk -v p="$poster" 'BEGIN{printf "%05d", p*30}')
  sips -Z 1280 "$F/$demo/f${idx}.jpg" --out "videos/$demo.jpg" >/dev/null
  rm -rf "$F/$demo"
  echo "DONE $demo"
done
ls -la videos | tail -20
echo ALL_DONE_$PORT
