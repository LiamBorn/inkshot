--!strict
-- (2026-11-05, user: "1. Remove the ink/gooey bubble when someone charges up the sniper and any other weapon that has it
-- 2. When someone charges up the sniper make it so that the beam comes from the barrel of the gun") The charge orb is off
-- for every laser sight (ShotVfxConfig.Orb.Enabled); a charger's laser sight and its shot ribbon start at the shooter's
-- visible barrel tip (ProjectileRenderer.LaserShooter / beamStart, FXController's SetLaserBarrels resolver, the barrel
-- hints' flush). reference/charge_beam/CHANGES.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local Charger = require(ReplicatedStorage.Shared.Weapons.Archetypes.Charger)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Support = script.Parent.Parent.Weapons.Archetypes.Support
local FakeClient = require(Support.FakeClient)
local ArchetypeFixtures = require(Support.ArchetypeFixtures)

local Client = StarterPlayer.StarterPlayerScripts.Client
local ProjectileRenderer: any = require(Client.Rendering.ProjectileRenderer)

local DEF: any = ArchetypeFixtures.GlintCharger
local MUZZLE_SHOT: any = ShotVfxConfig.MuzzleShot

-- a detached held gun: a `name` model with its Grip at `at` and the Grip's own Muzzle attachment
local function gun(name: string, at: CFrame): (Model, BasePart, Attachment)
	local model = Instance.new("Model")
	model.Name = name
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Anchored = true
	grip.CFrame = at
	grip.Parent = model
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0.45, -2.2)
	muzzle.Parent = grip
	return model, grip, muzzle
end

return function(t: TestKit.Context)
	t.describe("Charge beam", function()
		t.it("draws no charge orb on any laser sight (the client's one Orb call waits on Orb.Enabled)", function()
			t.expect(ShotVfxConfig.Orb.Enabled).toBe(false)
			local renderer = Client.Rendering.ProjectileRenderer
			local calls = 0
			for _ in string.gmatch(renderer.Source, ":Orb%(") do
				calls += 1
			end
			t.expect(calls).toBe(1)
			t.expect(string.find(renderer.Source, "if ORB%.Enabled == true then%s+getVfx%(%):Orb%(") ~= nil).toBe(true)
			local others = {}
			for _, item in Client:GetDescendants() do
				if item:IsA("LuaSourceContainer") and item ~= renderer and item.Name ~= "ShotVfx" then
					if string.find((item :: any).Source, ":Orb(", 1, true) ~= nil then
						table.insert(others, item:GetFullName())
					end
				end
			end
			t.expect(table.concat(others, ", ")).toBe("")
		end)

		t.it("knows whose sight each Charger laser is: mine, a remote shooter's, nobody's for the showroom's", function()
			local h = FakeClient.new(Charger, DEF)
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 0.5)
			local keys = {}
			for key in h.Renderer.Lasers do
				table.insert(keys, key)
			end
			t.expect(keys).toEqual({ "LocalCharger" })
			t.expect(ProjectileRenderer.LaserShooter(keys[1], 42)).toBe(42)
			t.expect(ProjectileRenderer.LaserShooter(keys[1], nil)).toBeNil()
			local remote = FakeClient.new(Charger, DEF).Renderer
			for _, shooter in { 7, -3, 123456789 } do
				local telegraph = {
					ShooterId = shooter,
					WeaponId = DEF.Id,
					Origin = Vector3.new(0, 4, 0),
					Direction = Vector3.new(0, 0, -1),
					Seed = 0,
					ServerTime = 50,
					Charge = 0.5,
					Variant = "ChargeBegin",
				}
				Charger.RenderRemoteShot(remote, DEF, telegraph :: any, Color3.new(1, 0, 0), 0, nil)
			end
			local shooters = {}
			for key in remote.Lasers do
				table.insert(shooters, ProjectileRenderer.LaserShooter(key, 42))
			end
			table.sort(shooters)
			t.expect(shooters).toEqual({ -3, 7, 123456789 })
			t.expect(ProjectileRenderer.LaserShooter("ShowroomCharger", 42)).toBeNil()
			t.expect(ProjectileRenderer.LaserShooter("Charger:", 42)).toBeNil()
			t.expect(ProjectileRenderer.LaserShooter("Charger:abc", 42)).toBeNil()
		end)

		t.it("starts at a known gun's measured barrel tip and rides it as the gun turns", function()
			t.expect(MUZZLE_SHOT.BeamFromBarrel).toBe(true)
			local tip = MUZZLE_SHOT.Tips.InkSniper
			t.expect(tip).never.toBeNil()
			local model, grip, muzzle = gun("InkSniper", CFrame.new(0, 4, 0) * CFrame.Angles(0, math.rad(30), 0))
			local at = grip.CFrame:PointToWorldSpace(tip)
			-- the gameplay origin (chest + right + forward) sits a stud or two off the visible tip
			local start = ProjectileRenderer.beamStart(muzzle, at + Vector3.new(0.6, -0.4, 1.2))
			t.expect((start - at).Magnitude).toBeCloseTo(0, 1e-4)
			grip.CFrame = CFrame.new(3, 5, 1) * CFrame.Angles(0.2, -0.5, 0)
			at = grip.CFrame:PointToWorldSpace(tip)
			start = ProjectileRenderer.beamStart(muzzle, at + Vector3.new(0, -1.5, 0.5))
			t.expect((start - at).Magnitude).toBeCloseTo(0, 1e-4)
			model:Destroy()
		end)

		t.it("falls back to an unknown gun's Muzzle, and to the shot's origin with no barrel near it", function()
			local origin = Vector3.new(10, 4, 0)
			t.expect(ProjectileRenderer.beamStart(nil, origin)).toEqual(origin)
			local model, grip, muzzle = gun("SomeNewGun", CFrame.new(10, 4, 1))
			t.expect((ProjectileRenderer.beamStart(muzzle, origin) - muzzle.WorldPosition).Magnitude).toBeCloseTo(0, 1e-4)
			-- a parked puppet / a gun far from its shot
			grip.CFrame = CFrame.new(10, 4, 1 + MUZZLE_SHOT.MaxGap + 5)
			t.expect(ProjectileRenderer.beamStart(muzzle, origin)).toEqual(origin)
			-- a barrel that's gone
			grip.CFrame = CFrame.new(10, 4, 1)
			muzzle.Parent = nil
			t.expect(ProjectileRenderer.beamStart(muzzle, origin)).toEqual(origin)
			model:Destroy()
		end)

		t.it("is wired: the sight and the shot ribbon start from beamStart, FXController hands in the puppets' Muzzle", function()
			t.expect(function()
				ProjectileRenderer:SetLaserBarrels(5 :: any)
			end).toThrow("expected a function or nil")
			local renderer = Client.Rendering.ProjectileRenderer.Source
			t.expect(string.find(renderer, "ProjectileRenderer.beamStart(laserBarrel(key), origin)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(renderer, "effects:Beam(ProjectileRenderer.beamStart(barrelFor(beam.From), beam.From)", 1, true) ~= nil).toBe(true)
			local fx = Client.Controllers.FXController.Source
			t.expect(string.find(fx, "laserRenderer:SetLaserBarrels(function(key: string)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(fx, "laserRenderer.LaserShooter(key, localId())", 1, true) ~= nil).toBe(true)
		end)
	end)
end
