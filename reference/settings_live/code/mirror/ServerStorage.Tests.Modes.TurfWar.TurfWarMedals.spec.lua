--!strict
-- The INKWAVE awards (Reference/INKWAVE_Systems.md §4.5; 53b9aa3 src/ui/menu-art.js computeAwards)
-- computed by BuildResults from the final stats: Turf King, Top Inker, Top Splatter, Untouchable,
-- Survivor, Pure Painter and MVP, as the medal ids the HUD understands.

local ServerScriptService = game:GetService("ServerScriptService")

local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local TurfWarFakes = require(script.Parent.Support.TurfWarFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Medals = { [number]: { string } }

local HUD_MEDAL_IDS = { "TurfKing", "TopInker", "TopSplatter", "Untouchable", "Survivor", "PurePainter", "MVP" }

--[[
	Plays out a match where lines[id] = { turf points, splats, deaths } (missing ids have zero
	stats) on `roster` (default: 4v4, odd ids Alpha, even ids Bravo). `winnerTeam` owns more turf;
	0 makes the count an exact draw. Returns CombatantId -> medals.
]]
local function play(lines: { [number]: { number } }, winnerTeam: number, roster: { any }?): Medals
	local fake = TurfWarFakes.context(TurfWarMode, roster or TurfWarFakes.lobby())
	for id, line in lines do
		fake:SetStats(id, { TurfPoints = line[1], Kills = line[2], Deaths = line[3], Assists = 0 })
	end
	local byOwner = if winnerTeam == 1
		then { [1] = 600, [2] = 400 }
		elseif winnerTeam == 2 then { [1] = 400, [2] = 600 }
		else { [1] = 500, [2] = 500 }
	fake:SetCoverage(1000, byOwner)
	local _, results = TurfWarFakes.finish(TurfWarMode, fake)
	return TurfWarFakes.medalsById(results)
end

-- Sorted ids of everyone holding `medal`.
local function holders(medals: Medals, medal: string): { number }
	local ids: { number } = {}
	for id, list in medals do
		if table.find(list, medal) ~= nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- A full 4v4 with INKWAVE-like numbers.
local TYPICAL: { [number]: { number } } = {
	[1] = { 1717, 3, 2 },
	[3] = { 1083, 5, 4 },
	[5] = { 1022, 0, 1 },
	[7] = { 767, 1, 3 },
	[2] = { 1371, 2, 2 },
	[4] = { 1222, 6, 3 },
	[6] = { 862, 0, 5 },
	[8] = { 658, 1, 2 },
}

return function(t: TestKit.Context)
	t.it("awards a typical 4v4 exactly like INKWAVE, the MVP from the winning side", function()
		local alphaWins = play(TYPICAL, 1)
		t.expect(alphaWins).toEqual({
			[1] = { "MVP", "TurfKing" },
			[2] = { "TopInker" },
			[3] = {},
			[4] = { "TopSplatter" },
			[5] = { "Survivor" },
			[6] = {},
			[7] = {},
			[8] = {},
		})
		local bravoWins = play(TYPICAL, 2)
		t.expect(bravoWins[1]).toEqual({ "TurfKing" })
		t.expect(bravoWins[4]).toEqual({ "MVP", "TopSplatter" })
	end)

	t.it("gives nothing to anyone when nobody inked or splatted", function()
		local medals = play({ [1] = { 0, 0, 3 }, [2] = { 0, 0, 1 } }, 0)
		for id = 1, 8 do
			t.expect(medals[id]).toEqual({})
		end
	end)

	t.describe("Turf King and Top Inker", function()
		t.it("crowns the most turf in the lobby; tied players share the crown", function()
			local medals = play({ [1] = { 1000, 0, 1 }, [2] = { 1000, 0, 1 }, [3] = { 500, 0, 1 }, [4] = { 400, 0, 1 } }, 1)
			t.expect(holders(medals, "TurfKing")).toEqual({ 1, 2 })
			-- Both teams hold the crown, so neither has a Top Inker.
			t.expect(holders(medals, "TopInker")).toEqual({})
		end)

		t.it("names the best painter of the uncrowned team, ties shared, and none for a team that never inked", function()
			local shared = play({ [1] = { 900, 0, 0 }, [3] = { 900, 0, 0 }, [2] = { 800, 0, 0 }, [4] = { 800, 0, 0 }, [6] = { 100, 0, 0 } }, 1)
			t.expect(holders(shared, "TurfKing")).toEqual({ 1, 3 })
			t.expect(holders(shared, "TopInker")).toEqual({ 2, 4 })
			local dry = play({ [1] = { 500, 0, 0 }, [2] = { 0, 3, 0 } }, 1)
			t.expect(holders(dry, "TopInker")).toEqual({})
		end)
	end)

	t.describe("Top Splatter", function()
		t.it("goes to the most splats, shared on a tie", function()
			local medals = play({ [1] = { 100, 4, 1 }, [2] = { 100, 4, 1 }, [3] = { 50, 2, 0 } }, 1)
			t.expect(holders(medals, "TopSplatter")).toEqual({ 1, 2 })
		end)
	end)

	t.describe("Untouchable and Survivor", function()
		t.it("marks up to three active players who were never splatted", function()
			local medals = play({ [1] = { 100, 0, 0 }, [2] = { 100, 0, 0 }, [3] = { 30, 0, 0 }, [4] = { 200, 0, 2 } }, 1)
			t.expect(holders(medals, "Untouchable")).toEqual({ 1, 2, 3 })
			t.expect(holders(medals, "Survivor")).toEqual({})
		end)

		t.it("gives neither medal when four or more active players were never splatted", function()
			local medals = play({
				[1] = { 100, 0, 0 },
				[2] = { 100, 0, 0 },
				[3] = { 100, 0, 0 },
				[4] = { 100, 0, 0 },
				[5] = { 100, 0, 1 },
			}, 1)
			t.expect(holders(medals, "Untouchable")).toEqual({})
			t.expect(holders(medals, "Survivor")).toEqual({})
		end)

		t.it("only counts active players: 30+ points (after rounding) or at least one splat", function()
			local medals = play({ [1] = { 29, 0, 0 }, [2] = { 0, 1, 0 }, [3] = { 500, 0, 1 }, [5] = { 29.5, 0, 0 } }, 1)
			t.expect(holders(medals, "Untouchable")).toEqual({ 2, 5 })
		end)

		t.it("gives Survivor to the unique active player with the fewest deaths when nobody stayed clean", function()
			local medals = play({ [1] = { 300, 0, 3 }, [2] = { 300, 1, 1 }, [3] = { 100, 0, 2 }, [4] = { 0, 0, 0 } }, 1)
			t.expect(holders(medals, "Survivor")).toEqual({ 2 })
			t.expect(holders(medals, "Untouchable")).toEqual({})
			local tied = play({ [1] = { 300, 0, 1 }, [2] = { 300, 0, 1 }, [3] = { 100, 0, 2 } }, 1)
			t.expect(holders(tied, "Survivor")).toEqual({})
			local idle = play({ [1] = { 10, 0, 3 }, [2] = { 5, 0, 1 } }, 1)
			t.expect(holders(idle, "Survivor")).toEqual({})
			t.expect(holders(idle, "Untouchable")).toEqual({})
		end)
	end)

	t.describe("Pure Painter", function()
		t.it("goes to the top three painters who splatted nobody", function()
			local medals = play({ [1] = { 900, 0, 1 }, [2] = { 800, 2, 0 }, [3] = { 700, 0, 0 }, [4] = { 600, 0, 0 } }, 1)
			t.expect(holders(medals, "PurePainter")).toEqual({ 1, 3 })
		end)

		t.it("ranks equal turf by id (INKWAVE's stable sort) and skips players who inked nothing", function()
			local tie = play({ [1] = { 900, 0, 0 }, [2] = { 800, 1, 0 }, [5] = { 700, 0, 0 }, [3] = { 700, 0, 0 } }, 1)
			t.expect(holders(tie, "PurePainter")).toEqual({ 1, 3 })
			local few = play({ [1] = { 500, 0, 0 }, [2] = { 400, 0, 0 } }, 1)
			t.expect(holders(few, "PurePainter")).toEqual({ 1, 2 })
		end)
	end)

	t.describe("MVP", function()
		t.it("weighs deaths against turf: turf/max + 0.55 splats/max - 0.3 deaths/max", function()
			local medals = play({ [1] = { 1000, 0, 5 }, [3] = { 800, 0, 0 } }, 1)
			t.expect(holders(medals, "MVP")).toEqual({ 3 })
		end)

		t.it("breaks an equal all-round score by more turf, then keeps the earlier id", function()
			-- Lobby maxima: turf 1000 (#2), splats 2 (#4), deaths 0 -> #1 = 0.45 + 0.275, #3 = 0.725.
			local byTurf = play({ [2] = { 1000, 0, 0 }, [4] = { 0, 2, 0 }, [1] = { 450, 1, 0 }, [3] = { 725, 0, 0 } }, 1)
			t.expect(holders(byTurf, "MVP")).toEqual({ 3 })
			local byId = play({ [1] = { 500, 1, 0 }, [3] = { 500, 1, 0 } }, 1)
			t.expect(holders(byId, "MVP")).toEqual({ 1 })
		end)

		t.it("is nobody's when the winning team did nothing, and open to both teams on a draw", function()
			local idleWinners = play({ [2] = { 900, 3, 0 } }, 1)
			t.expect(holders(idleWinners, "MVP")).toEqual({})
			local draw = play({ [1] = { 500, 0, 0 }, [2] = { 900, 0, 0 } }, 0)
			t.expect(holders(draw, "MVP")).toEqual({ 2 })
		end)
	end)

	t.it("lists each player's medals in INKWAVE's order, using only the HUD's medal ids", function()
		local duo = play({ [1] = { 900, 0, 3 }, [2] = { 800, 4, 1 } }, 2, { TurfWarFakes.combatant(1, 1), TurfWarFakes.combatant(2, 2) })
		t.expect(duo[2]).toEqual({ "MVP", "TopSplatter", "TopInker", "Survivor" })
		t.expect(duo[1]).toEqual({ "TurfKing", "PurePainter" })
		local solo = play({ [1] = { 500, 0, 0 } }, 1, { TurfWarFakes.combatant(1, 1) })
		t.expect(solo[1]).toEqual({ "MVP", "TurfKing", "Untouchable", "PurePainter" })
		for _, medals in { play(TYPICAL, 1), play(TYPICAL, 2), duo, solo } do
			for _, list in medals do
				for _, medal in list do
					t.expect(HUD_MEDAL_IDS).toContain(medal)
				end
			end
		end
	end)
end
