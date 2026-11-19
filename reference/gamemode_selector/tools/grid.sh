#!/bin/zsh
# Tiles stills into one JPEG (2 per row at 960 px) through headless Chrome: STILL_PORT=<port> tools/grid.sh out.jpg a.jpg b.jpg ...
set -e
OUT="$1"; shift
H="${TMPDIR:-/tmp}/fs-grid-$$.html"
{ echo '<!doctype html><html><body style="margin:0;background:#111;display:flex;flex-wrap:wrap;width:1920px">'
  for f in "$@"; do echo "<div style=\"position:relative\"><img src=\"file://${f:a}\" style=\"width:960px;height:540px;display:block\"><span style=\"position:absolute;left:8px;top:6px;color:#ff0;font:700 20px sans-serif;background:#000a;padding:2px 6px\">${f:t:r}</span></div>"; done
  echo '</body></html>'; } > "$H"
n=$#; rows=$(( (n + 1) / 2 ))
node "$(dirname "$0")/../kit/record.mjs" "$H" "${STILL_PORT:?set STILL_PORT to this plan's stills port}" page "$OUT" 1920 $(( rows * 540 )) >/dev/null
rm -f "$H"; echo "$OUT"
