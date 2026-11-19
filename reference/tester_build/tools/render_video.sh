#!/bin/zsh
# One mock-up video, start to finish: frames (headless Chrome, under the chrome lock) -> H.264 MP4 -> optional soundtrack
# from the scene's cues (tools/sfx.py) -> poster still.
#   tools/render_video.sh <page.html> <demo> <out.mp4> <port 9951-9969> [audio] [posterTime]
# Example: tools/render_video.sh preview/vfx_combat/record.html vfx_combat videos/vfx_combat.mp4 9952 audio 6.5
set -e
cd "$(dirname "$0")/.."
page=$1 demo=$2 out=$3 port=$4 audio=${5:-none} poster=${6:-4}
F="${TMPDIR:-/tmp}/tester-build-frames-$demo"
tools/lock.sh chrome node tools/record.mjs "$page" video "$demo" "$F" 30 "$port"
mkdir -p "$(dirname "$out")"
silent="$out"
if [[ $audio == audio ]]; then silent="${out%.mp4}.silent.mp4"; fi
# bitrate: at most 6 Mbps, and small enough that the file stays under ~11 MB (artifact files must be < 15 MB)
n=$(ls "$F" | grep -c jpg); br=$(( 11000000 * 8 * 30 / (n > 0 ? n : 1) )); (( br > 6000000 )) && br=6000000
tools/mp4 "$F" "$silent" 30 1920 1080 $br
if [[ $audio == audio ]]; then
  node tools/record.mjs "$page" cues "$demo" "$F.cues.json" "$port"
  python3 tools/sfx.py mix "$F.cues.json" "$F.wav"
  tools/muxav "$silent" "$F.wav" "$out"
  rm -f "$silent" "$F.cues.json" "$F.wav"
fi
python3 - "$F" "$poster" "${out%.mp4}.jpg" <<'PY'
import sys, os
from PIL import Image
d, t, dst = sys.argv[1], float(sys.argv[2]), sys.argv[3]
fs = sorted(x for x in os.listdir(d) if x.endswith(".jpg")); i = min(len(fs) - 1, int(t * 30))
im = Image.open(os.path.join(d, fs[i])); im.thumbnail((1280, 720)); im.save(dst, quality=85)
print("poster", dst)
PY
rm -rf "$F"
ls -la "$out"
