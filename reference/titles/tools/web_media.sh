#!/bin/zsh
# Copies every rendered MP4 into page/media_web with the index at the front (for the plan page).
set -e
cd "$(dirname "$0")/.."
mkdir -p page/media_web
for f in media/title*.mp4; do tools/faststart "$f" "page/media_web/${f:t}" >/dev/null; done
du -ch page/media_web/*.mp4 | tail -1
