-- Equip frame v2 smoke test (Edit): the dispatcher binds a script-free copy of Drafts.EquipScreen_V2, every flow is
-- driven on a manual clock, Inspect() + the texts are printed, and everything is taken away again.
local StarterGui = game:GetService("StarterGui")
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipModel = loader:Require(Equip.EquipModel)
local Dispatcher = loader:Require(Equip.EquipView)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)

local out = {}
local function say(fmt, ...)
	table.insert(out, string.format(fmt, ...))
end
local function list(t)
	local parts = {}
	for _, v in t do
		table.insert(parts, tostring(v))
	end
	return "[" .. table.concat(parts, ", ") .. "]"
end

local host = Instance.new("Folder")
host.Name = "EquipV2Smoke"
host.Archivable = false
local view
local ok, err = pcall(function()
	local source = StarterGui.UI.Drafts:FindFirstChild("EquipScreen_V2") or StarterGui.UI:FindFirstChild("EquipScreen")
	say("template %s Version=%s design=%s", source:GetFullName(), tostring(source:GetAttribute("Version")), Dispatcher.designOf(source))
	local gui = ScreenCloner.CloneScreen(source, nil, 53)
	gui.Archivable = false
	gui.Enabled = false
	gui.Parent = host
	host.Parent = StarterGui
	local board = gui.Screen.Board
	local calls = {}
	view = Dispatcher.new(gui, {
		Ink = Color3.fromRGB(255, 138, 20),
		OnPick = function(k) table.insert(calls, "Pick" .. k) end,
		OnSlot = function(i) table.insert(calls, "Slot" .. i) end,
		OnQuick = function(i) table.insert(calls, "Quick" .. i) end,
		OnSave = function() table.insert(calls, "Save") end,
		OnSpawn = function() table.insert(calls, "Spawn") end,
		OnBack = function() table.insert(calls, "Back") end,
	})
	say("view.Design=%s", tostring(view.Design))
	local state = EquipModel.draft({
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
	local t = 0
	local function run(seconds)
		for _ = 1, math.ceil(seconds * 60) do
			t += 1 / 60
			view:Step(t, 1 / 60)
		end
	end
	local function texts()
		local slots, cards = {}, {}
		for i = 1, 4 do
			table.insert(slots, board["Slot" .. i].ItemName.Text)
			local names = {}
			for k = 1, 4 do
				table.insert(names, board.QuickLoadouts["Loadout" .. i]["Item" .. k].ItemName.Text)
			end
			table.insert(cards, table.concat(names, "/"))
		end
		local tiles = {}
		for _, c in board.Choices:GetChildren() do
			if c.Name:match("^Tile_") and c.Visible then
				local price = c:FindFirstChild("Price")
				local label = c.ItemName.Visible and c.ItemName.Text or ("LOCK " .. ((price and price.Visible) and price.Amount.Text or "-"))
				table.insert(tiles, string.format("%d:%s", c:GetAttribute("Index") or 0, label))
			end
		end
		table.sort(tiles)
		return "slots " .. list(slots) .. " | tiles " .. list(tiles) .. " | cards " .. list(cards)
	end
	local function inspect(tag)
		local i = view:Inspect()
		say("%s: open=%s mode=%s tiles=%s locked=%s edited=%s breathe=%s dying=%d flyers=%d timers=%d phase=%s step=%s",
			tag, tostring(i.Open), i.Mode, list(i.Tiles), list(i.Locked), list(i.EditedCards), tostring(i.SaveBreathing),
			i.Dying, i.Flyers, i.Timers, state.Phase, tostring(state.Step))
		say("   %s", texts())
		say("   outline vis=%s tab=%s '%s' save vis=%s pos=%s spawn vis=%s back vis=%s cardRing y=%.3f",
			tostring(board.Outline.Visible), tostring(board.Tab.Visible), board.Tab.Label.Text, tostring(board.SaveBtn.Visible),
			tostring(board.SaveBtn.Position), tostring(board.SpawnBtn.Visible), tostring(board.BackBtn.Visible),
			board.QuickLoadouts.CardRing.Position.Y.Scale)
	end

	view:Open(state, { Mode = "Respawn", Header = "Map: Tidewater" }, t)
	run(2)
	say("header '%s'", board.Header.Label.Text)
	inspect("open respawn")

	-- pick the Burst Rifle (Primary): Secondary + Utility have one owned -> skipped; on to the Ability
	local tiles = EquipModel.dChoices(state, state.Step)
	local k = 0
	for i, tile in tiles do
		if tile.Item == "InkBurstRifle" then k = i end
	end
	local step = state.Step
	local result = EquipModel.dPick(state, step, "InkBurstRifle")
	view:Picked(state, step, k, result, t)
	run(0.2)
	say("mid-pick flyers=%d", view:Inspect().Flyers)
	run(2)
	say("pick result ok=%s next=%s skipped=%s saved=%s", tostring(result.Ok), tostring(result.Next), list(result.Skipped), tostring(result.Saved))
	inspect("after Burst")

	-- the Ability: Tempest -> READY
	tiles = EquipModel.dChoices(state, state.Step)
	for i, tile in tiles do
		if tile.Item == "InkTempest" then k = i end
	end
	step = state.Step
	result = EquipModel.dPick(state, step, "InkTempest")
	view:Picked(state, step, k, result, t)
	run(2)
	inspect("ready")

	-- Save Loadout
	local changed = state.Edited
	local payload = EquipModel.dSavePayload(state)
	EquipModel.dSave(state)
	view:Save(state, state.Selected, changed, t)
	run(0.5)
	say("save mid: stamp visible=%s flyers=%d", tostring(board.QuickLoadouts.Loadout1.Saved.Visible), view:Inspect().Flyers)
	run(2)
	say("save payload %s/%s/%s/%s index=%s", payload.Primary, payload.Secondary, payload.Utility, payload.Special, tostring(payload.Index))
	inspect("saved")

	-- quick card 3 (Random primary)
	EquipModel.dQuick(state, 3)
	view:Quick(state, 3, t)
	run(2)
	inspect("quick 3")

	-- slot click: back to Primary, pick a real AK -> EDITED on card 3
	local from = if state.Phase == "Pick" then state.Step else nil
	EquipModel.go(state, 1)
	view:Went(state, from, t)
	run(2)
	inspect("went Primary")
	tiles = EquipModel.dChoices(state, 1)
	for i, tile in tiles do
		if tile.Item == "InkAK" then k = i end
	end
	result = EquipModel.dPick(state, 1, "InkAK")
	view:Picked(state, 1, k, result, t)
	run(2)
	inspect("AK on card 3")

	-- the join layout
	view:Close(t)
	run(2)
	view:Open(state, { Mode = "Join", Header = "Map: Tidewater" }, t)
	run(2)
	inspect("open join")
	view:Close(t)
	run(2)
	local visibleTop = {}
	for _, c in board:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then table.insert(visibleTop, c.Name) end
	end
	say("after close visible: %s", list(visibleTop))
	view:Destroy()
	local left = 0
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("EquipV2Runtime") == true then left += 1 end
	end
	say("after Destroy runtime instances: %d; callbacks %s", left, list(calls))
	view = nil
end)
if view ~= nil then
	pcall(function() view:Destroy() end)
end
host:Destroy()
if not ok then
	say("ERROR %s", tostring(err))
end
return table.concat(out, "\n")
