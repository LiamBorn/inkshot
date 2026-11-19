--!strict
--[[
	Icons — chunky pictograms built from frames (no image assets), so they scale cleanly from phone to
	4K and recolour instantly (team colours, splatted grey).

	Each icon is a list of primitives in a unit box (x/y = centre, w/h = size, r = rotation degrees,
	c = corner radius as a fraction of the shorter side, role "fg" or "bg"). "bg" details (eyes, holes)
	use the colour of whatever the icon sits on; they are skipped when no bg colour is given.
]]

local Catalog = require(script.Parent.Parent.Catalog)
local Create = require(script.Parent.Create)

type Prim = {
	s: "Rect" | "Circle" | "Sub",
	x: number,
	y: number,
	w: number,
	h: number,
	r: number?,
	c: number?,
	role: ("fg" | "bg")?,
	icon: string?, -- for "Sub": nested icon drawn in this box
	t: number?, -- transparency
}

local function rect(x: number, y: number, w: number, h: number, r: number?, c: number?, role: ("fg" | "bg")?): Prim
	return { s = "Rect", x = x, y = y, w = w, h = h, r = r, c = c, role = role }
end

local function circle(x: number, y: number, d: number, role: ("fg" | "bg")?, t: number?): Prim
	return { s = "Circle", x = x, y = y, w = d, h = d, role = role, t = t }
end

local function sub(icon: string, x: number, y: number, size: number): Prim
	return { s = "Sub", x = x, y = y, w = size, h = size, icon = icon }
end

local ICONS: { [string]: { Prim } } = {
	Shooter = {
		rect(0.46, 0.3, 0.34, 0.15, 0, 0.5),
		rect(0.47, 0.47, 0.66, 0.24, 0, 0.35),
		rect(0.87, 0.44, 0.16, 0.12, 0, 0.3),
		rect(0.3, 0.67, 0.15, 0.3, -14, 0.3),
	},
	Roller = {
		rect(0.6, 0.73, 0.62, 0.26, 0, 0.45),
		rect(0.6, 0.57, 0.08, 0.16, 0, 0.4),
		rect(0.37, 0.35, 0.09, 0.56, -38, 0.45),
	},
	Charger = {
		rect(0.56, 0.5, 0.86, 0.11, 0, 0.45),
		rect(0.19, 0.58, 0.26, 0.22, 0, 0.3),
		rect(0.52, 0.35, 0.3, 0.12, 0, 0.5),
		rect(0.52, 0.42, 0.06, 0.08, 0, 0),
		rect(0.36, 0.68, 0.1, 0.2, -12, 0.3),
	},
	Blaster = {
		circle(0.38, 0.26, 0.18),
		rect(0.43, 0.46, 0.48, 0.32, 0, 0.3),
		rect(0.77, 0.46, 0.2, 0.46, 0, 0.25),
		rect(0.34, 0.72, 0.16, 0.28, -12, 0.3),
	},
	Dualies = {
		sub("Shooter", 0.36, 0.36, 0.64),
		sub("Shooter", 0.64, 0.66, 0.64),
	},
	-- Ivory arsenal weapons that share an archetype's pictogram otherwise (Catalog WEAPONS Icon).
	Shotgun = {
		rect(0.15, 0.46, 0.22, 0.2, -6, 0.3), -- stock
		rect(0.42, 0.44, 0.36, 0.24, 0, 0.3), -- receiver
		rect(0.74, 0.355, 0.46, 0.1, 0, 0.5), -- twin barrels
		rect(0.74, 0.505, 0.46, 0.1, 0, 0.5),
		rect(0.69, 0.64, 0.26, 0.13, 0, 0.5), -- pump
		rect(0.33, 0.67, 0.13, 0.27, -14, 0.3), -- grip
	},
	BurstRifle = {
		rect(0.11, 0.48, 0.15, 0.22, 0, 0.3), -- stock
		rect(0.38, 0.46, 0.46, 0.2, 0, 0.35), -- body
		rect(0.65, 0.44, 0.16, 0.09, 0, 0.5), -- barrel
		rect(0.38, 0.31, 0.24, 0.09, 0, 0.5), -- scope
		circle(0.42, 0.66, 0.24), -- drum magazine
		rect(0.22, 0.67, 0.11, 0.24, -14, 0.3), -- grip
		circle(0.78, 0.44, 0.085, nil, 0.5), -- the three-round burst, leaving the muzzle
		circle(0.86, 0.44, 0.085, nil, 0.25),
		circle(0.94, 0.44, 0.085),
	},
	Pistol = {
		rect(0.5, 0.42, 0.6, 0.2, 0, 0.3), -- slide
		rect(0.84, 0.42, 0.1, 0.12, 0, 0.3), -- muzzle
		rect(0.44, 0.26, 0.32, 0.11, 0, 0.5), -- scope
		rect(0.62, 0.59, 0.24, 0.1, 0, 0.5), -- under-barrel canister
		rect(0.3, 0.66, 0.18, 0.38, -14, 0.3), -- grip
	},
	RPG = {
		rect(0.42, 0.48, 0.6, 0.16, 0, 0.45), -- launch tube
		rect(0.1, 0.48, 0.08, 0.26, 0, 0.3), -- rear flare
		circle(0.76, 0.48, 0.24), -- warhead
		rect(0.87, 0.48, 0.15, 0.15, 45, 0.2), -- warhead tip
		rect(0.42, 0.35, 0.08, 0.1, 0, 0.2), -- sight
		rect(0.38, 0.68, 0.11, 0.24, -12, 0.3), -- grip
		rect(0.56, 0.64, 0.08, 0.16, 0, 0.3), -- front grip
	},
	-- (2026-10-14, GameplayNew quick melee) the gun-butt smack: a gun swung stock-first into an ink burst
	Melee = {
		rect(0.4, 0.4, 0.62, 0.15, 32, 0.4), -- the gun, swung down to the right
		rect(0.2, 0.33, 0.12, 0.2, 32, 0.3), -- its grip
		rect(0.66, 0.6, 0.24, 0.24, 32, 0.25), -- the stock, leading
		circle(0.8, 0.77, 0.26), -- the smack
		circle(0.97, 0.6, 0.1, nil, 0.25), -- ink flying off it
		circle(0.63, 0.96, 0.09, nil, 0.25),
		circle(0.97, 0.92, 0.08, nil, 0.4),
	},
	Slosher = {
		rect(0.5, 0.6, 0.54, 0.5, 0, 0.16),
		rect(0.5, 0.36, 0.66, 0.12, 0, 0.5),
		rect(0.5, 0.2, 0.42, 0.07, 0, 0.5),
		rect(0.31, 0.27, 0.07, 0.16, 0, 0.5),
		rect(0.69, 0.27, 0.07, 0.16, 0, 0.5),
		circle(0.82, 0.2, 0.12),
	},
	Splatling = {
		circle(0.36, 0.52, 0.46),
		circle(0.36, 0.52, 0.16, "bg"),
		rect(0.74, 0.52, 0.46, 0.14, 0, 0.45),
		rect(0.38, 0.84, 0.14, 0.18, 0, 0.3),
	},
	Bomb = {
		circle(0.5, 0.58, 0.68),
		rect(0.5, 0.2, 0.26, 0.16, 0, 0.3),
		circle(0.38, 0.47, 0.14, "bg", 0.35),
	},
	InkTempest = {
		circle(0.34, 0.42, 0.3),
		circle(0.55, 0.33, 0.4),
		circle(0.73, 0.45, 0.26),
		rect(0.53, 0.52, 0.66, 0.2, 0, 0.5),
		rect(0.36, 0.78, 0.06, 0.2, 18, 0.5),
		rect(0.53, 0.8, 0.06, 0.22, 18, 0.5),
		rect(0.7, 0.78, 0.06, 0.2, 18, 0.5),
	},
	TidalSlam = {
		circle(0.44, 0.56, 0.72),
		circle(0.62, 0.46, 0.5, "bg"),
		rect(0.5, 0.88, 0.84, 0.1, 0, 0.5),
		circle(0.84, 0.3, 0.12),
	},
	Squid = {
		rect(0.5, 0.33, 0.44, 0.44, 45, 0.18),
		circle(0.5, 0.52, 0.56),
		rect(0.36, 0.82, 0.1, 0.26, 0, 0.5),
		rect(0.5, 0.84, 0.1, 0.28, 0, 0.5),
		rect(0.64, 0.82, 0.1, 0.26, 0, 0.5),
		circle(0.4, 0.52, 0.11, "bg"),
		circle(0.6, 0.52, 0.11, "bg"),
	},
	Skull = {
		circle(0.5, 0.42, 0.66),
		rect(0.5, 0.7, 0.4, 0.24, 0, 0.3),
		circle(0.37, 0.44, 0.17, "bg"),
		circle(0.63, 0.44, 0.17, "bg"),
		rect(0.44, 0.77, 0.045, 0.12, 0, 0.5, "bg"),
		rect(0.56, 0.77, 0.045, 0.12, 0, 0.5, "bg"),
	},
	Crown = {
		rect(0.5, 0.72, 0.74, 0.2, 0, 0.2),
		rect(0.5, 0.57, 0.7, 0.2, 0, 0),
		rect(0.2, 0.44, 0.22, 0.22, 45, 0.15),
		rect(0.5, 0.36, 0.26, 0.26, 45, 0.15),
		rect(0.8, 0.44, 0.22, 0.22, 45, 0.15),
	},
	Droplet = {
		circle(0.5, 0.63, 0.62),
		rect(0.5, 0.42, 0.44, 0.44, 45, 0.12),
	},
	Star = {
		rect(0.5, 0.5, 0.58, 0.58, 0, 0.12),
		rect(0.5, 0.5, 0.58, 0.58, 45, 0.12),
	},
	Shield = {
		rect(0.5, 0.4, 0.62, 0.44, 0, 0.18),
		rect(0.5, 0.58, 0.44, 0.44, 45, 0.12),
	},
	Heart = {
		circle(0.35, 0.4, 0.38),
		circle(0.65, 0.4, 0.38),
		rect(0.5, 0.56, 0.44, 0.44, 45, 0.1),
	},
	Clock = {
		circle(0.5, 0.5, 0.86),
		circle(0.5, 0.5, 0.64, "bg"),
		rect(0.5, 0.39, 0.09, 0.26, 0, 0.5),
		rect(0.6, 0.5, 0.26, 0.09, 0, 0.5),
	},
	Cross = {
		rect(0.5, 0.5, 0.7, 0.16, 45, 0.5),
		rect(0.5, 0.5, 0.7, 0.16, -45, 0.5),
	},
	Caret = {
		rect(0.5, 0.5, 0.5, 0.5, 45, 0.15),
	},
	Rematch = {
		circle(0.5, 0.5, 0.78),
		circle(0.5, 0.5, 0.5, "bg"),
		rect(0.78, 0.3, 0.3, 0.3, 45, 0.1, "bg"),
		rect(0.74, 0.22, 0.2, 0.2, 0, 0.1),
	},
	Back = {
		rect(0.42, 0.36, 0.44, 0.13, -45, 0.5),
		rect(0.42, 0.64, 0.44, 0.13, 45, 0.5),
	},
	-- Chat 14B (mode score widgets): capture-the-flag flag, ladder step arrow.
	Flag = {
		rect(0.28, 0.52, 0.09, 0.86, 0, 0.5),
		rect(0.56, 0.31, 0.5, 0.36, 0, 0.14),
		rect(0.74, 0.43, 0.2, 0.18, 0, 0.2),
		rect(0.32, 0.92, 0.34, 0.08, 0, 0.5),
	},
	Up = {
		rect(0.5, 0.62, 0.2, 0.5, 0, 0.3),
		rect(0.5, 0.36, 0.44, 0.44, 45, 0.12),
	},
}

local Icons = {}

local ROLE_ATTRIBUTE = "IconRole"

local function build(container: GuiObject, name: string, fg: Color3, bg: Color3?, depth: number)
	local prims = ICONS[name] or ICONS.Squid
	for index, prim in prims do
		if prim.s == "Sub" then
			local box = Create.frame({
				Name = "Sub" .. index,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(prim.x, prim.y),
				Size = UDim2.fromScale(prim.w, prim.h),
				ZIndex = container.ZIndex,
				Parent = container,
			})
			if depth < 2 and prim.icon ~= nil then
				build(box, prim.icon, fg, bg, depth + 1)
			end
			continue
		end
		local role = prim.role or "fg"
		local color = if role == "bg" then bg else fg
		local part = Create.box(color or fg, {
			Name = "P" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(prim.x, prim.y),
			Size = UDim2.fromScale(prim.w, prim.h),
			Rotation = prim.r or 0,
			BackgroundTransparency = if role == "bg" and bg == nil then 1 else (prim.t or 0),
			ZIndex = container.ZIndex,
			Parent = container,
		})
		part:SetAttribute(ROLE_ATTRIBUTE, role)
		part:SetAttribute("BaseTransparency", prim.t or 0)
		if prim.s == "Circle" then
			Create.corner().Parent = part
		elseif prim.c ~= nil and prim.c > 0 then
			Create.new("UICorner", { CornerRadius = UDim.new(prim.c, 0), Parent = part })
		end
	end
end

--[[
	Builds icon `name` inside a new transparent frame that fills `parent` (or the given props).
	Returns the icon frame; recolour it later with Icons.recolor.
]]
function Icons.create(parent: Instance?, name: string, fg: Color3, bg: Color3?, props: Create.Props?): Frame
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
	build(frame, name, fg, bg, 0)
	frame.Parent = parent
	return frame
end

function Icons.recolor(icon: Instance, fg: Color3, bg: Color3?)
	for _, descendant in icon:GetDescendants() do
		if descendant:IsA("Frame") then
			local role = descendant:GetAttribute(ROLE_ATTRIBUTE)
			if role == "fg" then
				descendant.BackgroundColor3 = fg
			elseif role == "bg" then
				if bg ~= nil then
					descendant.BackgroundColor3 = bg
					local base = descendant:GetAttribute("BaseTransparency")
					descendant.BackgroundTransparency = if type(base) == "number" then base else 0
				else
					descendant.BackgroundTransparency = 1
				end
			end
		end
	end
end

-- Replaces the icon drawn in `icon` (keeps the frame, colours and layout).
function Icons.set(icon: Frame, name: string, fg: Color3, bg: Color3?)
	if icon:GetAttribute("IconName") == name then
		Icons.recolor(icon, fg, bg)
		return
	end
	for _, child in icon:GetChildren() do
		child:Destroy()
	end
	icon:SetAttribute("IconName", name)
	build(icon, name, fg, bg, 0)
end

-- Icon name for a weapon id: its own pictogram when it has one (Catalog Icon), else its archetype's.
function Icons.forWeapon(weaponId: string?): string
	local info = Catalog.weapon(weaponId)
	return if ICONS[info.Icon] ~= nil then info.Icon else info.Archetype
end

function Icons.forSpecial(specialId: string?): string
	if specialId ~= nil and ICONS[specialId] ~= nil then
		return specialId
	end
	return "InkTempest"
end

function Icons.exists(name: string): boolean
	return ICONS[name] ~= nil
end

return Icons
