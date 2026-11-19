--[[
	look_edits.lua (Studio Edit) — the user's look requests on the live match-end screens (2026-10-09):

	  1. Top5PlayersScreen: "Scale up the stats to see it more clearer". Each PlaceN.Stats (panel art + the four
	     rows) is 1.6x its imported size (165 x 80 -> 264 x 128 design px; the row text 11.6 -> 18.6 px) and sits just
	     under the rank (its top 2 design px inside Rank's box, below the glyphs), clear of the LOBBY button.
	  2. JudgingMeterScreen: "change the color of the background ... to a black background": a black pill "Track"
	     (Bar.Track, RGB 10, 7, 18 = the HUD's black, UICorner 0.5) over the bar art's grey track, under the fills.
	  3. JudgingMeterScreen: "change the corner radius ... to fit the entire bar": the fills' art is a new pill
	     (FillPill.png, 1024 x 161, half-circle caps of radius 79.5 px on both ends, the same white texture) sliced
	     into four quarter-circle corners (SliceCenter 81, 80, 943, 81). With the binder's SliceScale = drawn height /
	     SliceHeight (161) the caps are exact half-circles at any length. The old slicing (2, 1, 940, 160) drew the
	     end as one round corner and one square one.
	Idempotent; the old values are kept in "Was…" attributes.
]]
local UI = game:GetService("StarterGui").UI
local out = {}
local PILL = "rbxassetid://93496892079520"
local BLACK = Color3.fromRGB(10, 7, 18)
local K = 1.6

-- 1. the stats panels
local top5 = UI.Top5PlayersScreen.Screen
for index = 1, 5 do
	local place = top5:FindFirstChild("Place" .. index)
	local stats = place and place:FindFirstChild("Stats")
	local rank = place and place:FindFirstChild("Rank")
	if stats and rank then
		if stats:GetAttribute("WasSize") == nil then
			stats:SetAttribute("WasSize", stats.Size)
			stats:SetAttribute("WasPosition", stats.Position)
		end
		local was = stats:GetAttribute("WasSize") :: UDim2
		local size = UDim2.fromScale(was.X.Scale * K, was.Y.Scale * K)
		local rankBottom = rank.Position.Y.Scale + rank.Size.Y.Scale / 2
		local gap = -2 / 196 -- design px of the 217 x 196 card: the top 2 px into Rank's box (below its glyphs), so 5th's panel clears the LOBBY button
		stats.Size = size
		stats.Position = UDim2.fromScale(0.5, rankBottom + gap + size.Y.Scale / 2)
		stats:SetAttribute(
			"Note",
			"2026-10-09 (user request: bigger stats): 1.6x the imported panel (WasSize / WasPosition), its top just under Rank"
		)
		table.insert(out, string.format("Place%d.Stats -> size (%.4f, %.4f) y %.4f", index, size.X.Scale, size.Y.Scale, stats.Position.Y.Scale))
	end
end

-- 2. the black track
local judge = UI.JudgingMeterScreen.Screen
local bar = judge.Bar
local track = bar:FindFirstChild("Track")
if track == nil then
	track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(951.5 / 1908, 285 / 556) -- the bar art's grey track, 1 px over its edge
	track.Size = UDim2.fromScale(1719 / 1908, 116 / 556)
	track.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = track
	track.Parent = bar
end
track.BackgroundColor3 = BLACK
track.BackgroundTransparency = 0
local topZ = 0
for _, child in bar:GetChildren() do
	if child:IsA("GuiObject") and child ~= track then
		topZ = math.max(topZ, child.ZIndex)
	end
end
track.ZIndex = topZ + 1
track:SetAttribute(
	"Note",
	"2026-10-09 (user request): the track behind the fills is black (was the bar art's grey). Recolour here; the meter's fills and markers draw above it (Meter is a later section)"
)
table.insert(out, "Bar.Track z" .. track.ZIndex)

-- 3. the pill fills
for _, key in { "LeftMeter", "RightMeter" } do
	local art = judge.Meter[key].Fill.Art
	if art:GetAttribute("WasImage") == nil then
		art:SetAttribute("WasImage", art.Image)
		art:SetAttribute("WasSliceCenter", art.SliceCenter)
	end
	art.Image = PILL
	art.ScaleType = Enum.ScaleType.Slice
	art.SliceCenter = Rect.new(81, 80, 943, 81)
	art:SetAttribute("SliceHeight", 161)
	art:SetAttribute(
		"Note",
		"White fill art, painted with the team's ink. 2026-10-09 (user request: the corners must fit the bar): a pill with half-circle caps on both ends (1024 x 161, radius 79.5), sliced into four quarter-circle corners (SliceCenter 81, 80, 943, 81); JudgingMeterScreen sets SliceScale = drawn height / SliceHeight, so the caps stay exact half-circles at any fill length"
	)
	table.insert(out, key .. ".Fill.Art -> pill")
end
return table.concat(out, "\n")
