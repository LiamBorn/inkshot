--!strict
-- Audit/Hud/LeaveBudget (2026-11-13, audit client_ui_hud#36): the client's copy of the server's RequestLeaveMatch rate
-- budget has ONE owner, Menus/Model/QuitModel (its numbers read from the Remotes declaration; its rules budgetAt /
-- trySpend / refund), used by both LOBBY buttons: the Settings screen's (QuitModel's leave) and the match HUD's / death
-- screen's row (MatchHud/Models/LobbyLeave). Each button keeps its own Tokens, as before (no behaviour change).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local QuitModel = require(UIController.Menus.Model.QuitModel)
local LobbyLeave = require(UIController.MatchHud.Models.LobbyLeave)

return function(t: TestKit.Context)
	t.describe("one RequestLeaveMatch budget (audit client_ui_hud#36)", function()
		t.it("LobbyLeave's numbers are QuitModel's, read from the Remotes declaration", function()
			local limit = (Remotes :: any).RequestLeaveMatch.RateLimit
			t.expect(QuitModel.Burst).toBe(limit.Burst)
			t.expect(QuitModel.PerSecond).toBe(limit.PerSecond)
			t.expect(LobbyLeave.Burst).toBe(QuitModel.Burst)
			t.expect(LobbyLeave.PerSecond).toBe(QuitModel.PerSecond)
			t.expect(LobbyLeave.Margin).toBe(QuitModel.RateMargin)
		end)

		t.it("budgetAt / trySpend / refund are the bucket's rules", function()
			local q: any = QuitModel
			local budget: any = { Tokens = QuitModel.Burst, TokensAt = nil }
			t.expect(q.budgetAt(budget, 0)).toBe(QuitModel.Burst)
			t.expect(q.trySpend(budget, 0)).toBe(true) -- a full bucket takes one at once
			t.expect(budget.Tokens).toBe(QuitModel.Burst - 1)
			t.expect(budget.TokensAt).toBe(0)
			-- the next one only once the tokens cover a request plus the margin's refill
			local need = 1 + QuitModel.RateMargin * QuitModel.PerSecond
			local ready = math.max(0, need - budget.Tokens) / QuitModel.PerSecond
			if ready > 0.05 then
				t.expect(q.trySpend(budget, ready - 0.05)).toBe(false)
				t.expect(budget.TokensAt).toBe(0) -- a refused spend leaves the bucket alone
			end
			t.expect(q.trySpend(budget, ready + 0.01)).toBe(true)
			local left = budget.Tokens
			q.refund(budget) -- a request that never left: its place comes back
			t.expect(budget.Tokens).toBeCloseTo(left + 1, 1e-9)
			t.expect(q.budgetAt(budget, 1e6)).toBe(QuitModel.Burst) -- never above Burst
		end)

		t.it("both LOBBY buttons answer a player who keeps pressing the same way (each its own bucket)", function()
			local row = LobbyLeave.new()
			local button = QuitModel.newLeave()
			local sends = 0
			for _, now in { 0, 0.3, 0.6, 0.9, 1.4, 2, 3.5, 5.2, 5.6, 9 } do
				local sent = row:Press(now, "M1", "Playing") ~= nil
				local pressed = QuitModel.pressLeave(button, now) == "Send"
				t.expect(tostring(now) .. " " .. tostring(sent)).toBe(tostring(now) .. " " .. tostring(pressed))
				t.expect(row.Tokens).toBeCloseTo(button.Tokens, 1e-9)
				if sent then
					sends += 1
					row:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, now + 0.05)
				end
				if pressed then
					QuitModel.replyLeave(button, false, "InCombat", now + 0.05)
				end
			end
			t.expect(sends).toBe(row.Sent)
			t.expect(button.Sent).toBe(row.Sent)
			t.expect(sends < 10).toBe(true) -- the budget refused some presses on both
		end)
	end)
end
