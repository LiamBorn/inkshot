--!strict
--[[
	Commands/kill (alias splat) — splats players or bots in the round (PLAN §6 Players).
	DamageService:ResetHealth first (it clears the combat history, so nobody gets an assist), then
	DamageService:Kill(id, "System") with no attacker, so nobody gets the splat either. It counts as a
	death: in Gun Game the victim is demoted, and in Duel it can end the round. Targets that are
	already splatted are skipped.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players).
]]

local Guards = require(script.Parent.Parent.Guards)

return {
	Name = "kill",
	Aliases = { "splat" },
	Group = "Players",
	Description = "Splat players or bots; nobody gets the kill",
	Order = 100,
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local DamageService = ctx.Services.DamageService
		local splatted: { any } = {}
		local skipped: { any } = {}
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id ~= nil and DamageService:IsAlive(id) then
				DamageService:ResetHealth(id)
				DamageService:Kill(id, "System")
				table.insert(splatted, target)
			else
				table.insert(skipped, target)
			end
		end
		if #splatted == 0 then
			return ctx.Fail("Already splatted: %s", ctx.Describe(targets))
		end
		if #skipped > 0 then
			return ctx.Ok("Splatted %s (already splatted: %s)", ctx.Describe(splatted), ctx.Describe(skipped))
		end
		return ctx.Ok("Splatted %s", ctx.Describe(splatted))
	end,
}
