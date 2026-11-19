--!strict
--[[
	Layout — where the lobby screens' elements land on a screen of a given size, without the engine (Chat 38,
	user report 2026-10-04: "the left side buttons look cut off at the left edge"), pure:
	  * Layout.rect(object, parentPos, parentSize): an object's absolute rect as Roblox lays it out — Scale +
	    Offset, AnchorPoint, a UIAspectRatioConstraint (FitWithinMaxSize, or ScaleWithParentSize by its
	    DominantAxis) and a UISizeConstraint;
	  * Layout.walk(root, pos, size, visit): every visible GuiObject below `root` with its rect;
	  * Layout.safeFrame(viewport, insets): the frame of a ScreenGui with ScreenInsets = DeviceSafeInsets (the
	    designer's lobby screens): the viewport minus the device's notch / home-bar insets;
	  * Layout.topbarOffset(top, insetTop, margin?): how far a top-anchored element moves down so that nothing
	    of it is under Roblox's top bar (GuiService:GetGuiInset()) — those screens ignore the GUI inset.
	Common.clearTopbar applies the last one to the clones at runtime; specs check every lobby screen with it at
	several screen sizes.
]]

export type Rect = { Position: Vector2, Size: Vector2 }
export type Insets = { Left: number, Top: number, Right: number, Bottom: number }

local Layout = {}

Layout.TopbarMargin = 6 -- px between Roblox's top bar and a lobby element

local function axisSize(dim: UDim, parent: number): number
	return dim.Scale * parent + dim.Offset
end

function Layout.rect(object: GuiObject, parentPos: Vector2, parentSize: Vector2): (Vector2, Vector2)
	local size = Vector2.new(axisSize(object.Size.X, parentSize.X), axisSize(object.Size.Y, parentSize.Y))
	local limits = object:FindFirstChildOfClass("UISizeConstraint")
	if limits ~= nil then
		size = Vector2.new(
			math.clamp(size.X, limits.MinSize.X, math.max(limits.MinSize.X, limits.MaxSize.X)),
			math.clamp(size.Y, limits.MinSize.Y, math.max(limits.MinSize.Y, limits.MaxSize.Y))
		)
	end
	local aspect = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectRatio > 0 then
		local ratio = aspect.AspectRatio
		if aspect.AspectType == Enum.AspectType.ScaleWithParentSize then
			if aspect.DominantAxis == Enum.DominantAxis.Width then
				size = Vector2.new(size.X, size.X / ratio)
			else
				size = Vector2.new(size.Y * ratio, size.Y)
			end
		elseif size.Y > 0 then
			if size.X / size.Y > ratio then
				size = Vector2.new(size.Y * ratio, size.Y)
			else
				size = Vector2.new(size.X, size.X / ratio)
			end
		end
	end
	local origin = parentPos
		+ Vector2.new(axisSize(object.Position.X, parentSize.X), axisSize(object.Position.Y, parentSize.Y))
		- object.AnchorPoint * size
	return origin, size
end

-- Every visible GuiObject below `root` (not `root` itself) with its absolute rect; `visit` returning false
-- skips that object's children.
function Layout.walk(root: Instance, rootPos: Vector2, rootSize: Vector2, visit: (object: GuiObject, pos: Vector2, size: Vector2) -> boolean?)
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			local pos, size = Layout.rect(child, rootPos, rootSize)
			if visit(child, pos, size) ~= false then
				Layout.walk(child, pos, size, visit)
			end
		end
	end
end

function Layout.safeFrame(viewport: Vector2, insets: Insets?): (Vector2, Vector2)
	local i: Insets = insets or { Left = 0, Top = 0, Right = 0, Bottom = 0 }
	return Vector2.new(i.Left, i.Top), Vector2.new(viewport.X - i.Left - i.Right, viewport.Y - i.Top - i.Bottom)
end

-- Pixels to move an element down so its top (incl. its art) clears the top bar: 0 when it already does.
function Layout.topbarOffset(top: number, insetTop: number, margin: number?): number
	local clear = insetTop + (margin or Layout.TopbarMargin)
	if insetTop <= 0 or top >= clear then
		return 0
	end
	return math.ceil(clear - top)
end

-- The highest drawn point of an element (its own box and its visible art children), from its rect.
function Layout.topOf(object: GuiObject, pos: Vector2, size: Vector2): number
	local top = pos.Y
	for _, child in object:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			local childPos = Layout.rect(child, pos, size)
			top = math.min(top, childPos.Y)
		end
	end
	return top
end

-- Not screen content for these checks: the dimming backdrop is larger than the screen by design, drips
-- are hidden at rest (UiFx) and hang below their art.
function Layout.ignored(object: GuiObject): boolean
	return object.Name == "Backdrop" or string.match(object.Name, "^Drip%d*$") ~= nil
end

export type TopbarPlan = {
	Root: number, -- px the screen's content starts lower (0 = as authored)
	Offsets: { [GuiObject]: number }, -- px each top element moves down (when Root is 0)
}

--[[
	How a lobby screen clears Roblox's top bar (insetTop px, the GuiService:GetGuiInset() height) at a screen
	size, from its AUTHORED layout (root rect given): the small top-anchored elements (`tops`: close /
	settings buttons, tabs, headers) move down just enough; if anything else would still reach under the
	bar (a tall panel on a phone), the whole content starts below the bar instead (Root) and the top
	elements need no offsets of their own.
]]
function Layout.topbarPlan(root: GuiObject, rootPos: Vector2, rootSize: Vector2, tops: { GuiObject }, insetTop: number, margin: number?): TopbarPlan
	local plan: TopbarPlan = { Root = 0, Offsets = {} }
	if insetTop <= 0 then
		return plan
	end
	local clear = insetTop + (margin or Layout.TopbarMargin)
	local isTop: { [GuiObject]: boolean } = {}
	for _, element in tops do
		isTop[element] = true
	end
	local intrudes = false
	for _, child in root:GetChildren() do
		if not child:IsA("GuiObject") or not child.Visible or Layout.ignored(child) then
			continue
		end
		local pos, size = Layout.rect(child, rootPos, rootSize)
		if isTop[child] then
			local offset = Layout.topbarOffset(Layout.topOf(child, pos, size), insetTop, margin)
			if offset > 0 then
				plan.Offsets[child] = offset
			end
			continue
		end
		if pos.Y < clear - 0.5 then
			intrudes = true
		end
		Layout.walk(child, pos, size, function(object: GuiObject, objectPos: Vector2): boolean?
			if Layout.ignored(object) then
				return false
			end
			if objectPos.Y < clear - 0.5 then
				intrudes = true
			end
			return true
		end)
	end
	if intrudes then
		plan.Root = math.ceil(clear - rootPos.Y)
		table.clear(plan.Offsets)
	end
	return plan
end

return Layout
