--!strict
--[[
	InspectGate (gun inspect build, stream B, 2026-10-10; reference/gun_inspect/PLAN.md §6), Edit mode: the rules of the
	mid-match gun inspect, pure. Every start rule (alive, controls not locked, the Gameplay context, the map not held,
	able to fire, a gun with a model in hand, not firing / charging / zoomed / switching / reloading / aiming the
	grenade), the restart and its spacing, every cancel cause and whether it snaps or blends, the end at Duration, the
	camera push-in window, the handling-click beats and the DevBridge hold. Plus the plumbing the rules rely on: the
	Inspect input (V / D-pad down, Gameplay only, never with SuperJump0 (the base, 2026-10-11; SuperJump4 before) on the
	held map; the glyphs) and the WeaponClient
	BeginInspect / EndInspect queue. WeaponController's live wiring is checked in playtests (B_NOTES.md, DevBridge).
	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §6) The Showcase inspect: Press with the gun's
	preset (its length, camera window and clicks), Pace (the caller's clock: a held inspect), the "Hit" cause and the
	HoldInspect / ResumeInspect queue.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local Shooter = require(ReplicatedStorage.Shared.Weapons.Archetypes.Shooter)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Archetypes.Support.FakeClient)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InspectGate = require(Controllers.WeaponController.InspectGate)
local InputBindings = require(Controllers.InputController.InputBindings)
local InputProcessor = require(Controllers.InputController.InputProcessor)

type Snapshot = InspectGate.Snapshot

local BEATS = InspectConfig.Beats
local DURATION = InspectConfig.Duration
local SPACING = InspectConfig.RestartSpacing
local T0 = 100 -- the clock of the first press
local EPS = 1e-6
local KEYBOARD = Enum.UserInputType.Keyboard
local PAD = Enum.UserInputType.Gamepad1

-- A kid in a live match, alive and free, holding a gun with a model: nothing blocks an inspect. (Moving, jumping,
-- landing, looking around, taking hits and walking in enemy ink are not part of the rules: they never stop it.)
local function free(): Snapshot
	return {
		Context = "Gameplay",
		ControlsLocked = false,
		MapHeld = false,
		Alive = true,
		CanFire = true,
		HasGun = true,
		Firing = false,
		Charging = false,
		Zoomed = false,
		Switching = false,
		Reloading = false,
		Throwing = false,
	}
end

local function with(field: string, value: any): Snapshot
	local snapshot: any = free()
	snapshot[field] = value
	return snapshot
end

-- Every start rule of PLAN §6: the state that breaks it, the blocker named, and whether a running inspect that ends
-- this way snaps back into the hold on the same frame.
local RULES: { { Field: string, Value: any, Cause: string, Snap: boolean, Rule: string } } = {
	{ Field = "Alive", Value = false, Cause = "Dead", Snap = true, Rule = "alive" },
	{ Field = "ControlsLocked", Value = true, Cause = "Locked", Snap = true, Rule = "controls not locked (loading, intro, ended)" },
	{ Field = "MapHeld", Value = true, Cause = "Map", Snap = false, Rule = "the map not held" },
	{ Field = "Context", Value = "Map", Cause = "Map", Snap = false, Rule = "not the Map context" },
	{ Field = "Context", Value = "Menu", Cause = "Menu", Snap = false, Rule = "the Gameplay context (a menu)" },
	{ Field = "Context", Value = "Disabled", Cause = "Menu", Snap = false, Rule = "the Gameplay context (disabled)" },
	{ Field = "CanFire", Value = false, Cause = "Movement", Snap = false, Rule = "able to fire (squid, emerging, Super Jump, roll)" },
	{ Field = "HasGun", Value = false, Cause = "NoGun", Snap = false, Rule = "a gun with a model in hand (not the grenade)" },
	{ Field = "Firing", Value = true, Cause = "Fire", Snap = true, Rule = "not firing" },
	{ Field = "Charging", Value = true, Cause = "Charge", Snap = true, Rule = "not charging the sniper" },
	{ Field = "Zoomed", Value = true, Cause = "Zoom", Snap = true, Rule = "not zoomed" },
	{ Field = "Switching", Value = true, Cause = "Switch", Snap = false, Rule = "not switching guns" },
	{ Field = "Reloading", Value = true, Cause = "Reload", Snap = false, Rule = "not reloading" },
	{ Field = "Throwing", Value = true, Cause = "Grenade", Snap = false, Rule = "not holding a grenade" },
}

-- Every edge that ends a running inspect at once (WeaponController's handlers) and whether it snaps (PLAN §6 table).
local EDGES: { { Cause: InspectGate.Cause, Snap: boolean } } = {
	{ Cause = "Fire", Snap = true }, -- FirePressed: the shot still happens that frame
	{ Cause = "Zoom", Snap = true }, -- ZoomPressed: the zoom still happens that frame
	{ Cause = "Reload", Snap = false }, -- a reload start (R, an empty click, the automatic reload)
	{ Cause = "Switch", Snap = false }, -- another gun in hand (1 / 2 / 3, the wheel, LB / RB, a HUD tap)
	{ Cause = "Grenade", Snap = false }, -- SubWeaponPressed
	{ Cause = "Special", Snap = false }, -- SpecialPressed with the special ready
	{ Cause = "Form", Snap = false }, -- MovementController.FormChanged (squid form)
	{ Cause = "Map", Snap = false }, -- MapPressed
	{ Cause = "Dead", Snap = true }, -- splatted
	{ Cause = "Respawn", Snap = true }, -- a new character
	{ Cause = "Request", Snap = false }, -- the DevBridge's Cancel
}

local function started(now: number): InspectGate.Gate
	local gate = InspectGate.new()
	local result = InspectGate.Press(gate, free(), now)
	assert(result == "Start", "a free press starts an inspect")
	return gate
end

local function newProcessor(context: string?): (InputProcessor.InputProcessor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "KeyboardMouse")
	if context ~= nil then
		processor:SetContext(context :: any, 0)
	end
	return processor, events
end

return function(t: TestKit.Context)
	t.describe("start rules", function()
		t.it("starts for a free kid holding a gun in a live match", function()
			local gate = InspectGate.new()
			t.expect(InspectGate.IsActive(gate)).toBe(false)
			t.expect(InspectGate.Elapsed(gate, T0)).toBeNil()
			t.expect(InspectGate.Blocker(free())).toBeNil()
			local result, cause = InspectGate.Press(gate, free(), T0)
			t.expect(result).toBe("Start")
			t.expect(cause).toBeNil()
			t.expect(InspectGate.IsActive(gate)).toBe(true)
			t.expect(InspectGate.Elapsed(gate, T0 + 0.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(gate.Counts.Start).toBe(1)
		end)

		t.it("refuses a press for every rule that does not hold, naming it", function()
			for _, rule in RULES do
				local gate = InspectGate.new()
				local snapshot = with(rule.Field, rule.Value)
				local result, cause = InspectGate.Press(gate, snapshot, T0)
				if result ~= "Blocked" or cause ~= rule.Cause then
					t.fail(string.format("%s: expected Blocked / %s, got %s / %s", rule.Rule, rule.Cause, tostring(result), tostring(cause)))
				end
				t.expect(InspectGate.Blocker(snapshot)).toBe(rule.Cause)
				t.expect(InspectGate.IsActive(gate)).toBe(false)
				t.expect(gate.Counts.Blocked).toBe(1)
			end
		end)

		t.it("names the first blocker when several hold", function()
			local snapshot = with("Alive", false)
			snapshot.Firing = true
			t.expect(InspectGate.Blocker(snapshot)).toBe("Dead")
			snapshot = with("ControlsLocked", true)
			snapshot.MapHeld = true
			t.expect(InspectGate.Blocker(snapshot)).toBe("Locked")
			snapshot = with("MapHeld", true)
			snapshot.CanFire = false
			t.expect(InspectGate.Blocker(snapshot)).toBe("Map")
			snapshot = with("CanFire", false) -- squid form also hides the gun
			snapshot.HasGun = false
			t.expect(InspectGate.Blocker(snapshot)).toBe("Movement")
			snapshot = with("Firing", true)
			snapshot.Reloading = true
			t.expect(InspectGate.Blocker(snapshot)).toBe("Fire")
			snapshot = with("Zoomed", true) -- a charging, scoped sniper
			snapshot.Charging = true
			t.expect(InspectGate.Blocker(snapshot)).toBe("Charge")
		end)

		t.it("lists every cause once and snaps only for the gun being needed or the moment being over", function()
			local seen: { [string]: boolean } = {}
			for _, cause in InspectGate.Causes do
				if seen[cause] then
					t.fail(cause .. " is listed twice")
				end
				seen[cause] = true
			end
			for _, rule in RULES do
				t.expect(seen[rule.Cause]).toBe(true)
			end
			for _, edge in EDGES do
				t.expect(seen[edge.Cause]).toBe(true)
			end
			t.expect(seen.Done).toBe(true)
			local snaps: { string } = {}
			for _, cause in InspectGate.Causes do
				if InspectGate.SnapsBack(cause) then
					table.insert(snaps, cause)
				end
			end
			t.expect(snaps).toEqual({ "Dead", "Locked", "Fire", "Charge", "Zoom", "Respawn" })
		end)
	end)

	t.describe("restart", function()
		t.it("restarts from the beginning on a press during it, at most every RestartSpacing", function()
			local gate = started(T0)
			t.expect((InspectGate.Press(gate, free(), T0 + SPACING / 2))).toBe("Spacing")
			t.expect(InspectGate.Elapsed(gate, T0 + SPACING / 2)).toBeCloseTo(SPACING / 2, 1e-9) -- it plays on
			local again = T0 + SPACING + 0.2
			t.expect((InspectGate.Press(gate, free(), again))).toBe("Restart")
			t.expect(InspectGate.IsActive(gate)).toBe(true)
			t.expect(InspectGate.Elapsed(gate, again)).toBe(0)
			t.expect(gate.Counts.Start).toBe(1)
			t.expect(gate.Counts.Spacing).toBe(1)
			t.expect(gate.Counts.Restart).toBe(1)
			-- a restart late in the motion: the camera pushes in again and the clicks play again
			local late = again + 2
			t.expect(InspectGate.CameraHeld(gate, late + 0.6)).toBe(false)
			t.expect(InspectGate.TakeBeats(gate, late)).toEqual({ "Flip" })
			t.expect((InspectGate.Press(gate, free(), late))).toBe("Restart")
			t.expect(InspectGate.CameraHeld(gate, late + 0.6)).toBe(true)
			t.expect(InspectGate.TakeBeats(gate, late + BEATS.Flip + EPS)).toEqual({ "Flip" })
		end)

		t.it("refuses a restart the rules block (the running one ends on the edge or the next frame)", function()
			local gate = started(T0)
			local result, cause = InspectGate.Press(gate, with("Reloading", true), T0 + 1)
			t.expect(result).toBe("Blocked")
			t.expect(cause).toBe("Reload")
			t.expect(InspectGate.IsActive(gate)).toBe(true)
			t.expect(InspectGate.Elapsed(gate, T0 + 1)).toBeCloseTo(1, 1e-9)
		end)

		t.it("keeps the spacing for a fresh start after a cut-short one (the server's MinSpacing)", function()
			t.expect(SPACING).toBeGreaterThanOrEqual(InspectConfig.Server.MinSpacing)
			local gate = started(T0)
			InspectGate.Cancel(gate, "Fire", T0 + 0.1)
			t.expect((InspectGate.Press(gate, free(), T0 + SPACING - 0.01))).toBe("Spacing")
			t.expect(InspectGate.IsActive(gate)).toBe(false)
			t.expect((InspectGate.Press(gate, free(), T0 + SPACING))).toBe("Start")
			t.expect(gate.Counts.Start).toBe(2)
		end)
	end)

	t.describe("cancel causes", function()
		t.it("ends at once on every edge: Fire / Zoom / a splat / a respawn snap, the others blend", function()
			for _, edge in EDGES do
				local gate = started(T0)
				local ending = InspectGate.Cancel(gate, edge.Cause, T0 + 1.2)
				if ending == nil then
					t.fail(edge.Cause .. ": nothing ended")
					continue
				end
				t.expect(ending.Cause).toBe(edge.Cause)
				if ending.Snap ~= edge.Snap then
					t.fail(string.format("%s: Snap %s, expected %s", edge.Cause, tostring(ending.Snap), tostring(edge.Snap)))
				end
				t.expect(ending.Elapsed).toBeCloseTo(1.2, 1e-9)
				t.expect(InspectGate.IsActive(gate)).toBe(false)
				t.expect(InspectGate.CameraHeld(gate, T0 + 1.2)).toBe(false)
				t.expect(InspectGate.Elapsed(gate, T0 + 1.2)).toBeNil()
				t.expect(gate.LastEnding).toBe(ending)
				t.expect(gate.Counts[edge.Cause]).toBe(1)
				t.expect(InspectGate.Cancel(gate, edge.Cause, T0 + 1.3)).toBeNil() -- once
			end
		end)

		t.it("ignores an edge while nothing plays, and lets the caller choose the snap", function()
			t.expect(InspectGate.Cancel(InspectGate.new(), "Fire", T0)).toBeNil()
			local snapped = InspectGate.Cancel(started(T0), "Request", T0 + 0.2, true)
			t.expect(snapped ~= nil and snapped.Snap).toBe(true)
			local blended = InspectGate.Cancel(started(T0), "Fire", T0 + 0.2, false)
			t.expect(blended ~= nil and blended.Snap).toBe(false)
		end)
	end)

	t.describe("every frame", function()
		t.it("keeps playing while nothing blocks it and ends by itself at Duration", function()
			local gate = started(T0)
			for frame = 1, math.floor(DURATION * 60) - 1 do
				local ending = InspectGate.Step(gate, free(), T0 + frame / 60)
				if ending ~= nil then
					t.fail(string.format("ended at frame %d by %s", frame, ending.Cause))
					break
				end
			end
			t.expect(InspectGate.IsActive(gate)).toBe(true)
			local done = InspectGate.Step(gate, free(), T0 + DURATION + EPS)
			t.expect(done ~= nil and done.Cause).toBe("Done")
			t.expect(done ~= nil and done.Elapsed).toBeCloseTo(DURATION, 1e-4)
			t.expect(InspectGate.IsActive(gate)).toBe(false)
			t.expect(InspectGate.Step(gate, free(), T0 + DURATION + 1)).toBeNil()
		end)

		t.it("ends the frame a rule stops holding, with that rule's snap", function()
			for _, rule in RULES do
				local gate = started(T0)
				t.expect(InspectGate.Step(gate, free(), T0 + 0.5)).toBeNil()
				local ending = InspectGate.Step(gate, with(rule.Field, rule.Value), T0 + 0.6)
				if ending == nil then
					t.fail(rule.Rule .. ": still playing")
					continue
				end
				if ending.Cause ~= rule.Cause or ending.Snap ~= rule.Snap then
					t.fail(string.format("%s: ended %s / Snap %s", rule.Rule, ending.Cause, tostring(ending.Snap)))
				end
				t.expect(InspectGate.IsActive(gate)).toBe(false)
			end
		end)

		t.it("names a blocker before the end of the motion", function()
			local gate = started(T0)
			local ending = InspectGate.Step(gate, with("Reloading", true), T0 + DURATION + 0.5)
			t.expect(ending ~= nil and ending.Cause).toBe("Reload")
		end)
	end)

	t.describe("camera and clicks", function()
		t.it("pushes the camera in from each (re)start until Beats.Return", function()
			t.expect(BEATS.Return).toBeLessThan(DURATION)
			local gate = InspectGate.new()
			t.expect(InspectGate.CameraHeld(gate, T0)).toBe(false)
			InspectGate.Press(gate, free(), T0)
			t.expect(InspectGate.CameraHeld(gate, T0)).toBe(true)
			t.expect(InspectGate.CameraHeld(gate, T0 + BEATS.Return - 0.01)).toBe(true)
			t.expect(InspectGate.CameraHeld(gate, T0 + BEATS.Return + EPS)).toBe(false)
			t.expect(InspectGate.IsActive(gate)).toBe(true) -- the camera drifts back while the gun swings home
			local restart = T0 + BEATS.Return + 0.1
			InspectGate.Press(gate, free(), restart)
			t.expect(InspectGate.CameraHeld(gate, restart + 0.1)).toBe(true)
			InspectGate.Cancel(gate, "Map", restart + 0.2)
			t.expect(InspectGate.CameraHeld(gate, restart + 0.2)).toBe(false)
		end)

		t.it("clicks once at Beats.Flip and once at Beats.Settle", function()
			t.expect(BEATS.Flip).toBeLessThan(BEATS.Settle)
			t.expect(BEATS.Settle).toBeLessThan(DURATION)
			local gate = started(T0)
			t.expect(InspectGate.TakeBeats(gate, T0 + BEATS.Flip - 0.01)).toEqual({})
			t.expect(InspectGate.TakeBeats(gate, T0 + BEATS.Flip + EPS)).toEqual({ "Flip" })
			t.expect(InspectGate.TakeBeats(gate, T0 + BEATS.Flip + 0.1)).toEqual({})
			t.expect(InspectGate.TakeBeats(gate, T0 + BEATS.Settle + EPS)).toEqual({ "Settle" })
			t.expect(InspectGate.TakeBeats(gate, T0 + DURATION - EPS)).toEqual({})
			-- a hitch over both beats plays both, in order; nothing playing, no clicks
			t.expect(InspectGate.TakeBeats(started(T0), T0 + BEATS.Settle + 0.01)).toEqual({ "Flip", "Settle" })
			t.expect(InspectGate.TakeBeats(InspectGate.new(), T0 + 2)).toEqual({})
			-- a cut-short inspect plays no more clicks
			local cut = started(T0)
			InspectGate.Cancel(cut, "Reload", T0 + 1)
			t.expect(InspectGate.TakeBeats(cut, T0 + BEATS.Settle + 0.01)).toEqual({})
		end)
	end)

	t.describe("the DevBridge hold", function()
		t.it("pins the clock at the held time, then plays on from it once released", function()
			local gate = started(T0)
			local held = 2.7
			local time = T0 + 5 -- well past Duration: a held inspect never ends by itself
			InspectGate.Seek(gate, held, time)
			t.expect(InspectGate.Step(gate, free(), time)).toBeNil()
			t.expect(InspectGate.Elapsed(gate, time)).toBeCloseTo(held, 1e-9)
			t.expect(InspectGate.CameraHeld(gate, time)).toBe(held < BEATS.Return)
			t.expect(InspectGate.TakeBeats(gate, time)).toEqual({}) -- the flip before 2.7 counts as played
			-- released: no more Seek calls
			t.expect(InspectGate.TakeBeats(gate, time + (BEATS.Settle - held) + EPS)).toEqual({ "Settle" })
			t.expect(InspectGate.Step(gate, free(), time + (DURATION - held) - 0.01)).toBeNil()
			local done = InspectGate.Step(gate, free(), time + (DURATION - held) + EPS)
			t.expect(done ~= nil and done.Cause).toBe("Done")
		end)

		t.it("keeps an early hold's camera and clicks to come, clamps it, and still obeys the rules", function()
			local gate = started(T0)
			InspectGate.Seek(gate, 1, T0 + 3)
			t.expect(InspectGate.CameraHeld(gate, T0 + 3)).toBe(true)
			t.expect(InspectGate.TakeBeats(gate, T0 + 3)).toEqual({})
			InspectGate.Seek(gate, 99, T0 + 3)
			t.expect(InspectGate.Elapsed(gate, T0 + 3)).toBeCloseTo(DURATION, 1e-9)
			InspectGate.Seek(gate, 1, T0 + 4)
			local ending = InspectGate.Step(gate, with("Zoomed", true), T0 + 4)
			t.expect(ending ~= nil and ending.Cause).toBe("Zoom")
			local idle = InspectGate.new()
			InspectGate.Seek(idle, 1, T0)
			t.expect(InspectGate.IsActive(idle)).toBe(false)
		end)
	end)

	t.describe("input", function()
		t.it("binds Inspect to V and D-pad down as a Press action, enabled in Gameplay only", function()
			local info = InputBindings.GetInfo("Inspect")
			t.expect(info.Kind).toBe("Press")
			t.expect(info.ToggleOn).toBeNil()
			t.expect(info.Group).toBe("Inspect")
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.V)).toEqual({ "Inspect" })
			-- (2026-10-11) the base; (2026-10-14, GameplayNew) and the emote, when held 0.3 s (a tap stays Inspect's)
			local dpadDown = if InputConfig.GameplayNew then { "SuperJump0", "Inspect", "Emote" } else { "SuperJump0", "Inspect" }
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.DPadDown)).toEqual(dpadDown)
			t.expect(InputBindings.IsEnabled("Gameplay", "Inspect")).toBe(true)
			for _, context in { "Map", "Menu", "Disabled" } do
				t.expect(InputBindings.IsEnabled(context :: any, "Inspect")).toBe(false)
			end
			for name, rules in InputConfig.Contexts do
				local inspect = (rules :: any).Inspect
				if type(inspect) ~= "boolean" then
					t.fail(name .. " has no Inspect rule")
				elseif inspect and (rules :: any).SuperJump == true then
					t.fail(name .. " enables Inspect and the Super Jump targets on D-pad down together")
				end
			end
		end)

		t.it("presses Inspect with V or D-pad down in Gameplay; on the held map D-pad down stays the Super Jump base", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.V, true, 1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.V, false, 1)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 2)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2)
			t.expect(events).toEqual({ "+Inspect", "-Inspect", "+Inspect", "-Inspect" })
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 3) -- hold the map
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 3)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.V, true, 3)
			t.expect(events).toEqual({ "+Map", "+SuperJump0" })
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, false, 4) -- closing the map never presses it
			t.expect(table.find(events, "+Inspect")).toBeNil()
			t.expect(processor:IsDown("Inspect")).toBe(false)
		end)

		-- (2026-10-16, InkShot Teleporting D2) a tap of View latches the map open (InputConfig TapLatch)
		t.it("(Teleporting) a tapped map keeps D-pad down on the Super Jump base until the next tap closes it", function()
			if InputBindings.GetInfo("Map").TapLatch == nil then
				return -- the MapLatch rollback: the map is a hold (the test above)
			end
			local processor, events = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 1)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, false, 1.1) -- a tap: open, and it stays
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 2)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2.1)
			t.expect(table.find(events, "+SuperJump0")).never.toBeNil()
			t.expect(table.find(events, "+Inspect")).toBeNil()
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 3) -- the next tap closes it
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, false, 3.1)
			t.expect(processor:IsDown("Map")).toBe(false)
			t.expect(table.find(events, "+Inspect")).toBeNil() -- closing never presses it
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 4)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 4.1)
			t.expect(table.find(events, "+Inspect")).never.toBeNil() -- a tap inspects again
		end)

		t.it("never presses Inspect in menus or locked phases; the touch button presses it in Gameplay", function()
			local processor, events = newProcessor("Menu")
			processor:HandleButton(KEYBOARD, Enum.KeyCode.V, true, 1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.V, false, 1)
			processor:SetContext("Gameplay", 2)
			processor:SetControlsLocked(true, 3)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 4)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 4)
			processor:SetVirtualAction("Inspect", true, 4)
			processor:SetVirtualAction("Inspect", false, 4)
			processor:SetControlsLocked(false, 5)
			t.expect(events).toEqual({})
			processor:SetVirtualAction("Inspect", true, 6)
			processor:SetVirtualAction("Inspect", false, 6)
			t.expect(events).toEqual({ "+Inspect", "-Inspect" })
			t.expect(processor:GetDevice()).toBe("Touch")
		end)

		t.it("names V, the d-pad's down button and the touch INSPECT button", function()
			t.expect(Glyphs.Text("Inspect", "KeyboardMouse")).toBe("V")
			t.expect(Glyphs.Text("Inspect", "Gamepad", "Xbox")).toBe("DOWN")
			t.expect(Glyphs.For("Inspect", "Gamepad", "Xbox").Symbol).toBe("↓")
			t.expect(Glyphs.For("Inspect", "Gamepad", "PlayStation").KeyCode).toBe(Enum.KeyCode.DPadDown)
			t.expect(Glyphs.Text("Inspect", "Touch")).toBe("INSPECT")
		end)
	end)

	t.describe("server requests", function()
		t.it("queues BeginInspect / EndInspect with Seq, WeaponId and ClientTime, for any archetype", function()
			local h = FakeClient.new(Shooter, "InkAK")
			t.expect(h.Weapon:SendsActions()).toBe(false) -- the AK streams no trigger actions; inspects still go out
			local begin = h.Weapon:QueueInspectAction("BeginInspect")
			t.expect(begin ~= nil).toBe(true)
			FakeClient.Run(h, 1.2)
			h.Weapon:SetZoom(true) -- one action sequence for the zoom and the inspect
			h.Weapon:QueueInspectAction("EndInspect", h.Now)
			local actions = h.Weapon:TakeActionRequests()
			t.expect(#actions).toBe(3)
			t.expect(actions[1]).toEqual({ Seq = 1, WeaponId = "InkAK", Action = "BeginInspect", ClientTime = 100 })
			t.expect(actions[1]).toBe(begin)
			t.expect(actions[2].Action).toBe("BeginZoom")
			t.expect(actions[3]).toEqual({ Seq = 3, WeaponId = "InkAK", Action = "EndInspect", ClientTime = h.Now })
			t.expect(#h.Weapon:TakeActionRequests()).toBe(0)
		end)

		t.it("queues nothing once the gun is out of hand, and takes only the two inspect actions", function()
			local h = FakeClient.new(Shooter, "InkAK")
			t.expect(function()
				h.Weapon:QueueInspectAction("BeginZoom" :: any)
			end).toThrow("BeginInspect or EndInspect")
			h.Weapon:Unequip()
			t.expect(h.Weapon:QueueInspectAction("BeginInspect")).toBeNil()
			t.expect(#h.Weapon:TakeActionRequests()).toBe(0)
			local gone = FakeClient.new(Shooter, "InkAK")
			gone.Weapon:Destroy()
			t.expect(gone.Weapon:QueueInspectAction("EndInspect")).toBeNil()
			t.expect(#gone.Weapon:TakeActionRequests()).toBe(0)
		end)
	end)

	-- (2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §6)
	t.describe("the Showcase inspect", function()
		t.it("takes its length, camera window and clicks from the gun's preset; no preset is the Classic motion", function()
			local classic = InspectGate.new()
			t.expect(classic.Preset).toBeNil()
			t.expect(classic.Duration).toBe(DURATION)
			t.expect(classic.CameraUntil).toBe(BEATS.Return)
			InspectGate.Press(classic, free(), T0)
			t.expect(classic.Duration).toBe(DURATION)
			for _, name in { "Rifle", "Long", "Heavy", "Pistol" } do
				local preset = InspectShow.Presets[name]
				local gate = InspectGate.new()
				t.expect((InspectGate.Press(gate, free(), T0, name))).toBe("Start")
				t.expect(gate.Preset).toBe(name)
				t.expect(gate.Duration).toBe(preset.Duration)
				t.expect(gate.CameraUntil).toBe(preset.Beats.Return)
				t.expect(InspectGate.Step(gate, free(), T0 + DURATION + 0.2)).toBeNil() -- longer than the Classic 3 s
				t.expect(InspectGate.CameraHeld(gate, T0 + preset.Beats.Return - 0.01)).toBe(true)
				t.expect(InspectGate.CameraHeld(gate, T0 + preset.Beats.Return + EPS)).toBe(false)
				t.expect(InspectGate.TakeBeats(gate, T0 + preset.Clicks[1].At + EPS)).toEqual({ "Flip" })
				t.expect(InspectGate.TakeBeats(gate, T0 + preset.Clicks[2].At + EPS)).toEqual({ "Settle" })
				t.expect(InspectGate.Step(gate, free(), T0 + preset.Duration - 0.01)).toBeNil()
				local done = InspectGate.Step(gate, free(), T0 + preset.Duration + EPS)
				t.expect(done ~= nil and done.Cause).toBe("Done")
			end
			-- a restart with another gun's preset (or none) takes that one's numbers
			local gate = InspectGate.new()
			InspectGate.Press(gate, free(), T0, "Heavy")
			t.expect((InspectGate.Press(gate, free(), T0 + 1, "Pistol"))).toBe("Restart")
			t.expect(gate.Duration).toBe(InspectShow.Presets.Pistol.Duration)
			t.expect((InspectGate.Press(gate, free(), T0 + 2))).toBe("Restart")
			t.expect(gate.Preset).toBeNil()
			t.expect(gate.Duration).toBe(DURATION)
			-- a press the spacing or a rule refuses changes nothing
			t.expect((InspectGate.Press(gate, free(), T0 + 2.1, "Long"))).toBe("Spacing")
			t.expect(gate.Duration).toBe(DURATION)
			t.expect((InspectGate.Press(gate, with("Zoomed", true), T0 + 3, "Long"))).toBe("Blocked")
			t.expect(gate.Duration).toBe(DURATION)
		end)

		t.it("lets the caller pace the clock: a held inspect stands still, its clicks keep their place", function()
			local preset = InspectShow.Presets.Rifle
			local gate = InspectGate.new()
			InspectGate.Press(gate, free(), T0, "Rifle")
			-- held 1.2 s in for 8 s: every frame the caller says where it stands
			for frame = 0, 80 do
				local time = T0 + 1.2 + frame * 0.1
				InspectGate.Pace(gate, 1.2, time)
				t.expect(InspectGate.Step(gate, free(), time)).toBeNil()
				t.expect(InspectGate.Elapsed(gate, time)).toBeCloseTo(1.2, 1e-9)
				t.expect(InspectGate.CameraHeld(gate, time)).toBe(true)
				t.expect(InspectGate.TakeBeats(gate, time)).toEqual({})
			end
			-- it runs again: the flip still clicks when the clock crosses it (Seek would have skipped it)
			local resumed = T0 + 9.2
			local flip = preset.Clicks[1].At
			InspectGate.Pace(gate, flip - 0.01, resumed)
			t.expect(InspectGate.TakeBeats(gate, resumed)).toEqual({})
			InspectGate.Pace(gate, flip + 0.01, resumed + 0.02)
			t.expect(InspectGate.TakeBeats(gate, resumed + 0.02)).toEqual({ "Flip" })
			InspectGate.Pace(gate, flip + 0.03, resumed + 0.04)
			t.expect(InspectGate.TakeBeats(gate, resumed + 0.04)).toEqual({})
			-- paced past its end: clamped a hair past Duration, so it is done on that very frame, whatever the clock rounds
			-- to (a server-time clock is about 1.8e9 s); nothing playing: nothing happens
			InspectGate.Pace(gate, 99, resumed + 1)
			t.expect(InspectGate.Elapsed(gate, resumed + 1)).toBeCloseTo(preset.Duration, 2e-3)
			local done = InspectGate.Step(gate, free(), resumed + 1)
			t.expect(done ~= nil and done.Cause).toBe("Done")
			for _, clock in { 1794361301.264266, 1794361299.464301, 1.8e9 + 1 / 3, 12345.678 } do
				local late = InspectGate.new()
				InspectGate.Press(late, free(), clock, "Rifle")
				InspectGate.Pace(late, preset.Duration, clock + 20)
				local ended = InspectGate.Step(late, free(), clock + 20)
				t.expect(ended ~= nil and ended.Cause).toBe("Done")
			end
			local idle = InspectGate.new()
			InspectGate.Pace(idle, 1, T0)
			t.expect(InspectGate.IsActive(idle)).toBe(false)
			t.expect(idle.StartedAt).toBe(0)
		end)

		t.it("ends with a blend when the player is hit, and the rules end a paced inspect like any other", function()
			t.expect(table.find(InspectGate.Causes, "Hit")).never.toBeNil()
			t.expect(InspectGate.SnapsBack("Hit")).toBe(false)
			local gate = InspectGate.new()
			InspectGate.Press(gate, free(), T0, "Rifle")
			local ending = InspectGate.Cancel(gate, "Hit", T0 + 1.5)
			t.expect(ending ~= nil and ending.Cause).toBe("Hit")
			t.expect(ending ~= nil and ending.Snap).toBe(false)
			t.expect(ending ~= nil and ending.Elapsed).toBeCloseTo(1.5, 1e-9)
			t.expect(gate.Counts.Hit).toBe(1)
			t.expect(InspectGate.Cancel(gate, "Hit", T0 + 1.6)).toBeNil() -- nothing playing
			local held = InspectGate.new()
			InspectGate.Press(held, free(), T0, "Long")
			InspectGate.Pace(held, 2, T0 + 6)
			local fired = InspectGate.Step(held, with("Firing", true), T0 + 6)
			t.expect(fired ~= nil and fired.Cause).toBe("Fire")
			t.expect(fired ~= nil and fired.Snap).toBe(true)
			t.expect(fired ~= nil and fired.Elapsed).toBeCloseTo(2, 1e-9)
		end)

		t.it("queues HoldInspect and ResumeInspect like the other inspect actions", function()
			local h = FakeClient.new(Shooter, "InkAK")
			h.Weapon:QueueInspectAction("BeginInspect", 100)
			h.Weapon:QueueInspectAction("HoldInspect", 101)
			h.Weapon:QueueInspectAction("ResumeInspect", 103)
			local actions = h.Weapon:TakeActionRequests()
			t.expect(#actions).toBe(3)
			t.expect(actions[2]).toEqual({ Seq = 2, WeaponId = "InkAK", Action = "HoldInspect", ClientTime = 101 })
			t.expect(actions[3]).toEqual({ Seq = 3, WeaponId = "InkAK", Action = "ResumeInspect", ClientTime = 103 })
			h.Weapon:Unequip()
			t.expect(h.Weapon:QueueInspectAction("HoldInspect")).toBeNil()
		end)
	end)
end
