#!/bin/zsh
# Renders the plan videos (v3, 2026-10-29): frames (tools/record.mjs) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# plus a poster per video taken from its own frames.
#   tools/render_videos.sh [demo...]
#   demos: walkthrough buttons scaling open browse buy skins preview passives edge gamepad
# Each MP4 stays under the Artifact file limit (15 MB): the 98 s walkthrough is encoded at 1280 x 720, the long ones at
# lower bitrates. (v2's videos, slime border included, are kept in videos/v2/.)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/weapons-inkshot-frames"
if (( $# )); then demos=("$@"); else demos=(walkthrough buttons scaling open browse buy skins preview passives edge gamepad); fi
typeset -A POSTER
POSTER=(walkthrough 13.4 buttons 41.2 scaling 17.6 open 3.6 browse 7.2 buy 9.4 skins 3.6 preview 3.6 passives 11.0 edge 7.9 gamepad 12.4)
for d in $demos; do
  w=1920; h=1080; rate=4500000
  [[ $d == walkthrough ]] && { w=1280; h=720; rate=1150000; }
  [[ $d == buttons ]] && rate=1900000
  [[ $d == scaling ]] && rate=2600000
  [[ $d == browse ]] && rate=3900000
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  python3 -c "
from PIL import Image
im = Image.open('$F/$d/f%05d.jpg' % round(${POSTER[$d]} * 30)); im.resize((1280, 720), Image.LANCZOS).save('videos/poster_$d.jpg', quality=82)"
  tools/mp4 "$F/$d" "videos/weapons_$d.mp4" 30 $w $h $rate
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
