--!strict
-- Hud/VoterField (Map Voting build, mv-screen, 2026-10-22; reference/map_voting/PLAN.md §10 V1–V8 + B3b / B4, §16 D8;
-- record build/mv-screen/CHANGES.md): the voter splats on the vote cards — soft circles that push apart and wander slowly
-- inside the card's top two-thirds, off the mode tag; a ballot lands on the farthest free spot; a changed ballot flies
-- on a 70 px arc in 0.42 s; a leaver dries away; crowd sizes and "+N" (the viewer always keeps a splat); quiet (late)
-- arrivals; the same seed gives the same field. Pure (no Instances).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local VoterField = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.VoterField)

local D = VoterField.Defaults

local function field(seed: number, cards: number?): VoterField.Field
	return VoterField.new({ Cards = cards or 3, Random = Random.new(seed) })
end

local function run(f: VoterField.Field, seconds: number)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		f:Step(1 / 60)
	end
end

local function ids(from: number, to: number): { number }
	local list: { number } = {}
	for userId = from, to do
		table.insert(list, userId)
	end
	return list
end

local function onCard(f: VoterField.Field, card: number): { VoterField.Voter }
	local list: { VoterField.Voter } = {}
	for _, voter in f:List() do
		if voter.Card == card and voter.LeftAt == nil then
			table.insert(list, voter)
		end
	end
	return list
end

local function nearest(list: { VoterField.Voter }): number
	local best = math.huge
	for i = 1, #list do
		for j = i + 1, #list do
			local dx, dy = list[i].X - list[j].X, list[i].Y - list[j].Y
			best = math.min(best, math.sqrt(dx * dx + dy * dy))
		end
	end
	return best
end

local function tagDistance(voter: VoterField.Voter): number
	local tag = D.Tag
	local dx = voter.X - math.clamp(voter.X, tag.X0, tag.X1)
	local dy = voter.Y - math.clamp(voter.Y, tag.Y0, tag.Y1)
	return math.sqrt(dx * dx + dy * dy)
end

return function(t: TestKit.Context)
	t.describe("VoterField", function()
		t.it("keeps every splat in its card's top two-thirds, off the mode tag, pushed apart", function()
			for seed = 1, 12 do
				local f = field(seed)
				f:Sync({ ids(1, 5), ids(6, 7), {} })
				run(f, 6)
				for _, voter in f:List() do
					local region = VoterField.region(voter.Size)
					t.expect(voter.X >= region.X0 - 3 and voter.X <= region.X1 + 3).toBe(true)
					t.expect(voter.Y >= region.Y0 - 3 and voter.Y <= region.Y1 + 3).toBe(true)
					t.expect(voter.Y <= D.Size.Y * D.Top + 3).toBe(true) -- the map name below stays readable
					t.expect(tagDistance(voter) >= D.Radius * voter.Size * 0.7).toBe(true)
				end
				t.expect(nearest(onCard(f, 1)) >= 2 * D.Radius * 0.7).toBe(true)
			end
		end)

		t.it("wanders slowly: at most 10 px/s across and 6 px/s up and down", function()
			local f = field(3)
			f:Sync({ { 1 }, {}, {} })
			run(f, 2)
			local voter = f:Get(1) :: VoterField.Voter
			local fastX, fastY, travelled = 0, 0, 0
			local lastX, lastY = voter.X, voter.Y
			for _ = 1, 600 do
				f:Step(1 / 60)
				fastX = math.max(fastX, math.abs(voter.VX))
				fastY = math.max(fastY, math.abs(voter.VY))
				travelled += math.sqrt((voter.X - lastX) ^ 2 + (voter.Y - lastY) ^ 2)
				lastX, lastY = voter.X, voter.Y
			end
			t.expect(fastX <= D.WanderX + 0.5).toBe(true)
			t.expect(fastY <= D.WanderY + 0.5).toBe(true)
			t.expect(travelled / 10 <= D.WanderX).toBe(true)
			t.expect(travelled > 1).toBe(true) -- it does move (V3)
		end)

		t.it("lands a ballot on the free spot farthest from the others (an empty card: near the middle)", function()
			for seed = 1, 20 do
				local f = field(seed)
				f:Sync({ { 1 }, {}, {} })
				local first = f:Get(1) :: VoterField.Voter
				local region = VoterField.region(1)
				t.expect(math.abs(first.X - (region.X0 + region.X1) / 2) < 40).toBe(true)
				f:Sync({ { 1, 2 }, {}, {} })
				local second = f:Get(2) :: VoterField.Voter
				local d = math.sqrt((second.X - first.X) ^ 2 + (second.Y - first.Y) ^ 2)
				t.expect(d > 100).toBe(true)
				f:Sync({ { 1, 2, 3, 4 }, {}, {} })
				for _, userId in { 2, 3, 4 } do
					local voter = f:Get(userId) :: VoterField.Voter
					local inTagZone = voter.X < D.Tag.X1 + D.TagReach.X and voter.Y < D.Tag.Y1 + D.TagReach.Y
					t.expect(inTagZone).toBe(false)
				end
			end
		end)

		t.it("flies a changed ballot to its new card on a 70 px arc in 0.42 s (B4)", function()
			local f = VoterField.new({
				Cards = 3,
				Random = Random.new(5),
				Rects = { { X = 354, Y = 455, Scale = 1 }, { X = 763, Y = 455, Scale = 1 }, { X = 1173, Y = 455, Scale = 1 } },
			})
			f:Sync({ { 1 }, {}, {} })
			run(f, 1)
			local voter = f:Get(1) :: VoterField.Voter
			local from = f:BoardPosition(voter)
			local events = f:Sync({ {}, { 1 }, {} })
			t.expect(#events).toBe(1)
			t.expect(events[1].Kind).toBe("Move")
			t.expect(events[1].From).toBe(1)
			t.expect(events[1].Card).toBe(2)
			local flight = voter.Flight :: VoterField.Flight
			t.expect(flight ~= nil).toBe(true)
			t.expect(flight.Duration).toBeCloseTo(0.42, 1e-6)
			local to = flight.To
			f:Step(0.21)
			t.expect(f:Flying(voter) :: number).toBeCloseTo(0.5, 0.01)
			local mid = f:BoardPosition(voter)
			t.expect(mid.Y < (from.Y + to.Y) / 2 - 60).toBe(true) -- it rises on its way
			t.expect(math.abs(mid.X - (from.X + to.X) / 2) < 2).toBe(true)
			f:Step(0.22)
			t.expect(voter.Flight).toBeNil()
			t.expect(voter.LandedAt :: number).toBeCloseTo(flight.At + 0.42, 1e-6)
			t.expect(voter.Card).toBe(2)
			t.expect((f:BoardPosition(voter) - to).Magnitude < 1).toBe(true)
		end)

		t.it("dries a leaver away: it stays 0.5 s (still pushing), then goes", function()
			local f = field(8)
			f:Sync({ { 1, 2 }, {}, {} })
			run(f, 1)
			local events = f:Sync({ { 2 }, {}, {} })
			t.expect(#events).toBe(1)
			t.expect(events[1].Kind).toBe("Leave")
			t.expect(events[1].UserId).toBe(1)
			local leaver = f:Get(1) :: VoterField.Voter
			t.expect(leaver.LeftAt :: number).toBeCloseTo(f.Clock, 1e-9)
			run(f, 0.4)
			t.expect(f:Get(1) ~= nil).toBe(true)
			t.expect(f:Shown(1)).toBe(1)
			run(f, 0.15)
			t.expect(f:Get(1)).toBeNil()
			t.expect(#f:List()).toBe(1)
		end)

		t.it("shrinks a crowd (5 full, 6-8 at 0.86, 9-12 at 0.74) and folds the rest into \"+N\"; the viewer keeps a splat", function()
			t.expect(VoterField.crowdScale(1)).toBe(1)
			t.expect(VoterField.crowdScale(5)).toBe(1)
			t.expect(VoterField.crowdScale(6)).toBe(0.86)
			t.expect(VoterField.crowdScale(8)).toBe(0.86)
			t.expect(VoterField.crowdScale(9)).toBe(0.74)
			t.expect(VoterField.crowdScale(12)).toBe(0.74)
			local f = field(11)
			for _, case in { { 6, 0.86 }, { 9, 0.74 }, { 12, 0.74 } } do
				f:Sync({ ids(1, case[1]), {}, {} })
				run(f, 0.5)
				t.expect(f:Shown(1)).toBe(case[1])
				t.expect(f:Plus(1)).toBe(0)
				for _, voter in onCard(f, 1) do
					t.expect(voter.Scale).toBe(case[2])
				end
			end
			f:Sync({ ids(1, 14), {}, {} })
			t.expect(f:Count(1)).toBe(14)
			t.expect(f:Shown(1)).toBe(D.Cap - 1)
			t.expect(f:Plus(1)).toBe(3) -- 11 splats + "+3" = 14
			t.expect(f:Get(14)).toBeNil()
			f:SetMe(14)
			f:Sync({ ids(1, 14), {}, {} })
			t.expect(f:Get(14) ~= nil).toBe(true) -- the viewer, newest ballot, still shows
			t.expect(f:Shown(1)).toBe(D.Cap - 1)
			t.expect(f:Plus(1)).toBe(3)
		end)

		t.it("places a late join's voters at rest without events, and Settle spreads them", function()
			local f = field(4)
			local events = f:Sync({ ids(1, 6), {}, {} }, true)
			t.expect(#events).toBe(0)
			for _, voter in f:List() do
				t.expect(voter.Quiet).toBe(true)
				t.expect(f.Clock - voter.ArrivedAt >= 1).toBe(true)
			end
			local before = nearest(onCard(f, 1))
			f:Settle(0.5)
			t.expect(nearest(onCard(f, 1)) >= math.min(before, 2 * D.Radius * 0.86 * 0.7)).toBe(true)
			local later = f:Sync({ ids(1, 7), {}, {} })
			t.expect(#later).toBe(1)
			t.expect(later[1].Kind).toBe("Arrive")
			t.expect((f:Get(7) :: VoterField.Voter).Quiet).toBe(false)
		end)

		t.it("gives the same field for the same seed, and hops the viewer's splat (B3b)", function()
			local function play(seed: number): { number }
				local f = field(seed)
				f:Sync({ ids(1, 4), { 5 }, {} })
				run(f, 1.5)
				f:Sync({ { 1, 2 }, { 5, 3 }, { 4 } })
				run(f, 2)
				local out: { number } = {}
				for _, voter in f:List() do
					table.insert(out, math.floor(voter.X * 1000 + 0.5))
					table.insert(out, math.floor(voter.Y * 1000 + 0.5))
				end
				return out
			end
			t.expect(play(31)).toEqual(play(31))
			t.expect(play(31)).never.toEqual(play(32))
			local f = field(2)
			f:Sync({ { 9 }, {}, {} })
			run(f, 0.5)
			t.expect(f:Hop(9)).toBe(true)
			t.expect((f:Get(9) :: VoterField.Voter).HopAt :: number).toBeCloseTo(f.Clock, 1e-9)
			t.expect(f:Hop(99)).toBe(false)
		end)
	end)
end
