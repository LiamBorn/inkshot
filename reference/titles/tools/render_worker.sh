#!/bin/zsh
# One render worker: tools/render_worker.sh <worker 1-3> <scene...>  (each worker has its own Chrome port)
set -e
cd "$(dirname "$0")/.."
w=$1; shift
for s in "$@"; do
  rm -rf "media/frames/$s"
  node tools/record_w$w.mjs video "$s" "media/frames/$s" 30 > /dev/null
  out="media/titles_$s.mp4"; [[ $s == tag_* ]] && out="media/title_${s#tag_}.mp4"
  tools/mp4 "media/frames/$s" "$out" 30 1920 1080 8000000 | tail -1
  rm -rf "media/frames/$s"
done
echo "WORKER $w DONE"
