import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)
rep("""-- (2026-10-10, gun inspect) The Inspect key cap: V, the d-pad's down on a pad, none on touch.
""", """-- (2026-10-10, gun inspect) The Inspect key cap: V, the d-pad's down on a pad, none on touch.
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) The new HUD's caps: Emote B / the d-pad's down, Slide
-- C / LB, Melee F / the right stick click, the Special 4 / Y; Reload, Settings, Score-Board and Lobby unchanged.
""")
rep("""local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)""", """local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)""")
rep("""		t.it("(gun inspect) shows no Inspect key on touch, and none anywhere before the action is bound", function()""", """		-- (2026-10-14, GameplayNew; PLAN.md §5) every key cap of the new HUD per device (pad glyphs in the Xbox style
		-- Catalog falls back to without a pad; RS / R3 is the right stick click)
		local newCase = if InputConfig.GameplayNew == true then t.it else t.skip
		newCase("(GameplayNew) names the new HUD's keys: B / C / F / 4 on the keyboard, d-pad down / LB / R3 / Y on a pad", function()
			local function pad(keyCode: Enum.KeyCode): string
				return (Glyphs.ForKeyCode(keyCode) :: Glyphs.Glyph).Text
			end
			local rows = {
				{ "Emote", "B", pad(Enum.KeyCode.DPadDown) },
				{ "Slide", "C", pad(Enum.KeyCode.ButtonL1) },
				{ "Melee", "F", pad(Enum.KeyCode.ButtonR3) },
				{ "Special", "4", pad(Enum.KeyCode.ButtonY) },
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
			-- Q works for the Special too; F is the melee's now
			local special = Glyphs.All("Special", "KeyboardMouse")
			t.expect(#special).toBe(2)
			t.expect(special[2].Text).toBe("Q")
			for _, glyph in special do
				t.expect(glyph.Text ~= "F").toBe(true)
			end
		end)

		t.it("(gun inspect) shows no Inspect key on touch, and none anywhere before the action is bound", function()""")
open(p, "w").write(s)
print("patched")
