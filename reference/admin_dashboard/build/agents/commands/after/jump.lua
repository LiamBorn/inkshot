--!strict
--[[
	Commands/jump: Super Jump (admin dashboard 2026-10-14). Powers scale Jump (Player attribute AdminJump, nil = 1x):
	jump height x1-4 (client: JumpVelocity x sqrt; server: exemption "AdminJump" while not 1, set by PowerEffects).
	Players only: a bot is refused ("Bots can't use Super Jump").
	Args: [players = me] [multiplier: 1-4, default 1 = off]. A lobby target gets it too and the answer says
	" · starts when you deploy".
	Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5 (builder:
	AdminService.PowerEffects.PowerCommand).
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return PowerCommand.scale({
	Name = "jump",
	Power = "Jump",
	Label = "Super Jump",
	Description = "Jump height x1-4 (1 = normal)",
	Order = 16,
	Group = "Movement",
	Min = 1,
	Max = 4,
	Presets = { 1, 2, 3, 4 },
})
