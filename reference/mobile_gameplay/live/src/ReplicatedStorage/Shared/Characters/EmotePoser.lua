--!strict
--[[
	EmotePoser — the match emotes' poses (2026-10-14, GameplayNew HUD build, emote session; PLAN.md D9 ★A): Wave,
	Cheer, Dance, Point, Laugh and Salute, as one more KidPoser layer (pure: params in, bone channels out).
	KidPoser's emote layer hands these names here (Victory / Defeat stay there, for the results show). Every
	puppet plays them, the local player's, other players' and bots' (CharacterVisualController:SetEmote ->
	PuppetAnimator:SetEmote -> Kid.Emote / EmoteTime), so they look the same on every screen.
	Each pose eases in and out with EmoteConfig.weight over the emote's Duration: the arms blend from the carry /
	idle pose underneath (`toward`), body bobs are scaled by the weight. The gun stays in the right hand; the free
	(left) hand does the gesture, except Cheer and Dance, which use both arms.
	Sign conventions (AvatarRig / KidRig): +pitch swings a hanging limb forward and tilts the chest/head back; +roll
	swings a hanging limb toward +X (right); +yaw turns left.
	Owner: GameplayNew emote session, 2026-10-14 (reference/gameplay_new_live/emote/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local KidRig = require(script.Parent.KidRig)
local RigSolver = require(script.Parent.RigSolver)

type Pose = RigSolver.Pose
type Crouch = (pose: Pose, drop: number) -> ()
type Poser = (tau: number, w: number, pose: Pose, crouch: Crouch) -> ()

local TAU = 2 * math.pi

local B = KidRig.BoneIndex
local PELVIS, CHEST, HEAD = B.Pelvis, B.Chest, B.Head
local SHL, SHR, ELL, ELR = B.ShoulderL, B.ShoulderR, B.ElbowL, B.ElbowR
local HIPL, HIPR = B.HipL, B.HipR

-- Blends channel `channel[index]` toward `value` by weight w.
local function toward(channel: { number }, index: number, value: number, w: number)
	channel[index] += (value - channel[index]) * w
end

local POSERS: { [string]: Poser } = {}

-- Wave: the free hand high beside the head, the forearm swinging; a little head tilt toward it.
POSERS.Wave = function(tau: number, w: number, pose: Pose, _crouch: Crouch)
	local P, Y, R = pose.P, pose.Y, pose.R
	local wave = math.sin(TAU * 2.4 * tau)
	toward(P, SHL, 2.65, w)
	toward(R, SHL, -0.55 - 0.32 * wave, w)
	toward(Y, SHL, 0, w)
	toward(P, ELL, 0.55 + 0.35 * wave, w)
	Y[CHEST] -= 0.12 * w
	R[HEAD] -= 0.1 * w
	P[HEAD] += 0.08 * w
end

-- Cheer: both arms up and pumping (gun included), hopping on the beat, chin up.
POSERS.Cheer = function(tau: number, w: number, pose: Pose, _crouch: Crouch)
	local P, Y, R, TY = pose.P, pose.Y, pose.R, pose.TY
	local beat = TAU * 2.2 * tau
	local pump = math.sin(beat)
	local hop = math.max(0, math.sin(beat))
	toward(P, SHL, 2.8 + 0.18 * pump, w)
	toward(P, SHR, 2.8 + 0.18 * pump, w)
	toward(R, SHL, -0.35, w)
	toward(R, SHR, 0.35, w)
	toward(Y, SHL, 0, w)
	toward(Y, SHR, 0, w)
	toward(P, ELL, 0.35 - 0.25 * pump, w)
	toward(P, ELR, 0.35 - 0.25 * pump, w)
	TY[PELVIS] += 0.28 * hop * w
	P[HIPL] += 0.3 * hop * w
	P[HIPR] += 0.25 * hop * w
	P[B.KneeL] -= 0.55 * hop * w
	P[B.KneeR] -= 0.5 * hop * w
	P[CHEST] += 0.1 * w
	P[HEAD] += (0.22 + 0.08 * hop) * w
end

-- Dance: a side-to-side groove: hips sway and twist, knees bounce on every beat, the arms punch in turn.
POSERS.Dance = function(tau: number, w: number, pose: Pose, crouch: Crouch)
	local P, Y, R, TY = pose.P, pose.Y, pose.R, pose.TY
	local sway = math.sin(TAU * 1.0 * tau) -- one sway each way per two beats
	local bounce = 0.5 - 0.5 * math.cos(TAU * 2.0 * tau) -- 0..1 on every beat
	crouch(pose, 0.16 * bounce * w)
	TY[PELVIS] += 0.04 * w
	Y[PELVIS] += 0.28 * sway * w
	Y[CHEST] -= 0.38 * sway * w
	R[CHEST] += 0.14 * sway * w
	R[HIPL] -= 0.06 * sway * w
	R[HIPR] -= 0.06 * sway * w
	toward(P, SHL, 1.55 + 0.95 * sway, w)
	toward(P, SHR, 1.55 - 0.95 * sway, w)
	toward(R, SHL, -0.4, w)
	toward(R, SHR, 0.4, w)
	toward(Y, SHL, 0, w)
	toward(Y, SHR, 0, w)
	toward(P, ELL, 1.25, w)
	toward(P, ELR, 1.25, w)
	P[HEAD] += 0.12 * math.sin(TAU * 2.0 * tau) * w
	R[HEAD] += 0.1 * sway * w
end

-- Point: the free arm straight out in front ("you!"), jabbing twice, the left shoulder turned forward.
POSERS.Point = function(tau: number, w: number, pose: Pose, _crouch: Crouch)
	local P, Y, R = pose.P, pose.Y, pose.R
	local jab = math.sin(TAU * 3 * tau) * math.max(0, 1 - tau / 0.8)
	toward(P, SHL, 1.72 + 0.12 * jab, w)
	toward(Y, SHL, 0.18, w)
	toward(R, SHL, -0.05, w)
	toward(P, ELL, 0.05, w)
	Y[CHEST] -= 0.3 * w
	P[CHEST] -= 0.08 * w
	Y[HEAD] += 0.2 * w
	P[HEAD] -= 0.04 * w
end

-- Laugh: leaning back with the free hand on the belly, the shoulders shaking with each chuckle.
POSERS.Laugh = function(tau: number, w: number, pose: Pose, _crouch: Crouch)
	local P, Y, R, TY = pose.P, pose.Y, pose.R, pose.TY
	local shake = math.sin(TAU * 7 * tau)
	local roll = math.sin(TAU * 0.55 * tau) -- leans back, then folds forward a little
	P[CHEST] += (0.12 + 0.16 * roll + 0.04 * shake) * w
	P[HEAD] += (0.28 + 0.1 * roll + 0.05 * shake) * w
	TY[PELVIS] += 0.025 * shake * w
	toward(P, SHL, 0.55, w)
	toward(R, SHL, 0.3, w)
	toward(Y, SHL, 0.55, w)
	toward(P, ELL, 1.75, w)
	R[SHR] += 0.06 * shake * w
	R[SHL] -= 0.06 * shake * w
	R[HEAD] += 0.08 * w
end

-- Salute: standing straight, feet together, the free hand snapped to the brow.
POSERS.Salute = function(tau: number, w: number, pose: Pose, _crouch: Crouch)
	local P, Y, R = pose.P, pose.Y, pose.R
	local snap = math.min(1, tau / 0.18)
	toward(P, SHL, 1.85, w * snap)
	toward(R, SHL, -1.05, w * snap)
	toward(Y, SHL, 0.55, w * snap)
	toward(P, ELL, 2.25, w * snap)
	R[HIPL] += 0.045 * w
	R[HIPR] -= 0.045 * w
	P[CHEST] += 0.06 * w
	P[HEAD] += 0.06 * w
end

local EmotePoser = {}

-- Whether `kind` is one of the match emotes posed here.
function EmotePoser.has(kind: string): boolean
	return POSERS[kind] ~= nil and EmoteConfig.byName(kind) ~= nil
end

-- How much of emote `kind` shows `tau` seconds in (0 before it starts and once it is over).
function EmotePoser.weight(kind: string, tau: number): number
	local emote = EmoteConfig.byName(kind)
	return if emote ~= nil then EmoteConfig.weight(tau, emote.Duration) else 0
end

-- Adds emote `kind`, `tau` seconds in, to `pose` (KidPoser's emote layer; `crouch` = KidPoser's planted-feet crouch).
function EmotePoser.apply(kind: string, tau: number, pose: Pose, crouch: Crouch)
	local poser = POSERS[kind]
	if poser == nil then
		return
	end
	local w = EmotePoser.weight(kind, tau)
	if w <= 0 then
		return
	end
	poser(tau, w, pose, crouch)
end

return table.freeze(EmotePoser)
