--!strict
--[[
	Commands/endround — end the round now and show its results (PLAN §6 Match and server).
	MatchService:EndMatch("Ended by an admin", { Winner = winner, NoRewards = true }): Ended -> Results ->
	Resetting as usual, but the results grant nothing (Source "Test": ending early can't farm XP or coins; an end in
	Loading / Intro would otherwise pay everyone a full share). The optional winner (a TeamId of the running
	match) replaces the mode's pick. Refused when there is nothing to end (Waiting / Lobby, or already Ended /
	Results / Resetting: EndMatch returns false), while tests hold the rotation paused, inside a phase transition,
	and for a winner the mode can't have (free-for-all).
	Refused on a ranked round (rankedGuard; live check 2026-10-08).
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, PLAN §6.
]]

local REASON = "Ended by an admin"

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
	tracks a ranked match (an end would still be rated). Fails closed when the check can't run.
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
		return "This round is ranked: an admin can't end it"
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
			return "This round is ranked: an admin can't end it"
		end
	end
	return nil
end

local function teamName(ctx: any, teamId: number): string
	local teams = if type(ctx.Env) == "table" then ctx.Env.Teams else nil
	if type(teams) == "table" then
		for _, team in teams do
			if type(team) == "table" and team.Id == teamId and type(team.Name) == "string" then
				return team.Name
			end
		end
	end
	return "Team " .. tostring(teamId)
end

return {
	Name = "endround",
	Aliases = { "end" },
	Group = "Match",
	Description = "End the round now and show the results (no rewards)",
	Order = 210,
	Confirm = true,
	Args = {
		{ Name = "winner", Type = "Team", Optional = true },
	},
	Guards = { roundGuard, rankedGuard },
	Run = function(ctx: any, winner: number?): any
		local match = ctx.Services.MatchService
		local phase = match:GetPhase()
		if phase == "Waiting" or phase == "Lobby" then
			return ctx.Fail("No round is running")
		end
		if phase == "Ended" or phase == "Results" or phase == "Resetting" then
			return ctx.Fail("The round is already over")
		end
		local called, ended = pcall(match.EndMatch, match, REASON, { Winner = winner, NoRewards = true })
		if not called then
			ctx.Log("EndMatch refused: %s", tostring(ended))
			if winner ~= nil then
				return ctx.Fail("%s can't win this round", teamName(ctx, winner))
			end
			return ctx.Fail("Couldn't end the round")
		end
		if ended ~= true then
			return ctx.Fail("There's no round to end")
		end
		if winner ~= nil then
			return ctx.Ok("Ended the round: %s wins (no rewards)", teamName(ctx, winner))
		end
		return ctx.Ok("Ended the round (no rewards)")
	end,
}
