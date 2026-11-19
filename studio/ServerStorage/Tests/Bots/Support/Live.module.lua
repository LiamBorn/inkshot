--!strict
--[[
	Live — shared helpers for the Bots integration specs (playtest, Server datamodel, DevBridge):

		local S = Live.Services()
		local scale = Live.LoadScale()            -- >= 1: the server's frame rate against 60 fps
		local problem = Live.Clean(S, scale)      -- nil, or why a clean start was not possible
		Live.WaitFor(predicate, seconds)          -- condition waits (bounded)
		Live.Describe(S, id)                      -- one line about a bot for failure messages

	Time windows scale with load: bots simulate at most BotConfig.Tick.MaxDt per tick, so a slow
	server (a full Integration run, a playtest client in the same process) slows them in wall time.
	Clean ends any running match and waits for the lobby, removes BotService's bots, turns free roam
	off, clears BotService / MatchService test overrides and phase durations, re-enables respawns a
	previous spec left off, resets the paint and waits for the nav graph.
	Owner: Chat 17.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

export type Services = {
	BotService: any,
	CharacterService: any,
	DamageService: any,
	MapService: any,
	MatchService: any,
	ModeService: any,
	MovementValidationService: any,
	ObjectiveService: any,
	RespawnService: any,
	SpecialService: any,
	TeamService: any,
	TurfGridService: any,
	WeaponService: any,
}

local Live = {}

function Live.Services(): Services
	local folder = ServerScriptService.Server.Services
	local function get(name: string): any
		return (require :: any)(folder:WaitForChild(name))
	end
	return {
		BotService = get("BotService"),
		CharacterService = get("CharacterService"),
		DamageService = get("DamageService"),
		MapService = get("MapService"),
		MatchService = get("MatchService"),
		ModeService = get("ModeService"),
		MovementValidationService = get("MovementValidationService"),
		ObjectiveService = get("ObjectiveService"),
		RespawnService = get("RespawnService"),
		SpecialService = get("SpecialService"),
		TeamService = get("TeamService"),
		TurfGridService = get("TurfGridService"),
		WeaponService = get("WeaponService"),
	}
end

-- Waits until `predicate()` holds (checked every `step`, default 0.1 s) or `timeout` seconds pass.
function Live.WaitFor(predicate: () -> boolean, timeout: number, step: number?): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(step or 0.1)
	end
	return true
end

--[[
	A multiplier (1..4) for time windows: 60 fps over the server's measured frame rate (sampled for
	`window` seconds, default 0.5).
]]
function Live.LoadScale(window: number?): number
	local frames = 0
	local started = os.clock()
	local connection = RunService.Heartbeat:Connect(function()
		frames += 1
	end)
	task.wait(window or 0.5)
	connection:Disconnect()
	local fps = frames / math.max(os.clock() - started, 1e-3)
	return math.clamp(60 / math.max(fps, 1), 1, 4)
end

function Live.Idle(S: Services): boolean
	local phase = S.MatchService:GetPhase()
	return phase == "Waiting" or phase == "Lobby"
end

-- A clean start (see the header). Returns nil, or why it could not be reached.
function Live.Clean(S: Services, scale: number): string?
	if not Live.Idle(S) then
		pcall(function()
			S.MatchService:EndMatch("Bots spec clean start")
		end)
	end
	if not Live.WaitFor(function()
		return Live.Idle(S)
	end, 45 * scale, 0.25) then
		return "the match did not return to the lobby (phase " .. tostring(S.MatchService:GetPhase()) .. ")"
	end
	S.BotService:SetFreeRoam(false)
	S.BotService:SetEnvironmentOverrides(nil)
	S.BotService:RemoveAllBots()
	pcall(function()
		S.MatchService:SetEnvironmentOverrides(nil)
	end)
	pcall(function()
		S.MatchService:SetPhaseDurations(nil)
	end)
	if not S.RespawnService:IsEnabled() then
		S.RespawnService:SetEnabled(true) -- a previous spec left respawns off
	end
	S.TurfGridService:ResetPaint()
	S.BotService:ResetStats()
	if not Live.WaitFor(function()
		return S.BotService:IsNavReady()
	end, 30 * scale, 0.25) then
		return "the nav graph is not ready (" .. tostring(S.BotService:GetStats().NavError) .. ")"
	end
	return nil
end

-- Waits until every bot in `ids` is alive with a character; returns the ones that are not.
function Live.WaitAlive(S: Services, ids: { number }, timeout: number): { number }
	Live.WaitFor(function()
		for _, id in ids do
			if not S.DamageService:IsAlive(id) or S.CharacterService:GetRootPart(id) == nil then
				return false
			end
		end
		return true
	end, timeout)
	local missing: { number } = {}
	for _, id in ids do
		if not S.DamageService:IsAlive(id) or S.CharacterService:GetRootPart(id) == nil then
			table.insert(missing, id)
		end
	end
	return missing
end

local function vector(value: Vector3?): string
	if value == nil then
		return "nil"
	end
	return string.format("(%.0f,%.0f,%.0f)", value.X, value.Y, value.Z)
end

-- One line about a bot: mode, target, goal, body, weapon, gauge, ink, shots and rejections.
function Live.Describe(S: Services, id: number): string
	local info = S.BotService:GetBotInfo(id)
	if info == nil then
		return string.format("bot %d: not a BotService bot", id)
	end
	local root = S.CharacterService:GetRootPart(id)
	local maxHealth = S.DamageService:GetMaxHealth(id)
	return string.format(
		"bot %d %s/%s: mode %s target %s goal %s at %s state %s alive %s hp %.0f/%.0f ink %.0f gauge %.2f%s special %s shots %d (presses %d flicks %d rolls %d charged %d) rejects %s state rejects %s counters %s stuck %s",
		id,
		tostring(info.WeaponId),
		info.Difficulty,
		info.Mode,
		tostring(info.TargetId),
		vector(info.Goal),
		if root ~= nil then vector(root.Position) else "no root",
		CharacterState.GetName(S.CharacterService:GetState(id)),
		tostring(S.DamageService:IsAlive(id)),
		S.DamageService:GetHealth(id),
		maxHealth,
		S.CharacterService:GetInk(id),
		S.SpecialService:GetCharge(id),
		if S.SpecialService:IsReady(id) then " (ready)" else "",
		tostring(S.SpecialService:GetActive(id)),
		info.Shots,
		info.Presses,
		info.Flicks,
		info.Rolls,
		info.Charged,
		HttpService:JSONEncode(info.ShotRejects),
		HttpService:JSONEncode(info.StateRejects),
		HttpService:JSONEncode(info.Counters),
		table.concat(info.StuckSpots, " ")
	)
end

-- Describe() for several bots, one per line.
function Live.DescribeAll(S: Services, ids: { number }): string
	local lines: { string } = {}
	for _, id in ids do
		table.insert(lines, Live.Describe(S, id))
	end
	return table.concat(lines, "\n")
end

return table.freeze(Live)
