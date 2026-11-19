#!/bin/zsh
# 3-way merge of the two GameplayScreen copies (A1 = top bar/feed, A2 = aim/bottom) against the pulled base.
# Output: code/merged/…GameplayScreen.lua; prints the conflict count (0 = clean).
set -e
cd "$(dirname "$0")/.."
F=Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua
mkdir -p code/merged
cp code/a1/new/$F /tmp/hud_a1_$$.lua
set +e
git merge-file -p -L A1 -L base -L A2 /tmp/hud_a1_$$.lua code/base/$F code/a2/new/$F > code/merged/$F
n=$?
set -e
rm -f /tmp/hud_a1_$$.lua
echo "conflicts: $n"
grep -n '^<<<<<<<\|^>>>>>>>' code/merged/$F | head -40 || true
