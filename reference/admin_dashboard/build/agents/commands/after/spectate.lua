--!strict
--[[
	Commands/spectate: watch a player's camera (admin dashboard 2026-10-14, PLAN §5.2 N13).
	Sets the session power Spectate on the CALLER (AdminService.Powers: Player attribute AdminSpectate = the target's
	UserId as a string). The server only checks the target; the camera follow is the client's (the movement helper's
	spectate module), and clearing the attribute gives the camera back. No player = off. Works from the lobby; the
	target must be a player in the round (Needs = "Body"), not you.
	Args: [player] (none = off). Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5.
]]

local Powers = require(script.Parent.Parent.Powers)

return {
	Name = "spectate",
	Group = "Tools",
	Description = "Watch a player's camera (no player: back to yours)",
	Order = 935,
	Args = {
		{ Name = "player", Type = "Player", Optional = true, Needs = "Body" },
	},
	Run = function(ctx: any, target: any?): any
		local caller = ctx.Caller
		if target == nil then
			if Powers.ForPlayer(caller).Spectate ~= nil then
				Powers.SetForPlayer(caller, "Spectate", nil)
			end
			return ctx.Ok("Spectate off")
		end
		if target.Kind ~= "Player" or target.Player == nil then
			return ctx.Fail("Bots can't be spectated")
		end
		if target.Player == caller or target.UserId == caller.UserId then
			return ctx.Fail("You can't spectate yourself")
		end
		if ctx.CombatantOf(target) == nil then
			return ctx.Fail("%s isn't in the round", tostring(target.Name))
		end
		Powers.SetForPlayer(caller, "Spectate", string.format("%d", target.UserId))
		return ctx.Ok("Spectating %s", tostring(target.Name))
	end,
}
