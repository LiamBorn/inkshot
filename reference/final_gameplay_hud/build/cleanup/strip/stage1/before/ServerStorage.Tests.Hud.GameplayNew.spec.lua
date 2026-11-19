--!strict
-- Hud/GameplayNew (2026-10-14; reference/gameplay_new/PLAN.md, reference/gameplay_new_live/CHANGES.md) — the user's
-- Figma GameplayNew HUD on the match HUD template: the parts it brought (roster per team, score pill, clock, mode,
-- player plate, gun slots 1-4, key bar, key column) and the live parts it kept (kill feed, minimap, goal line, Lobby
-- row, crosshair, banners) at 1920 x 1080; MatchHud.Screens.GameplayNew drawing a fake 5 v 5 round on a detached,
-- script-free copy (the place is only read). The template is the live StarterGui.UI.GameplayHUDScreen once it says
-- Layout = "GameplayNew", else the draft StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew (before the swap).
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked GameplayNew template is gone, and with it the
-- four cases that drew a round on it. MatchHud still requires GameplayNew (it binds only on Layout = "GameplayNew", which
-- no template has): what stays is that it binds nothing on the live HUD (or a bare screen) and its pure helpers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GameplayNew = require(MatchHudFolder.Screens.GameplayNew)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

return function(t: TestKit.Context)
	t.describe("GameplayNew", function()
		t.it("binds nothing on a template without the Figma parts: a bare screen, the live HUD", function()
			local gui = Instance.new("ScreenGui")
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Parent = gui
			t.expect(GameplayNew.new({ Gui = gui, Store = Store.new() })).toBeNil()
			gui:Destroy()
			-- (2026-10-28) the live template (Final) has none of them either
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
			t.expect(live).never.toBeNil()
			if live ~= nil and live:IsA("ScreenGui") then
				local host = Instance.new("Folder")
				local copy = ScreenCloner.CloneScreen(live, host)
				t.expect(GameplayNew.new({ Gui = copy, Store = Store.new() })).toBeNil()
				host:Destroy()
			end
		end)

		t.it("pure helpers: short mode names, team sizes, health colours, cooldown sweeps, card keys", function()
			t.expect(GameplayNew.shortMode("TeamDeathmatch", "Team Deathmatch")).toBe("TDM")
			t.expect(GameplayNew.shortMode(nil, "Capture The Flag")).toBe("CTF")
			t.expect(GameplayNew.shortMode("TurfWar", "Turf War")).toBe("TURF")
			t.expect(GameplayNew.teamSize(5, 4)).toBe("5v4")
			t.expect(GameplayNew.healthColor(1)).toEqual(Color3.fromRGB(174, 238, 34))
			t.expect(GameplayNew.healthColor(0.9)).toEqual(Color3.fromRGB(174, 238, 34))
			t.expect(GameplayNew.healthColor(0)).toEqual(Color3.fromRGB(226, 40, 66))
			t.expect(GameplayNew.sweep(0.45, 0.9)).toBeCloseTo(0.5, 1e-6)
			t.expect(GameplayNew.sweep(0, 0.9)).toBe(0)
			t.expect(GameplayNew.sweep(nil, nil)).toBe(0)
			t.expect(GameplayNew.cardKey("Ally1")).toBe("Card5")
			t.expect(GameplayNew.cardKey("Enemy5")).toBe("Card10")
		end)
	end)
end
