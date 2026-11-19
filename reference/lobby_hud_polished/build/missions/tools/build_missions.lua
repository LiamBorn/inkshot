-- (2026-11-12, build/missions/CHANGES.md; PLAN.md §14) The user: "Build it" (the Missions Panel plan, ★ D28-D42 chosen).
-- Builds Drafts.LobbyScreen_PolishedMissions = the LIVE UI.LobbyScreen (every switch kept) + Screen.Missions, the
-- Missions Panel from Figma 2062:140 (LobbyHUDNewPolished1 copy 2062:38) and your [Arrow] 2079:337. Parts are in DESIGN
-- px (Offset) inside Panel, which a UIScale sizes (HudMissions: unit x MissionsSize x device): texts keep Figma's sizes
-- and line breaks on every screen. Every GuiObject is anchored 0.5, 0.5. Edit mode only.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert(live:FindFirstChild("Screen") ~= nil, "UI.LobbyScreen has no Screen")
assert((live :: any).Screen:FindFirstChild("Missions") == nil, "UI.LobbyScreen already has Missions")
assert(drafts:FindFirstChild("LobbyScreen_PolishedMissions") == nil, "Drafts.LobbyScreen_PolishedMissions already exists")
local A = {
	Backing = "rbxassetid://110500988880929",
	DailyHeader = "rbxassetid://136042129477331",
	WeeklyHeader = "rbxassetid://139523274057442",
	StripeDaily = "rbxassetid://72582813513851",
	CheckDaily = "rbxassetid://139147130021983",
	StripeWeekly = "rbxassetid://85023789911122",
	CheckWeekly = "rbxassetid://104512437110061",
	ViewAll = "rbxassetid://137755682925707",
	ArrowShape = "rbxassetid://133825773990719",
	ArrowBlur = "rbxassetid://139155353186422",
	Ring = "rbxassetid://71158778018130",
	Disc = "rbxassetid://80520407901525",
	Splat = "rbxassetid://100490368720940", -- InkSplat.Art.Splats[1] (tinted the button's #F25A7A on a click)
}
local BUILT = "2026-11-12 build/missions (reference/lobby_hud_polished/build/missions/CHANGES.md)"
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local ORIGIN = Vector2.new(28, 312) -- the Panel's top-left in Figma frame px (design); Panel = 345 x 464
local C = {
	White = Color3.new(1, 1, 1),
	Dark = Color3.fromRGB(0x16, 0x34, 0x3A),
	Title = Color3.fromRGB(0x14, 0x14, 0x18),
	TagGrey = Color3.fromRGB(0xAA, 0xA4, 0xAB),
	StripGrey = Color3.fromRGB(0x1E, 0x20, 0x22),
	RowTop = Color3.fromRGB(0x34, 0x37, 0x3A),
	RowBottom = Color3.fromRGB(0x26, 0x28, 0x29),
	Daily = { Fill = Color3.fromRGB(0x3F, 0xE0, 0xDC), Strip = Color3.fromRGB(0x30, 0xBB, 0xB8), Arc = Color3.fromRGB(0x3F, 0xE0, 0xDC) },
	Weekly = { Fill = Color3.fromRGB(0xC9, 0x52, 0xF8), Strip = Color3.fromRGB(0xAC, 0x3E, 0xDB), Arc = Color3.fromRGB(0xA3, 0x54, 0xC1) },
}

-- a GuiObject at a box (x, y, w, h) in its parent's px, anchored at its centre
local function new(class: string, name: string, parent: Instance?, box: { number }?, props: { [string]: any }?): any
	local o = Instance.new(class)
	o.Name = name
	if o:IsA("GuiObject") then
		local g = o :: GuiObject
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.BorderSizePixel = 0
		g.BackgroundTransparency = 1
		if box ~= nil then
			g.Position = UDim2.fromOffset(box[1] + box[3] / 2, box[2] + box[4] / 2)
			g.Size = UDim2.fromOffset(box[3], box[4])
		end
	end
	for key, value in props or {} do
		(o :: any)[key] = value
	end
	o.Parent = parent
	return o
end
-- a design-frame box -> Panel-local px
local function d(x: number, y: number, w: number, h: number): { number }
	return { x - ORIGIN.X, y - ORIGIN.Y, w, h }
end
local function text(name: string, parent: Instance, box: { number }, s: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local t = new("TextLabel", name, parent, box, {
		FontFace = FONT,
		Text = s,
		TextSize = size,
		TextColor3 = color,
		TextScaled = false,
		TextWrapped = false,
	})
	for key, value in props or {} do
		(t :: any)[key] = value
	end
	return t
end
local function image(name: string, parent: Instance, box: { number }, id: string, props: { [string]: any }?): ImageLabel
	local i = new("ImageLabel", name, parent, box, { Image = id, ScaleType = Enum.ScaleType.Stretch })
	for key, value in props or {} do
		(i :: any)[key] = value
	end
	return i
end

-- one row (DailyRow / WeeklyRow): 294 x 48, its parts in row px (x from the row's left, y from its top)
local function row(kind: string): Frame
	local col = (C :: any)[kind]
	local r = new("Frame", kind .. "Row", nil, { 0, 0, 294, 48 }, { ClipsDescendants = false })
	r:SetAttribute("Note", "a " .. kind .. " row (HudMissions clones it per mission): Bg + Strip + Tag + Text, the Ring (% done), Flood (the done colour with a dark copy of the text), Stripe + Check (done)")
	new("UIScale", "Pose", r)
	local bg = new("Frame", "Bg", r, { 0, 0, 294, 48 }, { BackgroundTransparency = 0, BackgroundColor3 = C.White })
	new("UIGradient", "Shade", bg, nil, { Color = ColorSequence.new(C.RowTop, C.RowBottom), Rotation = 90 })
	local function face(parent: Instance, stripColor: Color3, tagColor: Color3, textColor: Color3)
		new("Frame", "Strip", parent, { 0, 0, 19, 48 }, { BackgroundTransparency = 0, BackgroundColor3 = stripColor })
		text("Tag", parent, { 9.5 - 24, 0, 48, 48 }, if kind == "Daily" then "DAILY" else "WEEK", 10.5, tagColor, { Rotation = -90 })
		text("Text", parent, { 25.7, 7.5, 186, 33 }, "MISSION", 13.7, textColor, {
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			LineHeight = 0.95,
		})
	end
	face(r, C.StripGrey, C.TagGrey, C.White)
	-- the ring: disc + arc (101-frame sprite, 0..100 %) + glow (the flash) + the number
	local ring = new("Frame", "Ring", r, { 257 - 15, 24 - 15, 30, 30 })
	new("UIScale", "Pose", ring)
	image("Disc", ring, { 15 - 19, 15 - 19, 38, 38 }, A.Disc)
	image("Arc", ring, { -1, -1, 32, 32 }, A.Ring, { ImageColor3 = col.Arc, ImageRectSize = Vector2.new(64, 64), ImageRectOffset = Vector2.new(0, 0) })
	image("Glow", ring, { -1, -1, 32, 32 }, A.Ring, { ImageColor3 = C.White, ImageTransparency = 1, ImageRectSize = Vector2.new(64, 64), ImageRectOffset = Vector2.new(64 * (100 % 11), 64 * math.floor(100 / 11)) })
	local count = text("Count", ring, { 0, 0, 30, 30 }, "0", 12, C.White)
	new("UIScale", "Pose", count)
	-- the flood (M22 / E14): the done colour, growing from the left; the dark copy inside stays put
	local flood = new("Frame", "Flood", r, { 0, 0, 294, 48 }, { BackgroundTransparency = 0, BackgroundColor3 = col.Fill, ClipsDescendants = true })
	face(flood, col.Strip, C.Dark, C.Dark)
	-- stripe (slides in from the right) + check (draws left -> right)
	local stripeBox = if kind == "Daily" then { 213.48, 0, 80.48, 48 } else { 213, 0, 81, 48 }
	local clip = new("Frame", "StripeClip", r, stripeBox, { ClipsDescendants = true })
	image("Stripe", clip, { 0, 0, stripeBox[3], stripeBox[4] }, if kind == "Daily" then A.StripeDaily else A.StripeWeekly)
	local check = image("Check", r, { 234.68, (48 - 41.64) / 2, 58.64, if kind == "Daily" then 41.64 else 42.64 }, if kind == "Daily" then A.CheckDaily else A.CheckWeekly)
	new("UIGradient", "Draw", check, nil, {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.499, 0), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) }),
		Offset = Vector2.new(0.5, 0),
	})
	return r
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD Missions Panel draft")
local ok, err = pcall(function()
	local gui = live:Clone()
	gui.Name = "LobbyScreen_PolishedMissions"
	gui.Enabled = false
	local screen = gui:FindFirstChild("Screen") :: Instance
	-- the host: the whole screen; HudMissions places the Clip / Panel / Dim each layout
	local host = new("Frame", "Missions", screen, nil, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 8 })
	host:SetAttribute("LayoutDecor", true) -- (added after the first swap) laid out in px per screen by HudMissions; LobbyHudMissions.spec checks every screen
	host:SetAttribute("Note", "2026-11-12 the Missions Panel (Figma 2062:140 + [Arrow] 2079:337; PLAN.md §14): HudMissions fills and animates it. Panel parts are design px, sized by Panel.Scale")
	local dim = new("TextButton", "Dim", host, nil, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 8, 16), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, Selectable = false })
	dim:SetAttribute("Note", "phones: the 45 % dim behind the open drawer; a tap on it tucks the panel away (D37)")
	local clip = new("Frame", "Clip", host, nil, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) })
	clip:SetAttribute("Note", "phones: clips the drawer at the safe edge (HudMissions sets its box and ClipsDescendants)")
	local panel = new("Frame", "Panel", clip, { 0, 0, 345, 464 })
	new("UIScale", "Scale", panel)
	panel:SetAttribute("Note", "345 x 464 design px = Figma frame (28, 312)-(373, 776): the panel, its shadow and the arrow")
	local body = new("Frame", "Body", panel, { 0, 0, 345, 464 })
	body:SetAttribute("Note", "everything but the arrow: slides 380 px off the left edge when tucked away (M26)")
	image("Backing", body, d(28.32, 312.16, 315.36, 463.36), A.Backing)
	for _, kind in { "Daily", "Weekly" } do
		local y = if kind == "Daily" then 319 else 520
		local sec = new("Frame", kind, body, { 0, 0, 345, 464 })
		local head = new("Frame", "Header", sec, d(39, y, 294.1, 40))
		new("UIScale", "Pose", head)
		image("Box", head, { 0, 0, 294.1, 40 }, if kind == "Daily" then A.DailyHeader else A.WeeklyHeader)
		text("Title", head, { 0, 0.6, 294.1, 40 }, string.upper(kind), 23.5, C.Title)
		new("Frame", "Rows", sec, { 0, 0, 345, 464 })
	end
	-- VIEW ALL MISSIONS: the splat (under the bar, on a click), the bar (the button), one shine pass, the label
	local view = new("Frame", "ViewAll", body, d(39, 721, 294, 42.91))
	new("UIScale", "Pose", view)
	image("Splat", view, { 5 - 26 - 0, 20 - 26, 52, 52 }, A.Splat, { ImageColor3 = Color3.fromRGB(0xF2, 0x5A, 0x7A), Visible = false })
	-- (2026-11-13) a picture, not a button: UiFx.BindAll would give a GuiButton its own hover; HudMissions adds the Hit button
	local btn = new("ImageLabel", "Bar", view, { 0, 0, 294, 42.91 }, { Image = A.ViewAll, ScaleType = Enum.ScaleType.Stretch, ZIndex = 2 })
	btn:SetAttribute("Note", "VIEW ALL MISSIONS' bar picture; its input is HudMissions' Hit button (opens the Missions page, D34)")
	local shine = new("Frame", "Shine", view, { 0, 0, 294, 40 }, { ClipsDescendants = true })
	new("Frame", "Band", shine, { -60, -20, 46, 80 }, { BackgroundTransparency = 0.72, BackgroundColor3 = C.White, Rotation = 22, Visible = false })
	text("Label", view, { 41, 0.5, 213, 40 }, "VIEW ALL MISSIONS", 21.8, C.White)
	new("Frame", "Fx", body, { 0, 0, 345, 464 })
	-- your arrow: ◀ open / ▶ tucked away (Shape rotates; Shadow stays below it)
	local arrow = new("TextButton", "ArrowBtn", panel, { 354.5 - ORIGIN.X - 17, 338 - ORIGIN.Y - 17, 34, 34 }, { Text = "", AutoButtonColor = false })
	arrow:SetAttribute("Note", "your [Arrow] 2079:337: ◀ tucks the panel away, ▶ brings it back (M26); touch area >= 44 pt (HudMissions)")
	new("UIScale", "Pose", arrow)
	image("Shadow", arrow, { 17 - 25, 17 - 25 + 3.35, 50, 50 }, A.ArrowBlur, { ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.5, Rotation = 180 })
	image("Shape", arrow, { 0, 0, 34, 34 }, A.ArrowShape, { Rotation = 180 })
	-- the row templates (cloned per mission; never shown here)
	local templates = new("Folder", "Templates", host)
	for _, kind in { "Daily", "Weekly" } do
		local r = row(kind)
		r.Visible = false -- (2026-11-13) a Folder does not hide its GUI children
		r.Parent = templates
	end
	-- the switches
	gui:SetAttribute("MissionsSize", 1.25) -- D32 (1 = Figma's 300 x 448)
	gui:SetAttribute("MissionsPhoneSize", 1.75) -- D37: the phone drawer
	gui:SetAttribute("Built", tostring(gui:GetAttribute("Built")) .. " + " .. BUILT)
	gui.Parent = drafts
	local off, count = 0, 0
	for _, x in host:GetDescendants() do
		if x:IsA("GuiObject") then
			count += 1
			if x.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
		end
	end
	return string.format("%d GuiObjects, anchors not 0.5,0.5: %d", count, off)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local made = drafts:FindFirstChild("LobbyScreen_PolishedMissions")
	if made then
		made:Destroy()
	end
	error(err)
end
return "built Drafts.LobbyScreen_PolishedMissions | " .. tostring(err)
