--!strict
--[[
	Commands/to (alias goto): teleport yourself next to a player or bot (2.5 studs behind them, facing
	the same way) through Actions.Teleport.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "to",
	Aliases = { "goto" },
	Group = "Movement",
	Description = "Teleport yourself next to a player",
	Order = 30,
	Args = {
		{ Name = "player", Type = "Player", Needs = "Body", Options = { Bots = true } },
	},
	Run = function(ctx: any, target: any): any
		local actions = ctx.Actions
		local callerId = actions.CombatantOf(ctx.Caller)
		if callerId == nil or actions.FeetOf(ctx.Caller) == nil then
			return ctx.Fail("You aren't in the round")
		end
		if actions.CombatantOf(target) == callerId then
			return ctx.Fail("You're already there")
		end
		local spot = actions.BesideOf(target)
		if spot == nil then
			return ctx.Fail("%s isn't in the round", tostring(target.Name))
		end
		local ok, why = actions.Teleport(ctx.Caller, spot)
		if not ok then
			return ctx.Fail("%s", why or "Couldn't teleport you")
		end
		return ctx.Ok("Teleported you to %s", ctx.Describe({ target }))
	end,
}
