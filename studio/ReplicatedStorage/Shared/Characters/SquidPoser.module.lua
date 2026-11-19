--!strict
--!native
--[[
	SquidPoser — procedural animation layers of the squid form (pure: params in, bone channels out).

	Owner: Chat 18. Local motion only: mantle wobble/lean, fin flap and the six tentacles (wave with
	a phase lag around the ring, trail when moving, swim undulation, wall wiggle, super-jump charge
	tremble). The hop arc, dolphin-arc orientation, swim depth, wall inset and squash/stretch are
	applied by the puppet as transforms of the whole form.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local AnimMath = require(script.Parent.AnimMath)
local RigSolver = require(script.Parent.RigSolver)
local SquidRig = require(script.Parent.SquidRig)

type Pose = RigSolver.Pose

export type Mode = "Ground" | "Air" | "Swim" | "Wall" | "Charge" | "Travel"

export type Params = {
	Time: number,
	Mode: Mode,
	Speed: number, -- studs/s (3D for air, along the wall for wall swimming)
	Moving: number, -- 0..1
	HopPhase: number, -- 0..1
	Struggle: number, -- 0..1 (enemy ink)
	Trail: number, -- tentacle trail from acceleration (radians, + = swept back)
	Undulation: number, -- running undulation phase (radians), advanced by the animator
}

local SquidPoser = {}

local CONFIG = CharacterVisualConfig.Squid
local TAU = 2 * math.pi

local B = SquidRig.BoneIndex
local BODY, FIN = B.Body, B.Fin
local TENTACLES: { number } = {}
for _, name in SquidRig.TentacleNames do
	table.insert(TENTACLES, B[name])
end

local clamp01 = AnimMath.clamp01

function SquidPoser.newParams(): Params
	return {
		Time = 0,
		Mode = "Ground",
		Speed = 0,
		Moving = 0,
		HopPhase = 0,
		Struggle = 0,
		Trail = 0,
		Undulation = 0,
	}
end

function SquidPoser.solve(s: Params, pose: Pose)
	RigSolver.resetPose(pose)
	local P, Y, R = pose.P, pose.Y, pose.R
	local t = s.Time
	local moving = clamp01(s.Moving)
	local mode = s.Mode

	-- Mantle: gentle breathing sway, lean into the hop direction.
	R[BODY] += 0.04 * math.sin(TAU * 0.8 * t) * (1 - moving)
	P[FIN] += 0.1 * math.sin(TAU * 2.2 * t) * (0.35 + moving)

	local waveAmp, waveHz, trail = 0.18, 1.3, s.Trail
	if mode == "Ground" then
		P[BODY] -= 0.14 * moving
		waveAmp = 0.18 + 0.2 * moving
		waveHz = 1.3 + 2.2 * moving
		trail += 0.35 * moving
	elseif mode == "Air" or mode == "Travel" then
		waveAmp, waveHz = 0.22, 3
		trail += 0.5
	elseif mode == "Swim" then
		local u = clamp01(s.Speed / CONFIG.UndulationSpeed)
		Y[BODY] += 0.2 * math.sin(s.Undulation) * (0.25 + u)
		waveAmp = 0.25 + 0.2 * u
		waveHz = 2 + 3 * u
		trail += 0.6
	elseif mode == "Wall" then
		local u = clamp01(s.Speed / 30)
		R[BODY] += 0.22 * math.sin(s.Undulation) * (0.3 + u)
		waveAmp, waveHz = 0.25, 3
		trail += 0.4
	elseif mode == "Charge" then
		R[BODY] += CONFIG.ChargeShake * math.sin(61 * t)
		P[BODY] += CONFIG.ChargeShake * 0.7 * math.sin(47 * t)
		waveAmp, waveHz = 0.3, 5
	end

	local struggle = clamp01(s.Struggle)
	if struggle > 0 then
		R[BODY] += 0.08 * math.sin(19 * t) * struggle
	end

	-- Tentacles: a travelling wave around the ring plus a trail that sweeps them back.
	for index, bone in TENTACLES do
		local phase = TAU * waveHz * t + index * 1.05
		P[bone] += waveAmp * math.sin(phase) - trail
		R[bone] += waveAmp * 0.6 * math.cos(phase)
	end
end

return table.freeze(SquidPoser)
