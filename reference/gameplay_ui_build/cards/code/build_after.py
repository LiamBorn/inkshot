"""Build after/Cards.lua from before/Cards.lua + the FinalV5 hunks (piece B "cards", 2026-11-18), and print the multi_edit
JSON of each push with the checksum the live script must have after it.

  python3 code/build_after.py            -> writes after/Cards.lua, code/push_*.json, prints bytes / checksums
Pushes (each one compiles on its own; the new code is reachable only after push 3's dispatch):
  1  the block's first part (constants, pure helpers, types, ghostOf, panelGunBox, panelCard) before `return Cards`
  2  the block's second part (PanelRow: _panelNew, _gun, _track, _draw*, Step, events) before `return Cards`
  3  the header paragraph, Cards.lookOf("Showcase") and the dispatch in Cards.new
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def checksum(data: bytes) -> int:
    h = 0
    for c in data:
        h = (h * 31 + c) % 4294967296
    return h


def replace_once(src: str, old: str, new: str, label: str) -> str:
    n = src.count(old)
    assert n == 1, f"{label}: anchor found {n} times"
    return src.replace(old, new, 1)


before = open(os.path.join(ROOT, "before", "Cards.lua"), encoding="utf-8").read()
assert len(before.encode()) == 58857 and checksum(before.encode()) == 1570574898, "before/Cards.lua is not the pull"
block = open(os.path.join(HERE, "panel_block.lua"), encoding="utf-8").read()
assert not any(re.match(r"^\t* +\S", l) and not l.lstrip("\t").startswith(" ") for l in block.split("\n")), "space indentation"
if not block.endswith("\n\n"):
    block = block.rstrip("\n") + "\n\n"
split = block.index("local PanelRow = {}\n")
chunk1, chunk2 = block[:split], block[split:]
assert chunk1.endswith("\n\n") and chunk2.endswith("\n\n")

ANCHOR = "\nreturn Cards\n"
H1_OLD = "\t  X3  a finished reload flashes the overlay again\n"
H1_NEW = H1_OLD + (
    "\n"
    "\t(2026-11-18, FinalV5: reference/gameplay_ui_build/cards/CHANGES.md) GunSlots CardLook = \"Showcase\" is the\n"
    "\tGameplayShowcase weapon panel (Figma NewInkShot 2214:2339 · Weapon Panel 2352:101): its own binder (PanelRow, the\n"
    "\tsame API; the \"Showcase\" section at the end of this module). The looks above are untouched by it.\n"
)
H2_OLD = (
    "-- the look a GunSlots asks for: \"Frames\", else \"Classic\"\n"
    "function Cards.lookOf(root: Instance?): string\n"
    "\treturn if root ~= nil and root:GetAttribute(\"CardLook\") == \"Frames\" then \"Frames\" else \"Classic\"\n"
    "end\n"
)
H2_NEW = (
    "-- the look a GunSlots asks for: \"Frames\", (2026-11-18) \"Showcase\", else \"Classic\"\n"
    "function Cards.lookOf(root: Instance?): string\n"
    "\tlocal look = if root ~= nil then root:GetAttribute(\"CardLook\") else nil\n"
    "\treturn if look == \"Frames\" or look == \"Showcase\" then look else \"Classic\"\n"
    "end\n"
)
H3_OLD = (
    "\tif root == nil or root:GetAttribute(\"SlotStyle\") ~= \"Cards\" then\n"
    "\t\treturn nil\n"
    "\tend\n"
    "\tlocal cards: { Card } = {}\n"
)
H3_NEW = (
    "\tif root == nil or root:GetAttribute(\"SlotStyle\") ~= \"Cards\" then\n"
    "\t\treturn nil\n"
    "\tend\n"
    "\t-- (2026-11-18, FinalV5) CardLook = \"Showcase\": the GameplayShowcase weapon panel's own binder (the same API)\n"
    "\tif Cards.lookOf(root) == \"Showcase\" then\n"
    "\t\treturn Cards._panelNew(ctx)\n"
    "\tend\n"
    "\tlocal cards: { Card } = {}\n"
)

pushes = [
    ("push_1_block_a", [(ANCHOR, "\n" + chunk1 + "return Cards\n")]),
    ("push_2_block_b", [(ANCHOR, "\n" + chunk2 + "return Cards\n")]),
    ("push_3_dispatch", [(H1_OLD, H1_NEW), (H2_OLD, H2_NEW), (H3_OLD, H3_NEW)]),
]
src = before
print("before", len(src.encode()), checksum(src.encode()))
for name, edits in pushes:
    for old, new in edits:
        src = replace_once(src, old, new, name)
    data = src.encode()
    payload = [{"old_string": o, "new_string": n} for o, n in edits]
    with open(os.path.join(HERE, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False)
    print(name, "->", len(data), checksum(data), "json", os.path.getsize(os.path.join(HERE, name + ".json")))
os.makedirs(os.path.join(ROOT, "after"), exist_ok=True)
open(os.path.join(ROOT, "after", "Cards.lua"), "wb").write(src.encode())
print("after/Cards.lua", len(src.encode()), checksum(src.encode()))
