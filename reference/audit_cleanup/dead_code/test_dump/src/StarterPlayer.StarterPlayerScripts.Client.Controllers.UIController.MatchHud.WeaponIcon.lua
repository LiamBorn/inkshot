--!strict
--[[
	WeaponIcon — weapon pictures for the HUD (loadout slots, kill feed, splatted card) drawn from the real
	weapon models: a ViewportFrame with a clone of ReplicatedStorage.WeaponModels.<WeaponId> (the place's
	Ivory arsenal: Model, PrimaryPart Grip, barrel along -Z; its MeshParts "Ivory" and "Dark" are the two
	halves of ONE gun, both shown as authored), seen from the side with the barrel pointing right, framed
	to the container.

	  WeaponIcon.Set(container, weaponId?, size?, style?) -> boolean
	      true = a model is shown (false: no model; the caller keeps its own fallback art); `size` (scale of
	      the container, default 1 x 1, centred) lets the picture overflow a small slot; `style` (2026-10-08)
	      "Sketch" = a flat white silhouette of the gun (every part white, no textures, full ambient light, no
	      shading) over a faint dark copy of itself a few pixels down-right ("WeaponShadow", so a white gun
	      reads on a white wall): the HUD's weapon bar, user request; default "Model" = the gun as authored
	  WeaponIcon.SetTint(container, color, transparency?)         dims / tints the picture
	  WeaponIcon.HasModel(weaponId?) -> boolean
	  WeaponIcon.Clear(container)
	One ViewportFrame per container (child "WeaponView"), rebuilt only when the weapon changes; the template
	models are only cloned, never edited.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MODELS_FOLDER = "WeaponModels"
local VIEW_NAME = "WeaponView"
local FOV = 18
local MARGIN = 1.12
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SHADOW_NAME = "WeaponShadow" -- (2026-10-08) the sketch's faint drop shadow
local SHADOW_OFFSET = UDim2.fromOffset(2, 3)
local SHADOW_TRANSPARENCY = 0.7

export type Style = "Model" | "Sketch"

type Holder = {
	View: ViewportFrame,
	Camera: Camera,
	Model: Model?,
	Key: string?, -- weapon id .. "|" .. style
	Size: Vector3,
	Frame: CFrame,
	Connection: RBXScriptConnection,
	Shadow: ViewportFrame?, -- (2026-10-08) the sketch's drop shadow (its own copy of the model)
	ShadowCamera: Camera?,
}

local WeaponIcon = {}

local holders: { [GuiObject]: Holder } = {} -- strong keys; cleared on Destroying / Clear

local function template(weaponId: string?): Model?
	if weaponId == nil or weaponId == "" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(MODELS_FOLDER)
	local found = if folder ~= nil then folder:FindFirstChild(weaponId) else nil
	if found ~= nil and found:IsA("Model") then
		return found
	end
	return nil
end

function WeaponIcon.HasModel(weaponId: string?): boolean
	return template(weaponId) ~= nil
end

-- Camera distance that fits a `size` box (X across, Y up, Z along the barrel) into a view of `aspect`.
function WeaponIcon.fitDistance(size: Vector3, aspect: number, fov: number?): number
	local half = math.tan(math.rad(fov or FOV) / 2)
	local ratio = if aspect > 0 and aspect == aspect then aspect else 1
	local byHeight = (size.Y / 2) / half
	local byWidth = (size.Z / 2) / (half * ratio)
	return math.max(byHeight, byWidth) * MARGIN + size.X / 2
end

local function frame(holder: Holder)
	local view = holder.View
	local absolute = view.AbsoluteSize
	local aspect = if absolute.Y > 0 then absolute.X / absolute.Y else 2
	local center = holder.Frame
	local distance = WeaponIcon.fitDistance(holder.Size, aspect)
	-- From the model's +X side looking back: screen right = -Z = the barrel.
	holder.Camera.CFrame = CFrame.lookAt(center.Position + center.RightVector * distance, center.Position, center.UpVector)
	if holder.ShadowCamera ~= nil then
		(holder.ShadowCamera :: Camera).CFrame = holder.Camera.CFrame
	end
end

local function holderFor(container: GuiObject): Holder
	local existing = holders[container]
	if existing ~= nil and existing.View.Parent == container then
		return existing
	end
	local view = Instance.new("ViewportFrame")
	view.Name = VIEW_NAME
	view.BackgroundTransparency = 1
	view.BorderSizePixel = 0
	view.Size = UDim2.fromScale(1, 1)
	view.Position = UDim2.fromScale(0.5, 0.5)
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.ZIndex = container.ZIndex + 1
	view.Ambient = Color3.fromRGB(190, 190, 200)
	view.LightColor = Color3.fromRGB(255, 255, 255)
	view.LightDirection = Vector3.new(-0.4, -1, -0.6)
	view.Active = false
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = container
	local holder: Holder
	holder = {
		View = view,
		Camera = camera,
		Model = nil,
		Key = nil,
		Size = Vector3.one,
		Frame = CFrame.identity,
		Connection = view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if holder.Model ~= nil then
				frame(holder)
			end
		end),
		Shadow = nil,
		ShadowCamera = nil,
	}
	holders[container] = holder
	container.Destroying:Once(function()
		local current = holders[container]
		if current ~= nil then
			current.Connection:Disconnect()
			holders[container] = nil
		end
	end)
	return holder
end

-- (2026-10-08) A sketch: the gun's flat white silhouette (no textures or shading; ImageColor3 / ImageTransparency
-- on the view then make it white or faded).
local function sketch(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = WHITE
			item.Material = Enum.Material.SmoothPlastic
			item.Reflectance = 0
			if item:IsA("MeshPart") then
				item.TextureID = ""
			end
		elseif item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Texture") then
			item:Destroy()
		elseif item:IsA("SpecialMesh") then
			item.TextureId = ""
			item.VertexColor = Vector3.one
		end
	end
end

-- (2026-10-08) The view's light for a style: the sketch is lit by white ambient light only (flat white).
local function light(view: ViewportFrame, style: Style)
	if style == "Sketch" then
		view.Ambient = WHITE
		view.LightColor = BLACK
	else
		view.Ambient = Color3.fromRGB(190, 190, 200)
		view.LightColor = Color3.fromRGB(255, 255, 255)
	end
end

local function dropShadow(holder: Holder)
	local shadow = holder.Shadow
	if shadow ~= nil then
		shadow:Destroy()
	end
	holder.Shadow = nil
	holder.ShadowCamera = nil
end

-- (2026-10-08) The sketch's shadow: a black copy of `model` under the view, a few pixels down-right.
local function castShadow(holder: Holder, container: GuiObject, model: Model)
	dropShadow(holder)
	local view = holder.View
	local shadow = Instance.new("ViewportFrame")
	shadow.Name = SHADOW_NAME
	shadow.BackgroundTransparency = 1
	shadow.BorderSizePixel = 0
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = view.Position + SHADOW_OFFSET
	shadow.Size = view.Size
	shadow.ZIndex = view.ZIndex - 1
	shadow.Ambient = WHITE
	shadow.LightColor = BLACK
	shadow.ImageColor3 = BLACK
	shadow.ImageTransparency = 1 - (1 - SHADOW_TRANSPARENCY) * (1 - view.ImageTransparency)
	shadow.Active = false
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = shadow
	shadow.CurrentCamera = camera
	model:Clone().Parent = shadow
	shadow.Parent = container
	holder.Shadow = shadow
	holder.ShadowCamera = camera
end

function WeaponIcon.Set(container: GuiObject, weaponId: string?, size: Vector2?, style: Style?): boolean
	local source = template(weaponId)
	if source == nil then
		WeaponIcon.Clear(container)
		return false
	end
	local look: Style = if style == "Sketch" then "Sketch" else "Model"
	local key = (weaponId :: string) .. "|" .. look
	local holder = holderFor(container)
	local scale = size or Vector2.one
	holder.View.Size = UDim2.fromScale(scale.X, scale.Y)
	if holder.Shadow ~= nil then
		(holder.Shadow :: ViewportFrame).Size = holder.View.Size
	end
	if holder.Key == key and holder.Model ~= nil then
		holder.View.Visible = true
		return true
	end
	if holder.Model ~= nil then
		(holder.Model :: Model):Destroy()
		holder.Model = nil
	end
	local model = source:Clone()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		elseif item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
	if look == "Sketch" then
		sketch(model)
	end
	light(holder.View, look)
	local pivot, extents = model:GetBoundingBox()
	holder.Frame = pivot
	holder.Size = extents
	if look == "Sketch" then
		castShadow(holder, container, model)
	else
		dropShadow(holder)
	end
	model.Parent = holder.View
	holder.Model = model
	holder.Key = key
	holder.View.Visible = true
	frame(holder)
	return true
end

function WeaponIcon.SetTint(container: GuiObject, color: Color3, transparency: number?)
	local holder = holders[container]
	if holder == nil then
		return
	end
	holder.View.ImageColor3 = color
	holder.View.ImageTransparency = transparency or 0
	local shadow = holder.Shadow
	if shadow ~= nil then
		shadow.ImageTransparency = 1 - (1 - SHADOW_TRANSPARENCY) * (1 - (transparency or 0))
	end
end

function WeaponIcon.Clear(container: GuiObject)
	local holder = holders[container]
	if holder == nil then
		return
	end
	holder.Connection:Disconnect()
	holders[container] = nil
	dropShadow(holder)
	holder.View:Destroy()
end

return WeaponIcon
