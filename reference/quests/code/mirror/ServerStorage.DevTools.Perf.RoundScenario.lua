--!strict
--[[
	RoundScenario — a real wave H round for measurements (Chat 37): the rotation's round (RotationConfig
	MinTeamSize per team: 5 v 5 since 2026-10-04 = 9 bots + the Studio player; Chat 37 measured 8 v 8) on a
	chosen map and mode, WITHOUT rewards, with the Studio player deployed.

		RoundScenario.Start({ MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Deploy = true }) -> description
		RoundScenario.Stop()   -- overrides cleared; the rotation keeps running (lobby, normal rounds)

	Safe recipe (handoff 31 §5.2: never end a round that started without NoRewards while a human plays):
	rotation off -> SetTestOverrides({ NoRewards = true, Maps = { { MapId, Modes = { ModeId } } }, ... }) ->
	rotation on (a fresh NoRewards round starts at once) -> wait for Playing -> RotationService:Deploy(player).
	Only inside the booted game VM (DevBridge "Perf" { Command = "Round" }).
	Owner: Chat 37.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

export type Options = {
	MapId: string?, -- default "TidewaterPlaza"
	ModeId: string?, -- default "TeamDeathmatch"
	Deploy: boolean?, -- default true: the first player deploys into the round
	RoundDuration: number?, -- default 600 s
	Seed: number?,
	Timeout: number?, -- seconds to wait for Playing (default 40)
}

local RoundScenario = {}

local function services(): { [string]: any }
	local folder = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local list: { [string]: any } = {}
	for _, name in { "RotationService", "MatchService", "BotService", "CharacterService" } do
		local module = folder:FindFirstChild(name)
		if module ~= nil then
			list[name] = (require :: any)(module)
		end
	end
	if list.CharacterService == nil or not list.CharacterService:IsStarted() then
		error("RoundScenario: services are not booted in this VM (run it through the DevBridge)", 0)
	end
	if list.RotationService == nil then
		error("RoundScenario: no RotationService in this build", 0)
	end
	return list
end

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return predicate()
		end
		task.wait(0.1)
	end
	return true
end

function RoundScenario.Start(options: Options?): { [string]: any }
	local opts: Options = options or {}
	local S = services()
	local rotation = S.RotationService
	local match = S.MatchService
	local mapId = opts.MapId or "TidewaterPlaza"
	local modeId = opts.ModeId or "TeamDeathmatch"
	rotation:SetEnabled(false)
	rotation:SetTestOverrides({
		NoRewards = true,
		Maps = { { MapId = mapId, Modes = { modeId } } },
		RoundDuration = opts.RoundDuration or 600,
		Seed = opts.Seed,
	})
	rotation:SetEnabled(true)
	local playing = waitFor(function(): boolean
		local state = rotation:Describe()
		return match:GetPhase() == "Playing" and state.MapId == mapId and state.ModeId == modeId
	end, opts.Timeout or 40)
	local result: { [string]: any } = { Playing = playing, MapId = mapId, ModeId = modeId }
	if playing and opts.Deploy ~= false then
		local player = Players:GetPlayers()[1]
		if player ~= nil then
			local ok, reason = rotation:Deploy(player)
			result.Deployed = ok
			result.DeployReason = reason
			waitFor(function(): boolean
				return player.Character ~= nil
			end, 10)
			result.Character = player.Character ~= nil
		else
			result.Deployed = false
			result.DeployReason = "NoPlayer"
		end
	end
	result.Bots = #S.BotService:GetBots()
	result.Phase = match:GetPhase()
	return result
end

-- Clears the overrides (the next round is a normal one; the player returns to the lobby then).
function RoundScenario.Stop(): string
	local S = services()
	S.RotationService:SetTestOverrides(nil)
	return "overrides cleared"
end

return RoundScenario
