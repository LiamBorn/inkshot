--!strict
--[[
	Commands/bring (alias tphere): teleport players or bots next to you (in rows behind you, facing your
	way) through Actions.Teleport. You are skipped when the list includes you.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "bring",
	Aliases = { "tphere" },
	Group = "Movement",
	Description = "Teleport players next to you",
	Order = 20,
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
	},
	Run = function(ctx: any, targets: { any }): any
		local actions = ctx.Actions
		local callerId = actions.CombatantOf(ctx.Caller)
		if callerId == nil or actions.FeetOf(ctx.Caller) == nil then
			return ctx.Fail("You aren't in the round")
		end
		local others: { any } = {}
		for _, target in targets do
			if actions.CombatantOf(target) ~= callerId then
				table.insert(others, target)
			end
		end
		if #others == 0 then
			return ctx.Fail("Pick someone other than yourself")
		end
		local moved: { any } = {}
		local failed: { string } = {}
		for index, target in others do
			local spot = actions.BesideOf(ctx.Caller, index, #others)
			local ok, why = false, "You aren't in the round"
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
		local text = string.format("Brought %s to you", ctx.Describe(moved))
		if #failed > 0 then
			text ..= string.format(" (%d skipped: %s)", #failed, failed[1])
		end
		return ctx.Ok("%s", text)
	end,
}
