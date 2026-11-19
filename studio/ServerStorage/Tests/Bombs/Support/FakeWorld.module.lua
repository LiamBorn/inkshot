--!strict
--[[
	FakeWorld — deterministic worlds for BombSim / TidalSlamSim specs: an infinite floor plane (y =
	FloorY), an optional wall plane (x = WallX, facing -X) and an optional ceiling (y = CeilingY,
	facing down). Rays hit a plane only when crossing it from the open side.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)

export type Options = {
	FloorY: number?,
	WallX: number?,
	CeilingY: number?,
}

local FakeWorld = {}

function FakeWorld.new(options: Options): BombSim.World
	local floorY = options.FloorY
	local wallX = options.WallX
	local ceilingY = options.CeilingY
	return {
		Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
			local best: BombSim.Hit? = nil
			local function consider(fraction: number, normal: Vector3)
				if fraction >= 0 and fraction <= 1 and (best == nil or fraction < (best :: BombSim.Hit).Fraction) then
					best = { Position = origin + displacement * fraction, Normal = normal, Instance = nil, Fraction = fraction }
				end
			end
			if floorY ~= nil and displacement.Y < 0 and origin.Y >= floorY and origin.Y + displacement.Y < floorY then
				consider((origin.Y - floorY) / -displacement.Y, Vector3.yAxis)
			end
			if ceilingY ~= nil and displacement.Y > 0 and origin.Y <= ceilingY and origin.Y + displacement.Y > ceilingY then
				consider((ceilingY - origin.Y) / displacement.Y, -Vector3.yAxis)
			end
			if wallX ~= nil and displacement.X > 0 and origin.X <= wallX and origin.X + displacement.X > wallX then
				consider((wallX - origin.X) / displacement.X, -Vector3.xAxis)
			end
			return best
		end,
	}
end

return FakeWorld
