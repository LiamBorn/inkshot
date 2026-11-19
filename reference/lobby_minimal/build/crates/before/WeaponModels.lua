--!strict
--[[
	WeaponModels — the arsenal's hand-held models as UI renders. Source: ReplicatedStorage.WeaponModels.
	<ItemId> (designer assets, never edited): a Model with the `Grip` part (PrimaryPart, the pivot) and the
	gun's MeshParts — "Ivory" and "Dark" are the TWO HALVES OF ONE GUN (same position, same texture atlas),
	both always rendered — barrel along the model's -Z.

	  WeaponModels.clone(itemId, skinId?) -> Render?         an anchored, non-colliding copy of the whole
	                                                         model wearing the skin's look (Shared/Weapons/
	                                                         SkinLook; nil / "Default" = as authored), centred
	                                                         on the box of its visible parts (the skin's decor
	                                                         included): Place(cframe) puts that centre there
	  WeaponModels.fitDistance(radius, fov, aspect, margin)  camera distance that fits a sphere
	  WeaponModels.icon(container, itemId?, skinId?)         a static ViewportFrame render inside a designer
	                                                         icon (barrel to the right); nil clears it
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)

local WeaponModels = {}

export type Render = {
	Model: Model,
	Size: Vector3, -- the visible box
	Radius: number, -- half the box diagonal
	Place: (self: Render, center: CFrame) -> (), -- the box centre / orientation (barrel along -Z)
	Destroy: (self: Render) -> (),
}

WeaponModels.FolderName = "WeaponModels"
WeaponModels.DefaultSkin = "Default"
WeaponModels.IconName = "LobbyIcon"

function WeaponModels.source(itemId: string?): Model?
	if itemId == nil then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(WeaponModels.FolderName)
	local model = if folder ~= nil then folder:FindFirstChild(itemId) else nil
	return if model ~= nil and model:IsA("Model") then model else nil
end

function WeaponModels.clone(itemId: string?, skinId: string?): Render?
	local source = WeaponModels.source(itemId)
	if source == nil then
		return nil
	end
	local model = source:Clone()
	-- (weapon showroom, 2026-10-08) the skin's look first, so its decor parts are anchored and measured too
	SkinLook.apply(model, skinId)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
		elseif descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	-- the box of the visible parts (both halves of the gun; the invisible Grip only pivots), oriented like
	-- the model's pivot (barrel along -Z)
	local pivot = model:GetPivot()
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	local any = false
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			any = true
			local corners = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local world = part.CFrame * Vector3.new(corners.X * sx, corners.Y * sy, corners.Z * sz)
						local localPoint = pivot:PointToObjectSpace(world)
						minV = minV:Min(localPoint)
						maxV = maxV:Max(localPoint)
					end
				end
			end
		end
	end
	local boxFrame: CFrame
	local size: Vector3
	if any then
		size = maxV - minV
		boxFrame = pivot * CFrame.new((minV + maxV) / 2)
	else
		boxFrame, size = model:GetBoundingBox()
	end
	local pivotInBox = boxFrame:ToObjectSpace(model:GetPivot())
	local render = {} :: Render
	render.Model = model
	render.Size = size
	render.Radius = size.Magnitude / 2
	function render.Place(_self: Render, center: CFrame)
		model:PivotTo(center * pivotInBox)
	end
	function render.Destroy(_self: Render)
		model:Destroy()
	end
	render:Place(CFrame.identity)
	return render
end

-- Camera distance at which a sphere of `radius` fits a viewport (vertical FOV in degrees).
function WeaponModels.fitDistance(radius: number, fov: number, aspect: number, margin: number?): number
	local halfV = math.rad(fov) / 2
	local halfH = math.atan(math.tan(halfV) * math.max(aspect, 0.05))
	local half = math.min(halfV, halfH)
	return radius * (margin or 1.1) / math.sin(half)
end

-- The viewport camera frame for a side view: camera on +X looking at the origin (barrel to the right).
function WeaponModels.sideView(distance: number, lift: number?): CFrame
	local position = Vector3.new(distance, distance * (lift or 0.12), 0)
	return CFrame.lookAt(position, Vector3.zero)
end

--[[
	A static weapon render inside a designer icon frame: a ViewportFrame child (WeaponModels.IconName)
	sized to the frame. Same item / skin again = nothing redone; nil = the icon is cleared.
]]
function WeaponModels.icon(container: GuiObject, itemId: string?, skinId: string?, tilt: number?): ViewportFrame?
	local existing = container:FindFirstChild(WeaponModels.IconName)
	local key = if itemId ~= nil then itemId .. "/" .. (skinId or WeaponModels.DefaultSkin) else ""
	if existing ~= nil and existing:IsA("ViewportFrame") and existing:GetAttribute("Key") == key then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	if itemId == nil then
		return nil
	end
	local render = WeaponModels.clone(itemId, skinId)
	if render == nil then
		return nil
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = WeaponModels.IconName
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Position = UDim2.fromScale(0.5, 0.5)
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Ambient = Color3.fromRGB(120, 120, 132)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(-1, -0.7, -0.3) -- onto the side the camera sees, a little from above
	viewport.ZIndex = container.ZIndex + 1
	viewport.Active = false
	viewport:SetAttribute("Key", key)
	viewport:SetAttribute("LobbyRuntime", true)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	render:Place(CFrame.Angles(0, 0, math.rad(tilt or 0)))
	render.Model.Parent = viewport
	local function fit()
		local absolute = container.AbsoluteSize
		local aspect = if absolute.X > 0 and absolute.Y > 0 then absolute.X / absolute.Y else 1
		camera.CFrame = WeaponModels.sideView(WeaponModels.sideDistance(render.Size, camera.FieldOfView, aspect), 0.05)
	end
	fit()
	local resized = container:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	viewport.Destroying:Once(function()
		resized:Disconnect()
	end)
	viewport.Parent = container
	return viewport
end

-- Camera distance fitting a side silhouette (length x height) with a margin: icons stay big.
function WeaponModels.sideDistance(size: Vector3, fov: number, aspect: number): number
	local halfV = math.rad(fov) / 2
	local halfH = math.atan(math.tan(halfV) * math.max(aspect, 0.05))
	local fitHeight = (size.Y / 2) / math.tan(halfV)
	local fitLength = (size.Z / 2) / math.tan(halfH)
	return math.max(fitHeight, fitLength) * 1.04 + size.X / 2
end

return WeaponModels
