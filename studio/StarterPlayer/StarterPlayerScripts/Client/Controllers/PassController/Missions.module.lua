--!strict
--[[
	PassController.Missions — the Missions screen (Figma InkShot FinalChallanges 1598:407) on PassScreen's Missions frame
	(reference/missions/PLAN.md §3-§8; build contract reference/missions/build/CONTRACT.md §2 tree, §3 view, §5 API).
	The user, 2026-11-04: "Look at the entire plan and implement it into Studio ... make sure its scaled for all devices
	Mobile, Console, and PC ... Make sure all the features that are from the plan are working with Studio."

	(audit 2026-11-14, round 7, client_ui_meta#8) the ModuleScript's attribute SafeInsets (unset = the template's None): bind
	sets the PassScreen to DeviceSafeInsets, as the other lobby screens are, so its phone layout's DAILY / RESET / BACK
	sit 14 units from the safe edge, not under a notch.

	API (PassController binds it lazily when the gui has a Missions frame; specs too)
	  Missions.bind(gui, actions) -> Binder
	    actions = { Back = fn(), Claim = fn(kind, slot) -> (sent, reason?), Reset = fn() -> (sent, reason?),
	                Plus = fn("Coins" | "Gems") -> handled?, Sound = fn(cue),
	                -- optional: Revealed = fn() -> boolean (the open wipe's hole is opening), ServerNow = fn() -> number,
	                --           Input = fn() -> { Touch, TenFoot, Gamepad } (the real device) }
	  binder:SetData(view, coins, gems, serverNow)   view = ProfileView.Missions (CONTRACT §3) or nil
	  binder:ClaimResult(result) / binder:ResetResult(result)   the server's answers (M6 / M5 finish on them)
	  binder:Shown() / :Hidden() / :Step(dt) / :Press(path) -> boolean / :GetDefault() -> GuiObject? / :Inspect() / :Destroy()
	  binder:SetDevice(kind?, size?)   previews / specs: "Phone" | "Tablet" | "Gamepad" | "Wide" | nil (real); size = the
	                                   screen in px (default: the Missions frame's AbsoluteSize)
	  binder:CycleTab(dir) -> boolean (LB / RB, Q / E)   binder:HandleBack() -> boolean (B / Backspace: M9, then Back)
	  binder:SetTab(name) -> boolean   binder:Hover(path, on)   binder:Select(path)   (specs, previews)
	Press paths: "Back", "Reset", "Daily", "Rewards", "Challenges", "Plus.Coins", "Plus.Gems", "Tag",
	  "Claim.<Daily|Special|Tier>.<slot>" (the BtnName forms work too: "BackBtn", "ResetBtn", ...).

	Motion (every number from the sibling MissionsMotion; one clock: Step(dt), nothing reads os.clock):
	  M1 open at the open wipe's reveal + 0.05 (E1); M2 REWARDS <-> CHALLENGES; M3 press squash (touch: from touch-down,
	  M10); M4 hover / pad focus (+5 %, glow 0.61 -> 0.21; cards #282828 -> #343434); M5 RESET (SURE? 2 s, then the
	  unfinished daily cards flip 35 ms apart; dimmed until ResetsAt; E5 deny on a used RESET); M6 claim (CLAIMED, dimmed
	  in place D17; rewards fly to the counters E6, count-up + bump E7; the track, the pill, the tag, SPECIAL follow the
	  server's next view); M7 the timers roll; M8 / E8 scrolling lists with soft edges; M9 close (fold bottom-first, then
	  fade + x0.985); M11 a mission done while open: chips slide, the stripe grows, CLAIM pops up (hidden until done,
	  D25); E9 the pad focus ring; D16 the "+" (ShopController:OpenAtPacks() through actions.Plus, else "Soon!").
	  Ink (PassController.Missions.MissionsInk, ms-ink) is called through pcall: a missing module changes nothing else.
	Layouts (MissionsLayout): PC board, ultrawide edge pins (D11), console x0.92 + glyphs LB / RB / X / B + the focus
	ring + the gamepad graph (D12), tablet / phone touch layouts (D10).
	Transparency: the parts this screen fades are recorded at bind (authored values) and written against those; while
	it opens or closes it rewrites every frame (UiScreens' Transitions write the same properties). A show without the
	open wipe cancels the policy's Pop and plays M1 instead. Everything the binder makes carries MissionsRuntime = true.
	Owner: ms-screen, "Missions build: screen binder + motion" (reference/missions/build/ms-screen/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local MissionsMotion = require(script.MissionsMotion)
local MissionsLayout = require(script.MissionsLayout)

local T: any = MissionsMotion.T
local C: any = MissionsMotion.Colors
local SW: any = MissionsMotion.Switches
local ease = MissionsMotion.ease

local Missions = {}

Missions.Design = "Missions"
Missions.RuntimeAttribute = "MissionsRuntime"
Missions.PadAction = "MissionsPadReset"
Missions.PadPriority = 3101 -- one above the menu facade's bindings (3100), only while the screen is up (FinalSettings')
Missions.Tabs = table.freeze({ "Rewards", "Challenges" }) -- left to right (LB / RB)
Missions.Tiers = 19
Missions.CloseDelay = 0.05 -- BACK: s between the click and the close, so its squash and splat read first
Missions.FlipWait = 2.5 -- s a flipped card waits closed for its new line before it flips back in
Missions.SelectDelay = 0.35 -- pad: s after a tab switch before the ring jumps to the new tab's first item
Missions.SoonHold = 1.2

type Spec = MissionsMotion.Spec

------------------------------------------------------------------------------------------------
-- Lazy modules (pcall: a missing or broken one changes nothing else)
------------------------------------------------------------------------------------------------

local cache: { [string]: any } = {}

local function lazy(key: string, find: () -> Instance?): any
	local known = cache[key]
	if known ~= nil then
		return if known == false then nil else known
	end
	local result: any = false
	local ok, module = pcall(find)
	if ok and module ~= nil and module:IsA("ModuleScript") then
		local loaded, value = pcall(require, module)
		if loaded and value ~= nil then
			result = value
		end
	end
	cache[key] = result
	return if result == false then nil else result
end

local function controllersFolder(): Instance?
	local pass = script.Parent
	return if pass ~= nil then pass.Parent else nil
end

local function clientFolder(): Instance?
	local controllers = controllersFolder()
	return if controllers ~= nil then controllers.Parent else nil
end

local function uiModule(name: string): any
	return lazy(name, function(): Instance?
		local client = clientFolder()
		local ui = if client ~= nil then client:FindFirstChild("UI") else nil
		return if ui ~= nil then ui:FindFirstChild(name) else nil
	end)
end

local function transitionsModule(): any
	return lazy("Transitions", function(): Instance?
		local controllers = controllersFolder()
		local screens = if controllers ~= nil then controllers:FindFirstChild("UiScreens") else nil
		return if screens ~= nil then screens:FindFirstChild("Transitions") else nil
	end)
end

local function glyphsModule(): any
	return lazy("Glyphs", function(): Instance?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local input = if shared ~= nil then shared:FindFirstChild("Input") else nil
		return if input ~= nil then input:FindFirstChild("Glyphs") else nil
	end)
end

------------------------------------------------------------------------------------------------
-- Helpers (pure)
------------------------------------------------------------------------------------------------

type Anim = { From: number, To: number, At: number, Spec: Spec }

local function anim(v: number, spec: Spec): Anim
	return { From = v, To = v, At = -math.huge, Spec = spec }
end

local function aval(a: Anim, t: number): number
	if a.From == a.To then
		return a.To
	end
	local u = (t - a.At) / a.Spec.Time
	if u ~= u or u <= 0 then
		return a.From
	elseif u >= 1 then
		return a.To
	end
	return a.From + (a.To - a.From) * ease(a.Spec, u)
end

-- to `to` from wherever it is now; `at` delays the start (the value waits at the current one)
local function ato(a: Anim, to: number, t: number, spec: Spec?, at: number?)
	a.From = aval(a, t)
	a.To = to
	a.At = at or t
	if spec ~= nil then
		a.Spec = spec
	end
end

local function aset(a: Anim, v: number)
	a.From = v
	a.To = v
	a.At = -math.huge
end

local function aend(a: Anim): number
	return if a.From == a.To then -math.huge else a.At + a.Spec.Time
end

local function bump(spec: Spec, age: number): number
	local q = age / spec.Time
	if q ~= q or q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * ease(spec, q))
end

local function lerpColor(a: Color3, b: Color3, k: number): Color3
	return a:Lerp(b, math.clamp(k, 0, 1))
end

type Box = { X: number, Y: number, W: number, H: number }

local function box(x: number, y: number, w: number, h: number): Box
	return { X = x, Y = y, W = w, H = h }
end

-- the box of `obj` in `root`'s design px (root = rootSize), from Position / Size / AnchorPoint alone (works in Edit and
-- in ServerStorage, where nothing is laid out). ScrollingFrame canvases count from the frame's top-left.
local function boxIn(obj: Instance, root: Instance, rootSize: Vector2): Box
	local chain: { Instance } = {}
	local node: Instance? = obj
	while node ~= nil and node ~= root do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local x, y, w, h = 0, 0, rootSize.X, rootSize.Y
	for _, n in chain do
		if n:IsA("GuiObject") then
			local s, p, a = n.Size, n.Position, n.AnchorPoint
			local parentW, parentH = w, h
			local parent = n.Parent
			if parent ~= nil and parent:IsA("ScrollingFrame") then
				local grand = parent.Parent
				local gw, gh = parentW, parentH
				if grand ~= nil and grand:IsA("GuiObject") then
					-- CanvasSize Scale is relative to the ScrollingFrame's parent: undo our own scale to get it
					local own = parent.Size
					gw = if own.X.Scale ~= 0 then (parentW - own.X.Offset) / own.X.Scale else parentW
					gh = if own.Y.Scale ~= 0 then (parentH - own.Y.Offset) / own.Y.Scale else parentH
				end
				local cs = parent.CanvasSize
				parentW = math.max(parentW, cs.X.Scale * gw + cs.X.Offset)
				parentH = math.max(parentH, cs.Y.Scale * gh + cs.Y.Offset)
			end
			local nw = s.X.Scale * parentW + s.X.Offset
			local nh = s.Y.Scale * parentH + s.Y.Offset
			x = x + p.X.Scale * parentW + p.X.Offset - a.X * nw
			y = y + p.Y.Scale * parentH + p.Y.Offset - a.Y * nh
			w, h = nw, nh
		end
	end
	return box(x, y, w, h)
end

-- puts `obj` (AnchorPoint 0.5) on `b`, both in the same design space as `parent`
local function place(obj: GuiObject, b: Box, parent: Box)
	local pw = if math.abs(parent.W) > 1e-6 then parent.W else 1
	local ph = if math.abs(parent.H) > 1e-6 then parent.H else 1
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	obj.Position = UDim2.fromScale((b.X + b.W / 2 - parent.X) / pw, (b.Y + b.H / 2 - parent.Y) / ph)
	obj.Size = UDim2.fromScale(b.W / pw, b.H / ph)
end

local function scaleSize(z: UDim2, sx: number, sy: number): UDim2
	return UDim2.new(z.X.Scale * sx, z.X.Offset * sx, z.Y.Scale * sy, z.Y.Offset * sy)
end

local function find(root: Instance?, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- a part by its CONTRACT §2 path, else by name anywhere under `root` (the import may nest it one level deeper)
local function pick(root: Instance?, path: string): Instance?
	local exact = find(root, path)
	if exact ~= nil or root == nil then
		return exact
	end
	local name = string.match(path, "([^%.]+)$") :: string
	return (root :: Instance):FindFirstChild(name, true)
end

local function asGui(x: Instance?): GuiObject?
	return if x ~= nil and x:IsA("GuiObject") then x else nil
end

local function setText(label: Instance?, text: string)
	if label == nil then
		return
	end
	local l = label :: any
	if (label:IsA("TextLabel") or label:IsA("TextButton")) and l.Text ~= text then
		local fx = uiModule("UiFx")
		if fx ~= nil and type(fx.SetText) == "function" then
			local ok = pcall(fx.SetText, label, text)
			if ok then
				return
			end
		end
		l.Text = text
	end
end

local function textWidth(text: string, size: number): number
	local ok, v = pcall(function(): Vector2
		return TextService:GetTextSize(text, math.max(1, math.floor(size * 4 + 0.5)), Enum.Font.FredokaOne, Vector2.new(100000, 100000))
	end)
	return if ok then v.X / 4 else #text * size * 0.6
end

------------------------------------------------------------------------------------------------
-- Faders (transparency against the authored values, no CanvasGroups: text stays crisp)
------------------------------------------------------------------------------------------------

type FadeEntry = { I: Instance, P: string, B: number }
type Fader = { E: { FadeEntry }, A: number }

local function fader(root: Instance?, skip: ((Instance) -> boolean)?): Fader
	local entries: { FadeEntry } = {}
	local function add(inst: Instance, prop: string, value: number)
		if value < 0.999 then
			table.insert(entries, { I = inst, P = prop, B = value })
		end
	end
	local function visit(inst: Instance)
		if skip ~= nil and skip(inst) then
			return
		end
		if inst:GetAttribute("MissionsInk") == true then
			return -- the ink's own pieces
		end
		if inst:IsA("GuiObject") then
			add(inst, "BackgroundTransparency", inst.BackgroundTransparency)
			if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
				add(inst, "TextTransparency", (inst :: any).TextTransparency)
				add(inst, "TextStrokeTransparency", (inst :: any).TextStrokeTransparency)
			elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
				add(inst, "ImageTransparency", (inst :: any).ImageTransparency)
			end
		elseif inst:IsA("UIStroke") then
			add(inst, "Transparency", inst.Transparency)
		end
		for _, child in inst:GetChildren() do
			visit(child)
		end
	end
	if root ~= nil then
		visit(root)
	end
	return { E = entries, A = 1 }
end

local function fadeTo(f: Fader?, alpha: number, force: boolean?)
	if f == nil then
		return
	end
	local a = if alpha ~= alpha then 0 else math.clamp(alpha, 0, 1)
	if not force and math.abs(a - f.A) < 0.0005 then
		return
	end
	f.A = a
	local hide = 1 - a
	for _, e in f.E do
		local v = e.B + (1 - e.B) * hide
		local inst = e.I :: any
		if inst[e.P] ~= v then
			inst[e.P] = v
		end
	end
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

-- an animated piece of the screen (layer parts, buttons): its laid-out Position / Size and the px -> Scale factors of
-- its parent, so offsets in design px stay right on any screen
type Part = {
	Name: string,
	Obj: GuiObject,
	Fade: Fader?,
	Pos: UDim2,
	Size: UDim2,
	PxX: number,
	PxY: number,
	DX: number,
	DY: number,
	S: number,
	A: number,
}

local function newPart(name: string, obj: GuiObject, f: Fader?): Part
	return { Name = name, Obj = obj, Fade = f, Pos = obj.Position, Size = obj.Size, PxX = 0, PxY = 0, DX = 0, DY = 0, S = 1, A = 1 }
end

local function writePart(p: Part, dx: number, dy: number, s: number, a: number, force: boolean)
	if force or dx ~= p.DX or dy ~= p.DY then
		p.Obj.Position = p.Pos + UDim2.fromScale(dx * p.PxX, dy * p.PxY)
		p.DX, p.DY = dx, dy
	end
	if force or s ~= p.S then
		p.Obj.Size = scaleSize(p.Size, s, s)
		p.S = s
	end
	fadeTo(p.Fade, a, force)
	p.A = a
end

local Binder = {}
Binder.__index = Binder

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

function Missions.bind(gui: ScreenGui, actions: any): any
	if script:GetAttribute("SafeInsets") == true then
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- (audit 2026-11-14, round 7, client_ui_meta#8)
	end
	local root = gui:FindFirstChild("Missions")
	assert(root ~= nil and root:IsA("GuiObject"), "Missions.bind: no Missions frame in " .. gui.Name)
	local board = root:FindFirstChild("Board")
	assert(board ~= nil and board:IsA("GuiObject"), "Missions.bind: no Missions.Board in " .. gui.Name)
	local templates = board:FindFirstChild("Templates")
	assert(templates ~= nil and templates:FindFirstChild("Card") ~= nil, "Missions.bind: no Board.Templates.Card in " .. gui.Name)
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self.Root = root
	self.Board = board
	self.Templates = templates
	self.Actions = actions or {}
	self._t = 0
	self._shown = false
	self._phase = "closed"
	self._shownAt = -math.huge
	self._openAt = math.huge
	self._closeAt = math.huge
	self._closeEnd = math.huge
	self._tab = "Challenges"
	self._conns = {} :: { RBXScriptConnection }
	self._runtime = {} :: { Instance }
	self._missing = {} :: { string }
	self._jobs = {} :: { { At: number, Fn: () -> () } }
	self._sounds = {} :: { string }
	self._presses = {} :: { string }
	self._warnings = 0
	self._warned = {} :: { [string]: boolean }
	self._flights = {} :: { any }
	self._flyPool = {} :: { [string]: { GuiObject } }
	self._soon = {} :: { [string]: any }
	self._wake = math.huge -- something animates until this time (the open / close force-writes regardless)
	self._inkIdle = false -- (2026-11-13, round 4 perf, audit client_ui_meta#13) the ink's last Step found nothing live
	self._inkLag = 0 -- (2026-11-13, round 4 perf, audit client_ui_meta#13) seconds its clock owes for the frames it skipped
	self._view = nil
	self._server = { Now = 0, At = 0 }
	self._override = nil
	self._sizeOverride = nil
	self._padBound = false
	self._focus = { Object = nil, From = nil, At = -math.huge, Shown = nil, A = anim(0, T.Focus) }
	self._lastCard = nil
	self._hover = {} :: { [string]: boolean }
	self._lastClaim = nil
	self:_findParts()
	self:_makeRuntime()
	self:_recordRest()
	self:_buildLists()
	self:_wireButtons()
	self:_makeInk()
	self:_relayout(true)
	self:_restAll()
	-- the screen's own size and the input kind (pad glyphs / ring, touch layouts) re-lay it out
	-- (2026-11-12, audit client_ui_meta#22) not while hidden: Shown re-lays it out (a gamepad / keyboard switch in a
	-- match re-laid out all 27 cards of a hidden screen)
	table.insert(self._conns, (root :: GuiObject):GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self._sizeOverride == nil and self._shown then
			self:_relayout(false)
		end
	end))
	table.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function()
		if self._override == nil and self._shown then
			local before = if self._layout ~= nil then self._layout.Device.Name .. tostring(self._layout.Device.Pad) else ""
			local device = self:_deviceNow()
			if device.Name .. tostring(device.Pad) ~= before then
				self:_relayout(false)
			end
		end
	end))
	table.insert(self._conns, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled and not self._shown then
			self:_restAll() -- the screen is off: authored values back, so the next show starts from them
		end
	end))
	table.insert(self._conns, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		self:_onSelection()
	end))
	return self
end

function Binder._warn(self: any, key: string, message: string)
	if self._warned[key] then
		return
	end
	self._warned[key] = true
	self._warnings += 1
	warn("[PassController.Missions] " .. message)
end

function Binder._mark(self: any, inst: Instance)
	inst:SetAttribute(Missions.RuntimeAttribute, true)
	inst.Archivable = false
	table.insert(self._runtime, inst)
end

-- every part of CONTRACT §2 (missing optional ones are listed in Inspect().Missing)
function Binder._findParts(self: any)
	local root, board, templates = self.Root, self.Board, self.Templates
	local P: any = {}
	self.P = P
	local function need(key: string, base: Instance?, path: string): any
		local found = pick(base, path)
		if found == nil then
			table.insert(self._missing, path)
		end
		P[key] = found
		return found
	end
	need("Background", root, "Background")
	need("Pattern", root, "Background.Pattern")
	need("SplatsBehind", board, "SplatsBehind")
	need("SplatTL", board, "SplatsBehind.SplatTL")
	need("SplatTR", board, "SplatsBehind.SplatTR")
	need("SplatBR", board, "SplatsBehind.SplatBR")
	local left = need("Left", board, "Left")
	need("RewardPanel", left, "RewardPanel")
	need("SplatBL", left, "SplatBL")
	need("Rail", left, "Rail")
	need("DailySplat", left, "Rail.DailySplat")
	need("NextLabel", left, "NextLabel")
	need("NextName", left, "NextName")
	local ring = need("Ring", left, "Ring")
	need("RingGlow", ring, "Glow")
	need("ArcLeft", ring, "ArcLeft")
	need("ArcRight", ring, "ArcRight")
	need("Portrait", ring, "Portrait")
	local pill = need("CountPill", left, "CountPill")
	need("PillLabel", pill, "Label")
	local tag = need("ClaimableTag", left, "ClaimableTag")
	need("TagLabel", tag, "Label")
	need("TagArt", tag, "Art")
	local daily = need("DailyBtn", left, "DailyBtn")
	need("DailyArt", daily, "Art")
	need("DailyTexture", daily, "Texture")
	need("DailyLabel", daily, "Label")
	need("DailyPill", daily, "TimerPill")
	need("DailyClock", daily, "TimerPill.Clock")
	need("DailyTime", daily, "TimerPill.Time")
	local reset = need("ResetBtn", left, "ResetBtn")
	need("ResetArt", reset, "Art")
	need("ResetLabel", reset, "Label")
	need("ResetSure", reset, "Sure")
	need("ResetPill", reset, "TimerPill")
	need("ResetClock", reset, "TimerPill.Clock")
	need("ResetTime", reset, "TimerPill.Time")
	local back = need("BackBtn", left, "BackBtn")
	need("BackArt", back, "Art")
	local centre = need("Centre", board, "Centre")
	need("SubTabs", centre, "SubTabs")
	need("RewardsBtn", centre, "SubTabs.RewardsBtn")
	need("ChallengesBtn", centre, "SubTabs.ChallengesBtn")
	need("TabSplat", centre, "SubTabs.TabSplat")
	need("List", centre, "List")
	need("ChallengesList", centre, "List.Challenges")
	need("RewardsList", centre, "List.Rewards")
	local right = need("Right", board, "Right")
	local coins = need("Coins", right, "Coins")
	need("CoinsIcon", coins, "Icon")
	need("CoinsHolder", coins, "Holder")
	need("CoinsAmount", coins, "Amount")
	need("CoinsPlus", coins, "PlusBtn")
	local gems = need("Gems", right, "Gems")
	need("GemsIcon", gems, "Icon")
	need("GemsHolder", gems, "Holder")
	need("GemsAmount", gems, "Amount")
	need("GemsPlus", gems, "PlusBtn")
	need("FlyLayer", board, "FlyLayer")
	need("FocusRing", board, "FocusRing")
	P.Templates = templates
	P.CardTemplate = templates:FindFirstChild("Card")
	P.TagTemplate = templates:FindFirstChild("SectionTag")
	P.TagSpecialTemplate = templates:FindFirstChild("SectionTagSpecial")
	P.SplatTemplate = templates:FindFirstChild("Splat")
	P.DropTemplate = templates:FindFirstChild("Drop")
	P.FlyCoin = templates:FindFirstChild("FlyCoin")
	P.FlyGem = templates:FindFirstChild("FlyGem")
	-- the tab buttons' looks
	for _, name in Missions.Tabs do
		local btn = P[name .. "Btn"]
		P[name .. "On"] = pick(btn, "ArtOn")
		P[name .. "Off"] = pick(btn, "ArtOff")
		P[name .. "Texture"] = pick(btn, "Texture")
		P[name .. "Label"] = pick(btn, "Label")
	end
	P.SureArt = pick(P.ResetSure, "Art")
	P.SureLabel = pick(P.ResetSure, "Label")
	-- SURE? (M5) is a hidden state: its pictures and words must hold their visible values when the faders read them (the
	-- faders skip parts at >= 0.999). Found at 1, the red bar never showed (live playtest 11-05). Its frame stays hidden
	-- (Step shows it while armed).
	if P.ResetSure ~= nil then
		for _, inst in P.ResetSure:GetDescendants() do
			if (inst:IsA("ImageLabel") or inst:IsA("ImageButton")) and (inst :: any).ImageTransparency >= 0.999 then
				(inst :: any).ImageTransparency = 0
			elseif (inst:IsA("TextLabel") or inst:IsA("TextButton")) and (inst :: any).TextTransparency >= 0.999 then
				(inst :: any).TextTransparency = 0
			end
		end
	end
	-- the import authors the closed tab's ArtOn / Texture / Glow at ImageTransparency 1 and its ArtOff at 0 (the open
	-- tab the other way round): both tabs get each look's visible value, so either look can fade in on either tab (M2;
	-- the faders and the tab glow code draw the open / closed looks). The tab that was open is remembered for its label.
	local openBest = math.huge
	for _, name in Missions.Tabs do
		local on = P[name .. "On"]
		if on ~= nil and (on:IsA("ImageLabel") or on:IsA("ImageButton")) and (on :: any).ImageTransparency < openBest then
			openBest = (on :: any).ImageTransparency
			self._templateOpenTab = name
		end
	end
	for _, part in { "On", "Off", "Texture", "Glow" } do
		local images: { Instance } = {}
		local best = math.huge
		for _, name in Missions.Tabs do
			local btn = P[name .. "Btn"]
			local inst = if part == "Glow" then (if btn ~= nil then btn:FindFirstChild("Glow") else nil) else P[name .. part]
			if inst ~= nil and (inst:IsA("ImageLabel") or inst:IsA("ImageButton")) then
				table.insert(images, inst)
				best = math.min(best, (inst :: any).ImageTransparency)
			end
		end
		if best < 0.999 then
			for _, inst in images do
				(inst :: any).ImageTransparency = best
			end
		end
	end
end

-- parts the template doesn't have: the Board's Fit scale + aspect lock, soft list edges, the time rollers, the tag's
-- touch area, pad glyphs, the focus ring's stroke when the template's has none
function Binder._makeRuntime(self: any)
	local P, board = self.P, self.Board
	local fit = board:FindFirstChild("Fit")
	if fit == nil or not fit:IsA("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "Fit"
		made.Parent = board
		self:_mark(made)
		fit = made
	end
	P.Fit = fit
	local aspect = board:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect == nil then
		local made = Instance.new("UIAspectRatioConstraint")
		made.AspectRatio = 16 / 9
		made.Parent = board
		self:_mark(made)
		aspect = made
	end
	P.Aspect = aspect
	-- the time rollers (M7): a copy of each Time label that slides in from below
	for _, key in { "Daily", "Reset" } do
		local time = asGui(P[key .. "Time"])
		local pill = asGui(P[key .. "Pill"])
		if time ~= nil then
			local next = time:Clone()
			next.Name = "TimeNext"
			next.Visible = false
			next.Parent = time.Parent
			self:_mark(next)
			P[key .. "TimeNext"] = next
		end
		if pill ~= nil then
			pill.ClipsDescendants = true
		end
	end
	-- the soft list edges (E8): the screen's base colour fading over the rows where they hide
	local list = asGui(P.List)
	if list ~= nil then
		list.ClipsDescendants = true
		local base = if P.Background ~= nil and P.Background:IsA("GuiObject") then (P.Background :: GuiObject).BackgroundColor3 else Color3.fromHex("FFC85C")
		local function edge(name: string, top: boolean): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = base
			f.BorderSizePixel = 0
			f.BackgroundTransparency = 0
			f.ZIndex = 20
			f.Visible = false
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = if top
				then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
				else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
			g.Parent = f
			f.Parent = list
			self:_mark(f)
			return f
		end
		P.EdgeTop = edge("EdgeTop", true)
		P.EdgeBottom = edge("EdgeBottom", false)
	end
	-- the claimable tag answers a click / tap (opens REWARDS) with a 44 pt touch area
	local tag = asGui(P.ClaimableTag)
	if tag ~= nil then
		local hit = Instance.new("TextButton")
		hit.Name = "TagHit"
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = UDim2.fromScale(1, 1)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = tag.ZIndex + 5
		hit.Selectable = false
		hit.Parent = tag
		self:_mark(hit)
		local touch = Instance.new("UISizeConstraint")
		touch.MinSize = Vector2.new(0, 0)
		touch.Parent = hit
		self:_mark(touch)
		P.TagHit = hit
		P.TagTouch = touch
	end
	-- the focus ring (E9): white 4 px + a green glow; the template's own stroke when it has one
	local ring = asGui(P.FocusRing)
	if ring == nil then
		local made = Instance.new("Frame")
		made.Name = "FocusRing"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BackgroundTransparency = 1
		made.Visible = false
		made.ZIndex = 60
		made.Parent = board
		self:_mark(made)
		ring = made
		P.FocusRing = made
	end
	local fr = ring :: GuiObject
	fr.Visible = false
	fr.ZIndex = math.max(fr.ZIndex, 60)
	local stroke = fr:FindFirstChildOfClass("UIStroke")
	if stroke == nil then
		local made = Instance.new("UIStroke")
		made.Color = Color3.new(1, 1, 1)
		made.Thickness = T.Focus.Ring or 4
		made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		made.Parent = fr
		self:_mark(made)
		stroke = made
		local glow = Instance.new("UIStroke")
		glow.Name = "Glow"
		glow.Color = C.FocusGlow
		glow.Thickness = (T.Focus.Ring or 4) * 3
		glow.Transparency = 0.55
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		glow.Parent = fr
		self:_mark(glow)
		P.FocusGlow = glow
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = fr
		self:_mark(corner)
	end
	P.FocusStroke = stroke
	-- the native selection highlight is replaced by the focus ring
	local blank = Instance.new("Frame")
	blank.Name = "NoSelectionImage"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)
	self:_mark(blank)
	self._blank = blank
	-- pad glyphs (console): LB / RB on the sub tabs, X on RESET, B on BACK
	self._glyphs = {} :: { any }
	local function glyph(name: string, key: Enum.KeyCode, text: string, color: Color3, square: boolean, parent: Instance?): GuiObject?
		if parent == nil then
			return nil
		end
		local g = Instance.new("Frame")
		g.Name = "Glyph" .. name
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.BackgroundColor3 = color
		g.BorderSizePixel = 0
		g.ZIndex = 30
		g.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = if square then UDim.new(0.25, 0) else UDim.new(0.5, 0)
		corner.Parent = g
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.52)
		label.Size = UDim2.fromScale(0.8, 0.62)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		local glyphs = glyphsModule()
		local shown = text
		if glyphs ~= nil and type(glyphs.ForKeyCode) == "function" then
			local ok, g2 = pcall(glyphs.ForKeyCode, key)
			if ok and type(g2) == "table" and type(g2.Text) == "string" and g2.Text ~= "" then
				shown = g2.Text
			end
		end
		label.Text = shown
		label.ZIndex = 31
		label.Parent = g
		g.Parent = parent
		self:_mark(g)
		table.insert(self._glyphs, { Name = name, Frame = g, Square = square })
		return g
	end
	glyph("LB", Enum.KeyCode.ButtonL1, "LB", Color3.fromHex("2B2B2B"), true, P.SubTabs)
	glyph("RB", Enum.KeyCode.ButtonR1, "RB", Color3.fromHex("2B2B2B"), true, P.SubTabs)
	glyph("B", Enum.KeyCode.ButtonB, "B", Color3.fromHex("D8344E"), false, P.Left)
	glyph("X", Enum.KeyCode.ButtonX, "X", Color3.fromHex("2F6FE0"), false, P.Left)
end

-- the authored placement of every part the layouts move (put back on the board layout)
function Binder._recordRest(self: any)
	local rest: { [Instance]: any } = {}
	self._rest = rest
	-- the import's Board is canvas px (OFFSET) under its UIScale "Fit" (ms-import README §3): the binder sizes it to the
	-- layout's canvas and Fit scales it to the screen. A Scale board (1, 1 + an aspect lock) takes only Safe on Fit.
	local bsz = (self.Board :: GuiObject).Size
	self._offsetBoard = bsz.X.Scale == 0 and bsz.Y.Scale == 0 and bsz.X.Offset > 1 and bsz.Y.Offset > 1
	local function keep(inst: Instance)
		if inst:IsA("GuiObject") and rest[inst] == nil then
			rest[inst] = { Position = inst.Position, Size = inst.Size, Rotation = inst.Rotation, Visible = inst.Visible, Anchor = inst.AnchorPoint }
		end
	end
	for _, inst in self.Root:GetDescendants() do
		if not inst:IsDescendantOf(self.Templates) then
			keep(inst)
		end
	end
	-- inner aspect locks (touch layouts lift them off; the board puts them back)
	self._locks = {} :: { { C: Instance, Parent: Instance } }
	for _, inst in self.Board:GetDescendants() do
		if inst:IsA("UIAspectRatioConstraint") and inst.Parent ~= self.Board and not inst:IsDescendantOf(self.Templates) then
			table.insert(self._locks, { C = inst, Parent = inst.Parent :: Instance })
		end
	end
	-- the authored transparencies of the template pieces we clone (a clone made during a screen fade copies faded
	-- values: cloneClean writes these back)
	self._templateBase = {} :: { [Instance]: { [string]: number } }
	for _, inst in self.Templates:GetDescendants() do
		local base: { [string]: number } = {}
		if inst:IsA("GuiObject") then
			base.BackgroundTransparency = inst.BackgroundTransparency
			if inst:IsA("TextLabel") or inst:IsA("TextButton") then
				base.TextTransparency = (inst :: any).TextTransparency
				base.TextStrokeTransparency = (inst :: any).TextStrokeTransparency
			elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
				base.ImageTransparency = (inst :: any).ImageTransparency
			end
		elseif inst:IsA("UIStroke") then
			base.Transparency = inst.Transparency
		end
		self._templateBase[inst] = base
	end
end

function Binder._restore(self: any, inst: Instance?)
	if inst == nil then
		return
	end
	local r = self._rest[inst]
	if r ~= nil then
		local g = inst :: GuiObject
		g.AnchorPoint = r.Anchor
		g.Position = r.Position
		g.Size = r.Size
		g.Rotation = r.Rotation
	end
end

-- a clone of a template piece with the template's authored transparencies
function Binder._cloneClean(self: any, template: Instance): Instance
	local copy = template:Clone()
	local a = template:GetDescendants()
	local b = copy:GetDescendants()
	for i, inst in a do
		local base = self._templateBase[inst]
		local twin = b[i] :: any
		if base ~= nil and twin ~= nil then
			for prop, value in base do
				twin[prop] = value
			end
		end
	end
	local own = self._templateBase[template]
	if own ~= nil then
		for prop, value in own do
			(copy :: any)[prop] = value
		end
	end
	for _, inst in copy:GetDescendants() do
		if inst.Name == "UiFxHitArea" then
			inst:Destroy()
		end
	end
	return copy
end

------------------------------------------------------------------------------------------------
-- The lists: every tag and card is cloned once, at bind (never during a screen fade)
------------------------------------------------------------------------------------------------

function Binder._buildLists(self: any)
	local P = self.P
	self._cards = {} :: { any }
	self._byKey = {} :: { [string]: any }
	self._pages = {}
	for _, page in { "Challenges", "Rewards" } do
		local scroller = asGui(P[page .. "List"])
		local items = MissionsLayout.items(page, Missions.Tiers, MissionsLayout.BOARD)
		local rec: any = { Name = page, Scroller = scroller, Items = {}, Cards = {}, EnterMode = "Rest", EnterAt = -math.huge,
			LeaveAt = math.huge, Scroll = anim(0, T.Scroll), ScrollMax = 0, ContentH = 0, Visible = page == self._tab, A = 1 }
		self._pages[page] = rec
		if scroller ~= nil then
			if scroller:IsA("ScrollingFrame") then
				local s = scroller :: ScrollingFrame
				s.ScrollingDirection = Enum.ScrollingDirection.Y
				s.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
				s.ScrollBarImageColor3 = Color3.new(1, 1, 1)
				s.ScrollBarImageTransparency = 0.2
				s.BorderSizePixel = 0
				s.Selectable = false
				s.SelectionGroup = false
			end
			-- anything the import left inside the list (sample rows) steps aside: the binder's clones replace it
			for _, child in scroller:GetChildren() do
				if child:IsA("GuiObject") then
					child.Visible = false
				end
			end
		end
		for index, item in items do
			local entry: any
			if item.Kind == "Tag" then
				entry = self:_makeTag(item, scroller)
			else
				entry = self:_makeCard(item, scroller, page)
				table.insert(rec.Cards, entry)
				table.insert(self._cards, entry)
				self._byKey[entry.Kind .. tostring(entry.Slot)] = entry
			end
			entry.Index = index
			entry.Page = page
			table.insert(rec.Items, entry)
		end
	end
end

function Binder._makeTag(self: any, item: any, parent: Instance?): any
	local P = self.P
	local special = item.Key ~= "daily"
	local template = if special and P.TagSpecialTemplate ~= nil then P.TagSpecialTemplate else P.TagTemplate
	local entry: any = { Kind = "Tag", Key = item.Key, Item = item }
	if template == nil or parent == nil then
		return entry
	end
	local frame = self:_cloneClean(template) :: GuiObject
	frame.Name = "Tag_" .. item.Key
	frame.Visible = true
	local label = pick(frame, "Label")
	local text = if item.Key == "special" then "SPECIAL CHALLENGES" elseif item.Key == "daily" then "DAILY CHALLENGES" else "SEASON TRACK"
	setText(label, text)
	local artDaily = frame:FindFirstChild("ArtDaily")
	if artDaily ~= nil and artDaily:IsA("GuiObject") then
		-- the import's tag is the SPECIAL look (Art + gold label). DAILY: ArtDaily instead of Art, its glow on, a white
		-- label kept at Figma's 23.1 px on the smaller box (ms-import README §3)
		if not special then
			local art = frame:FindFirstChild("Art")
			if art ~= nil and art:IsA("GuiObject") then
				art.Visible = false
			end
			artDaily.Visible = true
			local glow = frame:FindFirstChild("Glow")
			if glow ~= nil and (glow:IsA("ImageLabel") or glow:IsA("ImageButton")) then
				local g = glow :: ImageLabel
				g.ImageTransparency = 0.61
			end
			if label ~= nil and label:IsA("TextLabel") then
				local l = label :: TextLabel
				l.TextColor3 = Color3.new(1, 1, 1)
				local heads = (MissionsLayout.BOARD :: any).list.heads
				local box = template:GetAttribute("Box")
				local fromH = if typeof(box) == "Rect" then box.Height else heads.special[3]
				local k = fromH / math.max(heads.daily[3], 1)
				local z = l.Size
				l.Size = UDim2.new(z.X.Scale, z.X.Offset, z.Y.Scale * k, z.Y.Offset)
			end
		end
	elseif label ~= nil and special and P.TagSpecialTemplate == nil then
		(label :: TextLabel).TextColor3 = C.Gold -- the one template is the green DAILY look: the label at least reads gold
	end
	frame.Parent = parent
	self:_mark(frame)
	entry.Frame = frame
	entry.Part = newPart(frame.Name, frame, fader(frame))
	return entry
end

function Binder._makeCard(self: any, item: any, parent: Instance?, page: string): any
	local P = self.P
	local card: any = {
		Kind = item.Kind, -- "Special" | "Daily" | "Tier"
		Key = item.Key,
		Slot = item.Slot,
		Item = item,
		State = "open",
		Data = nil,
		Shown = { Id = nil, Title = "", Target = 1, Progress = 0 },
		Fill = anim(0, T.Open.BarFill),
		N = anim(0, T.Open.BarFill),
		Chip = anim(0, T.Complete.Chips),
		Stripe = anim(0, T.Open.Stripe),
		ClaimS = anim(0, T.Open.ClaimPop),
		ClaimA = anim(1, T.Complete.ClaimFade),
		Done = anim(0, T.Claim.Claimed),
		Dim = anim(0, T.Claim.Dim),
		HoverA = anim(0, T.CardHover),
		Flip = nil,
		Claiming = nil,
		ShakeAt = -math.huge,
		ShakeSpec = T.Claim.Deny,
	}
	if parent == nil or P.CardTemplate == nil then
		return card
	end
	local frame = self:_cloneClean(P.CardTemplate) :: GuiObject
	frame.Name = "Card_" .. item.Kind .. tostring(item.Slot)
	frame.Visible = true
	frame.Parent = parent
	self:_mark(frame)
	card.Frame = frame
	card.Face = pick(frame, "Face")
	card.Shadow = pick(frame, "Shadow")
	card.StripeObj = asGui(pick(frame, "Stripe"))
	card.Title = pick(frame, "Title")
	card.Bar = pick(frame, "Bar")
	card.FillObj = asGui(pick(frame, "Bar.Fill"))
	card.Count = pick(frame, "Count")
	card.ChipsFrame = pick(frame, "Chips")
	local claim = asGui(pick(frame, "ClaimBtn"))
	card.ClaimBtn = claim
	-- rest placements inside the card (the board layout puts them back)
	card.Rest = {} :: { [Instance]: any }
	for _, inst in frame:GetDescendants() do
		if inst:IsA("GuiObject") then
			card.Rest[inst] = { Position = inst.Position, Size = inst.Size, Anchor = inst.AnchorPoint, Visible = inst.Visible }
		end
	end
	-- chips
	card.Chips = {} :: { any }
	for _, kind in { "Gem", "Coin" } do
		local chip = asGui(pick(card.ChipsFrame or frame, kind))
		if chip ~= nil then
			table.insert(card.Chips, { Kind = kind, Frame = chip, Icon = asGui(pick(chip, "Icon")), Amount = pick(chip, "Amount"), Amt = 0,
				OpenPos = chip.Position, ReadyPos = chip.Position })
		end
	end
	-- REWARDS tiers: the item word (CRATE / TITLE / 2x COINS) left of the chips, in gold
	if item.Kind == "Tier" and card.Title ~= nil and card.Title:IsA("TextLabel") then
		local word = (card.Title :: TextLabel):Clone()
		word.Name = "ItemWord"
		word.TextXAlignment = Enum.TextXAlignment.Right
		word.TextColor3 = C.Gold
		word.Text = ""
		word.Parent = card.Title.Parent
		self:_mark(word)
		card.Word = word
	end
	-- the face's hover tint (#282828 -> #343434): frames / pictures tinted the card colour, else a white veil
	card.Tints = {} :: { any }
	local function tintable(inst: Instance)
		if inst:IsA("Frame") and inst.BackgroundTransparency < 1 then
			table.insert(card.Tints, { I = inst, P = "BackgroundColor3", B = inst.BackgroundColor3 })
		elseif (inst:IsA("ImageLabel") or inst:IsA("ImageButton")) and (inst :: any).ImageColor3 ~= Color3.new(1, 1, 1) then
			table.insert(card.Tints, { I = inst, P = "ImageColor3", B = (inst :: any).ImageColor3 })
		end
	end
	if card.Face ~= nil then
		tintable(card.Face)
		for _, d in card.Face:GetDescendants() do
			tintable(d)
		end
		if #card.Tints == 0 and card.Face:IsA("GuiObject") then
			local veil = Instance.new("Frame")
			veil.Name = "HoverVeil"
			veil.AnchorPoint = Vector2.new(0.5, 0.5)
			veil.Position = UDim2.fromScale(0.5, 0.5)
			veil.Size = UDim2.fromScale(1, 1)
			veil.BackgroundColor3 = Color3.new(1, 1, 1)
			veil.BackgroundTransparency = 1
			veil.BorderSizePixel = 0
			veil.ZIndex = (card.Face :: GuiObject).ZIndex
			veil.Parent = card.Face
			self:_mark(veil)
			card.Veil = veil
		end
	end
	-- faders: chrome (face, shadow, stripe), body (title, bar, count, chips, word), CLAIM live look, CLAIMED look
	local claimed = if claim ~= nil then pick(claim, "Claimed") else nil
	local claimSplat = if claim ~= nil then claim:FindFirstChild("Splat") else nil
	card.ClaimedObj = asGui(claimed)
	card.Chrome = fader(frame, function(inst: Instance): boolean
		return inst ~= frame and inst ~= card.Face and inst ~= card.Shadow and inst ~= card.StripeObj
			and not (card.Face ~= nil and inst:IsDescendantOf(card.Face)) and not (card.Shadow ~= nil and inst:IsDescendantOf(card.Shadow))
			and not (card.StripeObj ~= nil and inst:IsDescendantOf(card.StripeObj))
	end)
	card.Body = fader(frame, function(inst: Instance): boolean
		return inst == card.Face or inst == card.Shadow or inst == card.StripeObj or inst == claim
			or (card.Veil ~= nil and inst == card.Veil)
	end)
	-- the frame itself belongs to the chrome only (its own background, if any)
	if claim ~= nil then
		card.ClaimLive = fader(claim, function(inst: Instance): boolean
			return inst == claimed or inst == claimSplat or (inst.Name == "Glow" and inst.Parent == claim)
		end)
		card.ClaimDone = fader(claimed)
		claim.Visible = false
		if claimed ~= nil and claimed:IsA("GuiObject") then
			claimed.Visible = false
		end
	end
	-- the stripe grows from its top (the preview's transform-origin 50% 0)
	if card.StripeObj ~= nil then
		card.StripeRest = { Position = card.StripeObj.Position, Size = card.StripeObj.Size }
	end
	card.Part = newPart(frame.Name, frame, nil)
	card.Index = 0
	return card
end

------------------------------------------------------------------------------------------------
-- Buttons: UiFx keeps activation (mouse, touch, pad A, UiFx.Activate) and touch hit areas; the look is ours
------------------------------------------------------------------------------------------------

function Binder._button(self: any, name: string, button: GuiButton?, color: Color3, run: () -> ()): any
	if button == nil then
		return nil
	end
	local b: any = newPart(name, button, nil)
	b.Button = button
	b.Name = name
	b.Color = color
	b.Hover = anim(0, T.Hover)
	b.PressAt = -math.huge
	b.ShakeAt = -math.huge
	b.ShakeSpec = nil
	b.PopAt = -math.huge
	b.PopSpec = nil
	b.Over = false
	b.Sel = false
	b.Run = run
	local glow = button:FindFirstChild("Glow")
	b.Glow = if glow ~= nil and (glow:IsA("ImageLabel") or glow:IsA("ImageButton")) then glow else nil
	b.GlowBase = if b.Glow ~= nil then (b.Glow :: any).ImageTransparency else 1
	local fx = uiModule("UiFx")
	local handle: any = nil
	if fx ~= nil and type(fx.Button) == "function" then
		local ok, made = pcall(fx.Button, button, { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = false, HoverSound = false, DisabledSound = false, Drips = false })
		handle = if ok then made else nil
	end
	button.SelectionImageObject = self._blank
	button.AutoButtonColor = false
	if handle ~= nil and handle.Activated ~= nil then
		table.insert(self._conns, handle.Activated:Connect(function()
			self:_activate(name)
		end))
	else
		table.insert(self._conns, button.Activated:Connect(function()
			self:_activate(name)
		end))
	end
	-- M3 / M10: the squash starts on the press (touch-down), not the release
	table.insert(self._conns, button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			b.PressAt = self._t
			self:_wakeFor(0.3)
		end
	end))
	table.insert(self._conns, button.MouseEnter:Connect(function()
		if not self:_touching() then
			self:_hoverButton(name, true, "Mouse")
		end
	end))
	table.insert(self._conns, button.MouseLeave:Connect(function()
		self:_hoverButton(name, false, "Mouse")
	end))
	return b
end

function Binder._wireButtons(self: any)
	local P = self.P
	self._btns = {} :: { [string]: any }
	local function add(name: string, obj: Instance?, color: Color3)
		if obj ~= nil and obj:IsA("GuiButton") then
			self._btns[name] = self:_button(name, obj, color, function() end)
		end
	end
	add("Daily", P.DailyBtn, C.Green)
	add("Reset", P.ResetBtn, C.Dark)
	add("Back", P.BackBtn, C.Red)
	add("Rewards", P.RewardsBtn, C.Green)
	add("Challenges", P.ChallengesBtn, C.Green)
	add("Plus.Coins", P.CoinsPlus, C.Coin)
	add("Plus.Gems", P.GemsPlus, C.Gem)
	add("Tag", P.TagHit, C.Green)
	-- tabs and "+" stay out of the pad graph (LB / RB switch tabs)
	for _, name in { "Rewards", "Challenges", "Plus.Coins", "Plus.Gems", "Tag" } do
		local b = self._btns[name]
		if b ~= nil then
			b.Button.Selectable = false
		end
	end
	for _, card in self._cards do
		if card.ClaimBtn ~= nil and card.ClaimBtn:IsA("GuiButton") then
			local name = "Claim." .. card.Kind .. "." .. tostring(card.Slot)
			card.Btn = self:_button(name, card.ClaimBtn, C.Green, function() end)
			card.BtnName = name
		end
		if card.Frame ~= nil then
			local frame = card.Frame :: GuiObject
			frame.Selectable = true
			frame.SelectionImageObject = self._blank
			table.insert(self._conns, frame.MouseEnter:Connect(function()
				if not self:_touching() then
					card.Over = true
					ato(card.HoverA, 1, self._t, T.CardHover)
					self:_wakeFor(0.2)
				end
			end))
			table.insert(self._conns, frame.MouseLeave:Connect(function()
				card.Over = false
				if not card.Sel then
					ato(card.HoverA, 0, self._t, T.CardHover)
					self:_wakeFor(0.2)
				end
			end))
		end
	end
	-- the pad's X = RESET while the screen is up (bound in Shown)
end

function Binder._makeInk(self: any)
	self._ink = nil
	local module = script:FindFirstChild("MissionsInk")
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	local ok, Ink = pcall(require, module)
	if not ok or type(Ink) ~= "table" or type(Ink.new) ~= "function" then
		self:_warn("InkLoad", "MissionsInk did not load: " .. tostring(Ink))
		return
	end
	local layer = self.P.FlyLayer or self.Board
	local made, ink = pcall(Ink.new, layer, {
		Splat = self.P.SplatTemplate,
		Drop = self.P.DropTemplate,
		Size = SW.InkSize,
		TimeScale = SW.InkTimeScale,
		Motion = MissionsMotion,
	})
	if made and ink ~= nil then
		self._ink = ink
	else
		self:_warn("InkNew", "MissionsInk.new failed: " .. tostring(ink))
	end
end

function Binder._inkCall(self: any, method: string, ...: any): any
	local ink = self._ink
	if ink == nil or SW.InkFx == false or type(ink[method]) ~= "function" then
		return nil
	end
	-- (2026-11-13, round 4 perf, audit client_ui_meta#13) its clock up to date first; the call may make it live again
	self:_inkCatchUp()
	self._inkIdle = false
	local ok, result = pcall(ink[method], ink, ...)
	if not ok then
		self:_warn("Ink" .. method, "ink " .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the frames an idle ink skipped go on its clock at once (with
-- nothing live, its Step only moves its clock)
function Binder._inkCatchUp(self: any)
	local lag = self._inkLag or 0
	if lag > 0 and self._ink ~= nil then
		self._inkLag = 0
		pcall(self._ink.Step, self._ink, lag)
	end
end

function Binder._sound(self: any, cue: string)
	table.insert(self._sounds, cue)
	if #self._sounds > 24 then
		table.remove(self._sounds, 1)
	end
	local fn = self.Actions.Sound
	if type(fn) == "function" then
		pcall(fn, cue)
	end
end

function Binder._wakeFor(self: any, seconds: number)
	local until_ = self._t + seconds
	if self._wake == math.huge or until_ > self._wake then
		self._wake = until_
	end
end

function Binder._after(self: any, delay: number, fn: () -> ())
	table.insert(self._jobs, { At = self._t + math.max(0, delay), Fn = fn })
	self:_wakeFor(delay + 0.1)
end

function Binder._touching(self: any): boolean
	local layout = self._layout
	if layout ~= nil and layout.Device.Touch then
		return true
	end
	local ok, kind = pcall(function(): Enum.UserInputType
		return UserInputService:GetLastInputType()
	end)
	return ok and kind == Enum.UserInputType.Touch
end

------------------------------------------------------------------------------------------------
-- Device and layout
------------------------------------------------------------------------------------------------

function Binder._inputNow(self: any): any
	local fn = self.Actions.Input
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "table" then
			return v
		end
	end
	local input: any = { Touch = false, TenFoot = false, Gamepad = false }
	pcall(function()
		input.TenFoot = GuiService:IsTenFootInterface()
		local last = UserInputService:GetLastInputType()
		input.Gamepad = last.Name:sub(1, 7) == "Gamepad"
		input.Touch = last == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled)
	end)
	return input
end

function Binder._screenSize(self: any): Vector2
	if self._sizeOverride ~= nil then
		return self._sizeOverride
	end
	local s = (self.Root :: GuiObject).AbsoluteSize
	return if s.X > 1 and s.Y > 1 then s else Vector2.new(MissionsLayout.DesignW, MissionsLayout.DesignH)
end

function Binder._deviceNow(self: any): any
	return MissionsLayout.device(self:_screenSize(), self._override, self:_inputNow())
end

-- the board's UIScale "Fit": the import's offset board scales from canvas px to the drawn screen (the smaller ratio;
-- previews draw at the real viewport whatever size they lay out for), a Scale board fills the screen by itself; x Safe
-- (0.92 on a TV). The close's x0.985 multiplies in _render.
local function drawn(gui: Instance): boolean
	if gui:FindFirstAncestorOfClass("PlayerGui") ~= nil then
		return true
	end
	local ok, yes = pcall(function(): boolean
		return gui:IsDescendantOf(game:GetService("StarterGui")) or gui:IsDescendantOf(game:GetService("CoreGui"))
	end)
	return ok and yes == true
end

function Binder._fitBase(self: any): number
	local layout = self._layout
	if layout == nil then
		return 1
	end
	local safe = layout.Device.Safe
	if not self._offsetBoard then
		return safe
	end
	local s = (self.Root :: GuiObject).AbsoluteSize
	if s.X <= 1 or s.Y <= 1 or not drawn(self.Gui) then
		-- not on a screen (a spec's clone reads a default 800 x 600): the size the layout used
		s = self:_screenSize()
	end
	local c = self._canvas or Vector2.new(MissionsLayout.DesignW, MissionsLayout.DesignH)
	return safe * math.min(s.X / math.max(c.X, 1), s.Y / math.max(c.Y, 1))
end

-- puts every part where the device's layout wants it (MissionsLayout), then the lists and cards
function Binder._relayout(self: any, first: boolean)
	local size = self:_screenSize()
	local device = self:_deviceNow()
	local layout = MissionsLayout.compute(size, device)
	local was = self._layout
	self._layout = layout
	local P = self.P
	local canvas = layout.Canvas
	self._canvas = canvas
	-- the board: its aspect lock and fit (x0.92 on a TV; the close's x0.985 multiplies in Step)
	if P.Aspect ~= nil then
		(P.Aspect :: UIAspectRatioConstraint).AspectRatio = canvas.X / canvas.Y
	end
	local boardObj = self.Board :: GuiObject
	local r = self._rest[boardObj]
	if r ~= nil then
		boardObj.Position = r.Position
		boardObj.Size = if self._offsetBoard then UDim2.fromOffset(canvas.X, canvas.Y) else r.Size
	end
	local fitObj = P.Fit :: UIScale?
	if fitObj ~= nil then
		fitObj.Scale = self:_fitBase()
	end
	if layout.Board then
		self:_layoutBoard(layout)
	else
		self:_layoutTouch(layout)
	end
	self:_layoutLists()
	self:_layoutGlyphs()
	self:_measureParts()
	for _, timer in self._timers or {} do
		timer.Base = nil -- the time labels moved: re-read their rest spot
	end
	for _, c in self._counters or {} do
		-- the layout just wrote the counters' unbumped sizes (touch re-flows them in a full-canvas Coins / Gems): E7's
		-- bump scales these, never the bind-time ones (a board -> touch switch drew giant icons and digits)
		c.IconSize = if c.Icon ~= nil then c.Icon.Size else nil
		c.AmountSize = if c.Amount ~= nil and c.Amount:IsA("GuiObject") then (c.Amount :: GuiObject).Size else nil
	end
	if not first and was ~= nil and was.Board ~= layout.Board then
		self:_warn("Relayout" .. tostring(layout.Board), "layout " .. (if layout.Board then "board" else "touch") .. " (" .. layout.Device.Name .. ")")
	end
	self:_relink()
	self:_wakeFor(0.1)
end

-- the box of a part in board / canvas design px
function Binder._boxOf(self: any, obj: Instance): Box
	return boxIn(obj, self.Board, self._canvas)
end

function Binder._layoutBoard(self: any, layout: any)
	local P = self.P
	-- everything back where the import put it (a touch layout may have moved it)
	for inst in self._rest do
		if inst ~= self.Board and inst:IsDescendantOf(self.Board) then
			self:_restore(inst)
		end
	end
	for _, lock in self._locks do
		lock.C.Parent = lock.Parent
	end
	local ext, extY, pinL, pinR = layout.Ext, layout.ExtY, layout.PinL, layout.PinR
	-- ★ D11 edge pins: the left column to the screen's left edge, the coins / gems to the right; the list stays centred
	local function shift(obj: Instance?, dx: number)
		local g = asGui(obj)
		if g == nil or dx == 0 then
			return
		end
		local parent = g.Parent
		local pw = if parent ~= nil and parent ~= self.Board then self:_boxOf(parent).W else self._canvas.X
		g.Position = g.Position + UDim2.fromScale(dx / math.max(pw, 1e-6), 0)
	end
	shift(P.Left, pinL)
	shift(P.Right, pinR)
	-- the bottom-left corner splat frames the list, not the panel: it stays with the list (PLAN §5d, 21:9)
	if P.SplatBL ~= nil and P.Left ~= nil and P.SplatBL:IsDescendantOf(P.Left) then
		shift(P.SplatBL, -pinL)
	end
	-- the Reward Panel's picture reaches the screen's left, top and bottom edges (D21), whatever the board's fit
	local panel = asGui(P.RewardPanel)
	if panel ~= nil and panel.Parent ~= nil then
		local b = self:_boxOf(panel)
		local parentBox = self:_boxOf(panel.Parent :: Instance)
		local grow = box(b.X - (ext + pinL) - 40, b.Y - extY - 20, b.W + (ext + pinL) + 40, b.H + 2 * (extY + 20))
		place(panel, grow, parentBox)
	end
	-- the DAILY splat's clip reaches the screen's left edge (on a TV the board is inset)
	local rail = asGui(P.Rail)
	if rail ~= nil and rail.Parent ~= nil and (ext + pinL > 0.5 or extY > 0.5) then
		local b = self:_boxOf(rail)
		local parentBox = self:_boxOf(rail.Parent :: Instance)
		local splat = asGui(P.DailySplat)
		local splatBox = if splat ~= nil then self:_boxOf(splat) else nil
		place(rail, box(b.X - (ext + pinL), b.Y - extY, b.W + (ext + pinL), b.H + 2 * extY), parentBox)
		if splat ~= nil and splatBox ~= nil then
			place(splat, splatBox, self:_boxOf(rail))
			splat.Rotation = (self._rest[splat] or {}).Rotation or splat.Rotation
		end
	end
	-- the list window: the plan's clip (676 - 30, 190) .. (1821 + 30, 1080)
	local list = asGui(P.List)
	if list ~= nil and list.Parent ~= nil then
		local L = MissionsLayout.BOARD.list :: any
		place(list, box(L.x - 30, L.clipTop, L.w + 60, L.clipBottom - L.clipTop), self:_boxOf(list.Parent :: Instance))
	end
	-- the touch area of the claimable tag only on touch
	if P.TagTouch ~= nil then
		(P.TagTouch :: UISizeConstraint).MinSize = Vector2.new(0, 0)
	end
	self:_placeTabSplat(true)
end

-- the touch layouts (phone / tablet, ★ D10): the same parts re-flowed from MissionsLayout.touchGeom
function Binder._layoutTouch(self: any, layout: any)
	local P = self.P
	local G = layout.Geom
	local W, H = layout.Canvas.X, layout.Canvas.Y
	-- from the authored placement (no animated value leaks into the new layout)
	for inst in self._rest do
		if inst ~= self.Board and inst:IsDescendantOf(self.Board) then
			self:_restore(inst)
		end
	end
	for _, lock in self._locks do
		lock.C.Parent = nil
	end
	local function at(obj: Instance?, b: Box)
		local g = asGui(obj)
		if g == nil or g.Parent == nil then
			return
		end
		place(g, b, self:_boxOf(g.Parent :: Instance))
	end
	local function full(obj: Instance?)
		at(obj, box(0, 0, W, H))
	end
	-- containers span the canvas, so every part below is placed in canvas px
	for _, key in { "SplatsBehind", "Left", "Centre", "Right", "SubTabs", "FlyLayer", "Coins", "Gems" } do
		full(P[key])
	end
	local function rect(t: { number }): Box
		return box(t[1], t[2], t[3], t[4])
	end
	local function splatAt(obj: Instance?, s: { number })
		at(obj, box(s[1] - s[3] / 2, s[2] - s[4] / 2, s[3], s[4]))
		local g = asGui(obj)
		if g ~= nil then
			g.Rotation = -s[5]
		end
	end
	splatAt(P.SplatTL, G.behind[1])
	splatAt(P.SplatTR, G.behind[2])
	splatAt(P.SplatBR, G.behind[3])
	splatAt(P.SplatBL, G.behind[4])
	at(P.RewardPanel, box(-2 - 40, -5 - 20, G.panelW + 2 + 40, H + 10 + 40))
	at(P.Rail, box(0, -20, G.panelW + 40, H + 40))
	local sel = G.sel
	splatAt(P.DailySplat, { sel[1], sel[2], sel[3], sel[3], sel[4] })
	at(P.NextLabel, rect(G.nextLab))
	at(P.NextName, rect(G.nextRew))
	local R = G.ring
	at(P.Ring, box(R.cx - R.r, R.cy - R.r, 2 * R.r, 2 * R.r))
	at(P.CountPill, rect(G.pill))
	at(P.ClaimableTag, rect(G.tag))
	-- DAILY / RESET: the tab, its label, its timer pill (clock + time) in the tab's own px. The labels are one-line
	-- boxes (FitLine: the box height is the TextSize) of the plan's sizes, x1.155 twice on touch (Figma-style sizes,
	-- then TextSize measures the line), centred where the plan's box is: the whole tab height drew RESET ~20 % too big
	-- and its pill hid the T (rest_tablet / rest_phone: just touching)
	local LINE = 1.155 * 1.155
	local function lineBox(b: { number }): Box
		local lh = b[5] * LINE
		return box(b[1], b[2] + (b[4] - lh) / 2, b[3], lh)
	end
	local function tab(prefix: string, T2: any)
		local btn = asGui(P[prefix .. "Btn"])
		if btn == nil then
			return
		end
		at(btn, rect(T2.box))
		local bx = T2.box
		local function inner(obj: Instance?, b: { number })
			at(obj, box(b[1], b[2], b[3], b[4]))
		end
		inner(P[prefix .. "Art"], { bx[1], bx[2], bx[3], bx[4] })
		at(P[prefix .. "Label"], lineBox(T2.lab))
		inner(P[prefix .. "Pill"], { T2.pill[1], T2.pill[2], T2.pill[3], T2.pill[4] })
		inner(P[prefix .. "Clock"], { T2.clock[1], T2.clock[2], T2.clock[3], T2.clock[3] })
		-- the time: the plan's text starts at time[1] (left-aligned, right after the clock); a centred label is centred on
		-- where the plan's sample "19H 14M" would sit, in a box wide enough for any time
		local tm = T2.time
		local tb = lineBox({ tm[1], tm[2], tm[3] + 10, tm[4], tm[5] })
		local timeObj = asGui(P[prefix .. "Time"])
		if timeObj ~= nil and timeObj:IsA("TextLabel") and (timeObj :: TextLabel).TextXAlignment == Enum.TextXAlignment.Center then
			tb = box(tm[1] + textWidth("19H 14M", tb.H) / 2 - tb.W / 2, tb.Y, tb.W, tb.H)
		end
		at(P[prefix .. "Time"], tb)
		at(P[prefix .. "TimeNext"], tb)
		local k = bx[4] / 103
		inner(P[prefix .. "Texture"], { bx[1] + bx[3] - 143 * k, bx[2], 143 * k, 144 * k })
	end
	tab("Daily", G.daily)
	tab("Reset", G.reset)
	at(P.ResetSure, rect(G.reset.box))
	at(P.SureArt, rect(G.reset.box))
	at(P.SureLabel, lineBox(G.reset.lab))
	at(P.BackBtn, rect(G.back.box))
	-- the sub tabs (x0.75 phone / x0.9 tablet)
	local SB = G.sub
	for i, name in Missions.Tabs do
		local x = SB.xs[i]
		at(P[name .. "Btn"], box(x, SB.act[1], SB.act[2], SB.act[3]))
		at(P[name .. "On"], box(x, SB.act[1], SB.act[2], SB.act[3]))
		at(P[name .. "Off"], box(x, SB.inact[1], SB.inact[2], SB.inact[3]))
		at(P[name .. "Label"], box(x, SB.act[1], SB.act[2], SB.act[3]))
		local k = SB.act[3] / 75
		at(P[name .. "Texture"], box(x + SB.act[2] - 143 * k, SB.act[1], 143 * k, 144 * k))
	end
	-- the list window and the coins / gems
	local L = G.list
	at(P.List, box(L.x - 30, L.clipTop, L.w + 60, L.clipBottom - L.clipTop))
	for _, key in { "Coins", "Gems" } do
		local c = if key == "Coins" then G.cur.coin else G.cur.gem
		at(P[key .. "Holder"], rect(c.hold))
		at(P[key .. "Plus"], rect(c.plus))
		at(P[key .. "Amount"], rect(c.num))
		at(P[key .. "Icon"], rect(c.icon))
	end
	-- touch areas: the "+" get UiFx's 44 pt hit areas; the claimable tag gets ours
	if P.TagTouch ~= nil then
		-- 44 pt on the screen: the board's Fit scales the constraint too, so divide it back out
		local m = MissionsLayout.TouchMin / math.max(self:_fitBase(), 0.05)
		local touch = P.TagTouch :: UISizeConstraint
		touch.MinSize = Vector2.new(m, m)
	end
	self:_placeTabSplat(true)
end

-- the sub-tab splat at the open tab's left end (the template's offset from CHALLENGES, scaled with the tab)
function Binder._placeTabSplat(self: any, measure: boolean)
	local P = self.P
	local splat = asGui(P.TabSplat)
	local open = asGui(P[self._tab .. "Btn"])
	local designOpen = asGui(P.ChallengesBtn)
	if splat == nil or open == nil or designOpen == nil or splat.Parent == nil then
		return
	end
	if measure or self._tabSplatOffset == nil then
		-- the design marks CHALLENGES: measure the splat against it at its rest placement
		local restSplat = self._rest[splat]
		local restTab = self._rest[designOpen]
		if restSplat ~= nil and restTab ~= nil then
			local layout = self._layout
			if layout ~= nil and layout.Board then
				self._tabSplatOffset = { X = restSplat.Position.X.Scale - restTab.Position.X.Scale, Y = restSplat.Position.Y.Scale - restTab.Position.Y.Scale, K = 1 }
			else
				local G = if layout ~= nil then layout.Geom else nil
				if G ~= nil then
					local SB = G.sub
					local parentBox = self:_boxOf(splat.Parent :: Instance)
					local size = SB.splat[3]
					local cx, cy = SB.xs[2] + SB.splat[1], SB.act[1] + SB.splat[2]
					place(splat, box(cx - size / 2, cy - size / 2, size, size), parentBox)
					splat.Rotation = -SB.splat[4]
					local tabPos = designOpen.Position
					self._tabSplatOffset = { X = splat.Position.X.Scale - tabPos.X.Scale, Y = splat.Position.Y.Scale - tabPos.Y.Scale, K = 1 }
				end
			end
		end
	end
	local o = self._tabSplatOffset
	if o ~= nil then
		local base = open.Position
		splat.Position = UDim2.new(base.X.Scale + o.X, 0, base.Y.Scale + o.Y, 0)
	end
end

-- the px -> Scale factors of every animated part (after a relayout)
function Binder._measureParts(self: any)
	local function measure(p: any)
		if p == nil or p.Obj == nil then
			return
		end
		local obj = p.Obj :: GuiObject
		local parent = obj.Parent
		local pb = if parent ~= nil and parent ~= self.Board and parent:IsA("GuiObject") then self:_boxOf(parent) else box(0, 0, self._canvas.X, self._canvas.Y)
		p.PxX = 1 / math.max(pb.W, 1e-6)
		p.PxY = 1 / math.max(pb.H, 1e-6)
		p.Pos = obj.Position
		p.Size = obj.Size
		p.DX, p.DY, p.S = 0, 0, 1
	end
	self:_ensureParts()
	for _, p in self._parts do
		measure(p)
	end
	for _, b in self._btns do
		measure(b)
	end
	for _, card in self._cards do
		if card.Btn ~= nil then
			measure(card.Btn)
		end
	end
end

-- the layer parts and their entrance (M1) specs
function Binder._ensureParts(self: any)
	if self._parts ~= nil then
		return
	end
	local P = self.P
	local parts: { any } = {}
	self._parts = parts
	self._partBy = {} :: { [string]: any }
	local function add(name: string, obj: Instance?, spec: any, skip: ((Instance) -> boolean)?)
		local g = asGui(obj)
		if g == nil then
			return
		end
		local p: any = newPart(name, g, fader(g, skip))
		p.Spec = spec
		table.insert(parts, p)
		self._partBy[name] = p
	end
	local O = T.Open
	-- the selected-tab splats are the ink's (visibility ours); a button's Glow is the hover code's (M4)
	local function noInk(inst: Instance): boolean
		return inst.Name == "DailySplat" or inst.Name == "TabSplat" or inst.Name == "Glow" or inst:GetAttribute("MissionsInk") == true
	end
	add("Panel", P.RewardPanel, { Slide = O.PanelSlide, Fade = O.PanelFade, Axis = "X" })
	add("NextLabel", P.NextLabel, { Slide = O.NextSlide, Fade = O.NextFade, Axis = "Y" })
	add("NextName", P.NextName, { Slide = O.NextSlide, Fade = O.NextFade, Axis = "Y" })
	add("Ring", P.Ring, { Scale = O.RingScale, Fade = O.RingFade })
	add("Pill", P.CountPill, { Scale = O.PillScale, Fade = O.PillFade })
	add("Tag", P.ClaimableTag, { Scale = O.TagScale, Fade = O.TagFade })
	add("Coins", P.Coins, { Slide = O.CurrencySlide, Fade = O.CurrencyFade, Axis = "Y", Index = 1 }, function(inst: Instance): boolean
		return inst == P.CoinsPlus or (P.CoinsPlus ~= nil and inst:IsDescendantOf(P.CoinsPlus))
	end)
	add("Gems", P.Gems, { Slide = O.CurrencySlide, Fade = O.CurrencyFade, Axis = "Y", Index = 2 }, function(inst: Instance): boolean
		return inst == P.GemsPlus or (P.GemsPlus ~= nil and inst:IsDescendantOf(P.GemsPlus))
	end)
	-- buttons fade with their own records (built in _wireButtons): give them their faders and entrance specs here
	local function btnSpec(name: string, obj: Instance?, spec: any, skip: ((Instance) -> boolean)?)
		local b = self._btns[name]
		if b == nil then
			return
		end
		b.Fade = fader(obj, skip)
		b.Spec = spec
	end
	btnSpec("Daily", P.DailyBtn, { Slide = O.DailySlide, Fade = O.DailyFade, Axis = "X" }, noInk)
	btnSpec("Reset", P.ResetBtn, { Slide = O.ResetSlide, Fade = O.ResetFade, Axis = "X" }, function(inst: Instance): boolean
		return inst == P.ResetSure or (P.ResetSure ~= nil and inst:IsDescendantOf(P.ResetSure)) or inst == P.ResetTimeNext
			or inst == P.ResetArt or inst == P.ResetLabel or noInk(inst)
	end)
	btnSpec("Back", P.BackBtn, { Slide = O.BackSlide, Fade = O.BackFade, Axis = "X" }, noInk)
	-- the tabs' arts cross-fade on their own (M2, _tabArt below)
	local function tabSkip(inst: Instance): boolean
		return inst.Name == "ArtOn" or inst.Name == "ArtOff" or inst.Name == "Texture" or noInk(inst)
	end
	btnSpec("Rewards", P.RewardsBtn, { Slide = O.SubTabSlide, Fade = O.SubTabFade, Axis = "Y", Index = 1 }, tabSkip)
	btnSpec("Challenges", P.ChallengesBtn, { Slide = O.SubTabSlide, Fade = O.SubTabFade, Axis = "Y", Index = 2 }, tabSkip)
	-- the "+" ride their counter's slide (they are its children): only their fade here
	btnSpec("Plus.Coins", P.CoinsPlus, { Fade = O.CurrencyFade, Index = 1 }, noInk)
	btnSpec("Plus.Gems", P.GemsPlus, { Fade = O.CurrencyFade, Index = 2 }, noInk)
	-- the background and the corner splats arrive with the wipe and go with the close
	self._bgFade = fader(P.Background)
	self._splatFades = {}
	for _, key in { "SplatsBehind", "SplatBL" } do
		if P[key] ~= nil then
			table.insert(self._splatFades, fader(P[key]))
		end
	end
	-- the tab arts cross-fade separately (M2)
	self._tabArt = {} :: { [string]: any }
	for _, name in Missions.Tabs do
		self._tabArt[name] = {
			On = fader(P[name .. "On"]),
			Off = fader(P[name .. "Off"]),
			Tex = fader(P[name .. "Texture"]),
			A = anim(if name == self._tab then 1 else 0, T.Tab.ArtFade),
		}
	end
	-- SURE? (M5) and the RESET look under it
	self._sure = { F = fader(P.ResetSure), Art = fader(P.ResetArt), Label = fader(P.ResetLabel), A = anim(0, T.Reset.Arm) }
	-- the counters (E7) and the time rollers (M7)
	self._counters = {
		Coins = { Shown = anim(0, T.Claim.Count), Target = 0, Pending = 0, BumpAt = -math.huge, Icon = asGui(P.CoinsIcon), Amount = P.CoinsAmount, Text = "" },
		Gems = { Shown = anim(0, T.Claim.Count), Target = 0, Pending = 0, BumpAt = -math.huge, Icon = asGui(P.GemsIcon), Amount = P.GemsAmount, Text = "" },
	}
	for _, c in self._counters do
		c.IconSize = if c.Icon ~= nil then c.Icon.Size else nil
		c.AmountSize = if c.Amount ~= nil and c.Amount:IsA("GuiObject") then (c.Amount :: GuiObject).Size else nil
	end
	self._timers = {
		Daily = { Label = asGui(P.DailyTime), Next = asGui(P.DailyTimeNext), Text = "", RollAt = -math.huge, To = "", Base = nil },
		Reset = { Label = asGui(P.ResetTime), Next = asGui(P.ResetTimeNext), Text = "", RollAt = -math.huge, To = "", Base = nil },
	}
	self._ring = { A = anim(0, T.Open.RingSweep), Target = 0, Grads = {} }
	for _, key in { "ArcRight", "ArcLeft" } do
		local arc = P[key]
		local half = if arc ~= nil then pick(arc, "Half") else nil
		local g = if half ~= nil then half:FindFirstChildOfClass("UIGradient") else nil
		if g ~= nil then
			-- the cut (0 to 0.5, then 1): the import's gradients carry it; a plain gradient gets it here
			local cut = false
			for _, kp in g.Transparency.Keypoints do
				if kp.Value > 0.5 then
					cut = true
				end
			end
			if not cut then
				g.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.501, 1),
					NumberSequenceKeypoint.new(1, 1),
				})
			end
			self._ring.Grads[key] = g
		end
	end
	-- the tab labels' open / closed spots (the import's closed tab label sits 3 px lower, Figma)
	local openTab = self._templateOpenTab
	if openTab ~= nil then
		local closedTab = if openTab == "Rewards" then "Challenges" else "Rewards"
		local ro = self._rest[P[openTab .. "Label"] or self.Root]
		local rc = self._rest[P[closedTab .. "Label"] or self.Root]
		if ro ~= nil and rc ~= nil and ro ~= rc and math.abs(ro.Position.Y.Scale - rc.Position.Y.Scale) > 1e-6 then
			self._labelY = { Open = ro.Position.Y.Scale, Closed = rc.Position.Y.Scale }
		end
	end
	self._pill = { Text = "", PopAt = -math.huge, PopSpec = T.Claim.PillPop }
	self._tag = { Text = "", Count = -1, PopAt = -math.huge, PopSpec = T.Claim.TagPop }
	self._resetState = { ArmedUntil = -math.huge, Used = false, Dim = anim(0, T.Reset.Dim), Sending = false, At = -math.huge, ShakeAt = -math.huge }
end

-- the lists: the window, the canvas and every item's spot (board slots or the touch flow)
function Binder._layoutLists(self: any)
	local layout = self._layout
	local G = layout.Geom
	local L = G.list
	local listObj = asGui(self.P.List)
	if listObj == nil then
		return
	end
	local window = self:_boxOf(listObj)
	local winH = math.max(window.H, 1)
	for name, page in self._pages do
		local scroller = page.Scroller :: GuiObject?
		if scroller == nil then
			continue
		end
		local items = MissionsLayout.items(name, Missions.Tiers, G)
		local bottom = MissionsLayout.contentBottom(items)
		local contentH = math.max(winH, bottom - window.Y)
		page.ContentH = contentH
		page.WinH = winH
		page.ScrollMax = math.max(0, contentH - winH)
		-- the scroller fills the window; its canvas is the content (CanvasSize Scale is relative to its parent: List)
		scroller.AnchorPoint = Vector2.new(0.5, 0.5)
		scroller.Position = UDim2.fromScale(0.5, 0.5)
		scroller.Size = UDim2.fromScale(1, 1)
		if scroller:IsA("ScrollingFrame") then
			local s = scroller :: ScrollingFrame
			s.CanvasSize = UDim2.fromScale(1, contentH / winH)
			local scrolls = page.ScrollMax > 0.5
			s.ScrollingEnabled = scrolls
			s.ScrollBarThickness = if scrolls then math.max(3, math.floor(5 * layout.Scale + 0.5)) else 0
		end
		for i, item in items do
			local entry = page.Items[i]
			if entry == nil or entry.Frame == nil then
				continue
			end
			entry.Item = item
			local frame = entry.Frame :: GuiObject
			local x, w, h
			if entry.Kind == "Tag" then
				local hd = L.heads[item.Key]
				x, w, h = hd[1], hd[2], hd[3]
			else
				x, w, h = L.x, L.w, L.rowH
			end
			local b = box(x - window.X, item.Y - window.Y, w, h)
			place(frame, b, box(0, 0, window.W, contentH))
			if entry.Part ~= nil then
				entry.Part.Pos = frame.Position
				entry.Part.Size = frame.Size
				entry.Part.PxX = 1 / math.max(window.W, 1e-6)
				entry.Part.PxY = 1 / math.max(contentH, 1e-6)
			end
			entry.Y = item.Y - window.Y
			entry.H = h
			entry.W = w
			if entry.Kind ~= "Tag" then
				self:_layoutCard(entry, w, h)
			end
		end
	end
	-- soft edges (E8) in the window's px
	local P = self.P
	local eT = T.Scroll.EdgeTop or 18
	local eB = T.Scroll.EdgeBottom or 26
	if P.EdgeTop ~= nil then
		place(P.EdgeTop, box(0, 0, window.W, eT), box(0, 0, window.W, window.H))
	end
	if P.EdgeBottom ~= nil then
		place(P.EdgeBottom, box(0, window.H - eB, window.W, eB), box(0, 0, window.W, window.H))
	end
end

-- a card's inside: the board keeps the import's placement + the plan's chip spots; touch re-flows from touchGeom.row
function Binder._layoutCard(self: any, card: any, w: number, h: number)
	local frame = card.Frame :: GuiObject?
	if frame == nil then
		return
	end
	local layout = self._layout
	local G = layout.Geom
	local R = G.row
	local size = Vector2.new(w, h)
	for inst, r in card.Rest do
		if inst.Parent ~= nil and inst:IsDescendantOf(frame) and inst.Name ~= "ItemWord" then
			local g = inst :: GuiObject
			g.AnchorPoint = r.Anchor
			g.Position = r.Position
			g.Size = r.Size
		end
	end
	local function at(obj: Instance?, b: Box)
		local g = asGui(obj)
		if g == nil or g.Parent == nil then
			return
		end
		place(g, b, boxIn(g.Parent :: Instance, frame, size))
	end
	local claimBox: Box? = nil
	if not layout.Board then
		local u = G.u
		local rowFs = R.title[3] * 1.155 * 1.155
		at(card.StripeObj, box(0, 0, R.stripe, h))
		at(card.Title, box(R.title[1], R.title[2], w * 0.6, rowFs))
		at(card.Bar, box(R.track[1], R.track[2], R.track[3], R.track[4]))
		local cx0 = R.track[1] + R.track[3] + 10 * u
		at(card.Count, box(cx0, R.count[2], 200 * u, R.count[3] * 1.334))
		local cl = R.claim
		claimBox = box(w - cl[4] - cl[1], cl[3], cl[1], cl[2])
		at(card.ClaimBtn, claimBox :: Box)
	elseif card.ClaimBtn ~= nil then
		claimBox = boxIn(card.ClaimBtn, frame, size)
	end
	if card.StripeObj ~= nil then
		card.StripeRest = { Position = card.StripeObj.Position, Size = card.StripeObj.Size }
	end
	-- chips: the plan's two spots on the board (CHALLENGES rows), else right-aligned (open) / left of CLAIM (ready)
	local spots = if layout.Board and card.Kind ~= "Tier" then card.Key else nil
	local open = if spots ~= nil then MissionsLayout.chips(spots, false) else nil
	local ready = if spots ~= nil then MissionsLayout.chips(spots, true) else nil
	local itemX = if layout.Board then (MissionsLayout.BOARD.list :: any).x else G.list.x
	local itemY = if card.Item ~= nil then card.Item.Y else 0
	local fs = R.chipFs
	local iz = 23 * fs / 20
	-- touch: one line of amount text (touch sizes are Figma-style: x1.155 in the preview's CSS, x1.155 again for TextSize)
	local ah = fs * 1.155 * 1.155
	local rightOpen = w - R.chipRight
	local claimLeft = if claimBox ~= nil then claimBox.X else w - 30 - 128
	local rightReady = claimLeft - (if layout.Board then 14 else 12 * G.u + (G.claimSplat[3] / 2) * (R.claim[2] / 46))
	local leftMost = rightOpen
	local gap = R.gap
	for i = #card.Chips, 1, -1 do
		local chip = card.Chips[i]
		local cf = chip.Frame :: GuiObject
		local parent = cf.Parent
		if parent == nil then
			continue
		end
		local amountObj = asGui(chip.Amount)
		local text = MissionsLayout.fmtK(chip.Amt or 0)
		if not layout.Board then
			-- touch: the import's Scale sizes follow the card's aspect (a taller, narrower row) and squeezed the icons, so
			-- the chip is laid out in card px as the plan's (missions.js): a square icon of iz, the amount 4 px right of
			-- it, one line centred on the icon. posFor below moves the whole chip to its spot.
			local tw = math.max(textWidth(text, ah), 4)
			local cw, ch = iz + 4 + tw, math.max(iz, ah)
			local cy = (h - ch) / 2
			place(cf, box(0, cy, cw, ch), boxIn(parent, frame, size))
			local icon = chip.Icon
			if icon ~= nil and icon.Parent ~= nil then
				place(icon, box(0, cy + (ch - iz) / 2, iz, iz), boxIn(icon.Parent :: Instance, frame, size))
			end
			if amountObj ~= nil and amountObj.Parent ~= nil then
				place(amountObj, box(iz + 4, cy + (ch - ah) / 2, tw, ah), boxIn(amountObj.Parent :: Instance, frame, size))
			end
		end
		local parentBox = boxIn(parent, frame, size)
		local chipBox = boxIn(cf, frame, size)
		local iconBox = if chip.Icon ~= nil then boxIn(chip.Icon, frame, size) else chipBox
		local amountBox = if amountObj ~= nil then boxIn(amountObj, frame, size) else chipBox
		local textW = textWidth(text, amountBox.H)
		-- the amount box keeps its left edge and fits its text
		if amountObj ~= nil and amountObj.Parent ~= nil then
			local grown = box(amountBox.X, amountBox.Y, math.max(textW, 4), amountBox.H)
			place(amountObj, grown, boxIn(amountObj.Parent :: Instance, frame, size))
			amountBox = grown
		end
		local function posFor(ix: number, iy: number): UDim2
			local dx, dy = ix - iconBox.X, iy - iconBox.Y
			return UDim2.fromScale((chipBox.X + chipBox.W / 2 + dx - parentBox.X) / math.max(parentBox.W, 1e-6), (chipBox.Y + chipBox.H / 2 + dy - parentBox.Y) / math.max(parentBox.H, 1e-6))
		end
		local o = if open ~= nil then (function(): any
			for _, c in open do
				if c.Kind == chip.Kind then
					return c
				end
			end
			return nil
		end)() else nil
		local r = if ready ~= nil then (function(): any
			for _, c in ready do
				if c.Kind == chip.Kind then
					return c
				end
			end
			return nil
		end)() else nil
		if o ~= nil and r ~= nil then
			chip.OpenPos = posFor(o.IconX - itemX, o.IconY - itemY)
			chip.ReadyPos = posFor(r.IconX - itemX, r.IconY - itemY)
		else
			-- right-aligned: the chip spans from its icon's left to its amount's right
			local span = (amountBox.X + amountBox.W) - iconBox.X
			local iy = (h - iconBox.H) / 2
			chip.OpenPos = posFor(rightOpen - span, iy)
			chip.ReadyPos = posFor(rightReady - span, iy)
			if (chip.Amt or 0) > 0 then
				rightOpen -= span + gap
				rightReady -= span + gap
			end
		end
		cf.Position = chip.OpenPos
		local leftOf = math.min(chipBox.X, iconBox.X)
		leftMost = math.min(leftMost, leftOf)
	end
	-- the title fits the room it has once CLAIM is up (it never shrinks mid-animation)
	local title = asGui(card.Title)
	if title ~= nil and title.Parent ~= nil then
		local tb = boxIn(title, frame, size)
		local readyLeft = rightReady
		for _, chip in card.Chips do
			if (chip.Amt or 0) > 0 then
				local cb = boxIn(chip.Frame, frame, size)
				local rp = chip.ReadyPos
				local parentBox = boxIn(chip.Frame.Parent :: Instance, frame, size)
				local readyX = rp.X.Scale * parentBox.W + parentBox.X - cb.W / 2
				readyLeft = math.min(readyLeft, readyX)
			end
		end
		local room = math.max(60, readyLeft - tb.X - 14 - (if card.Word ~= nil then 120 else 0))
		place(title, box(tb.X, tb.Y, room, tb.H), boxIn(title.Parent :: Instance, frame, size))
		if card.Word ~= nil then
			local word = card.Word :: GuiObject
			place(word, box(readyLeft - 14 - 110, tb.Y, 110, tb.H * 0.85), boxIn(word.Parent :: Instance, frame, size))
		end
	end
	if card.Btn ~= nil then
		card.Btn.Pos = card.ClaimBtn.Position
		card.Btn.Size = card.ClaimBtn.Size
	end
	card.FillRest = if card.FillObj ~= nil then { Position = card.FillObj.Position, Size = card.FillObj.Size } else nil
	card.BarW = if card.Bar ~= nil then boxIn(card.Bar, frame, size).W else 575
end

function Binder._layoutGlyphs(self: any)
	local P = self.P
	local layout = self._layout
	local pad = layout.Device.Pad
	for _, g in self._glyphs do
		local f = g.Frame :: GuiObject
		f.Visible = pad
		if not pad or f.Parent == nil then
			continue
		end
		local parentBox = self:_boxOf(f.Parent :: Instance)
		local size = 44 * (if layout.Board then 1 else 0.8)
		local target: GuiObject? = nil
		local b: Box? = nil
		if g.Name == "LB" then
			target = asGui(P.RewardsBtn)
			if target ~= nil then
				local tb = self:_boxOf(target)
				b = box(tb.X - 82 * (size / 44), tb.Y + 12 * (size / 44), size * 1.5, size)
			end
		elseif g.Name == "RB" then
			target = asGui(P.ChallengesBtn)
			if target ~= nil then
				local tb = self:_boxOf(target)
				b = box(tb.X + tb.W + 16, tb.Y + 12 * (size / 44), size * 1.5, size)
			end
		elseif g.Name == "B" then
			target = asGui(P.BackBtn)
			if target ~= nil then
				local tb = self:_boxOf(target)
				b = box(tb.X + tb.W + 14, tb.Y + (tb.H - size) / 2, size, size)
			end
		elseif g.Name == "X" then
			target = asGui(P.ResetBtn)
			if target ~= nil then
				local tb = self:_boxOf(target)
				b = box(tb.X + tb.W + 14, tb.Y + (tb.H - size) / 2, size, size)
			end
		end
		if b ~= nil then
			place(f, b :: Box, parentBox)
		else
			f.Visible = false
		end
	end
end

------------------------------------------------------------------------------------------------
-- The gamepad graph (★ D12): ▲▼ cards (tags skipped), ◀ the left column, ▶ back to the card it left
------------------------------------------------------------------------------------------------

function Binder._claimLive(_self: any, card: any): boolean
	return card.ClaimBtn ~= nil and card.State == "claimable" and card.Claiming == nil and (card.ClaimBtn :: GuiObject).Visible
end

function Binder._targetOf(self: any, card: any): GuiObject?
	if self:_claimLive(card) then
		return card.ClaimBtn
	end
	return card.Frame
end

function Binder._relink(self: any)
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	local targets: { GuiObject } = {}
	for _, card in page.Cards do
		local frame = card.Frame :: GuiObject?
		if frame ~= nil then
			local live = self:_claimLive(card)
			frame.Selectable = not live
			if card.ClaimBtn ~= nil then
				(card.ClaimBtn :: GuiObject).Selectable = live
			end
			local target = self:_targetOf(card)
			if target ~= nil then
				table.insert(targets, target)
			end
		end
	end
	-- the other page's cards leave the graph
	for name, other in self._pages do
		if name ~= self._tab then
			for _, card in other.Cards do
				if card.Frame ~= nil then
					(card.Frame :: GuiObject).Selectable = false
				end
				if card.ClaimBtn ~= nil then
					(card.ClaimBtn :: GuiObject).Selectable = false
				end
			end
		end
	end
	local P = self.P
	local daily, reset, back = asGui(P.DailyBtn), asGui(P.ResetBtn), asGui(P.BackBtn)
	local column: { GuiObject } = {}
	for _, b in { daily, reset, back } do
		if b ~= nil then
			table.insert(column, b)
		end
	end
	local entry = column[1]
	for i, target in targets do
		local t = target :: any
		t.NextSelectionUp = targets[i - 1] or target
		t.NextSelectionDown = targets[i + 1] or target
		t.NextSelectionLeft = entry or target
		t.NextSelectionRight = target
	end
	local back_ = self._lastCard
	if back_ == nil or not table.find(targets, back_) then
		back_ = targets[1]
	end
	for i, b in column do
		local x = b :: any
		x.NextSelectionUp = column[i - 1] or b
		x.NextSelectionDown = column[i + 1] or b
		x.NextSelectionLeft = b
		x.NextSelectionRight = back_ or b
	end
	self._targets = targets
	local root = self.Root :: any
	root.SelectionGroup = true
	pcall(function()
		root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	end)
end

function Binder.GetDefault(self: any): GuiObject?
	local page = self._pages[self._tab]
	if page == nil then
		return nil
	end
	for _, card in page.Cards do
		if self:_claimLive(card) then
			return card.ClaimBtn
		end
	end
	for _, card in page.Cards do
		if (self._tab ~= "Challenges" or card.Kind == "Daily") and card.Frame ~= nil then
			return card.Frame
		end
	end
	return asGui(self.P.BackBtn)
end

function Binder._cardOf(self: any, obj: Instance?): any
	if obj == nil then
		return nil
	end
	for _, card in self._cards do
		if card.Frame == obj or card.ClaimBtn == obj then
			return card
		end
	end
	return nil
end

function Binder._onSelection(self: any)
	if not self._shown then
		return
	end
	local selected = GuiService.SelectedObject
	local mine = selected ~= nil and selected:IsDescendantOf(self.Root)
	local prev = self._focus.Object
	if prev == selected then
		return
	end
	-- the old target lets go
	if prev ~= nil then
		local card = self:_cardOf(prev)
		if card ~= nil then
			card.Sel = false
			if not card.Over then
				ato(card.HoverA, 0, self._t, T.CardHover)
			end
			if card.ClaimBtn == prev then
				self:_hoverButton(card.BtnName, false, "Pad")
			end
		else
			for name, b in self._btns do
				if b.Button == prev then
					self:_hoverButton(name, false, "Pad")
				end
			end
		end
	end
	if not mine then
		self._focus.Object = nil
		self:_wakeFor(0.3)
		return
	end
	local obj = selected :: GuiObject
	local now = self:_focusBox(self._focus.Object)
	self._focus.From = now
	self._focus.At = self._t
	self._focus.Object = obj
	local card = self:_cardOf(obj)
	if card ~= nil then
		self._lastCard = obj
		card.Sel = true
		ato(card.HoverA, 1, self._t, T.CardHover)
		if card.ClaimBtn == obj then
			self:_hoverButton(card.BtnName, true, "Pad")
		end
		self:_scrollIntoView(card)
		-- ▶ from the left column comes back here
		for _, key in { "DailyBtn", "ResetBtn", "BackBtn" } do
			local b = asGui(self.P[key])
			if b ~= nil then
				(b :: any).NextSelectionRight = obj
			end
		end
	else
		for name, b in self._btns do
			if b.Button == obj then
				self:_hoverButton(name, true, "Pad")
			end
		end
	end
	self:_wakeFor(0.4)
end

------------------------------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------------------------------

local function rowOf(list: any, slot: number): any
	if type(list) ~= "table" then
		return nil
	end
	for _, row in list do
		if type(row) == "table" and row.Slot == slot then
			return row
		end
	end
	return list[slot]
end

function Binder._serverNow(self: any): number
	local fn = self.Actions.ServerNow
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "number" then
			return v
		end
	end
	return self._server.Now + (self._t - self._server.At)
end

function Binder.SetData(self: any, view: any, coins: number?, gems: number?, serverNow: number?)
	if type(serverNow) == "number" then
		self._server = { Now = serverNow, At = self._t }
	end
	self._view = view
	self:_ensureParts()
	self:_setCounter("Coins", coins)
	self:_setCounter("Gems", gems)
	self:_applyView(view)
end

function Binder._live(self: any): boolean
	return self._shown and (self._phase == "open" or self._phase == "opening")
end

function Binder._setCounter(self: any, key: string, value: number?)
	local c = self._counters[key]
	if c == nil then
		return
	end
	local v = if type(value) == "number" and value == value then math.max(0, math.floor(value + 0.5)) else 0
	c.Target = v
	if c.Pending > 0 then
		return -- icons are flying in: they count it up (E6 / E7)
	end
	local now = aval(c.Shown, self._t)
	if not self:_live() or self._phase == "opening" then
		aset(c.Shown, v)
	elseif math.abs(now - v) >= 0.5 then
		ato(c.Shown, v, self._t, T.Claim.Count)
		if v > now then
			c.BumpAt = self._t
		end
		self:_wakeFor(0.3)
	end
end

-- the view -> every card, the ring, the pill, the tag, NEXT REWARD, the timers, RESET
function Binder._applyView(self: any, view: any)
	local t = self._t
	local live = self:_live()
	local claimT0 = if self._lastClaim ~= nil and t - self._lastClaim.T0 < 2 then self._lastClaim.T0 else nil
	local claimKind = if self._lastClaim ~= nil then self._lastClaim.Kind else nil
	local flips = 0
	for _, card in self._cards do
		local row: any = nil
		if type(view) == "table" then
			if card.Kind == "Daily" then
				row = rowOf(view.Daily, card.Slot)
			elseif card.Kind == "Special" then
				row = rowOf(view.Special, card.Slot)
			elseif type(view.Track) == "table" then
				row = rowOf(view.Track.Rows, card.Slot)
			end
		end
		local changed = self:_setCardData(card, row, view, live)
		if changed and card.Kind == "Daily" and live and card.Flip == nil and card.Data ~= nil then
			-- a redrawn line while the screen is up (a day rolling over): it flips in like a RESET
			card.Flip = { OutAt = t + 0.035 * flips, InAt = nil, Ready = true }
			flips += 1
			self:_wakeFor(1)
		end
	end
	if flips == 0 then
		-- a RESET's flipped cards are waiting for their new lines
		for _, card in self._cards do
			if card.Flip ~= nil and card.Flip.InAt == nil and card.Pending then
				card.Flip.Ready = true
			end
		end
	end
	-- the track: ring (Tier + Xp / TierXp) / Tiers, pill Tier/Tiers, claimable tag, NEXT REWARD
	local track = if type(view) == "table" and type(view.Track) == "table" then view.Track else nil
	local tiers = if track ~= nil and type(track.Tiers) == "number" and track.Tiers > 0 then track.Tiers else Missions.Tiers
	local tier = if track ~= nil and type(track.Tier) == "number" then track.Tier else 0
	local xp = if track ~= nil and type(track.Xp) == "number" then track.Xp else 0
	local tierXp = if track ~= nil and type(track.TierXp) == "number" and track.TierXp > 0 then track.TierXp else 200
	local ringTarget = math.clamp((tier + (if tier < tiers then math.clamp(xp / tierXp, 0, 1) else 0)) / tiers, 0, 1)
	local ring = self._ring
	if ring.Target ~= ringTarget then
		ring.Target = ringTarget
		if live and self._phase == "open" then
			local startAt = math.max(t, if claimT0 ~= nil then claimT0 + (T.Claim.RingSweep.Delay or 0.75) else t)
			ato(ring.A, ringTarget, t, T.Claim.RingSweep, startAt)
			self:_after(startAt - t, function()
				local o = table.clone(T.Claim.RingSplat)
				o.Delay = nil
				self:_inkCall("Land", self.P.Ring, C.Pink, "Splat", o)
			end)
			self:_wakeFor(startAt - t + 0.4)
		elseif self._phase ~= "opening" and self._phase ~= "waiting" then
			aset(ring.A, ringTarget)
		end
	end
	local pillText = tostring(tier) .. "/" .. tostring(tiers)
	local claimable = if track ~= nil and type(track.Claimable) == "number" then math.max(0, math.floor(track.Claimable)) else 0
	local nextName = if track ~= nil and type(track.Next) == "table" and type(track.Next.Title) == "string" then track.Next.Title else nil
	local popDelay = if claimT0 ~= nil then (if claimKind == "Tier" then (T.Claim.TierTag.Delay or 0.9) else (T.Claim.PillPop.Delay or 1)) else 0
	local popAt = math.max(t, (claimT0 or t) + popDelay)
	if pillText ~= self._pill.Text then
		if live and self._phase == "open" and self._pill.Text ~= "" then
			self:_after(popAt - t, function()
				self._pill.Text = pillText
				setText(self.P.PillLabel, pillText)
				self._pill.PopAt = self._t
				self._pill.PopSpec = T.Claim.PillPop
			end)
		else
			self._pill.Text = pillText
			setText(self.P.PillLabel, pillText)
		end
	end
	if claimable ~= self._tag.Count then
		local text = MissionsLayout.claimableText(claimable)
		local function apply()
			self._tag.Count = claimable
			self._tag.Text = text
			setText(self.P.TagLabel, text)
		end
		if live and self._phase == "open" and self._tag.Count >= 0 then
			self:_after(popAt - t, function()
				apply()
				self._tag.PopAt = self._t
				self._tag.PopSpec = if claimKind == "Tier" then T.Claim.TierTag else T.Claim.TagPop
				if claimable > 0 then
					self:_inkCall("Land", self.P.ClaimableTag, C.Green, "Stamp", T.Claim.TagSplat)
				end
			end)
		else
			apply()
		end
	end
	if nextName ~= nil then
		setText(self.P.NextName, nextName)
	end
	-- RESET used today: dimmed until ResetsAt (the view's next day brings it back)
	local used = type(view) == "table" and view.ResetUsed == true
	local rs = self._resetState
	if used ~= rs.Used then
		rs.Used = used
		if live and self._phase == "open" then
			ato(rs.Dim, if used then 1 else 0, t, T.Reset.Dim, if used then math.max(t, rs.At + (T.Reset.Dim.Delay or 0.3)) else t)
			self:_wakeFor(0.6)
		else
			aset(rs.Dim, if used then 1 else 0)
		end
	end
	self:_relink()
end

-- one card's row (nil: no data yet). Returns true when its line was redrawn (a new challenge in that slot).
function Binder._setCardData(self: any, card: any, row: any, view: any, live: boolean): boolean
	local t = self._t
	local old = card.Data
	card.Data = row
	if card.Frame == nil then
		return false
	end
	(card.Frame :: GuiObject).Visible = row ~= nil or card.Kind ~= "Tier"
	if row == nil then
		return false
	end
	local title = if type(row.Title) == "string" then row.Title else ""
	local target = if type(row.Target) == "number" and row.Target > 0 then row.Target else 1
	local progress = if type(row.Progress) == "number" then math.clamp(row.Progress, 0, target) else 0
	local state = "open"
	-- REWARDS tiers read in XP: reached = full, the next tier = Xp / TierXp, the rest 0
	if card.Kind == "Tier" then
		local track = if type(view) == "table" and type(view.Track) == "table" then view.Track else {}
		local tierXp = if type(track.TierXp) == "number" and track.TierXp > 0 then track.TierXp else 200
		local reachedTier = if type(track.Tier) == "number" then track.Tier else 0
		target = tierXp
		if row.Reached == true then
			progress = tierXp
		elseif card.Slot == reachedTier + 1 then
			progress = math.clamp(if type(track.Xp) == "number" then track.Xp else 0, 0, tierXp)
		else
			progress = 0
		end
		if row.Claimed == true then
			state = "claimed"
		elseif row.Reached == true then
			state = "claimable"
		end
	else
		if row.Claimed == true then
			state = "claimed"
		elseif row.Done == true then
			state = "claimable"
		end
	end
	-- the chips' amounts
	for _, chip in card.Chips do
		local amount = 0
		if card.Kind == "Tier" then
			if chip.Kind == "Coin" and row.Kind == "Coins" then
				amount = row.Amount or 0
			elseif chip.Kind == "Gem" and row.Kind == "Gems" then
				amount = row.Amount or 0
			end
		else
			amount = if chip.Kind == "Coin" then (row.Coins or 0) else (row.Gems or 0)
		end
		local was = chip.Amt
		chip.Amt = amount
		;(chip.Frame :: GuiObject).Visible = amount > 0
		setText(chip.Amount, MissionsLayout.fmtK(amount))
		if was ~= amount then
			card.ChipsDirty = true
		end
	end
	if card.ChipsDirty and self._layout ~= nil and card.W ~= nil then
		card.ChipsDirty = false
		self:_layoutCard(card, card.W, card.H or 77)
	end
	if card.Word ~= nil then
		-- the stand-in's gold word left of the chips (missions.js D.track): CRATE / TITLE / a boost / an item
		local word = ""
		if row.Kind == "Crate" then
			word = "CRATE"
		elseif row.Kind == "Title" then
			word = "TITLE"
		elseif row.Kind == "Item" then
			local id = tostring(row.ItemId or "")
			word = if string.find(id, "Boost", 1, true) ~= nil then "BOOST" elseif string.find(id, "Crate", 1, true) ~= nil then "CRATE" else "ITEM"
		end
		setText(card.Word, word)
	end
	local redrawn = old ~= nil and card.Kind ~= "Tier" and (old.Id ~= row.Id or old.Title ~= row.Title or old.Target ~= row.Target)
	local flipping = card.Flip ~= nil and card.Flip.InAt == nil
	if (redrawn and live) or flipping then
		-- the new line shows when the card flips back in
		card.Pending = { Title = title, Target = target, Progress = progress, State = state }
		return redrawn and not flipping
	end
	self:_showCard(card, title, target, progress, state, live)
	return false
end

-- what the card shows (texts and its state's motion)
function Binder._showCard(self: any, card: any, title: string, target: number, progress: number, state: string, live: boolean)
	local t = self._t
	setText(card.Title, title)
	card.Shown.Title = title
	card.Shown.Target = target
	local was = card.State
	card.State = state
	local frac = math.clamp(progress / target, 0, 1)
	local motion = live and self._phase == "open"
	if card.Claiming ~= nil and state == "claimed" then
		card.Shown.Progress = progress
		aset(card.Fill, frac)
		aset(card.N, progress)
		return -- ClaimResult plays M6
	end
	if not motion then
		aset(card.Fill, frac)
		aset(card.N, progress)
		aset(card.Chip, if state == "open" then 0 else 1)
		aset(card.Stripe, if state == "claimable" then 1 else 0)
		aset(card.ClaimS, if state == "open" then 0 else 1)
		aset(card.ClaimA, 1)
		aset(card.Done, if state == "claimed" then 1 else 0)
		aset(card.Dim, if state == "claimed" then 1 else 0)
		card.Shown.Progress = progress
		return
	end
	-- M11: a mission done while the screen is open (the bar fills, chips slide, the stripe grows, CLAIM pops up)
	if was == "open" and state == "claimable" then
		local C2 = T.Complete
		ato(card.Fill, 1, t, C2.Bar)
		ato(card.N, target, t, C2.Bar)
		ato(card.Chip, 1, t, C2.Chips, t + (C2.Chips.Delay or 0.3))
		ato(card.Stripe, 1, t, C2.Stripe, t + (C2.Stripe.Delay or 0.36))
		aset(card.ClaimS, 0)
		ato(card.ClaimS, 1, t, C2.ClaimPop, t + (C2.ClaimPop.Delay or 0.38))
		aset(card.ClaimA, 0)
		ato(card.ClaimA, 1, t, C2.ClaimFade, t + (C2.ClaimFade.Delay or 0.38))
		card.PopAt = t
		if SW.ClaimSplat == "Rest" then
			self:_after((C2.ClaimPop.Delay or 0.38) + 0.04, function()
				self:_inkCall("ClaimLand", card.ClaimBtn, 4)
			end)
		end
		self:_after((C2.ClaimPop.Delay or 0.38) + 0.02, function()
			self:_sound("UiDrip")
			self:_relink()
		end)
		self:_wakeFor(1)
		card.Shown.Progress = progress
		return
	end
	-- claimed elsewhere (no press here): CLAIMED, dimmed in place
	if state == "claimed" and was ~= "claimed" then
		ato(card.Done, 1, t, T.Claim.Claimed)
		ato(card.Stripe, 0, t, T.Claim.Stripe)
		ato(card.Dim, 1, t, T.Claim.Dim)
		aset(card.ClaimS, 1)
		self:_wakeFor(0.5)
	elseif state == "open" and was ~= "open" then
		aset(card.ClaimS, 0)
		aset(card.Chip, 0)
		aset(card.Stripe, 0)
		aset(card.Done, 0)
		aset(card.Dim, 0)
	end
	-- progress moves (SPECIAL counts a claim at +1.15 after it, PLAN M6)
	if math.abs(progress - card.Shown.Progress) > 1e-6 then
		local delay = 0
		local lc = self._lastClaim
		if card.Kind == "Special" and lc ~= nil and t - lc.T0 < 2 then
			delay = math.max(0, lc.T0 + (T.Claim.Special.Delay or 1.15) - t)
		end
		ato(card.Fill, frac, t, T.Claim.Special, t + delay)
		ato(card.N, progress, t, T.Claim.Special, t + delay)
		self:_wakeFor(delay + 0.4)
	end
	card.Shown.Progress = progress
end

------------------------------------------------------------------------------------------------
-- Show / hide
------------------------------------------------------------------------------------------------

function Binder.Shown(self: any)
	self:_ensureParts()
	self._shown = true
	self._shows = (self._shows or 0) + 1 -- (2026-11-13, audit client_ui_meta#37) which show a BACK close belongs to
	self._phase = "waiting"
	self._shownAt = self._t
	self._openAt = math.huge
	self._closeAt = math.huge
	self._closeEnd = math.huge
	self.Root.Visible = true
	-- a show without the open wipe (going back to it, or the wipe off): the policy's Pop gives way to M1
	local Transitions = transitionsModule()
	if Transitions ~= nil and type(Transitions.IsRunning) == "function" then
		local ok, running = pcall(Transitions.IsRunning, self.Gui)
		if ok and running then
			pcall(Transitions.Cancel, self.Gui)
		end
	end
	self:_relayout(false)
	-- each open starts on CHALLENGES, at the top; its list waits in its closed pose for M1
	self:SetTab("Challenges", true)
	self._pages.Challenges.EnterMode = "Open"
	self._backSent = false
	for _, page in self._pages do
		aset(page.Scroll, 0)
		if page.Scroller ~= nil and page.Scroller:IsA("ScrollingFrame") then
			(page.Scroller :: ScrollingFrame).CanvasPosition = Vector2.zero
		end
	end
	local rs = self._resetState
	rs.ArmedUntil = -math.huge
	aset(self._sure.A, 0)
	aset(rs.Dim, if rs.Used then 1 else 0)
	self._focus.Object = nil
	self._lastCard = nil
	for _, card in self._cards do
		card.Over = false
		card.Sel = false
		aset(card.HoverA, 0)
	end
	for _, b in self._btns do
		b.Over, b.Sel = false, false
		aset(b.Hover, 0)
	end
	self:_bindPad(true)
	self:_closedPose()
	self:_wakeFor(5)
end

function Binder.Hidden(self: any)
	self._shown = false
	if self._phase ~= "closed" then
		self._phase = "closed"
	end
	self:_bindPad(false)
	self:_inkCall("Clear")
	for _, f in self._flights do
		if f.Icon ~= nil then
			f.Icon.Visible = false
			table.insert(self._flyPool[f.Kind], f.Icon)
		end
	end
	table.clear(self._flights)
	for _, c in self._counters do
		c.Pending = 0
		aset(c.Shown, c.Target)
	end
	for _, s in self._soon do
		if s.Frame ~= nil then
			s.Frame.Visible = false
		end
	end
	local fr = asGui(self.P.FocusRing)
	if fr ~= nil then
		fr.Visible = false
	end
	if not self.Gui.Enabled then
		self:_restAll()
	end
end

-- B / Backspace (LobbyController through PassController): M9, then Back when it ends. true = handled.
function Binder.HandleBack(self: any): boolean
	if not self._shown then
		return false
	end
	if self._phase == "closing" then
		return true
	end
	self:_beginClose()
	return true
end

function Binder._beginClose(self: any)
	local t = self._t
	self._phase = "closing"
	self._closeAt = t
	local page = self._pages[self._tab]
	local items = if page ~= nil then page.Items else {}
	local n = #items
	self._closeFolds = n
	self._closeEnd = t + MissionsMotion.closeLength(n)
	self:_inkCall("Close", MissionsMotion.closeLength(n))
	self:_wakeFor(MissionsMotion.closeLength(n) + 0.2)
end

------------------------------------------------------------------------------------------------
-- Presses
------------------------------------------------------------------------------------------------

local ALIAS = {
	BackBtn = "Back", ResetBtn = "Reset", DailyBtn = "Daily", RewardsBtn = "Rewards", ChallengesBtn = "Challenges",
	CoinsPlus = "Plus.Coins", GemsPlus = "Plus.Gems", ["Coins.PlusBtn"] = "Plus.Coins", ["Gems.PlusBtn"] = "Plus.Gems",
	ClaimableTag = "Tag", TagHit = "Tag",
}

function Binder.Press(self: any, path: string): boolean
	local name = ALIAS[path] or path
	if string.sub(name, 1, 6) == "Claim." then
		local card = self:_claimCard(name)
		if card == nil or not self:_claimLive(card) then
			return false
		end
		return self:_activate(card.BtnName)
	end
	local b = self._btns[name]
	if b == nil or not (b.Button :: GuiObject).Visible then
		return false
	end
	return self:_activate(name)
end

function Binder._claimCard(self: any, name: string): any
	local kind, slot = string.match(name, "^Claim%.(%a+)%.(%d+)$")
	if kind == nil then
		return nil
	end
	return self._byKey[kind .. slot]
end

function Binder._activate(self: any, name: string): boolean
	if not self._shown or self._phase == "closing" or self._phase == "closed" or self._phase == "waiting" then
		return false
	end
	table.insert(self._presses, name)
	if #self._presses > 24 then
		table.remove(self._presses, 1)
	end
	local t = self._t
	local card = if string.sub(name, 1, 6) == "Claim." then self:_claimCard(name) else nil
	local b = if card ~= nil then card.Btn else self._btns[name]
	if b ~= nil and t - b.PressAt > 0.25 then
		b.PressAt = t -- pad A / keyboard: the squash starts now (touch / mouse started it on the press)
	end
	self:_wakeFor(0.5)
	if card ~= nil then
		return self:_pressClaim(card)
	elseif name == "Back" then
		self:_sound("UiBack")
		self:_inkCall("ClickSplat", self.P.BackBtn, C.Red, { Drops = 7 })
		-- (2026-11-13, audit client_ui_meta#37) only this show's close: a hide before it runs leaves the job behind
		-- (Step doesn't run hidden), and it must not close the next show
		local show = self._shows
		self:_after(Missions.CloseDelay, function()
			if self._shown and self._shows == show and self._phase ~= "closing" then
				self:_beginClose()
			end
		end)
		return true
	elseif name == "Reset" then
		return self:_pressReset()
	elseif name == "Daily" then
		self:_sound("UiClick")
		self:_inkCall("TabSplat", self.P.DailySplat, self.P.DailyBtn)
		if self._tab ~= "Challenges" then
			self:SetTab("Challenges")
		end
		return true
	elseif name == "Rewards" or name == "Challenges" then
		self:_sound("UiClick")
		if self._tab == name then
			self:_inkCall("TabSplat", self.P.TabSplat, self.P[name .. "Btn"])
		else
			self:SetTab(name)
		end
		return true
	elseif name == "Plus.Coins" or name == "Plus.Gems" then
		local kind = if name == "Plus.Coins" then "Coins" else "Gems"
		self:_sound("UiClick")
		self:_inkCall("ClickSplat", b.Button, if kind == "Coins" then C.Coin else C.Gem, { Centre = true, Drops = 6 })
		b.ShakeAt = t
		b.ShakeSpec = T.Soon.Shake
		local handled = false
		local fn = self.Actions.Plus
		if type(fn) == "function" then
			local ok, result = pcall(fn, kind)
			handled = ok and result == true
		end
		if not handled then
			self:_soonBubble(kind)
		end
		return true
	elseif name == "Tag" then
		self:_sound("UiClick")
		if self._tab ~= "Rewards" then
			self:SetTab("Rewards")
		end
		return true
	end
	return false
end

-- CLAIM (M6): squash + its drawn splat lands (I11, 10 drops); the server's answer finishes it (ClaimResult)
function Binder._pressClaim(self: any, card: any): boolean
	if not self:_claimLive(card) then
		return false
	end
	local t = self._t
	card.Claiming = { PressAt = t, Sent = false }
	self:_sound("UiConfirm")
	self:_inkCall("ClaimLand", card.ClaimBtn)
	local fn = self.Actions.Claim
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, a, b = pcall(fn, card.Kind, card.Slot)
		if ok then
			sent, reason = a == true, b
		else
			reason = tostring(a)
		end
	end
	if not sent then
		self:_claimRefused(card, reason)
		return false
	end
	card.Claiming.Sent = true
	self:_relink()
	return true
end

function Binder._claimRefused(self: any, card: any, reason: any)
	card.Claiming = nil
	card.ShakeAt = self._t
	card.ShakeSpec = T.Claim.Deny
	card.LastRefusal = tostring(reason)
	self:_inkCall("ClaimDry", card.ClaimBtn)
	self:_sound("UiError")
	self:_relink()
	self:_wakeFor(0.5)
end

function Binder.ClaimResult(self: any, result: any)
	if type(result) ~= "table" then
		return
	end
	local card = self._byKey[tostring(result.Kind) .. tostring(result.Slot)]
	if card == nil then
		return
	end
	local t = self._t
	if result.Ok ~= true then
		if card.Claiming ~= nil then
			self:_claimRefused(card, result.Reason)
		end
		return
	end
	local press = if card.Claiming ~= nil then card.Claiming.PressAt else t
	local t0 = math.max(press, t - (T.Claim.Claimed.Delay or 0.08))
	card.Claiming = nil
	card.State = "claimed"
	local d = T.Claim.Claimed.Delay or 0.08
	ato(card.Done, 1, t, T.Claim.Claimed, t0 + d)
	ato(card.Stripe, 0, t, T.Claim.Stripe, t0 + (T.Claim.Stripe.Delay or 0.08))
	ato(card.Dim, 1, t, T.Claim.Dim, t0 + (T.Claim.Dim.Delay or 0.08))
	aset(card.ClaimS, 1)
	self:_inkCall("SelectSplat", card.ClaimBtn, false, C.Green)
	self:_inkCall("ClaimDry", card.ClaimBtn, C.Claimed)
	self._lastClaim = { T0 = t0, Kind = result.Kind }
	-- E6: the rewards fly to the counters
	local coins = if type(result.Coins) == "number" then result.Coins else 0
	local gems = if type(result.Gems) == "number" then result.Gems else 0
	local ci = 0
	for _, chip in card.Chips do
		local amount = if chip.Kind == "Coin" then coins else gems
		if amount > 0 and (chip.Frame :: GuiObject).Visible then
			self:_fly(chip, if chip.Kind == "Coin" then "Coins" else "Gems", amount, t0 + (T.Claim.Fly.Delay or 0.08), ci)
			ci += 1
		end
	end
	-- a reward with no chip on screen still lands on its counter
	for _, kind in { "Coins", "Gems" } do
		local amount = if kind == "Coins" then coins else gems
		local has = false
		for _, chip in card.Chips do
			if (chip.Kind == "Coin") == (kind == "Coins") and (chip.Frame :: GuiObject).Visible then
				has = true
			end
		end
		if amount > 0 and not has then
			self:_fly(nil, kind, amount, t0 + (T.Claim.Fly.Delay or 0.08), ci)
			ci += 1
		end
	end
	self:_relink()
	self:_wakeFor(2)
end

function Binder.ResetResult(self: any, result: any)
	if type(result) ~= "table" then
		return
	end
	local rs = self._resetState
	rs.Sending = false
	local t = self._t
	if result.Ok == true then
		rs.Used = true
		ato(rs.Dim, 1, t, T.Reset.Dim, math.max(t, rs.At + (T.Reset.Dim.Delay or 0.3)))
		local slots = if type(result.Slots) == "table" then result.Slots else {}
		for _, slot in slots do
			local card = self._byKey["Daily" .. tostring(slot)]
			if card ~= nil and card.Flip ~= nil and card.Flip.InAt == nil and card.Pending ~= nil then
				card.Flip.Ready = true
			end
		end
	else
		-- refused: the flipped cards come back as they were; a used RESET shakes (E5)
		for _, card in self._cards do
			if card.Flip ~= nil and card.Flip.InAt == nil then
				card.Flip.Ready = true
			end
		end
		self:_resetDeny()
		if result.Reason == "Used" then
			rs.Used = true
			ato(rs.Dim, 1, t, T.Reset.Dim)
		end
	end
	self:_wakeFor(1.5)
end

-- RESET (★ D4): 1st press SURE? (red, 2 s), 2nd press redraws the unfinished daily cards (M5); used: E5 deny
function Binder._pressReset(self: any): boolean
	local t = self._t
	local rs = self._resetState
	if rs.Sending then
		return false
	end
	if rs.Used then
		self:_resetDeny()
		return true
	end
	if t > rs.ArmedUntil then
		rs.ArmedUntil = t + (T.Reset.Window or 2)
		ato(self._sure.A, 1, t, T.Reset.Arm)
		local b = self._btns.Reset
		if b ~= nil then
			b.PopAt = t
			b.PopSpec = T.Reset.ArmPop
		end
		self:_sound("UiClick")
		self:_inkCall("ClickSplat", self.P.ResetBtn, C.Red, { Drops = 5 })
		self:_wakeFor((T.Reset.Window or 2) + 0.3)
		return true
	end
	-- confirm
	rs.ArmedUntil = -math.huge
	rs.At = t
	rs.Sending = true
	ato(self._sure.A, 0, t, T.Reset.Disarm, t + (T.Reset.Disarm.Delay or 0.12))
	self:_sound("UiClick")
	self:_inkCall("ClickSplat", self.P.ResetBtn, C.Dark, { Drops = 6 })
	local k = 0
	for _, card in self._pages.Challenges.Cards do
		if card.Kind == "Daily" and card.State == "open" and card.Data ~= nil then
			card.Flip = { OutAt = t + MissionsMotion.start(T.Reset.FlipOut, k + 1), InAt = nil, Ready = false, Index = k }
			k += 1
		end
	end
	if k > 0 then
		self:_after(MissionsMotion.start(T.Reset.FlipOut, 1), function()
			self:_sound("UiDrip")
		end)
	end
	local fn = self.Actions.Reset
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, a, b = pcall(fn)
		if ok then
			sent, reason = a == true, b
		else
			reason = tostring(a)
		end
	end
	if not sent then
		self:ResetResult({ Ok = false, Reason = reason })
	end
	self:_wakeFor(3)
	return true
end

function Binder._resetDeny(self: any)
	local b = self._btns.Reset
	if b ~= nil then
		b.ShakeAt = self._t
		b.ShakeSpec = T.Reset.Deny
	end
	self:_sound("UiError")
	self:_inkCall("ClickSplat", self.P.ResetBtn, C.Dark, { Drops = T.Reset.Deny.Drops or 3 })
	self:_wakeFor(0.5)
end

-- hover (mouse) / pad focus (M4): +5 %, glow; CLAIM also wears its selected splat (D27)
function Binder._hoverButton(self: any, name: string?, on: boolean, how: string)
	if name == nil then
		return
	end
	local card = if string.sub(name, 1, 6) == "Claim." then self:_claimCard(name) else nil
	local b = if card ~= nil then card.Btn else self._btns[name]
	if b == nil then
		return
	end
	if how == "Mouse" then
		b.Over = on
	else
		b.Sel = on
	end
	local want = b.Over or b.Sel
	if card ~= nil and not self:_claimLive(card) then
		want = false
	end
	if want and not self._shown then
		want = false
	end
	if (b.Hover.To > 0.5) ~= want then
		ato(b.Hover, if want then 1 else 0, self._t, T.Hover)
		if want then
			self:_sound("UiHover")
		end
		self:_wakeFor(0.3)
	end
	if card ~= nil then
		self:_inkCall("SelectSplat", card.ClaimBtn, want, C.Green)
	elseif SW.SelectSplat == "Hover" then
		self:_inkCall("SelectSplat", b.Button, want, b.Color)
	end
end

------------------------------------------------------------------------------------------------
-- Tabs (M2)
------------------------------------------------------------------------------------------------

function Binder.SetTab(self: any, name: string, instant: boolean?): boolean
	if name ~= "Rewards" and name ~= "Challenges" then
		return false
	end
	local t = self._t
	local old = self._tab
	if old == name and not instant then
		return false
	end
	self._tab = name
	self:_ensureParts()
	for tabName, art in self._tabArt do
		if instant then
			aset(art.A, if tabName == name then 1 else 0)
		else
			ato(art.A, if tabName == name then 1 else 0, t, T.Tab.ArtFade)
		end
	end
	for pageName, page in self._pages do
		if pageName == name then
			page.Visible = true
			page.LeaveAt = math.huge
			page.EnterMode = if instant then "Rest" else "Tab"
			page.EnterAt = t
			aset(page.Scroll, 0)
			if page.Scroller ~= nil then
				(page.Scroller :: GuiObject).Visible = true
				if page.Scroller:IsA("ScrollingFrame") then
					(page.Scroller :: ScrollingFrame).CanvasPosition = Vector2.zero
				end
			end
		else
			if instant then
				page.Visible = false
				page.LeaveAt = math.huge
				if page.Scroller ~= nil then
					(page.Scroller :: GuiObject).Visible = false
				end
			elseif page.Visible then
				page.LeaveAt = t
			end
		end
	end
	if instant then
		if old ~= name and self._ink ~= nil and SW.InkFx ~= false then
			-- the ink keeps which tab its splat marks: let it make the move (under the wipe's cover at a show)
			self:_inkCall("TabSplat", self.P.TabSplat, self.P[name .. "Btn"])
			self:_after(0.3, function()
				self:_placeTabSplat(false)
			end)
		else
			self:_placeTabSplat(false)
		end
	else
		local b = self._btns[name]
		if b ~= nil then
			b.PopAt = t
			b.PopSpec = T.Tab.Pop
		end
		-- the new list's bars refill and its CLAIMs pop (PLAN M2)
		local page = self._pages[name]
		for _, card in page.Cards do
			local i = card.Index or 1
			local frac = aval(card.Fill, math.huge)
			local n = aval(card.N, math.huge)
			aset(card.Fill, 0)
			aset(card.N, 0)
			ato(card.Fill, frac, t, T.Tab.BarFill, t + MissionsMotion.start(T.Tab.BarFill, i))
			ato(card.N, n, t, T.Tab.BarFill, t + MissionsMotion.start(T.Tab.BarFill, i))
			if card.State ~= "open" then
				aset(card.ClaimS, 0)
				ato(card.ClaimS, 1, t, T.Tab.ClaimPop, t + MissionsMotion.start(T.Tab.ClaimPop, i))
			end
		end
		if self._ink ~= nil and SW.InkFx ~= false then
			self:_inkCall("TabSplat", self.P.TabSplat, self.P[name .. "Btn"])
			self:_after(0.6, function()
				self:_placeTabSplat(false)
			end)
		else
			self:_placeTabSplat(false)
		end
		-- the pad's ring jumps to the first thing on the new tab
		if self._layout ~= nil and self._layout.Device.Pad then
			self:_after(Missions.SelectDelay, function()
				if self._shown and self._tab == name then
					local target = self:GetDefault()
					if target ~= nil then
						pcall(function()
							GuiService.SelectedObject = target
						end)
					end
				end
			end)
		end
		self:_wakeFor(1.2)
	end
	self:_relink()
	return true
end

function Binder.CycleTab(self: any, dir: number): boolean
	if not self._shown or self._phase == "closing" then
		return false
	end
	local index = table.find(Missions.Tabs, self._tab) or 2
	local nextIndex = math.clamp(index + (if dir < 0 then -1 else 1), 1, #Missions.Tabs)
	if nextIndex == index then
		return false
	end
	local name = Missions.Tabs[nextIndex]
	local b = self._btns[name]
	if b ~= nil then
		b.PressAt = self._t
	end
	return self:_activate(name)
end

------------------------------------------------------------------------------------------------
-- E6 rewards fly, D16 Soon!, scrolling
------------------------------------------------------------------------------------------------

-- a point's board px (live from Absolute values; in Edit / ServerStorage from the design boxes)
function Binder._pointOf(self: any, obj: GuiObject?): Vector2
	if obj == nil then
		return Vector2.new(self._canvas.X / 2, self._canvas.Y / 2)
	end
	local board = self.Board :: GuiObject
	local bs = board.AbsoluteSize
	if bs.X > 1 and obj.AbsoluteSize.X > 0 then
		local k = bs.X / self._canvas.X
		local c = obj.AbsolutePosition + obj.AbsoluteSize / 2 - board.AbsolutePosition
		return c / k
	end
	local b = self:_boxOf(obj)
	return Vector2.new(b.X + b.W / 2, b.Y + b.H / 2)
end

function Binder._flyIcon(self: any, kind: string): GuiObject?
	self._flyPool[kind] = self._flyPool[kind] or {}
	local pool = self._flyPool[kind]
	local icon = table.remove(pool)
	if icon ~= nil then
		return icon
	end
	local P = self.P
	local template = if kind == "Coins" then P.FlyCoin else P.FlyGem
	if template == nil then
		template = if kind == "Coins" then P.CoinsIcon else P.GemsIcon
	end
	local layer = P.FlyLayer
	if template == nil or layer == nil then
		return nil
	end
	local made = self:_cloneClean(template) :: GuiObject
	made.Name = "Fly" .. kind
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.ZIndex = 50
	made.Visible = false
	for _, d in made:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	made.Parent = layer
	self:_mark(made)
	return made
end

function Binder._fly(self: any, chip: any, kind: string, amount: number, startAt: number, ci: number)
	local F = T.Claim.Fly
	local counter = self._counters[kind]
	if counter == nil then
		return
	end
	local n = F.Count or 5
	local per = amount / n
	counter.Pending += n
	counter.Base = aval(counter.Shown, self._t)
	for k = 0, n - 1 do
		local icon = self:_flyIcon(kind)
		table.insert(self._flights, {
			Kind = kind,
			Icon = icon,
			Chip = chip,
			K = k,
			Start = startAt + (F.Stagger or 0.04) * k + (F.ChipStagger or 0.06) * ci,
			Per = per,
			Last = k == n - 1,
			From = nil,
			To = nil,
		})
	end
	self:_wakeFor(startAt - self._t + 1.2)
end

function Binder._stepFlights(self: any, t: number)
	local F = T.Claim.Fly
	local layer = asGui(self.P.FlyLayer)
	local lb = if layer ~= nil then self:_boxOf(layer) else box(0, 0, self._canvas.X, self._canvas.Y)
	local size = F.Size or 30
	for i = #self._flights, 1, -1 do
		local f = self._flights[i]
		if t < f.Start then
			continue
		end
		local counter = self._counters[f.Kind]
		if f.From == nil then
			local chipIcon = if f.Chip ~= nil then (f.Chip.Icon or f.Chip.Frame) else nil
			f.From = self:_pointOf(chipIcon)
			f.To = self:_pointOf(counter.Icon)
		end
		local u = (t - f.Start) / F.Time
		if u >= 1 then
			if f.Icon ~= nil then
				f.Icon.Visible = false
				table.insert(self._flyPool[f.Kind], f.Icon)
			end
			table.remove(self._flights, i)
			counter.Pending = math.max(0, counter.Pending - 1)
			local now = aval(counter.Shown, t)
			local goal = if counter.Pending == 0 then counter.Target else math.min(counter.Target, now + f.Per)
			ato(counter.Shown, math.max(now, goal), t, T.Claim.Count)
			counter.BumpAt = t
			if f.Last then
				self:_sound("UiVoteTick")
				self:_inkCall("Dot", counter.Icon, if f.Kind == "Coins" then C.GoldInk else C.BlueInk, T.Claim.CounterDot)
			end
			continue
		end
		local e = ease(F, u)
		local p, s = MissionsMotion.flyPoint(f.From, f.To, f.K, e)
		local icon = f.Icon :: GuiObject?
		if icon ~= nil then
			icon.Visible = true
			icon.Position = UDim2.fromScale((p.X - lb.X) / math.max(lb.W, 1e-6), (p.Y - lb.Y) / math.max(lb.H, 1e-6))
			icon.Size = UDim2.fromScale(size * s / math.max(lb.W, 1e-6), size * s / math.max(lb.H, 1e-6))
		end
	end
end

-- ★ D16: today's "Soon!" bubble under the "+" (the lobby's SoonBubble look), held 1.2 s
function Binder._soonBubble(self: any, kind: string)
	local s = self._soon[kind]
	local P = self.P
	local plus = asGui(if kind == "Coins" then P.CoinsPlus else P.GemsPlus)
	local layer = asGui(P.FlyLayer)
	if plus == nil or layer == nil then
		return
	end
	if s == nil then
		local look = uiModule("SoonBubble")
		local holder = Instance.new("Frame")
		holder.Name = "Soon" .. kind
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 55
		holder.Visible = false
		local scale = Instance.new("UIScale")
		scale.Parent = holder
		local pill = Instance.new("Frame")
		pill.Name = "Pill"
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.Position = UDim2.fromScale(0.5, 0.5)
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.new(1, 1, 1)
		pill.BorderSizePixel = 0
		pill.ZIndex = 56
		pill.Parent = holder
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = if look ~= nil and look.Fill ~= nil then look.Fill else ColorSequence.new(Color3.fromRGB(43, 36, 73), Color3.fromRGB(17, 13, 34))
		g.Parent = pill
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.45, 0)
		corner.Parent = pill
		local stroke = Instance.new("UIStroke")
		stroke.Color = if look ~= nil and look.Ink ~= nil then look.Ink else Color3.fromRGB(10, 7, 18)
		stroke.Thickness = 3
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = pill
		local tail = Instance.new("Frame")
		tail.Name = "Tail"
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.new(0.5, 0, 0, 2)
		tail.Size = UDim2.fromScale(0.16, 0.36)
		tail.Rotation = 45
		tail.BorderSizePixel = 0
		tail.BackgroundColor3 = if look ~= nil and look.TailColor ~= nil then look.TailColor else Color3.fromRGB(43, 36, 73)
		tail.ZIndex = 55
		tail.Parent = holder
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.48)
		label.Size = UDim2.fromScale(0.86, 0.66)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = if look ~= nil and type(look.Text) == "string" then look.Text else "Soon!"
		label.TextColor3 = if look ~= nil and look.TextColor ~= nil then look.TextColor else Color3.fromRGB(255, 226, 64)
		label.ZIndex = 57
		label.Parent = holder
		local textStroke = Instance.new("UIStroke")
		textStroke.Color = stroke.Color
		textStroke.Thickness = 2
		textStroke.Parent = label
		holder.Parent = layer
		self:_mark(holder)
		s = { Frame = holder, Scale = scale, At = -math.huge, Fade = fader(holder) }
		self._soon[kind] = s
	end
	local pb = self:_boxOf(plus)
	local lb = self:_boxOf(layer)
	local w, h = 112, 44
	local frame = s.Frame :: Frame
	frame.Position = UDim2.fromScale((pb.X + pb.W / 2 - lb.X) / math.max(lb.W, 1e-6), (pb.Y + pb.H + 12 - lb.Y) / math.max(lb.H, 1e-6))
	frame.Size = UDim2.fromScale(w / math.max(lb.W, 1e-6), h / math.max(lb.H, 1e-6))
	s.At = self._t
	self:_wakeFor(Missions.SoonHold + 0.6)
end

function Binder._stepSoon(self: any, t: number)
	local S = T.Soon
	for _, s in self._soon do
		local age = t - s.At
		local frame = s.Frame :: Frame
		local over = (S.FadeOut.Delay or 1.32) + S.FadeOut.Time
		if age < 0 or age >= over then
			if frame.Visible then
				frame.Visible = false
			end
			continue
		end
		frame.Visible = true
		local pop = ease(S.Pop, age / S.Pop.Time)
		s.Scale.Scale = (S.Pop.From or 0.6) + (1 - (S.Pop.From or 0.6)) * pop
		local a = ease(S.FadeIn, age / S.FadeIn.Time) * (1 - ease(S.FadeOut, (age - (S.FadeOut.Delay or 1.32)) / S.FadeOut.Time))
		fadeTo(s.Fade, a, true)
	end
end

-- the pad: keep the focused card in the window (M8's ease)
function Binder._scrollIntoView(self: any, card: any)
	local page = self._pages[card.Page or self._tab]
	if page == nil or page.ScrollMax <= 0.5 or card.Y == nil then
		return
	end
	local scroller = page.Scroller
	if scroller == nil or not scroller:IsA("ScrollingFrame") then
		return
	end
	local now = self:_scrollNow(page)
	local top, bottom = card.Y, card.Y + (card.H or 77)
	local goal = now
	local margin = 24
	if top - margin < now then
		goal = top - margin
	elseif bottom + margin > now + page.WinH then
		goal = bottom + margin - page.WinH
	end
	goal = math.clamp(goal, 0, page.ScrollMax)
	if math.abs(goal - now) > 1 then
		local dist = math.abs(goal - now)
		local spec = table.clone(T.Scroll)
		spec.Time = math.clamp(T.Scroll.Time + dist / 2000, T.Scroll.Time, T.Scroll.MaxTime or 0.7)
		page.Scroll.From = now
		page.Scroll.To = goal
		page.Scroll.At = self._t
		page.Scroll.Spec = spec
		page.Driving = true
		self:_wakeFor(spec.Time + 0.1)
	end
end

-- the scroll position in design px (the ScrollingFrame counts screen px)
function Binder._scrollNow(self: any, page: any): number
	local scroller = page.Scroller
	if scroller == nil or not scroller:IsA("ScrollingFrame") then
		return 0
	end
	local s = scroller :: ScrollingFrame
	local k = self:_pxPerDesign()
	return s.CanvasPosition.Y / k
end

function Binder._pxPerDesign(self: any): number
	local board = self.Board :: GuiObject
	local bs = board.AbsoluteSize
	return if bs.X > 1 then bs.X / self._canvas.X else 1
end

------------------------------------------------------------------------------------------------
-- The pad's X (RESET) while the screen is up
------------------------------------------------------------------------------------------------

function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return
	end
	self._padBound = on
	if not on then
		pcall(function()
			ContextActionService:UnbindAction(Missions.PadAction)
		end)
		return
	end
	pcall(function()
		ContextActionService:BindActionAtPriority(Missions.PadAction, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or not self._shown or self._phase == "closing" or self._phase == "waiting" then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonX then
				local b = self._btns.Reset
				if b ~= nil then
					b.PressAt = self._t
				end
				self:_activate("Reset")
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Missions.PadPriority, Enum.KeyCode.ButtonX)
	end)
end

------------------------------------------------------------------------------------------------
-- Poses
------------------------------------------------------------------------------------------------

-- everything as at rest (authored values): after the screen went off, and at bind
function Binder._restAll(self: any)
	self:_ensureParts()
	for _, p in self._parts do
		writePart(p, 0, 0, 1, 1, true)
	end
	for _, b in self._btns do
		writePart(b, 0, 0, 1, 1, true)
		b.Button.Rotation = (self._rest[b.Button] or {}).Rotation or b.Button.Rotation
	end
	for _, page in self._pages do
		for _, item in page.Items do
			if item.Part ~= nil then
				writePart(item.Part, 0, 0, 1, 1, true)
			end
			if item.Kind ~= "Tag" then
				fadeTo(item.Chrome, 1, true)
				fadeTo(item.Body, if item.State == "claimed" then 0.55 else 1, true)
			end
		end
	end
	local P = self.P
	for _, key in { "DailySplat", "TabSplat" } do
		local g = asGui(P[key])
		if g ~= nil then
			g.Visible = SW.CornerSplats ~= false
		end
	end
	local fit = P.Fit :: UIScale?
	if fit ~= nil and self._layout ~= nil then
		fit.Scale = self:_fitBase()
	end
	local bg = asGui(P.Background)
	if bg ~= nil then
		bg.Visible = true
	end
	fadeTo(self._bgFade, 1, true)
	for _, f in self._splatFades or {} do
		fadeTo(f, if SW.CornerSplats == false then 0 else 1, true)
	end
	for name, art in self._tabArt or {} do
		local v = art.A.To
		fadeTo(art.On, v, true)
		fadeTo(art.Off, 1 - v, true)
		fadeTo(art.Tex, if SW.Textures == false then 0 else v, true)
		-- the open look's glow (the closed tab has none)
		local b = self._btns[name]
		if b ~= nil and b.Glow ~= nil then
			local glow = b.Glow :: any
			glow.ImageTransparency = 1 - (1 - b.GlowBase) * v
		end
	end
	-- SURE? and RESET's own art / label (Step's faders): back as authored too, so a Destroy never leaves the rest pose
	-- (1) on the template for a later bind to read as authored
	if self._sure ~= nil then
		fadeTo(self._sure.F, 1, true)
		fadeTo(self._sure.Art, 1, true)
		fadeTo(self._sure.Label, 1, true)
		local sureObj = asGui(P.ResetSure)
		if sureObj ~= nil then
			local r = self._rest[sureObj]
			sureObj.Visible = if r ~= nil then r.Visible else false
		end
	end
end

-- the closed pose (before M1): under the wipe's cover, so a frame of it never shows
function Binder._closedPose(self: any)
	local t = self._t
	-- the open's clock has not started: Step renders the pose at "age -1"
	self:_render(t, true)
end

------------------------------------------------------------------------------------------------
-- Step
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	local d = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
	self._t += d
	local t = self._t
	if self._ink ~= nil then
		-- (2026-11-13, round 4 perf, audit client_ui_meta#13) an ink with nothing live has nothing to draw: its Step (a
		-- pcall and its live checks, every frame, hidden too) waits for its next call (_inkCall puts the time on its clock)
		if self._inkIdle then
			self._inkLag += d
		else
			local ok, busy = pcall(self._ink.Step, self._ink, d)
			self._inkIdle = ok and busy == false
		end
	end
	if not self._shown then
		return
	end
	-- scheduled moments
	if #self._jobs > 0 then
		local due = {}
		for i = #self._jobs, 1, -1 do
			if self._jobs[i].At <= t then
				table.insert(due, 1, table.remove(self._jobs, i))
			end
		end
		for _, job in due do
			local ok, err = pcall(job.Fn)
			if not ok then
				self:_warn("Job", "a scheduled moment failed: " .. tostring(err))
			end
		end
	end
	-- the open waits for the wipe's reveal (+0.05), at the latest Timeout s
	if self._phase == "waiting" then
		local revealed = true
		local fn = self.Actions.Revealed
		if type(fn) == "function" then
			local ok, v = pcall(fn)
			revealed = not ok or v == true
		end
		if revealed or t - self._shownAt >= (T.Open.Timeout or 3) then
			self:_beginOpen(t + (T.Open.RevealDelay or 0.05))
		end
	end
	if self._phase == "closing" and t >= self._closeEnd and not self._backSent then
		-- the close is over: Back (LobbyController hides the screen; it stays in its closed pose until Hidden)
		self._backSent = true
		local fn = self.Actions.Back
		if type(fn) == "function" then
			local ok, err = pcall(fn)
			if not ok then
				self:_warn("Back", "Back failed: " .. tostring(err))
			end
		end
		if not self._shown then
			return
		end
	end
	if self._phase == "opening" and t >= self._openEnd then
		self._phase = "open"
	end
	-- RESET's SURE? window runs out
	local rs = self._resetState
	if rs.ArmedUntil ~= -math.huge and t > rs.ArmedUntil and self._sure.A.To > 0.5 then
		rs.ArmedUntil = -math.huge
		ato(self._sure.A, 0, t, T.Reset.Arm)
		self:_wakeFor(0.3)
	end
	-- (2026-11-12, audit client_ui_meta#22) a RESET the server never answered lets go after the Claim timeout too (its
	-- Sending flag was cleared only by the answer: one lost answer disabled RESET for the session)
	if rs.Sending and t - rs.At > (T.Claim.Timeout or 4) then
		self:ResetResult({ Ok = false, Reason = "Timeout" })
	end
	-- claims the server never answered let go
	for _, card in self._cards do
		local c = card.Claiming
		if c ~= nil and t - c.PressAt > (T.Claim.Timeout or 4) then
			if card.State == "claimed" then
				-- the view says it's paid but no answer came: CLAIMED all the same (the counters count it up)
				self:ClaimResult({ Ok = true, Kind = card.Kind, Slot = card.Slot, Coins = 0, Gems = 0 })
			else
				self:_claimRefused(card, "Timeout")
			end
		end
	end
	self:_stepTimers(t)
	local force = self._phase == "waiting" or self._phase == "opening" or self._phase == "closing"
	local busy = force or t <= self._wake or #self._flights > 0 or self._focus.Object ~= nil
	if busy then
		self:_render(t, force)
		self._lastRender = t
	end
end

function Binder._beginOpen(self: any, at: number)
	self._phase = "opening"
	self._openAt = at
	local page = self._pages[self._tab]
	page.EnterMode = "Open"
	page.EnterAt = at
	local n = #page.Items
	self._openEnd = at + MissionsMotion.openEnd(n) + 0.05
	-- the bars fill 0 -> value 0.08 s after their card lands; finished bars' CLAIMs pop and stripes grow
	local O = T.Open
	for _, item in page.Items do
		if item.Kind ~= "Tag" then
			local start = at + MissionsMotion.start(O.CardSlide, item.Index)
			local frac = math.clamp(item.Shown.Progress / math.max(item.Shown.Target, 1e-6), 0, 1)
			aset(item.Fill, 0)
			aset(item.N, 0)
			ato(item.Fill, frac, start, O.BarFill, start + (O.BarFill.Delay or 0.08))
			ato(item.N, item.Shown.Progress, start, O.BarFill, start + (O.BarFill.Delay or 0.08))
			aset(item.Stripe, 0)
			if item.State == "claimable" then
				ato(item.Stripe, 1, start, O.Stripe, start + (O.Stripe.Delay or 0.12))
			end
			aset(item.ClaimS, 0)
			aset(item.ClaimA, 1)
			if item.State ~= "open" then
				ato(item.ClaimS, 1, start, O.ClaimPop, start + (O.ClaimPop.Delay or 0.16))
			end
			if SW.ClaimSplat == "Rest" and item.State == "claimable" then
				self:_after(start - self._t + (O.ClaimPop.Delay or 0.16) + 0.04, function()
					self:_inkCall("ClaimLand", item.ClaimBtn, 4)
				end)
			end
		end
	end
	-- the other page sits at rest under its cover
	for name, other in self._pages do
		if name ~= self._tab then
			for _, card in other.Cards do
				local frac = math.clamp(card.Shown.Progress / math.max(card.Shown.Target, 1e-6), 0, 1)
				aset(card.Fill, frac)
				aset(card.N, card.Shown.Progress)
			end
		end
	end
	-- the ring sweeps 0 -> its value
	aset(self._ring.A, 0)
	ato(self._ring.A, self._ring.Target, at, O.RingSweep, at + (O.RingSweep.Delay or 0.14))
	-- I1: the panel flash, then both selected-tab splats land (MissionsInk lands them at +0.12)
	self:_after(at - self._t, function()
		self:_inkCall("OpenFlash", self.P.RewardPanel, { Splats = { self.P.DailySplat, self.P.TabSplat } })
	end)
	self:_wakeFor(at - self._t + MissionsMotion.openEnd(n) + 0.3)
end

function Binder._stepTimers(self: any, t: number)
	local view = self._view
	local resetsAt = if type(view) == "table" and type(view.ResetsAt) == "number" then view.ResetsAt else nil
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the time string only when its whole second changes (timeLeft
	-- reads the floored seconds: the same second gives the same text)
	local text = ""
	if resetsAt ~= nil then
		local left = resetsAt - self:_serverNow()
		local whole = if left == left and left > 0 then math.floor(left) else 0
		if whole ~= self._leftWhole then
			self._leftText = MissionsLayout.timeLeft(whole)
			self._leftWhole = whole
		end
		text = self._leftText
	end
	for _, timer in self._timers do
		local label = timer.Label :: TextLabel?
		if label == nil then
			continue
		end
		if timer.Text == "" then
			timer.Text = text
			timer.To = text
			label.Text = text
		elseif text ~= timer.To then
			-- M7: the old text slides up and out, the new one in from below
			timer.To = text
			timer.RollAt = t
			if timer.Next ~= nil then
				(timer.Next :: TextLabel).Text = text
			end
			self:_wakeFor(T.Timer.Time + 0.1)
		end
		if timer.Base == nil then
			timer.Base = label.Position
		end
		local rolling = t - timer.RollAt < T.Timer.Time
		if rolling then
			-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the roll's curve and label height only while it rolls
			local roll = ease(T.Timer, (t - timer.RollAt) / T.Timer.Time)
			local h = label.Size.Y.Scale
			label.Position = timer.Base - UDim2.fromScale(0, h * roll)
			label.TextTransparency = roll
			local nx = timer.Next :: TextLabel?
			if nx ~= nil then
				nx.Visible = true
				nx.Position = timer.Base + UDim2.fromScale(0, h * (1 - roll))
				nx.TextTransparency = 1 - roll
			end
		elseif timer.Text ~= timer.To or label.Position ~= timer.Base then
			timer.Text = timer.To
			label.Text = timer.To
			label.Position = timer.Base
			label.TextTransparency = 0
			if timer.Next ~= nil then
				(timer.Next :: TextLabel).Visible = false
			end
		end
	end
end

-- every pose at time t (force: write even unchanged values; the open / close and the wipe's cover)
function Binder._render(self: any, t: number, force: boolean)
	local P = self.P
	local layout = self._layout
	local phase = self._phase
	local openAge = if self._openAt == math.huge then -1 else t - self._openAt
	local closing = phase == "closing"
	local closeAge = if closing then t - self._closeAt else -1
	local folds = self._closeFolds or 0
	-- the close's screen fade + x0.985 (after the folds)
	local CS = T.Close.Screen
	local screenOut = if closing then MissionsMotion.at(CS, closeAge - (T.Close.CardFold.Stagger or 0.02) * folds) else 0
	local bgOut = if closing then MissionsMotion.at(T.Close.Background, closeAge - (T.Close.CardFold.Stagger or 0.02) * folds) else 0
	local all = 1 - screenOut
	local fit = P.Fit :: UIScale?
	if fit ~= nil and layout ~= nil then
		local s = self:_fitBase() * (1 - (1 - (CS.To or 0.985)) * screenOut)
		if force or fit.Scale ~= s then
			fit.Scale = s
		end
	end
	-- the background + corner splats arrive with the wipe (under its cover) and go with the close
	local bgA = 1 - bgOut
	fadeTo(self._bgFade, bgA, force)
	for _, f in self._splatFades do
		fadeTo(f, if SW.CornerSplats == false then 0 else bgA, force)
	end
	-- the layer parts (M1 entrances)
	for _, p in self._parts do
		local spec = p.Spec or {}
		local dx, dy, s, a = 0, 0, 1, 1
		local index = spec.Index or 1
		if spec.Fade ~= nil then
			a = if openAge < 0 then 0 else MissionsMotion.at(spec.Fade, openAge, index)
		end
		if spec.Slide ~= nil then
			local k = if openAge < 0 then 0 else MissionsMotion.at(spec.Slide, openAge, index)
			local off = (spec.Slide.From or 0) * (1 - k)
			if spec.Axis == "X" then
				dx = off
			else
				dy = off
			end
		end
		if spec.Scale ~= nil then
			local from = spec.Scale.From or 0.8
			if openAge < 0 then
				s = from
			else
				local start = MissionsMotion.start(spec.Scale, index)
				local u = (openAge - start) / spec.Scale.Time
				s = if u <= 0 then from elseif u >= 1 then 1 else from + (1 - from) * ease(spec.Scale, u)
			end
		end
		if p.Name == "Pill" then
			s *= 1 + ((self._pill.PopSpec.Peak or 1.14) - 1) * bump(self._pill.PopSpec, t - self._pill.PopAt)
		elseif p.Name == "Tag" then
			s *= 1 + ((self._tag.PopSpec.Peak or 1.12) - 1) * bump(self._tag.PopSpec, t - self._tag.PopAt)
			local tag = p.Obj :: GuiObject
			local visible = self._tag.Count > 0
			if tag.Visible ~= visible then
				tag.Visible = visible
			end
		end
		writePart(p, dx, dy, s, a * all, force)
	end
	-- the ring's sweep (two halves; the gradient's hard step turns with the value)
	local ringV = aval(self._ring.A, t)
	local gr = self._ring.Grads
	if gr.ArcRight ~= nil then
		local r = 360 * math.clamp(ringV, 0, 0.5)
		if force or gr.ArcRight.Rotation ~= r then
			gr.ArcRight.Rotation = r
		end
	end
	if gr.ArcLeft ~= nil then
		local r = 180 + 360 * math.clamp(ringV - 0.5, 0, 0.5)
		if force or gr.ArcLeft.Rotation ~= r then
			gr.ArcLeft.Rotation = r
		end
	end
	-- the selected-tab splats show from I1's landing (+0.12) on
	local splatsOn = SW.CornerSplats ~= false and openAge >= (T.Open.TabSplats.Delay or 0.12) and (not closing or bgOut < 1)
	for _, key in { "DailySplat", "TabSplat" } do
		local g = asGui(P[key])
		if g ~= nil and g.Visible ~= splatsOn then
			g.Visible = splatsOn
		end
	end
	-- textures (D14)
	if SW.Textures == false then
		for _, key in { "DailyTexture", "RewardsTexture", "ChallengesTexture" } do
			local g = asGui(P[key])
			if g ~= nil then
				g.Visible = false
			end
		end
	end
	-- buttons: entrance, hover (+5 %, glow), press squash, pops, shakes
	for name, b in self._btns do
		self:_renderButton(b, t, openAge, all, force)
	end
	-- the sub tabs' looks (M2 cross-fade) and the RESET SURE? look
	for name, art in self._tabArt do
		local v = aval(art.A, t)
		local b = self._btns[name]
		local base = if b ~= nil then b.A else all
		fadeTo(art.On, v * base, force)
		fadeTo(art.Off, (1 - v) * base, force)
		fadeTo(art.Tex, v * base, force)
		local label = P[name .. "Label"]
		if label ~= nil and label:IsA("TextLabel") then
			local c = lerpColor(C.TabGrey, Color3.new(1, 1, 1), v)
			if force or (label :: TextLabel).TextColor3 ~= c then
				(label :: TextLabel).TextColor3 = c
			end
			-- the closed look's label sits 3 px lower (the import's REWARDS): it rises as the tab opens (board layout)
			local ly = self._labelY
			if ly ~= nil and layout ~= nil and layout.Board then
				local lg = label :: GuiObject
				local p = lg.Position
				local y = ly.Closed + (ly.Open - ly.Closed) * v
				if force or math.abs(p.Y.Scale - y) > 1e-7 then
					lg.Position = UDim2.new(p.X.Scale, p.X.Offset, y, p.Y.Offset)
				end
			end
		end
		-- the open look's glow (the import's closed tab has none); the hover brightens it (M4)
		if b ~= nil and b.Glow ~= nil then
			local hover = aval(b.Hover, t)
			local g = b.GlowBase - ((T.Hover.GlowFrom or 0.61) - (T.Hover.GlowTo or 0.21)) * hover
			local gv = math.clamp(1 - (1 - g) * base * v, 0, 1)
			local glow = b.Glow :: any
			if force or glow.ImageTransparency ~= gv then
				glow.ImageTransparency = gv
			end
		end
	end
	local sure = aval(self._sure.A, t)
	local rb = self._btns.Reset
	local rbA = if rb ~= nil then rb.A else all
	local dim = aval(self._resetState.Dim, t)
	local dimK = 1 - (1 - (T.Reset.Dim.Alpha or 0.55)) * dim
	local sureObj = asGui(P.ResetSure)
	if sureObj ~= nil then
		local visible = sure > 0.001
		if sureObj.Visible ~= visible then
			sureObj.Visible = visible
		end
	end
	fadeTo(self._sure.F, sure * rbA * dimK, force)
	fadeTo(self._sure.Art, (1 - sure) * rbA * dimK, force)
	fadeTo(self._sure.Label, (1 - sure) * rbA * dimK, force)
	if rb ~= nil and rb.Fade ~= nil then
		-- the rest of RESET (its timer pill) dims with it
		fadeTo(rb.Fade, rbA * dimK, force)
	end
	-- counters (E7): count-up + bump
	for key, c in self._counters do
		local v = aval(c.Shown, t)
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the count's text only when its shown value changes
		if v ~= c.FmtV then
			c.FmtText = MissionsLayout.fmt(v)
			c.FmtV = v
		end
		local text = c.FmtText
		if text ~= c.Text then
			c.Text = text
			setText(c.Amount, text)
		end
		local q = bump(T.Claim.Count, t - c.BumpAt)
		if c.Icon ~= nil and c.IconSize ~= nil then
			local s = 1 + ((T.Claim.IconBump.Peak or 1.18) - 1) * q
			c.Icon.Size = scaleSize(c.IconSize, s, s)
		end
		if c.Amount ~= nil and c.AmountSize ~= nil then
			local s = 1 + ((T.Claim.NumberBump.Peak or 1.08) - 1) * q
			local amount = c.Amount :: GuiObject
			amount.Size = scaleSize(c.AmountSize, s, s)
		end
	end
	-- the lists
	self:_renderLists(t, openAge, closeAge, folds, all, force)
	self:_stepFlights(t)
	self:_stepSoon(t)
	self:_renderFocus(t, all)
	-- glyphs belong to the screen
	for _, g in self._glyphs do
		local f = g.Frame :: GuiObject
		local want = layout ~= nil and layout.Device.Pad and openAge >= 0 and all > 0.01
		if f.Visible ~= want then
			f.Visible = want
		end
	end
end

function Binder._renderButton(self: any, b: any, t: number, openAge: number, all: number, force: boolean)
	local spec = b.Spec or {}
	local index = spec.Index or 1
	local dx, dy, a = 0, 0, 1
	if spec.Fade ~= nil then
		a = if openAge < 0 then 0 else MissionsMotion.at(spec.Fade, openAge, index)
	end
	if spec.Slide ~= nil then
		local k = if openAge < 0 then 0 else MissionsMotion.at(spec.Slide, openAge, index)
		local off = (spec.Slide.From or 0) * (1 - k)
		if spec.Axis == "X" then
			dx = off
		else
			dy = off
		end
	end
	local hover = aval(b.Hover, t)
	local s = (1 + ((T.Hover.Peak or 1.05) - 1) * hover) * MissionsMotion.press(t - b.PressAt)
	if b.PopSpec ~= nil then
		s *= 1 + ((b.PopSpec.Peak or 1.08) - 1) * bump(b.PopSpec, t - b.PopAt)
	end
	if b.ShakeSpec ~= nil then
		dx += MissionsMotion.shake(b.ShakeSpec, t - b.ShakeAt)
	end
	if b.Name == "Reset" then
		-- its fader dims with RESET (see _render); only the pose here
		if force or dx ~= b.DX or dy ~= b.DY then
			b.Obj.Position = b.Pos + UDim2.fromScale(dx * b.PxX, dy * b.PxY)
			b.DX, b.DY = dx, dy
		end
		if force or s ~= b.S then
			b.Obj.Size = scaleSize(b.Size, s, s)
			b.S = s
		end
		b.A = a * all
	else
		writePart(b, dx, dy, s, a * all, force)
	end
	-- M4: the glow brightens 0.61 -> 0.21 with the hover (after the fader, which leaves Glow alone; a tab's glow is
	-- drawn with its open / closed look in _render)
	if b.Glow ~= nil and (self._tabArt == nil or self._tabArt[b.Name] == nil) then
		local g = b.GlowBase - ((T.Hover.GlowFrom or 0.61) - (T.Hover.GlowTo or 0.21)) * hover
		local glow = b.Glow :: any
		local v = math.clamp(g + (1 - g) * (1 - a * all), 0, 1)
		if force or glow.ImageTransparency ~= v then
			glow.ImageTransparency = v
		end
	end
end

function Binder._renderLists(self: any, t: number, openAge: number, closeAge: number, folds: number, all: number, force: boolean)
	local P = self.P
	local closing = self._phase == "closing"
	for name, page in self._pages do
		local scroller = page.Scroller :: GuiObject?
		-- the old page goes at once (M2: 0.08 Linear)
		local pageA = 1
		if page.LeaveAt ~= math.huge then
			local u = (t - page.LeaveAt) / T.Tab.OldList.Time
			if u >= 1 then
				page.Visible = false
				page.LeaveAt = math.huge
				if scroller ~= nil then
					scroller.Visible = false
				end
				continue
			end
			pageA = 1 - math.clamp(u, 0, 1)
		end
		if not page.Visible then
			continue
		end
		if scroller ~= nil and not scroller.Visible then
			scroller.Visible = true
		end
		-- eased scrolling the pad / code started (touch and the wheel scroll natively)
		if page.Driving and scroller ~= nil and scroller:IsA("ScrollingFrame") then
			local y = aval(page.Scroll, t)
			local k = self:_pxPerDesign()
			local sf = scroller :: ScrollingFrame
			sf.CanvasPosition = Vector2.new(0, y * k)
			if t >= aend(page.Scroll) then
				page.Driving = false
			end
		end
		local n = #page.Items
		for i, item in page.Items do
			local frame = item.Frame :: GuiObject?
			if frame == nil or item.Part == nil then
				continue
			end
			-- entrance: M1 (Open) or M2 (Tab), as the page's mode says
			local enterA, dy = 1, 0
			if page.EnterMode == "Open" then
				local age = if openAge < 0 then -1 else openAge
				enterA = if age < 0 then 0 else MissionsMotion.at(T.Open.CardFade, age, i)
				dy = (T.Open.CardSlide.From or -14) * (1 - (if age < 0 then 0 else MissionsMotion.at(T.Open.CardSlide, age, i)))
			elseif page.EnterMode == "Tab" then
				local age = t - page.EnterAt
				enterA = MissionsMotion.at(T.Tab.CardFade, age, i)
				dy = (T.Tab.CardSlide.From or -14) * (1 - MissionsMotion.at(T.Tab.CardSlide, age, i))
			end
			-- M9: fold bottom-first (20 ms apart), then the screen fades
			if closing then
				local k = n - i -- 0 = the last item
				local u = MissionsMotion.at(T.Close.CardFold, closeAge - (T.Close.CardFold.Stagger or 0.02) * k)
				enterA *= 1 - u
				dy += (T.Close.CardFold.To or -10) * u
			end
			local a = enterA * pageA * all
			local part = item.Part :: Part
			if item.Kind == "Tag" then
				writePart(part, 0, dy, 1, a, force)
				continue
			end
			self:_renderCard(item, t, a, dy, force)
		end
		-- soft edges where rows hide (E8)
		if name == self._tab then
			local now = self:_scrollNow(page)
			local top = page.ScrollMax > 0.5 and now > 1
			local bottom = page.ScrollMax > 0.5 and now < page.ScrollMax - 1
			if P.EdgeTop ~= nil and P.EdgeTop.Visible ~= top then
				P.EdgeTop.Visible = top
			end
			if P.EdgeBottom ~= nil and P.EdgeBottom.Visible ~= bottom then
				P.EdgeBottom.Visible = bottom
			end
		end
	end
end

function Binder._renderCard(self: any, card: any, t: number, a: number, dy: number, force: boolean)
	local frame = card.Frame :: GuiObject
	local part = card.Part :: Part
	-- RESET flip (M5): ScaleY 1 -> 0 (0.09 Quad In), the new line, 0 -> 1 (0.16 Back Out)
	local flipS = 1
	local f = card.Flip
	if f ~= nil then
		local outT = T.Reset.FlipOut.Time
		if f.InAt == nil then
			local u = (t - f.OutAt) / outT
			flipS = 1 - ease(T.Reset.FlipOut, u)
			local closed = t >= f.OutAt + outT
			if closed and (f.Ready or t - f.OutAt > Missions.FlipWait) then
				f.InAt = math.max(t, f.OutAt + outT)
				local pending = card.Pending
				card.Pending = nil
				if pending ~= nil then
					local was = self._phase
					self:_showCard(card, pending.Title, pending.Target, pending.Progress, pending.State, false)
					self._phase = was
				end
				self:_inkCall("Dot", card.Title, C.Green, T.Reset.Dot)
			end
		else
			local u = (t - f.InAt) / T.Reset.FlipIn.Time
			if u >= 1 then
				card.Flip = nil
				flipS = 1
			else
				flipS = math.max(0, ease(T.Reset.FlipIn, u))
			end
		end
	end
	-- the card's pose: entrance offset, flip
	local dx = 0
	if force or dx ~= part.DX or dy ~= part.DY then
		frame.Position = part.Pos + UDim2.fromScale(dx * part.PxX, dy * part.PxY)
		part.DX, part.DY = dx, dy
	end
	if force or flipS ~= part.S then
		frame.Size = scaleSize(part.Size, 1, flipS)
		part.S = flipS
	end
	-- hover tint (#282828 -> #343434)
	local hv = aval(card.HoverA, t)
	if card.LastHover ~= hv or force then
		card.LastHover = hv
		for _, tint in card.Tints do
			local base = tint.B :: Color3
			local hi = if base == C.Card then C.CardHover else base:Lerp(Color3.new(1, 1, 1), 0.047)
			local inst: any = tint.I
			inst[tint.P] = base:Lerp(hi, hv)
		end
		if card.Veil ~= nil then
			card.Veil.BackgroundTransparency = 1 - 0.056 * hv
		end
	end
	-- bar, count (they count together), chips (open -> ready), the ready stripe
	local frac = math.clamp(aval(card.Fill, t), 0, 1)
	local fill = card.FillObj :: GuiObject?
	local rest = card.FillRest
	if fill ~= nil and rest ~= nil then
		local minFrac = if frac > 0 then 10 / math.max(card.BarW or 575, 1) else 0
		local w = math.max(minFrac, frac)
		local s = rest.Size
		local pos = rest.Position
		-- the fill grows from the bar's left end (its rest box spans the bar)
		local left = pos.X.Scale - s.X.Scale / 2
		local want = UDim2.new(s.X.Scale * w, s.X.Offset * w, s.Y.Scale, s.Y.Offset)
		if force or fill.Size ~= want then
			fill.Size = want
			fill.Position = UDim2.new(left + s.X.Scale * w / 2, pos.X.Offset, pos.Y.Scale, pos.Y.Offset)
		end
		local visible = w > 0
		if fill.Visible ~= visible then
			fill.Visible = visible
		end
	end
	local nShown = math.floor(aval(card.N, t) + 0.5)
	local countTarget = card.Shown.Target or 1
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) "n/target" only when either number changes
	if nShown ~= card.FmtN or countTarget ~= card.FmtTarget then
		card.FmtCount = MissionsLayout.fmt(nShown) .. "/" .. MissionsLayout.fmt(countTarget)
		card.FmtN = nShown
		card.FmtTarget = countTarget
	end
	local countText = card.FmtCount
	if card.CountText ~= countText then
		card.CountText = countText
		setText(card.Count, countText)
	end
	local chipK = aval(card.Chip, t)
	for _, chip in card.Chips do
		local want = (chip.OpenPos :: UDim2):Lerp(chip.ReadyPos, chipK)
		if force or chip.Frame.Position ~= want then
			chip.Frame.Position = want
		end
	end
	local stripe = card.StripeObj :: GuiObject?
	local sr = card.StripeRest
	if stripe ~= nil and sr ~= nil then
		local k = math.clamp(aval(card.Stripe, t), 0, 1)
		local z = sr.Size
		local top = sr.Position.Y.Scale - z.Y.Scale / 2
		local want = UDim2.new(z.X.Scale, z.X.Offset, z.Y.Scale * k, z.Y.Offset * k)
		if force or stripe.Size ~= want then
			stripe.Size = want
			stripe.Position = UDim2.new(sr.Position.X.Scale, sr.Position.X.Offset, top + z.Y.Scale * k / 2, sr.Position.Y.Offset)
		end
		local visible = k > 0.001
		if stripe.Visible ~= visible then
			stripe.Visible = visible
		end
	end
	-- faders: the chrome with the entrance; the body dims when claimed (D17)
	local dim = aval(card.Dim, t)
	local bodyK = 1 - (1 - (T.Claim.Dim.Alpha or 0.55)) * dim
	fadeTo(card.Chrome, a, force)
	fadeTo(card.Body, a * bodyK, force)
	-- CLAIM: hidden until done (D25), pops up (M11 / open / tab), CLAIMED cross-fade (M6)
	local claim = card.ClaimBtn :: GuiObject?
	if claim ~= nil then
		local cs = aval(card.ClaimS, t)
		local visible = cs > 0.001 and card.State ~= "open" or (card.State ~= "open" and t < aend(card.ClaimS))
		if card.State == "open" and cs <= 0.001 then
			visible = false
		end
		if claim.Visible ~= visible then
			claim.Visible = visible
			self:_relinkSoon()
		end
		local done = math.clamp(aval(card.Done, t), 0, 1)
		local ca = math.clamp(aval(card.ClaimA, t), 0, 1)
		local base = a * bodyK * ca
		fadeTo(card.ClaimLive, base * (1 - done), force)
		fadeTo(card.ClaimDone, base * done, force)
		local claimed = card.ClaimedObj :: GuiObject?
		if claimed ~= nil then
			local cv = done > 0.001
			if claimed.Visible ~= cv then
				claimed.Visible = cv
			end
		end
		local b = card.Btn
		if b ~= nil then
			local hover = aval(b.Hover, t)
			local s = cs * (1 + ((T.Hover.Peak or 1.05) - 1) * hover) * MissionsMotion.press(t - b.PressAt)
			-- a refused claim: CLAIM shakes (nothing is paid)
			local cdx = MissionsMotion.shake(card.ShakeSpec, t - card.ShakeAt)
			if force or s ~= b.S then
				claim.Size = scaleSize(b.Size, s, s)
				b.S = s
			end
			if force or cdx ~= b.DX then
				claim.Position = b.Pos + UDim2.fromScale(cdx * b.PxX, 0)
				b.DX = cdx
			end
			if b.Glow ~= nil then
				local g = b.GlowBase - ((T.Hover.GlowFrom or 0.61) - (T.Hover.GlowTo or 0.21)) * hover
				local glow = b.Glow :: any
				local v = math.clamp(g + (1 - g) * (1 - base * (1 - done)), 0, 1)
				if force or glow.ImageTransparency ~= v then
					glow.ImageTransparency = v
				end
			end
		end
	end
end

function Binder._relinkSoon(self: any)
	if not self._relinkQueued then
		self._relinkQueued = true
		self:_after(0, function()
			self._relinkQueued = false
			self:_relink()
		end)
	end
end

-- the focus box of a GuiObject in board px (live values when laid out)
function Binder._focusBox(self: any, obj: GuiObject?): Box?
	if obj == nil then
		return nil
	end
	local board = self.Board :: GuiObject
	local bs = board.AbsoluteSize
	if bs.X > 1 and obj.AbsoluteSize.X > 0 then
		local k = bs.X / self._canvas.X
		local p = (obj.AbsolutePosition - board.AbsolutePosition) / k
		local s = obj.AbsoluteSize / k
		return box(p.X, p.Y, s.X, s.Y)
	end
	return self:_boxOf(obj)
end

-- E9: the pad's ring glides to the focused thing (0.12 s Cubic Out)
function Binder._renderFocus(self: any, t: number, all: number)
	local P = self.P
	local ring = asGui(P.FocusRing)
	if ring == nil then
		return
	end
	local layout = self._layout
	local obj = self._focus.Object :: GuiObject?
	local pad = layout ~= nil and layout.Device.Pad
	if not pad or obj == nil or not obj.Visible or self._phase == "waiting" then
		if ring.Visible then
			ring.Visible = false
		end
		return
	end
	local target = self:_focusBox(obj)
	if target == nil then
		ring.Visible = false
		return
	end
	local from = self._focus.From or target
	local u = ease(T.Focus, (t - self._focus.At) / T.Focus.Time)
	local x = from.X + (target.X - from.X) * u
	local y = from.Y + (target.Y - from.Y) * u
	local w = from.W + (target.W - from.W) * u
	local h = from.H + (target.H - from.H) * u
	local pad_ = T.Focus.Pad or 8
	place(ring, box(x - pad_, y - pad_, w + 2 * pad_, h + 2 * pad_), box(0, 0, self._canvas.X, self._canvas.Y))
	ring.Visible = all > 0.01
	local stroke = P.FocusStroke :: UIStroke?
	if stroke ~= nil then
		stroke.Transparency = 1 - all
	end
	if P.FocusGlow ~= nil then
		(P.FocusGlow :: UIStroke).Transparency = 1 - 0.45 * all
	end
end

------------------------------------------------------------------------------------------------
-- Previews / specs
------------------------------------------------------------------------------------------------

function Binder.SetDevice(self: any, kind: string?, size: Vector2?)
	self._override = kind
	self._sizeOverride = size
	self:_relayout(false)
	if self._shown then
		self:_render(self._t, true)
	end
end

function Binder.Hover(self: any, path: string, on: boolean)
	local name = ALIAS[path] or path
	self:_hoverButton(name, on, "Mouse")
end

function Binder.Select(self: any, path: string?)
	if path == nil then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
		self:_onSelection()
		return
	end
	local name = ALIAS[path] or path
	local obj: GuiObject? = nil
	if string.sub(name, 1, 5) == "Card." then
		local card = self._byKey[string.sub(name, 6)]
		obj = if card ~= nil then self:_targetOf(card) else nil
	elseif string.sub(name, 1, 6) == "Claim." then
		local card = self:_claimCard(name)
		obj = if card ~= nil then card.ClaimBtn else nil
	else
		local b = self._btns[name]
		obj = if b ~= nil then b.Button else nil
	end
	if obj ~= nil then
		local ok = pcall(function()
			GuiService.SelectedObject = obj
		end)
		if not ok or GuiService.SelectedObject ~= obj then
			-- Edit / specs: no engine selection; drive the focus directly
			local prev = self._focus.Object
			self._focus.From = self:_focusBox(prev)
			self._focus.At = self._t
			self._focus.Object = obj
			local card = self:_cardOf(obj)
			if card ~= nil then
				self._lastCard = obj
				card.Sel = true
				ato(card.HoverA, 1, self._t, T.CardHover)
				if card.ClaimBtn == obj then
					self:_hoverButton(card.BtnName, true, "Pad")
				end
				self:_scrollIntoView(card)
			end
			self:_wakeFor(0.4)
		else
			self:_onSelection()
		end
	end
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self.P
	local layout = self._layout
	local pages = {}
	for name, page in self._pages do
		local items = {}
		for _, item in page.Items do
			if item.Kind == "Tag" then
				local label = if item.Frame ~= nil then pick(item.Frame, "Label") else nil
				table.insert(items, { Kind = "Tag", Key = item.Key, Text = if label ~= nil then (label :: any).Text else nil,
					Alpha = if item.Part ~= nil then item.Part.A else nil, DY = if item.Part ~= nil then item.Part.DY else nil })
			else
				local chips = {}
				for _, chip in item.Chips do
					table.insert(chips, { Kind = chip.Kind, Amount = chip.Amt, Visible = (chip.Frame :: GuiObject).Visible, Text = if chip.Amount ~= nil then (chip.Amount :: any).Text else nil })
				end
				local claim = item.ClaimBtn :: GuiObject?
				table.insert(items, {
					Kind = item.Kind,
					Slot = item.Slot,
					Key = item.Key,
					State = item.State,
					Title = if item.Title ~= nil then (item.Title :: any).Text else nil,
					Count = item.CountText,
					Fill = aval(item.Fill, self._t),
					Chip = aval(item.Chip, self._t),
					Stripe = aval(item.Stripe, self._t),
					Dim = aval(item.Dim, self._t),
					Flip = if item.Flip ~= nil then (if item.Flip.InAt == nil then "Out" else "In") else nil,
					FlipScale = if item.Part ~= nil then item.Part.S else 1,
					Claiming = item.Claiming ~= nil,
					Hover = aval(item.HoverA, self._t),
					Chips = chips,
					Word = if item.Word ~= nil then (item.Word :: any).Text else nil,
					Claim = if claim ~= nil then {
						Visible = claim.Visible,
						Scale = aval(item.ClaimS, self._t),
						Done = aval(item.Done, self._t),
						Selectable = claim.Selectable,
						Claimed = if item.ClaimedObj ~= nil then (item.ClaimedObj :: GuiObject).Visible else nil,
					} else nil,
					Visible = if item.Frame ~= nil then (item.Frame :: GuiObject).Visible else false,
					Y = item.Y,
					Alpha = if item.Chrome ~= nil then item.Chrome.A else nil,
					BodyAlpha = if item.Body ~= nil then item.Body.A else nil,
					DY = if item.Part ~= nil then item.Part.DY else nil,
				})
			end
		end
		pages[name] = {
			Visible = page.Visible,
			EnterMode = page.EnterMode,
			Items = items,
			ScrollMax = page.ScrollMax,
			Scrolls = page.ScrollMax > 0.5,
			ContentH = page.ContentH,
		}
	end
	local counters = {}
	for key, c in self._counters or {} do
		counters[key] = { Text = c.Text, Shown = aval(c.Shown, self._t), Target = c.Target, Pending = c.Pending }
	end
	local timers = {}
	for key, timer in self._timers or {} do
		timers[key] = { Text = timer.To, Rolling = self._t - timer.RollAt < T.Timer.Time }
	end
	local btns = {}
	for name, b in self._btns do
		btns[name] = { Scale = b.S, Hover = aval(b.Hover, self._t), Alpha = b.A, DX = b.DX, DY = b.DY, Visible = (b.Button :: GuiObject).Visible }
	end
	local ink: any = nil
	if self._ink ~= nil and type(self._ink.Inspect) == "function" then
		self:_inkCatchUp() -- (2026-11-13, round 4 perf, audit client_ui_meta#13) its clock as if it had stepped every frame
		local ok, v = pcall(self._ink.Inspect, self._ink)
		ink = if ok then v else nil
	end
	local glyphs = {}
	for _, g in self._glyphs do
		glyphs[g.Name] = (g.Frame :: GuiObject).Visible
	end
	local parts = {}
	for _, p in self._parts or {} do
		parts[p.Name] = { DX = p.DX, DY = p.DY, Scale = p.S, Alpha = p.A }
	end
	local soon = {}
	for key, s in self._soon do
		soon[key] = (s.Frame :: GuiObject).Visible
	end
	local focus = self._focus.Object :: GuiObject?
	return {
		Design = Missions.Design,
		Shown = self._shown,
		Phase = self._phase,
		Clock = self._t,
		OpenAt = if self._openAt == math.huge then nil else self._openAt,
		Tab = self._tab,
		Device = if layout ~= nil then layout.Device.Name else nil,
		Pad = if layout ~= nil then layout.Device.Pad else nil,
		Touch = if layout ~= nil then layout.Device.Touch else nil,
		Layout = if layout ~= nil then { Board = layout.Board, Canvas = layout.Canvas, Scale = layout.Scale, Safe = layout.Device.Safe, Ext = layout.Ext, ExtY = layout.ExtY, PinL = layout.PinL, PinR = layout.PinR } else nil,
		Fit = if P.Fit ~= nil then (P.Fit :: UIScale).Scale else nil,
		Aspect = if P.Aspect ~= nil then (P.Aspect :: UIAspectRatioConstraint).AspectRatio else nil,
		Ring = aval(self._ring.A, self._t),
		RingTarget = self._ring.Target,
		Pill = self._pill.Text,
		Tag = { Text = self._tag.Text, Count = self._tag.Count, Visible = if P.ClaimableTag ~= nil then (P.ClaimableTag :: GuiObject).Visible else nil },
		Next = if P.NextName ~= nil then (P.NextName :: any).Text else nil,
		Timers = timers,
		Reset = {
			Armed = self._t <= self._resetState.ArmedUntil,
			Sure = aval(self._sure.A, self._t),
			Used = self._resetState.Used,
			Dim = aval(self._resetState.Dim, self._t),
			Sending = self._resetState.Sending,
		},
		Counters = counters,
		Buttons = btns,
		Parts = parts,
		Pages = pages,
		Flights = #self._flights,
		Soon = soon,
		Focus = if focus ~= nil then focus.Name else nil,
		FocusRing = if P.FocusRing ~= nil then (P.FocusRing :: GuiObject).Visible else nil,
		Glyphs = glyphs,
		Default = (function(): string?
			local d = self:GetDefault()
			return if d ~= nil then d.Name else nil
		end)(),
		Ink = ink,
		InkLoaded = self._ink ~= nil,
		Sounds = table.clone(self._sounds),
		Presses = table.clone(self._presses),
		Missing = table.clone(self._missing),
		Warnings = self._warnings,
		PadBound = self._padBound,
	}
end

function Binder.Destroy(self: any)
	self._shown = false
	self:_bindPad(false)
	for _, c in self._conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self._conns)
	if self._ink ~= nil then
		pcall(self._ink.Destroy, self._ink)
		self._ink = nil
	end
	-- the template's own parts back as authored
	pcall(function()
		self:_restAll()
	end)
	for inst in self._rest do
		if inst.Parent ~= nil then
			self:_restore(inst)
		end
	end
	for _, lock in self._locks or {} do
		pcall(function()
			lock.C.Parent = lock.Parent
		end)
	end
	for i = #self._runtime, 1, -1 do
		local inst = self._runtime[i]
		pcall(function()
			inst:Destroy()
		end)
	end
	table.clear(self._runtime)
	-- the import's sample rows come back
	for _, page in self._pages do
		if page.Scroller ~= nil then
			for _, child in page.Scroller:GetChildren() do
				local r = self._rest[child]
				if r ~= nil and child:IsA("GuiObject") then
					child.Visible = r.Visible
				end
			end
		end
	end
end

return table.freeze(Missions)
