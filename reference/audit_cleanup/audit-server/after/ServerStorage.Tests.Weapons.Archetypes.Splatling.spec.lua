--!strict
-- Gyre Splatling (Chat 12): spin-up and burst rules (INKWAVE shot counts), the client spin-up /
-- stream / cooldown / bloom reset / ink, and the server spin-up clock and stream bounds, with exact
-- spread parity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Splatling = require(ReplicatedStorage.Shared.Weapons.Archetypes.Splatling)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)

local DEF = WeaponData.Require("GyreSplatling")

local FRAME = FakeClient.FRAME

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Splatling"))
end

-- Holds for `hold` seconds, releases and runs until the stream is over; returns the stream's shots.
local function burst(h: any, hold: number): { any }
	h.Weapon:BeginPrimary()
	FakeClient.Run(h, hold)
	h.Weapon:EndPrimary()
	return FakeClient.Run(h, 2.0)
end

return function(t: TestKit.Context)
	t.it("spins up linearly and streams INKWAVE's shot counts", function()
		t.expect(SplatlingRules.ChargeAt(DEF, 0.425)).toBeCloseTo(0.5, 1e-9)
		t.expect(SplatlingRules.BurstDuration(DEF, 0)).toBeCloseTo(0.3, 1e-9)
		t.expect(SplatlingRules.BurstDuration(DEF, 1)).toBeCloseTo(1.7, 1e-9)
		t.expect(SplatlingRules.MaxShots(DEF, 0)).toBe(5)
		t.expect(SplatlingRules.MaxShots(DEF, 0.25)).toBe(10)
		t.expect(SplatlingRules.MaxShots(DEF, 0.5)).toBe(15)
		t.expect(SplatlingRules.MaxShots(DEF, 0.75)).toBe(21)
		t.expect(SplatlingRules.MaxShots(DEF, 1)).toBe(26)
		t.expect(SplatlingRules.MoveSpeed(DEF, 0)).toBe(18)
		t.expect(SplatlingRules.MoveSpeed(DEF, 0.4)).toBeCloseTo(9.6, 1e-9)
	end)

	t.it("streams 26 shots after a full spin-up, 5 after a tap, then cools down 0.22 s", function()
		local h = FakeClient.new(Splatling, "GyreSplatling")
		local full = burst(h, 1.0)
		t.expect(#full).toBe(26)
		for index = 2, #full do
			t.expect(full[index].ClientTime - full[index - 1].ClientTime).toBeCloseTo(DEF.FireInterval, 1e-6)
			t.expect(full[index].Charge).toBe(1)
		end
		t.expect(h.Ink).toBeCloseTo(100 - 26 * DEF.InkCost, 1e-6)
		local tap = FakeClient.new(Splatling, "GyreSplatling")
		t.expect(#burst(tap, FRAME)).toBe(5)
		-- cooldown: a press right after the stream spins up only after 0.22 s
		local again = FakeClient.new(Splatling, "GyreSplatling")
		again.Weapon:BeginPrimary()
		FakeClient.Run(again, 0.3)
		again.Weapon:EndPrimary()
		FakeClient.Run(again, SplatlingRules.BurstDuration(DEF, SplatlingRules.ChargeAt(DEF, 0.3)) + FRAME)
		again.Weapon:BeginPrimary()
		FakeClient.Run(again, 0.1)
		t.expect(Splatling.Inspect(again.Weapon).Charging).toBe(false)
		FakeClient.Run(again, 0.15)
		t.expect(Splatling.Inspect(again.Weapon).Charging).toBe(true)
	end)

	t.it("reports spin-up, the draining stream meter, speeds, zoom and busy", function()
		local h = FakeClient.new(Splatling, "GyreSplatling")
		h.Weapon:BeginPrimary()
		FakeClient.Run(h, 0.425)
		t.expect(h.Weapon:GetReticleState().Charge).toBeCloseTo(0.5, 0.03)
		t.expect(h.Weapon:GetMoveSpeed()).toBeCloseTo(9.6, 1e-6)
		t.expect(h.Weapon:IsBusy()).toBe(true)
		local fov = h.Weapon:GetCameraEffects()
		t.expect(fov).toBeCloseTo(-3, 0.2)
		t.expect(h.Ink).toBe(100)
		h.Weapon:EndPrimary()
		FakeClient.Run(h, 0.3)
		t.expect(h.Weapon:GetMoveSpeed()).toBe(DEF.MoveSpeedFiring)
		t.expect(h.Weapon:GetReticleState().Charge).toBeLessThan(1)
		t.expect(h.Weapon:GetReticleState().Charge).toBeGreaterThan(0)
		t.expect(h.Weapon:IsBusy()).toBe(true)
		t.expect((h.Weapon:GetCameraEffects())).toBeNil()
	end)

	t.it("needs 3 ink to spin up and ends the stream when the tank runs dry", function()
		local dry = FakeClient.new(Splatling, "GyreSplatling")
		dry.Ink = 2
		dry.Weapon:BeginPrimary()
		FakeClient.Run(dry, 0.3)
		t.expect(Splatling.Inspect(dry.Weapon).Charging).toBe(false)
		t.expect(dry.EmptyClicks).toBeGreaterThanOrEqual(1)
		local low = FakeClient.new(Splatling, "GyreSplatling")
		low.Ink = 3.1
		t.expect(#burst(low, 1.0)).toBe(5) -- 3.1 ink = 5 shots of 0.6
		t.expect(Splatling.Inspect(low.Weapon).Streaming).toBe(false)
	end)

	t.it("server: bounds streams by the spin-up it saw and matches the predicted spread", function()
		local behaviour = serverBehaviour()
		local fake = FakeServer.new()
		local runtime = FakeServer.Runtime(fake, behaviour, "GyreSplatling")
		local h = FakeClient.new(Splatling, "GyreSplatling")
		behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = h.Now })
		local shots = burst(h, 1.0)
		for index, shot in shots do
			local request = FakeServer.FromShotSpec(fake, runtime, shot).Request
			fake.Now = shot.ClientTime
			local ok, reason = behaviour.Validate(fake.Context, runtime, request, fake.Now)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
			t.expect(resolved.Direction).toBeCloseTo(h.Weapon:GetFinalDirection(shot), 1e-5)
			t.expect(resolved.Charge).toBe(1)
			if index == 1 then
				behaviour.OnAction(fake.Context, runtime, { Action = "EndPrimary", ClientTime = shot.ClientTime })
			end
		end
		t.expect(#fake.Spawned).toBe(26)
		t.expect(fake.Spawned[1].Damage).toBe(28)
		-- a 27th shot inside the window is refused; a new stream needs a new spin-up
		local extra = { ClientTime = shots[26].ClientTime + 0.01, Charge = 1 }
		t.expect((select(2, behaviour.Validate(fake.Context, runtime, extra, extra.ClientTime)))).toBe("BurstShots") -- (audit 2026-11-12, D2) arrives at its ClientTime
		local late = { ClientTime = shots[26].ClientTime + 1, Charge = 0 }
		t.expect((select(2, behaviour.Validate(fake.Context, runtime, late, late.ClientTime)))).toBe("NotCharging")
		-- a charge longer than the server's spin-up clock is refused
		local press = shots[26].ClientTime + 2
		fake.Now = press -- the server clamps a press to its own clock
		behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = press })
		t.expect((select(2, behaviour.Validate(fake.Context, runtime, { ClientTime = press + 0.2, Charge = 1 }, press + 0.2)))).toBe("ChargeTime")
		t.expect((behaviour.Validate(fake.Context, runtime, { ClientTime = press + 0.43, Charge = 0.5 }, press + 0.43))).toBe(true)
		-- a stream shot must repeat its stream's charge
		behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, { Seq = 99, WeaponId = DEF.Id, Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), ClientTime = press + 0.43, Charge = 0.5 }))
		t.expect((select(2, behaviour.Validate(fake.Context, runtime, { ClientTime = press + 0.5, Charge = 0.9 }, press + 0.5)))).toBe("Charge")
		t.expect(behaviour.IsBusy(runtime)).toBe(false) -- Step not run yet in this fake
	end)
end
