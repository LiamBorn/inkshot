--!strict
--[[
	Splatling archetype (client) — Gyre Splatling: spin up, then a burst stream.
	INKWAVE_Weapons.md §B.7 (weapons.js:337-383).

	Hold (the post-stream cooldown over, able to fire, StartInk in the tank): the charge rises linearly
	to full in 0.85 s (no ink yet); the camera zooms like the charger's, move speed lerp(18, 9.6,
	min(1, 2.5c)). Release: a stream of lerp(0.3, 1.7, c) seconds starts at the release moment —
	Common/AutoFire at FireInterval (0.066 s), 0.6 ink per shot, bloom reset to 0 at the stream start
	(+0.05 per shot, cone 3.2 / 7 degrees x lerp(0.6, 1, bloom)), every shot carrying the stream's
	charge (the server bounds the stream by it). The stream cannot be cancelled; it ends early only out
	of ink. Then CooldownAfterStream (0.22 s) before the next spin-up. Busy (squid blocked) while spinning
	up or streaming; reticle Charge = spin-up, then the stream left (INKWAVE's draining meter).
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)
local SplatlingRules = require(script.Parent.Common.SplatlingRules)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type SplatlingState = {
	Fire: AutoFire.State,
	BloomAfter: number,
	Charging: boolean,
	HoldTime: number,
	Charge: number,
	Streaming: boolean,
	StreamStart: number,
	StreamEnd: number,
	StreamCharge: number,
	ChargeReadyAt: number,
	ReadyCued: boolean, -- "SplatlingReady" played for this spin-up
}

local ROUND_KIND = "Splatling"

local Splatling = {
	Archetype = "Splatling" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): SplatlingState
	return weapon.State :: any
end

local function spreadOf(definition: WeaponDefinition): Spread.Params
	return assert(definition.Spread, "Splatling: Spread block required")
end

local function reset(weapon: Weapon)
	local state = weapon.State :: any
	state.Fire = AutoFire.newState(weapon.Definition.FireInterval)
	state.BloomAfter = 0
	state.Charging = false
	state.HoldTime = 0
	state.Charge = 0
	state.Streaming = false
	state.StreamStart = -math.huge
	state.StreamEnd = -math.huge
	state.StreamCharge = 0
	state.ChargeReadyAt = -math.huge
	state.ReadyCued = false
end

local function bloomAt(weapon: Weapon, time: number): number
	local state = stateOf(weapon)
	local last = state.Fire.LastShotTime
	if last == nil then
		return 0
	end
	return Spread.BloomBeforeShot(state.BloomAfter, time - last, weapon.Definition.FireInterval, spreadOf(weapon.Definition).BloomRecoveryTime)
end

local function endStream(weapon: Weapon, at: number)
	local state = stateOf(weapon)
	state.Streaming = false
	state.ChargeReadyAt = at + SplatlingRules.Params(weapon.Definition).CooldownAfterStream
	weapon:PlayCue("SplatlingWind")
end

local function stepStream(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local now = weapon.Context.Now()
	if not weapon:CanUseWeapon() then
		endStream(weapon, now) -- splatted, locked or popped out: the stream is lost
		return
	end
	AutoFire.Step(weapon, state.Fire, dt, true, function(shotTime: number)
		if shotTime >= state.StreamEnd then
			return "Stop"
		end
		local solution = weapon:GetAimSolution()
		if solution == nil then
			return "Stop"
		end
		if not weapon:TrySpendInk(definition.InkCost) then
			weapon:EmptyClick()
			state.StreamEnd = shotTime -- out of ink: the stream ends (INKWAVE burstT = 0)
			return "Stop"
		end
		local bloom = bloomAt(weapon, shotTime)
		local cone = Spread.ConeDegrees(spreadOf(definition), weapon:IsGrounded(), bloom)
		state.BloomAfter = Spread.BloomAfterShot(bloom, spreadOf(definition).BloomPerShot)
		table.insert(out, weapon:FireShot(solution, shotTime, cone, state.StreamCharge))
		return "Shot", definition.FireInterval
	end)
	if now >= state.StreamEnd then
		endStream(weapon, state.StreamEnd)
	end
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = SplatlingRules.Params(definition)
	local now = weapon.Context.Now()
	if state.Streaming then
		stepStream(weapon, dt, out)
		return
	end
	local canUse = weapon:CanUseWeapon()
	if weapon:IsPrimaryDown() and now >= state.ChargeReadyAt and canUse then
		if not state.Charging then
			if weapon.Context.GetInk() < params.StartInk then
				weapon:EmptyClick()
				return
			end
			state.Charging = true
			state.ReadyCued = false
			state.HoldTime = 0
		end
		state.HoldTime += dt
		state.Charge = SplatlingRules.ChargeAt(definition, state.HoldTime)
		if state.Charge >= 1 and not state.ReadyCued then
			state.ReadyCued = true
			weapon:PlayCue("SplatlingReady")
		end
		return
	end
	if not state.Charging then
		return
	end
	-- Released: the stream starts now (a lost charge when unable to fire).
	state.Charging = false
	local charge = state.Charge
	state.Charge = 0
	state.HoldTime = 0
	if not canUse then
		return
	end
	state.Streaming = true
	state.StreamStart = now + params.FirstShotDelay
	state.StreamCharge = charge
	state.StreamEnd = now + SplatlingRules.BurstDuration(definition, charge)
	state.BloomAfter = 0
	AutoFire.Reset(state.Fire, definition.FireInterval)
	state.Fire.Cooldown = params.FirstShotDelay -- the first shot leaves exactly one frame after the release
	weapon:ConsumePress()
end

local function isBusy(weapon: Weapon): boolean
	local state = stateOf(weapon)
	return state.Charging or state.Streaming
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	GetSpread = function(weapon: Weapon): number
		return Spread.ConeDegrees(spreadOf(weapon.Definition), weapon:IsGrounded(), bloomAt(weapon, weapon.Context.Now()))
	end,
	GetCharge = function(weapon: Weapon): number?
		local state = stateOf(weapon)
		if state.Streaming then
			local length = math.max(state.StreamEnd - state.StreamStart, 1e-3)
			return math.clamp((state.StreamEnd - weapon.Context.Now()) / length, 0, 1)
		end
		return if state.Charging then state.Charge else 0
	end,
	GetMoveSpeed = function(weapon: Weapon): number?
		local state = stateOf(weapon)
		if state.Streaming then
			return weapon.Definition.MoveSpeedFiring
		end
		if state.Charging then
			return SplatlingRules.MoveSpeed(weapon.Definition, state.Charge)
		end
		return if weapon:IsFiringRecently() then weapon.Definition.MoveSpeedFiring else nil
	end,
	GetCameraEffects = function(weapon: Weapon): (number?, number?)
		local state = stateOf(weapon)
		if not state.Charging then
			return nil, nil
		end
		return SplatlingRules.CameraEffects(weapon.Definition, state.Charge)
	end,
	IsBusy = isBusy,
	GetLoop = function(weapon: Weapon): (string?, number?, number?)
		local state = stateOf(weapon)
		if state.Streaming then
			return "SplatlingSpin", 1.35, 0.6
		elseif state.Charging then
			return "SplatlingSpin", 1 + state.Charge * 0.3, 0.6
		end
		return nil, nil, nil
	end,
	IsAimHeld = isBusy,
	MinInk = function(weapon: Weapon): number
		return SplatlingRules.Params(weapon.Definition).StartInk
	end,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		Rounds.RenderPredicted(weapon, shot, ROUND_KIND)
	end,
	SendsActions = true,
}

function Splatling.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Projectile == nil or definition.Spread == nil or definition.Splatling == nil then
		error(string.format("Splatling.new: weapon %s needs Projectile, Spread and Splatling blocks", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

function Splatling.Inspect(weapon: Weapon): { [string]: any }
	local state = stateOf(weapon)
	return {
		Charging = state.Charging,
		Charge = state.Charge,
		Streaming = state.Streaming,
		StreamStart = state.StreamStart,
		StreamEnd = state.StreamEnd,
		StreamCharge = state.StreamCharge,
	}
end

function Splatling.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number
)
	Rounds.RenderRemote(renderer, definition, shot, color, age, ROUND_KIND)
end

return table.freeze(Splatling)
