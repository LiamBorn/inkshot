--[[
	make_live.lua (Studio Edit) — the Leaderboard&Quests import goes live (2026-10-10, user request: "make this live in
	the gameplay ... To open this click Tab ... fill out all the information going down the list ... the quests leave
	that be"). Idempotent: it stops if StarterGui.UI.LeaderboardQuestsScreen already exists.

	  1. Backup: StarterGui.UI.Drafts.LeaderboardQuestsScreen_Import = the import as it was (for a roll back).
	  2. Screen.Leaderboard.Panel: Row1..Row8 become one scrolling List (ScrollingFrame) with two templates the binder
	     (MatchHud.Screens.LeaderboardScreen) clones per entry:
	       TeamHeader  a team's bar (849 x 40 design px): Bar painted in the team's ink (its gradient is white -> grey so
	                   the ink shows), the team's name and totals in the columns
	       Row         the old Row1 (849 x 50) + Bar.Highlight: the viewer's inner ring (hidden; the binder shows it)
	     Row2..Row8 are removed (they stay in the backup). The List's gaps are attributes in design px (PadTop 6,
	     PadBottom 8, RowGap 21 = the design's 71 px pitch, HeaderGap 10, SectionGap 26).
	  3. The screen moves to StarterGui.UI (Enabled stays false: UiScreens clones it; MatchHud shows it on Tab).
	The Quests panel, the Weapons placeholder and the column Header are not touched. Every new frame is anchored at
	0.5, 0.5 and sized in scale (Mobile / Console / PC).
]]
local UI = game:GetService("StarterGui").UI
if UI:FindFirstChild("LeaderboardQuestsScreen") then
	return "already live: nothing done"
end
local draft = UI.Drafts:FindFirstChild("LeaderboardQuestsScreen")
assert(draft and draft:IsA("ScreenGui"), "no StarterGui.UI.Drafts.LeaderboardQuestsScreen")
local out = {}

-- 1. the backup
if not UI.Drafts:FindFirstChild("LeaderboardQuestsScreen_Import") then
	local backup = draft:Clone()
	backup.Name = "LeaderboardQuestsScreen_Import"
	backup.Enabled = false
	backup:SetAttribute("Note", "2026-10-10: the import as it was before it went live (Row1..Row8); the live screen is StarterGui.UI.LeaderboardQuestsScreen")
	backup.Parent = UI.Drafts
	table.insert(out, "backup: Drafts.LeaderboardQuestsScreen_Import")
end

-- 2. the list (design px in the 900 x 700 panel)
local PANEL_W, PANEL_H = 900, 700
local LIST_W, LIST_H = 884, 606
local LIST_CX, LIST_CY = 450, 387 -- 84 .. 690: under the column header (bottom 77), 10 px over the panel's bottom
local ROW_W, ROW_H, HEAD_H = 849, 50, 40
local ROW_CX = 450.5 - (LIST_CX - LIST_W / 2) -- the rows' centre as imported (0.5006 of the panel)
local GAPS = { PadTop = 6, PadBottom = 8, RowGap = 21, HeaderGap = 10, SectionGap = 26 }

local panel = draft.Screen.Leaderboard.Panel
local row1 = panel:FindFirstChild("Row1")
assert(row1, "no Row1 in the panel")

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.AnchorPoint = Vector2.new(0.5, 0.5)
list.Position = UDim2.fromScale(LIST_CX / PANEL_W, LIST_CY / PANEL_H)
list.Size = UDim2.fromScale(LIST_W / PANEL_W, LIST_H / PANEL_H)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ClipsDescendants = true
list.ZIndex = 2
list.Selectable = false
list.ScrollingDirection = Enum.ScrollingDirection.Y
-- the template canvas is the window (the binder sizes it per roster). CanvasSize's scale is measured on the PARENT
-- (the panel), like Size: 2026-10-10 fix (canvas_fix.lua) after the first push had (1, 1) = the panel
list.CanvasSize = UDim2.fromScale(LIST_W / PANEL_W, LIST_H / PANEL_H)
list.AutomaticCanvasSize = Enum.AutomaticSize.None
list.VerticalScrollBarInset = Enum.ScrollBarInset.None
list.ElasticBehavior = Enum.ElasticBehavior.Never
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.new(1, 1, 1)
list.ScrollBarImageTransparency = 0.35
for name, value in GAPS do
	list:SetAttribute(name, value)
end
list:SetAttribute(
	"Note",
	"2026-10-10 live leaderboard: MatchHud.Screens.LeaderboardScreen clones TeamHeader (one per team) and Row (one per player) into this list, best first per team, the viewer's team first, and sizes the canvas. Edit the two templates (their height = Size.Y.Scale of this list) and the gap attributes (design px at 1080p); the templates are hidden in game"
)
list.Parent = panel

-- the Row template (the old Row1)
row1.Name = "Row"
row1.AnchorPoint = Vector2.new(0.5, 0.5)
row1.Size = UDim2.fromScale(ROW_W / LIST_W, ROW_H / LIST_H)
row1.Position = UDim2.fromScale(ROW_CX / LIST_W, (GAPS.PadTop + HEAD_H + GAPS.HeaderGap + ROW_H / 2) / LIST_H)
row1.ZIndex = 2
row1.Parent = list
local bar = row1.Bar
local outline = bar.Outline
local highlight = outline:Clone()
highlight.Name = "Highlight"
highlight.Size = UDim2.fromScale((ROW_W - 6) / ROW_W, (ROW_H - 6) / ROW_H) -- a 3 px ring inside the bar
highlight.Visible = false
local ring = highlight:FindFirstChildOfClass("UIStroke")
ring.Color = Color3.new(1, 1, 1)
ring.Transparency = 0
ring.Thickness = 3
ring:SetAttribute("BaseThickness", 3)
highlight:SetAttribute("Note", "2026-10-10: the viewer's row: shown with the ring in their ink (toward white)")
highlight.Parent = bar
row1:SetAttribute(
	"Note",
	"2026-10-10 template: one player (Bar.Player / Score / Kills / Deaths / Assists; Outline takes the team's ink; Highlight marks the viewer)"
)
table.insert(out, "Row1 -> List.Row (+ Bar.Highlight)")

-- the TeamHeader template
local header = row1:Clone()
header.Name = "TeamHeader"
header.Size = UDim2.fromScale(ROW_W / LIST_W, HEAD_H / LIST_H)
header.Position = UDim2.fromScale(ROW_CX / LIST_W, (GAPS.PadTop + HEAD_H / 2) / LIST_H)
header.Bar.Highlight:Destroy()
header.Bar.BackgroundColor3 = Color3.fromRGB(166, 240, 26) -- a sample ink (the binder paints the team's)
header.Bar.UIGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
local samples = { Player = "LIME", Score = "4,350", Kills = "41", Deaths = "18", Assists = "22" }
for part, text in samples do
	local frame = header.Bar:FindFirstChild(part)
	for _, label in frame:GetChildren() do
		if label:IsA("TextLabel") then
			label.Text = text
		end
	end
end
header:SetAttribute("Note", "2026-10-10 template: a team's bar (Bar painted in the team's ink; the team's name and totals)")
header.Parent = list
table.insert(out, "List.TeamHeader")

for k = 2, 8 do
	local extra = panel:FindFirstChild("Row" .. k)
	if extra then
		extra:Destroy()
	end
end
table.insert(out, "Row2..Row8 removed (kept in the backup)")

-- 3. live
if draft:GetAttribute("DesignWidth") == nil then
	draft:SetAttribute("DesignWidth", 1920)
end
if draft:GetAttribute("DesignHeight") == nil then
	draft:SetAttribute("DesignHeight", 1080)
end
draft.Enabled = false
draft:SetAttribute(
	"Note",
	"2026-10-10 LIVE: held on Tab in a round (MatchHud + Screens.LeaderboardScreen fill Leaderboard.Panel.List); Screen.Quests belongs to the weekly quests work. The import as it was: Drafts.LeaderboardQuestsScreen_Import"
)
draft.Parent = UI
table.insert(out, "moved to StarterGui.UI.LeaderboardQuestsScreen")
return table.concat(out, "\n")
