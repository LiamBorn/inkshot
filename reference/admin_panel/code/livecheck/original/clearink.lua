--!strict
--[[
	Commands/clearink — wipe all ink and reset the turf count (PLAN §6 Match and server).
	TurfGridService:ResetPaint() (every cell neutral, surfaces kept, a new paint session the clients follow) +
	PaintService:ResetMatchStats() (this match's turf points).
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

return {
	Name = "clearink",
	Aliases = { "wipeink" },
	Group = "Match",
	Description = "Wipe all ink and reset the turf count",
	Order = 270,
	Guards = { roundGuard },
	Run = function(ctx: any): any
		ctx.Services.TurfGridService:ResetPaint()
		ctx.Services.PaintService:ResetMatchStats()
		return ctx.Ok("Wiped all ink and reset the turf count")
	end,
}
