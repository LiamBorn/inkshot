--!strict
-- Match/RespawnNow — RESPAWN NOW (the splatted screen's button): MatchService's RespawnNowRules decide
-- from server state only (PlayerConfig.Respawn.RespawnNow); the request is a rate-limited, empty
-- client message owned by MatchService whose validator admits only the ClientReady shape. (Chat 40) The
-- wave H rotation modes respawn after 5 s and the button turns green 2.5 s after the splat: a forged
-- earlier request is refused.
-- (2026-10-11, user request: auto respawn 5 s after the death screen's countdown reached 0 unless Respawn was
-- pressed) RESPAWN NOW is allowed from the READY time (RespawnService:GetReadyTime: the countdown's 0) until just
-- before the automatic respawn PlayerConfig.Respawn.RespawnNow.AutoGrace s later; the 2.5 s early window is gone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RespawnNowRules = require(ServerScriptService.Server.Services.MatchService.RespawnNowRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CONFIG: RespawnNowRules.Config = { Enabled = true, MinRemaining = 0.3, AutoGrace = 5 }
local ROTATION_MODES = { "TeamDeathmatchMode", "CaptureTheFlagMode" }

-- (2026-10-11) Combatant 7, splatted at ServerTime 98 on a 5 s timer: ready at 103 (the countdown's 0), the
-- automatic respawn 5 s later at 108; asking at 104 during Playing: allowed.
local function facts(): RespawnNowRules.Facts
	return {
		Config = CONFIG,
		Phase = "Playing",
		CombatantId = 7,
		Benched = false,
		Held = false,
		Spawning = false,
		RespawnAt = 108,
		ReadyAt = 103,
		Now = 104,
	}
end

local function check(f: RespawnNowRules.Facts): (boolean, string?)
	return RespawnNowRules.check(f)
end

return function(t: TestKit.Context)
	t.describe("RespawnNowRules", function()
		t.it("(2026-10-11) lets a splatted combatant respawn once the countdown has ended (the ready time)", function()
			local ok, reason = check(facts())
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
		end)

		t.it("(2026-10-11) refuses before the ready time and allows from exactly then (the countdown's 0)", function()
			local f = facts()
			f.Now = 102.9 -- 0.1 s left on the countdown
			t.expect(select(2, check(f))).toBe("TooEarly")
			f.Now = 103 -- 0: the button has just turned green
			t.expect((check(f))).toBe(true)
		end)

		t.it("(2026-10-11) refuses a forged request sent while the countdown runs (Chat 40's 2.5 s window is gone)", function()
			for _, after in { 0, 0.1, 1, 2.5, 3, 4, 4.99 } do
				local f = facts()
				f.Now = 98 + after
				local ok, reason = check(f)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("TooEarly")
			end
		end)

		t.it("(2026-10-11) allows the whole grace until the automatic respawn's last MinRemaining seconds", function()
			local f = facts()
			for _, now in { 103, 104, 105.5, 107, 107.6 } do
				f.Now = now
				t.expect((check(f))).toBe(true)
			end
			f.Now = 107.75
			t.expect(select(2, check(f))).toBe("AlmostDue")
			f.Now = 107.7
			t.expect(select(2, check(f))).toBe("AlmostDue") -- exactly MinRemaining left
			f.Now = 109 -- overdue: the spawn is about to start anyway
			t.expect(select(2, check(f))).toBe("AlmostDue")
		end)

		t.it("(2026-10-11) without a ready time (no grace: a bot, or RESPAWN NOW off) only the timer respawns it", function()
			local f = facts()
			f.ReadyAt = nil
			f.RespawnAt = 103
			f.Now = 101
			t.expect(select(2, check(f))).toBe("TooEarly")
			f.Now = 102.8
			t.expect(select(2, check(f))).toBe("AlmostDue")
			f.ReadyAt = 0 / 0
			f.Now = 101
			t.expect(select(2, check(f))).toBe("TooEarly")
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
			f.Config = { Enabled = false, MinRemaining = 0.3, AutoGrace = 5 }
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

		t.it("(2026-10-11) has sane tuning: a grace long enough to press the button in", function()
			local config = PlayerConfig.Respawn.RespawnNow :: any
			t.expect(type(config.Enabled)).toBe("boolean")
			t.expect(config.MinDelay).toBeNil() -- the early window is gone
			t.expect(config.MinRemaining).toBeGreaterThanOrEqual(0)
			t.expect(config.AutoGrace).toBeGreaterThan(config.MinRemaining + 1)
		end)

		t.it("(2026-10-11, user request) the rotation modes count 5 s down, then auto respawn 5 s later", function()
			local config = PlayerConfig.Respawn.RespawnNow
			t.expect(config.Enabled).toBe(true)
			t.expect(config.AutoGrace).toBe(5)
			for _, name in ROTATION_MODES do
				local mode = require((ServerScriptService.Server.Modes :: any)[name]) :: any
				local delay = mode.RespawnRules.Delay :: number
				t.expect(delay).toBe(5)
				-- splatted at 0: ready at the delay, refused before it, allowed until the automatic respawn
				local f = facts()
				f.ReadyAt = delay
				f.RespawnAt = delay + config.AutoGrace
				f.Config = config
				f.Now = delay - 0.01
				t.expect(select(2, check(f))).toBe("TooEarly")
				f.Now = delay
				t.expect((check(f))).toBe(true)
				f.Now = delay + config.AutoGrace - config.MinRemaining - 0.01
				t.expect((check(f))).toBe(true)
			end
		end)

		local canReadSource = pcall(function()
			return (ServerScriptService.Server.Services :: any).MatchService.Source
		end)
		if canReadSource then
			t.it("MatchService validates and handles the request (RespawnService keeps no handler)", function()
				local source = (ServerScriptService.Server.Services :: any).MatchService.Source :: string
				t.expect((string.find(source, 'SetValidator("RequestRespawnNow", RespawnNowRules.validateRequest)', 1, true))).never.toBeNil()
				t.expect((string.find(source, 'Net.Server.On("RequestRespawnNow"', 1, true))).never.toBeNil()
				t.expect((string.find(source, "RespawnService:SpawnNow(combatantId)", 1, true))).never.toBeNil()
				-- (2026-10-11) the rules read the ready time
				t.expect((string.find(source, "ReadyAt = RespawnService:GetReadyTime(combatantId)", 1, true))).never.toBeNil()
			end)
		end
	end)
end
