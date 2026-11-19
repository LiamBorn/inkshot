--!strict
--[[
	Showroom.Scene — the weapon showroom's 3D room and its lighting (weapon showroom, 2026-10-08; PLAN.md §4,
	stream D). Client-only: on open it clones ReplicatedStorage.Showroom.Room (built by
	reference/weapon_showroom/code/D/RoomBuilder.lua) into the Workspace far from everything (Scene.Origin, so every
	client can use the same spot) and applies the room's lighting preset (the Room's attributes); on close it destroys
	the room and puts the lobby's lighting back.
	  * Lighting: every property the preset sets is captured first; the Atmosphere(s) under Lighting are parked
	    (Parent = nil: legacy fog is ignored while an Atmosphere exists) and Lighting's enabled post effects (Bloom,
	    SunRays, DepthOfField, ColorCorrection, Blur) are switched off. The room's StudioSky (uniform grey) replaces
	    the lobby's Sky (parked), so floors and metal skins reflect a neutral grey, not the lobby's blue sky. Restore
	    puts back only what is still as the preset left it (a property, an effect, an atmosphere or a sky someone
	    else changed meanwhile is theirs).
	  * Frames: the room's attachments (CharacterPoint, ShoulderCam, FrontCam, ItemPoint and their LookAt points) in
	    world space, and its BackWall.

	Pure helpers (specs): Scene.preset(attributes) -> Preset, Scene.capture(lighting, preset) -> Snapshot,
	Scene.restorePlan(snapshot, preset, current) -> { [property]: value }, Scene.wallPoint(origin, direction,
	wallCFrame, wallSize, margin?) -> Vector3 (the aim point: a ray onto the back wall's face, kept on the wall).
	  Scene.new() -> Scene     scene:Open() -> Frames?     scene:Close()     scene:GetRoom() -> Model?
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Scene = {}

Scene.Origin = CFrame.new(0, 3000, 0) -- the room's floor centre in the world (client-only, far above every map)
Scene.FolderName = "InkShowroom"

-- The preset's properties and their fallbacks (the Room model's attributes override them).
Scene.Defaults = table.freeze({
	FogColor = Color3.fromRGB(170, 175, 182),
	FogStart = 20,
	FogEnd = 200,
	Ambient = Color3.fromRGB(135, 135, 145),
	OutdoorAmbient = Color3.fromRGB(135, 135, 145),
	Brightness = 0,
	GlobalShadows = false,
	EnvironmentDiffuseScale = 0,
	ExposureCompensation = 0,
} :: { [string]: any })

Scene.Keys = table.freeze({
	"FogColor",
	"FogStart",
	"FogEnd",
	"Ambient",
	"OutdoorAmbient",
	"Brightness",
	"GlobalShadows",
	"EnvironmentDiffuseScale",
	"ExposureCompensation",
})

export type Preset = { [string]: any }
export type Snapshot = { [string]: any }

export type Frames = {
	Room: Model,
	Origin: CFrame, -- the room's floor centre, looking down -Z of the room
	Character: CFrame, -- the feet, facing the back wall
	Shoulder: CFrame, -- the default camera
	ShoulderLook: Vector3,
	-- (lead, 2026-10-08) the character's default aim (the back wall), apart from the camera's look point so the
	-- shoulder camera can frame the character like gameplay (CharacterPoint attribute AimAt, room space)
	AimLook: Vector3,
	Front: CFrame,
	FrontLook: Vector3,
	Item: CFrame, -- the Item Only pivot (oriented like the room)
	BackWall: BasePart?,
}

-- The preset from a Room's attributes (unknown or mistyped attributes fall back to Scene.Defaults).
function Scene.preset(attributes: { [string]: any }?): Preset
	local preset: Preset = {}
	for _, key in Scene.Keys do
		local fallback = Scene.Defaults[key]
		local value = if attributes ~= nil then attributes[key] else nil
		preset[key] = if value ~= nil and typeof(value) == typeof(fallback) then value else fallback
	end
	return preset
end

-- The current values of the properties a preset sets.
function Scene.capture(lighting: any, preset: Preset): Snapshot
	local snapshot: Snapshot = {}
	for key in preset do
		snapshot[key] = lighting[key]
	end
	return snapshot
end

--[[
	What to write back on close: every captured property whose current value is still the preset's (unchanged since
	the room set it). A property changed by someone else while the room was open keeps their value.
]]
function Scene.restorePlan(snapshot: Snapshot, preset: Preset, current: { [string]: any }): { [string]: any }
	-- (2026-11-12, audit client_ui_lobby#28) numbers and colours within Scene.Tolerance (Lighting stores float32; the
	-- Range.Scene copy compares the same way)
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

Scene.AimMargin = 1 -- studs the aim point stays inside the back wall's border
Scene.Tolerance = 1e-4 -- (audit client_ui_lobby#28) restorePlan's float32 compare (as Range.Scene)

--[[
	Where a ray (the cursor's / stick's) meets a wall's Front face (its LookVector side, facing the room), clamped onto
	the face `margin` studs inside its border: the point the character aims at and the shots fly to. A ray that does
	not reach the face (parallel, or pointing away) gives the face's centre.
]]
function Scene.wallPoint(origin: Vector3, direction: Vector3, wallCFrame: CFrame, wallSize: Vector3, margin: number?): Vector3
	local inset = margin or Scene.AimMargin
	local normal = wallCFrame.LookVector
	local centre = wallCFrame.Position + normal * (wallSize.Z / 2)
	local denominator = direction:Dot(normal)
	local hit = centre
	if denominator < -1e-6 then
		local t = (centre - origin):Dot(normal) / denominator
		if t > 0 then
			hit = origin + direction * t
		end
	end
	local face = CFrame.fromMatrix(centre, wallCFrame.RightVector, wallCFrame.UpVector)
	local localPoint = face:PointToObjectSpace(hit)
	local halfX = math.max(wallSize.X / 2 - inset, 0)
	local halfY = math.max(wallSize.Y / 2 - inset, 0)
	return face:PointToWorldSpace(Vector3.new(math.clamp(localPoint.X, -halfX, halfX), math.clamp(localPoint.Y, -halfY, halfY), 0))
end

local function framesOf(room: Model, origin: CFrame): Frames
	local anchor = room:FindFirstChild("Anchor")
	local function attachment(name: string, fallback: Vector3): (CFrame, Vector3?)
		local found = if anchor ~= nil then anchor:FindFirstChild(name) else nil
		if found ~= nil and found:IsA("Attachment") then
			local look = found:GetAttribute("LookAt")
			return found.WorldCFrame, if typeof(look) == "Vector3" then origin:PointToWorldSpace(look) else nil
		end
		return origin * CFrame.new(fallback), nil
	end
	local character = attachment("CharacterPoint", Vector3.new(0, 0, -8))
	local shoulder, shoulderLook = attachment("ShoulderCam", Vector3.new(2.2, 6, 0))
	local front, frontLook = attachment("FrontCam", Vector3.new(-5, 5, -16))
	local item = attachment("ItemPoint", Vector3.new(0, 6, -22))
	local characterPoint = if anchor ~= nil then anchor:FindFirstChild("CharacterPoint") else nil
	local aimAt = if characterPoint ~= nil then characterPoint:GetAttribute("AimAt") else nil
	local wall = room:FindFirstChild("BackWall")
	return {
		Room = room,
		Origin = origin,
		Character = CFrame.new(character.Position) * origin.Rotation,
		Shoulder = shoulder,
		ShoulderLook = shoulderLook or origin:PointToWorldSpace(Vector3.new(0, 5, -46)),
		AimLook = origin:PointToWorldSpace(if typeof(aimAt) == "Vector3" then aimAt else Vector3.new(0, 5, -46)),
		Front = front,
		FrontLook = frontLook or origin:PointToWorldSpace(Vector3.new(0, 3.2, -8)),
		Item = CFrame.new(item.Position) * origin.Rotation,
		BackWall = if wall ~= nil and wall:IsA("BasePart") then wall else nil,
	}
end

export type Scene = {
	Open: (self: Scene) -> Frames?,
	Close: (self: Scene) -> (),
	GetRoom: (self: Scene) -> Model?,
	GetFrames: (self: Scene) -> Frames?,
	IsLit: (self: Scene) -> boolean,
}

function Scene.new(): Scene
	local folder: Folder? = nil
	local frames: Frames? = nil
	local preset: Preset? = nil
	local snapshot: Snapshot? = nil
	local atmospheres: { Atmosphere } = {}
	local skies: { Sky } = {}
	local studioSky: Sky? = nil
	local effects: { PostEffect } = {}

	local self = {} :: Scene

	local function applyLighting(room: Model)
		local chosen = Scene.preset(room:GetAttributes())
		preset = chosen
		snapshot = Scene.capture(Lighting, chosen)
		for key, value in chosen do
			pcall(function()
				(Lighting :: any)[key] = value
			end)
		end
		table.clear(atmospheres)
		table.clear(skies)
		table.clear(effects)
		local template = room:FindFirstChild("StudioSky")
		for _, child in Lighting:GetChildren() do
			if child:IsA("Atmosphere") then
				table.insert(atmospheres, child)
				child.Parent = nil
			elseif child:IsA("Sky") and template ~= nil then
				table.insert(skies, child)
				child.Parent = nil
			elseif child:IsA("PostEffect") and child.Enabled then
				table.insert(effects, child)
				child.Enabled = false
			end
		end
		if template ~= nil and template:IsA("Sky") then
			local sky = template:Clone()
			sky.Name = "ShowroomStudioSky"
			sky.Parent = Lighting
			studioSky = sky
		end
	end

	local function restoreLighting()
		local chosen, captured = preset, snapshot
		preset, snapshot = nil, nil
		if chosen ~= nil and captured ~= nil then
			local current = Scene.capture(Lighting, chosen)
			for key, value in Scene.restorePlan(captured, chosen, current) do
				pcall(function()
					(Lighting :: any)[key] = value
				end)
			end
		end
		-- an atmosphere goes back unless another one took its place meanwhile
		if Lighting:FindFirstChildOfClass("Atmosphere") == nil then
			for _, atmosphere in atmospheres do
				if atmosphere.Parent == nil then
					pcall(function()
						atmosphere.Parent = Lighting
					end)
				end
			end
		end
		table.clear(atmospheres)
		-- the lobby's sky comes back unless another one (not ours) took its place meanwhile
		local sky = studioSky
		studioSky = nil
		if sky ~= nil then
			sky:Destroy()
		end
		if Lighting:FindFirstChildOfClass("Sky") == nil then
			for _, parked in skies do
				if parked.Parent == nil then
					pcall(function()
						parked.Parent = Lighting
					end)
				end
			end
		end
		table.clear(skies)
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
		local source = ReplicatedStorage:FindFirstChild("Showroom")
		local template = if source ~= nil then source:FindFirstChild("Room") else nil
		if template == nil or not template:IsA("Model") then
			warn("[Showroom] ReplicatedStorage.Showroom.Room is missing: the room opens empty")
		end
		local created = Instance.new("Folder")
		created.Name = Scene.FolderName
		local room: Model
		if template ~= nil and template:IsA("Model") then
			room = template:Clone()
		else
			room = Instance.new("Model")
			room.Name = "Room"
		end
		room:PivotTo(Scene.Origin)
		room.Parent = created
		created.Parent = Workspace
		folder = created
		applyLighting(room)
		frames = framesOf(room, Scene.Origin)
		return frames
	end

	function self.Close(_self: Scene)
		local current = folder
		folder = nil
		frames = nil
		restoreLighting()
		if current ~= nil then
			current:Destroy()
		end
	end

	function self.GetRoom(_self: Scene): Model?
		local current = frames
		return if current ~= nil then current.Room else nil
	end

	function self.GetFrames(_self: Scene): Frames?
		return frames
	end

	function self.IsLit(_self: Scene): boolean
		return preset ~= nil
	end

	return self
end

return table.freeze(Scene)
