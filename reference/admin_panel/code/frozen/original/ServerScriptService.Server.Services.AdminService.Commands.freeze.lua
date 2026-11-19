--!strict
--[[
	Commands/freeze: locks players' or bots' movement and firing where they stand (Actions.Freeze:
	SpecialLocked + SpecialService.Motion + the AdminFrozen attribute) until unfreeze, death or respawn.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "freeze",
	Group = "Movement",
	Description = "Lock players' movement and firing",
	Order = 50,
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
	},
	Run = function(ctx: any, targets: { any }): any
		local actions = ctx.Actions
		local done: { any } = {}
		local failed: { string } = {}
		for _, target in targets do
			local ok, why = actions.Freeze(target)
			if ok then
				table.insert(done, target)
			else
				table.insert(failed, why or "Couldn't freeze")
			end
		end
		if #done == 0 then
			return ctx.Fail("%s", failed[1] or "Nobody to freeze")
		end
		local text = string.format("Froze %s", ctx.Describe(done))
		if #failed > 0 then
			text ..= string.format(" (%d skipped: %s)", #failed, failed[1])
		end
		return ctx.Ok("%s", text)
	end,
}
