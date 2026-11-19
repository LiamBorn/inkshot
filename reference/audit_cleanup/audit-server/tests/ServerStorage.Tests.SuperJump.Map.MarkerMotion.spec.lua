--!strict
--[[
	SuperJump/Map/MarkerMotion (2026-10-16, Figma InkShot "Teleporting" 994:3551; reference/teleport_inkshot/PLAN.md
	§3 M6-M16, §5 A3 / A8) — the Super Jump map's InkShot marker motion:
	  * MarkerMotion (pure): the drop (fall, stem, key cap pop, name), the drop order, the ground splat drying to the
	    dot, the squash spring (frame-rate proof), the bob, the shake, the pop-off and its stagger, the flood over the
	    charge, the toast, the respawn punch, the arc's lob / draw-in / marching dots / blobs, the ring cursor.
	  * TargetPins: Pin.InCombat from the record, the snapshot's reader or the replicated attribute; never the base or
	    a splatted teammate.
	  * MapView with the designer's marker (skips without the StageMapScreen template) on a fixed clock: markers drop in
	    on the open (not grabbable mid-air), splat the ground (white for the base), bob; hover rings the well, lifts the
	    key cap, draws the ink arc and locks the ring cursor; a refusal shakes and toasts; a pick floods the well and
	    dims the rest; a respawn bursts; in combat pulses red; the close pops them off; a first frame already open has
	    no entrance.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Folder = Controllers.MapController
local MapCamera = require(Folder.MapCamera) :: any
local MapProjection = require(Folder.MapProjection) :: any
local MapView = require(Folder.MapView) :: any
local MarkerMotion = require(Folder.MapView.MarkerMotion) :: any
local TargetPins = require(Folder.TargetPins) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local T = MarkerMotion.Tuning
local EPS = 1e-6
local TEAM = Color3.fromRGB(166, 240, 26)

local function marker(): GuiObject?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local screen = if folder ~= nil then folder:FindFirstChild("StageMapScreen") else nil
	local found = if screen ~= nil then screen:FindFirstChild("Marker1", true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function pin(index: number, kind: string, label: string, valid: boolean, status: string?, inCombat: boolean?): any
	return {
		Index = index,
		Kind = kind,
		CombatantId = if kind == "Combatant" then index * 10 else nil,
		Label = label,
		Alive = status == nil or status == "" or status == "↑",
		Jumping = status == "↑",
		Status = status or "",
		Valid = valid,
		InCombat = inCombat,
	}
end

-- A diorama view on the template's marker, a Tidewater-sized stage seen from the fitted overhead camera.
local function scene(template: GuiObject): (any, Instance, any, (Vector3) -> (number, number, boolean))
	local host = Instance.new("Folder")
	local view = MapView.new(host, function(_index: number) end)
	view:SetDiorama(template)
	local viewport = Vector2.new(1920, 1080)
	local stage = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 }
	local fit = MapCamera.fit(stage, Vector3.zAxis, viewport.X / viewport.Y)
	local pose = MapCamera.pose(fit, 0, 0)
	local function project(world: Vector3): (number, number, boolean)
		return MapCamera.toScreen(pose, fit.Fov, viewport, world)
	end
	local frame: any = {
		K = 0,
		Viewport = viewport,
		Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1),
		Pins = {
			pin(1, "Combatant", "Ally", true),
			pin(2, "Combatant", "Splatted", false, "4"),
			pin(3, "Combatant", "Brawler", true, nil, true),
			pin(0, "Spawn", "BASE", true),
		},
		PinWorld = {
			[1] = Vector3.new(-80, 0, 20),
			[2] = Vector3.new(60, 0, -60),
			[3] = Vector3.new(-40, 10, -140),
			[0] = Vector3.new(0, 9.2, 156.8),
		},
		SelfWorld = Vector3.new(10, 0, 60),
		SelfFacing = Vector3.new(1, 0, 0),
		Hover = nil,
		Cursor = Vector2.new(400, 900),
		ShowArc = false,
		TeamColor = TEAM,
		Marks = {},
		Pads = {},
		Title = "",
		Hint = "",
		ShowHeader = false,
		Planning = false,
		PlannedIndex = nil,
		ServerNow = 0,
		Project = project,
		PinAvatar = {},
		KeyText = { [0] = "0", [1] = "1", [2] = "2", [3] = "3" },
		Clock = 0,
	}
	return view, host, frame, project
end

return function(t: TestKit.Context)
	t.describe("the curves (MarkerMotion, pure)", function()
		t.it("drops a marker 150 px onto its spot: gravity fall, stem drawing down, key cap pop, name fading in", function()
			local before = MarkerMotion.drop(-0.01)
			t.expect(before.Offset).toBeCloseTo(-T.DropHeight, EPS)
			t.expect(before.Alpha).toBe(0)
			t.expect(before.Stem).toBe(0)
			t.expect(before.Key).toBe(0)
			t.expect(before.Name).toBe(0)
			-- gravity: a quarter of the way down at half the fall time
			t.expect(MarkerMotion.drop(T.FallTime / 2).Offset).toBeCloseTo(-T.DropHeight * 0.75, 1e-3)
			local landed = MarkerMotion.drop(T.FallTime)
			t.expect(landed.Offset).toBeCloseTo(0, EPS)
			t.expect(landed.Stem).toBe(1)
			t.expect(landed.Alpha).toBe(1)
			-- the key cap pops past 1 (InkSplat Dot) and settles; the name is in by 0.3 s
			local peak = 0
			for i = 0, 60 do
				peak = math.max(peak, MarkerMotion.drop(i / 100).Key)
			end
			t.expect(peak > 1.1 and peak <= 1.15 + EPS).toBe(true)
			t.expect(MarkerMotion.drop(0.5).Key).toBeCloseTo(1, EPS)
			t.expect(MarkerMotion.drop(0.3).Name).toBeCloseTo(1, EPS)
			-- at rest (no entrance)
			local rest = MarkerMotion.drop(math.huge)
			t.expect(rest.Offset).toBeCloseTo(0, EPS)
			t.expect(rest.Key).toBeCloseTo(1, EPS)
			t.expect(rest.Name).toBe(1)
		end)

		t.it("staggers the drop: teammates 1-3, the base, then 4 and on, 0.06 s apart from +0.34 s", function()
			t.expect(MarkerMotion.dropOrder(1, 4)).toBe(0)
			t.expect(MarkerMotion.dropOrder(3, 4)).toBe(2)
			t.expect(MarkerMotion.dropOrder(0, 4)).toBe(3)
			t.expect(MarkerMotion.dropOrder(4, 4)).toBe(4)
			t.expect(MarkerMotion.dropOrder(0, 2)).toBe(2)
			t.expect(MarkerMotion.landDelay(0)).toBeCloseTo(0.34, EPS)
			t.expect(MarkerMotion.landDelay(3)).toBeCloseTo(0.52, EPS)
		end)

		t.it("splats the ground under the foot and dries it to the ground dot", function()
			local scale, alpha = MarkerMotion.splat(-0.1)
			t.expect(scale).toBe(0)
			t.expect(alpha).toBe(0)
			local peak = 0
			for i = 1, 50 do
				peak = math.max(peak, (MarkerMotion.splat(i / 100)))
			end
			t.expect(peak).toBeCloseTo(1.12, 0.01)
			local dried, driedAlpha, turn = MarkerMotion.splat(2)
			t.expect(dried).toBeCloseTo(T.SplatDot, EPS)
			t.expect(driedAlpha).toBeCloseTo(T.SplatAlpha, EPS)
			t.expect(turn).toBeCloseTo(0, EPS)
			t.expect((MarkerMotion.splat(math.huge))).toBeCloseTo(T.SplatDot, EPS)
		end)

		t.it("squashes on a spring that lands alike at any frame rate", function()
			local function run(fps: number): (number, number)
				local x, v, top = T.SquashFrom, 0, 0
				for _ = 1, math.round(0.6 * fps) do
					x, v = MarkerMotion.stepSpring(x, v, 1, T.SquashK, T.SquashC, 1 / fps)
					top = math.max(top, x)
				end
				return x, top
			end
			local at60, top60 = run(60)
			local at240 = run(240)
			local at30 = run(30)
			t.expect(at60).toBeCloseTo(at240, 1e-6)
			t.expect(at30).toBeCloseTo(at240, 1e-6)
			t.expect(top60 > 1.05).toBe(true) -- it overshoots (a jelly squash) ...
			t.expect(at60).toBeCloseTo(1, 0.03) -- ... and settles
			t.expect(MarkerMotion.squashWidth(0.7)).toBeCloseTo(1 / math.sqrt(0.7), EPS)
			-- eases: about 95 % of the way in its time
			t.expect(MarkerMotion.stepEase(0, 1, 0.1, 0.14, 0.1)).toBeCloseTo(1 - math.exp(-3), 1e-6)
		end)

		t.it("bobs, shakes, punches and pops off within their sizes", function()
			t.expect(MarkerMotion.bob(1.3, 2, 0)).toBe(0) -- eases in once it stands
			for i = 0, 40 do
				t.expect(math.abs(MarkerMotion.bob(i / 10, i % 4, 5)) <= T.Bob + EPS).toBe(true)
				t.expect(math.abs(MarkerMotion.shake(i / 100)) <= T.Shake + EPS).toBe(true)
			end
			t.expect(MarkerMotion.shake(0)).toBe(0)
			t.expect(MarkerMotion.shake(T.ShakeTime)).toBe(0)
			t.expect(math.abs(MarkerMotion.shake(0.03)) > 5).toBe(true)
			-- respawn: x1.2 punch and an ink burst that fades
			local punchPeak, burstPeak = 1, 0
			for i = 0, 100 do
				local punch, _, alpha = MarkerMotion.respawn(i / 100)
				punchPeak, burstPeak = math.max(punchPeak, punch), math.max(burstPeak, alpha)
			end
			t.expect(punchPeak).toBeCloseTo(T.PopPeak, 0.01)
			t.expect(burstPeak).toBeCloseTo(0.9, 0.02)
			local _, _, gone = MarkerMotion.respawn(1)
			t.expect(gone).toBe(0)
			-- pop-off: x1.25, then nothing
			local scale, alpha = MarkerMotion.popOff(T.ClosePop * T.CloseUp)
			t.expect(scale).toBeCloseTo(T.ClosePeak, EPS)
			t.expect(alpha).toBeCloseTo(1, EPS)
			scale, alpha = MarkerMotion.popOff(T.ClosePop)
			t.expect(scale).toBeCloseTo(0, EPS)
			t.expect(alpha).toBeCloseTo(0, EPS)
			t.expect((MarkerMotion.popOff(0))).toBe(1)
		end)

		t.it("pops a crowd off 0.03 s apart, squeezed to finish before the map shuts", function()
			t.expect(MarkerMotion.closeStagger(5, 0.34)).toBeCloseTo(0.03, EPS)
			local stagger = MarkerMotion.closeStagger(11, 0.34)
			t.expect(stagger < 0.03).toBe(true)
			t.expect(10 * stagger + T.ClosePop <= 0.34 + EPS).toBe(true)
		end)

		t.it("floods the well over the 0.75 s charge with a wavy surface and bubbles", function()
			t.expect(MarkerMotion.ChargeTime).toBeCloseTo(0.75, EPS)
			t.expect(MarkerMotion.floodLevel(0)).toBe(0)
			t.expect(MarkerMotion.floodLevel(MarkerMotion.ChargeTime / 2)).toBeCloseTo(T.FloodOver / 2, 1e-6)
			t.expect(MarkerMotion.floodLevel(MarkerMotion.ChargeTime) >= 1).toBe(true)
			for i = 0, 10 do
				local y = MarkerMotion.surface(0.5, i / 10, i * 0.13)
				t.expect(math.abs(y - 0.5) <= T.WaveHeight + EPS).toBe(true)
			end
			local _, _, hidden = MarkerMotion.bubble(0.3, 1, 0.1)
			t.expect(hidden).toBe(0) -- no bubbles in a shallow pool
			for k = 1, 3 do
				local x, y = MarkerMotion.bubble(1.7, k, 0.9)
				t.expect(x > 0 and x < 1 and y > 0 and y < 1).toBe(true)
			end
		end)

		t.it("toasts why a pick was refused", function()
			t.expect(MarkerMotion.toastText(false, false, "4")).toBe("Respawning in 4")
			t.expect(MarkerMotion.toastText(false, false, "X")).toBe("Splatted")
			t.expect(MarkerMotion.toastText(true, true, "↑")).toBe("Super jumping")
			t.expect(MarkerMotion.toastText(true, false, "")).toBeNil()
			local alpha, rise = MarkerMotion.toast(0.05)
			t.expect(alpha).toBeCloseTo(0.5, 1e-6)
			t.expect(rise > 0).toBe(true)
			alpha = MarkerMotion.toast(0.6)
			t.expect(alpha).toBe(1)
			alpha = MarkerMotion.toast(T.ToastTime)
			t.expect(alpha).toBe(0)
		end)

		t.it("lobs the arc up the screen, draws it in and marches its dots toward the target", function()
			-- a level jump bows up the screen; the lift stops at 170 design px
			local cx, cy = MarkerMotion.lobControl(100, 500, 900, 500, 1)
			t.expect(cx).toBeCloseTo(500, EPS)
			t.expect(cy < 500).toBe(true)
			t.expect(500 - cy).toBeCloseTo(T.LobMax * 1.25, 1e-6)
			local _, shortY = MarkerMotion.lobControl(100, 500, 200, 500, 1)
			t.expect(500 - shortY).toBeCloseTo((100 * T.LobPerLength + T.LobBase) * 1.25, 1e-6)
			-- drawn in over 0.22 s: the sub-curve ends on the target
			t.expect(MarkerMotion.arcIn(0)).toBe(0)
			t.expect(MarkerMotion.arcIn(T.ArcDraw)).toBeCloseTo(1, EPS)
			local scx, scy, ex, ey = MarkerMotion.subCurve(0, 0, 50, -80, 100, 0, 1)
			t.expect(scx).toBeCloseTo(50, EPS)
			t.expect(scy).toBeCloseTo(-80, EPS)
			t.expect(ex).toBeCloseTo(100, EPS)
			t.expect(ey).toBeCloseTo(0, EPS)
			local hx, hy = MarkerMotion.subCurve(0, 0, 50, -80, 100, 0, 0.5)
			t.expect(hx).toBeCloseTo(25, EPS)
			t.expect(hy).toBeCloseTo(-40, EPS)
			-- dots every 20 px, moving at 70 px/s
			local dots = MarkerMotion.dotDistances(100, 20, 70, 0, 48)
			t.expect(#dots).toBe(5)
			t.expect(dots[1]).toBe(0)
			local later = MarkerMotion.dotDistances(100, 20, 70, 0.1, 48)
			t.expect(later[1]).toBeCloseTo(7, 1e-6)
			t.expect(#MarkerMotion.dotDistances(10000, 20, 70, 0, 48)).toBe(48)
			-- it thickens over the charge; the blobs run down it one after another
			t.expect(MarkerMotion.arcWidth(1)).toBe(T.ArcWidth + T.ArcWidthPick)
			t.expect((MarkerMotion.blob(0.05, 1))).toBeNil()
			local u, radius = MarkerMotion.blob(0.35, 1)
			t.expect(u).toBeCloseTo(0.5, 1e-6)
			t.expect(radius).toBeCloseTo(T.BlobSize + T.BlobSwell, 1e-6)
			t.expect((MarkerMotion.blob(0.35, 5))).toBeNil()
		end)

		t.it("rings the cursor, bigger when it locks onto a well or the X, pulses rings", function()
			t.expect(MarkerMotion.cursorRadius(0, false, 10)).toBe(T.CursorRadius)
			t.expect(MarkerMotion.cursorRadius(1, false, 10)).toBe(T.CursorLock)
			t.expect(MarkerMotion.cursorRadius(1, true, 10)).toBe(T.CursorLockClose)
			t.expect(MarkerMotion.cursorRadius(0, false, 0.03) < T.CursorRadius).toBe(true) -- a click squashes it
			local _, faded = MarkerMotion.trail(1, 100, 1)
			t.expect(faded).toBe(0) -- no streak while locked
			local _, streak = MarkerMotion.trail(1, 100, 0)
			t.expect(streak).toBeCloseTo(T.TrailAlpha, 1e-6)
			-- in combat: 1.4 Hz
			local scale, alpha = MarkerMotion.combatRing(0)
			t.expect(scale).toBeCloseTo(0.9, EPS)
			t.expect(alpha).toBeCloseTo(0.9, EPS)
			local now, later = MarkerMotion.combatRing(0.2), MarkerMotion.combatRing(0.2 + 1 / T.CombatHz)
			t.expect(later).toBeCloseTo(now, 1e-6)
			local hoverScale, hoverAlpha = MarkerMotion.hoverRing(1)
			t.expect(hoverScale).toBe(1)
			t.expect(hoverAlpha).toBeCloseTo(0.95, EPS)
		end)
	end)

	t.describe("in combat (TargetPins)", function()
		t.it("marks a teammate in combat from its record, never the base or a splatted one", function()
			local records = {
				{ Id = 1, TeamId = 1, State = 1, Alive = true, DisplayName = "Me" },
				{ Id = 2, TeamId = 1, State = 1, Alive = true, DisplayName = "Fighter", InCombat = true },
				{ Id = 3, TeamId = 1, State = 1, Alive = true, DisplayName = "Calm" },
				{ Id = 4, TeamId = 1, State = 13, Alive = false, DisplayName = "Down", InCombat = true },
				{ Id = 5, TeamId = 2, State = 1, Alive = true, DisplayName = "Enemy", InCombat = true },
			}
			local reads: { number } = {}
			local result = TargetPins.build({
				LocalId = 1,
				Records = records,
				HasPad = true,
				ControlsLocked = false,
				Busy = false,
				Now = 0,
				InCombat = function(id: number): boolean
					table.insert(reads, id)
					return id == 3
				end,
			})
			t.expect(TargetPins.find(result, 1).InCombat).toBe(true) -- the record says so
			t.expect(TargetPins.find(result, 2).InCombat).toBe(true) -- the reader says so
			t.expect(TargetPins.find(result, 3).InCombat).toBe(false) -- splatted
			t.expect(TargetPins.find(result, 0).InCombat).toBe(false) -- the base
			t.expect(table.find(reads, 2)).toBeNil() -- the record's own value wins
			-- the replicated attribute: an unknown combatant reads false
			t.expect(TargetPins.readInCombat(-987654)).toBe(false)
		end)
	end)

	t.describe("the markers' InkShot motion (MapView with the designer's marker)", function()
		t.it("drops the markers in on the open, splats the ground, bobs, and pops them off on the close", function()
			local template = marker()
			if template == nil then
				return -- no Teleporting StageMapScreen in this place
			end
			local view, host, frame, project = scene(template)
			local gui = host:FindFirstChildOfClass("ScreenGui") :: ScreenGui
			local overlay = gui:FindFirstChild("Overlay") :: Instance
			local function step(clock: number)
				frame.Clock = clock
				frame.K = math.clamp(clock / 0.42, 0, 1)
				view:Update(frame)
			end
			step(1 / 60) -- tap M: the map starts opening
			local group = overlay:FindFirstChild("Marker1") :: CanvasGroup
			local px, py = project(frame.PinWorld[1])
			-- before its turn: see-through and not grabbable
			step(0.2)
			t.expect(group.GroupTransparency).toBeCloseTo(1, 1e-3)
			local _, _, grabbable = view:GetPinScreen(1)
			t.expect(grabbable).toBe(false)
			-- mid-fall: above its spot (the logical foot stays on it)
			step(0.34 + 0.1)
			t.expect(group.Position.Y.Offset < py - 20).toBe(true)
			local x, y = view:GetPinScreen(1)
			t.expect(x).toBeCloseTo(px, 1e-3)
			t.expect(y).toBeCloseTo(py, 1e-3)
			-- landed: on its spot (give or take the bob), grabbable, its splat dried to the dot in team ink
			for clock = 0.5, 1.6, 1 / 30 do
				step(clock)
			end
			t.expect(math.abs(group.Position.Y.Offset - py) <= T.Bob + 1).toBe(true)
			t.expect(group.GroupTransparency).toBeCloseTo(0, 1e-3)
			_, _, grabbable = view:GetPinScreen(1)
			t.expect(grabbable).toBe(true)
			local splat = overlay:FindFirstChild("Marker1Splat") :: ImageLabel
			t.expect(splat.Visible).toBe(true)
			t.expect(splat.ImageColor3).toBe(TEAM)
			t.expect(splat.Size.X.Offset).toBeCloseTo(T.SplatWidth * T.SplatDot * 0.8, 1)
			t.expect((overlay:FindFirstChild("MarkerBaseSplat") :: ImageLabel).ImageColor3).toBe(Color3.new(1, 1, 1))
			local body = group:FindFirstChild("Body") :: GuiObject
			t.expect(((body:FindFirstChild("Keycap") :: GuiObject):FindFirstChild("PopScale") :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			-- the bob moves it
			local seen: { [number]: boolean } = {}
			for clock = 1.6, 3.2, 0.1 do
				step(clock)
				seen[group.Position.Y.Offset] = true
			end
			local positions = 0
			for _ in seen do
				positions += 1
			end
			t.expect(positions >= 3).toBe(true)
			-- close: they pop off (x1.25 first) before the map shuts
			local scale = group:FindFirstChildOfClass("UIScale") :: UIScale
			local function closeStep(clock: number)
				frame.Clock = clock
				frame.K = math.clamp(1 - (clock - 3.2) / 0.34, 0, 1)
				view:Update(frame)
			end
			closeStep(3.2 + 1 / 60)
			closeStep(3.2 + 0.07)
			t.expect(scale.Scale > 1.05).toBe(true)
			closeStep(3.2 + 0.33)
			t.expect(group.GroupTransparency).toBeCloseTo(1, 1e-2)
			closeStep(3.6)
			t.expect(gui.Enabled).toBe(false)
			view:Destroy()
			host:Destroy()
		end)

		t.it("rings, lifts and arcs toward a hovered marker; a refusal shakes and toasts; a pick floods the well", function()
			local template = marker()
			if template == nil then
				return
			end
			local view, host, frame = scene(template)
			local gui = host:FindFirstChildOfClass("ScreenGui") :: ScreenGui
			local overlay = gui:FindFirstChild("Overlay") :: Instance
			frame.K = 1 -- already open: no entrance
			frame.Clock = 10
			view:Update(frame)
			local group = overlay:FindFirstChild("Marker1") :: CanvasGroup
			local _, _, grabbable = view:GetPinScreen(1)
			t.expect(grabbable).toBe(true)
			t.expect(group.GroupTransparency).toBeCloseTo(0, 1e-3)
			-- the teammate in combat pulses red without a hover
			local combatRing = overlay:FindFirstChild("Marker3Ring") :: Frame
			t.expect(combatRing.Visible).toBe(true)
			t.expect((combatRing:FindFirstChildOfClass("UIStroke") :: UIStroke).Color).toBe(Color3.fromRGB(255, 75, 75))
			-- hover: the ring in team ink, the key cap up, the arc, the cursor locks on (dashed)
			local keycap = (group:FindFirstChild("Body") :: Instance):FindFirstChild("Keycap") :: GuiObject
			local keyHome = keycap.Position.Y.Scale
			frame.Hover = 1
			frame.ShowArc = true
			for clock = 10, 10.5, 1 / 30 do
				frame.Clock = clock
				view:Update(frame)
			end
			local ring = overlay:FindFirstChild("Marker1Ring") :: Frame
			t.expect(ring.Visible).toBe(true)
			t.expect((ring:FindFirstChildOfClass("UIStroke") :: UIStroke).Color).toBe(TEAM)
			t.expect(keycap.Position.Y.Scale < keyHome - 0.02).toBe(true)
			t.expect(group.ZIndex).toBe(80)
			t.expect((overlay:FindFirstChild("ArcInk") :: GuiObject).Visible).toBe(true)
			t.expect((overlay:FindFirstChild("ArcDots") :: GuiObject).Visible).toBe(true)
			t.expect((overlay:FindFirstChild("LandRing") :: GuiObject).Visible).toBe(true)
			t.expect((overlay:FindFirstChild("GroundRing") :: GuiObject).Visible).toBe(true)
			local cursor = gui:FindFirstChild("InkCursor") :: Frame
			t.expect(cursor.Visible).toBe(true)
			t.expect((cursor:FindFirstChild("Dash1") :: GuiObject).Visible).toBe(true)
			t.expect((gui:FindFirstChild("Cursor") :: GuiObject).Visible).toBe(false) -- the classic ring stays hidden
			-- refused (splatted): shake, a red key cap, "Respawning in 4"
			local splatted = overlay:FindFirstChild("Marker2") :: CanvasGroup
			local restX = splatted.Position.X.Offset
			view:Flash(2, false)
			frame.Clock = 10.53
			view:Update(frame)
			t.expect(math.abs(splatted.Position.X.Offset - restX) >= 2).toBe(true)
			local redKey = ((splatted:FindFirstChild("Body") :: Instance):FindFirstChild("Keycap") :: Instance):FindFirstChildOfClass("UIGradient")
			if redKey ~= nil then
				t.expect(redKey.Color.Keypoints[1].Value).toBe(Color3.fromRGB(255, 138, 138))
			end
			local toast = overlay:FindFirstChild("MapToast") :: TextLabel
			t.expect(toast.Visible).toBe(true)
			t.expect(toast.Text).toBe("Respawning in 4")
			-- pick: the well floods over the charge; with every pin busy the others dim but keep their colour
			view:Flash(1, true)
			for _, p in frame.Pins do
				p.Valid = false
			end
			frame.ShowArc = false
			for clock = 10.53, 10.53 + 0.8, 1 / 30 do
				frame.Clock = clock
				view:Update(frame)
			end
			local flood = group:FindFirstChild("Flood", true) :: Frame
			t.expect(flood.Visible).toBe(true)
			t.expect((overlay:FindFirstChild("ArcInk") :: GuiObject).Visible).toBe(true) -- the arc stays on the pick
			local other = overlay:FindFirstChild("Marker3") :: CanvasGroup
			t.expect(other.GroupTransparency > 0.4).toBe(true)
			t.expect(other.GroupColor3).toBe(Color3.new(1, 1, 1))
			-- the jump ends (the pins can be picked again): the flood drains
			for _, p in frame.Pins do
				p.Valid = p.Index ~= 2
			end
			for clock = 11.4, 12, 1 / 30 do
				frame.Clock = clock
				view:Update(frame)
			end
			t.expect(flood.Visible).toBe(false)
			-- a respawn: x1.2 punch and an ink burst
			local marker2 = overlay:FindFirstChild("Marker2") :: CanvasGroup
			frame.Pins[2] = pin(2, "Combatant", "Splatted", true)
			frame.Clock = 12.05
			view:Update(frame)
			frame.Clock = 12.1
			view:Update(frame)
			t.expect((marker2:FindFirstChildOfClass("UIScale") :: UIScale).Scale > 1.02).toBe(true)
			t.expect((overlay:FindFirstChild("Marker2Splat") :: ImageLabel).Size.X.Offset > T.SplatWidth * T.SplatDot * 0.8 + 2).toBe(true)
			view:Destroy()
			host:Destroy()
		end)
	end)
end
