--!strict
-- Match/RespawnNow — RESPAWN NOW (the splatted screen's button): MatchService's RespawnNowRules decide
-- from server state only (PlayerConfig.Respawn.RespawnNow); the request is a rate-limited, empty
-- client message owned by MatchService whose validator admits only the ClientReady shape.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RespawnNowRules = require(ServerScriptService.Server.Services.MatchService.RespawnNowRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CONFIG: RespawnNowRules.Config = { Enabled = true, MinDelay = 1.5, MinRemaining = 0.3 }

-- Combatant 7, splatted at ServerTime 98 on a 5.5 s timer, asking at 100 during Playing: allowed.
local function facts(): RespawnNowRules.Facts
	return {
		Config = CONFIG,
		Phase = "Playing",
		CombatantId = 7,
		Benched = false,
		Held = false,
		Spawning = false,
		RespawnAt = 103.5,
		Delay = 5.5,
		Now = 100,
	}
end

local function check(f: RespawnNowRules.Facts): (boolean, string?)
	return RespawnNowRules.check(f)
end

return function(t: TestKit.Context)
	t.describe("RespawnNowRules", function()
		t.it("lets a splatted combatant respawn once MinDelay has passed", function()
			local ok, reason = check(facts())
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
		end)

		t.it("refuses before MinDelay and allows from exactly MinDelay", function()
			local f = facts()
			f.Now = 99.4 -- 1.4 s after the splat
			t.expect(select(2, check(f))).toBe("TooEarly")
			f.Now = 99.5
			t.expect((check(f))).toBe(true)
		end)

		t.it("leaves the last MinRemaining seconds to the timer", function()
			local f = facts()
			f.Now = 103.25
			t.expect(select(2, check(f))).toBe("AlmostDue")
			f.Now = 103.2
			t.expect(select(2, check(f))).toBe("AlmostDue") -- exactly MinRemaining left
			f.Now = 103.1
			t.expect((check(f))).toBe(true)
			f.Now = 104 -- overdue: the spawn is about to start anyway
			t.expect(select(2, check(f))).toBe("AlmostDue")
		end)

		t.it("needs a pending timed respawn", function()
			local f = facts()
			f.RespawnAt = nil -- alive, already spawning, or respawns switched off
			t.expect(select(2, check(f))).toBe("NotPending")
			f.RespawnAt = 0 / 0
			t.expect(select(2, check(f))).toBe("NotPending")
		end)

		t.it("refuses while the match phase locks controls", function()
			for _, phase in { "Loading", "Intro", "Ended", "Results", "Resetting" } do
				local f = facts()
				f.Phase = phase
				t.expect(select(2, check(f))).toBe("Locked")
			end
			for _, phase in { "Playing", "FinalPhase", "Lobby", "Waiting" } do
				local f = facts()
				f.Phase = phase
				t.expect((check(f))).toBe(true)
			end
			local f = facts()
			f.Phase = nil
			t.expect((check(f))).toBe(true)
		end)

		t.it("refuses benched, held, spawning and record-less players", function()
			local benched = facts()
			benched.Benched = true
			t.expect(select(2, check(benched))).toBe("Benched")
			local held = facts()
			held.Held = true
			t.expect(select(2, check(held))).toBe("Held")
			local spawning = facts()
			spawning.Spawning = true
			t.expect(select(2, check(spawning))).toBe("Spawning")
			local nobody = facts()
			nobody.CombatantId = nil
			t.expect(select(2, check(nobody))).toBe("NoCombatant")
		end)

		t.it("is switched off by the config before anything else", function()
			local f = facts()
			f.Config = { Enabled = false, MinDelay = 1.5, MinRemaining = 0.3 }
			f.Held = true
			t.expect(select(2, check(f))).toBe("Disabled")
		end)

		t.it("admits only the empty ClientReady payload", function()
			t.expect((RespawnNowRules.validateRequest({}))).toBe(true)
			t.expect((RespawnNowRules.validateRequest({ ClientVersion = "1.0" }))).toBe(true)
			t.expect((RespawnNowRules.validateRequest({ ClientVersion = 5 }))).toBe(false)
			t.expect((RespawnNowRules.validateRequest({ ClientVersion = string.rep("x", 33) }))).toBe(false)
			t.expect((RespawnNowRules.validateRequest({ CombatantId = 3 }))).toBe(false)
		end)
	end)

	t.describe("RESPAWN NOW wiring", function()
		t.it("is a rate-limited client request owned by MatchService", function()
			local definition = Remotes.RequestRespawnNow
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("MatchService")
			t.expect(definition.Payload).toBe("ClientReady")
			local limit = definition.RateLimit :: Remotes.RateLimit
			t.expect(limit.Burst).toBeLessThanOrEqual(5)
			t.expect(limit.PerSecond).toBeLessThanOrEqual(2)
		end)

		t.it("has sane tuning: arms before the timer ends", function()
			local config = PlayerConfig.Respawn.RespawnNow
			t.expect(type(config.Enabled)).toBe("boolean")
			t.expect(config.MinDelay).toBeGreaterThanOrEqual(0)
			t.expect(config.MinRemaining).toBeGreaterThanOrEqual(0)
			t.expect(config.MinDelay + config.MinRemaining).toBeLessThan(PlayerConfig.Respawn.Time)
		end)

		local canReadSource = pcall(function()
			return (ServerScriptService.Server.Services :: any).MatchService.Source
		end)
		if canReadSource then
			t.it("MatchService validates and handles the request (RespawnService keeps no handler)", function()
				local source = (ServerScriptService.Server.Services :: any).MatchService.Source :: string
				t.expect(string.find(source, 'SetValidator("RequestRespawnNow", RespawnNowRules.validateRequest)', 1, true)).never.toBeNil()
				t.expect(string.find(source, 'Net.Server.On("RequestRespawnNow"', 1, true)).never.toBeNil()
				t.expect(string.find(source, "RespawnService:SpawnNow(combatantId)", 1, true)).never.toBeNil()
			end)
		end
	end)
end
