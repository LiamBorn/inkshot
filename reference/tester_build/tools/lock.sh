#!/bin/zsh
# Runs a command while holding a named machine-wide lock, so parallel sessions take turns on heavy renders.
#   tools/lock.sh chrome node tools/record.mjs ...      (locks: chrome = headless frame capture, blender = Blender renders)
# Stale locks (dead pid) are cleared automatically.
name=$1; shift
L="${TMPDIR:-/tmp}/tester-build-lock-$name"
while true; do
  if mkdir "$L" 2>/dev/null; then echo $$ > "$L/pid"; break; fi
  p=$(cat "$L/pid" 2>/dev/null)
  if [[ -n $p ]] && ! kill -0 $p 2>/dev/null; then rm -rf "$L"; continue; fi
  sleep 3
done
trap 'rm -rf "$L"' EXIT INT TERM
"$@"
