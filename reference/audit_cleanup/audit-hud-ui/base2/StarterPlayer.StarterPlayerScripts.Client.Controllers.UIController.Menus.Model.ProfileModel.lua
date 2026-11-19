--!strict
--[[
	ProfileModel — display values for the PROFILE screen and the main menu's profile card, from the
	owner's ProfileView (PlayerDataSync, Types/Player) and the last RewardGranted of the session;
	the match list merges ProfileView.RecentMatches with this session's matches (Chat 27B).
	ProfileView.Xp is the XP inside the current level and XpToNextLevel that level's threshold
	(Documentation/handoffs/20-data.md), so the bar is Xp / XpToNextLevel.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)

export type Stat = { Id: string, Label: string, Value: string }

export type ProfileCard = {
	Known: boolean, -- false until the first PlayerDataSync
	Level: number,
	LevelText: string,
	XpFraction: number,
	XpText: string, -- "1,280 / 1,500 XP"
	Currency: string,
	Stats: { Stat },
}

export type RewardLineView = { Label: string, Amount: string }

export type RewardView = {
	Xp: string,
	Currency: string,
	LeveledUp: boolean,
	Lines: { RewardLineView },
}

local ProfileModel = {}

function ProfileModel.thousands(value: number): string
	local whole = math.floor(math.abs(value) + 0.5)
	local text = tostring(whole)
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return if value < 0 then "-" .. formatted else formatted
end

local function number(value: any): number
	return if type(value) == "number" and value == value then value else 0
end

local function ratio(a: number, b: number, decimals: number): string
	if b <= 0 then
		return if a > 0 then tostring(a) else "-"
	end
	return string.format("%." .. decimals .. "f", a / b)
end

function ProfileModel.card(profile: PlayerTypes.ProfileView?): ProfileCard
	if profile == nil then
		return {
			Known = false,
			Level = 1,
			LevelText = "1",
			XpFraction = 0,
			XpText = "Loading profile...",
			Currency = "-",
			Stats = {},
		}
	end
	local level = math.max(1, math.floor(number(profile.Level)))
	local xp = math.max(0, number(profile.Xp))
	local toNext = math.max(0, number(profile.XpToNextLevel))
	local stats = profile.Stats or ({} :: any)
	local matches = number(stats.Matches)
	local wins = number(stats.Wins)
	local kills = number(stats.Kills)
	local deaths = number(stats.Deaths)
	return {
		Known = true,
		Level = level,
		LevelText = tostring(level),
		XpFraction = if toNext > 0 then math.clamp(xp / toNext, 0, 1) else 1,
		XpText = if toNext > 0
			then string.format("%s / %s XP", ProfileModel.thousands(xp), ProfileModel.thousands(toNext))
			else "MAX LEVEL",
		Currency = ProfileModel.thousands(number(profile.Currency)),
		Stats = {
			{ Id = "Matches", Label = "MATCHES", Value = ProfileModel.thousands(matches) },
			{ Id = "Wins", Label = "WINS", Value = ProfileModel.thousands(wins) },
			{
				Id = "WinRate",
				Label = "WIN RATE",
				Value = if matches > 0 then string.format("%d%%", math.floor(wins / matches * 100 + 0.5)) else "-",
			},
			{ Id = "Kills", Label = "SPLATS", Value = ProfileModel.thousands(kills) },
			{ Id = "Deaths", Label = "SPLATTED", Value = ProfileModel.thousands(deaths) },
			{ Id = "Ratio", Label = "SPLAT RATIO", Value = ratio(kills, deaths, 2) },
			{ Id = "Turf", Label = "TURF INKED", Value = ProfileModel.thousands(number(stats.TurfInked)) .. "p" },
		},
	}
end

--[[
	(Chat 27B) One row of the PROFILE match list: the profile's saved RecentMatches (Saved = true,
	newest first, server-stamped EndedAt) merged by MatchId with this session's matches (NoRewards /
	practice matches and results whose reward sync has not arrived yet).
]]
export type HistoryRow = {
	MatchId: string?,
	Result: string, -- "Win" | "Loss" | "Draw" | "NoContest" | "Played"
	ModeId: string,
	MapId: string,
	Xp: number?,
	Turf: number?,
	Kills: number?,
	Deaths: number?,
	EndedAt: number?,
	Saved: boolean,
	Session: boolean, -- this session's match (its reward lines may be the session's last reward)
}

-- Session match shape (MenuTypes.SessionMatch; duplicated here to keep this model standalone).
type SessionLike = {
	MatchId: string?,
	Result: string,
	ModeId: string,
	MapId: string,
	Xp: number?,
	Turf: number?,
	Kills: number?,
	Deaths: number?,
	EndedAt: number?,
}

local function savedRow(entry: any): HistoryRow?
	if type(entry) ~= "table" or type(entry.ModeId) ~= "string" or type(entry.MapId) ~= "string" then
		return nil
	end
	return {
		MatchId = if type(entry.MatchId) == "string" then entry.MatchId else nil,
		Result = if type(entry.Result) == "string" then entry.Result else "Played",
		ModeId = entry.ModeId,
		MapId = entry.MapId,
		Xp = if type(entry.Xp) == "number" then entry.Xp else nil,
		Turf = if type(entry.Turf) == "number" then entry.Turf else nil,
		Kills = if type(entry.Kills) == "number" then entry.Kills else nil,
		Deaths = if type(entry.Deaths) == "number" then entry.Deaths else nil,
		EndedAt = if type(entry.EndedAt) == "number" then entry.EndedAt else nil,
		Saved = true,
		Session = false,
	}
end

--[[
	The match list for PROFILE, newest first, at most `limit` rows: saved matches from the profile
	plus this session's matches the profile does not have (matched by MatchId). A saved match that
	also happened this session keeps the saved numbers and is flagged Session.
]]
function ProfileModel.history(profile: PlayerTypes.ProfileView?, session: { SessionLike }?, limit: number?): { HistoryRow }
	local rows: { HistoryRow } = {}
	local byId: { [string]: HistoryRow } = {}
	local saved = if profile ~= nil then profile.RecentMatches else nil
	if type(saved) == "table" then
		for _, entry in saved do
			local row = savedRow(entry)
			if row ~= nil then
				table.insert(rows, row)
				if row.MatchId ~= nil then
					byId[row.MatchId :: string] = row
				end
			end
		end
	end
	local sessionList: { SessionLike } = session or {}
	for _, match in sessionList do
		local known = if match.MatchId ~= nil then byId[match.MatchId :: string] else nil
		if known ~= nil then
			known.Session = true
		else
			table.insert(rows, {
				MatchId = match.MatchId,
				Result = match.Result,
				ModeId = match.ModeId,
				MapId = match.MapId,
				Xp = match.Xp,
				Turf = match.Turf,
				Kills = match.Kills,
				Deaths = match.Deaths,
				EndedAt = match.EndedAt,
				Saved = false,
				Session = true,
			})
		end
	end
	-- Newest first; rows without a time (older clients) keep their relative order after timed ones.
	local order: { [HistoryRow]: number } = {}
	for index, row in rows do
		order[row] = index
	end
	table.sort(rows, function(a: HistoryRow, b: HistoryRow): boolean
		local at, bt = a.EndedAt or -1, b.EndedAt or -1
		if at ~= bt then
			return at > bt
		end
		return order[a] < order[b]
	end)
	local max = limit or #rows
	while #rows > max do
		table.remove(rows)
	end
	return rows
end

-- (2026-10-12, live audit) "Now" for the match list, in whole unix seconds on the SERVER's clock: the saved
-- EndedAt stamps are the server's os.time() (Progression), and Workspace:GetServerTimeNow() is the same epoch
-- synced to the server, so a player's wrong PC clock no longer skews "N min ago" or the session/saved order.
function ProfileModel.now(): number
	return math.floor(Workspace:GetServerTimeNow())
end

-- "just now", "5 min ago", "3 h ago", "2 days ago" (unix seconds; `now` = ProfileModel.now()).
function ProfileModel.ago(endedAt: number?, now: number): string
	if endedAt == nil then
		return ""
	end
	local seconds = math.max(0, now - endedAt)
	if seconds < 60 then
		return "just now"
	elseif seconds < 3600 then
		return string.format("%d min ago", seconds // 60)
	elseif seconds < 86400 then
		return string.format("%d h ago", seconds // 3600)
	end
	local days = seconds // 86400
	return if days == 1 then "1 day ago" else string.format("%d days ago", days)
end

function ProfileModel.reward(reward: NetTypes.RewardGranted?): RewardView?
	if reward == nil then
		return nil
	end
	local lines: { RewardLineView } = {}
	local rewardLines: { NetTypes.RewardLine } = reward.Lines or {}
	for _, line in rewardLines do
		if type(line) == "table" and type(line.Label) == "string" then
			table.insert(lines, { Label = string.upper(line.Label), Amount = "+" .. ProfileModel.thousands(number(line.Amount)) })
		end
	end
	return {
		Xp = "+" .. ProfileModel.thousands(number(reward.Xp)) .. " XP",
		Currency = "+" .. ProfileModel.thousands(number(reward.Currency)),
		LeveledUp = reward.LeveledUp == true,
		Lines = lines,
	}
end

return table.freeze(ProfileModel)
