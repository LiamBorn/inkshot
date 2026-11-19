--!nocheck
-- GameplayHUDNew template (2026-10-16, reference/gameplay_hud_new/PLAN.md M5): StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew
-- = a clone of the live StarterGui.UI.GameplayHUDScreen (GameplayNew) with the parts the user's Figma frame replaces
-- swapped for the import (StarterGui.UI.Drafts.GameplayHUDNewScreen_Import, Figma 965:1066). Run once in Edit mode
-- (HttpService + loadstring from the lead's build server). It changes nothing live: the swap (swap.lua) is separate.
--   removed: Top, Player, GunSlots, WeaponName, KeyBar, Controls (GameplayNew's), Countdown, Callout, IncomingShot (old looks)
--   added:   AllyPoints, EnemyPoints, Top, Leading, CoinFeed, Player, GunSlots (+ WeaponName, Numbers), Abilities, KeyBar,
--            Version, Countdown (Count -> Number), Callout (Team + Rest), IncomingShot (Frame) > Indicator (NoTint)
--   kept, moved: Minimap onto the Figma MAP card's spot (Player.MapCard removed: the live card is the same design and
--            hosts the minimap), SpecialPrompt under the call-out (y 432); KillFeed stays under the pink roster (1507, 177)
--   kept as is: KillFeed, Crosshair, KillBanner, ToastSlot, EnemyInkBorder, EnemyHealthbar, Actions, ModeLabel, Overlays
--   ink: the roster / Points splats' baked lime / pink pictures become grey shading (tinted with the team ink) + a white
--        Gloss child (NoTint) (reference/gameplay_hud_new_figma_export/make_inkable.py; ids in ink_map below)
local INK = __INK_MAP__ -- [original asset id] = { Tint, Gloss?, Name }
local ICON_RAIN = "rbxassetid://86076751100347" -- Rain Cloud (Ability 2, SOON), the preview's icon
local LIME = Color3.fromRGB(172, 255, 0) -- the Figma inks (the binder paints the teams' real inks)
local PINK = Color3.fromRGB(255, 47, 228)
local OUTLINE = Color3.fromRGB(10, 7, 18)
local GHOST = Color3.fromRGB(244, 255, 208)
local DW, DH = 1920, 1080

local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local imp = drafts:FindFirstChild("GameplayHUDNewScreen_Import")
assert(live and live:IsA("ScreenGui"), "no live GameplayHUDScreen")
assert(imp and imp:FindFirstChild("Screen"), "no Drafts.GameplayHUDNewScreen_Import")
assert(live:GetAttribute("Layout") == "GameplayNew", "the live HUD is not GameplayNew: " .. tostring(live:GetAttribute("Layout")))
assert(drafts:FindFirstChild("GameplayHUDScreen_HUDNew") == nil, "Drafts.GameplayHUDScreen_HUDNew already exists")

local log = {}
local function note(s)
	table.insert(log, s)
end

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
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end
-- a baked lime / pink splat picture -> grey shading tinted `ink` + a white Gloss child that is never tinted
local function inkify(img, ink)
	local rec = INK[img.Image]
	if rec == nil then
		return false
	end
	img.Image = rec.Tint
	img.ImageColor3 = ink
	img:SetAttribute("InkTint", true)
	if rec.Gloss then
		local g = Instance.new("ImageLabel")
		g.Name = "Gloss"
		g.BackgroundTransparency = 1
		g.Image = rec.Gloss
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.fromScale(1, 1)
		g.ZIndex = img.ZIndex
		g:SetAttribute("NoTint", true)
		g.Parent = img
	end
	return true
end
-- a Frame section that should be clickable -> an ImageButton with the same box and children
local function toButton(frame)
	local b = Instance.new("ImageButton")
	b.Name = frame.Name
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Image = ""
	b.AnchorPoint = frame.AnchorPoint
	b.Position = frame.Position
	b.Size = frame.Size
	b.ZIndex = frame.ZIndex
	b.LayoutOrder = frame.LayoutOrder
	b.Rotation = frame.Rotation
	b.Visible = frame.Visible
	for k, v in frame:GetAttributes() do
		b:SetAttribute(k, v)
	end
	for _, c in frame:GetChildren() do
		c.Parent = b
	end
	b.Parent = frame.Parent
	frame:Destroy()
	return b
end

local recording = CHS:TryBeginRecording("GameplayHUDNew template")
local ok, err = pcall(function()
	local tpl = live:Clone()
	tpl.Name = "GameplayHUDScreen_HUDNew"
	tpl.Enabled = false
	local screen = tpl:WaitForChild("Screen")
	local src = imp.Screen
	tpl.Parent = drafts

	-- the live special icons (GameplayNew's slot 4) for the X ability
	local oldSlot4 = screen:FindFirstChild("GunSlots") and screen.GunSlots:FindFirstChild("Slot4")
	local icons = {
		Default = oldSlot4 and oldSlot4:GetAttribute("IconDefault") or "",
		InkTempest = oldSlot4 and oldSlot4:GetAttribute("Icon_InkTempest") or "",
		TidalSlam = oldSlot4 and oldSlot4:GetAttribute("Icon_TidalSlam") or "",
	}
	for _, name in { "Top", "Player", "GunSlots", "WeaponName", "KeyBar", "Controls", "Countdown", "Callout", "IncomingShot" } do
		local old = screen:FindFirstChild(name)
		if old then
			old:Destroy()
			note("removed " .. name)
		end
	end
	for _, name in { "AllyPoints", "EnemyPoints", "Top", "Leading", "CoinFeed", "Player", "GunSlots", "Abilities", "KeyBar", "Version", "Countdown", "Callout" } do
		local part = src:FindFirstChild(name)
		assert(part, "import has no " .. name)
		part:Clone().Parent = screen
		note("added " .. name)
	end
	-- (C8) the pink arc: IncomingShot (Frame) > Indicator, as drawn (DamageArcs reads IncomingShot.Indicator)
	do
		local art = src:FindFirstChild("IncomingShot")
		assert(art and art:IsA("ImageLabel"), "import has no IncomingShot picture")
		local holder = Instance.new("Frame")
		holder.Name = "IncomingShot"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = art.AnchorPoint
		holder.Position = art.Position
		holder.Size = art.Size
		holder.ZIndex = art.ZIndex
		holder.Visible = false
		for _, c in art:GetChildren() do
			if c:IsA("UIAspectRatioConstraint") then
				c:Clone().Parent = holder
			end
		end
		local indicator = art:Clone()
		for _, c in indicator:GetChildren() do
			c:Destroy()
		end
		indicator.Name = "Indicator"
		indicator.AnchorPoint = Vector2.new(0.5, 0.5)
		indicator.Position = UDim2.fromScale(0.5, 0.5)
		indicator.Size = UDim2.fromScale(1, 1)
		indicator.ZIndex = 1
		indicator.Visible = true
		-- (fix6.lua, user) the arc in the shooter's team ink: grey shading tinted by DamageArcs + a white Shine child
		indicator.Image = "rbxassetid://102899816913544"
		indicator.ImageColor3 = Color3.fromRGB(255, 131, 254)
		indicator:SetAttribute("NoTint", false)
		indicator:SetAttribute("JellyPop", true)
		local shine = Instance.new("ImageLabel")
		shine.Name = "Shine"
		shine.BackgroundTransparency = 1
		shine.Image = "rbxassetid://102152112221791"
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(0.5, 0.5)
		shine.Size = UDim2.fromScale(1, 1)
		shine.ZIndex = indicator.ZIndex + 1
		shine:SetAttribute("NoTint", true)
		shine.Parent = indicator
		indicator:SetAttribute("DW", 302) -- (fix2.lua) DamageArcs draws the arc at its Figma size and spot
		indicator:SetAttribute("DH", 77)
		indicator:SetAttribute("RingRadius", 67.5)
		indicator.Parent = holder
		holder.Parent = screen
		note("IncomingShot > Indicator (NoTint)")
	end
	-- (C7) the countdown: HudCallouts reads Countdown.Number and Countdown.Ring
	local countdown = screen.Countdown
	countdown.Count.Name = "Number"
	countdown.Visible = false
	screen.Callout.Visible = false

	-- the live minimap card onto the Figma MAP card's spot (the same design; it hosts the live minimap)
	local player = screen.Player
	local mapCard = player:FindFirstChild("MapCard")
	local map = screen:FindFirstChild("Minimap")
	if mapCard and map then
		local r = rectOf(mapCard, screen)
		local mr = rectOf(map, screen)
		local w = r.h * mr.w / mr.h
		setRect(map, screen, { x = r.x + r.w / 2 - w / 2, y = r.y, w = w, h = r.h }, screen)
		mapCard:Destroy()
		note(string.format("Minimap moved to the MAP card (%d,%d %dx%d)", r.x + r.w / 2 - w / 2, r.y, w, r.h))
		-- (fix1.lua) Player shrinks to what it still holds: the HP bar and its numbers
		local kids, x0, y0, x1, y1 = {}, math.huge, math.huge, -math.huge, -math.huge
		for _, c in player:GetChildren() do
			if c:IsA("GuiObject") then
				local cr = rectOf(c, screen)
				kids[c] = cr
				x0, y0 = math.min(x0, cr.x), math.min(y0, cr.y)
				x1, y1 = math.max(x1, cr.x + cr.w), math.max(y1, cr.y + cr.h)
			end
		end
		setRect(player, screen, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }, screen)
		local ar = player:FindFirstChildOfClass("UIAspectRatioConstraint")
		if ar then
			ar.AspectRatio = (x1 - x0) / (y1 - y0)
		end
		for c, cr in kids do
			setRect(c, player, cr, screen)
		end
	end
	-- (fix3.lua) the in-ink border's drips: a copy of the death screen's Border.Drips (same tile layout), oozed by HitInk
	local deathBorder = UI:FindFirstChild("SplattedScreen") and UI.SplattedScreen.Screen:FindFirstChild("Border")
	local drips = deathBorder and deathBorder:FindFirstChild("Drips")
	local inkBorder = screen:FindFirstChild("EnemyInkBorder")
	if drips and inkBorder and not inkBorder:FindFirstChild("Drips") then
		drips:Clone().Parent = inkBorder
	end
	-- the notification pill under the call-out
	local prompt = screen:FindFirstChild("SpecialPrompt")
	if prompt then
		local r = rectOf(prompt, screen)
		setRect(prompt, screen, { x = 960 - r.w / 2, y = 432 - r.h / 2, w = r.w, h = r.h }, screen)
		note("SpecialPrompt -> y 432")
	end

	-- (C13) the roster: splats in the team ink (shading + gloss), round headshots, the X, a pale hit trail
	local top = screen.Top
	local inked = 0
	for _, team in { "Ally", "Enemy" } do
		local ink = if team == "Ally" then LIME else PINK
		for index = 1, 6 do
			local card = top[team]:FindFirstChild(team .. index)
			if not card then
				continue
			end
			local splat = card.Splat
			for _, child in splat:GetChildren() do
				if child:IsA("ImageLabel") and inkify(child, ink) then
					inked += 1
				end
			end
			local well = splat:FindFirstChild("Well")
			if well then
				local avatar = well:FindFirstChild("Avatar")
				if avatar then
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
				x.ZIndex = 3
				x.Visible = false
				stroke(x, 3)
				x.Parent = well
			end
			local hp = card:FindFirstChild("HP")
			local fill = hp and hp:FindFirstChild("Fill")
			if fill then
				local trail = Instance.new("Frame")
				trail.Name = "Trail"
				trail.BackgroundColor3 = GHOST
				trail.BorderSizePixel = 0
				trail.AnchorPoint = fill.AnchorPoint
				trail.Position = fill.Position
				trail.Size = fill.Size
				trail.ZIndex = fill.ZIndex
				corner(trail, 0.5, 0)
				trail.Parent = hp
				fill.ZIndex += 1
			end
		end
	end
	-- (C16) the Points splats in the team ink too
	for _, name in { "AllyPoints", "EnemyPoints" } do
		local ink = if name == "AllyPoints" then LIME else PINK
		for _, child in screen[name]:GetChildren() do
			if child:IsA("ImageLabel") and inkify(child, ink) then
				inked += 1
			end
		end
	end
	note("splat pictures in team ink: " .. inked)

	-- (C11) the HP bar: Track / Trail / Fill are one-colour pictures; the binder crops Trail / Fill with a UIGradient
	for _, name in { "Trail", "Fill" } do
		local bar = player:FindFirstChild(name)
		if bar then
			local crop = Instance.new("UIGradient")
			crop.Name = "Crop"
			crop.Transparency = NumberSequence.new(0)
			crop.Parent = bar
		end
	end

	-- (C2) the gun slots: the Figma placeholder gun hides (the binder draws the real gun model), the slot numbers sit on
	-- GunSlots.Numbers above every slot
	local slots = screen.GunSlots
	for index = 1, 3 do
		local slot = slots:FindFirstChild("Slot" .. index)
		local render = slot and slot:FindFirstChild("Render")
		if render then
			render.ScaleType = Enum.ScaleType.Fit
		end
	end
	-- (C1) the ability icons: the special's from the live slot 4, the grenade from WeaponIcon (binder), Rain Cloud
	local abilities = screen.Abilities
	abilities:SetAttribute("IconDefault", icons.Default)
	abilities:SetAttribute("Icon_InkTempest", icons.InkTempest)
	abilities:SetAttribute("Icon_TidalSlam", icons.TidalSlam)
	abilities:SetAttribute("Icon_RainCloud", ICON_RAIN)
	for _, key in { "X", "G", "Z" } do
		local a = abilities:FindFirstChild("Ability" .. key)
		local icon = a and a:FindFirstChild("Icon")
		if icon then
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Image = if key == "X" then icons.Default elseif key == "Z" then ICON_RAIN else ""
		end
	end
	-- (M5-M8) the cooldown liquid: Clip > Liquid (CanvasGroup, the Figma fill's 25 % see-through) > Cooldown (opaque body)
	-- + Wave (7 round bumps riding the surface) and three Bubbles; the binder sets the level and moves the bumps
	for _, key in { "X", "G", "Z" } do
		local a = abilities:FindFirstChild("Ability" .. key)
		local clip = a and a:FindFirstChild("Clip")
		local cool = clip and clip:FindFirstChild("Cooldown")
		if not cool then
			continue
		end
		local liquid = Instance.new("CanvasGroup")
		liquid.Name = "Liquid"
		liquid.BackgroundTransparency = 1
		liquid.AnchorPoint = Vector2.new(0.5, 0.5)
		liquid.Position = UDim2.fromScale(0.5, 0.5)
		liquid.Size = UDim2.fromScale(1, 1)
		liquid.GroupTransparency = 0.25
		liquid.ZIndex = cool.ZIndex
		liquid.Parent = clip
		cool.Parent = liquid
		local g = cool:FindFirstChildOfClass("UIGradient")
		if g then
			g.Transparency = NumberSequence.new(0)
		end
		local wave = Instance.new("Frame")
		wave.Name = "Wave"
		wave.BackgroundTransparency = 1
		wave.AnchorPoint = Vector2.new(0.5, 0.5)
		wave.Position = UDim2.fromScale(0.5, 1 - cool.Size.Y.Scale)
		wave.Size = UDim2.fromScale(1, 0.3)
		wave.ZIndex = cool.ZIndex
		wave.Parent = liquid
		for i = 1, 7 do
			local bump = Instance.new("Frame")
			bump.Name = "Bump" .. i
			bump.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
			bump.BorderSizePixel = 0
			bump.AnchorPoint = Vector2.new(0.5, 0.5)
			bump.Position = UDim2.fromScale((i - 1) / 6, 0.5)
			bump.Size = UDim2.fromScale(0.27, 0.9)
			bump.ZIndex = 1
			corner(bump, 0.5, 0)
			bump.Parent = wave
		end
		for i = 1, 3 do
			local bubble = Instance.new("Frame")
			bubble.Name = "Bubble" .. i
			bubble.BackgroundColor3 = Color3.new(1, 1, 1)
			bubble.BackgroundTransparency = 0.78
			bubble.BorderSizePixel = 0
			bubble.AnchorPoint = Vector2.new(0.5, 0.5)
			bubble.Position = UDim2.fromScale(0.3 + 0.2 * (i - 1), 0.8)
			bubble.Size = UDim2.fromScale(0.055, 0.055)
			bubble.ZIndex = liquid.ZIndex + 1
			bubble.Visible = false
			corner(bubble, 0.5, 0)
			bubble.Parent = clip
		end
	end
	note("ability liquid: Clip > Liquid (CanvasGroup) > Cooldown + Wave, 3 Bubbles")
	-- (C11) the HP bar: Trail and Fill take the Track's full-length shape (one-colour white art), cropped by the binder
	local track = player:FindFirstChild("Track")
	for _, name in { "Trail", "Fill" } do
		local bar = player:FindFirstChild(name)
		if bar and track then
			bar.Image = track.Image
			bar.Position = track.Position
			bar.Size = track.Size
		end
	end
	-- (C5) the key hints: clickable rows, named as HudKeycaps / the binder read them (Label + Keycap.Key)
	for _, name in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
		local row = screen.KeyBar:FindFirstChild(name)
		if row and not row:IsA("GuiButton") then
			row = toButton(row)
		end
		local stem = string.sub(name, 1, -4)
		local label = row:FindFirstChild(stem .. "Label")
		local cap = row:FindFirstChild(stem .. "Key")
		if label then
			label.Name = "Label"
		end
		if cap then
			cap.Name = "Keycap"
		end
	end
	note("KeyBar rows are ImageButtons (Label + Keycap.Key)")

	-- (fix4.lua, the user's screenshots) bigger gun and ability rows (x1.25: GunSlots from its bottom-right corner,
	-- Abilities from its bottom centre), bigger gun pictures, the coin feed 70 px up, Leading beside the ally Points splat
	local function grow(g, ax, ay)
		local r = rectOf(g, screen)
		local w, h = r.w * 1.25, r.h * 1.25
		local px, py = r.x + r.w * ax, r.y + r.h * ay
		setRect(g, screen, { x = px - w * ax, y = py - h * ay, w = w, h = h }, screen)
	end
	grow(screen.GunSlots, 1, 1)
	grow(screen.Abilities, 0.5, 1)
	for index = 1, 3 do
		local render = screen.GunSlots["Slot" .. index]:FindFirstChild("Render")
		if render then
			render.Position = UDim2.fromScale(0.5, 0.3)
			render.Size = UDim2.fromScale(1.3, 1.34)
		end
	end
	screen.CoinFeed.Position = screen.CoinFeed.Position - UDim2.fromScale(0, 70 / DH)
	-- (fix5.lua) Leading rests at the outer end of the ally roster (past Ally5, the last card in a 5v5), at the cards' height
	do
		local card = rectOf(screen.Top.Ally.Ally5, screen)
		local lw = rectOf(screen.Leading, screen).w
		screen.Leading.Position = UDim2.fromScale((card.x - lw / 2 + 12) / DW, (card.y + card.h / 2) / DH)
	end
	-- (fix7.lua + fix8.lua, user 2026-10-18) the Figma HP bar 1042:600 as native pills replaces the picture bar (the C11
	-- Crops above go with it), in the old bar's box: 400 x 50 at (14, 971) with its 2.5 px outline (a 395 x 45 pill); the
	-- numbers keep the old bar's size and spots, with a soft black Glow
	do
		local texts = {}
		for _, name in { "Cur", "Slash", "Max" } do
			texts[player[name]] = rectOf(player[name], screen)
		end
		for _, name in { "Track", "Trail", "Fill" } do
			local old = player:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
		local bar = { x = 16.5, y = 973.5, w = 395, h = 45 }
		setRect(player, screen, bar, screen)
		player:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = bar.w / bar.h
		local function pill(name, color, z, transparency)
			local f = Instance.new("Frame")
			f.Name = name
			f.BackgroundColor3 = color
			f.BackgroundTransparency = transparency or 0
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(1, 1)
			f.ZIndex = z
			corner(f, 0.5, 0)
			f.Parent = player
			return f
		end
		local function rim(parent, color, transparency, position)
			local s = Instance.new("UIStroke")
			s.Color = color
			s.Transparency = transparency
			s.Thickness = 2.5
			s.LineJoinMode = Enum.LineJoinMode.Round
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s:SetAttribute("BaseThickness", 2.5)
			s.BorderStrokePosition = Enum.BorderStrokePosition[position]
			s.Parent = parent
		end
		rim(pill("Track", Color3.new(0, 0, 0), 1), Color3.new(0, 0, 0), 0, "Outer")
		pill("Trail", GHOST, 2, 0.5)
		local fill = pill("Fill", Color3.new(1, 1, 1), 3)
		local paint = Instance.new("UIGradient")
		paint.Color = ColorSequence.new(Color3.fromRGB(218, 250, 25), Color3.fromRGB(106, 241, 5))
		paint.Rotation = 90
		paint.Parent = fill
		rim(fill, Color3.new(1, 1, 1), 0.6, "Inner")
		for part, r in texts do
			setRect(part, player, r, screen)
			local glow = Instance.new("UIStroke")
			glow.Name = "Glow"
			glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			glow.Color = Color3.new(0, 0, 0)
			glow.Transparency = 0.45
			glow.Thickness = 2.5
			glow.LineJoinMode = Enum.LineJoinMode.Round
			glow:SetAttribute("BaseThickness", 2.5)
			glow.Parent = part.Shadow
		end
		tpl:SetAttribute("HpBar", "Figma 1042:600 in the old bar's box (2026-10-18)")
	end
	tpl:SetAttribute("BigRows", 1.25)
	tpl:SetAttribute("Layout", "GameplayHUDNew")
	tpl:SetAttribute("Version", "GameplayHUDNewV1")
	tpl:SetAttribute("FigmaNode", "GameplayHUDNew 965:1066 (2026-10-16) + the live kill feed, crosshair, minimap, banners, pill, overlays")
	local off = {}
	for _, d in tpl:GetDescendants() do
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			table.insert(off, d:GetFullName():gsub("^.-Screen%.", ""))
		end
	end
	note("anchors not 0.5,0.5 (live parts): " .. #off .. (if #off > 0 then " e.g. " .. table.concat(off, ", ", 1, math.min(#off, 6)) else ""))
	note("descendants: " .. #tpl:GetDescendants())
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local leftover = drafts:FindFirstChild("GameplayHUDScreen_HUDNew")
	if leftover then
		leftover:Destroy()
	end
	return "FAILED: " .. tostring(err)
end
return table.concat(log, "\n")
