--!strict
--[[
	Commands/fastrespawn: Instant Respawn (admin dashboard 2026-10-14). Powers flag FastRespawn (Player attribute AdminFastRespawn):
	RESPAWN NOW is ready at once and the auto respawn comes after 1.5 s (RespawnService).
	Bots too (the flag lives on their combatant).
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "fastrespawn",
	Power = "FastRespawn",
	Label = "Instant Respawn",
	Description = "Respawn ready at once after a splat (auto respawn in 1.5 s)",
	Order = 145,
	Bots = true,
})
