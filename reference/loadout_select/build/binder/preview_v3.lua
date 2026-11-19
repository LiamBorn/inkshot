-- preview_v3.lua (ls-binder, 2026-10-17): an Edit-mode still of EquipViewV3 for screen_capture. The loader prepends
-- `local SCENE = "<name>"`. Builds StarterGui.LSBinderPreview (non-Archivable clone of Drafts.EquipScreen_V3, drawn in
-- the viewport), drives the view with a manual clock to the scene's moment and leaves it frozen there.
-- ALWAYS remove it afterwards (SCENE = "close").
local SCENE = SCENE or "open"
local StarterGui = game:GetService("StarterGui")
local NAME = "LSBinderPreview"
local old = StarterGui:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end
if SCENE == "close" then
	return "preview removed: " .. tostring(StarterGui:FindFirstChild(NAME) == nil)
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Equip = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = F:Require(Equip.EquipModel)
local EquipView = F:Require(Equip.EquipView)
local gui = StarterGui.UI.Drafts.EquipScreen_V3:Clone()
gui.Name = NAME
gui.Archivable = false
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler ~= nil then
	scaler:Destroy()
end
gui.Parent = StarterGui
task.wait(0.1)
local view = EquipView.new(gui, { Ink = Color3.fromRGB(255, 138, 20) })
local owned = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } }
local state = EquipModel.draft({
	Loadouts = { { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} } },
	Selected = 1,
	Choices = owned,
	All = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } },
	Prices = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 },
})
local t = 50
local function run(seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		t += 1 / 60
		view:Step(t, 1 / 60)
	end
end
local function pick(itemId: string)
	local step = state.Step
	local k
	for i, tile in EquipModel.dChoices(state, step) do
		if tile.Item == itemId then
			k = i
		end
	end
	local result = EquipModel.dPick(state, step, itemId)
	return view:Picked(state, step, k, result, t)
end
local mode = if SCENE == "respawn" then "Respawn" else "Join"
if SCENE == "phone" then
	view.ForcePhone = true
	view:_layout(true)
end
view:Open(state, { Mode = mode, Header = "Map: Test Arena" }, t)
run(1.6)
if SCENE == "hover" then
	view:HoverTile(2)
	run(0.3)
elseif SCENE == "landing" then
	pick("InkBurstRifle")
	run(0.46)
elseif SCENE == "glide" then
	pick("InkBurstRifle")
	run(0.66)
elseif SCENE == "turn" or SCENE == "abilities" or SCENE == "ready" then
	pick("InkBurstRifle")
	run(1.4)
	pick("InkRPG")
	run(if SCENE == "turn" then 0.96 else 2)
	if SCENE == "ready" then
		pick("InkTempest")
		run(1.15)
	end
elseif SCENE == "locked" then
	for _, tile in view.Tiles do
		if tile.Info.Item == "InkSniper" then
			view:_tile(tile)
		end
	end
	run(0.25)
end
local info = view:Inspect()
return string.format("%s at %s: Category %s, tiles %d, stroke %s, ready %s, phone %s, toast %s", SCENE, tostring(gui.AbsoluteSize),
	info.Category, #info.Tiles, tostring(info.Stroke), tostring(info.Ready), tostring(info.Phone), tostring(info.Toast))
