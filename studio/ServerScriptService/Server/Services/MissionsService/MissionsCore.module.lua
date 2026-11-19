--!strict
--[[
	MissionsService/MissionsCore — the Missions rules on the server over injected dependencies, so specs run them on Data
	.Support's ProfileManager (MockDataStore, fake clock, fake players) (Missions build, ms-systems, 2026-11-04;
	reference/missions/build/CONTRACT.md §3-§4; PLAN.md D2 D3 D4 D5 D7 D8). MissionsService wires it to DataService,
	QuestService, Net and the clock. Nothing here yields.

	  MissionsCore.new(deps) -> Core
	    deps.Data       { GetData(player) -> profile copy?, Update(player, mutator) -> (ok, why?), RequestSave(player) }
	    deps.Now?       () -> unix seconds (default os.time; MissionsService:SetClock)
	    deps.Rotation?  () -> { Modes = { [modeId]: true }, JumpPads: boolean } (what the rotation hosts: the draw's Requires)
	    deps.Gems       DataService/Gems: { check(profile, amount) -> (ok, why?), add(profile, amount) -> (ok, why?) }
	    deps.Fire?      (player, payload) -> ()   Notify to one player
	    deps.Config?    MissionsConfig (specs pass a copy)
	    deps.Log?       a Log logger
	    deps.MaxOwnedItems? / deps.CurrencyMax?   DataConfig.MaxOwnedItems / ProgressionConfig.CurrencyMax
	    deps.OnCompleted? (player, slot index, slot copy) -> ()   a daily slot reached its target (once)
	    deps.OnClaimed?   (player, ClaimResult) -> ()              a claim paid
	Every write is ONE deps.Data.Update that first prepares the field (Shared/Missions/MissionsRules.prepare: the first
	draw, the 00:00 UTC rollover, swaps and top-ups), then does its own change; the stored field is cached after each write
	(a counting batch no open slot needs skips the Update).
	(audit 2026-11-13, round 4: server_meta#40) MissionsConfig.AutoPayAtRollover (default false, D3): when on,
	that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).
	(audit 2026-11-13, round 5: shared#43) MissionsConfig.PayTiersAtNewSeason (default false): when on, that same Update
	then pays the reached, unclaimed tiers of a track a new Track.Season replaces (_payAtNewSeason; the old season's
	list from MissionsConfig.PastTracks).

	  core:Ensure(player) -> (ok, why?)             draw / roll over / top up now when needed (no write otherwise)
	  core:Feed(player, events) -> { number }       count QuestMatch events (QuestService.Events: the same events, after
	                                                the same round / player / admin checks as the weekly quests) on the
	                                                open daily slots; a slot reaching its target gets DoneAt and the
	                                                player a Notify MissionComplete (nothing is paid: D3)
	  core:Claim(player, kind, slot) -> (ok, ClaimResult)    RequestClaimMission, in ONE Update: the claimed mark + coins
	                                                + Gems.add + track XP + the tier's item / crate / title. Refusals
	                                                (nothing paid): Disabled | NotLoaded | BadSlot | NotDone | AlreadyClaimed
	                                                | Error. A repeat answers AlreadyClaimed (idempotent).
	  core:Reset(player, day?) -> (ok, ResetResult)  RequestMissionsReset (D4): once a UTC day, the unfinished, unclaimed
	                                                daily slots are redrawn. Refusals: Disabled | NotLoaded | Stale (day is
	                                                not today) | AlreadyUsed | NothingToReset | NoReplacement | Error
	  core:HandleClaimRequest(player, payload) / core:HandleResetRequest(player, payload)
	                                                the request + its Notify answer (MissionClaimResult / MissionsResetResult;
	                                                Text = the refusal line, "" on success)
	  core:Get(player) -> stored copy?   core:View(player) -> MissionsView?   core:Forget(player)   core:State()
	  Admin / dev (Studio DevBridge, the `missions` command; no request reaches these):
	  core:SetProgress(player, slot, n) / core:Complete(player, slot) / core:AddXp(player, n) / core:NewDay(player) /
	  core:ResetUse(player) -> (ok, why?)
	ClaimResult = { Ok, Reason?, Kind, Slot, Coins, Gems, Xp, ItemId?, Amount?, Duplicate? } (Coins / Gems = what was paid;
	Xp = the track XP it added; ItemId / Amount = the tier's item, crate or title; Duplicate = a title already owned, paid
	as MissionsConfig.DuplicateTitleCoins). ResetResult = { Ok, Reason?, Slots = { redrawn slot numbers } }.
	Owner: Missions build, ms-systems (2026-11-04).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsDay = require(ReplicatedStorage.Shared.Missions.MissionsDay)
local MissionsRules = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsTrack = require(ReplicatedStorage.Shared.Missions.MissionsTrack)
local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)

export type ClaimResult = {
	Ok: boolean,
	Reason: string?,
	Kind: string?,
	Slot: number?,
	Coins: number,
	Gems: number,
	Xp: number,
	ItemId: string?,
	Amount: number?,
	Duplicate: boolean?,
}

export type ResetResult = { Ok: boolean, Reason: string?, Slots: { number } }

export type Rotation = { Modes: { [string]: boolean }, JumpPads: boolean }

export type Deps = {
	Data: {
		GetData: (player: any) -> any,
		Update: (player: any, mutator: (profile: any) -> ()) -> (boolean, string?),
		RequestSave: (player: any) -> (),
	},
	Now: (() -> number)?,
	Rotation: (() -> Rotation)?,
	Gems: {
		check: (profile: any, amount: number) -> (boolean, string?),
		add: (profile: any, amount: number) -> (boolean, string?),
	},
	Fire: ((player: any, payload: any) -> ())?,
	Config: any?,
	Log: any?,
	MaxOwnedItems: number?,
	CurrencyMax: number?,
	OnCompleted: ((player: any, index: number, slot: any) -> ())?,
	OnClaimed: ((player: any, result: ClaimResult) -> ())?,
}

type CoreFields = {
	_deps: Deps,
	_config: any,
	_now: () -> number,
	_cache: { [any]: any }, -- player -> the stored Missions after the last write / read
	_stats: { Claims: number, Resets: number, Writes: number, Skipped: number },
}

local MissionsCore = {}
MissionsCore.__index = MissionsCore

export type Core = typeof(setmetatable({} :: CoreFields, MissionsCore))

MissionsCore.ClaimKind = "MissionClaimResult"
MissionsCore.ResetKind = "MissionsResetResult"
MissionsCore.CompleteKind = "MissionComplete"

local KINDS = { Daily = true, Special = true, Tier = true }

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

local function whole(value: any): number
	if type(value) == "number" and value == value and value > 0 and value ~= math.huge then
		return math.floor(value)
	end
	return 0
end

local function isWholeNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge and value == math.floor(value)
end

function MissionsCore.new(deps: Deps): Core
	assert(type(deps) == "table" and type(deps.Data) == "table", "MissionsCore.new: deps.Data is required")
	assert(type(deps.Gems) == "table", "MissionsCore.new: deps.Gems (DataService/Gems) is required")
	local fields: CoreFields = {
		_deps = deps,
		_config = deps.Config or MissionsConfig,
		_now = deps.Now or os.time,
		_cache = {},
		_stats = { Claims = 0, Resets = 0, Writes = 0, Skipped = 0 },
	}
	return setmetatable(fields, MissionsCore)
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

function MissionsCore._log(self: Core, warn: boolean, format: string, ...: any)
	local log = self._deps.Log
	if log ~= nil then
		if warn then
			log:Warn(format, ...)
		else
			log:Info(format, ...)
		end
	end
end

-- The draw's context: the profile's owned items (QuestTracker.contextOf's rule) and what the rotation hosts.
function MissionsCore._context(self: Core, profile: any): { Owned: { [string]: boolean }, Modes: { [string]: boolean }, JumpPads: boolean }
	local owned: { [string]: boolean } = {}
	local inventory = if type(profile) == "table" then profile.Inventory else nil
	if type(inventory) == "table" and type(inventory.Items) == "table" then
		for _, copy in inventory.Items do
			if type(copy) == "table" and type(copy.ItemId) == "string" then
				owned[copy.ItemId] = true
			end
		end
	end
	local modes: { [string]: boolean } = {}
	local pads = false
	local getRotation = self._deps.Rotation
	if getRotation ~= nil then
		local ok, rotation = pcall(getRotation)
		if ok and type(rotation) == "table" then
			if type(rotation.Modes) == "table" then
				for modeId, on in rotation.Modes do
					if on == true then
						modes[modeId] = true
					end
				end
			end
			pads = rotation.JumpPads == true
		end
	end
	return { Owned = owned, Modes = modes, JumpPads = pads }
end

function MissionsCore._fire(self: Core, player: any, payload: any)
	local fire = self._deps.Fire
	if fire ~= nil then
		local ok, problem = pcall(fire, player, payload)
		if not ok then
			self:_log(true, "Notify %s to %s failed: %s", tostring(payload.Kind), tostring(player and player.Name), tostring(problem))
		end
	end
end

function MissionsCore.message(self: Core, reason: string?): string
	if reason == nil then
		return ""
	end
	local messages = self._config.Messages
	return if type(messages) == "table" and type(messages[reason]) == "string" then messages[reason] else ""
end

--[[
	(audit 2026-11-13, round 4: server_meta#40) MissionsConfig.AutoPayAtRollover. Off (the default, the
	user's D3 pick: a daily pays when CLAIMED, never at completion): nothing, and a finished daily left unclaimed is
	lost at the rollover, as before. On: runs inside _write's one Update before MissionsRules.prepare, and only when
	that prepare rolls the stored day over (an earlier day; a stored day ahead of this server's clock is today and is
	never rolled): each daily the claim's own rule accepts (MissionsRules.check: finished, not claimed) is paid what
	that claim pays (its gems through Gems.add, MissionsRules.mark: Claimed + Xp.Daily on the track, its coins up to
	CurrencyMax) and listed in `paid`. An unfinished or claimed slot is never paid, and the redraw replaces the paid
	ones: nothing is paid twice. Never throws (that would block the rollover): a slot Gems refuses is left unpaid, as
	before, and logged.
]]
function MissionsCore._payAtRollover(self: Core, player: any, profile: any, now: number, paid: { string })
	local cfg = self._config
	local missions = profile.Missions
	if cfg.AutoPayAtRollover ~= true or type(missions) ~= "table" or type(missions.Daily) ~= "table" then
		return
	end
	local today = MissionsDay.dayOf(now, cfg)
	if type(missions.Track) ~= "table" or type(missions.Day) ~= "number" or missions.Day >= today then
		return -- not a rollover
	end
	for index = 1, #missions.Daily do
		local allowed, _, grant = MissionsRules.check(missions, profile.Quests, "Daily", index, now, cfg)
		if allowed and grant ~= nil then
			local added: boolean, problem: string? = true, nil
			if grant.Gems > 0 then
				-- the claim's Gems path; a refusal changes nothing (DataService/Gems)
				added, problem = self._deps.Gems.add(profile, grant.Gems)
			end
			if added then
				MissionsRules.mark(missions, "Daily", index, now, cfg) -- Claimed + Xp.Daily on the track, as a claim
				if grant.Coins > 0 then
					local cap = self._deps.CurrencyMax or 1e9
					profile.Currency = math.clamp(math.floor(profile.Currency + grant.Coins), 0, cap)
				end
				local line = "daily %d: +%d coins, +%d gems, +%d track XP"
				table.insert(paid, string.format(line, index, grant.Coins, grant.Gems, grant.Xp))
			else
				self:_log(
					true,
					"%s: the rollover left daily %d unpaid: Gems refused: %s",
					tostring(player and player.Name),
					index,
					tostring(problem)
				)
			end
		end
	end
end

--[[
	One write: prepare (the first draw, the rollover, swaps, top-ups), then body(profile, now). After a successful Update
	the stored field is cached. Returns (ok, why?).
	(audit 2026-11-13, round 4: server_meta#40) With AutoPayAtRollover on, the rollover's pay
	(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.
	(audit 2026-11-13, round 5: shared#43) With PayTiersAtNewSeason on, the new season's pay (_payAtNewSeason) comes next,
	the same way.
]]
function MissionsCore._write(self: Core, player: any, now: number, body: ((profile: any) -> ())?): (boolean, string?)
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		return false, "NotLoaded"
	end
	local context = self:_context(data)
	local snapshot: any = nil
	local userId = if type(player) ~= "nil" and type(player.UserId) == "number" then player.UserId else 0
	local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid
	local seasonPaid: { string } = {} -- (audit 2026-11-13, round 5: shared#43) what the new season paid
	local ok, why = self._deps.Data.Update(player, function(profile: any)
		table.clear(autoPaid)
		table.clear(seasonPaid)
		-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day
		self:_payAtRollover(player, profile, now, autoPaid)
		-- (audit 2026-11-13, round 5: shared#43) PayTiersAtNewSeason: before prepare replaces an earlier season's track,
		-- after the rollover's pay (whose track XP counts toward its tiers)
		self:_payAtNewSeason(player, profile, now, seasonPaid)
		MissionsRules.prepare(profile, userId, now, context, self._config)
		if body ~= nil then
			body(profile)
		end
		snapshot = deepCopy(profile.Missions)
	end)
	if not ok then
		return false, why
	end
	self._stats.Writes += 1
	self._cache[player] = snapshot
	if #autoPaid > 0 then
		-- (audit 2026-11-13, round 4: server_meta#40) paid at the rollover: saved soon, as a claim is
		self._deps.Data.RequestSave(player)
		self:_log(
			false,
			"%s (%s): the rollover paid finished, unclaimed dailies (AutoPayAtRollover): %s",
			tostring(player and player.Name),
			tostring(player and player.UserId),
			table.concat(autoPaid, "; ")
		)
	end
	if #seasonPaid > 0 then
		-- (audit 2026-11-13, round 5: shared#43) paid at the new season: saved soon, as a claim is
		self._deps.Data.RequestSave(player)
		self:_log(
			false,
			"%s (%s): the new season paid the old track's reached, unclaimed tiers (PayTiersAtNewSeason): %s",
			tostring(player and player.Name),
			tostring(player and player.UserId),
			table.concat(seasonPaid, "; ")
		)
	end
	return true, nil
end

------------------------------------------------------------------------------------------------
-- Draw and counting
------------------------------------------------------------------------------------------------

function MissionsCore.Ensure(self: Core, player: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		return false, "NotLoaded"
	end
	local now = self._now()
	if not MissionsRules.needsPrepare(data.Missions, now, self:_context(data), self._config) then
		self._cache[player] = deepCopy(data.Missions)
		return true, nil
	end
	return self:_write(player, now, nil)
end

function MissionsCore._announce(self: Core, player: any, index: number, slot: any, day: number)
	local onCompleted = self._deps.OnCompleted
	if onCompleted ~= nil then
		local ok, problem = pcall(onCompleted, player, index, deepCopy(slot))
		if not ok then
			self:_log(true, "mission completion handler failed: %s", tostring(problem))
		end
	end
	self:_fire(player, {
		Kind = MissionsCore.CompleteKind,
		Text = tostring(slot.Text),
		Data = {
			Kind = "Daily",
			Slot = index,
			Day = day,
			Title = string.upper(tostring(slot.Text)),
			Coins = whole(slot.Coins),
			Gems = whole(slot.Gems),
		},
	})
end

function MissionsCore.Feed(self: Core, player: any, events: { any }): { number }
	if self._config.Enabled ~= true or type(events) ~= "table" or #events == 0 then
		return {}
	end
	local now = self._now()
	local today = MissionsDay.dayOf(now, self._config)
	local cached = self._cache[player]
	if cached ~= nil and cached.Day == today and not MissionsRules.anyCounts(cached, events) then
		self._stats.Skipped += 1
		return {}
	end
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		return {}
	end
	local stored = data.Missions
	if type(stored) == "table" and stored.Day == today and not MissionsRules.anyCounts(stored, events) then
		self._cache[player] = deepCopy(stored)
		self._stats.Skipped += 1
		return {}
	end
	local done: { number } = {}
	local finished: { [number]: any } = {}
	local ok, why = self:_write(player, now, function(profile: any)
		table.clear(done)
		table.clear(finished)
		for _, index in MissionsRules.count(profile.Missions, events, now) do
			table.insert(done, index)
			finished[index] = deepCopy(profile.Missions.Daily[index])
		end
	end)
	if not ok then
		if why ~= "NotLoaded" and why ~= "Released" then
			self:_log(true, "%s: missions not counted: %s", tostring(player and player.Name), tostring(why))
		end
		return {}
	end
	if #done > 0 then
		self._deps.Data.RequestSave(player)
		for _, index in done do
			self:_announce(player, index, finished[index], today)
		end
	end
	return done
end

------------------------------------------------------------------------------------------------
-- CLAIM (D3)
------------------------------------------------------------------------------------------------

local function ownsTitle(profile: any, id: string): boolean
	return type(profile.OwnedCosmetics) == "table" and table.find(profile.OwnedCosmetics, id) ~= nil
end

--[[
	(audit 2026-11-13, round 5: shared#43) One tier of an old season's track, paid at the new season: Claim's rules for
	a "Tier" grant, mirrored (keep the two in step; the Audit/Server/SeasonTiers spec compares them). A title already
	owned (or no room for it, or not a title) pays DuplicateTitleCoins instead; a tier's item or crate that can't be
	added (unknown, or the player already at the most a player can own) and gems Gems refuses leave the tier unpaid
	with nothing changed. Then the claimed mark, the coins (up to CurrencyMax) and the item, crate or title. Inside the
	caller's Update. Returns (what was paid, nil) or (nil, why the tier was left unpaid).
]]
function MissionsCore._payTier(self: Core, profile: any, tier: number, grant: any, now: number, cfg: any): (string?, string?)
	local coins = grant.Coins
	local gems = grant.Gems
	local reward = grant.Reward
	local duplicate = false
	if reward ~= nil and reward.Kind == "Title" then
		local titleId = reward.ItemId :: string
		local cosmetics = profile.OwnedCosmetics
		local room = type(cosmetics) == "table" and #cosmetics < (self._deps.MaxOwnedItems or math.huge)
		if ownsTitle(profile, titleId) or not room or not TitleConfig.IsTitle(titleId) then
			duplicate = true
			coins += whole(cfg.DuplicateTitleCoins)
		end
	end
	-- the two grants that can refuse go first, so a refusal changes nothing
	if reward ~= nil and reward.Kind ~= "Title" and reward.Kind ~= "Coins" and reward.Kind ~= "Gems" then
		local rewardId = reward.ItemId
		local itemRoom = 0
		if reward.Kind == "Item" and ConsumableConfig.IsItem(rewardId) and type(profile.Consumables) == "table" then
			itemRoom = ConsumableConfig.MaxOwned - whole(profile.Consumables[rewardId])
		elseif reward.Kind == "Crate" and CrateConfig.IsCrate(rewardId) and type(profile.Crates) == "table" then
			itemRoom = CrateConfig.MaxOwned - whole(profile.Crates[rewardId])
		end
		if itemRoom <= 0 then
			local why = "its %s %s can't be added (unknown, or already at the most a player can own)"
			return nil, string.format(why, tostring(reward.Kind), tostring(rewardId))
		end
	end
	if gems > 0 then
		-- the claim's Gems path; a refusal changes nothing (DataService/Gems)
		local added, problem = self._deps.Gems.add(profile, gems)
		if not added then
			return nil, "Gems refused: " .. tostring(problem)
		end
	end
	-- everything below changes the profile; nothing below can refuse
	MissionsRules.mark(profile.Missions, "Tier", tier, now, cfg)
	if coins > 0 then
		local cap = self._deps.CurrencyMax or 1e9
		profile.Currency = math.clamp(math.floor(profile.Currency + coins), 0, cap)
	end
	local item = ""
	if reward ~= nil then
		local id = reward.ItemId
		local count = math.max(1, whole(reward.Amount))
		if reward.Kind == "Title" and not duplicate and type(id) == "string" then
			table.insert(profile.OwnedCosmetics, id)
			item = ", title " .. id
		elseif reward.Kind == "Item" and type(id) == "string" and type(profile.Consumables) == "table" then
			local have = whole(profile.Consumables[id])
			profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)
			item = string.format(", %s x%d", id, profile.Consumables[id] - have)
		elseif reward.Kind == "Crate" and type(id) == "string" and type(profile.Crates) == "table" then
			local have = whole(profile.Crates[id])
			profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)
			item = string.format(", %s x%d", id, profile.Crates[id] - have)
		end
	end
	local line = string.format("tier %d: +%d coins, +%d gems%s", tier, coins, gems, item)
	return if duplicate then line .. " (a title already owned)" else line, nil
end

--[[
	(audit 2026-11-13, round 5: shared#43) MissionsConfig.PayTiersAtNewSeason. Off (the default, today): nothing, and
	the tiers a track reached but never claimed are lost when a new Track.Season replaces it (MissionsRules.prepare).
	On: runs inside _write's one Update before MissionsRules.prepare, and only for a stored track of an EARLIER season
	(one of a later season, a player coming from a newer server, is never paid). That season's list must be kept in
	MissionsConfig.PastTracks[season] (its Tiers, TierXp and Rewards): a season not kept there, or a list
	MissionsTrack.validate refuses, pays nothing (logged). Each tier that list's claim rule accepts (MissionsRules.check
	on it: reached, not claimed) is paid what its claim pays (_payTier) and listed in `paid`; a tier left unpaid is
	logged. prepare then replaces the track, so nothing is paid twice. Never throws (that would block the new season).
]]
function MissionsCore._payAtNewSeason(self: Core, player: any, profile: any, now: number, paid: { string })
	local cfg = self._config
	local missions = profile.Missions
	if cfg.PayTiersAtNewSeason ~= true or type(missions) ~= "table" or type(missions.Track) ~= "table" then
		return
	end
	local track = missions.Track
	local season = track.Season
	if type(season) ~= "number" or season ~= season or season >= cfg.Track.Season then
		return -- not a new season (or a track from a newer server: never paid)
	end
	if whole(track.Xp) <= 0 or type(track.Claimed) ~= "table" or type(missions.Daily) ~= "table" then
		return -- no tier reached (or a broken track, which prepare replaces)
	end
	local name = tostring(player and player.Name)
	local kept = if type(cfg.PastTracks) == "table" then cfg.PastTracks[season] else nil
	if type(kept) ~= "table" or type(kept.Rewards) ~= "table" then
		local line = "%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): MissionsConfig.PastTracks[%s] is not kept"
		self:_log(true, line, name, tostring(season), tostring(season))
		return
	end
	local pastCfg: any = setmetatable({
		Track = { Season = season, Tiers = kept.Tiers, TierXp = kept.TierXp, Rewards = kept.Rewards },
	}, { __index = cfg })
	local checked, problems = pcall(MissionsTrack.validate, pastCfg)
	if not checked or #problems > 0 then
		local line = "%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): PastTracks[%s] is not a valid track: %s"
		local why = if checked then table.concat(problems, "; ") else tostring(problems)
		self:_log(true, line, name, tostring(season), tostring(season), why)
		return
	end
	for tier = 1, MissionsTrack.tierOf(track.Xp, pastCfg) do
		local allowed, _, grant = MissionsRules.check(missions, profile.Quests, "Tier", tier, now, pastCfg)
		if allowed and grant ~= nil then
			local ran, line, why = pcall(self._payTier, self, profile, tier, grant, now, pastCfg)
			if ran and line ~= nil then
				table.insert(paid, line)
			else
				local problem = if ran then why else line
				self:_log(true, "%s: the new season left season %s's tier %d unpaid: %s", name, tostring(season), tier, tostring(problem))
			end
		end
	end
end

function MissionsCore.Claim(self: Core, player: any, kind: any, slot: any): (boolean, ClaimResult)
	local cfg = self._config
	local result: ClaimResult = {
		Ok = false,
		Reason = nil,
		Kind = if type(kind) == "string" and KINDS[kind] then kind else nil,
		Slot = if isWholeNumber(slot) then slot else nil,
		Coins = 0,
		Gems = 0,
		Xp = 0,
	}
	if cfg.Enabled ~= true then
		result.Reason = "Disabled"
		return false, result
	end
	if result.Kind == nil or result.Slot == nil then
		result.Reason = "BadSlot"
		return false, result
	end
	local now = self._now()
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		result.Reason = "NotLoaded"
		return false, result
	end
	-- a refusal the stored field already shows answers without a write (spammed CLAIMs cost nothing)
	if not MissionsRules.needsPrepare(data.Missions, now, self:_context(data), cfg) then
		local allowed, reason = MissionsRules.check(data.Missions, data.Quests, kind, slot, now, cfg)
		if not allowed then
			result.Reason = reason or "Error"
			return false, result
		end
	end
	local refusal: string? = nil
	local paid: ClaimResult = table.clone(result)
	local ok, why = self:_write(player, now, function(profile: any)
		refusal = nil
		paid = table.clone(result)
		local allowed, reason, grant = MissionsRules.check(profile.Missions, profile.Quests, kind, slot, now, cfg)
		if not allowed or grant == nil then
			refusal = reason or "Error"
			return
		end
		local coins = grant.Coins
		local gems = grant.Gems
		local reward = grant.Reward
		local itemId: string? = nil
		local amount: number? = nil
		local duplicate = false
		if reward ~= nil and reward.Kind == "Title" then
			local titleId = reward.ItemId :: string
			local cosmetics = profile.OwnedCosmetics
			local room = type(cosmetics) == "table" and #cosmetics < (self._deps.MaxOwnedItems or math.huge)
			if ownsTitle(profile, titleId) or not room or not TitleConfig.IsTitle(titleId) then
				duplicate = true
				coins += whole(cfg.DuplicateTitleCoins)
			end
		end
		-- the one grant that can refuse goes first, so a refusal changes nothing (DataService/Gems)
		if gems > 0 then
			local can, gemReason = self._deps.Gems.check(profile, gems)
			if not can then
				self:_log(true, "%s: claim %s %s refused by Gems: %s", tostring(player and player.Name), tostring(kind), tostring(slot), tostring(gemReason))
				refusal = "Error"
				return
			end
		end
		-- (audit 2026-11-13, Lows: server_meta#39) a tier's item / crate is checked before anything is marked: an unknown
		-- kind or id, no item data or no room (the player already at MaxOwned) refuses with nothing changed (the tier was
		-- marked claimed, nothing was added and the answer still said +1); the grant below reports what was really added
		if reward ~= nil and reward.Kind ~= "Title" and reward.Kind ~= "Coins" and reward.Kind ~= "Gems" then
			local rewardId = reward.ItemId
			local itemRoom = 0
			if reward.Kind == "Item" and ConsumableConfig.IsItem(rewardId) and type(profile.Consumables) == "table" then
				itemRoom = ConsumableConfig.MaxOwned - whole(profile.Consumables[rewardId])
			elseif reward.Kind == "Crate" and CrateConfig.IsCrate(rewardId) and type(profile.Crates) == "table" then
				itemRoom = CrateConfig.MaxOwned - whole(profile.Crates[rewardId])
			end
			if itemRoom <= 0 then
				self:_log(
					true,
					"%s: claim %s %s refused: its %s %s can't be added (unknown, or already at the most a player can own)",
					tostring(player and player.Name),
					tostring(kind),
					tostring(slot),
					tostring(reward.Kind),
					tostring(rewardId)
				)
				refusal = "Error"
				return
			end
		end
		-- everything below changes the profile; nothing below can refuse
		MissionsRules.mark(profile.Missions, kind, slot, now, cfg)
		if coins > 0 then
			local cap = self._deps.CurrencyMax or 1e9
			profile.Currency = math.clamp(math.floor(profile.Currency + coins), 0, cap)
		end
		if gems > 0 then
			local added, gemProblem = self._deps.Gems.add(profile, gems)
			if not added then
				error("Gems.add refused after Gems.check: " .. tostring(gemProblem)) -- aborts the whole write
			end
		end
		if reward ~= nil then
			local id = reward.ItemId
			local count = math.max(1, whole(reward.Amount))
			if reward.Kind == "Title" and not duplicate and type(id) == "string" then
				table.insert(profile.OwnedCosmetics, id)
				itemId, amount = id, 1
			elseif reward.Kind == "Item" and type(id) == "string" and type(profile.Consumables) == "table" then
				local have = whole(profile.Consumables[id])
				profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)
				itemId, amount = id, profile.Consumables[id] - have -- (audit 2026-11-13, Lows: server_meta#39) what was really added
			elseif reward.Kind == "Crate" and type(id) == "string" and type(profile.Crates) == "table" then
				local have = whole(profile.Crates[id])
				profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)
				itemId, amount = id, profile.Crates[id] - have -- (audit 2026-11-13, Lows: server_meta#39) what was really added
			end
		end
		paid.Ok = true
		paid.Coins = coins
		paid.Gems = gems
		paid.Xp = grant.Xp
		paid.ItemId = itemId
		paid.Amount = amount
		paid.Duplicate = if duplicate then true else nil
	end)
	if not ok then
		result.Reason = if why == "NotLoaded" then "NotLoaded" else "Error"
		if why ~= "NotLoaded" then
			self:_log(true, "%s: claim %s %s failed: %s", tostring(player and player.Name), tostring(kind), tostring(slot), tostring(why))
		end
		return false, result
	end
	if refusal ~= nil then
		result.Reason = refusal
		return false, result
	end
	self._stats.Claims += 1
	self._deps.Data.RequestSave(player)
	self:_log(
		false,
		"%s (%s): claimed %s %d: +%d coins, +%d gems, +%d track XP%s",
		tostring(player and player.Name),
		tostring(player and player.UserId),
		tostring(kind),
		slot,
		paid.Coins,
		paid.Gems,
		paid.Xp,
		if paid.ItemId ~= nil then string.format(", %s x%d", tostring(paid.ItemId), paid.Amount or 1) else ""
	)
	local onClaimed = self._deps.OnClaimed
	if onClaimed ~= nil then
		local fine, problem = pcall(onClaimed, player, table.clone(paid))
		if not fine then
			self:_log(true, "mission claim handler failed: %s", tostring(problem))
		end
	end
	return true, paid
end

function MissionsCore.HandleClaimRequest(self: Core, player: any, payload: any): ClaimResult
	local kind = if type(payload) == "table" then payload.Kind else nil
	local slot = if type(payload) == "table" then payload.Slot else nil
	local ran, _, answer = pcall(self.Claim, self, player, kind, slot)
	local result: ClaimResult = if ran and type(answer) == "table"
		then answer
		else { Ok = false, Reason = "Error", Kind = nil, Slot = nil, Coins = 0, Gems = 0, Xp = 0 }
	if not ran then
		self:_log(true, "claim request from %s failed: %s", tostring(player and player.Name), tostring(answer))
	end
	self:_fire(player, { Kind = MissionsCore.ClaimKind, Text = self:message(result.Reason), Data = result })
	return result
end

------------------------------------------------------------------------------------------------
-- RESET (D4)
------------------------------------------------------------------------------------------------

function MissionsCore.Reset(self: Core, player: any, day: any): (boolean, ResetResult)
	local result: ResetResult = { Ok = false, Reason = nil, Slots = {} }
	if self._config.Enabled ~= true then
		result.Reason = "Disabled"
		return false, result
	end
	if day ~= nil and not isWholeNumber(day) then
		result.Reason = "Stale"
		return false, result
	end
	local now = self._now()
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		result.Reason = "NotLoaded"
		return false, result
	end
	local context = self:_context(data)
	local userId = if type(player.UserId) == "number" then player.UserId else 0
	-- a refusal the stored field already shows answers without a write (GetData is a private copy: a dry run is safe)
	if not MissionsRules.needsPrepare(data.Missions, now, context, self._config) then
		local can, reason = MissionsRules.reset(data, userId, now, context, day, self._config)
		if not can then
			result.Reason = reason or "Error"
			return false, result
		end
	end
	local refusal: string? = nil
	local slots: { number } = {}
	local ok, why = self:_write(player, now, function(profile: any)
		refusal = nil
		table.clear(slots)
		local done, reason, redrawn = MissionsRules.reset(profile, userId, now, context, day, self._config)
		if not done then
			refusal = reason or "Error"
			return
		end
		for _, index in redrawn or {} do
			table.insert(slots, index)
		end
	end)
	if not ok then
		result.Reason = if why == "NotLoaded" then "NotLoaded" else "Error"
		return false, result
	end
	if refusal ~= nil then
		result.Reason = refusal
		return false, result
	end
	self._stats.Resets += 1
	self._deps.Data.RequestSave(player)
	self:_log(false, "%s (%s): RESET redrew daily slots %s", tostring(player.Name), tostring(player.UserId), table.concat(slots, ", "))
	result.Ok = true
	result.Slots = slots
	return true, result
end

function MissionsCore.HandleResetRequest(self: Core, player: any, payload: any): ResetResult
	local day = if type(payload) == "table" then payload.Day else nil
	local ran, _, answer = pcall(self.Reset, self, player, day)
	local result: ResetResult = if ran and type(answer) == "table" then answer else { Ok = false, Reason = "Error", Slots = {} }
	if not ran then
		self:_log(true, "reset request from %s failed: %s", tostring(player and player.Name), tostring(answer))
	end
	self:_fire(player, { Kind = MissionsCore.ResetKind, Text = self:message(result.Reason), Data = result })
	return result
end

------------------------------------------------------------------------------------------------
-- Reads
------------------------------------------------------------------------------------------------

function MissionsCore.Get(self: Core, player: any): any
	local data = self._deps.Data.GetData(player)
	return if type(data) == "table" then deepCopy(data.Missions) else nil
end

function MissionsCore.View(self: Core, player: any): any
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		return nil
	end
	return MissionsView.view(data.Missions, data.Quests, self._now(), self._config)
end

function MissionsCore.Forget(self: Core, player: any)
	self._cache[player] = nil
end

function MissionsCore.State(self: Core): { [string]: any }
	local cached = 0
	for _ in self._cache do
		cached += 1
	end
	return {
		Enabled = self._config.Enabled == true,
		Now = self._now(),
		Day = MissionsDay.dayOf(self._now(), self._config),
		ResetsAt = MissionsDay.resetsAt(MissionsDay.dayOf(self._now(), self._config), self._config),
		Cached = cached,
		Claims = self._stats.Claims,
		Resets = self._stats.Resets,
		Writes = self._stats.Writes,
		Skipped = self._stats.Skipped,
	}
end

------------------------------------------------------------------------------------------------
-- Admin / dev (never reached by a client request)
------------------------------------------------------------------------------------------------

-- A daily slot's progress (clamped to 0..Target); reaching the target marks it done (DoneAt + MissionComplete), paying
-- nothing (D3). A claimed slot can't be changed.
function MissionsCore.SetProgress(self: Core, player: any, slot: any, progress: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	if not isWholeNumber(slot) or type(progress) ~= "number" or progress ~= progress then
		return false, "BadArgs"
	end
	local now = self._now()
	local refusal: string? = nil
	local finished: any = nil
	local ok, why = self:_write(player, now, function(profile: any)
		refusal = nil
		finished = nil
		local daily = profile.Missions.Daily
		local entry = daily[slot]
		if entry == nil then
			refusal = "BadSlot"
			return
		end
		if entry.Claimed == true then
			refusal = "AlreadyClaimed"
			return
		end
		local wasDone = entry.Progress >= entry.Target
		entry.Progress = math.clamp(math.floor(progress), 0, entry.Target)
		if entry.Progress >= entry.Target then
			if not wasDone then
				entry.DoneAt = math.max(0, math.floor(now))
				finished = deepCopy(entry)
			end
		else
			entry.DoneAt = 0
		end
	end)
	if not ok then
		return false, why
	end
	if refusal ~= nil then
		return false, refusal
	end
	if finished ~= nil then
		self._deps.Data.RequestSave(player)
		self:_announce(player, slot, finished, MissionsDay.dayOf(now, self._config))
	end
	return true, nil
end

function MissionsCore.Complete(self: Core, player: any, slot: any): (boolean, string?)
	return self:SetProgress(player, slot, math.huge)
end

function MissionsCore.AddXp(self: Core, player: any, amount: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false, "BadArgs"
	end
	return self:_write(player, self._now(), function(profile: any)
		local track = profile.Missions.Track
		track.Xp = MissionsTrack.addXp(track.Xp, amount, self._config)
	end)
end

-- Today from scratch: today's draw again (the same seed, so the same challenges) with progress and claims cleared, RESET
-- usable again, today's Daily3 claim cleared (the track stays).
function MissionsCore.NewDay(self: Core, player: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	local data = self._deps.Data.GetData(player)
	if type(data) ~= "table" then
		return false, "NotLoaded"
	end
	local now = self._now()
	local context = self:_context(data)
	local userId = if type(player.UserId) == "number" then player.UserId else 0
	local snapshot: any = nil
	local ok, why = self._deps.Data.Update(player, function(profile: any)
		local missions = profile.Missions
		if type(missions) == "table" then
			if missions.Special ~= nil and missions.Special.Daily3 == missions.Day then
				missions.Special.Daily3 = 0
			end
			missions.Day = 0
			missions.ResetDay = 0
		end
		MissionsRules.prepare(profile, userId, now, context, self._config)
		snapshot = deepCopy(profile.Missions)
	end)
	if not ok then
		return false, why
	end
	self._cache[player] = snapshot
	return true, nil
end

function MissionsCore.ResetUse(self: Core, player: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	return self:_write(player, self._now(), function(profile: any)
		profile.Missions.ResetDay = 0
	end)
end

return MissionsCore
