-- template_live.lua — WEAPONS (Weapon Loadout) build, 2026-11-17; record reference/weapon_loadout_plan/build/CHANGES.md.
-- Builds StarterGui.UI.Drafts.WeaponsScreen_LoadoutLive (the runtime template the WeaponsScreenLoadout binder binds) from
-- the raw Figma import Drafts.WeaponsScreen_Loadout (NewInkShot 2214:919; kept as imported). Edit mode, run once.
-- Adds: Screen.Scrim, Board.Stage (the 3-D gun), Board.Templates.Row (Rest / Sel / Check from Figma Row2 / Row1),
-- List.Rows as a ScrollingFrame, per slot Rest / Sel / Pic / RestStrip / SelStrip, the mastery ArcHolder (two half rings +
-- TipHolder), FavoriteBtn.Fill, Bar Soon bubbles, Board.Toast. Every GuiObject: AnchorPoint 0.5, 0.5, Scale only.
local Drafts = game.StarterGui.UI.Drafts
local raw = Drafts:FindFirstChild("WeaponsScreen_Loadout")
assert(raw, "Drafts.WeaponsScreen_Loadout (the raw import) is missing")
assert(Drafts:FindFirstChild("WeaponsScreen_LoadoutLive") == nil, "Drafts.WeaponsScreen_LoadoutLive already exists")
local X1 = "rbxassetid://130147832777293" -- the mastery ring's right half, white (cut from Figma's Track)
local X2 = "rbxassetid://82379126899390" -- the filled FAVORITE star, white (your star outline, filled)
local LUCKY = Font.fromEnum(Enum.Font.LuckiestGuy)

local gui = raw:Clone()
gui.Name = "WeaponsScreen_LoadoutLive"
local screen = gui.Screen
local board = screen.Board
local BOARD = { x = 0, y = 0, w = 1920, h = 1080 }

local function box(inst)
	if inst == board then
		return BOARD
	end
	local p = box(inst.Parent)
	local w, h = inst.Size.X.Scale * p.w, inst.Size.Y.Scale * p.h
	return { x = p.x + inst.Position.X.Scale * p.w - w / 2, y = p.y + inst.Position.Y.Scale * p.h - h / 2, w = w, h = h }
end
local function place(inst, b, parent)
	local p = box(parent)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((b.x + b.w / 2 - p.x) / p.w, (b.y + b.h / 2 - p.y) / p.h)
	inst.Size = UDim2.fromScale(b.w / p.w, b.h / p.h)
end
local function move(inst, parent, b)
	b = b or box(inst)
	inst.Parent = parent
	place(inst, b, parent)
	return inst
end
local function frame(name, parent, b, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	place(f, b, parent)
	for k, v in props or {} do
		f[k] = v
	end
	return f
end
local function shift(b, dx, dy, sx, sy, from, to)
	-- b in the `from` box, mapped into the `to` box (scaled by to / from)
	sx = sx or (to.w / from.w)
	sy = sy or (to.h / from.h)
	return { x = to.x + (b.x - from.x) * sx + dx, y = to.y + (b.y - from.y) * sy + dy, w = b.w * sx, h = b.h * sy }
end
local function shadowOn(inst, y, alpha)
	local s = Instance.new("UIShadow")
	s.Offset = UDim2.fromOffset(0, y)
	s.BlurRadius = UDim.new(0, 0)
	s.Spread = UDim2.fromOffset(0, 0)
	s.Color = Color3.new(0, 0, 0)
	s.Transparency = 1 - alpha
	s.ZIndex = -1
	s:SetAttribute("BaseOffset", Vector2.new(0, y))
	s:SetAttribute("BaseBlur", 0)
	s:SetAttribute("BaseSpread", 0)
	s.Parent = inst
end
local function label(name, parent, b, text, color)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = LUCKY
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t:SetAttribute("FitLine", true)
	t.Parent = parent
	place(t, b, parent)
	return t
end

-- 1. the world behind: a scrim over the blurred lobby (the binder adds Lighting.WeaponsBlur), under the board
local scrim = Instance.new("Frame")
scrim.Name = "Scrim"
scrim.AnchorPoint = Vector2.new(0.5, 0.5)
scrim.Position = UDim2.fromScale(0.5, 0.5)
scrim.Size = UDim2.fromScale(1, 1) -- PLAN §3 (was 2 x 2 for the notches: LobbyLayout's audit counts it as off screen; 1 x 1 since 2026-11-17)
scrim.BackgroundColor3 = Color3.fromHex("06061A")
scrim.BackgroundTransparency = 0.78
scrim.BorderSizePixel = 0
scrim.ZIndex = 0
scrim.Parent = screen
board.ZIndex = 1

-- 2. the 3-D gun (LoadoutStage), under every section (Figma's preview-only Weapon Model box)
frame("Stage", board, { x = 632, y = 358, w = 660, h = 380 }, { ZIndex = 0 })

-- 3. slots: each gets both looks: Rest (Figma Slot2's tile + strip) and Sel (Slot1's slanted gold card + strip), and Pic
local slots = board.Slots
local TILE = {
	{ x = 47.2, y = 208.3, w = 117.8, h = 112.1 },
	{ x = 174, y = 211.2, w = 111, h = 112 },
	{ x = 296, y = 211.2, w = 113, h = 112 },
}
local s1, s2 = slots.Slot1, slots.Slot2
-- (s1.Selected would be the ImageButton's own Selected property: look the child up by name)
local s1Outline = s1:FindFirstChild("Selected")
local selSrc = { Outline = box(s1Outline), Tile = box(s1.Tile), Strip = box(s1.Strip) }
local restSrc = { Tile = box(s2.Tile), Strip = box(s2.Strip) }
local protoSel = { Outline = s1Outline:Clone(), Tile = s1.Tile:Clone(), Strip = s1.Strip:Clone() }
local protoRest = { Tile = s2.Tile:Clone(), Strip = s2.Strip:Clone() }
for i = 1, 3 do
	local slot = slots["Slot" .. i]
	local t = TILE[i]
	local sb = box(slot)
	for _, c in slot:GetChildren() do
		if c.Name == "Selected" or c.Name == "Tile" or c.Name == "Strip" then
			c:Destroy()
		end
	end
	local rest = frame("Rest", slot, sb, { ZIndex = 1 })
	local sel = frame("Sel", slot, sb, { ZIndex = 1, Visible = i == 1 })
	local restStrip = frame("RestStrip", slot, sb, { ZIndex = 3, Visible = i ~= 1 })
	local selStrip = frame("SelStrip", slot, sb, { ZIndex = 3, Visible = i == 1 })
	rest.Visible = i ~= 1
	local function add(proto, src, from, parent, z, name)
		local c = proto:Clone()
		c.Name = name
		c.ZIndex = z
		c.Parent = parent
		place(c, shift(src, 0, 0, nil, nil, from, t), parent)
	end
	add(protoRest.Tile, restSrc.Tile, TILE[2], rest, 1, "Tile")
	add(protoRest.Strip, restSrc.Strip, TILE[2], restStrip, 1, "Strip")
	add(protoSel.Outline, selSrc.Outline, TILE[1], sel, 1, "Outline")
	add(protoSel.Tile, selSrc.Tile, TILE[1], sel, 2, "Tile")
	add(protoSel.Strip, selSrc.Strip, TILE[1], selStrip, 1, "Strip")
	local clip = slot.Clip
	clip.Name = "Pic"
	clip.ZIndex = 2
	clip.ClipsDescendants = true
	move(clip, slot, { x = t.x, y = t.y, w = t.w, h = t.h - 12 })
	local static = clip.Picture
	static.Name = "Static"
	static.Visible = false
	static.Position = UDim2.fromScale(0.5, 0.5)
	static.Size = UDim2.fromScale(1, 1)
	static.ScaleType = Enum.ScaleType.Fit
	slot:SetAttribute("Tile", Vector2.new(t.w, t.h))
end

-- 4. rows: one Row template (Rest from Figma Row2 shifted up a pitch, Sel + Check from Row1); List.Rows becomes a ScrollingFrame
local list = board.List
local rowsOld = list.Rows
local row1, row2 = rowsOld.Row1, rowsOld.Row2
local PITCH, TOP0 = 99.85, 455.55
local slotBox = { x = 72.15, y = TOP0, w = 332.1, h = 74.9 }
local templates = frame("Templates", board, BOARD, { Visible = false, ZIndex = 0 })
local row = Instance.new("ImageButton")
row.Name = "Row"
row.BackgroundTransparency = 1
row.AutoButtonColor = false
row.Image = ""
row.BorderSizePixel = 0
row.Parent = templates
place(row, slotBox, templates)
local rest = frame("Rest", row, slotBox, { ZIndex = 1 })
for _, name in { "Card", "Label", "Lock" } do
	local part = row2:FindFirstChild(name)
	local b = box(part)
	b.y -= PITCH
	move(part, rest, b)
end
rest.Card.Fill.ZIndex = 1
rest.Card.Band.ZIndex = 2
local cardBox = box(rest.Card)
frame("Art", rest.Card, { x = cardBox.x + 26, y = cardBox.y + 3, w = 196, h = cardBox.h - 6 }, { ZIndex = 3, ClipsDescendants = true })
rest.Card.ZIndex = 1
rest.Label.ZIndex = 2
rest.Lock.ZIndex = 3
local sel = frame("Sel", row, slotBox, { ZIndex = 2, Visible = false })
for z, name in { "Outline", "Card", "Picture", "Label" } do
	local part = row1:FindFirstChild(name)
	move(part, sel).ZIndex = z
end
local static = sel.Picture
static.Name = "Static"
static.Visible = false
frame("Pic", sel, box(static), { ZIndex = 3 })
sel.Label.ZIndex = 4
move(row1:FindFirstChild("Check"), row).ZIndex = 3
row.Check.Visible = false
local rows = Instance.new("ScrollingFrame")
rows.Name = "Rows"
rows.BackgroundTransparency = 1
rows.BorderSizePixel = 0
rows.ScrollBarThickness = 6
rows.ScrollBarImageColor3 = Color3.new(1, 1, 1)
rows.ScrollBarImageTransparency = 0.45
rows.VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Left
rows.ScrollingDirection = Enum.ScrollingDirection.Y
rows.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
rows.CanvasSize = UDim2.fromScale(0, 1)
rows.ZIndex = rowsOld.ZIndex
rows.Parent = list
local listBox = box(list)
local rowsBox = { x = listBox.x, y = 421, w = listBox.w, h = listBox.y + listBox.h - 421 }
place(rows, rowsBox, list)
rows:SetAttribute("DesignSize", Vector2.new(rowsBox.w, rowsBox.h))
rows:SetAttribute("TopPad", TOP0 - rowsBox.y) -- frame px from the top to row 1's card
rows:SetAttribute("RowLeft", slotBox.x - rowsBox.x)
rows:SetAttribute("RowSize", Vector2.new(slotBox.w, slotBox.h))
rows:SetAttribute("Pitch", PITCH)
rowsOld:Destroy()

-- 5. mastery: the arc as two clipped half rings + a turning tip (the binder sets their Rotation from the kills share)
local mastery = board.Info.Mastery
local track = mastery.Track
local hb = box(track)
local holder = frame("ArcHolder", mastery, hb, { ZIndex = track.ZIndex })
local arcColor = mastery.Arc.ImageColor3
local function half(name, b, pos)
	local clip = frame(name, holder, b, { ClipsDescendants = true, ZIndex = 1 })
	local img = Instance.new("ImageLabel")
	img.Name = "Half"
	img.BackgroundTransparency = 1
	img.Image = X1
	img.ImageColor3 = arcColor
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = pos
	img.Size = UDim2.fromScale(2, 1)
	img.Parent = clip
end
half("RightClip", { x = hb.x + hb.w / 2, y = hb.y, w = hb.w / 2, h = hb.h }, UDim2.fromScale(0, 0.5))
half("LeftClip", { x = hb.x, y = hb.y, w = hb.w / 2, h = hb.h }, UDim2.fromScale(1, 0.5))
local tipHolder = frame("TipHolder", holder, hb, { ZIndex = 2 })
local tip = mastery.Tip
local tb = box(tip)
local cx, cy = hb.x + hb.w / 2, hb.y + hb.h / 2
move(tip, tipHolder, { x = cx - tb.w / 2, y = cy - 70.5 - tb.h / 2, w = tb.w, h = tb.h })
tip.Rotation = 26.4 -- the cap cut at 333.6° from 12 o'clock, turned back to 12 o'clock
mastery.Arc.Visible = false
mastery.Arc:SetAttribute("Note", "Figma's 93 % arc (static); the binder draws ArcHolder from the kills share")
for _, c in mastery:GetChildren() do
	if c:IsA("GuiObject") and c ~= track and c ~= holder and c.ZIndex <= track.ZIndex then
		c.ZIndex = track.ZIndex + 2
	end
end
holder.ZIndex = track.ZIndex + 1

-- 6. FAVORITE: the filled star (gold while on)
local fav = board.Info.TitleCard.FavoriteBtn
local fill = Instance.new("ImageLabel")
fill.Name = "Fill"
fill.BackgroundTransparency = 1
fill.Image = X2
fill.ImageColor3 = Color3.fromHex("FFD400")
fill.AnchorPoint = Vector2.new(0.5, 0.5)
fill.Position = UDim2.fromScale(0.5, 0.5)
fill.Size = UDim2.fromScale(1, 1)
fill.Visible = false
fill.Parent = fav

-- 6b. (2026-11-18, the live playtest) the gun's name stops short of the star: the import's box ran to 0.94 of the card
-- and the star starts at 0.90, so long names (INK BURST RIFLE) ran under it. Same centre as Figma; TextScaled shrinks
-- long names to fit (0.8205 -> 0.7050 of the card).
local nameBox = board.Info.TitleCard.WeaponName
local starLeft = fav.Position.X.Scale - fav.Size.X.Scale / 2
local nameHalf = (starLeft - 0.01) - nameBox.Position.X.Scale
if nameHalf * 2 < nameBox.Size.X.Scale then
	nameBox.Size = UDim2.fromScale(nameHalf * 2, nameBox.Size.Y.Scale)
end

-- 7. SOON bubbles over CHARMS and WRAPS (hidden at rest; your hidden Figma bubbles 2241:39 / 2241:42)
for _, pair in { { "CharmsBtn", 962.5 }, { "WrapsBtn", 1076 } } do
	local btn = board.Bar[pair[1]]
	local bb = { x = pair[2] - 54, y = 900, w = 108, h = 40 }
	local bubble = frame("Soon", btn, bb, { BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 10 })
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = bubble
	shadowOn(bubble, 3, 0.35)
	label("Label", bubble, { x = bb.x + 8, y = bb.y + 10.5, w = 92, h = 22 }, "SOON!", Color3.fromHex("05050C"))
end

-- 8. the toast (bought / worn / refusals), bottom centre above the bar
local tb2 = { x = 580, y = 846, w = 760, h = 66 }
local toast = frame("Toast", board, tb2, { BackgroundTransparency = 0.14, BackgroundColor3 = Color3.fromHex("06061A"), Visible = false, ZIndex = 50 })
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(0.18, 0)
tc.Parent = toast
local ts = Instance.new("UIStroke")
ts.Color = Color3.new(1, 1, 1)
ts.Thickness = 3
ts:SetAttribute("BaseThickness", 3)
ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ts.Parent = toast
label("Label", toast, { x = tb2.x + 24, y = tb2.y + 18, w = 712, h = 32 }, "", Color3.new(1, 1, 1))

-- 9. the runtime marks
gui:SetAttribute("Design", "Loadout")
gui:SetAttribute("Version", "WeaponLoadout")
gui:SetAttribute("Built", "2026-11-17")
gui:SetAttribute("Note", "WEAPONS (Weapon Loadout) runtime template from Figma NewInkShot 2214:919 (the raw import Drafts.WeaponsScreen_Loadout) by reference/weapon_loadout_plan/build/code/template_live.lua. Binder: LobbyController.Screens.WeaponsScreen (dispatcher) -> WeaponsScreenLoadout.")

local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS Loadout runtime template")
local ok, err = pcall(function()
	gui.Parent = Drafts
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	gui:Destroy()
	error(err)
end
local counts = {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
return string.format("%s built: Frame=%d ImageButton=%d ImageLabel=%d TextLabel=%d ScrollingFrame=%d | anchors off: %d %s",
	gui:GetFullName(), counts.Frame or 0, counts.ImageButton or 0, counts.ImageLabel or 0, counts.TextLabel or 0,
	counts.ScrollingFrame or 0, #off, table.concat(off, ", ", 1, math.min(#off, 4)))
