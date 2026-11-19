-- Lobby Minimal Inventory: Edit preview (non-Archivable clone of the live InventoryScreen + the Minimal draft, bound
-- with the real binder through FreshRequire) + device dumps. Returns a function: run(scene, sizes, name).
--   scene: "crates" | "list" | "boost" | "picker" | "busy" | "empty"
local Http = game:GetService("HttpService")
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController

local function bindPreview()
	local prev = _G.InvMinPreview
	if prev then
		pcall(function() prev.Binder:Destroy() end)
		if prev.Gui then prev.Gui:Destroy() end
		_G.InvMinPreview = nil
	end
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
	local Min = F:Require(IC.InventoryScreenMin)
	local Model = F:Require(IC.InventoryModel)
	local gui = game.StarterGui.UI.InventoryScreen:Clone()
	gui.Name = "InvMinPreview"
	gui.Archivable = false
	for _, d in gui:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	local min = game.StarterGui.UI.Drafts.LobbyMinimal.InventoryScreen.Minimal:Clone()
	min.Parent = gui
	gui.Enabled = true
	gui.DisplayOrder = 100
	gui.Parent = game.StarterGui
	local calls = {}
	local b = Min.bind(gui, {
		Back = function() table.insert(calls, "Back") end,
		Open = function(id, n) table.insert(calls, "Open " .. id .. " " .. n) end,
		Use = function(id, slot) table.insert(calls, "Use " .. id .. " " .. tostring(slot)) end,
		Seen = function(id) table.insert(calls, "Seen " .. id) end,
	})
	local NOW = 1_800_000_000
	local owned = {}
	for _, s in Model.minSkins("KoiCrate", {}) do
		if s.Name == "Bamboo" or s.Name == "Rice Paper" then owned[s.SkinId] = true end
	end
	local state = {
		Crates = { KoiCrate = 7, StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = {}, Now = NOW, Coins = 133711, Gems = 0, OwnedSkins = owned, New = { KoiCrate = true, XpBoost = true }, Busy = false,
		Quests = { Enabled = true, Week = 1, ResetsAt = NOW + 9e4, Slots = {
			{ Text = "Splat 25 opponents", Target = 25, Progress = 25, Done = true },
			{ Text = "Win 3 TDM matches", Target = 3, Progress = 1, Done = false },
			{ Text = "Ink 5,000 points of turf", Target = 5000, Progress = 2140, Done = false } } },
	}
	_G.InvMinPreview = { Binder = b, Gui = gui, State = state, Calls = calls, Model = Model, Now = NOW }
	return _G.InvMinPreview
end

local function steps(b, s)
	for _ = 1, math.ceil(s * 60) do b:Step(1 / 60) end
end

local function scene(P, name)
	local b = P.Binder
	local s = table.clone(P.State)
	if name == "boost" then
		s.Consumables = { XpBoost = 2, CoinBoost = 2, QuestReroll = 1 }
		s.Boosts = { Xp = P.Now + 1795 }
	elseif name == "busy" then
		s.Busy = true
	elseif name == "empty" then
		s.Crates = {}
		s.New = {}
	end
	b:SetState(s)
	b:PlayEntrance()
	steps(b, 0.6)
	if name == "list" then
		b:OpenCard("KoiCrate")
		b:_showList(true)
		steps(b, 0.4)
	elseif name == "boost" then
		b:OpenCard("XpBoost")
		steps(b, 0.4)
	elseif name == "picker" then
		b:OpenCard("QuestReroll")
		steps(b, 0.3)
		b:_press(1)
		steps(b, 0.3)
		b:_pickQuest(2)
		steps(b, 0.3)
	elseif name == "empty" then
		b:SetTab("Crate")
		steps(b, 0.4)
	end
end

return function(name, sizes, dumpName)
	local P = bindPreview()
	scene(P, name)
	if sizes == nil then
		return P.Binder:Inspect()
	end
	local D = loadstring(Http:GetAsync("http://127.0.0.1:8905/tools/dump_layout.lua?t=" .. os.clock(), true))()
	local res = D.dump(P.Gui.Minimal, P.Binder, sizes, "http://127.0.0.1:8905/save?dir=dumps&name=" .. dumpName)
	return res
end
