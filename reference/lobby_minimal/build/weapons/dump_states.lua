-- dump_states.lua (lm-weapons): drives the preview binder (preview_open.lua) into each key state and dumps it with
-- dump_layout.lua at 1920 x 1080 (and phone 844 x 390 where noted).
local Http = game:GetService("HttpService")
local p = _G.WeaponsMinPreview
local b = p.B
local dump = Http:GetAsync("http://127.0.0.1:8903/dump_layout.lua?t=" .. os.clock(), true)
local function run(tag, sizes)
	_G.WeaponsMinTag = tag
	_G.WeaponsMinSizes = sizes or { { 1920, 1080 } }
	return loadstring(dump)()
end
local function step(s) for _ = 1, math.floor(s * 30) do b:Step(1 / 30) end end
local out = {}
b:PlayIntro(); step(1)
table.insert(out, run("ak", { { 1920, 1080 }, { 844, 390 } }))
b:_pick("InkBurstRifle"); step(1)
table.insert(out, run("burst"))
b:_pick("InkSniper"); step(1)
table.insert(out, run("sniper", { { 1920, 1080 }, { 844, 390 } }))
b:_pick("InkAK"); step(0.5); b:_press("View2"); step(0.5); b:_pick("InkAK_RicePaper"); step(0.6)
table.insert(out, run("skins", { { 1920, 1080 }, { 844, 390 } }))
b:_pick("InkAK_KoiPond"); step(0.6)
table.insert(out, run("lockedskin"))
b:_press("View3"); step(0.6)
table.insert(out, run("passives"))
b:_press("View1"); step(0.3)
b:SetCategory("Abilities"); step(0.8)
table.insert(out, run("abilities"))
b:_pick("Soon1"); step(0.6)
table.insert(out, run("soon"))
b:SetCategory("Utility"); step(0.6); b:_pick("InkRPG"); step(0.6)
table.insert(out, run("rpg"))
b:SetCategory("Primary"); step(0.6)
b:_search("rpg"); task.wait(); step(0.4)
table.insert(out, run("search"))
b:_search("zzz"); task.wait(); step(0.4)
table.insert(out, run("empty"))
b:_search(""); task.wait(); step(0.4)
-- gamepad focus: pad hints + the focus ring on a skin card (the shown row drops to its hover fill)
local Kit = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit)
local Min = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin)
b:_pick("InkAK"); step(0.4); b:_press("View2"); step(0.5)
Kit.setHints(Min.shellOf(b._p), {
	{ Keys = { "LB", "RB" }, Pad = { "LB", "RB" }, Label = "Slot" }, { Keys = { "A" }, Pad = { "A" }, Label = "Wear" },
	{ Keys = { "Y" }, Pad = { "Y" }, Label = "View" }, { Keys = { "X" }, Pad = { "X" }, Label = "Preview" }, { Keys = { "B" }, Pad = { "B" }, Label = "Back" } }, "Gamepad")
local card = b._p.SkinGrid:FindFirstChild("Skin_InkAK_RicePaper", true)
b:_focus(card and card:FindFirstChild("Hit"))
step(0.5)
table.insert(out, run("gamepad"))
return table.concat(out, "\n")
