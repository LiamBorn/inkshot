--!strict
--[[
	Commands/unfreeze: hands frozen players or bots their movement back (Actions.Unfreeze:
	Motion.End -> KidAir -> HandBackGrace). Targets that aren't frozen are skipped.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "unfreeze",
	Group = "Movement",
	Description = "Unlock frozen players",
	Order = 60,
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
	},
	Run = function(ctx: any, targets: { any }): any
		local actions = ctx.Actions
		local done: { any } = {}
		local failed: { string } = {}
		for _, target in targets do
			local ok, why = actions.Unfreeze(target)
			if ok then
				table.insert(done, target)
			else
				table.insert(failed, why or "Couldn't unfreeze")
			end
		end
		if #done == 0 then
			return ctx.Fail("%s", failed[1] or "Nobody to unfreeze")
		end
		local text = string.format("Unfroze %s", ctx.Describe(done))
		if #failed > 0 then
			text ..= string.format(" (%d skipped: %s)", #failed, failed[1])
		end
		return ctx.Ok("%s", text)
	end,
}
