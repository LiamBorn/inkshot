--!strict
-- Hud/VoteModel — the map vote view (RotationState.Vote): options in server order with live counts,
-- the viewer's vote (server MyVote, or the vote just sent), leaders, the countdown, lock and reveal.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local VoteModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.VoteModel)

local function vote(overrides: { [string]: any }?): any
	local base: { [string]: any } = {
		Options = {
			{ MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Votes = 3 },
			{ MapId = "SpecArena", DisplayName = "Spec Arena", Votes = 3 },
			{ MapId = "CoralDocks", DisplayName = "", Votes = 0 },
		},
		EndsAt = 110,
		MyVote = nil,
		WinnerMapId = nil,
	}
	local more: { [string]: any } = overrides or {}
	for key, value in more do
		base[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.describe("VoteModel", function()
		t.it("lists the options with counts, names and the leaders", function()
			local view = VoteModel.build(vote(), 100, nil)
			t.expect(view).never.toBeNil()
			if view == nil then
				return
			end
			t.expect(#view.Options).toBe(3)
			t.expect(view.Total).toBe(6)
			t.expect(view.Options[1].Name).toBe("Tidewater Plaza")
			t.expect(view.Options[3].Name).toBe("Coral Docks") -- no display name: the id, spaced
			t.expect(view.Options[1].Leading).toBe(true)
			t.expect(view.Options[2].Leading).toBe(true) -- ties lead together
			t.expect(view.Options[3].Leading).toBe(false)
			t.expect(view.Phase).toBe("Open")
			t.expect(view.SecondsLeft).toBe(10)
			t.expect(VoteModel.build(vote(), 100.2, nil) and (VoteModel.build(vote(), 100.2, nil) :: any).SecondsLeft).toBe(10)
			t.expect((VoteModel.build(vote(), 109.01, nil) :: any).SecondsLeft).toBe(1)
		end)

		t.it("marks the viewer's vote: the server's, or the one just sent until the server answers", function()
			local confirmed = VoteModel.build(vote({ MyVote = "SpecArena" }), 100, nil) :: any
			t.expect(confirmed.MyVote).toBe("SpecArena")
			t.expect(confirmed.Options[2].Mine).toBe(true)
			local pending = VoteModel.build(vote(), 100, "CoralDocks") :: any
			t.expect(pending.MyVote).toBe("CoralDocks")
			t.expect(pending.Options[3].Mine).toBe(true)
			local invalid = VoteModel.build(vote(), 100, "Nowhere") :: any
			t.expect(invalid.MyVote).toBeNil()
			t.expect(VoteModel.canVote(confirmed, "TidewaterPlaza")).toBe(true)
			t.expect(VoteModel.canVote(confirmed, "SpecArena")).toBe(false) -- already the vote
			t.expect(VoteModel.canVote(confirmed, "Nowhere")).toBe(false)
		end)

		t.it("locks at zero and reveals the winner (pending votes no longer count)", function()
			local locked = VoteModel.build(vote(), 110.5, nil) :: any
			t.expect(locked.Phase).toBe("Locked")
			t.expect(locked.SecondsLeft).toBe(0)
			t.expect(VoteModel.canVote(locked, "CoralDocks")).toBe(false)
			local revealed = VoteModel.build(vote({ WinnerMapId = "SpecArena", MyVote = "TidewaterPlaza" }), 111, "CoralDocks") :: any
			t.expect(revealed.Phase).toBe("Revealed")
			t.expect(revealed.WinnerMapId).toBe("SpecArena")
			t.expect(revealed.Options[2].Winner).toBe(true)
			t.expect(revealed.MyVote).toBe("TidewaterPlaza")
			t.expect(VoteModel.canVote(revealed, "CoralDocks")).toBe(false)
		end)

		t.it("ignores bad options, keeps at most six and needs a vote", function()
			t.expect(VoteModel.build(nil, 0, nil)).toBeNil()
			local options: { any } = {}
			for index = 1, 8 do
				table.insert(options, { MapId = "Map" .. index, DisplayName = "Map " .. index, Votes = index })
			end
			table.insert(options, 2, { MapId = "", Votes = 4 })
			table.insert(options, 3, { MapId = "Odd", Votes = 0 / 0 })
			local view = VoteModel.build({ Options = options, EndsAt = 5 }, 0, nil) :: any
			t.expect(#view.Options).toBe(VoteModel.MAX_OPTIONS)
			t.expect(view.Options[2].MapId).toBe("Odd")
			t.expect(view.Options[2].Votes).toBe(0)
		end)
	end)
end
