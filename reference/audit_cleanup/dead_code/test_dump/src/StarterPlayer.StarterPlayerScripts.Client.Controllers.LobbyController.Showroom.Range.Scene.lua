--!strict
--[[
	Showroom.Range.Scene — the Test Range's hall and lighting (FinalWeapons PLAN §5f, wf-range 2026-11-04). Client-only,
	like Showroom.Scene: on open it clones ReplicatedStorage.TestRange (built by
	reference/final_weapons/build/range/range_build.lua) far from every map and the showroom's room (Origin), applies the
	hall's lighting preset (the model's attributes, read by Showroom.Scene.preset) with the lobby's Atmospheres parked and
	its post effects off (a lobby depth of field must not blur the lanes), and on close puts back only what is still as
	it left it (Showroom.Scene.restorePlan). The lobby's sky stays (the hall is open to it).
	Ink on the hall: Splat(position, normal, size, color) lays a flat ink disc on a floor or wall (pooled, MaxInk);
	ClearInk(fade) fades them all (T reset).

	  Scene.new() -> Scene    scene:Open() -> Frames?    scene:Close()    scene:GetModel() -> Model?    scene:IsLit()
	  scene:Splat(position, normal, size, color)    scene:ClearInk(fade?)    scene:InkCount() -> number
	Frames = { Model, Origin (the spawn pad's floor point, -Z down the lanes), Spawn, Wide, WideLook, ExitPad,
	           Bounds = { Min, Max } (walkable, world space), Solids = { BasePart } (props the walker can't enter), Floor }
	Owner: wf-range (FinalWeapons build).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local RoomScene = require(script.Parent.Parent.Scene) -- the showroom's pure lighting helpers

export type Frames = {
	Model: Model,
	Origin: CFrame,
	Spawn: CFrame,
	Wide: CFrame,
	WideLook: Vector3,
	ExitPad: BasePart?,
	Bounds: { Min: Vector3, Max: Vector3 },
	Solids: { BasePart },
	Floor: number,
}

export type Scene = {
	Open: (self: Scene) -> Frames?,
	Close: (self: Scene) -> (),
	GetModel: (self: Scene) -> Model?,
	GetFrames: (self: Scene) -> Frames?,
	IsLit: (self: Scene) -> boolean,
	Splat: (self: Scene, position: Vector3, normal: Vector3, size: number, color: Color3) -> (),
	ClearInk: (self: Scene, fade: number?) -> (),
	InkCount: (self: Scene) -> number,
}

local Scene = {}

Scene.Origin = CFrame.new(0, 3000, 1000) -- the spawn pad's floor point in the world (far from the room at 0, 3000, 0)
Scene.FolderName = "InkTestRange"
Scene.TemplateName = "TestRange"
Scene.MaxInk = 80
Scene.Margin = 1.6 -- studs the walker keeps from the walls

-- What to write back on close: every captured property still at the preset's value. Unlike the room's restorePlan,
-- numbers and colours compare within Scene.Tolerance: Lighting stores float32, so a preset of 2.2 reads back
-- 2.2000000477 and an exact compare would leave the hall's value in the lobby (found 2026-11-04).
Scene.Tolerance = 1e-4
function Scene.restorePlan(snapshot: { [string]: any }, preset: { [string]: any }, current: { [string]: any }): { [string]: any }
	local function same(a: any, b: any): boolean
		if type(a) == "number" and type(b) == "number" then
			return math.abs(a - b) <= Scene.Tolerance * math.max(1, math.abs(b))
		elseif typeof(a) == "Color3" and typeof(b) == "Color3" then
			return math.abs(a.R - b.R) <= Scene.Tolerance and math.abs(a.G - b.G) <= Scene.Tolerance and math.abs(a.B - b.B) <= Scene.Tolerance
		end
		return a == b
	end
	local plan: { [string]: any } = {}
	for key, value in snapshot do
		if same(current[key], preset[key]) then
			plan[key] = value
		end
	end
	return plan
end

-- (2026-11-04) The folder carries a stash of the lobby lighting (attributes Was_<key> / Set_<key>, WasEnabled = the
-- post effects it switched off, its Parked child = the Atmospheres it took out of Lighting), so a hall left behind by a
-- session that died mid-way (an error, a test that never closed) can be undone: Scene.cleanStale() puts that lighting
-- back (only what is still the hall's) and removes it. Open runs it first.
function Scene.cleanStale(): number
	local cleaned = 0
	for _, child in Workspace:GetChildren() do
		if child.Name ~= Scene.FolderName or not child:IsA("Folder") then
			continue
		end
		cleaned += 1
		pcall(function()
			local snapshot, preset, current = {}, {}, {}
			for _, key in RoomScene.Keys do
				local was, set = child:GetAttribute("Was_" .. key), child:GetAttribute("Set_" .. key)
				if was ~= nil and set ~= nil then
					snapshot[key] = was
					preset[key] = set
					current[key] = (Lighting :: any)[key]
				end
			end
			for key, value in Scene.restorePlan(snapshot, preset, current) do
				(Lighting :: any)[key] = value
			end
			local parked = child:FindFirstChild("Parked")
			if parked ~= nil and Lighting:FindFirstChildOfClass("Atmosphere") == nil then
				for _, atmosphere in parked:GetChildren() do
					if atmosphere:IsA("Atmosphere") then
						atmosphere.Parent = Lighting
					end
				end
			end
			local names = child:GetAttribute("WasEnabled")
			if type(names) == "string" and names ~= "" then
				for _, name in string.split(names, "\n") do
					local effect = Lighting:FindFirstChild(name)
					if effect ~= nil and effect:IsA("PostEffect") and not effect.Enabled then
						effect.Enabled = true
					end
				end
			end
		end)
		child:Destroy()
	end
	return cleaned
end

local function attachment(anchor: Instance?, name: string): (CFrame?, Vector3?)
	local found = if anchor ~= nil then anchor:FindFirstChild(name) else nil
	if found ~= nil and found:IsA("Attachment") then
		local look = found:GetAttribute("LookAt")
		return found.WorldCFrame, if typeof(look) == "Vector3" then look else nil
	end
	return nil, nil
end

local function framesOf(model: Model, origin: CFrame): Frames
	local anchor = model:FindFirstChild("Anchor")
	local spawnAt, spawnLook = attachment(anchor, "Spawn")
	local wideAt, wideLook = attachment(anchor, "Wide")
	local width = model:GetAttribute("Width")
	local length = model:GetAttribute("Length")
	local back = model:GetAttribute("Back")
	local w = if type(width) == "number" then width else 64
	local l = if type(length) == "number" then length else 170
	local b = if type(back) == "number" then back else 10
	local spawnPoint = if spawnAt ~= nil then spawnAt.Position else origin.Position
	local facing = if spawnLook ~= nil then origin:PointToWorldSpace(spawnLook) else origin:PointToWorldSpace(Vector3.new(0, 0, -25))
	local solids: { BasePart } = {}
	local props = model:FindFirstChild("Props")
	if props ~= nil then
		for _, p in props:GetChildren() do
			if p:IsA("BasePart") and p.CanCollide then
				table.insert(solids, p)
			end
		end
	end
	local m = Scene.Margin
	local min = origin:PointToWorldSpace(Vector3.new(-w / 2 + m, 0, b - l + m))
	local max = origin:PointToWorldSpace(Vector3.new(w / 2 - m, 0, b - m))
	local exitPad = model:FindFirstChild("ExitPad")
	return {
		Model = model,
		Origin = origin,
		Spawn = CFrame.lookAt(spawnPoint, Vector3.new(facing.X, spawnPoint.Y, facing.Z)),
		Wide = if wideAt ~= nil then wideAt else origin * CFrame.new(-9, 30, 30),
		WideLook = if wideLook ~= nil then origin:PointToWorldSpace(wideLook) else origin:PointToWorldSpace(Vector3.new(0, 2, -14)),
		ExitPad = if exitPad ~= nil and exitPad:IsA("BasePart") then exitPad else nil,
		Bounds = { Min = Vector3.new(math.min(min.X, max.X), origin.Y, math.min(min.Z, max.Z)), Max = Vector3.new(math.max(min.X, max.X), origin.Y + 200, math.max(min.Z, max.Z)) },
		Solids = solids,
		Floor = origin.Y,
	}
end

function Scene.new(): Scene
	local folder: Folder? = nil
	local frames: Frames? = nil
	local preset: RoomScene.Preset? = nil
	local snapshot: RoomScene.Snapshot? = nil
	local atmospheres: { Atmosphere } = {}
	local effects: { PostEffect } = {}
	local parkedFolder: Folder? = nil -- the Atmospheres taken out of Lighting wait in here (inside the hall's folder)
	local inkFolder: Folder? = nil
	local inks: { BasePart } = {}

	local self = {} :: Scene

	local function applyLighting(model: Model)
		local chosen = RoomScene.preset(model:GetAttributes())
		preset = chosen
		snapshot = RoomScene.capture(Lighting, chosen)
		for key, value in chosen do
			pcall(function()
				(Lighting :: any)[key] = value
			end)
		end
		table.clear(atmospheres)
		table.clear(effects)
		for _, child in Lighting:GetChildren() do
			if child:IsA("Atmosphere") then
				table.insert(atmospheres, child)
				child.Parent = parkedFolder -- no effect outside Lighting; kept with the hall (Scene.cleanStale)
			elseif child:IsA("PostEffect") and child.Enabled then
				table.insert(effects, child)
				child.Enabled = false
			end
		end
		-- the stash on the folder (Scene.cleanStale)
		local holder = folder
		if holder ~= nil then
			for key, value in chosen do
				holder:SetAttribute("Set_" .. key, value)
				holder:SetAttribute("Was_" .. key, (snapshot :: any)[key])
			end
			local names = {}
			for _, effect in effects do
				table.insert(names, effect.Name)
			end
			holder:SetAttribute("WasEnabled", table.concat(names, "\n"))
		end
	end

	local function restoreLighting()
		local chosen, captured = preset, snapshot
		preset, snapshot = nil, nil
		if chosen ~= nil and captured ~= nil then
			local current = RoomScene.capture(Lighting, chosen)
			for key, value in Scene.restorePlan(captured, chosen, current) do
				pcall(function()
					(Lighting :: any)[key] = value
				end)
			end
		end
		if Lighting:FindFirstChildOfClass("Atmosphere") == nil then
			for _, atmosphere in atmospheres do
				if atmosphere.Parent ~= Lighting then
					pcall(function()
						atmosphere.Parent = Lighting
					end)
				end
			end
		end
		table.clear(atmospheres)
		for _, effect in effects do
			if effect.Parent ~= nil and not effect.Enabled then
				effect.Enabled = true
			end
		end
		table.clear(effects)
	end

	function self.Open(_self: Scene): Frames?
		if frames ~= nil then
			return frames
		end
		local template = ReplicatedStorage:FindFirstChild(Scene.TemplateName)
		if template == nil or not template:IsA("Model") then
			warn("[TestRange] ReplicatedStorage.TestRange is missing")
			return nil
		end
		Scene.cleanStale() -- a hall some earlier session left behind (its lighting back first)
		local created = Instance.new("Folder")
		created.Name = Scene.FolderName
		local parked = Instance.new("Folder")
		parked.Name = "Parked"
		parked.Parent = created
		parkedFolder = parked
		local model = template:Clone()
		model:PivotTo(Scene.Origin)
		model.Parent = created
		local ink = Instance.new("Folder")
		ink.Name = "Ink"
		ink.Parent = created
		inkFolder = ink
		folder = created
		applyLighting(model)
		created.Parent = Workspace
		frames = framesOf(model, Scene.Origin)
		return frames
	end

	function self.Close(_self: Scene)
		local current = folder
		folder = nil
		frames = nil
		inkFolder = nil
		table.clear(inks)
		restoreLighting()
		if current ~= nil then
			current:Destroy()
		end
	end

	function self.GetModel(_self: Scene): Model?
		local current = frames
		return if current ~= nil then current.Model else nil
	end

	function self.GetFrames(_self: Scene): Frames?
		return frames
	end

	function self.IsLit(_self: Scene): boolean
		return preset ~= nil
	end

	function self.Splat(_self: Scene, position: Vector3, normal: Vector3, size: number, color: Color3)
		local parent = inkFolder
		if parent == nil or typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" then
			return
		end
		local n = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
		local disc: BasePart
		if #inks >= Scene.MaxInk then
			disc = table.remove(inks, 1) :: BasePart
		else
			local p = Instance.new("Part")
			p.Name = "Ink"
			p.Shape = Enum.PartType.Cylinder
			p.Material = Enum.Material.SmoothPlastic
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.CastShadow = false
			p.Parent = parent
			disc = p
		end
		local d = math.clamp(size, 0.3, 12)
		disc.Size = Vector3.new(0.05, d, d)
		disc.Color = color
		disc.Transparency = 0.04
		-- the cylinder's axis (X) along the surface normal, a hair off the surface; a random turn about it
		local spin = math.random() * math.pi * 2
		disc.CFrame = CFrame.lookAt(position + n * 0.03, position + n * 1.03) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(spin, 0, 0)
		table.insert(inks, disc)
	end

	function self.ClearInk(_self: Scene, fade: number?)
		local time = fade or 0.35
		local doomed = table.clone(inks)
		table.clear(inks)
		for _, disc in doomed do
			if time > 0 then
				TweenService:Create(disc, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
				task.delay(time + 0.05, function()
					disc:Destroy()
				end)
			else
				disc:Destroy()
			end
		end
	end

	function self.InkCount(_self: Scene): number
		return #inks
	end

	return self
end

return table.freeze(Scene)
