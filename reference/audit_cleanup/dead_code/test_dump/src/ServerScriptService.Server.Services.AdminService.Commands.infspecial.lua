--!strict
--[[
	Commands/infspecial: Infinite Special (admin dashboard 2026-10-14). Powers flag InfSpecial (Player attribute AdminInfSpecial):
	the special is always charged, with no lock (SpecialService).
	Bots too (the flag lives on their combatant).
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "infspecial",
	Power = "InfSpecial",
	Label = "Infinite Special",
	Description = "The special is always ready",
	Order = 144,
	Bots = true,
})
