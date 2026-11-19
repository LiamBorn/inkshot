--[[
	template_v3.lua — the LobbyHUDNewPolished runtime template (2026-11-02, lhp-import; reference/lobby_hud_polished/
	build/CONTRACT.md §2, PLAN §5). Run once in Studio Edit through the local server (checksum-first loader).

	Builds StarterGui.UI.Drafts.LobbyScreen_Polished from the checked Figma import Drafts.LobbyScreen_PolishedImport
	(Figma 1256:83 + the page-level Leaderboard 1443:69 and TopBar 1522:1791) plus three parts of the live LobbyScreen
	(Scaler, Screen.Scrim, Screen.SpawnBtn.Keycap). Every part keeps its Figma design box; only the structure changes:
	  * gui: Enabled = false, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn = false, DisplayOrder 0; the
	    live Scaler; attributes Version / Figma / DesignWidth / DesignHeight / Built and the CONTRACT switches.
	  * Screen.Scrim (live copy, ZIndex 0).
	  * Hotbar: section box 583-1339 x 898-1080 (CONTRACT); Plate; Light { Glow, Shadow, Holder { Gloss } } with the
	    WHITE tint art (Holder x ink + the untinted Gloss rebuilds the drawn splat; ink per tab = Light attributes
	    InkLoadout...InkPass); Categories { LoadoutBtn ... PassBtn }; badges full strength (★ D3); an IconShadow
	    (Figma's lit-icon drop shadow) under every tab icon, shown on the lit tab only.
	  * SpawnBtn: Blob.Body ShineMask (white silhouette); the live Keycap (hidden, 50 design px).
	  * Party: Me { Headshot (empty: HudPolished sets your headshot) }, InviteBtn { Plus }.
	  * Players: Slot3 becomes an ordinary dark row; the white "you" bar becomes YouBar (under the rows); every
	    slot Bar and YouBar are stretched pictures (2026-11-03; were 9-slice: they drew low / creased, build/size). Sample state as drawn: you = row 3 (YouBar under Slot3, Slot3.Bar hidden, dark texts).
	  * TopBar: CloseBtn becomes a TextButton "X" (its own background is its hover circle); every Hover and the
	    Tip start hidden (rest), the buttons stay in Figma's OPEN layout.
	Every GuiObject is checked for AnchorPoint 0.5, 0.5. Refuses to overwrite an existing template.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local ART = {
	LightHolder = "rbxassetid://91880491965778", -- white/grey splat (X1): ImageColor3 = the tab's ink
	LightGloss = "rbxassetid://99697612870993", -- the splat's highlights (X2): white, never tinted
	LightGlow = "rbxassetid://132187367138024", -- the blurred glow (X3): white, ImageColor3 = the ink
	SpawnMask = "rbxassetid://80312964130239", -- SPAWN body silhouette (X4), framed like Blob.Body
	RowBar = "rbxassetid://89435490100362", -- the dark row bar (import R29), 542 x 88, stretched
}
-- each tab's ink for the light (fitted to the plan preview's tinted splats: build/import/art/inks.json)
local INKS = {
	Loadout = Color3.fromRGB(20, 176, 255),
	Inventory = Color3.fromRGB(255, 23, 39),
	Shop = Color3.fromRGB(255, 207, 11),
	Gamemodes = Color3.fromRGB(255, 130, 23),
	Pass = Color3.fromRGB(171, 35, 255),
}
local TABS = { "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" }
local TOP_BUTTONS = { "SettingsBtn", "NewsBtn", "DailyRewardsBtn", "CodesBtn", "PlaytimeRewardsBtn" }

local UI = StarterGui:FindFirstChild("UI")
local drafts = UI and UI:FindFirstChild("Drafts")
local import = drafts and drafts:FindFirstChild("LobbyScreen_PolishedImport")
if import == nil then
	return "refused: StarterGui.UI.Drafts.LobbyScreen_PolishedImport is missing"
end
if drafts:FindFirstChild("LobbyScreen_Polished") ~= nil then
	return "refused: Drafts.LobbyScreen_Polished already exists (rename it first)"
end
local live = UI:FindFirstChild("LobbyScreen")
local liveScreen = live and live:FindFirstChild("Screen")
local liveScaler = live and live:FindFirstChild("Scaler")
local liveScrim = liveScreen and liveScreen:FindFirstChild("Scrim")
local liveSpawn = liveScreen and liveScreen:FindFirstChild("SpawnBtn")
local liveKeycap = liveSpawn and liveSpawn:FindFirstChild("Keycap")
if liveScaler == nil or liveScrim == nil or liveKeycap == nil then
	return "refused: the live LobbyScreen lacks Scaler / Screen.Scrim / Screen.SpawnBtn.Keycap"
end

local function stripIds(root: Instance)
	-- copies of live parts: their NCD ids would repeat the live screen's
	for _, item in { root, table.unpack(root:GetDescendants()) } do
		if item:GetAttribute("NCD_Id") ~= nil then
			item:SetAttribute("NCD_Id", nil)
		end
	end
end

local function need(parent: Instance, path: string): Instance
	local node = parent
	for part in string.gmatch(path, "[^%.]+") do
		local child = node:FindFirstChild(part)
		assert(child ~= nil, parent:GetFullName() .. ": missing " .. path)
		node = child
	end
	return node
end

-- design boxes (px at 1920 x 1080, centre-anchored scale layout everywhere)
local screen: Frame
local function box(item: GuiObject): (number, number, number, number) -- centre x, centre y, width, height
	local parent = item.Parent :: GuiObject
	local px, py, pw, ph
	if parent == screen then
		px, py, pw, ph = DW / 2, DH / 2, DW, DH
	else
		px, py, pw, ph = box(parent)
	end
	assert(item.AnchorPoint == Vector2.new(0.5, 0.5), item:GetFullName() .. " is not centre-anchored")
	local w = item.Size.X.Scale * pw + item.Size.X.Offset
	local h = item.Size.Y.Scale * ph + item.Size.Y.Offset
	local cx = px - pw / 2 + item.Position.X.Scale * pw + item.Position.X.Offset
	local cy = py - ph / 2 + item.Position.Y.Scale * ph + item.Position.Y.Offset
	return cx, cy, w, h
end
-- put `item` under `parent` at the design box (cx, cy, w, h)
local function place(item: GuiObject, parent: GuiObject, cx: number, cy: number, w: number, h: number)
	local px, py, pw, ph
	if parent == screen then
		px, py, pw, ph = DW / 2, DH / 2, DW, DH
	else
		px, py, pw, ph = box(parent)
	end
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromScale((cx - (px - pw / 2)) / pw, (cy - (py - ph / 2)) / ph)
	item.Size = UDim2.fromScale(w / pw, h / ph)
	item.Parent = parent
end
-- move `item` under `parent`, keeping its design box (and so its children's)
local function move(item: GuiObject, parent: GuiObject)
	local cx, cy, w, h = box(item)
	place(item, parent, cx, cy, w, h)
end
-- a section's own box changes, its children keep their design boxes
local function rebox(section: GuiObject, cx: number, cy: number, w: number, h: number)
	local kids = {}
	for _, child in section:GetChildren() do
		if child:IsA("GuiObject") then
			kids[child] = { box(child) }
		end
	end
	place(section, section.Parent :: GuiObject, cx, cy, w, h)
	local aspect = section:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect then
		aspect.AspectRatio = w / h
	end
	for child, b in kids do
		place(child, section, b[1], b[2], b[3], b[4])
	end
end
local function frame(name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	return f
end

local recording: string? = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("LobbyHUDNewPolished template")
end)

local ok, result = pcall(function()
	local gui = import:Clone() :: ScreenGui
	gui.Name = "LobbyScreen_Polished"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 0
	for key in gui:GetAttributes() do
		gui:SetAttribute(key, nil)
	end
	gui:SetAttribute("Version", "LobbyHUDNewPolished")
	gui:SetAttribute("Figma", "1256:83 LobbyHUDNewPolished")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › LobbyHUDNewPolished (1256:83) + Leaderboard 1443:69 + TopBar 1522:1791")
	gui:SetAttribute("DesignWidth", DW)
	gui:SetAttribute("DesignHeight", DH)
	gui:SetAttribute("Built", "2026-11-02 template_v3.lua (reference/lobby_hud_polished/build/import)")
	-- switches (PLAN §10 ★ picks + the user's corrections; CONTRACT §1 / §2)
	gui:SetAttribute("CurrencyScale", 0.8)
	gui:SetAttribute("LitRest", "None") -- (2026-11-03, the user) tabs light only on hover / a press; "Loadout" = D1
	gui:SetAttribute("DimTabs", false) -- (2026-11-03, the user) resting tabs full strength; true = Figma 27 % + grey
	gui:SetAttribute("LightInk", "Tab")
	gui:SetAttribute("BadgeDim", false)
	gui:SetAttribute("LabelFont", "Fredoka")
	gui:SetAttribute("StatusStyle", "Figma")
	gui:SetAttribute("PlayersRows", "Top4You")
	gui:SetAttribute("PlayersArrow", "Slide")
	gui:SetAttribute("PhoneLayout", "Touch")
	gui:SetAttribute("TvSafe", 0.9)
	gui:SetAttribute("TvScale", 1.12)
	gui:SetAttribute("Glide", true)
	gui:SetAttribute("FocusStepBack", true)
	gui:SetAttribute("SoonStyle", "Bubble")
	gui:SetAttribute("TopBarRest", "Gear")
	-- (2026-11-03 size pass, build/size/CHANGES.md) the size switches: 1 = the Figma size
	gui:SetAttribute("HotbarSize", 1.25)
	gui:SetAttribute("SpawnSize", 1.25)
	gui:SetAttribute("PartySize", 1.25)
	gui:SetAttribute("PlayersSize", 1.3)
	gui:SetAttribute("TopBarSize", 1.75) -- (2026-11-03, later) the buttons bigger three times (1.25 -> 1.4 -> 1.6 -> 1.75); the list keeps clear
	gui:SetAttribute("StatusSize", 1.25) -- the status line stays (without it, it follows TopBarSize)
	gui:SetAttribute("PlayersTextSize", 1.2) -- (2026-11-03, later) the leaderboard's texts "a little bit bigger"
	gui:SetAttribute("TopBarAlign", "Leaderboard") -- (2026-11-03, evening) the bar's right end in line with the leaderboard's right edge (only x moves)

	-- the standard Scaler, copied from the live screen
	local oldScaler = gui:FindFirstChild("Scaler")
	if oldScaler then
		oldScaler:Destroy()
	end
	local scaler = liveScaler:Clone()
	stripIds(scaler)
	scaler.Parent = gui

	screen = gui:FindFirstChild("Screen") :: Frame
	assert(screen ~= nil, "the import has no Screen")

	-- the scrim under the bottom row (live copy)
	local scrim = liveScrim:Clone()
	stripIds(scrim)
	scrim.ZIndex = 0
	scrim.Parent = screen

	----------------------------------------------------------------------------------------------------- Hotbar
	local hotbar = need(screen, "Hotbar") :: Frame
	rebox(hotbar, 961, 989, 756, 182) -- 583-1339 x 898-1080 (CONTRACT): the raised icon, badges and glow inside
	local plate = need(hotbar, "Plate") :: ImageLabel
	plate.ZIndex = 1
	local loadout = need(hotbar, "LoadoutBtn") :: ImageButton

	-- the lit splat: Light (the Holder's box; HudPolished slides it to the lit tab) under the tab buttons
	local holder = need(loadout, "Holder") :: ImageLabel
	local shadow = need(loadout, "Shadow") :: ImageLabel
	local glow = need(loadout, "Glow") :: ImageLabel
	local hx, hy, hw, hh = box(holder)
	local light = frame("Light", 2)
	place(light, hotbar, hx, hy, hw, hh)
	for k, tab in TABS do
		light:SetAttribute("Ink" .. tab, INKS[tab])
	end
	light:SetAttribute("Note", "HudPolished slides Light to the lit tab and tints Glow / Shadow / Holder with ImageColor3 = Ink<Tab> (★ D2); Holder.Gloss is the splat's white highlights: never tint it, fade it with the Holder")
	move(glow, light)
	move(shadow, light)
	move(holder, light)
	glow.ZIndex, shadow.ZIndex, holder.ZIndex = 1, 2, 3
	glow.Image = ART.LightGlow
	glow.ImageColor3 = INKS.Loadout
	glow.ImageTransparency = 0
	glow:SetAttribute("LayoutDecor", true) -- the glow may overhang the screen (LobbyLayout.spec; set on the live template at the 11-02 swap)
	shadow.Image = ART.LightHolder
	shadow.ImageColor3 = INKS.Loadout
	shadow.ImageTransparency = 0.7
	holder.Image = ART.LightHolder
	holder.ImageColor3 = INKS.Loadout
	holder.ImageTransparency = 0
	local gloss = Instance.new("ImageLabel")
	gloss.Name = "Gloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0.5)
	gloss.Position = UDim2.fromScale(0.5, 0.5)
	gloss.Size = UDim2.fromScale(1, 1)
	gloss.BackgroundTransparency = 1
	gloss.BorderSizePixel = 0
	gloss.Image = ART.LightGloss
	gloss.ScaleType = Enum.ScaleType.Stretch
	gloss.ZIndex = 1
	gloss:SetAttribute("Note", "untinted white highlights of the splat: keep ImageTransparency = the Holder's")
	gloss.Parent = holder

	-- the five tabs in one Categories frame (their own boxes kept)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	local buttons = {}
	for _, tab in TABS do
		local button = need(hotbar, tab .. "Btn") :: ImageButton
		table.insert(buttons, button)
		local cx, cy, w, h = box(button)
		x0, y0 = math.min(x0, cx - w / 2), math.min(y0, cy - h / 2)
		x1, y1 = math.max(x1, cx + w / 2), math.max(y1, cy + h / 2)
	end
	local categories = frame("Categories", 3)
	place(categories, hotbar, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0)
	for z, button in buttons do
		move(button, categories)
		button.ZIndex = z
	end
	for _, tab in TABS do
		local button = need(categories, tab .. "Btn")
		local icon = need(button, "Icon") :: ImageLabel
		-- Figma's lit-icon drop shadow (0 3 r2, 45 %): a black copy 3 px down, shown on the lit tab only
		local iconShadow = button:FindFirstChild("IconShadow") :: ImageLabel?
		if iconShadow == nil then
			iconShadow = icon:Clone()
			iconShadow.Name = "IconShadow"
			iconShadow.ImageColor3 = Color3.new(0, 0, 0)
			iconShadow.ImageTransparency = 1
			local cx, cy, w, h = box(icon)
			place(iconShadow, button, cx, cy + 3, w, h)
		end
		iconShadow.ZIndex = icon.ZIndex - 1
		iconShadow:SetAttribute("LitTransparency", 0.55)
		iconShadow:SetAttribute("Note", "Figma's lit-icon shadow: ImageTransparency 0.55 on the lit tab, 1 on dim tabs")
		-- ★ D3: badges at full strength on every tab
		local badge = need(button, "Badge")
		local dot = need(badge, "Dot") :: Frame
		dot.BackgroundTransparency = 0
		local dotStroke = dot:FindFirstChildOfClass("UIStroke")
		if dotStroke then
			dotStroke.Transparency = 0
		end
		local count = need(badge, "Count") :: TextLabel
		count.TextTransparency = 0
		local countStroke = count:FindFirstChildOfClass("UIStroke")
		if countStroke then
			countStroke.Transparency = 0
		end
		local title = need(button, "Title") :: TextLabel
		title:SetAttribute("Note", "FredokaOne 18 (★ D4); #E8F4FF lit, #6C6D73 dim")
	end

	----------------------------------------------------------------------------------------------------- SPAWN
	local spawn = need(screen, "SpawnBtn") :: ImageButton
	local body = need(spawn, "Blob.Body") :: ImageLabel
	body:SetAttribute("ShineMask", ART.SpawnMask)
	local cap = liveKeycap:Clone()
	stripIds(cap)
	local liveW, liveH = liveSpawn.Size.X.Scale * DW, liveSpawn.Size.Y.Scale * DH
	local newW, newH = spawn.Size.X.Scale * DW, spawn.Size.Y.Scale * DH
	cap.Size = UDim2.fromScale(liveKeycap.Size.X.Scale * liveW / newW, liveKeycap.Size.Y.Scale * liveH / newH)
	cap.Position = liveKeycap.Position
	cap.Visible = false
	cap.ZIndex = 10
	cap:SetAttribute("Note", "no key cap on SPAWN at rest (F / pad X still work); kept from the live screen, 50 design px")
	cap.Parent = spawn

	----------------------------------------------------------------------------------------------------- Party
	local headshot = need(screen, "Party.Me.Headshot") :: ImageLabel
	headshot:SetAttribute("SampleImage", headshot.Image)
	headshot.Image = ""
	headshot.ScaleType = Enum.ScaleType.Crop
	headshot:SetAttribute("Note", "HudPolished sets your headshot (rbxthumb AvatarHeadShot); SampleImage = the Figma sample")

	----------------------------------------------------------------------------------------------------- Players
	local players = need(screen, "Players") :: Frame
	local slot2 = need(players, "Slot2") :: Frame
	local slot3 = need(players, "Slot3") :: Frame
	local youArt = need(slot3, "Bar") :: ImageLabel
	-- the white "you" bar leaves the row: YouBar, under every row
	youArt.Name = "YouBar"
	move(youArt, players)
	youArt.ZIndex = 0
	-- (2026-11-03 size pass, build/size) a plain stretched picture: HudCorner scales it evenly; as a 9-slice it drew ~4 px
	-- low (no top / bottom slice) or creased its slanted end (sliced top and bottom)
	youArt.ScaleType = Enum.ScaleType.Stretch
	youArt.SliceCenter = Rect.new(32, 30, 666, 62)
	youArt.SliceScale = 0.5
	youArt:SetAttribute("SliceHeight", 92)
	youArt:SetAttribute("Note", "the white you bar (334 x 36 design px + its shadow), a stretched picture scaled evenly by HudCorner; sits under your row")
	-- Slot3 becomes an ordinary dark row: Slot2's shape 43 px lower
	local s2x, s2y, s2w, s2h = box(slot2)
	rebox(slot3, s2x, s2y + 43, s2w, s2h)
	local bar2 = need(slot2, "Bar") :: ImageLabel
	local b2x, b2y, b2w, b2h = box(bar2)
	local bar3 = bar2:Clone()
	place(bar3, slot3, b2x, b2y + 43, b2w, b2h)
	bar3.ZIndex = 1
	for i = 1, 5 do
		local bar = need(players, "Slot" .. i .. ".Bar") :: ImageLabel
		bar.Image = ART.RowBar
		bar.ScaleType = Enum.ScaleType.Stretch -- (2026-11-03) as YouBar above (build/size/CHANGES.md)
		bar.SliceCenter = Rect.new(32, 30, 522, 58)
		bar.SliceScale = 0.5
		bar:SetAttribute("SliceHeight", 88)
		bar:SetAttribute("Note", "dark row bar, a stretched picture scaled evenly by HudCorner")
	end
	-- sample state as drawn: you = row 3
	bar3.Visible = false
	players:SetAttribute("YouSlot", 3)
	players:SetAttribute("YouText", Color3.fromRGB(20, 20, 24))
	players:SetAttribute("RowText", Color3.fromRGB(255, 255, 255))
	players:SetAttribute("Note", "sample state as drawn: you = Slot3 (YouBar under it, Slot3.Bar hidden, YouText texts); HudCorner owns this state")

	----------------------------------------------------------------------------------------------------- TopBar
	local topBar = need(screen, "TopBar") :: Frame
	-- CloseBtn: a TextButton "X" whose own background is its hover circle (a child would cover the text)
	local oldClose = need(topBar, "CloseBtn") :: ImageButton
	local label = need(oldClose, "Label") :: TextLabel
	local close = Instance.new("TextButton")
	close.Name = "CloseBtn"
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = oldClose.Position
	close.Size = oldClose.Size
	close.ZIndex = oldClose.ZIndex
	close.Visible = oldClose.Visible
	close.AutoButtonColor = false
	close.BorderSizePixel = 0
	close.BackgroundColor3 = Color3.fromRGB(201, 201, 201)
	close.BackgroundTransparency = 1
	close.Text = "X"
	close.FontFace = label.FontFace
	close.TextColor3 = label.TextColor3
	close.TextTransparency = label.TextTransparency
	close.TextScaled = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = close
	local pad = Instance.new("UIPadding") -- Fredoka 20 (TextSize 23.1) in the 30 px circle
	pad.PaddingTop = UDim.new((30 - 23.1) / 2 / 30, 0)
	pad.PaddingBottom = UDim.new((30 - 23.1) / 2 / 30, 0)
	pad.Parent = close
	close:SetAttribute("FitLine", true)
	close:SetAttribute("HoverTransparency", 0.25)
	close:SetAttribute("Note", "X closes the bar; its background is the hover circle (#C9C9C9: transparency 1 at rest, 0.25 hovered); hover says See less")
	oldClose:Destroy()
	close.Parent = topBar
	for _, name in TOP_BUTTONS do
		local button = need(topBar, name)
		local hover = need(button, "Hover") :: Frame
		hover.Visible = false
		hover:SetAttribute("HoverTransparency", 0.25)
	end
	local tip = need(topBar, "Tip") :: Frame
	tip.Visible = false
	tip:SetAttribute("Note", "the one name pill: HudCorner centres it under the hovered button (Settings, News, Daily Rewards, Codes, Playtime Rewards, See more / See less) and sizes Pill to the Label")
	topBar:SetAttribute("Note", "Figma's OPEN layout (buttons 32 px apart, centre line y 46); at rest only the gear shows, in the X slot, in a 34 px pill (TopBarRest = Gear)")

	----------------------------------------------------------------------------------------------------- checks
	local off, counts = {}, {}
	for _, item in gui:GetDescendants() do
		counts[item.ClassName] = (counts[item.ClassName] or 0) + 1
		if item:IsA("GuiObject") and (item.AnchorPoint.X ~= 0.5 or item.AnchorPoint.Y ~= 0.5) then
			table.insert(off, item:GetFullName())
		end
		if item.Name == "Name" then
			error("a part is named Name: " .. item:GetFullName())
		end
	end
	gui.Parent = drafts
	local summary = {}
	for class, n in counts do
		table.insert(summary, class .. "=" .. n)
	end
	table.sort(summary)
	return string.format(
		"built %s: %d descendants (%s) | anchors not 0.5,0.5: %d%s",
		gui:GetFullName(),
		#gui:GetDescendants(),
		table.concat(summary, ", "),
		#off,
		if #off > 0 then " (" .. table.concat(off, "; ") .. ")" else ""
	)
end)

if recording ~= nil then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end)
end
if not ok then
	return "FAILED: " .. tostring(result)
end
return result
