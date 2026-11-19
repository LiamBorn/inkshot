--!strict
--[[
	FeedLook — (2026-10-16, user request; GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7 "Kill feed", D25) the kill
	feed pills' colours. A child of Screens/GameplayScreen (drawRow and _stepFeedLooks call it):
	  Normal   every row that isn't about the viewer, teammates' splats included: the template's dark pill, names in
	           their team inks (drawRow), a white edge at 50 %
	  Mine     the viewer's splat: a gold pill (#ffe36b -> #ffb31a), dark names without outline, the gun's sketch dark, a
	           #fff6c4 edge and a soft gold glow
	  Died     the viewer splatted (by anyone, or by themself): a red pill (#ff5d67 -> #d41f35), white names, a #ffd2d6
	           edge and a soft red glow
	Mine and Died pop x1.08 as they arrive (PopDelay s in, as the slide settles; real time, a UIScale "FeedPop").
	Everything is built at runtime on the row's own parts (its UIGradient, Outline's UIStroke, its UIShadow, the names'
	Text / Shadow labels), so there is no new art; the template's look is captured per row and given back to Normal rows.
	It replaces the yellow outline on the viewer's rows (FeedModel's Mine: splat, splatted or assisted): Screen.KillFeed's
	attribute FeedColors = false brings that back (kind "Off").
	UiScreens fades record and give back UIStroke / UIShadow transparencies, so :hold re-writes the edge and the glow
	when no fade runs (GameplayScreen._stepFeedLooks). The glow's pixel sizes go through UiScale ("Base*" attributes).

	FeedLook.enabled(feedFrame?) -> boolean                    the FeedColors switch (read at each draw)
	FeedLook.kindOf(item, localId?, enabled?) -> Kind          pure
	FeedLook.pop(age, kind, reduced?) -> number                pure: the arrival pop's scale
	FeedLook.nameColor(kind) -> Color3?                        nil = the team inks
	FeedLook.iconColor(kind) -> (Color3, number)               the gun sketch / pictogram colour and transparency
	FeedLook.capture(row, polished) -> Base                    the template look of a row clone (+ its "FeedPop" UIScale)
	FeedLook.apply(row, base, kind, mine)                      the pill, the edge, the glow, the names' outlines
	FeedLook.hold(base, kind, mine)                            re-writes the edge's and the glow's transparencies
	FeedLook.edgeOf(base, kind, mine) -> (Color3, number)      pure: the edge a row wears
	FeedLook.Looks                                             the gold and red looks
]]

local UiScale = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.UiScale)

export type Kind = "Normal" | "Mine" | "Died" | "Off"

export type Look = {
	Top: Color3,
	Bottom: Color3,
	Edge: Color3,
	Glow: Color3,
	GlowTransparency: number,
	Names: Color3,
	NameOutline: boolean,
	Icon: Color3,
	IconTransparency: number,
}

type StrokeHome = { Stroke: UIStroke, Enabled: boolean }
type LabelHome = { Label: GuiObject, Visible: boolean }

export type Base = {
	Gradient: UIGradient?,
	Color: ColorSequence?,
	Transparency: NumberSequence?,
	Edge: UIStroke?,
	EdgeTransparency: number, -- a Normal row's edge (the 2026-10-08 rule: 0.5 on a pill, else 0.6)
	Glow: Instance?, -- the row's UIShadow
	GlowColor: Color3,
	GlowTransparency: number,
	GlowBlur: any, -- its UiScale attributes as authored
	GlowOffset: any,
	GlowSpread: any,
	GlowRaw: { [string]: any }, -- its BlurRadius / Offset / Spread as authored (written back when it has no attributes)
	Strokes: { StrokeHome }, -- the names' outlines
	Shadows: { LabelHome }, -- the names' dark Shadow copies
	Pop: UIScale,
}

local FeedLook = {}

local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64) -- the 2026-10-08 outline on the viewer's rows (FeedColors = false)
local INK = Color3.fromRGB(29, 18, 48) -- #1d1230: the gold pill's names and gun

FeedLook.Looks = table.freeze({
	Mine = table.freeze({
		Top = Color3.fromRGB(255, 227, 107), -- #ffe36b
		Bottom = Color3.fromRGB(255, 179, 26), -- #ffb31a
		Edge = Color3.fromRGB(255, 246, 196), -- #fff6c4
		Glow = Color3.fromRGB(255, 196, 40),
		GlowTransparency = 0.35,
		Names = INK,
		NameOutline = false,
		Icon = INK,
		IconTransparency = 0.15,
	} :: Look),
	Died = table.freeze({
		Top = Color3.fromRGB(255, 93, 103), -- #ff5d67
		Bottom = Color3.fromRGB(212, 31, 53), -- #d41f35
		Edge = Color3.fromRGB(255, 210, 214), -- #ffd2d6
		Glow = Color3.fromRGB(255, 50, 70),
		GlowTransparency = 0.4,
		Names = WHITE,
		NameOutline = true,
		Icon = WHITE,
		IconTransparency = 0,
	} :: Look),
})
FeedLook.GlowBlur = 16 -- 1080 p px: the soft glow around a gold / red pill (UiScale "BaseBlur")
FeedLook.GlowSpread = 2
FeedLook.Pop = 1.08
FeedLook.PopDelay = 0.2 -- s after the row arrived
FeedLook.PopUp, FeedLook.PopDown = 0.06, 0.16 -- s (full speed: feedback, not decoration)

local function lookOf(kind: Kind): Look?
	return if kind == "Mine" or kind == "Died" then (FeedLook.Looks :: any)[kind] else nil
end

-- The FeedColors switch on Screen.KillFeed (absent = on).
function FeedLook.enabled(feedFrame: Instance?): boolean
	return feedFrame == nil or feedFrame:GetAttribute("FeedColors") ~= false
end

-- A feed item's look: the viewer splatted (or splatted themself) = Died, the viewer's splat = Mine, else Normal; Off when
-- the switch is off. `item` is a FeedModel line (VictimId, KillerId, HasKiller).
function FeedLook.kindOf(item: { [string]: any }, localId: number?, enabled: boolean?): Kind
	if enabled == false then
		return "Off"
	end
	if localId == nil then
		return "Normal"
	end
	if item.VictimId == localId then
		return "Died"
	end
	if item.HasKiller == true and item.KillerId == localId then
		return "Mine"
	end
	return "Normal"
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

-- The arrival pop `age` s after the row arrived: 1 -> Pop -> 1 (Mine / Died only; none with reduced motion).
function FeedLook.pop(age: number, kind: Kind, reduced: boolean?): number
	if reduced or (kind ~= "Mine" and kind ~= "Died") then
		return 1
	end
	local t = age - FeedLook.PopDelay
	if t ~= t or t <= 0 or t >= FeedLook.PopUp + FeedLook.PopDown then
		return 1
	end
	if t < FeedLook.PopUp then
		return 1 + (FeedLook.Pop - 1) * outQuart(t / FeedLook.PopUp)
	end
	return FeedLook.Pop + (1 - FeedLook.Pop) * outCubic((t - FeedLook.PopUp) / FeedLook.PopDown)
end

-- The names' colour (nil: the team inks drawRow writes).
function FeedLook.nameColor(kind: Kind): Color3?
	local look = lookOf(kind)
	return if look ~= nil then look.Names else nil
end

-- The gun sketch's / pictogram's colour and transparency.
function FeedLook.iconColor(kind: Kind): (Color3, number)
	local look = lookOf(kind)
	if look ~= nil then
		return look.Icon, look.IconTransparency
	end
	return WHITE, 0
end

-- The edge (Outline's stroke) a row wears: the look's, opaque; Off: the old yellow on the viewer's rows; else white.
function FeedLook.edgeOf(base: Base, kind: Kind, mine: boolean): (Color3, number)
	local look = lookOf(kind)
	if look ~= nil then
		return look.Edge, 0
	end
	if kind == "Off" and mine then
		return YELLOW, 0
	end
	return WHITE, base.EdgeTransparency
end

-- The template look of a row clone, and its "FeedPop" UIScale (made here, scale 1).
function FeedLook.capture(row: GuiObject, polished: boolean): Base
	local band = row:FindFirstChild("Band")
	local pill: Instance = if band ~= nil and band:IsA("GuiObject") then band else row
	local gradient = pill:FindFirstChildOfClass("UIGradient")
	local outline = row:FindFirstChild("Outline")
	local edge = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	local glow: Instance? = nil
	for _, child in pill:GetChildren() do
		if child.ClassName == "UIShadow" then
			glow = child
			break
		end
	end
	local strokes: { StrokeHome } = {}
	local shadows: { LabelHome } = {}
	for _, side in { "Killer", "Victim" } do
		local holder = row:FindFirstChild(side)
		if holder == nil then
			continue
		end
		local text = holder:FindFirstChild("Text")
		if text ~= nil then
			for _, stroke in text:GetChildren() do
				if stroke:IsA("UIStroke") then
					table.insert(strokes, { Stroke = stroke, Enabled = stroke.Enabled })
				end
			end
		end
		local shadow = holder:FindFirstChild("Shadow")
		if shadow ~= nil and shadow:IsA("GuiObject") then
			table.insert(shadows, { Label = shadow, Visible = shadow.Visible })
		end
	end
	local pop = row:FindFirstChild("FeedPop")
	if pop == nil or not pop:IsA("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "FeedPop"
		made.Parent = row
		pop = made
	end
	local shadowAny = glow :: any
	return {
		Gradient = gradient,
		Color = if gradient ~= nil then gradient.Color else nil,
		Transparency = if gradient ~= nil then gradient.Transparency else nil,
		Edge = edge,
		EdgeTransparency = if polished then 0.5 else 0.6,
		Glow = glow,
		GlowColor = if glow ~= nil then shadowAny.Color else Color3.new(),
		GlowTransparency = if glow ~= nil then shadowAny.Transparency else 1,
		GlowBlur = if glow ~= nil then glow:GetAttribute("BaseBlur") else nil,
		GlowOffset = if glow ~= nil then glow:GetAttribute("BaseOffset") else nil,
		GlowSpread = if glow ~= nil then glow:GetAttribute("BaseSpread") else nil,
		GlowRaw = if glow ~= nil
			then { BlurRadius = shadowAny.BlurRadius, Offset = shadowAny.Offset, Spread = shadowAny.Spread }
			else {},
		Strokes = strokes,
		Shadows = shadows,
		Pop = pop :: UIScale,
	}
end

-- A row's look: the pill's gradient, its edge, its glow and the names' outlines (the names' and the gun's colours are
-- drawRow's: nameColor / iconColor).
function FeedLook.apply(row: GuiObject, base: Base, kind: Kind, mine: boolean)
	local look = lookOf(kind)
	local gradient = base.Gradient
	if gradient ~= nil then
		if look ~= nil then
			gradient.Color = ColorSequence.new(look.Top, look.Bottom)
			gradient.Transparency = NumberSequence.new(0)
		else
			if base.Color ~= nil then
				gradient.Color = base.Color :: ColorSequence
			end
			if base.Transparency ~= nil then
				gradient.Transparency = base.Transparency :: NumberSequence
			end
		end
	end
	local edge = base.Edge
	if edge ~= nil then
		local color, transparency = FeedLook.edgeOf(base, kind, mine)
		edge.Color = color
		edge.Transparency = transparency
	end
	local glow = base.Glow
	if glow ~= nil then
		local shadow = glow :: any
		if look ~= nil then
			shadow.Color = look.Glow
			shadow.Transparency = look.GlowTransparency
			glow:SetAttribute("BaseBlur", FeedLook.GlowBlur)
			glow:SetAttribute("BaseOffset", Vector2.zero)
			glow:SetAttribute("BaseSpread", FeedLook.GlowSpread)
		else
			shadow.Color = base.GlowColor
			shadow.Transparency = base.GlowTransparency
			for property, value in base.GlowRaw do
				shadow[property] = value -- (UiScale then rescales whatever has an attribute)
			end
			glow:SetAttribute("BaseBlur", base.GlowBlur)
			glow:SetAttribute("BaseOffset", base.GlowOffset)
			glow:SetAttribute("BaseSpread", base.GlowSpread)
		end
		local gui = row:FindFirstAncestorOfClass("ScreenGui")
		UiScale.Apply(glow, UiScale.FactorOf(gui or row))
	end
	-- the gold pill's dark names have no outline and no dark shadow copy
	local outlined = look == nil or look.NameOutline
	for _, home in base.Strokes do
		local enabled = if outlined then home.Enabled else false
		if home.Stroke.Enabled ~= enabled then
			home.Stroke.Enabled = enabled
		end
	end
	for _, home in base.Shadows do
		local visible = if outlined then home.Visible else false
		if home.Label.Visible ~= visible then
			home.Label.Visible = visible
		end
	end
end

-- The edge's and the glow's transparencies again (a UiScreens fade gives back the ones it recorded when it ends).
function FeedLook.hold(base: Base, kind: Kind, mine: boolean)
	local edge = base.Edge
	if edge ~= nil then
		local _, transparency = FeedLook.edgeOf(base, kind, mine)
		if math.abs(edge.Transparency - transparency) > 1e-3 then
			edge.Transparency = transparency
		end
	end
	local glow = base.Glow
	if glow ~= nil then
		local look = lookOf(kind)
		local transparency = if look ~= nil then look.GlowTransparency else base.GlowTransparency
		local shadow = glow :: any
		if math.abs(shadow.Transparency - transparency) > 1e-3 then
			shadow.Transparency = transparency
		end
	end
end

return FeedLook
