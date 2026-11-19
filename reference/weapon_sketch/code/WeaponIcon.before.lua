--!strict
--[[
	WeaponIcon — weapon pictures for the HUD (loadout slots, kill feed, splatted card) drawn from the real
	weapon models: a ViewportFrame with a clone of ReplicatedStorage.WeaponModels.<WeaponId> (the place's
	Ivory arsenal: Model, PrimaryPart Grip, barrel along -Z; its MeshParts "Ivory" and "Dark" are the two
	halves of ONE gun, both shown as authored), seen from the side with the barrel pointing right, framed
	to the container.

	  WeaponIcon.Set(container, weaponId?, size?) -> boolean
	      true = a model is shown (false: no model; the caller keeps its own fallback art); `size` (scale of
	      the container, default 1 x 1, centred) lets the picture overflow a small slot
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

type Holder = {
	View: ViewportFrame,
	Camera: Camera,
	Model: Model?,
	Key: string?,
	Size: Vector3,
	Frame: CFrame,
	Connection: RBXScriptConnection,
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

function WeaponIcon.Set(container: GuiObject, weaponId: string?, size: Vector2?): boolean
	local source = template(weaponId)
	if source == nil then
		WeaponIcon.Clear(container)
		return false
	end
	local key = weaponId :: string
	local holder = holderFor(container)
	local scale = size or Vector2.one
	holder.View.Size = UDim2.fromScale(scale.X, scale.Y)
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
	local pivot, extents = model:GetBoundingBox()
	holder.Frame = pivot
	holder.Size = extents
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
end

function WeaponIcon.Clear(container: GuiObject)
	local holder = holders[container]
	if holder == nil then
		return
	end
	holder.Connection:Disconnect()
	holders[container] = nil
	holder.View:Destroy()
end

return WeaponIcon
