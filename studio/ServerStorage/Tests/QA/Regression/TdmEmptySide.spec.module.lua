--!strict
--[[
	QA-01 regression (Chat 26): a Team Deathmatch whose one side has no participants left can never
	break a tie (team splats need an enemy), so it must not sit in sudden-death overtime until the
	Overtime.MaxDuration cap (300 s) only to end in the same draw. Found live by
	QA/Integration/MatchEdges ("a match whose whole roster leaves": the match was still in overtime
	16 s after its 4 s clock ran out). Unit spec on Chat 15's fake MatchContext (Edit mode).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local TeamDeathmatchMode = require(ServerScriptService.Server.Modes.TeamDeathmatchMode)
local ModeFakes = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = TeamDeathmatchMode

-- What MatchService does when a participant leaves: out of the roster, kept for results lookups.
local function leave(fake: any, id: number)
	fake.Departed[id] = fake.Roster[id]
	fake.Roster[id] = nil
end

return function(t: TestKit.Context)
	t.describe("QA-01 Team Deathmatch with an empty side", function()
		t.it("does not start overtime on a tie when a whole team has left; the tie is a draw at time", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2)) -- 1,3 on team 1; 2,4 on team 2
			ModeFakes.kill(mode, fake, 1, 2)
			ModeFakes.kill(mode, fake, 2, 1)
			leave(fake, 2)
			leave(fake, 4)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)

		t.it("does not start overtime when every participant has left (0-0)", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			leave(fake, 1)
			leave(fake, 2)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
		end)

		t.it("ends a running sudden death at once as a draw when a whole team leaves", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			leave(fake, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil() -- team 1 still has combatant 3
			leave(fake, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Tie")
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)

		t.it("keeps the old rule while both sides are present", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			ModeFakes.kill(mode, fake, 2, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Sudden death")
		end)
	end)
end
