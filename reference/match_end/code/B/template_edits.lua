--!nocheck
-- Helper B (bars), match end build 2026-10-09: template additions to StarterGui.UI.Drafts.JudgingMeterScreen
-- (CONTRACT.md §1 / §7.1). Idempotent: run through execute_luau in Edit mode; every added GuiObject is anchored
-- 0.5, 0.5, sized in scale units and carries a "Note" attribute. Design px are 1920 x 1080.
--   Screen.Backdrop                 dim layer behind everything (colour / transparency from MatchEndConfig)
--   Top.Title.Label                 widened 382 -> 1600 design px (stamp "<TEAM> WINS!")
--   Top.Scores.*Score.Value         widened 208 -> 440 design px (3-4 glyph numbers stay on one line)
--   Top.Scores.*Score.Unit          new Frame { Shadow, Text } "KILLS" under the number
--   Meter.*Meter.Fill.Art           9-slice (the rounded outer end keeps its shape at any fill length)
--   Meter.Splash                    white ink splat where the fills crash (hidden at rest)
--   Screen.Totals.{Left,Right}Totals the optional totals strip under the bar
local CHS = game:GetService("ChangeHistoryService")

local gui = game:GetService("StarterGui").UI.Drafts:FindFirstChild("JudgingMeterScreen")
assert(gui, "StarterGui.UI.Drafts.JudgingMeterScreen is missing")
local screen = gui.Screen
local DW, DH = 1920, 1080
local INK = Color3.fromRGB(10, 7, 18) -- the design's outline / drop-shadow colour
local SPLAT = "rbxassetid://100490368720940" -- InkSplat.Art.Splats[1] (white, InkSplatterScreen Group 324)
local done = {}

local function note(inst, text)
	inst:SetAttribute("Note", text)
end

-- A Frame { Shadow, Text } in the design's text style (white FredokaOne, dark outline, drop shadow 2 px).
local function textFrame(name, parent, position, size, text, heightPx, noteText, zIndex)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.ZIndex = zIndex or 1
	note(frame, noteText)
	local stroke = math.max(2, math.floor(heightPx * 6 / 173 + 0.5)) -- the numbers' 6 px at 173 px, scaled
	for _, spec in { { "Shadow", INK, 0.5 + 2 / heightPx, 1 }, { "Text", Color3.new(1, 1, 1), 0.5, 2 } } do
		local label = Instance.new("TextLabel")
		label.Name = spec[1]
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Position = UDim2.fromScale(0.5, spec[3])
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		label.Text = text
		label.TextColor3 = spec[2]
		label.TextScaled = true
		label.ZIndex = spec[4]
		label:SetAttribute("FitLine", true)
		local outline = Instance.new("UIStroke")
		outline.Color = INK
		outline.Thickness = stroke
		outline.LineJoinMode = Enum.LineJoinMode.Round
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		outline:SetAttribute("BaseThickness", stroke)
		outline.Parent = label
		label.Parent = frame
	end
	frame.Parent = parent
	return frame
end

local function body()
	-- 1. Backdrop
	if screen:FindFirstChild("Backdrop") == nil then
		local backdrop = Instance.new("Frame")
		backdrop.Name = "Backdrop"
		backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
		backdrop.Position = UDim2.fromScale(0.5, 0.5)
		backdrop.Size = UDim2.fromScale(2, 2) -- also under notches / outside the safe area
		backdrop.BackgroundColor3 = Color3.fromRGB(18, 14, 30)
		backdrop.BackgroundTransparency = 0.4
		backdrop.BorderSizePixel = 0
		backdrop.ZIndex = 0
		note(backdrop, "Dims the world behind the judge. MatchHud.Screens.JudgingMeterScreen sets its colour and transparency from MatchEndConfig.Judge.Backdrop at bind (helper B, 2026-10-09)")
		backdrop.Parent = screen
		table.insert(done, "Backdrop added")
	end

	-- 2. Title label: wide enough for "<TEAM> WINS!" (FitLine: the Shadow / Text labels fill the frame, so only
	-- the frame widens; no UITextSizeConstraint)
	local title = screen.Top.Title
	local label = title.Label
	local wide = 1600 / 464 -- design px / the Title frame's width
	if math.abs(label.Size.X.Scale - wide) > 1e-4 then
		label.Size = UDim2.new(wide, 0, label.Size.Y.Scale, label.Size.Y.Offset)
		table.insert(done, "Title.Label widened")
	end
	note(label, "The title: 'Judging' while judging, then the stamp '<TEAM> WINS!' / 'IT'S A TIE!' (JudgingMeterScreen moves it to the title's centre for the stamp). Widened to 1600 design px (was 382) so long team names stay on one line; the Shadow / Text labels are FitLine (drawn at 100 px under a BigText UIScale): never add a UITextSizeConstraint")

	-- 3. Score values: room for 3-4 glyphs on one line (the binder shrinks wider texts to 340 design px)
	local scores = screen.Top.Scores
	for _, key in { "LeftScore", "RightScore" } do
		local score = scores[key]
		local value = score.Value
		local want = 440 / (score.Size.X.Scale * 1045) -- design px / the score frame's width (Scores = 1045 px)
		if math.abs(value.Size.X.Scale - want) > 1e-3 then
			value.Size = UDim2.new(want, 0, value.Size.Y.Scale, value.Size.Y.Offset)
			table.insert(done, key .. ".Value widened")
		end
		note(value, "The team's number (frame.TextA / TextB; '??' while hidden). Widened to 440 design px (was ~208) so 3-4 glyph numbers stay on one line; JudgingMeterScreen shrinks a wider text to 340 design px (the pill sits beside it). FitLine labels: no UITextSizeConstraint")
		-- 4. Unit under the number
		if score:FindFirstChild("Unit") == nil then
			local w = 260 / (score.Size.X.Scale * 1045)
			local h = 40 / (score.Size.Y.Scale * 183)
			local y = (512 - 327) / (score.Size.Y.Scale * 183) -- 512 px on screen (the bar's top edge is ~550 there)
			textFrame("Unit", score, UDim2.fromScale(0.5, y), UDim2.fromScale(w, h), "KILLS", 40,
				"The deciding stat's unit under the number (MatchEndConfig.Judge.Units: KILLS / FLAGS / ROUNDS / %); hidden when the mode has none (helper B, 2026-10-09)", 2)
			table.insert(done, key .. ".Unit added")
		end
	end

	-- 5. Fill art: 9-slice so the rounded outer end keeps its shape at any fill length
	for _, key in { "LeftMeter", "RightMeter" } do
		local art = screen.Meter[key].Fill.Art
		art.ScaleType = Enum.ScaleType.Slice
		art.SliceCenter = Rect.new(2, 1, 940, 160) -- the art is 1024 x 161 px; its rounded end is x 940..1024
		art.SliceScale = 120 / 161 -- drawn height / art height at 1080p (the binder keeps it at any size)
		art:SetAttribute("SliceHeight", 161)
		note(art, "White fill art, painted with the team's ink. 9-slice (SliceCenter 2,1,940,160 of the 1024 x 161 px art): the rounded outer end keeps its shape at any fill length; JudgingMeterScreen sets SliceScale = drawn height / SliceHeight")
	end
	table.insert(done, "Fill arts sliced")

	-- 6. Splash where the fills crash
	local meter = screen.Meter
	if meter:FindFirstChild("Splash") == nil then
		local splash = Instance.new("ImageLabel")
		splash.Name = "Splash"
		splash.AnchorPoint = Vector2.new(0.5, 0.5)
		splash.BackgroundTransparency = 1
		splash.BorderSizePixel = 0
		splash.Image = SPLAT
		splash.ImageColor3 = Color3.new(1, 1, 1)
		splash.ScaleType = Enum.ScaleType.Fit
		splash.Position = UDim2.fromScale(0.5, 0.5)
		splash.Size = UDim2.fromScale(360 / 1721, 360 / 239)
		splash.Rotation = 12
		splash.ZIndex = 10
		splash.Visible = false
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = splash
		note(splash, "White ink splat where the two fills crash (InkSplat.burst over 0.55 s); JudgingMeterScreen moves it to the split and shows it only then (helper B, 2026-10-09)")
		splash.Parent = meter
		table.insert(done, "Meter.Splash added")
	end

	-- 7. Totals strip under the bar
	if screen:FindFirstChild("Totals") == nil then
		local totals = Instance.new("Frame")
		totals.Name = "Totals"
		totals.AnchorPoint = Vector2.new(0.5, 0.5)
		totals.BackgroundTransparency = 1
		totals.BorderSizePixel = 0
		totals.Position = UDim2.fromScale(960 / DW, 930 / DH)
		totals.Size = UDim2.fromScale(1700 / DW, 46 / DH)
		totals.ZIndex = 6
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1700 / 46
		aspect.AspectType = Enum.AspectType.FitWithinMaxSize
		aspect.DominantAxis = Enum.DominantAxis.Width
		aspect.Parent = totals
		note(totals, "Optional totals strip: each team's other totals after the hit ('9 ASSISTS  ·  21 DEATHS'), under its number (helper B, 2026-10-09)")
		totals.Parent = screen
		textFrame("LeftTotals", totals, UDim2.fromScale((520 - 110) / 1700, 0.5), UDim2.fromScale(640 / 1700, 1), "9 ASSISTS  ·  21 DEATHS", 46,
			"The left team's other totals (JudgingMeterScreen sets the text)", 1)
		textFrame("RightTotals", totals, UDim2.fromScale((1403 - 110) / 1700, 0.5), UDim2.fromScale(640 / 1700, 1), "7 ASSISTS  ·  24 DEATHS", 46,
			"The right team's other totals (JudgingMeterScreen sets the text)", 2)
		table.insert(done, "Totals added")
	end

	-- every GuiObject anchored at its centre
	local off = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	table.insert(done, "anchors not 0.5,0.5: " .. #off)
end

local rec = CHS:TryBeginRecording("Match end: JudgingMeterScreen template additions (helper B)")
local ok, err = pcall(body)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
return table.concat(done, "\n")
