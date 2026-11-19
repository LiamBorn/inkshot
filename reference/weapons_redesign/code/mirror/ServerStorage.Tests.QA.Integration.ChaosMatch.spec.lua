--!strict
--[[
	QA/Integration/ChaosMatch — one Team Deathmatch on the LIVE services with six real bots and the
	seeded chaos monkey hammering every gameplay entry point at ~30 actions per second (shots, bombs,
	specials, super jumps, splats, paint, ink) for 15 s (playtest, Server datamodel, DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Integration/ChaosMatch" })

	Invariants checked twice a second: every bot's replicated record is sane (finite HP / ink in range,
	a valid state, special gauge 0..1) and every living bot's root position is finite. At the end: the
	match produced results and returned to the lobby, nothing raised, and no error or warning was
	logged. The roster is limited to the bots (the Studio player watches).
	Owner: Chat 26 (QA).
]]

local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local Chaos = require(script.Parent.Parent.Support.Chaos)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)
local SECONDS = 15

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("chaos match (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local S = session.Services
	for name, service in QaKit.services({ "BombService", "SpecialService", "SuperJumpService" }) do
		S[name] = service
	end

	t.afterEach(function()
		session:Cleanup()
	end)

	t.it("survives 15 s of chaos in a live match with sane records and a clean log", function()
		t.expect(session:Idle()).toBe(true)
		local capture = QaKit.captureLog()
		local ids = session:AddBots({ "QaChaos1", "QaChaos2", "QaChaos3", "QaChaos4", "QaChaos5", "QaChaos6" })
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = SECONDS, ScoreLimit = 999 })
		t.expect(session:WaitPhase("Playing", 6)).toBe(true)
		local monkey = Chaos.new(S, 2626)
		local violations: { string } = {}
		local nextCheck = os.clock()
		while S.MatchService:GetPhase() == "Playing" or S.MatchService:GetPhase() == "FinalPhase" do
			monkey:Step(ids)
			if os.clock() >= nextCheck then
				nextCheck = os.clock() + 0.5
				for _, id in ids do
					for _, problem in QaKit.recordProblems(id) do
						table.insert(violations, string.format("bot %d: %s", id, problem))
					end
					local position = S.CharacterService:GetPosition(id)
					if position ~= nil and not QaKit.finiteVector(position) then
						table.insert(violations, string.format("bot %d: position %s", id, tostring(position)))
					end
				end
			end
			task.wait(0.03)
			if S.MatchService:IsOvertime() then
				S.MatchService:EndMatch("QA chaos: overtime cut")
			end
		end
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 10)).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 12)).toBe(true)
		capture:Stop()
		local counts = {}
		for action, count in monkey.Counts do
			table.insert(counts, action .. "=" .. count)
		end
		table.sort(counts)
		print("[QA chaos] actions: " .. table.concat(counts, " "))
		t.expect(monkey.Raised).toEqual({})
		t.expect(violations).toEqual({})
		t.expect(capture:Problems(ALLOWED_LOG)).toEqual({})
	end)
end
