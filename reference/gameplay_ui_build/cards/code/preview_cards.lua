--[[
	preview_cards.lua (2026-11-18, FinalV5 piece B "cards") — an Edit-mode look at the Showcase weapon panel's states for one
	screen_capture: a non-Archivable StarterGui.CardsPreviewB ScreenGui (DisplayOrder 1200, a board-grey backdrop) holding
	copies of the FinalV5 draft's GunSlots, each bound to its own Cards (FreshRequire, the module in Studio) with a fake
	entry and stepped to one moment. The "rest" copy sits at the board's own spot (x 1360-1866, y 873-1038) for the pixel
	compare. Nothing lasting: no connections (the lib's Button is a no-op), state in _G.CardsPreviewB.
	Remove: _G.CardsPreviewB.Remove() (or destroy StarterGui.CardsPreviewB).
]]
local StarterGui = game:GetService("StarterGui")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local CardsModule = MH.Screens.GameplayHUDNew.Cards
-- a staged draft of Cards (_G.CardsB.Draft, before a push) wins over the module in Studio
if _G.CardsB ~= nil and _G.CardsB.Draft ~= nil then
	local baseEnv = getfenv(1)
	local chunk = assert(loadstring(_G.CardsB.Draft, "=" .. CardsModule:GetFullName()))
	setfenv(chunk, setmetatable({
		script = CardsModule,
		require = function(t)
			if typeof(t) == "Instance" and t:IsA("ModuleScript") then
				return loader:Require(t)
			end
			return require(t)
		end,
	}, { __index = baseEnv }))
	loader._cache[CardsModule] = { value = chunk() }
end
local Cards = loader:Require(CardsModule)
local KeyHints = loader:Require(MH.KeyHints)
local WeaponIcon = loader:Require(MH.WeaponIcon)
local draft = StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5

if _G.CardsPreviewB ~= nil then
	pcall(_G.CardsPreviewB.Remove)
end
local old = StarterGui:FindFirstChild("CardsPreviewB")
if old ~= nil then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "CardsPreviewB"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1200 -- over other helpers' previews (DmgPreview_D's CombatTextScreen is 1100)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local bg = Instance.new("Frame")
bg.Name = "Backdrop"
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(96, 107, 131) -- the board's floor grey-blue
bg.BorderSizePixel = 0
bg.ZIndex = 0
bg.Parent = gui

local S0 = 1000
local function keyText(action, device)
	local ok, text = pcall(KeyHints.text, action, device)
	return if ok and type(text) == "string" then text else ""
end
local function slotWeapon(entry, index)
	local id = entry.Weapons[index]
	return if id ~= nil and id ~= "" then id else nil
end
local lib = {
	WeaponIcon = WeaponIcon,
	TierOf = function()
		return "Common"
	end,
	ItemName = function(id)
		return id
	end,
	KeyText = keyText,
	SlotWeapon = slotWeapon,
	ShowName = function() end,
	Sound = function() end,
	Button = function() end,
	Act = function() end,
	TouchSlots = UDim2.fromScale(0.5, 0.925),
}

local cells = {}
-- a copy of the draft's GunSlots centred at board px (x, y), with a caption above it
local function cell(label, x, y)
	local copy = draft.Screen.GunSlots:Clone()
	copy.Position = UDim2.fromScale(x / 1920, y / 1080)
	copy.Parent = gui
	local caption = Instance.new("TextLabel")
	caption.BackgroundTransparency = 1
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale((x - 120) / 1920, (y - 96) / 1080)
	caption.Size = UDim2.fromScale(300 / 1920, 22 / 1080)
	caption.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	caption.TextScaled = true
	caption.TextColor3 = Color3.fromRGB(255, 236, 120)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.Text = label
	caption.ZIndex = 20
	caption.Parent = gui
	local entry = {
		Weapons = { "InkAK", "InkPistol", "InkGrenade" },
		Skins = {},
		ActiveSlot = 1,
		Alive = true,
		Reloading = false,
		Ammo = 30,
		MagSize = 30,
	}
	local binder = Cards.new({ Root = copy, Name = copy:FindFirstChild("WeaponName"), Lib = lib })
	local c = { Copy = copy, Entry = entry, Cards = binder, T = 0, Device = "KeyboardMouse" }
	function c.step(n)
		for _ = 1, n do
			c.T += 1 / 60
			binder:Step({ Dt = 1 / 60, Now = c.T, ServerNow = S0 + c.T, Device = c.Device }, c.T, entry)
		end
	end
	function c.to(t)
		while c.T < t - 1e-9 do
			local dt = math.min(1 / 60, t - c.T)
			c.T += dt
			binder:Step({ Dt = dt, Now = c.T, ServerNow = S0 + c.T, Device = c.Device }, c.T, entry)
		end
	end
	table.insert(cells, c)
	return c
end

-- the moments (grid: board px centres; the rest copy at its own spot)
local rest = cell("rest (board spot)", 1613, 955.5)
rest.step(3)

local empty = cell("M7 empty", 330, 130)
empty.step(3)
empty.Entry.Ammo = 0
empty.step(2)

local reload = cell("M8 reload 50 %", 950, 130)
reload.step(3)
reload.Entry.Ammo = 0
reload.step(12)
reload.Entry.Reloading = true
reload.Entry.ReloadEndsAt = S0 + reload.T + 1 / 60 + 1.6
reload.step(1)
reload.to(reload.T + 0.8)

local function doneCell(label, x, y, after)
	local c = cell(label, x, y)
	c.step(3)
	c.Entry.Ammo = 0
	c.step(12)
	c.Entry.Reloading = true
	c.Entry.ReloadEndsAt = S0 + c.T + 1 / 60 + 1.6
	c.step(1)
	c.to(c.T + 1.6)
	c.Entry.Reloading = false
	c.Entry.ReloadEndsAt = nil
	c.step(1)
	c.Entry.Ammo = 30
	c.to(c.T + after)
	return c
end
local done1 = doneCell("M9 done +0.05 s", 1570, 130, 0.05)
local done2 = doneCell("M9 done +0.35 s", 330, 380, 0.35)

local switch = cell("M10 switch +0.04 s", 950, 380)
switch.step(10)
switch.Entry.ActiveSlot = 2
switch.Entry.Ammo, switch.Entry.MagSize = 12, 12
switch.step(1)
switch.to(switch.T + 0.04)

local held2 = cell("pistol held", 1570, 380)
held2.step(10)
held2.Entry.ActiveSlot = 2
held2.Entry.Ammo, held2.Entry.MagSize = 12, 12
held2.step(30)

local holster = cell("D8 empty rifle holstered", 330, 630)
holster.step(5)
holster.Entry.Ammo = 0
holster.step(12)
holster.Entry.Reloading = true
holster.Entry.ReloadEndsAt = S0 + holster.T + 1 / 60 + 1.6
holster.step(30)
holster.Entry.ActiveSlot = 2
holster.Entry.Reloading = false
holster.Entry.ReloadEndsAt = nil
holster.Entry.Ammo, holster.Entry.MagSize = 12, 12
holster.step(30)

local pad = cell("pad (d-pad badges)", 950, 630)
pad.Device = "Gamepad"
pad.step(40)

local refused = cell("W6 refused slot 3 +0.06 s", 1570, 630)
refused.Entry.Weapons = { "InkAK", "InkPistol" }
refused.step(5)
refused.Cards:Refused(3, refused.T)
refused.to(refused.T + 0.06)

local grenade = cell("grenade held", 330, 860)
grenade.step(5)
grenade.Entry.ActiveSlot = 3
grenade.Entry.Ammo, grenade.Entry.MagSize = nil, 0
grenade.step(30)

gui.Parent = StarterGui
_G.CardsPreviewB = {
	Cells = cells,
	Gui = gui,
	Remove = function()
		for _, c in cells do
			pcall(c.Cards.Destroy, c.Cards)
		end
		gui:Destroy()
		_G.CardsPreviewB = nil
	end,
}
-- the pictures load before the capture (spawned: PreloadAsync can wait long while Studio is not drawing, and a call that
-- runs past the MCP timeout answers "Target is not reachable")
local images = {}
for _, d in gui:GetDescendants() do
	if d:IsA("ImageLabel") and d.Image ~= "" then
		table.insert(images, d)
	end
end
task.spawn(function()
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(images)
	end)
end)
local name = rest.Copy.WeaponName
return string.format("preview up: %d cells; rest name '%s' TextBounds %s abs %s; abs size %s", #cells, name.Text, tostring(name.TextBounds), tostring(name.AbsoluteSize), tostring(gui.AbsoluteSize))
