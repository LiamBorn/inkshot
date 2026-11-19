--!strict
--[[
	RankedModel (Chat 27B) — what the PLAY screen shows about ranked, pure. It reads RankedController
	(Chat 22; any table with the same methods, so specs pass a fake): whether ranked can be queued
	now, the abandon lockout countdown (GetPenaltyRemaining) and the block reason text
	(DescribeReason(RankedStatus.BlockReason)). Ranked playlists are QueueConfig playlists with
	Ranked = true (they are PLAY cards like every queueable playlist).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"

export type RankedSource = {
	GetStatus: (self: any) -> any?,
	GetPenaltyRemaining: (self: any) -> number,
	DescribeReason: (self: any, reason: string?) -> string,
	GetPlaylists: (self: any) -> { any },
}

export type Gate = {
	Known: boolean, -- a RankedStatus arrived
	CanQueue: boolean,
	LockoutSeconds: number, -- > 0 while locked out for leaving a ranked match
	Text: string, -- why ranked is closed right now ("" when open)
	Badge: string, -- RANKED (open) | LOCKED | WAIT (loading) | SOON (no ranked here)
}

local RankedModel = {}

function RankedModel.isRanked(playlistId: string): boolean
	local playlist = QueueConfig.Playlists[playlistId]
	return playlist ~= nil and (playlist :: any).Ranked == true
end

-- 75 -> "1:15", 3725 -> "1:02:05".
function RankedModel.clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	local hours = total // 3600
	local minutes = (total % 3600) // 60
	local rest = total % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

local function call(source: any, method: string, ...: any): (boolean, any)
	local fn = if type(source) == "table" then source[method] else nil
	if type(fn) ~= "function" then
		return false, nil
	end
	return pcall(fn, source, ...)
end

-- Whether ranked can be queued now, and the words for why not.
function RankedModel.gate(source: RankedSource?): Gate
	if source == nil then
		return { Known = false, CanQueue = false, LockoutSeconds = 0, Text = "Ranked isn't available here", Badge = "SOON" }
	end
	local okStatus, status = call(source, "GetStatus")
	if not okStatus or type(status) ~= "table" then
		return { Known = false, CanQueue = false, LockoutSeconds = 0, Text = "Loading your ranked record...", Badge = "WAIT" }
	end
	local okRemaining, remaining = call(source, "GetPenaltyRemaining")
	local lockout = if okRemaining and type(remaining) == "number" and remaining == remaining then math.max(0, remaining) else 0
	if lockout > 0 then
		return {
			Known = true,
			CanQueue = false,
			LockoutSeconds = lockout,
			Text = "Locked for " .. RankedModel.clock(lockout) .. " — you left a ranked match",
			Badge = "LOCKED",
		}
	end
	if status.CanQueue ~= true then
		local okText, text = call(source, "DescribeReason", status.BlockReason)
		local reason = if okText and type(text) == "string" and text ~= "" then text else "Ranked isn't open for you right now"
		return { Known = true, CanQueue = false, LockoutSeconds = 0, Text = reason, Badge = "LOCKED" }
	end
	return { Known = true, CanQueue = true, LockoutSeconds = 0, Text = "", Badge = "RANKED" }
end

-- True when the source lists at least one ranked playlist (the PLAY screen then shows the column).
function RankedModel.hasPlaylists(source: RankedSource?): boolean
	-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column
	if source == nil or (RankedConfig :: any).Enabled == false then
		return false
	end
	local ok, list = call(source, "GetPlaylists")
	return ok and type(list) == "table" and #list > 0
end

return table.freeze(RankedModel)
