--!strict
--[[
	Test support for the Data specs (not a spec): fake players, a fake clock, and ProfileManager /
	Inventory / Progression instances wired to a MockDataStore. Everything is synchronous: the fake
	Wait advances the clock instead of yielding, and Spawn runs the function immediately.
	Owner: Chat 20.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local MockDataStore = require(Services.DataService.MockDataStore)
local ProfileManager = require(Services.DataService.ProfileManager)
local DataConfig = require(Services.DataService.DataConfig)
local ItemExists = require(Services.DataService.ItemExists)
local Inventory = require(Services.InventoryService.Inventory)

export type FakePlayer = {
	UserId: number,
	Name: string,
	Kicked: { string },
	Kick: (self: FakePlayer, message: string?) -> (),
}

export type FakeClock = {
	Time: number,
	Waits: { number },
	Now: () -> number,
	Clock: () -> number,
	Wait: (seconds: number) -> (),
}

export type Harness = {
	Manager: ProfileManager.ProfileManager,
	Store: MockDataStore.MockDataStore,
	Clock: FakeClock,
	Loaded: { any },
	Changed: { any },
	Released: { any },
	Kicks: { { Player: any, Message: string } },
	Logs: { string },
}

local Support = {}

function Support.fakePlayer(userId: number, name: string?): any
	local player = {
		UserId = userId,
		Name = name or ("Player" .. tostring(userId)),
		Kicked = {},
	}
	function player.Kick(self: any, message: string?)
		table.insert(self.Kicked, message or "")
	end
	return player
end

function Support.fakeClock(start: number?): FakeClock
	local clock = {
		Time = start or 1000000,
		Waits = {},
	} :: any
	clock.Now = function()
		return math.floor(clock.Time)
	end
	clock.Clock = function()
		return clock.Time
	end
	clock.Wait = function(seconds: number)
		table.insert(clock.Waits, seconds)
		clock.Time += seconds
	end
	return clock :: FakeClock
end

-- A logger that records formatted lines (and never prints).
function Support.recordingLogger(lines: { string }): any
	local logger = {}
	local function record(level: string)
		return function(_self: any, format: string, ...: any)
			local ok, text = pcall(string.format, format, ...)
			table.insert(lines, level .. " " .. (if ok then text else format))
		end
	end
	logger.Debug = record("Debug")
	logger.Info = record("Info")
	logger.Warn = record("Warn")
	logger.Error = record("Error")
	return logger
end

-- DataConfig with overrides (unfrozen copy).
function Support.config(overrides: { [string]: any }?): any
	local copy = table.clone(DataConfig) :: any
	local extra: { [string]: any } = overrides or {}
	for key, value in extra do
		copy[key] = value
	end
	return copy
end

export type HarnessOptions = {
	Store: MockDataStore.MockDataStore?,
	Clock: FakeClock?,
	Config: { [string]: any }?,
	JobId: string?,
	IsStudio: boolean?,
}

-- A ProfileManager on a MockDataStore with a fake clock; records callbacks.
function Support.harness(options: HarnessOptions?): Harness
	local opts: HarnessOptions = options or {}
	local store = opts.Store or MockDataStore.new("Test")
	local clock = opts.Clock or Support.fakeClock()
	local ids = 0
	local harness = {
		Store = store,
		Clock = clock,
		Loaded = {},
		Changed = {},
		Released = {},
		Kicks = {},
		Logs = {},
	} :: any
	harness.Manager = ProfileManager.new({
		Store = store :: any,
		Config = Support.config(opts.Config),
		Now = clock.Now,
		Clock = clock.Clock,
		Wait = clock.Wait,
		Spawn = function(fn: () -> ())
			fn()
		end,
		NewId = function()
			ids += 1
			return string.format("%s-session-%d", opts.JobId or "job", ids)
		end,
		Kick = function(player: any, message: string)
			table.insert(harness.Kicks, { Player = player, Message = message })
		end,
		Log = Support.recordingLogger(harness.Logs),
		JobId = opts.JobId or "job-A",
		PlaceId = 1,
		IsStudio = opts.IsStudio == true,
		OnLoaded = function(player: any)
			table.insert(harness.Loaded, player)
		end,
		OnChanged = function(player: any)
			table.insert(harness.Changed, player)
		end,
		OnReleased = function(player: any)
			table.insert(harness.Released, player)
		end,
	})
	return harness :: Harness
end

-- The DataLike adapter Inventory/Progression expect, over a ProfileManager.
function Support.dataAdapter(manager: ProfileManager.ProfileManager, syncs: { any }?, saves: { any }?): any
	return {
		GetView = function(player: any)
			return manager:GetView(player)
		end,
		GetData = function(player: any): any
			return manager:GetData(player)
		end,
		Update = function(player: any, mutator: (any) -> ())
			return manager:Update(player, mutator)
		end,
		RequestSync = function(player: any)
			if syncs then
				table.insert(syncs, player)
			end
		end,
		RequestSave = function(player: any)
			if saves then
				table.insert(saves, player)
			end
			manager:RequestSave(player)
		end,
	}
end

-- (wave H) An ItemExists on `store` with the fake clock; Spawn runs at once, Wait advances the clock.
function Support.exists(
	store: any,
	clock: FakeClock,
	config: { [string]: any }?,
	onCountsChanged: (() -> ())?
): ItemExists.ItemExists
	local merged = table.clone(DataConfig.Exists) :: any
	merged.RetryAttempts = DataConfig.RetryAttempts
	merged.RetryBaseDelay = DataConfig.RetryBaseDelay
	merged.RetryMaxDelay = DataConfig.RetryMaxDelay
	local overrides: { [string]: any } = config or {}
	for key, value in overrides do
		merged[key] = value
	end
	return ItemExists.new({
		Store = store,
		Key = DataConfig.GlobalKey,
		Config = merged,
		Now = clock.Now,
		Clock = clock.Clock,
		Wait = clock.Wait,
		Spawn = function(fn: () -> ())
			fn()
		end,
		OnCountsChanged = onCountsChanged,
	})
end

export type InventoryEnv = {
	Server: Harness,
	Exists: ItemExists.ItemExists,
	Inventory: Inventory.Inventory,
	Syncs: { any },
	Saves: { any },
	Reports: { { Player: any, Category: string, Severity: string, Detail: string? } },
	Changes: { { Player: any, Loadout: any } },
	Notes: { { Player: any, Kind: string, Data: any } },
	Indices: { { Player: any, Index: number } },
}

-- (wave H) Future sellable skins for the skin plumbing specs (the real catalog has none today).
Support.FUTURE_SKINS = table.freeze({
	InkAK_Gold = { Id = "InkAK_Gold", ItemId = "InkAK", DisplayName = "Ink AK Gold", SortOrder = 1, Price = 900, Value = 900 },
	InkSniper_Gold = {
		Id = "InkSniper_Gold",
		ItemId = "InkSniper",
		DisplayName = "Ink Sniper Gold",
		SortOrder = 1,
		Price = 1200,
		Value = 1200,
	},
	InkPistol_Promo = { Id = "InkPistol_Promo", ItemId = "InkPistol", DisplayName = "Promo", SortOrder = 1, Price = 0, Value = 0 },
}) :: { [string]: any }

-- (wave H) A ProfileManager + ItemExists on one MockDataStore and an Inventory wired like InventoryService.
function Support.inventory(options: HarnessOptions?, skins: { [string]: any }?): InventoryEnv
	local server = Support.harness(options)
	local exists = Support.exists(server.Store, server.Clock)
	exists:SetStore(server.Store :: any)
	local env = {
		Server = server,
		Exists = exists,
		Syncs = {},
		Saves = {},
		Reports = {},
		Changes = {},
		Notes = {},
		Indices = {},
	} :: any
	env.Inventory = Inventory.new({
		Data = Support.dataAdapter(server.Manager, env.Syncs, env.Saves),
		GetExists = function(): any
			return exists
		end,
		Report = function(player: any, category: string, severity: string, detail: string?)
			table.insert(env.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
		end,
		OnLoadoutChanged = function(player: any, loadout: any)
			table.insert(env.Changes, { Player = player, Loadout = loadout })
		end,
		Notify = function(player: any, payload: any)
			table.insert(env.Notes, { Player = player, Kind = payload.Kind, Data = payload.Data })
		end,
		SetLoadoutIndex = function(player: any, index: number)
			table.insert(env.Indices, { Player = player, Index = index })
		end,
		Now = server.Clock.Now,
		Spawn = function(fn: () -> ())
			fn()
		end,
		ReserveTimeout = DataConfig.Exists.ReserveTimeout,
		Skins = skins :: any,
	})
	return env :: InventoryEnv
end

-- (wave H) Loads a player and runs the post-load sync (starter grants, numbering) like ProfileLoaded.
function Support.join(env: InventoryEnv, userId: number, name: string?): (any, ProfileManager.Profile)
	local player, profile = Support.load(env.Server, userId, name)
	env.Inventory:SyncUnlocks(player)
	return player, profile
end

-- (wave H) The copies of a stored profile as "key#serial" strings, sorted (compact assertions).
function Support.copies(data: any): { string }
	local list: { string } = {}
	for _, copy in data.Inventory.Items do
		table.insert(list, string.format("%s#%d", copy.SkinId or copy.ItemId, copy.Serial))
	end
	table.sort(list)
	return list
end

-- Loads a fake player's profile and returns (player, profile); errors when the load fails.
function Support.load(harness: Harness, userId: number, name: string?): (any, ProfileManager.Profile)
	local player = Support.fakePlayer(userId, name)
	local profile, reason = harness.Manager:LoadAsync(player)
	assert(profile ~= nil, "Support.load failed: " .. tostring(reason))
	return player, profile
end

-- Sets profile fields directly through the manager's mutation path.
function Support.set(harness: Harness, player: any, fields: { [string]: any })
	local ok, why = harness.Manager:Update(player, function(profile)
		for key, value in fields do
			profile[key] = value
		end
	end)
	assert(ok, "Support.set failed: " .. tostring(why))
end

return Support
