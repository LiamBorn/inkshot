--!strict
--[[
	MatchEnd/MatchServerLobbyKey (2026-11-06, live audit #2 round 2; reference/live_audit_2026-11-06/fixes/lobby_button/
	CHANGES.md "Round 2") The HUD's own leave (L, the Lobby hint's click / tap: MatchHud:PressLobby) once the match is over
	on a live match server: RequestLeaveMatch is refused then (MatchOver; the row does not even send it), so L did nothing.
	It now goes where the show's LOBBY goes (MatchTripController:LeaveAfterMatch). Pins:
	  * MatchTripController.hudLeaveRoute: Ended / Results / Resetting on a Duel without the lobby's keys -> "Leave"; with
	    RETURNING TO LOBBY up -> "Done"; an arcade vote server -> "Leave"; a live match, the wait before a match (Lobby /
	    Waiting), a lobby server, Studio's trip (the lobby's keys), off -> nil (the press goes on as before)
	  * the press (_leaveAfterMatch with stand-in effects): one RequestMapVote "Lobby" + the cover on a Duel; nothing on
	    "Done" (taken, nothing sent); nothing taken during a live match
	  * MatchHud.leaveAfterMatch: live presses only; the hook's answer; a throwing hook is not taken
	  * wiring: PressLobby asks it first (before the HUD-shown gate, so L works over the round-end show), then the row's
	    RequestLeaveMatch exactly as before; L (after the death screen's LOBBY) and the Lobby hint both reach PressLobby;
	    the live match's rules are unchanged (QuitModel: Results is not quittable, Playing is)
	(2026-11-10, weapon inspect D2; reference/weapon_inspect/build/hud/CHANGES.md) L goes through MatchHud:PressLobbyKey:
	on any row but the Inspect pill's it presses exactly as before (the death screen's LOBBY, else PressLobby); beside the
	Inspect pill it no longer leaves a running match and only asks leaveAfterMatch (Hud/InspectPill has the presses).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchTripController = require(Controllers.MatchTripController) :: any
local MatchHud = require(Controllers.UIController.MatchHud) :: any
local QuitModel = require(Controllers.UIController.Menus.Model.QuitModel)

-- A live Duel match server's client in the show (Results; no vote, LobbyController off); `overrides` change it.
local function view(overrides: { [string]: any }?): any
	local v: { [string]: any } = {
		Enabled = true,
		MatchServer = true,
		VoteServer = false,
		InMatch = true,
		MatchOver = true,
		ReturnShown = false,
		LobbyKeys = false,
		AfterMatch = true,
	}
	for key, value in overrides or {} do
		v[key] = value
	end
	return v
end

-- One press through _leaveAfterMatch with stand-in effects: (taken, the requests sent, covers shown).
local function press(v: any): (boolean, { any }, number)
	local fired: { any } = {}
	local shown = 0
	local taken = MatchTripController._leaveAfterMatch({
		View = function(): any
			return v
		end,
		Fire = function(name: string, payload: any)
			table.insert(fired, { Name = name, Payload = payload })
		end,
		Show = function()
			shown += 1
		end,
	})
	return taken, fired, shown
end

-- Runs `body` with MatchTripController.LeaveRetry = 0 (every press may send), always restoring it.
local function anyPress(body: () -> ())
	local saved = MatchTripController.LeaveRetry
	MatchTripController.LeaveRetry = 0
	local ok, problem = pcall(body)
	MatchTripController.LeaveRetry = saved
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("L after the match on a match server: MatchTripController", function()
		t.it("hudLeaveRoute: after the match on a Duel -> Leave (Done under the cover); otherwise not taken", function()
			t.expect(MatchTripController.hudLeaveRoute(view())).toBe("Leave")
			t.expect(MatchTripController.hudLeaveRoute(view({ ReturnShown = true }))).toBe("Done")
			-- an arcade vote server: the vote's own leave, as its LOBBY
			t.expect(MatchTripController.hudLeaveRoute(view({ VoteServer = true }))).toBe("Leave")
			t.expect(MatchTripController.hudLeaveRoute(view({ VoteServer = true, ReturnShown = true }))).toBe("Done")
			-- a live match: RequestLeaveMatch and its lock, as before
			t.expect(MatchTripController.hudLeaveRoute(view({ MatchOver = false, AfterMatch = false }))).toBeNil()
			-- the wait before a match (Lobby / Waiting: over, but no match has ended here)
			t.expect(MatchTripController.hudLeaveRoute(view({ AfterMatch = false }))).toBeNil()
			local unknown = view()
			unknown.AfterMatch = nil -- an older view without the field: never taken
			t.expect(MatchTripController.hudLeaveRoute(unknown)).toBeNil()
			-- Studio's trip (LobbyController runs) and a lobby server: unchanged, even under a return cover
			t.expect(MatchTripController.hudLeaveRoute(view({ LobbyKeys = true }))).toBeNil()
			t.expect(MatchTripController.hudLeaveRoute(view({ LobbyKeys = true, ReturnShown = true }))).toBeNil()
			t.expect(MatchTripController.hudLeaveRoute(view({ MatchServer = false }))).toBeNil()
			t.expect(MatchTripController.hudLeaveRoute(view({ MatchServer = false, ReturnShown = true }))).toBeNil()
			-- off, or not this client's match
			t.expect(MatchTripController.hudLeaveRoute(view({ Enabled = false }))).toBeNil()
			t.expect(MatchTripController.hudLeaveRoute(view({ InMatch = false }))).toBeNil()
			-- the view itself is never changed
			local v = view({ ReturnShown = true })
			MatchTripController.hudLeaveRoute(v)
			t.expect(v.ReturnShown).toBe(true)
		end)

		t.it("the press: a Duel sends RequestMapVote Lobby and covers; Done takes it and sends nothing; a live match is not taken", function()
			anyPress(function()
				local taken, fired, shown = press(view())
				t.expect(taken).toBe(true)
				t.expect(fired).toEqual({ { Name = "RequestMapVote", Payload = { OptionId = "Lobby" } } })
				t.expect(shown).toBe(1)
				taken, fired, shown = press(view({ ReturnShown = true }))
				t.expect(taken).toBe(true)
				t.expect(#fired).toBe(0)
				t.expect(shown).toBe(0)
				-- a vote server: the request; the cover waits for the server's Leave
				taken, fired, shown = press(view({ VoteServer = true }))
				t.expect(taken).toBe(true)
				t.expect(#fired).toBe(1)
				t.expect(shown).toBe(0)
				for _, v in { view({ MatchOver = false, AfterMatch = false }), view({ AfterMatch = false }), view({ LobbyKeys = true }), view({ MatchServer = false }) } do
					taken, fired, shown = press(v)
					t.expect(taken).toBe(false)
					t.expect(#fired).toBe(0)
					t.expect(shown).toBe(0)
				end
			end)
		end)

		t.it("Edit (a lobby: no ServerRole): not taken; Inspect reports it", function()
			t.expect(MatchTripController:LeaveAfterMatch()).toBe(false)
			t.expect(MatchTripController:Inspect().HudLeaveRoute).toBeNil()
		end)
	end)

	t.describe("L after the match on a match server: MatchHud", function()
		t.it("leaveAfterMatch: live presses only; the trip's answer; a throwing trip is not taken", function()
			local calls = 0
			local function yes(): boolean
				calls += 1
				return true
			end
			t.expect(MatchHud.leaveAfterMatch("Live", yes)).toBe(true)
			t.expect(calls).toBe(1)
			t.expect(MatchHud.leaveAfterMatch("Live", function(): boolean
				return false
			end)).toBe(false)
			t.expect(MatchHud.leaveAfterMatch("Live", function(): boolean
				error("broken", 0)
			end)).toBe(false)
			-- a preview (DevBridge scenes, specs) never asks
			t.expect(MatchHud.leaveAfterMatch("Preview", yes)).toBe(false)
			t.expect(MatchHud.leaveAfterMatch(nil, yes)).toBe(false)
			t.expect(calls).toBe(1)
			-- no hook: MatchTripController itself (Edit: a lobby, so not taken)
			t.expect(MatchHud.leaveAfterMatch("Live", nil)).toBe(false)
		end)

		t.it("wiring: PressLobby asks first, then the row's RequestLeaveMatch as before; L and the Lobby hint reach it", function()
			local hud = (Controllers.UIController.MatchHud :: any).Source :: string
			local head = string.find(hud, "function MatchHud.PressLobby(self: MatchHud): boolean\n\t-- (2026-11-06, live audit #2 round 2) after the match on a match server: leave like the show's LOBBY (any screen)\n\tif MatchHud.leaveAfterMatch(self._sourceKind, self._options.LeaveAfterMatch) then\n\t\tremember(self, \"lobby:afterMatch\")\n\t\treturn true\n\tend\n\tif self._wanted[SCREENS.GameplayHUDScreen] ~= true", 1, true)
			t.expect(head).never.toBeNil()
			local send = string.find(hud, "local ok, err = pcall(net.Fire, \"RequestLeaveMatch\", request)", head :: number, true)
			t.expect(send).never.toBeNil() -- the live match's own request, unchanged, after the check
			-- (2026-11-10, weapon inspect D2) L goes through :PressLobbyKey: any row but the Inspect pill's presses exactly as
			-- before (the death screen's LOBBY first, else :PressLobby); beside the Inspect pill only the leave after the match
			t.expect(string.find(hud, "if self._sourceKind == \"Live\" then\n\t\t\t\tself:PressLobbyKey()", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "function MatchHud.PressLobbyKey(self: MatchHud): boolean\n\tif self:LastPill() ~= \"Inspect\" then\n\t\tif not self:PressDeathLobby() then\n\t\t\treturn self:PressLobby()\n\t\tend\n\t\treturn true\n\tend\n\tif self:PressDeathLobby() then\n\t\treturn true\n\tend\n\tif MatchHud.leaveAfterMatch(self._sourceKind, self._options.LeaveAfterMatch) then\n\t\tremember(self, \"lobby:afterMatch\")\n\t\treturn true\n\tend\n\treturn false\nend", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "actions.Lobby = function()\n\t\tself:PressLobby()", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "optionalModule((script.Parent :: Instance).Parent :: Instance, { \"MatchTripController\" })", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "return trip:LeaveAfterMatch()", 1, true)).never.toBeNil()
			-- the live match's rules are unchanged: Results is not quittable (hence this), Playing is
			t.expect(QuitModel.canQuit("Results")).toBe(false)
			t.expect(QuitModel.canQuit("Ended")).toBe(false)
			t.expect(QuitModel.canQuit("Playing")).toBe(true)
		end)
	end)
end
