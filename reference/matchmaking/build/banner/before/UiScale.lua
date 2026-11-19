--!strict
--[[
	UiScale — one client module that replaces every designer `Scaler` LocalScript of StarterGui.UI
	(none of them may run; Documentation/WAVE_H.md §4.7). The layouts are scale-based (aspect-locked
	sections), so they already fit PC, phone, tablet and console; only pixel values must follow the screen:

	  * UIStroke.Thickness from the "BaseThickness" attribute (authored at the screen's DesignWidth x
	    DesignHeight, default 1920 x 1080): max(base * f, 0.75) — divided by the label's "BigText" UIScale
	    when the label is enlarged (that UIScale enlarges its outline too).
	  * UIShadow BlurRadius / Offset / Spread from "BaseBlur" / "BaseOffset" (Vector2) / "BaseSpread", in
	    whole pixels; a non-zero value stays at least 1 px on small screens (the WeaponShop Scaler's rule,
	    used for every screen).
	  * UITextSizeConstraint MaxTextSize / MinTextSize from optional "BaseMaxTextSize" / "BaseMinTextSize"
	    (1..100). None is authored today: every constraint is 1..100, the engine's own range.
	  * "FitLine" one-line TextLabels: Roblox draws text at most 100 px tall. A FitLine label whose box is
	    taller is drawn at 100 px and enlarged by a UIScale named "BigText" (its authored Size is kept in
	    the "BaseSize" attribute), so big titles keep their size on large screens.
	  * Text copies: a TextLabel "Shadow" next to a TextLabel "Text" always shows the same words.
	f = min(width / DesignWidth, height / DesignHeight) of the ScreenGui's AbsoluteSize (the camera's
	viewport until the ScreenGui has a size). The button Hover / Pressed layers the Scalers also drove are
	UiFx's (button states).

	Pure math (unit-tested with fake viewports):
	  UiScale.factor(size, designWidth?, designHeight?) -> number
	  UiScale.strokeThickness(base, factor, bigScale?) -> number
	  UiScale.pixels(value, factor) -> number
	  UiScale.textSize(base, factor) -> number
	  UiScale.fitLine(baseSize, parentHeight) -> (bigScale: number?, size: UDim2)
	Instances:
	  UiScale.Apply(instance, factor)           one UIStroke / UIShadow / UITextSizeConstraint
	  UiScale.ApplyAll(root, factor)
	  UiScale.FitLine(label, factor?)           re-fit one FitLine label to its parent's current size
	  UiScale.FactorOf(gui) -> number
	  UiScale.Attach(gui) -> Attachment         keeps a ScreenGui scaled: viewport / safe-area changes, new
	                                            descendants, FitLine labels, text copies
	Owner: Chat 30.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local ATTR = Keys.UiAttributes

local DEFAULT_DESIGN_WIDTH = 1920
local DEFAULT_DESIGN_HEIGHT = 1080
local MIN_STROKE = 0.75 -- px: a non-zero outline never disappears
local MAX_TEXT = 100 -- px: Roblox's largest glyph size
local BIG_TEXT_SCALE = "BigText" -- the UIScale child of an enlarged FitLine label (designer name)
local TEXT_COPY = "Shadow" -- a TextLabel mirroring its sibling "Text"
local TEXT_SOURCE = "Text"

export type Attachment = {
	Gui: LayerCollector,
	Refresh: (self: Attachment) -> (),
	GetFactor: (self: Attachment) -> number,
	Destroy: (self: Attachment) -> (),
}

local UiScale = {}

UiScale.DesignWidth = DEFAULT_DESIGN_WIDTH
UiScale.DesignHeight = DEFAULT_DESIGN_HEIGHT
UiScale.MaxTextSize = MAX_TEXT

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

------------------------------------------------------------------------------------------------
-- Math
------------------------------------------------------------------------------------------------

-- Scale of a screen of `size` px against its design size; 1 while the size is unknown.
function UiScale.factor(size: Vector2, designWidth: number?, designHeight: number?): number
	local dw = if type(designWidth) == "number" and designWidth > 0 then designWidth else DEFAULT_DESIGN_WIDTH
	local dh = if type(designHeight) == "number" and designHeight > 0 then designHeight else DEFAULT_DESIGN_HEIGHT
	if not (size.X > 0 and size.Y > 0) or not finite(size.X) or not finite(size.Y) then
		return 1
	end
	return math.min(size.X / dw, size.Y / dh)
end

function UiScale.strokeThickness(base: number, factor: number, bigScale: number?): number
	local k = if type(bigScale) == "number" and bigScale > 0 then bigScale else 1
	local minimum = if base > 0 then MIN_STROKE else 0
	return math.max(base * factor, minimum) / k
end

-- Whole pixels; a non-zero value keeps at least 1 px (sign preserved).
function UiScale.pixels(value: number, factor: number): number
	local scaled = value * factor
	if scaled == 0 or not finite(scaled) then
		return 0
	end
	local sign = if scaled < 0 then -1 else 1
	return sign * math.max(1, math.round(math.abs(scaled)))
end

function UiScale.textSize(base: number, factor: number): number
	return math.clamp(math.round(base * factor), 1, MAX_TEXT)
end

--[[
	A one-line label of authored size `baseSize` inside a parent `parentHeight` px tall: nil and the
	authored size while it fits Roblox's 100 px text, else the "BigText" scale k and the size to draw at
	(baseSize / k, drawn at 100 px and enlarged k times).
]]
function UiScale.fitLine(baseSize: UDim2, parentHeight: number): (number?, UDim2)
	local need = baseSize.Y.Scale * parentHeight + baseSize.Y.Offset -- the box is one line tall
	if not (need > MAX_TEXT) then
		return nil, baseSize
	end
	local k = need / MAX_TEXT
	return k, UDim2.new(baseSize.X.Scale / k, baseSize.X.Offset / k, baseSize.Y.Scale / k, baseSize.Y.Offset / k)
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function bigScaleOf(parent: Instance?): number
	local big = if parent ~= nil then parent:FindFirstChild(BIG_TEXT_SCALE) else nil
	if big ~= nil and big:IsA("UIScale") then
		return big.Scale
	end
	return 1
end

function UiScale.Apply(instance: Instance, factor: number)
	if instance:IsA("UIStroke") then
		local base = instance:GetAttribute(ATTR.BaseThickness)
		if type(base) == "number" then
			instance.Thickness = UiScale.strokeThickness(base, factor, bigScaleOf(instance.Parent))
		end
	elseif instance.ClassName == "UIShadow" then
		local shadow = instance :: any -- UIShadow: BlurRadius UDim, Offset UDim2, Spread UDim2
		local blur = instance:GetAttribute(ATTR.BaseBlur)
		if type(blur) == "number" then
			shadow.BlurRadius = UDim.new(0, UiScale.pixels(blur, factor))
		end
		local offset = instance:GetAttribute(ATTR.BaseOffset)
		if typeof(offset) == "Vector2" then
			shadow.Offset = UDim2.fromOffset(UiScale.pixels(offset.X, factor), UiScale.pixels(offset.Y, factor))
		end
		local spread = instance:GetAttribute(ATTR.BaseSpread)
		if type(spread) == "number" then
			local px = UiScale.pixels(spread, factor)
			shadow.Spread = UDim2.fromOffset(px, px)
		end
	elseif instance:IsA("UITextSizeConstraint") then
		local maxBase = instance:GetAttribute(ATTR.BaseMaxTextSize)
		local minBase = instance:GetAttribute(ATTR.BaseMinTextSize)
		if type(maxBase) == "number" then
			instance.MaxTextSize = UiScale.textSize(maxBase, factor)
		end
		if type(minBase) == "number" then
			instance.MinTextSize = math.min(UiScale.textSize(minBase, factor), instance.MaxTextSize)
		end
	end
end

function UiScale.ApplyAll(root: Instance, factor: number)
	UiScale.Apply(root, factor)
	for _, descendant in root:GetDescendants() do
		UiScale.Apply(descendant, factor)
	end
end

local function designSize(gui: Instance): (number?, number?)
	local w = gui:GetAttribute(ATTR.DesignWidth)
	local h = gui:GetAttribute(ATTR.DesignHeight)
	return if type(w) == "number" then w else nil, if type(h) == "number" then h else nil
end

local function viewportSize(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.zero
end

-- The scale of a ScreenGui (or any GuiBase2d with the design attributes up its tree).
function UiScale.FactorOf(gui: Instance): number
	local w, h = designSize(gui)
	local size = if gui:IsA("GuiBase2d") then gui.AbsoluteSize else Vector2.zero
	if not (size.X > 0 and size.Y > 0) then
		size = viewportSize()
	end
	return UiScale.factor(size, w, h)
end

local function isFitLine(instance: Instance): boolean
	return instance:IsA("TextLabel") and instance:GetAttribute(ATTR.FitLine) == true
end

-- Re-fits a FitLine label to its parent's current height (same steps as the designer's Scaler).
function UiScale.FitLine(label: TextLabel, factor: number?)
	local parent = label.Parent
	if parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	local base = label:GetAttribute(ATTR.BaseSize)
	local baseSize: UDim2
	if typeof(base) == "UDim2" then
		baseSize = base
	else
		baseSize = label.Size
		label:SetAttribute(ATTR.BaseSize, baseSize)
	end
	local k, size = UiScale.fitLine(baseSize, parent.AbsoluteSize.Y)
	local scale = label:FindFirstChild(BIG_TEXT_SCALE)
	if k == nil then
		if scale ~= nil then
			scale:Destroy()
			label.Size = baseSize
		end
		label.TextScaled = true
	else
		local uiScale: UIScale
		if scale ~= nil and scale:IsA("UIScale") then
			uiScale = scale
		else
			uiScale = Instance.new("UIScale")
			uiScale.Name = BIG_TEXT_SCALE
			uiScale.Parent = label
		end
		uiScale.Scale = k
		label.Size = size
		label.TextScaled = false
		label.TextSize = MAX_TEXT
	end
	local f = factor
	if f == nil then
		local gui = label:FindFirstAncestorWhichIsA("LayerCollector")
		f = if gui ~= nil then UiScale.FactorOf(gui) else 1
	end
	for _, child in label:GetChildren() do
		UiScale.Apply(child, f :: number)
	end
end

-- Keeps a "Shadow" TextLabel's words equal to its sibling "Text" (returns the connection, or nil).
local function linkTextCopy(copy: Instance): RBXScriptConnection?
	local parent = copy.Parent
	if parent == nil or copy.Name ~= TEXT_COPY or not copy:IsA("TextLabel") then
		return nil
	end
	local source = parent:FindFirstChild(TEXT_SOURCE)
	if source == nil or not source:IsA("TextLabel") then
		return nil
	end
	local target = copy :: TextLabel
	local origin = source :: TextLabel
	target.Text = origin.Text
	return origin:GetPropertyChangedSignal("Text"):Connect(function()
		target.Text = origin.Text
	end)
end

--[[
	Keeps `gui` scaled while it exists: every pixel value on AbsoluteSize changes (viewport, rotation,
	safe area, Enabled), new descendants, FitLine labels on their parent's size, text copies.
]]
function UiScale.Attach(gui: LayerCollector): Attachment
	if typeof(gui) ~= "Instance" or not gui:IsA("LayerCollector") then
		error("UiScale.Attach: gui must be a LayerCollector (ScreenGui)", 2)
	end
	local connections: { RBXScriptConnection } = {}
	local lineConnections: { [Instance]: { RBXScriptConnection } } = {}
	local copies: { [Instance]: RBXScriptConnection } = {}
	local destroyed = false
	local current = UiScale.FactorOf(gui)

	local function forget(instance: Instance)
		local list: { RBXScriptConnection }? = lineConnections[instance]
		if list ~= nil then
			for _, connection in list do
				connection:Disconnect()
			end
			lineConnections[instance] = nil
		end
		local copy: RBXScriptConnection? = copies[instance]
		if copy ~= nil then
			copy:Disconnect()
			copies[instance] = nil
		end
	end

	local function watchLine(label: TextLabel)
		if lineConnections[label] ~= nil then
			return
		end
		local list: { RBXScriptConnection } = {}
		lineConnections[label] = list
		local parent = label.Parent
		if parent ~= nil and parent:IsA("GuiBase2d") then
			table.insert(
				list,
				parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					UiScale.FitLine(label, current)
				end)
			)
		end
		table.insert(list, label.Destroying:Connect(function()
			forget(label)
		end))
		UiScale.FitLine(label, current)
	end

	local function watchCopy(copy: Instance)
		local known: RBXScriptConnection? = copies[copy]
		if known ~= nil then
			return
		end
		local connection = linkTextCopy(copy)
		if connection ~= nil then
			copies[copy] = connection
		end
	end

	local function applyAll()
		if destroyed then
			return
		end
		current = UiScale.FactorOf(gui)
		for _, descendant in gui:GetDescendants() do
			UiScale.Apply(descendant, current)
		end
	end

	local function adopt(instance: Instance)
		UiScale.Apply(instance, current)
		if isFitLine(instance) then
			watchLine(instance :: TextLabel)
		elseif instance.Name == TEXT_COPY and instance:IsA("TextLabel") then
			watchCopy(instance)
		end
	end

	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll))
	table.insert(
		connections,
		gui.DescendantAdded:Connect(function(instance: Instance)
			-- Deferred: a cloned subtree arrives child by child; its labels need their siblings.
			task.defer(function()
				if not destroyed and instance:IsDescendantOf(gui) then
					adopt(instance)
				end
			end)
		end)
	)
	table.insert(connections, gui.DescendantRemoving:Connect(forget))
	applyAll()
	for _, descendant in gui:GetDescendants() do
		if isFitLine(descendant) then
			watchLine(descendant :: TextLabel)
		elseif descendant.Name == TEXT_COPY and descendant:IsA("TextLabel") then
			watchCopy(descendant)
		end
	end

	local attachment: Attachment = {
		Gui = gui,
		Refresh = function(_self: Attachment)
			applyAll()
			for label in lineConnections do
				if label:IsA("TextLabel") then
					UiScale.FitLine(label, current)
				end
			end
		end,
		GetFactor = function(_self: Attachment): number
			return current
		end,
		Destroy = function(_self: Attachment)
			if destroyed then
				return
			end
			destroyed = true
			for _, connection in connections do
				connection:Disconnect()
			end
			for instance in lineConnections do
				forget(instance)
			end
			for instance in copies do
				forget(instance)
			end
		end,
	}
	return attachment
end

return UiScale
