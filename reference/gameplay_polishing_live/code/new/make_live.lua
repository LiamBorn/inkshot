--!strict
--[[
	Gameplay Polishing -> the live match HUD (WIP place, 2026-10-06, user request "make this live").
	Run in Studio (Edit) after the scripts are pushed. It:
	  1. backs up StarterGui.UI.GameplayHUDScreen as Drafts.GameplayHUDScreen_Group356_PrePolish;
	  2. copies the sections of Drafts.GameplayPolishingScreen.Screen into the live Screen, placed for the live
	     HUD (design px of the 1920 x 1080 screen, centre anchors; every GuiObject keeps AnchorPoint 0.5, 0.5):
	       KillBanner     under the crosshair, 0.68 of the Figma size (the top centre is the top bar's)
	       Countdown      above the crosshair, centred, 0.77 of the Figma size (its glow clears the kill bar,
	                      the reticle and the ink tank)
	       Callout        as in Figma (right of the countdown)
	       SpecialPrompt  as in Figma (bottom centre); on touch above the loadout row ("TouchPosition")
	       Minimap        as in Figma (bottom left); on touch top left ("TouchPosition" / "TouchSize")
	       EnemyHealthbar, IncomingShot   the looks other scripts copy: hidden
	  3. moves the Killstreak bar up on PC (the map card takes the bottom left), its old place on touch.
	Refuses to run twice (the backup or a section already exists).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local CENTER = Vector2.new(0.5, 0.5)

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local live = ui:FindFirstChild("GameplayHUDScreen")
assert(live ~= nil and live:IsA("ScreenGui"), "StarterGui.UI.GameplayHUDScreen is missing")
local screen = live:FindFirstChild("Screen")
assert(screen ~= nil, "GameplayHUDScreen.Screen is missing")
local draft = drafts:FindFirstChild("GameplayPolishingScreen")
assert(draft ~= nil, "Drafts.GameplayPolishingScreen is missing")
local source = draft:FindFirstChild("Screen")
assert(source ~= nil, "Drafts.GameplayPolishingScreen.Screen is missing")
local BACKUP = "GameplayHUDScreen_Group356_PrePolish"
assert(drafts:FindFirstChild(BACKUP) == nil, "Drafts." .. BACKUP .. " already exists (already made live?)")

type Rect = { x: number, y: number, w: number, h: number }
local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end
local function centred(cx: number, cy: number, w: number, h: number): Rect
	return rect(cx - w / 2, cy - h / 2, w, h)
end
local function position(r: Rect): UDim2
	return UDim2.fromScale((r.x + r.w / 2) / DW, (r.y + r.h / 2) / DH)
end
local function size(r: Rect): UDim2
	return UDim2.fromScale(r.w / DW, r.h / DH)
end

-- name -> { rect, ZIndex, scale of the Figma size (outlines follow), visible, touch rect? }
type Plan = { Rect: Rect, Z: number, Scale: number, Visible: boolean, Touch: Rect?, TouchSizeToo: boolean? }
local PLANS: { [string]: Plan } = {
	KillBanner = { Rect = centred(960, 766, 591 * 0.68, 197 * 0.68), Z = 4, Scale = 0.68, Visible = false },
	Countdown = { Rect = centred(960, 377, 170, 170), Z = 3, Scale = 170 / 220, Visible = false },
	Callout = { Rect = rect(1092, 325, 586, 119), Z = 4, Scale = 1, Visible = false },
	SpecialPrompt = {
		Rect = rect(745, 972, 431, 56),
		Z = 4,
		Scale = 1,
		Visible = false,
		Touch = centred(960.5, 873, 431, 56), -- above the touch loadout row (y 906 .. 1069)
	},
	Minimap = {
		Rect = rect(22, 665, 256, 339),
		Z = 1,
		Scale = 1,
		Visible = true,
		Touch = centred(113.5, 228.5, 179, 237), -- top left, in the touch MAP column (0.7 of the size)
		TouchSizeToo = true,
	},
	EnemyHealthbar = { Rect = rect(27, 1015, 460, 39), Z = 1, Scale = 1, Visible = false },
	IncomingShot = { Rect = rect(843, 580, 218.5, 72), Z = 1, Scale = 1, Visible = false },
}
local ORDER = { "Minimap", "EnemyHealthbar", "IncomingShot", "Countdown", "Callout", "SpecialPrompt", "KillBanner" }
local NOTES: { [string]: string } = {
	KillBanner = "Kill feats (Double Splat, Revenge, ...): shown by HudCallouts",
	Countdown = "The match's last 10 s (red from 3): shown by HudCallouts",
	Callout = "1 Minute Left! / 30 Seconds Left!: shown by HudCallouts",
	SpecialPrompt = "Special ready + small notifications: shown by HudCallouts; TouchPosition = on touch",
	Minimap = "Map card: the live minimap mounts on MapScreen; TouchPosition / TouchSize = on touch (the MAP button)",
	EnemyHealthbar = "Look only (hidden): EnemyBars copies it over enemies",
	IncomingShot = "Look only (hidden): DamageArcs uses Indicator as the damage arrow",
}

for _, name in ORDER do
	assert(screen:FindFirstChild(name) == nil, "GameplayHUDScreen.Screen." .. name .. " already exists")
	assert(source:FindFirstChild(name) ~= nil, "Drafts.GameplayPolishingScreen.Screen." .. name .. " is missing")
end
local killstreak = screen:FindFirstChild("Killstreak")
assert(killstreak ~= nil and killstreak:IsA("GuiObject"), "GameplayHUDScreen.Screen.Killstreak is missing")

local recording = ChangeHistoryService:TryBeginRecording("Gameplay Polishing live in GameplayHUDScreen")

-- 1. backup
local backup = live:Clone()
backup.Name = BACKUP
backup.Enabled = false
backup.Parent = drafts

-- 2. the sections
local function scaleLooks(root: Instance, factor: number)
	if factor == 1 then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("UIStroke") then
			local base = d:GetAttribute("BaseThickness")
			if type(base) == "number" then
				d:SetAttribute("BaseThickness", base * factor)
				d.Thickness = base * factor
			end
		elseif d:IsA("UIShadow") then
			local offset = d:GetAttribute("BaseOffset")
			if typeof(offset) == "Vector2" then
				d:SetAttribute("BaseOffset", offset * factor)
				d.Offset = UDim2.fromOffset(math.round(offset.X * factor), math.round(offset.Y * factor))
			end
			local spread = d:GetAttribute("BaseSpread")
			if type(spread) == "number" then
				d:SetAttribute("BaseSpread", spread * factor)
				local px = math.round(spread * factor)
				d.Spread = UDim2.fromOffset(px, px)
			end
		end
	end
end

local placed = {}
for _, name in ORDER do
	local plan = PLANS[name]
	local section = (source :: Instance):FindFirstChild(name) :: GuiObject
	local copy = section:Clone()
	copy.AnchorPoint = CENTER
	copy.Position = position(plan.Rect)
	copy.Size = size(plan.Rect)
	copy.ZIndex = plan.Z
	copy.Visible = plan.Visible
	copy:SetAttribute("DX", plan.Rect.x)
	copy:SetAttribute("DY", plan.Rect.y)
	copy:SetAttribute("DW", plan.Rect.w)
	copy:SetAttribute("DH", plan.Rect.h)
	copy:SetAttribute("Note", NOTES[name])
	local touch = plan.Touch
	if touch ~= nil then
		copy:SetAttribute("TouchPosition", position(touch))
		if plan.TouchSizeToo then
			copy:SetAttribute("TouchSize", size(touch))
		end
	end
	scaleLooks(copy, plan.Scale)
	copy.Parent = screen
	table.insert(placed, string.format("%s (%.1f, %.1f, %.1f, %.1f)", name, plan.Rect.x, plan.Rect.y, plan.Rect.w, plan.Rect.h))
end

-- 3. the killstreak bar: up on PC (the map card takes the bottom left), its old place on touch
local oldPosition = killstreak.Position
killstreak:SetAttribute("TouchPosition", oldPosition)
local up = 250 / DH
killstreak.Position = UDim2.new(oldPosition.X.Scale, oldPosition.X.Offset, oldPosition.Y.Scale - up, oldPosition.Y.Offset)
local dy = killstreak:GetAttribute("DY")
if type(dy) == "number" then
	killstreak:SetAttribute("DY", dy - 250)
end
killstreak:SetAttribute("Note", "Moved up 250 px on PC / pad for the map card; TouchPosition = its place on touch")

live:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 356 (377:1386) + Gameplay Polishing (475:3263, Group 382 486:470)")

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local offAnchor = 0
for _, d in screen:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
		local inNew = false
		for _, name in ORDER do
			local s = screen:FindFirstChild(name)
			if s ~= nil and (d == s or d:IsDescendantOf(s)) then
				inNew = true
			end
		end
		if inNew then
			offAnchor += 1
		end
	end
end
return "placed: " .. table.concat(placed, "; ") .. string.format(
	"\nkillstreak: %s -> %s (touch %s)\nbackup: Drafts.%s\nnew GuiObjects not anchored 0.5,0.5: %d",
	tostring(oldPosition),
	tostring(killstreak.Position),
	tostring(killstreak:GetAttribute("TouchPosition")),
	BACKUP,
	offAnchor
)
