--!strict
--[[
	Audit/Gameplay/MatchTripReturnGiveUp (audit 2026-11-12, client_gameplay#1, audit fix 5; reference/audit_cleanup/
	audit-gameplay/CHANGES.md) A trip back to the lobby that never came. RETURNING TO LOBBY gives up ReturnGiveUp s after it
	showed; before the fix ReturnShown stayed true, so the LOBBY button sent nothing (leaveRoute nil) and L was swallowed
	(hudLeaveRoute "Done") for the rest of the session. Pins:
	  * the give-up clears ReturnShown / ReturnShownAt / LeaveAsked and marks ReturnGaveUp (Inspect shows it)
	  * afterwards the LOBBY button asks again (one RequestMapVote "Lobby" + the cover) and L takes the same way ("Leave")
	  * the HUD's notification pill gets ReturnFailedText once (UIController:ShowCallout "Toast"); a throwing HUD is harmless
	  * a return still within its time, or during the Studio trip, is left alone
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchTripController = require(Controllers.MatchTripController) :: any

-- What leaveView() builds on a live Duel match server's client in the show (Results; no vote, LobbyController off),
-- with the module's own ReturnShown.
local function view(state: any): any
	return {
		Enabled = true,
		MatchServer = true,
		VoteServer = false,
		InMatch = true,
		MatchOver = true,
		ReturnShown = state.ReturnShown,
		LobbyKeys = false,
		AfterMatch = true,
	}
end

-- Runs body(state, notices) with a stand-in HUD and LeaveRetry 0, always restoring the module's state.
local function withState(body: (state: any, notices: { any }) -> ())
	local state = MatchTripController._state
	local saved = table.clone(state)
	saved.Log = table.clone(state.Log)
	local savedUi = MatchTripController._noticeUi
	local savedRetry = MatchTripController.LeaveRetry
	local notices: { any } = {}
	MatchTripController._noticeUi = {
		ShowCallout = function(_self: any, kind: string, data: any)
			table.insert(notices, { Kind = kind, Data = data })
		end,
	}
	MatchTripController.LeaveRetry = 0
	local ok, problem = pcall(body, state, notices)
	table.clear(state)
	for key, value in saved do
		state[key] = value
	end
	MatchTripController._noticeUi = savedUi
	MatchTripController.LeaveRetry = savedRetry
	if not ok then
		error(problem, 0)
	end
end

-- RETURNING TO LOBBY showed `ago` s ago, the leave asked just now, no Studio trip.
local function returnShown(state: any, ago: number)
	state.ReturnShown = true
	state.ReturnShownAt = os.clock() - ago
	state.Trip = nil
	state.LeaveAsked = os.clock()
	state.ReturnGaveUp = false
end

return function(t: TestKit.Context)
	t.describe("Audit: a trip back to the lobby that never came (client_gameplay#1)", function()
		t.it("the give-up clears the return, so the LOBBY button and L ask again", function()
			withState(function(state, notices)
				returnShown(state, MatchTripController.ReturnGiveUp + 1)
				-- the stuck state the audit found: LOBBY sends nothing, L is swallowed
				t.expect(MatchTripController.leaveRoute(view(state))).toBe(nil)
				t.expect(MatchTripController.hudLeaveRoute(view(state))).toBe("Done")

				MatchTripController._checkReturnGiveUp(os.clock())
				t.expect(state.ReturnShown).toBe(false)
				t.expect(state.ReturnShownAt).toBe(nil)
				t.expect(state.LeaveAsked).toBe(nil)
				t.expect(state.ReturnGaveUp).toBe(true)
				t.expect(MatchTripController:Inspect().ReturnGaveUp).toBe(true)

				-- the LOBBY button: one RequestMapVote "Lobby" and the cover again
				local fired: { any } = {}
				local shown = 0
				local taken = MatchTripController._leaveNow({
					View = function(): any
						return view(state)
					end,
					Fire = function(name: string, payload: any)
						table.insert(fired, { Name = name, Payload = payload })
					end,
					Show = function()
						shown += 1
					end,
				})
				t.expect(taken).toBe(true)
				t.expect(#fired).toBe(1)
				t.expect(fired[1].Name).toBe("RequestMapVote")
				t.expect(fired[1].Payload.OptionId).toBe(MatchTripController.LeaveOption)
				t.expect(shown).toBe(1)
				-- L takes the same way (not "Done")
				t.expect(MatchTripController.hudLeaveRoute(view(state))).toBe("Leave")
			end)
		end)

		t.it("the HUD's notification pill says so once; a throwing HUD is harmless", function()
			withState(function(state, notices)
				returnShown(state, MatchTripController.ReturnGiveUp + 1)
				MatchTripController._checkReturnGiveUp(os.clock())
				MatchTripController._checkReturnGiveUp(os.clock()) -- nothing more: the return is cleared
				t.expect(#notices).toBe(1)
				t.expect(notices[1].Kind).toBe("Toast")
				t.expect(notices[1].Data.Text).toBe(MatchTripController.ReturnFailedText)
				t.expect(type(MatchTripController.ReturnFailedText) == "string" and #MatchTripController.ReturnFailedText > 0).toBe(true)

				MatchTripController._noticeUi = {
					ShowCallout = function()
						error("HUD gone")
					end,
				}
				returnShown(state, MatchTripController.ReturnGiveUp + 1)
				local ok = pcall(MatchTripController._checkReturnGiveUp, os.clock())
				t.expect(ok).toBe(true)
				t.expect(state.ReturnShown).toBe(false)
			end)
		end)

		t.it("a return still within its time, or during the Studio trip, is left alone", function()
			withState(function(state, notices)
				returnShown(state, 1)
				MatchTripController._checkReturnGiveUp(os.clock())
				t.expect(state.ReturnShown).toBe(true)
				t.expect(state.ReturnShownAt ~= nil).toBe(true)
				t.expect(MatchTripController.hudLeaveRoute(view(state))).toBe("Done")

				returnShown(state, MatchTripController.ReturnGiveUp + 5)
				state.Trip = "Return"
				MatchTripController._checkReturnGiveUp(os.clock())
				t.expect(state.ReturnShown).toBe(true)
				t.expect(#notices).toBe(0)
			end)
		end)
	end)
end
