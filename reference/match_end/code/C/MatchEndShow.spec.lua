--!strict
-- MatchEnd/MatchEndShow (match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8): the round-end
-- show's 3D stage over fakes (a recording CharacterVisualController and CameraController, a Folder for Lighting, a
-- WorldModel holding a fake ActiveMap): Enter / Step / Leave in order; the MVP on its team's pad, framed into
-- Mvp.Area, pushed in then drifting (pure in t; reduced motion holds still), with depth of field; the judge on the
-- Overview camera with the live world back; the line-up built one puppet per Step (none during the MVP's reveal and
-- push, the MVP's own puppet reused) and standing right above its cards; markers win over the pad; a wall turns the
-- camera; Leave gives back the camera's mode, pose and FOV, the lighting and the live puppets exactly, destroys every
-- puppet once, and is safe twice and without any Enter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Lineup = require(Hud.Models.Lineup)
local MatchEndShow = require(Hud.MatchEndShow)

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
		function handle.SetCFrame(_h: Fake, cframe: CFrame)
			handle.CFrame = cframe
		end
		function handle.SetEmote(_h: Fake, emote: string)
			handle.Emote = emote
			table.insert(handle.Emotes, emote)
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
	local show = MatchEndShow.new({
		Visuals = visuals,
		Camera = controller,
		Lighting = lighting,
		Workspace = world,
		RenderStep = false,
		GuiOrigin = function(): Vector2
			return ORIGIN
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
end
