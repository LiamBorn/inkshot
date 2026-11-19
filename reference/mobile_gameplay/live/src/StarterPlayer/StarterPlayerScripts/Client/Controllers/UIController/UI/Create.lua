--!strict
--[[
	Create — small typed Instance factory for code-built UI (no templates, no assets).

	Every size is in design pixels (the canvas UIScale maps them to the screen). UIStrokes record their
	design thickness in the "DesignThickness" attribute so the HUD can rescale them if the engine does
	not apply UIScale to strokes (see Hud:_applyStrokeScale).
]]

local Theme = require(script.Parent.Parent.Theme)

export type Props = { [string]: any }

local Create = {}

Create.STROKE_ATTRIBUTE = "DesignThickness"

function Create.new<T>(className: string, props: Props?, children: { Instance }?): T
	local instance = Instance.new(className)
	local parent: Instance? = nil
	if props ~= nil then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(instance :: any)[key] = value
			end
		end
	end
	if children ~= nil then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance :: any
end

local function merged(defaults: Props, props: Props?): Props
	if props == nil then
		return defaults
	end
	for key, value in props do
		defaults[key] = value
	end
	return defaults
end

-- Transparent container frame.
function Create.frame(props: Props?, children: { Instance }?): Frame
	return Create.new("Frame", merged({ BackgroundTransparency = 1, BorderSizePixel = 0 }, props), children)
end

-- Solid coloured frame.
function Create.box(color: Color3, props: Props?, children: { Instance }?): Frame
	return Create.new(
		"Frame",
		merged({ BackgroundColor3 = color, BackgroundTransparency = 0, BorderSizePixel = 0 }, props),
		children
	)
end

function Create.label(props: Props?, children: { Instance }?): TextLabel
	return Create.new(
		"TextLabel",
		merged({
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Theme.Font.Body,
			TextColor3 = Theme.Color.White,
			TextSize = 20,
			Text = "",
			RichText = false,
			TextWrapped = false,
		}, props),
		children
	)
end

function Create.button(props: Props?, children: { Instance }?): TextButton
	return Create.new(
		"TextButton",
		merged({
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			FontFace = Theme.Font.Display,
			TextColor3 = Theme.Color.White,
			TextSize = 28,
			Text = "",
		}, props),
		children
	)
end

-- UICorner: a number is a design-pixel radius; nil makes a full pill/circle.
function Create.corner(radius: number?): UICorner
	return Create.new("UICorner", {
		CornerRadius = if radius == nil then UDim.new(0.5, 0) else UDim.new(0, radius),
	})
end

function Create.stroke(thickness: number, color: Color3, transparency: number?, props: Props?): UIStroke
	local stroke: UIStroke = Create.new(
		"UIStroke",
		merged({
			Thickness = thickness,
			Color = color,
			Transparency = transparency or 0,
			LineJoinMode = Enum.LineJoinMode.Round,
		}, props)
	)
	stroke:SetAttribute(Create.STROKE_ATTRIBUTE, thickness)
	return stroke
end

-- Changes a stroke's design thickness (keeps the rescale attribute in sync).
function Create.setStrokeThickness(stroke: UIStroke, thickness: number, scale: number?)
	stroke:SetAttribute(Create.STROKE_ATTRIBUTE, thickness)
	stroke.Thickness = thickness * (scale or 1)
end

function Create.padding(all: number): UIPadding
	local unit = UDim.new(0, all)
	return Create.new("UIPadding", { PaddingTop = unit, PaddingBottom = unit, PaddingLeft = unit, PaddingRight = unit })
end

function Create.gradient(props: Props?): UIGradient
	return Create.new("UIGradient", props)
end

-- Circle of the given design diameter centred on `position` (AnchorPoint 0.5).
function Create.circle(diameter: number, color: Color3, props: Props?, children: { Instance }?): Frame
	local frame = Create.box(
		color,
		merged({ Size = UDim2.fromOffset(diameter, diameter), AnchorPoint = Vector2.new(0.5, 0.5) }, props),
		children
	)
	Create.corner().Parent = frame
	return frame
end

--[[
	NumberSequence with a hard step: `before` for t < at, `after` for t >= at. Used for liquid levels
	(linear gradients) and radial progress (conical gradients).
]]
function Create.stepSequence(at: number, before: number, after: number): NumberSequence
	local t = math.clamp(at, 0, 1)
	if t <= 0.0005 then
		return NumberSequence.new(after)
	elseif t >= 0.9995 then
		return NumberSequence.new(before)
	end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, before),
		NumberSequenceKeypoint.new(t - 0.0004, before),
		NumberSequenceKeypoint.new(t, after),
		NumberSequenceKeypoint.new(1, after),
	})
end

-- Darken (amount > 0) or lighten (amount < 0) a colour.
function Create.shade(color: Color3, amount: number): Color3
	if amount >= 0 then
		return color:Lerp(Color3.new(0, 0, 0), amount)
	end
	return color:Lerp(Color3.new(1, 1, 1), -amount)
end

return Create
