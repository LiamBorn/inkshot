-- template_mm.lua — mm-gm (matchmaking build, 2026-10-20; reference/matchmaking/build/CONTRACT.md, notes/mm-lobby.md G6).
-- Edits StarterGui.UI.GamemodesScreen in place (run once in Edit mode with execute_luau; a second run finds the work done
-- and only re-checks):
--   0. parks the template as it was in StarterGui.UI.Drafts.GamemodesScreen_PreMatchmaking (Enabled = false)
--   1. Arcade.GunGameCard -> CaptureTheFlagCard (ModeId CaptureTheFlag): the gun art goes, the Figma 962:343 art comes
--      in (SplatMagenta / SplatLime = the TDM card's white splats tinted, CrossedFlags.FlagLime / FlagMagenta = the
--      uploaded 2x renders of Figma 1174:13 / 1174:21), title "Capture the Flag", subtitle "Steal the enemy flag to score!"
--   2. QueueId on every card but Ranked (CONTRACT "Playlists")
--   3. TeamDeathmatchCard loses NowPlaying / Live / JoinGlow and Playable (it queues now)
--   4. every queue card gets a hidden SearchChip (the NOW PLAYING chip's build in G6's colours, 22 design px tall at
--      (10, 11)) and a hidden SearchGlow (lime 3 px inner outline)
--   5. gui attributes Matchmaking = true (false = the rollback: the queue cards say "Soon!") and MatchmakingBuilt
local CHS = game:GetService("ChangeHistoryService")
local TextService = game:GetService("TextService")

local ui = game:GetService("StarterGui").UI
local gui = ui.GamemodesScreen
assert(gui:GetAttribute("Version") == "InkShotGamemodes", "GamemodesScreen is not the InkShot template")
local screen = gui.Screen
local arcade = screen.Arcade
local competitive = screen.Competitive
local tdm = arcade.TeamDeathmatchCard
local report = {}
local function say(s)
	table.insert(report, s)
end

local LIME = Color3.fromRGB(178, 240, 44)
local CHIP_TOP, CHIP_BOTTOM, CHIP_TEXT = Color3.fromRGB(230, 255, 116), Color3.fromRGB(169, 228, 44), Color3.fromRGB(26, 26, 26)
local QUEUES = {
	{ "Competitive", "Duel1v1Card", "Duels1v1" },
	{ "Competitive", "Duo2v2Card", "Duels2v2" },
	{ "Competitive", "Trio3v3Card", "Duels3v3" },
	{ "Competitive", "Squad4v4Card", "Duels4v4" },
	{ "Arcade", "CaptureTheFlagCard", "QuickCaptureTheFlag" },
	{ "Arcade", "TeamDeathmatchCard", "QuickTeamDeathmatch" },
	{ "Arcade", "FreeForAllCard", "QuickFreeForAll" },
}

-- the chip's text width at 13.8 design px (Montserrat Black, letter-spacing 0.2 px in the mock-up)
local chipFont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local params = Instance.new("GetTextBoundsParams")
params.Text = "SEARCHING 0:00"
params.Font = chipFont
params.Size = 13.8
params.Width = 10000
local textW = TextService:GetTextBoundsAsync(params).X + 0.2 * 13
local CHIP_W = math.ceil(textW + 16)
say(string.format("chip text %.1f px -> chip %d x 22 design px", textW, CHIP_W))

local recording = CHS:TryBeginRecording("mm-gm Gamemodes template: CTF card, QueueIds, SEARCHING chips")
local ok, err = pcall(function()
	-- 0. park the template as it was
	local drafts = ui:FindFirstChild("Drafts")
	if drafts ~= nil and drafts:FindFirstChild("GamemodesScreen_PreMatchmaking") == nil and arcade:FindFirstChild("GunGameCard") ~= nil then
		local copy = gui:Clone()
		copy.Name = "GamemodesScreen_PreMatchmaking"
		copy.Enabled = false
		copy:SetAttribute("Parked", "2026-10-20 mm-gm: the live GamemodesScreen before the matchmaking build (Gun Game card, TDM Join strip); reference/matchmaking/build/gm/CHANGES.md")
		copy.Parent = drafts
		say("parked Drafts.GamemodesScreen_PreMatchmaking")
	end

	-- the TDM card's chip and outline are the SEARCHING chip's and outline's build
	local chipSource = tdm:FindFirstChild("NowPlaying")
	local glowSource = tdm:FindFirstChild("JoinGlow")
	local chipTemplate = if chipSource ~= nil then chipSource:Clone() else nil
	local glowTemplate = if glowSource ~= nil then glowSource:Clone() else nil
	if chipTemplate == nil then
		local existing = competitive.Duel1v1Card:FindFirstChild("SearchChip")
		chipTemplate = if existing ~= nil then existing:Clone() else nil
	end
	if glowTemplate == nil then
		local existing = competitive.Duel1v1Card:FindFirstChild("SearchGlow")
		glowTemplate = if existing ~= nil then existing:Clone() else nil
	end
	assert(chipTemplate ~= nil and glowTemplate ~= nil, "no chip / outline to build from")

	-- 1. Gun Game -> Capture the Flag
	local card = arcade:FindFirstChild("GunGameCard") or arcade:FindFirstChild("CaptureTheFlagCard")
	assert(card ~= nil, "no GunGameCard / CaptureTheFlagCard")
	card.Name = "CaptureTheFlagCard"
	card:SetAttribute("ModeId", "CaptureTheFlag")
	card:SetAttribute("Playable", false)
	card:SetAttribute("Figma", "962:343 Capture the Flag")
	for _, name in { "Sniper", "Pistol", "Pistol2" } do
		local old = card:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
			say("removed " .. name)
		end
	end
	local function picture(parent, name, image, px, py, sx, sy, z, tint, transparency)
		local label = parent:FindFirstChild(name)
		if label == nil then
			label = Instance.new("ImageLabel")
			label.Name = name
		end
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Position = UDim2.fromScale(px, py)
		label.Size = UDim2.fromScale(sx, sy)
		label.ZIndex = z
		label.Image = image
		label.ImageColor3 = tint or Color3.new(1, 1, 1)
		label.ImageTransparency = transparency or 0
		label.ScaleType = Enum.ScaleType.Stretch
		label.Parent = parent
		return label
	end
	-- the TDM card's splat art (white, tinted), at the Figma spots (-23, -2) and (236, 8), 190 px frames in a 393 x 210 card
	local W, H = 393, 210
	picture(card, "SplatMagenta", "rbxassetid://133013893604591", 72 / W, 93 / H, 192 / W, 192 / H, 3, Color3.fromRGB(236, 40, 206), 0.05)
	picture(card, "SplatLime", "rbxassetid://95535022922522", 331 / W, 103 / H, 192 / W, 192 / H, 4, Color3.fromRGB(150, 226, 16), 0.05)
	local flags = card:FindFirstChild("CrossedFlags")
	if flags == nil then
		flags = Instance.new("Frame")
		flags.Name = "CrossedFlags"
	end
	flags.AnchorPoint = Vector2.new(0.5, 0.5)
	flags.BackgroundTransparency = 1
	flags.BorderSizePixel = 0
	flags.Position = UDim2.fromScale(0.5, 0.5)
	flags.Size = UDim2.fromScale(1, 1)
	flags.ZIndex = 5
	flags:SetAttribute("Figma", "1174:12 Crossed Flags (Flag Lime 1174:13 rotated 18, Flag Magenta 1174:21 rotated -18)")
	flags.Parent = card
	-- render boxes (with the drop shadow) in the card, design px: lime (40.54, 1.21, 189.77 x 243.70), magenta (162.69, ...)
	picture(flags, "FlagLime", "rbxassetid://72444788517234", (40.5387 + 94.8835) / W, (1.2121 + 121.8492) / H, 189.767 / W, 243.6983 / H, 1)
	picture(flags, "FlagMagenta", "rbxassetid://118529287936074", (162.6943 + 94.8835) / W, (1.2121 + 121.8492) / H, 189.767 / W, 243.6983 / H, 2)
	-- texts: the TDM card's title size (Figma 33 px, stroke 3, shadow 3.08) at the Figma box (46, 58.54, 301 x 40)
	local function texts(frame, text, thickness)
		for _, labelName in { "Shadow", "Text" } do
			local label = frame:FindFirstChild(labelName)
			if label ~= nil and label:IsA("TextLabel") then
				label.Text = text
				local stroke = label:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil and thickness ~= nil then
					stroke:SetAttribute("BaseThickness", thickness)
					stroke.Thickness = thickness
				end
			end
		end
	end
	local title = card.Title
	title.Position = UDim2.fromScale(0.5, 0.3738)
	title.Size = UDim2.fromScale(301 * 1.0722 / W, 0.1914)
	title.Shadow.Position = UDim2.fromScale(0.5, 0.5766)
	texts(title, "Capture the Flag", 3)
	local subtitle = card.Subtitle
	subtitle.Position = UDim2.fromScale(0.5, subtitle.Position.Y.Scale)
	subtitle.Size = UDim2.fromScale(249 * 1.074 / W, subtitle.Size.Y.Scale)
	texts(subtitle, "Steal the enemy flag to score!", nil)
	say("CaptureTheFlagCard: art + texts")

	-- 3. Team Deathmatch queues now: its rotation strip goes
	for _, name in { "NowPlaying", "Live", "JoinGlow" } do
		local old = tdm:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
			say("TDM: removed " .. name)
		end
	end
	tdm:SetAttribute("Playable", false)

	-- 2 + 4. QueueIds, SEARCHING chips and outlines
	competitive.RankedCard:SetAttribute("QueueId", nil)
	for _, row in QUEUES do
		local section = screen[row[1]]
		local button = section[row[2]]
		button:SetAttribute("QueueId", row[3])
		local cw = button.Size.X.Scale * section.Size.X.Scale * 1920
		local ch = button.Size.Y.Scale * section.Size.Y.Scale * 1080
		local top = 0
		for _, child in button:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "SearchChip" and child.Name ~= "SearchGlow" then
				top = math.max(top, child.ZIndex)
			end
		end
		-- the outline: the card's own corner, lime 3 px inside
		local glow = button:FindFirstChild("SearchGlow") or glowTemplate:Clone()
		glow.Name = "SearchGlow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.fromScale(1, 1)
		glow.BackgroundTransparency = 1
		glow.ZIndex = top + 1
		glow.Visible = false
		glow:SetAttribute("Note", "the searched card's lime outline (G6), shown by the binder while MatchmakingController searches this card's QueueId")
		local cardCorner = button:FindFirstChildOfClass("UICorner")
		local glowCorner = glow:FindFirstChildOfClass("UICorner")
		if cardCorner ~= nil and glowCorner ~= nil then
			glowCorner.CornerRadius = cardCorner.CornerRadius
		end
		local glowStroke = glow:FindFirstChildOfClass("UIStroke")
		if glowStroke ~= nil then
			glowStroke.Color = LIME
			glowStroke.Transparency = 0
			glowStroke.Thickness = 3
			glowStroke:SetAttribute("BaseThickness", 3)
			glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			pcall(function()
				glowStroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			end)
		end
		glow.Parent = button
		-- the chip: 22 design px tall at (10, 11), lime gradient, Montserrat Black 13.8 px #1A1A1A
		local chip = button:FindFirstChild("SearchChip") or chipTemplate:Clone()
		chip.Name = "SearchChip"
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		chip.Position = UDim2.fromScale((10 + CHIP_W / 2) / cw, (11 + 11) / ch)
		chip.Size = UDim2.fromScale(CHIP_W / cw, 22 / ch)
		chip.ZIndex = top + 2
		chip.Visible = false
		chip:SetAttribute("Note", "SEARCHING m:ss on the searched card (G6), written by the binder (GamemodesController.GamemodesScreen:SetSearching)")
		local gradient = chip:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			gradient.Color = ColorSequence.new(CHIP_TOP, CHIP_BOTTOM)
			gradient.Rotation = 90
		end
		local label = chip:FindFirstChild("Label")
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = "SEARCHING 0:00"
			label.TextColor3 = CHIP_TEXT
			label.FontFace = chipFont
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale((CHIP_W - 16) / CHIP_W, 0.7273)
		end
		chip.Parent = button
		say(string.format("%s: QueueId %s, card %.0f x %.0f, chip/glow Z %d/%d", row[2], row[3], cw, ch, top + 2, top + 1))
	end
	chipTemplate:Destroy()
	glowTemplate:Destroy()

	-- 5. the switch
	gui:SetAttribute("Matchmaking", true)
	gui:SetAttribute("MatchmakingBuilt", "2026-10-20 mm-gm template_mm.lua (reference/matchmaking/build/gm)")
end)
if recording ~= nil then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err, 0)
end
say("recording: " .. tostring(recording))
return table.concat(report, "\n")
