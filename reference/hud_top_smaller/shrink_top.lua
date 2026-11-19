--[[
	Makes the live match HUD's top information smaller (WIP place, 2026-10-05; user request: "Make the top
	information on the gameplay HUD smaller: 1. Top Bar (Timer, and Score) 2. Kill Bar (All the players kills)",
	with a reference screenshot of the size wanted). StarterGui.UI.GameplayHUDScreen (Figma Group 356):
	  Top.TopBar     × 0.60 about its top centre (960, 6): the score / timer splats; their numbers grow × 1.4
	                 inside them (net × 0.84), so they stay as readable as the reference's
	  Top.Roster     the kill bar × 0.68, centred, its top at y 124 (just under the bar); ranks and kill counts
	                 × 1.3 inside the cards (net × 0.88), the faces (Well / Weapon / Dead) × 1.35 (net × 0.92)
	  Top.GoalLabel, ModeLabel   beside the smaller bar (same 14 px gap) and at the same height on it as before
	  ToastSlot      (added) the call-outs' place ("1 MINUTE LEFT!"), right under the smaller kill bar
	Outlines and drop shadows follow (BaseThickness / BaseOffset / BaseSpread × the net size change); the design
	rect attributes (DX / DY / DW / DH) are updated too. The previous screen is kept as
	StarterGui.UI.Drafts.GameplayHUDScreen_Group356_BigTop. All anchors stay (0.5, 0.5).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local BAR_SCALE, BAR_CENTER = 0.60, Vector2.new(960, 6)
local BAR_TEXT = 1.4
local ROSTER_SCALE, ROSTER_TOP = 0.68, 124
local ROSTER_TEXT, ROSTER_FACE = 1.3, 1.35
local LABEL_GAP = 14
local TOAST = { x = 557, w = 806, h = 45, gap = 13 } -- below the kill bar's lowest point
local DW, DH = 1920, 1080

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local gui = ui:FindFirstChild("GameplayHUDScreen")
assert(gui ~= nil and gui:IsA("ScreenGui"), "StarterGui.UI.GameplayHUDScreen is missing")
assert(string.find(tostring(gui:GetAttribute("FigmaNode")), "Group 356", 1, true) ~= nil, "the live HUD is not Group 356")
assert(gui:GetAttribute("TopScale") == nil, "the top information was already made smaller (attribute TopScale)")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild("GameplayHUDScreen_Group356_BigTop") == nil, "Drafts.GameplayHUDScreen_Group356_BigTop already exists")

local screen = gui.Screen
local top = screen.Top
local bar = top.TopBar
local roster = top.Roster
local goal = top.GoalLabel
local mode = screen.ModeLabel
assert(screen:FindFirstChild("ToastSlot") == nil, "Screen.ToastSlot already exists")

type Rect = { x: number, y: number, w: number, h: number }

local function rectOf(o: Instance): Rect
	local x, y, w, h = o:GetAttribute("DX"), o:GetAttribute("DY"), o:GetAttribute("DW"), o:GetAttribute("DH")
	assert(type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number", o:GetFullName() .. " has no design rect")
	return { x = x, y = y, w = w, h = h }
end

local function setRect(o: Instance, r: Rect)
	o:SetAttribute("DX", r.x)
	o:SetAttribute("DY", r.y)
	o:SetAttribute("DW", r.w)
	o:SetAttribute("DH", r.h)
end

-- Centre-anchored placement of design rect `r` in a parent with design rect `p`.
local function place(o: GuiObject, r: Rect, p: Rect)
	o.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	o.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
	setRect(o, r)
end

local function scaled(r: Rect, center: Vector2, k: number): Rect
	return { x = center.X + (r.x - center.X) * k, y = center.Y + (r.y - center.Y) * k, w = r.w * k, h = r.h * k }
end

-- Every descendant's design rect through the same transform (the scale layout itself needs no change).
local function retag(root: Instance, center: Vector2, k: number)
	for _, d in root:GetDescendants() do
		if d:GetAttribute("DX") ~= nil and d:GetAttribute("DW") ~= nil then
			setRect(d, scaled(rectOf(d), center, k))
		end
	end
end

-- A block grows `k` times about its own centre (its design rect too).
local function grow(o: GuiObject, k: number)
	local r = rectOf(o)
	o.Size = UDim2.new(o.Size.X.Scale * k, o.Size.X.Offset * k, o.Size.Y.Scale * k, o.Size.Y.Offset * k)
	setRect(o, { x = r.x + r.w / 2 - r.w * k / 2, y = r.y + r.h / 2 - r.h * k / 2, w = r.w * k, h = r.h * k })
end

-- Outlines / shadows below `root` scale with what holds them: `k` times, × `boost[x]` for each grown block x
-- they sit in.
local function scalePixels(root: Instance, k: number, boost: { [Instance]: number })
	for _, d in root:GetDescendants() do
		local factor = k
		local node = d.Parent
		while node ~= nil and node ~= root do
			factor *= boost[node] or 1
			node = node.Parent
		end
		if d:IsA("UIStroke") then
			local base = d:GetAttribute("BaseThickness")
			if type(base) == "number" then
				d:SetAttribute("BaseThickness", base * factor)
				d.Thickness = base * factor
			end
		elseif d.ClassName == "UIShadow" then
			local offset = d:GetAttribute("BaseOffset")
			if typeof(offset) == "Vector2" then
				d:SetAttribute("BaseOffset", offset * factor)
			end
			local spread = d:GetAttribute("BaseSpread")
			if type(spread) == "number" then
				d:SetAttribute("BaseSpread", spread * factor)
			end
		end
	end
end

local recording = ChangeHistoryService:TryBeginRecording("Make the HUD's top bar and kill bar smaller")

-- the previous screen, kept
local backup = gui:Clone()
backup.Name = "GameplayHUDScreen_Group356_BigTop"
backup.Enabled = false
backup.Parent = drafts

local TOP = rectOf(top)
local SCREEN = { x = 0, y = 0, w = DW, h = DH }

-- 1. the top bar: scores and timer
local oldBarEdges = { left = math.huge, right = -math.huge, top = math.huge, bottom = -math.huge }
for _, side in { bar.LimeScore, bar.Timer, bar.MagentaScore } do
	local r = rectOf(side)
	oldBarEdges.left = math.min(oldBarEdges.left, r.x)
	oldBarEdges.right = math.max(oldBarEdges.right, r.x + r.w)
	oldBarEdges.top = math.min(oldBarEdges.top, r.y)
	oldBarEdges.bottom = math.max(oldBarEdges.bottom, r.y + r.h)
end
local barBoost: { [Instance]: number } = {}
place(bar, scaled(rectOf(bar), BAR_CENTER, BAR_SCALE), TOP)
retag(bar, BAR_CENTER, BAR_SCALE)
for _, block in { bar.LimeScore.Score, bar.MagentaScore.Score, bar.Timer.Time } do
	grow(block, BAR_TEXT)
	barBoost[block] = BAR_TEXT
end
scalePixels(bar, BAR_SCALE, barBoost)
local newLeft = BAR_CENTER.X + (oldBarEdges.left - BAR_CENTER.X) * BAR_SCALE
local newRight = BAR_CENTER.X + (oldBarEdges.right - BAR_CENTER.X) * BAR_SCALE
local oldMid = (oldBarEdges.top + oldBarEdges.bottom) / 2
local newMid = BAR_CENTER.Y + (oldMid - BAR_CENTER.Y) * BAR_SCALE

-- 2. the labels beside it: same gap, same height on the bar (scaled)
local function beside(o: GuiObject, parent: Rect, dx: number)
	local r = rectOf(o)
	local center = r.y + r.h / 2
	local newCenter = newMid + (center - oldMid) * BAR_SCALE
	place(o, { x = r.x + dx, y = newCenter - r.h / 2, w = r.w, h = r.h }, parent)
	for _, d in o:GetDescendants() do
		if d:GetAttribute("DX") ~= nil and d:GetAttribute("DW") ~= nil then
			local dr = rectOf(d)
			setRect(d, { x = dr.x + dx, y = dr.y + newCenter - center, w = dr.w, h = dr.h })
		end
	end
end
local goalRect = rectOf(goal)
beside(goal, TOP, (newLeft - LABEL_GAP) - (goalRect.x + goalRect.w))
local modeRect = rectOf(mode)
beside(mode, SCREEN, (newRight + LABEL_GAP) - modeRect.x)

-- 3. the kill bar
local ROSTER = rectOf(roster)
local rosterCenter = Vector2.new(ROSTER.x + ROSTER.w / 2, ROSTER.y)
local newRoster = scaled(ROSTER, rosterCenter, ROSTER_SCALE)
local shift = ROSTER_TOP - newRoster.y
newRoster.y = ROSTER_TOP
place(roster, newRoster, TOP)
for _, d in roster:GetDescendants() do
	if d:GetAttribute("DX") ~= nil and d:GetAttribute("DW") ~= nil then
		local r = scaled(rectOf(d), rosterCenter, ROSTER_SCALE)
		r.y += shift
		setRect(d, r)
	end
end
local rosterBoost: { [Instance]: number } = {}
local cards = 0
for _, card in roster:GetChildren() do
	if card:IsA("GuiObject") then
		cards += 1
		for _, name in { "Rank", "Score" } do
			local block = card:FindFirstChild(name)
			if block ~= nil and block:IsA("GuiObject") then
				grow(block, ROSTER_TEXT)
				rosterBoost[block] = ROSTER_TEXT
			end
		end
		for _, name in { "Well", "Weapon", "Dead" } do
			local face = card:FindFirstChild(name)
			if face ~= nil and face:IsA("GuiObject") then
				grow(face, ROSTER_FACE)
				rosterBoost[face] = ROSTER_FACE
			end
		end
	end
end
assert(cards == 10, "expected 10 kill bar cards, found " .. cards)
scalePixels(roster, ROSTER_SCALE, rosterBoost)

-- 4. the call-outs' place, right under the kill bar's lowest point (its kill counts)
local lowest = 0
for _, d in roster:GetDescendants() do
	if d:IsA("GuiObject") and d:GetAttribute("DY") ~= nil then
		lowest = math.max(lowest, d:GetAttribute("DY") + d:GetAttribute("DH"))
	end
end
local toast = Instance.new("Frame")
toast.Name = "ToastSlot"
toast.BackgroundTransparency = 1
toast.AnchorPoint = Vector2.new(0.5, 0.5)
place(toast, { x = TOAST.x, y = lowest + TOAST.gap, w = TOAST.w, h = TOAST.h }, SCREEN)
toast.Parent = screen

gui:SetAttribute("TopScale", string.format("bar %.2f (numbers %.2f), kill bar %.2f (text %.2f, faces %.2f)",
	BAR_SCALE, BAR_SCALE * BAR_TEXT, ROSTER_SCALE, ROSTER_SCALE * ROSTER_TEXT, ROSTER_SCALE * ROSTER_FACE))

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local function show(o: Instance): string
	local r = rectOf(o)
	return string.format("%s (%.0f, %.0f, %.0f, %.0f)", o.Name, r.x, r.y, r.w, r.h)
end
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		local inFeed = d:IsDescendantOf(screen.KillFeed) -- feed rows are top-left anchored on purpose
		if not inFeed then
			off += 1
		end
	end
end
return string.format("bar x %.0f..%.0f | %s | %s | %s | %s | %s | backup %s | off-anchor (outside the feed) %d",
	newLeft, newRight, show(bar), show(goal), show(mode), show(roster), show(toast), backup:GetFullName(), off)
