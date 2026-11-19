--!strict
-- Audit/Hud/HudLifecycle (2026-11-12, audit client_ui_hud #2 #14 #59): the match HUD's state starts over per match.
--   * #2: a screen or hook that errors 5 times is switched off for the rest of THAT match only (the count was never reset).
--   * #14: a new MatchId drops the Store entries whose record went before it (ids are never reused: every bot and leaver
--     of the session stayed), and EnemyBars:Reset forgets its per-combatant memory.
--   * #59: SetMatchAttribute reports PhaseEndsAt / MatchEndsAt changes like the other match attributes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local EnemyBars = require(MatchHudFolder.Screens.EnemyBars)
local MatchHud = require(MatchHudFolder)
local Store = require(MatchHudFolder.Store)

local ATTR = Keys.CombatantAttributes
local MATCH = Keys.MatchAttributes

return function(t: TestKit.Context)
	t.describe("per-match error budget (audit client_ui_hud#2)", function()
		t.it("gives a failing hook its 5 tries back when a new match starts", function()
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			local calls = 0
			;(hud :: any)._screens.Gameplay = {
				OnRefused = function()
					calls += 1
					error("audit 2")
				end,
				Reset = function() end,
				Destroy = function() end,
			}
			for _ = 1, 8 do
				MatchHud._gameplayCall(hud, "OnRefused", 0)
			end
			t.expect(calls).toBe(5) -- switched off after 5 errors
			local match = folder:FindFirstChild("Match") :: Folder
			match:SetAttribute(MATCH.MatchId, "audit-m2")
			task.wait() -- attribute signals may be deferred
			hud:Step(1 / 60) -- noteMatch: a new match
			MatchHud._gameplayCall(hud, "OnRefused", 0)
			t.expect(calls).toBe(6) -- tried again in the new match
			;(hud :: any)._screens.Gameplay = nil
			hud:Destroy()
			root:Destroy()
		end)
	end)

	t.describe("a new match starts the roster over (audit client_ui_hud#14)", function()
		t.it("drops the old match's leavers from the Store, keeps them within a match", function()
			local store = Store.new()
			store:SetMatchAttribute(MATCH.MatchId, "m1")
			store:ApplyAttribute(5, ATTR.DisplayName, "Kelp")
			store:ApplyAttribute(6, ATTR.DisplayName, "Bot")
			store:MarkRemoved(6)
			t.expect(store:Name(6)).toBe("Bot") -- a leaver is still named within its match
			local roster = store.RosterVersion
			store:SetMatchAttribute(MATCH.MatchId, nil) -- between matches: nothing pruned yet
			t.expect(store:Get(6)).never.toBeNil()
			store:SetMatchAttribute(MATCH.MatchId, "m2")
			t.expect(store:Get(6)).toBeNil()
			t.expect(store:Get(5)).never.toBeNil()
			t.expect(store.RosterVersion > roster).toBe(true)
		end)

		t.it("EnemyBars:Reset forgets every combatant's hurt / aim memory", function()
			local bars = EnemyBars.new({ Store = Store.new() } :: any)
			bars:OnHit(9, 1)
			t.expect((bars :: any)._hurtAt[9]).toBe(1)
			bars:Reset()
			t.expect((bars :: any)._hurtAt[9]).toBeNil()
			t.expect(next((bars :: any)._rayAt)).toBeNil()
		end)
	end)

	t.describe("match end times are changes (audit client_ui_hud#59)", function()
		t.it("SetMatchAttribute reports a new PhaseEndsAt / MatchEndsAt, not a repeat", function()
			local store = Store.new()
			t.expect(store:SetMatchAttribute(MATCH.PhaseEndsAt, 100)).toBe(true)
			t.expect(store:SetMatchAttribute(MATCH.PhaseEndsAt, 100)).toBe(false)
			t.expect(store:SetMatchAttribute(MATCH.MatchEndsAt, 200)).toBe(true)
			t.expect(store:SetMatchAttribute(MATCH.MatchEndsAt, 200)).toBe(false)
			t.expect(store.Match.PhaseEndsAt).toBe(100)
			t.expect(store.Match.MatchEndsAt).toBe(200)
		end)
	end)
end
