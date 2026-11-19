--!strict
-- MatchEnd/MatchEndShowcase (match end build, helper A, 2026-10-09; reference/match_end/CONTRACT.md §2): the real
-- MatchMachine on the Match specs' fake environment (MatchFakes) builds MatchResults.Showcase from the finished rows:
-- every row still in the round ranked by the match score (bots too, leavers never), the MVP (none when nobody scored)
-- with the "MVP" medal moved to it, the top 5 with best streak / main weapon / skin / titles, team totals (Capture the
-- Flag captures included), arrays only, the same table the clients get. Also: the Results durations equal
-- MatchEndConfig.Timeline's parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local PHASES: { [string]: number } = { Loading = 0.5, Intro = 0.5, Ended = 0.5, Results = 2, Resetting = 0.5 }

type ModeOptions = {
	FreeForAll: boolean?,
	Medals: { [number]: { string } }?, -- the medals the mode gives (as Shared/Modes/Awards would)
	Flags: { [number]: { number } }?, -- Capture the Flag: CombatantId -> { Captures, Returns }
}

-- A mode whose results are every roster member's stats (like the launch modes build them), with the medals and the
-- Capture the Flag flags a test gives it.
local function showMode(options: ModeOptions): any
	local medals = options.Medals or {}
	local flags = options.Flags
	return MatchFakes.validMode({
		Id = "ShowMode",
		TeamType = if options.FreeForAll then "FreeForAll" else "Teams",
		TeamCount = if options.FreeForAll then 0 else 2,
		MaxPlayers = 8,
		BuildResults = function(ctx: any, winner: any): any
			local combatants, players = {}, {}
			for _, member in ctx:GetCombatants() do
				local id = member.Id
				table.insert(combatants, {
					CombatantId = id,
					TeamId = member.TeamId,
					Score = 0,
					Kills = ctx:GetStat(id, "Kills"),
					Deaths = ctx:GetStat(id, "Deaths"),
					Assists = ctx:GetStat(id, "Assists"),
					TurfPoints = 0,
					Medals = table.clone(medals[id] or {}),
				})
				if flags ~= nil then
					local flag = flags[id]
					table.insert(players, {
						CombatantId = id,
						Captures = if flag then flag[1] else 0,
						Returns = if flag then flag[2] else 0,
						Pickups = 0,
					})
				end
			end
			return {
				MatchId = ctx.MatchId,
				ModeId = ctx.ModeId,
				MapId = ctx.MapId,
				DurationPlayed = ctx:GetElapsed(),
				Winner = winner,
				Teams = {},
				Combatants = combatants,
				ModeData = if flags ~= nil then { Players = players } else nil,
			}
		end,
	})
end

type Round = {
	H: MatchFakes.Harness,
	TeamOf: { [number]: number },
	Kills: { [number]: number },
	Deaths: { [number]: number },
	Assists: { [number]: number },
}

-- A started round of `mode` with `members`, run to Playing; TeamOf holds every member's team.
local function startRound(mode: any, members: { any }, loadouts: { [number]: string }?): Round
	local h = MatchFakes.harness({ Modes = { mode }, Combatants = members })
	for id, weaponId in loadouts or {} do
		h.Fake.Loadouts[id] = { WeaponId = weaponId, SubWeaponId = "InkGrenade", SpecialId = "" }
	end
	h.Machine:SetPhaseDurations(PHASES)
	h.Machine:StartMatch({ ModeId = "ShowMode", MapId = "TestMap" })
	local teamOf: { [number]: number } = {}
	for _, member in members do
		teamOf[member.Id] = member.TeamId
	end
	assert(h:RunUntil(function(): boolean
		return h:Phase() == "Playing"
	end, 10), "the round never reached Playing")
	return { H = h, TeamOf = teamOf, Kills = {}, Deaths = {}, Assists = {} }
end

-- A splat as DamageService reports it: `weapon` is a weapon id (SourceKind Weapon) or the grenade (Bomb); no killer =
-- the environment.
local function splat(round: Round, killer: number?, victim: number, weapon: string?, headshot: boolean?, assists: { number }?)
	local bomb = weapon == "InkGrenade"
	round.H.Fake.Signals.Eliminated:Fire({
		VictimId = victim,
		KillerId = killer,
		AssistIds = assists or {},
		SourceKind = if killer == nil then "Environment" elseif bomb then "Bomb" else "Weapon",
		WeaponId = if bomb then nil else weapon,
		SubWeaponId = if bomb then weapon else nil,
		Headshot = headshot == true,
		Position = Vector3.zero,
		ServerTime = round.H.Fake.Time,
	})
	round.Deaths[victim] = (round.Deaths[victim] or 0) + 1
	if killer ~= nil then
		round.Kills[killer] = (round.Kills[killer] or 0) + 1
	end
	for _, id in assists or {} do
		round.Assists[id] = (round.Assists[id] or 0) + 1
	end
end

-- Ends the round and returns its results.
local function finish(round: Round): any
	local h = round.H
	assert(h.Machine:EndMatch("Test"), "EndMatch refused")
	assert(h:RunUntil(function(): boolean
		return h:Phase() == "Results"
	end, 10), "the round never reached Results")
	return h.Ended[1]
end

local function rowsById(results: any): { [number]: any }
	local rows: { [number]: any } = {}
	for _, row in results.Combatants do
		rows[row.CombatantId] = row
	end
	return rows
end

local function topIds(showcase: any): { number }
	local ids: { number } = {}
	for _, entry in showcase.Top do
		table.insert(ids, entry.CombatantId)
	end
	return ids
end

local function mvpHolders(results: any): { number }
	local holders: { number } = {}
	for _, row in results.Combatants do
		if table.find(row.Medals, "MVP") ~= nil then
			table.insert(holders, row.CombatantId)
		end
	end
	return holders
end

local function errorLines(h: MatchFakes.Harness): { string }
	local lines: { string } = {}
	for _, line in h.Log do
		if string.sub(line, 1, 5) == "ERROR" then
			table.insert(lines, line)
		end
	end
	return lines
end

-- Every table inside `value` is either a proper array (keys 1..n) or has string keys only: no id-keyed maps.
local function mapProblems(value: any, path: string, out: { string })
	if type(value) ~= "table" then
		if type(value) == "function" or typeof(value) == "Instance" then
			table.insert(out, path .. " is a " .. typeof(value))
		end
		return
	end
	local length = #value
	local numbers, strings = 0, 0
	for key, child in value do
		if type(key) == "number" then
			numbers += 1
			if key % 1 ~= 0 or key < 1 or key > length then
				table.insert(out, path .. "[" .. tostring(key) .. "]")
			end
		elseif type(key) == "string" then
			strings += 1
		else
			table.insert(out, path .. " has a " .. typeof(key) .. " key")
		end
		mapProblems(child, path .. "." .. tostring(key), out)
	end
	if numbers > 0 and strings > 0 then
		table.insert(out, path .. " mixes number and string keys")
	end
end

return function(t: TestKit.Context)
	t.describe("a team round", function()
		t.it("ranks every row still in the round (bots too, never a leaver) and builds the top 5", function()
			local members: { any } = {
				combatant(1),
				combatant(2),
				combatant(3, "Bot"),
				combatant(4, "Bot"),
				combatant(5), -- leaves the server mid-round with the most splats
				combatant(6, "Bot"), -- swapped out by the rotation mid-round: no row
				combatant(7, "Bot"),
			}
			-- the slots WeaponService writes on the records: 1 wears a skin on its sniper, 3 the default AK skin
			local record1: any, record3: any = members[1].Record, members[3].Record
			record1:SetAttribute(WeaponSlots.WeaponAttribute("Primary"), "InkSniper")
			record1:SetAttribute(WeaponSlots.SkinAttribute("Primary"), "InkSniper_Test")
			record3:SetAttribute(WeaponSlots.WeaponAttribute("Primary"), "InkAK")
			record3:SetAttribute(WeaponSlots.SkinAttribute("Primary"), WeaponSlots.DefaultSkin)
			local mode = showMode({ Medals = { [1] = { "TurfKing" }, [3] = { "MVP", "TopSplatter" } } })
			local round = startRound(mode, members, { [2] = "InkBurstRifle", [7] = "InkShotgun" })
			-- 1: three sniper head shots and two grenades in a row (a 5 streak), splatted, one more grenade
			splat(round, 1, 3, "InkSniper", true)
			splat(round, 1, 4, "InkSniper", true)
			splat(round, 1, 7, "InkSniper", true)
			splat(round, 1, 3, "InkGrenade")
			splat(round, 1, 4, "InkGrenade")
			splat(round, 4, 1, "InkAK", false, { 2 })
			splat(round, 1, 7, "InkGrenade")
			-- 5 splats eight times, then leaves the server
			for _, victim in { 3, 4, 7, 3, 4, 7, 3, 4 } do
				splat(round, 5, victim, "InkAK")
			end
			splat(round, 6, 2, "InkShotgun")
			splat(round, 3, 2, "InkAK")
			splat(round, 3, 2, "InkPistol")
			round.H.Fake:RemoveCombatant(5)
			round.H.Fake:RemoveCombatant(6)
			local results = finish(round)
			local showcase = results.Showcase
			t.expect(errorLines(round.H)).toEqual({})
			t.expect(showcase).never.toBeNil()
			t.expect(showcase.Version).toBe(1)

			-- 1: 575; 3: 75; then 0 each: 4 (a splat), 2 (3 deaths), 7 (4 deaths). 5 left: never ranked
			t.expect(topIds(showcase)).toEqual({ 1, 3, 4, 2, 7 })
			t.expect(showcase.Mvp).toBe(1)
			local rows = rowsById(results)
			t.expect(rows[5].Left).toBe(true)
			t.expect(rows[6]).toBeNil()
			for rank, entry in showcase.Top do
				t.expect(entry.Rank).toBe(rank)
				local row = rows[entry.CombatantId]
				t.expect(entry.TeamId).toBe(row.TeamId)
				t.expect(entry.Kills).toBe(row.Kills)
				t.expect(entry.Deaths).toBe(row.Deaths)
				t.expect(entry.Assists).toBe(row.Assists)
				t.expect(entry.Score).toBe(MatchScore.score(row))
				t.expect(entry.DisplayName).toBe(row.DisplayName)
				t.expect(entry.AvatarUserId).toBe(row.AvatarUserId)
				t.expect(#entry.Awards >= 1 and #entry.Awards <= MatchEndConfig.Awards.MaxPerPlayer).toBe(true)
				t.expect(#entry.AwardValues).toBe(#entry.Awards)
			end

			local first = showcase.Top[1]
			t.expect(first.Score).toBe(575)
			t.expect(first.Kills).toBe(6)
			t.expect(first.Deaths).toBe(1)
			t.expect(first.Headshots).toBe(3)
			t.expect(first.BestStreak).toBe(5) -- kept after the splat ended the streak
			t.expect(first.Captures).toBe(0)
			t.expect(first.Returns).toBe(0)
			t.expect(first.WeaponId).toBe("InkSniper") -- 3 sniper splats beat 3 grenade splats: guns first
			t.expect(first.Skin).toBe("InkSniper_Test")
			t.expect(first.DisplayName).toBe("Combatant 1")
			t.expect(first.AvatarUserId).toBe(1001)
			-- MVP, then Survivor (1 death: 3/2), Mercenary (6/5); Headhunter / Unstoppable / Sharpshooter (1.0) fall off
			t.expect(first.Awards).toEqual({ "Mvp", "Survivor", "Mercenary" })
			t.expect(first.AwardValues).toEqual({ 575, 1, 6 })

			local bot = showcase.Top[2]
			t.expect(bot.CombatantId).toBe(3)
			t.expect(bot.Score).toBe(75)
			t.expect(bot.WeaponId).toBe("InkAK") -- 1 AK and 1 pistol splat: the primary slot first
			t.expect(bot.Skin).toBeNil() -- the default skin
			t.expect(bot.AvatarUserId).toBeNil()
			t.expect(bot.Awards).toEqual({ "Top5" })
			t.expect(bot.AwardValues).toEqual({ 0 })
			t.expect(showcase.Top[3].WeaponId).toBe("InkAK")
			t.expect(showcase.Top[4].WeaponId).toBe("InkBurstRifle") -- no splats: the loadout's primary
			t.expect(showcase.Top[5].WeaponId).toBe("InkShotgun")

			-- one MVP everywhere: the mode's MVP medal moved to the show's MVP, first
			t.expect(mvpHolders(results)).toEqual({ 1 })
			t.expect(rows[1].Medals).toEqual({ "MVP", "TurfKing" })
			t.expect(rows[3].Medals).toEqual({ "TopSplatter" })

			-- team totals: everyone who played for the team, the leaver and the swapped-out bot too
			t.expect(#showcase.Teams).toBe(2)
			for index, team in showcase.Teams do
				t.expect(team.TeamId).toBe(index)
				local kills, deaths, assists = 0, 0, 0
				for id, teamId in round.TeamOf do
					if teamId == team.TeamId then
						kills += round.Kills[id] or 0
						deaths += round.Deaths[id] or 0
						assists += round.Assists[id] or 0
					end
				end
				t.expect(team.Kills).toBe(kills)
				t.expect(team.Deaths).toBe(deaths)
				t.expect(team.Assists).toBe(assists)
				t.expect(team.Captures).toBe(0)
			end
			t.expect(showcase.Teams[1].Kills + showcase.Teams[2].Kills).toBe(18)

			-- arrays only, and the clients get the same table
			local problems: { string } = {}
			mapProblems(showcase, "Showcase", problems)
			t.expect(problems).toEqual({})
			t.expect(round.H.Fake:MessagesNamed("MatchResults")[1].Showcase).toBe(showcase)
		end)

		t.it("counts Capture the Flag's flags: 300 a capture, Captures / Returns on the entries and the teams", function()
			local members = { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") }
			local mode = showMode({ Flags = { [1] = { 0, 1 }, [2] = { 2, 3 } } })
			local round = startRound(mode, members)
			for _, victim in { 3, 4, 3, 4, 3 } do
				splat(round, 1, victim, "InkAK")
			end
			local results = finish(round)
			local showcase = results.Showcase
			t.expect(errorLines(round.H)).toEqual({})
			-- 2: two flags (600) beat 1's five splats (500)
			t.expect(topIds(showcase)).toEqual({ 2, 1, 4, 3 })
			t.expect(showcase.Mvp).toBe(2)
			local runner = showcase.Top[1]
			t.expect(runner.Score).toBe(600)
			t.expect(runner.Captures).toBe(2)
			t.expect(runner.Returns).toBe(3)
			t.expect(runner.Awards).toEqual({ "Mvp", "FlagRunner", "FlagGuardian" })
			t.expect(runner.AwardValues).toEqual({ 600, 2, 3 })
			local fragger = showcase.Top[2]
			t.expect(fragger.Score).toBe(500)
			t.expect(fragger.Returns).toBe(1)
			t.expect(fragger.BestStreak).toBe(5)
			-- Survivor (no deaths: 3), then Mercenary and Unstoppable (both 5/5: list order)
			t.expect(fragger.Awards).toEqual({ "Survivor", "Mercenary", "Unstoppable" })
			t.expect(fragger.AwardValues).toEqual({ 0, 5, 5 })
			t.expect(mvpHolders(results)).toEqual({ 2 })
			for _, team in showcase.Teams do
				local captures = 0
				for id, teamId in round.TeamOf do
					if teamId == team.TeamId and id == 2 then
						captures += 2
					end
				end
				t.expect(team.Captures).toBe(captures)
			end
		end)

		t.it("has no MVP when nobody scored: no MVP medal anywhere, everyone ranked with the Top5 title", function()
			local members = { combatant(1), combatant(2), combatant(3, "Bot") }
			local mode = showMode({ Medals = { [2] = { "MVP", "Survivor" } } })
			local round = startRound(mode, members)
			splat(round, nil, 1) -- the environment
			local results = finish(round)
			local showcase = results.Showcase
			t.expect(showcase.Mvp).toBeNil()
			t.expect(mvpHolders(results)).toEqual({})
			t.expect(rowsById(results)[2].Medals).toEqual({ "Survivor" })
			t.expect(topIds(showcase)).toEqual({ 2, 3, 1 }) -- all 0: fewer deaths, then the lower id
			for _, entry in showcase.Top do
				t.expect(entry.Score).toBe(0)
				t.expect(entry.Awards).toEqual({ "Top5" })
				t.expect(entry.AwardValues).toEqual({ 0 })
			end
			t.expect(#showcase.Teams).toBe(2)
		end)
	end)

	t.describe("a free-for-all round", function()
		t.it("ranks fewer than 5 players and has no team totals", function()
			local members = { combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }
			local round = startRound(showMode({ FreeForAll = true }), members)
			for _ = 1, 3 do
				splat(round, 2, 3, "InkRPG")
			end
			local results = finish(round)
			local showcase = results.Showcase
			t.expect(errorLines(round.H)).toEqual({})
			t.expect(#showcase.Top).toBe(3)
			t.expect(topIds(showcase)).toEqual({ 2, 1, 3 })
			t.expect(showcase.Mvp).toBe(2)
			t.expect(showcase.Teams).toEqual({})
			local winner = showcase.Top[1]
			t.expect(winner.TeamId).toBe(0)
			t.expect(winner.WeaponId).toBe("InkRPG")
			t.expect(winner.Awards).toEqual({ "Mvp", "Survivor", "Demolisher" })
			t.expect(winner.AwardValues).toEqual({ 300, 0, 3 })
		end)
	end)

	t.describe("durations", function()
		t.it("gives the Results phase the show's length: MatchEndConfig.Timeline's parts (20.35 s with the splat wipe)", function()
			local timeline = MatchEndConfig.Timeline
			local show = timeline.MvpLength + timeline.JudgeLength + timeline.LineupLength
			t.expect(show).toBeCloseTo(20.35, 1e-9)
			t.expect(RotationConfig.ResultsDuration).toBeCloseTo(show, 1e-9)
			t.expect(MatchConfig.PhaseDurations.Results).toBeCloseTo(show, 1e-9)
			-- the old round end (MatchEndConfig.Enabled = false) still fits: judge, then the results board
			t.expect(MatchConfig.JudgeDuration + MatchConfig.ResultsScreenDuration <= MatchConfig.PhaseDurations.Results).toBe(true)
		end)
	end)
end
