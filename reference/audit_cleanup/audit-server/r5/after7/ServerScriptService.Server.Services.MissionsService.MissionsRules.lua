--!strict
--[[
	Missions/MissionsRules — the Missions rules over a stored profile table (reference/missions/PLAN.md §4, D2 D3 D4 D5 D7;
	build/CONTRACT.md §3-§4). Pure: no services, no Instances, no yields. MissionsService (MissionsCore) runs them inside
	ONE DataService:Update mutator per write; specs run them on plain tables.

		MissionsRules.prepare(profile, userId, now, context, config?) -> boolean   brings profile.Missions up to today:
		    absent -> a new field; a new UTC day (00:00 UTC) -> yesterday's templates become LastDay and today's slots are
		    drawn (Shared/Missions/MissionsDraw); same day -> unfinished, unclaimed slots that became impossible are
		    swapped and missing slots drawn again; a new Track.Season -> a fresh track. Returns whether it changed anything.
		    (audit 2026-11-13, round 5: R5-17) only forward: a track of a NEWER season than this server's config (an old server on
		    update day) is kept: never replaced, its tiers not claimable here, its XP never lowered by this server's cap.
		MissionsRules.needsPrepare(stored?, now, context, config?) -> boolean       the same test without writing
		MissionsRules.anyCounts(stored?, events) -> boolean    an open slot counts one of the events (Shared/Quests/QuestMatch)
		MissionsRules.count(stored, events, now) -> { number } advances every open slot (not done, not claimed); returns the
		                                                       slots that reached their target now (DoneAt = now)
		MissionsRules.check(stored, weeklyQuests, kind, slot, now, config?) -> (ok, reason?, grant?)
		    kind "Daily" (1..#Daily) | "Special" (1 = Daily3, 2 = Weekly3) | "Tier" (1..Track.Tiers). Reasons, in order:
		    BadSlot (unknown kind / slot), AlreadyClaimed, NotDone. grant = { Coins, Gems, Xp, Reward? (a tier's
		    MissionsConfig reward) }
		MissionsRules.mark(stored, kind, slot, now, config?)   marks it claimed and adds the grant's track XP (the caller
		                                                       pays the grant in the same mutator)
		MissionsRules.resetIndices(stored?) -> { number }      RESET's slots: unfinished (Progress < Target) and unclaimed
		MissionsRules.reset(profile, userId, now, context, day?, config?) -> (ok, reason?, slots?)   RESET (D4), once a
		    UTC day: Stale (day given and not today) | AlreadyUsed | NothingToReset | NoReplacement; on success the
		    slots are redrawn (MissionsDraw.redraw) and ResetDay = today
		MissionsRules.weekOf(now) -> number                    the weekly quests' week (Weekly3's claim period)
	Context = MissionsDraw.Context without LastDay (prepare adds it from the stored field).
	Owner: Missions build, ms-systems (2026-11-04).
]]

local MissionsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MissionsConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local QuestMatch = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestMatch) -- (audit 2026-11-13, round 4: shared#37) server only
local QuestWeek = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestWeek) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsDay = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsDay) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsDraw = require(script.Parent.MissionsDraw)
local MissionsStore = require(script.Parent.MissionsStore)
local MissionsTrack = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsTrack) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsView = require(game:GetService("ReplicatedStorage").Shared.Missions.MissionsView) -- (audit 2026-11-13, round 4: shared#37) server only

export type Grant = { Coins: number, Gems: number, Xp: number, Reward: MissionsConfig.Reward? }

local MissionsRules = {}

MissionsRules.Kinds = table.freeze({ "Daily", "Special", "Tier" })
MissionsRules.SpecialIds = table.freeze({ "Daily3", "Weekly3" })

local function cfgOf(config: any?): any
	return config or MissionsConfig
end

local function whole(value: any): number
	if type(value) == "number" and value == value and value > 0 and value ~= math.huge then
		return math.floor(value)
	end
	return 0
end

local function isIndex(value: any, high: number): boolean
	return type(value) == "number" and value == value and value == math.floor(value) and value >= 1 and value <= high
end

local function withLastDay(context: MissionsDraw.Context, lastDay: { string }?): MissionsDraw.Context
	return { Owned = context.Owned, Modes = context.Modes, JumpPads = context.JumpPads, LastDay = lastDay }
end

local function templatesOf(slots: any): { string }
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	if type(slots) == "table" then
		for _, slot in slots do
			if type(slot) == "table" and type(slot.Template) == "string" and not seen[slot.Template] then
				seen[slot.Template] = true
				table.insert(list, slot.Template)
			end
			if #list >= MissionsStore.MaxDailySlots then
				break
			end
		end
	end
	return list
end

local function isOpen(slot: any): boolean
	return slot.Claimed ~= true and whole(slot.Progress) < whole(slot.Target)
end

-- (audit 2026-11-13, round 5: R5-17) A stored track of a NEWER season than this server's config: the player came from an
-- updated server while this one still runs the old build. Only roll forward: such a track is never replaced here, its
-- tiers (another season's list) are not claimable here, and the XP this server adds never lowers it.
local function trackAhead(track: any, cfg: any): boolean
	local season = if type(track) == "table" then track.Season else nil
	return type(season) == "number" and season == season and season > cfg.Track.Season
end

-- (audit 2026-11-13, round 5: R5-17) The track XP a claim adds: capped at this season's top, as before; a newer season's track
-- gets the plain sum (its own server caps it), so an older server's lower cap never lowers it.
local function addTrackXp(track: any, amount: number, cfg: any): number
	if trackAhead(track, cfg) then
		return whole(track.Xp) + whole(amount)
	end
	return MissionsTrack.addXp(track.Xp, amount, cfg)
end

function MissionsRules.weekOf(now: number): number
	return QuestWeek.weekOf(now)
end

function MissionsRules.needsPrepare(stored: any, now: number, context: MissionsDraw.Context, config: any?): boolean
	local cfg = cfgOf(config)
	if type(stored) ~= "table" or type(stored.Daily) ~= "table" or type(stored.Track) ~= "table" then
		return true
	end
	-- (audit 2026-11-13, round 5: R5-17) a newer season's track is kept: no write for it
	if stored.Day ~= MissionsDay.dayOf(now, cfg) or (stored.Track.Season ~= cfg.Track.Season and not trackAhead(stored.Track, cfg)) then
		return true
	end
	if #stored.Daily < cfg.SlotsPerDay then
		return true
	end
	local ctx = withLastDay(context, stored.LastDay)
	for _, slot in stored.Daily do
		if isOpen(slot) and not MissionsDraw.possible(slot, ctx) then
			return true
		end
	end
	return false
end

function MissionsRules.prepare(profile: any, userId: number, now: number, context: MissionsDraw.Context, config: any?): boolean
	local cfg = cfgOf(config)
	local today = MissionsDay.dayOf(now, cfg)
	local changed = false
	local missions = profile.Missions
	if type(missions) ~= "table" then
		missions = MissionsStore.new(0, {}, {}, MissionsTrack.fresh(cfg))
		profile.Missions = missions
		changed = true
	end
	-- (audit 2026-11-13, round 5: R5-17) only forward: a missing, broken or earlier-season track becomes a fresh track of this
	-- season; a newer season's track (trackAhead) is kept as it is
	if type(missions.Track) ~= "table" or (missions.Track.Season ~= cfg.Track.Season and not trackAhead(missions.Track, cfg)) then
		missions.Track = MissionsTrack.fresh(cfg)
		changed = true
	end
	-- (audit 2026-11-13, Lows: server_meta#40) only roll forward: a stored day newer than this server's today (its clock a
	-- few seconds behind at 00:00 UTC, the player just came from a server that rolled over) is today: never redrawn as the
	-- old day (the swaps and top-ups below use it too)
	if type(missions.Day) == "number" and missions.Day > today and missions.Day <= today + 1 then -- at most one day ahead (skew)
		today = missions.Day
	end
	if missions.Day ~= today then
		local last = if whole(missions.Day) > 0 then templatesOf(missions.Daily) else {}
		missions.Daily = MissionsDraw.draw(userId, today, withLastDay(context, last), cfg)
		missions.LastDay = last
		missions.Day = today
		return true
	end
	local ctx = withLastDay(context, missions.LastDay)
	for index, slot in missions.Daily do
		if isOpen(slot) and not MissionsDraw.possible(slot, ctx) then
			local fresh = MissionsDraw.swap(missions.Daily, index, userId, today, ctx, cfg)
			if fresh ~= nil then
				missions.Daily[index] = fresh
				changed = true
			end
		end
	end
	if #missions.Daily < cfg.SlotsPerDay and MissionsDraw.fill(missions.Daily, userId, today, ctx, cfg) > 0 then
		changed = true
	end
	return changed
end

function MissionsRules.anyCounts(stored: any, events: { QuestMatch.QuestEvent }): boolean
	if type(stored) ~= "table" or type(stored.Daily) ~= "table" or type(events) ~= "table" then
		return false
	end
	for _, slot in stored.Daily do
		if isOpen(slot) then
			for _, event in events do
				if type(event) == "table" and QuestMatch.amount(slot, event) > 0 then
					return true
				end
			end
		end
	end
	return false
end

function MissionsRules.count(stored: any, events: { QuestMatch.QuestEvent }, now: number): { number }
	local done: { number } = {}
	if type(stored) ~= "table" or type(stored.Daily) ~= "table" or type(events) ~= "table" then
		return done
	end
	for index, slot in stored.Daily do
		if not isOpen(slot) then
			continue
		end
		for _, event in events do
			if type(event) == "table" then
				slot.Progress = (QuestMatch.advance(slot, event, 0))
			end
		end
		if slot.Progress >= slot.Target then
			slot.DoneAt = math.max(0, math.floor(now))
			table.insert(done, index)
		end
	end
	return done
end

function MissionsRules.check(stored: any, weeklyQuests: any, kind: any, slot: any, now: number, config: any?): (boolean, string?, Grant?)
	local cfg = cfgOf(config)
	if type(stored) ~= "table" or type(stored.Daily) ~= "table" then
		return false, "NotLoaded", nil
	end
	if kind == "Daily" then
		if not isIndex(slot, #stored.Daily) then
			return false, "BadSlot", nil
		end
		local entry = stored.Daily[slot]
		if entry.Claimed == true then
			return false, "AlreadyClaimed", nil
		end
		if whole(entry.Progress) < whole(entry.Target) then
			return false, "NotDone", nil
		end
		return true, nil, { Coins = whole(entry.Coins), Gems = whole(entry.Gems), Xp = whole(cfg.Xp.Daily), Reward = nil }
	elseif kind == "Special" then
		if not isIndex(slot, #MissionsRules.SpecialIds) then
			return false, "BadSlot", nil
		end
		local special = if type(stored.Special) == "table" then stored.Special else {}
		if slot == 1 then
			local def = cfg.Special.Daily3
			if whole(stored.Day) > 0 and special.Daily3 == stored.Day then
				return false, "AlreadyClaimed", nil
			end
			if MissionsView.dailyClaims(stored) < def.Target then
				return false, "NotDone", nil
			end
			return true, nil, { Coins = whole(def.Coins), Gems = whole(def.Gems), Xp = whole(cfg.Xp.Special), Reward = nil }
		end
		local def = cfg.Special.Weekly3
		local week = MissionsRules.weekOf(now)
		if special.Weekly3 == week then
			return false, "AlreadyClaimed", nil
		end
		local done, total = MissionsView.weeklyDone(weeklyQuests, week)
		if total <= 0 or done < total then
			return false, "NotDone", nil
		end
		return true, nil, { Coins = whole(def.Coins), Gems = whole(def.Gems), Xp = whole(cfg.Xp.Special), Reward = nil }
	elseif kind == "Tier" then
		if not isIndex(slot, cfg.Track.Tiers) then
			return false, "BadSlot", nil
		end
		local track = stored.Track
		if trackAhead(track, cfg) then
			return false, "Error", nil -- (audit 2026-11-13, round 5: R5-17) another season's tiers: not claimable on this older server
		end
		if MissionsTrack.isClaimed(track, slot) then
			return false, "AlreadyClaimed", nil
		end
		if type(track) ~= "table" or MissionsTrack.tierOf(track.Xp, cfg) < slot then
			return false, "NotDone", nil
		end
		local reward = MissionsTrack.rewardOf(slot, cfg)
		if reward == nil then
			return false, "BadSlot", nil
		end
		local coins = if reward.Kind == "Coins" then whole(reward.Amount) else 0
		local gems = if reward.Kind == "Gems" then whole(reward.Amount) else 0
		return true, nil, { Coins = coins, Gems = gems, Xp = 0, Reward = reward }
	end
	return false, "BadSlot", nil
end

function MissionsRules.mark(stored: any, kind: string, slot: number, now: number, config: any?)
	local cfg = cfgOf(config)
	if kind == "Daily" then
		stored.Daily[slot].Claimed = true
		stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Daily, cfg) -- (audit 2026-11-13, round 5: R5-17) never lowers a newer track
	elseif kind == "Special" then
		if slot == 1 then
			stored.Special.Daily3 = stored.Day
		else
			stored.Special.Weekly3 = MissionsRules.weekOf(now)
		end
		stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Special, cfg) -- (audit 2026-11-13, round 5: R5-17) never lowers a newer track
	elseif kind == "Tier" then
		local claimed = stored.Track.Claimed
		if table.find(claimed, slot) == nil then
			table.insert(claimed, slot)
			table.sort(claimed)
		end
	end
end

function MissionsRules.resetIndices(stored: any): { number }
	local list: { number } = {}
	if type(stored) == "table" and type(stored.Daily) == "table" then
		for index, slot in stored.Daily do
			if isOpen(slot) then
				table.insert(list, index)
			end
		end
	end
	return list
end

function MissionsRules.reset(
	profile: any,
	userId: number,
	now: number,
	context: MissionsDraw.Context,
	day: number?,
	config: any?
): (boolean, string?, { number }?)
	local cfg = cfgOf(config)
	local today = MissionsDay.dayOf(now, cfg)
	local missions = profile.Missions
	if type(missions) ~= "table" or missions.Day ~= today then
		return false, "Stale", nil -- (prepare runs first in the same write, so this means a broken field)
	end
	if day ~= nil and day ~= today then
		return false, "Stale", nil
	end
	if missions.ResetDay == today then
		return false, "AlreadyUsed", nil
	end
	local indices = MissionsRules.resetIndices(missions)
	if #indices == 0 then
		return false, "NothingToReset", nil
	end
	local fresh = MissionsDraw.redraw(missions.Daily, indices, userId, today, withLastDay(context, missions.LastDay), cfg)
	if fresh == nil then
		return false, "NoReplacement", nil
	end
	for index, slot in fresh do
		missions.Daily[index] = slot
	end
	missions.ResetDay = today
	return true, nil, indices
end

return table.freeze(MissionsRules)
