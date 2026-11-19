-- smoke_v3.lua (ls-binder, 2026-10-17): binds the EquipView dispatcher (fresh code) to a clone of
-- Drafts.EquipScreen_V3 parked in a non-Archivable ServerStorage folder and drives a join: open, picks (the way the
-- controller's draft mode calls the view), a category turn, the All-set beat, Went / Category, Close, Destroy.
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local F = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
local Equip = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = F:Require(Equip.EquipModel)
local EquipView = F:Require(Equip.EquipView)

local host = Instance.new("Folder")
host.Name = "LSBinderSmoke"
host.Archivable = false
host.Parent = ServerStorage
local out = {}
local function log(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		parts[i] = if type(v) == "table" then HttpService:JSONEncode(v) else tostring(v)
	end
	table.insert(out, table.concat(parts, " "))
end

local ok, err = pcall(function()
	local source = game.StarterGui.UI.Drafts.EquipScreen_V3
	local gui = source:Clone()
	gui.Enabled = false
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	gui.Parent = host
	log("design", EquipView.designOf(gui), EquipView.moduleFor(gui).Name)
	local calls = {}
	local view = EquipView.new(gui, {
		Ink = Color3.fromRGB(255, 138, 20),
		OnPick = function(k) table.insert(calls, "Pick " .. k) end,
		OnSlot = function(s) table.insert(calls, "Slot " .. s) end,
		OnSpawn = function() table.insert(calls, "Spawn") end,
		OnBack = function() table.insert(calls, "Back") end,
		OnCategory = function(c) table.insert(calls, "Category " .. c) end,
	})
	local state = EquipModel.draft({
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		},
		Selected = 1,
		Choices = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } },
		All = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } },
		Prices = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 },
	})
	local t = 100
	local function run(seconds)
		for _ = 1, math.ceil(seconds * 60) do
			t += 1 / 60
			view:Step(t, 1 / 60)
		end
	end
	local function brief(tag)
		local i = view:Inspect()
		log(tag, { Cat = i.Category, Heading = i.Heading, ListStep = i.ListStep, Stroke = i.Stroke, StrokeStep = i.StrokeStep,
			Tiles = i.Tiles, Locked = i.Locked, Keys = i.Keys, Current = i.Current, Slots = i.Slots, SlotTiers = i.SlotTiers,
			Soon = i.SoonTags, Ready = i.Ready, Spawn = i.Spawn, Back = i.Back, Hint = i.Hint, Fit = i.Fit, Timers = i.Timers,
			Flyers = i.Flyers, Splats = i.Splats, Drips = i.Drips, Rings = i.Rings, Melts = i.Melts, Tags = i.Tags, Dying = i.Dying,
			Prices = i.Prices, Rarity = i.Rarity })
	end
	local function pick(itemId)
		local step = state.Step
		local k
		for i, tile in EquipModel.dChoices(state, step) do
			if tile.Item == itemId then
				k = i
			end
		end
		local result = EquipModel.dPick(state, step, itemId)
		local at = t
		local readyAt = view:Picked(state, step, k, result, t)
		log("pick", itemId, "step", step, "k", k, "next", result.Next, "skipped", result.Skipped, "phase", state.Phase,
			"readyIn", if readyAt then string.format("%.3f", readyAt - at) else "nil")
		return readyAt
	end

	view:Open(state, { Mode = "Join", Header = "Map: Test Arena" }, t)
	brief("open+0")
	run(1.2)
	brief("open+1.2")
	pick("InkBurstRifle")
	run(0.2)
	brief("pick1+0.2")
	run(1.0)
	brief("pick1+1.2")
	pick("InkRPG")
	run(0.5)
	brief("pick2+0.5")
	run(1.2)
	brief("pick2+1.7")
	local readyAt = pick("InkTempest")
	run(0.9)
	brief("pick3+0.9")
	run(1)
	brief("pick3+1.9")
	-- back to the weapons by hand (a slot click: the controller's go + Went)
	EquipModel.go(state, 1)
	view:Went(state, nil, t)
	run(0.3)
	brief("went1+0.3")
	run(1)
	brief("went1+1.3")
	view:Category(state, 2, t)
	run(1)
	brief("category2+1")
	-- buttons: a locked tile press shows the toast; an arrow asks for the other category
	EquipModel.go(state, 1)
	view:Went(state, nil, t)
	run(1.2)
	for _, child in gui.Screen.Board.Content.List:GetChildren() do
		if child.Name == "Tile_InkSniper" then
			view:_tile((function()
				for _, tile in view.Tiles do
					if tile.Root == child then
						return tile
					end
				end
			end)())
		end
	end
	run(0.2)
	log("toast", view:Inspect().Toast)
	view:_arrow(1)
	view:_arrow(-1)
	log("calls", calls)
	view:Close(t)
	run(1)
	brief("close+1")
	view:Destroy()
	local left = {}
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("EquipV3Runtime") == true or d.Name == "EquipInk" then
			table.insert(left, d:GetFullName())
		end
	end
	log("leftovers", #left)
end)
host:Destroy()
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
