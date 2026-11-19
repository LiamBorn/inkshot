--!strict
--[[
	Commands/firerate: Rapid Fire (admin dashboard 2026-10-14). Powers scale FireRate (Player attribute AdminFireRate, nil = 1x):
	the fire interval / 1-3 (WeaponService before FireValidator.CheckRate; client WeaponController).
	Players only: a bot is refused ("Bots can't use Rapid Fire").
	Args: [players = me] [multiplier: 1-3, default 1 = off]. A lobby target gets it too and the answer says
	" · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.scale({
	Name = "firerate",
	Power = "FireRate",
	Label = "Rapid Fire",
	Description = "Fire rate x1-3 (1 = normal)",
	Order = 147,
	Group = "Players",
	Min = 1,
	Max = 3,
	Presets = { 1, 1.5, 2, 3 },
})
