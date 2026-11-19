--!strict
--[[
	MatchmakingController.Banner (2026-10-20, matchmaking build, banner session; reference/matchmaking/PLAN.md §4,
	notes/mm-lobby.md §3 B1-B12, record build/banner/CHANGES.md) — the binder of the matchmaking banner:
	StarterGui.UI.MatchmakingScreen (gui Version "MatchmakingBanner"; Figma "Splatoon UI" › InkShot › LobbyHUDNew ›
	Matchmaking Banner 1160:242, built by build/banner/template.lua). The motion is the mock-up engine's Banner class
	(reference/matchmaking/preview/lobby/src/mm.js) beat for beat, at the time scales the notes give (InkSplat curves:
	x4 = the 1/4-speed ink look, x1 = press / hover feedback at full speed). Everything moves from Step(dt): no tweens,
	so specs and Edit-mode previews see exactly what a player sees.

	  Banner.bind(gui, actions) -> Binder?   actions.Cancel() = the ✖ (click, tap, gamepad A; UiFx's Activated)
	  binder:Land(mode, status, color, timer)   B1: an ink splat land (x4, 6° tilt) + pale ring + 9 navy drops, then
	                                            the icon, mode, status (slides), timer and ✖ arrive in order
	  binder:SetStatus(text, color)             B2/B6/B7/B8: a new line stamps 1.3 -> 0.96 -> 1; "..." dots cycle 3x/s
	  binder:SetTimer(seconds, frozen)          B2: m:ss, a x1.12 punch on every new second unless frozen
	  binder:SetMode(mode)                      B10: the mode flips (old squashes, new springs open), the timer punches
	  binder:Found()                            B7: punch x1.05, lime band along the Top Edge + edge glow, lime ring +
	                                            14 drops, the ✖ dries at +0.12
	  binder:Cancel()                           B4: ✖ press dip, red ring + 7 drops, the banner shakes ±9 px, dries at
	                                            +0.85 (the controller writes CANCELLED)
	  binder:HideCancel() / ShowCancel()        the ✖ dries away / comes back (TELEPORTING..., reason lines)
	  binder:Dry(delay?)                        the banner dries away (x0.85 + fade, x2); :IsGone() once dried
	  binder:SetDock(on)                        B11: x0.8 with the panel's top at y 10 while a menu is open (spring
	                                            k 260, c 22); back on Back. Gui attribute Dock = false: never
	  binder:Step(dt)   binder:Reset()   binder:Inspect()   binder:Press(name)   binder:GetCancel()   binder:Destroy()
	Layout (B12): top centre at Figma (658, 60), never under Roblox's top bar (6 px below it, Layout.TopbarMargin); on a
	screen under PhoneHeight (gui attribute, 500) px tall it grows x PhoneScale (1.2) from its top. Hover / gamepad
	select on the ✖ (B3): x1.1, white 16 %, the lobby buttons' jelly wobble. The ink rings and drops draw behind the
	banner on a runtime layer (BannerInkFx, ZIndex 0). Owner: matchmaking build, banner session (mm-banner).
	(2026-11-02, LobbyHUDNewPolished build, lhp-matchbar; record reference/lobby_hud_polished/build/matchbar/CHANGES.md)
	The user's Matching Bar (Figma 1528:1946, gui Version "MatchingBar") has Screen.Bar: Banner.bind hands it to the child
	module MatchingBar (same API). This binder keeps the old banner (Screen.Banner): that template is the rollback.
]]

local GuiService = game:GetService("GuiService")

local UiFolder = script.Parent.Parent.Parent.UI
local InkSplat = require(UiFolder.InkSplat)
local UiFx = require(UiFolder.UiFx)

local Banner = {}
Banner.__index = Banner

Banner.Design = "MatchmakingBanner"
Banner.RingImage = "rbxassetid://81398703053757" -- a white ellipse ring (build/banner/art/ring_ellipse.png), tinted
Banner.DockScale = 0.8 -- B11
Banner.DockTop = 10 -- design px: the panel's top while docked (B11)
Banner.TopbarMargin = 6 -- px under Roblox's top bar (B12, LobbyController.Layout.TopbarMargin)
Banner.PhoneHeight = 500 -- px: a shorter screen is a phone (gui attribute PhoneHeight overrides)
Banner.PhoneScale = 1.2 -- the lobby's phone growth (gui attribute PhoneScale overrides)
Banner.LandPreset = table.freeze({ From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 6 }) -- the jellies' Splat, 6° turn
-- (named LandPreset, not Land: a field named like the :Land method would hide it)
Banner.Colors = table.freeze({
	Pale = Color3.fromRGB(236, 234, 255), -- the land's ring
	Navy = Color3.fromRGB(29, 37, 80), -- the land's drops (#1D2550)
	Lime = Color3.fromRGB(178, 240, 44), -- MATCH FOUND!
	Red = Color3.fromRGB(245, 59, 48), -- the ✖'s ring and drops (#F53B30)
	White = Color3.new(1, 1, 1),
} :: { [string]: Color3 })

-- design px (Figma 1160:242, banner space; the panel's box is the Pose frame)
local SEC_X, SEC_Y, SEC_W, SEC_H = 658, 60, 603.57, 109.28
local PANEL_W, PANEL_H = 596.55, 102.27
local X_CX, X_CY = 561, 51 -- the ✖'s centre
local TIMER_PIVOT = 39 / 128 -- the timer's punch pivots on its glyphs' centre ("0:46" is 78 px of its 128 px box)
local NEVER = -1e9

------------------------------------------------------------------------------------------------
-- Pure curves (the mock-up engine's helpers; t = real seconds since the beat, <= 0 = not started)
------------------------------------------------------------------------------------------------

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function u01(t: number, d: number): number
	return math.clamp(t / d, 0, 1)
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outBack(u: number, s: number): number
	return 1 + (s + 1) * (u - 1) ^ 3 + s * (u - 1) ^ 2
end

-- a stamp: `from` -> `peak` (55 % of `dur`, outQuart) -> 1 (outCubic)
function Banner.pop(t: number, dur: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / dur
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(from, peak, outQuart(u / 0.55))
	end
	return lerp(peak, 1, outCubic((u - 0.55) / 0.45))
end

-- the press dip 0.93 -> 1.06 -> 1 over 0.26 s (HudMotion.press, full speed)
function Banner.press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, outQuart(t / 0.05))
	elseif t < 0.12 then
		return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end

-- a shake that decays to 0 over `dur`
function Banner.shake(t: number, dur: number, amp: number, hz: number): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * hz * t)
end

-- an InkSplat curve at the notes' time scale `ts` (InkSplat's own run at InkSplat.TimeScale)
local function at(t: number, ts: number): number
	return t * InkSplat.TimeScale / ts
end

function Banner.landPose(t: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.land(at(t, InkSplat.TimeScale), Banner.LandPreset :: any, 1, nil, reduced)
end

function Banner.dotPose(t: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.land(at(t, 3), InkSplat.Presets.Dot, 1, nil, reduced)
end

function Banner.punch(t: number, peak: number, ts: number, reduced: boolean?): number
	return InkSplat.punch(at(t, ts), peak, reduced)
end

function Banner.dry(t: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.dry(at(t, 2), reduced)
end

function Banner.burst(t: number, ts: number, reduced: boolean?): InkSplat.Pose
	return InkSplat.burst(at(t, ts), reduced)
end

-- seconds the banner takes to dry (InkSplat dry at x2)
function Banner.dryTime(): number
	return InkSplat.dryEnd() * 2 / InkSplat.TimeScale
end

export type Layout = { CentreY: number, Scale: number, Phone: boolean, Width: number, Height: number }

--[[
	Where the banner sits (B11 / B12), pure: `size` = the gui's AbsoluteSize, `guiTop` = the gui's top in device px (its
	AbsolutePosition.Y + the inset: a screen that ignores the inset starts at -inset), `inset` = Roblox's top bar
	height, `dock` = 0 (rest) .. 1 (docked, may overshoot). CentreY is the section's centre, gui px from its top; Scale
	its UIScale ("Fit": phone x dock).
]]
function Banner.layout(size: Vector2, guiTop: number, inset: number, dock: number, phoneHeight: number?, phoneScale: number?): Layout?
	local w, h = size.X, size.Y
	if w <= 0 or h <= 0 then
		return nil
	end
	-- the aspect-locked section at its design spot (UIAspectRatioConstraint, FitWithinMaxSize)
	local w0, h0 = SEC_W / 1920 * w, SEC_H / 1080 * h
	if w0 / h0 > SEC_W / SEC_H then
		w0 = h0 * SEC_W / SEC_H
	else
		h0 = w0 * SEC_H / SEC_W
	end
	local phone = h < (phoneHeight or Banner.PhoneHeight)
	local fit = if phone then (phoneScale or Banner.PhoneScale) else 1
	local k = math.min(w / 1920, h / 1080)
	local top0 = (SEC_Y + SEC_H / 2) / 1080 * h - h0 / 2
	local clear = if inset > 0 then inset + Banner.TopbarMargin - guiTop else -math.huge
	local restTop = math.max(top0, clear) -- (phones grow from the top: the top stays)
	local restCentre = restTop + h0 * fit / 2
	local dockCentre = Banner.DockTop * k - guiTop + h0 * fit * Banner.DockScale / 2
	return {
		CentreY = lerp(restCentre, dockCentre, dock),
		Scale = fit * lerp(1, Banner.DockScale, dock),
		Phone = phone,
		Width = w0,
		Height = h0,
	}
end

------------------------------------------------------------------------------------------------
-- The binder
------------------------------------------------------------------------------------------------

type Fade = { Inst: Instance, Prop: string, Base: number, Last: number? }

type Ring = { Inst: GuiObject, Kind: string, At: number, Stroke: UIStroke? }

type Fx = { At: number, Kind: string }

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- a part's own UIScale by name ("Fit" on the section, "Pose" on the animated parts; the section also holds the Pose
-- FRAME, so only UIScales count)
local function scaleOf(inst: Instance?, name: string?): UIScale?
	if inst == nil then
		return nil
	end
	local wanted = name or "Pose"
	for _, child in inst:GetChildren() do
		if child:IsA("UIScale") and child.Name == wanted then
			return child
		end
	end
	return nil
end

local function dots(text: string, since: number): string
	if string.sub(text, -3) ~= "..." then
		return text
	end
	local n = 1 + (math.floor(math.max(0, since) * 3) % 3)
	return string.sub(text, 1, -4) .. string.rep(".", n)
end

-- (2026-11-13, audit Modular) the "m:ss" clock's one owner: Shared.Utilities.Format.clock (the same output)
local formatClock = (require(game:GetService("ReplicatedStorage").Shared.Utilities.Format) :: any).clock
local function clock(seconds: number): string
	return formatClock(seconds)
end

-- Binds the banner template's clone. nil when it isn't one (no Version "MatchmakingBanner" parts).
function Banner.bind(gui: ScreenGui, actions: any): any
	local screen = gui:FindFirstChild("Screen")
	-- (2026-11-02, lhp-matchbar) the Matching Bar template: its own binder, the child MatchingBar
	if screen ~= nil and screen:FindFirstChild("Bar") ~= nil then
		local child = script:FindFirstChild("MatchingBar")
		if child == nil or not child:IsA("ModuleScript") then
			return nil
		end
		return (require(child) :: any).bind(gui, actions)
	end
	local section = if screen ~= nil then screen:FindFirstChild("Banner") else nil
	local pose = if section ~= nil then section:FindFirstChild("Pose") else nil
	if pose == nil or find(pose, "CancelBtn.Jelly") == nil or find(pose, "Panel") == nil then
		return nil
	end
	local self = setmetatable({}, Banner) :: any
	self.Gui = gui
	self.Screen = screen
	self.Section = section
	self.PoseFrame = pose
	self.FitScale = scaleOf(section, "Fit")
	self.PoseScale = scaleOf(pose, "Pose")
	self.Actions = actions or {}
	self.Shadow = find(pose, "OffsetShadow")
	self.Panel = find(pose, "Panel")
	self.Halftone = find(pose, "Panel.Halftone")
	self.Grain = find(pose, "Panel.Grain")
	self.Edge = find(pose, "Panel.TopEdge")
	self.Glow = find(pose, "Panel.Glow")
	self.Band = find(pose, "Panel.Band")
	self.Icon = find(pose, "ModeIcon")
	self.ModeLabel = find(pose, "Mode")
	self.StatusLabel = find(pose, "Status")
	self.TimerLabel = find(pose, "Timer")
	self.CancelButton = find(pose, "CancelBtn")
	self.Jelly = find(pose, "CancelBtn.Jelly")
	self.Hi = find(pose, "CancelBtn.Jelly.Hi")
	self.XText = find(pose, "CancelBtn.Jelly.Label.Text")
	self.XShadow = find(pose, "CancelBtn.Jelly.Label.Shadow")
	self.Base = {} :: { [Instance]: { Position: UDim2, Size: UDim2 } }
	for _, inst in { section, pose, self.Icon, self.ModeLabel, self.StatusLabel, self.TimerLabel, self.Jelly, self.Band } do
		if inst ~= nil and inst:IsA("GuiObject") then
			self.Base[inst] = { Position = inst.Position, Size = inst.Size }
		end
	end
	self.Written = {} :: { [string]: any } -- last values written (writes only on change)
	-- transparency: every part's authored value, multiplied by the banner's alpha (and the part's own)
	self.Fades = {} :: { [string]: { Fade } }
	local function fade(group: string, inst: Instance?, prop: string)
		if inst == nil then
			return
		end
		local list = self.Fades[group]
		if list == nil then
			list = {}
			self.Fades[group] = list
		end
		table.insert(list, { Inst = inst, Prop = prop, Base = (inst :: any)[prop] :: number, Last = nil })
	end
	fade("Body", self.Shadow, "BackgroundTransparency")
	fade("Body", self.Panel, "BackgroundTransparency")
	fade("Body", self.Halftone, "ImageTransparency")
	fade("Body", self.Grain, "ImageTransparency")
	fade("Icon", self.Icon, "ImageTransparency")
	fade("Mode", self.ModeLabel, "TextTransparency")
	fade("Status", self.StatusLabel, "TextTransparency")
	fade("Timer", self.TimerLabel, "TextTransparency")
	fade("Cancel", self.Jelly, "BackgroundTransparency")
	for _, label in { self.XText, self.XShadow } do
		if label ~= nil then
			fade("Cancel", label, "TextTransparency")
			local stroke = label:FindFirstChildOfClass("UIStroke")
			fade("Cancel", stroke, "Transparency")
		end
	end
	self.EdgeBase = if self.Edge ~= nil then 1 - self.Edge.BackgroundTransparency else 0.06
	-- the ink layer behind the banner (droplets and rings); runtime only
	self.Layer = InkSplat.layer(gui, "BannerInkFx", 0)
	self.Sprays = {
		Land = { Spray = InkSplat.Spray.new(self.Layer), Ts = 1.6 },
		Found = { Spray = InkSplat.Spray.new(self.Layer), Ts = 1.4 },
		Cancel = { Spray = InkSplat.Spray.new(self.Layer), Ts = 1.3 },
	}
	self.Rings = {} :: { Ring }
	self.Pending = {} :: { Fx }
	self.Connections = {} :: { RBXScriptConnection }
	self.T = 0
	self.Dock = 0
	self.DockVel = 0
	self.DockTarget = 0
	self.Hov = 0
	self.HovTarget = 0
	self.Squash = 0
	self.SquashVel = 0
	self.LastSize = Vector2.zero
	self.LastInset = -1
	self.LastLayout = nil :: Layout?
	-- the ✖ (UiFx: sounds, gamepad ring, the touch hit area; its own hover / press scale off: B3 / B4 are ours)
	local button = self.CancelButton
	if button ~= nil and button:IsA("GuiButton") then
		local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1 })
		self.Handle = handle
		table.insert(self.Connections, (handle.Activated :: any):Connect(function()
			if self.Shown and self.XGoneAt == nil and self.HideAt == nil then
				local cancel = self.Actions.Cancel
				if cancel ~= nil then
					cancel()
				end
			end
		end))
		table.insert(self.Connections, (handle.StateChanged :: any):Connect(function(visual: string)
			self:Hover(visual == "Hot" or visual == "Pressed")
		end))
	end
	self:Reset()
	return self
end

-- Everything away at once (no banner up).
function Banner.Reset(self: any)
	self.Shown = false
	self.LandAt = NEVER
	self.HideAt = nil
	self.Mode = ""
	self.PrevMode = nil
	self.ModeAt = NEVER
	self.Status = ""
	self.StatusColor = Banner.Colors.White
	self.StatusAt = NEVER
	self.StatusSlide = true
	self.Seconds = 0
	self.Frozen = true
	self.SecondAt = NEVER
	self.FoundAt = NEVER
	self.PunchAt = NEVER
	self.ShakeAt = NEVER
	self.XPressAt = NEVER
	self.XGoneAt = nil
	self.Hov = 0
	self.HovTarget = 0
	self.Squash = 0
	self.SquashVel = 0
	table.clear(self.Pending)
	self:Render()
end

-- B1: the banner lands with these texts (B5: again after a cancel).
function Banner.Land(self: any, mode: string, status: string, color: Color3, timer: number?)
	local t = self.T
	self.Shown = true
	self.LandAt = t
	self.HideAt = nil
	self.Mode = mode
	self.PrevMode = nil
	self.ModeAt = NEVER
	self.Status = status
	self.StatusColor = color
	self.StatusAt = t + 0.36
	self.StatusSlide = true
	self.Seconds = timer or 0
	self.Frozen = true
	self.SecondAt = NEVER
	self.FoundAt = NEVER
	self.PunchAt = NEVER
	self.ShakeAt = NEVER
	self.XPressAt = NEVER
	self.XGoneAt = nil
	table.clear(self.Pending)
	-- the pale ring and the navy drops at the hit (the land's peak, 3/4 of the way there)
	table.insert(self.Pending, { At = t + InkSplat.scaled(Banner.LandPreset.Hit) * 0.75, Kind = "Land" })
	self:Render()
end

function Banner.SetStatus(self: any, text: string, color: Color3)
	if text ~= self.Status then
		self.Status = text
		self.StatusAt = self.T
		self.StatusSlide = false
	end
	self.StatusColor = color
end

function Banner.SetTimer(self: any, seconds: number, frozen: boolean)
	local whole = math.max(0, math.floor(seconds))
	if whole ~= self.Seconds then
		if not frozen and whole >= 1 then
			self.SecondAt = self.T
		end
		self.Seconds = whole
	end
	self.Frozen = frozen
end

-- B10: one request switched the search: the mode flips, the timer restarts with a punch.
function Banner.SetMode(self: any, mode: string)
	if mode == self.Mode then
		return
	end
	self.PrevMode = self.Mode
	self.Mode = mode
	self.ModeAt = self.T
	self.SecondAt = NEVER
end

-- B7: MATCH FOUND!'s extras (the controller writes the status).
function Banner.Found(self: any)
	local t = self.T
	self.FoundAt = t
	self.PunchAt = t
	if self.XGoneAt == nil then
		self.XGoneAt = t + 0.12
	end
	table.insert(self.Pending, { At = t, Kind = "Found" })
end

-- B4: the ✖ press: dip, red ring + drops, the shake, then the banner dries at +0.85 (the controller writes CANCELLED).
function Banner.Cancel(self: any)
	local t = self.T
	self.XPressAt = t
	self.ShakeAt = t + 0.04
	self.HideAt = t + 0.85
	table.insert(self.Pending, { At = t, Kind = "Cancel" })
end

function Banner.HideCancel(self: any)
	if self.XGoneAt == nil then
		self.XGoneAt = self.T
	end
end

function Banner.ShowCancel(self: any)
	self.XGoneAt = nil
end

-- The banner dries away `delay` s from now (an earlier dry is kept).
function Banner.Dry(self: any, delay: number?)
	local at = self.T + (delay or 0)
	if self.HideAt == nil or at < self.HideAt then
		self.HideAt = at
	end
end

function Banner.SetDock(self: any, on: boolean)
	self.DockTarget = if on and self.Gui:GetAttribute("Dock") ~= false then 1 else 0
end

-- B3: the ✖ hovered / selected: eases to x1.1 + white 16 %, and the jelly gets a kick.
function Banner.Hover(self: any, on: boolean)
	if on and self.HovTarget == 0 then
		self.SquashVel += 2.4
	elseif not on and self.HovTarget == 1 then
		self.SquashVel -= 1.2
	end
	self.HovTarget = if on then 1 else 0
end

function Banner.IsShown(self: any): boolean
	return self.Shown
end

-- Dried away (or never up): the controller hides the screen.
function Banner.IsGone(self: any): boolean
	if not self.Shown then
		return true
	end
	return self.HideAt ~= nil and self.T - self.HideAt >= Banner.dryTime()
end

function Banner.GetCancel(self: any): GuiButton?
	return self.CancelButton
end

-- Specs / DevBridge: "CancelBtn" pressed like a click. true = it was there to press.
function Banner.Press(self: any, name: string): boolean
	if name ~= "CancelBtn" or self.CancelButton == nil or not self.CancelButton.Visible then
		return false
	end
	return UiFx.Activate(self.CancelButton)
end

------------------------------------------------------------------------------------------------
-- Step and render
------------------------------------------------------------------------------------------------

local function reducedMotion(): boolean
	local ok, value = pcall(UiFx.IsReducedMotion)
	return ok and value == true
end

-- writes a property only when it changed (by more than eps for numbers)
local function put(self: any, key: string, inst: Instance?, prop: string, value: any, eps: number?)
	if inst == nil then
		return
	end
	local last = self.Written[key]
	if last ~= nil then
		if type(value) == "number" and type(last) == "number" then
			if math.abs(value - last) <= (eps or 1e-4) then
				return
			end
		elseif last == value then
			return
		end
	end
	self.Written[key] = value;
	(inst :: any)[prop] = value
end

local function fadeGroup(self: any, group: string, alpha: number)
	for _, f in self.Fades[group] or {} do
		local value = 1 - (1 - f.Base) * alpha
		if f.Last == nil or math.abs(f.Last - value) > 1e-4 then
			f.Last = value;
			(f.Inst :: any)[f.Prop] = value
		end
	end
end

local function inset(): number
	local ok, topLeft = pcall(function(): Vector2
		return (GuiService:GetGuiInset())
	end)
	return if ok then topLeft.Y else 0
end

local function layoutStep(self: any, force: boolean?)
	local gui = self.Gui
	local size = gui.AbsoluteSize
	local top = inset()
	local moving = math.abs(self.Dock - self.DockTarget) > 1e-4 or math.abs(self.DockVel) > 1e-4
	if not force and not moving and size == self.LastSize and top == self.LastInset then
		return
	end
	self.LastSize = size
	self.LastInset = top
	local phoneHeight = gui:GetAttribute("PhoneHeight")
	local phoneScale = gui:GetAttribute("PhoneScale")
	local layout = Banner.layout(
		size,
		gui.AbsolutePosition.Y + top,
		top,
		self.Dock,
		if type(phoneHeight) == "number" then phoneHeight else nil,
		if type(phoneScale) == "number" and phoneScale > 0 then phoneScale else nil
	)
	self.LastLayout = layout
	local base = self.Base[self.Section]
	if layout == nil then
		-- no size (detached in a spec): the authored spot, only the dock's scale
		put(self, "SecPos", self.Section, "Position", base.Position)
		put(self, "SecScale", self.FitScale, "Scale", lerp(1, Banner.DockScale, self.Dock))
		return
	end
	put(self, "SecPos", self.Section, "Position", UDim2.new(base.Position.X.Scale, base.Position.X.Offset, 0, layout.CentreY))
	put(self, "SecScale", self.FitScale, "Scale", layout.Scale)
end

local function stepSprings(self: any, dt: number)
	-- the ✖'s hover look (in 0.12 s, out 0.15 s) and its jelly (k 320, c 9), the dock (k 260, c 22); 1/240 s sub-steps
	local tau = (if self.HovTarget > self.Hov then 0.12 else 0.15) / 3
	self.Hov += (self.HovTarget - self.Hov) * (1 - math.exp(-dt / math.max(tau, 1e-4)))
	if math.abs(self.HovTarget - self.Hov) < 1e-4 then
		self.Hov = self.HovTarget
	end
	local left = dt
	while left > 1e-7 do
		local h = math.min(left, 1 / 240)
		local a = -320 * self.Squash - 9 * self.SquashVel
		self.SquashVel += a * h
		self.Squash += self.SquashVel * h
		local d = -260 * (self.Dock - self.DockTarget) - 22 * self.DockVel
		self.DockVel += d * h
		self.Dock += self.DockVel * h
		left -= h
	end
	if math.abs(self.Dock - self.DockTarget) < 1e-4 and math.abs(self.DockVel) < 1e-4 then
		self.Dock = self.DockTarget
		self.DockVel = 0
	end
	if math.abs(self.Squash) < 1e-4 and math.abs(self.SquashVel) < 1e-4 then
		self.Squash = 0
		self.SquashVel = 0
	end
end

-- the panel's centre and the ✖'s centre in the ink layer (px), and abs px per banner design px
local function anchors(self: any): (Vector2?, Vector2?, number)
	local layer = self.Layer
	local pose = self.PoseFrame :: GuiObject
	local section = self.Section :: GuiObject
	if layer.AbsoluteSize.X <= 0 or pose.AbsoluteSize.X <= 0 then
		return nil, nil, 0
	end
	local f = section.AbsoluteSize.X / SEC_W
	local origin = layer.AbsolutePosition
	local centre = pose.AbsolutePosition + pose.AbsoluteSize / 2 - origin
	local cancel = self.CancelButton :: GuiObject?
	local x = if cancel ~= nil then cancel.AbsolutePosition + cancel.AbsoluteSize / 2 - origin else nil
	return centre, x, f
end

local function newRing(self: any, kind: string, color: Color3): GuiObject
	local ring: GuiObject
	if kind == "Cancel" then
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.Thickness = 1
		stroke.Parent = frame
		ring = frame
	else
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = Banner.RingImage
		image.ImageColor3 = color
		image.ImageTransparency = 1
		image.ScaleType = Enum.ScaleType.Stretch
		ring = image
	end
	ring.Name = kind .. "Ring"
	ring.Archivable = false
	ring.BorderSizePixel = 0
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Visible = false
	ring.ZIndex = 1
	ring.Parent = self.Layer
	return ring
end

local function launch(self: any, fx: Fx, reduced: boolean)
	if reduced then
		return
	end
	local centre, x, f = anchors(self)
	if centre == nil or f <= 0 then
		return
	end
	local colors = Banner.Colors
	local kind = fx.Kind
	local spray = self.Sprays[kind]
	local now = at(self.T, spray.Ts)
	if kind == "Land" then
		spray.Spray:Launch(now, centre, 300 * f, colors.Navy, { Count = 9, Distance = { 0.12, 0.42 }, Size = { 11, 19 }, Squash = 0.32, Seed = 17 })
	elseif kind == "Found" then
		spray.Spray:Launch(now, centre, 300 * f, colors.Lime, { Count = 14, Distance = { 0.2, 0.7 }, Size = { 11, 21 }, Squash = 0.34, Gravity = 700, Seed = 23 })
	elseif kind == "Cancel" and x ~= nil then
		spray.Spray:Launch(now, x, 40 * f, colors.Red, { Count = 7, Distance = { 0.3, 0.9 }, Size = { 9, 16 }, Gravity = 900, Seed = 41 })
	end
	local color = if kind == "Land" then colors.Pale elseif kind == "Found" then colors.Lime else colors.Red
	local ring = newRing(self, kind, color)
	table.insert(self.Rings, { Inst = ring, Kind = kind, At = self.T, Stroke = ring:FindFirstChildOfClass("UIStroke") })
end

local RING = {
	Land = { Rx = 330, Ry = 84, Width = 10, Ts = 1.6, Alpha = 0.95 },
	Found = { Rx = 345, Ry = 96, Width = 14, Ts = 1.5, Alpha = 1 },
	Cancel = { Rx = 48, Ry = 48, Width = 10, Ts = 1.2, Alpha = 1 },
}

local function stepFx(self: any, reduced: boolean)
	local t = self.T
	for index = #self.Pending, 1, -1 do
		local fx = self.Pending[index]
		if t >= fx.At then
			table.remove(self.Pending, index)
			launch(self, fx, reduced)
		end
	end
	for _, entry in self.Sprays do
		entry.Spray:Step(at(t, entry.Ts))
	end
	if #self.Rings == 0 then
		return
	end
	local centre, x, f = anchors(self)
	for index = #self.Rings, 1, -1 do
		local ring = self.Rings[index]
		local spec = RING[ring.Kind]
		local pose = Banner.burst(t - ring.At, spec.Ts)
		local age = t - ring.At
		if pose.Alpha <= 0.001 and age > 0.05 then
			ring.Inst:Destroy()
			table.remove(self.Rings, index)
			continue
		end
		local at2 = if ring.Kind == "Cancel" then x else centre
		if at2 == nil or f <= 0 then
			ring.Inst.Visible = false
			continue
		end
		ring.Inst.Visible = true
		ring.Inst.Position = UDim2.fromOffset(at2.X, at2.Y)
		ring.Inst.Size = UDim2.fromOffset(2 * spec.Rx * f * pose.Scale, 2 * spec.Ry * f * pose.Scale)
		local alpha = pose.Alpha * spec.Alpha
		if ring.Stroke ~= nil then
			ring.Stroke.Thickness = math.max(1, spec.Width * f * (0.4 + 0.6 * pose.Alpha))
			ring.Stroke.Transparency = 1 - alpha
		else
			(ring.Inst :: ImageLabel).ImageTransparency = 1 - alpha
		end
	end
end

-- B1-B12 at the binder's time (no clock reads: Step moves self.T).
function Banner.Render(self: any)
	local t = self.T
	local reduced = reducedMotion()
	if not self.Shown then
		for group in self.Fades do
			fadeGroup(self, group, 0)
		end
		put(self, "EdgeBG", self.Edge, "BackgroundTransparency", 1)
		put(self, "GlowVis", self.Glow, "Visible", false)
		put(self, "BandVis", self.Band, "Visible", false)
		put(self, "HiBG", self.Hi, "BackgroundTransparency", 1)
		put(self, "XVis", self.CancelButton, "Visible", false)
		return
	end
	local lt = t - self.LandAt
	-- the whole banner: the land (x4, 6° tilt), the MATCH FOUND! punch, the cancel shake, the dry
	local L = Banner.landPose(lt, reduced)
	local s, alpha = L.Scale, L.Alpha
	s *= Banner.punch(t - self.PunchAt, 1.05, 1.4, reduced)
	local tx = if reduced then 0 else Banner.shake(t - self.ShakeAt, 0.42, 9, 13)
	if self.HideAt ~= nil then
		local D = Banner.dry(t - self.HideAt, reduced)
		s *= D.Scale
		alpha *= D.Alpha
	end
	put(self, "PoseScale", self.PoseScale, "Scale", s)
	put(self, "PoseRot", self.PoseFrame, "Rotation", L.Rotation, 1e-3)
	local poseBase = self.Base[self.PoseFrame]
	put(self, "PosePos", self.PoseFrame, "Position", poseBase.Position + UDim2.fromScale(tx / SEC_W, 0))
	fadeGroup(self, "Body", alpha)
	-- the mode icon: a Dot land at +0.20 (x3), a punch on MATCH FOUND! and on a switch
	local I = Banner.dotPose(lt - 0.2, reduced)
	local iconScale = I.Scale * Banner.punch(t - self.FoundAt, 1.18, 1.4, reduced) * Banner.punch(t - self.ModeAt, 1.12, 1.2, reduced)
	put(self, "IconScale", scaleOf(self.Icon), "Scale", iconScale)
	fadeGroup(self, "Icon", I.Alpha * alpha)
	-- Mode: stamps in at +0.28 (1.5 -> 0.94 -> 1); a switch flips it (old squashes 0.09 s, new springs open 0.2 s)
	local text = self.Mode
	local ms = lt - 0.28
	local modeAlpha = if ms < 0 then 0 else 1
	local modeScale = if ms >= 0 then Banner.pop(ms, 0.32, 1.5, 0.94) else 1
	local fu = t - self.ModeAt
	if self.PrevMode ~= nil and fu >= 0 and fu < 0.3 then
		if fu < 0.09 then
			text = self.PrevMode
			modeScale *= 1 - outQuart(fu / 0.09)
		else
			modeScale *= math.max(0, outBack(u01(fu - 0.09, 0.2), 2.2))
		end
	end
	if reduced then
		modeScale = 1
	end
	put(self, "ModeText", self.ModeLabel, "Text", text)
	local modeBase = self.Base[self.ModeLabel]
	put(self, "ModeScale", scaleOf(self.ModeLabel), "Scale", modeScale)
	put(self, "ModePos", self.ModeLabel, "Position", modeBase.Position + UDim2.fromScale((modeScale - 1) * modeBase.Size.X.Scale / 2, (1 - modeScale) * 0.1 * modeBase.Size.Y.Scale))
	fadeGroup(self, "Mode", modeAlpha * alpha)
	-- Status: slides in after the land (x -14 -> 0, fades 0.2 s); a new line stamps (1.3 -> 0.96 -> 1); dots 3x/s
	put(self, "StatusText", self.StatusLabel, "Text", dots(self.Status, t - self.StatusAt))
	put(self, "StatusColor", self.StatusLabel, "TextColor3", self.StatusColor)
	local statusAlpha, slide, statusScale = 1, 0, 1
	if self.StatusSlide then
		local u = t - self.StatusAt
		statusAlpha = u01(u, 0.2)
		slide = if reduced then 0 else -14 * (1 - outCubic(u01(u, 0.3)))
	elseif not reduced then
		statusScale = Banner.pop(t - self.StatusAt, 0.3, 1.3, 0.96)
	end
	local statusBase = self.Base[self.StatusLabel]
	put(self, "StatusScale", scaleOf(self.StatusLabel), "Scale", statusScale)
	put(self, "StatusPos", self.StatusLabel, "Position", statusBase.Position + UDim2.fromScale(slide / PANEL_W + (statusScale - 1) * statusBase.Size.X.Scale / 2, (1 - statusScale) * 0.1 * statusBase.Size.Y.Scale))
	fadeGroup(self, "Status", statusAlpha * alpha)
	-- Timer: stamps in at +0.42 (1.4 -> 0.95 -> 1); a punch x1.12 on each new second; a switch punches it x1.2
	put(self, "TimerText", self.TimerLabel, "Text", clock(self.Seconds))
	local tt = lt - 0.42
	local timerScale = if tt < 0 or reduced then 1 else Banner.pop(tt, 0.3, 1.4, 0.95)
	if not self.Frozen then
		timerScale *= Banner.punch(t - self.SecondAt, 1.12, 1, reduced)
	end
	timerScale *= Banner.punch(t - self.ModeAt, 1.2, 1.2, reduced)
	local timerBase = self.Base[self.TimerLabel]
	put(self, "TimerScale", scaleOf(self.TimerLabel), "Scale", timerScale)
	put(self, "TimerPos", self.TimerLabel, "Position", timerBase.Position + UDim2.fromScale((timerScale - 1) * (0.5 - TIMER_PIVOT) * timerBase.Size.X.Scale, (1 - timerScale) * 0.1 * timerBase.Size.Y.Scale))
	fadeGroup(self, "Timer", (if tt < 0 then 0 else 1) * alpha)
	-- ✖: a Dot land at +0.48 (x3); hover x1.1 + white 16 % + the jelly; the press dip; dries when it goes
	local X = Banner.dotPose(lt - 0.48, reduced)
	local xs = X.Scale * (1 + 0.1 * self.Hov) * (if reduced then 1 else Banner.press(t - self.XPressAt))
	local xa = X.Alpha
	if self.XGoneAt ~= nil then
		local D = Banner.dry(t - self.XGoneAt, reduced)
		xs *= D.Scale
		xa *= D.Alpha
	end
	put(self, "XScale", scaleOf(self.Jelly), "Scale", xs)
	local sq = if reduced then 0 else math.clamp(self.Squash * 0.11, -0.16, 0.16)
	local jellyBase = self.Base[self.Jelly]
	put(self, "XSize", self.Jelly, "Size", UDim2.fromScale(jellyBase.Size.X.Scale * (1 + sq), jellyBase.Size.Y.Scale * (1 - sq)))
	put(self, "XPos", self.Jelly, "Position", jellyBase.Position + UDim2.fromScale(0, 0.35 * sq * jellyBase.Size.Y.Scale))
	fadeGroup(self, "Cancel", xa * alpha)
	put(self, "HiBG", self.Hi, "BackgroundTransparency", 1 - 0.16 * self.Hov * xa * alpha)
	put(self, "XVis", self.CancelButton, "Visible", xa * alpha > 0.02)
	-- MATCH FOUND!: a lime band runs along the Top Edge (0.5 s, fades 0.1 s); the edge and a glow under it stay lime and
	-- fade (in 0.12 s, out 1 s)
	local fl = t - self.FoundAt
	local bandOn = fl >= 0 and fl < 0.6 and not reduced
	put(self, "BandVis", self.Band, "Visible", bandOn)
	if bandOn then
		local bandAlpha = if fl < 0.5 then 1 else 1 - (fl - 0.5) / 0.1
		local left = lerp(-190, PANEL_W + 20, outCubic(math.min(fl / 0.5, 1)))
		local bandBase = self.Base[self.Band]
		put(self, "BandPos", self.Band, "Position", UDim2.fromScale((left + 95) / PANEL_W, bandBase.Position.Y.Scale))
		put(self, "BandBG", self.Band, "BackgroundTransparency", 1 - bandAlpha * alpha)
	end
	local g = if fl < 0 then 0 elseif fl < 0.12 then fl / 0.12 else math.max(0, 1 - (fl - 0.12) / 1.0)
	put(self, "GlowVis", self.Glow, "Visible", g > 0.001)
	if g > 0.001 then
		put(self, "GlowBG", self.Glow, "BackgroundTransparency", 1 - g * alpha)
		put(self, "EdgeColor", self.Edge, "BackgroundColor3", Banner.Colors.Lime)
		put(self, "EdgeBG", self.Edge, "BackgroundTransparency", 1 - (self.EdgeBase + (1 - self.EdgeBase) * g) * alpha)
	else
		put(self, "EdgeColor", self.Edge, "BackgroundColor3", Banner.Colors.White)
		put(self, "EdgeBG", self.Edge, "BackgroundTransparency", 1 - self.EdgeBase * alpha)
	end
end

function Banner.Step(self: any, dt: number)
	self.T += dt
	stepSprings(self, dt)
	layoutStep(self, false)
	self:Render()
	stepFx(self, reducedMotion())
end

-- Specs / DevBridge: what is on the banner.
function Banner.Inspect(self: any): { [string]: any }
	local layout = self.LastLayout
	return {
		Design = Banner.Design,
		Shown = self.Shown,
		Gone = self:IsGone(),
		Mode = self.Mode,
		ModeText = if self.ModeLabel ~= nil then self.ModeLabel.Text else nil,
		Status = self.Status,
		StatusText = if self.StatusLabel ~= nil then self.StatusLabel.Text else nil,
		StatusColor = if self.StatusLabel ~= nil then self.StatusLabel.TextColor3 else nil,
		Timer = if self.TimerLabel ~= nil then self.TimerLabel.Text else nil,
		Seconds = self.Seconds,
		Frozen = self.Frozen,
		Cancel = self.CancelButton ~= nil and self.CancelButton.Visible,
		CancelGone = self.XGoneAt ~= nil,
		Drying = self.HideAt ~= nil,
		Dock = self.Dock,
		DockTarget = self.DockTarget,
		Scale = if self.FitScale ~= nil then self.FitScale.Scale else 1,
		PoseScale = if self.PoseScale ~= nil then self.PoseScale.Scale else 1,
		Rotation = self.PoseFrame.Rotation,
		Phone = layout ~= nil and layout.Phone,
		CentreY = if layout ~= nil then layout.CentreY else nil,
		Hover = self.Hov,
		Rings = #self.Rings,
		Drops = self.Sprays.Land.Spray:Count() + self.Sprays.Found.Spray:Count() + self.Sprays.Cancel.Spray:Count(),
		Time = self.T,
	}
end

function Banner.Destroy(self: any)
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	for _, ring in self.Rings do
		ring.Inst:Destroy()
	end
	table.clear(self.Rings)
	for _, entry in self.Sprays do
		entry.Spray:Destroy()
	end
	if self.Layer ~= nil then
		self.Layer:Destroy()
	end
end

return Banner
