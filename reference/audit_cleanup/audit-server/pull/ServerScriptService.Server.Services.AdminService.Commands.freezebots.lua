--!strict
--[[
	Commands/freezebots: freeze or unfreeze every bot (admin dashboard 2026-10-14, PLAN §5.2 N14).
	BotService:SetFrozen(on) / :IsFrozen() (the match helper's API: the bots' brains pause; it sets the ReplicatedStorage
	attribute BotsFrozen). Feature-detected: until the API exists the command answers "Not available yet".
	Args: [state = on | off | toggle] (on = frozen). Owner: commands helper.
	Contract: reference/admin_dashboard/build/CONTRACT.md §3, §5.
]]

return {
	Name = "freezebots",
	Group = "Match",
	Description = "Freeze or unfreeze every bot",
	Order = 286,
	Args = {
		{ Name = "state", Type = "Choice", Optional = true, Default = "toggle", Options = { Choices = { "on", "off", "toggle" } } },
	},
	Run = function(ctx: any, state: string?): any
		local bots = ctx.Services.BotService
		if type(bots) ~= "table" or type(bots.SetFrozen) ~= "function" or type(bots.IsFrozen) ~= "function" then
			return ctx.Fail("Not available yet: bots can't be frozen")
		end
		local frozen = bots:IsFrozen() == true
		local wanted = if state == "on" then true elseif state == "off" then false else not frozen
		if wanted == frozen then
			return ctx.Ok("Bots are already %s", if frozen then "frozen" else "moving")
		end
		local called, result, reason = pcall(bots.SetFrozen, bots, wanted)
		if not called then
			ctx.Log("SetFrozen(%s) failed: %s", tostring(wanted), tostring(result))
			return ctx.Fail("Couldn't %s the bots", if wanted then "freeze" else "unfreeze")
		end
		if result == false then
			return ctx.Fail("%s", if type(reason) == "string" and reason ~= "" then reason else "Couldn't change the bots")
		end
		return ctx.Ok("%s", if wanted then "Bots frozen" else "Bots moving again")
	end,
}
