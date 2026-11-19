--!strict
--[[
	Zoom (2026-10-07, the user's request: zoom in on a gun for a more accurate aim; Shared/Weapons/Zoom), Edit mode:
	the rules, every gun's Zoom block, the client weapon (zoom state, BeginZoom / EndZoom actions, camera effects,
	walk speed, aim pose, reticle) and the accuracy: zoomed Shooter / Blaster cones and the shotgun's pellet
	pattern, predicted by the client exactly as the server behaviours resolve them (FakeClient / FakeServer).
	The live WeaponService side (the zoom clock, refusals, resets, latency anchoring) is Integration/ZoomLive.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)
local Blaster = require(ReplicatedStorage.Shared.Weapons.Archetypes.Blaster)
local Charger = require(ReplicatedStorage.Shared.Weapons.Archetypes.Charger)
local Shooter = require(ReplicatedStorage.Shared.Weapons.Archetypes.Shooter)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ArchetypeFixtures = require(script.Parent.Archetypes.Support.ArchetypeFixtures)
local FakeClient = require(script.Parent.Archetypes.Support.FakeClient)
local FakeServer = require(script.Parent.Archetypes.Support.FakeServer)

local AK = WeaponData.Require("InkAK")
local SNIPER = WeaponData.Require("InkSniper")
local SHOTGUN = WeaponData.Require("InkShotgun")
local RPG = WeaponData.Require("InkRPG")
local AK_ZOOM = assert(AK.Zoom)
local SNIPER_ZOOM = assert(SNIPER.Zoom)
local SHOTGUN_ZOOM = assert(SHOTGUN.Zoom)
local RPG_ZOOM = assert(RPG.Zoom)
local PELLET_SCALE = assert(SHOTGUN_ZOOM.PelletScale)
local MIN_CHANGE = WeaponData.Framework.Zoom.MinChangeInterval
local FRAME = FakeClient.FRAME

local function serverBehaviour(name: string): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild(name))
end

-- Yaw / pitch offsets (radians) of `direction` from `from`.
local function offsets(from: Vector3, direction: Vector3): (number, number)
	local yaw0, pitch0 = Spread.ToYawPitch(from)
	local yaw1, pitch1 = Spread.ToYawPitch(direction)
	return yaw1 - yaw0, pitch1 - pitch0
end

local function actionKinds(weapon: any): { string }
	local kinds = {}
	for _, action in weapon:TakeActionRequests() do
		table.insert(kinds, action.Action)
	end
	return kinds
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		t.it("ramps the zoom linearly over InTime from its start", function()
			t.expect(Zoom.Factor(AK_ZOOM, nil, 10)).toBe(0)
			t.expect(Zoom.Factor(nil, 10, 11)).toBe(0)
			t.expect(Zoom.Factor(AK_ZOOM, 10, 9.9)).toBe(0) -- a shot that left before the zoom
			t.expect(Zoom.Factor(AK_ZOOM, 10, 10)).toBe(0)
			t.expect(Zoom.Factor(AK_ZOOM, 10, 10 + AK_ZOOM.InTime / 2)).toBeCloseTo(0.5, 1e-9)
			t.expect(Zoom.Factor(AK_ZOOM, 10, 10 + AK_ZOOM.InTime)).toBeCloseTo(1, 1e-9)
			t.expect(Zoom.Factor(AK_ZOOM, 10, 30)).toBe(1)
			local instant = table.clone(AK_ZOOM) :: any
			instant.InTime = 0
			t.expect(Zoom.Factor(instant, 10, 10.001)).toBe(1)
		end)

		t.it("scales the cones, caps the walk and gives the camera kick", function()
			t.expect(Zoom.SpreadScale(AK_ZOOM, 0)).toBe(1)
			t.expect(Zoom.SpreadScale(AK_ZOOM, 1)).toBeCloseTo(AK_ZOOM.SpreadScale, 1e-12)
			t.expect(Zoom.SpreadScale(AK_ZOOM, 0.5)).toBeCloseTo((1 + AK_ZOOM.SpreadScale) / 2, 1e-12)
			t.expect(Zoom.SpreadScale(AK_ZOOM, 5)).toBeCloseTo(AK_ZOOM.SpreadScale, 1e-12) -- clamped
			t.expect(Zoom.SpreadScale(nil, 1)).toBe(1)
			t.expect(Zoom.PelletScale(AK_ZOOM, 1)).toBe(1) -- no PelletScale: unchanged
			t.expect(Zoom.PelletScale(SHOTGUN_ZOOM, 1)).toBeCloseTo(PELLET_SCALE, 1e-12)
			t.expect(Zoom.PelletScale(SHOTGUN_ZOOM, 0)).toBe(1)
			t.expect(Zoom.MoveSpeed(AK_ZOOM, nil)).toBe(AK_ZOOM.MoveSpeed)
			t.expect(Zoom.MoveSpeed(AK_ZOOM, 30)).toBe(AK_ZOOM.MoveSpeed)
			t.expect(Zoom.MoveSpeed(AK_ZOOM, 7)).toBe(7)
			t.expect(Zoom.MoveSpeed(nil, 7)).toBe(7)
			local fov, boom = Zoom.CameraEffects(AK_ZOOM)
			t.expect(fov).toBe(AK_ZOOM.FovKick)
			t.expect(boom).toBe(AK_ZOOM.Boom)
			t.expect((Zoom.CameraEffects(nil))).toBeNil()
			t.expect(Zoom.Combine(nil, -3)).toBe(-3)
			t.expect(Zoom.Combine(-14, nil)).toBe(-14)
			t.expect(Zoom.Combine(-14, -40)).toBe(-40)
			t.expect(Zoom.Combine(nil, nil)).toBeNil()
		end)

		t.it("gives every loadout gun a zoom that narrows the camera and never widens the spread", function()
			for _, id in WeaponData.GetIds() do
				local definition = WeaponData.Require(id)
				local zoom = definition.Zoom
				if definition.Retired == true then
					continue
				end
				if zoom == nil then
					t.fail(id .. " has no Zoom block")
					continue
				end
				t.expect(#WeaponData.Validate(definition)).toBe(0)
				t.expect(zoom.FovKick).toBeLessThan(0)
				t.expect(zoom.Boom).toBeLessThanOrEqual(0)
				t.expect(zoom.SpreadScale).toBeLessThanOrEqual(1)
				t.expect(zoom.MoveSpeed).toBeLessThan(24) -- slower than the kid run (PlayerConfig Run.TopSpeed)
			end
			-- the guns with a spread get a tighter one; the sniper's beam has none (its zoom is the scope)
			for _, id in { "InkAK", "InkPistol", "InkBurstRifle", "InkShotgun", "InkRPG" } do
				t.expect((WeaponData.Require(id).Zoom :: any).SpreadScale).toBeLessThan(1)
			end
			t.expect(SNIPER_ZOOM.FovKick).toBeLessThan((SNIPER.Charger :: any).FovKickFull) -- deeper than a full charge
		end)

		t.it("rejects malformed Zoom blocks", function()
			local function problems(zoom: any): number
				local definition = table.clone(AK) :: any
				definition.Zoom = zoom
				return #WeaponData.Validate(definition)
			end
			local function with(field: string, value: any): any
				local zoom = table.clone(AK_ZOOM) :: any
				zoom[field] = value
				return zoom
			end
			t.expect(problems(AK_ZOOM)).toBe(0)
			t.expect(problems(nil)).toBe(0)
			t.expect(problems(with("FovKick", 5))).toBe(1)
			t.expect(problems(with("Boom", 2))).toBe(1)
			t.expect(problems(with("SpreadScale", 1.5))).toBe(1)
			t.expect(problems(with("SpreadScale", 0))).toBe(1)
			t.expect(problems(with("PelletScale", 0))).toBe(1)
			t.expect(problems(with("PelletScale", 2))).toBe(1)
			t.expect(problems(with("InTime", -1))).toBe(1)
			t.expect(problems(with("MoveSpeed", 0))).toBe(1)
			t.expect(problems("zoom")).toBe(1)
		end)
	end)

	t.describe("client weapon", function()
		t.it("zooms in and out with BeginZoom / EndZoom actions, also for archetypes that stream nothing", function()
			local h = FakeClient.new(Shooter, "InkAK")
			t.expect(h.Weapon:SendsActions()).toBe(false)
			t.expect(h.Weapon:CanZoom()).toBe(true)
			local start = h.Now
			t.expect(h.Weapon:SetZoom(true)).toBe(true)
			local begins = h.Weapon:TakeActionRequests()
			t.expect(#begins).toBe(1)
			t.expect(begins[1].Action).toBe("BeginZoom")
			t.expect(begins[1].WeaponId).toBe("InkAK")
			t.expect(begins[1].ClientTime).toBe(start)
			t.expect(h.Weapon:IsZoomed()).toBe(true)
			t.expect(h.Weapon:GetZoom()).toBe(0)
			FakeClient.Run(h, AK_ZOOM.InTime / 2)
			t.expect(h.Weapon:GetZoom()).toBeCloseTo(0.5, 1e-6)
			t.expect(h.Weapon:SetZoom(true)).toBe(true) -- still held: nothing new
			t.expect(#h.Weapon:TakeActionRequests()).toBe(0)
			FakeClient.Run(h, AK_ZOOM.InTime)
			t.expect(h.Weapon:GetZoom()).toBe(1)
			t.expect(h.Weapon:SetZoom(false)).toBe(false)
			local ends = h.Weapon:TakeActionRequests()
			t.expect(#ends).toBe(1)
			t.expect(ends[1].Action).toBe("EndZoom")
			t.expect(ends[1].Seq).toBe(begins[1].Seq + 1)
			t.expect(h.Weapon:GetZoom()).toBe(0)
		end)

		t.it("changes at most every MinChangeInterval, but leaves at once when zooming becomes impossible", function()
			local h = FakeClient.new(Shooter, "InkAK")
			h.Weapon:SetZoom(true)
			FakeClient.Step(h)
			t.expect(h.Weapon:SetZoom(false)).toBe(true) -- a release one frame later waits
			FakeClient.Run(h, MIN_CHANGE)
			t.expect(h.Weapon:SetZoom(false)).toBe(false)
			t.expect(h.Weapon:SetZoom(true)).toBe(false) -- a quick re-press waits too
			FakeClient.Run(h, MIN_CHANGE + FRAME)
			t.expect(h.Weapon:SetZoom(true)).toBe(true)
			h.State = CharacterState.Id.SquidSwimming -- squid form: out at once
			t.expect(h.Weapon:CanZoom()).toBe(false)
			t.expect(h.Weapon:SetZoom(true)).toBe(false)
			t.expect(actionKinds(h.Weapon)).toEqual({ "BeginZoom", "EndZoom", "BeginZoom", "EndZoom" })
		end)

		t.it("zooms only a kid that may fire, with free controls, holding a gun with a Zoom block", function()
			local h = FakeClient.new(Shooter, "InkAK")
			h.Locked = true
			t.expect(h.Weapon:SetZoom(true)).toBe(false)
			h.Locked = false
			h.State = CharacterState.Id.Dead
			t.expect(h.Weapon:SetZoom(true)).toBe(false)
			h.State = CharacterState.Id.DodgeRoll
			t.expect(h.Weapon:SetZoom(true)).toBe(false)
			t.expect(#h.Weapon:TakeActionRequests()).toBe(0)
			h.State = CharacterState.Id.KidAir -- a jump still aims
			t.expect(h.Weapon:SetZoom(true)).toBe(true)
			-- a weapon without a Zoom block (the Popper Blaster fixture) never zooms
			local plain = FakeClient.new(Blaster, ArchetypeFixtures.PopperBlaster)
			t.expect(plain.Weapon:CanZoom()).toBe(false)
			t.expect(plain.Weapon:SetZoom(true)).toBe(false)
			t.expect(#plain.Weapon:TakeActionRequests()).toBe(0)
			t.expect((plain.Weapon:GetCameraEffects())).toBeNil()
		end)

		t.it("moves the camera in, slows the walk, holds the aim pose and reports the zoom on the reticle", function()
			local h = FakeClient.new(Shooter, "InkAK")
			t.expect((h.Weapon:GetCameraEffects())).toBeNil()
			t.expect(h.Weapon:GetMoveSpeed()).toBeNil()
			t.expect(h.Weapon:IsAimHeld()).toBe(false)
			local hip = h.Weapon:GetReticleState()
			t.expect(hip.Zoom).toBe(0)
			h.Weapon:SetZoom(true)
			local fov, boom = h.Weapon:GetCameraEffects()
			t.expect(fov).toBe(AK_ZOOM.FovKick)
			t.expect(boom).toBe(AK_ZOOM.Boom)
			t.expect(h.Weapon:GetMoveSpeed()).toBe(AK_ZOOM.MoveSpeed)
			t.expect(h.Weapon:IsAimHeld()).toBe(true)
			FakeClient.Run(h, AK_ZOOM.InTime + 0.05)
			local zoomed = h.Weapon:GetReticleState()
			t.expect(zoomed.Zoom).toBe(1)
			t.expect(zoomed.Spread).toBeCloseTo(hip.Spread * AK_ZOOM.SpreadScale, 1e-9)
			-- firing while zoomed: the slower of the firing and zoom speeds
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.05)
			t.expect(h.Weapon:GetMoveSpeed()).toBe(math.min(AK.MoveSpeedFiring, AK_ZOOM.MoveSpeed))
			h.Weapon:EndPrimary()
			-- an unequip drops the zoom (the server drops it on the slot switch)
			h.Weapon:Unequip()
			t.expect(h.Weapon:IsZoomed()).toBe(false)
			t.expect(h.Weapon:IsAimHeld()).toBe(false)
		end)

		t.it("keeps the deeper of the Ink Sniper's charge zoom and its scope", function()
			local h = FakeClient.new(Charger, "InkSniper")
			h.Weapon:SetZoom(true)
			local fov, boom = h.Weapon:GetCameraEffects()
			t.expect(fov).toBe(SNIPER_ZOOM.FovKick)
			t.expect(boom).toBe(SNIPER_ZOOM.Boom)
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 1) -- a full charge zooms -14 / -2.4: shallower than the scope
			local chargedFov, chargedBoom = h.Weapon:GetCameraEffects()
			t.expect(chargedFov).toBe(SNIPER_ZOOM.FovKick)
			t.expect(chargedBoom).toBe(SNIPER_ZOOM.Boom)
			t.expect(h.Weapon:GetMoveSpeed()).toBeLessThanOrEqual(SNIPER_ZOOM.MoveSpeed)
			h.Weapon:SetZoom(false) -- out of the scope while charging: the charge zoom alone
			local chargeFov = h.Weapon:GetCameraEffects()
			t.expect(chargeFov).toBe((SNIPER.Charger :: any).FovKickFull)
		end)
	end)

	t.describe("accuracy", function()
		t.it("shrinks a zoomed AK shot's cone to SpreadScale, and the server flies the predicted direction", function()
			local behaviour = serverBehaviour("Shooter")
			local hip = FakeClient.new(Shooter, "InkAK")
			local zoomed = FakeClient.new(Shooter, "InkAK")
			zoomed.Weapon:SetZoom(true)
			FakeClient.Run(hip, AK_ZOOM.InTime + 0.05)
			FakeClient.Run(zoomed, AK_ZOOM.InTime + 0.05)
			hip.Weapon:BeginPrimary()
			zoomed.Weapon:BeginPrimary()
			local hipShots = FakeClient.Run(hip, FRAME)
			local zoomedShots = FakeClient.Run(zoomed, FRAME)
			t.expect(#hipShots).toBe(1)
			t.expect(#zoomedShots).toBe(1)
			local hipShot, zoomedShot = hipShots[1], zoomedShots[1]
			t.expect(zoomed.Weapon:GetShotCone(zoomedShot.Seq)).toBeCloseTo(hip.Weapon:GetShotCone(hipShot.Seq) * AK_ZOOM.SpreadScale, 1e-9)
			-- the same seed: the zoomed deviation is the hip one x SpreadScale
			t.expect(zoomedShot.Seed).toBe(hipShot.Seed)
			local hipYaw, hipPitch = offsets(hipShot.Direction, hip.Weapon:GetFinalDirection(hipShot))
			local zoomYaw, zoomPitch = offsets(zoomedShot.Direction, zoomed.Weapon:GetFinalDirection(zoomedShot))
			t.expect(math.abs(hipYaw) + math.abs(hipPitch)).toBeGreaterThan(0)
			t.expect(zoomYaw).toBeCloseTo(hipYaw * AK_ZOOM.SpreadScale, 1e-6)
			t.expect(zoomPitch).toBeCloseTo(hipPitch * AK_ZOOM.SpreadScale, 1e-6)
			-- the server resolves the shot with its own zoom clock (the same ramp) to the predicted direction
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "InkAK")
			local zoom = zoomed.Weapon:GetZoom(zoomedShot.ClientTime)
			t.expect(zoom).toBe(1)
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, zoomedShot, { Zoom = zoom }))
			t.expect((resolved.Direction - zoomed.Weapon:GetFinalDirection(zoomedShot)).Magnitude).toBeLessThan(1e-6)
			t.expect(resolved.Charge).toBeNil() -- only pellet weapons tell remote players their zoom
			-- and without a zoom (ValidatedShot.Zoom nil, as for bots) the hip cone
			local hipFake = FakeServer.new()
			local hipRuntime = FakeServer.Runtime(hipFake, behaviour, "InkAK")
			local hipResolved = behaviour.Resolve(hipFake.Context, FakeServer.FromShotSpec(hipFake, hipRuntime, hipShot))
			t.expect((hipResolved.Direction - hip.Weapon:GetFinalDirection(hipShot)).Magnitude).toBeLessThan(1e-6)
		end)

		t.it("ramps the cone while the zoom comes in (a quick tap never gives a precise shot)", function()
			local h = FakeClient.new(Shooter, "InkAK")
			local start = h.Now
			h.Weapon:SetZoom(true)
			FakeClient.Run(h, AK_ZOOM.InTime / 2)
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, FRAME)
			t.expect(#shots).toBe(1)
			local shot = shots[1]
			local factor = Zoom.Factor(AK_ZOOM, start, shot.ClientTime)
			t.expect(factor).toBeGreaterThan(0.4)
			t.expect(factor).toBeLessThan(0.6)
			local hipCone = Spread.ConeDegrees(assert(AK.Spread), true, 0)
			t.expect(h.Weapon:GetShotCone(shot.Seq)).toBeCloseTo(hipCone * Zoom.SpreadScale(AK_ZOOM, factor), 1e-9)
			t.expect(h.Weapon:GetZoom(shot.ClientTime)).toBeCloseTo(factor, 1e-12)
		end)

		t.it("tightens the shotgun's pellets for the shooter, the server and remote players alike", function()
			local behaviour = serverBehaviour("Shooter")
			local pellets = assert(SHOTGUN.Pellets)
			local h = FakeClient.new(Shooter, "InkShotgun")
			h.Weapon:SetZoom(true)
			FakeClient.Run(h, SHOTGUN_ZOOM.InTime + 0.05)
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, FRAME)
			t.expect(#shots).toBe(1)
			local shot = shots[1]
			h.Weapon:RenderShot(shot)
			t.expect(#h.Renderer.Spawned).toBe(pellets.Count)
			-- the server's rounds fly the predicted pellets, and its ShotFired tells the zoom (Charge)
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "InkShotgun")
			local zoom = h.Weapon:GetZoom(shot.ClientTime)
			t.expect(zoom).toBe(1)
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot, { Zoom = zoom }))
			t.expect(resolved.Charge).toBe(1)
			t.expect(#fake.Spawned).toBe(pellets.Count)
			for index, spec in fake.Spawned do
				t.expect((spec.Velocity - h.Renderer.Spawned[index].Velocity).Magnitude).toBeLessThan(1e-3)
			end
			-- the pattern is the hip-fire one from the same seed, PelletScale tighter
			local final = resolved.Direction
			local hipPattern = ShooterRules.PelletDirections(SHOTGUN, final, shot.Seed)
			for index = 2, pellets.Count do
				local hipYaw, hipPitch = offsets(final, hipPattern[index])
				local zoomYaw, zoomPitch = offsets(final, fake.Spawned[index].Velocity.Unit)
				t.expect(zoomYaw).toBeCloseTo(hipYaw * PELLET_SCALE, 1e-5)
				t.expect(zoomPitch).toBeCloseTo(hipPitch * PELLET_SCALE, 1e-5)
			end
			-- a remote copy (ShotFired: final direction, seed, Charge = the zoom) draws the same pellets
			local remote = FakeClient.new(Shooter, "InkShotgun")
			local shotFired = {
				ShooterId = 9,
				WeaponId = "InkShotgun",
				Origin = shot.Origin,
				Direction = final,
				Seed = resolved.Seed,
				ServerTime = 100,
				Charge = resolved.Charge,
			}
			Shooter.RenderRemoteShot(remote.Renderer, SHOTGUN, shotFired :: any, Color3.new(1, 0, 0), 0)
			t.expect(#remote.Renderer.Spawned).toBe(pellets.Count)
			for index, spawned in remote.Renderer.Spawned do
				t.expect((spawned.Velocity.Unit - fake.Spawned[index].Velocity.Unit).Magnitude).toBeLessThan(1e-5)
			end
			-- an unzoomed pump says so (Charge 0): remote copies keep the hip-fire pattern
			local hipFake = FakeServer.new()
			local hipRuntime = FakeServer.Runtime(hipFake, behaviour, "InkShotgun")
			t.expect(behaviour.Resolve(hipFake.Context, FakeServer.FromShotSpec(hipFake, hipRuntime, shot)).Charge).toBe(0)
		end)

		t.it("shrinks the Ink RPG's rocket cone, predicted like the server resolves it (Blaster)", function()
			local behaviour = serverBehaviour("Blaster")
			local h = FakeClient.new(Blaster, "InkRPG")
			local hipCone = h.Weapon:GetReticleState().Spread
			h.Weapon:SetZoom(true)
			FakeClient.Run(h, RPG_ZOOM.InTime + 0.05)
			t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(hipCone * RPG_ZOOM.SpreadScale, 1e-9)
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, FRAME)
			t.expect(#shots).toBe(1)
			local shot = shots[1]
			t.expect(h.Weapon:GetShotCone(shot.Seq)).toBeCloseTo(hipCone * RPG_ZOOM.SpreadScale, 1e-9)
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "InkRPG")
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot, { Zoom = h.Weapon:GetZoom(shot.ClientTime) }))
			t.expect((resolved.Direction - h.Weapon:GetFinalDirection(shot)).Magnitude).toBeLessThan(1e-6)
		end)
	end)
end
