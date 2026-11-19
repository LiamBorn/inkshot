--!strict
--[[
	WorldConfig — units and simulation clock shared by every system.
	Owner: Chat 00.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- 1 INKWAVE metre = 4 Roblox studs. Every distance/speed/acceleration in configs is in studs.
	StudsPerMeter = 4,

	-- Movement is integrated with variable dt clamped to MaxStepDt, split into two sub-steps when
	-- dt exceeds SubstepThreshold (INKWAVE: 1/24 s clamp, 2 sub-steps below 45 fps).
	MaxStepDt = 1 / 24,
	SubstepThreshold = 1 / 45,

	-- Server simulation tick for authoritative loops (projectiles, bots, validation), Hz.
	ServerTickRate = 30,
})
