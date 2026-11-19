# Re-apply the round 8 "own textures" switch to a fresh ShotVfxConfig source (audit shared #41).
# Every anchor must match exactly once; the asset ids of the game's own images come from ids.json.
#   python3 -I apply_config.py <before.lua> <after.lua> <ids.json>
import json
import sys

src_path, out_path, ids_path = sys.argv[1], sys.argv[2], sys.argv[3]
ids = json.load(open(ids_path))
src = open(src_path, encoding="utf-8", newline="").read()

ANCHOR_CONSTANTS = '''local SWIRL_FLIPBOOK = "rbxassetid://125371106485273" -- 4x4 swirl ring "Meh32" (purpl3_dev)
local SPECS_FLIPBOOK = "rbxassetid://13332328212" -- 4x4 spinning disc "3d coin" (PrimeVoxel)
local SHARD_DROP = "rbxassetid://8271975883" -- teardrop "ShardDrop" (Yuruzuu)
'''

NEW_CONSTANTS = '''-- (round 8, 2026-11-14, audit shared #41) the swirl ring, the specks and the teardrops below were other creators'
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
-- unset / false = the other creators' images (the look until the user picks), true = the game's own (from the next
-- client start).
local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true
local PACK_TEXTURES = {
	Swirl = "rbxassetid://125371106485273", -- 4x4 swirl ring "Meh32" (purpl3_dev)
	Specs = "rbxassetid://13332328212", -- 4x4 spinning disc "3d coin" (PrimeVoxel)
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
}
local OWN_IMAGES = {
	Swirl = "rbxassetid://%(swirl)s", -- 4x4 swirling ink ring that breaks up (own_textures/art/ink_swirl.png)
	Specs = "rbxassetid://%(glint)s", -- 4x4 spinning ink disc (ink_glint.png; the specks show frame 1)
	Drop = "rbxassetid://%(drop)s", -- teardrop (ink_drop.png)
}
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SWIRL_FLIPBOOK = TEXTURES.Swirl
local SPECS_FLIPBOOK = TEXTURES.Specs
local SHARD_DROP = TEXTURES.Drop
''' % ids

ANCHOR_FALLBACKS_END = '''			Texture = "rbxassetid://133418377138852",
'''

NEW_BLOCK = '''
	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (the "OwnTextures"
	-- attribute, see the top of this file): Pack = the other creators' images, Own = the game's own replacements.
	OwnTextures = { Enabled = OWN_TEXTURES, Pack = PACK_TEXTURES, Own = OWN_IMAGES },
'''

ANCHOR_AFTER_FALLBACKS = '''	} :: { [string]: FallbackSpec },
'''


def replace_once(text, old, new):
    count = text.count(old)
    if count != 1:
        raise SystemExit("anchor matched %d times: %r" % (count, old[:80]))
    return text.replace(old, new)


out = replace_once(src, ANCHOR_CONSTANTS, NEW_CONSTANTS)
# the Fallbacks block ends with the glowspark entry: put OwnTextures right after the block
if out.count(ANCHOR_FALLBACKS_END) != 1 or out.count(ANCHOR_AFTER_FALLBACKS) != 1:
    raise SystemExit("fallback anchors")
i = out.index(ANCHOR_AFTER_FALLBACKS) + len(ANCHOR_AFTER_FALLBACKS)
if out.index(ANCHOR_FALLBACKS_END) > i:
    raise SystemExit("fallback order")
out = out[:i] + NEW_BLOCK + out[i:]
open(out_path, "w", encoding="utf-8", newline="").write(out)


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


for label, text in (("before", src), ("after", out)):
    data = text.encode("utf-8")
    print(label, checksum(data), len(data))
