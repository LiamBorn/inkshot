--[[
	Sizes the live match HUD's top information (WIP place, 2026-10-05), from the HUD as it was before any resize:
	StarterGui.UI.Drafts.GameplayHUDScreen_Group356_BigTop (kept). The live StarterGui.UI.GameplayHUDScreen is
	replaced by a fresh copy of it, then:
	  Top.TopBar     × BAR_SCALE about its top centre (960, 6); the score / timer numbers grow × BAR_TEXT inside
	  Top.Roster     the kill bar × ROSTER_SCALE, centred, ROSTER_GAP px under the bar; ranks / kill counts grow
	                 × ROSTER_TEXT inside the cards, the faces (Well / Weapon / Dead) × ROSTER_FACE
	  Top.GoalLabel, ModeLabel   beside the bar (same 14 px gap), at the same height on it as before
	  ToastSlot      (added) the call-outs' place, right under the kill bar
	Outlines and drop shadows follow (BaseThickness / BaseOffset / BaseSpread × the net size change); the design
	rect attributes (DX / DY / DW / DH) too. All anchors stay (0.5, 0.5). Re-run with other factors at will.
	History: shrink_top.lua made the first pass (bar 0.60, kill bar 0.68); the user then asked for "just a little
	bit more bigger": bar 0.68, kill bar 0.77 (below).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local BAR_SCALE, BAR_CENTER = 0.68, Vector2.new(960, 6)
local BAR_TEXT = 1.32 -- the numbers end at 0.68 × 1.32 ≈ 0.90 of the original
local ROSTER_SCALE, ROSTER_GAP = 0.77, 7
local ROSTER_TEXT, ROSTER_FACE = 1.22, 1.26 -- ≈ 0.94 / 0.97 of the original
local LABEL_GAP = 14
local TOAST = { x = 557, w = 806, h = 45, gap = 13 } -- below the kill bar's lowest point
local DW, DH = 1920, 1080

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local source = drafts:FindFirstChild("GameplayHUDScreen_Group356_BigTop")
assert(source ~= nil and source:IsA("ScreenGui"), "Drafts.GameplayHUDScreen_Group356_BigTop (the HUD before any resize) is missing")
assert(source:GetAttribute("TopScale") == nil, "the backup was resized itself")
local live = ui:FindFirstChild("GameplayHUDScreen")
assert(live ~= nil and live:IsA("ScreenGui"), "StarterGui.UI.GameplayHUDScreen is missing")
assert(string.find(tostring(live:GetAttribute("FigmaNode")), "Group 356", 1, true) ~= nil, "the live HUD is not Group 356")
assert(live:GetAttribute("TopScale") ~= nil, "the live HUD was not made by shrink_top / resize_top (no TopScale): refusing to replace it")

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

-- A block grows `k` times about its own centre (its design rect too).
local function grow(o: GuiObject, k: number)
	local r = rectOf(o)
	o.Size = UDim2.new(o.Size.X.Scale * k, o.Size.X.Offset * k, o.Size.Y.Scale * k, o.Size.Y.Offset * k)
	setRect(o, { x = r.x + r.w / 2 - r.w * k / 2, y = r.y + r.h / 2 - r.h * k / 2, w = r.w * k, h = r.h * k })
end

-- Outlines / shadows below `root` scale with what holds them: `k` times, × `boost[x]` for each grown block x.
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

local recording = ChangeHistoryService:TryBeginRecording("Resize the HUD's top bar and kill bar")

-- a fresh copy of the HUD as it was, in place of the resized one
local enabled = live.Enabled
live:Destroy()
local gui = source:Clone()
gui.Name = "GameplayHUDScreen"
gui.Enabled = enabled
gui.Parent = ui

local screen = gui.Screen
local top = screen.Top
local bar = top.TopBar
local roster = top.Roster
local goal = top.GoalLabel
local mode = screen.ModeLabel
assert(screen:FindFirstChild("ToastSlot") == nil, "the source already has a ToastSlot")
local TOP = rectOf(top)
local SCREEN = { x = 0, y = 0, w = DW, h = DH }

-- 1. the top bar: scores and timer
local edges = { left = math.huge, right = -math.huge, top = math.huge, bottom = -math.huge }
for _, side in { bar.LimeScore, bar.Timer, bar.MagentaScore } do
	local r = rectOf(side)
	edges.left = math.min(edges.left, r.x)
	edges.right = math.max(edges.right, r.x + r.w)
	edges.top = math.min(edges.top, r.y)
	edges.bottom = math.max(edges.bottom, r.y + r.h)
end
place(bar, scaled(rectOf(bar), BAR_CENTER, BAR_SCALE), TOP)
for _, d in bar:GetDescendants() do
	if d:GetAttribute("DX") ~= nil and d:GetAttribute("DW") ~= nil then
		setRect(d, scaled(rectOf(d), BAR_CENTER, BAR_SCALE))
	end
end
local barBoost: { [Instance]: number } = {}
for _, block in { bar.LimeScore.Score, bar.MagentaScore.Score, bar.Timer.Time } do
	grow(block, BAR_TEXT)
	barBoost[block] = BAR_TEXT
end
scalePixels(bar, BAR_SCALE, barBoost)
local newLeft = BAR_CENTER.X + (edges.left - BAR_CENTER.X) * BAR_SCALE
local newRight = BAR_CENTER.X + (edges.right - BAR_CENTER.X) * BAR_SCALE
local newBottom = BAR_CENTER.Y + (edges.bottom - BAR_CENTER.Y) * BAR_SCALE
local oldMid = (edges.top + edges.bottom) / 2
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

-- 3. the kill bar, ROSTER_GAP px under the bar
local ROSTER = rectOf(roster)
local rosterCenter = Vector2.new(ROSTER.x + ROSTER.w / 2, ROSTER.y)
local newRoster = scaled(ROSTER, rosterCenter, ROSTER_SCALE)
local rosterTop = math.ceil(newBottom + ROSTER_GAP)
local shift = rosterTop - newRoster.y
newRoster.y = rosterTop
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
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and not d:IsDescendantOf(screen.KillFeed) then
		off += 1
	end
end
return string.format("%s | bar x %.0f..%.0f, bottom %.0f | %s | %s | %s | %s | lowest %.0f | off-anchor (outside the feed) %d",
	tostring(gui:GetAttribute("TopScale")), newLeft, newRight, newBottom, show(goal), show(mode), show(roster), show(toast), lowest, off)
