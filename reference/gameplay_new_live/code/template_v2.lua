--!nocheck
-- GameplayNew template (2026-10-14, reference/gameplay_new/PLAN.md M2): StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew
-- = a clone of the live StarterGui.UI.GameplayHUDScreen with the parts the user's Figma frame replaces swapped for the
-- import (StarterGui.UI.Drafts.GameplayNewScreen_Import, Figma 753:492). Run once in Edit mode (HttpService + loadstring
-- from the build server). It changes nothing live: the swap (swap.lua) is separate.
--   removed: Top (old top bar + kill bar), HealthBar, WeaponPanel, KeyBar (old), Controls (old), Loadout, Abilities
--   added:   Top, Player, GunSlots, WeaponName, KeyBar, Controls (from the import), with the patches below
--   kept, moved: Top.GoalLabel (live goal line) under GameInfo; Controls.LobbyKey (live Lobby row) under Inspect;
--               KillFeed 82 px down (under the roster); Minimap 74 px up (above the player plate)
--   kept as is: ModeLabel (GameplayNew hides it every frame: the toast copies its look, the touch layout reads its box),
--               Actions (hidden: InkWarning copies its ReloadKey cap), Crosshair, KillFeed rows, banners, overlays, ...
local ASSETS = {
	SplatInk = "rbxassetid://138756381234402", -- white jelly splat (tinted with the team ink)
	SplatShine = "rbxassetid://133226544126915", -- its highlights (never tinted)
	DropInk = "rbxassetid://102169631671348",
	DropShine = "rbxassetid://100067657863965",
	SlotFill = "rbxassetid://130287955220731", -- the gun slot's white silhouette (reload rise / special charge)
}
local LIME = Color3.fromRGB(174, 238, 34)
local MAGENTA = Color3.fromRGB(255, 71, 231)
local OUTLINE = Color3.fromRGB(10, 7, 18)
local GHOST = Color3.fromRGB(244, 255, 208)
local DW, DH = 1920, 1080

local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local imp = drafts:FindFirstChild("GameplayNewScreen_Import")
assert(live and live:IsA("ScreenGui"), "no live GameplayHUDScreen")
assert(imp and imp:FindFirstChild("Screen"), "no Drafts.GameplayNewScreen_Import")
assert(live:GetAttribute("Layout") ~= "GameplayNew", "the live HUD is already GameplayNew")
assert(drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") == nil, "Drafts.GameplayHUDScreen_GameplayNew already exists")

local log = {}
local function note(s)
	table.insert(log, s)
end

-- Design rect (x, y, w, h at 1920 x 1080) of a GuiObject under `screen`, from Position / Size / AnchorPoint in scale
-- (the aspect locks hold exactly at the design size).
local function rectOf(g, screen)
	if g == screen then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local p = rectOf(g.Parent, screen)
	local w = g.Size.X.Scale * p.w + g.Size.X.Offset
	local h = g.Size.Y.Scale * p.h + g.Size.Y.Offset
	local x = p.x + g.Position.X.Scale * p.w + g.Position.X.Offset - g.AnchorPoint.X * w
	local y = p.y + g.Position.Y.Scale * p.h + g.Position.Y.Offset - g.AnchorPoint.Y * h
	return { x = x, y = y, w = w, h = h }
end
-- Place `g` (anchored 0.5, 0.5) at design rect `r` inside `parent`.
local function setRect(g, parent, r, screen)
	local p = rectOf(parent, screen)
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	g.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
end
local function corner(parent, scale, offset)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, offset or 0)
	c.Parent = parent
	return c
end
local function stroke(parent, thickness, color)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or OUTLINE
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end

local recording = CHS:TryBeginRecording("GameplayNew template")
local ok, err = pcall(function()
	local tpl = live:Clone()
	tpl.Name = "GameplayHUDScreen_GameplayNew"
	tpl.Enabled = false
	local screen = tpl:WaitForChild("Screen")
	local src = imp.Screen
	tpl.Parent = drafts -- rects need the tree; nothing here is enabled or live

	-- the live parts kept: their design rects before their old parents go
	local goal = screen:FindFirstChild("Top") and screen.Top:FindFirstChild("GoalLabel")
	local lobby = screen:FindFirstChild("Controls") and screen.Controls:FindFirstChild("LobbyKey")
	local lobbyRect = lobby and rectOf(lobby, screen)
	local goalRect = goal and rectOf(goal, screen)
	local specialIcon, splashIcon
	local abilities = screen:FindFirstChild("Abilities")
	if abilities then
		local a1 = abilities:FindFirstChild("Ability1Btn")
		local a2 = abilities:FindFirstChild("Ability2Btn")
		specialIcon = a1 and a1:FindFirstChild("Icon") and a1.Icon.Image
		splashIcon = a2 and a2:FindFirstChild("Icon") and a2.Icon.Image
	end
	if goal then
		goal.Parent = nil
	end
	if lobby then
		lobby.Parent = nil
	end
	for _, name in { "Top", "HealthBar", "WeaponPanel", "KeyBar", "Controls", "Loadout", "Abilities" } do
		local old = screen:FindFirstChild(name)
		if old then
			old:Destroy()
			note("removed " .. name)
		end
	end
	-- the import's sections
	for _, name in { "Top", "Player", "GunSlots", "WeaponName", "KeyBar", "Controls" } do
		local part = src:FindFirstChild(name)
		assert(part, "import has no " .. name)
		local copy = part:Clone()
		copy.Parent = screen
		note("added " .. name)
	end
	local top, controls = screen.Top, screen.Controls

	-- (C5) the live goal line, small, under "TDM 5v5" (GameInfo ends at y 201)
	if goal then
		goal.Parent = top
		local h = 22
		local w = goalRect.w * h / math.max(goalRect.h, 1)
		setRect(goal, top, { x = 955.5 - w / 2, y = 204, w = w, h = h }, screen)
		note(string.format("GoalLabel moved under GameInfo (%dx%d)", w, h))
	end
	-- (D16) the live Lobby row, under Inspect, right edge on the column's (x 1890)
	if lobby then
		lobby.Parent = controls
		setRect(lobby, controls, { x = 1890 - lobbyRect.w, y = 667, w = lobbyRect.w, h = 46 }, screen)
		note("LobbyKey moved under Inspect")
	end
	-- the kill feed under the roster, the minimap card above the player plate
	local feed = screen:FindFirstChild("KillFeed")
	if feed then
		feed.Position = feed.Position + UDim2.fromScale(0, 82 / DH)
		note("KillFeed +82 px")
	end
	local map = screen:FindFirstChild("Minimap")
	if map then
		map.Position = map.Position - UDim2.fromScale(0, 74 / DH)
		note("Minimap -74 px")
	end

	-- the roster cards: tintable splat, native HP bar, round headshot, the X
	for _, team in { "Ally", "Enemy" } do
		local group = top:FindFirstChild(team)
		for index = 1, 5 do
			local card = group and group:FindFirstChild(team .. index)
			if not card then
				continue
			end
			local ink = if team == "Ally" then LIME else MAGENTA
			local cr = rectOf(card, screen)
			local splat = card:FindFirstChild("Splat")
			local well = splat and splat:FindFirstChild("Well")
			local baseZ = well and well.ZIndex or 3
			for _, child in splat:GetChildren() do
				if child.Name == "Rim" or child.Name == "Rim2" or child.Name == "Body" then
					child:Destroy()
				end
			end
			local inkArt = Instance.new("ImageLabel")
			inkArt.Name = "Ink"
			inkArt.BackgroundTransparency = 1
			inkArt.Image = ASSETS.SplatInk
			inkArt.ImageColor3 = ink
			inkArt.ZIndex = math.max(1, baseZ - 2)
			local depth = Instance.new("UIGradient") -- the Figma body's light top / darker bottom
			depth.Rotation = 90
			depth.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205))
			depth.Parent = inkArt
			inkArt.Parent = splat
			setRect(inkArt, splat, { x = cr.x - 11, y = cr.y - 11, w = 130, h = 130 }, screen)
			local shine = Instance.new("ImageLabel")
			shine.Name = "Shine"
			shine.BackgroundTransparency = 1
			shine.Image = ASSETS.SplatShine
			shine:SetAttribute("NoTint", true)
			shine.ZIndex = math.max(1, baseZ - 1)
			shine.Parent = splat
			setRect(shine, splat, { x = cr.x - 11, y = cr.y - 11, w = 130, h = 130 }, screen)
			for d = 1, 4 do
				local drop = splat:FindFirstChild("Drop" .. d)
				if drop and drop:IsA("ImageLabel") then
					drop.Image = ASSETS.DropInk
					drop.ImageColor3 = ink
					local ds = Instance.new("ImageLabel")
					ds.Name = "Shine"
					ds.BackgroundTransparency = 1
					ds.Image = ASSETS.DropShine
					ds:SetAttribute("NoTint", true)
					ds.AnchorPoint = Vector2.new(0.5, 0.5)
					ds.Position = UDim2.fromScale(0.5, 0.5)
					ds.Size = UDim2.fromScale(1, 1)
					ds.ZIndex = drop.ZIndex + 1
					ds.Parent = drop
				end
			end
			if well then
				local avatar = well:FindFirstChild("Avatar")
				if avatar and avatar:IsA("ImageLabel") then
					avatar.AnchorPoint = Vector2.new(0.5, 0.5)
					avatar.Position = UDim2.fromScale(0.5, 0.5)
					avatar.Size = UDim2.fromScale(1, 1)
					avatar.ScaleType = Enum.ScaleType.Crop
					corner(avatar, 0.5, 0)
				end
				local x = Instance.new("TextLabel")
				x.Name = "X"
				x.BackgroundTransparency = 1
				x.AnchorPoint = Vector2.new(0.5, 0.5)
				x.Position = UDim2.fromScale(0.5, 0.5)
				x.Size = UDim2.fromScale(0.95, 0.95)
				x.Font = Enum.Font.FredokaOne
				x.Text = "X"
				x.TextScaled = true
				x.TextColor3 = Color3.new(1, 1, 1)
				x.ZIndex = (avatar and avatar.ZIndex or well.ZIndex) + 2
				x.Visible = false
				stroke(x, 3)
				x.Parent = well
			end
			local hpOld = card:FindFirstChild("HP")
			local hpZ = hpOld and hpOld.ZIndex or baseZ
			if hpOld then
				hpOld:Destroy()
			end
			local hp = Instance.new("Frame")
			hp.Name = "HP"
			hp.BackgroundColor3 = Color3.new(0, 0, 0)
			hp.BorderSizePixel = 0
			hp.ClipsDescendants = true
			hp.ZIndex = hpZ
			corner(hp, 0.5, 0)
			stroke(hp, 1.5, Color3.new(0, 0, 0))
			hp.Parent = card
			setRect(hp, card, { x = cr.x + 13, y = cr.y + 101, w = 81, h = 7 }, screen)
			for _, name in { "Trail", "Fill" } do
				local bar = Instance.new("Frame")
				bar.Name = name
				bar.AnchorPoint = Vector2.new(0, 0.5)
				bar.Position = UDim2.fromScale(0, 0.5)
				bar.Size = UDim2.fromScale(if name == "Fill" then 0.654 else 0.654, 1)
				bar.BorderSizePixel = 0
				bar.ZIndex = hpZ + (if name == "Fill" then 2 else 1)
				bar.BackgroundColor3 = if name == "Fill" then Color3.new(1, 1, 1) else GHOST
				corner(bar, 0.5, 0)
				if name == "Fill" then
					local g = Instance.new("UIGradient")
					g.Color = ColorSequence.new(Color3.fromRGB(218, 250, 25), Color3.fromRGB(106, 241, 5))
					g.Parent = bar
				end
				bar.Parent = hp
			end
		end
	end

	-- the player plate: a round-cornered headshot in the Pfp
	local player = screen.Player
	local pfp = player:FindFirstChild("Pfp")
	if pfp then
		local avatar = Instance.new("ImageLabel")
		avatar.Name = "Avatar"
		avatar.BackgroundTransparency = 1
		avatar.ScaleType = Enum.ScaleType.Crop
		avatar.ZIndex = pfp.ZIndex + 1
		corner(avatar, 0.08, 0)
		avatar.Parent = pfp
		setRect(avatar, pfp, { x = 41, y = 949, w = 88, h = 88 }, screen)
	end

	-- the gun slots: the reload / charge fill (the slot's silhouette clipped from the bottom), READY and the lock seconds
	local slots = screen.GunSlots
	for index = 1, 4 do
		local slot = slots:FindFirstChild("Slot" .. index)
		if not slot then
			continue
		end
		local shape = slot:FindFirstChild("Shape")
		local render = slot:FindFirstChild("Render")
		local z = (shape and shape.ZIndex or slot.ZIndex) + 1
		local clip = Instance.new("Frame")
		clip.Name = "FillClip"
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.AnchorPoint = Vector2.new(0.5, 1)
		clip.Position = UDim2.fromScale(0.5, 1)
		clip.Size = UDim2.fromScale(1, 0)
		clip.ZIndex = z
		clip.Visible = false
		local art = Instance.new("ImageLabel")
		art.Name = "FillArt"
		art.BackgroundTransparency = 1
		art.Image = ASSETS.SlotFill
		art.ImageColor3 = LIME
		art.ImageTransparency = 0.5
		art.AnchorPoint = Vector2.new(0.5, 1)
		art.Position = UDim2.fromScale(0.5, 1)
		art.Size = UDim2.fromScale(0.96, 1)
		art.ZIndex = z
		art.Parent = clip
		clip.Parent = slot
		if render then
			render.ZIndex = math.max(render.ZIndex, z + 1)
		end
		if index == 4 then
			if render and specialIcon then
				render.Image = specialIcon
				render.ScaleType = Enum.ScaleType.Fit
			end
			slot:SetAttribute("IconDefault", specialIcon or "")
			slot:SetAttribute("Icon_InkTempest", specialIcon or "")
			slot:SetAttribute("Icon_TidalSlam", splashIcon or specialIcon or "")
			for _, spec in { { "Ready", "READY", UDim2.fromScale(0.5, 0.86), UDim2.fromScale(0.62, 0.15) }, { "Lock", "5", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.42) } } do
				local t = Instance.new("TextLabel")
				t.Name = spec[1]
				t.BackgroundTransparency = 1
				t.AnchorPoint = Vector2.new(0.5, 0.5)
				t.Position = spec[3]
				t.Size = spec[4]
				t.Font = Enum.Font.FredokaOne
				t.Text = spec[2]
				t.TextScaled = true
				t.TextColor3 = Color3.new(1, 1, 1)
				t.ZIndex = z + 4
				t.Visible = false
				stroke(t, if spec[1] == "Lock" then 4 else 2.5)
				t.Parent = slot
			end
		end
	end

	tpl:SetAttribute("Layout", "GameplayNew")
	tpl:SetAttribute("Version", "GameplayNewV1")
	tpl:SetAttribute("FigmaNode", "GameplayNew 753:492 (2026-10-14) + the live kill feed, crosshair, minimap, banners, goal line, Lobby row")
	-- every GuiObject anchored 0.5, 0.5 except the parts the binders move from an edge (fills, sweeps)
	local off = 0
	for _, d in tpl:GetDescendants() do
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			off += 1
		end
	end
	note("anchors not 0.5,0.5 (fills / bars / live parts): " .. off)
	note("descendants: " .. #tpl:GetDescendants())
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local leftover = drafts:FindFirstChild("GameplayHUDScreen_GameplayNew")
	if leftover then
		leftover:Destroy()
	end
	return "FAILED: " .. tostring(err)
end
return table.concat(log, "\n")
