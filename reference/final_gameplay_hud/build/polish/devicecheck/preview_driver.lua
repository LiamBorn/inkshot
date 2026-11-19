--!nocheck
--[[
	devicecheck/preview_driver.lua (2026-10-27, polish device check; read-only on the game). Paste once into
	execute_luau (Edit mode): it defines _G.DeviceCheck. Nothing it makes is saved: two non-Archivable ScreenGuis in
	StarterGui ("DeviceCheck_bg" behind, "DeviceCheck_hud" = a copy of the FinalV2 template: Drafts.GameplayHUDScreen_FinalV2,
	or UI.GameplayHUDScreen once the lead has swapped it live; and in the
	touch pose "DeviceCheck_touch" on top), no lasting connections (the clock is stepped inside each call).

	  _G.DeviceCheck.Run({ Device = "phone" | "tablet" | "console" | "pc" | "ultrawide",
	                       Pose = "rest" | "fire" | "splat" | "squid" | "touch" | "gamepad" }) -> summary text
	      rebuilds the copy with its Screen (and Overlays) frame at the device's shape fitted into the Studio viewport
	      (the HUD is all Scale, so the layout is the device's; pixels are x Fit), binds the real GameplayScreen (its
	      CrosshairRig: the template's CrosshairStyle "New") and GameplayHUDNew (Design "Final": Final > XPFeed) through
	      FreshRequire with a fake 8 v 8 TDM Store, steps a fixed 60 Hz clock through the pose and leaves it drawn for
	      screen_capture. Returns what it measured (XP lines vs the ability art and the crosshair parts, in design px).
	  _G.DeviceCheck.Start(args) the same in a thread (a long first run can outlast the MCP call): read .Result / .Busy
	  _G.DeviceCheck.Measure() measures what is drawn now again; .XP() = the XP Feed's own Inspect view
	  _G.DeviceCheck.Batch({ args, ... }) many runs in a thread (no captures): .Results[i] = { Args, Text }
	  _G.DeviceCheck.Drawing() -> viewport + RenderStepped frames in 0.25 s (Studio must draw for captures)
	  _G.DeviceCheck.Close()   removes every DeviceCheck_* gui and clears _G.DeviceCheck

	Poses (the moments the plan's §16 videos show):
	  rest     the round's intro landed (H1 ring drawn), nothing fired
	  fire     6 rifle shots at 10/s with the spread blooming 8 degrees over the first-shot cone (H2), caught 0.02 s
	           after the last shot
	  splat    a splat's XP lines Kill / Headshot / Dominating (XP1-XP3), then 0.75 s later the crosshair's headshot +
	           splat (H4 / H5), caught 0.14 s after it: the diamond held with all three lines up (composed: in a match the
	           diamond comes first and the lines after it)
	  squid    3 shots, then Ink Form 0.6 s swimming right (H8: dim, burst out, 20 degree tilt, the ink arc turns too)
	  touch    Device "Touch" (UIController's preview switch): the touch spots, 2 XP lines (TouchMaxLines) raised by
	           TouchDY, the touch controls drawn faintly from MobileController.TouchLayout.compute at their real spots
	  gamepad  Device "Gamepad": pad key hints, 3 XP lines (Kill, Headshot, Assist)
	  ready    (extra) the special and the grenade come off cooldown (icon stamp x1.3) with three XP lines up
	           (args.Touch = the touch layout; args.After = seconds after the first ready frame)
	  touchsquid (extra) touch + two XP lines + Ink Form swimming sideways (args.Lateral 1 / -1)
]]
local DC = _G.DeviceCheck or {}
_G.DeviceCheck = DC

local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local DEVICES = {
	phone = { 844, 390 },
	tablet = { 1180, 820 },
	console = { 1280, 720 },
	pc = { 1920, 1080 },
	ultrawide = { 2560, 1080 },
	ipad43 = { 1024, 768 }, -- (extra) the probe's tightest touch shapes: 4:3 and 16:10
	deck = { 1280, 800 },
}
local DW, DH = 1920, 1080
local LIME = Color3.fromRGB(162, 240, 12)
local PINK = Color3.fromRGB(255, 5, 223)

local function close()
	for _, name in { "DeviceCheck_bg", "DeviceCheck_hud", "DeviceCheck_touch" } do
		local old = StarterGui:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if DC.L ~= nil then
		for _, binder in { DC.L.Hud, DC.L.Gameplay } do
			if binder ~= nil then
				pcall(binder.Destroy, binder)
			end
		end
	end
	DC.L = nil
end
DC.Close = function()
	close()
	_G.DeviceCheck = nil
	return "closed"
end

DC.Drawing = function()
	local n = 0
	local c = RunService.RenderStepped:Connect(function()
		n += 1
	end)
	task.wait(0.25)
	c:Disconnect()
	return string.format("viewport %s, RenderStepped frames in 0.25 s: %d", tostring(Workspace.CurrentCamera.ViewportSize), n)
end

-- the drawn part of an image (alpha > 20 box, EditableImage), cached
local ART = DC.Art or {}
DC.Art = ART
local function artOf(id: string)
	if ART[id] == nil then
		ART[id] = false
		pcall(function()
			local img = AssetService:CreateEditableImageAsync(Content.fromUri(id))
			local size = img.Size
			local buf = img:ReadPixelsBuffer(Vector2.zero, size)
			local W, H = size.X, size.Y
			local x0, y0, x1, y1 = W, H, -1, -1
			for y = 0, H - 1 do
				for x = 0, W - 1 do
					if buffer.readu8(buf, (y * W + x) * 4 + 3) > 20 then
						x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
					end
				end
			end
			img:Destroy()
			ART[id] = { W = W, H = H, x0 = x0, y0 = y0, x1 = x1 + 1, y1 = y1 + 1 }
		end)
	end
	return ART[id] or nil
end
local function shown(d: Instance, top: Instance): boolean
	local o: Instance? = d
	while o ~= nil and o ~= top.Parent do
		if o:IsA("GuiObject") and not o.Visible then
			return false
		end
		if o:IsA("LayerCollector") then
			break
		end
		o = o.Parent
	end
	return true
end
-- the drawn rect of a GuiObject in screen px (images by art + ScaleType Fit / Stretch, texts by TextBounds; rotation
-- is ignored: a rotated part gets its unrotated box), clipped by ClipsDescendants ancestors under `top`
local function drawn(d: GuiObject, top: Instance)
	local p, s = d.AbsolutePosition, d.AbsoluteSize
	local r = { x0 = p.X, y0 = p.Y, x1 = p.X + s.X, y1 = p.Y + s.Y }
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and (d.ScaleType == Enum.ScaleType.Fit or d.ScaleType == Enum.ScaleType.Stretch) then
		local a = artOf(d.Image)
		if a then
			local sx, sy = s.X / a.W, s.Y / a.H
			local ox, oy = 0, 0
			if d.ScaleType == Enum.ScaleType.Fit then
				local k = math.min(sx, sy)
				sx, sy = k, k
				ox, oy = (s.X - a.W * k) / 2, (s.Y - a.H * k) / 2
			end
			r = { x0 = p.X + ox + a.x0 * sx, y0 = p.Y + oy + a.y0 * sy, x1 = p.X + ox + a.x1 * sx, y1 = p.Y + oy + a.y1 * sy }
		end
	elseif (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
		local tb = d.TextBounds
		local ax = if d.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif d.TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5
		local ay = if d.TextYAlignment == Enum.TextYAlignment.Top then 0 elseif d.TextYAlignment == Enum.TextYAlignment.Bottom then 1 else 0.5
		local x0, y0 = p.X + (s.X - tb.X) * ax, p.Y + (s.Y - tb.Y) * ay
		r = { x0 = x0, y0 = y0, x1 = x0 + tb.X, y1 = y0 + tb.Y }
	end
	local o = d.Parent
	while o ~= nil and o ~= top do
		if o:IsA("GuiObject") and o.ClipsDescendants then
			local cp, cs = o.AbsolutePosition, o.AbsoluteSize
			r = { x0 = math.max(r.x0, cp.X), y0 = math.max(r.y0, cp.Y), x1 = math.min(r.x1, cp.X + cs.X), y1 = math.min(r.y1, cp.Y + cs.Y) }
			if r.x1 <= r.x0 or r.y1 <= r.y0 then
				return nil
			end
		end
		o = o.Parent
	end
	return r
end
-- every visible, not see-through leaf under `root` as named rects
local function parts(root: Instance, minAlpha: number?)
	local list = {}
	local cut = 1 - (minAlpha or 0.05)
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and shown(d, root) and d.AbsoluteSize.X > 0.5 and d.AbsoluteSize.Y > 0.5 then
			local visible = (d.BackgroundTransparency < cut)
				or ((d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and d.ImageTransparency < cut)
				or ((d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < cut)
			if visible then
				local r = drawn(d, root)
				if r then
					r.name = d:GetFullName():match("Screen%.(.+)$") or d.Name
					table.insert(list, r)
				end
			end
		end
	end
	return list
end
local function gap(a, b)
	return math.max(b.x0 - a.x1, a.x0 - b.x1, b.y0 - a.y1, a.y0 - b.y1)
end
local function closest(A, B)
	local best, pair = math.huge, "-"
	for _, a in A do
		for _, b in B do
			local v = gap(a, b)
			if v < best then
				best, pair = v, a.name .. " x " .. b.name
			end
		end
	end
	return best, pair
end

local function build(device: string)
	close()
	local spec = DEVICES[device]
	assert(spec, "unknown device " .. tostring(device))
	local W, H = spec[1], spec[2]
	local vp = Workspace.CurrentCamera.ViewportSize
	local fit = math.min(1, (vp.X - 24) / W, (vp.Y - 40) / H)
	local w, h = math.floor(W * fit + 0.5), math.floor(H * fit + 0.5)

	local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local loader = FreshRequire.new()
	local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
	local MatchHud = Controllers.UIController.MatchHud
	local Store = loader:Require(MatchHud.Store)
	local HudMotion = loader:Require(MatchHud.HudMotion)
	local GameplayScreen = loader:Require(MatchHud.Screens.GameplayScreen)
	local GameplayHUDNew = loader:Require(MatchHud.Screens.GameplayHUDNew)
	local Keys = loader:Require(game.ReplicatedStorage.Shared.Types.Keys)
	local KillRewards = loader:Require(game.ReplicatedStorage.Shared.Modes.KillRewards)
	local CrosshairRig = loader:Require(MatchHud.Screens.CrosshairRig)
	local ATTR = Keys.CombatantAttributes

	-- the backdrop: dark around the device, a mid-tone "scene" inside it (white HUD parts need contrast)
	local bg = Instance.new("ScreenGui")
	bg.Name = "DeviceCheck_bg"
	bg.Archivable = false
	bg.IgnoreGuiInset = true
	bg.DisplayOrder = 998
	bg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(24, 22, 30)
	dim.BorderSizePixel = 0
	dim.Parent = bg
	local sceneBox = Instance.new("Frame")
	sceneBox.AnchorPoint = Vector2.new(0.5, 0.5)
	sceneBox.Position = UDim2.fromScale(0.5, 0.5)
	sceneBox.Size = UDim2.fromOffset(w, h)
	sceneBox.BackgroundColor3 = Color3.new(1, 1, 1)
	sceneBox.BorderSizePixel = 0
	sceneBox.Parent = bg
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 150, 205)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(122, 138, 160)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(88, 104, 92)),
	})
	grad.Parent = sceneBox
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 210, 63)
	stroke.Thickness = 1
	stroke.Parent = sceneBox
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0.5, -w / 2, 0.5, -h / 2 - 2)
	label.Size = UDim2.fromOffset(w, 16)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(255, 210, 63)
	label.Parent = bg
	bg.Parent = StarterGui

	-- the HUD copy at the device's shape
	-- the FinalV2 template: the draft before the lead's swap, UI.GameplayHUDScreen (Version FinalV2) after it
	local template = StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV2")
	if template == nil and StarterGui.UI.GameplayHUDScreen:GetAttribute("Version") == "FinalV2" then
		template = StarterGui.UI.GameplayHUDScreen
	end
	assert(template, "no FinalV2 template")
	local gui = template:Clone()
	gui.Name = "DeviceCheck_hud"
	gui.Archivable = false
	gui.Enabled = true
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	for _, name in { "Screen", "Overlays" } do
		local f = gui:FindFirstChild(name)
		if f and f:IsA("GuiObject") then
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromOffset(w, h)
			f.ClipsDescendants = name == "Overlays"
		end
	end
	-- the Scaler's job: outlines and shadow offsets at the screen's scale
	local k = math.min(w / DW, h / DH)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
			d.Thickness = math.max(d:GetAttribute("BaseThickness") * k, 0.75)
		elseif d.ClassName == "UIShadow" then
			local o = d:GetAttribute("BaseOffset")
			if typeof(o) == "Vector2" then
				(d :: any).Offset = UDim2.fromOffset(math.round(o.X * k), math.round(o.Y * k))
			end
		end
	end
	gui.Parent = StarterGui
	task.wait()

	-- a fake 8 v 8 Team Deathmatch round; the viewer = 1 (lime), a rifle in hand
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Pink", PINK)
	for id = 1, 16 do
		store:ApplyAttribute(id, ATTR.DisplayName, if id == 1 then "You" else "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 8 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, (id * 5) % 11)
		store:ApplyAttribute(id, ATTR.HP, 100)
		store:ApplyAttribute(id, ATTR.MaxHP, 100)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkAK")
	store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	store:ApplyAttribute(1, ATTR.SpecialId, "TidalSlam")
	store:ApplyAttribute(1, ATTR.Ink, 100)
	store:ApplyAttribute(1, ATTR.MaxInk, 100)
	store:ApplyAttribute(1, ATTR.Ammo, 30)
	store:ApplyAttribute(1, ATTR.MagSize, 30)
	store:ApplyAttribute(1, ATTR.Kills, 7)
	store:ApplyAttribute(1, ATTR.Streak, 2)
	local s0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "dc", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 151.5, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "dc", Hidden = false, Teams = { { Id = 1, Score = 46 }, { Id = 2, Score = 41 } }, Combatants = {} })

	local motion = HudMotion.new()
	motion:Intro(0)
	local L = {
		Device = "KeyboardMouse",
		T = 0,
		S0 = s0,
		Store = store,
		ATTR = ATTR,
		Gui = gui,
		Bg = bg,
		Label = label,
		Fit = fit,
		Box = Vector2.new(w, h),
		Size = Vector2.new(W, H),
		Name = device,
		KillRewards = KillRewards,
		CrosshairRig = CrosshairRig,
		Reticle = { Spread = CrosshairRig.minSpread and CrosshairRig.minSpread("InkAK") or 0, Charge = 0, Zoom = 0, TargetHostile = false },
		Move = { Squid = false, Swim = 0, Lateral = 0, YawRate = 0 },
		Controllers = Controllers,
		Loader = loader,
	}
	DC.L = L
	L.Gameplay = GameplayScreen.new({
		Gui = gui,
		Store = store,
		Motion = motion,
		Reticle = function()
			return table.clone(L.Reticle)
		end,
		Move = function()
			return table.clone(L.Move)
		end,
	})
	local noop = setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
	L.Hud = GameplayHUDNew.new({
		Gui = gui,
		Store = store,
		Motion = motion,
		Actions = noop,
		Feats = {
			Streak = function(_, id)
				local e = store:Get(id)
				return if e then e.Streak or 0 else 0
			end,
		},
	})
	return L
end

local function step(L, to: number, each: ((number) -> ())?)
	while L.T < to - 1e-6 do
		L.T += 1 / 60
		if each then
			each(L.T)
		end
		local frame = { Dt = 1 / 60, Now = L.T, ServerNow = L.S0 + L.T, Device = L.Device }
		L.Gameplay:Step(frame)
		if L.Hud then
			L.Hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false, LobbyTone = "Idle" })
		end
	end
end

local function splatLines(L, headshot: boolean, dominating: boolean)
	local KR = L.KillRewards
	local reward = KR.forSplat(headshot, 1, "TeamDeathmatch")
	local lines = table.clone(reward.Lines)
	if dominating then
		local has = false
		for _, line in lines do
			has = has or line.Kind == "Dominating"
		end
		if not has then
			table.insert(lines, { Kind = "Dominating", Label = (KR.Labels and KR.Labels.Dominating) or "Dominating", Amount = 5 })
		end
	end
	return lines
end
local function reward(L, lines, victim: number, headshot: boolean)
	local now = L.T
	pcall(function()
		L.Hud:OnEvent("CombatantEliminated", { VictimId = victim, KillerId = 1, Headshot = headshot, VictimName = "P" .. victim, AssisterIds = {} }, now)
	end)
	L.Hud:OnReward(lines, now)
end
local function fireAt(L, t: number)
	L.Gameplay:OnShot(t)
	local e = L.Store:Get(1)
	L.Store:ApplyAttribute(1, L.ATTR.Ammo, math.max(0, (e and e.Ammo or 30) - 1))
end

-- the touch controls at their real spots (MobileController.TouchLayout), drawn faintly over the device box
local function drawTouch(L)
	local loader = L.Loader
	local HudLayout = loader:Require(L.Controllers.UIController.Layout)
	local TouchLayout = loader:Require(L.Controllers.MobileController.TouchLayout)
	local size = L.Size
	local fit = L.Fit
	local screen = L.Gui.Screen
	local origin = screen.AbsolutePosition
	local mm = screen:FindFirstChild("Minimap")
	local mmRect = nil
	if mm and mm.Visible then
		local p, s = (mm.AbsolutePosition - origin) / fit, mm.AbsoluteSize / fit
		mmRect = Rect.new(p, p + s)
	end
	local layout = TouchLayout.compute(size, { HudScale = HudLayout.computeScale(size, true), TopInset = 0, MinimapRect = mmRect })
	local g = Instance.new("ScreenGui")
	g.Name = "DeviceCheck_touch"
	g.Archivable = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 1000
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(L.Box.X, L.Box.Y)
	holder.BackgroundTransparency = 1
	holder.Parent = g
	local function shape(name: string, cx: number, cy: number, wPx: number, hPx: number, round: boolean)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(cx * fit, cy * fit)
		f.Size = UDim2.fromOffset(wPx * fit, hPx * fit)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 0.82
		local s = Instance.new("UIStroke")
		s.Color = Color3.new(1, 1, 1)
		s.Transparency = 0.25
		s.Thickness = 1.5
		s.Parent = f
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextTransparency = 0.2
		t.Text = string.upper(name)
		local c2 = Instance.new("UITextSizeConstraint")
		c2.MaxTextSize = 12
		c2.Parent = t
		t.Parent = f
		f.Parent = holder
	end
	for name, b in layout.Buttons do
		shape(name, b.Center.X, b.Center.Y, b.Radius * 2, b.Radius * 2, true)
	end
	shape("stick", layout.StickIdle.X, layout.StickIdle.Y, layout.BaseRadius * 2, layout.BaseRadius * 2, true)
	for _, nm in { "SettingsButton", "InspectButton", "EmoteButton", "BoardButton" } do
		local r = layout[nm]
		if r then
			shape(nm:gsub("Button", ""), (r.Min.X + r.Max.X) / 2, (r.Min.Y + r.Max.Y) / 2, r.Width, r.Height, false)
		end
	end
	g.Parent = StarterGui
	L.TouchLayout = layout
	return layout
end

-- what the pose shows, measured: XP lines vs the abilities' art, the crosshair's parts and the touch controls
local function measure(L)
	local screen = L.Gui.Screen
	local k = math.min(L.Box.X / DW, L.Box.Y / DH)
	local xp = screen:FindFirstChild("XPFeed")
	local lines = {}
	if xp then
		for _, c in xp:GetChildren() do
			if c.Name:match("^Line_") and c:IsA("GuiObject") and c.Visible then
				for _, r in parts(c, 0.3) do
					r.name = c.Name .. "." .. r.name:gsub("^.-Line_%d+%.", "")
					table.insert(lines, r)
				end
			end
		end
	end
	local abil = parts(screen.Abilities, 0.3)
	local cross = parts(screen.Crosshair, 0.15)
	local out = {}
	local inspect = {}
	local okI, hi = pcall(L.Hud.Inspect, L.Hud)
	local xpI = okI and hi and hi.Final and hi.Final.Children and hi.Final.Children.XPFeed or nil -- Final:Inspect().Children
	local okG, gi = pcall(L.Gameplay.Inspect, L.Gameplay)
	local newI = okG and gi and gi.Crosshair and gi.Crosshair.New or nil
	table.insert(out, string.format("%s %s: box %dx%d (x%.3f of %dx%d), k %.3f, %d XP parts, %d ability parts, %d crosshair parts",
		L.Name, L.Pose or "?", L.Box.X, L.Box.Y, L.Fit, L.Size.X, L.Size.Y, k, #lines, #abil, #cross))
	if #lines > 0 then
		local v, pair = closest(lines, abil)
		table.insert(out, string.format("  XP vs abilities: %.1f design px (%s)", v / k, pair))
		local v2, pair2 = closest(lines, cross)
		table.insert(out, string.format("  XP vs crosshair parts: %.1f design px (%s)", v2 / k, pair2))
		local top, bottom = math.huge, -math.huge
		for _, r in lines do
			top, bottom = math.min(top, r.y0), math.max(bottom, r.y1)
		end
		local o = screen.AbsolutePosition
		table.insert(out, string.format("  XP stack design y %.1f..%.1f", (top - o.Y) / k, (bottom - o.Y) / k))
	end
	if #cross > 0 then
		local o = screen.AbsolutePosition
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, r in cross do
			x0, y0, x1, y1 = math.min(x0, r.x0), math.min(y0, r.y0), math.max(x1, r.x1), math.max(y1, r.y1)
		end
		table.insert(out, string.format("  crosshair parts design box x %.1f..%.1f y %.1f..%.1f", (x0 - o.X) / k, (x1 - o.X) / k, (y0 - o.Y) / k, (y1 - o.Y) / k))
	end
	if L.TouchLayout and #lines > 0 then
		local fit, box = L.Fit, screen.AbsolutePosition
		local best, name = math.huge, "-"
		for nm, b in L.TouchLayout.Buttons do
			local c = box + b.Center * fit
			for _, r in lines do
				local dx = math.max(r.x0 - c.X, 0, c.X - r.x1)
				local dy = math.max(r.y0 - c.Y, 0, c.Y - r.y1)
				local v = math.sqrt(dx * dx + dy * dy) - b.Radius * fit
				if v < best then
					best, name = v, nm
				end
			end
		end
		table.insert(out, string.format("  XP vs touch buttons: %.1f design px (%s)", best / k, name))
	end
	if newI then
		local bits = {}
		for key, value in newI do
			if type(value) ~= "table" then
				table.insert(bits, key .. "=" .. (if type(value) == "number" then string.format("%.3f", value) else tostring(value)))
			end
		end
		table.sort(bits)
		table.insert(out, "  New: " .. table.concat(bits, " "))
	elseif okG and gi and gi.Crosshair then
		table.insert(out, "  crosshair style: " .. tostring(gi.Crosshair.Style or gi.Crosshair.Class or "?") .. " (no New view)")
	end
	if xpI then
		local bits = {}
		for i, line in (xpI.Lines or {}) do
			table.insert(bits, string.format("%d:%s+%s y%.1f%s", i, tostring(line.Kind), tostring(line.Amount), tonumber(line.Y) or -1, line.Shown and "" or "(hidden)"))
		end
		table.insert(out, string.format("  XPFeed: Phone=%s DY=%s lines %s", tostring(xpI.Phone), tostring(xpI.DY), table.concat(bits, ", ")))
	elseif okI and hi and hi.Final then
		table.insert(out, "  Final has no XPFeed view")
	end
	return table.concat(out, "\n")
end

DC.Run = function(args)
	local L = build(args.Device or "pc")
	L.Pose = args.Pose or "rest"
	local pose = L.Pose
	if pose == "rest" then
		step(L, 2.5)
	elseif pose == "fire" then
		step(L, 2.0)
		local cone = L.Reticle.Spread
		local shots = 0
		step(L, 2.52, function(t)
			if t >= 2.0 + shots * 0.1 and shots < 6 then
				shots += 1
				L.Reticle.Spread = cone + 8 * math.min(1, shots / 5)
				fireAt(L, t)
			end
		end)
	elseif pose == "splat" then
		step(L, 1.5)
		reward(L, splatLines(L, true, true), 9, true)
		step(L, 2.25)
		L.Gameplay:OnHit(L.T, true)
		L.Gameplay:OnSplat(L.T)
		step(L, 2.25 + 0.14)
	elseif pose == "squid" then
		step(L, 1.0)
		local shots = 0
		step(L, 1.3, function(t)
			if t >= 1.0 + shots * 0.1 and shots < 3 then
				shots += 1
				fireAt(L, t)
			end
		end)
		L.Move = { Squid = true, Swim = 1, Lateral = 1, YawRate = 0 }
		step(L, 1.9)
	elseif pose == "touch" then
		L.Device = "Touch"
		step(L, 1.2)
		reward(L, splatLines(L, true, false), 10, true)
		step(L, 2.6)
		drawTouch(L)
	elseif pose == "gamepad" then
		L.Device = "Gamepad"
		step(L, 1.2)
		reward(L, splatLines(L, true, false), 10, true)
		step(L, 1.6)
		L.Hud:OnReward(L.KillRewards.forAssist("TeamDeathmatch").Lines, L.T)
		step(L, 2.6)
	elseif pose == "ready" then
		-- the special and the grenade come off cooldown (their icons stamp x1.3 -> 1, GameplayHUDNew) while a splat's
		-- three XP lines are up; caught on the first ready frame (args.Touch = the touch layout)
		L.Device = if args.Touch then "Touch" else "KeyboardMouse"
		L.Store:ApplyAttribute(1, L.ATTR.SpecialLockedUntil, L.S0 + 2.0)
		L.Store:ApplyAttribute(1, "GrenadeLockedUntil", L.S0 + 2.0)
		step(L, 1.2)
		reward(L, splatLines(L, true, true), 9, true)
		step(L, 2.0 + 1 / 60 + (args.After or 0))
	elseif pose == "touchsquid" then
		-- touch: two XP lines up, then Ink Form swimming sideways (args.Lateral 1 = right, -1 = left): the tilted lines
		-- and the arc vs the raised XP lines
		L.Device = "Touch"
		step(L, 1.0)
		reward(L, splatLines(L, true, false), 10, true)
		step(L, 1.6)
		L.Move = { Squid = true, Swim = 1, Lateral = args.Lateral or 1, YawRate = 0 }
		step(L, 2.3)
	else
		error("unknown pose " .. tostring(pose))
	end
	L.Label.Text = string.format("%s %dx%d  %s  (drawn x%.2f)", L.Name, L.Size.X, L.Size.Y, pose, L.Fit)
	return measure(L)
end

DC.Measure = function()
	return if DC.L ~= nil then measure(DC.L) else "nothing built"
end
-- Run in a thread (a long first run can outlast the MCP call): the result lands in DC.Result / DC.Busy
DC.Start = function(args)
	DC.Busy, DC.Result = true, nil
	task.spawn(function()
		local ok, res = pcall(DC.Run, args)
		DC.Result = if ok then res else "RUN FAILED: " .. tostring(res)
		DC.Busy = false
	end)
	return "started"
end

-- the XP Feed's own view (Final:Inspect().Children.XPFeed): its state and every line
DC.XP = function()
	local L = DC.L
	local ok, hi = pcall(L.Hud.Inspect, L.Hud)
	local x = ok and hi and hi.Final and hi.Final.Children and hi.Final.Children.XPFeed
	if type(x) ~= "table" then
		return "XPFeed inspect: " .. tostring(x)
	end
	local bits = {}
	for i, line in (x.Lines or {}) do
		local f = {}
		for k2, v in line do
			if type(v) ~= "table" then
				table.insert(f, k2 .. "=" .. (if type(v) == "number" then string.format("%.1f", v) else tostring(v)))
			end
		end
		table.sort(f)
		table.insert(bits, i .. "{" .. table.concat(f, " ") .. "}")
	end
	local top = {}
	for k2, v in x do
		if type(v) ~= "table" then
			table.insert(top, k2 .. "=" .. tostring(v))
		end
	end
	table.sort(top)
	return "XPFeed: " .. table.concat(top, " ") .. (if #bits > 0 then "\n  " .. table.concat(bits, "\n  ") else "")
end
-- many runs in a thread (measurements only: Studio needn't draw): DC.Results[i] = { Args, Text }, DC.Busy
DC.Batch = function(list)
	DC.Busy, DC.Results = true, {}
	task.spawn(function()
		for i, args in list do
			local ok, res = pcall(DC.Run, args)
			DC.Results[i] = { Args = args, Text = if ok then res else "RUN FAILED: " .. tostring(res) }
			task.wait()
		end
		DC.Busy = false
	end)
	return "batch of " .. #list .. " started"
end

return "DeviceCheck ready: _G.DeviceCheck.Run / .Start / .Batch, .Measure(), .XP(), .Drawing(), .Close()"
