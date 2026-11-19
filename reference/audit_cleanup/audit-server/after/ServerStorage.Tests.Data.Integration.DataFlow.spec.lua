--!strict
--[[
	Integration (playtest, run INSIDE the game VM through the Studio DevBridge so `require` returns the
	live, booted services — DEV_WORKFLOW §2):
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Data/Integration" })
	Checks the store choice (ONE DataStore: the exists record shares the profile store), that every
	player's v4 profile loaded with its inventory view, that every copy gets numbered and counted, that a
	simulated MatchResults would grant XP and a level-up (idempotently) — computed in ProgressionService
	test mode, so the real (Studio) profile is never changed (Chat 09B test-reward rule) —, the loadout
	and shop requests through the real Net pipeline (refusals change nothing; saved / selected loadouts
	are restored), one real purchase through RequestPurchaseItem that is fully undone (a copy the Studio
	profile already owns is lent for it and put back; coins refunded; the exists count and serial given
	back), and that a manual save succeeds. Skipped in Edit mode.
	Weapon showroom (stream A, 2026-10-08): skin copies (the TEST BUNDLE's premium Koi skins) are catalog skins of
	an owned weapon, slot skins are owned, an owned premium skin equips through the real request, and a coin
	purchase of a premium skin is refused without changing anything. The schema version is the current one
	(v4 wave H; the store adds v5; the weekly quests add v6 and the view's Quests; the titles add v7 and the view's
	EquippedTitle: "" or a title the profile owns, the TitleId Player attribute matching it).
	Owner: Chat 20 (test-reward rule: Chat 09B; wave H inventory: Chat 35; premium skins: weapon showroom A).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SYNTHETIC_COMBATANT_ID = 990001

local function waitUntil(predicate: () -> boolean, timeout: number): boolean
	local started = os.clock()
	while not predicate() do
		if os.clock() - started > timeout then
			return false
		end
		task.wait(0.1)
	end
	return true
end

local function unnumbered(data: any): number
	local count = 0
	for _, copy in data.Inventory.Items do
		if copy.Serial == 0 then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	if not RunService:IsRunning() then
		t.skip("Data integration (needs a running playtest)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local DataConfig = (require :: any)(Services.DataService.DataConfig)
	local ProfileSchema = (require :: any)(Services.DataService.ProfileSchema)
	local DataService = (require :: any)(Services.DataService)
	local InventoryService = (require :: any)(Services.InventoryService)
	local ProgressionService = (require :: any)(Services.ProgressionService)

	local function firstPlayer(): Player?
		return Players:GetPlayers()[1]
	end

	-- Sends a request through the real Net pipeline (fresh rate-limit buckets) and lets it settle.
	local function send(player: Player, name: string, payload: any)
		Net.Server._RemovePlayer(player)
		Net.Server._Dispatch(player, name, payload)
		task.wait(0.2)
	end

	t.describe("Data integration", function()
		t.it("runs against the booted services and keeps the exists record in the profile store", function()
			local resolved = waitUntil(function()
				return DataService:GetStoreKind() ~= "Pending"
			end, 10)
			if not resolved then
				t.fail("store still Pending: run this spec through the DevBridge (game VM), not execute_luau")
			end
			local kind = DataService:GetStoreKind()
			t.expect(kind == "Mock" or kind == "DataStore").toBe(true)
			t.expect(Services.DataService:GetAttribute("StoreKind")).toBe(kind)
			local store = DataService:GetItemExists():GetStore()
			t.expect(store).never.toBeNil()
			t.expect(store.Kind).toBe(kind)
			if kind == "DataStore" then
				t.expect(store.Name).toBe(if RunService:IsStudio() then DataConfig.StudioStoreName else DataConfig.StoreName)
			end
		end)

		t.it("loaded every player's v4 profile with its inventory view, starter copies and loadouts", function()
			for _, player in Players:GetPlayers() do
				t.expect(waitUntil(function()
					return DataService:IsLoaded(player)
				end, 15)).toBe(true)
				local view = DataService:GetView(player)
				t.expect(view).never.toBeNil()
				t.expect(view.SchemaVersion).toBe(ProfileSchema.CurrentVersion)
				t.expect(view.SchemaVersion >= 7).toBe(true) -- (wave H) v4 inventory; (weapon showroom) v5; (quests) v6; (titles) v7
				-- (titles build, 2026-10-12) the worn title rides along in the view: "" or an owned title, mirrored by the
				-- Player attribute TitleId (nil = none) once TitleService has published it
				local worn = (view :: any).EquippedTitle
				t.expect(type(worn)).toBe("string")
				if worn ~= "" then
					t.expect(table.find(view.OwnedCosmetics, worn)).never.toBeNil()
				end
				if waitUntil(function()
					return player:GetAttribute(Keys.PlayerAttributes.TitleId) == (if worn == "" then nil else worn)
				end, 5) == false then
					t.fail("Player attribute TitleId does not match the view's EquippedTitle " .. worn)
				end
				-- (weekly quests, 2026-10-10) the week's quests ride along in the view
				local quests = (view :: any).Quests
				t.expect(type(quests)).toBe("table")
				t.expect(type(quests.Slots)).toBe("table")
				t.expect(type(quests.ResetsAt)).toBe("number")
				t.expect(view.Level >= 1).toBe(true)
				t.expect(view.XpToNextLevel).toBe(ProgressionConfig.XpToNextLevel(view.Level))
				local inventory = view.Inventory
				t.expect(inventory).never.toBeNil()
				t.expect(inventory.Version).toBe(1)
				t.expect(inventory.Coins).toBe(view.Currency)
				t.expect(#inventory.Loadouts).toBe(4)
				for _, id in ItemCatalog.StarterItems do
					t.expect(InventoryService:Owns(player, id)).toBe(true)
				end
				for _, item in inventory.Items do
					if item.SkinId ~= nil then
						-- (weapon showroom) a skin copy (a TEST BUNDLE Koi skin) is a catalog skin of its own
						-- weapon, which is owned too (a bundle grants its base weapon, S11); never "Default"
						local skin = ItemCatalog.Skins[item.SkinId]
						t.expect(skin ~= nil and skin.ItemId == item.ItemId).toBe(true)
						t.expect(InventoryService:Owns(player, item.ItemId)).toBe(true)
					end
				end
				local selected = InventoryService:GetLoadout(player)
				t.expect(selected.Index).toBe(inventory.SelectedLoadout)
				t.expect(player:GetAttribute(Keys.PlayerAttributes.LoadoutIndex)).toBe(inventory.SelectedLoadout)
				t.expect(InventoryService:Owns(player, view.Loadout.WeaponId)).toBe(true)
				t.expect(selected.WeaponId).toBe(selected.Primary)
				for _, slot in ItemCatalog.SlotNames do
					t.expect(ItemCatalog.SlotOf(selected[slot])).toBe(slot)
					local skin = selected.Skins[slot]
					t.expect(type(skin)).toBe("string")
					if skin ~= ItemCatalog.DefaultSkinId then
						-- (weapon showroom) an equipped skin is an owned skin of that slot's weapon
						t.expect(ItemCatalog.Skins[skin].ItemId).toBe(selected[slot])
						t.expect(InventoryService:Owns(player, skin)).toBe(true)
					end
				end
			end
		end)

		t.it("numbers every copy and counts it in the exists view", function()
			for _, player in Players:GetPlayers() do
				t.expect(waitUntil(function()
					local data = DataService:GetProfileData(player)
					return data ~= nil and unnumbered(data) == 0
				end, 20)).toBe(true)
				local view = DataService:GetView(player)
				for _, item in view.Inventory.Items do
					t.expect(item.Serial >= 1).toBe(true)
					local key = ItemCatalog.KeyOf(item.ItemId, item.SkinId)
					if view.Inventory.Exists[key] ~= nil then
						t.expect(view.Inventory.Exists[key] >= 1).toBe(true)
						t.expect(item.Serial >= 1).toBe(true)
					end
				end
				t.expect(view.Inventory.NetWorth).toBe(InventoryService:GetNetWorth(player))
			end
		end)

		t.it("computes a simulated MatchResults' rewards (a level-up) in test mode without changing the profile", function()
			local player = firstPlayer()
			if player == nil then
				return -- server-only playtest: nothing to reward
			end
			local before = DataService:GetView(player)
			t.expect(before).never.toBeNil()
			local need = before.XpToNextLevel - before.Xp
			local turf = math.clamp(need - ProgressionConfig.Xp.Win + 1, 0, ProgressionConfig.MatchStatCaps.TurfPoints)

			local attribute = Keys.PlayerAttributes.CombatantId
			local combatantId = player:GetAttribute(attribute)
			local synthetic = combatantId == nil
			if synthetic then
				combatantId = SYNTHETIC_COMBATANT_ID -- CharacterService not merged yet: simulate its mapping
			end
			local results = {
				MatchId = "integration-" .. HttpService:GenerateGUID(false),
				Source = "Queue", -- (audit 2026-11-13, Lows: server_meta#35) only a rewarded source pays (none = unknown)
				ModeId = "TurfWar",
				MapId = "SpecArena",
				DurationPlayed = 180,
				Winner = { Kind = "Team", TeamId = 1, Reason = "Integration test" },
				Teams = { { TeamId = 1, Score = 0.6, TurfFraction = 0.6 }, { TeamId = 2, Score = 0.4, TurfFraction = 0.4 } },
				Combatants = {
					{
						CombatantId = combatantId,
						TeamId = 1,
						Score = 0,
						Kills = 2,
						Deaths = 1,
						Assists = 0,
						TurfPoints = turf,
						Medals = { "TurfKing" },
					},
					{ CombatantId = -1, TeamId = 2, Score = 0, Kills = 1, Deaths = 2, Assists = 0, TurfPoints = 100, Medals = {} },
				},
			}
			local function grant(): (boolean, any)
				if synthetic then
					player:SetAttribute(attribute, combatantId)
				end
				local ok, reports = pcall(function()
					return ProgressionService:GrantMatchRewards(results)
				end)
				if synthetic then
					player:SetAttribute(attribute, nil)
				end
				return ok, reports
			end

			-- Test mode: every grant is a dry run, so the real profile never changes (Chat 09B). Both
			-- grants run in one test-mode window (turning it off forgets the previewed MatchIds).
			local wasTestMode = ProgressionService:IsTestMode()
			ProgressionService:SetTestMode(true)
			local ok, reports = grant()
			local againOk, again = grant() -- the same results again: a duplicate
			ProgressionService:SetTestMode(wasTestMode)

			t.expect(ok).toBe(true)
			t.expect(#reports).toBe(1)
			local report = reports[1]
			t.expect(report.Player).toBe(player)
			t.expect(report.DryRun).toBe(true)
			t.expect(report.Outcome).toBe("Win")
			t.expect(report.Xp).toBe(ProgressionConfig.Xp.Win + math.floor(turf + 0.5) + 2 * ProgressionConfig.Xp.PerSplat)
			t.expect(report.LevelsGained >= 1).toBe(true)
			t.expect(report.Level).toBe(before.Level + report.LevelsGained)
			t.expect(report.Currency > 0).toBe(true)
			local after = DataService:GetView(player)
			t.expect(after.Level).toBe(before.Level)
			t.expect(after.Xp).toBe(before.Xp)
			t.expect(after.Currency).toBe(before.Currency)
			t.expect(after.Stats).toEqual(before.Stats)
			print(
				string.format(
					"[DataFlow.spec] %s: dry run +%d XP, level %d -> %d (profile unchanged: level %d, xp %d, currency %d)",
					player.Name,
					report.Xp,
					before.Level,
					report.Level,
					after.Level,
					after.Xp,
					after.Currency
				)
			)

			-- The same results again were a duplicate (still nothing applied).
			t.expect(againOk).toBe(true)
			t.expect(again[1].Duplicate).toBe(true)
			t.expect(DataService:GetView(player).Level).toBe(before.Level)
			t.expect(ProgressionService:IsTestMode()).toBe(wasTestMode)
		end)

		t.it("saves and selects loadouts through the real requests, refuses bad ones, then restores them", function()
			local player = firstPlayer()
			if player == nil then
				return
			end
			local data = DataService:GetProfileData(player)
			local originalSelected = data.SelectedLoadout
			local spare = if originalSelected == 4 then 3 else 4
			local originalSpare = InventoryService:GetLoadout(player, spare)
			local ok, err = pcall(function()
				local wanted = {
					Index = spare,
					Primary = "InkAK",
					Secondary = "InkPistol",
					Utility = "InkGrenade",
					Special = "TidalSlam",
					Skins = { Primary = "Default" },
				}
				send(player, "RequestSaveLoadout", wanted)
				local saved = InventoryService:GetLoadout(player, spare)
				t.expect(saved.Primary).toBe("InkAK")
				t.expect(saved.Special).toBe("TidalSlam")
				send(player, "RequestSelectLoadout", { Index = spare })
				t.expect(InventoryService:GetSelectedLoadoutIndex(player)).toBe(spare)
				t.expect(player:GetAttribute(Keys.PlayerAttributes.LoadoutIndex)).toBe(spare)
				-- refused: a hidden weapon, an item of another slot, an unowned skin (nothing changes)
				local refusals: { any } = {
					{ Index = spare, Primary = "SwellRoller", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam" },
					{ Index = spare, Primary = "InkPistol", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam" },
					-- (weapon showroom) a premium skin on the wrong weapon
					{
						Index = spare,
						Primary = "InkAK",
						Secondary = "InkPistol",
						Utility = "InkGrenade",
						Special = "TidalSlam",
						Skins = { Primary = "InkPistol_Koi" },
					},
				}
				local ownsKoi = InventoryService:Owns(player, "InkAK_Koi")
				if not ownsKoi then
					-- (weapon showroom) a premium skin the profile doesn't own
					table.insert(refusals, {
						Index = spare,
						Primary = "InkAK",
						Secondary = "InkPistol",
						Utility = "InkGrenade",
						Special = "TidalSlam",
						Skins = { Primary = "InkAK_Koi" },
					})
				end
				for _, payload in refusals do
					send(player, "RequestSaveLoadout", payload)
				end
				t.expect(InventoryService:GetLoadout(player, spare).Primary).toBe("InkAK")
				t.expect(InventoryService:GetLoadout(player, spare).Skins.Primary).toBe("Default")
				if ownsKoi then
					-- (weapon showroom) an owned premium skin equips through the real request
					send(player, "RequestSaveLoadout", {
						Index = spare,
						Primary = "InkAK",
						Secondary = "InkPistol",
						Utility = "InkGrenade",
						Special = "TidalSlam",
						Skins = { Primary = "InkAK_Koi" },
					})
					t.expect(InventoryService:GetLoadout(player, spare).Skins.Primary).toBe("InkAK_Koi")
				end
				-- the legacy server API still validates
				local legacyOk, reason = InventoryService:SetLoadout(player, { WeaponId = "Bazooka", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })
				t.expect(legacyOk).toBe(false)
				t.expect(reason).toBe("UnknownItem")
			end)
			-- restore whatever happened
			InventoryService:SetLoadout(player, originalSpare)
			InventoryService:SelectLoadout(player, originalSelected)
			if not ok then
				error(err, 0)
			end
			t.expect(InventoryService:GetSelectedLoadoutIndex(player)).toBe(originalSelected)
			t.expect(InventoryService:GetLoadout(player, spare)).toEqual(originalSpare)
		end)

		t.it("refuses shop requests that cannot succeed without changing coins or copies", function()
			local player = firstPlayer()
			if player == nil then
				return
			end
			local before = DataService:GetProfileData(player)
			for _, payload in {
				{ ItemId = "InkAK" }, -- already owned
				{ ItemId = "SwellRoller" }, -- hidden: not for sale
				{ ItemId = "QaNoSuchItem" },
				{ ItemId = "InkAK", SkinId = "Default" }, -- the free default skin is never sold
				{ ItemId = "InkAK", SkinId = "InkAK_Koi" }, -- (weapon showroom) premium: Robux bundles only
				{ ItemId = "InkPistol", SkinId = "InkPistol_Koi" },
			} do
				send(player, "RequestPurchaseItem", payload)
			end
			local after = DataService:GetProfileData(player)
			t.expect(after.Currency).toBe(before.Currency)
			t.expect(after.Inventory).toEqual(before.Inventory)
		end)

		t.it("buys a weapon for real through RequestPurchaseItem and undoes it completely", function()
			local player = firstPlayer()
			if player == nil then
				return
			end
			local counter = DataService:GetItemExists()
			local data = DataService:GetProfileData(player)
			-- the cheapest affordable priced weapon that no loadout uses
			local used: { [string]: boolean } = {}
			for _, loadout in data.Loadouts do
				used[loadout.Primary] = true
				used[loadout.Secondary] = true
				used[loadout.Utility] = true
			end
			local pick: string? = nil
			local price = math.huge
			for _, id in ItemCatalog.Arsenal do
				local cost = (ItemCatalog.Items[id].Arsenal :: any).Price
				if cost > 0 and cost <= data.Currency and cost < price and not used[id] then
					pick = id
					price = cost
				end
			end
			if pick == nil then
				print("[DataFlow.spec] no affordable weapon outside the loadouts: real purchase skipped")
				return
			end
			local itemId = pick :: string
			-- A profile that owns it already (the Studio profile owns every weapon) lends its copy for the
			-- test; the copy is put back below exactly as it was.
			local lentId: string? = nil
			local lentCopy: any = nil
			for id, copy in data.Inventory.Items do
				if copy.ItemId == itemId and copy.SkinId == nil then
					lentId = id
					lentCopy = table.clone(copy)
				end
			end
			local coins = data.Currency
			local itemsBefore = data.Inventory.Items
			local countBefore = counter:GetCount(itemId)
			local bought: any = nil
			local checked, err = pcall(function()
				if lentId ~= nil then
					local removed = DataService:Update(player, function(profile: any)
						profile.Inventory.Items[lentId :: string] = nil
					end)
					t.expect(removed).toBe(true)
				end
				t.expect(InventoryService:Owns(player, itemId)).toBe(false)
				send(player, "RequestPurchaseItem", { ItemId = itemId })
				t.expect(waitUntil(function(): boolean
					return InventoryService:Owns(player, itemId)
				end, 10)).toBe(true)
				local after = DataService:GetProfileData(player)
				for id, copy in after.Inventory.Items do
					if copy.ItemId == itemId and copy.SkinId == nil then
						bought = { Id = id, Serial = copy.Serial }
					end
				end
				t.expect(after.Currency).toBe(coins - price)
				t.expect(bought.Serial >= 1).toBe(true)
				t.expect(counter:GetCount(itemId)).toBe(countBefore + 1)
				print(string.format("[DataFlow.spec] bought %s for %d coins: serial %d (undone next)", itemId, price, bought.Serial))
			end)
			-- Undo: the bought copy out (its count and serial given back), the lent copy back, the coins back.
			local undone = DataService:Update(player, function(profile: any)
				if bought ~= nil then
					profile.Inventory.Items[bought.Id] = nil
				end
				if lentId ~= nil then
					profile.Inventory.Items[lentId :: string] = lentCopy
				end
				profile.Currency = coins
			end)
			if bought ~= nil and bought.Serial > 0 then
				counter:Commit(itemId, -1)
				counter:ReturnSerial(itemId, bought.Serial)
			end
			if not checked then
				error(err, 0)
			end
			t.expect(undone).toBe(true)
			local restored = DataService:GetProfileData(player)
			t.expect(restored.Currency).toBe(coins)
			t.expect(restored.Inventory.Items).toEqual(itemsBefore)
			t.expect(counter:GetCount(itemId)).toBe(countBefore)
		end)

		t.it("saves the profile on demand", function()
			local player = firstPlayer()
			if player == nil then
				return
			end
			t.expect(DataService:SaveAsync(player)).toBe(true)
			local info = DataService:GetProfileInfo(player)
			t.expect(info.SavedRevision).toBe(info.Revision)
		end)
	end)
end
