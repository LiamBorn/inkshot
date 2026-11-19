-- Keeps the WeaponShopScreen's pixel-based values in proportion to the screen. The layout is
-- scale-based (each section keeps its shape with a UIAspectRatioConstraint and sits on its screen edge;
-- UICorner scale radii), so it already fits PC, mobile, tablet and console; outlines and shadows are
-- pixels, so they are scaled here from the values authored at 1920x1080: UIStroke "BaseThickness",
-- UIShadow "BaseBlur", "BaseOffset" and "BaseSpread".
-- Also: buttons with "Hover" / "Pressed" layers show them while hovered (or selected with a gamepad) /
-- pressed, and every text's "Shadow" copy keeps the same words as its "Text".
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

-- UIShadow sizes are whole pixels: round, and keep a non-zero value at least 1 px on small screens.
local function px(value)
	if value == 0 then
		return 0
	end
	return math.sign(value) * math.max(1, math.round(math.abs(value)))
end

local function apply(item, f)
	if item:IsA("UIStroke") then
		local base = item:GetAttribute("BaseThickness")
		if type(base) == "number" then
			item.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
		end
	elseif item:IsA("UIShadow") then
		local blur = item:GetAttribute("BaseBlur")
		if type(blur) == "number" then
			item.BlurRadius = UDim.new(0, px(blur * f))
		end
		local offset = item:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			item.Offset = UDim2.fromOffset(px(offset.X * f), px(offset.Y * f))
		end
		local spread = item:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			item.Spread = UDim2.fromOffset(px(spread * f), px(spread * f))
		end
	end
end

local function applyAll()
	local f = factor()
	for _, item in ipairs(gui:GetDescendants()) do
		apply(item, f)
	end
end

local wired = {}

local function wireStates(button)
	if wired[button] or not button:IsA("GuiButton") then
		return
	end
	local hover = button:FindFirstChild("Hover")
	local pressed = button:FindFirstChild("Pressed")
	if hover == nil and pressed == nil then
		return
	end
	wired[button] = true
	local over, down, selected = false, false, false
	local function refresh()
		if hover then
			hover.Visible = (over or selected) and not down
		end
		if pressed then
			pressed.Visible = down
		end
	end
	button.MouseEnter:Connect(function()
		over = true
		refresh()
	end)
	button.MouseLeave:Connect(function()
		over, down = false, false
		refresh()
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		refresh()
	end)
	button.MouseButton1Up:Connect(function()
		down = false
		refresh()
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			over, down = false, false -- a finger lifting leaves no pointer over the button
			refresh()
		end
	end)
	button.SelectionGained:Connect(function()
		selected = true
		refresh()
	end)
	button.SelectionLost:Connect(function()
		selected, down = false, false
		refresh()
	end)
end

local function linkShadow(block)
	local text = block:FindFirstChild("Text")
	local copy = block:FindFirstChild("Shadow")
	if not (text and copy and text:IsA("TextLabel") and copy:IsA("TextLabel")) then
		return
	end
	local function sync()
		copy.Text = text.Text
	end
	text:GetPropertyChangedSignal("Text"):Connect(sync)
	sync()
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(item)
	apply(item, factor())
	if item:IsA("GuiButton") then
		task.defer(wireStates, item)
	elseif item.Name == "Shadow" and item:IsA("TextLabel") then
		task.defer(linkShadow, item.Parent)
	end
end)
applyAll()
for _, item in ipairs(gui:GetDescendants()) do
	wireStates(item)
	if item.Name == "Shadow" and item:IsA("TextLabel") then
		linkShadow(item.Parent)
	end
end
