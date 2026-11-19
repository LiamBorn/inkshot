--!strict
--[[
	SecurityService (Chat 24) unit specs: reporting, counts, escalation signals and telemetry, the
	Studio-safe kick, throttle / ignore admission and resets. Fake players (plain tables) and a fake
	clock; the kick effect is always a spy.
	(2026-10-12, live fix: lag never freezes or kicks) lag-type reports alone never throttle, ignore or kick
	on a live server, and an ignored player's movement / aim messages still reach their handlers.

	Edit mode only (TestRunner through FreshRequire gives a fresh copy of the service). In a playtest,
	require returns the LIVE service, which these specs must not reconfigure: they skip there (the
	live behaviour is covered by Security/Integration).
]]

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Event = { Name: string, Data: any }

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		t.skip("SecurityService unit specs (Edit mode only; the live service is covered by Integration)", function() end)
		return
	end

	local SecurityService = require(ServerScriptService.Server.Services.SecurityService) :: any

	local clock = 1000
	local nextUserId = -1000
	local kicks: { { Player: any, Message: string } } = {}
	local telemetry: { Event } = {}
	local levels: { { Level: string, Previous: string } } = {}
	local connections: { any } = {}

	local function fakePlayer(): Player
		nextUserId -= 1
		return ({ Name = "Fake" .. -nextUserId, UserId = nextUserId } :: any) :: Player
	end

	local function kickSpy(player: Player, message: string)
		table.insert(kicks, { Player = player, Message = message })
	end

	t.beforeEach(function()
		clock = 1000
		table.clear(kicks)
		table.clear(telemetry)
		table.clear(levels)
		SecurityService:SetPolicyOverrides(nil)
		SecurityService:SetEffects({
			Now = function(): number
				return clock
			end,
			GetPingMs = function(): number?
				return 40
			end,
			Kick = kickSpy,
		})
		table.insert(connections, SecurityService.Telemetry:Connect(function(name: string, data: any)
			table.insert(telemetry, { Name = name, Data = data })
		end))
		table.insert(connections, SecurityService.LevelChanged:Connect(function(_player: Player, level: string, previous: string)
			table.insert(levels, { Level = level, Previous = previous })
		end))
	end)

	t.afterEach(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		SecurityService:SetPolicyOverrides(nil)
		SecurityService:SetEffects(nil)
	end)

	local function eventsNamed(name: string): { Event }
		local list = {}
		for _, event in telemetry do
			if event.Name == name then
				table.insert(list, event)
			end
		end
		return list
	end

	-- Three Net.Direction reports (Integrity High: 25 each, three per incident window).
	local function direction(player: Player, count: number)
		for _ = 1, count do
			SecurityService:ReportViolation(player, "Net.Direction", "High", "spec")
		end
	end

	t.describe("reporting", function()
		t.it("counts reports per player and category; server-side reports touch no player", function()
			local player, other = fakePlayer(), fakePlayer()
			SecurityService:ReportViolation(player, "Weapon.FireRate", "Medium", "spec")
			SecurityService:ReportViolation(player, "Weapon.FireRate", "Medium", "spec")
			SecurityService:ReportViolation(player, "Net.Schema", "Medium")
			SecurityService:ReportViolation(nil, "Movement.Teleport", "High", "bot")
			t.expect(SecurityService:GetViolationCount(player, "Weapon.FireRate")).toBe(2)
			t.expect(SecurityService:GetViolationCount(player, "Net.Schema")).toBe(1)
			t.expect(SecurityService:GetViolationCount(player)).toBe(3)
			t.expect(SecurityService:GetViolationCount(other)).toBe(0)
			local score, level = SecurityService:GetSuspicion(player)
			t.expect(score).toBeCloseTo(8, 1e-6) -- 2 x 2 (Noise) + 4 (Plausibility)
			t.expect(level).toBe("Clean")
		end)

		t.it("never raises on malformed reports", function()
			local player = fakePlayer()
			SecurityService:ReportViolation(player, nil, "Nope", 42)
			SecurityService:ReportViolation(player, string.rep("x", 500), "High", string.rep("y", 5000))
			SecurityService:ReportViolation(player, "", "Low")
			t.expect(SecurityService:GetViolationCount(player, "Unknown")).toBe(2)
			t.expect(SecurityService:GetViolationCount(player, string.rep("x", 64))).toBe(1)
			t.expect(SecurityService:GetViolationCount(player)).toBe(3)
		end)

		t.it("decays the score with the service clock", function()
			local player = fakePlayer()
			SecurityService:ReportViolation(player, "Movement.Teleport", "High", "spec") -- 10
			clock += 60
			local score = SecurityService:GetSuspicion(player)
			t.expect(score).toBeCloseTo(5, 1e-6)
		end)
	end)

	t.describe("escalation", function()
		t.it("fires LevelChanged and telemetry on every level change", function()
			local player = fakePlayer()
			direction(player, 1) -- 25 -> Watch
			direction(player, 1) -- 50 -> Throttle
			t.expect(#levels).toBe(2)
			t.expect(levels[1].Level).toBe("Watch")
			t.expect(levels[1].Previous).toBe("Clean")
			t.expect(levels[2].Level).toBe("Throttle")
			local changes = eventsNamed("Security.LevelChanged")
			t.expect(#changes).toBe(2)
			t.expect(changes[2].Data.UserId).toBe((player :: any).UserId)
			t.expect(changes[2].Data.Level).toBe("Throttle")
			t.expect(changes[2].Data.Score).toBe(50)
			t.expect(changes[2].Data.Top).toContain("Net.Direction")
			t.expect(changes[2].Data.Enforced).toBe(false) -- Studio: not enforced by default
			local snapshot = SecurityService:GetSnapshot(player)
			t.expect(snapshot.LevelName).toBe("Throttle")
			t.expect(snapshot.PingMs).toBe(40)
		end)

		t.it("never kicks in Studio: the kick is simulated and reported to telemetry", function()
			local player = fakePlayer()
			direction(player, 3) -- 75
			clock += 2
			direction(player, 3) -- ~148 with evidence -> Kick
			local _, level = SecurityService:GetSuspicion(player)
			t.expect(level).toBe("Kick")
			t.expect(#kicks).toBe(0)
			local kickEvents = eventsNamed("Security.Kick")
			t.expect(#kickEvents).toBe(1)
			t.expect(kickEvents[1].Data.Simulated).toBe(true)
		end)

		t.it("kicks once on a live server with the friendly message, and not when kicks are disabled", function()
			SecurityService:SetEffects({
				Now = function(): number
					return clock
				end,
				IsStudio = function(): boolean
					return false
				end,
				Kick = kickSpy,
			})
			local player = fakePlayer()
			direction(player, 3)
			clock += 2
			direction(player, 3)
			clock += 2
			direction(player, 3) -- still Kick: no second kick
			t.expect(#kicks).toBe(1)
			t.expect(kicks[1].Player).toBe(player)
			t.expect(kicks[1].Message).toContain("rejoin")
			t.expect(eventsNamed("Security.Kick")[1].Data.Simulated).toBe(false)

			SecurityService:SetPolicyOverrides({ Actions = { Kick = { Enabled = false } } })
			local second = fakePlayer()
			direction(second, 3)
			clock += 2
			direction(second, 3)
			t.expect(#kicks).toBe(1)
			t.expect(eventsNamed("Security.Kick")[2].Data.Simulated).toBe(true)
		end)

		t.it("does not score at all when the policy is disabled", function()
			SecurityService:SetPolicyOverrides({ Enabled = false })
			local player = fakePlayer()
			direction(player, 3)
			local score, level = SecurityService:GetSuspicion(player)
			t.expect(score).toBe(0)
			t.expect(level).toBe("Clean")
			t.expect(SecurityService:GetViolationCount(player, "Net.Direction")).toBe(3)
		end)
	end)

	t.describe("admission", function()
		t.it("admits everything from clean players, and does not enforce in Studio by default", function()
			local clean, flagged = fakePlayer(), fakePlayer()
			t.expect(SecurityService:Admit(clean, "RequestWeaponFire")).toBe(true)
			direction(flagged, 3)
			clock += 2
			direction(flagged, 1) -- ~98: Ignore
			t.expect((select(2, SecurityService:GetSuspicion(flagged)))).toBe("Ignore")
			t.expect(SecurityService:IsEnforcing()).toBe(false)
			for _ = 1, 50 do
				t.expect(SecurityService:Admit(flagged, "RequestWeaponFire")).toBe(true)
			end
		end)

		t.it("throttles to a fraction of the rate limit, then ignores all but the allowed messages", function()
			SecurityService:SetPolicyOverrides({ Actions = { EnforceInStudio = true } })
			t.expect(SecurityService:IsEnforcing()).toBe(true)
			local player = fakePlayer()
			direction(player, 2) -- 50: Throttle
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Throttle")
			local admitted = 0
			for _ = 1, 40 do
				if SecurityService:Admit(player, "RequestWeaponFire") then
					admitted += 1
				end
			end
			t.expect(admitted).toBe(15) -- burst 30 x 0.5, frozen clock
			t.expect(SecurityService:Admit(player, "ClientReady")).toBe(true) -- exempt
			clock += 1
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(true) -- refilled at 20/s

			direction(player, 1) -- 75
			clock += 2
			direction(player, 1) -- ~98: Ignore
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Ignore")
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(false)
			t.expect(SecurityService:Admit(player, "RequestDeploy")).toBe(false)
			-- (2026-10-12, live fix) movement and aim keep flowing while ignored (validated by their handlers):
			-- a dropped state request left the server's state behind the client's, which reported new
			-- Movement.Speed / Movement.Flight violations every 0.5 s
			for _ = 1, 50 do
				t.expect(SecurityService:Admit(player, "RequestCharacterState")).toBe(true)
				t.expect(SecurityService:Admit(player, "AimUpdate")).toBe(true)
			end
			t.expect(SecurityService:Admit(player, "RequestPaintSnapshot")).toBe(true)
			t.expect(SecurityService:Admit(player, "ClientReady")).toBe(true)

			SecurityService:ResetPlayer(player)
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(true)
			local score, level = SecurityService:GetSuspicion(player)
			t.expect(score).toBe(0)
			t.expect(level).toBe("Clean")
			t.expect(SecurityService:GetViolationCount(player, "Net.Direction")).toBe(4) -- lifetime counts stay
		end)
	end)

	-- (2026-10-12, live fix: lag never freezes or kicks)
	t.describe("lag on a live server", function()
		t.it("lag-type reports alone never throttle, ignore or kick, however long they last", function()
			SecurityService:SetEffects({
				Now = function(): number
					return clock
				end,
				IsStudio = function(): boolean
					return false
				end,
				GetPingMs = function(): number?
					return 40 -- no ping discount
				end,
				Kick = kickSpy,
			})
			t.expect(SecurityService:IsEnforcing()).toBe(true)
			local player = fakePlayer()
			-- the live kick spiral: speed every 0.5 s (a server state behind the client's), muzzle and fire-rate
			-- refusals, bunched shots and clock skew, for ten minutes
			for _ = 1, 1200 do
				SecurityService:ReportViolation(player, "Movement.Speed", "Medium", "spec")
				SecurityService:ReportViolation(player, "Weapon.Muzzle", "Medium", "spec")
				SecurityService:ReportViolation(player, "Weapon.FireRate", "Medium", "spec")
				SecurityService:ReportViolation(player, "Weapon.FireBurst", "Low", "spec")
				SecurityService:ReportViolation(player, "Character.ClockSkew", "Low", "spec")
				clock += 0.5
			end
			for _, change in levels do
				t.expect(change.Level == "Clean" or change.Level == "Watch").toBe(true)
			end
			t.expect(#kicks).toBe(0)
			t.expect(#eventsNamed("Security.Kick")).toBe(0)
			local snapshot = SecurityService:GetSnapshot(player)
			t.expect(snapshot.Hard).toBe(0)
			t.expect(snapshot.Score).toBeLessThanOrEqual((SecurityService:GetPolicy().NonEvidenceCap :: number) + 1e-6)
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(true)
			t.expect(SecurityService:Admit(player, "RequestDeploy")).toBe(true)
		end)

		t.it("evidence still escalates to a real kick on a live server", function()
			SecurityService:SetEffects({
				Now = function(): number
					return clock
				end,
				IsStudio = function(): boolean
					return false
				end,
				GetPingMs = function(): number?
					return 40
				end,
				Kick = kickSpy,
			})
			local player = fakePlayer()
			-- maxed-out lag noise first, then a client firing server->client remotes
			for _ = 1, 60 do
				SecurityService:ReportViolation(player, "Movement.Speed", "Medium", "spec")
				SecurityService:ReportViolation(player, "Weapon.Muzzle", "Medium", "spec")
				clock += 0.5
			end
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Watch") -- ~45: lag alone stops here
			direction(player, 1) -- +25 evidence: ~70, Throttle
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Throttle")
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(true) -- throttled, not dropped
			direction(player, 1) -- ~95: Ignore
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Ignore")
			t.expect(SecurityService:Admit(player, "RequestWeaponFire")).toBe(false)
			t.expect(SecurityService:Admit(player, "RequestCharacterState")).toBe(true)
			clock += 2
			direction(player, 2) -- evidence ~125 (>= MinHard 60), score ~167: Kick
			t.expect((select(2, SecurityService:GetSuspicion(player)))).toBe("Kick")
			t.expect(#kicks).toBe(1)
			t.expect(kicks[1].Player).toBe(player)
		end)
	end)

	t.describe("configuration hooks", function()
		t.it("rejects unknown effects and invalid policy overrides", function()
			t.expect(function()
				SecurityService:SetEffects({ Explode = function() end })
			end).toThrow("unknown effect")
			t.expect(function()
				SecurityService:SetPolicyOverrides({ HalfLife = -1 })
			end).toThrow("HalfLife")
			-- a failed override leaves the previous policy in place
			t.expect(SecurityService:GetPolicy().HalfLife).toBe(60)
		end)
	end)
end
