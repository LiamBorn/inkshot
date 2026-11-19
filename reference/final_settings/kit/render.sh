#!/bin/zsh
# Renders demos of a kit page to MP4 (1920 x 1080, 30 fps) + a poster JPEG each.
#   kit/render.sh <screenDir> <port> <demo>[:posterSeconds] ...
#   e.g. kit/render.sh screens/weapons 9303 weapons_tour:6.5 weapons_states
# Output: <screenDir>/videos/<demo>.mp4 and <screenDir>/videos/<demo>.jpg. Frames go to $TMPDIR and are deleted.
# Env: SLOW=2 renders at half speed; CAPTIONS=nocaptions turns captions off; BITRATE (default 3000000).
set -e
KIT="$(cd "$(dirname "$0")" && pwd)"
DIR="$1"; PORT="$2"; shift 2
PAGE="$DIR/record.html"
mkdir -p "$DIR/videos"
for spec in "$@"; do
  demo="${spec%%:*}"; poster="${spec#*:}"; [[ "$poster" == "$spec" ]] && poster=""
  F="${TMPDIR:-/tmp}/fs-frames-$PORT-$demo"
  node "$KIT/record.mjs" "$PAGE" "$PORT" video "$demo" "$F" 30 "${SLOW:-1}" "${CAPTIONS:-captions}"
  "$KIT/mp4" "$F" "$DIR/videos/$demo.mp4" 30 1920 1080 "${BITRATE:-3000000}"
  n=$(ls "$F" | wc -l | tr -d ' ')
  if [[ -n "$poster" ]]; then idx=$(awk -v p="$poster" 'BEGIN{printf "%05d", p*30}'); else idx=$(printf "%05d" $(( n / 2 ))); fi
  cp "$F/f${idx}.jpg" "$DIR/videos/$demo.jpg"
  rm -rf "$F"
done
ls -la "$DIR/videos"
