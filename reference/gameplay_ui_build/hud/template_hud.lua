-- template_hud.lua (2026-11-18, FinalV5 piece A "hud"; reference/gameplay_ui_build/CONTRACT.md, hud/CHANGES.md).
-- Paste into execute_luau (Edit). Idempotent: deletes and rebuilds only the parts piece A owns in
-- StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5:
--   Screen.HealthBar   (new) the slanted HP bar, board Health Bar 2352:83 at (25, 935, 349.4 x 108.8)
--   Screen.QuickPill   (new) "F Quick Melee", board Quick Utility 2352:150 at (1720, 823, 152 x 52)
--   Screen.Abilities.Ability{X,G,Z}.Key   the key as a badge under its card (D10)
--   Screen.Player      hidden (the Slant bar replaces it; kept for nothing but the record)
--   Screen.Timer       ClockRoll = false (D2)
--   Screen             DuelReland = false (D1)
-- Board px (1920 x 1080); every GuiObject AnchorPoint 0.5, 0.5, Size / Position in Scale.
local DRAFT = game.StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV5")
assert(DRAFT ~= nil and DRAFT:GetAttribute("Version") == "FinalV5", "no FinalV5 draft")
local screen = DRAFT:FindFirstChild("Screen")
assert(screen ~= nil, "no Screen")
local LG = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local NOTE = "2026-11-18 FinalV5 piece A (reference/gameplay_ui_build/hud/template_hud.lua, CHANGES.md)"
local ART = {
	HealthOutline = "rbxassetid://128290429315962",
	HealthFill = "rbxassetid://117094666792008",
	HealthDots = "rbxassetid://104282723211688",
	QuickPanel = "rbxassetid://139250095300659",
}

local function make(class: string, name: string, parent: Instance?, props: { [string]: any }?, attrs: { [string]: any }?): any
	local o = Instance.new(class)
	o.Name = name
	if o:IsA("GuiObject") then
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		o.BackgroundTransparency = 1
		o.BorderSizePixel = 0
	end
	for k, v in props or {} do
		(o :: any)[k] = v
	end
	for k, v in attrs or {} do
		o:SetAttribute(k, v)
	end
	o.Parent = parent
	return o
end

-- a section: a transparent Frame at its board box, a UIAspectRatioConstraint, DesignW / DesignH / FigmaNode
local function section(name: string, x: number, y: number, w: number, h: number, z: number, attrs: { [string]: any }): Frame
	local old = screen:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	local f = make("Frame", name, nil, {
		Position = UDim2.fromScale((x + w / 2) / 1920, (y + h / 2) / 1080),
		Size = UDim2.fromScale(w / 1920, h / 1080),
		ZIndex = z,
	}, attrs)
	f:SetAttribute("DesignW", w)
	f:SetAttribute("DesignH", h)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", f, { AspectRatio = w / h })
	f.Parent = screen
	return f
end

-- a child at its board box (bx, by, bw, bh) in a section at (sx, sy, sw, sh)
local function at(bx: number, by: number, bw: number, bh: number, sx: number, sy: number, sw: number, sh: number): (UDim2, UDim2)
	return UDim2.fromScale((bx + bw / 2 - sx) / sw, (by + bh / 2 - sy) / sh), UDim2.fromScale(bw / sw, bh / sh)
end

------------------------------------------------------------------------------------------------
-- Screen.HealthBar (D3, M4, M5): Outline, Missing (red), LastHit (white), Fill (green), Dots, Value
------------------------------------------------------------------------------------------------
do
	local SX, SY, SW, SH = 25, 935, 349.4, 108.8
	local bar = section("HealthBar", SX, SY, SW, SH, 7, {
		FigmaNode = "Health Bar 2352:83 (GameplayShowcase 2214:2339)",
		-- (plan §6) on touch: top left beside the map card (its TouchPosition 0.0591, 0.34), clear of the thumbstick;
		-- GameplayScreen's device layouts move it (the bar's left edge clears the map on phones and 4:3 tablets)
		TouchPosition = UDim2.fromScale(0.207, 0.335),
		Note = NOTE .. ": GameplayHUDNew's Slant look (the pictures cropped by ImageRect: Fill / Dots [0, hp], LastHit = the hit's white chunk, Missing = the red rest; Value = the HP). Player is hidden on this template.",
	})
	local function picture(name: string, image: string, color: Color3, box: { number }, px: Vector2, z: number, visible: boolean)
		local p, s = at(box[1], box[2], box[3], box[4], SX, SY, SW, SH)
		return make("ImageLabel", name, bar, {
			Position = p,
			Size = s,
			Image = image,
			ImageColor3 = color,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = px, -- the whole picture (px): the binder crops by it
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = z,
			Visible = visible,
		})
	end
	picture("Outline", ART.HealthOutline, Color3.fromHex("#050505"), { 25, 961.2, 349.44, 82.56 }, Vector2.new(1013, 239), 1, true)
	picture("Missing", ART.HealthFill, Color3.fromHex("#F83F54"), { 30.8, 967.5, 337.92, 70.56 }, Vector2.new(980, 205), 2, true)
	local last = picture("LastHit", ART.HealthFill, Color3.fromHex("#FFF2F2"), { 30.8, 967.5, 337.92, 70.56 }, Vector2.new(980, 205), 3, false)
	last:SetAttribute("Note", "stand-by: the white chunk of a hit (GameplayHUDNew crops and fades it)")
	picture("Fill", ART.HealthFill, Color3.fromHex("#21F997"), { 30.8, 967.5, 337.92, 70.56 }, Vector2.new(980, 205), 4, true)
	picture("Dots", ART.HealthDots, Color3.new(1, 1, 1), { 28.8, 965.5, 342, 75 }, Vector2.new(684, 150), 5, true)
	-- the number: LG 42.6, white, 4.5 px outline #050505, right edge at x 371.6, top at y 935
	local p, s = at(371.6 - 130, 935, 130, 42.6, SX, SY, SW, SH)
	local value = make("TextLabel", "Value", bar, {
		Position = p,
		Size = s,
		FontFace = LG,
		Text = "200",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
	})
	make("UIStroke", "UIStroke", value, {
		Color = Color3.fromHex("#050505"),
		Thickness = 4.5,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	}, { BaseThickness = 4.5 })
end

------------------------------------------------------------------------------------------------
-- Screen.QuickPill (D9, M11): Panel, Flash, Key, Label, Cooldown { Drain }, Pose
------------------------------------------------------------------------------------------------
do
	local SX, SY, SW, SH = 1720, 823, 152, 52
	local pill = section("QuickPill", SX, SY, SW, SH, 6, {
		FigmaNode = "Quick Utility 2352:150 (GameplayShowcase page; D9: Quick Melee)",
		Note = NOTE .. ": GameplayHUDNew's Quick Melee pill (the live Melee key: F, the pad's stick glyph; hidden on touch and under the map). A swing pops Pose 1.1 -> 1, flashes Flash, drains Cooldown top-down over MeleeConfig.Cooldown.",
	})
	make("UIScale", "Pose", pill, { Scale = 1 })
	local p, s = at(1719, 822, 154, 55, SX, SY, SW, SH)
	make("ImageLabel", "Panel", pill, { Position = p, Size = s, Image = ART.QuickPanel, ScaleType = Enum.ScaleType.Stretch, ZIndex = 1 })
	-- the brightness flash: white over the panel's straight run (its slanted ends stay out), soft at both ends
	p, s = at(1731, 828, 128.5, 42, SX, SY, SW, SH)
	local flash = make("Frame", "Flash", pill, {
		Position = p,
		Size = s,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Visible = false,
	}, { Note = "stand-by: a swing's brightness flash (GameplayHUDNew sets its transparency)" })
	make("UIGradient", "Soft", flash, {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0),
			NumberSequenceKeypoint.new(0.9, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	-- the key letter over the drawn key cap (the picture's cap: 1739.5-1770 x 833-865.5, centre 1754.75, 849.25). Luckiest Guy
	-- sets its capitals 0.15 em above its line box's middle (ascent 71, descent 30 per 100), so the 15.5 px box sits 2.3 px
	-- lower to put the letter's middle on the cap's
	p, s = at(1754.75 - 12, 851.575 - 7.75, 24, 15.5, SX, SY, SW, SH)
	make("TextLabel", "Key", pill, {
		Position = p,
		Size = s,
		FontFace = LG,
		Text = "F",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		ZIndex = 3,
	})
	p, s = at(1779, 843, 84, 12, SX, SY, SW, SH)
	make("TextLabel", "Label", pill, {
		Position = p,
		Size = s,
		FontFace = LG,
		Text = "Quick Melee",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	})
	p, s = at(1739.5, 833, 30.5, 32.5, SX, SY, SW, SH)
	local shade = make("Frame", "Cooldown", pill, {
		Position = p,
		Size = s,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		ZIndex = 4,
		Visible = false,
	}, { Note = "stand-by: the melee cooldown's shade over the key cap (55 % black), drained top-down by its UIGradient" })
	make("UICorner", "UICorner", shade, { CornerRadius = UDim.new(0.12, 0) })
	make("UIGradient", "Drain", shade, { Rotation = 90, Transparency = NumberSequence.new(0) })
end

------------------------------------------------------------------------------------------------
-- Abilities: each key a badge under its card (D10): #2B3348 at 0.1, 28.8 px, top 7 px under the card, LG 22 white
------------------------------------------------------------------------------------------------
do
	local abilities = screen:FindFirstChild("Abilities")
	assert(abilities ~= nil, "no Abilities")
	for _, k in { "X", "G", "Z" } do
		local slot = abilities:FindFirstChild("Ability" .. k)
		local key = if slot ~= nil then slot:FindFirstChild("Key") else nil
		assert(key ~= nil and key:IsA("TextLabel"), "no Ability" .. k .. ".Key")
		-- the card is 137.5 design px square; its Base reaches 1.0182 of it (bottom at 1.0091)
		local card = 137.5
		local badge = 28.8
		local top = card * (0.5 + 1.0182 / 2) + 7
		key.AnchorPoint = Vector2.new(0.5, 0.5)
		key.Position = UDim2.fromScale(0.5, (top + badge / 2) / card)
		key.Size = UDim2.fromScale(badge / card, badge / card)
		key.BackgroundColor3 = Color3.fromHex("#2B3348")
		key.BackgroundTransparency = 0.1
		key.BorderSizePixel = 0
		key.FontFace = LG
		key.TextColor3 = Color3.new(1, 1, 1)
		key.TextScaled = true
		key.TextXAlignment = Enum.TextXAlignment.Center
		key.TextYAlignment = Enum.TextYAlignment.Center
		for _, c in key:GetChildren() do
			if c:IsA("UIStroke") or c:IsA("UIPadding") then
				c:Destroy()
			end
		end
		-- LG 22 in a 28.8 badge: the text fits a 22 px box whose capitals sit in the badge's middle (Luckiest Guy sets them
		-- 0.15 em above its line box's middle, so the box starts 0.35 em of 22 above the badge's centre)
		local top = (badge / 2 - 0.35 * 22) / badge
		make("UIPadding", "BadgePad", key, {
			PaddingTop = UDim.new(top, 0),
			PaddingBottom = UDim.new(1 - top - 22 / badge, 0),
			PaddingLeft = UDim.new(0.08, 0),
			PaddingRight = UDim.new(0.08, 0),
		})
		key:SetAttribute("Badge", true)
		key:SetAttribute("BadgeBg", 0.1)
		key:SetAttribute("Note", NOTE .. " (D10): the key as a badge under its card; GameplayHUDNew sets its text per device and dims it with the letter")
	end
end

------------------------------------------------------------------------------------------------
-- Switches and the old bar
------------------------------------------------------------------------------------------------
local player = screen:FindFirstChild("Player")
if player ~= nil and player:IsA("GuiObject") then
	player.Visible = false
	player:SetAttribute("Note", NOTE .. ": hidden on FinalV5 (Screen.HealthBar replaces it; GameplayHUDNew hides it at bind too)")
end
local timer = screen:FindFirstChild("Timer")
assert(timer ~= nil, "no Timer")
timer:SetAttribute("ClockRoll", false)
timer:SetAttribute("ClockRollNote", "2026-11-18 FinalV5 D2: false = the clock's text changes at once on each tick (true / unset = the 10-21 C2 roll)")
screen:SetAttribute("DuelReland", false)
screen:SetAttribute("DuelRelandNote", "2026-11-18 FinalV5 D1: false = in Duels the respawn's re-land is held (the HUD stays on between rounds); unset = the live re-land")

local count = 0
for _, name in { "HealthBar", "QuickPill" } do
	count += #(screen :: Instance):FindFirstChild(name):GetDescendants() + 1
end
return string.format("built HealthBar + QuickPill (%d instances), 3 key badges, Player hidden, ClockRoll = false, DuelReland = false", count)
