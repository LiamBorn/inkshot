--!strict
--[[
	Commands/time — set the round timer (PLAN §6 Match and server).
	MatchService:SetTimeRemaining(seconds, { NoRewards = shorter }): RegulationEndsAt moves, the phase switches
	between Playing and FinalPhase as needed, the one-minute call-out re-arms, MatchEndsAt / PhaseEndsAt replicate.
	A round cut short pays no rewards (Source "Test"): otherwise `time 5` would pay a full share for a short round.
	Lengthening keeps the rewards. Only while the round is played (not in overtime).
	Refused while tests hold the rotation paused or inside a match phase transition.
	Refused on a ranked round (rankedGuard; live check 2026-10-08).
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

--[[
	(live check, admin panel 2026-10-08) RankedService rates a ranked match on MatchEnded whatever its Source or
	NoRewards, so admins keep their hands off one: the running match's settings say Ranked, or RankedService
	tracks a ranked match (a cut-short or stretched round would still be rated). Fails closed when the check can't run.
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
		return "This round is ranked: an admin can't change its timer"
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
			return "This round is ranked: an admin can't change its timer"
		end
	end
	return nil
end

local REASONS: { [string]: string } = {
	NotLive = "The round timer only runs while the round is played",
	NoMatch = "No round is being played",
	Overtime = "The round is in overtime",
	Busy = "The round is changing phase: try again in a moment",
	NotRunning = "The match system isn't running",
}

local function clock(seconds: number): string
	local whole = math.floor(seconds + 0.5)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return {
	Name = "time",
	Aliases = { "timer" },
	Group = "Match",
	Description = "Set the round timer",
	Order = 230,
	Args = {
		{ Name = "seconds", Type = "Number", Options = { Min = 5, Max = 600, Integer = true, Presets = { 30, 60, 120, 300 } } },
	},
	Guards = { roundGuard, rankedGuard },
	Run = function(ctx: any, seconds: number): any
		local match = ctx.Services.MatchService
		local before = match:GetTimeRemaining()
		local shorter = type(before) == "number" and seconds < before
		local ok, reason = match:SetTimeRemaining(seconds, { NoRewards = shorter })
		if not ok then
			return ctx.Fail(REASONS[tostring(reason)] or "Couldn't set the timer (%s)", tostring(reason))
		end
		if shorter then
			return ctx.Ok("%s left in the round (cut short: no rewards this round)", clock(seconds))
		end
		return ctx.Ok("%s left in the round", clock(seconds))
	end,
}
