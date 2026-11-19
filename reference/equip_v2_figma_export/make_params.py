"""Writes params.json for the figma-roblox-ui-import planner: Figma "EquipScreen v2 · Import" (840:146) in the
section "Equip v2 · all recommendations" (834:146) on Gameplay HUD. It is a copy of the Join screen (836:149) whose
tiles / cards also hold every state part (hidden layers import as Visible = false)."""
import json

ROOT = "840:146"
SLOTS = ["840:151", "840:158", "840:165", "840:172"]
TILES = ["840:342", "840:272", "840:288", "840:307", "840:323"]
CARDS = ["840:202", "840:219", "840:236", "840:253"]
FACES = ["840:180", "840:425"]          # SaveBtn/Face, SpawnBtn/Face (button component)
p = {"root": ROOT, "tint": True}
p["skip"] = ["840:147"]                  # MockBackground (the Figma baseplate mock)
p["buttons"] = SLOTS + TILES + CARDS     # slots jump to a category, tiles pick, cards load
p["keep"] = FACES + ["840:358"]           # button faces split into Glow / OuterLine / Main / InnerLine / Shine; Looks = one picture per tier
p["scoped"] = [{"roots": FACES, "map": {"Blur": "Glow", "Face/Mask group": "Shine"}}]
p["rename"] = {"840:358": "Looks"}
json.dump(p, open("params.json", "w"), indent=1)
print(json.dumps(p))
