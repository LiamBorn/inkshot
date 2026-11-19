-- template_final.lua (2026-10-21, DeathScreenFinal lead): builds StarterGui.UI.Drafts.SplattedScreen_Final from the
-- live InkShot SplattedScreen (jelly SPAWN) + the parked 10-17 Figma SPAWN face, as reference/deathscreen_final/build/
-- CONTRACT.md "Template contract" says. Run once in Edit (refuses if SplattedScreen_Final exists).
assert(game.PlaceId == 116196356143708, "not the WIP place")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local UI = game.StarterGui.UI
local drafts = UI.Drafts
local live = UI.SplattedScreen
assert(live:GetAttribute("Layout") == "InkShot" and live:GetAttribute("Spawn") == "Lobby", "live template is not the InkShot jelly one")
local parked = drafts:FindFirstChild("SplattedScreen_InkShotFigmaSpawn")
assert(parked, "Drafts.SplattedScreen_InkShotFigmaSpawn missing")
assert(drafts:FindFirstChild("SplattedScreen_Final") == nil, "Drafts.SplattedScreen_Final exists: rename it first")

local S = 414.63 / 469 -- the splat group and the pill (ds.js FINAL.scale)
local DROPLET_S = 22.2 / 25
local CARD_CENTRE = Vector2.new(960.2, 834.1)
local CARD_SIZE = Vector2.new(582, 356)
local CARD_TL = CARD_CENTRE - CARD_SIZE / 2
local TILE_K = 960 / 640 -- tile picture px per design px (EditableImage: 960 x 540 for a 640 x 360 tile)
local DEPTH = {
	top = { 240, 240, 205, 205, 132, 117, 106, 97, 90, 88, 88, 88, 67, 65, 68, 84, 84, 84, 91, 97, 102, 103, 103, 103, 103, 103, 102, 102, 94, 89, 82, 72, 61, 58, 58, 58, 75, 88, 92, 90, 84, 74, 63, 57, 79, 84, 63, 67, 74, 78, 81, 85, 93, 101, 100, 85, 62, 53, 59, 70, 70, 70, 69, 72, 83, 93, 98, 96, 90, 80, 73, 72, 72, 65, 60, 62, 75, 90, 90, 90, 90, 90, 92, 103, 103, 93, 88, 103, 128, 128, 141, 160, 182, 214, 240, 240 },
	bottom = { 240, 240, 240, 240, 194, 181, 169, 177, 101, 102, 87, 61, 58, 59, 63, 70, 78, 85, 88, 87, 81, 71, 62, 56, 53, 55, 59, 67, 77, 86, 92, 96, 99, 99, 97, 94, 91, 86, 81, 75, 70, 66, 63, 61, 62, 64, 69, 76, 82, 86, 90, 92, 91, 90, 87, 83, 78, 72, 67, 62, 58, 55, 55, 57, 60, 64, 67, 71, 74, 76, 76, 74, 72, 70, 71, 75, 81, 87, 90, 88, 84, 77, 71, 65, 62, 62, 66, 74, 138, 154, 156, 186, 215, 240, 240, 240 },
	left = { 35, 35, 39, 46, 56, 69, 81, 92, 100, 103, 103, 98, 89, 72, 57, 56, 58, 49, 35, 30, 30, 30, 30, 36, 45, 59, 74, 85, 88, 86 },
	right = { 46, 53, 64, 76, 88, 94, 96, 94, 90, 90, 89, 61, 56, 54, 56, 59, 64, 71, 77, 84, 89, 93, 96, 96, 93, 89, 83, 75, 69, 66 },
}

local function cardPos(x: number, y: number): UDim2
	return UDim2.fromScale((x - CARD_TL.X) / CARD_SIZE.X, (y - CARD_TL.Y) / CARD_SIZE.Y)
end
local function cardSize(w: number, h: number): UDim2
	return UDim2.fromScale(w / CARD_SIZE.X, h / CARD_SIZE.Y)
end

local function build(): string
	local gui = live:Clone()
	gui.Name = "SplattedScreen_Final"
	gui.Enabled = false
	gui:SetAttribute("Spawn", "Final")
	gui:SetAttribute("Version", "DeathScreenFinal")
	gui:SetAttribute("BorderWave", true)
	gui:SetAttribute("SplatWiggle", true)
	gui:SetAttribute("Figma", "Splatoon UI › InkShot › DeathScreenFinal (1025:583)")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › DeathScreenFinal (1025:583)")
	gui:SetAttribute("Note", "(2026-10-21) DeathScreenFinal: SplattedScreenV2 binds it in its Final mode (Spawn = Final, a SplatCard.LobbyButton). Border = today's art, drawn by the Border.Wave strips (M14); the card centred at the bottom with SPAWN + LOBBY. reference/deathscreen_final/build/CHANGES.md")

	local screen = gui.Screen
	local border = screen.Border
	local card = screen.Board.SplatCard

	-- the old card's geometry (frame px) before anything moves
	local oldW, oldH = card:GetAttribute("DesignW") or 821, card:GetAttribute("DesignH") or 411
	local oldTL = Vector2.new(card.Position.X.Scale * 1920 - oldW / 2, card.Position.Y.Scale * 1080 - oldH / 2)
	local function oldCentre(p: GuiObject): Vector2
		return oldTL + Vector2.new(p.Position.X.Scale * oldW, p.Position.Y.Scale * oldH)
	end
	local function oldSize(p: GuiObject): Vector2
		return Vector2.new(p.Size.X.Scale * oldW, p.Size.Y.Scale * oldH)
	end
	local function place(p: GuiObject, centre: Vector2, size: Vector2)
		p.Position = cardPos(centre.X, centre.Y)
		p.Size = cardSize(size.X, size.Y)
	end

	-- the card itself: bottom centre
	card.Position = UDim2.fromScale(CARD_CENTRE.X / 1920, CARD_CENTRE.Y / 1080)
	card.Size = UDim2.fromScale(CARD_SIZE.X / 1920, CARD_SIZE.Y / 1080)
	card:SetAttribute("DesignW", CARD_SIZE.X)
	card:SetAttribute("DesignH", CARD_SIZE.Y)

	-- the splat group × 0.884 about the splat's centre (glosses / droplet at ds.js FINAL's Figma centres)
	local splat = card.Splat
	local splatOld = oldCentre(splat)
	local splatNew = Vector2.new(876.3, 784.6)
	local outline = card.SplatOutline
	place(outline, splatNew + (oldCentre(outline) - splatOld) * S, oldSize(outline) * S)
	place(splat, splatNew, oldSize(splat) * S)
	place(card.LeftGloss, Vector2.new(933.7, 848.5), oldSize(card.LeftGloss) * S)
	place(card.BottomGloss, Vector2.new(967.6, 729.1), oldSize(card.BottomGloss) * S)
	place(card.TopGloss, Vector2.new(733.8, 841.2), oldSize(card.TopGloss) * S)
	place(card.Droplet, Vector2.new(693.4, 837.7), oldSize(card.Droplet) * DROPLET_S)

	-- SPLATTED BY: the pill × 0.884, its words their size (label box ÷ 0.884), shifted as drawn
	local tag = card.SplattedBy
	place(tag, Vector2.new(875.5, 694.8), oldSize(tag) * S)
	local pill = tag.Pill
	for _, d in pill:GetDescendants() do
		if d:IsA("UICorner") and d.CornerRadius.Offset > 0 then
			d.CornerRadius = UDim.new(d.CornerRadius.Scale, d.CornerRadius.Offset * S)
		end
	end
	local tagLabel = pill.Label
	tagLabel.Size = UDim2.fromScale(tagLabel.Size.X.Scale / S, tagLabel.Size.Y.Scale / S)
	tagLabel.Position = UDim2.fromScale(0.5 - 4 / (300 * S), tagLabel.Position.Y.Scale)

	-- the texts keep their sizes; their boxes narrow as drawn
	place(card.KillerName, Vector2.new(871.3, 772), Vector2.new(254, oldSize(card.KillerName).Y))
	place(card.WeaponLine, Vector2.new(876.3, 816.6), Vector2.new(266, oldSize(card.WeaponLine).Y))
	place(card.KillerGun, Vector2.new(1124.2, 784.2), Vector2.new(254.3, 256.4))

	-- gone, as drawn (D7)
	card.AvatarWell:Destroy()
	card.KillerHealth:Destroy()

	-- SPAWN: the parked 10-17 Figma face + Drop + Fill + Key line (D2, D3, D5)
	card.SpawnButton:Destroy()
	local spawn = parked.Screen.Board.SplatCard.SpawnButton:Clone()
	spawn.Name = "SpawnButton"
	spawn:SetAttribute("Kind", "Spawn")
	spawn:SetAttribute("Note", "(2026-10-21) SPAWN, the flat DeathScreenFinal face: dark lime with a lime Fill growing while it waits (D3), lime once it can be pressed; Key = the Jump key line (SplattedScreenV2 Final mode)")
	spawn.Parent = card
	place(spawn, Vector2.new(806.5, 962.2), Vector2.new(275, 100))
	local keyCap = spawn:FindFirstChild("KeyCap")
	if keyCap then
		keyCap:Destroy()
	end
	local face = spawn.Face
	face.ZIndex = 1
	-- no drop under the face: the Figma faces have no effects (ds-import, 2026-10-21)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.ZIndex = 2
	fill:SetAttribute("Note", "(D3) the lime fill: SplattedScreenV2 grows it from the face's left edge while SPAWN waits")
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = face.UICorner.CornerRadius
	fillCorner.Parent = fill
	local fillGradient = face.UIGradient:Clone()
	fillGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("E1FF98")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("AFFF00")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("72CC00")),
	})
	fillGradient.Parent = fill
	local fillStroke = Instance.new("UIStroke")
	fillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	fillStroke.Color = Color3.new(1, 1, 1)
	fillStroke.Transparency = 0.65
	fillStroke.Thickness = 1.5
	fillStroke:SetAttribute("BaseThickness", 1.5)
	fillStroke.Parent = fill
	fill.Parent = spawn
	spawn.Shine.ZIndex = 3
	local label = spawn.Label
	label.ZIndex = 4
	-- the import's measured boxes (Figma 1025:733): the word's ink 7.7 px above the face's centre, the key line's 28 below
	label.Position = UDim2.fromScale(0.5004, 0.408)
	label.Size = UDim2.fromScale(0.8582, 0.462)
	local key = label.Text:Clone()
	key.Name = "Key"
	key.Text = "[SPACE]"
	key.TextColor3 = Color3.new(1, 1, 1)
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.fromScale(0.5036, 0.770)
	key.Size = UDim2.fromScale(0.8582, 0.231) -- Fredoka 20 x 1.155
	key.ZIndex = 4
	key:SetAttribute("Note", "(D5) the key line: \"[\" .. the Jump key .. \"]\", none on touch (SplattedScreenV2 SetRespawnKey)")
	local keyStroke = key:FindFirstChildOfClass("UIStroke")
	if keyStroke == nil then
		keyStroke = Instance.new("UIStroke")
		keyStroke.Parent = key
	end
	keyStroke.Color = Color3.fromHex("0A0712")
	keyStroke.Transparency = 0.15
	keyStroke.Thickness = 2.5
	keyStroke:SetAttribute("BaseThickness", 2.5)
	keyStroke.Enabled = false
	key.Parent = spawn
	spawn.Seconds.ZIndex = 5

	-- LOBBY: the same flat button with the grey face as drawn, "LOBBY", "[L]" (D8)
	local lobby = spawn:Clone()
	lobby.Name = "LobbyButton"
	lobby:SetAttribute("Kind", "Lobby")
	lobby:SetAttribute("Note", "(2026-10-21) LOBBY: one press leaves the match (RequestLeaveMatch via MatchHud); dimmed while your combat lock runs (D9), \"IN COMBAT\" in red on the key line if pressed then (SplattedScreenV2 Final mode)")
	lobby.Fill:Destroy()
	lobby.Seconds:Destroy()
	lobby.Face.UIGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("FFFFFF")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("969696")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("555555")),
	})
	lobby.Label.Position = UDim2.fromScale(0.5004, 0.408)
	lobby.Key.Position = UDim2.fromScale(0.5018, 0.770)
	for _, t in lobby.Label:GetChildren() do
		if t:IsA("TextLabel") then
			t.Text = "LOBBY"
		end
	end
	lobby.Key.Text = "[L]"
	lobby.Key:SetAttribute("Note", "(D8) \"[\" .. the Lobby key .. \"]\" (L; Y on a pad; none on touch); turns red \"IN COMBAT\" with its UIStroke on a refused press (SplattedScreenV2 SetLobbyKey)")
	lobby.Parent = card
	place(lobby, Vector2.new(1112.5, 962.2), Vector2.new(275, 100))

	-- the border's wave (M14): 20 px strips of the same tile pictures, each anchored at its screen edge by the binder
	local wave = Instance.new("Frame")
	wave.Name = "Wave"
	wave.AnchorPoint = Vector2.new(0.5, 0.5)
	wave.Position = UDim2.fromScale(0.5, 0.5)
	wave.Size = UDim2.fromScale(1, 1)
	wave.BackgroundTransparency = 1
	wave.BorderSizePixel = 0
	wave.ZIndex = 0
	for k, v in { Slice = 20, Reach = 240, Amp = 10, L1 = 760, T1 = 2.6, L2 = 430, T2 = 3.7, From = 0.62, In = 0.5, Strips = 252 } do
		wave:SetAttribute(k, v)
	end
	wave:SetAttribute("Note", "(2026-10-21, M14) the border cut into 20 px strips (top / bottom 96, sides 30): each shows a slice of its tile's pictures (tint + Shine) and stretches from its screen edge by the wave (SplattedScreenV2 Final mode). Depth = design px of slime in the strip. The 8 tiles are hidden while the strips draw the border; BorderWave = false on the ScreenGui shows the tiles again.")
	local count = 0
	local function strip(name: string, edge: string, index: number, along: number, depth: number, tileName: string, offset: Vector2, rectSize: Vector2, position: UDim2, size: UDim2)
		local tile = border[tileName]
		local s = Instance.new("ImageLabel")
		s.Name = name
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.Image = tile.Image
		s.ImageColor3 = tile.ImageColor3
		s.ImageTransparency = tile.ImageTransparency
		s.ResampleMode = tile.ResampleMode
		s.ScaleType = Enum.ScaleType.Stretch
		s.ImageRectOffset = offset
		s.ImageRectSize = rectSize
		s.Position = position
		s.Size = size
		s.ZIndex = 0
		s:SetAttribute("Edge", edge)
		s:SetAttribute("Index", index)
		s:SetAttribute("Along", along)
		s:SetAttribute("Depth", depth)
		s:SetAttribute("Tile", tileName)
		s:SetAttribute("InkTint", true)
		local shineSource = tile:FindFirstChild("Shine")
		local sh = Instance.new("ImageLabel")
		sh.Name = "Shine"
		sh.AnchorPoint = Vector2.new(0.5, 0.5)
		sh.BackgroundTransparency = 1
		sh.BorderSizePixel = 0
		sh.Image = shineSource.Image
		sh.ImageColor3 = shineSource.ImageColor3
		sh.ImageTransparency = shineSource.ImageTransparency
		sh.ResampleMode = shineSource.ResampleMode
		sh.ScaleType = Enum.ScaleType.Stretch
		sh.ImageRectOffset = offset
		sh.ImageRectSize = rectSize
		sh.Position = UDim2.fromScale(0.5, 0.5)
		sh.Size = UDim2.fromScale(1, 1)
		sh.ZIndex = 1
		sh:SetAttribute("NoTint", true)
		sh.Parent = s
		s.Parent = wave
		count += 1
	end
	for i = 1, 96 do
		local x0 = (i - 1) * 20
		local c = x0 // 640
		local lx = x0 - c * 640
		local along = x0 + 10
		strip(string.format("T%02d", i), "Top", i, along, DEPTH.top[i], "TileR0C" .. c, Vector2.new(lx * TILE_K, 0), Vector2.new(20 * TILE_K, 240 * TILE_K), UDim2.fromScale(along / 1920, 120 / 1080), UDim2.new(20 / 1920, 1, 240 / 1080, 0))
		strip(string.format("B%02d", i), "Bottom", i, along, DEPTH.bottom[i], "TileR2C" .. c, Vector2.new(lx * TILE_K, 120 * TILE_K), Vector2.new(20 * TILE_K, 240 * TILE_K), UDim2.fromScale(along / 1920, 960 / 1080), UDim2.new(20 / 1920, 1, 240 / 1080, 0))
	end
	for j = 1, 30 do
		local y0 = 240 + (j - 1) * 20
		local r = y0 // 360
		local ly = y0 - r * 360
		local along = y0 + 10
		strip(string.format("L%02d", j), "Left", j, along, DEPTH.left[j], "TileR" .. r .. "C0", Vector2.new(0, ly * TILE_K), Vector2.new(240 * TILE_K, 20 * TILE_K), UDim2.fromScale(120 / 1920, along / 1080), UDim2.new(240 / 1920, 0, 20 / 1080, 1))
		strip(string.format("R%02d", j), "Right", j, along, DEPTH.right[j], "TileR" .. r .. "C2", Vector2.new(400 * TILE_K, ly * TILE_K), Vector2.new(240 * TILE_K, 20 * TILE_K), UDim2.fromScale(1800 / 1920, along / 1080), UDim2.new(240 / 1920, 0, 20 / 1080, 1))
	end
	for _, t in border:GetChildren() do
		if t:IsA("ImageLabel") and string.match(t.Name, "^TileR%dC%d$") then
			t.Visible = false
		end
	end
	wave.Parent = border

	-- checks: every GuiObject anchored 0.5, 0.5
	local off = {}
	local classes = {}
	for _, d in gui:GetDescendants() do
		classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	gui.Parent = drafts
	local summary = {}
	for k, v in classes do
		table.insert(summary, k .. "=" .. v)
	end
	table.sort(summary)
	return string.format("built %s: %d strips; %s | anchors not 0.5,0.5: %d %s", gui:GetFullName(), count, table.concat(summary, ", "), #off, table.concat(off, "; "))
end

local recording = ChangeHistoryService:TryBeginRecording("DeathScreenFinal template")
local ok, result = pcall(build)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(result)
end
return result
