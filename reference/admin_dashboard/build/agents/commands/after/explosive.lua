--!strict
--[[
	Commands/explosive: Explosives (admin dashboard 2026-10-14). Powers flag Explosive (Player attribute AdminExplosive):
	every shot that lands explodes (WeaponService:AdminBlast: the RPG's blast, server only).
	Bots too (the flag lives on their combatant).
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "explosive",
	Power = "Explosive",
	Label = "Explosives",
	Description = "Every shot that lands explodes (the RPG's blast)",
	Order = 141,
	Bots = true,
})
