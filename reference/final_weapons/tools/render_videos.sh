#!/bin/zsh
# Renders the plan videos: preview/record.html demos -> frames (kit/record.mjs, headless Chrome) -> H.264 MP4 (kit/mp4,
# AVFoundation; there is no ffmpeg on this Mac) + a 1280 px poster taken from the video's own frame.
#   VIDEO_PORT=<port> tools/render_videos.sh [demo[:posterSeconds][:slow]] ...     (no arguments: the DEFAULT list)
# :2 renders a half-speed copy named <demo>_halfspeed. Run it in the background: a 20 s video takes ~2-4 min.
set -e
cd "$(dirname "$0")/.."
PORT="${VIDEO_PORT:?set VIDEO_PORT to this plan's video port (PLAN.md section 9)}"
F="${TMPDIR:-/tmp}/plan-frames-$PORT"
# software compositing by default: on 2026-11-04 GPU compositing stalled Page.captureScreenshot mid-video (twice) while GPU-off
# frames came out the same (mean difference 0.3 / 255) and faster. CHROME_FLAGS="" brings the GPU back.
: ${CHROME_FLAGS="--disable-gpu"}; export CHROME_FLAGS
DEFAULT=(tour:9.4 tour:9.4:2 rarities:13.9 passives:3.6 console:9.0 phone:9.5 scaling:7.6)   # test needs WebGL: CHROME_FLAGS="" tools/render_videos.sh test:6.1   # edit: every demo of this plan with its poster second, e.g. tour:3.6 controls:13 console:12.6 phone:5.7 scaling:9.4 tour:2.62:2
if (( $# )); then specs=("$@"); else specs=($DEFAULT); fi
for spec in $specs; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-1}; slow=${parts[3]:-1}
  name=$demo; (( slow > 1 )) && name="${demo}_halfspeed"
  # a headless Chrome stall makes record.mjs fail after its screenshot retries: kill that Chrome and resume from the last
  # frame on disk (frames are a pure function of time), up to 6 tries
  ok=0
  for attempt in 1 2 3 4 5 6; do
    start=0; (( attempt > 1 )) && start=$(ls "$F/$name" 2>/dev/null | wc -l | tr -d ' ')
    if node kit/record.mjs preview/record.html $PORT video "$demo" "$F/$name" 30 $slow captions $start; then ok=1; break; fi
    echo "render of $name stalled at frame $(ls "$F/$name" 2>/dev/null | wc -l | tr -d ' '); restarting Chrome and resuming"
    pkill -9 -f "remote-debugging-port=$PORT" 2>/dev/null || true
    sleep 2
  done
  (( ok )) || { echo "render of $name failed after 6 tries"; exit 1; }
  kit/mp4 "$F/$name" "videos/$name.mp4" 30 1920 1080 ${BITRATE:-3600000}
  idx=$(awk -v p="$poster" -v s="$slow" 'BEGIN{printf "%05d", p*30*s}')
  sips -Z 1280 "$F/$name/f${idx}.jpg" --out "videos/$name.jpg" >/dev/null
  rm -rf "$F/$name"
done
ls -la videos
echo ALL_DONE
