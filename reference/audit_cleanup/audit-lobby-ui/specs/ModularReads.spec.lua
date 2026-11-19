--!strict
--[[
	Audit/Lobby/ModularReads (2026-11-13, the audit plan's "Modular, fast, tested" section;
	reference/audit_cleanup/MODULAR.md, reference/audit_cleanup/audit-lobby-ui/CHANGES.md "Modular"): numbers and texts the
	lobby screens used to copy now come from their one owner. Each test pins the read to its owner AND to today's value,
	so neither a copy nor a silent change slips back in.
	  client_ui_lobby#46  ability lock (SpecialConfig.Lock), passive slots (PassiveConfig.Slots), the Special's key
	                      (KeyBinds), Gamemodes team sizes / chips (QueueConfig.Playlists)
	  client_ui_meta#35   EquipSender's buckets, USE pacing, seen-mark spacing (Remotes' RateLimit), Flow's size limits
	                      (PassiveConfig.MaxSeenPerRequest, ItemCatalog.MaxIdLength)
	  client_ui_lobby#37  a buy press needs only { ItemId, SkinId }; the screens' buy entries carry no Price / Owned
	  client_ui_meta#34   crate pictures and card colours from CrateConfig (Icon, Rarity: skipped until CrateConfig has them)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Shared = ReplicatedStorage.Shared

local function req(module: Instance): any
	return require(module :: ModuleScript) :: any
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function(t: TestKit.Context)
	t.describe("client_ui_lobby#46: the lobby's rule texts read their configs", function()
		t.it("the ability card's lock after use is SpecialConfig.Lock's (10 s today)", function()
			local SpecialConfig = req(Shared.Config.SpecialConfig)
			local seconds = if type(SpecialConfig.Lock.UseSeconds) == "number" then SpecialConfig.Lock.UseSeconds else SpecialConfig.Lock.Seconds
			local WeaponsMinModel = req(Controllers.LobbyController.WeaponsMinModel)
			t.expect(WeaponsMinModel.AbilityLock).toBe(tostring(seconds) .. " s")
			t.expect(WeaponsMinModel.AbilityLock).toBe("10 s")
		end)

		t.it("the passives line counts PassiveConfig.Slots (2 today), no copied 2", function()
			local PassiveConfig = req(Shared.Config.PassiveConfig)
			t.expect(PassiveConfig.Slots).toBe(2)
			local src = (Controllers.LobbyController.WeaponsMinModel :: any).Source :: string
			t.expect(string.find(src, "of 2 on", 1, true)).toBeNil()
			t.expect(string.find(src, "PassiveConfig.Slots", 1, true) ~= nil).toBe(true)
		end)

		t.it("the ability card's KEY row is the Special's KeyBinds default (X today)", function()
			local KeyBinds = req(Shared.Input.KeyBinds)
			local WeaponsFinalModel = req(Controllers.LobbyController.WeaponsFinalModel)
			t.expect(WeaponsFinalModel.AbilityKey).toBe(KeyBinds.DisplayName(KeyBinds.ById.Special.Default[1]))
			t.expect(WeaponsFinalModel.AbilityKey).toBe("X")
		end)

		t.it("the Gamemodes rows' team sizes and chips are their playlists' (QueueConfig)", function()
			local Playlists = req(Shared.Config.QueueConfig).Playlists
			local GamemodesModel = req(Controllers.GamemodesController.GamemodesModel)
			local chips: { [string]: string } = {}
			for _, m in GamemodesModel.Minimal.Modes do
				local queueId = GamemodesModel.queueOf(m.Card)
				if queueId ~= nil and Playlists[queueId] ~= nil and m.Size ~= nil then
					t.expect(m.Size).toBe(Playlists[queueId].TeamSize)
				end
				if m.Chip ~= nil then
					chips[m.Card] = m.Chip
				end
			end
			t.expect(chips.CaptureTheFlagCard).toBe("4v4")
			t.expect(chips.TeamDeathmatchCard).toBe("4v4")
			t.expect(chips.FreeForAllCard).toBe(Playlists.QuickFreeForAll.MaxPlayers .. " players")
			t.expect(chips.FreeForAllCard).toBe("8 players")
		end)
	end)

	t.describe("client_ui_meta#35: client pacing reads the server's own limits", function()
		t.it("EquipSender's buckets are Remotes' RateLimit (4/1, 5/2, 4/1 today)", function()
			local Remotes = req(Shared.Networking.Remotes)
			local EquipSender = req(Controllers.EquipController.EquipSender)
			for name, want in { RequestSaveLoadout = { 4, 1 }, RequestSelectLoadout = { 5, 2 }, RequestEquipLoadout = { 4, 1 } } do
				local limit = EquipSender.Limits[name]
				t.expect(limit.Burst).toBe(Remotes[name].RateLimit.Burst)
				t.expect(limit.PerSecond).toBe(Remotes[name].RateLimit.PerSecond)
				t.expect({ limit.Burst, limit.PerSecond }).toEqual(want)
			end
		end)

		t.it("USE xN paces from RequestUseItem's limit (3 at once, then 1.05 s)", function()
			local limit = req(Shared.Networking.Remotes).RequestUseItem.RateLimit
			local Pages = req(Controllers.InventoryController.InventoryScreenPages)
			t.expect(Pages.UseBurst).toBe(limit.Burst)
			t.expect(near(Pages.UseGap, 1 / limit.PerSecond + 0.05)).toBe(true)
			t.expect(Pages.UseBurst).toBe(3)
			t.expect(near(Pages.UseGap, 1.05)).toBe(true)
		end)

		t.it("seen marks space from RequestMarkSeen's limit (1.05 s) and Flow's sizes are their owners'", function()
			local limit = req(Shared.Networking.Remotes).RequestMarkSeen.RateLimit
			local InventoryController = req(Controllers.InventoryController)
			t.expect(near(InventoryController.MarkGap, 1 / limit.PerSecond + 0.05)).toBe(true)
			t.expect(near(InventoryController.MarkGap, 1.05)).toBe(true)
			local Flow = req(Controllers.InventoryController.Flow)
			t.expect(Flow.SeenPerRequest).toBe(req(Shared.Config.PassiveConfig).MaxSeenPerRequest)
			t.expect(Flow.MaxKeyLength).toBe(req(Shared.Config.ItemCatalog).MaxIdLength)
			t.expect({ Flow.SeenPerRequest, Flow.MaxKeyLength }).toEqual({ 32, 64 })
		end)
	end)

	t.describe("client_ui_lobby#37: a buy press is the item and skin only", function()
		t.it("ShopModel.press arms then sends with { ItemId, SkinId } alone", function()
			local ShopModel = req(Controllers.LobbyController.ShopModel)
			local ref = { ItemId = "InkSniper", SkinId = "Default" }
			local armed, sentFirst = ShopModel.press(ShopModel.idle(), ref, 100)
			t.expect(sentFirst).toBe(false)
			t.expect(armed.Phase).toBe("Confirm")
			local pending, sent = ShopModel.press(armed, ref, 100.1)
			t.expect(sent).toBe(true)
			t.expect({ pending.Phase, pending.ItemId, pending.SkinId }).toEqual({ "Pending", "InkSniper", "Default" })
		end)

		t.it("the live screens' buy entries carry no Price / Owned", function()
			for _, module in { Controllers.LobbyController.Screens.WeaponsScreenFinal, Controllers.LobbyController.Screens.WeaponsScreenMin, Controllers.LobbyController } do
				local src = (module :: any).Source :: string
				t.expect(string.find(src, "Group = \"ForSale\", Owned = false, Price", 1, true)).toBeNil()
			end
		end)
	end)

	t.describe("client_ui_meta#34: crate pictures and card colours come from CrateConfig", function()
		local CrateConfig = req(Shared.Config.CrateConfig)
		local koi = CrateConfig.ById.KoiCrate
		if koi == nil or koi.Icon == nil or koi.Rarity == nil then
			t.skip("CrateConfig has no Icon / Rarity yet (audit-server's Modular batch)", function() end)
			return
		end

		t.it("the Inventory's and the opening's crate pictures are CrateConfig's (today's four)", function()
			local InventoryModel = req(Controllers.InventoryController.InventoryModel)
			local CrateOpenModel = req(Controllers.CrateController.CrateOpenModel)
			local today = {
				KoiCrate = "rbxassetid://84947905280829",
				StreetPaint = "rbxassetid://103799298909626",
				NeonArcade = "rbxassetid://103735045190258",
				CosmicVault = "rbxassetid://78237156454492",
			}
			for _, crate in CrateConfig.List do
				t.expect(InventoryModel.CrateIcons[crate.Id]).toBe(crate.Icon)
				t.expect(CrateOpenModel.CrateIcons[crate.Id]).toBe(crate.Icon)
			end
			for id, icon in today do
				t.expect(InventoryModel.CrateIcons[id]).toBe(icon)
			end
		end)

		t.it("a crate card's colour is its CrateConfig Rarity's (today's four), consumables Blue", function()
			local InventoryModel = req(Controllers.InventoryController.InventoryModel)
			for _, crate in CrateConfig.List do
				t.expect(InventoryModel.FinalCardColor[crate.Id]).toBe(InventoryModel.FinalTierColor[crate.Rarity])
			end
			local colors = InventoryModel.FinalCardColor
			t.expect({ colors.StreetPaint, colors.NeonArcade, colors.CosmicVault, colors.KoiCrate }).toEqual({ "Grey", "Green", "Purple", "Orange" })
			for _, id in { "XpBoost", "CoinBoost", "QuestReroll" } do
				t.expect(InventoryModel.finalColor(id).Name).toBe("Blue") -- ConsumableConfig's Rarity (Rare), else the default
			end
		end)
	end)
end
