import json
src = open("before/HudPolished.lua").read()
E = []
def ed(old, new, all=False):
    global src
    n = src.count(old)
    assert (n >= 1 if all else n == 1), (n, old[:70])
    E.append({"old_string": old, "new_string": new, **({"replace_all": True} if all else {})})
    src = src.replace(old, new)
ed("local function number(gui: Instance?, name: string, fallback: number): number\n\tlocal value = attr(gui, name)\n\treturn if type(value) == \"number\" then value else fallback\nend\n",
 "local function number(gui: Instance?, name: string, fallback: number): number\n\tlocal value = attr(gui, name)\n\treturn if type(value) == \"number\" then value else fallback\nend\n\n"
 "-- (2026-11-06, build/play/CHANGES.md) gui SpawnTitle / SpawningStem: the button's words (SPAWN / SPAWNING by default;\n"
 "-- the PLAY button: PLAY / JOINING); a SpawnBtn Vector2 attribute Pivot: the point it lands and grows from\n"
 "function HudPolished.spawnWords(gui: Instance?): (string, string)\n"
 "\tlocal title, stem = attr(gui, \"SpawnTitle\"), attr(gui, \"SpawningStem\")\n"
 "\treturn if type(title) == \"string\" and title ~= \"\" then title else HudPolished.SpawnTitle,\n"
 "\t\tif type(stem) == \"string\" and stem ~= \"\" then stem else HudPolished.SpawningStem\n"
 "end\n"
 "function HudPolished.spawnPivot(button: Instance?): Vector2\n"
 "\tlocal pivot = if button ~= nil then button:GetAttribute(\"Pivot\") else nil\n"
 "\treturn if typeof(pivot) == \"Vector2\" then pivot else SPAWN_PIVOT\n"
 "end\n")
ed("\t\tTitleText = HudPolished.SpawnTitle,\n",
 "\t\tTitleText = (HudPolished.spawnWords(gui)),\n"
 "\t\tWord = (HudPolished.spawnWords(gui)), -- (2026-11-06) gui SpawnTitle (\"PLAY\" on the PLAY button)\n"
 "\t\tStem = select(2, HudPolished.spawnWords(gui)), -- gui SpawningStem (\"JOINING\")\n")
ed("\tlocal spawnSec = section(\"Spawn\", find(\"SpawnBtn\"), \"Bottom\", \"Bottom\", SPAWN_PIVOT, false) -- a UiFx button: Size\n",
 "\tS.SpawnPivot = HudPolished.spawnPivot(find(\"SpawnBtn\")) -- (2026-11-06) the PLAY button grows from its bottom centre\n"
 "\tlocal spawnSec = section(\"Spawn\", find(\"SpawnBtn\"), \"Bottom\", \"Bottom\", S.SpawnPivot, false) -- a UiFx button: Size\n"
 "\t-- (2026-11-06, build/play) the PLAY button: Body { Border (a white picture, tinted), Fill (a dark frame) }\n"
 "\tS.PlayBody = track(find(\"SpawnBtn.Body\"), false)\n"
 "\tS.PlayBorder = find(\"SpawnBtn.Body.Border\")\n"
 "\tS.PlayFill = find(\"SpawnBtn.Body.Fill\")\n"
 "\tS.PlayBorderBase = if S.PlayBorder ~= nil and S.PlayBorder:IsA(\"ImageLabel\") then S.PlayBorder.ImageColor3 else Color3.new(1, 1, 1)\n"
 "\tS.PlayFillBase = if S.PlayFill ~= nil and S.PlayFill:IsA(\"GuiObject\") then S.PlayFill.BackgroundColor3 else Color3.new(0, 0, 0)\n")
ed("\t\t\tspawnShine = bandOverlay(spawnBody, \"SweepShine\", mask, nil)\n\t\t\ttable.insert(runtime, spawnShine :: GuiObject)\n\t\tend\n\tend\n",
 "\t\t\tspawnShine = bandOverlay(spawnBody, \"SweepShine\", mask, nil)\n\t\t\ttable.insert(runtime, spawnShine :: GuiObject)\n\t\tend\n\tend\n"
 "\tif spawnShine == nil and S.PlayFill ~= nil and S.PlayFill:IsA(\"GuiObject\") then\n"
 "\t\t-- (2026-11-06) the PLAY button: a soft band across its dark fill\n"
 "\t\tlocal band = bandOverlay(S.PlayFill, \"SweepShine\", nil, 0)\n"
 "\t\tband.BackgroundTransparency = 1 - Motion.Play.Shine\n"
 "\t\tspawnShine = band\n"
 "\t\ttable.insert(runtime, band)\n"
 "\tend\n")
ed("\t\tS.KeyPressAt = t\n\t\tlocal point = Vector2.new(956.55, 869.7)\n", "\t\tS.KeyPressAt = t\n\t\tlocal point = if S.PlayBody ~= nil then S.PlayBody.Centre else Vector2.new(956.55, 869.7) -- (2026-11-06) PLAY: its centre\n")
ed("\t\t\t\tlocal hit = t + O.Spawn + O.RingAfter\n\t\t\t\tlocal point = Vector2.new(956.55, 869.7)\n", "\t\t\t\tlocal hit = t + O.Spawn + O.RingAfter\n\t\t\t\tlocal point = if S.PlayBody ~= nil then S.PlayBody.Centre else Vector2.new(956.55, 869.7) -- (2026-11-06) PLAY: its centre\n")
ed("\t\t\t\tspawnPress()\n\t\t\t\tsetTitle(HudPolished.SpawningTitle)\n", "\t\t\t\tspawnPress()\n\t\t\t\tsetTitle(S.Stem .. \"...\")\n")
ed("\t\t\tS.Queued = false\n\t\t\tsetTitle(HudPolished.SpawningTitle)\n", "\t\t\tS.Queued = false\n\t\t\tsetTitle(S.Stem .. \"...\")\n")
ed("\t\t\t\tend)\n\t\t\tend\n\t\t\tsetTitle(HudPolished.SpawningTitle)\n", "\t\t\t\tend)\n\t\t\tend\n\t\t\tsetTitle(S.Stem .. \"...\")\n")
ed("\t\t\tsetTitle(HudPolished.SpawnTitle)\n", "\t\t\tsetTitle(S.Word)\n")
ed("\t\t\tlocal pivot = HudPolished.home(info, \"Bottom\", SPAWN_PIVOT, fBar)\n\t\t\tspawnSec.Home = if info.Measured then pivot + (spawnSec.Part.Centre - SPAWN_PIVOT) * info.Unit * spawnSec.F else nil\n",
 "\t\t\tlocal pivot = HudPolished.home(info, \"Bottom\", S.SpawnPivot, fBar)\n\t\t\tspawnSec.Home = if info.Measured then pivot + (spawnSec.Part.Centre - S.SpawnPivot) * info.Unit * spawnSec.F else nil\n")
ed("\t\t\t\tlocal hookPx = pivot + (hook - SPAWN_PIVOT) * info.Unit * spawnSec.F\n",
 "\t\t\t\tlocal hookPx = pivot + (hook - S.SpawnPivot) * info.Unit * spawnSec.F\n")
ed("\t\t\t\tlocal d = blobPart.Centre - SPAWN_PIVOT\n\t\t\t\tsetMove(blobPart, d.X * (jx - 1), d.Y * (jy - 1))\n\t\t\tend\n",
 "\t\t\t\tlocal d = blobPart.Centre - S.SpawnPivot\n\t\t\t\tsetMove(blobPart, d.X * (jx - 1), d.Y * (jy - 1))\n\t\t\tend\n"
 "\t\t\t-- (2026-11-06, build/play) the PLAY button: the press pop and a small breath (about its centre); hover lifts the\n"
 "\t\t\t-- fill and turns the border lime, a queued search pulses the border\n"
 "\t\t\tif S.PlayBody ~= nil then\n"
 "\t\t\t\tlocal Pl = Motion.Play\n"
 "\t\t\t\tlocal wave = 0\n"
 "\t\t\t\tif calm and S.Queued and et == nil then\n"
 "\t\t\t\t\twave = 0.5 - 0.5 * math.cos(2 * math.pi * t / Pl.QueuedPeriod)\n"
 "\t\t\t\telseif calm and ready and settled then\n"
 "\t\t\t\t\twave = 0.5 - 0.5 * math.cos(2 * math.pi * t / Pl.BreathPeriod)\n"
 "\t\t\t\tend\n"
 "\t\t\t\tlocal k = (if calm then Motion.press(t - S.SpawnPressAt) else 1) * (1 + (if S.Queued then Pl.QueuedBreath else Pl.Breath) * wave)\n"
 "\t\t\t\tS.PlayScale = k\n"
 "\t\t\t\tsetSize(S.PlayBody, k, k)\n"
 "\t\t\t\tlocal lime = math.max(h, if calm and S.Queued and et == nil then wave else 0)\n"
 "\t\t\t\tS.PlayLime = lime\n"
 "\t\t\t\tlocal border = S.PlayBorder\n"
 "\t\t\t\tif border ~= nil and border:IsA(\"ImageLabel\") then\n"
 "\t\t\t\t\tlocal c = mixColor(S.PlayBorderBase, Pl.Border, lime)\n"
 "\t\t\t\t\tif border.ImageColor3 ~= c then\n"
 "\t\t\t\t\t\tborder.ImageColor3 = c\n"
 "\t\t\t\t\tend\n"
 "\t\t\t\tend\n"
 "\t\t\t\tlocal fill = S.PlayFill\n"
 "\t\t\t\tif fill ~= nil and fill:IsA(\"GuiObject\") then\n"
 "\t\t\t\t\tlocal c = mixColor(S.PlayFillBase, Pl.Fill, h)\n"
 "\t\t\t\t\tif fill.BackgroundColor3 ~= c then\n"
 "\t\t\t\t\t\tfill.BackgroundColor3 = c\n"
 "\t\t\t\t\tend\n"
 "\t\t\t\tend\n"
 "\t\t\tend\n")
ed("\t\t\t\ttext = HudPolished.SpawningStem .. string.rep(", "\t\t\t\ttext = S.Stem .. string.rep(")
ed("\t\t\tlocal fit = if string.sub(text, 1, 8) == HudPolished.SpawningStem then Sp.SpawningFit else 1\n",
 "\t\t\tlocal fit = if string.sub(text, 1, #S.Stem) == S.Stem then Sp.SpawningFit else 1\n")
ed("\t\t\tsetScale(titlePart, if hidden then HIDDEN else stamp * fit)\n",
 "\t\t\tsetScale(titlePart, if hidden then HIDDEN else stamp * fit * (S.PlayScale or 1)) -- (2026-11-06) PLAY: pops with the body\n")
ed("\t\t\tSpawnTitle = Common.labelText(titleInst),\n",
 "\t\t\tSpawnTitle = Common.labelText(titleInst),\n"
 "\t\t\tSpawnPivot = S.SpawnPivot,\n"
 "\t\t\tPlay = if S.PlayBody ~= nil then { Scale = S.PlayScale, Lime = S.PlayLime, Border = if S.PlayBorder ~= nil then S.PlayBorder.ImageColor3 else nil, Fill = if S.PlayFill ~= nil then S.PlayFill.BackgroundColor3 else nil, Shine = spawnShine ~= nil and spawnShine.Visible } else nil, -- (2026-11-06)\n")
open("code/HudPolished.lua", "w").write(src)
json.dump(E, open("tools/hud_edits.json", "w"))
m = open("before/HudPolished.Motion.lua").read()
old = "\nreturn Motion\n"
assert m.count(old) == 1 and m.endswith(old)
add = ("\n-- (2026-11-06, build/play/CHANGES.md) the PLAY button (gui SpawnDesign \"Play\"): a soft breath, hover / queued tints, a\n"
 "-- light shine (the land, exit, hover lift / scale, press pop and focus pulse are SPAWN's own)\n"
 "Motion.Play = table.freeze({\n"
 "\tBreath = 0.012, -- up to +1.2 % (even, about its centre) ...\n"
 "\tBreathPeriod = 2.2, -- ... every 2.2 s\n"
 "\tQueuedBreath = 0.03,\n"
 "\tQueuedPeriod = 0.7,\n"
 "\tBorder = Color3.fromRGB(178, 240, 44), -- hover / a queued search: the white border turns lime (SPAWN's ink)\n"
 "\tFill = Color3.fromRGB(34, 37, 46), -- hover: the dark fill lifts a little\n"
 "\tShine = 0.28, -- the shine band's peak strength over the dark fill\n"
 "})\n")
m2 = m[:-len(old)] + add + old
open("code/HudPolished.Motion.lua", "w").write(m2)
json.dump([{"old_string": old, "new_string": add + old}], open("tools/motion_edits.json", "w"))
print("edits", len(E))
