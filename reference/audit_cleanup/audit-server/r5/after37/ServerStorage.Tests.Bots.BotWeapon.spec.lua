--!strict
-- BotWeapon: the request streams a bot sends for every archetype through Chat 12's BotUse (fake
-- WeaponService ports record them): shooter cadence, dualies Begin/End + dodge rolls (the accepted
-- roll handed to the driver, then planted), charger press -> charge on the server's clock -> shot at
-- the release charge -> release (paint: 70 % then a pause), splatling spin -> first stream shot ->
-- release -> stream of MaxShots, roller press -> flick after the wind-up -> roll (repress for another
-- flick), slosher lobs (SlosherAim charge); rejections reset the trigger.
-- The live acceptance of the same streams is covered by Integration/BotWeapons.spec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Common = ReplicatedStorage.Shared.Weapons.Archetypes.Common
local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(Common.ChargerRules)
local DualiesRules = require(Common.DualiesRules)
local RollerRules = require(Common.RollerRules)
local SplatlingRules = require(Common.SplatlingRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotWeapon = (require :: any)(Bots:WaitForChild("BotWeapon"))

local DT = 1 / 30
local SERVER_OFFSET = 1000
local WEAPONS = BotConfig.Weapons

type Entry = { Kind: string, Request: any, At: number }

-- Fake WeaponService: records every request; `reject(kind, request)` may refuse one.
local function fake(weaponId: string, reject: ((kind: string, request: any) -> string?)?)
	local world = { Log = {} :: { Entry }, Ink = 100, LastSeq = 0, Now = 0 }
	local function record(kind: string, request: any): (boolean, string?)
		table.insert(world.Log, { Kind = kind, Request = request, At = world.Now })
		local reason = if reject ~= nil then reject(kind, request) else nil
		if reason ~= nil then
			return false, reason
		end
		return true, nil
	end
	local ports = {
		GetLoadout = function(_id: number)
			return { WeaponId = weaponId, SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
		end,
		GetMuzzle = function(_id: number, direction: Vector3): Vector3?
			return Vector3.new(0, 5, 0) + direction.Unit * 1.5
		end,
		SubmitFire = function(_id: number, request: any): (boolean, string?)
			world.LastSeq = math.max(world.LastSeq, request.Seq)
			return record("Fire", request)
		end,
		SubmitAction = function(_id: number, request: any): (boolean, string?)
			return record(request.Action, request)
		end,
		SubmitDodgeRoll = function(_id: number, request: any): (boolean, string?)
			return record("Dodge", request)
		end,
		GetFireSequence = function(_id: number): number
			return world.LastSeq
		end,
		SetAim = function(_id: number, _yaw: number, _pitch: number) end,
		GetInk = function(_id: number): number
			return world.Ink
		end,
	}
	return world, ports
end

local function command(overrides: { [string]: any }?): any
	local base: { [string]: any } = {
		Fire = false,
		Hold = false,
		Painting = false,
		Repress = false,
		Yaw = 0,
		Pitch = -0.1,
		AimPoint = Vector3.new(0, 4, -30),
		TargetDistance = 30,
		Feet = Vector3.zero,
		Grounded = true,
		Dodge = nil,
	}
	local fields: { [string]: any } = overrides or {}
	for key, value in fields do
		base[key] = value
	end
	return base
end

-- Steps the trigger for `seconds` (bot clock `from`); `each(step, now)` may change the command.
local function run(weapon: any, world: any, cmd: any, from: number, seconds: number, each: ((now: number, output: any) -> ())?)
	local steps = math.floor(seconds / DT + 0.5)
	for step = 1, steps do
		local now = from + step * DT
		world.Now = SERVER_OFFSET + now
		local output = BotWeapon.Step(weapon, now, SERVER_OFFSET + now, cmd, true)
		if each ~= nil then
			each(now, output)
		end
	end
end

local function kinds(log: { Entry }): { string }
	local list: { string } = {}
	for _, entry in log do
		table.insert(list, entry.Kind)
	end
	return list
end

local function ofKind(log: { Entry }, kind: string): { Entry }
	local list: { Entry } = {}
	for _, entry in log do
		if entry.Kind == kind then
			table.insert(list, entry)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.it("shooters fire at the cadence: ClientTime steps of FireInterval, contiguous Seq, no actions", function()
		local world, ports = fake("InkAK")
		local weapon = BotWeapon.new(1, ports, 1)
		run(weapon, world, command({ Fire = true, Hold = true }), 0, 1.05)
		local shots = ofKind(world.Log, "Fire")
		local interval = WeaponData.Require("InkAK").FireInterval
		t.expect(#shots >= 9 and #shots <= 11).toBe(true)
		for index = 2, #shots do
			t.expect(shots[index].Request.Seq).toBe(shots[index - 1].Request.Seq + 1)
			t.expect(math.abs(shots[index].Request.ClientTime - shots[index - 1].Request.ClientTime - interval) < 1e-6).toBe(true)
			t.expect(shots[index].Request.ClientTime <= shots[index].At + 1e-9).toBe(true) -- never in the future
		end
		t.expect(#ofKind(world.Log, "BeginPrimary")).toBe(0)
		-- Stops with the brain; out of ink stops without a request.
		local count = #world.Log
		run(weapon, world, command(), 1.05, 0.5)
		t.expect(#world.Log).toBe(count)
		world.Ink = 0.1
		run(weapon, world, command({ Fire = true }), 1.55, 0.5)
		t.expect(#world.Log).toBe(count)
	end)

	-- 2026-10-03: no WeaponConfig weapon uses the Dualies archetype (the Twinfin Dualies became the Ink Burst
	-- Rifle), and bots equip by weapon id: skipped until a dualies weapon exists again.
	t.skip("dualies press before firing, roll when asked (the driver gets the roll), then stay planted", function()
		local world, ports = fake("InkBurstRifle")
		local weapon = BotWeapon.new(2, ports, 2)
		local definition = WeaponData.Require("InkBurstRifle")
		local params = DualiesRules.Params(definition)
		local cmd = command({ Fire = true, Hold = true })
		run(weapon, world, cmd, 0, 0.3)
		t.expect(kinds(world.Log)[1]).toBe("BeginPrimary")
		t.expect(#ofKind(world.Log, "Fire") > 0).toBe(true)
		-- A roll to the right.
		cmd.Dodge = Vector3.new(1, 0, 0)
		local rolls, lockedTicks, shotsInRoll = 0, 0, 0
		local rollAt = 0
		run(weapon, world, cmd, 0.3, 1.0, function(now: number, output: any)
			if output.Roll ~= nil then
				rolls += 1
				rollAt = SERVER_OFFSET + now
				t.expect(output.Roll).toEqual(Vector3.new(1, 0, 0))
				t.expect(output.RollDistance).toBe(params.RollDistance)
				t.expect(output.RollDuration).toBe(params.RollDuration)
				cmd.Dodge = nil
			end
			if output.MoveLocked then
				lockedTicks += 1
			end
		end)
		for _, shot in ofKind(world.Log, "Fire") do
			if shot.Request.ClientTime > rollAt and shot.Request.ClientTime < rollAt + params.RollDuration - 1e-6 then
				shotsInRoll += 1
			end
		end
		t.expect(rolls).toBe(1)
		t.expect(#ofKind(world.Log, "Dodge")).toBe(1)
		local dodge = ofKind(world.Log, "Dodge")[1].Request
		t.expect(dodge.Seq).toBe(1)
		t.expect(dodge.Direction).toEqual(Vector3.new(1, 0, 0))
		t.expect(shotsInRoll).toBe(0) -- the server rejects shots inside a roll
		local lockTicks = (params.RollDuration + params.LockTime) / DT
		t.expect(math.abs(lockedTicks - lockTicks) <= 2).toBe(true)
		-- At most MaxRolls per held trigger.
		for k = 1, 4 do
			cmd.Dodge = Vector3.new(-1, 0, 0)
			run(weapon, world, cmd, 0.3 + k, 1.0)
		end
		t.expect(#ofKind(world.Log, "Dodge")).toBe(params.MaxRolls)
		-- Letting go: EndPrimary after the grace.
		run(weapon, world, command(), 5.3, WEAPONS.ReleaseGrace + 0.1)
		t.expect(kinds(world.Log)[#world.Log]).toBe("EndPrimary")
	end)

	t.it("chargers charge on the server's clock and release at the release charge, then let go", function()
		local world, ports = fake("InkSniper")
		local weapon = BotWeapon.new(3, ports, 3)
		local definition = WeaponData.Require("InkSniper")
		local params = ChargerRules.Params(definition)
		-- Holding without an aim: charging, no shot.
		run(weapon, world, command({ Hold = true }), 0, 2)
		t.expect(kinds(world.Log)).toEqual({ "BeginPrimary" })
		local press = world.Log[1].Request.ClientTime
		-- The aim arrives: the shot leaves at once with the full hold's charge (>= the release).
		run(weapon, world, command({ Hold = true, Fire = true }), 2, DT)
		t.expect(kinds(world.Log)).toEqual({ "BeginPrimary", "Fire", "EndPrimary" })
		local shot = world.Log[2].Request
		t.expect(shot.Charge >= weapon._chargerRelease - 1e-6).toBe(true)
		t.expect(shot.Charge <= ChargerRules.ChargeAt(definition, shot.ClientTime - press + params.ChargeTolerance) + 1e-6).toBe(true)
		-- The next charge runs from max(press, last shot + FireInterval) (the server's clock) and the
		-- shot waits for the release charge, never claiming more than that clock allows.
		table.clear(world.Log)
		run(weapon, world, command({ Hold = true, Fire = true }), 2 + DT, 2)
		local shots = ofKind(world.Log, "Fire")
		t.expect(#shots >= 1).toBe(true)
		local begin = ofKind(world.Log, "BeginPrimary")[1].Request.ClientTime
		local chargeFrom = math.max(begin, shot.ClientTime + definition.FireInterval)
		local next = shots[1].Request
		t.expect(next.Charge >= weapon._chargerRelease - 1e-6).toBe(true)
		t.expect(next.Charge <= ChargerRules.ChargeAt(definition, next.ClientTime - chargeFrom + params.ChargeTolerance) + 1e-6).toBe(true)
		t.expect(ChargerRules.ChargeAt(definition, next.ClientTime - chargeFrom - DT) < weapon._chargerRelease).toBe(true) -- not later than needed
	end)

	t.it("chargers paint at 70 % and pause 0.3-0.65 s between shots", function()
		local world, ports = fake("InkSniper")
		local weapon = BotWeapon.new(4, ports, 4)
		run(weapon, world, command({ Hold = true, Fire = true, Painting = true }), 0, 4)
		local shots = ofKind(world.Log, "Fire")
		local presses = ofKind(world.Log, "BeginPrimary")
		t.expect(#shots >= 3).toBe(true)
		for index, entry in shots do
			t.expect(math.abs(entry.Request.Charge - WEAPONS.ChargerPaintCharge) < 0.08).toBe(true)
			local nextPress = presses[index + 1]
			if nextPress ~= nil then
				local gap = nextPress.Request.ClientTime - entry.Request.ClientTime
				t.expect(gap >= WEAPONS.ChargerPaintPause[1] - 1e-6).toBe(true)
				t.expect(gap <= WEAPONS.ChargerPaintPause[2] + 2 * DT).toBe(true)
			end
		end
	end)

	t.it("splatlings spin up, open the stream while held, release, and stream MaxShots at the cadence", function()
		local world, ports = fake("GyreSplatling")
		local weapon = BotWeapon.new(5, ports, 5)
		local definition = WeaponData.Require("GyreSplatling")
		local cmd = command({ Hold = true, Fire = true, TargetDistance = 50 }) -- far: the full release
		run(weapon, world, cmd, 0, 3)
		local sequence = kinds(world.Log)
		t.expect(sequence[1]).toBe("BeginPrimary")
		t.expect(sequence[2]).toBe("Fire")
		t.expect(sequence[3]).toBe("EndPrimary")
		local shots = ofKind(world.Log, "Fire")
		local first = shots[1].Request
		t.expect(first.Charge >= weapon._splatlingRelease - 1e-6).toBe(true)
		local maxShots = SplatlingRules.MaxShots(definition, first.Charge)
		local window = SplatlingRules.StreamWindow(definition, first.Charge)
		local streamShots = 0
		for _, entry in shots do
			if entry.Request.ClientTime <= first.ClientTime + window + 1e-6 then
				streamShots += 1
				t.expect(entry.Request.Charge).toBe(first.Charge)
			end
		end
		t.expect(streamShots).toBe(maxShots)
		for index = 2, maxShots do
			local gap = shots[index].Request.ClientTime - shots[index - 1].Request.ClientTime
			t.expect(math.abs(gap - definition.FireInterval) < 1e-6).toBe(true)
		end
		-- Close targets release earlier (0.55 + 0.25 x release).
		local near, nearPorts = fake("GyreSplatling")
		local closeWeapon = BotWeapon.new(6, nearPorts, 6)
		run(closeWeapon, near, command({ Hold = true, Fire = true, TargetDistance = 10 }), 0, 1.2)
		local nearShot = ofKind(near.Log, "Fire")[1].Request
		local wanted = WEAPONS.SplatlingNearBase + WEAPONS.SplatlingNearScale * closeWeapon._splatlingRelease
		t.expect(nearShot.Charge >= wanted - 1e-6 and nearShot.Charge < wanted + 0.06).toBe(true)
	end)

	t.it("rollers press, flick after the wind-up from the launch point, roll while held, repress to flick again", function()
		local world, ports = fake("SwellRoller")
		local weapon = BotWeapon.new(7, ports, 7)
		local definition = WeaponData.Require("SwellRoller")
		local params = RollerRules.Params(definition)
		local cmd = command({ Hold = true, Fire = true, Pitch = 0 })
		local rolling = 0
		run(weapon, world, cmd, 0, 1.5, function(_now: number, output: any)
			if output.Rolling then
				rolling += 1
				t.expect(output.MoveSpeed).toBe(params.MoveSpeedRolling)
			end
		end)
		t.expect(kinds(world.Log)).toEqual({ "BeginPrimary", "Fire" }) -- one flick per press, then it rolls
		local pressAt = world.Log[1].Request.ClientTime
		local flick = world.Log[2].Request
		t.expect(flick.ClientTime - pressAt >= params.FlickWindup - 1e-6).toBe(true)
		t.expect(flick.Variant).toBe("Flick")
		t.expect(flick.Origin).toEqual(BotUse.FlickOrigin("SwellRoller", Vector3.zero, flick.Direction))
		t.expect(rolling > 20).toBe(true)
		-- Airborne flicks are vertical.
		local airWorld, airPorts = fake("SwellRoller")
		local air = BotWeapon.new(8, airPorts, 8)
		run(air, airWorld, command({ Hold = true, Fire = true, Grounded = false }), 0, 0.5)
		t.expect(ofKind(airWorld.Log, "Fire")[1].Request.Variant).toBe("FlickVertical")
		-- Repress (wall inking): flicks spaced by FireInterval.
		table.clear(world.Log)
		cmd.Repress = true
		run(weapon, world, cmd, 1.5, 2)
		local flicks = ofKind(world.Log, "Fire")
		t.expect(#flicks >= 2).toBe(true)
		t.expect(flicks[1].Request.ClientTime - flick.ClientTime >= definition.FireInterval - 1e-6).toBe(true)
		for index = 2, #flicks do
			t.expect(flicks[index].Request.ClientTime - flicks[index - 1].Request.ClientTime >= definition.FireInterval - 1e-6).toBe(true)
		end
	end)

	t.it("sloshers lob with SlosherAim's direction and charge", function()
		local world, ports = fake("TidebucketSlosher")
		local weapon = BotWeapon.new(9, ports, 9)
		local target = Vector3.new(5, 0, -25)
		run(weapon, world, command({ Fire = true, Hold = true, AimPoint = target }), 0, 1.3)
		local shots = ofKind(world.Log, "Fire")
		t.expect(#shots).toBe(3) -- 0.62 s apart
		local direction, charge = BotUse.SlosherAim("TidebucketSlosher", shots[1].Request.Origin, target)
		t.expect((shots[1].Request.Direction - direction.Unit).Magnitude < 1e-5).toBe(true)
		t.expect(math.abs(shots[1].Request.Charge - charge) < 1e-6).toBe(true)
	end)

	t.it("a rejected charged shot drops the trigger: the next tick presses again", function()
		local refused = false
		local world, ports = fake("InkSniper", function(kind: string, _request: any): string?
			if kind == "Fire" and not refused then
				refused = true
				return "NotCharging"
			end
			return nil
		end)
		local weapon = BotWeapon.new(10, ports, 10)
		run(weapon, world, command({ Hold = true, Fire = true }), 0, 3)
		local sequence = kinds(world.Log)
		t.expect(sequence[1]).toBe("BeginPrimary")
		t.expect(sequence[2]).toBe("Fire") -- refused
		t.expect(sequence[3]).toBe("EndPrimary")
		t.expect(sequence[4]).toBe("BeginPrimary")
		t.expect(weapon.Stats.Reasons["Fire:NotCharging"]).toBe(1)
		t.expect(#ofKind(world.Log, "Fire") >= 2).toBe(true)
	end)

	t.it("forgets the trigger on Reset (death, specials) and on a new weapon", function()
		local world, ports = fake("InkSniper")
		local weapon = BotWeapon.new(11, ports, 11)
		run(weapon, world, command({ Hold = true }), 0, 0.5)
		t.expect(BotWeapon.IsHeld(weapon)).toBe(true)
		BotWeapon.Reset(weapon)
		t.expect(BotWeapon.IsHeld(weapon)).toBe(false)
		run(weapon, world, command({ Hold = true }), 0.5, DT)
		t.expect(#ofKind(world.Log, "BeginPrimary")).toBe(2)
		t.expect(#ofKind(world.Log, "EndPrimary")).toBe(0) -- nothing sent for a server-side reset
	end)
end
