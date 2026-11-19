--!strict
--[[
	Commands/startround — a new round now (PLAN §6 Match and server).
	* Rotation on: RotationService:StartNextRound(). The running round closes at once (an open vote locks, every
	  human goes back to the lobby, its bots leave), its match is abandoned (no results, so nothing is paid) and the
	  next round starts: the pinned map / mode (`map`, `mode`), else the vote's pick, else a random one.
	* Rotation off: MatchService:StartMatch, only from Waiting / Lobby, on the last round's mode and map (else
	  MatchConfig.AutoRotation, else its fallback), bots filling the teams, NoRewards + Source "Test" (a round an
	  admin starts never pays).
	Refused while tests hold the rotation paused or inside a match phase transition.
	Refused on a ranked round (rankedGuard; live check 2026-10-08).
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, PLAN §6.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)

-- Round commands wait while tests hold the rotation paused or a match phase transition runs.
local function roundGuard(ctx: any): string?
	local services = ctx.Services
	local rotation = if services then services.RotationService else nil
	local match = if services then services.MatchService else nil
	if rotation == nil or match == nil or rotation.IsSuspendedForTests == nil or match.IsTransitioning == nil then
		return "The round controls aren't available"
	end
	if rotation:IsSuspendedForTests() then
		return "Tests are running: try again when they finish"
	end
	if match:IsTransitioning() then
		return "The round is changing phase: try again in a moment"
	end
	return nil
end

--[[
	(live check, admin panel 2026-10-08) RankedService rates a ranked match on MatchEnded whatever its Source or
	NoRewards, so admins keep their hands off one: the running match's settings say Ranked, or RankedService
	tracks a ranked match (voiding a ranked round would spare its losers). Fails closed when the check can't run.
]]
local function rankedGuard(ctx: any): string?
	local services = ctx.Services
	local match = if services then services.MatchService else nil
	if match == nil or type(match.GetMatchSettings) ~= "function" then
		return "The round controls aren't available"
	end
	local ok, settings = pcall(match.GetMatchSettings, match)
	if not ok then
		return "Couldn't check whether this round is ranked"
	end
	if type(settings) == "table" and settings.Ranked == true then
		return "A ranked round is running: an admin can't replace it"
	end
	local found, ranked = pcall(function(): any
		return services.RankedService
	end)
	if found and type(ranked) == "table" and type(ranked.GetActiveMatch) == "function" then
		local checked, active = pcall(ranked.GetActiveMatch, ranked)
		if not checked then
			return "Couldn't check whether this round is ranked"
		end
		if active ~= nil then
			return "A ranked round is running: an admin can't replace it"
		end
	end
	return nil
end

local function mapName(ctx: any, mapId: string): string
	local maps = if type(ctx.Env) == "table" then ctx.Env.MapInfo else nil
	if type(maps) == "table" then
		for key, info in maps do
			if type(info) == "table" and (info.Id == mapId or key == mapId) and type(info.DisplayName) == "string" then
				return info.DisplayName
			end
		end
	end
	return mapId
end

local function modeName(ctx: any, modeId: string): string
	local catalog = if type(ctx.Env) == "table" then ctx.Env.ModeCatalog else nil
	if type(catalog) == "table" then
		if type(catalog.Get) == "function" then
			local ok, entry = pcall(catalog.Get, modeId)
			if ok and type(entry) == "table" and type(entry.DisplayName) == "string" then
				return entry.DisplayName
			end
		else
			for _, entry in catalog do
				if type(entry) == "table" and entry.Id == modeId and type(entry.DisplayName) == "string" then
					return entry.DisplayName
				end
			end
		end
	end
	return modeId
end

local NEXT_ROUND_REASONS: { [string]: string } = {
	Busy = "The round is changing phase: try again in a moment",
	AbortFailed = "The running round couldn't be stopped",
	Retrying = "The next round couldn't start yet; the rotation keeps trying",
	Disabled = "The rotation is off",
}

type Choice = { ModeId: string, MapId: string }

-- Rotation off: the last round's mode and map, then MatchConfig.AutoRotation, then its fallback.
local function choices(match: any): { Choice }
	local list: { Choice } = {}
	local ok, last = pcall(function(): any
		return match:GetLastResults()
	end)
	if ok and type(last) == "table" and type(last.ModeId) == "string" and type(last.MapId) == "string" then
		table.insert(list, { ModeId = last.ModeId, MapId = last.MapId })
	end
	for _, entry in MatchConfig.AutoRotation do
		table.insert(list, { ModeId = entry.ModeId, MapId = entry.MapId })
	end
	local fallback = MatchConfig.AutoRotationFallback
	if fallback ~= nil then
		table.insert(list, { ModeId = fallback.ModeId, MapId = fallback.MapId })
	end
	return list
end

local function playable(ctx: any, choice: Choice): boolean
	local ok, result = pcall(function(): boolean
		local maps, modes = ctx.Services.MapService, ctx.Services.ModeService
		return modes:Get(choice.ModeId) ~= nil and maps:HasMap(choice.MapId) and maps:SupportsMode(choice.MapId, choice.ModeId)
	end)
	return ok and result == true
end

return {
	Name = "startround",
	Aliases = { "newround" },
	Group = "Match",
	Description = "Start a new round now (the current one ends with no rewards)",
	Order = 200,
	Guards = { roundGuard, rankedGuard },
	Run = function(ctx: any): any
		local match = ctx.Services.MatchService
		local rotation = ctx.Services.RotationService
		if rotation:IsEnabled() then
			local ok, reason = rotation:StartNextRound()
			if not ok then
				return ctx.Fail(NEXT_ROUND_REASONS[tostring(reason)] or "Couldn't start the next round (%s)", tostring(reason))
			end
			local settings = match:GetMatchSettings()
			if type(settings) == "table" and type(settings.ModeId) == "string" and type(settings.MapId) == "string" then
				return ctx.Ok("Started the next round: %s on %s", modeName(ctx, settings.ModeId), mapName(ctx, settings.MapId))
			end
			return ctx.Ok("Started the next round")
		end
		local phase = match:GetPhase()
		if phase ~= "Waiting" and phase ~= "Lobby" then
			return ctx.Fail("A round is already running (%s): use endround first", tostring(phase))
		end
		local problem: string? = nil
		for _, choice in choices(match) do
			if playable(ctx, choice) then
				local ok, result = pcall(match.StartMatch, match, {
					ModeId = choice.ModeId,
					MapId = choice.MapId,
					BotFill = true,
					NoRewards = true,
					Source = "Test",
				})
				if ok then
					return ctx.Ok("Started %s on %s with bots (no rewards)", modeName(ctx, choice.ModeId), mapName(ctx, choice.MapId))
				end
				problem = tostring(result)
				ctx.Log("StartMatch %s on %s refused: %s", choice.ModeId, choice.MapId, problem)
			end
		end
		return ctx.Fail(if problem ~= nil then "Couldn't start a round" else "No mode and map can be played here")
	end,
}
