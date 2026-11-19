--!strict
-- UIKit/Contracts (Chat 30): the wave H contracts (Documentation/WAVE_H.md §4.1-§4.3): the new remotes,
-- RequestSchemas' validators (each request has its owner: RequestStubService, the temporary refuser, was
-- deleted by Chat 39 once every owner handled its requests; QA/Integration/RemoteFuzz checks the live
-- handlers), RotationConfig's skeleton, the Keys additions, and UiTemplateService's relocation on
-- detached folders.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UiTemplateService = require(ServerScriptService.Server.Services.UiTemplateService)

local REQUESTS: { [string]: { Owner: string, Payload: string } } = {
	RequestDeploy = { Owner = "RotationService", Payload = "DeployRequest" },
	RequestMapVote = { Owner = "RotationService", Payload = "MapVoteRequest" },
	RequestSwitchSlot = { Owner = "WeaponService", Payload = "SwitchSlotRequest" },
	RequestReload = { Owner = "WeaponService", Payload = "ReloadRequest" },
	RequestSaveLoadout = { Owner = "InventoryService", Payload = "SaveLoadoutRequest" },
	RequestSelectLoadout = { Owner = "InventoryService", Payload = "SelectLoadoutRequest" },
	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn (not saved)
	RequestEquipLoadout = { Owner = "InventoryService", Payload = "EquipLoadoutRequest" },
	RequestPurchaseItem = { Owner = "InventoryService", Payload = "PurchaseItemRequest" },
	-- (weapon showroom, 2026-10-08) Robux bundles: buy or gift, validated and prompted by the server
	RequestStorePurchase = { Owner = "StoreService", Payload = "StorePurchaseRequest" },
	-- (2026-11-11, Shop v2, shop2-server) the Shop gift picker: which players in this server own the item (read-only)
	RequestGiftCheck = { Owner = "StoreService", Payload = "GiftCheckRequest" },
	-- (2026-10-13, weapons screen build, helper S) the passives of one weapon and the NEW badges seen
	RequestSetPassives = { Owner = "InventoryService", Payload = "SetPassivesRequest" },
	RequestMarkSeen = { Owner = "InventoryService", Payload = "MarkSeenRequest" },
	-- (2026-10-13, InkShot Inventory build, helper S) the Inventory: OPEN ×N and USE
	RequestOpenCrate = { Owner = "CrateService", Payload = "OpenCrateRequest" },
	RequestUseItem = { Owner = "ConsumableService", Payload = "UseItemRequest" },
	-- (2026-10-30, Lobby Minimal W3) a skin worn per gun (SkinByGun)
	RequestWearSkin = { Owner = "InventoryService", Payload = "WearSkinRequest" },
	-- (2026-11-08, FinalWeapons FAVORITE) a gun's favourite star (the profile's Favorites)
	RequestSetFavorite = { Owner = "InventoryService", Payload = "SetFavoriteRequest" },
	-- (2026-11-04, Missions build, ms-systems) Missions CLAIM and the daily RESET
	RequestClaimMission = { Owner = "MissionsService", Payload = "ClaimMissionRequest" },
	RequestMissionsReset = { Owner = "MissionsService", Payload = "MissionsResetRequest" },
	-- (2026-11-11, FinalInventory pages build, inv2-data) the Inventory's EQUIP on a title (TitleService)
	RequestEquipTitle = { Owner = "TitleService", Payload = "EquipTitleRequest" },
}

local function saveLoadout(): { [string]: any }
	return { Index = 2, Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam" }
end

return function(t: TestKit.Context)
	t.describe("remotes", function()
		t.it("declares every wave H request as a rate-limited reliable ClientToServer message", function()
			for name, expected in REQUESTS do
				local definition = Remotes[name]
				t.expect(definition).never.toBeNil()
				t.expect(definition.Direction).toBe("ClientToServer")
				t.expect(definition.Reliability).toBe("Reliable")
				t.expect(definition.Owner).toBe(expected.Owner)
				t.expect(definition.Payload).toBe(expected.Payload)
				local limit = definition.RateLimit :: any
				t.expect(limit.Burst >= 1 and limit.Burst <= 12).toBe(true)
				t.expect(limit.PerSecond > 0 and limit.PerSecond <= 10).toBe(true)
				t.expect(RequestSchemas.Validators[name]).never.toBeNil()
			end
			local state = Remotes.RotationStateChanged
			t.expect(state.Direction).toBe("ServerToClient")
			t.expect(state.Reliability).toBe("Reliable")
			t.expect(state.Owner).toBe("RotationService")
			t.expect(state.Payload).toBe("RotationStateChanged")
		end)

		t.it("RequestSchemas covers exactly the wave H requests, each owned by a service that exists", function()
			local names: { string } = {}
			for name in RequestSchemas.Validators do
				table.insert(names, name)
				t.expect(REQUESTS[name]).never.toBeNil()
			end
			t.expect(#names).toBe(19) -- (weapons screen build) + RequestSetPassives, RequestMarkSeen; (Inventory build) + RequestOpenCrate, RequestUseItem; (Equip frame v2) + RequestEquipLoadout; (2026-10-30, Lobby Minimal W3) + RequestWearSkin; (2026-11-04, Missions build) + RequestClaimMission, RequestMissionsReset; (2026-11-08, FinalWeapons FAVORITE) + RequestSetFavorite; (2026-11-11, FinalInventory pages build) + RequestEquipTitle; (2026-11-11, Shop v2) + RequestGiftCheck
			local services = ServerScriptService.Server.Services
			for _, entry in REQUESTS do
				t.expect(services:FindFirstChild(entry.Owner)).never.toBeNil()
			end
			-- (Chat 39) the temporary refuser is gone: every owner registers its own handler
			t.expect(services:FindFirstChild("RequestStubService")).toBeNil()
		end)
	end)

	t.describe("RequestSchemas", function()
		local V = RequestSchemas.Validators

		local function accepts(name: string, payload: any)
			local ok, reason = V[name](payload)
			if ok ~= true then
				t.fail(string.format("%s rejected a valid payload: %s", name, tostring(reason)))
			end
		end

		local function rejects(name: string, payload: any)
			local ok = V[name](payload)
			if ok == true then
				t.fail(string.format("%s accepted an invalid payload", name))
			end
		end

		t.it("accepts the contract shapes", function()
			accepts("RequestDeploy", {})
			accepts("RequestDeploy", { LoadoutIndex = 4 })
			accepts("RequestMapVote", { MapId = "TidewaterPlaza" }) -- the V1 vote screen (the rollback)
			-- (map voting 2026-10-22) the vote screen V2: an option id "<MapId>:<ModeId>" (29 chars here), up to 64; "Lobby" is
			-- the arcade show's reserved id (a match server's vote answers it)
			accepts("RequestMapVote", { OptionId = "TidewaterPlaza:TeamDeathmatch" })
			accepts("RequestMapVote", { OptionId = "Lobby" })
			accepts("RequestMapVote", { OptionId = string.rep("A", 64) })
			accepts("RequestSwitchSlot", { Seq = 12, Slot = 3, ClientTime = 1234.5 })
			accepts("RequestReload", { Seq = 0, Slot = 1, ClientTime = 0 })
			accepts("RequestSaveLoadout", saveLoadout())
			local skins = saveLoadout()
			skins.Skins = { Primary = "InkAK_Dark", Utility = "InkGrenade_Ivory" }
			accepts("RequestSaveLoadout", skins)
			accepts("RequestSelectLoadout", { Index = 1 })
			accepts("RequestPurchaseItem", { ItemId = "InkSniper" })
			accepts("RequestPurchaseItem", { ItemId = "InkSniper", SkinId = "InkSniper_Dark" })
			-- (weapons screen build) an empty list takes every passive off; more than PassiveConfig.Slots reaches the server
			-- (answered TooMany); unknown seen keys reach the server too (ignored there)
			accepts("RequestSetPassives", { ItemId = "InkAK", Passives = { "QuickMag", "SteadyGrip" } })
			accepts("RequestSetPassives", { ItemId = "InkAK", Passives = {} })
			accepts("RequestSetPassives", { ItemId = "InkAK", Passives = { "QuickMag", "SteadyGrip", "DeepMag" } })
			accepts("RequestMarkSeen", { Keys = { "Skin:InkAK_Koi", "Passive:InkAK.QuickMag", "Hat:Unknown" } })
			accepts("RequestMarkSeen", { Keys = {} })
			local most: { string } = {}
			for index = 1, 32 do
				table.insert(most, "Skin:K" .. index)
			end
			accepts("RequestMarkSeen", { Keys = most })
			-- (Inventory build) an unknown crate / item id reaches the server (answered Unknown there)
			accepts("RequestOpenCrate", { CrateId = "StreetPaint", Count = 1 })
			accepts("RequestOpenCrate", { CrateId = "QaNoSuchCrate", Count = 10 })
			accepts("RequestUseItem", { ItemId = "XpBoost" })
			accepts("RequestUseItem", { ItemId = "QuestReroll", Slot = 3 })
			-- (2026-11-04, Missions build) each kind's whole slot range; the server checks done / claimed
			accepts("RequestClaimMission", { Kind = "Daily", Slot = 1 })
			accepts("RequestClaimMission", { Kind = "Daily", Slot = 6 })
			accepts("RequestClaimMission", { Kind = "Special", Slot = 2 })
			accepts("RequestClaimMission", { Kind = "Tier", Slot = 19 })
			accepts("RequestMissionsReset", { Day = 20761 })
			accepts("RequestMissionsReset", { Day = 0 })
			-- (2026-11-11, FinalInventory pages build) a title id or "" (take the worn one off); TitleService checks the rest
			accepts("RequestEquipTitle", { TitleId = "GoldVolt" })
			accepts("RequestEquipTitle", { TitleId = "" })
			accepts("RequestEquipTitle", { TitleId = "QaNoSuchTitle" })
		end)

		t.it("rejects out-of-range, fractional, missing, extra and oversized fields", function()
			rejects("RequestDeploy", { LoadoutIndex = 0 })
			rejects("RequestDeploy", { LoadoutIndex = 5 })
			rejects("RequestDeploy", { LoadoutIndex = 1.5 })
			rejects("RequestDeploy", { LoadoutIndex = 0 / 0 })
			rejects("RequestDeploy", { Team = 1 })
			rejects("RequestMapVote", {})
			rejects("RequestMapVote", { MapId = "" })
			rejects("RequestMapVote", { MapId = string.rep("A", 65) })
			rejects("RequestMapVote", { MapId = 7 })
			-- (map voting 2026-10-22) exactly one of OptionId / MapId, each 1-64 bytes of UTF-8, nothing else
			rejects("RequestMapVote", { OptionId = "" })
			rejects("RequestMapVote", { OptionId = string.rep("A", 65) })
			rejects("RequestMapVote", { OptionId = 7 })
			rejects("RequestMapVote", { OptionId = "\255\254" })
			rejects("RequestMapVote", { OptionId = "TidewaterPlaza:TeamDeathmatch", MapId = "TidewaterPlaza" })
			rejects("RequestMapVote", { OptionId = "TidewaterPlaza:TeamDeathmatch", ModeId = "TeamDeathmatch" })
			rejects("RequestMapVote", { "TidewaterPlaza:TeamDeathmatch" })
			rejects("RequestMapVote", "TidewaterPlaza:TeamDeathmatch")
			rejects("RequestMapVote", nil)
			rejects("RequestSwitchSlot", { Seq = 1, Slot = 4, ClientTime = 0 })
			rejects("RequestSwitchSlot", { Seq = 1, Slot = 0, ClientTime = 0 })
			rejects("RequestSwitchSlot", { Seq = -1, Slot = 1, ClientTime = 0 })
			rejects("RequestSwitchSlot", { Seq = 1, Slot = 1, ClientTime = math.huge })
			rejects("RequestReload", { Seq = 1, Slot = 1 })
			local bad = saveLoadout()
			bad.Index = 9
			rejects("RequestSaveLoadout", bad)
			local missing = saveLoadout()
			missing.Special = nil
			rejects("RequestSaveLoadout", missing)
			local badSkins = saveLoadout()
			badSkins.Skins = { Melee = "X" }
			rejects("RequestSaveLoadout", badSkins)
			rejects("RequestSelectLoadout", { Index = "1" })
			rejects("RequestPurchaseItem", { ItemId = "InkAK", Price = 0 })
			rejects("RequestPurchaseItem", { SkinId = "InkAK_Dark" })
			rejects("RequestPurchaseItem", { ItemId = "\255\254" })
			-- (weapons screen build)
			rejects("RequestSetPassives", { ItemId = "InkAK" })
			rejects("RequestSetPassives", { Passives = {} })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = "QuickMag" })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = { 5 } })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = { "" } })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = { a = "QuickMag" } })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = { "A", "B", "C", "D", "E", "F", "G", "H", "I" } })
			rejects("RequestSetPassives", { ItemId = string.rep("A", 65), Passives = {} })
			rejects("RequestSetPassives", { ItemId = "InkAK", Passives = {}, Slot = 1 })
			rejects("RequestMarkSeen", {})
			rejects("RequestMarkSeen", { Keys = "Skin:InkAK_Koi" })
			rejects("RequestMarkSeen", { Keys = { "" } })
			rejects("RequestMarkSeen", { Keys = { string.rep("x", 65) } })
			rejects("RequestMarkSeen", { Keys = { 7 } })
			local tooMany: { string } = {}
			for index = 1, 33 do
				table.insert(tooMany, "Skin:K" .. index)
			end
			rejects("RequestMarkSeen", { Keys = tooMany })
			-- (Inventory build)
			rejects("RequestOpenCrate", { CrateId = "StreetPaint" })
			rejects("RequestOpenCrate", { Count = 1 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 0 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 11 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 2.5 })
			rejects("RequestOpenCrate", { CrateId = "", Count = 1 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 1, Lead = 0 })
			rejects("RequestUseItem", {})
			rejects("RequestUseItem", { ItemId = string.rep("A", 65) })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 0 })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 4 })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 1.5 })
			rejects("RequestUseItem", { ItemId = "XpBoost", Count = 2 })
			-- (2026-11-04, Missions build)
			rejects("RequestClaimMission", {})
			rejects("RequestClaimMission", { Kind = "Daily" })
			rejects("RequestClaimMission", { Slot = 1 })
			rejects("RequestClaimMission", { Kind = "Weekly", Slot = 1 })
			rejects("RequestClaimMission", { Kind = "Daily", Slot = 0 })
			rejects("RequestClaimMission", { Kind = "Daily", Slot = 7 })
			rejects("RequestClaimMission", { Kind = "Special", Slot = 3 })
			rejects("RequestClaimMission", { Kind = "Tier", Slot = 20 })
			rejects("RequestClaimMission", { Kind = "Daily", Slot = 1.5 })
			rejects("RequestClaimMission", { Kind = "Daily", Slot = 0 / 0 })
			rejects("RequestClaimMission", { Kind = "Daily", Slot = 1, Coins = 999 })
			rejects("RequestMissionsReset", {})
			rejects("RequestMissionsReset", { Day = -1 })
			rejects("RequestMissionsReset", { Day = 1.5 })
			rejects("RequestMissionsReset", { Day = "20761" })
			rejects("RequestMissionsReset", { Day = 20761, Slots = { 1 } })
			-- (2026-11-11, FinalInventory pages build)
			rejects("RequestEquipTitle", {})
			rejects("RequestEquipTitle", { TitleId = 7 })
			rejects("RequestEquipTitle", { TitleId = string.rep("A", 65) })
			rejects("RequestEquipTitle", { TitleId = "\255\254" })
			rejects("RequestEquipTitle", { TitleId = "GoldVolt", Slot = 1 })
		end)
	end)

	t.describe("RotationConfig", function()
		t.it("has the skeleton values of WAVE_H §4.1 and is frozen", function()
			t.expect(RotationConfig.Enabled).toBe(true)
			t.expect(RotationConfig.VoteDuration).toBe(10)
			t.expect(RotationConfig.VoteOptions).toBe(3)
			t.expect(RotationConfig.VoteEarlyLock).toBe(1.5) -- (Chat 39) the reveal's read time (the early lock's delay when on)
			t.expect(RotationConfig.VoteLockWhenAllVoted).toBe(false) -- (2026-10-11, user request) the vote always runs its full time
			t.expect(RotationConfig.MinTeamSize).toBe(5) -- 5 v 5 bots (user decision 2026-10-04, was 8)
			t.expect(RotationConfig.MaxPlayers >= 2 * RotationConfig.MinTeamSize).toBe(true)
			t.expect(RotationConfig.ResultsDuration > 0).toBe(true)
			t.expect(RotationConfig.Modes.TeamDeathmatch.Duration).toBe(600)
			t.expect(RotationConfig.Modes.TeamDeathmatch.ScoreLimit).toBe(100) -- team splats (user decisions 2026-10-04: 500, then 250, then 100)
			t.expect(RotationConfig.Modes.CaptureTheFlag.Duration).toBe(600)
			t.expect(RotationConfig.Modes.CaptureTheFlag.ScoreLimit).toBe(10)
			t.expect(#RotationConfig.Maps >= 1).toBe(true)
			for _, map in RotationConfig.Maps do
				t.expect(#map.MapId > 0).toBe(true)
				for _, modeId in map.Modes do
					t.expect(RotationConfig.Modes[modeId]).never.toBeNil()
				end
			end
			t.expect(table.isfrozen(RotationConfig)).toBe(true)
			t.expect(table.isfrozen(RotationConfig.Maps[1])).toBe(true)
		end)

		t.it("(map voting 2026-10-22) the vote's cards are modes on maps: CTF · TDM · FFA, REPLAY on, FreeForAll as the arcade's", function()
			local config = RotationConfig :: any
			t.expect(config.VoteModes).toEqual({ "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }) -- D2 / D18, the order drawn
			t.expect(config.VoteReplay).toBe(true) -- D5: the mode just played keeps its map (REPLAY!)
			t.expect(table.isfrozen(config.VoteModes)).toBe(true)
			-- D3: FreeForAll joins the rotation with the arcade FFA's rules (FreeForAllMode's 5:00 / 15 splats) and lobby size
			t.expect(config.Modes.FreeForAll).toEqual({ Duration = 300, ScoreLimit = 15, MinPlayers = 8 })
			-- every vote mode has its settings and a rotation map listing it (else its card drops out)
			for _, modeId in config.VoteModes do
				t.expect(config.Modes[modeId]).never.toBeNil()
				local listed = false
				for _, map in RotationConfig.Maps do
					listed = listed or table.find(map.Modes, modeId) ~= nil
				end
				t.expect(listed).toBe(true)
			end
			-- (2026-11-07, user request) FreeForAll is on TestingMap only (was every rotation map)
			for _, map in RotationConfig.Maps do
				local hostsFfa = table.find(map.Modes, "FreeForAll") ~= nil
				t.expect(hostsFfa).toBe(map.MapId == "TestingMap")
			end
		end)
	end)

	t.describe("Keys", function()
		t.it("adds the wave H attributes, instance names, screen names and designer attributes", function()
			local combatant = Keys.CombatantAttributes :: any
			for _, key in {
				"AvatarUserId",
				"ActiveSlot",
				"Ammo",
				"MagSize",
				"Reloading",
				"ReloadEndsAt",
				"WeaponPrimary",
				"WeaponSecondary",
				"WeaponUtility",
				"SkinPrimary",
				"SkinSecondary",
				"SkinUtility",
				"HP",
				"MaxHP",
				"Kills",
				"Deaths",
				"Assists",
			} do
				t.expect(combatant[key]).toBe(key)
			end
			t.expect((Keys.PlayerAttributes :: any).Deployed).toBe("Deployed")
			t.expect((Keys.PlayerAttributes :: any).LoadoutIndex).toBe("LoadoutIndex")
			t.expect(Keys.Instances.StarterUi).toBe("UI")
			t.expect(Keys.Instances.UiTemplates).toBe("UITemplates")
			local screens = 0
			for key, value in Keys.UiScreens :: { [string]: string } do
				screens += 1
				t.expect(value).toBe(key)
			end
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,
			-- SettingsScreen; (2026-10-11) + QuestCompletedScreen; (2026-10-13) WeaponsScreen replaces LoadoutScreen +
			-- LoadoutEditScreen; (2026-10-13, Inventory build) + InventoryScreen
			-- (2026-10-13, reference/equip_frame) + EquipScreen
			-- (2026-10-19, reference/lobby_hud_new) + GamemodesScreen, PassScreen
			-- (2026-10-20, reference/matchmaking/build) + MatchmakingScreen (the search banner)
			-- (2026-10-29, reference/lobby_minimal/build) + CrateOpenScreen
			-- (2026-11-08, reference/party_ui/build) + PartyScreen
			-- (2026-11-11, reference/update_list/build) + UpdateListScreen
			t.expect(screens).toBe(27)
			t.expect(Keys.UiAttributes.BaseThickness).toBe("BaseThickness")
		end)
	end)

	t.describe("UiTemplateService (detached folders)", function()
		local function authoredTree(): (Folder, Folder)
			local starter = Instance.new("Folder")
			local ui = Instance.new("Folder")
			ui.Name = Keys.Instances.StarterUi
			ui.Parent = starter
			for _, name in { "LobbyScreen", "JudgingScreen" } do
				local gui = Instance.new("ScreenGui")
				gui.Name = name
				gui.Parent = ui
				local scaler = Instance.new("LocalScript")
				scaler.Name = "Scaler"
				scaler.Parent = gui
			end
			local module = Instance.new("ModuleScript")
			module.Name = "BigText"
			module.Parent = ui:FindFirstChild("JudgingScreen")
			local binder = Instance.new("Script")
			binder.Parent = ui:FindFirstChild("JudgingScreen")
			return starter, ui
		end

		t.it("moves StarterGui.UI to UITemplates without runnable scripts (modules kept)", function()
			local starter, ui = authoredTree()
			local replicated = Instance.new("Folder")
			local report = UiTemplateService.Relocate(starter, replicated)
			t.expect(report.Moved).toBe(true)
			t.expect(report.Folder).toBe(ui)
			t.expect(report.Screens).toBe(2)
			t.expect(report.ScriptsRemoved).toBe(3)
			t.expect(starter:FindFirstChild(Keys.Instances.StarterUi)).toBeNil()
			t.expect(ui.Parent).toBe(replicated)
			t.expect(ui.Name).toBe(Keys.Instances.UiTemplates)
			local judging = ui:FindFirstChild("JudgingScreen") :: Instance
			t.expect(judging:FindFirstChild("BigText")).never.toBeNil()
			for _, item in ui:GetDescendants() do
				t.expect(item:IsA("BaseScript")).toBe(false)
			end
			-- a second boot finds nothing to move
			local again = UiTemplateService.Relocate(starter, replicated)
			t.expect(again.Moved).toBe(false)
			t.expect(again.Folder).toBe(ui)
			t.expect(again.Screens).toBe(2)
			starter:Destroy()
			replicated:Destroy()
		end)

		t.it("replaces a stale UITemplates folder and reports nothing without a source", function()
			local starter = authoredTree()
			local replicated = Instance.new("Folder")
			local stale = Instance.new("Folder")
			stale.Name = Keys.Instances.UiTemplates
			stale.Parent = replicated
			UiTemplateService.Relocate(starter, replicated)
			t.expect(stale.Parent).toBeNil()
			t.expect(#replicated:GetChildren()).toBe(1)
			local empty = UiTemplateService.Relocate(Instance.new("Folder"), Instance.new("Folder"))
			t.expect(empty.Moved).toBe(false)
			t.expect(empty.Folder).toBeNil()
			t.expect(empty.Screens).toBe(0)
			t.expect(function()
				UiTemplateService.Relocate(nil :: any, replicated)
			end).toThrow("must be Instances")
			starter:Destroy()
			replicated:Destroy()
		end)

		-- (2026-11-06, live audit #4: reference/live_audit_2026-11-06/fixes/ui_join) the parked copies (Drafts, ~15,400
		-- instances) stay on the server: every client used to download them on every join and teleport
		t.it("(2026-11-06) parks Drafts in draftsParent.UITemplateDrafts, never in the replicated folder", function()
			t.expect(UiTemplateService.DraftsName).toBe("Drafts")
			t.expect(UiTemplateService.DraftsHome).toBe("UITemplateDrafts")
			local starter, ui = authoredTree()
			local drafts = Instance.new("Folder")
			drafts.Name = UiTemplateService.DraftsName
			drafts.Parent = ui
			local parkedScreen = Instance.new("ScreenGui")
			parkedScreen.Name = "LobbyScreen_Old"
			parkedScreen.Parent = drafts
			local scaler = Instance.new("LocalScript")
			scaler.Parent = parkedScreen
			local replicated = Instance.new("Folder")
			local server = Instance.new("Folder")
			local stale = Instance.new("Folder")
			stale.Name = UiTemplateService.DraftsHome
			stale.Parent = server
			local report = UiTemplateService.Relocate(starter, replicated, server)
			t.expect(report.Moved).toBe(true)
			t.expect(report.Folder).toBe(ui)
			t.expect(report.Screens).toBe(2)
			t.expect(report.ScriptsRemoved).toBe(4) -- the parked screen's script too
			t.expect(ui:FindFirstChild(UiTemplateService.DraftsName)).toBeNil()
			t.expect(report.Drafts).toBe(drafts)
			t.expect(drafts.Parent).toBe(server)
			t.expect(drafts.Name).toBe(UiTemplateService.DraftsHome)
			t.expect(report.DraftsMoved).toBe(2) -- the folder and its screen
			t.expect(stale.Parent).toBeNil() -- an older parked folder is replaced
			t.expect(#server:GetChildren()).toBe(1)
			for _, item in ui:GetDescendants() do
				t.expect(item:IsDescendantOf(drafts)).toBe(false)
			end
			-- a second boot: nothing to move, the parked folder is reported
			local again = UiTemplateService.Relocate(starter, replicated, server)
			t.expect(again.Moved).toBe(false)
			t.expect(again.Drafts).toBe(drafts)
			t.expect(again.DraftsMoved).toBe(0)
			-- without draftsParent (the old call): Drafts stays in the folder
			local starter2, ui2 = authoredTree()
			local drafts2 = Instance.new("Folder")
			drafts2.Name = UiTemplateService.DraftsName
			drafts2.Parent = ui2
			local replicated2 = Instance.new("Folder")
			local plain = UiTemplateService.Relocate(starter2, replicated2)
			t.expect(plain.Moved).toBe(true)
			t.expect(plain.Drafts).toBeNil()
			t.expect(plain.DraftsMoved).toBe(0)
			t.expect(drafts2.Parent).toBe(ui2)
			t.expect(function()
				UiTemplateService.Relocate(starter2, replicated2, "ServerStorage" :: any)
			end).toThrow("draftsParent")
			for _, item in { starter, replicated, server, starter2, replicated2 } do
				item:Destroy()
			end
		end)

		t.it("(2026-11-06) leaves the place's StarterGui.UI.Drafts alone in Edit (Relocate runs only at server boot)", function()
			local ui = game:GetService("StarterGui"):FindFirstChild(Keys.Instances.StarterUi)
			if ui == nil or ui:FindFirstChild(UiTemplateService.DraftsName) == nil then
				return -- a place without parked copies
			end
			t.expect(game:GetService("ServerStorage"):FindFirstChild(UiTemplateService.DraftsHome)).toBeNil()
		end)

		t.it("removes the UI folder copies a character spawn made in a PlayerGui", function()
			local playerGui = Instance.new("Folder")
			local copy = Instance.new("Folder")
			copy.Name = Keys.Instances.StarterUi
			copy.Parent = playerGui
			local hud = Instance.new("ScreenGui")
			hud.Name = "InkHud"
			hud.Parent = playerGui
			t.expect(UiTemplateService.RemoveCopies(playerGui)).toBe(1)
			t.expect(#playerGui:GetChildren()).toBe(1)
			playerGui:Destroy()
		end)
	end)
end
