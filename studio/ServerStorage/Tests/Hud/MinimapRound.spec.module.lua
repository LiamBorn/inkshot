--!strict
--[[
	Hud/MinimapRound (2026-10-19, Trythis HUD; reference/gameplay_hud_trythis/PLAN.md §4 P2-P6, D9-D11,
	build/minimap/CHANGES.md): MapController.MinimapView's round mode on detached cards (never parented to the
	DataModel): the MapStyle switch and today's card without it, the zoom, the centring maths, heading-up turning and its
	easing, upright markers, rim clamps, the splat X / respawn ping (P3), enemy surface / dive (P4), flags (P6, D11) and
	their data, north-up (MapTurn = false), the dead arrow, and the still-scene rule (nothing written while nothing
	changes, so the MapClip CanvasGroup never redraws for nothing). Clocks are explicit (frame.Now / Step(now)).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MinimapView = require(Folder.MinimapView) :: any
local MapProjection = require(Folder.MapProjection) :: any
local ROUND = MinimapView.Round

local PINK = Color3.fromHex("fd3ae4")
local LIME = Color3.fromHex("a2f00c")
-- TidewaterPlaza's bounds (200 x 352 studs); +X right and +Z down, so north (-Z) is up on the unturned map
local PROJECTION = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1)
local VIEW = 144 -- studs across the circle on this map (radius 72)
local ME = Vector3.new(20, 0, 60)
local NORTH = Vector3.new(0, 0, -1)
local EAST = Vector3.new(1, 0, 0)

type Mount = { View: any, Card: Frame, Destroy: () -> () }

-- Minimap (the card, with the switches) > MapScreen > MapClip (a CanvasGroup) > the view's root, as the HUD mounts it
local function mount(style: string?, turn: boolean?): Mount
	local card = Instance.new("Frame")
	card.Name = "Minimap"
	if style ~= nil then
		card:SetAttribute("MapStyle", style)
	end
	if turn ~= nil then
		card:SetAttribute("MapTurn", turn)
	end
	local screen = Instance.new("Frame")
	screen.Name = "MapScreen"
	screen.Parent = card
	local clip = Instance.new("CanvasGroup")
	clip.Name = "MapClip"
	clip.Parent = screen
	local view = MinimapView.new()
	view.Root.Parent = clip
	return {
		View = view,
		Card = card,
		Destroy = function()
			view:Destroy()
			card:Destroy()
		end,
	}
end

local function dot(id: number, offset: Vector3, ally: boolean): any
	return { Id = id, Position = ME + offset, Color = if ally then PINK else LIME, Ally = ally }
end

-- one MinimapFrame at view time `now`; overrides replace fields (Dead = true drops SelfWorld)
local function frame(now: number, overrides: { [string]: any }?): any
	local f: { [string]: any } = {
		Projection = PROJECTION,
		SelfWorld = ME,
		SelfFacing = NORTH,
		TeamColor = PINK,
		Dots = {},
		Pads = {},
		Marks = {},
		ServerNow = 1000 + now,
		Flags = {},
		CameraLook = NORTH,
		Now = now,
	}
	for key, value in overrides or {} do
		f[key] = value
	end
	if f.Dead then
		f.SelfWorld = nil
	end
	return f
end

local function findById(list: { any }, id: any): any
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function fromMiddle(item: any): number
	return math.sqrt((item.X - 0.5) ^ 2 + (item.Y - 0.5) ^ 2)
end

local function lookAt(degrees: number): Vector3
	local r = math.rad(degrees)
	return Vector3.new(math.sin(r), 0, -math.cos(r))
end

return function(t: TestKit.Context)
	t.describe("MinimapView round mode (Trythis map)", function()
		t.it("keeps today's card when the card has no MapStyle = Round (the old template)", function()
			local m = mount(nil)
			local content = Instance.new("Frame")
			m.View:SetRaster(content)
			m.View:Update(frame(0, { Dots = { dot(2, Vector3.new(10, 0, 0), true) } }))
			local root = m.View.Root
			t.expect(m.View:Inspect().Style).toBe("Card")
			t.expect(root:FindFirstChild("Round")).toBeNil() -- nothing round is even built
			t.expect(root.Fit.Visible).toBe(true)
			t.expect(content.Parent).toBe(root.Fit.Turf)
			t.expect(root.ClipsDescendants).toBe(true)
			t.expect(root.Fit.Dot1.Visible).toBe(true) -- the card's own dot, as before
			-- another MapStyle value is still the card (re-read once a second while no card was found)
			m.Card:SetAttribute("MapStyle", "Card")
			m.View:Update(frame(2))
			t.expect(m.View:Inspect().Style).toBe("Card")
			m.Destroy()
		end)

		t.it("turns round on MapStyle = Round, moves the raster into a nested CanvasGroup, and goes back without it", function()
			local m = mount("Round")
			local content = Instance.new("Frame")
			m.View:SetRaster(content)
			m.View:Update(frame(0))
			local root = m.View.Root
			local round = root:FindFirstChild("Round") :: Frame
			t.expect(m.View:Inspect().Style).toBe("Round")
			t.expect(round.Visible).toBe(true)
			t.expect(root.Fit.Visible).toBe(false)
			t.expect(content.Parent).toBe(round.Map.Heading.World.Turf)
			t.expect(round.Map.Heading.World:IsA("CanvasGroup")).toBe(true)
			t.expect(root.ClipsDescendants).toBe(false) -- the round MapClip clips
			-- a new raster while round lands in the round turf; the old one is let go
			local content2 = Instance.new("Frame")
			m.View:SetRaster(content2)
			t.expect(content.Parent).toBeNil()
			t.expect(content2.Parent).toBe(round.Map.Heading.World.Turf)
			m.Card:SetAttribute("MapStyle", nil)
			m.View:Update(frame(1))
			t.expect(m.View:Inspect().Style).toBe("Card")
			t.expect(round.Visible).toBe(false)
			t.expect(root.Fit.Visible).toBe(true)
			t.expect(content2.Parent).toBe(root.Fit.Turf)
			t.expect(root.ClipsDescendants).toBe(true)
			m.Destroy()
		end)

		t.it("zooms to 36 % of the map's shorter side (56..100 studs), or to the card's MapRadius", function()
			t.expect(MinimapView.autoRadius(200, 352)).toBeCloseTo(72, 1e-9) -- TidewaterPlaza
			t.expect(MinimapView.autoRadius(272.2, 478.7)).toBeCloseTo(97.99, 0.01) -- TestingMap
			t.expect(MinimapView.autoRadius(100, 100)).toBe(ROUND.MinRadius)
			t.expect(MinimapView.autoRadius(600, 900)).toBe(ROUND.MaxRadius)
			local m = mount("Round")
			m.View:Update(frame(0))
			local info = m.View:Inspect()
			t.expect(info.RadiusStuds).toBeCloseTo(72, 1e-9)
			t.expect(info.MapSize.W).toBeCloseTo(200 / VIEW, 1e-9)
			t.expect(info.MapSize.H).toBeCloseTo(352 / VIEW, 1e-9)
			m.Card:SetAttribute("MapRadius", 50)
			m.View:Update(frame(0.05))
			info = m.View:Inspect()
			t.expect(info.RadiusStuds).toBe(50)
			t.expect(info.MapSize.W).toBeCloseTo(2, 1e-9)
			t.expect(m.View.Root.Round.Map.Heading.World.Size).toEqual(UDim2.fromScale(2, 3.52))
			m.Destroy()
		end)

		t.it("puts your map point in the middle and every other point where the turned map draws it", function()
			local m = mount("Round")
			for k, me in { Vector3.new(20, 0, 60), Vector3.new(-90, 0, -170), Vector3.zero } do
				m.View:Update(frame(k * 10, { SelfWorld = me, CameraLook = lookAt(45) }))
				local info = m.View:Inspect()
				local heading = m.View.Root.Round.Map.Heading
				local world = heading.World
				local su, sv = MapProjection.worldToUv(PROJECTION, me)
				t.expect(info.Self.U).toBeCloseTo(su, 1e-9)
				t.expect(info.Self.V).toBeCloseTo(sv, 1e-9)
				-- in the heading frame (circle widths): the World's corner + your uv x its size = the middle
				t.expect(world.Position.X.Scale + su * world.Size.X.Scale).toBeCloseTo(0.5, 1e-6)
				t.expect(world.Position.Y.Scale + sv * world.Size.Y.Scale).toBeCloseTo(0.5, 1e-6)
				t.expect(heading.Rotation).toBeCloseTo(-45, 1e-6)
				-- a point 30 studs east lands where the turned frame puts it, and toCircle (the markers) agrees
				local pu, pv = MapProjection.worldToUv(PROJECTION, me + Vector3.new(30, 0, 0))
				local lx = world.Position.X.Scale + pu * world.Size.X.Scale - 0.5
				local ly = world.Position.Y.Scale + pv * world.Size.Y.Scale - 0.5
				local rx, ry = MinimapView.rotate(lx, ly, heading.Rotation)
				local cx, cy = MinimapView.toCircle(pu, pv, su, sv, world.Size.X.Scale, world.Size.Y.Scale, heading.Rotation)
				t.expect(0.5 + rx).toBeCloseTo(cx, 1e-6)
				t.expect(0.5 + ry).toBeCloseTo(cy, 1e-6)
				t.expect(math.sqrt(rx * rx + ry * ry)).toBeCloseTo(30 / VIEW, 1e-6)
			end
			m.Destroy()
		end)

		t.it("turns the map so the camera's facing points up, easing with tau 0.12 s the short way round", function()
			local m = mount("Round")
			m.View:Update(frame(0, { CameraLook = NORTH }))
			t.expect(m.View:Inspect().Heading).toBeCloseTo(0, 1e-9)
			m.View:Update(frame(0.01, { CameraLook = EAST })) -- the camera turns 90 degrees right
			m.View:Step(0.13)
			t.expect(m.View:Inspect().Heading).toBeCloseTo(90 * (1 - math.exp(-0.13 / ROUND.HeadingTau)), 0.01)
			for k = 1, 40 do
				m.View:Step(0.13 + k * 0.05)
			end
			local info = m.View:Inspect()
			t.expect(info.Heading).toBeCloseTo(90, 1e-9)
			t.expect(info.MapRotation).toBeCloseTo(-90, 1e-6)
			-- what is straight ahead (east) is straight up on the circle
			m.View:Update(frame(2.5, { CameraLook = EAST, Dots = { dot(7, Vector3.new(40, 0, 0), false) } }))
			local foe = m.View:Inspect().Foes[1]
			t.expect(foe.X).toBeCloseTo(0.5, 1e-6)
			t.expect(foe.Y).toBeCloseTo(0.5 - 40 / VIEW, 1e-6)
			-- 170 -> -170 eases through 180, never back through 0
			m.View:Update(frame(3, { CameraLook = lookAt(170) }))
			for k = 1, 40 do
				m.View:Step(3 + k * 0.05)
			end
			t.expect(m.View:Inspect().Heading).toBeCloseTo(170, 1e-6)
			m.View:Update(frame(5.1, { CameraLook = lookAt(-170) }))
			for k = 1, 3 do
				m.View:Step(5.1 + k * 0.03)
				t.expect(math.abs(m.View:Inspect().Heading) > 170).toBe(true)
			end
			m.Destroy()
		end)

		t.it("keeps markers, your arrow and the cone upright: only the map's Heading frame turns", function()
			local m = mount("Round")
			m.View:Update(frame(0, { CameraLook = EAST, Dots = { dot(2, Vector3.new(10, 0, -10), true), dot(7, Vector3.new(-10, 0, 10), false) } }))
			local round = m.View.Root.Round
			t.expect(round.Map.Heading.Rotation).toBeCloseTo(-90, 1e-6)
			t.expect(round.Markers.Parent).toBe(round) -- not under the turning frame
			t.expect(round.Markers.Mate1.Rotation).toBe(0)
			t.expect(round.Markers.Foe1.Rotation).toBe(0)
			t.expect(round.Markers.Foe1.Diamond.Rotation).toBe(45) -- a diamond, always
			t.expect(round.Fixed.Rotation).toBe(0)
			t.expect(round.Fixed.Visible).toBe(true)
			-- its own outlines: no BaseThickness for the HUD's Scaler to rescale (it scales them with the circle itself)
			local stroke = round.Markers.Mate1.Dot:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(stroke.Thickness).toBe(2)
			t.expect(stroke:GetAttribute("BaseThickness")).toBeNil()
			m.Destroy()
		end)

		t.it("rides off-circle teammates on the rim at 70 % and leaves enemies beyond the rim out", function()
			local m = mount("Round")
			m.View:Update(frame(0, {
				Dots = {
					dot(2, Vector3.new(0, 0, -200), true),
					dot(4, Vector3.new(10, 0, 0), true),
					dot(7, Vector3.new(0, 0, -200), false),
					dot(9, Vector3.new(0, 0, -60), false),
				},
			}))
			local info = m.View:Inspect()
			local far, near = findById(info.Mates, 2), findById(info.Mates, 4)
			t.expect(far.Rim).toBe(true)
			t.expect(far.Alpha).toBe(ROUND.RimAlpha)
			t.expect(fromMiddle(far)).toBeCloseTo(ROUND.MateRim, 1e-6)
			t.expect(far.X).toBeCloseTo(0.5, 1e-6) -- due north = straight up
			t.expect(far.Y < 0.5).toBe(true)
			t.expect(near.Rim).toBe(false)
			t.expect(near.Alpha).toBe(1)
			t.expect(findById(info.Foes, 7)).toBeNil()
			t.expect(findById(info.Foes, 9) ~= nil).toBe(true) -- 60 studs: inside
			m.Destroy()
		end)

		t.it("P3: a splatted teammate leaves an X that pops 1.4 -> 1, holds 1.2 s and fades over 0.8 s", function()
			local m = mount("Round")
			local mate = dot(2, Vector3.new(15, 0, -20), true)
			m.View:Update(frame(0, { Dots = { mate } }))
			m.View:Update(frame(0.05, { Dots = { mate } }))
			m.View:Update(frame(0.1, { Dots = {} })) -- gone: splatted
			local info = m.View:Inspect()
			t.expect(#info.Mates).toBe(0)
			t.expect(#info.Splats).toBe(1)
			local x = info.Splats[1]
			t.expect(x.Scale).toBeCloseTo(ROUND.SplatFrom, 1e-9)
			t.expect(x.X).toBeCloseTo(0.5 + 15 / VIEW, 1e-6)
			t.expect(x.Y).toBeCloseTo(0.5 - 20 / VIEW, 1e-6)
			m.View:Step(0.1 + ROUND.SplatPop)
			t.expect(m.View:Inspect().Splats[1].Scale).toBe(1)
			m.View:Step(0.1 + 1)
			t.expect(m.View:Inspect().Splats[1].Alpha).toBe(1)
			m.View:Step(0.1 + ROUND.SplatHold + ROUND.SplatFade / 2)
			t.expect(m.View:Inspect().Splats[1].Alpha).toBeCloseTo(0.5, 1e-6)
			m.View:Step(0.1 + ROUND.SplatHold + ROUND.SplatFade + 0.01)
			t.expect(#m.View:Inspect().Splats).toBe(0)
			m.Destroy()
		end)

		t.it("P3: a teammate back from a respawn pops 0 -> 1.25 -> 1 with a ring in their ink for 0.6 s", function()
			local m = mount("Round")
			local other = dot(4, Vector3.new(0, 0, 30), true)
			m.View:Update(frame(0, { Dots = { other } }))
			m.View:Update(frame(0.05, { Dots = { other, dot(2, Vector3.new(-20, 0, 10), true) } }))
			local mate = findById(m.View:Inspect().Mates, 2)
			t.expect(mate.Scale).toBe(0)
			t.expect(mate.Ring).toBe(true)
			m.View:Step(0.05 + 0.55 * ROUND.RespawnPop)
			t.expect(findById(m.View:Inspect().Mates, 2).Scale).toBeCloseTo(ROUND.RespawnPeak, 1e-6)
			m.View:Step(0.05 + ROUND.RespawnPop + 0.01)
			mate = findById(m.View:Inspect().Mates, 2)
			t.expect(mate.Scale).toBe(1)
			t.expect(mate.Ring).toBe(true) -- the ring outlives the pop
			m.View:Step(0.05 + ROUND.RespawnRing + 0.01)
			t.expect(findById(m.View:Inspect().Mates, 2).Ring).toBe(false)
			-- the first update after mounting only placed 4: it never popped
			t.expect(findById(m.View:Inspect().Mates, 4).Scale).toBe(1)
			m.Destroy()
		end)

		t.it("P4: an enemy that surfaces pings 0 -> 1.3 -> 1 with a ring; one that dives fades out over 0.4 s", function()
			local m = mount("Round")
			m.View:Update(frame(0))
			local foe = dot(7, Vector3.new(25, 0, -15), false)
			m.View:Update(frame(0.05, { Dots = { foe } })) -- surfaces
			local info = findById(m.View:Inspect().Foes, 7)
			t.expect(info.Scale).toBe(0)
			t.expect(info.Ring).toBe(true)
			m.View:Step(0.05 + 0.55 * ROUND.SurfacePop)
			t.expect(findById(m.View:Inspect().Foes, 7).Scale).toBeCloseTo(ROUND.SurfacePeak, 1e-6)
			m.View:Update(frame(0.6, { Dots = { foe } }))
			m.View:Update(frame(0.65)) -- dives
			info = findById(m.View:Inspect().Foes, 7)
			t.expect(info.Fading).toBe(true)
			t.expect(info.Alpha).toBe(1)
			t.expect(info.Ring).toBe(false)
			m.View:Step(0.65 + ROUND.DiveFade / 2)
			t.expect(findById(m.View:Inspect().Foes, 7).Alpha).toBeCloseTo(0.5, 1e-6)
			m.View:Step(0.65 + ROUND.DiveFade + 0.01)
			t.expect(findById(m.View:Inspect().Foes, 7)).toBeNil()
			-- up again somewhere else: it pings in where it surfaced
			m.View:Update(frame(1.1, { Dots = { dot(7, Vector3.new(-30, 0, 5), false) } }))
			info = findById(m.View:Inspect().Foes, 7)
			t.expect(info.Scale).toBe(0)
			t.expect(info.X).toBeCloseTo(0.5 - 30 / VIEW, 1e-6)
			m.Destroy()
		end)

		t.it("only places markers after a gap without updates (no stale X or pings), and without ids plays nothing", function()
			local m = mount("Round")
			m.View:Update(frame(0, { Dots = { dot(2, Vector3.new(10, 0, 0), true) } }))
			m.View:Update(frame(5, { Dots = { dot(7, Vector3.new(0, 0, -20), false) } })) -- 5 s later (the HUD was hidden)
			local info = m.View:Inspect()
			t.expect(#info.Splats).toBe(0)
			t.expect(findById(info.Foes, 7).Scale).toBe(1)
			t.expect(findById(info.Foes, 7).Ring).toBe(false)
			m.Destroy()
			local anon = mount("Round")
			local nameless = { Position = ME + Vector3.new(10, 0, 0), Color = PINK, Ally = true }
			anon.View:Update(frame(0, { Dots = { nameless } }))
			anon.View:Update(frame(0.05))
			t.expect(#anon.View:Inspect().Splats).toBe(0)
			anon.View:Update(frame(0.1, { Dots = { nameless } }))
			t.expect(anon.View:Inspect().Mates[1].Scale).toBe(1)
			anon.Destroy()
		end)

		t.it("P6: both flags in their ink, a beat every 1.2 s, rim + chevron off the circle, ripples + bump + the taker's ink when taken", function()
			local m = mount("Round")
			local function flags(status: string, color: Color3): { any }
				return {
					{ Id = "Flag1", TeamId = 1, Position = ME + Vector3.new(10, 0, 20), Status = "Home", Color = PINK },
					{ Id = "Flag2", TeamId = 2, Position = Vector3.new(20, 0, -170), Status = status, Color = color },
				}
			end
			m.View:Update(frame(0, { Flags = flags("Home", LIME) }))
			local info = m.View:Inspect()
			t.expect(#info.Flags).toBe(2)
			local home, far = info.Flags[1], info.Flags[2]
			t.expect(home.Id).toBe("Flag1")
			t.expect(home.Rim).toBe(false)
			t.expect(home.Chevron).toBeNil()
			t.expect(home.Color).toEqual(PINK)
			t.expect(home.X).toBeCloseTo(0.5 + 10 / VIEW, 1e-6)
			t.expect(home.Y).toBeCloseTo(0.5 + 20 / VIEW, 1e-6)
			t.expect(home.Scale).toBe(1)
			t.expect(far.Rim).toBe(true)
			t.expect(far.Color).toEqual(LIME)
			t.expect(far.Chevron).toBeCloseTo(-90, 1e-6) -- due north: the chevron points straight up
			t.expect(far.X).toBeCloseTo(0.5, 1e-6)
			t.expect(far.Y).toBeCloseTo(0.5 - ROUND.FlagRim + ROUND.FlagRimInset / ROUND.Design, 1e-6) -- just inside it
			t.expect(far.Scale).toBeCloseTo(0.8, 1e-9)
			-- the beat peaks a quarter period into each 1.2 s (flags already up when the view starts skip their pop)
			m.View:Step(0.5)
			t.expect(m.View:Inspect().Flags[1].Scale).toBeCloseTo(1 + ROUND.FlagBeatScale, 1e-6)
			m.View:Update(frame(0.55, { Flags = flags("Carried", PINK) })) -- the pink team takes the lime flag
			m.View:Step(0.65)
			local taken = m.View:Inspect().Flags[2]
			t.expect(taken.Status).toBe("Carried")
			t.expect(taken.Color).toEqual(PINK)
			t.expect(taken.Ripples).toBe(1)
			local beat = 1 + ROUND.FlagBeatScale * math.max(0, math.sin(2 * math.pi * 1.65 / ROUND.FlagBeat)) ^ 4
			t.expect(taken.Scale).toBeCloseTo(0.8 * beat * MinimapView.bump(0.1, ROUND.FlagBumpTime, ROUND.FlagBump), 1e-6)
			m.View:Step(0.55 + 0.25)
			t.expect(m.View:Inspect().Flags[2].Ripples).toBe(2) -- the second 0.18 s behind
			m.View:Step(0.55 + ROUND.FlagRippleGap + ROUND.FlagRipple + 0.01)
			t.expect(m.View:Inspect().Flags[2].Ripples).toBe(0)
			-- the match's objectives cleared: no flags
			m.View:Update(frame(1.4))
			t.expect(#m.View:Inspect().Flags).toBe(0)
			m.Destroy()
		end)

		t.it("D11 data: reads the flags from ObjectiveService's flag models and FlagCarry's state", function()
			local folder = Instance.new("Folder")
			local function flagModel(name: string, teamId: number, home: Vector3, at: Vector3)
				local model = Instance.new("Model")
				model.Name = name
				model:SetAttribute("TeamId", teamId)
				local base = Instance.new("Part")
				base.Name = "Base"
				base.Position = home
				base.Parent = model
				local pole = Instance.new("Part")
				pole.Name = "Pole"
				pole.Position = at
				pole.Parent = model
				model.Parent = folder
			end
			flagModel("Flag2", 2, Vector3.new(0, 1, -150), Vector3.new(30, 6, -90)) -- away from its stand
			flagModel("Flag1", 1, Vector3.new(0, 1, 150), Vector3.new(0, 5.5, 150)) -- home
			local inks: { [number]: Color3 } = { [1] = PINK, [2] = LIME }
			local function inkOf(team: number): Color3?
				return inks[team]
			end
			local function teamOf(id: number): number?
				return if id == 11 then 1 else nil
			end
			-- no ObjectiveUpdated state yet: away from its stand = carried, in the other team's ink
			local list = MinimapView.flagsFrom(folder, {}, inkOf, teamOf)
			t.expect(#list).toBe(2)
			t.expect(list[1].Id).toBe("Flag1") -- sorted
			t.expect(list[1].Status).toBe("Home")
			t.expect(list[1].Color).toEqual(PINK)
			t.expect(list[2].Status).toBe("Carried")
			t.expect(list[2].Color).toEqual(PINK)
			t.expect(list[2].Position).toEqual(Vector3.new(30, 6, -90))
			-- FlagCarry's state wins: dropped = its own ink; carried by 11 (team 1) = pink
			list = MinimapView.flagsFrom(folder, { Flag2 = { Status = "Dropped" } }, inkOf, teamOf)
			t.expect(list[2].Status).toBe("Dropped")
			t.expect(list[2].Color).toEqual(LIME)
			list = MinimapView.flagsFrom(folder, { Flag2 = { Status = "Carried", CarrierId = 11 } }, inkOf, teamOf)
			t.expect(list[2].Color).toEqual(PINK)
			local junk = Instance.new("Folder")
			junk.Name = "Junk"
			junk.Parent = folder
			t.expect(#MinimapView.flagsFrom(folder, {}, inkOf, teamOf)).toBe(2)
			folder:Destroy()
		end)

		t.it("MapTurn = false: north-up with you in the middle; the arrow and the cone turn instead", function()
			local m = mount("Round", false)
			m.View:Update(frame(0, { CameraLook = EAST, Dots = { dot(7, Vector3.new(40, 0, 0), false) } }))
			local info = m.View:Inspect()
			t.expect(info.Turn).toBe(false)
			t.expect(info.MapRotation).toBe(0)
			t.expect(info.FixedRotation).toBeCloseTo(90, 1e-6)
			t.expect(info.Foes[1].X).toBeCloseTo(0.5 + 40 / VIEW, 1e-6) -- east stays to the right
			t.expect(info.Foes[1].Y).toBeCloseTo(0.5, 1e-6)
			-- the switch flips live
			m.Card:SetAttribute("MapTurn", nil)
			m.View:Update(frame(0.05, { CameraLook = EAST, Dots = { dot(7, Vector3.new(40, 0, 0), false) } }))
			info = m.View:Inspect()
			t.expect(info.Turn).toBe(true)
			t.expect(info.MapRotation).toBeCloseTo(-90, 1e-6)
			t.expect(info.FixedRotation).toBe(0)
			m.Destroy()
		end)

		t.it("hides your arrow and cone while you are splatted and keeps the map where you fell", function()
			local m = mount("Round")
			m.View:Update(frame(0))
			t.expect(m.View:Inspect().Arrow).toBe(true)
			local before = m.View:Inspect().Self
			m.View:Update(frame(0.05, { Dead = true }))
			local info = m.View:Inspect()
			t.expect(info.Arrow).toBe(false)
			t.expect(info.Self.U).toBe(before.U)
			t.expect(info.Self.V).toBe(before.V)
			m.Destroy()
		end)

		t.it("writes nothing while nothing changes, so the MapClip never redraws for nothing", function()
			local m = mount("Round")
			local still = { Dots = { dot(2, Vector3.new(10, 0, -10), true), dot(7, Vector3.new(-15, 0, 5), false) }, CameraLook = lookAt(30) }
			m.View:Update(frame(0, still))
			for k = 1, 60 do
				m.View:Step(k * 0.05) -- settle
			end
			local changes: { string } = {}
			local connections = {}
			for _, item in m.View.Root:GetDescendants() do
				table.insert(connections, item.Changed:Connect(function(property: string)
					table.insert(changes, item.Name .. "." .. property)
				end))
			end
			m.View:Update(frame(3.05, still))
			m.View:Step(3.1)
			m.View:Step(3.15)
			for _, connection in connections do
				connection:Disconnect()
			end
			t.expect(table.concat(changes, ", ")).toBe("")
			m.Destroy()
		end)

		t.it("pure helpers: wrap, rotate (clockwise on screen), rim, pop and bump", function()
			t.expect(MinimapView.wrap(190)).toBe(-170)
			t.expect(MinimapView.wrap(-190)).toBe(170)
			t.expect(MinimapView.wrap(540)).toBe(180)
			local x, y = MinimapView.rotate(1, 0, 90)
			t.expect(x).toBeCloseTo(0, 1e-9)
			t.expect(y).toBeCloseTo(1, 1e-9)
			local rx, ry, out, bearing = MinimapView.rim(0.3, 0.4, 0.25)
			t.expect(out).toBe(true)
			t.expect(rx).toBeCloseTo(0.15, 1e-9)
			t.expect(ry).toBeCloseTo(0.2, 1e-9)
			t.expect(bearing).toBeCloseTo(math.deg(math.atan2(0.4, 0.3)), 1e-9)
			local _, _, outside = MinimapView.rim(0.1, 0.1, 0.25)
			t.expect(outside).toBe(false)
			t.expect(MinimapView.pop(0, 0.3, 0, 1.25)).toBe(0)
			t.expect(MinimapView.pop(0.165, 0.3, 0, 1.25)).toBeCloseTo(1.25, 1e-9)
			t.expect(MinimapView.pop(0.3, 0.3, 0, 1.25)).toBe(1)
			t.expect(MinimapView.bump(0.09, 0.3, 1.35)).toBeCloseTo(1.35, 1e-9)
			t.expect(MinimapView.bump(0.3, 0.3, 1.35)).toBe(1)
		end)
	end)
end
