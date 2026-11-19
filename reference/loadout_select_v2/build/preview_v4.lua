-- LoadoutSelect v2 Edit-mode preview: EquipViewV4 (fresh code) on a non-Archivable clone of Drafts.EquipScreen_V4 in
-- StarterGui (drawn in the viewport), the Scaler's maths applied by hand (Edit mode runs no scripts). Parks helpers in
-- _G.LS2 for later calls (open / pick / hover / slot / phone / step / close), then screen_capture.
-- ALWAYS end with _G.LS2.close() (the clone sits in StarterGui).
local DevTools = game:GetService("ServerStorage").DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local EC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = F:Require(EC.EquipModel)
local V4 = F:Require(EC.EquipViewV4)

local OWNED = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}
local ALL = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}
local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }
local function loadouts()
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} }
	end
	return list
end

local LS2 = _G.LS2
if LS2 ~= nil and LS2.close ~= nil then
	pcall(LS2.close)
end
LS2 = {}
_G.LS2 = LS2

local function rescale(gui: ScreenGui)
	local s = gui.AbsoluteSize
	local f = math.min(s.X / 1920, s.Y / 1080)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
			d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
		elseif d:IsA("UIShadow") then
			local b = d:GetAttribute("BaseBlur")
			if b then
				d.BlurRadius = UDim.new(0, math.round(b * f))
			end
		end
	end
end

function LS2.close()
	if LS2.View ~= nil then
		pcall(function()
			LS2.View:Destroy()
		end)
	end
	local g = game.StarterGui:FindFirstChild("LS2Preview")
	if g ~= nil then
		g:Destroy()
	end
	_G.LS2 = nil
	return "preview removed"
end

function LS2.step(seconds: number)
	local n = math.max(1, math.floor(seconds * 60 + 0.5))
	for _ = 1, n do
		LS2.T += 1 / 60
		LS2.View:Step(LS2.T, 1 / 60)
	end
	rescale(LS2.Gui)
	return LS2.View:Inspect()
end

function LS2.open(mode: string, blank: boolean)
	if LS2.View ~= nil then
		LS2.View:Destroy()
	end
	local old = game.StarterGui:FindFirstChild("LS2Preview")
	if old ~= nil then
		old:Destroy()
	end
	local gui = game.StarterGui.UI.Drafts.EquipScreen_V4:Clone()
	gui.Name = "LS2Preview"
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler ~= nil then
		scaler:Destroy()
	end
	gui.Parent = game.StarterGui
	task.wait()
	LS2.Gui = gui
	LS2.Calls = {}
	LS2.View = V4.new(gui, {
		OnPick = function(k)
			table.insert(LS2.Calls, "Pick " .. k)
			LS2.pick(k)
		end,
		OnSlot = function(s)
			table.insert(LS2.Calls, "Slot " .. s)
			LS2.slot(s)
		end,
	})
	LS2.State = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true, Blank = blank } :: any)
	LS2.T = 100
	LS2.View:Open(LS2.State, { Mode = mode, Header = "Map: Tidewater Plaza" }, LS2.T)
	-- pictures load in the background (a hung PreloadAsync must not block the call)
	local images = {}
	for _, d in gui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(images)
		end)
	end)
	return LS2.step(1)
end

function LS2.pick(k: number)
	local state = LS2.State
	local step = state.Step
	local tile = EquipModel.dChoices(state, step)[k]
	if tile == nil or tile.Locked then
		return "no pick"
	end
	local picked = EquipModel.dPick(state, step, tile.Item)
	LS2.View:Picked(state, step, k, picked, LS2.T)
	return LS2.step(0.4)
end

function LS2.slot(step: number)
	local from = if LS2.State.Phase == "Pick" then LS2.State.Step else nil
	EquipModel.go(LS2.State, step)
	LS2.View:Went(LS2.State, from, LS2.T)
	return LS2.step(0.4)
end

function LS2.hover(k: number)
	LS2.View:HoverTile(k)
	return LS2.step(0.3)
end

function LS2.phone(on: boolean)
	LS2.View.ForcePhone = on
	return LS2.step(0.1)
end

local mode = ...
return LS2.open("Join", true)
