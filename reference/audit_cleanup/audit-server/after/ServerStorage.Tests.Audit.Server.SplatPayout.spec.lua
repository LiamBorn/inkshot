--!strict
--[[
	Audit/Server (2026-11-13) round 4, client_ui_hud#13, in Edit mode on the MatchMachine fakes (Match/Support/
	MatchFakes): SplatPayout, what a splat adds to the match-end payout, sent by MatchMachine to each earner's own
	client right after it counts the splat (CombatantEliminated stays as DamageService builds it):
	  * the killer gets one SplatPayout per splat: KillRewards.forSplat(the head hit, the SERVER's streak after the
	    splat, the mode), a head-hit finish and the Dominating splat included, with KillerStreak; a splat ends the
	    victim's streak; ServerTime is the elimination's own;
	  * FirstSplat is true only on the match's first credited splat (anyone's, a bot's too; a new match starts over);
	  * each assister counted for the splat gets one Assist SplatPayout (KillRewards.forAssist) after the killer's, also
	    when nobody is credited with the splat;
	  * nothing in a round the payout skips (NoRewards, a Custom or Test source), to bots, to a player the grant skips
	    (RewardsWithheld: admin powers this round), or for a splat of someone outside the match;
	  * a failing send is logged and the mode still hears of the splat.
	The fire is the fake environment's FireTo (Fake.Messages): nothing here needs the Remotes entry.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local MODE = "SplatPayoutQuiet" -- no ModeOverrides entry: KillRewards.rates(MODE) are the defaults
local EVENT = "SplatPayout"

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

local function logContains(h: MatchFakes.Harness, fragment: string): boolean
	for _, line in h.Log do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- A live match (Playing) of a mode with no score limit: players 1, 2 and 3, bot 4. `extra`: more start settings
-- (NoRewards, Source); `onKilled`: what the mode's OnPlayerKilled does.
local function liveMatch(extra: { [string]: any }?, onKilled: ((event: any) -> ())?): MatchFakes.Harness
	local quiet = MatchFakes.validMode({
		Id = MODE,
		OnPlayerKilled = function(_ctx: any, event: any)
			if onKilled ~= nil then
				onKilled(event)
			end
		end,
	})
	local h = MatchFakes.harness({
		Combatants = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot") },
		Modes = { quiet },
	})
	local settings: { [string]: any } = { ModeId = MODE, MapId = "TestMap" }
	if extra ~= nil then
		for key, value in extra do
			settings[key] = value
		end
	end
	h.Machine:StartMatch(settings :: any)
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match never reached Playing")
	h.Fake:ClearLogs()
	return h
end

-- One elimination as DamageService announces it. Its ServerTime is a little before the fake clock (env.Now()), so a
-- payload that copies it is told apart from one stamped with the time of sending. Returns that ServerTime.
local function splat(
	h: MatchFakes.Harness,
	victimId: number,
	killerId: number?,
	assists: { number }?,
	headshot: boolean?
): number
	local at = h.Fake.Time - 0.25
	h.Fake.Signals.Eliminated:Fire({
		VictimId = victimId,
		KillerId = killerId,
		AssistIds = assists or {},
		SourceKind = "Weapon",
		Position = Vector3.zero,
		ServerTime = at,
		Headshot = headshot,
	})
	return at
end

-- The SplatPayouts sent since the last ClearLogs, in order: To = the player it went to.
local function payouts(h: MatchFakes.Harness): { { To: any, Payload: any } }
	local list: { { To: any, Payload: any } } = {}
	for _, message in h.Fake.Messages do
		if message.Name == EVENT then
			table.insert(list, { To = message.Player, Payload = message.Payload })
		end
	end
	return list
end

local function playerOf(h: MatchFakes.Harness, id: number): any
	return (h.Fake.Combatants[id] :: any).Player
end

local function kindsOf(lines: { any }): { string }
	local kinds: { string } = {}
	for _, line in lines do
		table.insert(kinds, line.Kind)
	end
	return kinds
end

return function(t: TestKit.Context)
	local rates = KillRewards.rates(MODE)

	t.describe("SplatPayout to the killer (client_ui_hud#13)", function()
		t.it("one per splat: forSplat at the server's streak, a head-hit finish and Dominating included", function()
			local h = liveMatch()
			local matchId = h.Machine:GetMatchId()
			local dominating = ProgressionConfig.KillBonuses.DominatingStreak
			for streak = 1, dominating do
				local victim = if streak % 2 == 1 then 2 else 3
				local at = splat(h, victim, 1, nil, streak == 1) -- the first one is a head-hit finish
				local sent = payouts(h)
				t.expect(#sent).toBe(streak)
				t.expect(sent[streak].To).toBe(playerOf(h, 1))
				local reward = KillRewards.forSplat(streak == 1, streak, MODE)
				t.expect(sent[streak].Payload).toEqual({
					VictimId = victim,
					ServerTime = at,
					Role = "Killer",
					Lines = reward.Lines,
					Total = reward.Total,
					KillerStreak = streak,
					FirstSplat = streak == 1,
					MatchId = matchId,
				})
			end
			local sent = payouts(h)
			if rates.PerHeadshot > 0 then
				t.expect(kindsOf(sent[1].Payload.Lines)).toContain("Headshot")
			end
			if rates.PerDominating > 0 then
				t.expect(kindsOf(sent[dominating].Payload.Lines)).toContain("Dominating")
				if dominating > 1 then
					t.expect(kindsOf(sent[dominating - 1].Payload.Lines)).never.toContain("Dominating")
				end
			end
		end)

		t.it("a splat ends the victim's streak: KillerStreak and the lines follow the server's count", function()
			local h = liveMatch()
			splat(h, 2, 1) -- 1: streak 1
			splat(h, 3, 1) -- 1: streak 2
			splat(h, 1, 2) -- 2 splats 1: 1's streak ends; 2: streak 1
			splat(h, 3, 1) -- 1: streak 1 again
			local sent = payouts(h)
			t.expect(#sent).toBe(4)
			local streaks: { number } = {}
			for _, entry in sent do
				table.insert(streaks, entry.Payload.KillerStreak)
			end
			t.expect(streaks).toEqual({ 1, 2, 1, 1 })
			t.expect(sent[3].To).toBe(playerOf(h, 2))
			t.expect(sent[4].Payload.Lines).toEqual(KillRewards.forSplat(false, 1, MODE).Lines)
		end)

		t.it("FirstSplat: only the match's first credited splat (uncredited splats do not count)", function()
			local h = liveMatch()
			splat(h, 2, nil) -- the environment: nobody credited
			splat(h, 3, 3) -- a self splat: nobody credited
			t.expect(#payouts(h)).toBe(0)
			splat(h, 2, 1)
			splat(h, 3, 2)
			splat(h, 2, 1)
			local firsts: { boolean } = {}
			for _, entry in payouts(h) do
				table.insert(firsts, entry.Payload.FirstSplat)
			end
			t.expect(firsts).toEqual({ true, false, false })
		end)

		t.it("FirstSplat: a bot's credited splat can be the first; a new match starts over", function()
			local h = liveMatch()
			splat(h, 2, 4) -- bot 4 first (no SplatPayout: a bot has no client)
			t.expect(#payouts(h)).toBe(0)
			splat(h, 3, 1)
			local sent = payouts(h)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Payload.FirstSplat).toBe(false)
			t.expect(h.Machine:AbortMatch("Tests")).toBe(true)
			h.Machine:StartMatch({ ModeId = MODE, MapId = "TestMap" } :: any)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Fake:ClearLogs()
			splat(h, 2, 3)
			sent = payouts(h)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].To).toBe(playerOf(h, 3))
			t.expect(sent[1].Payload.FirstSplat).toBe(true)
			t.expect(sent[1].Payload.MatchId).toBe(h.Machine:GetMatchId())
		end)
	end)

	t.describe("SplatPayout to the assisters (client_ui_hud#13)", function()
		t.it("one Assist SplatPayout (KillRewards.forAssist) per assister counted, after the killer's", function()
			local h = liveMatch()
			local matchId = h.Machine:GetMatchId()
			-- 3 helped, bot 4 helped (no client); the killer, the victim and a repeat are not assists
			local at = splat(h, 2, 1, { 3, 4, 1, 2, 3 })
			local sent = payouts(h)
			local assist = KillRewards.forAssist(MODE)
			if assist.Total <= 0 then
				t.expect(#sent).toBe(1) -- PerAssist 0: an assist pays nothing, so nothing is sent for it
				return
			end
			t.expect(#sent).toBe(2)
			t.expect(sent[1].To).toBe(playerOf(h, 1))
			t.expect(sent[1].Payload.Role).toBe("Killer")
			t.expect(sent[2].To).toBe(playerOf(h, 3))
			t.expect(sent[2].Payload).toEqual({
				VictimId = 2,
				ServerTime = at,
				Role = "Assist",
				Lines = assist.Lines,
				Total = assist.Total,
				MatchId = matchId,
			})
		end)

		t.it("an assist pays even when nobody is credited with the splat (the payout counts it too)", function()
			local h = liveMatch()
			splat(h, 2, nil, { 3 }) -- the environment finished 3's work
			local sent = payouts(h)
			if rates.PerAssist <= 0 then
				t.expect(#sent).toBe(0)
				return
			end
			t.expect(#sent).toBe(1)
			t.expect(sent[1].To).toBe(playerOf(h, 3))
			t.expect(sent[1].Payload.Role).toBe("Assist")
			t.expect(sent[1].Payload.KillerStreak).toBeNil()
			t.expect(sent[1].Payload.FirstSplat).toBeNil()
		end)
	end)

	t.describe("no SplatPayout for a splat the payout does not pay (client_ui_hud#13)", function()
		t.it("nothing in a round the payout skips (NoRewards, Custom, Test); the splat still counts", function()
			local skipped: { { [string]: any } } = { { NoRewards = true }, { Source = "Custom" }, { Source = "Test" } }
			for _, extra in skipped do
				local h = liveMatch(extra)
				splat(h, 2, 1, { 3 }, true)
				t.expect(#payouts(h)).toBe(0)
				t.expect(h.Fake.Combatants[1].Record:GetAttribute(Keys.CombatantAttributes.Kills)).toBe(1)
			end
		end)

		t.it("nothing to a player the grant skips (RewardsWithheld); a failing check withholds nothing", function()
			local h = liveMatch()
			local env: any = h.Fake.Env
			env.RewardsWithheld = function(id: number): boolean
				return id == 1
			end
			splat(h, 2, 1, { 3 })
			local sent = payouts(h)
			if rates.PerAssist > 0 then
				t.expect(#sent).toBe(1)
				t.expect(sent[1].To).toBe(playerOf(h, 3))
			else
				t.expect(#sent).toBe(0)
			end
			-- RewardPolicy.isAdminRound: an error is no admin round (rewarded as usual)
			env.RewardsWithheld = function(_id: number): boolean
				error("powers exploded")
			end
			h.Fake:ClearLogs()
			splat(h, 3, 1)
			t.expect(#payouts(h)).toBe(1)
		end)

		t.it("nothing to bots, and nothing for a splat of someone outside the match", function()
			local h = liveMatch()
			splat(h, 2, 4) -- bot 4 splats 2
			t.expect(#payouts(h)).toBe(0)
			splat(h, 99, 1, { 3 }) -- 99 is not in the match: the splat counts for nobody
			t.expect(#payouts(h)).toBe(0)
		end)

		t.it("a failing send is logged and the mode still hears of the splat", function()
			local heard: { number } = {}
			local h = liveMatch(nil, function(event: any)
				table.insert(heard, event.VictimId)
			end)
			local env: any = h.Fake.Env
			env.FireTo = function(_player: any, _message: string, _payload: any)
				error("fire exploded")
			end
			splat(h, 2, 1)
			t.expect(heard).toEqual({ 2 })
			t.expect(logContains(h, "SplatPayout failed")).toBe(true)
			t.expect(logContains(h, "fire exploded")).toBe(true)
		end)
	end)
end
