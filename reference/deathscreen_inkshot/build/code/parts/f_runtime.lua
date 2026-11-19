------------------------------------------------------------------------------------------------
-- (2026-10-17) The InkShot card
------------------------------------------------------------------------------------------------

local function mark(instance: Instance)
	instance:SetAttribute(RUNTIME, true)
end

local function colorSequence(colors: { Color3 }): ColorSequence
	if #colors == 2 then
		return ColorSequence.new(colors[1], colors[2])
	end
	local keys = {}
	for index, color in colors do
		table.insert(keys, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return ColorSequence.new(keys)
end

local function mixColors(a: { Color3 }, b: { Color3 }, k: number): { Color3 }
	local out = {}
	for index, color in a do
		out[index] = color:Lerp(b[index], k)
	end
	return out
end

-- LobbyController.WeaponModels (the skinned 3D render), loaded on first use: a missing lobby must not break the HUD.
local weaponModels: any = nil
local weaponModelsTried = false
local function getWeaponModels(): any
	if not weaponModelsTried then
		weaponModelsTried = true
		local controllers = script.Parent.Parent.Parent.Parent
		local lobby = controllers:FindFirstChild("LobbyController")
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, loaded = pcall(require, module)
			if ok then
				weaponModels = loaded
			end
		end
	end
	return weaponModels
end

local function hasModel(item: string): boolean
	local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
	local model = if folder ~= nil then folder:FindFirstChild(item) else nil
	return model ~= nil and model:IsA("Model")
end

local function clearIcon(render: ImageLabel)
	local models = getWeaponModels()
	if models ~= nil then
		pcall(models.icon, render, nil)
	end
	local stray = render:FindFirstChild("LobbyIcon")
	if stray ~= nil then
		stray:Destroy()
	end
end

-- The killing item's picture in the gun spot (D4 A / D5 A): the render for the default skin, a 3D model for a skin or
-- an item without a render; nil hides the spot.
local function setGun(view: View, item: string?, kind: string?, skin: string?): { Item: string?, Kind: string?, Skin: string?, Model: boolean, Image: string }
	local gun, render, glint = view.Gun, view.Render, view.Glint
	if gun == nil or render == nil then
		return { Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" }
	end
	if item == nil or kind == nil then
		gun.Visible = false
		render.Image = ""
		clearIcon(render)
		if glint ~= nil then
			glint.Image = ""
			glint.Visible = false
		end
		return { Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" }
	end
	gun.Visible = true
	local box = BOX[kind] or BOX.Gun
	local ev = EV3_BOX[kind] or EV3_BOX.Gun
	local skinned = kind ~= "Icon" and skin ~= nil and skin ~= "" and skin ~= "Default"
	local picture = IMAGES[item]
	local size = box.Size
	local fitted = PICTURE_SIZE[item]
	if fitted ~= nil and not skinned and picture ~= nil then
		size = Vector2.new(fitted.X * box.Size.X / ev.X, fitted.Y * box.Size.Y / ev.Y)
	end
	render.Size = UDim2.fromScale(size.X, size.Y)
	render.Position = UDim2.fromScale(0.5, 0.5)
	render.Rotation = box.Rotation
	render.ScaleType = Enum.ScaleType.Fit
	local model = skinned or picture == nil
	if model then
		render.Image = ""
		local models = getWeaponModels()
		if models ~= nil then
			local ok = pcall(models.icon, render, item, if skinned then skin else nil, 0)
			local icon = if ok then render:FindFirstChildWhichIsA("ViewportFrame") else nil
			if icon ~= nil then
				mark(icon)
			end
		end
	else
		clearIcon(render)
		render.Image = picture :: string
	end
	if glint ~= nil then
		local white = if not model then GLINTS[item] else nil
		glint.Image = white or ""
		glint.Size = render.Size
		glint.Position = render.Position
		glint.Rotation = render.Rotation
		glint.ScaleType = render.ScaleType
		glint.Visible = false
	end
	return { Item = item, Kind = kind, Skin = skin, Model = model, Image = render.Image }
end

local function build(gui: ScreenGui): View?
	local screen = guiChild(gui, "Screen")
	local frame = guiChild(screen, "Border")
	local cardInstance = if screen ~= nil then screen:FindFirstChild("SplatCard", true) else nil
	if screen == nil or frame == nil or cardInstance == nil or not cardInstance:IsA("GuiObject") then
		return nil
	end
	local card = cardInstance :: GuiObject
	local screenObject = screen :: GuiObject

	-- Ink (V1, unchanged): the border scales about the screen centre; its drips; the flood panels for the Goo style
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local drips = collectDrips(frame)
	makeFalls(drips, imageChild(card, "Droplet"))
	local images: { ImageLabel } = {}
	for _, descendant in frame:GetDescendants() do
		if descendant:IsA("ImageLabel") and descendant:GetAttribute("NoTint") ~= true then
			table.insert(images, descendant)
		end
	end
	local shadeAttribute = frame:GetAttribute("BaseShade")
	local baseShade = if type(shadeAttribute) == "number" then shadeAttribute else BASE_SHADE
	local z = frame.ZIndex + 1
	local panels: { Frame } = {}
	local feathers: { UIGradient } = {}
	local floodPanels: { { Name: string, Anchor: Vector2, Position: UDim2, Rotation: number } } = {
		{ Name = "FloodTop", Anchor = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Rotation = 90 },
		{ Name = "FloodBottom", Anchor = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Rotation = 270 },
		{ Name = "FloodLeft", Anchor = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Rotation = 0 },
		{ Name = "FloodRight", Anchor = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Rotation = 180 },
	}
	for _, spec in floodPanels do
		local made, gradient = panel(screenObject, spec.Name, spec.Anchor, spec.Position, z, spec.Rotation)
		table.insert(panels, made)
		table.insert(feathers, gradient)
	end

	-- the card: art painted with the killer's ink, each part's role and home for the entrance
	local tinted: { ImageLabel } = {}
	for _, descendant in card:GetDescendants() do
		if descendant:IsA("ImageLabel") and descendant:GetAttribute("InkTint") == true then
			table.insert(tinted, descendant)
		end
	end
	local entrance: { EntrancePart } = {}
	for _, piece in card:GetChildren() do
		if piece:IsA("GuiObject") then
			local role = if SPLAT_PARTS[piece.Name] then "Splat" else (CARD_ROLES :: any)[piece.Name] or "Card"
			table.insert(entrance, {
				Part = piece,
				Role = role,
				Home = piece.Position,
				HomeRotation = piece.Rotation,
				HomeSize = piece.Size,
				-- SPAWN is posed by Size: UiFx owns its UIScale (hover / press)
				Scale = if role == "Spawn" then nil else uiScale(piece, "EnterScale"),
			})
		end
	end
	local splat = imageChild(card, "Splat")
	local splatCentre = if splat ~= nil then Vector2.new(splat.Position.X.Scale, splat.Position.Y.Scale) else Vector2.new(0.5, 0.5)
	local designW, designH = card:GetAttribute("DesignW"), card:GetAttribute("DesignH")
	local cardDesign = Vector2.new(if type(designW) == "number" then designW else 821, if type(designH) == "number" then designH else 411)
	local cardAspect = cardDesign.X / cardDesign.Y
	local aspect = card:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectRatio > 0 then
		cardAspect = aspect.AspectRatio
	end

	-- the avatar, the killer-down X
	local well = guiChild(card, "AvatarWell")
	local clip = guiChild(well, "AvatarClip")
	local down = guiChild(well, "KillerDown")
	-- the gun spot
	local gun = guiChild(card, "KillerGun")
	local glint = imageChild(gun, "Glint")
	-- the HP bar (a Figma partial bar: its full box is kept, the binder sets Size and Position from the left edge)
	local health = guiChild(card, "KillerHealth")
	local fill = guiChild(health, "Fill")
	-- SPAWN
	local buttonInstance = card:FindFirstChild("SpawnButton")
	local button: GuiButton? = if buttonInstance ~= nil and buttonInstance:IsA("GuiButton") then buttonInstance else nil
	if button ~= nil then
		button.AutoButtonColor = false
		button.Selectable = false -- gamepads press A (Jump) instead of selecting it
	end
	local face = guiChild(button, "Face")
	local shine = guiChild(button, "Shine")
	local seconds = textChild(button, "Seconds")
	local keyCap = guiChild(button, "KeyCap")
	local keyText = textChild(keyCap, "Key")
	if keyText == nil and keyCap ~= nil then
		local found = keyCap:FindFirstChild("Key", true)
		keyText = if found ~= nil and found:IsA("TextLabel") then found else nil
	end
	-- (2026-10-18) the lobby SPAWN button (Jelly mode): its jelly, bubbles, grey copies and a few falling droplets
	local jelly: JellyView? = nil
	local blob = guiChild(button, "Blob")
	if blob ~= nil then
		local function part(inst: GuiObject): JellyPart
			return { Inst = inst, Size = inst.Size, Position = inst.Position }
		end
		local greys: { ImageLabel } = {}
		for _, descendant in blob:GetDescendants() do
			if descendant.Name == "Grey" and descendant:IsA("ImageLabel") then
				table.insert(greys, descendant)
			end
		end
		local bubbles: { [number]: JellyPart } = {}
		for index = 1, 6 do
			local bubble = guiChild(blob, "Bubble" .. index)
			if bubble ~= nil then
				bubbles[index] = part(bubble)
			end
		end
		local drops: { ImageLabel } = {}
		local source = imageChild(blob, "Bubble5") or imageChild(blob, "Bubble6")
		if source ~= nil then
			for index = 1, JELLY_DROPS do
				local drop = Instance.new("ImageLabel")
				drop.Name = "Drop" .. index
				drop.AnchorPoint = Vector2.new(0.5, 0.5)
				drop.BackgroundTransparency = 1
				drop.Image = source.Image
				drop.ScaleType = source.ScaleType
				drop.ZIndex = source.ZIndex
				drop.Visible = false
				drop.Parent = blob
				mark(drop)
				table.insert(drops, drop)
			end
		end
		local swirls = guiChild(blob, "Swirls")
		local labelPart = guiChild(button, "Label")
		jelly = {
			Blob = part(blob),
			Body = imageChild(blob, "Body"),
			Swirls = if swirls ~= nil then part(swirls) else nil,
			Bubbles = bubbles,
			Greys = greys,
			Drops = drops,
			TitleScale = if labelPart ~= nil then uiScale(labelPart, "StampScale") else nil,
			KeyHome = if keyCap ~= nil then keyCap.Position else nil,
			KeyHomeSize = if keyCap ~= nil then keyCap.Size else nil,
		}
	end
	local line = textChild(card, "WeaponLine")
	if line == nil then
		local found = card:FindFirstChild("WeaponLine")
		local text = if found ~= nil then found:FindFirstChild("Text") else nil
		line = if text ~= nil and text:IsA("TextLabel") then text else nil
	end

	-- the Splat motion's runtime parts (V1): the hit over everything, the droplets between the border and the card
	local motionStyle = if gui:GetAttribute("MotionStyle") == "Goo" then "Goo" else "Splat"
	local fullMotion = gui:GetAttribute("FullMotion") == true
	local hit: ImageLabel? = nil
	local fx: Frame? = nil
	if motionStyle == "Splat" then
		local old = screenObject:FindFirstChild("InkHit")
		if old ~= nil then
			old:Destroy()
		end
		local made = Instance.new("ImageLabel")
		made.Name = "InkHit"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.Image = InkSplat.Art.Splats[1]
		made.ImageTransparency = 1
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.ZIndex = 1000
		made.Visible = false
		made.Parent = screenObject
		mark(made)
		hit = made
		fx = InkSplat.layer(screenObject, "InkFx", z)
		mark(fx :: Frame)
	end

	local view: View = {
		Gui = gui,
		Screen = screenObject,
		Frame = frame,
		FloodScale = uiScale(frame, "FloodScale"),
		Images = images,
		Drips = drips,
		Panels = panels,
		Feathers = feathers,
		Fades = {},
		Layout = "InkShot",
		BaseShade = baseShade,
		Motion = motionStyle,
		FullMotion = fullMotion,
		Hit = hit,
		Fx = fx,
		Spray = if fx ~= nil then InkSplat.Spray.new(fx) else nil,
		Launched = {},
		Card = card,
		CardDesign = cardDesign,
		CardAspect = cardAspect,
		SplatCentre = splatCentre,
		Entrance = entrance,
		Splat = splat,
		Tinted = tinted,
		Name = guiChild(card, "KillerName"),
		Line = line,
		Tag = guiChild(card, "SplattedBy"),
		Photo = imageChild(clip, "Photo"),
		Glyph = guiChild(clip, "Glyph"),
		Down = down,
		DownScale = if down ~= nil then uiScale(down, "StampScale") else nil,
		Gun = gun,
		Render = imageChild(gun, "Render"),
		Glint = glint,
		GlintGradient = if glint ~= nil then glint:FindFirstChildOfClass("UIGradient") else nil,
		Health = health,
		Fill = fill,
		FillGradient = if fill ~= nil then fill:FindFirstChildOfClass("UIGradient") else nil,
		FillHome = if fill ~= nil then fill.Size else UDim2.fromScale(1, 1),
		Ghost = guiChild(health, "Ghost"),
		Flash = guiChild(fill, "Flash"),
		Button = button,
		Face = face,
		FaceGradient = if face ~= nil then face:FindFirstChildOfClass("UIGradient") else nil,
		Shine = shine,
		ShineGradient = if shine ~= nil then shine:FindFirstChildOfClass("UIGradient") else nil,
		ButtonLabel = guiChild(button, "Label"),
		Seconds = seconds,
		SecondsScale = if seconds ~= nil then uiScale(seconds, "BumpScale") else nil,
		KeyCap = keyCap,
		KeyText = keyText,
		KeyScale = if keyCap ~= nil then uiScale(keyCap, "PopScale") else nil,
		Jelly = jelly,
	}
	for _, item in entrance do
		Fade.capture(item.Part)
	end
	if shine ~= nil then
		shine.Visible = false
	end
	if keyCap ~= nil then
		keyCap.Visible = false
	end
	if down ~= nil then
		down.Visible = false
	end
	if glint ~= nil then
		glint.Visible = false
	end
	return view
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

