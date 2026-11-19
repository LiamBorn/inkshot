--!strict
--[[
	SuperJump/Map/MapHelpers — the tactical map's pure helpers (MapController private modules):
	  * MapProjection: own base at the bottom (INKWAVE: Bravo viewers get a 180-degree flip), never a
	    mirror image, round trips, facing arrows;
	  * TargetPins: (2026-10-11) every teammate by combatant id (pins 1, 2, 3 ...; keys 1-9), BASE 0, never enemies;
	    validity (INKWAVE: alive
	    and not mid-jump; you must be able to jump), respawn countdowns, "↑", plans while splatted;
	  * MapCursor: open/close timing (0.42 / 0.34 s), eased fades, pin snapping within 72 px of the
	    grab point 34 px above the pin, right-stick speed and dead zone, the preview arc lift.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local JumpMarkers = require(Folder.JumpMarkers) :: any
local MapCursor = require(Folder.MapCursor) :: any
local MapProjection = require(Folder.MapProjection) :: any
local TargetPins = require(Folder.TargetPins) :: any

local STATE = CharacterState.Id
local MAP = PlayerConfig.SuperJump.Map

local ARENA = { MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100 }

local function record(id: number, team: number, state: number, alive: boolean?, respawnAt: number?): any
	return {
		Id = id,
		TeamId = team,
		State = state,
		Alive = if alive == nil then CharacterState.GetInfo(state).Alive else alive,
		DisplayName = "P" .. id,
		RespawnAt = respawnAt,
	}
end

return function(t: TestKit.Context)
	-- Chat 28: SuperJumpEvent.Reason -> what the map says when a jump is refused or cancelled
	t.describe("JumpMarkers.reasonText", function()
		t.it("has a message for every refusal a player can cause and none for internal reasons", function()
			for _, reason in { "TargetDead", "TargetLost", "TargetJumping", "TargetUntrusted", "NoSpawn", "ControlsLocked", "State", "PlansDisabled", "PlanTargetLost", "PlanExpired" } do
				local text = JumpMarkers.reasonText(reason)
				t.expect(type(text)).toBe("string")
				t.expect(#text > 0).toBe(true)
			end
			t.expect(JumpMarkers.reasonText("Died")).toBeNil()
			t.expect(JumpMarkers.reasonText(nil)).toBeNil()
			t.expect(JumpMarkers.reasonText(5)).toBeNil()
		end)
	end)

	t.describe("MapProjection", function()
		t.it("puts the viewer's own base at the bottom (team 1 south, team 2 north)", function()
			t.expect(MapProjection.chooseDown(ARENA, Vector3.new(0, 1, -84))).toEqual(-Vector3.zAxis)
			t.expect(MapProjection.chooseDown(ARENA, Vector3.new(0, 1, 84))).toEqual(Vector3.zAxis)
			t.expect(MapProjection.chooseDown(ARENA, Vector3.new(50, 1, 5))).toEqual(Vector3.xAxis)
			t.expect(MapProjection.chooseDown(ARENA, nil)).toEqual(Vector3.zAxis)
			local south = MapProjection.new(ARENA, -Vector3.zAxis, 1)
			local _, padY = MapProjection.worldToPixel(south, Vector3.new(0, 0, -84))
			t.expect(padY).toBeGreaterThan(south.Height * 0.9)
			local north = MapProjection.new(ARENA, Vector3.zAxis, 1)
			local _, otherY = MapProjection.worldToPixel(north, Vector3.new(0, 0, 84))
			t.expect(otherY).toBeGreaterThan(north.Height * 0.9)
		end)

		t.it("sizes the image from the bounds (portrait arena) and swaps axes for sideways bases", function()
			local p = MapProjection.new(ARENA, Vector3.zAxis, 1)
			t.expect(p.Width).toBe(136)
			t.expect(p.Height).toBe(200)
			local sideways = MapProjection.new(ARENA, Vector3.xAxis, 2)
			t.expect(sideways.Width).toBe(400)
			t.expect(sideways.Height).toBe(272)
		end)

		t.it("is a rotation, never a mirror: +X is right when -Z is up, and the 180 flip maps corners", function()
			local p = MapProjection.new(ARENA, Vector3.zAxis, 1)
			local x0 = MapProjection.worldToPixel(p, Vector3.new(0, 0, 0))
			local x1 = MapProjection.worldToPixel(p, Vector3.new(10, 0, 0))
			t.expect(x1 - x0).toBeCloseTo(10, 1e-6)
			local flipped = MapProjection.new(ARENA, -Vector3.zAxis, 1)
			local world = Vector3.new(12, 0, -40)
			local ax, ay = MapProjection.worldToPixel(p, world)
			local bx, by = MapProjection.worldToPixel(flipped, world)
			t.expect(bx).toBeCloseTo(p.Width - ax, 1e-4)
			t.expect(by).toBeCloseTo(p.Height - ay, 1e-4)
			-- handedness: right x down must point into the ground (Y) for a view from above
			t.expect(p.Right:Cross(p.Down).Y).toBeLessThan(0)
			t.expect(flipped.Right:Cross(flipped.Down).Y).toBeLessThan(0)
		end)

		t.it("round-trips pixels and world points and centres the bounds", function()
			local p = MapProjection.new(ARENA, -Vector3.xAxis, 1.5)
			local cx, cy = MapProjection.worldToPixel(p, Vector3.new(0, 0, 0))
			t.expect(cx).toBeCloseTo(p.Width / 2, 1e-6)
			t.expect(cy).toBeCloseTo(p.Height / 2, 1e-6)
			local wx, wz = MapProjection.pixelToWorld(p, 37.5, 81.25)
			local px, py = MapProjection.worldToPixel(p, Vector3.new(wx, 5, wz))
			t.expect(px).toBeCloseTo(37.5, 1e-4)
			t.expect(py).toBeCloseTo(81.25, 1e-4)
			local u, v = MapProjection.worldToUv(p, Vector3.new(0, 0, 0))
			t.expect(u).toBeCloseTo(0.5, 1e-6)
			t.expect(v).toBeCloseTo(0.5, 1e-6)
		end)

		t.it("turns facing arrows: toward the bottom is 180 degrees, toward the right is 90", function()
			local p = MapProjection.new(ARENA, Vector3.zAxis, 1)
			t.expect(math.abs(MapProjection.directionAngle(p, Vector3.zAxis))).toBeCloseTo(math.pi, 1e-6)
			t.expect(MapProjection.directionAngle(p, -Vector3.zAxis)).toBeCloseTo(0, 1e-6)
			t.expect(MapProjection.directionAngle(p, Vector3.xAxis)).toBeCloseTo(math.pi / 2, 1e-6)
		end)

		t.it("rejects empty or non-finite bounds", function()
			t.expect(function()
				MapProjection.new({ MinX = 0, MaxX = 0, MinZ = 0, MaxZ = 10 }, Vector3.zAxis, 1)
			end).toThrow("positive area")
			t.expect(function()
				MapProjection.new({ MinX = 0 / 0, MaxX = 1, MinZ = 0, MaxZ = 10 }, Vector3.zAxis, 1)
			end).toThrow("finite")
		end)
	end)

	t.describe("TargetPins", function()
		local function build(records: { any }, overrides: { [string]: any }?): any
			local snapshot: { [string]: any } = { LocalId = 1, Records = records, HasPad = true, ControlsLocked = false, Busy = false, Now = 100 }
			local extra: { [string]: any } = overrides or {}
			for key, value in extra do
				snapshot[key] = value
			end
			return TargetPins.build(snapshot)
		end

		t.it("pins every teammate by combatant id, then BASE (pin 0); never enemies or yourself", function()
			local result = build({
				record(9, 1, STATE.KidGround),
				record(1, 1, STATE.KidGround),
				record(4, 2, STATE.KidGround),
				record(7, 1, STATE.SquidSwimming),
				record(3, 1, STATE.KidAir),
				record(12, 1, STATE.KidGround),
			})
			local ids = {}
			for _, pin in result.Pins do
				table.insert(ids, pin.CombatantId or 0)
			end
			-- (2026-10-11, user request) all four teammates (it was the first three), the base last as pin 0
			t.expect(ids).toEqual({ 3, 7, 9, 12, 0 })
			t.expect(result.Pins[1].Index).toBe(1)
			t.expect(result.Pins[4].Index).toBe(4)
			t.expect(result.Pins[4].Kind).toBe("Combatant")
			t.expect(result.Pins[5].Index).toBe(TargetPins.BaseIndex)
			t.expect(TargetPins.BaseIndex).toBe(0)
			t.expect(result.Pins[5].Kind).toBe("Spawn")
			t.expect(result.Pins[5].Label).toBe("BASE")
			t.expect(result.CanJump).toBe(true)
			for _, pin in result.Pins do
				t.expect(pin.Valid).toBe(true)
			end
		end)

		t.it("greys splatted teammates with a respawn countdown and jumping ones with an arrow", function()
			local result = build({
				record(1, 1, STATE.KidGround),
				record(2, 1, STATE.Dead, false, 102.3),
				record(3, 1, STATE.SuperJumpTravel),
				record(5, 1, STATE.Dead, false, nil),
			})
			t.expect(result.Pins[1].Valid).toBe(false)
			t.expect(result.Pins[1].Status).toBe("3")
			t.expect(result.Pins[2].Valid).toBe(false)
			t.expect(result.Pins[2].Status).toBe("↑")
			t.expect(result.Pins[2].Jumping).toBe(true)
			t.expect(result.Pins[3].Status).toBe("X")
			t.expect(TargetPins.find(result, 0).Valid).toBe(true)
		end)

		-- (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all")
		t.it("pins all nine teammates of a 10 v 10 team and more; keys 1-9 and 0 (the base), the rest by cursor", function()
			local records = {}
			for id = 1, 20 do
				table.insert(records, record(id, if id % 2 == 1 then 1 else 2, STATE.KidGround))
			end
			local result = build(records)
			t.expect(#result.Pins).toBe(10)
			for index = 1, 9 do
				local pin = TargetPins.find(result, index)
				t.expect(pin.CombatantId).toBe(1 + index * 2) -- 3, 5, ... 19: the team's other nine, by id
				t.expect(pin.Valid).toBe(true)
				t.expect(TargetPins.actionOf(index)).toBe("SuperJump" .. index)
			end
			t.expect(TargetPins.find(result, 0).Kind).toBe("Spawn")
			t.expect(TargetPins.actionOf(0)).toBe("SuperJump0")
			for _, pin in result.Pins do
				t.expect(pin.CombatantId == nil or pin.CombatantId % 2 == 1).toBe(true) -- never an enemy
			end
			-- a 13 v 13 team: pins 10-12 too, with no key (the cursor or a tap picks them)
			for id = 21, 26 do
				table.insert(records, record(id, if id % 2 == 1 then 1 else 2, STATE.KidGround))
			end
			result = build(records)
			t.expect(#result.Pins).toBe(13)
			t.expect(TargetPins.find(result, 12).CombatantId).toBe(25)
			t.expect(TargetPins.find(result, 12).Valid).toBe(true)
			t.expect(TargetPins.actionOf(10)).toBeNil()
			t.expect(TargetPins.actionOf(-1)).toBeNil()
			t.expect(TargetPins.KeyedTeammates).toBe(9)
		end)

		t.it("nothing is pickable when you cannot super jump (air, roll, locked controls, busy)", function()
			local variants: { { [string]: any } } = { { ControlsLocked = true }, { Busy = true } }
			for _, overrides in variants do
				local result = build({ record(1, 1, STATE.KidGround), record(2, 1, STATE.KidGround) }, overrides)
				t.expect(result.CanJump).toBe(false)
				for _, pin in result.Pins do
					t.expect(pin.Valid).toBe(false)
				end
			end
			for _, state in { STATE.KidAir, STATE.DodgeRoll, STATE.SpecialLocked, STATE.SuperJumpCharge } do
				local result = build({ record(1, 1, state), record(2, 1, STATE.KidGround) })
				t.expect(result.CanJump).toBe(false)
			end
		end)

		t.it("while splatted, living teammates can be picked as a respawn plan (not the base)", function()
			local result = build({ record(1, 1, STATE.Dead, false, 105), record(2, 1, STATE.KidGround), record(3, 1, STATE.Dead, false, 101) })
			t.expect(result.Planning).toBe(true)
			t.expect(result.CanJump).toBe(false)
			t.expect(TargetPins.find(result, 1).Valid).toBe(true)
			t.expect(TargetPins.find(result, 2).Valid).toBe(false)
			t.expect(TargetPins.find(result, 0).Valid).toBe(false) -- the base (2026-10-11: pin 0)
		end)

		t.it("free-for-all (team 0) has no teammate pins and no pad means no BASE pin", function()
			local result = build({ record(1, 0, STATE.KidGround), record(2, 0, STATE.KidGround) }, { HasPad = false })
			t.expect(#result.Pins).toBe(0)
		end)
	end)

	t.describe("MapCursor", function()
		t.it("opens in 0.42 s and closes in 0.34 s", function()
			local k = 0
			for _ = 1, 25 do
				k = MapCursor.stepOpen(k, true, 1 / 60)
			end
			t.expect(k).toBeLessThan(1) -- 25 frames = 0.4167 s, just under 0.42
			k = MapCursor.stepOpen(k, true, 1 / 60)
			t.expect(k).toBe(1)
			k = MapCursor.stepOpen(0, true, MAP.OpenTime)
			t.expect(k).toBe(1)
			k = MapCursor.stepOpen(1, false, MAP.CloseTime / 2)
			t.expect(k).toBeCloseTo(0.5, 1e-9)
			t.expect(MapCursor.stepOpen(k, false, 1)).toBe(0)
		end)

		-- Chat 28 (PERFORMANCE.md §7.1): the closed map's work runs at ~20 Hz.
		t.it("skips the closed map's frame work between 20 Hz steps, never while open, held or building", function()
			local interval = 1 / 20
			t.expect(MapCursor.skipClosedFrame(0, false, 1 / 60, interval, true)).toBe(true)
			t.expect(MapCursor.skipClosedFrame(0, false, interval, interval, true)).toBe(false) -- due
			t.expect(MapCursor.skipClosedFrame(0.01, false, 1 / 60, interval, true)).toBe(false) -- closing
			t.expect(MapCursor.skipClosedFrame(0, true, 1 / 60, interval, true)).toBe(false) -- opening
			t.expect(MapCursor.skipClosedFrame(0, false, 1 / 60, interval, false)).toBe(false) -- raster build
			-- a 50 fps closed map does the full work on every third frame (0.02 s frames: 0.06 >= 0.05)
			local full, since = 0, math.huge
			for _ = 1, 60 do
				if MapCursor.skipClosedFrame(0, false, since, interval, true) then
					since += 0.02
				else
					full += 1
					since = 0.02
				end
			end
			t.expect(full).toBe(20)
		end)

		t.it("eases the open factor and fades the overlay and pins like INKWAVE", function()
			t.expect(MapCursor.ease(0)).toBe(0)
			t.expect(MapCursor.ease(1)).toBe(1)
			t.expect(MapCursor.ease(0.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(MapCursor.ease(0.25)).toBeLessThan(0.25)
			local overlay, pins = MapCursor.fades(0.3)
			t.expect(overlay).toBe(0)
			t.expect(pins).toBe(0)
			overlay, pins = MapCursor.fades(0.95)
			t.expect(overlay).toBe(1)
			t.expect(pins).toBeGreaterThan(0.5)
			overlay, pins = MapCursor.fades(1)
			t.expect(pins).toBe(1)
		end)

		t.it("snaps to the nearest visible pin within 72 px of its grab point (34 px above it)", function()
			local pins = {
				{ Index = 1, X = 500, Y = 400, Visible = true },
				{ Index = 2, X = 560, Y = 400, Visible = true },
				{ Index = 3, X = 520, Y = 370, Visible = false },
			}
			t.expect(MapCursor.snap(pins, 505, 366, 1)).toBe(1)
			t.expect(MapCursor.snap(pins, 552, 360, 1)).toBe(2)
			t.expect(MapCursor.snap(pins, 520, 336, 1)).toBe(1) -- the hidden pin 3 is ignored
			t.expect(MapCursor.snap(pins, 900, 900, 1)).toBeNil()
			t.expect(MapCursor.snap(pins, 500 + 80, 366, 1)).toBe(2)
			t.expect(MapCursor.snap({ pins[1] }, 500 + 71, 366, 1)).toBe(1)
			t.expect(MapCursor.snap({ pins[1] }, 500 + 73, 366, 1)).toBeNil()
		end)

		t.it("moves the gamepad cursor at 0.75 screens per second with a 0.15 dead zone", function()
			local x, y = MapCursor.stepStick(960, 540, Vector2.new(1, 0), 0.5, 1920, 1080)
			t.expect(x).toBeCloseTo(960 + 1920 * 0.375, 1e-6)
			t.expect(y).toBeCloseTo(540, 1e-6)
			x, y = MapCursor.stepStick(960, 540, Vector2.new(0.1, 0.1), 1, 1920, 1080)
			t.expect(x).toBe(960)
			t.expect(y).toBe(540)
			x, y = MapCursor.stepStick(960, 540, Vector2.new(0, 1), 10, 1920, 1080) -- stick up = screen up
			t.expect(y).toBeCloseTo(1080 * 0.04, 1e-6)
		end)

		t.it("lifts the preview arc by min(220, 0.55 len + 40) above the higher end", function()
			local cx, cy = MapCursor.arcControl(100, 500, 300, 500, 1)
			t.expect(cx).toBe(200)
			t.expect(cy).toBeCloseTo(500 - (0.55 * 200 + 40), 1e-9)
			local _, far = MapCursor.arcControl(0, 800, 1000, 600, 1)
			t.expect(far).toBeCloseTo(600 - 220, 1e-9)
			local bx, by = MapCursor.bezier(0, 0, 50, -100, 100, 0, 0)
			t.expect(bx).toBe(0)
			t.expect(by).toBe(0)
			bx, by = MapCursor.bezier(0, 0, 50, -100, 100, 0, 1)
			t.expect(bx).toBe(100)
			t.expect(by).toBe(0)
		end)
	end)
end
