"""Adds LoadoutStage's opt-in Calm option (Lobby Minimal W9, lm-weapons 2026-10-30) to a pulled LoadoutStage.lua.
   python3 patch_stage.py <in> <out>      (refuses if an anchor is missing or the patch is already in)"""
import sys
src = open(sys.argv[1]).read()
assert "Calm" not in src, "already patched"
reps = [
 ("\tIcons: { [string]: string }?,\n",
  "\tIcons: { [string]: string }?,\n"
  "\tCalm: boolean?, -- (2026-10-30, Lobby Minimal W9) no idle bob / sway, no slide / tilt / pop on a swap (a 0.15 s\n"
  "\t-- cross-fade), no padlock and no unlock burst (the minimal screen draws its own static lock badge)\n"),
 ("      a placeholder padlock), Layout: { WeaponPreview layout overrides }?, Icons: { [itemId]: assetId }? }\n",
  "      a placeholder padlock), Layout: { WeaponPreview layout overrides }?, Icons: { [itemId]: assetId }?,\n"
  "      Calm: boolean? (2026-10-30, Lobby Minimal: still unless dragged, a 0.15 s cross-fade on a swap, no padlock,\n"
  "      no burst; pass Layout.Sway = 0 too for WeaponPreview's own idle sway) }\n"),
 ("\t\tv.ShardList = shardList\n",
  "\t\tv.ShardList = shardList\n"
  "\t\tif calm then\n"
  "\t\t\t-- (Lobby Minimal W9) nothing moves unless the player did something: a short cross-fade on a swap only\n"
  "\t\t\tlocal fade = if swapAt > NEVER then seg(t, swapAt, CALM_FADE) else 1\n"
  "\t\t\tv.Bob, v.Sway, v.Slide, v.Tilt, v.Pop, v.Roll = 0, 0, 0, 0, 1, 0\n"
  "\t\t\tv.Swapping = swapAt > NEVER and fade < 1\n"
  "\t\t\tv.Alpha, v.GhostOut = fade, fade\n"
  "\t\t\tv.Flash, v.Bursting = 0, false\n"
  "\t\t\tv.Padlock = { Visible = false, Drop = 1, Alpha = 0, Scale = 1, Rotation = 0 }\n"
  "\t\t\tfor _, shard in shardList do\n"
  "\t\t\t\tshard.Visible = false\n"
  "\t\t\tend\n"
  "\t\t\tcount = 0\n"
  "\t\tend\n"),
 ("local NEVER = -math.huge\n", "local NEVER = -math.huge\nlocal CALM_FADE = 0.15 -- (Lobby Minimal) the Calm swap's cross-fade (K3)\n"),
]
for a, b in reps:
    assert src.count(a) == 1, ("anchor", a[:60], src.count(a))
    src = src.replace(a, b)
# the calm flag inside new()
a = "\tlocal options: Options = opts or {}\n"
assert src.count(a) == 1
src = src.replace(a, a + "\tlocal calm = options.Calm == true\n")
# (the dump order is ShardList, then `v.Shards = count`, so the calm block's count = 0 lands before it)
assert src.index("\t\tv.Shards = count\n") > src.index("\t\t\tcount = 0\n")
open(sys.argv[2], "w").write(src)
print("patched", len(src))
