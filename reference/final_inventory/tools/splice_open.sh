#!/bin/zsh
# videos/open.mp4 = open_a (the press, rendered from preview/) + today's crate frame (lobby_minimal's crates_open5.mp4,
# 0.40 -> 6.40 s, with this plan's captions burned over its own) + open_b (back in the Inventory, rendered from preview/).
# Run after tools/render_videos.sh has made videos/open_a.mp4 and videos/open_b.mp4.
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/plan-frames-splice"
rm -rf "$F"; mkdir -p "$F"
MAXW=1920 tools/framegrab ../lobby_minimal/screens/crates/videos/crates_open5.mp4 "$F" 0.0333333 0.40 6.39 >/dev/null
python3 tools/burn_caption.py "$F" 30 '[[0, 2.85, "Today'"'"'s crate frame shows what you got (kept: your 10-29 pick, D11)", "the Lobby Minimal crate frame: a 1 s build-up, then the cards turn lowest rarity first; everyone else in the lobby still sees the 3D show on the plate"], [2.95, 6.1, "The summary: Open ×N again · Done", "Done brings you back to the Inventory with no wipe, as today; this frame keeps its minimal look until you design its final one in Figma (D30)"]]'
kit/mp4 "$F" videos/_seg_frame.mp4 30 1920 1080 ${BITRATE:-3600000}
mkdir -p videos/_parts
kit/concat videos/open.mp4 videos/open_a.mp4 videos/_seg_frame.mp4 videos/open_b.mp4
mv -f videos/open_a.mp4 videos/open_a.jpg videos/open_b.mp4 videos/_seg_frame.mp4 videos/_parts/ 2>/dev/null || true
mv -f videos/open_b.jpg videos/open.jpg
rm -rf "$F"
tools/vinfo videos/open.mp4
echo SPLICE_DONE
