--!strict
--[[
	Integration (playtest, Server datamodel) — the zoom (2026-10-07, Shared/Weapons/Zoom) on the LIVE WeaponService:
	a shooter bot on an open floor (Tests/Bombs/Support/Live: RespawnService suspended, the bot unregistered and
	the paint reset at the end). Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Integration/ZoomLive" })
	Checks: BeginZoom / EndZoom of the gun in hand set and clear the zoom clock (GetZoom ramps over InTime, a second
	BeginZoom keeps the first start); a zoom for another weapon or for one without a Zoom block is refused; a slot
	switch, an equip and ResetCombatant drop it; a zoomed shot's round flies the predicted direction (the cone x
	SpreadScale), a hip shot the wide one. With the Studio player alive: a backdated BeginZoom through Net is
	anchored to the measured latency (the player's Action Seq is handed back after).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

local AK = WeaponData.Require("InkAK")
local AK_ZOOM = assert(AK.Zoom)
local AK_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" }
local SWITCH_TIME = WeaponData.Framework.Slots.SwitchTime
local LANE = 8

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("zoom integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("zoom integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(LANE, 12)
	if arena == nil then
		t.skip("zoom integration (no open floor found on the active map)", function() end)
		return
	end
	local W = S.WeaponService
	local CS = S.CharacterService
	local session = Live.session(S)
	local forward: Vector3 = arena.Direction
	local shooterFeet: Vector3 = arena.Center - forward * (LANE / 2)

	local shooter: any = nil
	local seq = { Fire = 0, Action = 0, Switch = 0 }

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function action(weaponId: string, kind: string, clientTime: number?): (boolean, string?)
		seq.Action += 1
		return W:SubmitAction(shooter.Id, { Seq = seq.Action, WeaponId = weaponId, Action = kind, ClientTime = clientTime or now() })
	end

	local function switch(slot: number): (boolean, string?)
		seq.Switch += 1
		return W:SubmitSwitchSlot(shooter.Id, { Seq = seq.Switch, Slot = slot, ClientTime = now() })
	end

	local function fire(weaponId: string, direction: Vector3): (boolean, string?)
		seq.Fire += 1
		return W:SubmitFire(shooter.Id, {
			Seq = seq.Fire,
			WeaponId = weaponId,
			Origin = W:GetMuzzlePosition(shooter.Id, direction),
			Direction = direction.Unit,
			ClientTime = now(),
		})
	end

	-- A shot at the floor ahead of the shooter (nothing to hit).
	local function floorShot(): Vector3
		local chest = ShotMath.GetChest(ShotMath.GetFeet(CS:GetRootPart(shooter.Id).Position))
		local point = shooterFeet + forward * 6
		local muzzle = W:GetMuzzlePosition(shooter.Id, (point - chest).Unit)
		return (point - muzzle).Unit
	end

	local function setup()
		if session.Ready then
			return
		end
		session.Begin()
		shooter = session.SpawnBot("ZoomSpecShooter", 1, shooterFeet, forward)
		session.FriendlyFloor(shooter, shooterFeet, 4)
		seq.Fire = W:GetFireSequence(shooter.Id)
		seq.Action = W:GetSequence(shooter.Id, "Action")
		seq.Switch = W:GetSequence(shooter.Id, "Switch")
		task.wait(0.3)
	end

	t.describe("live zoom", function()
		t.beforeEach(setup)

		t.it("sets and clears the zoom clock of the gun in hand (BeginZoom / EndZoom)", function()
			W:ResetCombatant(shooter.Id)
			t.expect(W:GetZoom(shooter.Id)).toBe(0)
			local start = now()
			t.expect((action("InkAK", "BeginZoom", start))).toBe(true)
			t.expect(W:GetZoom(shooter.Id, start)).toBe(0)
			t.expect(W:GetZoom(shooter.Id, start + AK_ZOOM.InTime / 2)).toBeCloseTo(0.5, 1e-6)
			t.expect(W:GetZoom(shooter.Id, start + AK_ZOOM.InTime)).toBeCloseTo(1, 1e-6)
			-- a second BeginZoom keeps the first start
			t.expect((action("InkAK", "BeginZoom", start + 0.1))).toBe(true)
			t.expect(W:GetZoom(shooter.Id, start + AK_ZOOM.InTime)).toBeCloseTo(1, 1e-6)
			t.expect((action("InkAK", "EndZoom"))).toBe(true)
			t.expect(W:GetZoom(shooter.Id, start + 5)).toBe(0)
			t.expect((action("InkAK", "EndZoom"))).toBe(true) -- not zoomed: nothing changes
		end)

		t.it("refuses a zoom for another weapon, or for a weapon without a Zoom block", function()
			local ok, reason = action("InkPistol", "BeginZoom")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotEquipped")
			t.expect(W:GetZoom(shooter.Id, now() + 1)).toBe(0)
			t.expect(W:Equip(shooter.Id, { WeaponId = "SwellRoller", SubWeaponId = "", SpecialId = "" })).toBe(true)
			local refused, why2 = action("SwellRoller", "BeginZoom")
			t.expect(refused).toBe(false)
			t.expect(why2).toBe("NoZoom")
			t.expect(W:GetZoom(shooter.Id, now() + 1)).toBe(0)
			t.expect(W:Equip(shooter.Id, AK_LOADOUT)).toBe(true)
		end)

		t.it("drops the zoom on a slot switch, an equip and ResetCombatant", function()
			t.expect((action("InkAK", "BeginZoom", now() - 0.5))).toBe(true)
			t.expect(W:GetZoom(shooter.Id)).toBe(1)
			t.expect((switch(2))).toBe(true)
			t.expect(W:GetZoom(shooter.Id)).toBe(0)
			local stale, reason = action("InkAK", "BeginZoom") -- the AK is no longer in hand
			t.expect(stale).toBe(false)
			t.expect(reason).toBe("NotEquipped")
			t.expect((action("InkPistol", "BeginZoom", now() - 0.5))).toBe(true)
			t.expect(W:GetZoom(shooter.Id)).toBe(1)
			t.expect((switch(1))).toBe(true)
			t.expect(W:GetZoom(shooter.Id)).toBe(0)
			t.expect((action("InkAK", "BeginZoom", now() - 0.5))).toBe(true)
			W:ResetCombatant(shooter.Id)
			t.expect(W:GetZoom(shooter.Id)).toBe(0)
			t.expect((action("InkAK", "BeginZoom", now() - 0.5))).toBe(true)
			t.expect(W:Equip(shooter.Id, AK_LOADOUT)).toBe(true)
			t.expect(W:GetZoom(shooter.Id)).toBe(0)
		end)

		t.it("flies a zoomed shot's round along the predicted, tighter direction (a hip shot: the wide one)", function()
			local projectiles = S.ProjectileService
			if table.isfrozen(projectiles) then
				print("[ZoomLive] ProjectileService is frozen: round directions not observed")
				return
			end
			task.wait(SWITCH_TIME + 0.05) -- the previous test's switches
			local spawned: { any } = {}
			local original = projectiles.Spawn
			projectiles.Spawn = function(self: any, spec: any): number
				if spec.OwnerId == shooter.Id then
					table.insert(spawned, spec)
				end
				return original(self, spec)
			end
			local ok, problem = pcall(function()
				W:_SetAmmo(shooter.Id, math.huge)
				local direction = floorShot()
				for _, zoomed in { false, true } do
					W:ResetCombatant(shooter.Id) -- a fresh bloom, no zoom
					task.wait(AK.FireInterval + 0.05)
					if zoomed then
						t.expect((action("InkAK", "BeginZoom", now() - 0.5))).toBe(true)
					end
					table.clear(spawned)
					local accepted, reason = fire("InkAK", direction)
					if not accepted then
						t.fail("the shot was refused: " .. tostring(reason))
					end
					t.expect(#spawned).toBe(1)
					local grounded = CharacterState.GetInfo(CS:GetState(shooter.Id)).Grounded
					local cone = Spread.ConeDegrees(assert(AK.Spread), grounded, 0) * (if zoomed then AK_ZOOM.SpreadScale else 1)
					local expected = Spread.Deviate(direction, cone, Random.new(ShotMath.ShotSeed(shooter.Id, seq.Fire)))
					t.expect((spawned[1].Velocity.Unit - expected).Magnitude).toBeLessThan(1e-4)
				end
			end)
			projectiles.Spawn = original
			W:_SetAmmo(shooter.Id, math.huge)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("anchors a player's backdated BeginZoom to the measured latency", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then CS:GetCombatantByPlayer(player) else nil
			local info = if combatant ~= nil then W:GetArsenal(combatant.Id) else nil
			local slotName = if info ~= nil then WeaponSlots.NameOf(info.ActiveSlot) else nil
			local weaponId = if info ~= nil and slotName ~= nil then (info.Slots :: any)[slotName] else nil
			local definition = WeaponData.Get(weaponId)
			local zoom = if definition ~= nil then definition.Zoom else nil
			if player == nil or combatant == nil or zoom == nil or CS:GetRootPart(combatant.Id) == nil then
				print("[ZoomLive] no Studio player holding a zoomable gun: Net path not exercised")
				return
			end
			local id = combatant.Id
			local actionSeq = W:GetSequence(id, "Action") -- the player's own client keeps counting: handed back
			local allowance = W:GetTimingAllowance(player)
			local arrival = now()
			-- "zoomed in 0.9 s ago": the start moves up to arrival - allowance, so the ramp is not skipped
			Net.Server._Dispatch(player, "RequestWeaponAction", {
				Seq = actionSeq + 1,
				WeaponId = weaponId,
				Action = "BeginZoom",
				ClientTime = arrival - 0.9,
			})
			local since = arrival - allowance
			t.expect(W:GetZoom(id, since + zoom.InTime / 2)).toBeCloseTo(0.5, 0.1)
			Net.Server._Dispatch(player, "RequestWeaponAction", {
				Seq = actionSeq + 2,
				WeaponId = weaponId,
				Action = "EndZoom",
				ClientTime = now(),
			})
			t.expect(W:GetZoom(id, now() + 1)).toBe(0)
			W:_SetSequence(id, "Action", actionSeq)
		end)

		t.it("cleans up", function()
			session.Cleanup()
			t.expect(CS:GetCombatant(shooter.Id)).toBeNil()
		end)
	end)
end
