--!strict
--[[
	WorldConfig — units and simulation clock shared by every system.
	Owner: Chat 00.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- 1 INKWAVE metre = 4 Roblox studs. Every distance/speed/acceleration in configs is in studs.
	StudsPerMeter = 4,

	-- Movement is integrated with variable dt in equal pieces of at most MaxStepDt, each split into two
	-- sub-steps when it exceeds SubstepThreshold (INKWAVE: 1/24 s clamp, 2 sub-steps below 45 fps).
	MaxStepDt = 1 / 24,
	SubstepThreshold = 1 / 45,
	-- (2026-10-12, live fix: slow devices) a frame longer than MaxStepDt is stepped in pieces (the whole dt used
	-- to be clamped to MaxStepDt: slow motion below 24 fps, 62 % speed at 15 fps); only this much of a longer
	-- frame (a real hitch) is simulated.
	MaxFrameDt = 0.2,

	-- Server simulation tick for authoritative loops (projectiles, bots, validation), Hz.
	ServerTickRate = 30,
})
