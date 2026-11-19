local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("TK_MissionsView")
if not v then v = Instance.new("StringValue"); v.Name = "TK_MissionsView"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
--[[
	Missions/MissionsView — ProfileView.Missions, the owner's view of the stored Missions field (reference/missions/build/
	CONTRACT.md §3; ms-systems owns the shape). Pure: ProfileSchema.toView builds it on the server for every PlayerDataSync;
	the client (MissionsController, the PassScreen binder) reads it and uses the helpers below.

		MissionsView.view(stored?, weeklyQuests?, now?, config?) -> MissionsView?
		    nil until MissionsService has drawn the player's first day. `weeklyQuests` = the stored weekly quests (profile
		    Quests: Week, Slots); `now` (unix, optional) = which quest week counts for "COMPLETE ALL 3 WEEKLY QUESTS" (absent:
		    the weekly quests' own Week). Everything else is a snapshot of what the server stored (Day, ResetsAt, ...).
		MissionsView.dailyClaims(stored?) -> number          today's claimed daily challenges (Special 1's progress)
		MissionsView.weeklyDone(weeklyQuests?, week?) -> (done, total)   this week's weekly quests done / their number
		MissionsView.claimableCount(view?) -> number         daily + special Done and not Claimed, + Track.Claimable (the
		                                                     PASS badge, D18)
		MissionsView.row(view?, kind, slot) -> RowView?      "Daily" / "Special" row slot (or a "Tier" row)
		MissionsView.sample(now?, config?) -> MissionsView   the plan's sample (missions.js MS.DATA: 18/19, 2 claimable, the
		                                                     first daily done) for fakes and previews

	MissionsView = {
	  Day, ResetsAt (unix: the next 00:00 UTC, both timers count to it), ResetUsed,
	  Daily = { { Slot, Id (QuestCatalog template), Title ("SPLAT 15 ENEMIES"), Progress, Target, Coins, Gems, Done,
	              Claimed } }  (slot order),
	  Special = { Daily3 row, Weekly3 row } (same fields; Id "Daily3" / "Weekly3"),
	  Track = MissionsTrack.view: { Season, Tier, Tiers, Xp, TierXp, Claimable, Next = { Tier, Title, Kind, ItemId?, Amount },
	            Rows = { { Tier, Title, Name, Kind, ItemId?, Amount, Reached, Claimed } } },
	}
	Owner: Missions build, ms-systems (2026-11-04).
]]

local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig)
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig)
local QuestWeek = require(script.Parent.Parent.Quests.QuestWeek)
local MissionsDay = require(script.Parent.MissionsDay)
local MissionsTrack = require(script.Parent.MissionsTrack)

export type RowView = {
	Slot: number,
	Id: string,
	Title: string,
	Text: string?, -- (2026-11-19, TASKS build) the task in its own case (TASKS draws it in Luckiest Guy; Title stays upper)
	Progress: number,
	Target: number,
	Coins: number,
	Gems: number,
	Done: boolean,
	Claimed: boolean,
}

export type MissionsView = {
	Day: number,
	ResetsAt: number,
	ResetUsed: boolean,
	Daily: { RowView },
	Special: { RowView },
	Track: MissionsTrack.TrackView,
}

local MissionsView = {}

local function whole(value: any): number
	if type(value) == "number" and value == value and value > 0 and value ~= math.huge then
		return math.floor(value)
	end
	return 0
end

function MissionsView.dailyClaims(stored: any): number
	local count = 0
	if type(stored) == "table" and type(stored.Daily) == "table" then
		for _, slot in stored.Daily do
			if type(slot) == "table" and slot.Claimed == true then
				count += 1
			end
		end
	end
	return count
end

function MissionsView.weeklyDone(weeklyQuests: any, week: number?): (number, number)
	local total = math.max(0, math.floor(QuestConfig.SlotsPerWeek))
	if type(weeklyQuests) ~= "table" or type(weeklyQuests.Slots) ~= "table" then
		return 0, total
	end
	if week ~= nil and weeklyQuests.Week ~= week then
		return 0, total -- last week's set: nothing of this week is done yet
	end
	local done = 0
	for _, slot in weeklyQuests.Slots do
		if type(slot) == "table" and (slot.Paid == true or (whole(slot.Target) > 0 and whole(slot.Progress) >= whole(slot.Target))) then
			done += 1
		end
	end
	return math.min(done, total), total
end

local function specialRows(stored: any, weeklyQuests: any, now: number?, cfg: any): { RowView }
	local day = whole(stored.Day)
	local special = if type(stored.Special) == "table" then stored.Special else {}
	local d3 = cfg.Special.Daily3
	local w3 = cfg.Special.Weekly3
	local claims = MissionsView.dailyClaims(stored)
	local week = if now ~= nil then QuestWeek.weekOf(now) elseif type(weeklyQuests) == "table" then weeklyQuests.Week else nil
	local done, total = MissionsView.weeklyDone(weeklyQuests, week)
	return {
		{
			Slot = 1,
			Id = "Daily3",
			Title = string.format(d3.Title, d3.Target),
			Progress = math.min(claims, d3.Target),
			Target = d3.Target,
			Coins = whole(d3.Coins),
			Gems = whole(d3.Gems),
			Done = claims >= d3.Target,
			Claimed = day > 0 and special.Daily3 == day,
		},
		{
			Slot = 2,
			Id = "Weekly3",
			Title = string.format(w3.Title, total),
			Progress = done,
			Target = total,
			Coins = whole(w3.Coins),
			Gems = whole(w3.Gems),
			Done = total > 0 and done >= total,
			Claimed = type(week) == "number" and week > 0 and special.Weekly3 == week,
		},
	}
end

function MissionsView.view(stored: any, weeklyQuests: any, now: number?, config: any?): MissionsView?
	local cfg = config or MissionsConfig
	if type(stored) ~= "table" or whole(stored.Day) <= 0 or type(stored.Daily) ~= "table" or #stored.Daily == 0 then
		return nil
	end
	local day = whole(stored.Day)
	local daily: { RowView } = {}
	for index, slot in stored.Daily do
		local target = math.max(1, whole(slot.Target))
		local progress = math.min(whole(slot.Progress), target)
		table.insert(daily, {
			Slot = index,
			Id = tostring(slot.Template),
			Title = string.upper(tostring(slot.Text)),
			Text = tostring(slot.Text), -- (2026-11-19, TASKS build) the plain text: TASKS keeps each task's own case (D22)
			Progress = progress,
			Target = target,
			Coins = whole(slot.Coins),
			Gems = whole(slot.Gems),
			Done = progress >= target,
			Claimed = slot.Claimed == true,
		})
	end
	return {
		Day = day,
		ResetsAt = MissionsDay.resetsAt(day, cfg),
		ResetUsed = whole(stored.ResetDay) == day,
		Daily = daily,
		Special = specialRows(stored, weeklyQuests, now, cfg),
		Track = MissionsTrack.view(if type(stored.Track) == "table" then stored.Track else nil, cfg),
	}
end

function MissionsView.claimableCount(view: any): number
	if type(view) ~= "table" then
		return 0
	end
	local count = 0
	for _, list in { view.Daily, view.Special } do
		if type(list) == "table" then
			for _, row in list do
				if type(row) == "table" and row.Done == true and row.Claimed ~= true then
					count += 1
				end
			end
		end
	end
	local track = view.Track
	if type(track) == "table" then
		count += whole(track.Claimable)
	end
	return count
end

function MissionsView.row(view: any, kind: string, slot: number): any
	if type(view) ~= "table" then
		return nil
	end
	if kind == "Daily" or kind == "Special" then
		local list = view[kind]
		return if type(list) == "table" then list[slot] else nil
	elseif kind == "Tier" then
		local track = view.Track
		return if type(track) == "table" and type(track.Rows) == "table" then track.Rows[slot] else nil
	end
	return nil
end

-- The plan's sample data (missions.js MS.DATA) in this shape: what Fake previews show without the server.
function MissionsView.sample(now: number?, config: any?): MissionsView
	local cfg = config or MissionsConfig
	local at = now or os.time()
	local day = MissionsDay.dayOf(at, cfg)
	local function slot(template: string, text: string, progress: number, target: number): { [string]: any }
		return {
			Template = template,
			Variant = {},
			Text = text,
			Target = target,
			Progress = progress,
			DoneAt = if progress >= target then at else 0,
			Claimed = false,
			Coins = cfg.DailyReward.Coins,
			Gems = cfg.DailyReward.Gems,
		}
	end
	local claimed: { number } = {}
	for tier = 1, 16 do
		table.insert(claimed, tier)
	end
	local stored = {
		Day = day,
		Daily = {
			slot("Splats", "Splat 15 enemies", 15, 15),
			slot("Turf", "Ink 1,000p of turf", 135, 1000),
			slot("HeadHits", "Get 5 head-hit splats", 4, 5),
			slot("Damage", "Deal 2,500 damage", 63, 2500),
			slot("CoinsEarned", "Earn 500 coins from rounds", 120, 500),
			slot("JumpPads", "Bounce off a jump pad 10 times", 4, 10),
		},
		LastDay = {},
		ResetDay = 0,
		Special = { Daily3 = 0, Weekly3 = 0 },
		Track = { Season = cfg.Track.Season, Xp = 18 * cfg.Track.TierXp + 140, Claimed = claimed },
	}
	local week = QuestWeek.weekOf(at)
	local weekly = {
		Week = week,
		Slots = {
			{ Progress = 15, Target = 15, Paid = true },
			{ Progress = 3, Target = 25, Paid = false },
			{ Progress = 0, Target = 6000, Paid = false },
		},
	}
	return MissionsView.view(stored, weekly, at, cfg) :: MissionsView
end

return table.freeze(MissionsView)
]====]
return "TK_MissionsView part 1/1: " .. #v.Value
