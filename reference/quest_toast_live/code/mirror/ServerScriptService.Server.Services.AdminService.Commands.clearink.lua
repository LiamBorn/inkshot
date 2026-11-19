--!strict
--[[
	Commands/clearink — wipe all ink and reset the turf count (PLAN §6 Match and server).
	TurfGridService:ResetPaint() (every cell neutral, surfaces kept, a new paint session the clients follow) +
	PaintService:ResetMatchStats() (this match's turf points).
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
	tracks a ranked match (a wiped turf count would still be rated). Fails closed when the check can't run.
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
		return "This round is ranked: an admin can't wipe its ink"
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
			return "This round is ranked: an admin can't wipe its ink"
		end
	end
	return nil
end

return {
	Name = "clearink",
	Aliases = { "wipeink" },
	Group = "Match",
	Description = "Wipe all ink and reset the turf count",
	Order = 270,
	Guards = { roundGuard, rankedGuard },
	Run = function(ctx: any): any
		ctx.Services.TurfGridService:ResetPaint()
		ctx.Services.PaintService:ResetMatchStats()
		return ctx.Ok("Wiped all ink and reset the turf count")
	end,
}
