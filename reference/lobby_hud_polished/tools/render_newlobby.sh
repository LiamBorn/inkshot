#!/bin/zsh
# Renders the new lobby videos (PLAN.md §15): preview/record_newlobby.html demos -> frames (kit/record.mjs, headless
# Chrome, port 9331) -> H.264 MP4 (kit/mp4) + a 1280 px poster from the video's own frame.
#   tools/render_newlobby.sh [demo[:posterSeconds][:slow]] ...   (default: the four new lobby videos)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/lhp-nlframes"
if (( $# )); then specs=("$@"); else specs=(newlobby:15.5 newlobby_quests:11.0 newlobby_devices:2.0 newlobby:15.5:2); fi
for spec in $specs; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-1}; slow=${parts[3]:-1}
  name=$demo; (( slow > 1 )) && name="${demo}_halfspeed"
  node kit/record.mjs preview/record_newlobby.html 9331 video "$demo" "$F/$name" 30 $slow captions
  kit/mp4 "$F/$name" "videos/$name.mp4" 30 1920 1080 3600000
  idx=$(awk -v p="$poster" -v s="$slow" 'BEGIN{printf "%05d", p*30*s}')
  sips -Z 1280 "$F/$name/f${idx}.jpg" --out "videos/$name.jpg" >/dev/null
  rm -rf "$F/$name"
done
ls -la videos | grep newlobby
echo ALL_DONE
