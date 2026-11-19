--!strict
--[[
	HudGeometry (Chat 41) — where a designer HUD element lands on a screen of a given size, without the
	engine (pure):
	  * HudGeometry.rect(object, parentPos, parentSize): the object's rect as Roblox lays it out — Scale +
	    Offset, AnchorPoint, a UIAspectRatioConstraint (FitWithinMaxSize, or ScaleWithParentSize by its
	    DominantAxis) and a UISizeConstraint;
	  * HudGeometry.solve(object, screenSize): the same, solved down from the object's ScreenGui (whose frame
	    is the screen / safe area of `screenSize`);
	  * HudGeometry.bounds(object, screenSize): the rect around the object and every GuiObject below it
	    (visible or not: geometry only, so a hidden part never makes the result jump).
	Layout objects (UIListLayout, UIPadding...) are not modelled: the HUD elements it is used for have none.
	MobileController uses it for the designer HUD's mode label while a Studio SetViewport override lays the
	touch layer out for a fake screen (the live HUD keeps the window's size); Tests/CrossPlatform/TouchLayout
	uses it on detached copies of the designer GameplayHUDScreen. Same rules as LobbyController/Layout.rect
	(Chat 38), kept private to MobileController.
	Owner: Chat 41 (private helper of MobileController).
]]

local HudGeometry = {}

local function axis(dim: UDim, parent: number): number
	return dim.Scale * parent + dim.Offset
end

function HudGeometry.rect(object: GuiObject, parentPos: Vector2, parentSize: Vector2): (Vector2, Vector2)
	local size = Vector2.new(axis(object.Size.X, parentSize.X), axis(object.Size.Y, parentSize.Y))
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
		+ Vector2.new(axis(object.Position.X, parentSize.X), axis(object.Position.Y, parentSize.Y))
		- object.AnchorPoint * size
	return origin, size
end

-- The object's rect on a screen of `screenSize`, solved from its ScreenGui (or its top GuiObject) down.
function HudGeometry.solve(object: GuiObject, screenSize: Vector2): (Vector2, Vector2)
	local chain: { GuiObject } = {}
	local node: Instance? = object
	while node ~= nil and node:IsA("GuiObject") do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local pos, size = Vector2.zero, screenSize
	for _, link in chain do
		pos, size = HudGeometry.rect(link, pos, size)
	end
	return pos, size
end

local function grow(bounds: { Min: Vector2, Max: Vector2 }, pos: Vector2, size: Vector2)
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	bounds.Min = Vector2.new(math.min(bounds.Min.X, pos.X), math.min(bounds.Min.Y, pos.Y))
	bounds.Max = Vector2.new(math.max(bounds.Max.X, pos.X + size.X), math.max(bounds.Max.Y, pos.Y + size.Y))
end

local function walk(parent: Instance, pos: Vector2, size: Vector2, bounds: { Min: Vector2, Max: Vector2 })
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			local childPos, childSize = HudGeometry.rect(child, pos, size)
			grow(bounds, childPos, childSize)
			walk(child, childPos, childSize, bounds)
		end
	end
end

-- The rect around `object` and every GuiObject below it on a screen of `screenSize` (nil: nothing drawn).
function HudGeometry.bounds(object: GuiObject, screenSize: Vector2): Rect?
	local pos, size = HudGeometry.solve(object, screenSize)
	local bounds = { Min = Vector2.new(math.huge, math.huge), Max = Vector2.new(-math.huge, -math.huge) }
	grow(bounds, pos, size)
	walk(object, pos, size, bounds)
	if bounds.Min.X > bounds.Max.X then
		return nil
	end
	return Rect.new(bounds.Min, bounds.Max)
end

return HudGeometry
