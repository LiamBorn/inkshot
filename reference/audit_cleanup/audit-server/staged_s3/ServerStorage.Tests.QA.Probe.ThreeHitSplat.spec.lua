--!strict
--[[
	QA/Probe/ThreeHitSplat — opt-in live probe for the intermittent owner-spec failure
	`Weapons/Integration/WeaponLive` "splats a full-health target with exactly three hits" (R-INT5):
	repeats that case on the same kind of lane (shooter at A facing +X, anchored target LANE studs out
	and SIDESTEP to the side, on its own ink) and prints, per trial, the accepted shots, the hits that
	landed with their damage, the target's health after each shot and the time between hits, so a
	miss, a regeneration between hits and a damage change can be told apart.
	Runs only when this module has the attribute Run = true (set it from the Server datamodel right
	before the run; it clears it); otherwise it skips. Live only (playtest, Server datamodel, DevBridge):
		game.ServerStorage.Tests.QA.Probe["ThreeHitSplat.spec"]:SetAttribute("Run", true)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Probe/ThreeHitSplat" })
	Owner: Chat 26 (QA).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SPRITZER = WeaponData.Require("InkAK")
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
local LANE = 24
local SIDESTEP = 12
local TRIALS = 15

return function(t: TestKit.Context)
	if not QaKit.live() or script:GetAttribute("Run") ~= true then
		t.skip("three-hit splat probe (opt-in: attribute Run = true, live only)", function() end)
		return
	end
	script:SetAttribute("Run", nil)

	local S = QaKit.services({
		"CharacterService",
		"DamageService",
		"MovementValidationService",
		"PaintService",
		"ProjectileService",
		"RespawnService",
		"TeamService",
		"WeaponService",
	})

	local map = Workspace:FindFirstChild("ActiveMap")

	-- WeaponLive's lane search: open, flat, clear at body height, 40 studs from players.
	local function findLane(): { A: Vector3, Side: Vector3 }?
		if map == nil then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		local centre, size = (map :: Model):GetBoundingBox()
		local top = centre.Position.Y + size.Y / 2 + 5
		local function floorAt(x: number, z: number): Vector3?
			local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(size.Y + 20), 0), params)
			return if hit ~= nil and hit.Normal.Y > 0.99 then hit.Position else nil
		end
		local function clear(from: Vector3, to: Vector3): boolean
			return Workspace:Raycast(from, to - from, params) == nil
		end
		local players: { Vector3 } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			if root ~= nil and root:IsA("BasePart") then
				table.insert(players, root.Position)
			end
		end
		local flat = Vector3.new(1, 0, 1)
		for ring = 0, 10 do
			for dx = -ring, ring do
				for dz = -ring, ring do
					if math.max(math.abs(dx), math.abs(dz)) == ring then
						local a = floorAt(centre.Position.X + dx * 12, centre.Position.Z + dz * 12)
						if a ~= nil then
							local b = floorAt(a.X + LANE, a.Z)
							local side = floorAt(a.X + LANE, a.Z + SIDESTEP)
							local far = true
							for _, position in players do
								if ((position - a) * flat).Magnitude < 40 or ((position - a - Vector3.new(LANE, 0, 0)) * flat).Magnitude < 40 then
									far = false
								end
							end
							if
								far
								and b ~= nil
								and side ~= nil
								and math.abs(b.Y - a.Y) < 0.05
								and math.abs(side.Y - a.Y) < 0.05
								and clear(a + Vector3.new(0, 4.2, 0), side + Vector3.new(0, 4.2, 0))
								and clear(a + Vector3.new(0, 1, 0), side + Vector3.new(0, 1, 0))
							then
								return { A = a, Side = side }
							end
						end
					end
				end
			end
		end
		return nil
	end

	local function rootCFrame(feet: Vector3, facing: Vector3): CFrame
		local root = feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)
		return CFrame.lookAt(root, root + facing)
	end

	local function place(id: number, feet: Vector3, facing: Vector3)
		S.MovementValidationService:GrantGrace(id, 3)
		local root = S.CharacterService:GetRootPart(id) :: BasePart
		root.Anchored = true
		;(S.CharacterService:GetCharacter(id) :: Model):PivotTo(rootCFrame(feet, facing))
	end

	local function ready(id: number, feet: Vector3, facing: Vector3)
		if S.CharacterService:GetRootPart(id) == nil or not S.DamageService:IsAlive(id) then
			S.CharacterService:SpawnCharacter(id, rootCFrame(feet, facing))
		end
		place(id, feet, facing)
		S.CharacterService:RemoveModifier(id, CharacterState.Modifier.SpawnProtected)
		S.CharacterService:SetState(id, CharacterState.Id.KidGround, "QaProbe")
		S.DamageService:ResetHealth(id)
	end

	t.it("repeats the three-hit splat and prints what happened to every shot", function()
		local lane = findLane()
		assert(lane ~= nil, "no open lane on the active map")
		local respawns = S.RespawnService:IsEnabled()
		S.RespawnService:SetEnabled(false)
		local shooter = S.CharacterService:RegisterBot("QaProbeShooter").Id
		local target = S.CharacterService:RegisterBot("QaProbeTarget").Id
		local hits: { any } = {}
		local connection = S.DamageService.Damaged:Connect(function(request: any, result: any)
			if request.VictimId == target and request.AttackerId == shooter then
				table.insert(hits, { At = os.clock(), Amount = request.Amount, Applied = result.Applied, Health = result.VictimHealth })
			end
		end)
		local ok, problem = pcall(function()
			S.TeamService:SetTeam(shooter, 1)
			S.TeamService:SetTeam(target, 2)
			ready(shooter, lane.A, Vector3.xAxis)
			assert(S.WeaponService:Equip(shooter, { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" }), "equip")
			local seq = S.WeaponService:GetFireSequence(shooter)
			local survived = 0
			for trial = 1, TRIALS do
				ready(target, lane.Side, -Vector3.xAxis)
				local combatant = S.CharacterService:GetCombatant(target)
				S.PaintService:Paint(
					{ OwnerId = combatant.PaintOwnerId, CombatantId = target, Kind = "System" },
					{ Position = lane.Side + Vector3.new(0, 0.3, 0), Radius = 7, Normal = Vector3.yAxis }
				)
				S.CharacterService:AddInk(shooter, 100)
				task.wait(0.3)
				table.clear(hits)
				local accepted, healths, gaps = 0, {}, {}
				local last = os.clock()
				for _ = 1, 3 do
					task.wait(SPRITZER.FireInterval * (1 + VALIDATION.BurstShots) + 0.05)
					local root = S.CharacterService:GetRootPart(target) :: BasePart
					local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
					local shooterRoot = S.CharacterService:GetRootPart(shooter) :: BasePart
					local shooterChest = ShotMath.GetChest(ShotMath.GetFeet(shooterRoot.Position))
					local muzzle = S.WeaponService:GetMuzzlePosition(shooter, (chest - shooterChest).Unit)
					local direction = (chest - muzzle).Unit
					seq += 1
					local sent = S.WeaponService:SubmitFire(shooter, {
						Seq = seq,
						WeaponId = "InkAK",
						Origin = S.WeaponService:GetMuzzlePosition(shooter, direction),
						Direction = direction,
						ClientTime = Workspace:GetServerTimeNow(),
					})
					if sent then
						accepted += 1
					end
					task.wait(0.3)
					table.insert(healths, string.format("%.0f", S.DamageService:GetHealth(target)))
					table.insert(gaps, string.format("%.2f", os.clock() - last))
					last = os.clock()
				end
				local deadline = os.clock() + 2
				while S.DamageService:IsAlive(target) and os.clock() < deadline do
					task.wait(0.05)
				end
				local alive = S.DamageService:IsAlive(target)
				if alive then
					survived += 1
				end
				local landed: { string } = {}
				for index, hit in hits do
					local gap = if index > 1 then hit.At - hits[index - 1].At else 0
					table.insert(landed, string.format("%.0f/%.0f->%.0f (+%.2fs)", hit.Amount, hit.Applied or -1, hit.Health or -1, gap))
				end
				print(
					string.format(
						"[QA probe 3hit] trial %d: accepted %d, hits %d [%s], health after shots [%s], loop gaps [%s], alive %s",
						trial,
						accepted,
						#hits,
						table.concat(landed, ", "),
						table.concat(healths, ", "),
						table.concat(gaps, ", "),
						tostring(alive)
					)
				)
			end
			print(string.format("[QA probe 3hit] %d of %d targets survived three accepted InkAK shots", survived, TRIALS))
		end)
		connection:Disconnect()
		for _, id in { shooter, target } do
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		S.RespawnService:SetEnabled(respawns)
		if not ok then
			error(problem, 0)
		end
	end)
end
