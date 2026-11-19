-- audit-gameplay Modular, shared#25: does the Shooter on Common/AutoFire + Common/Rounds fire EXACTLY like the live one?
-- Run BEFORE the push: the live Shooter (old) and the draft source below (new) are compiled side by side through one
-- FreshRequire loader (script = the live module, so relative requires resolve), driven by the same frame scripts on
-- InkAK, InkBurstRifle, InkShotgun and InkPistol, and every frame's shots (all fields) and empty clicks are compared.
-- Result in ServerStorage.DevTools.AgSpecRun attribute "ShooterDiff" (task.spawn; read it in a later call).
local NEW_SOURCE = [=====[
--!strict
--[[
	Shooter archetype (client) — full-auto stream shots with bloom. Used by the Ink AK, and by the Ivory
	arsenal variants (Common/ShooterRules): the Ink Burst Rifle (`Burst`: Shots rounds ShotInterval
	apart, a started burst finishes even if the trigger is released, FireInterval between bursts) and
	the Ink Shotgun (`Pellets`: every shot draws Count rounds from the shot seed) and the Ink Pistol
	(`SemiAuto`: one shot per press; a press during the cooldown waits inside the fire buffer).

	Firing model (INKWAVE weapons.js:81,116-140): a cooldown accumulator; each frame cooldown -= dt;
	while the trigger is active and cooldown <= 0 (at most Framework.MaxShotsPerFrame shots): spend
	ink, fire, cooldown += FireInterval. Released (or unable to fire): cooldown clamps up to 0, so no
	shots are stored. Out of ink: empty click (guarded) and cooldown += FireInterval.
	Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
	to the previous shot — the spacing the server's rate check expects. (audit 2026-11-12, shared#25) The loop is
	Common/AutoFire's (it was a copy here) and each round spawns through Common/Rounds.Spawn.
	Spread: Shared/Weapons/Spread (same bloom function as the server). Rendering: one pooled visual
	projectile per shot through ProjectileRenderer, predicted impact bursts.
	Wave H (Chat 32): magazine weapons spend a round per shot (WeaponClient.TrySpendInk); `SemiAuto`
	weapons send BeginPrimary / EndPrimary actions (the server enforces one shot per click).
	Zoom (2026-10-07, Shared/Weapons/Zoom): a shot's cone is x the zoom's SpreadScale ramp at the shot's
	time and its pellet cone x the PelletScale ramp (the server reads the same ramp); a remote pellet shot's
	zoom factor arrives as ShotFired.Charge (shooters have no charge).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Spread = require(script.Parent.Parent.Spread)
local WeaponClient = require(script.Parent.Parent.WeaponClient)
local WeaponData = require(script.Parent.Parent.WeaponData)
local Zoom = require(script.Parent.Parent.Zoom)
local ShooterRules = require(script.Parent.Common.ShooterRules)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type ShooterState = {
	-- Common/AutoFire's State: the accumulator, the last shot's ClientTime and the spacing it owes
	Cooldown: number,
	LastShotTime: number?, -- ClientTime of the last shot
	NextInterval: number, -- spacing owed after the last shot (ShooterRules.SpacingAfter)
	BloomAfter: number, -- bloom right after the last shot
	BurstCount: number, -- the last shot's place in its burst (0 = none / cut)
	Out: { ShotSpec }?, -- this frame's shot list while step runs
	StepShots: number, -- shots fired this frame (a semi-auto shot ends the frame's firing)
	FireOne: ((shotTime: number) -> (AutoFire.Outcome, number?))?, -- this weapon's AutoFire callback (made once)
}

local Shooter = {
	Archetype = "Shooter" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): ShooterState
	return weapon.State :: any
end

local function spreadOf(definition: WeaponDefinition): Spread.Params
	local spread = definition.Spread
	if spread == nil then
		error(string.format("Shooter: weapon %s has no Spread block", definition.Id), 3)
	end
	return spread
end

local function reset(weapon: Weapon)
	local state = stateOf(weapon)
	AutoFire.Reset(state :: any, weapon.Definition.FireInterval)
	state.BloomAfter = 0
	state.BurstCount = 0
	state.Out = nil
	state.StepShots = 0
end

-- A burst ends early (out of ink, unable to fire): the next shot waits a full FireInterval, so it
-- starts a new burst on the server too (ShooterRules).
local function cutBurst(state: ShooterState, definition: WeaponDefinition)
	if state.BurstCount > 0 then
		state.BurstCount = 0
		state.NextInterval = definition.FireInterval
	end
end

-- Bloom a shot leaving at `time` would get.
local function bloomAt(weapon: Weapon, time: number): number
	local state = stateOf(weapon)
	local last = state.LastShotTime
	if last == nil then
		return 0
	end
	local definition = weapon.Definition
	return Spread.BloomBeforeShot(state.BloomAfter, time - last, definition.FireInterval, spreadOf(definition).BloomRecoveryTime)
end

-- One shot for Common/AutoFire at `shotTime` (the moment the accumulator crossed zero, never closer than the owed
-- spacing): "Stop" without an aim (or after a semi-auto shot this frame), "Empty" (and the burst cut) on a dry tank,
-- else the shot into this frame's list and the spacing it owes.
local function fire(weapon: Weapon, shotTime: number): (AutoFire.Outcome, number?)
	local state = stateOf(weapon)
	local definition = weapon.Definition
	if state.StepShots > 0 and ShooterRules.SemiAuto(definition) then
		return "Stop" -- the shot used the press (FireShot); the next one needs a new press
	end
	local solution = weapon:GetAimSolution()
	if solution == nil then
		return "Stop"
	end
	if not weapon:TrySpendInk(definition.InkCost) then
		cutBurst(state, definition)
		return "Empty", definition.FireInterval -- AutoFire clicks, uses up the press and waits one FireInterval
	end
	local last = state.LastShotTime
	local spreadParams = spreadOf(definition)
	local bloom = bloomAt(weapon, shotTime)
	local cone = Spread.ConeDegrees(spreadParams, weapon:IsGrounded(), bloom) * weapon:GetZoomSpreadScale(shotTime)
	state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
	state.BurstCount = ShooterRules.BurstCount(definition, state.BurstCount, last, shotTime)
	local spacing = ShooterRules.SpacingAfter(definition, state.BurstCount)
	state.NextInterval = spacing
	state.LastShotTime = shotTime
	table.insert(state.Out :: { ShotSpec }, weapon:FireShot(solution, shotTime, cone))
	state.StepShots += 1
	return "Shot", spacing
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local burst = ShooterRules.Burst(definition)
	-- A started burst finishes on its own (while the weapon stays usable).
	local finishing = burst ~= nil and state.BurstCount > 0 and state.BurstCount < burst.Shots
	local usable = weapon:CanUseWeapon()
	if not usable then
		cutBurst(state, definition)
	end
	local triggered = if ShooterRules.SemiAuto(definition) then weapon:HasPendingPress() else weapon:IsTriggerActive()
	local fireOne = state.FireOne
	if fireOne == nil then
		fireOne = function(shotTime: number): (AutoFire.Outcome, number?)
			return fire(weapon, shotTime)
		end
		state.FireOne = fireOne
	end
	state.Out, state.StepShots = out, 0
	-- AutoFire: cooldown -= dt; inactive clamps it up to 0; at most Framework.MaxShotsPerFrame shots; a long hitch never
	-- turns into an endless catch-up burst
	AutoFire.Step(weapon, state :: any, dt, (triggered or finishing) and usable, fireOne :: any)
	state.Out = nil
end

local function getSpread(weapon: Weapon): number
	local now = weapon.Context.Now()
	return Spread.ConeDegrees(spreadOf(weapon.Definition), weapon:IsGrounded(), bloomAt(weapon, now)) * weapon:GetZoomSpreadScale(now)
end

local function renderShot(weapon: Weapon, shot: ShotSpec)
	local renderer = weapon.Context.Renderer
	local projectile = weapon.Definition.Projectile
	if renderer == nil or projectile == nil then
		return
	end
	local direction = weapon:GetFinalDirection(shot)
	local color = weapon.Context.GetInkColor()
	local function onImpact(impact: Combat.ImpactInfo)
		weapon:RenderImpact(impact)
	end
	local pelletScale = weapon:GetZoomPelletScale(shot.ClientTime)
	local extra = { Predicted = true, HitTargets = weapon.Context.GetHitTargets, OnImpact = onImpact }
	for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
		Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
	end
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	GetSpread = getSpread,
	RenderShot = renderShot,
}

-- Wave H (Chat 32): semi-auto weapons stream their trigger pulls (BeginPrimary / EndPrimary), so the
-- server can hold them to one shot per click (WeaponService/Archetypes/Shooter).
local SEMI_AUTO_HOOKS: WeaponClient.Hooks = table.freeze({
	Step = step,
	Reset = reset,
	GetSpread = getSpread,
	RenderShot = renderShot,
	SendsActions = true,
})

function Shooter.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Projectile == nil or definition.Spread == nil then
		error(string.format("Shooter.new: weapon %s needs Projectile and Spread blocks", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, if ShooterRules.SemiAuto(definition) then SEMI_AUTO_HOOKS else HOOKS)
end

--[[
	A remote combatant's confirmed shot (ShotFired): Direction already carries the server's spread; a pellet
	shot fired zoomed carries its zoom factor in Charge (the tighter pattern the server flew).
	`age` = seconds the round has already flown (clamped by the caller).
]]
function Shooter.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number
)
	local projectile = definition.Projectile
	if projectile == nil then
		return
	end
	local paint = definition.Paint
	local seed = if type(shot.Seed) == "number" then shot.Seed else 0
	local zoom = if type(shot.Charge) == "number" and shot.Charge == shot.Charge then shot.Charge else 0
	local pelletScale = Zoom.PelletScale(Zoom.Params(definition), zoom)
	local extra = { Age = age, Predicted = false, ImpactSize = if paint then paint.ImpactRadius else nil }
	for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
		Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
	end
end

return table.freeze(Shooter)
]=====]
local DevTools = game.ServerStorage.DevTools
local holder = DevTools.AgSpecRun
holder:SetAttribute("ShooterDiff", "running")
task.spawn(function()
	local ok, problem = pcall(function()
		local F = loadstring(DevTools.FreshRequire.Source)()
		local loader = F.new()
		local RS = game.ReplicatedStorage
		local live = RS.Shared.Weapons.Archetypes.Shooter
		local OldShooter = loader:Require(live)
		local chunk = assert(loadstring(NEW_SOURCE, "=NewShooter"))
		setfenv(chunk, setmetatable({
			script = live,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader:Require(target)
				end
				return require(target)
			end,
		}, { __index = getfenv(1) }))
		local NewShooter = chunk()
		local CharacterState = loader:Require(RS.Shared.Types.CharacterState)
		local PlayerConfig = loader:Require(RS.Shared.Config.PlayerConfig)
		local WeaponData = loader:Require(RS.Shared.Weapons.WeaponData)

		local function ser(v: any, depth: number): string
			local t = typeof(v)
			if t == "number" then
				return string.format("%.17g", v)
			elseif t == "Vector3" then
				return string.format("V(%.17g,%.17g,%.17g)", v.X, v.Y, v.Z)
			elseif t == "CFrame" then
				return "CF(" .. table.concat({ v:GetComponents() }, ",") .. ")"
			elseif t == "table" then
				if depth > 3 then
					return "{...}"
				end
				local keys = {}
				for k in v do
					table.insert(keys, tostring(k))
				end
				table.sort(keys)
				local parts = {}
				for _, k in keys do
					local value = v[k]
					if value == nil then
						value = v[tonumber(k)]
					end
					if type(value) ~= "function" then
						table.insert(parts, k .. "=" .. ser(value, depth + 1))
					end
				end
				return "{" .. table.concat(parts, ";") .. "}"
			end
			return t .. ":" .. tostring(v)
		end

		local function run(Module: any, definition: any, frames: { any }): { string }
			local h = { Now = 100, Ink = 100, State = CharacterState.Id.KidGround, EmergedAt = 0, Locked = false, Seq = 0, Empty = 0 }
			local context = {
				Now = function() return h.Now end,
				GetCombatantId = function() return 5 end,
				NextSeq = function() h.Seq += 1; return h.Seq end,
				NextActionSeq = function() return 1 end,
				GetState = function() return h.State end,
				IsMovementReady = function()
					return CharacterState.GetInfo(h.State).CanFire and h.Now - h.EmergedAt >= PlayerConfig.Movement.EmergeDelay
				end,
				GetInk = function() return h.Ink end,
				SpendInk = function(amount: number) h.Ink -= amount end,
				IsControlsLocked = function() return h.Locked end,
				GetAimSolution = function()
					return { Origin = Vector3.new(0, 4, 0), Direction = Vector3.new(0, 0, -1), AimPoint = Vector3.new(0, 4, -40) }
				end,
				GetCrosshairTarget = function() return nil end,
				GetInkColor = function() return Color3.new(1, 0, 1) end,
				OnEmptyClick = function() h.Empty += 1 end,
			}
			local weapon = Module.new(definition, context :: any)
			weapon:Equip()
			local log = {}
			for index, f in frames do
				if f.Ink ~= nil then h.Ink = f.Ink end
				if f.Locked ~= nil then h.Locked = f.Locked end
				if f.Press then weapon:BeginPrimary() end
				if f.Release then weapon:EndPrimary() end
				h.Now += f.Dt
				local shots = weapon:Predict(f.Dt)
				local okR, reticle = pcall(function() return weapon:GetReticleState() end)
				table.insert(log, string.format("%d now=%.17g n=%d empty=%d ink=%.17g shots=%s reticle=%s", index, h.Now, #shots,
					h.Empty, h.Ink, ser(shots, 0), if okR then ser(reticle, 0) else "err"))
			end
			weapon:Destroy()
			return log
		end

		local function frames(spec: { any }): { any }
			local out = {}
			for _, part in spec do
				for i = 1, part.N or 1 do
					table.insert(out, {
						Dt = part.Dt or 1 / 60,
						Press = i == 1 and part.Press or nil,
						Release = i == 1 and part.Release or nil,
						Ink = if i == 1 then part.Ink else nil,
						Locked = if i == 1 then part.Locked else nil,
					})
				end
			end
			return out
		end
		local taps = {}
		for _ = 1, 20 do
			table.insert(taps, { Press = true, N = 2 })
			table.insert(taps, { Release = true, N = 2 })
		end
		local SCENARIOS = {
			Hold = frames({ { Press = true, N = 150 }, { Release = true, N = 30 } }),
			Hitch = frames({ { Press = true, N = 10 }, { Dt = 0.5 }, { N = 10 }, { Dt = 1.2 }, { N = 20 }, { Release = true, N = 5 } }),
			Ink = frames({ { Ink = 3, Press = true, N = 20 }, { Ink = 100, N = 40 }, { Ink = 1, N = 10 }, { Release = true, N = 5 } }),
			ReleaseMid = frames({ { Press = true, N = 3 }, { Release = true, N = 40 }, { Press = true, N = 20 }, { Release = true, N = 2 } }),
			Locked = frames({ { Press = true, N = 8 }, { Locked = true, N = 15 }, { Locked = false, N = 30 }, { Release = true, N = 3 } }),
			Taps = frames(taps),
			Rates = frames({ { Press = true, Dt = 1 / 30, N = 40 }, { Dt = 1 / 144, N = 200 }, { Dt = 0.09, N = 15 }, { Release = true, N = 3 } }),
		}
		local lines, mismatches = {}, 0
		for _, weaponId in { "InkAK", "InkBurstRifle", "InkShotgun", "InkPistol" } do
			local definition = WeaponData.Require(weaponId)
			for name, script in SCENARIOS do
				local a = run(OldShooter, definition, script)
				local b = run(NewShooter, definition, script)
				local first = nil
				for i = 1, math.max(#a, #b) do
					if a[i] ~= b[i] then
						first = i
						break
					end
				end
				local shotsSeen = 0
				for _, line in a do
					shotsSeen += tonumber(string.match(line, " n=(%d+) ")) or 0
				end
				if first ~= nil then
					mismatches += 1
					table.insert(lines, string.format("DIFF %s/%s frame %d\n  old: %s\n  new: %s", weaponId, name, first,
						string.sub(a[first] or "-", 1, 700), string.sub(b[first] or "-", 1, 700)))
				else
					table.insert(lines, string.format("same %s/%s (%d frames, %d shots)", weaponId, name, #a, shotsSeen))
				end
				task.wait()
			end
		end
		holder:SetAttribute("ShooterDiff", (if mismatches == 0 then "IDENTICAL" else ("MISMATCHES " .. mismatches)) .. "\n" .. table.concat(lines, "\n"))
	end)
	if not ok then
		holder:SetAttribute("ShooterDiff", "ERROR " .. tostring(problem))
	end
end)
return "started"
