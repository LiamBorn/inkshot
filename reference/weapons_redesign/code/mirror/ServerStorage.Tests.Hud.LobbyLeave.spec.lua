--!strict
-- Hud/LobbyLeave (2026-10-11, user request: "Right above the Settings button on the right of the screen make a Lobby
-- button allowing the user to be able to teleport to the lobby") — the match HUD's "Lobby [L]" row model
-- (MatchHud.Models.LobbyLeave): one request at a time, the server's LeftMatch answer, timeouts.
-- (2026-10-11, user request: "The Leave - L should be instant once u pressed to be able to go to lobby not to double
-- click it") One press sends: no "Leave?" confirm step; presses never outrun the server's RequestLeaveMatch rate limit
-- (a request over it is dropped with no answer).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local LobbyLeave = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.LobbyLeave)

local function label(model: LobbyLeave.Model): { string }
	local text, tone = LobbyLeave.label(model)
	return { text, tone }
end

return function(t: TestKit.Context)
	t.describe("LobbyLeave", function()
		t.it("one press sends RequestLeaveMatch at once (no confirm step), one request at a time", function()
			t.expect((LobbyLeave :: any).ConfirmTime).toBeNil()
			local m = LobbyLeave.new()
			t.expect(label(m)).toEqual({ "Lobby", "Idle" })
			t.expect(m:Press(10, "M1", "Playing")).toEqual({ MatchId = "M1" })
			t.expect(m.Stage).toBe("Sending")
			t.expect(m.Sent).toBe(1)
			t.expect(label(m)).toEqual({ "Leaving...", "Busy" })
			t.expect(m:Press(10.2, "M1", "Playing")).toBeNil() -- one request at a time
			t.expect(m.Sent).toBe(1)
			m:Reply({ MatchId = "M1", Ok = true }, 10.3)
			t.expect(m.Stage).toBe("Left")
			t.expect(label(m)).toEqual({ "Leaving...", "Busy" })
			t.expect(m:Press(11, "M1", "Playing")).toBeNil() -- on its way to the lobby: nothing more to send
			t.expect(m.Sent).toBe(1)
			m:Step(100)
			t.expect(m.Stage).toBe("Left") -- until the HUD goes (MatchHud resets the row)
			m:Reset()
			t.expect(m.Stage).toBe("Idle")
			t.expect(label(m)).toEqual({ "Lobby", "Idle" })
			-- the next match: one press again
			t.expect(m:Press(200, "M2", "Playing")).toEqual({ MatchId = "M2" })
			t.expect(m.Sent).toBe(2)
		end)

		t.it("a refusal shows for RefusedHold: In combat for InCombat, Can't now for the rest; a press asks again", function()
			local m = LobbyLeave.new()
			m:Press(0, "M1", "Playing")
			m:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, 0.2)
			t.expect(m.Stage).toBe("Refused")
			t.expect(m.Reason).toBe("InCombat")
			t.expect(label(m)).toEqual({ "In combat", "Refused" })
			m:Step(0.2 + LobbyLeave.RefusedHold - 0.1)
			t.expect(m.Stage).toBe("Refused")
			m:Step(0.2 + LobbyLeave.RefusedHold + 0.1)
			t.expect(m.Stage).toBe("Idle")
			t.expect(label(m)).toEqual({ "Lobby", "Idle" })
			-- a press while the refusal still shows asks the server again at once (the fight may be over)
			m:Press(20, "M1", "Playing")
			m:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, 20.2)
			t.expect(m:Press(21, "M1", "Playing")).toEqual({ MatchId = "M1" })
			t.expect(m.Reason).toBeNil()
			t.expect(label(m)).toEqual({ "Leaving...", "Busy" })
			m:Reply({ MatchId = "M1", Ok = false, Reason = "MatchOver" }, 21.1)
			t.expect(label(m)).toEqual({ "Can't now", "Refused" })
			m:Step(40)
			t.expect(m:Press(40, "M1", "Playing")).toEqual({ MatchId = "M1" })
			m:Reply({ MatchId = "M1", Ok = false }, 40.1) -- no reason given
			t.expect(m.Reason).toBe("Failed")
			t.expect(label(m)).toEqual({ "Can't now", "Refused" })
			t.expect(m.Sent).toBe(4)
		end)

		t.it("never outruns the server's rate limit: no budget left reads Wait a sec and sends nothing", function()
			local limit = (Remotes :: any).RequestLeaveMatch.RateLimit
			t.expect(LobbyLeave.Burst).toBe(limit.Burst)
			t.expect(LobbyLeave.PerSecond).toBe(limit.PerSecond)
			-- the burst goes at once, then the budget is spent
			local m = LobbyLeave.new()
			for i = 1, limit.Burst do
				t.expect(m:Press(i * 0.5, "M1", "Playing")).toEqual({ MatchId = "M1" })
				m:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, i * 0.5 + 0.1)
			end
			local spentAt = limit.Burst * 0.5
			t.expect(m:Press(spentAt + 0.2, "M1", "Playing")).toBeNil()
			t.expect(m.Stage).toBe("Refused")
			t.expect(m.Reason).toBe("RateLimited")
			t.expect(label(m)).toEqual({ "Wait a sec", "Refused" })
			t.expect(m.Sent).toBe(limit.Burst)
			-- the HUD hiding does not refill it (the server's bucket is the player's)
			m:Reset()
			t.expect(m:Press(spentAt + 0.3, "M1", "Playing")).toBeNil()
			t.expect(m.Reason).toBe("RateLimited")
			-- it comes back at PerSecond (plus the Margin kept for the trip)
			local back = spentAt + (1 + LobbyLeave.Margin * limit.PerSecond) / limit.PerSecond
			t.expect(m:Press(back + 0.05, "M1", "Playing")).toEqual({ MatchId = "M1" })
			t.expect(m.Sent).toBe(limit.Burst + 1)

			-- mashing L for 60 s in a fight (a press every 0.3 s, answers 0.05-0.21 s later): it keeps asking as the
			-- budget refills, and the server's own bucket (Net's RateLimiter, same clock) never drops a request
			local clock = 0
			local server = RateLimiter.new(limit.Burst, limit.PerSecond, function(): number
				return clock
			end)
			local masher = LobbyLeave.new()
			local sent, accepted, waits = 0, 0, 0
			for i = 0, 200 do
				local now = i * 0.3
				masher:Step(now)
				local request = masher:Press(now, "M1", "Playing")
				if request ~= nil then
					sent += 1
					local trip = 0.05 + (i % 3) * 0.08
					clock = now + trip
					if server:Consume("player") then
						accepted += 1
					end
					masher:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, now + trip)
				elseif masher.Reason == "RateLimited" then
					waits += 1
				end
			end
			t.expect(sent > limit.Burst).toBe(true)
			t.expect(waits > 0).toBe(true)
			t.expect(accepted).toBe(sent)
		end)

		t.it("no request outside a running match; answers it did not ask for change nothing; a silent server times out", function()
			local over = LobbyLeave.new()
			t.expect(over:Press(0, "M1", "Results")).toBeNil()
			t.expect(over.Stage).toBe("Refused")
			t.expect(over.Reason).toBe("NoMatch")
			t.expect(label(over)).toEqual({ "Can't now", "Refused" })
			t.expect(over.Sent).toBe(0)
			local noId = LobbyLeave.new()
			t.expect(noId:Press(0, nil, "Playing")).toBeNil()
			t.expect(noId.Reason).toBe("NoMatch")
			t.expect(noId.Sent).toBe(0)
			local m = LobbyLeave.new()
			m:Reply({ MatchId = "M1", Ok = true }, 0) -- nothing was sent: ignored
			t.expect(m.Stage).toBe("Idle")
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
