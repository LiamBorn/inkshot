-- Keeps pixel-based values (UIStroke thickness) proportional to screen size.
-- Layout is scale-based (UIAspectRatioConstraint per section), so it already fits
-- PC, mobile, tablet and console. Base thickness lives in each UIStroke's
-- "BaseThickness" attribute (authored at 1920x1080).
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080

local function factor()
	local s = gui.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then return 1 end
	return math.min(s.X / DW, s.Y / DH)
end

local function apply(stroke, f)
	local base = stroke:GetAttribute("BaseThickness")
	if base then
		stroke.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
	end
end

local function applyAll()
	local f = factor()
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("UIStroke") then apply(d, f) end
	end
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(d)
	if d:IsA("UIStroke") then apply(d, factor()) end
end)
applyAll()
