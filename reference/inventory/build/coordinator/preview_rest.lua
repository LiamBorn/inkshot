--[[
	Inventory C1 — Edit-mode preview of the binder on the template (for the coordinator's captures; helper C1 never
	captures). Builds a non-Archivable StarterGui folder "C1_InventoryPreview" holding an enabled clone of the template
	(StarterGui.UI.InventoryScreen, else Drafts.InventoryScreen), binds InventoryController.InventoryScreen through
	FreshRequire with the preview's data, steps the binder's clock to the scene's moment, and returns. Capture, then
	run it with "Clear" (or run another scene: each call replaces the last one).

	Use (Edit, execute_luau):
	  loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8893/inventory/build/C1/preview_edit.lua", true))()("Rest")
	Scenes: "Rest" (grid at rest; Coin Boost timer chip), "Hover" (Street Paint hovered: lift, outline, drips, shine),
	        "Entrance" (0.45 s into the entrance: the tile wave mid-way), "Card" (Koi crate card at rest),
	        "Locked" (the Koi card right after pressing the locked OPEN x10: shake), "Contents" (Koi's WHAT'S INSIDE),
	        "Consumable" (2x XP Boost card, boost running), "Used" (XP Boost just used: the ACTIVE! stamp),
	        "Crates" (the CRATES tab), "Empty" (no items), "Clear" (remove the preview)
]]

return function(scene: string?)
	local StarterGui = game:GetService("StarterGui")
	local StarterPlayer = game:GetService("StarterPlayer")
	local ServerStorage = game:GetService("ServerStorage")
	local old = StarterGui:FindFirstChild("C1_InventoryPreview")
	while old ~= nil do
		old:Destroy()
		old = StarterGui:FindFirstChild("C1_InventoryPreview")
	end
	local name = scene or "Rest"
	if name == "Clear" then
		return "cleared"
	end
	local F = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
	local fresh = F.new()
	local Client = StarterPlayer.StarterPlayerScripts.Client
	local Screen = fresh:Require(Client.Controllers.InventoryController.InventoryScreen)
	local UiFx = fresh:Require(Client.UI.UiFx)
	local UI = StarterGui:FindFirstChild("UI")
	local template = UI:FindFirstChild("InventoryScreen") or UI.Drafts:FindFirstChild("InventoryScreen")
	assert(template ~= nil, "no InventoryScreen template")
	local folder = Instance.new("Folder")
	folder.Name = "C1_InventoryPreview"
	folder.Archivable = false
	folder.Parent = StarterGui
	local gui = template:Clone()
	gui.Archivable = false
	gui.Enabled = true
	gui.Parent = folder
	task.wait()
	pcall(function()
		fresh:Require(Client.UI.UiScale).Attach(gui) -- strokes at this viewport's scale, as in game
	end)
	local binder = Screen.bind(gui, {
		Back = function() end,
		Open = function() end,
		Use = function() end,
		Seen = function() end,
	})
	local now = os.time()
	local data = {
		Crates = { KoiCrate = 7, CosmicVault = 1, NeonArcade = 6, StreetPaint = 12 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = { Coins = now + 24 * 60 + 13 },
		Now = now,
		Coins = 48250,
		Gems = 0,
		OwnedSkins = { InkShotgun_Bamboo = true, InkShotgun_Lotus = true, InkAK_RicePaper = true },
		New = { KoiCrate = true, XpBoost = true },
		Busy = false,
	}
	if name == "Consumable" or name == "Used" then
		data.Boosts.Xp = now + 29 * 60 + 59
	end
	if name == "Empty" then
		data.Crates = {}
		data.Consumables = {}
		data.Boosts = {}
	end
	binder:SetState(data)
	local function run(seconds: number)
		for _ = 1, math.ceil(seconds * 60) do
			binder:Step(1 / 60)
		end
	end
	if name ~= "Entrance" then
		binder:PlayEntrance()
		run(3)
	end
	local card = gui.Screen:FindFirstChild("PopupStage") or gui.Screen.Stage
	card = card.Popup.Card
	if name == "Entrance" then
		binder:PlayEntrance()
		run(0.45)
	elseif name == "Crates" then
		binder:SetTab("Crate")
		run(0.1)
	elseif name == "Hover" then
		run(0.1)
		local tile = gui:FindFirstChild("Tile_StreetPaint", true)
		UiFx.Get(tile):Feed("PointerEnter")
		run(0.3)
	elseif name == "Card" or name == "Locked" or name == "Contents" then
		binder:OpenCard("KoiCrate")
		run(1)
		if name == "Locked" then
			UiFx.Activate(card.CrateView.Buttons.Open10Btn)
			run(0.03)
		elseif name == "Contents" then
			UiFx.Activate(card.CrateView.Buttons.ContentsBtn)
			run(1)
		end
	elseif name == "Consumable" or name == "Used" then
		binder:OpenCard("XpBoost")
		run(1)
		if name == "Used" then
			binder:Feedback("Used", "XpBoost")
			run(0.35)
		end
	else
		run(0.1)
	end
	if name ~= "Entrance" then
		-- coordinator: every scene starts from the screen at rest (the entrance played out)
	end
	return "scene " .. name .. " ready in StarterGui.C1_InventoryPreview (capture it, then run Clear)"
end
