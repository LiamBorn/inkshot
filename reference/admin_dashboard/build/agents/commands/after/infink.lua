--!strict
--[[
	Commands/infink: Infinite Ink (admin dashboard 2026-10-14). Powers flag InfInk (Player attribute AdminInfInk):
	no ink cost and no reloads (CharacterService.TryConsumeInk, WeaponService).
	Bots too (the flag lives on their combatant).
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "infink",
	Power = "InfInk",
	Label = "Infinite Ink",
	Description = "Infinite ink: no ink cost, no reloads",
	Order = 140,
	Bots = true,
})
