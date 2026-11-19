--[[
	template_inkshot.lua — builds StarterGui.UI.Drafts.SplattedScreen_InkShot, the runtime template of the InkShot death
	screen (2026-10-17; reference/deathscreen_inkshot/PLAN.md §9, build/CHANGES.md), from:
	  * the Figma import StarterGui.UI.Drafts.SplattedScreen_InkShotImport (Figma 1025:583: the card on a 16:9 Board),
	  * today's live template StarterGui.UI.SplattedScreen (its Border with the cut-out drips, its white tint card art
	    and its AvatarWell with the headshot clip), which the import does not replace (PLAN D1 A).
	Run once (Edit) through the build server. Refuses to overwrite an existing SplattedScreen_InkShot.
]]

local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI ~= nil, "StarterGui.UI missing")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts missing")
assert(drafts:FindFirstChild("SplattedScreen_InkShot") == nil, "Drafts.SplattedScreen_InkShot already exists (rename it _old first)")
local import = drafts:FindFirstChild("SplattedScreen_InkShotImport")
assert(import ~= nil and import:IsA("ScreenGui"), "Drafts.SplattedScreen_InkShotImport missing")
-- today's card: live before the swap, parked after it
local today = UI:FindFirstChild("SplattedScreen")
if today == nil or today:GetAttribute("Layout") == "InkShot" then
	today = drafts:FindFirstChild("SplattedScreen_Deathscreen")
end
assert(today ~= nil and today:FindFirstChild("Screen") ~= nil, "today's SplattedScreen template missing")
local oldScreen = today.Screen
local oldBorder = oldScreen:FindFirstChild("Border")
local oldCard = oldScreen:FindFirstChild("SplatCard")
assert(oldBorder ~= nil and oldCard ~= nil, "today's Border / SplatCard missing")

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local INK = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)
local CENTRE = Vector2.new(0.5, 0.5)

local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number, mode: Enum.ApplyStrokeMode)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency
	s.ApplyStrokeMode = mode
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
	return c
end

local function frame(name: string, parent: Instance, position: UDim2, size: UDim2, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = CENTRE
	f.Position = position
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function build(): (ScreenGui, { string })
	local notes = {}
	local gui = import:Clone()
	gui.Name = "SplattedScreen_InkShot"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- the border runs to the screen edges, as today's
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 0
	gui:SetAttribute("Layout", "InkShot")
	gui:SetAttribute("FullMotion", true)
	gui:SetAttribute("Figma", "Splatoon UI › InkShot › DeathScreen (1025:583)")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › DeathScreen (1025:583)")
	gui:SetAttribute("Note", "(2026-10-17) The InkShot death screen: SplattedScreenV2 binds it (Layout = InkShot). Border = today's (cut-out drips); the card from the Figma import, its splat / droplet / glosses / avatar well from today's card. reference/deathscreen_inkshot/build/CHANGES.md")
	local screen = gui:FindFirstChild("Screen") :: Frame
	local board = screen:FindFirstChild("Board") :: Frame
	local card = board:FindFirstChild("SplatCard") :: Frame
	assert(card ~= nil, "the import has no Board.SplatCard")

	-- 1. today's border (8 white tint tiles + Shine, Drips: 9 tint / Shine pairs with their stretch attributes)
	local border = oldBorder:Clone()
	border.ZIndex = 0
	border.Parent = screen
	board.ZIndex = 5 -- above the border, the flood panels and the droplet layer (Border.ZIndex + 1)
	card:SetAttribute("DesignW", math.floor(card.Size.X.Scale * 1920 + 0.5))
	card:SetAttribute("DesignH", math.floor(card.Size.Y.Scale * 1080 + 0.5))
	table.insert(notes, "border from " .. today:GetFullName())

	-- 2. the art painted with the killer's ink: today's white tint pictures (+ Shine), at the imported places
	for _, name in { "Splat", "SplatOutline", "LeftGloss", "BottomGloss", "TopGloss", "Droplet" } do
		local imported = card:FindFirstChild(name) :: GuiObject
		local source = oldCard:FindFirstChild(name) :: GuiObject
		assert(imported ~= nil and source ~= nil, "missing " .. name)
		local copy = source:Clone()
		copy.AnchorPoint = CENTRE
		copy.Position = imported.Position
		copy.Size = imported.Size
		copy.Rotation = imported.Rotation
		copy.ZIndex = imported.ZIndex
		imported:Destroy()
		copy.Parent = card
	end

	-- 3. today's avatar well (its round clip holds the Glyph and the killer's headshot Photo), at the imported place
	do
		local imported = card:FindFirstChild("AvatarWell") :: GuiObject
		local well = (oldCard:FindFirstChild("AvatarWell") :: GuiObject):Clone()
		well.AnchorPoint = CENTRE
		well.Position = imported.Position
		well.Size = imported.Size
		well.ZIndex = imported.ZIndex
		imported:Destroy()
		well.Parent = card
		-- the killer splatted while you watch: the HUD roster's "X" (FredokaOne, white there; red here) over the picture
		local x = Instance.new("TextLabel")
		x.Name = "KillerDown"
		x.AnchorPoint = CENTRE
		x.Position = UDim2.fromScale(0.5, 0.5)
		x.Size = UDim2.fromScale(0.86, 0.86)
		x.BackgroundTransparency = 1
		x.Text = "X"
		x.FontFace = FONT
		x.TextWrapped = true
		x.TextScaled = true
		x.TextColor3 = Color3.fromRGB(255, 70, 70)
		x.ZIndex = 10
		x.Visible = false
		x:SetAttribute("Note", "(2026-10-17) shown by SplattedScreenV2 when the killer is splatted while you watch (PLAN D8)")
		stroke(x, 5, INK, 0, Enum.ApplyStrokeMode.Contextual)
		x.Parent = well
	end

	-- 4. the gun spot: a box holding the picture (Render) and its glint (a white silhouette under a moving gradient)
	do
		local imported = card:FindFirstChild("KillerGun") :: GuiObject
		local box = frame("KillerGun", card, imported.Position, imported.Size, imported.ZIndex)
		box:SetAttribute("Note", "(2026-10-17) the killing item's picture: SplattedScreenV2 sets Render (the LoadoutSelect render, or a skinned 3D model) and Glint; the Figma placeholder blaster stays in Drafts.SplattedScreen_InkShotImport")
		imported:Destroy()
		local render = Instance.new("ImageLabel")
		render.Name = "Render"
		render.AnchorPoint = CENTRE
		render.Position = UDim2.fromScale(0.5, 0.5)
		render.Size = UDim2.fromScale(0.68, 0.53) -- the Ink Pistol's box, as a sample (the binder sizes each item)
		render.Rotation = -10
		render.BackgroundTransparency = 1
		render.ScaleType = Enum.ScaleType.Fit
		render.Image = "rbxassetid://107787265805588" -- sample: the Ink Pistol render
		render.ZIndex = box.ZIndex
		render.Parent = box
		local glint = render:Clone()
		glint.Name = "Glint"
		glint.Image = "rbxassetid://121538278476265" -- the Ink Pistol's white silhouette
		glint.ZIndex = box.ZIndex + 1
		glint.Visible = false
		local band = Instance.new("UIGradient")
		band.Rotation = 25
		band.Offset = Vector2.new(-1, 0)
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Parent = glint
		glint.Parent = box
	end

	-- 5. the weapon line reads on light inks (PLAN C3 / D12): a thin dark outline
	do
		local line = card:FindFirstChild("WeaponLine") :: TextLabel
		stroke(line, 2, INK, 0.45, Enum.ApplyStrokeMode.Contextual)
		line.Text = "Splatted by Ink Pistol"
		local name = card:FindFirstChild("KillerName") :: Frame
		name:SetAttribute("Note", "(2026-10-17) the killer's name: SplattedScreenV2 writes Shadow + Text")
	end

	-- 6. the HP bar: a native fill the binder sizes from the left (Figma's was a picture at 65 %), a ghost, a flash
	do
		local health = card:FindFirstChild("KillerHealth") :: Frame
		local track = health:FindFirstChild("Track") :: Frame
		local old = health:FindFirstChild("Fill")
		if old ~= nil then
			old:Destroy()
		end
		local ghost = frame("Ghost", health, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), track.ZIndex + 1)
		ghost.BackgroundColor3 = WHITE
		ghost.Visible = false
		corner(ghost, 0.5)
		local fill = frame("Fill", health, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), track.ZIndex + 2)
		fill.BackgroundColor3 = WHITE
		fill.BackgroundTransparency = 0
		corner(fill, 0.5)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90 -- Figma: #DAFA19 top -> #6AF105 bottom
		gradient.Color = ColorSequence.new(Color3.fromRGB(218, 250, 25), Color3.fromRGB(106, 241, 5))
		gradient.Parent = fill
		stroke(fill, 1.5, WHITE, 0.6, Enum.ApplyStrokeMode.Border)
		local flash = frame("Flash", fill, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), fill.ZIndex + 1)
		flash.BackgroundColor3 = WHITE
		corner(flash, 0.5)
		health:SetAttribute("Note", "(2026-10-17) the killer's live HP (SplattedScreenV2): Fill from the left, Ghost after a hit, Flash pulses at 25 % or less")
	end

	-- 7. SPAWN: the button is the face's rect (the corner number hangs over its top-right corner)
	do
		local button = card:FindFirstChild("SpawnButton") :: ImageButton
		local face = button:FindFirstChild("Face") :: Frame
		local bp, bs = button.Position, button.Size
		local function absolute(child: GuiObject): (Vector2, Vector2)
			local centre = Vector2.new(bp.X.Scale + (child.Position.X.Scale - 0.5) * bs.X.Scale, bp.Y.Scale + (child.Position.Y.Scale - 0.5) * bs.Y.Scale)
			local size = Vector2.new(child.Size.X.Scale * bs.X.Scale, child.Size.Y.Scale * bs.Y.Scale)
			return centre, size
		end
		local faceCentre, faceSize = absolute(face)
		local places = {}
		for _, child in button:GetChildren() do
			if child:IsA("GuiObject") then
				local c, s = absolute(child)
				places[child] = { c, s }
			end
		end
		button.Position = UDim2.fromScale(faceCentre.X, faceCentre.Y)
		button.Size = UDim2.fromScale(faceSize.X, faceSize.Y)
		for child, place in places do
			local c, s = place[1], place[2]
			child.Position = UDim2.fromScale(0.5 + (c.X - faceCentre.X) / faceSize.X, 0.5 + (c.Y - faceCentre.Y) / faceSize.Y)
			child.Size = UDim2.fromScale(s.X / faceSize.X, s.Y / faceSize.Y)
		end
		button.Image = ""
		button.BackgroundTransparency = 1
		button.AutoButtonColor = false
		-- the shine: a white band crossing the face (the lobby SPAWN's sweep), shown by the binder once SPAWN works
		local shine = frame("Shine", button, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), face.ZIndex + 1)
		shine.BackgroundColor3 = WHITE
		shine.BackgroundTransparency = 0
		shine.Visible = false
		corner(shine, 0.19)
		local band = Instance.new("UIGradient")
		band.Rotation = 20
		band.Offset = Vector2.new(-1, 0)
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.38, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.62, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Parent = shine
		local label = button:FindFirstChild("Label") :: GuiObject
		label.ZIndex = shine.ZIndex + 1
		local seconds = button:FindFirstChild("Seconds") :: GuiObject
		seconds.ZIndex = label.ZIndex + 2
		-- the Jump key on the left end, once SPAWN can be pressed (PLAN C4 / D10)
		local cap = frame("KeyCap", button, UDim2.fromScale((1291 - 1433.5) / 275 + 0.5, 0.5), UDim2.fromScale(76 / 275, 42 / 100), label.ZIndex + 3)
		cap.Rotation = -8
		cap.BackgroundTransparency = 0
		cap.BackgroundColor3 = Color3.fromRGB(242, 240, 250)
		cap.Visible = false
		corner(cap, 0.25)
		stroke(cap, 3, INK, 0, Enum.ApplyStrokeMode.Border)
		local key = Instance.new("TextLabel")
		key.Name = "Key"
		key.AnchorPoint = CENTRE
		key.Position = UDim2.fromScale(0.5, 0.5)
		key.Size = UDim2.fromScale(0.84, 0.62)
		key.BackgroundTransparency = 1
		key.FontFace = FONT
		key.TextWrapped = true
		key.TextScaled = true
		key.TextColor3 = INK
		key.Text = "SPACE"
		key.ZIndex = cap.ZIndex + 1
		key.Parent = cap
		button:SetAttribute("Note", "(2026-10-17) RESPAWN NOW: grey while it waits, lime once it works (SplattedScreenV2 writes Face's gradient, Label, Seconds, KeyCap, Shine)")
	end

	-- every GuiObject anchored at the centre
	local off = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	assert(#off == 0, "anchors not 0.5: " .. table.concat(off, ", "))
	return gui, notes
end

local recording = ChangeHistoryService:TryBeginRecording("InkShot death screen template")
local ok, result, notes = pcall(build)
if ok then
	result.Parent = drafts
end
if recording ~= nil then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "FAILED: " .. tostring(result)
end
local counts = {}
for _, d in result:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local parts = {}
for k, v in counts do
	table.insert(parts, k .. "=" .. v)
end
table.sort(parts)
return "built " .. result:GetFullName() .. " (" .. #result:GetDescendants() .. " descendants: " .. table.concat(parts, ", ") .. ") " .. table.concat(notes, "; ") .. " | " .. HttpService:JSONEncode(result:GetAttributes())