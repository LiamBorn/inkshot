--!strict
-- Hud/HudText — the GameplayHUDScreen's pure helpers: which clock the timer counts down (the rotation's
-- RoundEndsAt, else the match clock; 0 once the round ended), the goal text, the slot weapons before and
-- after Chat 32's slot attributes, the health colours and the key caps per device.
-- (2026-10-10, gun inspect) The Inspect key cap: V, the d-pad's down on a pad, none on touch.
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) The new HUD's caps: Emote B / the d-pad's down, Slide
-- C / LB, Melee F / the right stick click, the Special 4 / Y; Reload, Settings, Score-Board and Lobby unchanged.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local GameplayScreen = require(UIController.MatchHud.Screens.GameplayScreen)
local KeyHints = require(UIController.MatchHud.KeyHints)
local Store = require(UIController.MatchHud.Store)
local TimerModel = require(UIController.ViewModels.TimerModel)

local ATTR = Keys.CombatantAttributes
local MATCH = Keys.MatchAttributes

return function(t: TestKit.Context)
	t.describe("timer", function()
		t.it("counts the rotation round down, else the match clock, and shows 0:00 after the end", function()
			local store = Store.new()
			t.expect(GameplayScreen.remaining(store, 100)).toBeNil()
			store:SetMatchAttribute(MATCH.MatchPhase, "Playing")
			store:SetMatchAttribute(MATCH.MatchEndsAt, 225.2)
			t.expect(GameplayScreen.remaining(store, 100)).toBeCloseTo(125.2, 1e-9)
			t.expect(TimerModel.format(GameplayScreen.remaining(store, 100) :: number)).toBe("2:06")
			store:OnRotation({ Phase = "Round", MapId = "M", ModeId = "TeamDeathmatch", RoundEndsAt = 700, Deployed = true }, 0)
			t.expect(GameplayScreen.remaining(store, 100)).toBe(600)
			t.expect(TimerModel.format(600)).toBe("10:00")
			store:OnRotation({ Phase = "Results", MapId = "M", ModeId = "TeamDeathmatch", Deployed = true }, 0)
			t.expect(GameplayScreen.remaining(store, 100)).toBeCloseTo(125.2, 1e-9) -- back to the match clock
			store:SetMatchAttribute(MATCH.MatchPhase, "Ended")
			t.expect(GameplayScreen.remaining(store, 100)).toBe(0)
			store:SetMatchAttribute(MATCH.MatchPhase, "Playing")
			t.expect(GameplayScreen.remaining(store, 300)).toBe(0) -- never negative
		end)
	end)

	t.describe("goal", function()
		t.it("uses the replicated score limit, else the rotation's mode settings", function()
			t.expect(GameplayScreen.goalText("TeamDeathmatch", nil)).toBe("First to 100!")
			t.expect(GameplayScreen.goalText("CaptureTheFlag", nil)).toBe("First to 10!")
			t.expect(GameplayScreen.goalText("TeamDeathmatch", 30)).toBe("First to 30!")
			t.expect(GameplayScreen.goalText("TeamDeathmatch", 1500)).toBe("First to 1,500!")
			t.expect(GameplayScreen.goalText("TurfWar", nil)).toBeNil()
			t.expect(GameplayScreen.goalText(nil, nil)).toBeNil()
		end)
	end)

	t.describe("slots", function()
		t.it("reads the wave H slot attributes, else the primary weapon and the sub weapon", function()
			local store = Store.new()
			store:ApplyAttribute(1, ATTR.WeaponId, "InkRPG")
			store:ApplyAttribute(1, ATTR.SubWeaponId, "InkGrenade")
			local entry = store:Get(1) :: Store.Combatant
			t.expect(GameplayScreen.slotWeapon(entry, 1)).toBe("InkRPG")
			t.expect(GameplayScreen.slotWeapon(entry, 2)).toBeNil()
			t.expect(GameplayScreen.slotWeapon(entry, 3)).toBe("InkGrenade")
			store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkAK")
			store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
			t.expect(GameplayScreen.slotWeapon(entry, 1)).toBe("InkAK")
			t.expect(GameplayScreen.slotWeapon(entry, 2)).toBe("InkPistol")
			t.expect(GameplayScreen.slotWeapon(entry, 3)).toBeNil() -- slots exist: utility is empty
		end)
	end)

	t.describe("health and keys", function()
		t.it("colours health green -> yellow -> red", function()
			local full = GameplayScreen.healthColor(1)
			local half = GameplayScreen.healthColor(0.5)
			local low = GameplayScreen.healthColor(0.1)
			t.expect(full.G).toBeGreaterThan(full.R)
			t.expect(half.R).toBeGreaterThan(0.9)
			t.expect(low.R).toBeGreaterThan(low.G)
		end)

		t.it("names the keys per device (WAVE_H §4.8 fallbacks for unbound actions, none on touch)", function()
			t.expect(KeyHints.text("Settings", "KeyboardMouse")).toBe("K")
			t.expect(KeyHints.text("Settings", "Gamepad")).toBe("MENU")
			if not KeyHints.isBound("Reload") then
				t.expect(KeyHints.text("Reload", "KeyboardMouse")).toBe("R")
				t.expect(KeyHints.text("Reload", "Gamepad")).toBe("X")
			end
			t.expect(KeyHints.text("Map", "KeyboardMouse") ~= "").toBe(true)
			t.expect(KeyHints.text("Map", "Touch")).toBe("")
			t.expect(KeyHints.text("Jump", "Touch")).toBe("")
			t.expect(KeyHints.text("Nothing", "KeyboardMouse")).toBe("")
		end)

		-- (2026-10-10, gun inspect) the "Inspect [V]" row under Settings reads the Inspect action's binding (InputConfig:
		-- V, d-pad down); touch shows no key cap (MobileController's INSPECT button). No WAVE_H-style fallback: before
		-- the action is bound there is no key, so the row stays hidden instead of naming a key that does nothing.
		local inspectCase = if KeyHints.isBound("Inspect") then t.it else t.skip
		inspectCase("(gun inspect) names the Inspect key: V, the d-pad's down on a pad, none on touch", function()
			t.expect(KeyHints.text("Inspect", "KeyboardMouse")).toBe("V")
			local down = Glyphs.ForKeyCode(Enum.KeyCode.DPadDown) :: Glyphs.Glyph
			t.expect(KeyHints.text("Inspect", "Gamepad")).toBe(down.Text)
			t.expect(KeyHints.text("Inspect", "Touch")).toBe("")
		end)

		-- (2026-10-14, GameplayNew; PLAN.md §5) every key cap of the new HUD per device (pad glyphs in the Xbox style
		-- Catalog falls back to without a pad; RS / R3 is the right stick click)
		local newCase = if InputConfig.GameplayNew == true then t.it else t.skip
		newCase("(GameplayNew) names the new HUD's keys: B / C / F / X (4) on the keyboard, d-pad down / LB / R3 / Y on a pad", function()
			local function pad(keyCode: Enum.KeyCode): string
				return (Glyphs.ForKeyCode(keyCode) :: Glyphs.Glyph).Text
			end
			local rows = {
				{ "Emote", "B", pad(Enum.KeyCode.DPadDown) },
				{ "Slide", "C", pad(Enum.KeyCode.ButtonL1) },
				{ "Melee", "F", pad(Enum.KeyCode.ButtonR3) },
				{ "Special", if InputConfig.HudNew == true then "X" else "4", pad(Enum.KeyCode.ButtonY) }, -- (2026-10-16) X
				{ "Reload", "R", pad(Enum.KeyCode.ButtonX) },
				{ "Inspect", "V", pad(Enum.KeyCode.DPadDown) },
				{ "Settings", "K", "MENU" },
				{ "Scoreboard", "TAB", "" },
				{ "Board", "TAB", "" },
				{ "Lobby", "L", "" },
			}
			for _, row in rows do
				local action, keyboard, gamepad = row[1], row[2], row[3]
				t.expect(action .. " " .. KeyHints.text(action, "KeyboardMouse")).toBe(action .. " " .. keyboard)
				t.expect(action .. " " .. KeyHints.text(action, "Gamepad")).toBe(action .. " " .. gamepad)
				t.expect(KeyHints.text(action, "Touch")).toBe("")
			end
			t.expect(pad(Enum.KeyCode.ButtonL1)).toBe("LB")
			t.expect(pad(Enum.KeyCode.ButtonY)).toBe("Y")
			-- Q works for the Special too; F is the melee's now. (2026-10-16, GameplayHUDNew D8) X alone; 4 / Q on the rollback
			local special = Glyphs.All("Special", "KeyboardMouse")
			t.expect(#special).toBe(if InputConfig.HudNew == true then 1 else 2)
			t.expect(special[#special].Text).toBe(if InputConfig.HudNew == true then "X" else "Q")
			for _, glyph in special do
				t.expect(glyph.Text ~= "F").toBe(true)
			end
		end)

		t.it("(gun inspect) shows no Inspect key on touch, and none anywhere before the action is bound", function()
			t.expect(KeyHints.text("Inspect", "Touch")).toBe("")
			if not KeyHints.isBound("Inspect") then
				t.expect(KeyHints.text("Inspect", "KeyboardMouse")).toBe("")
				t.expect(KeyHints.text("Inspect", "Gamepad")).toBe("")
			end
		end)
	end)
end
