--!strict
--[[
	EmoteWheel — the emote wheel's GUI (2026-10-14, GameplayNew HUD build, emote session; PLAN.md D9 ★A), built in
	code as a runtime ScreenGui (EmoteConfig.Wheel.ScreenName, DisplayOrder 12) so StarterGui.UI's screen registry is
	untouched. The look is the preview's (reference/gameplay_new/preview: gameplay.js "wheel", stage.css `.wheel`):
	  * Hub: a 184 px black 80 % circle with a grey ring and "Emote" (Fredoka One, white, dark outline);
	  * six options (150 × 64, black 80 %, corner 18, grey ring) on an ellipse (radius x 205 / y 175) around it,
	    1 on top then clockwise, each with a white -> #dedaf0 key cap (black outline) and the emote's name;
	  * the picked option rings white (4 px) on a lighter fill; hover / stick focus rings a softer white.
	Layout: scale units on a 16:9 Board (UIAspectRatioConstraint, AnchorPoint 0.5, 0.5, like the HUD), so it fits
	phone, tablet, console and PC; pixel values (outlines, corners, text sizes) are rescaled from their 1920 × 1080
	design values whenever the board resizes (the HUD Scaler's rule). The pop (×0.7 -> 1) is a UIScale on Wheel.
	API: EmoteWheel.build(parent?) -> Wheel; wheel:Render(scale, alpha, picked?, focus?); wheel:Resize(factor?);
	wheel:Destroy(). Options[i] are TextButtons (their Activated / MouseEnter / MouseLeave are EmoteController's).
	(audit 2026-11-14, round 7, client_ui_meta#24) the ModuleScript's attribute TouchTargets (unset = as before): on a touch
	screen each option gets an invisible Options[i].Hit button over it, at least 44 px each way (EmoteWheel.hitExtra),
	the same pick (EmoteController wires its Activated too). EmoteWheel.ForceTouch (specs, previews): on any screen.
	Owner: GameplayNew emote session, 2026-10-14 (reference/gameplay_new_live/emote/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService") -- (audit 2026-11-14, round 7, client_ui_meta#24)

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)

local W = EmoteConfig.Wheel
local DW, DH = W.DesignWidth, W.DesignHeight
local FONT = Enum.Font.FredokaOne

export type Option = {
	Button: TextButton,
	Ring: UIStroke,
	Corner: UICorner,
	Cap: Frame,
	CapStroke: UIStroke,
	CapCorner: UICorner,
	Key: TextLabel,
	Name: TextLabel,
	NameStroke: UIStroke,
	Hit: TextButton?, -- (audit 2026-11-14, round 7, client_ui_meta#24) the 44 px touch area (TouchTargets)
}

export type Wheel = {
	Gui: ScreenGui,
	Board: Frame,
	Wheel: Frame,
	Pop: UIScale,
	Hub: Frame,
	HubRing: UIStroke,
	Title: TextLabel,
	TitleStroke: UIStroke,
	Options: { Option },
	Factor: number,
	Render: (self: Wheel, scale: number, alpha: number, picked: number?, focus: number?) -> (),
	Resize: (self: Wheel, factor: number?) -> (),
	Destroy: (self: Wheel) -> (),
	_connection: RBXScriptConnection?,
}

local EmoteWheel = {}
EmoteWheel.__index = EmoteWheel

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local item = Instance.new(className)
	for key, value in props do
		(item :: any)[key] = value
	end
	if parent ~= nil then
		item.Parent = parent
	end
	return item
end

-- A design-px size / position inside a parent of `pw` × `ph` design px, as scale.
local function scaleOf(x: number, y: number, pw: number, ph: number): UDim2
	return UDim2.fromScale(x / pw, y / ph)
end

local function textLabel(name: string, text: string, color: Color3, parent: Instance): TextLabel
	return new("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Text = text,
		Font = FONT,
		TextColor3 = color,
		TextScaled = false,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, parent)
end

local function outline(thickness: number, parent: Instance): UIStroke
	return new("UIStroke", {
		Name = "Outline",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = W.Outline,
		LineJoinMode = Enum.LineJoinMode.Round,
		Thickness = thickness,
	}, parent)
end

-- Builds the ScreenGui (Enabled = false: EmoteController shows it) under `parent` (PlayerGui; specs pass a Folder).
function EmoteWheel.build(parent: Instance?): Wheel
	local gui: ScreenGui = new("ScreenGui", {
		Name = W.ScreenName,
		DisplayOrder = W.DisplayOrder,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	})
	gui:SetAttribute("DesignWidth", DW)
	gui:SetAttribute("DesignHeight", DH)
	-- (audit 2026-11-14, round 7, client_ui_meta#24) the touch areas: the attribute, on a touch screen (or ForceTouch)
	local touchTargets = script:GetAttribute("TouchTargets") == true
		and (UserInputService.TouchEnabled or (EmoteWheel :: any).ForceTouch == true)
	gui:SetAttribute("Owner", "EmoteController (GameplayNew emote session, 2026-10-14)")

	local board: Frame = new("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, gui)
	new("UIAspectRatioConstraint", { AspectRatio = DW / DH }, board)

	local wheel: Frame = new("Frame", {
		Name = "Wheel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, board)
	local pop: UIScale = new("UIScale", { Name = "Pop", Scale = W.PopFrom }, wheel)

	local hub: Frame = new("Frame", {
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = scaleOf(W.HubSize, W.HubSize, DW, DH),
		BackgroundColor3 = W.Fill,
		BackgroundTransparency = W.FillTransparency,
		BorderSizePixel = 0,
	}, wheel)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, hub)
	local hubRing: UIStroke = new("UIStroke", {
		Name = "Ring",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = W.Ring,
		Transparency = W.RingTransparency,
		Thickness = W.HubRingThickness,
	}, hub)
	local title = textLabel("Title", "Emote", Color3.new(1, 1, 1), hub)
	local titleStroke = outline(W.HubStroke, title)

	local options: { Option } = {}
	for index, emote in EmoteConfig.Emotes do
		local offset = EmoteConfig.optionOffset(index)
		local button: TextButton = new("TextButton", {
			Name = "Option" .. index,
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + offset.X / DW, 0.5 + offset.Y / DH),
			Size = scaleOf(W.OptionWidth, W.OptionHeight, DW, DH),
			BackgroundColor3 = W.Fill,
			BackgroundTransparency = W.FillTransparency,
			BorderSizePixel = 0,
			Selectable = false,
		}, wheel)
		button:SetAttribute("Emote", emote.Name)
		button:SetAttribute("Index", index)
		local corner: UICorner = new("UICorner", { CornerRadius = UDim.new(0, W.OptionCorner) }, button)
		local ring: UIStroke = new("UIStroke", {
			Name = "Ring",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = W.Ring,
			Transparency = W.RingTransparency,
			Thickness = W.RingThickness,
		}, button)
		local content: Frame = new("Frame", {
			Name = "Content",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		}, button)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(W.OptionGap / W.OptionWidth, 0),
		}, content)
		local cap: Frame = new("Frame", {
			Name = "Cap",
			LayoutOrder = 1,
			Size = scaleOf(W.CapSize, W.CapSize, W.OptionWidth, W.OptionHeight),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, content)
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(W.CapTop, W.CapBottom),
		}, cap)
		local capCorner: UICorner = new("UICorner", { CornerRadius = UDim.new(0, W.CapCorner) }, cap)
		local capStroke: UIStroke = new("UIStroke", {
			Name = "Ring",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = W.CapOutline,
			Thickness = W.CapOutlineThickness,
		}, cap)
		local key = textLabel("Key", tostring(index), Color3.new(0, 0, 0), cap)
		local name: TextLabel = new("TextLabel", {
			Name = "Name",
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Text = emote.Name,
			Font = FONT,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 30 / W.OptionHeight),
		}, content)
		local nameStroke = outline(W.OptionStroke, name)
		local hit: TextButton? = nil
		if touchTargets then -- (audit 2026-11-14, round 7, client_ui_meta#24) invisible, over the option (Resize sizes it)
			hit = new("TextButton", {
				Name = "Hit",
				Text = "",
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
			}, button)
		end
		options[index] = {
			Button = button,
			Ring = ring,
			Corner = corner,
			Cap = cap,
			CapStroke = capStroke,
			CapCorner = capCorner,
			Key = key,
			Name = name,
			NameStroke = nameStroke,
			Hit = hit,
		}
	end

	local self = setmetatable({
		Gui = gui,
		Board = board,
		Wheel = wheel,
		Pop = pop,
		Hub = hub,
		HubRing = hubRing,
		Title = title,
		TitleStroke = titleStroke,
		Options = options,
		Factor = 1,
	}, EmoteWheel)
	local result = (self :: any) :: Wheel
	result._connection = board:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		result:Resize()
	end)
	result:Resize()
	result:Render(W.PopFrom, 0, nil, nil)
	if parent ~= nil then
		gui.Parent = parent
	end
	return result
end

-- The board's px per design px (it keeps 16:9 inside the screen).
function EmoteWheel.factorOf(size: Vector2): number
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / DW, size.Y / DH)
end

local function px(value: number, f: number): number
	return math.max(math.round(value * f), 1)
end

-- Rescales every pixel value from its 1920 × 1080 design value (outlines, corners, text sizes): px per design px =
-- `factor` (specs, previews) or the board's own (EmoteWheel.factorOf).
function EmoteWheel.Resize(self: Wheel, factor: number?)
	local f = factor or EmoteWheel.factorOf(self.Board.AbsoluteSize)
	self.Factor = f
	self.Title.TextSize = px(W.HubTextSize, f)
	self.TitleStroke.Thickness = math.max(W.HubStroke * f, 0.75)
	for _, option in self.Options do
		option.Corner.CornerRadius = UDim.new(0, px(W.OptionCorner, f))
		option.CapCorner.CornerRadius = UDim.new(0, px(W.CapCorner, f))
		option.CapStroke.Thickness = math.max(W.CapOutlineThickness * f, 0.75)
		option.Key.TextSize = px(W.CapTextSize, f)
		option.Name.TextSize = px(W.OptionTextSize, f)
		option.NameStroke.Thickness = math.max(W.OptionStroke * f, 0.75)
		local hit = option.Hit
		if hit ~= nil then -- (audit 2026-11-14, round 7, client_ui_meta#24) at least 44 px each way at this factor
			local extra = EmoteWheel.hitExtra(f)
			hit.Size = UDim2.new(1, extra.X, 1, extra.Y)
		end
	end
	-- the rings depend on the state too: Render redraws them with the last state
	local last = (self :: any)._last
	if last ~= nil then
		self:Render(last[1], last[2], last[3], last[4])
	end
end

local function fade(base: number, alpha: number): number
	return 1 - (1 - base) * alpha
end

-- (audit 2026-11-14, round 7, client_ui_meta#24) how much an option's touch area grows (px each way) so it is
-- at least 44 px wide and tall at `f` px per design px (0 where the option is that big already)
function EmoteWheel.hitExtra(f: number): Vector2
	-- rounded up: GUI offsets are whole px
	return Vector2.new(math.ceil(math.max(0, 44 - W.OptionWidth * f)), math.ceil(math.max(0, 44 - W.OptionHeight * f)))
end

-- Draws the wheel at pop `scale` and opacity `alpha` (0..1), option `picked` ringed white, option `focus` (hover or
-- stick) ringed softly.
function EmoteWheel.Render(self: Wheel, scale: number, alpha: number, picked: number?, focus: number?)
	(self :: any)._last = { scale, alpha, picked, focus }
	local f = self.Factor
	self.Pop.Scale = scale
	self.Hub.BackgroundTransparency = fade(W.FillTransparency, alpha)
	self.HubRing.Transparency = fade(W.RingTransparency, alpha)
	self.HubRing.Thickness = math.max(W.HubRingThickness * f, 1)
	self.Title.TextTransparency = fade(0, alpha)
	self.TitleStroke.Transparency = fade(0, alpha)
	for index, option in self.Options do
		local isPicked = picked == index
		local isFocus = not isPicked and focus == index
		local button = option.Button
		button.BackgroundColor3 = if isPicked then W.PickedFill else W.Fill
		button.BackgroundTransparency = fade(if isPicked then W.PickedFillTransparency else W.FillTransparency, alpha)
		local ring = option.Ring
		if isPicked then
			ring.Color = W.PickedRing
			ring.Transparency = fade(0, alpha)
			ring.Thickness = math.max(W.PickedRingThickness * f, 1)
		elseif isFocus then
			ring.Color = W.PickedRing
			ring.Transparency = fade(W.FocusRingTransparency, alpha)
			ring.Thickness = math.max(W.PickedRingThickness * 0.75 * f, 1)
		else
			ring.Color = W.Ring
			ring.Transparency = fade(W.RingTransparency, alpha)
			ring.Thickness = math.max(W.RingThickness * f, 1)
		end
		option.Cap.BackgroundTransparency = fade(0, alpha)
		option.CapStroke.Transparency = fade(0, alpha)
		option.Key.TextTransparency = fade(0, alpha)
		option.Name.TextTransparency = fade(0, alpha)
		option.NameStroke.Transparency = fade(0, alpha)
		button.Active = alpha > 0.5
		if option.Hit ~= nil then
			(option.Hit :: TextButton).Active = alpha > 0.5 -- (audit 2026-11-14, round 7, client_ui_meta#24)
		end
	end
end

function EmoteWheel.Destroy(self: Wheel)
	local connection = self._connection
	if connection ~= nil then
		connection:Disconnect()
		self._connection = nil
	end
	self.Gui:Destroy()
end

return EmoteWheel
