--!strict
--[[
	MenuIcons — the menu pictograms that the HUD's UI/Icons set does not have (play, gear, person,
	gamepad, camera, speaker, monitor, eye, lock, check, pause, home, party, bot, trophy, coin,
	flag, plus, question, info), built from frames like the HUD icons (no image assets; they
	scale and recolour cleanly). MenuIcons.create falls back to the HUD set for every name it
	knows (weapon archetypes, Bomb, Squid, Star, Crown, Rematch, Back, ...), so screens use one call.

	Primitive boxes are in a unit square (x / y = centre, w / h = size, r = rotation degrees, c =
	corner radius as a fraction of the shorter side). "bg" parts use the colour of whatever the
	icon sits on and are hidden when no bg colour is given. "Tri" draws a triangle pointing Right /
	Left / Up / Down by clipping a rotated square; "Text" draws a glyph in the display font.
]]

local Create = require(script.Parent.Parent.UI.Create)
local Icons = require(script.Parent.Parent.UI.Icons)
local Theme = require(script.Parent.Parent.Theme)

type Role = "fg" | "bg"

type Prim = {
	s: "Rect" | "Circle" | "Tri" | "Text",
	x: number,
	y: number,
	w: number,
	h: number,
	r: number?,
	c: number?,
	role: Role?,
	dir: ("Right" | "Left" | "Up" | "Down")?,
	text: string?,
}

local function rect(x: number, y: number, w: number, h: number, r: number?, c: number?, role: Role?): Prim
	return { s = "Rect", x = x, y = y, w = w, h = h, r = r, c = c, role = role }
end

local function circle(x: number, y: number, d: number, role: Role?): Prim
	return { s = "Circle", x = x, y = y, w = d, h = d, role = role }
end

-- Triangle whose base is `size` long, pointing `dir` (a 90 degree tip, half as deep as its base).
local function tri(x: number, y: number, size: number, dir: "Right" | "Left" | "Up" | "Down", role: Role?): Prim
	local horizontal = dir == "Right" or dir == "Left"
	return {
		s = "Tri",
		x = x,
		y = y,
		w = if horizontal then size / 2 else size,
		h = if horizontal then size else size / 2,
		dir = dir,
		role = role,
	}
end

local function text(x: number, y: number, size: number, glyph: string, role: Role?): Prim
	return { s = "Text", x = x, y = y, w = size, h = size, text = glyph, role = role }
end

local ICONS: { [string]: { Prim } } = {
	Play = {
		tri(0.6, 0.5, 0.8, "Right"),
	},
	Gear = (function(): { Prim }
		local parts: { Prim } = { circle(0.5, 0.5, 0.66) }
		for index = 0, 7 do
			local angle = math.rad(index * 45)
			table.insert(parts, rect(0.5 + math.sin(angle) * 0.36, 0.5 - math.cos(angle) * 0.36, 0.18, 0.2, index * 45, 0.2))
		end
		table.insert(parts, circle(0.5, 0.5, 0.26, "bg"))
		return parts
	end)(),
	Person = {
		circle(0.5, 0.3, 0.38),
		rect(0.5, 0.82, 0.76, 0.44, 0, 0.5),
	},
	Party = {
		circle(0.34, 0.36, 0.3),
		rect(0.34, 0.8, 0.52, 0.36, 0, 0.5),
		circle(0.68, 0.3, 0.3),
		rect(0.68, 0.74, 0.52, 0.36, 0, 0.5),
	},
	Question = {
		circle(0.5, 0.5, 0.92),
		text(0.5, 0.52, 0.8, "?", "bg"),
	},
	Info = {
		circle(0.5, 0.5, 0.92),
		text(0.5, 0.53, 0.72, "i", "bg"),
	},
	Gamepad = {
		rect(0.5, 0.52, 0.92, 0.5, 0, 0.45),
		rect(0.28, 0.52, 0.2, 0.07, 0, 0.3, "bg"),
		rect(0.28, 0.52, 0.07, 0.2, 0, 0.3, "bg"),
		circle(0.69, 0.45, 0.1, "bg"),
		circle(0.79, 0.57, 0.1, "bg"),
	},
	Camera = {
		rect(0.36, 0.3, 0.26, 0.14, 0, 0.3),
		rect(0.5, 0.58, 0.9, 0.56, 0, 0.2),
		circle(0.5, 0.58, 0.36, "bg"),
		circle(0.5, 0.58, 0.18),
	},
	Speaker = {
		rect(0.24, 0.5, 0.22, 0.34, 0, 0.15),
		tri(0.44, 0.5, 0.78, "Left"),
		rect(0.74, 0.5, 0.08, 0.34, 0, 0.5),
		rect(0.88, 0.5, 0.08, 0.6, 0, 0.5),
	},
	Monitor = {
		rect(0.5, 0.4, 0.94, 0.62, 0, 0.12),
		rect(0.5, 0.4, 0.78, 0.46, 0, 0.08, "bg"),
		rect(0.5, 0.8, 0.12, 0.2, 0, 0),
		rect(0.5, 0.9, 0.46, 0.08, 0, 0.5),
	},
	Eye = {
		rect(0.5, 0.5, 0.94, 0.56, 0, 0.5),
		circle(0.5, 0.5, 0.42, "bg"),
		circle(0.5, 0.5, 0.2),
	},
	Lock = {
		circle(0.5, 0.36, 0.52),
		circle(0.5, 0.36, 0.3, "bg"),
		rect(0.5, 0.68, 0.7, 0.46, 0, 0.18),
		circle(0.5, 0.64, 0.14, "bg"),
	},
	Check = {
		rect(0.34, 0.6, 0.34, 0.15, 45, 0.5),
		rect(0.6, 0.47, 0.62, 0.15, -50, 0.5),
	},
	Pause = {
		rect(0.35, 0.5, 0.2, 0.64, 0, 0.3),
		rect(0.65, 0.5, 0.2, 0.64, 0, 0.3),
	},
	Home = {
		tri(0.5, 0.32, 0.9, "Up"),
		rect(0.5, 0.68, 0.64, 0.44, 0, 0.08),
		rect(0.5, 0.78, 0.18, 0.24, 0, 0.2, "bg"),
	},
	Bot = {
		rect(0.5, 0.18, 0.06, 0.2, 0, 0),
		circle(0.5, 0.1, 0.14),
		rect(0.5, 0.58, 0.8, 0.6, 0, 0.3),
		circle(0.36, 0.56, 0.16, "bg"),
		circle(0.64, 0.56, 0.16, "bg"),
	},
	Trophy = {
		rect(0.5, 0.34, 0.58, 0.46, 0, 0.4),
		rect(0.5, 0.66, 0.12, 0.2, 0, 0),
		rect(0.5, 0.82, 0.46, 0.1, 0, 0.4),
		rect(0.2, 0.3, 0.12, 0.26, 0, 0.5),
		rect(0.8, 0.3, 0.12, 0.26, 0, 0.5),
	},
	Coin = {
		circle(0.5, 0.5, 0.9),
		circle(0.5, 0.5, 0.64, "bg"),
		rect(0.5, 0.5, 0.18, 0.4, 0, 0.4),
	},
	Flag = {
		rect(0.24, 0.52, 0.08, 0.86, 0, 0.4),
		rect(0.56, 0.32, 0.6, 0.38, 0, 0.1),
	},
	Plus = {
		rect(0.5, 0.5, 0.72, 0.18, 0, 0.4),
		rect(0.5, 0.5, 0.18, 0.72, 0, 0.4),
	},
	Door = {
		rect(0.4, 0.5, 0.52, 0.86, 0, 0.1),
		rect(0.4, 0.5, 0.36, 0.7, 0, 0.05, "bg"),
		tri(0.86, 0.5, 0.4, "Right"),
		rect(0.62, 0.5, 0.3, 0.14, 0, 0.2),
	},
	Chevron = {
		rect(0.46, 0.36, 0.44, 0.14, 45, 0.5),
		rect(0.46, 0.64, 0.44, 0.14, -45, 0.5),
	},
	Jump = {
		tri(0.5, 0.3, 0.84, "Up"),
		rect(0.5, 0.64, 0.3, 0.42, 0, 0.15),
		rect(0.5, 0.92, 0.7, 0.1, 0, 0.5),
	},
	Pin = {
		circle(0.5, 0.38, 0.66),
		tri(0.5, 0.76, 0.46, "Down"),
		circle(0.5, 0.38, 0.28, "bg"),
	},
}

local ROLE_ATTRIBUTE = "IconRole"

local MenuIcons = {}

local function paint(part: GuiObject, role: Role, fg: Color3, bg: Color3?)
	part:SetAttribute(ROLE_ATTRIBUTE, role)
	local color = if role == "bg" then bg else fg
	if part:IsA("TextLabel") then
		part.TextColor3 = color or fg
		part.TextTransparency = if role == "bg" and bg == nil then 1 else 0
	else
		part.BackgroundColor3 = color or fg
		part.BackgroundTransparency = if role == "bg" and bg == nil then 1 else 0
	end
end

local function build(container: Frame, prims: { Prim }, fg: Color3, bg: Color3?)
	for index, prim in prims do
		local role: Role = prim.role or "fg"
		if prim.s == "Tri" then
			local dir = prim.dir or "Right"
			local clip = Create.frame({
				Name = "Tri" .. index,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(prim.x, prim.y),
				Size = UDim2.fromScale(prim.w, prim.h),
				ClipsDescendants = true,
				ZIndex = container.ZIndex,
				Parent = container,
			})
			-- A square rotated 45 degrees whose centre sits on the clip box's base edge: only the
			-- half pointing `dir` is inside the box.
			local horizontal = dir == "Right" or dir == "Left"
			local anchor = if dir == "Right"
				then UDim2.fromScale(0, 0.5)
				elseif dir == "Left" then UDim2.fromScale(1, 0.5)
				elseif dir == "Up" then UDim2.fromScale(0.5, 1)
				else UDim2.fromScale(0.5, 0)
			local side = 1 / math.sqrt(2) -- of the clip box's long side
			local square = Create.box(fg, {
				Name = "P",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = anchor,
				Size = if horizontal then UDim2.fromScale(2 * side, side) else UDim2.fromScale(side, 2 * side),
				Rotation = 45,
				ZIndex = container.ZIndex,
				Parent = clip,
			})
			-- Keep it square in pixels whatever the clip box's aspect.
			Create.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = if horizontal then Enum.DominantAxis.Height else Enum.DominantAxis.Width, Parent = square })
			paint(square, role, fg, bg)
			continue
		end
		if prim.s == "Text" then
			local label = Create.label({
				Name = "T" .. index,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(prim.x, prim.y),
				Size = UDim2.fromScale(prim.w, prim.h),
				FontFace = Theme.Font.Display,
				TextScaled = true,
				Text = prim.text or "",
				ZIndex = container.ZIndex,
				Parent = container,
			})
			paint(label, role, fg, bg)
			continue
		end
		local part = Create.box(fg, {
			Name = "P" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(prim.x, prim.y),
			Size = UDim2.fromScale(prim.w, prim.h),
			Rotation = prim.r or 0,
			ZIndex = container.ZIndex,
			Parent = container,
		})
		paint(part, role, fg, bg)
		if prim.s == "Circle" then
			Create.corner().Parent = part
		elseif prim.c ~= nil and prim.c > 0 then
			Create.new("UICorner", { CornerRadius = UDim.new(prim.c, 0), Parent = part })
		end
	end
end

function MenuIcons.exists(name: string): boolean
	return ICONS[name] ~= nil or Icons.exists(name)
end

--[[
	Builds icon `name` in a transparent frame filling `parent` (or the given props). Names the menu
	set does not have come from the HUD's UI/Icons (weapon archetypes, Bomb, Squid, ...).
]]
function MenuIcons.create(parent: Instance?, name: string, fg: Color3, bg: Color3?, props: Create.Props?): Frame
	local prims = ICONS[name]
	if prims == nil then
		return Icons.create(parent, name, fg, bg, props)
	end
	local frame = Create.frame({
		Name = "Icon",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
	})
	if props ~= nil then
		for key, value in props do
			(frame :: any)[key] = value
		end
	end
	frame:SetAttribute("IconName", name)
	frame:SetAttribute("MenuIcon", true)
	build(frame, prims, fg, bg)
	frame.Parent = parent
	return frame
end

function MenuIcons.recolor(icon: Instance, fg: Color3, bg: Color3?)
	if icon:GetAttribute("MenuIcon") ~= true then
		Icons.recolor(icon, fg, bg)
		return
	end
	for _, descendant in icon:GetDescendants() do
		if descendant:IsA("GuiObject") then
			local role = descendant:GetAttribute(ROLE_ATTRIBUTE)
			if role == "fg" or role == "bg" then
				paint(descendant, role, fg, bg)
			end
		end
	end
end

-- Replaces the drawing of an existing icon frame (keeps the frame and its layout).
function MenuIcons.set(icon: Frame, name: string, fg: Color3, bg: Color3?)
	if icon:GetAttribute("IconName") == name then
		MenuIcons.recolor(icon, fg, bg)
		return
	end
	for _, child in icon:GetChildren() do
		child:Destroy()
	end
	icon:SetAttribute("IconName", name)
	local prims = ICONS[name]
	if prims == nil then
		icon:SetAttribute("MenuIcon", false)
		local inner = Icons.create(icon, name, fg, bg)
		inner.Size = UDim2.fromScale(1, 1)
		return
	end
	icon:SetAttribute("MenuIcon", true)
	build(icon, prims, fg, bg)
end

return table.freeze(MenuIcons)
