--!nocheck
-- GameplayHUDNew fix 7 (2026-10-18, user: "Replace the health bar on the bottom left in the Gameplay HUD & change it to the
-- new healthbar inside of figma"): Figma GameplayHUDNew copy 1042:2 > Group 462 > "HP bar" (1042:600), 290.5 x 25.1 at
-- (45, 984.2) of the 1920 x 1080 HUD, right under the MAP card. Drawn natively, so the fill keeps its round end as it
-- shrinks (no pictures to upload):
--   Track   black pill (Figma radius 33 = UICorner 0.5) + a 1.5 px black outer outline
--   Trail   the pale hit trail (GHOST, as on the roster cards, at half transparency over the black), under the fill
--   Fill    white pill + UIGradient top #DAFA19 -> bottom #6AF105 (rotation 90) + a 1.5 px white 40 % inner outline
--   Cur / Slash / Max   the same text frames at 20 px instead of 25 (x 0.8), on the Figma spots; Figma's 10 px black glow
--           = a "Glow" UIStroke (black, 0.45, 2 px) on each black Shadow copy
-- The Player section shrinks to the bar. The binder sizes Fill / Trail by width (native bars) and paints the fill's gradient
-- (GameplayHUDNew.fillColors); picture bars with a Crop still work, for the rollback. Before anything changes, the current
-- Player section is parked as Drafts.GameplayHUDScreen_PictureHpBar (Screen > Player): code/fix7_rollback.lua puts it back.
local DW, DH = 1920, 1080
local TRACK = { x = 45, y = 984.2, w = 290.5, h = 25.1 }
local TEXT_LEFT = { Cur = 57, Slash = 97, Max = 113 } -- the Figma text boxes' left edges ("200", "/", "200")
local TEXT_MID = 984 + 25 / 2
local TEXT_K = 20 / 25 -- Figma font 25 -> 20
local GHOST = Color3.fromRGB(244, 255, 208)
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local screen = live.Screen

local function rectOf(g)
	if g == screen then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local p = rectOf(g.Parent)
	local w = g.Size.X.Scale * p.w + g.Size.X.Offset
	local h = g.Size.Y.Scale * p.h + g.Size.Y.Offset
	return { x = p.x + g.Position.X.Scale * p.w + g.Position.X.Offset - g.AnchorPoint.X * w, y = p.y + g.Position.Y.Scale * p.h + g.Position.Y.Offset - g.AnchorPoint.Y * h, w = w, h = h }
end
local function setRect(g, parent, r)
	local p = rectOf(parent)
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	g.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
end
local function pill(name, color, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	return f
end
local function outline(parent, color, transparency, thickness, position)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s:SetAttribute("BaseThickness", thickness) -- the screen's Scaler keeps it proportional
	pcall(function()
		s.BorderStrokePosition = Enum.BorderStrokePosition[position]
	end)
	s.Parent = parent
	return s
end

local log = {}
local rec = CHS:TryBeginRecording("GameplayHUDNew fix 7 (Figma HP bar)")
local ok, err = pcall(function()
	local player = screen.Player
	assert(not (player:FindFirstChild("Fill") and player.Fill:IsA("Frame")), "fix 7 is already in (Player.Fill is a Frame)")
	-- park the picture bar for the rollback
	local drafts = UI:FindFirstChild("Drafts")
	if drafts and not drafts:FindFirstChild("GameplayHUDScreen_PictureHpBar") then
		local park = Instance.new("ScreenGui")
		park.Name = "GameplayHUDScreen_PictureHpBar"
		park.Enabled = false
		park.ResetOnSpawn = false
		park:SetAttribute("Note", "GameplayHUDScreen.Screen.Player before fix7.lua (2026-10-18); fix7_rollback.lua puts it back")
		local holder = Instance.new("Frame")
		holder.Name = "Screen"
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = park
		player:Clone().Parent = holder
		park.Parent = drafts
		table.insert(log, "parked Drafts.GameplayHUDScreen_PictureHpBar")
	end
	-- the text frames' rects, before the section moves
	local texts = {}
	for name, left in TEXT_LEFT do
		local part = player:FindFirstChild(name)
		assert(part, "missing Player." .. name)
		local r = rectOf(part)
		local w, h = r.w * TEXT_K, r.h * TEXT_K
		texts[part] = { x = left, y = TEXT_MID - h / 2, w = w, h = h }
	end
	local z = 1
	for _, name in { "Track", "Trail", "Fill" } do
		local old = player:FindFirstChild(name)
		if old then
			z = math.max(z, old.ZIndex)
			old:Destroy()
		end
	end
	local before = rectOf(player)
	setRect(player, screen, TRACK)
	local ar = player:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar then
		ar.AspectRatio = TRACK.w / TRACK.h
	end
	table.insert(log, string.format("Player %d,%d %dx%d -> %.1f,%.1f %.1fx%.1f", before.x, before.y, before.w, before.h, TRACK.x, TRACK.y, TRACK.w, TRACK.h))

	local base = math.max(1, z - 2)
	local track = pill("Track", Color3.new(0, 0, 0), base)
	outline(track, Color3.new(0, 0, 0), 0, 1.5, "Outer")
	track.Parent = player
	local trail = pill("Trail", GHOST, base + 1)
	trail.BackgroundTransparency = 0.5 -- half on the black track, so the white numbers stay readable over it
	trail.Parent = player
	local fill = pill("Fill", Color3.new(1, 1, 1), base + 2)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(218, 250, 25), Color3.fromRGB(106, 241, 5))
	gradient.Rotation = 90
	gradient.Parent = fill
	outline(fill, Color3.new(1, 1, 1), 0.6, 1.5, "Inner")
	fill.Parent = player
	for part, r in texts do
		setRect(part, player, r)
		part.ZIndex = math.max(part.ZIndex, base + 3)
		-- Figma's 10 px black glow behind the numbers: a soft dark outline on the black Shadow copy under the white text
		local shadow = part:FindFirstChild("Shadow")
		if shadow and shadow:IsA("TextLabel") then
			local glow = shadow:FindFirstChild("Glow") or Instance.new("UIStroke")
			glow.Name = "Glow"
			glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			glow.Color = Color3.new(0, 0, 0)
			glow.Transparency = 0.45
			glow.Thickness = 2
			glow.LineJoinMode = Enum.LineJoinMode.Round
			glow:SetAttribute("BaseThickness", 2)
			glow.Parent = shadow
		end
		table.insert(log, string.format("%s %.1f,%.1f %.1fx%.1f", part.Name, r.x, r.y, r.w, r.h))
	end
	live:SetAttribute("HpBar", "Figma 1042:600 (2026-10-18)")
	table.insert(log, "Track / Trail / Fill native (z " .. base .. "-" .. base + 2 .. ")")
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then table.concat(log, "\n") else "FAILED: " .. tostring(err)
