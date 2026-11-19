-- Keeps the LoadoutEditScreen's pixel-based values in proportion to the screen. The layout is scale-based
-- (a UIAspectRatioConstraint per section, UICorner scale radii), so it already fits PC, mobile, tablet
-- and console; outlines and shadows are pixels, so they are scaled here from the values authored at
-- 1920x1080: UIStroke "BaseThickness", UIShadow "BaseBlur", "BaseOffset" and "BaseSpread".
-- Buttons with Hover / Pressed layers (CloseBtn and the five bottom buttons) show them while hovered / pressed.
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080

local function factor()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / DW, size.Y / DH)
end

local function apply(item, f)
	if item:IsA("UIStroke") then
		local base = item:GetAttribute("BaseThickness")
		if type(base) == "number" then
			item.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
		end
	elseif item:IsA("UIShadow") then
		-- UDim offsets are whole pixels (Roblox truncates), so round them
		local blur = item:GetAttribute("BaseBlur")
		if type(blur) == "number" then
			item.BlurRadius = UDim.new(0, math.round(blur * f))
		end
		local offset = item:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			item.Offset = UDim2.fromOffset(math.round(offset.X * f), math.round(offset.Y * f))
		end
		local spread = item:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			item.Spread = UDim2.fromOffset(math.round(spread * f), math.round(spread * f))
		end
	end
end

local function applyAll()
	local f = factor()
	for _, item in ipairs(gui:GetDescendants()) do
		apply(item, f)
	end
end

local function wireStates(button)
	if not button:IsA("GuiButton") then
		return
	end
	local hover = button:FindFirstChild("Hover")
	local pressed = button:FindFirstChild("Pressed")
	if hover == nil and pressed == nil then
		return
	end
	local function show(isHover, isPressed)
		if hover then
			hover.Visible = isHover and not isPressed
		end
		if pressed then
			pressed.Visible = isPressed
		end
	end
	button.MouseEnter:Connect(function()
		show(true, false)
	end)
	button.MouseLeave:Connect(function()
		show(false, false)
	end)
	button.MouseButton1Down:Connect(function()
		show(true, true)
	end)
	button.MouseButton1Up:Connect(function()
		show(true, false)
	end)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(item)
	apply(item, factor())
end)
applyAll()
for _, item in ipairs(gui:GetDescendants()) do
	wireStates(item)
end
