import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""-- pins 4-9) are keyboard only: on a pad the map cursor (right stick + A) picks any pin; the d-pad keeps teammates 1-3
-- and the base (SuperJump0).
""", """-- pins 4-9) are keyboard only: on a pad the map cursor (right stick + A) picks any pin; the d-pad keeps teammates 1-3
-- and the base (SuperJump0).
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) Emote (B / held d-pad down / EMOTE), Slide (C / LB /
-- SLIDE) and Melee (F / R3 / MELEE); the Special on 4 (Gameplay only) / Q / Y; SlotPrevious is the wheel alone (a pad
-- cycles with RB, which wraps, and picks slots on the d-pad). The round buttons are nine with MELEE and SLIDE.
""")

rep("""-- (2026-10-11) a Super Jump target with no pad input (picked with the map cursor there)
local function keyboardOnlyTarget(spec: InputConfig.ActionBinding): boolean
	return spec.SuperJumpIndex ~= nil and spec.Trigger == nil and #spec.Buttons == 0
end
""", """-- (2026-10-11) a Super Jump target with no pad input (picked with the map cursor there)
local function keyboardOnlyTarget(spec: InputConfig.ActionBinding): boolean
	return spec.SuperJumpIndex ~= nil and spec.Trigger == nil and #spec.Buttons == 0
end

-- (2026-10-14, GameplayNew) a slot cycle step with no pad button while another one has one: that step wraps through
-- every slot (RB: 1 -> 2 -> 3 -> 1; LB slides now), and the d-pad picks slots directly
local function padCycleWraps(spec: InputConfig.ActionBinding): boolean
	if spec.SlotDelta == nil or spec.Trigger ~= nil or #spec.Buttons > 0 then
		return false
	end
	for _, other in InputConfig.Actions do
		if other.SlotDelta ~= nil and other ~= spec and #other.Buttons > 0 then
			return true
		end
	end
	return false
end

local GAMEPLAY_NEW = InputConfig.GameplayNew == true
""")

rep("""				if spec.Trigger == nil and #spec.Buttons == 0 and not keyboardOnlyTarget(spec) then
					t.fail(spec.Name .. " has no gamepad binding")
				end""", """				if spec.Trigger == nil and #spec.Buttons == 0 and not keyboardOnlyTarget(spec) and not padCycleWraps(spec) then
					t.fail(spec.Name .. " has no gamepad binding")
				end""")

rep("""			t.expect(#TouchConfig.ButtonOrder).toBe(7) -- wave H: + Reload (slots: the HUD's Item buttons); 2026-10-07: + Zoom""", """			-- wave H: + Reload (slots: the HUD's Item buttons); 2026-10-07: + Zoom; (2026-10-14, GameplayNew) + Melee, Slide
			t.expect(#TouchConfig.ButtonOrder).toBe(if GAMEPLAY_NEW then 9 else 7)""")

rep("""				if spec.SuperJumpIndex ~= nil then
					processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 0) -- hold the map
				end
				if spec.Trigger ~= nil then
					processor:SetTrigger(spec.Trigger, 1, 0)
				else
					processor:HandleButton(PAD, spec.Buttons[1], true, 0)
				end
				t.expect(table.find(events, "+" .. spec.Name)).never.toBeNil()""", """				if padCycleWraps(spec) then
					continue -- (2026-10-14, GameplayNew) the wheel's step: a pad cycles the other way round
				end
				if spec.SuperJumpIndex ~= nil then
					processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 0) -- hold the map
				end
				if spec.Trigger ~= nil then
					processor:SetTrigger(spec.Trigger, 1, 0)
				else
					processor:HandleButton(PAD, spec.Buttons[1], true, 0)
					if spec.LongPress ~= nil then
						processor:Tick(spec.LongPress) -- (2026-10-14, GameplayNew) held long enough (Emote)
					elseif table.find(events, "+" .. spec.Name) == nil then
						processor:HandleButton(PAD, spec.Buttons[1], false, 0.1) -- (2026-10-14) a tap (Inspect)
					end
				end
				t.expect(table.find(events, "+" .. spec.Name)).never.toBeNil()""")

rep("""		t.it("moves with the left stick and looks with the right stick", function()""", """		-- (2026-10-14, GameplayNew; PLAN.md D6 / D14) the new HUD's pad and key bindings
		local newCase = if GAMEPLAY_NEW then t.it else t.skip
		newCase("(GameplayNew) d-pad down: a tap inspects, a 0.3 s hold emotes, the held map picks the base", function()
			local processor, events = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 0)
			processor:Tick(0.2)
			t.expect(events).toEqual({}) -- not decided yet
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 0.25)
			t.expect(events).toEqual({ "+Inspect", "-Inspect" })
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 1)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 1.05) -- a second binding's begin
			processor:Tick(1.29)
			t.expect(events).toEqual({})
			processor:Tick(1.31)
			t.expect(events).toEqual({ "+Emote" })
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2) -- a second binding's end
			t.expect(events).toEqual({ "+Emote", "-Emote" })
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 3) -- hold the map
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 3)
			t.expect(events).toEqual({ "+Map", "+SuperJump0" }) -- at once: neither Inspect nor Emote is on there
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 3.5)
			processor:Tick(4)
			t.expect(table.find(events, "+Emote")).toBeNil()
			-- a menu, a lost focus or a disconnect drops a pending press: no tap, no hold
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, false, 5)
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 6)
			processor:ReleaseAll(6.1)
			processor:Tick(7)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 7.1)
			t.expect(events).toEqual({})
		end)

		newCase("(GameplayNew) 4 is the Special in gameplay and Super Jump pin 4 on the held map; Q and Y stay", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, true, 0)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, false, 0.1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Q, true, 0.2)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Q, false, 0.3)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, true, 0.4)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, false, 0.5)
			t.expect(events).toEqual({ "+Special", "-Special", "+Special", "-Special", "+Special", "-Special" })
			table.clear(events)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, true, 1) -- the held map
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, true, 1.1)
			t.expect(events).toEqual({ "+Map", "+SuperJump4" })
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, false, 1.2) -- 4 still down: no Special when the map closes
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, false, 1.3)
			t.expect(table.find(events, "+Special")).toBeNil()
			-- F and R3 are the quick melee's now, not the Special's
			table.clear(events)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.F, true, 2)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonR3, true, 2.1)
			t.expect(events).toEqual({ "+Melee" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.F)).toEqual({ "Melee" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonR3)).toEqual({ "Melee" })
		end)

		newCase("(GameplayNew) C / LB slide, B emotes, RB cycles; none of them on the held map or in menus", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.C, true, 0)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL1, true, 0.1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.B, true, 0.2)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonR1, true, 0.3)
			t.expect(events).toEqual({ "+Slide", "+Emote", "+SlotNext" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonL1)).toEqual({ "Slide" })
			for _, spec in InputConfig.Actions do
				if spec.Name == "SlotPrevious" then
					t.expect(#spec.Buttons).toBe(0) -- the wheel up only
				end
			end
			t.expect(processor:HandleWheel(1, 1)).toBe("SlotPrevious") -- the wheel still cycles both ways
			t.expect(processor:HandleWheel(-1, 2)).toBe("SlotNext")
			for _, context in { "Map", "Menu", "Disabled" } do
				local rules = InputConfig.Contexts[context] :: any
				t.expect(rules.Emote == true or rules.Slide == true or rules.Melee == true).toBe(false)
			end
		end)

		newCase("(GameplayNew) suppressing Fire (Left Alt frees the cursor) releases it and lifting re-presses a held one", function()
			local processor, events = newProcessor()
			processor:SetTrigger("Right", 1, 0)
			t.expect(events).toEqual({ "+Fire" })
			processor:SetSuppressed("Fire", true, 1)
			t.expect(events).toEqual({ "+Fire", "-Fire" })
			t.expect(processor:IsActionEnabled("Fire")).toBe(false)
			processor:SetTrigger("Right", 0, 1.1)
			processor:SetTrigger("Right", 1, 1.2)
			t.expect(events).toEqual({ "+Fire", "-Fire" }) -- no shot while suppressed
			processor:SetSuppressed("Fire", false, 2)
			t.expect(events).toEqual({ "+Fire", "-Fire", "+Fire" })
			t.expect(processor:IsActionEnabled("Fire")).toBe(true)
		end)

		t.it("moves with the left stick and looks with the right stick", function()""")
open(p, "w").write(s)
print("patched")
