--!strict
--[[
	AdminScale — (admin dashboard 2026-10-14, movement helper; PLAN §5.2 N3 / N4, D3, D8) the admin movement powers as
	movement-maths inputs, read from the Player attributes the server's AdminService.Powers writes (CONTRACT §2):
	  AdminSpeed  number, x every locomotion speed (0.50-3.00; nil / 1 = off) -> StepInput.SpeedScale
	  AdminJump   number, x the jump HEIGHT (1.00-4.00; nil / 1 = off)        -> StepInput.JumpScale (MovementCore: the
	              take-off speed x sqrt, D8 "2x = twice the height")
	A missing, non-number, NaN or 1 value is nil: the input field stays nil and the movement maths are unchanged (bit for
	bit). Values outside the ranges are clamped (the server validates them first).
	Used by MovementController (the local character) and LobbyController.LobbyWalk (the lobby walker, cosmetic).
	Pure. Owner: admin dashboard movement helper (reference/admin_dashboard/build/agents/movement/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local AdminScale = {}

-- Attribute names (Keys.PlayerAttributes when the commands helper has added them; the same literal otherwise).
local KEYS: any = Keys.PlayerAttributes
AdminScale.SpeedAttribute = (KEYS.AdminSpeed or "AdminSpeed") :: string
AdminScale.JumpAttribute = (KEYS.AdminJump or "AdminJump") :: string

AdminScale.SpeedRange = table.freeze({ Min = 0.5, Max = 3 })
AdminScale.JumpRange = table.freeze({ Min = 1, Max = 4 })

local function read(value: any, min: number, max: number): number?
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	local scale = math.clamp(value, min, max)
	if scale == 1 then
		return nil
	end
	return scale
end

-- The speed scale for an AdminSpeed attribute value (nil = off).
function AdminScale.speed(value: any): number?
	return read(value, AdminScale.SpeedRange.Min, AdminScale.SpeedRange.Max)
end

-- The jump HEIGHT scale for an AdminJump attribute value (nil = off).
function AdminScale.jump(value: any): number?
	return read(value, AdminScale.JumpRange.Min, AdminScale.JumpRange.Max)
end

-- Both scales from a player's attributes: (speed?, jump?). nil player = (nil, nil).
function AdminScale.forPlayer(player: Instance?): (number?, number?)
	if player == nil then
		return nil, nil
	end
	return AdminScale.speed(player:GetAttribute(AdminScale.SpeedAttribute)),
		AdminScale.jump(player:GetAttribute(AdminScale.JumpAttribute))
end

return AdminScale
