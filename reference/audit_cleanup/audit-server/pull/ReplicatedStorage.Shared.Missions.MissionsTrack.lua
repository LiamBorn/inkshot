--!strict
--[[
	Missions/MissionsTrack — the season track (reference/missions/PLAN.md §4, D7: NEXT REWARD, the ring, "18/19",
	"2 Rewards Claimable!"; build/CONTRACT.md §3). Pure. Every daily claim adds MissionsConfig.Xp.Daily and every special
	claim Xp.Special; a tier is reached every Track.TierXp; each reached tier is claimed on its own.

	Stored (profile Missions.Track): { Season, Xp (season total, 0..maxXp), Claimed = { tier numbers, ascending } }.

		MissionsTrack.maxXp(config?) -> number                 Tiers * TierXp (XP past it is not kept)
		MissionsTrack.tierOf(xp, config?) -> number            tiers reached (0..Tiers)
		MissionsTrack.addXp(xp, amount, config?) -> number      the new total, capped at maxXp
		MissionsTrack.rewardOf(tier, config?) -> Reward?        MissionsConfig.Track.Rewards[tier]
		MissionsTrack.nameOf(reward) -> string                  "100 COINS", "2× XP BOOST", "KOI CRATE", "TITLE: TIDAL WAVE"
		MissionsTrack.isClaimed(track, tier) -> boolean
		MissionsTrack.claimable(track, config?) -> number       reached and not claimed
		MissionsTrack.fresh(config?) -> Track                    an empty track of the current season
		MissionsTrack.view(track?, config?) -> TrackView         the CONTRACT §3 Track table
		MissionsTrack.validate(config?) -> { string }            problems (empty = fine); a spec runs it
	Owner: Missions build, ms-systems (2026-11-04).
]]

local ConsumableConfig = require(script.Parent.Parent.Config.ConsumableConfig)
local CrateConfig = require(script.Parent.Parent.Config.CrateConfig)
local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig)
local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)

export type Reward = MissionsConfig.Reward
export type Track = { Season: number, Xp: number, Claimed: { number } }

export type RowView = {
	Tier: number,
	Title: string, -- "TIER 1 · 100 COINS"
	Name: string, -- "100 COINS"
	Kind: string, -- "Coins" | "Gems" | "Item" | "Crate" | "Title"
	ItemId: string?,
	Amount: number,
	Reached: boolean,
	Claimed: boolean,
}

export type NextView = { Tier: number, Title: string, Kind: string, ItemId: string?, Amount: number }

export type TrackView = {
	Season: number,
	Tier: number, -- tiers reached
	Tiers: number,
	Xp: number, -- toward the next tier (TierXp once every tier is reached)
	TierXp: number,
	Claimable: number,
	Next: NextView?, -- the next tier to reach (the last tier once every tier is reached)
	Rows: { RowView },
}

local MissionsTrack = {}

MissionsTrack.Kinds = table.freeze({ Coins = true, Gems = true, Item = true, Crate = true, Title = true })

local function trackCfg(config: any?): any
	return (config or MissionsConfig).Track
end

local function whole(value: any): number
	if type(value) == "number" and value == value and value > 0 and value ~= math.huge then
		return math.floor(value)
	end
	return 0
end

-- 15000 -> "15,000"
local function commas(n: number): string
	local text = tostring(math.floor(n))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (sign or "") .. out
end
MissionsTrack.commas = commas

function MissionsTrack.maxXp(config: any?): number
	local track = trackCfg(config)
	return math.max(0, math.floor(track.Tiers)) * math.max(1, math.floor(track.TierXp))
end

function MissionsTrack.tierOf(xp: number, config: any?): number
	local track = trackCfg(config)
	return math.clamp(math.floor(whole(xp) / math.max(1, math.floor(track.TierXp))), 0, math.max(0, math.floor(track.Tiers)))
end

function MissionsTrack.addXp(xp: number, amount: number, config: any?): number
	return math.min(whole(xp) + whole(amount), MissionsTrack.maxXp(config))
end

function MissionsTrack.rewardOf(tier: number, config: any?): Reward?
	local track = trackCfg(config)
	if type(tier) ~= "number" or tier ~= math.floor(tier) or tier < 1 or tier > track.Tiers then
		return nil
	end
	return track.Rewards[tier]
end

function MissionsTrack.nameOf(reward: Reward?): string
	if reward == nil then
		return ""
	end
	local amount = math.max(1, whole(reward.Amount))
	if reward.Kind == "Coins" then
		return commas(whole(reward.Amount)) .. " COINS"
	elseif reward.Kind == "Gems" then
		return commas(whole(reward.Amount)) .. " GEMS"
	end
	local name = reward.ItemId or "?"
	if reward.Kind == "Item" then
		local item = ConsumableConfig.Items[name]
		name = if item ~= nil then item.Name else name
	elseif reward.Kind == "Crate" then
		local crate = CrateConfig.ById[name]
		name = if crate ~= nil then crate.DisplayName else name
	elseif reward.Kind == "Title" then
		local title = TitleConfig.ById[name]
		return "TITLE: " .. string.upper(if title ~= nil then title.DisplayName else name)
	end
	local text = string.upper(name)
	return if amount > 1 then text .. " ×" .. amount else text
end

function MissionsTrack.isClaimed(track: Track?, tier: number): boolean
	if track == nil or type(track.Claimed) ~= "table" then
		return false
	end
	return table.find(track.Claimed, tier) ~= nil
end

function MissionsTrack.claimable(track: Track?, config: any?): number
	if track == nil then
		return 0
	end
	local reached = MissionsTrack.tierOf(track.Xp, config)
	local count = 0
	for tier = 1, reached do
		if not MissionsTrack.isClaimed(track, tier) then
			count += 1
		end
	end
	return count
end

function MissionsTrack.fresh(config: any?): Track
	return { Season = math.max(1, math.floor(trackCfg(config).Season)), Xp = 0, Claimed = {} }
end

function MissionsTrack.view(track: Track?, config: any?): TrackView
	local cfg = trackCfg(config)
	local current: Track = track or MissionsTrack.fresh(config)
	local tiers = math.max(0, math.floor(cfg.Tiers))
	local tierXp = math.max(1, math.floor(cfg.TierXp))
	local reached = MissionsTrack.tierOf(current.Xp, config)
	local rows: { RowView } = {}
	for tier = 1, tiers do
		local reward = cfg.Rewards[tier]
		local name = MissionsTrack.nameOf(reward)
		table.insert(rows, {
			Tier = tier,
			Title = string.format("TIER %d · %s", tier, name),
			Name = name,
			Kind = if reward ~= nil then reward.Kind else "Coins",
			ItemId = if reward ~= nil then reward.ItemId else nil,
			Amount = if reward ~= nil then whole(reward.Amount) else 0,
			Reached = tier <= reached,
			Claimed = MissionsTrack.isClaimed(current, tier),
		})
	end
	local nextTier = math.min(reached + 1, tiers)
	local nextRow = rows[nextTier]
	return {
		Season = current.Season,
		Tier = reached,
		Tiers = tiers,
		Xp = if reached >= tiers then tierXp else whole(current.Xp) - reached * tierXp,
		TierXp = tierXp,
		Claimable = MissionsTrack.claimable(current, config),
		Next = if nextRow ~= nil
			then { Tier = nextRow.Tier, Title = nextRow.Name, Kind = nextRow.Kind, ItemId = nextRow.ItemId, Amount = nextRow.Amount }
			else nil,
		Rows = rows,
	}
end

function MissionsTrack.validate(config: any?): { string }
	local cfg = trackCfg(config)
	local problems: { string } = {}
	local function problem(text: string)
		table.insert(problems, text)
	end
	if type(cfg.Tiers) ~= "number" or cfg.Tiers < 1 or cfg.Tiers > 64 or cfg.Tiers ~= math.floor(cfg.Tiers) then
		problem("Track.Tiers must be a whole number in 1..64")
	end
	if type(cfg.TierXp) ~= "number" or cfg.TierXp < 1 or cfg.TierXp ~= math.floor(cfg.TierXp) then
		problem("Track.TierXp must be a whole number >= 1")
	end
	if type(cfg.Season) ~= "number" or cfg.Season < 1 or cfg.Season ~= math.floor(cfg.Season) then
		problem("Track.Season must be a whole number >= 1")
	end
	if #cfg.Rewards ~= cfg.Tiers then
		problem(string.format("Track.Rewards has %d tiers, Track.Tiers says %d", #cfg.Rewards, cfg.Tiers))
	end
	for tier, reward in cfg.Rewards do
		local label = "Track.Rewards[" .. tostring(tier) .. "]"
		if type(reward) ~= "table" or not MissionsTrack.Kinds[reward.Kind] then
			problem(label .. ": unknown Kind")
			continue
		end
		if type(reward.Amount) ~= "number" or reward.Amount < 1 or reward.Amount ~= math.floor(reward.Amount) then
			problem(label .. ": Amount must be a whole number >= 1")
		end
		if reward.Kind == "Item" and not ConsumableConfig.IsItem(reward.ItemId) then
			problem(label .. ": " .. tostring(reward.ItemId) .. " is not a consumable")
		elseif reward.Kind == "Crate" and not CrateConfig.IsCrate(reward.ItemId) then
			problem(label .. ": " .. tostring(reward.ItemId) .. " is not a crate")
		elseif reward.Kind == "Title" then
			local title = if type(reward.ItemId) == "string" then TitleConfig.ById[reward.ItemId] else nil
			if title == nil or title.DevOnly then
				problem(label .. ": " .. tostring(reward.ItemId) .. " is not a title players can own")
			elseif reward.Amount ~= 1 then
				problem(label .. ": a title's Amount is 1")
			end
		end
	end
	return problems
end

return table.freeze(MissionsTrack)
