--!strict
-- Audit/Server (2026-11-13) Lows, money (L1):
--   server_meta#39 a season-track tier is marked claimed only when its item / crate can be added (an unknown kind or id, or
--     a player already at MaxOwned, is refused with nothing changed); the answer says what was really added
--   server_meta#33 a raise inside Inventory:Purchase's locked section (the serial counter, DataService:Update) releases the
--     purchase lock (the player got "Busy" until rejoin); the raise itself goes on as before
--   server_meta#32 CrateCore / ConsumableCore Give take 1..MaxGive per call, as their messages say
--   server_meta#35 only RewardPolicy.RewardedSources ("Queue") pay, an unknown or missing source never; results without a
--     valid MatchId grant nothing
--   server_meta#34 InventoryService:Owns (Arsenal.owns) answers a cosmetic with Ownership.owns: a title only when granted

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig) :: any
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig) :: any
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) :: any

local Services = ServerScriptService.Server.Services
local Arsenal = require(Services.InventoryService.Arsenal) :: any
local ConsumableCore = require(Services.ConsumableService.ConsumableCore) :: any
local CrateCore = require(Services.CrateService.CrateCore) :: any
local Gems = require(Services.DataService.Gems) :: any
local Inventory = require(Services.InventoryService.Inventory) :: any
local MissionsCore = require(Services.MissionsService.MissionsCore) :: any
local Ownership = require(Services.InventoryService.Ownership) :: any
local Progression = require(Services.ProgressionService.Progression) :: any
local RewardPolicy = require(Services.ProgressionService.RewardPolicy) :: any
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (the Missions spec's day)
local ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

-- One profile in memory, DataService-shaped (no schema checks): an Update keeps its copy only when the mutator returns.
local function memoryData(profile: any): any
	local data: any = { Profile = profile, Saves = 0 }
	function data.GetData(_player: any): any
		return deepCopy(data.Profile)
	end
	function data.Update(_player: any, mutator: (any) -> ()): (boolean, string?)
		local working = deepCopy(data.Profile)
		local ok, problem = pcall(mutator, working)
		if not ok then
			return false, "MutatorError: " .. tostring(problem)
		end
		data.Profile = working
		return true, nil
	end
	function data.RequestSave(_player: any)
		data.Saves += 1
	end
	return data
end

-- DataService/ItemExists' surface for Inventory: serials 1, 2, ...; TakeSerial raises while `broken.Take` is set.
local function serialCounter(broken: { [string]: boolean }): any
	local last = 0
	local counter: any = {}
	function counter.TakeSerial(_self: any, _key: string): number?
		if broken.Take then
			error("the serial counter raised (spec)")
		end
		last += 1
		return last
	end
	function counter.ReturnSerial(_self: any, _key: string, _serial: number) end
	function counter.Commit(_self: any, _key: string, _count: number?) end
	function counter.EnsureSerialsAsync(_self: any, _needs: any, _timeout: number?): boolean
		return true
	end
	return counter
end

-- The season track the claims use (the live Season, so the stored track stays): tier 1 one item, 2 five crates, 3 an
-- unknown reward kind, 4 an unknown item id.
local function trackConfig(): any
	local config = table.clone(MissionsConfig)
	config.Track = {
		Season = MissionsConfig.Track.Season,
		Tiers = 4,
		TierXp = 200,
		Rewards = {
			{ Kind = "Item", ItemId = "XpBoost", Amount = 1 },
			{ Kind = "Crate", ItemId = "StreetPaint", Amount = 5 },
			{ Kind = "Badge", ItemId = "QaNoSuchBadge", Amount = 1 },
			{ Kind = "Item", ItemId = "QaNoSuchItem", Amount = 1 },
		},
	}
	return config
end

-- MatchResults with one human row (combatant 1) and the given MatchId.
local function results(matchId: any): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "SpecArena",
		DurationPlayed = 180,
		Winner = ALPHA_WINS,
		Teams = { { TeamId = 1, Score = 0.6, TurfFraction = 0.6 }, { TeamId = 2, Score = 0.4, TurfFraction = 0.4 } },
		Combatants = {
			{ CombatantId = 1, TeamId = 1, Score = 0, Kills = 3, Deaths = 1, Assists = 0, TurfPoints = 500, Medals = {} },
		},
	}
end

return function(t: TestKit.Context)
	t.describe("Lows: money (L1)", function()
		t.it("server_meta#39: a tier whose item can't be added is refused, unmarked; a claim reports what was really added", function()
			local server = Support.harness()
			local core = MissionsCore.new({
				Data = Support.dataAdapter(server.Manager, nil, {}),
				Now = function(): number
					return DAY0 + 5 * 3600
				end,
				Rotation = function(): any
					return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
				end,
				Gems = { check = Gems.check, add = Gems.add },
				Config = trackConfig(),
				MaxOwnedItems = 500,
				CurrencyMax = ProgressionConfig.CurrencyMax,
			})
			local player = Support.load(server, 3901)
			Support.set(server, player, {
				Consumables = { XpBoost = ConsumableConfig.MaxOwned },
				Crates = { StreetPaint = CrateConfig.MaxOwned - 2 },
			})
			assert(core:AddXp(player, 4 * 200))
			local function stored(): any
				return server.Manager:GetData(player)
			end
			-- already at MaxOwned: refused (Error), the tier stays claimable, nothing changed
			local ok, answer = core:Claim(player, "Tier", 1)
			t.expect(ok).toBe(false)
			t.expect(answer.Reason).toBe("Error")
			t.expect(stored().Missions.Track.Claimed).toEqual({})
			t.expect(stored().Consumables.XpBoost).toBe(ConsumableConfig.MaxOwned)
			-- with room the same tier pays its item
			Support.set(server, player, { Consumables = { XpBoost = ConsumableConfig.MaxOwned - 1 } })
			ok, answer = core:Claim(player, "Tier", 1)
			t.expect(ok).toBe(true)
			t.expect(answer.ItemId).toBe("XpBoost")
			t.expect(answer.Amount).toBe(1)
			t.expect(stored().Consumables.XpBoost).toBe(ConsumableConfig.MaxOwned)
			-- five crates with room for two: two are added and the answer says 2 (it said 5)
			ok, answer = core:Claim(player, "Tier", 2)
			t.expect(ok).toBe(true)
			t.expect(answer.ItemId).toBe("StreetPaint")
			t.expect(answer.Amount).toBe(2)
			t.expect(stored().Crates.StreetPaint).toBe(CrateConfig.MaxOwned)
			-- an unknown reward kind or item id: refused, the tier unmarked (it was marked claimed and paid nothing)
			for _, tier in { 3, 4 } do
				local claimed, refusal = core:Claim(player, "Tier", tier)
				t.expect(claimed).toBe(false)
				t.expect(refusal.Reason).toBe("Error")
			end
			t.expect(stored().Missions.Track.Claimed).toEqual({ 1, 2 })
		end)

		t.it("server_meta#33: a raise inside the locked purchase still releases the lock (it answered Busy until rejoin)", function()
			local server = Support.harness()
			local broken: { [string]: boolean } = { Take = false, Update = false }
			local data = Support.dataAdapter(server.Manager, nil, {})
			local update = data.Update
			data.Update = function(player: any, mutator: (any) -> ()): (boolean, string?)
				if broken.Update then
					error("DataService:Update raised (spec)")
				end
				return update(player, mutator)
			end
			local counter = serialCounter(broken)
			local inventory = Inventory.new({
				Data = data,
				GetExists = function(): any
					return counter
				end,
				Now = server.Clock.Now,
				Spawn = function(fn: () -> ())
					fn()
				end,
				ReserveTimeout = 1,
			})
			local player = Support.load(server, 3301)
			Support.set(server, player, { Currency = 20000 })
			local function buy(itemId: string): boolean
				return (pcall(function()
					return inventory:Purchase(player, itemId)
				end))
			end
			broken.Take = true
			t.expect(buy("InkSniper")).toBe(false) -- the serial counter raised: passed on, as before
			broken.Take = false
			broken.Update = true
			t.expect(buy("InkShotgun")).toBe(false) -- DataService:Update raised: the same
			broken.Update = false
			t.expect(server.Manager:GetData(player).Currency).toBe(20000) -- nothing was spent
			local ok, reason = inventory:Purchase(player, "InkSniper")
			t.expect(reason).toBeNil() -- it was "Busy" until rejoin
			t.expect(ok).toBe(true)
			t.expect(inventory:Owns(player, "InkSniper")).toBe(true)
			t.expect(server.Manager:GetData(player).Currency).toBe(20000 - ItemCatalog.Items.InkSniper.Arsenal.Price)
		end)

		t.it("server_meta#32: Give takes 1..MaxGive per call (crates and consumables), as the messages say", function()
			local player = { UserId = 3201, Name = "Gifted" }
			local crateData = memoryData({ Crates = { StreetPaint = 0 } })
			local crates = CrateCore.new({ Data = crateData })
			t.expect(CrateCore.Messages.GiveCount).toBe(string.format("Give 1 to %d crates", CrateConfig.MaxGive))
			for _, bad in { 0, CrateConfig.MaxGive + 1, math.huge } do
				t.expect({ crates:Give(player, "StreetPaint", bad) }).toEqual({ false, CrateCore.Messages.GiveCount })
			end
			t.expect({ crates:Give(player, "StreetPaint", CrateConfig.MaxGive) }).toEqual({ true, CrateConfig.MaxGive, CrateConfig.MaxGive })
			t.expect(crateData.Profile.Crates.StreetPaint).toBe(CrateConfig.MaxGive)
			local itemData = memoryData({ Consumables = { XpBoost = 0 } })
			local items = ConsumableCore.new({ Data = itemData })
			t.expect(ConsumableCore.Messages.GiveCount).toBe(string.format("Give 1 to %d", ConsumableConfig.MaxGive))
			for _, bad in { 0, ConsumableConfig.MaxGive + 1, math.huge } do
				t.expect({ items:Give(player, "XpBoost", bad) }).toEqual({ false, ConsumableCore.Messages.GiveCount })
			end
			t.expect({ items:Give(player, "XpBoost", ConsumableConfig.MaxGive) }).toEqual({ true, ConsumableConfig.MaxGive, ConsumableConfig.MaxGive })
			t.expect(itemData.Profile.Consumables.XpBoost).toBe(ConsumableConfig.MaxGive)
		end)

		t.it("server_meta#35: only a known rewarded source pays; an unknown or missing source never", function()
			t.expect(RewardPolicy.RewardedSources.Queue).toBe(true)
			t.expect(RewardPolicy.isUnrewardedSource("Queue")).toBe(false)
			for _, source in { "Custom", "Test", "Ranked", "" } do
				t.expect(RewardPolicy.isUnrewardedSource(source)).toBe(true)
			end
			t.expect(RewardPolicy.isUnrewardedSource(nil)).toBe(true) -- it was paid as "Queue"
			-- results without a Source: the running match's source when the ids match, else unknown (nothing)
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf({ MatchId = "m-1" }, "m-1", "Queue"))).toBe(false)
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf({ MatchId = "m-1" }, "m-2", "Queue"))).toBe(true)
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf({ MatchId = "m-1", Source = "Queue" }, nil, nil))).toBe(false)
		end)

		t.it("server_meta#35: results without a valid MatchId grant nothing; a valid one pays", function()
			local server = Support.harness()
			local logs: { string } = {}
			local player = Support.load(server, 3501)
			local progression = Progression.new({
				Data = Support.dataAdapter(server.Manager, nil, {}),
				ResolvePlayer = function(combatantId: number): any
					return if combatantId == 1 then player else nil
				end,
				Log = Support.recordingLogger(logs),
			})
			local before = server.Manager:GetData(player)
			t.expect(progression:GrantMatchRewards(results(nil))).toEqual({})
			for _, bad in { "", 42, string.rep("m", ProgressionConfig.MatchIdMaxLength + 1) } do
				t.expect(progression:GrantMatchRewards(results(bad))).toEqual({})
			end
			local after = server.Manager:GetData(player)
			t.expect(after.Currency).toBe(before.Currency)
			t.expect(after.TotalXp).toBe(before.TotalXp)
			t.expect(after.Stats.Matches).toBe(before.Stats.Matches)
			local said = 0
			for _, line in logs do
				if string.find(line, "without a valid MatchId", 1, true) ~= nil then
					said += 1
				end
			end
			t.expect(said).toBe(4)
			t.expect(#progression:GrantMatchRewards(results("m-valid"))).toBe(1)
			t.expect(server.Manager:GetData(player).Stats.Matches).toBe(before.Stats.Matches + 1)
		end)

		t.it("server_meta#34: InventoryService:Owns (Arsenal.owns) answers a cosmetic with Ownership's rule: titles only when granted", function()
			local profile = {
				Level = ProgressionConfig.Level.Max,
				OwnedWeapons = {},
				OwnedCosmetics = {},
				Inventory = { Items = {}, NextId = 1 },
			}
			for id, item in ItemCatalog.Items do
				if item.Kind == "Cosmetic" then
					t.expect(Arsenal.owns(profile, id)).toBe(Ownership.owns(profile, id))
				end
			end
			for _, entry in TitleConfig.List do
				t.expect(Arsenal.owns(profile, entry.Id)).toBe(false)
			end
			-- the answer IS Ownership's: while Ownership says an ungranted title is owned, so does Arsenal.owns
			local real = Ownership.owns
			local asked: { string } = {}
			Ownership.owns = function(state: any, id: any, catalog: any): boolean
				table.insert(asked, tostring(id))
				return id == "FreshInk" or real(state, id, catalog)
			end
			local ran, answer = pcall(Arsenal.owns, profile, "FreshInk")
			Ownership.owns = real
			t.expect(ran).toBe(true)
			t.expect(answer).toBe(true)
			t.expect(asked).toEqual({ "FreshInk" })
		end)
	end)
end
