--!strict
--[[
	Commands/rotation: the round rotation on or off (admin dashboard 2026-10-14, PLAN §5.2 N14).
	RotationService:SetRoundsEnabled(on) / :AreRoundsEnabled() (the match helper's API; it sets the ReplicatedStorage
	attribute RotationOff = not on). Off: no new round starts on its own after the running one, which is never touched;
	on: the next round starts at once. NOT RotationService:SetEnabled, which aborts the running round. Feature-detected:
	until the API exists the command answers "Not available yet". Refused while tests hold the rotation paused.
	Args: [state = on | off | toggle] (on = rounds keep coming). Owner: commands helper.
	Contract: reference/admin_dashboard/build/CONTRACT.md §3, §5.
]]

return {
	Name = "rotation",
	Group = "Match",
	Description = "Turn the round rotation on or off",
	Order = 287,
	Args = {
		{ Name = "state", Type = "Choice", Optional = true, Default = "toggle", Options = { Choices = { "on", "off", "toggle" } } },
	},
	Run = function(ctx: any, state: string?): any
		local rotation = ctx.Services.RotationService
		if type(rotation) ~= "table" or type(rotation.SetRoundsEnabled) ~= "function" or type(rotation.AreRoundsEnabled) ~= "function" then
			return ctx.Fail("Not available yet: the rotation can't be switched")
		end
		if type(rotation.IsSuspendedForTests) == "function" and rotation:IsSuspendedForTests() then
			return ctx.Fail("Tests are running: try again when they finish")
		end
		local enabled = rotation:AreRoundsEnabled() == true
		local wanted = if state == "on" then true elseif state == "off" then false else not enabled
		if wanted == enabled then
			return ctx.Ok("The round rotation is already %s", if enabled then "on" else "off")
		end
		local called, result, reason = pcall(rotation.SetRoundsEnabled, rotation, wanted)
		if not called then
			ctx.Log("SetRoundsEnabled(%s) failed: %s", tostring(wanted), tostring(result))
			return ctx.Fail("Couldn't switch the rotation")
		end
		if result == false then
			return ctx.Fail("%s", if type(reason) == "string" and reason ~= "" then reason else "Couldn't switch the rotation")
		end
		return ctx.Ok("%s", if wanted then "Round rotation on" else "Round rotation off: no new round starts after this one")
	end,
}
