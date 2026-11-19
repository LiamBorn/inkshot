--!nocheck
-- FinalInventory PAGES runtime template: StarterGui.UI.Drafts.InventoryScreen_Pages (inv2-import, 2026-11-11).
-- CONTRACT reference/final_inventory_v2/build/CONTRACT.md §3: one ScreenGui (Enabled = false) holding the Frame `Pages`;
-- the lead moves `Pages` into the live StarterGui.UI.InventoryScreen at the swap (Look = "Pages", rollback Look = "Final").
-- Design px = the Figma frame FInalInventory 1606:1144 (the 1920 x 1080 board from its Base Color corner), converted to
-- Scale; AnchorPoint 0.5, 0.5 on every GuiObject. The live `InventoryScreen.Final` parts whose Figma is unchanged are
-- CLONED with their uploaded pictures (Background + Pattern, Left / BackBtn, Right / Coins + Gems, the whole Popup,
-- FlyLayer, FocusRing, Empty.ShopBtn); the rest is new (Wells, Band, Pager, Templates.Card / Well, Popup.ArtView /
-- Rarity / InspectBtn / EquipBtn, Empty). Pictures: reference/final_inventory_v2/build/import/README.md §2.
-- Refuses to overwrite: rename an old copy first. Run in Studio Edit mode (staged ModuleScript + loadstring).

local DW, DH = 1920, 1080
local A = {
	Splat = "rbxassetid://130896131250780", -- the Map Voting voter splat c0c1118a, white, 384 px (shared upload)
	Well = "rbxassetid://140570978454955", -- kit/well_white.png: the Empty Slot silhouette, white, full alpha, 194.4 x 241.2
	Pill = "rbxassetid://136011501296242", -- import R40: the Page Count pill, white (tint #F4B4B4), 189 x 79 with a 1 px margin
	Koi = "rbxassetid://84947905280829", -- InventoryModel.CrateIcons.KoiCrate (the sample card's picture)
}
-- the plan's 2x exports (reference/final_inventory_v2/preview/art/inv): 480 x 580 = 240 x 290 board px at (-20, -20)
local BODY = {
	Common = "rbxassetid://138281118978481",
	Uncommon = "rbxassetid://85974871726522",
	Rare = "rbxassetid://133181840500495",
	Epic = "rbxassetid://125384781719541",
	Legendary = "rbxassetid://104681376277833",
}
local SEL = {
	Common = "rbxassetid://112767452275961",
	Uncommon = "rbxassetid://123523757835475",
	Rare = "rbxassetid://114832671317945",
	Epic = "rbxassetid://72707169504241",
	Legendary = "rbxassetid://86654568081276",
}
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local C = {
	White = Color3.new(1, 1, 1),
	Black = Color3.new(0, 0, 0),
	Green = Color3.fromHex("49F365"),
	Blue = Color3.fromHex("5AB2FF"),
	Sub = Color3.fromHex("CFCFCF"),
	Pager = Color3.fromHex("F4B4B4"),
	PagerText = Color3.fromHex("7A3A3A"),
	Legendary = Color3.fromHex("F58F01"),
	EmptySub = Color3.fromHex("FFE3E3"),
	GlyphBg = Color3.fromHex("3A3F4B"),
}
local PAGER_T = 0.65 -- the Figma Pager group's 35 %, written per part (CONTRACT §3)

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI is missing")
local DRAFTS = UI:FindFirstChild("Drafts")
assert(DRAFTS, "StarterGui.UI.Drafts is missing")
assert(DRAFTS:FindFirstChild("InventoryScreen_Pages") == nil, "Drafts.InventoryScreen_Pages already exists (rename it first)")
for _, id in { A.Well, A.Pill, BODY.Common, SEL.Legendary } do
	assert(not id:find("__"), "asset id placeholder not filled: " .. id)
end

local function need(parent, name)
	local c = parent:FindFirstChild(name)
	assert(c, parent:GetFullName() .. "." .. name .. " is missing")
	return c
end
local LIVE = need(UI, "InventoryScreen")
local FINAL = need(LIVE, "Final")
local FB = need(FINAL, "Board")
local FPOP = need(FB, "Popup")

-- a parent record: { inst, w, h, z }  (w, h = its design size; children are placed in it in design px)
local function rec(inst, w, h, z)
	return { inst = inst, w = w, h = h, z = z or 0 }
end

local function place(inst, parent, x, y, w, h, rot)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2) / parent.w, (y + h / 2) / parent.h)
	inst.Size = UDim2.fromScale(w / parent.w, h / parent.h)
	inst.Rotation = rot or 0
	parent.z += 1
	inst.ZIndex = parent.z
	inst.Parent = parent.inst
	return inst
end

local function frame(parent, name, x, y, w, h, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props or {} do
		if k ~= "Rotation" then
			f[k] = v
		end
	end
	place(f, parent, x, y, w, h, props and props.Rotation)
	return f
end

local function image(parent, name, x, y, w, h, asset, props)
	local im = Instance.new("ImageLabel")
	im.Name = name
	im.BackgroundTransparency = 1
	im.BorderSizePixel = 0
	im.Image = asset or ""
	im.ScaleType = Enum.ScaleType.Stretch
	for k, v in props or {} do
		if k ~= "Rotation" then
			im[k] = v
		end
	end
	place(im, parent, x, y, w, h, props and props.Rotation)
	return im
end

local function button(parent, name, x, y, w, h)
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Image = ""
	b.AutoButtonColor = false
	place(b, parent, x, y, w, h)
	local pose = Instance.new("UIScale")
	pose.Name = "Pose"
	pose.Parent = b
	return b
end

-- one line of FredokaOne (TextScaled + FitLine: the box height is the text size = 1.155 x the Figma px)
local function text(parent, name, x, y, w, h, str, props)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	t.TextScaled = true
	t.Text = str
	t.TextColor3 = C.White
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	t:SetAttribute("FitLine", true)
	for k, v in props or {} do
		if k ~= "Rotation" then
			t[k] = v
		end
	end
	place(t, parent, x, y, w, h, props and props.Rotation)
	return t
end

-- the shared white voter splat at its Figma rect (centre cx, cy; Roblox Rotation; Figma FILLs it: ScaleType Crop)
local function splat(parent, name, cx, cy, w, h, rot, color, visible)
	return image(parent, name, cx - w / 2, cy - h / 2, w, h, A.Splat, {
		ImageColor3 = color,
		ScaleType = Enum.ScaleType.Crop,
		Rotation = rot,
		Visible = visible,
	})
end

local function aspect(inst)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = DW / DH
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = inst
	return a
end

local function corner(inst, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = inst
	return c
end

-- a clone of a live Final part into a parent record (same design size, so its Scale box stays right)
local function cloneInto(src, parent, name)
	local c = src:Clone()
	if name then
		c.Name = name
	end
	parent.z += 1
	if c:IsA("GuiObject") then
		c.ZIndex = parent.z
	end
	c.Parent = parent.inst
	return c
end

-- move an existing part to a design box inside its parent record (keeps its ZIndex)
local function reBox(inst, parent, x, y, w, h)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2) / parent.w, (y + h / 2) / parent.h)
	inst.Size = UDim2.fromScale(w / parent.w, h / parent.h)
end

-- ------------------------------------------------------------------------------------------------ the ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "InventoryScreen_Pages"
gui.Enabled = false
gui.DisplayOrder = 0 -- as the live InventoryScreen (ScreenPolicy gives it 42 at run time)
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ClipToDeviceSafeArea = true
pcall(function()
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension
end)
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Figma", "1606:1144 FInalInventory")
gui:SetAttribute("Version", "InventoryPages")
gui:SetAttribute("Note", "Runtime template for the Pages inventory look (inv2-import 2026-11-11): reference/final_inventory_v2/build/import/README.md. The lead moves `Pages` into UI.InventoryScreen at the swap (Look = \"Pages\").")

local pages = Instance.new("Frame")
pages.Name = "Pages"
pages.BackgroundTransparency = 1
pages.BorderSizePixel = 0
pages.AnchorPoint = Vector2.new(0.5, 0.5)
pages.Position = UDim2.fromScale(0.5, 0.5)
pages.Size = UDim2.fromScale(1, 1)
pages.Visible = false -- the binder shows it
pages.ZIndex = 4
pages:SetAttribute("Version", "InventoryPages")
pages:SetAttribute("Figma", "1606:1144 FInalInventory")
pages:SetAttribute("DesignWidth", DW)
pages:SetAttribute("DesignHeight", DH)
pages.Parent = gui

-- Background: Final's (Base Color #FF5C5C + Pattern, Crop: the whole screen at any aspect)
local bg = need(FINAL, "Background"):Clone()
bg.ZIndex = 1
bg.Parent = pages

-- Board: the 1920 x 1080 frame, centred, aspect-locked (the --board scaling)
local boardInst = Instance.new("Frame")
boardInst.Name = "Board"
boardInst.BackgroundTransparency = 1
boardInst.BorderSizePixel = 0
boardInst.AnchorPoint = Vector2.new(0.5, 0.5)
boardInst.Position = UDim2.fromScale(0.5, 0.5)
boardInst.Size = UDim2.fromScale(1, 1)
boardInst.ZIndex = 2
aspect(boardInst)
boardInst.Parent = pages
local B = rec(boardInst, DW, DH)

-- Wells + Band: the strip's box (x 360-1560, y 100-960); the binder clones Templates.Well / Card into them per slot.
-- No hard clip: cards fade by their centre x (PLAN §5, the preview's fade 360 -> 470 / 1450 -> 1560).
local wells = frame(B, "Wells", 360, 100, 1200, 860)
wells:SetAttribute("SlotOrigin", Vector2.new(79.4, 48)) -- slot 1's top-left inside the box (board 439.4, 148)
wells:SetAttribute("SlotStep", Vector2.new(211.68, 274.32)) -- the Figma grid: 5 x 3, 211.68 / 274.32 px apart
local band = frame(B, "Band", 360, 100, 1200, 860, { ClipsDescendants = false })
band:SetAttribute("SlotOrigin", Vector2.new(79.4, 48))
band:SetAttribute("SlotStep", Vector2.new(211.68, 274.32))
band:SetAttribute("Pitch", 1200) -- page p sits rel(p) x 1200 px to the right
band:SetAttribute("Fade", Vector3.new(360, 470, 1450)) -- + 1560: card-centre x fades (board px); see InventoryLayout.pages

-- Pager: the Figma Pager group 1972:98 (785, 972, 350 x 76.16), its 35 % written per part (Image / Background / Text 0.65)
local pager = frame(B, "Pager", 785, 972, 350, 76.16)
local PG = rec(pager, 350, 76.16)
local function arrow(name, x, splatRot, labelRot, glyphText, glyphX)
	local b = button(PG, name, x, 0, 75, 76)
	local AR = rec(b, 75, 76)
	-- the click splat (hidden; on click only): Figma 2001:349, 94.15 x 92.29 centred 4 px above the square's centre
	splat(AR, "Splat", 37.5, 34, 94.146, 92.287, splatRot, C.Pager, false)
	frame(AR, "Box", 0, 0, 75, 76, { BackgroundTransparency = PAGER_T, BackgroundColor3 = C.Pager })
	text(AR, "Label", 0, 38 - 23.1, 75, 46.2, ">", { TextColor3 = C.PagerText, TextTransparency = PAGER_T, Rotation = labelRot })
	-- console only: the bumper glyph beside the arrow (the preview's 64 x 40 dark pill, 14 px out, 18 px down)
	local g = text(AR, "Glyph", glyphX, 18, 64, 40, glyphText, { BackgroundTransparency = 0, BackgroundColor3 = C.GlyphBg, Visible = false })
	g:SetAttribute("FitLine", nil)
	corner(g, 12)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.26, 0)
	pad.PaddingBottom = UDim.new(0.26, 0)
	pad.Parent = g
	return b
end
arrow("PrevBtn", 0, 14, 180, "LB", -78)
local count = frame(PG, "Count", 81.35, 0, 186.94, 76.16)
local CO = rec(count, 186.94, 76.16)
image(CO, "Pill", -0.95, -1, 189, 79, A.Pill, { ImageColor3 = C.Pager, ImageTransparency = PAGER_T })
local clip = frame(CO, "Clip", 0, 0, 186.94, 76.16, { ClipsDescendants = true })
local CL = rec(clip, 186.94, 76.16)
text(CL, "LabelA", 0, 38.08 - 23.1, 186.94, 46.2, "1/3", { TextColor3 = C.PagerText, TextTransparency = PAGER_T })
text(CL, "LabelB", 0, 38.08 - 23.1, 186.94, 46.2, "", { TextColor3 = C.PagerText, TextTransparency = 1 })
arrow("NextBtn", 275, -14, 0, "RB", 89)

-- Left / Right: Final's BACK and coin / gem bars (the Figma is unchanged)
cloneInto(need(FB, "Left"), B)
cloneInto(need(FB, "Right"), B)

-- Popup: Final's whole pop-up (Pose, Flash, Box, CloseBtn, Title, Art, Owned, Desc, List, ContentsBtn, Open1-3, Notice)
local popup = cloneInto(FPOP, B)
popup.Visible = false
local PU = rec(popup, 704, 376.16, 0)
-- CONTENTS was removed by the user (11-11): hidden, used only when InventoryMotion.Pages.Contents = true
local contents = need(popup, "ContentsBtn")
contents.Visible = false
need(popup, "List").Visible = false
-- the amounts as the Figma draws them now: centred on Box x 304, 24 px apart (x1 at board 823.5)
for j, x in { 167.5, 266.5, 365.5 } do
	local o = need(popup, "Open" .. j)
	reBox(o, PU, x, 297.48, 75, 50)
	need(o, "Label").Text = ({ "x1", "x5", "x7" })[j]
end
-- ArtView: a holder for a skin's ViewportFrame / a title's TitleRender, on the Art box. The preview draws a skin at
-- (-80, -2, 308 x 106) and a title at (-70, 0, 288 x 96) from this box's top-left (attributes, design px).
local art = need(popup, "Art")
local artView = Instance.new("Frame")
artView.Name = "ArtView"
artView.BackgroundTransparency = 1
artView.BorderSizePixel = 0
reBox(artView, PU, 253, 141, 147.84, 144.96)
artView.ZIndex = art.ZIndex
artView:SetAttribute("SkinBox", Rect.new(-80, -2, 228, 104))
artView:SetAttribute("TitleBox", Rect.new(-70, 0, 218, 96))
artView.Parent = popup
-- Rarity: the skin / title state's line (Figma 2001:338: Fredoka 27, the rarity's colour, centred on board x 983.5)
local rarity = Instance.new("TextLabel")
rarity.Name = "Rarity"
rarity.BackgroundTransparency = 1
rarity.BorderSizePixel = 0
rarity.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
rarity.TextScaled = true
rarity.Text = "Legendary · Ink Burst Rifle"
rarity.TextColor3 = C.Legendary
rarity:SetAttribute("FitLine", true)
reBox(rarity, PU, 327.5 - 190, 261.5 - 15.6, 380, 31.2)
rarity.ZIndex = need(popup, "Owned").ZIndex
rarity.Visible = false
rarity.Parent = popup
-- INSPECT / EQUIP: CONTENTS' button (Art = the 159 x 50 shape + shadow, Texture = the bold halftone, Splat at the LEFT
-- end, Label) recoloured; Figma 2001:326 / 2001:332 at board (769, 624.5) / (992, 624.5) = Box x 113 / 336
local function popButton(name, x, label, color)
	local b = contents:Clone()
	b.Name = name
	reBox(b, PU, x, 297.48, 159, 50)
	b.Visible = false
	need(b, "Art").ImageColor3 = color
	need(b, "Splat").ImageColor3 = color
	need(b, "Splat").Visible = false
	need(b, "Texture").ImageTransparency = 1
	need(b, "Label").Text = label
	b.Parent = popup
	return b
end
popButton("InspectBtn", 113, "INSPECT", C.Blue)
popButton("EquipBtn", 336, "EQUIP", C.Green)

-- Empty: the hidden "Empty (state)" 1643:49 (775.5, 457.75, 415 x 115): one line + SHOP, NO title (the user, 11-11)
local empty = frame(B, "Empty", 775.5, 457.75, 415, 115, { Visible = false })
local EM = rec(empty, 415, 115)
text(EM, "Sub", 207.5 - 221.95, 14.5 - 13.85, 443.9, 27.7, "Open crates and play Missions to fill it", { TextColor3 = C.EmptySub })
local shop = cloneInto(need(need(FB, "Empty"), "ShopBtn"), EM)
reBox(shop, EM, 108.13, 52.5, 198.75, 62.5)

-- FlyLayer (ink droplets, above everything) + FocusRing (the pad ring): Final's
cloneInto(need(FB, "FlyLayer"), B)
cloneInto(need(FB, "FocusRing"), B)

-- ------------------------------------------------------------------------------------------------ Templates
local templates = Instance.new("Frame")
templates.Name = "Templates"
templates.BackgroundTransparency = 1
templates.BorderSizePixel = 0
templates.AnchorPoint = Vector2.new(0.5, 0.5)
templates.Position = UDim2.fromScale(0.5, 0.5)
templates.Size = UDim2.fromScale(1, 1)
templates.Visible = false
templates.ZIndex = 3
aspect(templates) -- 16:9 like the Board, so the templates' Scale boxes are board-sized
templates.Parent = pages
local T = rec(templates, DW, DH)

-- Card: the plate box 194.4 x 241.2 (slot 1's top-left at board 439.4, 148); the sample is the Legendary Koi Crate
local card = button(T, "Card", 439.4, 148, 194.4, 241.2)
for _, r in RARITIES do
	card:SetAttribute("Body_" .. r, BODY[r])
end
for _, r in RARITIES do
	card:SetAttribute("Sel_" .. r, SEL[r])
end
local CD = rec(card, 194.4, 241.2)
image(CD, "Body", -20, -20, 240, 290, BODY.Legendary)
local sel = image(CD, "SelectedArt", -20, -20, 240, 290, SEL.Legendary, { ImageTransparency = 1 }) -- not "Selected": GuiObject.Selected is a property
local selPose = Instance.new("UIScale")
selPose.Name = "SelPose"
selPose.Scale = 1
selPose.Parent = sel
frame(CD, "Shine", 5.3, 5.3, 183.8, 230.6, { ClipsDescendants = true }) -- UI.CardShine mounts its band here
image(CD, "Item", 43.92, 69.12, 106.44, 104.37, A.Koi, { ScaleType = Enum.ScaleType.Fit })
frame(CD, "ItemWide", 10, 72, 174.4, 100) -- a skin's ViewportFrame / a title's TitleRender
text(CD, "ItemName", 9, 191.2 - 8.55, 176.4, 17.1, "Koi Crate")
text(CD, "Subtitle", 9, 206.7 - 6.3, 176.4, 12.6, "Weapon Skin Crate", { TextColor3 = C.Sub })
-- Count: centred on the plate's corner (Figma: the splat's centre is the plate's top-left + (2.88, 2.88))
local cnt = frame(CD, "Count", 2.88 - 40, 2.88 - 40, 80, 80)
local CT = rec(cnt, 80, 80)
splat(CT, "Splat", 40, 40, 62.764, 61.525, -10.41, C.Green, true) -- Figma 62.76 x 61.53 at 10.407 deg (its rotated box is 72 x 72)
local cclip = frame(CT, "Clip", 0, 24, 80, 32, { ClipsDescendants = true })
local CC = rec(cclip, 80, 32)
text(CC, "LabelA", 0, 16 - 12.45, 80, 24.9, "x7")
text(CC, "LabelB", 0, 16 - 12.45, 80, 24.9, "", { TextTransparency = 1 })

-- Well: the Empty Slot silhouette, black at 16 % (194.4 x 241.2)
image(T, "Well", 439.4, 148, 194.4, 241.2, A.Well, { ImageColor3 = C.Black, ImageTransparency = 0.84 })

-- ------------------------------------------------------------------------------------------------ place + checks
local CHS = game:GetService("ChangeHistoryService")
local recording = CHS:TryBeginRecording("FinalInventory Pages template")
local placed, why = pcall(function()
	gui.Parent = DRAFTS
end)
if recording then
	CHS:FinishRecording(recording, if placed then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not placed then
	gui:Destroy()
	error("template not placed: " .. tostring(why))
end
local counts, off, named, noImage = {}, {}, {}, {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
	if d.Name == "Name" or d.Name == "Parent" or d.Name == "Size" then
		table.insert(named, d:GetFullName())
	end
	if d:IsA("ImageLabel") and d.Image == "" then
		table.insert(noImage, d:GetFullName())
	end
end
local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. " | anchors not 0.5,0.5: " .. #off
	.. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
	.. " | property-named children: " .. #named .. " | ImageLabels without image: " .. #noImage
	.. (if #noImage > 0 then " (" .. table.concat(noImage, ", ", 1, math.min(#noImage, 5)) .. ")" else "")
