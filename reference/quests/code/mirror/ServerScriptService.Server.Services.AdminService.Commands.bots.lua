--!strict
--[[
	Commands/bots — how many players per team bots fill up to (PLAN §6 Match and server).
	* Rotation on: RotationService:SetTestOverrides with MinTeamSize = perTeam, MERGED with the current overrides
	  (SetTestOverrides replaces them all; Describe().Overrides holds them). The next team fill (at most 2 s later
	  in a round) adds or removes rotation bots; humans count, and teams still grow for humans up to MaxPlayers.
	  Tests clear the overrides when they hand the rotation back.
	* Rotation off: BotService:FillTeams(perTeam, BotConfig.DefaultDifficulty) on the current teams (free-for-all:
	  perTeam is the total).
	Refused while tests hold the rotation paused or inside a match phase transition.
	Refused on a ranked round (rankedGuard; live check 2026-10-08).
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, PLAN §6.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)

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
	tracks a ranked match (bots added to a ranked round would still be rated). Fails closed when the check can't run.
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
		return "This round is ranked: an admin can't change its bots"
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
			return "This round is ranked: an admin can't change its bots"
		end
	end
	return nil
end

-- The rotation's current test overrides, as a fresh table to merge into.
local function currentOverrides(rotation: any): { [string]: any }
	local current: any = nil
	if type(rotation.GetTestOverrides) == "function" then
		current = rotation:GetTestOverrides()
	else
		local described = rotation:Describe()
		current = if type(described) == "table" then described.Overrides else nil
	end
	return if type(current) == "table" then table.clone(current) else {}
end

return {
	Name = "bots",
	Aliases = { "botfill" },
	Group = "Match",
	Description = "How many players per team bots fill up to",
	Order = 260,
	Args = {
		{ Name = "per team", Type = "Number", Options = { Min = 0, Max = 8, Integer = true, Presets = { 0, 2, 4, 5, 8 } } },
	},
	Guards = { roundGuard, rankedGuard },
	Run = function(ctx: any, perTeam: number): any
		local rotation = ctx.Services.RotationService
		if rotation:IsEnabled() then
			local overrides = currentOverrides(rotation)
			overrides.MinTeamSize = perTeam
			rotation:SetTestOverrides(overrides)
			return ctx.Ok("Bots now fill each team to %d", perTeam)
		end
		ctx.Services.BotService:FillTeams(perTeam, BotConfig.DefaultDifficulty)
		return ctx.Ok("Filled each team to %d with bots", perTeam)
	end,
}
