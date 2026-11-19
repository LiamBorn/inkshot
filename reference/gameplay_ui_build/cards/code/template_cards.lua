--[[
	template_cards.lua (2026-11-18, FinalV5 build, piece B "cards"; reference/gameplay_ui_build/CONTRACT.md) — the
	GameplayShowcase weapon panel (Figma Splatoon UI › NewInkShot › GameplayShowcase 2214:2339 · Weapon Panel 2352:101) in
	the FinalV5 draft's Screen.GunSlots, for GameplayHUDNew.Cards' "Showcase" look (CardLook = "Showcase").
	Board px (1920 x 1080) in, Scale out; every GuiObject AnchorPoint 0.5; Luckiest Guy, TextScaled.
	Idempotent: it keeps the GunSlots frame, sets its box and attributes, deletes and rebuilds every child.
	Paste the whole file into execute_luau (Edit). The live FinalV4 template is never touched.

	GunSlots (506 x 165 over the board's x 1360-1866, y 873-1038; SlotStyle "Cards", CardLook "Showcase")
	  WeaponName   TextLabel "ASSAULT RIFLE", LG 20.8 (a 21 px box), white @ 80 %, right edge x 1492.5, y 966.6-987.6
	  Bracket      the bracket picture at (1477, 885.2, 48 x 132)
	  Slot1-3      ImageButtons, 121 x 121 at x 1579.5 / 1697.9 / 1816.4, y 944.5 (the taps)
	    Card       the card (CardPose UIScale: 1 held, 0.82 not)
	      SlotFrame  white frame + glow (the held look)   Loaded  the light loaded face (the held look)
	      Face       the idle face: gradient #F5F6F5 -> #C6C5C6 + Strip (white, 9.4 card px = 7.7 at 0.82)
	      Empty      the dark card + Cut (UIGradient, Rotation 90: the binder recedes it)   Flash  (W6) red, stand-by
	      Render     the gun box (the binder mounts the live 3-D gun)
	    Badge      #2B3348 @ 0.1, 28.8 px, centre y 1023.3 under the card (not in Card: not scaled); Key LG 22 white
]]

local DRAFT_NAME = "GameplayHUDScreen_FinalV5"
local StarterGui = game:GetService("StarterGui")
local ui = StarterGui:FindFirstChild("UI")
local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
local draft = if drafts ~= nil then drafts:FindFirstChild(DRAFT_NAME) else nil
assert(draft ~= nil and draft:GetAttribute("Version") == "FinalV5", "no FinalV5 draft at StarterGui.UI.Drafts." .. DRAFT_NAME)
local screen = draft:FindFirstChild("Screen")
local gs = if screen ~= nil then screen:FindFirstChild("GunSlots") else nil
assert(gs ~= nil and gs:IsA("Frame"), "no Screen.GunSlots in the draft")

local LG = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local WHITE = Color3.new(1, 1, 1)
local ART = {
	SlotFrame = "rbxassetid://113208646591112", -- 366 x 360, board box (1488, 855.4, 183, 180)
	SlotCardLoaded = "rbxassetid://136432150610227", -- 240 x 194, (1519.9, 887.8, 120, 97)
	SlotCardEmpty = "rbxassetid://75843796966333", -- 250 x 200, (1517, 884.4, 125, 100)
	Bracket = "rbxassetid://140082200408743", -- 96 x 264, (1477, 885.2, 48, 132)
}
local SEC = { X = 1360, Y = 873, W = 506, H = 165 } -- the section, board px
local CARD = 121
local SLOT_X = { 1579.5, 1697.9, 1816.4 }
local SLOT_Y = 944.5
local BADGE_X = { 1579.4, 1698.6, 1815.7 } -- the board's key badges (centres; 1565 / 1684.2 / 1801.3 + 14.4)
local BADGE_Y, BADGE_PX = 1023.3, 28.8
local IDLE = 0.82
local GUN = { 60.5, 52, 108, 74, -6 } -- the gun box on a card (card px: cx, cy, w, h, rotation) = Cards.Panel.Gun

local function new(class: string, name: string, parent: Instance, props: { [string]: any }?): any
	local o = Instance.new(class)
	o.Name = name
	for key, value in props or {} do
		(o :: any)[key] = value
	end
	o.Parent = parent
	return o
end
-- a GuiObject centred at (cx, cy), w x h, in a parent of pw x ph (px, origin top-left)
local function place(o: GuiObject, pw: number, ph: number, cx: number, cy: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale(cx / pw, cy / ph)
	o.Size = UDim2.fromScale(w / pw, h / ph)
end
-- a board box (top-left x, y, w, h) in the section
local function sec(o: GuiObject, x: number, y: number, w: number, h: number)
	place(o, SEC.W, SEC.H, x + w / 2 - SEC.X, y + h / 2 - SEC.Y, w, h)
end

-- the FinalV4 slot buttons' input flags, kept on the new ones
local old = gs:FindFirstChild("Slot1")
local flags = {
	AutoButtonColor = if old ~= nil and old:IsA("GuiButton") then old.AutoButtonColor else false,
	Selectable = if old ~= nil and old:IsA("GuiButton") then old.Selectable else false,
	Active = if old ~= nil and old:IsA("GuiObject") then old.Active else true,
}
for _, child in gs:GetChildren() do
	child:Destroy()
end

-- the section
gs.AnchorPoint = Vector2.new(0.5, 0.5)
gs.Position = UDim2.fromScale((SEC.X + SEC.W / 2) / 1920, (SEC.Y + SEC.H / 2) / 1080)
gs.Size = UDim2.fromScale(SEC.W / 1920, SEC.H / 1080)
gs.BackgroundTransparency = 1
gs.ClipsDescendants = false
gs:SetAttribute("SlotStyle", "Cards")
gs:SetAttribute("CardLook", "Showcase")
gs:SetAttribute("DesignW", SEC.W)
gs:SetAttribute("DesignH", SEC.H)
gs:SetAttribute("FigmaNode", "Weapon Panel 2352:101 (NewInkShot GameplayShowcase 2214:2339), 2026-11-18")
gs:SetAttribute("Note", "2026-11-18 FinalV5 weapon panel: GameplayHUDNew.Cards look Showcase (reference/gameplay_ui_build/cards, template_cards.lua)")
new("UIAspectRatioConstraint", "UIAspectRatioConstraint", gs, {
	AspectRatio = SEC.W / SEC.H,
	AspectType = Enum.AspectType.FitWithinMaxSize,
	DominantAxis = Enum.DominantAxis.Width,
})

-- the name (Cards writes the held gun's class) and the bracket
local name = new("TextLabel", "WeaponName", gs, {
	BackgroundTransparency = 1,
	FontFace = LG,
	Text = "ASSAULT RIFLE",
	TextScaled = true, -- (TextWrapped = false would switch TextScaled off)
	TextColor3 = WHITE,
	TextTransparency = 0.2,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 5,
})
sec(name, 1350, 966.6, 1492.5 - 1350, 21)
name:SetAttribute("FigmaNode", "ASSAULT RIFLE: LG 20.8, white 80 %, right edge x 1492.5")
local bracket = new("ImageLabel", "Bracket", gs, {
	BackgroundTransparency = 1,
	Image = ART.Bracket,
	ScaleType = Enum.ScaleType.Stretch,
	ZIndex = 5,
})
sec(bracket, 1477, 885.2, 48, 132)

-- the three cards (the Edit view: slot 1 held, as on the board)
for i = 1, 3 do
	local held = i == 1
	local slot = new("ImageButton", "Slot" .. i, gs, {
		BackgroundTransparency = 1,
		Image = "",
		ImageTransparency = 1,
		AutoButtonColor = flags.AutoButtonColor,
		Selectable = flags.Selectable,
		Active = flags.Active,
		ZIndex = if held then 4 else i,
	})
	sec(slot, SLOT_X[i] - CARD / 2, SLOT_Y - CARD / 2, CARD, CARD)
	local card = new("Frame", "Card", slot, { BackgroundTransparency = 1, ZIndex = 1 })
	place(card, CARD, CARD, CARD / 2, CARD / 2, CARD, CARD)
	new("UIScale", "CardPose", card, { Scale = if held then 1 else IDLE })
	-- a board box drawn for slot 1's card, on this card (card px: origin = the card box's top-left)
	local function at(o: GuiObject, bx: number, by: number, bw: number, bh: number)
		place(o, CARD, CARD, bx - (SLOT_X[1] - CARD / 2) + bw / 2, by - (SLOT_Y - CARD / 2) + bh / 2, bw, bh)
	end
	local frame = new("ImageLabel", "SlotFrame", card, { BackgroundTransparency = 1, Image = ART.SlotFrame, ZIndex = 1, Visible = held })
	at(frame, 1488, 855.4, 183, 180)
	local face = new("Frame", "Face", card, { BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 2, Visible = not held })
	place(face, CARD, CARD, CARD / 2, CARD / 2 - 0.15, 121.2, 121.7)
	new("UIGradient", "UIGradient", face, {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex("#f5f6f5"), Color3.fromHex("#c6c5c6")),
	})
	local strip = new("Frame", "Strip", face, { BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 1 })
	place(strip, 121.2, 121.7, 60.6, 112.3 + 4.7, 121.2, 9.4)
	local loaded = new("ImageLabel", "Loaded", card, { BackgroundTransparency = 1, Image = ART.SlotCardLoaded, ZIndex = 3, Visible = held })
	at(loaded, 1519.9, 887.8, 120, 97)
	local empty = new("ImageLabel", "Empty", card, { BackgroundTransparency = 1, Image = ART.SlotCardEmpty, ZIndex = 4, Visible = false })
	at(empty, 1517, 884.4, 125, 100)
	new("UIGradient", "Cut", empty, { Rotation = 90, Transparency = NumberSequence.new(0) })
	local flash = new("Frame", "Flash", card, {
		BackgroundColor3 = Color3.fromRGB(255, 75, 75),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = false,
	})
	place(flash, CARD, CARD, CARD / 2, CARD / 2 - 0.15, 121.2, 121.7)
	local render = new("ImageLabel", "Render", card, { BackgroundTransparency = 1, Image = "", ZIndex = 6, Rotation = GUN[5] })
	place(render, CARD, CARD, GUN[1], GUN[2], GUN[3], GUN[4])
	-- the key badge, under the card and outside it (the card's UIScale leaves it alone)
	local badge = new("Frame", "Badge", slot, {
		BackgroundColor3 = Color3.fromHex("#2b3348"),
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	place(badge, CARD, CARD, BADGE_X[i] - (SLOT_X[i] - CARD / 2), BADGE_Y - (SLOT_Y - CARD / 2), BADGE_PX, BADGE_PX)
	new("UICorner", "UICorner", badge, { CornerRadius = UDim.new(0.14, 0) })
	local key = new("TextLabel", "Key", badge, {
		BackgroundTransparency = 1,
		FontFace = LG,
		Text = tostring(i),
		TextScaled = true,
		TextColor3 = WHITE,
		ZIndex = 2,
	})
	place(key, BADGE_PX, BADGE_PX, BADGE_PX / 2, BADGE_PX / 2 + 0.6, BADGE_PX, 22)
	-- notes on the stand-by parts
	empty:SetAttribute("Note", "M7 / M8: the dark card (empty / reloading); Cut recedes it from the bottom over the reload")
	flash:SetAttribute("Note", "W6: a refused switch flashes it red")
	render:SetAttribute("Note", "D12: the live 3-D gun with its skin (Cards mounts it)")
	if held then
		face:SetAttribute("Note", "the idle look (cross-fades in when another card is held)")
	else
		frame:SetAttribute("Note", "the held look (cross-fades in when this card is held)")
		loaded:SetAttribute("Note", "the held look (cross-fades in when this card is held)")
	end
end

-- a summary for the caller
local count = 0
for _, d in gs:GetDescendants() do
	count += 1
	if d:IsA("GuiObject") then
		assert(d.AnchorPoint == Vector2.new(0.5, 0.5), "anchor " .. d:GetFullName())
	end
end
return string.format("GunSlots rebuilt: %d descendants, pos %s size %s", count, tostring(gs.Position), tostring(gs.Size))
