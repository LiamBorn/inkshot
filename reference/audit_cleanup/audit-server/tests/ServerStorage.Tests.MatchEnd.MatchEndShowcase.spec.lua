--!strict
-- MatchEnd/MatchEndShowcase (match end build, helper A, 2026-10-09; reference/match_end/CONTRACT.md §2): the real
-- MatchMachine on the Match specs' fake environment (MatchFakes) builds MatchResults.Showcase from the finished rows:
-- every row still in the round ranked by the match score (bots too, leavers never), the MVP (none when nobody scored)
-- with the "MVP" medal moved to it, the top 5 with best streak / main weapon / skin / titles, team totals (Capture the
-- Flag captures included), arrays only, the same table the clients get. Also: the Results durations equal
-- MatchEndConfig.Timeline's parts.
-- (top 3 show, t3-server, 2026-10-21; reference/top3_show/build/CONTRACT.md "Data") The Top 3 extras: each ranked
-- player's Lifetime / LifetimeAdd (the environment's GetLifetimeSplats + the splats the reward grant adds right after,
-- checked against ProgressionService's Rewards / RewardPolicy: the per-match cap, nothing for NoRewards / Custom /
-- Test matches or a withheld player, none for bots) and Showcase.Spot (GetTop3Spots: a weighted pick seeded per match
-- that never repeats this server's last pick on the map unless it is the only spot; nil without spots), and the live
-- MatchService.Environment entries behind them on fake services (Edit mode has no profiles).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local Environment = require(ServerScriptService.Server.Services.MatchService.Environment)
local MatchMachine = require(ServerScriptService.Server.Services.MatchService.MatchMachine)
local Rewards = require(ServerScriptService.Server.Services.ProgressionService.Rewards)
local RewardPolicy = require(ServerScriptService.Server.Services.ProgressionService.RewardPolicy)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local PHASES: { [string]: number } = { Loading = 0.5, Intro = 0.5, Ended = 0.5, Results = 2, Resetting = 0.5 }

type ModeOptions = {
	FreeForAll: boolean?,
	Medals: { [number]: { string } }?, -- the medals the mode gives (as Shared/Modes/Awards would)
	Flags: { [number]: { number } }?, -- Capture the Flag: CombatantId -> { Captures, Returns }
	Kills: { [number]: number }?, -- (top 3 show) a row's Kills as the mode reports them (instead of the counted splats)
}

-- A mode whose results are every roster member's stats (like the launch modes build them), with the medals and the
-- Capture the Flag flags a test gives it.
local function showMode(options: ModeOptions): any
	local medals = options.Medals or {}
	local flags = options.Flags
	local kills = options.Kills or {}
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
					Kills = if kills[id] ~= nil then kills[id] else ctx:GetStat(id, "Kills"),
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

-- A started round of `mode` with `members`, run to Playing; TeamOf holds every member's team. (top 3 show)
-- `settings` adds to the StartMatch settings (NoRewards, Source).
local function startRound(
	mode: any,
	members: { any },
	loadouts: { [number]: string }?,
	settings: { [string]: any }?
): Round
	local h = MatchFakes.harness({ Modes = { mode }, Combatants = members })
	for id, weaponId in loadouts or {} do
		h.Fake.Loadouts[id] = { WeaponId = weaponId, SubWeaponId = "InkGrenade", SpecialId = "" }
	end
	h.Machine:SetPhaseDurations(PHASES)
	local start: { [string]: any } = { ModeId = "ShowMode", MapId = "TestMap" }
	for key, value in settings or {} do
		start[key] = value
	end
	h.Machine:StartMatch(start :: any)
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

-- Ends the round (EndMatch `options`, top 3 show) and returns its results.
local function finish(round: Round, options: any?): any
	local h = round.H
	assert(h.Machine:EndMatch("Test", options), "EndMatch refused")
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

-- (top 3 show) The fake environment's profiles: each player's lifetime splats before the grant (GetLifetimeSplats;
-- nil = no profile loaded) and the players the grant skips (RewardsWithheld: admins who used a power).
local function giveProfiles(h: MatchFakes.Harness, lifetimes: { [number]: number }, withheld: { [number]: boolean }?)
	local env: any = h.Fake.Env
	env.GetLifetimeSplats = function(id: number): number?
		return lifetimes[id]
	end
	if withheld ~= nil then
		env.RewardsWithheld = function(id: number): boolean
			return withheld[id] == true
		end
	end
end

-- (top 3 show) The active map's Top 3 spots as the environment lists them (GetTop3Spots).
local function giveSpots(h: MatchFakes.Harness, spots: any)
	local env: any = h.Fake.Env
	env.GetTop3Spots = function(): any
		return spots
	end
end

local function entriesById(showcase: any): { [number]: any }
	local entries: { [number]: any } = {}
	for _, entry in showcase.Top do
		entries[entry.CombatantId] = entry
	end
	return entries
end

-- (top 3 show) One more round on `h` once it is back in the lobby: match id `matchId` (the spot's seed) on `mapId`
-- (default TestMap), 1 splats 2; returns its Showcase.
local function playRound(h: MatchFakes.Harness, matchId: string, mapId: string?): any
	assert(h:RunUntil(function(): boolean
		local phase = h:Phase()
		return phase == "Lobby" or phase == "Waiting"
	end, 20), "the machine never got back to the lobby")
	local env: any = h.Fake.Env
	env.NewMatchId = function(): string
		return matchId
	end
	h.Machine:StartMatch({ ModeId = "ShowMode", MapId = mapId or "TestMap" })
	assert(h:RunUntil(function(): boolean
		return h:Phase() == "Playing"
	end, 10), "the round never reached Playing")
	splat({ H = h, TeamOf = {}, Kills = {}, Deaths = {}, Assists = {} }, 1, 2, "InkAK")
	assert(h.Machine:EndMatch("Test"), "EndMatch refused")
	assert(h:RunUntil(function(): boolean
		return h:Phase() == "Results"
	end, 10), "the round never reached Results")
	return h.Ended[#h.Ended].Showcase
end

-- (top 3 show) A booted harness for the spot rounds: players 1 and 2, the show mode, the specs' short phases.
local function spotHarness(): MatchFakes.Harness
	local h = MatchFakes.harness({ Modes = { showMode({}) }, Combatants = { combatant(1), combatant(2) } })
	h.Machine:SetPhaseDurations(PHASES)
	return h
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

			-- (top 3 show) the fake environment has no GetLifetimeSplats / GetTop3Spots: no Lifetime, no Spot
			t.expect(#showcase.Top).toBe(MatchEndConfig.TopCount)
			t.expect(showcase.Spot).toBeNil()
			for _, entry in showcase.Top do
				t.expect(entry.Lifetime).toBeNil()
				t.expect(entry.LifetimeAdd).toBeNil()
			end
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

	-- (top 3 show, t3-server, 2026-10-21; reference/top3_show/build/CONTRACT.md "Data")
	t.describe("the Top 3 lifetime splats", function()
		t.it("Lifetime = the profile's splats + this match's credited ones; none for bots or without a profile", function()
			local members = { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4) }
			local round = startRound(showMode({}), members)
			-- a profile the environment reports for bot 3 is never used; 4 has no profile loaded
			giveProfiles(round.H, { [1] = 120, [2] = 0, [3] = 999 })
			for _, victim in { 3, 4, 3 } do
				splat(round, 1, victim, "InkAK")
			end
			splat(round, 2, 3, "InkPistol")
			local results = finish(round)
			local showcase = results.Showcase
			t.expect(errorLines(round.H)).toEqual({})
			t.expect(#showcase.Top).toBe(4)
			local entries = entriesById(showcase)
			t.expect(entries[1].Lifetime).toBe(123)
			t.expect(entries[1].LifetimeAdd).toBe(3)
			t.expect(entries[2].Lifetime).toBe(1)
			t.expect(entries[2].LifetimeAdd).toBe(1)
			t.expect(entries[3].Lifetime).toBeNil()
			t.expect(entries[3].LifetimeAdd).toBeNil()
			t.expect(entries[4].Lifetime).toBeNil()
			t.expect(entries[4].LifetimeAdd).toBeNil()
			-- what Progression._grant adds right after: Rewards.sanitizeStats(row).Kills
			local rows = rowsById(results)
			for _, id in { 1, 2 } do
				t.expect(entries[id].LifetimeAdd).toBe(Rewards.sanitizeStats(rows[id]).Kills)
			end
			local problems: { string } = {}
			mapProblems(showcase, "Showcase", problems)
			t.expect(problems).toEqual({})
		end)

		t.it("credits whole splats up to the per-match cap, like the grant", function()
			local cap = ProgressionConfig.MatchStatCaps.Kills
			local members = { combatant(1), combatant(2), combatant(3) }
			-- the mode reports 1 over the cap and 2 a broken fractional count; 3 has none
			local round = startRound(showMode({ Kills = { [1] = cap + 50, [2] = 2.6 } }), members)
			giveProfiles(round.H, { [1] = 1000, [2] = 10, [3] = 7 })
			local results = finish(round)
			t.expect(errorLines(round.H)).toEqual({})
			local entries = entriesById(results.Showcase)
			t.expect(entries[1].Kills).toBe(cap + 50) -- the match's own count stays on the plate's Splatters
			t.expect(entries[1].LifetimeAdd).toBe(cap)
			t.expect(entries[1].Lifetime).toBe(1000 + cap)
			t.expect(entries[2].LifetimeAdd).toBe(2)
			t.expect(entries[2].Lifetime).toBe(12)
			t.expect(entries[3].LifetimeAdd).toBe(0)
			t.expect(entries[3].Lifetime).toBe(7)
			local rows = rowsById(results)
			for id, entry in entries do
				t.expect(entry.LifetimeAdd).toBe(Rewards.sanitizeStats(rows[id]).Kills)
			end
		end)

		t.it("credits nothing where the grant pays nothing (NoRewards, Custom / Test, a withheld admin)", function()
			local function lifetimes(
				settings: { [string]: any }?,
				endOptions: any?,
				withheld: { [number]: boolean }?
			): (any, any)
				local members = { combatant(1), combatant(2), combatant(3, "Bot") }
				local round = startRound(showMode({}), members, nil, settings)
				giveProfiles(round.H, { [1] = 40, [2] = 5 }, withheld)
				for _ = 1, 2 do
					splat(round, 1, 3, "InkAK")
				end
				splat(round, 2, 3, "InkAK")
				local results = finish(round, endOptions)
				t.expect(errorLines(round.H)).toEqual({})
				return entriesById(results.Showcase), results
			end

			-- a rewarded match (the contrast): both players' splats count
			local paid = lifetimes()
			t.expect(paid[1].LifetimeAdd).toBe(2)
			t.expect(paid[1].Lifetime).toBe(42)
			t.expect(paid[2].Lifetime).toBe(6)

			-- MatchSettings.NoRewards (tests / practice; RewardPolicy.isNoRewardsMatch)
			local practice = lifetimes({ NoRewards = true })
			t.expect(practice[1].LifetimeAdd).toBe(0)
			t.expect(practice[1].Lifetime).toBe(40)
			t.expect(practice[2].Lifetime).toBe(5)

			-- every source RewardPolicy pays nothing for (Custom, Test)
			for source in RewardPolicy.UnrewardedSources do
				local entries, results = lifetimes({ Source = source })
				t.expect(results.Source).toBe(source)
				t.expect(RewardPolicy.isUnrewardedSource(results.Source)).toBe(true)
				t.expect(entries[1].LifetimeAdd).toBe(0)
				t.expect(entries[1].Lifetime).toBe(40)
			end

			-- an admin EndMatch with NoRewards tags the match Source Test
			local ended, endedResults = lifetimes(nil, { NoRewards = true })
			t.expect(endedResults.Source).toBe("Test")
			t.expect(ended[1].LifetimeAdd).toBe(0)
			t.expect(ended[2].LifetimeAdd).toBe(0)

			-- the grant skips 1 (an admin who used a power this round); 2 is still credited
			local admin = lifetimes(nil, nil, { [1] = true })
			t.expect(admin[1].LifetimeAdd).toBe(0)
			t.expect(admin[1].Lifetime).toBe(40)
			t.expect(admin[2].LifetimeAdd).toBe(1)
			t.expect(admin[2].Lifetime).toBe(6)
		end)

		t.it("drops only the Lifetime fields when GetLifetimeSplats fails", function()
			local round = startRound(showMode({}), { combatant(1), combatant(2) })
			local env: any = round.H.Fake.Env
			env.GetLifetimeSplats = function(_id: number): number?
				error("the profile store is down")
			end
			splat(round, 1, 2, "InkAK")
			local showcase = finish(round).Showcase
			t.expect(errorLines(round.H)).toEqual({})
			t.expect(#showcase.Top).toBe(2)
			for _, entry in showcase.Top do
				t.expect(entry.Lifetime).toBeNil()
				t.expect(entry.LifetimeAdd).toBeNil()
			end
		end)
	end)

	t.describe("the Top 3 spot", function()
		local SPOTS = {
			{ Name = "AlphaStage", Weight = 1 },
			{ Name = "AlphaKiosk", Weight = 1 },
			{ Name = "Tower", Weight = 2 },
		}

		t.it("picks one of the map's spots and never this server's last pick on that map", function()
			local h = spotHarness()
			giveSpots(h, SPOTS)
			local picks: { string } = {}
			local seen: { [string]: boolean } = {}
			for round = 1, 10 do
				local spot = playRound(h, "spot-round-" .. round).Spot
				t.expect(spot == "AlphaStage" or spot == "AlphaKiosk" or spot == "Tower").toBe(true)
				if round > 1 then
					t.expect(spot ~= picks[round - 1]).toBe(true)
				end
				table.insert(picks, spot)
				seen[spot] = true
			end
			t.expect(seen.AlphaStage and seen.AlphaKiosk and seen.Tower).toBe(true)
			t.expect(errorLines(h)).toEqual({})
		end)

		t.it("remembers the last pick per map and is the same for the same match id", function()
			local h = spotHarness()
			giveSpots(h, SPOTS)
			local first = playRound(h, "memory-1", "TestMap").Spot
			local other = playRound(h, "memory-2", "LobbyMap").Spot
			local again = playRound(h, "memory-3", "TestMap").Spot
			t.expect(first).toBe(MatchMachine._pickTop3Spot(SPOTS, "memory-1", nil))
			t.expect(other).toBe(MatchMachine._pickTop3Spot(SPOTS, "memory-2", nil)) -- LobbyMap: nothing to skip yet
			t.expect(again).toBe(MatchMachine._pickTop3Spot(SPOTS, "memory-3", first))
			t.expect(again ~= first).toBe(true)
			-- another server (machine) with the same match id: the same spot
			local twin = spotHarness()
			giveSpots(twin, SPOTS)
			t.expect(playRound(twin, "memory-1", "TestMap").Spot).toBe(first)
		end)

		t.it("keeps the only spot, and has no Spot without spots, a failing list or anyone ranked", function()
			local h = spotHarness()
			giveSpots(h, { { Name = "Tower", Weight = 1 } })
			t.expect(playRound(h, "only-1").Spot).toBe("Tower")
			t.expect(playRound(h, "only-2").Spot).toBe("Tower")
			giveSpots(h, {})
			t.expect(playRound(h, "none-1").Spot).toBeNil()
			giveSpots(h, nil)
			t.expect(playRound(h, "none-2").Spot).toBeNil()
			local env: any = h.Fake.Env
			env.GetTop3Spots = function(): any
				error("no map")
			end
			local broken = playRound(h, "none-3")
			t.expect(broken.Spot).toBeNil()
			t.expect(#broken.Top).toBe(2) -- the rest of the Showcase is there
			t.expect(errorLines(h)).toEqual({})

			-- nobody ranked (everyone left): no show, so no pick
			local empty = startRound(showMode({}), { combatant(1), combatant(2) })
			giveSpots(empty.H, SPOTS)
			empty.H.Fake:RemoveCombatant(1)
			empty.H.Fake:RemoveCombatant(2)
			local showcase = finish(empty).Showcase
			t.expect(#showcase.Top).toBe(0)
			t.expect(showcase.Spot).toBeNil()
		end)

		t.it("weighs the pick, skips bad entries and is seeded by the match id (_pickTop3Spot)", function()
			local pick = MatchMachine._pickTop3Spot
			t.expect(pick(nil, "a", nil)).toBeNil()
			t.expect(pick({}, "a", nil)).toBeNil()
			-- no name, an empty or a non-string name, a weight of 0 or below: never picked
			local bad = {
				{ Weight = 1 },
				{ Name = "" },
				{ Name = 5 },
				"Tower",
				{ Name = "Zero", Weight = 0 },
				{ Name = "Less", Weight = -2 },
			}
			t.expect(pick(bad, "a", nil)).toBeNil()
			-- a missing or broken weight counts 1; the only spot is kept even when it was the last pick
			t.expect(pick({ { Name = "Tower" } }, "a", "Tower")).toBe("Tower")
			t.expect(pick({ { Name = "Tower", Weight = 0 / 0 } }, "a", nil)).toBe("Tower")
			-- the input order never matters, the same id always picks the same spot, the last pick is left out
			local reversed = { SPOTS[3], SPOTS[2], SPOTS[1] }
			local counts: { [string]: number } = { AlphaStage = 0, AlphaKiosk = 0, Tower = 0 }
			for i = 1, 400 do
				local id = "seed-" .. i
				local spot = pick(SPOTS, id, nil)
				t.expect(pick(reversed, id, nil)).toBe(spot)
				t.expect(pick(SPOTS, id, nil)).toBe(spot)
				t.expect(pick(SPOTS, id, "Tower") ~= "Tower").toBe(true)
				counts[spot] += 1
			end
			-- weights 1 : 1 : 2 -> about 100 : 100 : 200 of 400
			t.expect(counts.Tower > counts.AlphaStage and counts.Tower > counts.AlphaKiosk).toBe(true)
			t.expect(counts.AlphaStage >= 60 and counts.AlphaKiosk >= 60 and counts.Tower >= 140).toBe(true)
		end)
	end)

	t.describe("the live environment's Top 3 entries (MatchService.Environment)", function()
		-- the enabled spots of spotMap(), as Shared/Maps/Top3Spots.list gives them
		local LISTED = {
			{ Name = "AlphaStage", Weight = 1 },
			{ Name = "Text", Weight = 1 },
			{ Name = "Tower", Weight = 2 },
		}

		-- A map with a Showcase/Top3 folder: three spots, a disabled one, one weighing 0 and a folder that is no spot.
		local function spotMap(): Model
			local map = Instance.new("Model")
			local showcase = Instance.new("Folder")
			showcase.Name = "Showcase"
			showcase.Parent = map
			local top3 = Instance.new("Folder")
			top3.Name = "Top3"
			top3.Parent = showcase
			for name, attributes in {
				Tower = { Weight = 2 },
				AlphaStage = {},
				Text = { Weight = "heavy" }, -- not a number: 1
				Off = { Enabled = false },
				Zero = { Weight = 0 },
			} :: { [string]: { [string]: any } } do
				local part = Instance.new("Part")
				part.Name = name
				for key, value in attributes do
					part:SetAttribute(key, value)
				end
				part.Parent = top3
			end
			local notes = Instance.new("Folder")
			notes.Name = "Notes"
			notes.Parent = top3
			return map
		end

		-- The live environment on fake MapService / CharacterService (`combatants` by id); every other service missing.
		local function liveEnvironment(map: Model?, combatants: { [number]: any }?): any
			local services: any = {
				MapService = {
					GetActiveMap = function(_self: any): Model?
						return map
					end,
				},
				CharacterService = {
					GetCombatant = function(_self: any, id: number): any
						return if combatants ~= nil then combatants[id] else nil
					end,
				},
			}
			local logger = MatchFakes.logger()
			return Environment.live(services, logger, Instance.new("Folder"))
		end

		t.it("lists the active map's enabled Showcase/Top3 spots by name and weight; none without a map or folder", function()
			local map = spotMap()
			t.expect(liveEnvironment(map).GetTop3Spots()).toEqual(LISTED)
			map:Destroy()
			t.expect(liveEnvironment(nil).GetTop3Spots()).toEqual({})
			local bare = Instance.new("Model")
			t.expect(liveEnvironment(bare).GetTop3Spots()).toEqual({})
			bare:Destroy()
		end)

		t.it("reads the folder itself, the same way, when Top3Spots.list fails", function()
			local module = ReplicatedStorage.Shared.Maps:FindFirstChild("Top3Spots")
			local Top3Spots: any = if module ~= nil then require(module :: any) else nil
			local list = if Top3Spots ~= nil then Top3Spots.list else nil
			if Top3Spots ~= nil then
				Top3Spots.list = function(): any
					error("a broken spot list")
				end
			end
			local map = spotMap()
			local ok, spots = pcall(function(): any
				return liveEnvironment(map).GetTop3Spots()
			end)
			if Top3Spots ~= nil then
				Top3Spots.list = list
			end
			map:Destroy()
			t.expect(ok).toBe(true)
			t.expect(spots).toEqual(LISTED)
		end)

		t.it("has no lifetime splats for bots or unknown combatants and withholds nothing from them", function()
			local env = liveEnvironment(nil, { [7] = { Id = 7, Kind = "Bot" } })
			t.expect(env.GetLifetimeSplats(7)).toBeNil()
			t.expect(env.GetLifetimeSplats(99)).toBeNil()
			t.expect(env.RewardsWithheld(7)).toBe(false)
			t.expect(env.RewardsWithheld(99)).toBe(false)
		end)

		t.it("lets tests override the three entries (SetEnvironmentOverrides)", function()
			for _, name in { "GetLifetimeSplats", "RewardsWithheld", "GetTop3Spots" } do
				t.expect(Environment.EntryNames[name]).toBe(true)
			end
			local merged: any = Environment.withOverrides(liveEnvironment(nil), {
				GetTop3Spots = function(): any
					return { { Name = "Tower", Weight = 1 } }
				end,
			})
			t.expect(merged.GetTop3Spots()).toEqual({ { Name = "Tower", Weight = 1 } })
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
