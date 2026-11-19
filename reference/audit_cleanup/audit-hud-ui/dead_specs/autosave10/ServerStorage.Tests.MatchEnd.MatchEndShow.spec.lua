--!strict
-- MatchEnd/MatchEndShow (match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8): the round-end
-- show's 3D stage over fakes (a recording CharacterVisualController and CameraController, a Folder for Lighting, a
-- WorldModel holding a fake ActiveMap): Enter / Step / Leave in order; the MVP on its team's pad, framed into
-- Mvp.Area, pushed in then drifting (pure in t; reduced motion holds still), with depth of field; the judge on the
-- Overview camera with the live world back; the line-up built one puppet per Step (none during the MVP's reveal and
-- push, the MVP's own puppet reused) and standing right above its cards; markers win over the pad; a wall turns the
-- camera; Leave gives back the camera's mode, pose and FOV, the lighting and the live puppets exactly, destroys every
-- puppet once, and is safe twice and without any Enter.
-- (Top 3 build, t3-stage, 2026-10-21; reference/top3_show/build/CONTRACT.md "Stage") The Top 3 mode: the three stand on
-- the rays of their plates' card points from the end camera, on the named map.Showcase.Top3 spot (on the Figma anchors:
-- the formation); no / unknown / disabled spot = rank 1's pad with the Top 3 camera, turned off a wall; the drop-in
-- (parked, KidAir fall, KidGround landing, 3rd first) and its landing ink; the rank clips (Wave, the gun inspect, Cheer
-- then Victory) and gun-ready; the push-in, drift and kick (pure in l; reduced motion and low quality); FeetPoints;
-- only Top3.Count puppets; the base forcefield panels hidden while on (the push-in flies through), exactly restored,
-- left alone by today's line-up; Leave mid-fall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Lineup = require(Hud.Models.Lineup)
local MatchEndShow = require(Hud.MatchEndShow)
local Top3Stage = require(Hud.Models.Top3Stage)

local STAGE = MatchEndConfig.Stage
local AREA = MatchEndConfig.Mvp.Area
local VIEWPORT = Vector2.new(1920, 1080)
local ORIGIN = Vector2.new(0, 58)
local ORANGE = Color3.fromRGB(255, 128, 20)
local BLUE = Color3.fromRGB(47, 91, 255)
local PAD_TOP = Vector3.new(0, 1, -80) -- team 1's pad (the map centre is at the origin)
local CARDS = {
	Vector2.new(960, 742),
	Vector2.new(681, 693),
	Vector2.new(1239, 693),
	Vector2.new(402, 644),
	Vector2.new(1518, 644),
}
-- (Top 3) the Figma frame's plate anchors (viewport px at 1920 x 1080) as GUI px
local TOP3: any = (MatchEndConfig :: any).Top3
local TOP3_CARDS = {
	Vector2.new(973.6, 831) - ORIGIN,
	Vector2.new(1460.6, 709) - ORIGIN,
	Vector2.new(486.6, 709) - ORIGIN,
}
local UP = Vector3.yAxis

type Fake = { [string]: any }

type Rig = {
	World: WorldModel,
	Map: Model,
	Lighting: Folder,
	Visuals: Fake,
	Controller: Fake,
	Camera: Camera,
	Show: MatchEndShow.MatchEndShow,
	Log: { string },
	Ink: { { Name: string, Args: { any } } }, -- (Top 3) the landing ink's calls
	Quality: { Low: boolean },
}

local function block(parent: Instance, name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function folder(parent: Instance, name: string): Folder
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local function buildWorld(): (WorldModel, Model)
	local world = Instance.new("WorldModel")
	world.Name = "MatchEndShowSpecWorld"
	world.Archivable = false
	local map = Instance.new("Model")
	map.Name = "ActiveMap"
	local geometry = folder(map, "Geometry")
	block(geometry, "Floor", Vector3.new(400, 2, 400), CFrame.new(0, -1, 0))
	local spawns = folder(map, "Spawns")
	for team, z in { -80, 80 } do
		local pad = block(spawns, "Pad" .. team, Vector3.new(16, 1, 16), CFrame.new(0, 0.5, z))
		pad:AddTag("SpawnPoint")
		pad:SetAttribute("TeamId", team)
	end
	local volumes = folder(map, "Volumes")
	local bounds = block(volumes, "Bounds", Vector3.new(200, 60, 240), CFrame.new(0, 30, 0))
	bounds.CanQuery = false
	bounds.CanCollide = false
	bounds.Transparency = 1
	bounds:AddTag("MapBounds")
	map.Parent = world
	world.Parent = ServerStorage
	return world, map
end

local function fakeVisuals(log: { string }): Fake
	local visuals: Fake = { Made = {}, Hidden = {}, Live = false }
	function visuals.CreateDisplayPuppet(_self: Fake, options: any): Fake
		local handle: Fake = { Options = options, CFrame = options.CFrame, Emote = options.Emote, Emotes = {}, Destroyed = 0 }
		handle.States, handle.Actions, handle.Offsets = {}, {}, {}
		function handle.SetCFrame(_h: Fake, cframe: CFrame)
			handle.CFrame = cframe
		end
		function handle.SetEmote(_h: Fake, emote: string)
			handle.Emote = emote
			table.insert(handle.Emotes, emote)
		end
		-- (Top 3) the drop-in's state, the gun inspect and its gun turn
		function handle.SetState(_h: Fake, state: number)
			handle.State = state
			table.insert(handle.States, state)
		end
		function handle.PlayAction(_h: Fake, action: string, data: any)
			table.insert(handle.Actions, { Action = action, Data = data })
		end
		function handle.SetWeaponOffset(_h: Fake, offset: CFrame?)
			handle.Offset = offset
			table.insert(handle.Offsets, offset or false)
		end
		function handle.Destroy(_h: Fake)
			handle.Destroyed += 1
			table.insert(log, "Destroy:" .. tostring(options.CombatantId))
		end
		table.insert(visuals.Made, handle)
		table.insert(log, "Create:" .. tostring(options.CombatantId))
		return handle
	end
	function visuals.SetLiveHidden(_self: Fake, hidden: boolean)
		visuals.Live = hidden
		table.insert(visuals.Hidden, hidden)
		table.insert(log, "LiveHidden:" .. tostring(hidden))
	end
	return visuals
end

local function fakeController(log: { string }, mode: string): (Fake, Camera)
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.new(5, 20, 40) * CFrame.Angles(-0.3, 0.2, 0)
	camera.FieldOfView = 70
	local controller: Fake = { Mode = mode, Calls = {} }
	function controller.GetMode(self: Fake): string
		return self.Mode
	end
	function controller.SetMode(self: Fake, newMode: string, instant: boolean?)
		self.Mode = newMode
		table.insert(self.Calls, { Mode = newMode, Instant = instant })
		table.insert(log, "SetMode:" .. newMode)
	end
	function controller.GetCamera(_self: Fake): Camera
		return camera
	end
	return controller, camera
end

local function fakeLighting(): Folder
	local lighting = Instance.new("Folder")
	lighting.Name = "SpecLighting"
	local depth = Instance.new("DepthOfFieldEffect")
	depth.Name = "MapDepth"
	depth.Enabled = true
	depth.Parent = lighting
	local spare = Instance.new("DepthOfFieldEffect")
	spare.Name = "Spare"
	spare.Enabled = false
	spare.Parent = lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "Bloom"
	bloom.Parent = lighting
	return lighting
end

-- Every child of the lighting: name, class, Enabled (sorted), for exact comparisons.
local function lightingState(lighting: Instance): string
	local rows = {}
	for _, child in lighting:GetChildren() do
		local enabled = if child:IsA("PostEffect") then tostring(child.Enabled) else "-"
		table.insert(rows, child.Name .. "/" .. child.ClassName .. "/" .. enabled)
	end
	table.sort(rows)
	return table.concat(rows, ";")
end

local function rig(mode: string?): Rig
	local log: { string } = {}
	local world, map = buildWorld()
	local lighting = fakeLighting()
	local visuals = fakeVisuals(log)
	local controller, camera = fakeController(log, mode or "Follow")
	-- (Top 3) a recording landing ink and a switchable low quality (off: as before)
	local ink: { { Name: string, Args: { any } } } = {}
	local effects: Fake = {}
	for _, name in { "Carry", "Drop", "Drip", "Splat", "Ring", "Spray", "Field" } do
		effects[name] = function(...: any)
			table.insert(ink, { Name = name, Args = { ... } })
		end
	end
	local quality = { Low = false }
	local show = MatchEndShow.new({
		Visuals = visuals,
		Camera = controller,
		Lighting = lighting,
		Workspace = world,
		RenderStep = false,
		GuiOrigin = function(): Vector2
			return ORIGIN
		end,
		Effects = effects,
		LowQuality = function(): boolean
			return quality.Low
		end,
	})
	return {
		World = world,
		Map = map,
		Lighting = lighting,
		Visuals = visuals,
		Controller = controller,
		Camera = camera,
		Show = show,
		Log = log,
		Ink = ink,
		Quality = quality,
	}
end

local function entry(id: number, team: number): { [string]: any }
	return { CombatantId = id, TeamId = team, WeaponId = "InkAK", Skin = if id == 7 then "InkAK_Koi" else nil }
end

local function top5(): { { [string]: any } }
	return { entry(7, 1), entry(3, 2), entry(4, 1), entry(9, 2), entry(5, 1) }
end

local function count(list: { string }, prefix: string): number
	local n = 0
	for _, line in list do
		if string.sub(line, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

return function(t: TestKit.Context)
	local r: Rig
	t.beforeEach(function()
		r = rig()
	end)
	t.afterEach(function()
		pcall(function()
			r.Show:Leave()
		end)
		r.World:Destroy()
		r.Lighting:Destroy()
		r.Camera:Destroy()
	end)

	t.describe("the MVP", function()
		t.it("builds the MVP at Enter, takes the camera with a cut, hides the live puppets, depth of field on", function()
			r.Show:SetMap(nil) -- finds the world's ActiveMap
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			t.expect(#r.Visuals.Made).toBe(0)
			t.expect(r.Show:IsReady("Mvp")).toBe(false)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			t.expect(r.Show:IsReady("Mvp")).toBe(true)
			t.expect(#r.Visuals.Made).toBe(1)
			local handle = r.Visuals.Made[1]
			t.expect(handle.Options.CombatantId).toBe(7)
			t.expect(handle.Options.WeaponId).toBe("InkAK")
			t.expect(handle.Options.Skin).toBe("InkAK_Koi")
			t.expect(handle.Options.Color).toBe(ORANGE)
			t.expect(handle.Options.CFrame.Position.Y).toBeGreaterThan(1000) -- built parked, out of sight
			t.expect(r.Controller.Mode).toBe("Scripted")
			t.expect(r.Controller.Calls[1].Instant).toBe(true)
			t.expect(r.Visuals.Live).toBe(true)
			t.expect((handle.CFrame :: CFrame).Position).toBeCloseTo(PAD_TOP, 1e-3)
			t.expect(handle.Emote).toBe("Victory")
			local effect = r.Lighting:FindFirstChild(MatchEndShow.EffectName) :: DepthOfFieldEffect
			t.expect(effect).never.toBeNil()
			t.expect(effect.InFocusRadius).toBeCloseTo(STAGE.DepthOfField.InFocusRadius, 1e-4)
			t.expect(effect.FarIntensity).toBeCloseTo(STAGE.DepthOfField.FarIntensity, 1e-4)
			t.expect((r.Lighting:FindFirstChild("MapDepth") :: DepthOfFieldEffect).Enabled).toBe(false)
			t.expect(r.Camera.FieldOfView).toBeCloseTo(STAGE.Fov, 1e-3)
			t.expect(r.Camera.CFrame.Position.Z).toBeGreaterThan(PAD_TOP.Z + 5) -- in front of the pad, toward the centre
			t.expect(r.Camera.Focus.Position).toBeCloseTo(PAD_TOP + Vector3.new(0, MatchEndShow.Defaults.FrameHeight / 2, 0), 1e-3)
		end)

		t.it("turns the MVP MvpTurn degrees off the camera toward the screen's right", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Step("Mvp", STAGE.PushTime, 1 / 60, false)
			local feet = r.Visuals.Made[1].CFrame :: CFrame
			local toCamera = flat(r.Camera.CFrame.Position - feet.Position).Unit
			local degrees = math.deg(math.acos(math.clamp(feet.LookVector:Dot(toCamera), -1, 1)))
			t.expect(degrees).toBeCloseTo(MatchEndShow.Defaults.MvpTurn, 1)
			t.expect(feet.LookVector:Dot(r.Camera.CFrame.RightVector)).toBeGreaterThan(0)
		end)

		t.it("frames the MVP into Mvp.Area once the push is done", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Step("Mvp", STAGE.PushTime, 1 / 60, false)
			local camera = r.Camera.CFrame
			local height = MatchEndShow.Defaults.FrameHeight
			local feet = Lineup.project(camera, STAGE.Fov, VIEWPORT, PAD_TOP)
			local top = Lineup.project(camera, STAGE.Fov, VIEWPORT, PAD_TOP + Vector3.new(0, height, 0))
			t.expect(feet.Y / VIEWPORT.Y).toBeCloseTo(AREA.Y1, 0.01)
			t.expect(top.Y / VIEWPORT.Y).toBeCloseTo(AREA.Y0, 0.01)
			local middle = Lineup.project(camera, STAGE.Fov, VIEWPORT, PAD_TOP + Vector3.new(0, height / 2, 0))
			t.expect(middle.X / VIEWPORT.X).toBeCloseTo((AREA.X0 + AREA.X1) / 2, 0.01)
		end)

		t.it("pushes in, then drifts, keeping the MVP still on screen; pure in t; reduced motion holds still", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			local pivot = PAD_TOP + Vector3.new(0, MatchEndShow.Defaults.FrameHeight / 2, 0)
			local function at(time: number, reduced: boolean?): CFrame
				r.Show:Step("Mvp", time, 1 / 60, reduced == true)
				return r.Camera.CFrame
			end
			local start = at(0)
			local pushed = at(STAGE.PushTime)
			local drifted = at(STAGE.PushTime + 2)
			-- the depth of field follows the camera
			local effect = r.Lighting:FindFirstChild(MatchEndShow.EffectName) :: DepthOfFieldEffect
			local chest = PAD_TOP + Vector3.new(0, MatchEndShow.ChestHeight, 0)
			t.expect(effect.FocusDistance).toBeCloseTo((drifted.Position - chest).Magnitude, 1e-3)
			t.expect(at(0)).toBe(start) -- the same t gives the same pose
			t.expect(effect.FocusDistance).toBeCloseTo((start.Position - chest).Magnitude, 1e-3)
			t.expect((start.Position - pivot).Magnitude).toBeCloseTo((pushed.Position - pivot).Magnitude * STAGE.PushFrom, 1e-3)
			t.expect((drifted.Position - pushed.Position).Magnitude).toBeCloseTo(STAGE.Drift * 2, 1e-3)
			local onScreen = Lineup.project(pushed, STAGE.Fov, VIEWPORT, pivot)
			for _, pose in { start, drifted } do
				t.expect(Lineup.project(pose, STAGE.Fov, VIEWPORT, pivot)).toBeCloseTo(onScreen, 0.5)
			end
			-- reduced motion: the final framing from the first frame, no drift
			local still = at(0, true)
			t.expect(still.Position).toBeCloseTo(pushed.Position, 1e-4)
			t.expect(at(4, true).Position).toBeCloseTo(pushed.Position, 1e-4)
		end)

		t.it("plays Victory, then stands gun-ready", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			local handle = r.Visuals.Made[1]
			r.Show:Step("Mvp", 0.1, 1 / 60, false)
			t.expect(handle.Emote).toBe("Victory")
			r.Show:Step("Mvp", MatchEndShow.Defaults.VictoryTime + 0.05, 1 / 60, false)
			t.expect(handle.Emote).toBe("None")
		end)

		t.it("plays over the live world when there is no map (nothing taken)", function()
			r.Map:Destroy()
			r.Show:SetMap(nil)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			local before = r.Camera.CFrame
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Step("Mvp", 1, 1 / 60, false)
			t.expect(#r.Controller.Calls).toBe(0)
			t.expect(r.Visuals.Live).toBe(false)
			t.expect(r.Camera.CFrame).toBe(before)
			r.Show:Leave()
			t.expect(r.Visuals.Made[1].Destroyed).toBe(1)
		end)
	end)

	t.describe("the judge", function()
		t.it("goes to the Overview camera with the live world back: no depth of field, the MVP parked", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Step("Mvp", 2, 1 / 60, false)
			r.Show:Enter("Judge")
			t.expect(r.Controller.Mode).toBe("Overview")
			t.expect(r.Controller.Calls[#r.Controller.Calls].Instant).toBe(true)
			t.expect(r.Visuals.Live).toBe(false)
			t.expect(r.Lighting:FindFirstChild(MatchEndShow.EffectName)).toBeNil()
			t.expect((r.Lighting:FindFirstChild("MapDepth") :: DepthOfFieldEffect).Enabled).toBe(true)
			local handle = r.Visuals.Made[1]
			t.expect((handle.CFrame :: CFrame).Position.Y).toBeGreaterThan(1000)
			t.expect(handle.Emote).toBe("None")
			local before = r.Camera.CFrame
			r.Show:Step("Judge", 1, 1 / 60, false)
			t.expect(r.Camera.CFrame).toBe(before) -- the camera is CameraController's now
		end)
	end)

	t.describe("the line-up", function()
		local function enterLineup(cards: { Vector2 }?)
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			r.Show:Enter("Judge")
			r.Show:Enter("Lineup", { CardPoints = cards or CARDS, Viewport = VIEWPORT })
		end

		t.it("builds one puppet per Step, none during the MVP's reveal and push, and reuses the MVP's for rank 1", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			t.expect(#r.Visuals.Made).toBe(1)
			t.expect(r.Show:IsReady("Lineup")).toBe(false)
			r.Show:Step("Mvp", -0.1, 1 / 60, false) -- still covered
			t.expect(#r.Visuals.Made).toBe(2)
			r.Show:Step("Mvp", 0.2, 1 / 60, false)
			r.Show:Step("Mvp", STAGE.PushTime, 1 / 60, false)
			t.expect(#r.Visuals.Made).toBe(2) -- the reveal and the push stay smooth
			r.Show:Step("Mvp", STAGE.PushTime + MatchEndShow.QuietAfterPush + 0.01, 1 / 60, false)
			t.expect(#r.Visuals.Made).toBe(3)
			r.Show:Enter("Judge")
			r.Show:Step("Judge", 0, 1 / 60, false)
			t.expect(#r.Visuals.Made).toBe(4)
			r.Show:Step("Judge", 0.1, 1 / 60, false)
			t.expect(#r.Visuals.Made).toBe(5)
			r.Show:Step("Judge", 0.2, 1 / 60, false)
			t.expect(#r.Visuals.Made).toBe(5) -- 4 new puppets + the MVP's for rank 1
			t.expect(r.Show:IsReady("Lineup")).toBe(true)
			for index, handle in r.Visuals.Made do
				t.expect((handle.Options.CFrame :: CFrame).Position.Y).toBeGreaterThan(1000)
				if index > 1 then
					t.expect(handle.Options.Color).toBe(if handle.Options.CombatantId == 3 or handle.Options.CombatantId == 9 then BLUE else ORANGE)
				end
			end
		end)

		t.it("builds whatever is left at Enter (under the cover)", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			r.Show:Enter("Lineup", { CardPoints = CARDS, Viewport = VIEWPORT })
			t.expect(#r.Visuals.Made).toBe(5)
			t.expect(r.Show:IsReady("Lineup")).toBe(true)
		end)

		t.it("stands every player right above their card (within 1 px, GUI origin included), rank 1 nearest", function()
			enterLineup()
			t.expect(r.Controller.Mode).toBe("Scripted")
			t.expect(r.Visuals.Live).toBe(true)
			r.Show:Step("Lineup", STAGE.PullBackTime + 0.5, 1 / 60, false)
			local camera = r.Camera.CFrame
			t.expect(r.Camera.FieldOfView).toBeCloseTo(STAGE.LineupFov, 1e-3)
			local inspect = r.Show:Inspect()
			local nearest = math.huge
			for rank = 1, 5 do
				local feet = inspect.Lineup[rank].Feet :: Vector3
				t.expect(Lineup.project(camera, STAGE.LineupFov, VIEWPORT, feet)).toBeCloseTo(CARDS[rank] + ORIGIN, 1)
				local distance = (feet - camera.Position).Magnitude
				if rank == 1 then
					nearest = distance
				else
					t.expect(distance).toBeGreaterThan(nearest)
				end
			end
			t.expect(inspect.Lineup[1].Feet).toBeCloseTo(PAD_TOP, 1e-3)
			-- rank 1 is the MVP's own puppet, celebrating; the others gun-ready
			t.expect(r.Visuals.Made[1].Emote).toBe("Victory")
			for index = 2, 5 do
				t.expect(r.Visuals.Made[index].Emote).toBe("None")
			end
			-- no depth of field on the line-up
			t.expect(r.Lighting:FindFirstChild(MatchEndShow.EffectName)).toBeNil()
		end)

		t.it("pulls back to the final pose by PullBackTime and holds still (reduced: the final pose at once)", function()
			enterLineup()
			local function at(time: number, reduced: boolean?): CFrame
				r.Show:Step("Lineup", time, 1 / 60, reduced == true)
				return r.Camera.CFrame
			end
			local final = at(STAGE.PullBackTime)
			t.expect(at(STAGE.PullBackTime + 3)).toBe(final)
			local start = at(0)
			local pivot = (r.Show:Inspect().Lineup[1].Feet :: Vector3)
			t.expect((start.Position - final.Position).Magnitude).toBeGreaterThan(2)
			t.expect((start.Position - pivot).Magnitude).toBeLessThan((final.Position - pivot).Magnitude)
			t.expect(start.LookVector).toBeCloseTo(final.LookVector, 1e-6)
			t.expect(at(0, true)).toBe(final)
		end)
	end)

	t.describe("stage spots", function()
		t.it("uses the map's Showcase markers before the spawn pad", function()
			local showcase = folder(r.Map, "Showcase")
			local spot = block(showcase, "MvpSpot", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(30, 0.5, 10), Vector3.new(0, 0.5, 10)))
			local eye = block(showcase, "MvpCamera", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(18, 3, 14), Vector3.new(30, 3, 10)))
			eye:SetAttribute("FieldOfView", 35)
			for _, part in { spot, eye } do
				part.Transparency = 1
				part.CanCollide = false
				part.CanQuery = false
			end
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			local feet = r.Visuals.Made[1].CFrame :: CFrame
			t.expect(feet.Position).toBeCloseTo(Vector3.new(30, 0, 10), 1e-3) -- snapped onto the floor
			t.expect(feet.LookVector).toBeCloseTo(spot.CFrame.LookVector, 1e-4)
			r.Show:Step("Mvp", STAGE.PushTime, 1 / 60, true)
			t.expect(r.Camera.CFrame.Position).toBeCloseTo(eye.Position, 1e-3)
			t.expect(r.Camera.FieldOfView).toBeCloseTo(35, 1e-3)
			t.expect(r.Show:Inspect().MvpSource).toBe("Markers")
		end)

		t.it("turns the camera to a clear heading when a wall stands in front of the pad", function()
			block(r.Map:FindFirstChild("Geometry") :: Instance, "Wall", Vector3.new(20, 20, 1), CFrame.new(0, 10, -72))
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { r.Map }
			local chest = PAD_TOP + Vector3.new(0, MatchEndShow.ChestHeight, 0)
			for _, time in { 0, STAGE.PushTime, STAGE.PushTime + 3 } do
				r.Show:Step("Mvp", time, 1 / 60, false)
				local position = r.Camera.CFrame.Position
				t.expect(r.World:Raycast(chest, position - chest, params)).toBeNil()
			end
			t.expect(r.Show:Inspect().MvpSource).toBe("Pad")
		end)
	end)

	t.describe("leaving", function()
		t.it("gives back the camera's mode, pose and FOV, the lighting and the live puppets exactly; destroys every puppet once", function()
			r.Camera.Focus = CFrame.new(5, 1, 30)
			local cframe, fov, focus = r.Camera.CFrame, r.Camera.FieldOfView, r.Camera.Focus
			local lighting = lightingState(r.Lighting)
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			r.Show:Step("Mvp", 2, 1 / 60, false)
			r.Show:Enter("Judge")
			r.Show:Step("Judge", 1, 1 / 60, false)
			r.Show:Enter("Lineup", { CardPoints = CARDS, Viewport = VIEWPORT })
			r.Show:Step("Lineup", 1, 1 / 60, false)
			r.Show:Leave()
			t.expect(r.Controller.Mode).toBe("Follow")
			t.expect(r.Controller.Calls[#r.Controller.Calls].Instant).toBe(true)
			t.expect(r.Camera.CFrame).toBe(cframe)
			t.expect(r.Camera.FieldOfView).toBe(fov)
			t.expect(r.Camera.Focus).toBe(focus)
			t.expect(lightingState(r.Lighting)).toBe(lighting)
			t.expect(r.Visuals.Live).toBe(false)
			t.expect(r.Log[#r.Log]).toBe("SetMode:Follow")
			t.expect(#r.Visuals.Made).toBe(5)
			for _, handle in r.Visuals.Made do
				t.expect(handle.Destroyed).toBe(1)
			end
			t.expect(r.Show:Inspect().Stage).toBeNil()
		end)

		t.it("is safe twice, and without any Enter", function()
			r.Show:Leave()
			t.expect(#r.Log).toBe(0)
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:PrepareLineup(top5() :: any, {})
			r.Show:Leave() -- prepared, never entered: nothing built, nothing taken
			t.expect(#r.Log).toBe(0)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Leave()
			local after = #r.Log
			t.expect(count(r.Log, "LiveHidden:false")).toBe(1)
			t.expect(count(r.Log, "Destroy:")).toBe(1)
			r.Show:Leave()
			t.expect(#r.Log).toBe(after)
			t.expect(#r.Show:Inspect().Errors).toBe(0)
		end)

		t.it("gives a death cam back as Follow (nobody steers a Spectate any more)", function()
			r.Controller.Mode = "Spectate"
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Leave()
			t.expect(r.Controller.Mode).toBe("Follow")
		end)

		t.it("leaves a camera someone else took meanwhile alone", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:Step("Mvp", 1, 1 / 60, false)
			r.Controller.Mode = "Overview" -- e.g. the menus
			local theirs = CFrame.new(1, 2, 3)
			r.Camera.CFrame = theirs
			r.Show:Step("Mvp", 1.5, 1 / 60, false)
			t.expect(r.Camera.CFrame).toBe(theirs) -- the show stops writing it
			local calls = #r.Controller.Calls
			r.Show:Leave()
			t.expect(r.Controller.Mode).toBe("Overview")
			t.expect(#r.Controller.Calls).toBe(calls)
			t.expect(r.Camera.CFrame).toBe(theirs)
			t.expect(r.Visuals.Live).toBe(false) -- the live puppets come back all the same
		end)
	end)

	t.describe("the Top 3", function()
		local CAM = TOP3.Camera
		local DECK = Vector3.new(40, 0, 20) -- the spot's feet on the floor; the three face +X
		local KID_GROUND = CharacterState.Id.KidGround
		local KID_AIR = CharacterState.Id.KidAir

		local function spotPart(name: string, feet: Vector3, facing: Vector3): Part
			local showcase = r.Map:FindFirstChild("Showcase") or folder(r.Map, "Showcase")
			local list = showcase:FindFirstChild("Top3") or folder(showcase, "Top3")
			local part = block(list, name, Vector3.new(2, 0.2, 2), CFrame.lookAt(feet, feet + facing))
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			return part
		end

		local function top3(): { { [string]: any } }
			return { entry(7, 1), entry(3, 2), entry(4, 1) }
		end

		local function enterTop3(spot: string?, cards: { Vector2 }?)
			r.Show:SetMap(r.Map)
			r.Show:PrepareLineup(top3() :: any, { [1] = ORANGE, [2] = BLUE }, { Style = "Top3" })
			r.Show:Enter("Lineup", { CardPoints = cards or TOP3_CARDS, Viewport = VIEWPORT, Style = "Top3", Spot = spot })
		end

		local function times(rank: number): Top3Stage.Times
			return Top3Stage.times(TOP3, rank, MatchEndShow.Defaults.ClipDelay)
		end

		local function inkCalls(name: string, suffix: string?): { { Name: string, Args: { any } } }
			local found = {}
			for _, call in r.Ink do
				local key = call.Args[1]
				if call.Name == name and (suffix == nil or (type(key) == "string" and string.sub(key, -#suffix) == suffix)) then
					table.insert(found, call)
				end
			end
			return found
		end

		t.it("stands the three on the rays of their plates' card points from the end camera, on the named spot", function()
			local spot = spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			t.expect(r.Controller.Mode).toBe("Scripted")
			t.expect(r.Visuals.Live).toBe(true)
			t.expect(#r.Visuals.Made).toBe(3)
			local inspect = r.Show:Inspect()
			t.expect(inspect.Style).toBe("Top3")
			t.expect(inspect.Top3.Source).toBe("Spot")
			t.expect(inspect.Top3.Spot).toBe("Deck")
			t.expect(inspect.Top3.StartScale).toBe(1)
			-- the end camera: (Side, Height, Back) in spot space (right = Y x F = -Z here), at PushTime (no drift yet)
			local final = Top3Stage.endCamera(spot.CFrame, CAM)
			t.expect(final.Position).toBeCloseTo(DECK + Vector3.new(0, 0, -CAM.Side) + UP * CAM.Height + Vector3.xAxis * CAM.Back, 1e-3)
			r.Show:Step("Lineup", CAM.PushTime, 1 / 60, false)
			t.expect(r.Camera.CFrame.Position).toBeCloseTo(final.Position, 1e-3)
			t.expect(r.Camera.CFrame.LookVector).toBeCloseTo(final.LookVector, 1e-4)
			t.expect(r.Camera.FieldOfView).toBeCloseTo(CAM.Fov, 1e-3)
			-- every stand point projects onto its card (GUI origin included); on the Figma anchors that is the formation
			local formation = Top3Stage.formation(TOP3.Formation, 3, TOP3.SecondSide)
			for rank = 1, 3 do
				local feet = inspect.Top3.Stand[rank] :: Vector3
				t.expect(Lineup.project(final, CAM.Fov, VIEWPORT, feet)).toBeCloseTo(TOP3_CARDS[rank] + ORIGIN, 1)
				local point = formation[rank]
				t.expect(feet).toBeCloseTo(Top3Stage.toWorld(spot.CFrame, point.X, 0, point.Y), 0.05)
			end
			-- landed, every one of them faces the end camera
			r.Show:Step("Lineup", 3, 1 / 60, false)
			for rank = 1, 3 do
				local handle = r.Visuals.Made[rank]
				local at = handle.CFrame :: CFrame
				local toCamera = flat(final.Position - at.Position).Unit
				t.expect(at.LookVector:Dot(toCamera)).toBeCloseTo(1, 1e-4)
			end
			t.expect(r.Lighting:FindFirstChild(MatchEndShow.EffectName)).toBeNil() -- no depth of field (C4)
			t.expect(#r.Show:Inspect().Errors).toBe(0)
		end)

		t.it("takes the spot's own Fov attribute", function()
			local spot = spotPart("Deck", DECK, Vector3.xAxis)
			spot:SetAttribute("Fov", 44)
			enterTop3("Deck")
			r.Show:Step("Lineup", CAM.PushTime, 1 / 60, false)
			t.expect(r.Camera.FieldOfView).toBeCloseTo(44, 1e-3)
			local stand = r.Show:Inspect().Top3.Stand
			for rank = 1, 3 do
				t.expect(Lineup.project(r.Camera.CFrame, 44, VIEWPORT, stand[rank])).toBeCloseTo(TOP3_CARDS[rank] + ORIGIN, 1)
			end
		end)

		t.it("falls back to rank 1's team pad with the Top 3 camera (no spot, an unknown or a disabled one)", function()
			local off = spotPart("Off", DECK, Vector3.xAxis)
			off:SetAttribute("Enabled", false)
			for _, name in { "", "Missing", "Off" } do
				enterTop3(if name == "" then nil else name, {}) -- no card points: the formation's own
				local inspect = r.Show:Inspect()
				t.expect(inspect.Top3.Source).toBe("Pad")
				t.expect(inspect.Top3.Heading).toBe(0)
				local spot = CFrame.lookAt(PAD_TOP, PAD_TOP + Vector3.zAxis) -- facing the map centre
				t.expect(inspect.Top3.EndCamera.Position).toBeCloseTo(Top3Stage.endCamera(spot, CAM).Position, 1e-3)
				t.expect(inspect.Top3.Stand[1]).toBeCloseTo(PAD_TOP, 0.02) -- the 1st on the pad
				t.expect((inspect.Top3.Stand[2] :: Vector3).Y).toBeCloseTo(0, 1e-3) -- the others on the floor beside it
				t.expect((inspect.Top3.Stand[3] :: Vector3).Y).toBeCloseTo(0, 1e-3)
				t.expect((inspect.Top3.Stand[2] :: Vector3).X).toBeGreaterThan(5) -- 2nd on the screen's right (+X here)
				t.expect((inspect.Top3.Stand[3] :: Vector3).X).toBeLessThan(-5)
				r.Show:Leave()
			end
		end)

		t.it("turns the fallback camera off a wall in front of the pad", function()
			block(r.Map:FindFirstChild("Geometry") :: Instance, "Wall", Vector3.new(20, 20, 1), CFrame.new(0, 10, -70))
			enterTop3(nil)
			local inspect = r.Show:Inspect()
			t.expect(string.sub(inspect.Top3.Source, 1, 3)).toBe("Pad")
			t.expect(inspect.Top3.Heading).never.toBe(0)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { r.Map }
			local chest = PAD_TOP + UP * MatchEndShow.ChestHeight
			local eye = (inspect.Top3.EndCamera :: CFrame).Position
			t.expect(r.World:Raycast(chest, eye - chest, params)).toBeNil()
		end)

		t.it("drops each player in: parked, then a KidAir fall of FallHeight, then KidGround on the spot; 3rd first", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local stand = r.Show:Inspect().Top3.Stand
			for _, rank in { 3, 2, 1 } do
				local handle = r.Visuals.Made[rank]
				local window = times(rank)
				r.Show:Step("Lineup", window.Fall - 0.02, 1 / 60, false)
				t.expect((handle.CFrame :: CFrame).Position.Y).toBeGreaterThan(1000)
				t.expect(r.Show:Inspect().Top3.Phases[rank]).toBe("Hidden")
				r.Show:Step("Lineup", (window.Fall + window.Land) / 2, 1 / 60, false)
				t.expect(handle.State).toBe(KID_AIR)
				t.expect((handle.CFrame :: CFrame).Position).toBeCloseTo(stand[rank] + UP * TOP3.FallHeight * 0.75, 1e-3)
				r.Show:Step("Lineup", window.Land + 0.01, 1 / 60, false)
				t.expect(handle.State).toBe(KID_GROUND)
				t.expect((handle.CFrame :: CFrame).Position).toBeCloseTo(stand[rank], 1e-3)
				t.expect(r.Show:Inspect().Top3.Phases[rank]).toBe("Landed")
			end
			-- the 3rd landed first, the 1st last
			t.expect(times(3).Land).toBeLessThan(times(2).Land)
			t.expect(times(2).Land).toBeLessThan(times(1).Land)
		end)

		t.it("lands each in a Super Jump marker, trail and splash of their own ink; the 1st's is bigger", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			t.expect(#r.Ink).toBe(0) -- nothing before the first Step
			for frame = 0, 180 do
				r.Show:Step("Lineup", frame / 60, 1 / 60, false)
			end
			local stand = r.Show:Inspect().Top3.Stand
			local inks = { ORANGE, BLUE, ORANGE }
			for rank = 1, 3 do
				local fields = inkCalls("Field", ":" .. rank .. ":Marker")
				t.expect(#fields).toBeGreaterThan(10)
				t.expect(fields[1].Args[4]).toBe(inks[rank])
				t.expect(fields[1].Args[2]).toBeCloseTo(stand[rank], 0.1)
				t.expect(#inkCalls("Carry", ":" .. rank .. ":Trail")).toBeGreaterThan(10)
				t.expect(#inkCalls("Drop", ":" .. rank .. ":Trail")).toBe(1)
			end
			local splats = inkCalls("Splat")
			t.expect(#splats).toBe(3)
			-- in landing order: 3rd, 2nd, 1st (the 1st x BigLanding)
			t.expect(splats[1].Args[1]).toBeCloseTo(stand[3], 0.1)
			t.expect(splats[3].Args[1]).toBeCloseTo(stand[1], 0.1)
			t.expect(splats[3].Args[4]).toBeCloseTo(splats[1].Args[4] * MatchEndShow.Defaults.BigLanding, 1e-6)
			t.expect(#inkCalls("Ring")).toBe(3)
		end)

		t.it("plays the rank clips: 3rd Wave, 2nd the gun inspect, 1st Cheer then Victory; then gun-ready", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local first, second, third = r.Visuals.Made[1], r.Visuals.Made[2], r.Visuals.Made[3]
			local function at(l: number)
				r.Show:Step("Lineup", l, 1 / 60, false)
			end
			at(times(3).Clip - 0.05)
			t.expect(third.Emote).toBe("None") -- the landing first
			at(times(3).Clip + 0.1)
			t.expect(third.Emote).toBe("Wave")
			at(times(2).Clip + 0.5)
			local action = second.Actions[#second.Actions]
			t.expect(action.Action).toBe("Inspect")
			t.expect(action.Data.Elapsed).toBeCloseTo(0.5, 1e-6)
			t.expect(second.Offset).never.toBeNil() -- the gun turns in the hand
			t.expect(second.Emote).toBe("None")
			at(times(1).Clip + 0.1)
			t.expect(first.Emote).toBe("Cheer")
			at(times(3).Clip + 2.4 + 0.05)
			t.expect(third.Emote).toBe("None") -- gun-ready after the Wave
			at(times(1).Clip + 2.2 - MatchEndShow.Defaults.ClipOverlap + 0.05)
			t.expect(first.Emote).toBe("Victory") -- handed over before Cheer eased out
			at(times(2).Clip + 3.05)
			t.expect(second.Actions[#second.Actions].Action).toBe("InspectEnd")
			t.expect(second.Offset).toBeNil()
			at(6)
			t.expect(first.Emote).toBe("Victory") -- the hold
			t.expect(table.concat(first.Emotes, ",")).toBe("Cheer,Victory")
		end)

		t.it("sways the gun-ready hold (not the 1st's Victory), eased in", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local stand = r.Show:Inspect().Top3.Stand
			local eye = Top3Stage.endCamera(CFrame.lookAt(DECK, DECK + Vector3.xAxis), CAM).Position
			local toCamera = flat(eye - stand[3]).Unit
			local hold = times(3).Clip + 2.4
			r.Show:Step("Lineup", hold, 1 / 60, false)
			local third = r.Visuals.Made[3]
			t.expect((third.CFrame :: CFrame).Position).toBeCloseTo(stand[3], 1e-6)
			t.expect((third.CFrame :: CFrame).LookVector:Dot(toCamera)).toBeCloseTo(1, 1e-6) -- no jump where the hold starts
			local turned = 0
			for l = hold + 0.7, hold + 3, 0.1 do
				r.Show:Step("Lineup", l, 1 / 60, false)
				local look = (third.CFrame :: CFrame).LookVector
				turned = math.max(turned, math.deg(math.acos(math.clamp(look:Dot(toCamera), -1, 1))))
			end
			t.expect(turned).toBeGreaterThan(0.2)
			t.expect(turned).toBeLessThanOrEqual(TOP3.Sway + 1e-3)
			local first = r.Visuals.Made[1].CFrame :: CFrame
			t.expect(first.Position).toBeCloseTo(stand[1], 1e-6) -- the Victory stands still on its spot
		end)

		t.it("pushes in from the start pose, drifts and kicks on the 1st's landing; pure in l; reduced: the end pose", function()
			local spot = spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local function at(l: number, reduced: boolean?): (CFrame, number)
				r.Show:Step("Lineup", l, 1 / 60, reduced == true)
				return r.Camera.CFrame, r.Camera.FieldOfView
			end
			local start, startFov = at(0)
			t.expect(start.Position).toBeCloseTo((Top3Stage.cameraAt(spot.CFrame, CAM, 0)).Position, 1e-3)
			t.expect(startFov).toBeCloseTo(CAM.StartFov, 1e-3)
			local final = Top3Stage.endCamera(spot.CFrame, CAM)
			t.expect((start.Position - final.Position).Magnitude).toBeGreaterThan(5)
			t.expect((at(CAM.PushTime)).Position).toBeCloseTo(final.Position, 1e-3)
			local middle = at(0.7)
			t.expect(at(0.7)).toBe(middle) -- the same l, the same pose
			local land = times(1).Land
			local kicked = at(land + 0.1)
			t.expect(kicked.Position).toBeCloseTo((Top3Stage.cameraAt(spot.CFrame, CAM, land + 0.1, { KickAt = land })).Position, 1e-3)
			t.expect((kicked.Position - (Top3Stage.cameraAt(spot.CFrame, CAM, land + 0.1)).Position).Magnitude).toBeGreaterThan(0.01)
			local drifted = at(CAM.PushTime + 3)
			t.expect((drifted.Position - final.Position).Magnitude).toBeGreaterThan(0.1)
			for _, l in { 0, 0.7, land + 0.1, 5 } do
				local still, fov = at(l, true)
				t.expect(still.Position).toBeCloseTo(final.Position, 1e-3)
				t.expect(fov).toBeCloseTo(CAM.Fov, 1e-3)
			end
		end)

		t.it("reduced motion: no fall, each player on its spot from its landing", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local stand = r.Show:Inspect().Top3.Stand
			local third = r.Visuals.Made[3]
			r.Show:Step("Lineup", (times(3).Fall + times(3).Land) / 2, 1 / 60, true)
			t.expect((third.CFrame :: CFrame).Position.Y).toBeGreaterThan(1000)
			r.Show:Step("Lineup", times(3).Land + 0.01, 1 / 60, true)
			t.expect((third.CFrame :: CFrame).Position).toBeCloseTo(stand[3], 1e-3)
			t.expect(#inkCalls("Carry")).toBe(0)
		end)

		t.it("low quality: no camera kick, glob ring, ripples or goo; a smaller splat", function()
			r.Quality.Low = true
			local spot = spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			for frame = 0, 150 do
				r.Show:Step("Lineup", frame / 60, 1 / 60, false)
			end
			local land = times(1).Land
			r.Show:Step("Lineup", land + 0.1, 1 / 60, false)
			t.expect(r.Camera.CFrame.Position).toBeCloseTo((Top3Stage.cameraAt(spot.CFrame, CAM, land + 0.1)).Position, 1e-4)
			t.expect(#inkCalls("Ring")).toBe(0)
			t.expect(#inkCalls("Drip")).toBe(0)
			for _, call in inkCalls("Spray") do
				t.expect(call.Args[4]).never.toBe("JumpRipple")
			end
			local splats = inkCalls("Splat")
			t.expect(#splats).toBe(3)
			t.expect(splats[1].Args[4]).toBeLessThan(6) -- under ShotVfx's big-impact size
		end)

		t.it("gives FeetPoints in GUI px for this frame's camera: none while parked, the fall's height, the cards at the end pose", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			local stand = r.Show:Inspect().Top3.Stand
			r.Show:Step("Lineup", 0, 1 / 60, false)
			local points = r.Show:FeetPoints()
			for rank = 1, 3 do
				t.expect(points[rank]).toBeNil()
			end
			-- the 3rd landed mid push-in: its feet where this frame's camera sees them, not yet on its card
			r.Show:Step("Lineup", times(3).Land + 0.01, 1 / 60, false)
			points = r.Show:FeetPoints()
			t.expect(points[1]).toBeNil()
			t.expect(points[2]).toBeNil()
			local seen = Lineup.project(r.Camera.CFrame, r.Camera.FieldOfView, VIEWPORT, stand[3]) - ORIGIN
			t.expect(points[3]).toBeCloseTo(seen, 1e-3)
			t.expect(((points[3] :: Vector2) - TOP3_CARDS[3]).Magnitude).toBeGreaterThan(5)
			-- the 2nd in the air
			local window = times(2)
			r.Show:Step("Lineup", (window.Fall + window.Land) / 2, 1 / 60, false)
			points = r.Show:FeetPoints()
			local air = stand[2] + UP * TOP3.FallHeight * 0.75
			t.expect(points[2]).toBeCloseTo(Lineup.project(r.Camera.CFrame, r.Camera.FieldOfView, VIEWPORT, air) - ORIGIN, 1e-3)
			-- the end pose: the landed ones on their cards (within 1 px)
			r.Show:Step("Lineup", CAM.PushTime, 1 / 60, false)
			points = r.Show:FeetPoints()
			t.expect(points[2]).toBeCloseTo(TOP3_CARDS[2], 1)
			t.expect(points[3]).toBeCloseTo(TOP3_CARDS[3], 1)
			r.Show:Step("Lineup", 4, 1 / 60, false)
			points = r.Show:FeetPoints()
			for rank = 1, 3 do
				local expected = Lineup.project(r.Camera.CFrame, r.Camera.FieldOfView, VIEWPORT, stand[rank]) - ORIGIN
				t.expect(points[rank]).toBeCloseTo(expected, 1e-3)
			end
			r.Show:Leave()
			t.expect(next(r.Show:FeetPoints())).toBeNil()
		end)

		t.it("builds only Top3.Count puppets (the MVP's reused for rank 1); without Style it is today's line-up", function()
			r.Show:SetMap(r.Map)
			r.Show:PrepareMvp(entry(7, 1) :: any, ORANGE)
			r.Show:Enter("Mvp", { Viewport = VIEWPORT })
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE }, { Style = "Top3" })
			r.Show:Enter("Judge")
			r.Show:Enter("Lineup", { CardPoints = TOP3_CARDS, Viewport = VIEWPORT, Style = "Top3" })
			t.expect(#r.Visuals.Made).toBe(TOP3.Count)
			t.expect(#r.Show:Inspect().Lineup).toBe(TOP3.Count)
			r.Show:Leave()
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			r.Show:Enter("Lineup", { CardPoints = CARDS, Viewport = VIEWPORT })
			local inspect = r.Show:Inspect()
			t.expect(inspect.Style).toBeNil()
			t.expect(inspect.Top3).toBeNil()
			t.expect(#inspect.Lineup).toBe(5)
			t.expect(inspect.LineupSource).toBe("Pad")
			t.expect(next(r.Show:FeetPoints())).toBeNil()
		end)

		t.it("hides the base forcefield panels while on (the push-in flies through), restores them exactly; Top 5 leaves them", function()
			-- a team 1 base panel across the push-in's path, behind the end camera (x 56.9; the start pose is at x 70)
			local fields = folder(r.Map, "TeamForcefields")
			local team = folder(fields, "1")
			local panel = block(team, "Forcefield_Front", Vector3.new(0.75, 30, 60), CFrame.new(64, 15, 20))
			local zone = block(team, "BaseZone", Vector3.new(10, 10, 10), CFrame.new(80, 5, 60))
			for _, part in { panel, zone } do
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
			panel.Material = Enum.Material.ForceField
			panel.LocalTransparencyModifier = 0.25
			zone.Transparency = 1
			spotPart("Deck", DECK, Vector3.xAxis)
			-- today's line-up: untouched
			r.Show:SetMap(r.Map)
			r.Show:PrepareLineup(top5() :: any, { [1] = ORANGE, [2] = BLUE })
			r.Show:Enter("Lineup", { CardPoints = CARDS, Viewport = VIEWPORT })
			r.Show:Step("Lineup", 1, 1 / 60, false)
			t.expect(panel.LocalTransparencyModifier).toBe(0.25)
			r.Show:Leave()
			t.expect(panel.LocalTransparencyModifier).toBe(0.25)
			-- the Top 3: hidden from Enter to Leave, the full push-in through the panel
			enterTop3("Deck")
			t.expect(panel.LocalTransparencyModifier).toBe(1)
			t.expect(zone.LocalTransparencyModifier).toBe(0) -- a zone is not a panel
			local inspect = r.Show:Inspect().Top3
			t.expect(inspect.Panels).toBe(1)
			t.expect(inspect.Source).toBe("Spot")
			t.expect(inspect.StartScale).toBe(1)
			r.Show:Step("Lineup", 3, 1 / 60, false)
			t.expect(panel.LocalTransparencyModifier).toBe(1)
			r.Show:Leave() -- also the interrupted show's path (RoundEnd ends it with Leave)
			t.expect(panel.LocalTransparencyModifier).toBe(0.25)
			-- the control: a visible decor wall in the same place (not a panel) still brings the push-in in
			panel.Parent = r.Map:FindFirstChild("Geometry")
			panel.Material = Enum.Material.SmoothPlastic
			enterTop3("Deck")
			inspect = r.Show:Inspect().Top3
			t.expect(inspect.Panels).toBe(0)
			t.expect(inspect.Source).toBe("Spot+Closer")
			t.expect(inspect.StartScale).toBeLessThan(1)
			t.expect(panel.LocalTransparencyModifier).toBe(0.25)
		end)

		t.it("leaves mid-fall: the trail dropped, each puppet destroyed once, the camera given back", function()
			spotPart("Deck", DECK, Vector3.xAxis)
			enterTop3("Deck")
			for frame = 0, 24 do
				r.Show:Step("Lineup", frame / 60, 1 / 60, false) -- l 0.4: the 3rd in the air
			end
			t.expect(r.Show:Inspect().Top3.Phases[3]).toBe("Falling")
			r.Show:Leave()
			t.expect(#inkCalls("Drop", ":3:Trail")).toBe(1)
			for _, handle in r.Visuals.Made do
				t.expect(handle.Destroyed).toBe(1)
			end
			t.expect(r.Controller.Mode).toBe("Follow")
			t.expect(r.Visuals.Live).toBe(false)
			t.expect(r.Show:Inspect().Top3).toBeNil()
		end)
	end)
end
