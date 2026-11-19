#!/bin/zsh
# test.mp4 draws the Test Range with WebGL, which needs the GPU (CHROME_FLAGS=""); the others render GPU-off (the default).
cd "$(dirname "$0")/.."
CHROME_FLAGS="" VIDEO_PORT=9359 tools/render_videos.sh test:6.1 && VIDEO_PORT=9359 tools/render_videos.sh
