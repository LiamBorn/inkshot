# Round 8 follow-up (the lead, 2026-11-14): the splat flipbook and the glow spark join the OwnTextures switch.
# From the live final (141511969, three images on the switch) to final 3 (all five). Anchors must match exactly once.
#   python3 -I apply_config3.py <final.lua> <final3.lua> <ids.json> <ids2.json>
import json
import sys

src_path, out_path, ids_path, ids2_path = sys.argv[1:5]
ids = json.load(open(ids_path))
ids.update(json.load(open(ids2_path)))
src = open(src_path, encoding="utf-8", newline="").read()

OLD = '''-- 4x4 glossy toon splash: the original file of purpl3_dev's rbxassetid://109217745540546 (unloadable by the game),
-- uploaded for the game (an earlier rebuild from its preview: rbxassetid://123316620726866, unused)
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
-- (round 8, 2026-11-14, audit shared #41) the swirl ring, the specks and the teardrops below were other creators'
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
-- "glowspark": the original file of rider286's rbxassetid://7922645282 (unloadable by the game), uploaded for the game
local GLOW_SPARK = "rbxassetid://118023948914656"
''' % ids

NEW = '''-- (round 8, 2026-11-14, audit shared #41 + the lead's follow-up) the five particle images below come from other
-- creators (the splat flipbook and the glow spark are the game's uploads of their original files). The game has its
-- OWN replacements, original art drawn for it with the same frame layout, size, fade and grey
-- (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
-- unset / false = the other creators' images (the look until the user picks), true = the game's own (from the next
-- client start).
local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true
local PACK_TEXTURES = {
	-- 4x4 glossy toon splash: the original file of purpl3_dev's rbxassetid://109217745540546 (unloadable by the game),
	-- uploaded for the game (an earlier rebuild from its preview: rbxassetid://123316620726866, unused)
	Splat = "rbxassetid://92734552606620",
	Swirl = "rbxassetid://125371106485273", -- 4x4 swirl ring "Meh32" (purpl3_dev)
	Specs = "rbxassetid://13332328212", -- 4x4 spinning disc "3d coin" (PrimeVoxel)
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
	-- "glowspark": the original file of rider286's rbxassetid://7922645282 (unloadable by the game), uploaded for the game
	Spark = "rbxassetid://118023948914656",
}
local OWN_IMAGES = {
	Splat = "rbxassetid://%(splat)s", -- 4x4 glossy toon ink splash (own_textures/art/ink_splat.png)
	Swirl = "rbxassetid://%(swirl)s", -- 4x4 swirling ink ring that breaks up (own_textures/art/ink_swirl.png)
	Specs = "rbxassetid://%(glint)s", -- 4x4 spinning ink disc (ink_glint.png; the specks show frame 1)
	Drop = "rbxassetid://%(drop)s", -- teardrop (ink_drop.png)
	Spark = "rbxassetid://%(spark)s", -- a white glow dot with a soft halo, off centre (ink_spark.png)
}
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SPLAT_FLIPBOOK = TEXTURES.Splat
local SWIRL_FLIPBOOK = TEXTURES.Swirl
local SPECS_FLIPBOOK = TEXTURES.Specs
local SHARD_DROP = TEXTURES.Drop
local GLOW_SPARK = TEXTURES.Spark
''' % ids

OLD2 = '''	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (the "OwnTextures"
	-- attribute, see the top of this file): Pack = the other creators' images, Own = the game's own replacements.
'''
NEW2 = '''	-- (round 8, audit shared #41 + follow-up) the images that draw the splat, the swirl ring, the specks, the teardrops
	-- and the glow spark (the "OwnTextures" attribute, see the top of this file): Pack = the other creators' images,
	-- Own = the game's own replacements. The Fallbacks above are keyed by the picked splat and spark.
'''


def once(text, old, new):
    n = text.count(old)
    if n != 1:
        raise SystemExit("anchor matched %d times: %r" % (n, old[:80]))
    return text.replace(old, new)


out = once(src, OLD, NEW)
out = once(out, OLD2, NEW2)
open(out_path, "w", encoding="utf-8", newline="").write(out)


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


for label, text in (("final", src), ("final3", out)):
    data = text.encode("utf-8")
    print(label, checksum(data), len(data))
