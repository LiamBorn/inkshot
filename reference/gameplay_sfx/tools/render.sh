#!/bin/zsh
# One plan video, start to finish: frames (headless Chrome) -> H.264 MP4 -> soundtrack from the scene's cues
# (tools/soundtrack.py, the generated ElevenLabs sounds) -> muxed MP4 + poster.
#   tools/render.sh <page.html> <demo> <port 9301-9309> [posterTime]
#   -> videos/<demo>.mp4, videos/<demo>.jpg
set -e
cd "$(dirname "$0")/.."
page=$1 demo=$2 port=$3 poster=${4:-4}
F="${TMPDIR:-/tmp}/gameplay-sfx-frames-$demo"
rm -rf "$F"
node tools/record.mjs "$page" video "$demo" "$F" 30 "$port"
n=$(ls "$F" | grep -c jpg); br=$(( 11000000 * 8 * 30 / (n > 0 ? n : 1) )); (( br > 6000000 )) && br=6000000
mkdir -p videos
tools/mp4 "$F" "videos/$demo.silent.mp4" 30 1920 1080 $br
node tools/record.mjs "$page" cues "$demo" "$F.cues.json" "$port"
python3 tools/soundtrack.py "$F.cues.json" "$F.m4a"
tools/mux "videos/$demo.silent.mp4" "$F.m4a" "videos/$demo.mp4"
rm -f "videos/$demo.silent.mp4"
cp "$F.cues.json" "videos/$demo.cues.json"
python3 - "$F" "$poster" "videos/$demo.jpg" <<'PY'
import sys, os
from PIL import Image
d, t, dst = sys.argv[1], float(sys.argv[2]), sys.argv[3]
fs = sorted(x for x in os.listdir(d) if x.endswith(".jpg")); i = min(len(fs) - 1, int(t * 30))
im = Image.open(os.path.join(d, fs[i])); im.thumbnail((1280, 720)); im.save(dst, quality=85)
print("poster", dst)
PY
rm -rf "$F" "$F.m4a"
ls -la "videos/$demo.mp4"
