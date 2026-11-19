--!strict
--[[
	Commands/charge — fills the special gauge and lifts the 5 s special lock (PLAN §6 Players).
	SpecialService:SetCharge(id, 1) (a full gauge: ready) + SpecialService:ClearLock(id) (SpecialLockedUntil
	cleared), so the special can be used at once. Splatted targets are skipped.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players).
]]

local Guards = require(script.Parent.Parent.Guards)

return {
	Name = "charge",
	Group = "Players",
	Description = "Fill the special gauge and lift the special lock",
	Order = 125,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Needs = "Body" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local DamageService = ctx.Services.DamageService
		local SpecialService = ctx.Services.SpecialService
		local charged: { any } = {}
		local skipped: { any } = {}
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id ~= nil and DamageService:IsAlive(id) then
				SpecialService:SetCharge(id, 1)
				SpecialService:ClearLock(id)
				table.insert(charged, target)
			else
				table.insert(skipped, target)
			end
		end
		if #charged == 0 then
			return ctx.Fail("Can't charge %s right now (splatted)", ctx.Describe(targets))
		end
		if #skipped > 0 then
			return ctx.Ok("Special ready for %s; %s splatted", ctx.Describe(charged), ctx.Describe(skipped))
		end
		return ctx.Ok("Special ready for %s", ctx.Describe(charged))
	end,
}
