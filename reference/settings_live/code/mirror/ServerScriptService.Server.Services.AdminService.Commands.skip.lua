--!strict
--[[
	Commands/skip — skip the current phase: loading, intro, finish, results or the map vote (PLAN §6).
	* Rotation on, MatchService Results: RotationService:SkipVote() — on the results screen the map vote opens at
	  once (MatchService's Results phase then ends with the vote); during the vote it locks at once and the next
	  round loads after the reveal. Once the vote has locked, the Results phase itself is skipped.
	* Otherwise MatchService:SkipPhase(): the phase ends now the way its timer would (Results still passes through
	  Resetting).
	Never during play (Playing / FinalPhase / overtime: use `time` or `endround`), so it never ends a round early.
	Refused while tests hold the rotation paused or inside a match phase transition.
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, PLAN §6.
]]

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

local LABELS: { [string]: string } = {
	Lobby = "the lobby countdown",
	Loading = "the loading screen",
	Intro = "the intro",
	Ended = "the finish",
	Results = "the results",
	Resetting = "the reset",
}

return {
	Name = "skip",
	Aliases = { "next" },
	Group = "Match",
	Description = "Skip the current phase: intro, results or map vote",
	Order = 220,
	Guards = { roundGuard },
	Run = function(ctx: any): any
		local match = ctx.Services.MatchService
		local rotation = ctx.Services.RotationService
		local phase = match:GetPhase()
		if phase == "Playing" or phase == "FinalPhase" then
			return ctx.Fail("The round is being played: use time or endround")
		end
		if phase == "Results" and rotation:IsEnabled() then
			local ok, what = rotation:SkipVote()
			if ok and what == "Opened" then
				return ctx.Ok("Skipped the results: the map vote is open")
			elseif ok and what == "Locked" then
				return ctx.Ok("Locked the map vote: the next round is on its way")
			end
		end
		if match:SkipPhase() then
			return ctx.Ok("Skipped %s", LABELS[phase] or tostring(phase))
		end
		return ctx.Fail("Nothing to skip right now")
	end,
}
