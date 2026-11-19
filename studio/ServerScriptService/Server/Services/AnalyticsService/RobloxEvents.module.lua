--!strict
--[[
	RobloxEvents — (audit 2026-11-13, rules + scale "Knowing what happens") the matchmaking-prep events sent to Roblox's
	AnalyticsService (custom events, Creator Dashboard): QueueTime (seconds; playlist), MatchFill (humans; playlist, bots),
	TeleportFailed (reason, playlist, Retry / GaveUp / Launch), Kick (category) and SaveFailed (save reason, kind). Never a
	name or free text: ids, playlists, categories and numbers only. Roblox ties every custom event to a Player: server-level
	events (MatchFill, a failed launch) ride on any player in the server. Every call is pcall'd; Studio only counts
	(Enabled = false). counts() is what this server logged (the admin `budgets` shows it). No service requires, so
	DataService, QueueService, SecurityService, AdminService and TeleportWatch require it without a cycle.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RobloxAnalytics = game:GetService("AnalyticsService")

local RobloxEvents = {}

RobloxEvents.Enabled = not RunService:IsStudio()

local counts: { [string]: number } = {}
local searches: { [string]: boolean } = {} -- "<userId>:<enqueuedAt>": one QueueTime per search (a requeue keeps it)
local searchCount = 0

-- Roblox's custom field keys (CustomField01..03) when this engine has them; no fields otherwise.
local FIELD_KEYS: { string } = {}
do
	local ok, keys = pcall(function(): any
		return (Enum :: any).AnalyticsCustomFieldKeys
	end)
	if ok and keys ~= nil then
		for _, name in { "CustomField01", "CustomField02", "CustomField03" } do
			local found, item = pcall(function(): any
				return keys[name]
			end)
			if found and item ~= nil then
				table.insert(FIELD_KEYS, item.Name)
			end
		end
	end
end

local function fieldsOf(a: string?, b: string?, c: string?): { [string]: string }?
	local values = { a, b, c }
	local fields: { [string]: string } = {}
	local any = false
	for index, key in FIELD_KEYS do
		local value = values[index]
		if value ~= nil then
			fields[key] = string.sub(value, 1, 50)
			any = true
		end
	end
	return if any then fields else nil
end

local function isPlayer(value: any): boolean
	return typeof(value) == "Instance" and value:IsA("Player") and value.Parent == Players
end

-- One event: counted here always, sent to Roblox when enabled and `player` is in the server.
function RobloxEvents.log(player: any, event: string, value: number?, a: string?, b: string?, c: string?)
	counts[event] = (counts[event] or 0) + 1
	if not RobloxEvents.Enabled or not isPlayer(player) then
		return
	end
	pcall(function()
		RobloxAnalytics:LogCustomEvent(player, event, value or 1, fieldsOf(a, b, c))
	end)
end

function RobloxEvents.counts(): { [string]: number }
	return table.clone(counts)
end

-- Queue time per searching player on this server, once per search: `entries` are the QueueCore entries just marked
-- found (UserIds, QueueId, EnqueuedAt) and `now` is on their clock (QueueService's server time).
function RobloxEvents.queueFound(entries: { any }, now: number)
	for _, entry in entries do
		for _, userId in entry.UserIds or {} do
			local key = tostring(userId) .. ":" .. tostring(entry.EnqueuedAt)
			if not searches[key] then
				searches[key] = true
				searchCount += 1
				if searchCount > 5000 then
					table.clear(searches)
					searchCount = 0
				end
				local waited = math.max(0, now - (tonumber(entry.EnqueuedAt) or now))
				RobloxEvents.log(Players:GetPlayerByUserId(userId), "QueueTime", math.floor(waited * 10 + 0.5) / 10, tostring(entry.QueueId))
			end
		end
	end
end

-- A match started here: the humans present and the bot seats (rides on any player in the server).
function RobloxEvents.matchFill(queueId: string?, humans: number, bots: number)
	RobloxEvents.log(Players:GetPlayers()[1], "MatchFill", humans, tostring(queueId or "-"), tostring(bots))
end

-- A teleport try failed (`final` false: it is retried) or was given up (`final` true).
function RobloxEvents.teleportFailed(player: any, reason: string?, queueId: string?, final: boolean)
	RobloxEvents.log(player, "TeleportFailed", 1, tostring(reason or "Unknown"), tostring(queueId or "-"), if final then "GaveUp" else "Retry")
end

-- A match launch (reserve / record / teleport) failed on this server (rides on any player in the server).
function RobloxEvents.launchFailed(queueId: string?, reason: string?)
	RobloxEvents.log(Players:GetPlayers()[1], "TeleportFailed", 1, tostring(reason or "Unknown"), tostring(queueId or "-"), "Launch")
end

-- A player is kicked: the category only, never the message.
function RobloxEvents.kick(player: any, category: string)
	RobloxEvents.log(player, "Kick", 1, category)
end

-- A profile save failed: the save reason (Autosave / Leave / Shutdown ...) and the outcome kind.
function RobloxEvents.saveFailed(player: any, saveReason: string?, kind: string?)
	RobloxEvents.log(player, "SaveFailed", 1, tostring(saveReason or "-"), tostring(kind or "Failed"))
end

return table.freeze(RobloxEvents)
