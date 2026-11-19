#!/bin/zsh
# Renders the Missions Panel videos (PLAN.md §14): preview/record_missions.html demos -> frames (kit/record.mjs, headless
# Chrome, port 9331) -> H.264 MP4 (kit/mp4) + a 1280 px poster from the video's own frame.
#   tools/render_missions.sh [demo[:posterSeconds][:slow]] ...   (default: the four Missions videos)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/lhp-mframes"
if (( $# )); then specs=("$@"); else specs=(missions:12.6 missions_top3:5.8 missions_devices:2.0 missions:12.6:2); fi
for spec in $specs; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-1}; slow=${parts[3]:-1}
  name=$demo; (( slow > 1 )) && name="${demo}_halfspeed"
  node kit/record.mjs preview/record_missions.html 9331 video "$demo" "$F/$name" 30 $slow captions
  kit/mp4 "$F/$name" "videos/$name.mp4" 30 1920 1080 3600000
  idx=$(awk -v p="$poster" -v s="$slow" 'BEGIN{printf "%05d", p*30*s}')
  sips -Z 1280 "$F/$name/f${idx}.jpg" --out "videos/$name.jpg" >/dev/null
  rm -rf "$F/$name"
done
ls -la videos | grep missions
echo ALL_DONE
