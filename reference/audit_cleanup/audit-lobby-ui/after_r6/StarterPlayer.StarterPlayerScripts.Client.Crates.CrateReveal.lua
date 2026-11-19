--!strict
--[[
	CrateReveal — the gun that rises out of an opened crate and its floating card (skin crates build, helper C1,
	2026-10-12; build/CONTRACT.md §4, ported from preview/src/session.js "gun + card" and gun.js buildCard).

	The gun is the REAL model wearing the skin: LobbyController.WeaponModels.clone(ItemId, SkinId) (required, never
	edited), anchored, scaled so its length reads like the preview's (~1.4x for the Ink AK). It rises 2.7 studs over
	RevealAt with an overshoot, spins two turns, then faces the local camera (its side, barrel to the right) and
	bobs; at Collect it flies along an arc into the opener's chest and shrinks.
	The card is a BillboardGui (LightInfluence 0, always on top): the rarity pill (Mythic: animated rainbow), the
	stars and "Ink AK | Wildstyle" in Fredoka One; it pops 0.22 s after the gun and fades at Collect.

	  CrateReveal.label(itemId, skinId) -> (weapon, skin)    display names ("Ink AK", "Wildstyle")
	  CrateReveal.gun(itemId, skinId, parent, length) -> Gun?   nil when the weapon has no model
	  CrateReveal.card(anchor, info, width) -> Card
	  CrateReveal.pose(t, spec) -> Pose                        pure: the gun's frame / scale and the card's pop at t
	Owner: skin crates build, helper C1 (reference/skin_crates/build/C1/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateFx = require(script.Parent.CrateFx)

local Ease = CrateFx.Ease
local clamp, lerp, easeIn, easeOut, backOut = Ease.clamp, Ease.lerp, Ease.easeIn, Ease.easeOut, Ease.backOut

export type Gun = {
	Model: Model,
	Length: number, -- studs at scale 1 (the show's size)
	Height: number,
	Scale: number, -- the show's size / the model's own size
	Show: (cf: CFrame?, scale: number) -> (), -- nil hides it
}

export type CardInfo = { Tier: string, Order: number, Color: Color3, Weapon: string, Skin: string }
export type Card = {
	Gui: BillboardGui,
	Aspect: number,
	Set: (visible: boolean, scale: number, fade: number, height: number, t: number) -> (),
}

export type PoseSpec = {
	Reveal: number, -- show time the gun starts rising
	Collect: number, -- show time it leaves for the opener (math.huge: never)
	Base: Vector3, -- RevealAt at rest (world)
	Camera: Vector3, -- the viewer
	Target: Vector3, -- the opener's chest
	GunHeight: number, -- the gun's height at scale 1 (studs)
}
export type Pose = {
	Gun: CFrame?, -- nil = hidden (it has reached the opener)
	GunScale: number,
	CardHeight: number, -- world Y of the card's centre
	CardScale: number, -- 0 = not popped yet
	CardFade: number, -- 1 = solid
}

local CrateReveal = {}

CrateReveal.Rise = 2.7 -- studs over RevealAt
CrateReveal.CardAspect = 250 / 760 -- gun.js card canvas
CrateReveal.Font = Enum.Font.FredokaOne
local INK_DARK = Color3.fromHex("#101018")
local PANEL = Color3.fromRGB(10, 10, 24)
local MYTHIC_RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFC93D")),
	ColorSequenceKeypoint.new(0.25, Color3.fromHex("#FF6AD5")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#6AF0FF")),
	ColorSequenceKeypoint.new(0.75, Color3.fromHex("#FFC93D")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#FF6AD5")),
})

------------------------------------------------------------------------------------------------
-- Names
------------------------------------------------------------------------------------------------

local catalogTried = false
local catalogItems: { [string]: any }? = nil
local weaponTried = false
local weaponList: { [string]: any }? = nil

-- Shared configs other sessions edit today: looked up lazily and protected, a broken one never stops a show.
local function displayName(itemId: string): string
	if not catalogTried then
		catalogTried = true
		local module = ReplicatedStorage.Shared.Config:FindFirstChild("ItemCatalog")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, catalog = pcall(require, module)
			if ok and type(catalog) == "table" and type((catalog :: any).Items) == "table" then
				catalogItems = (catalog :: any).Items
			end
		end
	end
	local entry = if catalogItems ~= nil then (catalogItems :: any)[itemId] else nil
	if type(entry) == "table" and type(entry.DisplayName) == "string" then
		return entry.DisplayName
	end
	if not weaponTried then
		weaponTried = true
		local module = ReplicatedStorage.Shared.Config:FindFirstChild("WeaponConfig")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, config = pcall(require, module)
			if ok and type(config) == "table" and type((config :: any).Weapons) == "table" then
				weaponList = (config :: any).Weapons
			end
		end
	end
	local weapon = if weaponList ~= nil then (weaponList :: any)[itemId] else nil
	if type(weapon) == "table" and type(weapon.DisplayName) == "string" then
		return weapon.DisplayName
	end
	-- "InkRPG" -> "Ink RPG"
	return (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
end

function CrateReveal.label(itemId: string, skinId: string): (string, string)
	local skin = CrateConfig.SkinById[skinId]
	local skinName = if skin ~= nil then skin.Name else (string.gsub(skinId, "^" .. itemId .. "_", ""))
	return displayName(itemId), skinName
end

------------------------------------------------------------------------------------------------
-- The gun
------------------------------------------------------------------------------------------------

local weaponModels: any = nil
local function models(): any
	if weaponModels == nil then
		local controllers = script.Parent.Parent:FindFirstChild("Controllers")
		local lobby = if controllers ~= nil then controllers:FindFirstChild("LobbyController") else nil
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, found = pcall(require, module)
			weaponModels = if ok then found else false
		else
			weaponModels = false
		end
	end
	return if weaponModels == false then nil else weaponModels
end

function CrateReveal.gun(itemId: string, skinId: string, parent: Instance, length: number): Gun?
	local api = models()
	if api == nil then
		return nil
	end
	local ok, render = pcall(api.clone, itemId, skinId)
	if not ok or render == nil then
		return nil
	end
	local model: Model = render.Model
	render:Place(CFrame.identity) -- the visible box's centre at the origin
	local baseScale = model:GetScale()
	local offset = model:GetPivot().Position -- the pivot, seen from the box centre (same axes)
	local size: Vector3 = render.Size
	local fit = math.clamp(length / math.max(size.Z, 0.1), 1.15, 2.0)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			CrateFx.prepare(item)
		end
	end
	model.Name = "RevealGun"
	model:PivotTo(CrateFx.HIDDEN)
	model.Parent = parent
	local shownScale = 1
	local hidden = true
	local gun = {} :: Gun
	gun.Model = model
	gun.Length = size.Z * fit
	gun.Height = size.Y * fit
	gun.Scale = fit
	function gun.Show(cf: CFrame?, scale: number)
		if cf == nil then
			if not hidden then
				hidden = true
				model:PivotTo(CrateFx.HIDDEN)
			end
			return
		end
		hidden = false
		local s = math.max(0.02, scale)
		if math.abs(s - shownScale) > 0.004 * s then
			shownScale = s
			model:ScaleTo(baseScale * fit * s)
		end
		-- ScaleTo scales about the pivot, so the box centre's offset from it scales too
		model:PivotTo((cf :: CFrame) * CFrame.new(offset * fit * shownScale))
	end
	gun.Show(nil, 1)
	model:ScaleTo(baseScale * fit)
	return gun
end

------------------------------------------------------------------------------------------------
-- The card (gun.js buildCard: 760 x 250 design px)
------------------------------------------------------------------------------------------------

local function text(parent: Instance, name: string, value: string, center: UDim2, size: UDim2, color: Color3, z: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = center
	item.Size = size
	item.BackgroundTransparency = 1
	item.Font = CrateReveal.Font
	item.Text = value
	item.TextColor3 = color
	item.TextScaled = true
	item.ZIndex = z
	item.Parent = parent
	return item
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, z: number): Frame
	local item = Instance.new("Frame")
	item.Name = name
	item.Position = UDim2.fromScale(x / 760, y / 250)
	item.Size = UDim2.fromScale(w / 760, h / 250)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.ZIndex = z
	item.Parent = parent
	return item
end

local function corner(parent: Instance, scale: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(scale, 0)
	round.Parent = parent
end

function CrateReveal.card(anchor: BasePart, info: CardInfo, width: number): Card
	local gui = Instance.new("BillboardGui")
	gui.Name = "Card"
	gui.Adornee = anchor
	gui.AlwaysOnTop = false -- (lead, 2026-10-12 playtest) walls hide it, like titles; AlwaysOnTop cards never showed in captures
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.ClipsDescendants = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.new(width, 0, width * CrateReveal.CardAspect, 0)
	gui.Enabled = false
	gui.Active = false

	local panel = box(gui, "Panel", 30, 74, 700, 150, PANEL, 1)
	corner(panel, 0.23)
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = info.Color
	panelStroke.Thickness = 3
	panelStroke.Parent = panel
	local pill = box(gui, "Pill", 145, 18, 470, 86, info.Color, 3)
	corner(pill, 0.5) -- (instance budget) no dark outline around the pill
	local gradient: UIGradient? = nil
	if info.Order >= 6 then
		pill.BackgroundColor3 = Color3.new(1, 1, 1)
		local made = Instance.new("UIGradient")
		made.Color = MYTHIC_RAINBOW
		made.Parent = pill
		gradient = made
	end
	local tierText = text(pill, "Tier", string.upper(info.Tier), UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.86, 0.66), INK_DARK, 4)
	local name = text(gui, "Name", info.Weapon .. " | " .. info.Skin, UDim2.fromScale(0.5, 146 / 250), UDim2.fromScale(670 / 760, 58 / 250), Color3.new(1, 1, 1), 2)
	name.TextStrokeColor3 = Color3.new(0, 0, 0)
	name.TextStrokeTransparency = 0.7
	local stars = text(gui, "Stars", string.rep("★", math.clamp(info.Order, 1, 6)), UDim2.fromScale(0.5, 208 / 250), UDim2.fromScale(0.5, 42 / 250), info.Color, 2)
	gui.Parent = anchor

	-- what fades at Collect: { instance, property, rest transparency }
	local fades: { { any } } = {
		{ panel, "BackgroundTransparency", 0.18 },
		{ panelStroke, "Transparency", 0 },
		{ pill, "BackgroundTransparency", 0 },
		{ tierText, "TextTransparency", 0 },
		{ name, "TextTransparency", 0 },
		{ name, "TextStrokeTransparency", 0.7 },
		{ stars, "TextTransparency", 0 },
	}
	local lastFade = 1
	local lastScale = -1
	-- (audit 2026-11-14, round 6, client_ui_meta#31) written only when they change (they were written every frame)
	local written: { Shown: boolean, Height: number?, Stroke: number } = { Shown = false, Height = nil, Stroke = 3 }
	local card = {} :: Card
	card.Gui = gui
	card.Aspect = CrateReveal.CardAspect
	function card.Set(visible: boolean, scale: number, fade: number, height: number, t: number)
		if not visible or scale <= 0 or fade <= 0 then
			if written.Shown then
				written.Shown = false
				gui.Enabled = false
			end
			return
		end
		if not written.Shown then
			written.Shown = true
			gui.Enabled = true
		end
		if math.abs(scale - lastScale) > 1e-3 then
			lastScale = scale
			gui.Size = UDim2.new(width * scale, 0, width * CrateReveal.CardAspect * scale, 0)
		end
		if height ~= written.Height then
			written.Height = height
			gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
		end
		if fade ~= lastFade then
			lastFade = fade
			for _, row in fades do
				local rest: number = row[3]
				row[1][row[2]] = rest + (1 - rest) * (1 - fade)
			end
		end
		-- strokes are pixels: keep them at the design's share of the card on screen
		local pixels = panel.AbsoluteSize.X
		if pixels > 0 then
			local stroke = math.max(1, pixels * 8 / 700)
			if stroke ~= written.Stroke then
				written.Stroke = stroke
				panelStroke.Thickness = stroke
			end
		end
		if gradient ~= nil then
			(gradient :: UIGradient).Offset = Vector2.new(((t * 0.55) % 2) - 1, 0)
		end
	end
	return card
end

------------------------------------------------------------------------------------------------
-- Pose (session.js update, "gun + card")
------------------------------------------------------------------------------------------------

function CrateReveal.pose(t: number, spec: PoseSpec): Pose
	local dt = t - spec.Reveal
	local k = clamp(dt / 0.55)
	local bob = if k >= 1 then math.sin(dt * 2.4) * 0.18 else 0
	local top = spec.Base.Y + CrateReveal.Rise
	local y = lerp(spec.Base.Y - 0.6, top, backOut(k, 1.5)) + bob
	local at = Vector3.new(spec.Base.X, y, spec.Base.Z)
	local scale = lerp(0.25, 1, easeOut(k))
	local toCamera = spec.Camera - spec.Base
	local face = if toCamera.X * toCamera.X + toCamera.Z * toCamera.Z > 1e-6 then math.atan2(-toCamera.Z, toCamera.X) else 0
	local yaw = face + 4 * math.pi * (1 - easeOut(clamp(dt / 1.15))) + math.sin(dt * 1.3) * 0.35
	local visible = true
	if t >= spec.Collect then
		local kk = easeIn(clamp((t - spec.Collect) / 0.5))
		local mid = at:Lerp(spec.Target, 0.5) + Vector3.new(0, 3, 0)
		local a = at:Lerp(mid, kk)
		local b = mid:Lerp(spec.Target, kk)
		at = a:Lerp(b, kk)
		scale *= 1 - 0.85 * kk
		yaw += kk * 6
		visible = kk < 1
	end
	-- +X (the gun's side) toward the camera: barrel to the viewer's right; a little roll in the view plane
	local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.sin(dt * 1.7) * 0.06, 0, 0)
	return {
		Gun = if visible and dt >= 0 then cf else nil,
		GunScale = scale,
		CardHeight = top + spec.GunHeight * 0.5 + 1.9 + bob,
		CardScale = if dt > 0.22 then backOut(clamp((dt - 0.22) / 0.4), 2.2) else 0,
		CardFade = 1 - clamp((t - spec.Collect) / 0.3),
	}
end

return table.freeze(CrateReveal)
