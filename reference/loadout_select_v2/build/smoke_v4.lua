-- LoadoutSelect v2 smoke test (Edit): EquipViewV4 (fresh code) bound to a clone of Drafts.EquipScreen_V4 parked in
-- ServerStorage, driven through a blank join like the controller does, Inspect() logged at each beat. Leaves nothing.
local HttpService = game:GetService("HttpService")
local DevTools = game:GetService("ServerStorage").DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local EC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = F:Require(EC.EquipModel)
local V4 = F:Require(EC.EquipViewV4)
local UiFx = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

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
		list[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	end
	return list
end

local host = Instance.new("Folder")
host.Name = "LS2Smoke"
host.Archivable = false
host.Parent = game:GetService("ServerStorage")
local log = {}
local ok, err = pcall(function()
	local gui = game.StarterGui.UI.Drafts.EquipScreen_V4:Clone()
	gui.Parent = host
	local calls = {}
	local view = V4.new(gui, {
		OnPick = function(k) table.insert(calls, "Pick " .. k) end,
		OnSlot = function(s) table.insert(calls, "Slot " .. s) end,
	})
	local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true, Blank = true } :: any)
	local t = 100
	local function snap(label)
		local i = view:Inspect()
		table.insert(log, string.format("%s: shown=%s stroke=%s/%s cards=%s titles=%s locked=%s prices=%s current=%s selected=%s slots=%s pics=%s ready=%s toast=%s",
			label, tostring(i.Shown), tostring(i.StrokeStep), tostring(i.Stroke), table.concat(i.Cards, ","), table.concat(i.Titles, ","),
			table.concat(i.Locked, ","), HttpService:JSONEncode(i.Prices), tostring(i.Current), tostring(i.Selected),
			table.concat(i.Slots, ","), HttpService:JSONEncode(i.SlotPictures), tostring(i.Ready), tostring(i.Toast)))
	end
	view:Open(state, { Mode = "Join", Header = "Map: Tidewater Plaza" }, t)
	snap("open+0")
	t += 0.6
	view:Step(t, 0.6)
	snap("open+0.6")
	-- a locked card (the Sniper): a press shakes + toasts, no pick
	local sniper = gui.Screen.Board.Content.List:FindFirstChild("Card_InkSniper")
	UiFx.Activate(sniper)
	t += 0.05
	view:Step(t, 0.05)
	snap("locked press")
	-- SPAWN too early (the controller moved the stroke to slot 1 already)
	view:Incomplete(state, 1, t)
	view:Step(t + 0.01, 0.01)
	snap("incomplete")
	-- the controller's onPick: Burst Rifle (k = 2) on Primary
	local function pick(k)
		local step = state.Step
		local tile = EquipModel.dChoices(state, step)[k]
		local picked = EquipModel.dPick(state, step, tile.Item)
		local beat = view:Picked(state, step, k, picked, t)
		t += 0.2
		view:Step(t, 0.2)
		return picked, beat
	end
	local r1, b1 = pick(2)
	snap("pick BurstRifle (beat " .. tostring(b1) .. ", skipped " .. table.concat(r1.Skipped, ",") .. ")")
	local r2, b2 = pick(2)
	snap("pick RPG (beat " .. tostring(b2) .. ")")
	view:HoverTile(1)
	view:Step(t + 0.1, 0.1)
	snap("hover 1")
	view:HoverTile(0)
	local r3, b3 = pick(2)
	snap(string.format("pick InkTempest (beat %s, now %.2f)", tostring(b3), t - 0.2))
	-- a slot press opens it
	view.Slots[1].Root.Parent = view.Slots[1].Root.Parent -- (no-op: keeps the reference live)
	UiFx.Activate(gui.Screen.Board.Content.Slots.Slot1)
	table.insert(log, "calls: " .. table.concat(calls, ", "))
	view.ForcePhone = true
	view:Step(t + 0.3, 0.1)
	snap("phone (scale " .. tostring(view:Inspect().PhoneScale) .. ")")
	view:Close(t + 0.4)
	snap("closed")
	view:Destroy()
	local left = 0
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("EquipV4Runtime") == true then
			left += 1
		end
	end
	table.insert(log, "runtime leftovers after Destroy: " .. left)
	-- the respawn look: the loadout in the slots, the slot's item selected
	local gui2 = game.StarterGui.UI.Drafts.EquipScreen_V4:Clone()
	gui2.Parent = host
	local view2 = V4.new(gui2, {})
	local state2 = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true } :: any)
	view2:Open(state2, { Mode = "Respawn", Header = "Map: Tidewater Plaza" }, 200)
	view2:Step(200.3, 0.3)
	local i2 = view2:Inspect()
	table.insert(log, string.format("respawn: shown=%s appear=%s slots=%s current=%s selected=%s cards=%s", tostring(i2.Shown),
		tostring(i2.AppearDelay), table.concat(i2.Slots, ","), tostring(i2.Current), tostring(i2.Selected), table.concat(i2.Cards, ",")))
	view2:Destroy()
end)
host:Destroy()
table.insert(log, if ok then "OK" else ("ERROR: " .. tostring(err)))
return table.concat(log, "\n")
