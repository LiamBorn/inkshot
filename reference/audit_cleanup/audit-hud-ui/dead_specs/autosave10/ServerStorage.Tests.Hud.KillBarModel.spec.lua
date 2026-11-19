--!strict
-- Hud/KillBarModel — the top-10 kill bar ranking (WAVE_H §1): kills first, ties on fewer deaths, more
-- assists, then the name; slot 10 shows the viewer with the real rank when they are outside the top 10.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local KillBarModel =
	require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.KillBarModel)

type Entry = KillBarModel.Entry

local function entry(id: number, kills: number, deaths: number?, assists: number?, name: string?, team: number?): Entry
	return {
		Id = id,
		Name = name or ("P" .. id),
		TeamId = team or (if id % 2 == 1 then 1 else 2),
		Kills = kills,
		Deaths = deaths or 0,
		Assists = assists or 0,
	}
end

local function ids(view: KillBarModel.View): { number }
	local list: { number } = {}
	for _, slot in view.Slots do
		table.insert(list, slot.Entry.Id)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("KillBarModel ranking", function()
		t.it("orders by kills, then fewer deaths, more assists, the name and the id", function()
			local view = KillBarModel.rank({
				entry(1, 5, 2, 0, "Zed"),
				entry(2, 9),
				entry(3, 5, 1, 0, "Amy"),
				entry(4, 5, 1, 4, "Bob"),
				entry(5, 5, 1, 4, "bob"),
				entry(6, 5, 1, 4, "Bob"),
			}, nil)
			-- 9 kills first; among 5 kills: deaths 1 before 2; assists 4 before 0; "Bob" < "bob" by the
			-- exact name after the case-insensitive tie; the same name -> lower id first
			t.expect(ids(view)).toEqual({ 2, 4, 6, 5, 3, 1 })
			for index, slot in view.Slots do
				t.expect(slot.Rank).toBe(index)
			end
		end)

		t.it("shows at most ten slots and the viewer's own rank inside the top ten", function()
			local list: { Entry } = {}
			for id = 1, 16 do
				table.insert(list, entry(id, 20 - id))
			end
			local view = KillBarModel.rank(list, 4)
			t.expect(#view.Slots).toBe(10)
			t.expect(view.Total).toBe(16)
			t.expect(view.LocalRank).toBe(4)
			t.expect(view.LocalInTop).toBe(true)
			t.expect(view.Slots[4].IsLocal).toBe(true)
			t.expect(view.Slots[10].Entry.Id).toBe(10)
			t.expect(view.Slots[10].Rank).toBe(10)
		end)

		t.it("puts the viewer in slot 10 with the real rank (#16) when outside the top ten", function()
			local list: { Entry } = {}
			for id = 1, 16 do
				table.insert(list, entry(id, 20 - id))
			end
			local view = KillBarModel.rank(list, 16)
			t.expect(#view.Slots).toBe(10)
			t.expect(view.LocalRank).toBe(16)
			t.expect(view.LocalInTop).toBe(false)
			local last = view.Slots[10]
			t.expect(last.Entry.Id).toBe(16)
			t.expect(last.Rank).toBe(16)
			t.expect(last.IsLocal).toBe(true)
			t.expect(KillBarModel.rankText(last.Rank)).toBe("#16")
			-- slots 1..9 are the real top nine
			t.expect(view.Slots[9].Entry.Id).toBe(9)
			t.expect(view.Slots[9].Rank).toBe(9)
		end)

		t.it("ranks exactly #10 in slot 10 without the rule, and spectators see the plain top ten", function()
			local list: { Entry } = {}
			for id = 1, 12 do
				table.insert(list, entry(id, 30 - id))
			end
			local tenth = KillBarModel.rank(list, 10)
			t.expect(tenth.LocalInTop).toBe(true)
			t.expect(tenth.Slots[10].Entry.Id).toBe(10)
			t.expect(tenth.Slots[10].IsLocal).toBe(true)
			local spectator = KillBarModel.rank(list, nil)
			t.expect(spectator.LocalRank).toBeNil()
			t.expect(ids(spectator)).toEqual({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 })
			local stranger = KillBarModel.rank(list, 999) -- an id that does not take part
			t.expect(stranger.LocalRank).toBeNil()
			t.expect(stranger.Slots[10].Entry.Id).toBe(10)
		end)

		t.it("handles small rosters, a custom slot count and empty lists", function()
			local few = KillBarModel.rank({ entry(1, 0), entry(2, 3) }, 1)
			t.expect(ids(few)).toEqual({ 2, 1 })
			t.expect(few.LocalRank).toBe(2)
			local three = KillBarModel.rank({ entry(1, 1), entry(2, 2), entry(3, 3), entry(4, 4) }, 1, 3)
			t.expect(#three.Slots).toBe(3)
			t.expect(three.Slots[3].Entry.Id).toBe(1)
			t.expect(three.Slots[3].Rank).toBe(4)
			local empty = KillBarModel.rank({}, 1)
			t.expect(#empty.Slots).toBe(0)
			t.expect(empty.Total).toBe(0)
		end)

		t.it("does not change its input and signs equal views equally", function()
			local list = { entry(1, 1), entry(2, 5) }
			local a = KillBarModel.rank(list, 1)
			t.expect(list[1].Id).toBe(1) -- input order kept
			local b = KillBarModel.rank({ entry(2, 5), entry(1, 1) }, 1)
			t.expect(KillBarModel.signature(a)).toBe(KillBarModel.signature(b))
			local c = KillBarModel.rank({ entry(2, 5), entry(1, 2) }, 1)
			t.expect(KillBarModel.signature(c) ~= KillBarModel.signature(a)).toBe(true)
		end)
	end)
end
