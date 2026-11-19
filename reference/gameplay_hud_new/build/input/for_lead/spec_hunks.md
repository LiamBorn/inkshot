# Spec hunks for the lead (input session, 2026-10-16)

These two specs pin the old Special keys (4 / Q). The input session did NOT edit them (not its files). Apply them as
exact-string replacements (multi_edit). Both keep the rollback (`HudNewInput = false`) green.

## 1. `ServerStorage.Tests.Hud.HudCues.spec`, case "presses each cap with its action's keys and pad buttons" (live lines 434-438)

old:
```lua
				-- (2026-10-14, GameplayNew D6) the Special moved to 4 / Q; F (pad R3) is Quick Melee
				t.expect(has("Special", Enum.KeyCode.Four)).toBe(true)
				t.expect(has("Special", Enum.KeyCode.Q)).toBe(true)
				t.expect(has("Special", Enum.KeyCode.F)).toBe(false)
```
new:
```lua
				-- (2026-10-14, GameplayNew D6) the Special moved to 4 / Q; F (pad R3) is Quick Melee
				-- (2026-10-16, GameplayHUDNew D8) X alone (4 / Q with InputConfig's HudNewInput = false)
				local hudNew = (require(ReplicatedStorage.Shared.Config.InputConfig) :: any).HudNew == true
				t.expect(has("Special", Enum.KeyCode.X)).toBe(hudNew)
				t.expect(has("Special", Enum.KeyCode.Four)).toBe(not hudNew)
				t.expect(has("Special", Enum.KeyCode.Q)).toBe(not hudNew)
				t.expect(has("Special", Enum.KeyCode.F)).toBe(false)
```
The `#HudKeycaps.Caps == 14` line (live 453) is yours: it changes only if you add caps for the new rows.
HudKeycaps itself needs no input change: `keysFor("Special")` reads InputConfig, so it is `{ X, ButtonY }` now.
HudKeycaps' header comment still says "Special InputConfig: F, Q / Y, R3" (cosmetic).

## 2. `ServerStorage.Tests.Hud.HudText.spec` (tests KeyHints; live lines 112, 120, 136-142)

old:
```lua
		newCase("(GameplayNew) names the new HUD's keys: B / C / F / 4 on the keyboard, d-pad down / LB / R3 / Y on a pad", function()
```
new:
```lua
		newCase("(GameplayNew) names the new HUD's keys: B / C / F / X (4) on the keyboard, d-pad down / LB / R3 / Y on a pad", function()
```
old:
```lua
				{ "Special", "4", pad(Enum.KeyCode.ButtonY) },
```
new:
```lua
				{ "Special", if InputConfig.HudNew == true then "X" else "4", pad(Enum.KeyCode.ButtonY) }, -- (2026-10-16) X
```
old:
```lua
			-- Q works for the Special too; F is the melee's now
			local special = Glyphs.All("Special", "KeyboardMouse")
			t.expect(#special).toBe(2)
			t.expect(special[2].Text).toBe("Q")
```
new:
```lua
			-- Q works for the Special too; F is the melee's now. (2026-10-16, GameplayHUDNew D8) X alone; 4 / Q on the rollback
			local special = Glyphs.All("Special", "KeyboardMouse")
			t.expect(#special).toBe(if InputConfig.HudNew == true then 1 else 2)
			t.expect(special[#special].Text).toBe(if InputConfig.HudNew == true then "X" else "Q")
```
