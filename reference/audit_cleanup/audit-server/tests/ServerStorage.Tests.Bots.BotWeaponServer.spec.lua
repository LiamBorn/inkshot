--!strict
-- BotWeapon against the REAL server archetype behaviours (WeaponService/Archetypes/*, Chat 12) in
-- Edit mode: Chat 12's FakeServer context plus a pipeline in WeaponService's order (Seq, clock,
-- Validate, state, rate with the behaviour's FireInterval, ink with its InkCost, Resolve; actions ->
-- OnAction; dodges -> OnDodgeRoll; Step every tick). Every request a bot sends must be accepted: the
-- charger's charge clock, the splatling's stream (MaxShots, same Charge), the roller's wind-up and
-- rolling, the dualies' roll (the server's DodgeRoll state), slosher and blaster cadences.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeServer = require(script.Parent.Parent.Weapons.Archetypes.Support.FakeServer)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotWeapon = (require :: any)(Bots:WaitForChild("BotWeapon"))
local WeaponServiceFolder = ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("WeaponService")
local FireValidator = (require :: any)(WeaponServiceFolder:WaitForChild("FireValidator"))

local DT = 1 / 30
local ID = FakeServer.SHOOTER

local function behaviourOf(archetype: string): any
	return (require :: any)(WeaponServiceFolder:WaitForChild("Archetypes"):WaitForChild(archetype))
end

-- A fake server for `weaponId` and a BotWeapon wired to it.
local function rig(weaponId: string): any
	local definition = WeaponData.Require(weaponId)
	local behaviour = behaviourOf(definition.Archetype)
	local fake = FakeServer.new()
	fake.Now = 1000
	local runtime = FakeServer.Runtime(fake, behaviour, weaponId)
	local entry = FireValidator.newEntry()
	local server = { Fake = fake, Runtime = runtime, Behaviour = behaviour, Entry = entry, Accepted = {}, Rejected = {}, Actions = {}, Dodges = {} }
	local context = fake.Context
	local function reject(kind: string, reason: string?): (boolean, string?)
		local key = kind .. ":" .. tostring(reason)
		server.Rejected[key] = (server.Rejected[key] or 0) + 1
		return false, reason
	end
	local ports = {
		GetLoadout = function(_id: number)
			return { WeaponId = weaponId, SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
		end,
		GetMuzzle = function(_id: number, direction: Vector3): Vector3?
			local root = fake.Roots[ID]
			return ShotMath.GetMuzzle(ShotMath.GetChest(ShotMath.GetFeet(root.Position)), direction)
		end,
		SubmitFire = function(_id: number, request: any): (boolean, string?)
			local ok, reason = FireValidator.CheckSequence(entry, "Fire", request.Seq)
			if not ok then
				return reject("Fire", reason)
			end
			if request.WeaponId ~= definition.Id then
				return reject("Fire", "NotEquipped")
			end
			if not FireValidator.CheckClock(request.ClientTime, fake.Now) then
				return reject("Fire", "ClockSkew")
			end
			if behaviour.Validate ~= nil then
				local valid, why = behaviour.Validate(context, runtime, request, fake.Now)
				if valid ~= true then
					return reject("Fire", why)
				end
			end
			if not CharacterState.GetInfo(fake.States[ID]).CanFire then
				return reject("Fire", "CannotFire")
			end
			local interval = if behaviour.FireInterval ~= nil then behaviour.FireInterval(definition, request, runtime) else definition.FireInterval
			if not FireValidator.CheckRate(entry, request.ClientTime, fake.Now, interval) then
				return reject("Fire", "FireRate")
			end
			local cost = if behaviour.InkCost ~= nil then behaviour.InkCost(definition, request, runtime) else definition.InkCost
			if not context.ConsumeInk(ID, cost) then
				return reject("Fire", "NoInk")
			end
			FireValidator.CommitShot(entry, request.ClientTime, fake.Now, interval)
			local resolved = behaviour.Resolve(context, FakeServer.Shot(fake, runtime, request))
			if resolved == nil then
				return reject("Fire", "ResolveFailed")
			end
			table.insert(server.Accepted, request)
			return true, nil
		end,
		SubmitAction = function(_id: number, request: any): (boolean, string?)
			local ok, reason = FireValidator.CheckSequence(entry, "Action", request.Seq)
			if not ok then
				return reject("Action", reason)
			end
			table.insert(server.Actions, request)
			if behaviour.OnAction == nil then
				return true, nil
			end
			local accepted, why = behaviour.OnAction(context, runtime, request)
			if accepted ~= true then
				return reject("Action", why)
			end
			return true, nil
		end,
		SubmitDodgeRoll = function(_id: number, request: any): (boolean, string?)
			local ok, reason = FireValidator.CheckSequence(entry, "Dodge", request.Seq)
			if not ok then
				return reject("Dodge", reason)
			end
			if behaviour.OnDodgeRoll == nil then
				return reject("Dodge", "NotSupported")
			end
			local accepted, why = behaviour.OnDodgeRoll(context, runtime, request)
			if accepted ~= true then
				return reject("Dodge", why)
			end
			table.insert(server.Dodges, request)
			return true, nil
		end,
		GetFireSequence = function(_id: number): number
			return entry.LastSeq.Fire or 0
		end,
		SetAim = function(_id: number, _yaw: number, _pitch: number) end,
		GetInk = function(id: number): number
			return fake.Ink[id] or 0
		end,
	}
	server.Weapon = BotWeapon.new(ID, ports, 17)
	server.Definition = definition
	return server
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
		Feet = Vector3.new(0, 0, 0),
		Grounded = true,
		Dodge = nil,
	}
	local fields: { [string]: any } = overrides or {}
	for key, value in fields do
		base[key] = value
	end
	return base
end

-- Advances the fake server and the bot together (the server Step runs every tick, the ink refills
-- unless `noRefill`); `each(now, output)` may change the command or the world.
local function run(server: any, cmd: any, seconds: number, each: ((serverNow: number, output: any) -> ())?)
	local fake = server.Fake
	local steps = math.floor(seconds / DT + 0.5)
	for _ = 1, steps do
		fake.Now += DT
		if server.Behaviour.Step ~= nil then
			server.Behaviour.Step(fake.Context, server.Runtime, DT)
		end
		fake.Ink[ID] = 100
		local output = BotWeapon.Step(server.Weapon, fake.Now - 900, fake.Now, cmd, CharacterState.GetInfo(fake.States[ID]).CanFire)
		if each ~= nil then
			each(fake.Now, output)
		end
	end
end

local function rejectList(server: any): string
	local keys: { string } = {}
	for key, count in server.Rejected do
		table.insert(keys, key .. "=" .. count)
	end
	table.sort(keys)
	return table.concat(keys, ",")
end

return function(t: TestKit.Context)
	t.it("charger: fight shots at the release charge and paint shots at 70 % pass the server's charge clock", function()
		local server = rig("InkSniper")
		run(server, command({ Hold = true, Fire = true, TargetDistance = 60 }), 4)
		t.expect(rejectList(server)).toBe("")
		t.expect(#server.Accepted >= 3).toBe(true)
		for _, shot in server.Accepted do
			t.expect(shot.Charge >= server.Weapon._chargerRelease - 1e-6).toBe(true)
		end
		t.expect(#server.Fake.Hitscans).toBe(#server.Accepted)
		local painter = rig("InkSniper")
		run(painter, command({ Hold = true, Fire = true, Painting = true }), 4)
		t.expect(rejectList(painter)).toBe("")
		t.expect(#painter.Accepted >= 3).toBe(true)
		for _, shot in painter.Accepted do
			t.expect(math.abs(shot.Charge - 0.7) < 0.08).toBe(true)
		end
	end)

	t.it("splatling: every stream shot passes (same Charge, MaxShots, cadence), streams repeat", function()
		local server = rig("GyreSplatling")
		run(server, command({ Hold = true, Fire = true, TargetDistance = 50 }), 6)
		t.expect(rejectList(server)).toBe("")
		local first = server.Accepted[1]
		t.expect(first).never.toBeNil()
		local maxShots = SplatlingRules.MaxShots(server.Definition, first.Charge)
		local sameCharge = 0
		for _, shot in server.Accepted do
			if shot.Charge == first.Charge and shot.ClientTime <= first.ClientTime + SplatlingRules.StreamWindow(server.Definition, first.Charge) + 1e-6 then
				sameCharge += 1
			end
		end
		t.expect(sameCharge).toBe(maxShots)
		t.expect(#server.Accepted > maxShots).toBe(true) -- a second stream followed
		t.expect(#server.Fake.Spawned).toBe(#server.Accepted)
	end)

	t.it("roller: the flick passes the wind-up check, the held trigger rolls, repressed flicks pass", function()
		local server = rig("SwellRoller")
		local rolled = false
		run(server, command({ Hold = true, Fire = true, Pitch = 0 }), 1.5, function()
			if server.Runtime.ArchetypeState.Rolling then
				rolled = true
			end
		end)
		t.expect(rejectList(server)).toBe("")
		t.expect(#server.Accepted).toBe(1)
		t.expect(server.Accepted[1].Variant).toBe("Flick")
		t.expect(rolled).toBe(true)
		run(server, command({ Hold = true, Fire = true, Painting = true, Repress = true, Pitch = 0.3 }), 3)
		t.expect(rejectList(server)).toBe("")
		t.expect(#server.Accepted >= 4).toBe(true)
		-- Airborne flicks are vertical and pass too.
		local air = rig("SwellRoller")
		air.Fake.States[ID] = CharacterState.Id.KidAir
		run(air, command({ Hold = true, Fire = true, Grounded = false }), 0.6)
		t.expect(rejectList(air)).toBe("")
		t.expect(air.Accepted[1].Variant).toBe("FlickVertical")
	end)

	-- 2026-10-03: no WeaponConfig weapon uses the Dualies archetype: skipped until a dualies weapon exists again.
	t.skip("dualies: shots with the trigger held, a roll the server accepts (DodgeRoll state), no shot inside it", function()
		local server = rig("InkBurstRifle")
		local cmd = command({ Hold = true, Fire = true })
		local rollAt: number? = nil
		run(server, cmd, 0.5)
		cmd.Dodge = Vector3.new(1, 0, 0)
		run(server, cmd, 1.5, function(serverNow: number, output: any)
			if output.Roll ~= nil then
				rollAt = serverNow
				cmd.Dodge = nil
				t.expect(server.Fake.States[ID]).toBe(CharacterState.Id.DodgeRoll)
			end
		end)
		t.expect(rejectList(server)).toBe("")
		t.expect(#server.Dodges).toBe(1)
		t.expect(rollAt).never.toBeNil()
		for _, shot in server.Accepted do
			t.expect(shot.ClientTime <= (rollAt :: number) + 1e-6 or shot.ClientTime >= (rollAt :: number) + 0.3 - 1e-6).toBe(true)
		end
		t.expect(server.Fake.States[ID]).toBe(CharacterState.Id.KidGround) -- the server ended the roll
		t.expect(#server.Accepted > 10).toBe(true)
	end)

	t.it("slosher and blaster cadences pass the server's rate and ink checks", function()
		for _, weaponId in { "TidebucketSlosher", "InkRPG", "InkShotgun", "InkAK" } do
			local server = rig(weaponId)
			run(server, command({ Hold = true, Fire = true, AimPoint = Vector3.new(4, 0, -22) }), 3)
			t.expect(rejectList(server)).toBe("")
			local expected = math.floor(3 / server.Definition.FireInterval)
			t.expect(math.abs(#server.Accepted - expected) <= 1).toBe(true)
		end
	end)

	t.it("burst rifle: bots fire 3-round bursts the server accepts", function()
		local server = rig("InkBurstRifle")
		run(server, command({ Hold = true, Fire = true, AimPoint = Vector3.new(4, 0, -22) }), 3)
		t.expect(rejectList(server)).toBe("")
		local accepted = server.Accepted
		t.expect(#accepted >= 18).toBe(true) -- 3 rounds every 0.44 s
		local inBurst = 0
		for index = 2, #accepted do
			if accepted[index].ClientTime - accepted[index - 1].ClientTime < 0.1 then
				inBurst += 1
			end
		end
		t.expect(inBurst >= math.floor(#accepted * 0.6)).toBe(true) -- two of every three gaps
	end)

	t.it("semi-auto pistol: bots pull the trigger at a human click rate the server accepts", function()
		local server = rig("InkPistol")
		run(server, command({ Hold = true, Fire = true, AimPoint = Vector3.new(4, 0, -22) }), 2)
		t.expect(rejectList(server)).toBe("")
		local accepted = server.Accepted
		t.expect(#accepted >= 8).toBe(true)
		for index = 2, #accepted do
			t.expect(accepted[index].ClientTime - accepted[index - 1].ClientTime >= 0.21 - 1e-6).toBe(true)
		end
	end)
end
