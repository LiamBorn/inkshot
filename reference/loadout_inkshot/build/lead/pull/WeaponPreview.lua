--!strict
--[[
	WeaponPreview — the big spinnable 3D weapon of the loadout editor and the shop (Documentation/WAVE_H.md
	§1: "the weapon preview can be spun (drag / stick)"). A runtime frame in a screen clone holding a soft
	ink splat and a ViewportFrame with a WorldModel and the weapon render (WeaponModels, the skin applied).

	Input (SpinMath, free trackball rotation): a mouse / one-finger drag on the preview turns it about the
	view's axes in any direction (it flips fully over), the release velocity carries on and decays, the
	gamepad right stick turns it while held (inertia on release), the mouse wheel / a pinch zooms a little,
	and an untouched preview eases back upright into a slow idle spin. The camera sits on +X looking at the
	model's centre at a distance that fits the whole model in any orientation (x the zoom).
	  preview:SetItem(itemId?, skinId?)   swaps the model (the spin is kept); nil shows nothing
	  preview:SetColor(color)             the splat behind the weapon
	  preview:SetVisible(visible)         preview:Step(dt)   (the owner steps it while its screen shows)
	  preview:GetState() -> { ItemId, SkinId, Look, Up, Heading, Zoom, Velocity, Dragging, HasModel }
	  preview:Destroy()
]]

local UserInputService = game:GetService("UserInputService")

local SpinMath = require(script.Parent.SpinMath)
local WeaponModels = require(script.Parent.WeaponModels)

export type Layout = {
	Name: string,
	Position: UDim2,
	Size: UDim2,
	AnchorPoint: Vector2?,
	ZIndex: number?,
	Splat: string?, -- image behind the weapon
	Color: Color3?,
	Sway: number?, -- (2026-10-13, Weapons screen) radians: the idle sways around the rest pose instead of spinning
}

export type Preview = {
	Frame: Frame,
	Viewport: ViewportFrame,
	SetItem: (self: Preview, itemId: string?, skinId: string?) -> (),
	SetColor: (self: Preview, color: Color3) -> (),
	SetVisible: (self: Preview, visible: boolean) -> (),
	Step: (self: Preview, dt: number) -> (),
	Grab: (self: Preview) -> (),
	Drag: (self: Preview, dx: number, dy: number, dt: number) -> (),
	Release: (self: Preview) -> (),
	GetState: (self: Preview) -> { [string]: any },
	Destroy: (self: Preview) -> (),
}

local WeaponPreview = {}

WeaponPreview.Fov = 34
WeaponPreview.Margin = 1.04
WeaponPreview.Lift = 0.1 -- the camera looks slightly down at the weapon

local POINTER_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

function WeaponPreview.new(parent: Instance, layout: Layout): Preview
	local frame = Instance.new("Frame")
	frame.Name = layout.Name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = layout.AnchorPoint or Vector2.new(0.5, 0.5)
	frame.Position = layout.Position
	frame.Size = layout.Size
	frame.ZIndex = layout.ZIndex or 1
	frame.Active = true -- drags on the preview never reach the world
	frame:SetAttribute("LobbyRuntime", true)

	local splat = Instance.new("ImageLabel")
	splat.Name = "Splat"
	splat.BackgroundTransparency = 1
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Position = UDim2.fromScale(0.5, 0.52)
	splat.Size = UDim2.fromScale(0.86, 0.86)
	splat.Image = layout.Splat or ""
	splat.ImageColor3 = layout.Color or Color3.fromRGB(178, 240, 44)
	splat.ImageTransparency = 0.78
	splat.ScaleType = Enum.ScaleType.Fit
	splat.ZIndex = frame.ZIndex
	splat.Parent = frame

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Viewport"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(125, 125, 140)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(-1, -0.8, 0.25)
	viewport.ZIndex = frame.ZIndex + 1
	viewport.Active = false
	viewport.Parent = frame
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = WeaponPreview.Fov
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local spin = SpinMath.new(math.rad(-28))
	spin.Sway = layout.Sway
	local render: WeaponModels.Render? = nil
	local itemId: string? = nil
	local skinId: string? = nil
	local visible = true
	local destroyed = false
	local pointer: InputObject? = nil
	local lastPosition = Vector3.zero
	local lastTime = os.clock()
	local connections: { RBXScriptConnection } = {}

	local fittedZoom = 1
	local function fit()
		local current = render
		if current == nil then
			return
		end
		local size = frame.AbsoluteSize
		local aspect = if size.X > 0 and size.Y > 0 then size.X / size.Y else 1
		local distance = WeaponModels.fitDistance(current.Radius, camera.FieldOfView, aspect, WeaponPreview.Margin)
		fittedZoom = spin.Zoom
		camera.CFrame = WeaponModels.sideView(distance * spin.Zoom, WeaponPreview.Lift)
	end

	local self = {} :: Preview
	self.Frame = frame
	self.Viewport = viewport

	function self.SetItem(_self: Preview, newItem: string?, newSkin: string?)
		if newItem == itemId and newSkin == skinId and (render ~= nil or newItem == nil) then
			return
		end
		itemId, skinId = newItem, newSkin
		local old = render
		if old ~= nil then
			old:Destroy()
		end
		render = WeaponModels.clone(newItem, newSkin)
		local current = render
		if current ~= nil then
			current:Place(SpinMath.rotation(spin))
			current.Model.Parent = world
		end
		fit()
	end

	function self.SetColor(_self: Preview, color: Color3)
		splat.ImageColor3 = color
	end

	function self.SetVisible(_self: Preview, shown: boolean)
		visible = shown
		frame.Visible = shown
		if not shown and spin.Dragging then
			SpinMath.release(spin)
			pointer = nil
		end
	end

	function self.Grab(_self: Preview)
		SpinMath.grab(spin)
	end

	function self.Drag(_self: Preview, dx: number, dy: number, dt: number)
		SpinMath.drag(spin, dx, dy, dt)
	end

	function self.Release(_self: Preview)
		SpinMath.release(spin)
	end

	function self.Step(_self: Preview, dt: number)
		if destroyed or not visible then
			return
		end
		local held = false
		if not spin.Dragging and UserInputService.GamepadEnabled then
			for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if input.KeyCode == Enum.KeyCode.Thumbstick2 then
					held = SpinMath.stick(spin, input.Position.X, input.Position.Y, dt)
					break
				end
			end
		end
		if not held then
			SpinMath.step(spin, dt)
		end
		if spin.Zoom ~= fittedZoom then
			fit()
		end
		local current = render
		if current ~= nil then
			current:Place(SpinMath.rotation(spin))
		end
	end

	function self.GetState(_self: Preview): { [string]: any }
		return {
			ItemId = itemId,
			SkinId = skinId,
			Look = { spin.Rotation.LookVector.X, spin.Rotation.LookVector.Y, spin.Rotation.LookVector.Z },
			Up = { spin.Rotation.UpVector.X, spin.Rotation.UpVector.Y, spin.Rotation.UpVector.Z },
			Heading = spin.Heading,
			Zoom = spin.Zoom,
			Dragging = spin.Dragging,
			Velocity = { spin.Velocity.X, spin.Velocity.Y },
			HasModel = render ~= nil,
		}
	end

	function self.Destroy(_self: Preview)
		if destroyed then
			return
		end
		destroyed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local current = render
		if current ~= nil then
			current:Destroy()
		end
		frame:Destroy()
	end

	table.insert(connections, frame.InputBegan:Connect(function(input: InputObject)
		if not visible or not POINTER_TYPES[input.UserInputType] or pointer ~= nil then
			return
		end
		pointer = input
		lastPosition = input.Position
		lastTime = os.clock()
		SpinMath.grab(spin)
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = pointer
		if held == nil then
			return
		end
		local matches = (held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
			or (held.UserInputType == Enum.UserInputType.Touch and input == held)
		if not matches then
			return
		end
		local now = os.clock()
		local delta = input.Position - lastPosition
		SpinMath.drag(spin, delta.X, delta.Y, now - lastTime)
		lastPosition = input.Position
		lastTime = now
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = pointer
		if held ~= nil and (input == held or input.UserInputType == held.UserInputType) then
			pointer = nil
			SpinMath.release(spin)
		end
	end))
	-- zoom: the mouse wheel over the preview, a pinch that starts on it
	table.insert(connections, frame.InputChanged:Connect(function(input: InputObject)
		if visible and input.UserInputType == Enum.UserInputType.MouseWheel then
			SpinMath.zoom(spin, input.Position.Z)
		end
	end))
	local pinchScale = 1
	table.insert(connections, UserInputService.TouchPinch:Connect(function(positions: { Vector2 }, scale: number, _velocity: number, state: Enum.UserInputState)
		if not visible then
			return
		end
		local first: Vector2? = positions[1]
		local inside = first ~= nil
			and first.X >= frame.AbsolutePosition.X
			and first.Y >= frame.AbsolutePosition.Y
			and first.X <= frame.AbsolutePosition.X + frame.AbsoluteSize.X
			and first.Y <= frame.AbsolutePosition.Y + frame.AbsoluteSize.Y
		if state == Enum.UserInputState.Begin then
			pinchScale = scale
		elseif inside and state == Enum.UserInputState.Change then
			SpinMath.zoom(spin, (scale - pinchScale) * 6)
			pinchScale = scale
		end
	end))
	table.insert(connections, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	frame.Parent = parent
	return self
end

return WeaponPreview
