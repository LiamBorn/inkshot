--!strict
--[[
	Commands/tp: teleport players or bots next to another player or bot (in rows behind them, facing
	their way) through Actions.Teleport. The destination is skipped when the list includes it.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "tp",
	Group = "Movement",
	Description = "Teleport players to another player",
	Order = 40,
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
		{ Name = "to", Type = "Player", Needs = "Body", Options = { Bots = true } },
	},
	Run = function(ctx: any, targets: { any }, destination: any): any
		local actions = ctx.Actions
		local destinationId = actions.CombatantOf(destination)
		if destinationId == nil or actions.FeetOf(destination) == nil then
			return ctx.Fail("%s isn't in the round", tostring(destination.Name))
		end
		local movers: { any } = {}
		for _, target in targets do
			if actions.CombatantOf(target) ~= destinationId then
				table.insert(movers, target)
			end
		end
		if #movers == 0 then
			return ctx.Fail("Pick someone other than %s", ctx.Describe({ destination }))
		end
		local moved: { any } = {}
		local failed: { string } = {}
		for index, target in movers do
			local spot = actions.BesideOf(destination, index, #movers)
			local ok, why = false, string.format("%s isn't in the round", tostring(destination.Name))
			if spot ~= nil then
				ok, why = actions.Teleport(target, spot)
			end
			if ok then
				table.insert(moved, target)
			else
				table.insert(failed, why or "Couldn't teleport")
			end
		end
		if #moved == 0 then
			return ctx.Fail("%s", failed[1])
		end
		local text = string.format("Teleported %s to %s", ctx.Describe(moved), ctx.Describe({ destination }))
		if #failed > 0 then
			text ..= string.format(" (%d skipped: %s)", #failed, failed[1])
		end
		return ctx.Ok("%s", text)
	end,
}
