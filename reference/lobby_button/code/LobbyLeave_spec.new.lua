--!strict
-- Hud/LobbyLeave (2026-10-11, user request: "Right above the Settings button on the right of the screen make a Lobby
-- button allowing the user to be able to teleport to the lobby") — the match HUD's "Lobby [L]" row model
-- (MatchHud.Models.LobbyLeave): the confirm press, one request at a time, the server's LeftMatch answer, timeouts.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyLeave = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.LobbyLeave)

local function label(model: LobbyLeave.Model): { string }
	local text, tone = LobbyLeave.label(model)
	return { text, tone }
end

return function(t: TestKit.Context)
	t.describe("LobbyLeave", function()
		t.it("the first press arms it, a second press within ConfirmTime sends RequestLeaveMatch once", function()
			local m = LobbyLeave.new()
			t.expect(label(m)).toEqual({ "Lobby", "Idle" })
			t.expect(m:Press(10, "M1", "Playing")).toBeNil()
			t.expect(m.Stage).toBe("Armed")
			t.expect(label(m)).toEqual({ "Leave?", "Armed" })
			t.expect(m:Press(11, "M1", "Playing")).toEqual({ MatchId = "M1" })
			t.expect(m.Stage).toBe("Sending")
			t.expect(m.Sent).toBe(1)
			t.expect(label(m)).toEqual({ "Leaving...", "Busy" })
			t.expect(m:Press(11.2, "M1", "Playing")).toBeNil() -- one request at a time
			t.expect(m.Sent).toBe(1)
			m:Reply({ MatchId = "M1", Ok = true }, 11.5)
			t.expect(m.Stage).toBe("Left")
			t.expect(label(m)).toEqual({ "Leaving...", "Busy" })
			t.expect(m:Press(12, "M1", "Playing")).toBeNil() -- on its way to the lobby: nothing more to send
			m:Step(100)
			t.expect(m.Stage).toBe("Left") -- until the HUD goes (MatchHud resets the row)
			m:Reset()
			t.expect(m.Stage).toBe("Idle")
			t.expect(label(m)).toEqual({ "Lobby", "Idle" })
		end)

		t.it("the confirm runs out after ConfirmTime: the next press arms again", function()
			local m = LobbyLeave.new()
			m:Press(0, "M1", "Playing")
			m:Step(LobbyLeave.ConfirmTime - 0.1)
			t.expect(m.Stage).toBe("Armed")
			m:Step(LobbyLeave.ConfirmTime + 0.01)
			t.expect(m.Stage).toBe("Idle")
			t.expect(m:Press(LobbyLeave.ConfirmTime + 0.02, "M1", "Playing")).toBeNil()
			t.expect(m.Stage).toBe("Armed")
			-- a late second press with no Step in between arms again rather than sending
			local late = LobbyLeave.new()
			late:Press(0, "M1", "Playing")
			t.expect(late:Press(LobbyLeave.ConfirmTime + 0.5, "M1", "Playing")).toBeNil()
			t.expect(late.Stage).toBe("Armed")
			t.expect(late.Sent).toBe(0)
		end)

		t.it("a refusal shows for RefusedHold: In combat for InCombat, Can't now for the rest; a press arms again", function()
			local m = LobbyLeave.new()
			m:Press(0, "M1", "Playing")
			m:Press(1, "M1", "Playing")
			m:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, 1.2)
			t.expect(m.Stage).toBe("Refused")
			t.expect(m.Reason).toBe("InCombat")
			t.expect(label(m)).toEqual({ "In combat", "Refused" })
			m:Step(1.2 + LobbyLeave.RefusedHold - 0.1)
			t.expect(m.Stage).toBe("Refused")
			m:Step(1.2 + LobbyLeave.RefusedHold + 0.1)
			t.expect(m.Stage).toBe("Idle")
			m:Press(10, "M1", "Playing")
			m:Press(10.5, "M1", "Playing")
			m:Reply({ MatchId = "M1", Ok = false, Reason = "MatchOver" }, 11)
			t.expect(label(m)).toEqual({ "Can't now", "Refused" })
			m:Press(12, "M1", "Playing")
			m:Press(12.5, "M1", "Playing")
			m:Reply({ MatchId = "M1", Ok = false }, 13) -- no reason given
			t.expect(m.Reason).toBe("Failed")
			t.expect(m:Press(13.5, "M1", "Playing")).toBeNil()
			t.expect(m.Stage).toBe("Armed")
		end)

		t.it("no request outside a running match; answers it did not ask for change nothing; a silent server times out", function()
			local over = LobbyLeave.new()
			over:Press(0, "M1", "Results")
			t.expect(over:Press(1, "M1", "Results")).toBeNil()
			t.expect(over.Stage).toBe("Refused")
			t.expect(over.Reason).toBe("NoMatch")
			local noId = LobbyLeave.new()
			noId:Press(0, nil, "Playing")
			t.expect(noId:Press(1, nil, "Playing")).toBeNil()
			t.expect(noId.Reason).toBe("NoMatch")
			local m = LobbyLeave.new()
			m:Reply({ MatchId = "M1", Ok = true }, 0) -- nothing was sent: ignored
			t.expect(m.Stage).toBe("Idle")
			m:Press(0, "M1", "Playing")
			m:Press(1, "M1", "Playing")
			m:Reply({ MatchId = "M2", Ok = true }, 1.1) -- another match's answer
			t.expect(m.Stage).toBe("Sending")
			m:Step(1 + LobbyLeave.Timeout - 0.1)
			t.expect(m.Stage).toBe("Sending")
			m:Step(1 + LobbyLeave.Timeout + 0.1)
			t.expect(m.Stage).toBe("Refused")
			t.expect(m.Reason).toBe("Timeout")
			t.expect(label(m)).toEqual({ "Can't now", "Refused" })
			m:Reply({ MatchId = "M1", Ok = true }, 20) -- too late: ignored
			t.expect(m.Stage).toBe("Refused")
		end)
	end)
end
