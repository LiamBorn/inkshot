--!strict
--[[
	Commands/admins — who is an admin (the AdminConfig list), and which of them are in this server
	(PLAN §6 Moderation and tools). Only admins can run it, so the list never reaches anyone else.
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2.
]]

return {
	Name = "admins",
	Group = "Tools",
	Description = "Who is an admin",
	Order = 920,
	Args = {},
	Run = function(ctx: any): any
		local players: { any } = if type(ctx.Env) == "table" and type(ctx.Env.Players) == "table" then ctx.Env.Players else {}
		local lines: { string } = {}
		local here = 0
		for _, userId in ctx.Admins:List() do
			local found: any = nil
			for _, player in players do
				if player.UserId == userId then
					found = player
					break
				end
			end
			if found ~= nil then
				here += 1
				local name = if type(found.Name) == "string" then found.Name else "?"
				table.insert(lines, string.format("%s (%d), in this server", name, userId))
			else
				table.insert(lines, string.format("%d", userId))
			end
		end
		return ctx.Lines(string.format("%d admins, %d in this server", #lines, here), lines)
	end,
}
