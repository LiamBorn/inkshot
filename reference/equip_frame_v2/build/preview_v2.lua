-- Equip frame v2 Edit-mode preview: a script-free copy of Drafts.EquipScreen_V2 in StarterGui ("EquipV2Preview"),
-- bound to EquipViewV2 on a manual clock. _G.EquipV2Preview.Show(stage) sets a state ("Respawn", "Edited", "Join");
-- _G.EquipV2Preview.Close() removes everything (also by itself after 150 s).
local StarterGui = game:GetService("StarterGui")
if _G.EquipV2Preview ~= nil then
	pcall(_G.EquipV2Preview.Close)
end
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipModel = loader:Require(Equip.EquipModel)
local Dispatcher = loader:Require(Equip.EquipView)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)

local source = StarterGui.UI.Drafts:FindFirstChild("EquipScreen_V2") or StarterGui.UI.EquipScreen
local gui = ScreenCloner.CloneScreen(source, nil, 53)
gui.Name = "EquipV2Preview"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 60
gui.Parent = StarterGui
local view = Dispatcher.new(gui, { Ink = Color3.fromRGB(255, 138, 20) })
local t = 0
local function run(seconds)
	for _ = 1, math.ceil(seconds * 60) do
		t += 1 / 60
		view:Step(t, 1 / 60)
	end
end
local function fresh()
	return EquipModel.draft({
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
			{ Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {}, Random = { Primary = true } },
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
		},
		Selected = 1,
		Choices = { Primary = { "InkAK", "InkBurstRifle" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam", "InkTempest" } },
		All = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } },
		Prices = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 },
	})
end
local closed = false
local api = {}
function api.Show(stage: string)
	local state = fresh()
	view:Close(t)
	run(1)
	view:Open(state, { Mode = if stage == "Join" then "Join" else "Respawn", Header = "Map: Tidewater" }, t)
	run(3)
	if stage == "Edited" or stage == "Join" then
		local tiles = EquipModel.dChoices(state, state.Step)
		local k = 0
		for i, tile in tiles do
			if tile.Item == "InkBurstRifle" then
				k = i
			end
		end
		local step = state.Step
		view:Picked(state, step, k, EquipModel.dPick(state, step, "InkBurstRifle"), t)
		run(3)
	end
	return view:Inspect()
end
function api.Close()
	if closed then
		return
	end
	closed = true
	pcall(function()
		view:Destroy()
	end)
	gui:Destroy()
	_G.EquipV2Preview = nil
end
_G.EquipV2Preview = api
task.delay(150, api.Close)
return "preview up: " .. gui:GetFullName()
