--!strict
--[[
	Commands/fly: toggles admin flight (Actions.SetFly: the AdminFly attribute + the movement-check
	exemption). One switch for the whole list: on unless every target already flies, then off. WASD
	follows the camera, Space goes up, Ctrl down, Shift faster. Bots can't fly.
	(admin dashboard 2026-10-14, commands helper) [state = on | off | toggle]: on / off set it for everyone listed;
	toggle (the default) is the old switch, so `fly` / `fly <players>` work as before.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §4.2, §6; PLAN §6).
]]

return {
	Name = "fly",
	Group = "Movement",
	Description = "Flight on, off or toggle (Space up, Ctrl down, Shift faster)",
	Order = 10,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Needs = "Body" },
		{ Name = "state", Type = "Choice", Optional = true, Default = "toggle", Options = { Choices = { "on", "off", "toggle" } } },
	},
	Run = function(ctx: any, targets: { any }, state: string?): any
		local actions = ctx.Actions
		local players: { any } = {}
		local failed: { string } = {}
		for _, target in targets do
			if target.Kind == "Bot" then
				table.insert(failed, string.format("%s is a bot: bots can't fly", tostring(target.Name)))
			else
				table.insert(players, target)
			end
		end
		local on = false
		for _, target in players do
			if not actions.IsFlying(target) then
				on = true
				break
			end
		end
		if state == "on" then
			on = true
		elseif state == "off" then
			on = false
		end
		local switched: { any } = {}
		for _, target in players do
			local ok, why = actions.SetFly(target, on)
			if ok then
				table.insert(switched, target)
			else
				table.insert(failed, why or "Couldn't switch flight")
			end
		end
		if #switched == 0 then
			return ctx.Fail("%s", failed[1] or "Nobody to fly")
		end
		local text = if on
			then string.format("Flying: %s (Space up, Ctrl down, Shift faster)", ctx.Describe(switched))
			else string.format("Landed: %s", ctx.Describe(switched))
		if #failed > 0 then
			text ..= string.format(" (%d skipped: %s)", #failed, failed[1])
		end
		return ctx.Ok("%s", text)
	end,
}
