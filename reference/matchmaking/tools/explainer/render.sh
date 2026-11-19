#!/bin/zsh
# Renders the matchmaking explainer (mm-explainer): frames in headless Chrome (record.mjs: port 9995 video, 9996 stills,
# each Chrome run inside the machine-wide tools/lock.sh chrome) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# the poster, and the architecture still.      tools/explainer/render.sh [bitrate]
set -e
cd "$(dirname "$0")/../.."
F="${TMPDIR:-/tmp}/mm-explainer-frames"
RATE=${1:-1300000}
POSTER=738   # frame 738 = 24.6 s: the match server turns RUNNING, Kai still flying in, Mika's no-show
tools/lock.sh chrome node tools/explainer/record.mjs video how "$F" 30 captions
tools/mp4 "$F" videos/mm_how_it_works.mp4 30 1920 1080 $RATE
cp "$F/f$(printf %05d $POSTER).jpg" videos/poster_mm_how_it_works.jpg
rm -rf "$F"
tools/lock.sh chrome node tools/explainer/record.mjs still arch 0 videos/mm_architecture.png
ls -la videos/mm_how_it_works.mp4 videos/poster_mm_how_it_works.jpg videos/mm_architecture.png
echo ALL_DONE
