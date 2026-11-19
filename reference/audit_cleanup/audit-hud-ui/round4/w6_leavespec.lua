-- audit-hud-ui round 4 #36, step A: new spec Audit/Hud/LeaveBudget (own spec), run on the OLD QuitModel / LobbyLeave
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SRC = [==[--!strict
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
]==]
assert(sum(SRC) == 2930422498, "spec sum " .. sum(SRC))
assert(loadstring(SRC) ~= nil, "spec does not compile")
local hud = game.ServerStorage.Tests.Audit.Hud
assert(hud:FindFirstChild("LeaveBudget.spec") == nil, "LeaveBudget.spec already exists")
local spec = Instance.new("ModuleScript")
spec.Name = "LeaveBudget.spec"
spec.Archivable = true
spec.Source = SRC
spec.Parent = hud
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4E", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/LeaveBudget > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, string.match(tostring(run.Report), "^[^\n]*") or "?")
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR4E", table.concat(lines, "\n"))
end)
return string.format("SPEC %s %d B %d; run in 0.2 s", spec:GetFullName(), #spec.Source, sum(spec.Source))