--!strict
--[[
	Integration (playtest, Server datamodel) — the gun inspect's server side (gun inspect build, stream D, 2026-10-10;
	reference/gun_inspect/PLAN.md §7) on the LIVE WeaponService: a bot holding the InkAK on an open floor
	(Tests/Bombs/Support/Live: RespawnService suspended, the bot unregistered and the paint reset at the end). Run
	through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Integration/InspectLive" })
	Checks: BeginInspect for the gun in hand writes the record attribute InspectEndsAt (arrival + InspectConfig.Duration,
	ServerTime) and EndInspect clears it; a restart within InspectConfig.Server.MinSpacing is refused, one after it
	accepted; it is refused for another gun, the grenade slot, while zoomed or reloading; a real shot, a reload start,
	a slot switch, BeginZoom and ResetCombatant clear it; a splat clears it (the Heartbeat), it is refused while
	splatted, and a respawn clears it; the Heartbeat clears it once it expires. With the Studio player alive and armed:
	BeginInspect / EndInspect through Net (the RequestWeaponAction validator takes the two new actions) and a restart
	within the spacing refused and reported as "Weapon.Inspect" (the player's Action Seq is handed back after).
	The rules themselves are Weapons/InspectServer (Edit mode). Owner: the gun inspect build (stream D).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

local ATTR = Keys.CombatantAttributes
local AK = WeaponData.Require("InkAK")
local AK_MAG = assert(AK.Magazine)
local AK_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" }
local SWITCH_TIME = WeaponData.Framework.Slots.SwitchTime
-- (2026-11-10, weapon inspect build) the InkAK's inspect: its Showcase preset's length (Style "Classic": the 3 s)
local DURATION = InspectShow.duration(InspectShow.presetFor("InkAK"))
local SPACING = InspectConfig.Server.MinSpacing + 0.05 -- a restart the server accepts
local LANE = 8

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("inspect integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("inspect integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(LANE, 12)
	if arena == nil then
		t.skip("inspect integration (no open floor found on the active map)", function() end)
		return
	end
	local W = S.WeaponService
	local CS = S.CharacterService
	local session = Live.session(S)
	local forward: Vector3 = arena.Direction
	local shooterFeet: Vector3 = arena.Center - forward * (LANE / 2)

	local shooter: any = nil
	local seq = { Fire = 0, Action = 0, Switch = 0, Reload = 0 }
	local lastStart = -math.huge -- os.clock() of the last accepted start (the server's spacing)

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function endsAt(): any
		return shooter.Record:GetAttribute(ATTR.InspectEndsAt)
	end

	local function action(kind: string, weaponId: string?): (boolean, string?)
		seq.Action += 1
		return W:SubmitAction(shooter.Id, { Seq = seq.Action, WeaponId = weaponId or "InkAK", Action = kind, ClientTime = now() })
	end

	local function begin(): (boolean, string?)
		local ok, reason = action("BeginInspect")
		if ok then
			lastStart = os.clock()
		end
		return ok, reason
	end

	-- Waits out MinSpacing after the last accepted start.
	local function waitSpacing()
		local left = lastStart + SPACING - os.clock()
		if left > 0 then
			task.wait(left)
		end
	end

	local function switch(slot: number): (boolean, string?)
		seq.Switch += 1
		return W:SubmitSwitchSlot(shooter.Id, { Seq = seq.Switch, Slot = slot, ClientTime = now() })
	end

	local function reload(): (boolean, string?)
		seq.Reload += 1
		return W:SubmitReload(shooter.Id, { Seq = seq.Reload, Slot = W:GetActiveSlot(shooter.Id), ClientTime = now() })
	end

	local function fire(direction: Vector3): (boolean, string?)
		seq.Fire += 1
		return W:SubmitFire(shooter.Id, {
			Seq = seq.Fire,
			WeaponId = "InkAK",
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

	local function canFire(): boolean
		return CharacterState.GetInfo(CS:GetState(shooter.Id)).CanFire and CS:GetRootPart(shooter.Id) ~= nil
	end

	local function setup()
		if session.Ready then
			return
		end
		session.Begin()
		shooter = session.SpawnBot("InspectSpecShooter", 1, shooterFeet, forward, AK_LOADOUT)
		session.FriendlyFloor(shooter, shooterFeet, 4)
		seq.Fire = W:GetFireSequence(shooter.Id)
		seq.Action = W:GetSequence(shooter.Id, "Action")
		seq.Switch = W:GetSequence(shooter.Id, "Switch")
		seq.Reload = W:GetSequence(shooter.Id, "Reload")
		task.wait(0.3)
	end

	t.describe("live inspect", function()
		t.beforeEach(setup)

		t.it("publishes InspectEndsAt = arrival + Duration for the gun in hand; EndInspect clears it", function()
			W:ResetCombatant(shooter.Id)
			t.expect(endsAt()).toBeNil()
			waitSpacing()
			local before = now()
			local ok, reason = begin()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local value = endsAt()
			t.expect(type(value)).toBe("number")
			t.expect(value).toBeGreaterThanOrEqual(before + DURATION)
			t.expect(value).toBeLessThanOrEqual(now() + DURATION)
			t.expect((action("EndInspect"))).toBe(true)
			t.expect(endsAt()).toBeNil()
			t.expect((action("EndInspect"))).toBe(true) -- none running: nothing changes
		end)

		t.it("refuses a restart within MinSpacing and accepts one after it", function()
			waitSpacing()
			t.expect((begin())).toBe(true)
			local first = endsAt()
			local refused, reason = begin()
			t.expect(refused).toBe(false)
			t.expect(reason).toBe("Spacing")
			t.expect(endsAt()).toBe(first)
			waitSpacing()
			t.expect((begin())).toBe(true)
			t.expect(endsAt()).toBeGreaterThan(first)
			t.expect((action("EndInspect"))).toBe(true)
		end)

		t.it("refuses another gun, the grenade slot, and a gun that is zoomed or reloading", function()
			t.expect(select(2, action("BeginInspect", "InkPistol"))).toBe("NotEquipped")
			t.expect((action("BeginZoom"))).toBe(true)
			t.expect(select(2, begin())).toBe("Zoomed")
			t.expect((action("EndZoom"))).toBe(true)
			W:_SetAmmo(shooter.Id, AK_MAG.Size - 1)
			t.expect((reload())).toBe(true)
			t.expect(select(2, begin())).toBe("Reloading")
			W:_SetAmmo(shooter.Id, math.huge) -- full: the reload is cancelled
			t.expect((switch(3))).toBe(true) -- the grenade: no gun in hand
			t.expect(select(2, begin())).toBe("NotEquipped")
			t.expect((switch(1))).toBe(true)
			task.wait(SWITCH_TIME + 0.05)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("is cleared by a real shot, a reload start, a slot switch, BeginZoom and ResetCombatant", function()
			W:_SetAmmo(shooter.Id, math.huge)
			-- a shot
			waitSpacing()
			t.expect((begin())).toBe(true)
			local shot, reason = fire(floorShot())
			if not shot then
				t.fail("the shot was refused: " .. tostring(reason))
			end
			t.expect(endsAt()).toBeNil()
			-- a reload start (the shot spent a round)
			waitSpacing()
			t.expect((begin())).toBe(true)
			t.expect((reload())).toBe(true)
			t.expect(endsAt()).toBeNil()
			W:_SetAmmo(shooter.Id, math.huge)
			-- a slot switch
			waitSpacing()
			t.expect((begin())).toBe(true)
			t.expect((switch(2))).toBe(true)
			t.expect(endsAt()).toBeNil()
			t.expect((switch(1))).toBe(true)
			task.wait(SWITCH_TIME + 0.05)
			-- BeginZoom
			waitSpacing()
			t.expect((begin())).toBe(true)
			t.expect((action("BeginZoom"))).toBe(true)
			t.expect(endsAt()).toBeNil()
			t.expect((action("EndZoom"))).toBe(true)
			-- ResetCombatant (specials, Duels rounds, the match start)
			waitSpacing()
			t.expect((begin())).toBe(true)
			W:ResetCombatant(shooter.Id)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("is cleared by a splat, refused while splatted, and cleared by a respawn", function()
			waitSpacing()
			t.expect((begin())).toBe(true)
			S.DamageService:Kill(shooter.Id, "System")
			t.expect(CS:GetState(shooter.Id)).toBe(CharacterState.Id.Dead)
			t.expect(Live.waitFor(function()
				return endsAt() == nil
			end, 1)).toBe(true) -- the Heartbeat
			t.expect(select(2, begin())).toBe("Dead")
			session.Revive(shooter, shooterFeet, forward)
			t.expect(Live.waitFor(canFire, 1)).toBe(true)
			waitSpacing()
			t.expect((begin())).toBe(true)
			session.Revive(shooter, shooterFeet, forward) -- a new life (a respawn while alive)
			t.expect(Live.waitFor(function()
				return endsAt() == nil
			end, 1)).toBe(true)
			t.expect(Live.waitFor(canFire, 1)).toBe(true)
		end)

		t.it("is cleared on the Heartbeat once it expires", function()
			waitSpacing()
			t.expect((begin())).toBe(true)
			local value = endsAt()
			task.wait(DURATION - 0.5)
			t.expect(endsAt()).toBe(value) -- still playing
			t.expect(Live.waitFor(function()
				return endsAt() == nil
			end, 1.5)).toBe(true)
			t.expect(now()).toBeGreaterThanOrEqual(value)
		end)

		-- (2026-11-10, weapon inspect build) the hold, on the live service and its Heartbeat
		t.it("(2026-11-10) HoldInspect stands it still past its end on the live Heartbeat; ResumeInspect runs it on", function()
			if InspectShow.style() ~= "Showcase" then
				return
			end
			local function holdAt(): any
				return shooter.Record:GetAttribute(ATTR.InspectHoldAt)
			end
			waitSpacing()
			t.expect((begin())).toBe(true)
			local first = endsAt()
			task.wait(0.6)
			t.expect((action("HoldInspect"))).toBe(true)
			local at = holdAt()
			t.expect(type(at)).toBe("number")
			t.expect(at).toBeGreaterThan(0.4)
			t.expect(at).toBeLessThan(1.5)
			t.expect(endsAt()).toBe(first) -- a hold only writes InspectHoldAt
			task.wait(math.max(0, first - now()) + 0.4) -- past its own end: the Heartbeat leaves a held inspect alone
			t.expect(endsAt()).toBe(first)
			t.expect(holdAt()).toBe(at)
			local before = now()
			t.expect((action("ResumeInspect"))).toBe(true)
			t.expect(holdAt()).toBeNil()
			local value = endsAt()
			t.expect(value).toBeGreaterThanOrEqual(before + DURATION - at - 0.01)
			t.expect(value).toBeLessThanOrEqual(now() + DURATION - at + 0.01)
			-- a gun action ends a held inspect at once
			t.expect((action("HoldInspect"))).toBe(true)
			t.expect(holdAt()).never.toBeNil()
			action("BeginPrimary")
			t.expect(endsAt()).toBeNil()
			t.expect(holdAt()).toBeNil()
			action("EndPrimary")
		end)

		t.it("takes BeginInspect / EndInspect through Net for the Studio player and reports a refused restart", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then CS:GetCombatantByPlayer(player) else nil
			local info = if combatant ~= nil then W:GetArsenal(combatant.Id) else nil
			local slotName = if info ~= nil then WeaponSlots.NameOf(info.ActiveSlot) else nil
			local weaponId = if info ~= nil and slotName ~= nil then (info.Slots :: any)[slotName] else nil
			if
				player == nil
				or combatant == nil
				or info == nil
				or info.Reloading
				or WeaponData.Get(weaponId) == nil
				or CS:GetRootPart(combatant.Id) == nil
				or not CharacterState.GetInfo(CS:GetState(combatant.Id)).CanFire
				or W:GetZoom(combatant.Id, now() + 5) > 0
			then
				print("[InspectLive] no armed, unzoomed Studio player able to fire: Net path not exercised")
				return
			end
			local id = combatant.Id
			local record = combatant.Record
			local actionSeq = W:GetSequence(id, "Action") -- the player's own client keeps counting: handed back
			local reportsBefore = S.SecurityService:GetViolationCount(player, "Weapon.Inspect")
			local function dispatch(step: number, kind: string)
				Net.Server._Dispatch(player, "RequestWeaponAction", {
					Seq = actionSeq + step,
					WeaponId = weaponId,
					Action = kind,
					ClientTime = now(),
				})
			end
			local ok, problem = pcall(function()
				task.wait(SPACING) -- clear of a real inspect the player may have just started
				local before = now()
				dispatch(1, "BeginInspect")
				local value = record:GetAttribute(ATTR.InspectEndsAt)
				t.expect(type(value)).toBe("number")
				t.expect(value).toBeGreaterThanOrEqual(before + DURATION)
				dispatch(2, "BeginInspect") -- a restart within the spacing: refused and reported
				t.expect(record:GetAttribute(ATTR.InspectEndsAt)).toBe(value)
				t.expect(S.SecurityService:GetViolationCount(player, "Weapon.Inspect")).toBe(reportsBefore + 1)
				dispatch(3, "EndInspect")
				t.expect(record:GetAttribute(ATTR.InspectEndsAt)).toBeNil()
			end)
			W:_SetSequence(id, "Action", actionSeq)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("cleans up", function()
			session.Cleanup()
			t.expect(CS:GetCombatant(shooter.Id)).toBeNil()
		end)
	end)
end
