--!strict
--[[
	Commands/speed: Speed (admin dashboard 2026-10-14). Powers scale Speed (Player attribute AdminSpeed, nil = 1x):
	walk / swim / wall speed x0.5-3 (client CharacterDriver; server: MovementValidationService exemption "AdminSpeed" while not 1, set by PowerEffects).
	Players only: a bot is refused ("Bots can't use Speed").
	Args: [players = me] [multiplier: 0.5-3, default 1 = off]. A lobby target gets it too and the answer says
	" · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.scale({
	Name = "speed",
	Power = "Speed",
	Label = "Speed",
	Description = "Movement speed x0.5-3 (1 = normal)",
	Order = 15,
	Group = "Movement",
	Min = 0.5,
	Max = 3,
	Presets = { 0.5, 1, 1.5, 2, 3 },
})
