--!strict
--[[
	Commands/oneshot: One-Shot Splats (admin dashboard 2026-10-14). Powers flag OneShot (Player attribute AdminOneShot):
	every weapon or bomb hit splats (DamageService.ApplyDamage; invulnerable, spawn protection and teams still apply).
	Bots too (the flag lives on their combatant).
	Args: [players = me] [state = on | off | toggle]; toggle is off only when every target already has it. A lobby
	target gets it too and the answer says " · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.flag({
	Name = "oneshot",
	Power = "OneShot",
	Label = "One-Shot Splats",
	Description = "Every weapon or bomb hit splats",
	Order = 142,
	Bots = true,
})
