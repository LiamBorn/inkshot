"""
Apply the Group 356 live-HUD edits to a source file.

    python3 apply_edits.py gameplay  GameplayScreen.before.lua GameplayScreen.lua
    python3 apply_edits.py inkwarning InkWarning.before.lua InkWarning.lua
    python3 apply_edits.py combattext CombatTextScreen.before.lua CombatTextScreen.lua

Refuses (exit 1) if any edit's old text is missing or not unique, so a changed source is never half-patched.
"""

import sys

from edits import COMBATTEXT, GAMEPLAY, INKWARNING


def apply(text: str, edits) -> str:
    for index, (old, new) in enumerate(edits, 1):
        count = text.count(old)
        if count != 1:
            raise SystemExit(f"edit {index}: expected the old text once, found it {count} times:\n{old[:200]}")
        text = text.replace(old, new)
    return text


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    which, source, target = sys.argv[1:4]
    edits = {"gameplay": GAMEPLAY, "inkwarning": INKWARNING, "combattext": COMBATTEXT}[which]
    text = open(source, encoding="utf-8").read()
    patched = apply(text, edits)
    open(target, "w", encoding="utf-8").write(patched)
    data = patched.encode("utf-8")
    print(f"{target}: {len(edits)} edits, {len(data)} bytes, sum32 {checksum(data)}")
