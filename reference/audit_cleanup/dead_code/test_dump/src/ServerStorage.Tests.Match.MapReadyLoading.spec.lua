--!strict
-- Match/MapReadyLoading — (2026-10-12, live fix: slow devices; reference/live_fix_mapready) Loading ends once its timer
-- ran out AND every human player's client has the round's map (env.MapReady; live: RespawnService:HasClientMap, fed by
-- each client's MapReady), at most MatchConfig.MapReady.MaxWait seconds after Loading began. Bots never wait; players
-- outside the roster (the rotation's lobby, deployed at the Intro) are waited for too; without env.MapReady or with
-- MapReady.Enabled false, Loading ends on its timer alone; a pending end still wins.

local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

local function botsOnly(c: any): boolean
	return c.Kind == "Bot"
end

local function linesWith(h: MatchFakes.Harness, text: string): number
	local count = 0
	for _, line in h.Log do
		if string.find(line, text, 1, true) then
			count += 1
		end
	end
	return count
end

-- A harness whose fake environment answers MapReady from `ready` (CombatantId -> its client has the map); `asked`
-- collects every CombatantId it was asked about.
local function withMaps(
	ready: { [number]: boolean },
	players: { any },
	configure: ((config: any) -> ())?
): (MatchFakes.Harness, { number })
	local h = MatchFakes.harness({ Combatants = players, Configure = configure })
	local asked: { number } = {}
	(h.Fake.Env :: any).MapReady = function(c: any): boolean
		table.insert(asked, c.Id)
		return ready[c.Id] == true
	end
	return h, asked
end

return function(t: TestKit.Context)
	t.it("holds Loading past its timer until every player's client has the map", function()
		local ready = { [1] = true, [2] = false }
		local h = withMaps(ready, { combatant(1), combatant(2), combatant(3, "Bot") })
		h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		t.expect(h:Phase()).toBe("Loading")
		h:Run(h.Config.PhaseDurations.Loading + 1)
		t.expect(h:Phase()).toBe("Loading")
		t.expect(h.Fake:CountCalls("SpawnNow")).toBe(0) -- nobody spawns over an empty sea
		ready[2] = true
		h:Run(0.1)
		t.expect(h:Phase()).toBe("Intro")
		t.expect(linesWith(h, "Loading held")).toBe(1)
	end)

	t.it("ends on its timer when every client has the map, and never asks about bots", function()
		local h, asked = withMaps({ [1] = true }, { combatant(1), combatant(2, "Bot") })
		h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		local started = h.Fake.Time
		t.expect(h:RunUntil(phaseIs(h, "Intro"), 10)).toBe(true)
		t.expect(h.Fake.Time - started).toBeLessThan(h.Config.PhaseDurations.Loading + 0.1)
		t.expect(#asked > 0).toBe(true)
		for _, id in asked do
			t.expect(id).toBe(1)
		end
		t.expect(linesWith(h, "Loading held")).toBe(0)
	end)

	t.it("gives up MapReady.MaxWait seconds after Loading began and names the clients it waited for", function()
		local h = withMaps({}, { combatant(1), combatant(2, "Bot") })
		h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		local started = h.Fake.Time
		t.expect(h:RunUntil(phaseIs(h, "Intro"), 20)).toBe(true)
		local waited = h.Fake.Time - started
		local maxWait = h.Config.MapReady.MaxWait
		t.expect(waited).toBeGreaterThanOrEqual(maxWait - 1e-6)
		t.expect(waited).toBeLessThan(maxWait + 0.1)
		t.expect(linesWith(h, "Loading waited")).toBe(1)
		t.expect(linesWith(h, "(Combatant 1)")).toBe(1)
	end)

	t.it("waits for players in the lobby too (the rotation deploys its SPAWN queue at the Intro)", function()
		local ready = { [1] = false }
		local h = withMaps(ready, { combatant(1), combatant(2, "Bot") })
		h.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
		h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		h:Run(h.Config.PhaseDurations.Loading + 0.5)
		t.expect(h:Phase()).toBe("Loading")
		ready[1] = true
		h:Run(0.1)
		t.expect(h:Phase()).toBe("Intro")
	end)

	t.it("ends on its timer alone without env.MapReady or with MapReady.Enabled false", function()
		local plain = MatchFakes.harness({ Combatants = { combatant(1) } })
		plain.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		plain:Run(plain.Config.PhaseDurations.Loading + 0.1)
		t.expect(plain:Phase()).toBe("Intro")
		local off = withMaps({}, { combatant(1) }, function(config: any)
			config.MapReady.Enabled = false
		end)
		off.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		off:Run(off.Config.PhaseDurations.Loading + 0.1)
		t.expect(off:Phase()).toBe("Intro")
	end)

	t.it("a pending end still ends a held Loading", function()
		local h = withMaps({}, { combatant(1) })
		h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
		h:Run(h.Config.PhaseDurations.Loading + 0.5)
		t.expect(h:Phase()).toBe("Loading")
		t.expect(h.Machine:EndMatch("Test")).toBe(true)
		t.expect(h:RunUntil(phaseIs(h, "Ended"), 1)).toBe(true)
	end)
end
