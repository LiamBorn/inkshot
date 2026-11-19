--!strict
--[[
	Commands/autoaim: Auto Aim (admin dashboard 2026-10-14). Powers flag AutoAim (Player attribute AdminAutoAim):
	the pad's aim assist at full strength on mouse (client AimSolver; hit checks unchanged).
	Players only: a bot is refused ("Bots can't use Auto Aim").
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "autoaim",
	Power = "AutoAim",
	Label = "Auto Aim",
	Description = "Full aim assist on mouse (players only)",
	Order = 146,
	Bots = false,
})
