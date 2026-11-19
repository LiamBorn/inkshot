--!strict
--[[
	GameplayNew (2026-10-14; plan reference/gameplay_new/PLAN.md, build record reference/gameplay_new_live/CHANGES.md) —
	the binder of the user's Figma GameplayNew HUD (Splatoon UI › Gameplay HUD, 753:492) parts on the match HUD.
	GameplayScreen keeps everything else on the same ScreenGui (kill feed, crosshair + ink gauge, minimap card, banners,
	toast, the goal line Top.GoalLabel, the Lobby row Controls.LobbyKey, the KeyBar / Controls rows' presence poses and
	their device / open-map visibility). MatchHud binds this module only when the GameplayHUDScreen template has the
	attribute Layout = "GameplayNew"; the parked template (StarterGui.UI.Drafts.GameplayHUDScreen_PreGameplayNew) has
	none of these parts, so swapping it back is the rollback (no code change).

	Parts (under the clone's Screen):
	  Top.Score       Pill, AllyScore (the viewer's team, left), Dash, EnemyScore, Label "Score"
	  Top.Clock       Icon, Time (m:ss; yellow under 1:00, red in the last 10 s, each of them stamps), Tag.Label
	  Top.GameInfo    Mode (short mode name: TDM, CTF, TURF…), Size ("5v5": players per team)
	  Top.Ally1-5 / Top.Enemy1-5   each team's top 5 by kills (KillBarModel per team; the viewer always shows, in slot 5
	                  with the real rank when lower), #1 next to the score pill: Splat.Ink (white art in the team's ink) +
	                  Splat.Shine, Splat.Drop1-4, Splat.Well.Avatar (headshot) + Well.X, Rank, Kills, HP.Trail / HP.Fill
	  Player          Pfp.Avatar (+ a runtime Flash), Health.Plate, Health.HealthBar.Trail / Fill, Health.HP.Cur / Max,
	                  Health.PlayerName, Health.Critical ("CRITICAL HEALTH!" at <= 30 %, the live HP_LOW)
	  GunSlots.Slot1-4  1-3 = WeaponSlots (Primary, Secondary, Utility), 4 = the loadout's Special: Shape, Render (the gun
	                  model through WeaponIcon, or the special's icon), Badge.Key, FillClip.FillArt (reload rise / special
	                  charge, the slot's own silhouette), Ready, Lock
	  WeaponName      the gun in hand ("Ink AK")
	  KeyBar.BoardBtn / ReloadBtn / MeleeBtn      Keycap.Key + Label (TAB / R / F per device; cooldown sweeps)
	  Controls.EmoteBtn / SettingsBtn / SlideBtn / InspectBtn   Label + Keycap.Key (B / K / C / V per device)
	Every button calls options.Actions (MatchHud wires them to the same functions as the keys).

	  GameplayNew.new(options) -> GameplayNew?   (nil when the screen has no Top.Score: not a GameplayNew template)
	  :Step(frame, info)   frame = GameplayScreen.FrameInfo; info { Visible, MapOpen, BoardOpen }
	  :Reset()   a new source / round: every card and number starts over
	  :Inspect() -> { Design = "GameplayNew", ... }   (specs, DevBridge Inspect)
	  :Destroy()
	Pure helpers (specs): GameplayNew.shortMode, teamSize, healthColor, cardKey, slotRect, sweep
]]

local Players = game:GetService("Players")

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local TimerModel = require(script.Parent.Parent.Parent.ViewModels.TimerModel)
local KeyHints = require(script.Parent.Parent.KeyHints)
local KillBarModel = require(script.Parent.Parent.Models.KillBarModel)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local HudMotion = require(script.Parent.Parent.HudMotion)
local WeaponIcon = require(script.Parent.Parent.WeaponIcon)
local GameplayScreen = require(script.Parent.GameplayScreen) -- pure helpers only (remaining)

local GameplayNew = {}
GameplayNew.__index = GameplayNew

local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local RED = Color3.fromRGB(238, 42, 70)
local PINK = Color3.fromRGB(255, 120, 130)
local CARD_GREY = Color3.fromRGB(118, 116, 132) -- (live R3a) a splatted player's card
local GHOST = Color3.fromRGB(244, 255, 208) -- the hit trail on the cards' bars
local OUTLINE = Color3.fromRGB(10, 7, 18)

GameplayNew.CritAt = 0.3 -- the live HP_LOW: CRITICAL HEALTH!, the HP pulse and the red edges start here
GameplayNew.TrailHold = 0.35 -- s the pale trail holds the lost health (the live Ghost)
GameplayNew.TrailRate = 1.3 -- of the bar per second, catching up
GameplayNew.CardGreyIn = 0.25
GameplayNew.CardGreyOut = 0.3
GameplayNew.IdleTransparency = 0.38 -- the guns not in hand (the live 62 %)
GameplayNew.SelectTime = 0.12 -- s a slot takes to grow / shrink
GameplayNew.EnemyHpWindow = 4 -- (D4) s an enemy card shows its real HP after losing some (the over-head bars' rule)
-- (D10) above 80 % the bar keeps the Figma lime; below it the live warning colours take over
GameplayNew.HealthStops = {
	{ 0, Color3.fromRGB(226, 40, 66) },
	{ 0.2, Color3.fromRGB(244, 78, 52) },
	{ 0.4, Color3.fromRGB(255, 150, 44) },
	{ 0.6, Color3.fromRGB(250, 214, 64) },
	{ 0.8, Color3.fromRGB(174, 238, 34) },
	{ 1, Color3.fromRGB(174, 238, 34) },
}
-- HudMotion's intro keys for the cards: from the score pill outward (HudMotion's CARD_ORDER)
GameplayNew.CardKeys = {
	Ally1 = "Card5", Enemy1 = "Card6", Ally2 = "Card4", Enemy2 = "Card7", Ally3 = "Card3",
	Enemy3 = "Card8", Ally4 = "Card2", Enemy4 = "Card9", Ally5 = "Card1", Enemy5 = "Card10",
}
-- Slot frames: unselected 128 x 115 (top at y 871), selected 128 x 128 (top at y 858), design px under GunSlots
GameplayNew.SlotHeights = { Idle = 115, Held = 128 }
GameplayNew.TouchSlots = UDim2.fromScale(0.5 + 64 / 1920, 0.92) -- (D15) the gun slots' spot on touch, bottom centre
GameplayNew.InfoGap = 0.22 -- the space between the mode and team size, of the text height ("TDM 5v5")

-- (D14) key-cap text for the plan's new actions until InputConfig binds them (KeyHints returns "" for an unbound action)
local KEY_FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
	Emote = { KeyboardMouse = "B", Gamepad = "\u{2193}" },
	Slide = { KeyboardMouse = "C", Gamepad = "LB" },
	Melee = { KeyboardMouse = "F", Gamepad = "R3" },
}
local function keyText(action: string, device: string): string
	local text = KeyHints.text(action, device :: any)
	if text == "" and device ~= "Touch" then
		local row = KEY_FALLBACK[action]
		if row ~= nil then
			return if device == "Gamepad" then row.Gamepad else row.KeyboardMouse
		end
	end
	return text
end

local MODE_SHORT: { [string]: string } = {
	TeamDeathmatch = "TDM",
	TDM = "TDM",
	CaptureTheFlag = "CTF",
	CTF = "CTF",
	TurfWar = "TURF",
	Turf = "TURF",
	SplatZones = "ZONES",
}

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type StepInfo = { Visible: boolean, MapOpen: boolean, BoardOpen: boolean? }
export type Actions = {
	Slot: ((slot: number) -> ())?,
	Special: (() -> ())?,
	Emote: (() -> ())?,
	Settings: (() -> ())?,
	Slide: (() -> ())?,
	Inspect: (() -> ())?,
	Board: (() -> ())?,
	Reload: (() -> ())?,
	Melee: (() -> ())?,
}
export type Cooldowns = {
	Melee: (() -> (number?, number?))?,
	Slide: (() -> (number?, number?))?,
}
export type Options = {
	Gui: ScreenGui,
	Store: any,
	Motion: any?,
	Actions: Actions?,
	Cooldowns: Cooldowns?,
}

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- "TDM" for TeamDeathmatch, else the display name's initials ("Capture The Flag" -> "CTF").
function GameplayNew.shortMode(modeId: string?, displayName: string?): string
	if modeId ~= nil and MODE_SHORT[modeId] then
		return MODE_SHORT[modeId]
	end
	local name = displayName or ""
	local letters = {}
	for word in string.gmatch(name, "%a+") do
		table.insert(letters, string.sub(word, 1, 1))
	end
	local short = string.upper(table.concat(letters))
	return if #short >= 2 then short else string.upper(name)
end

-- "5v5": the players on the viewer's team v the other (left team first).
function GameplayNew.teamSize(left: number, right: number): string
	return string.format("%dv%d", math.max(0, left), math.max(0, right))
end

function GameplayNew.healthColor(fraction: number): Color3
	local stops = GameplayNew.HealthStops
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	for index = 2, #stops do
		local a, b = stops[index - 1], stops[index]
		if f <= b[1] then
			local u = (f - a[1]) / math.max(b[1] - a[1], 1e-6)
			return (a[2] :: Color3):Lerp(b[2] :: Color3, u)
		end
	end
	return stops[#stops][2] :: Color3
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end
local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end
-- The Figma look of a coloured number / bar: light top, the colour, a darker bottom.
local function gradientOf(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, lighten(color, 0.3)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, darken(color, 0.25)),
	})
end

-- The card key HudMotion poses for a card frame name.
function GameplayNew.cardKey(name: string): string
	return GameplayNew.CardKeys[name] or "Card1"
end

-- 0..1: how much of a cooldown is left (remaining / total), 0 when idle.
function GameplayNew.sweep(remaining: number?, total: number?): number
	if remaining == nil or total == nil or total <= 0 or remaining <= 0 then
		return 0
	end
	return math.clamp(remaining / total, 0, 1)
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

type Card = {
	Name: string,
	Team: string, -- "Ally" | "Enemy"
	Frame: GuiObject,
	Key: string,
	Pose: UIScale,
	Home: number,
	Ink: ImageLabel?,
	Drops: { ImageLabel },
	Avatar: ImageLabel?,
	X: TextLabel?,
	WellStroke: UIStroke?,
	Rank: Instance?,
	Kills: Instance?,
	HpFill: GuiObject?,
	HpTrail: GuiObject?,
	-- state
	Id: number?,
	ShownKills: number?,
	KillAt: number,
	Grey: number,
	GreyFrom: number,
	GreyTo: number,
	GreyAt: number,
	XAt: number,
	Alive: boolean?,
	Hp: number,
	Trail: number,
	TrailHoldUntil: number,
	HurtAt: number,
	LastHp: number?,
	DrawKey: string,
}

type Slot = {
	Index: number,
	Frame: GuiObject,
	Button: GuiButton?,
	Render: ImageLabel?,
	Badge: GuiObject?,
	BadgeKey: Instance?,
	FillClip: GuiObject?,
	FillArt: ImageLabel?,
	Ready: GuiObject?,
	Lock: Instance?,
	Idle: { Y: number, H: number },
	Held: { Y: number, H: number },
	Sel: number, -- 0 idle .. 1 held (eased)
	Weapon: string?,
	PunchAt: number,
	Dim: boolean,
}

type Key = {
	Name: string,
	Action: string, -- KeyHints action
	Button: GuiButton,
	Keycap: GuiObject?,
	KeyText: Instance?,
	Label: Instance?,
	Sweep: Frame?,
	Visible: boolean,
}

type Fields = {
	_gui: ScreenGui,
	_root: Instance,
	_store: any,
	_motion: any?,
	_actions: Actions,
	_cooldowns: Cooldowns,
	_connections: { RBXScriptConnection },
	_device: string?,
	_now: number,
	_visible: boolean,
	-- top
	_score: GuiObject?,
	_scorePose: UIScale?,
	_allyScore: TextLabel?,
	_enemyScore: TextLabel?,
	_scoreShown: { number },
	_scoreAt: { number },
	_clock: GuiObject?,
	_clockPose: UIScale?,
	_time: TextLabel?,
	_timeKey: string,
	_timeSec: number?,
	_timeAt: number,
	_tag: Instance?,
	_info: GuiObject?,
	_infoPose: UIScale?,
	_mode: Instance?,
	_size: Instance?,
	_infoKey: string, -- the last GameInfo layout (texts' widths + box width)
	_cards: { Card },
	_modeLabel: GuiObject?,
	-- player
	_player: GuiObject?,
	_playerPose: UIScale?,
	_avatar: ImageLabel?,
	_flash: Frame?,
	_health: GuiObject?,
	_healthHome: UDim2?,
	_fill: GuiObject?,
	_trail: GuiObject?,
	_fillHome: UDim2?,
	_fillLeft: number, -- the bar's left edge (parent scale): the Figma fill / trail are partial, centre-anchored
	_trailLeft: number,
	_cur: TextLabel?,
	_max: Instance?,
	_name: Instance?,
	_critical: GuiObject?,
	_criticalPose: UIScale?,
	_hp: number,
	_hpShown: number,
	_trailShown: number,
	_trailHoldUntil: number,
	_hitAt: number,
	_critAt: number?,
	_avatarId: number?,
	-- slots
	_slotsFrame: GuiObject?,
	_slotsHome: UDim2?,
	_slotsPose: UIScale?,
	_slots: { Slot },
	_held: number?,
	_heldAt: number,
	_weaponName: TextLabel?,
	_weaponPose: UIScale?,
	_weaponText: string,
	_weaponAt: number,
	_specialReady: boolean?,
	_grenadeOk: boolean?,
	-- keys
	_keys: { Key },
	_inspect: { [string]: any },
}

export type GameplayNew = typeof(setmetatable({} :: Fields, GameplayNew))

local function textOf(node: Instance?): TextLabel?
	return Ui.textLabel(node)
end

-- Sets a designer text (a TextLabel, or a Frame { Shadow, Text }) and the shadow copy too.
-- (playtest 2026-10-14) A centre-anchored part's left edge in its parent's scale.
local function leftEdge(part: GuiObject): number
	return part.Position.X.Scale - part.Size.X.Scale * part.AnchorPoint.X
end

-- A bar part `fraction` wide from `left` (the Figma fill is a partial, centre-anchored rect: the size alone moved it).
local function fillTo(part: GuiObject, left: number, fraction: number, home: UDim2)
	part.Size = UDim2.new(fraction, 0, home.Y.Scale, home.Y.Offset)
	local position = part.Position
	part.Position = UDim2.new(left + fraction * part.AnchorPoint.X, 0, position.Y.Scale, position.Y.Offset)
end

-- (playtest 2026-10-14) "CTF" + "10v10" overlapped in GameInfo's two fixed boxes: the pair is laid out from the
-- texts' real widths, centred, InfoGap (of the text height) apart. Label sizes stay, so TextScaled is unchanged.
local function layoutInfo(self: GameplayNew)
	local info, mode, size = self._info, self._mode, self._size
	if info == nil or mode == nil or size == nil or not mode:IsA("TextLabel") or not size:IsA("TextLabel") then
		return
	end
	local width = (info :: GuiObject).AbsoluteSize.X
	local m, s = mode :: TextLabel, size :: TextLabel
	if width <= 0 or m.AbsoluteSize.X <= 0 or s.AbsoluteSize.X <= 0 then
		return
	end
	local wm, ws = m.TextBounds.X, s.TextBounds.X
	local gap = GameplayNew.InfoGap * m.AbsoluteSize.Y
	local key = string.format("%.1f:%.1f:%.1f:%.1f", wm, ws, width, gap)
	if key == self._infoKey then
		return
	end
	self._infoKey = key
	local left = (width - (wm + gap + ws)) / 2 -- px from GameInfo's left edge
	m.TextXAlignment = Enum.TextXAlignment.Left
	s.TextXAlignment = Enum.TextXAlignment.Right
	local mw, sw = m.AbsoluteSize.X, s.AbsoluteSize.X
	m.Position = UDim2.new((left + mw * m.AnchorPoint.X) / width, 0, m.Position.Y.Scale, m.Position.Y.Offset)
	s.Position = UDim2.new((left + wm + gap + ws - sw * (1 - s.AnchorPoint.X)) / width, 0, s.Position.Y.Scale, s.Position.Y.Offset)
end

local function setText(node: Instance?, text: string)
	if node == nil then
		return
	end
	Ui.setText(node, text)
end

local function poseScale(part: GuiObject?, name: string?): UIScale?
	if part == nil then
		return nil
	end
	return Ui.scaleOf(part, name or "NewPose")
end

local function button(self: GameplayNew, gui: Instance?, call: () -> ())
	if gui == nil or not gui:IsA("GuiButton") then
		return
	end
	local b = gui :: GuiButton
	b.Selectable = false
	local ok, handle = pcall(UiFx.Button, b, { HoverSound = false })
	local signal: any = if ok and handle ~= nil and (handle :: any).Activated ~= nil then (handle :: any).Activated else b.Activated
	table.insert(self._connections, signal:Connect(function()
		call()
	end))
end

local function act(self: GameplayNew, name: string, ...: any)
	local fn = (self._actions :: any)[name]
	if type(fn) == "function" then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[GameplayNew] action " .. name .. " failed: " .. tostring(err))
		end
	end
end

local function makeSweep(cap: GuiObject?): Frame?
	if cap == nil then
		return nil
	end
	local existing = cap:FindFirstChild("Sweep")
	if existing ~= nil and existing:IsA("Frame") then
		return existing
	end
	local sweep = Instance.new("Frame")
	sweep.Name = "Sweep"
	sweep.Archivable = false
	sweep.AnchorPoint = Vector2.new(0.5, 1)
	sweep.Position = UDim2.fromScale(0.5, 1)
	sweep.Size = UDim2.fromScale(1, 0)
	sweep.BackgroundColor3 = OUTLINE
	sweep.BackgroundTransparency = 0.45
	sweep.BorderSizePixel = 0
	sweep.ZIndex = cap.ZIndex + 3
	local corner = cap:FindFirstChildOfClass("UICorner") or (cap:FindFirstChild("Cap") and (cap:FindFirstChild("Cap") :: Instance):FindFirstChildOfClass("UICorner"))
	if corner ~= nil then
		corner:Clone().Parent = sweep
	end
	sweep.Parent = cap
	return sweep
end

local function bindCard(self: GameplayNew, frame: GuiObject, team: string): Card
	local splat = Ui.gui(frame, "Splat")
	local well = Ui.gui(splat, "Well")
	local drops: { ImageLabel } = {}
	for index = 1, 4 do
		local drop = Ui.image(splat, "Drop" .. index)
		if drop ~= nil then
			table.insert(drops, drop)
		end
	end
	local stroke = if well ~= nil then well:FindFirstChildOfClass("UIStroke") else nil
	local card: Card = {
		Name = frame.Name,
		Team = team,
		Frame = frame,
		Key = GameplayNew.cardKey(frame.Name),
		Pose = Ui.scaleOf(frame, "NewPose"),
		Home = frame.Rotation,
		Ink = Ui.image(splat, "Ink"),
		Drops = drops,
		Avatar = Ui.image(well, "Avatar"),
		X = textOf(Ui.find(well, "X")),
		WellStroke = stroke,
		Rank = Ui.find(frame, "Rank"),
		Kills = Ui.find(frame, "Kills"),
		HpFill = Ui.gui(frame, "HP.Fill"),
		HpTrail = Ui.gui(frame, "HP.Trail"),
		Id = nil,
		ShownKills = nil,
		KillAt = -math.huge,
		Grey = 0,
		GreyFrom = 0,
		GreyTo = 0,
		GreyAt = -math.huge,
		XAt = -math.huge,
		Alive = nil,
		Hp = 1,
		Trail = 1,
		TrailHoldUntil = 0,
		HurtAt = -math.huge,
		LastHp = nil,
		DrawKey = "",
	}
	if card.X ~= nil then
		(card.X :: TextLabel).Visible = false
	end
	frame.Visible = false
	return card
end

-- A slot frame's idle / held rects in its parent's scale: both share the bottom edge (y 986 in design px).
function GameplayNew.slotRect(frame: GuiObject, parentHeight: number, heldNow: boolean): ({ Y: number, H: number }, { Y: number, H: number })
	local h = frame.Size.Y.Scale * parentHeight
	local cy = frame.Position.Y.Scale * parentHeight
	local bottom = cy + h / 2
	local function rect(height: number)
		return { Y = (bottom - height / 2) / parentHeight, H = height / parentHeight }
	end
	return rect(GameplayNew.SlotHeights.Idle), rect(GameplayNew.SlotHeights.Held)
end

function GameplayNew.new(options: Options): GameplayNew?
	local gui = options.Gui
	local root = gui:FindFirstChild("Screen") or gui
	-- (2026-10-16) the GameplayHUDNew template has a Top.Score too (bar + clock, no AllyScore): not a GameplayNew template
	if Ui.gui(root, "Top.Score") == nil or Ui.find(root, "Top.Score.AllyScore") == nil then
		return nil
	end
	local self = setmetatable({
		_gui = gui,
		_root = root,
		_store = options.Store,
		_motion = options.Motion,
		_actions = options.Actions or {},
		_cooldowns = options.Cooldowns or {},
		_connections = {},
		_device = nil,
		_now = 0,
		_visible = true,
		_score = Ui.gui(root, "Top.Score"),
		_scorePose = nil,
		_allyScore = textOf(Ui.find(root, "Top.Score.AllyScore")),
		_enemyScore = textOf(Ui.find(root, "Top.Score.EnemyScore")),
		_scoreShown = { -1, -1 },
		_scoreAt = { -math.huge, -math.huge },
		_clock = Ui.gui(root, "Top.Clock"),
		_clockPose = nil,
		_time = textOf(Ui.find(root, "Top.Clock.Time")),
		_timeKey = "",
		_timeSec = nil,
		_timeAt = -math.huge,
		_tag = Ui.find(root, "Top.Clock.Tag.Label"),
		_info = Ui.gui(root, "Top.GameInfo"),
		_infoPose = nil,
		_mode = Ui.find(root, "Top.GameInfo.Mode"),
		_size = Ui.find(root, "Top.GameInfo.Size"),
		_infoKey = "",
		_cards = {},
		_modeLabel = Ui.gui(root, "ModeLabel"),
		_player = Ui.gui(root, "Player"),
		_playerPose = nil,
		_avatar = Ui.image(root, "Player.Pfp.Avatar"),
		_flash = nil,
		_health = Ui.gui(root, "Player.Health"),
		_healthHome = nil,
		_fill = Ui.gui(root, "Player.Health.HealthBar.Fill"),
		_trail = Ui.gui(root, "Player.Health.HealthBar.Trail"),
		_fillHome = nil,
		_fillLeft = 0,
		_trailLeft = 0,
		_cur = textOf(Ui.find(root, "Player.Health.HP.Cur")),
		_max = Ui.find(root, "Player.Health.HP.Max"),
		_name = Ui.find(root, "Player.Health.PlayerName"),
		_critical = Ui.gui(root, "Player.Health.Critical"),
		_criticalPose = nil,
		_hp = 1,
		_hpShown = 1,
		_trailShown = 1,
		_trailHoldUntil = 0,
		_hitAt = -math.huge,
		_critAt = nil,
		_avatarId = nil,
		_slotsFrame = Ui.gui(root, "GunSlots"),
		_slotsHome = nil,
		_slotsPose = nil,
		_slots = {},
		_held = nil,
		_heldAt = -math.huge,
		_weaponName = textOf(Ui.find(root, "WeaponName")),
		_weaponPose = nil,
		_weaponText = "",
		_weaponAt = -math.huge,
		_specialReady = nil,
		_grenadeOk = nil,
		_keys = {},
		_inspect = {},
	} :: Fields, GameplayNew)

	self._scorePose = poseScale(self._score)
	self._clockPose = poseScale(self._clock)
	self._infoPose = poseScale(self._info)
	self._playerPose = poseScale(self._player)
	self._slotsPose = poseScale(self._slotsFrame)
	self._weaponPose = poseScale(Ui.gui(root, "WeaponName"))
	self._criticalPose = poseScale(self._critical)
	if self._health ~= nil then
		self._healthHome = (self._health :: GuiObject).Position
	end
	if self._slotsFrame ~= nil then
		self._slotsHome = (self._slotsFrame :: GuiObject).Position
	end
	if self._fill ~= nil then
		self._fillHome = (self._fill :: GuiObject).Size
		self._fillLeft = leftEdge(self._fill :: GuiObject)
	end
	if self._trail ~= nil then
		self._trailLeft = leftEdge(self._trail :: GuiObject)
	end
	-- (playtest 2026-10-14) the live goal line was right-aligned under the old mode label: centred under GameInfo now
	local goal = Ui.gui(root, "Top.GoalLabel")
	if goal ~= nil then
		for _, label in goal:GetDescendants() do
			if label:IsA("TextLabel") then
				label.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
	end
	if self._critical ~= nil then
		(self._critical :: GuiObject).Visible = false
	end
	-- the portrait's hit flash (red, over the headshot)
	local pfp = Ui.gui(root, "Player.Pfp")
	if pfp ~= nil then
		local flash = Instance.new("Frame")
		flash.Name = "Flash"
		flash.Archivable = false
		flash.AnchorPoint = Vector2.new(0.5, 0.5)
		flash.Position = UDim2.fromScale(0.5, 0.5)
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundColor3 = RED
		flash.BackgroundTransparency = 1
		flash.BorderSizePixel = 0
		flash.ZIndex = pfp.ZIndex + 5
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.08, 0)
		corner.Parent = flash
		flash.Parent = pfp
		self._flash = flash
	end
	-- the cards
	for _, team in { "Ally", "Enemy" } do
		for index = 1, 5 do
			local frame = Ui.gui(root, "Top." .. team .. "." .. team .. index)
			if frame ~= nil then
				table.insert(self._cards, bindCard(self, frame, team))
			end
		end
	end
	-- the slots
	local slotsFrame = self._slotsFrame
	local slotsHeight = 128
	for index = 1, 4 do
		local frame = Ui.gui(slotsFrame, "Slot" .. index)
		if frame == nil then
			continue
		end
		-- in the GunSlots frame's own scale (its height is 128 design px)
		local idle, held = GameplayNew.slotRect(frame, slotsHeight, index == 1)
		local render = Ui.image(frame, "Render")
		if render ~= nil and index <= 3 then
			render.ImageTransparency = 1 -- the Figma placeholder; the gun model shows (WeaponIcon)
		end
		local slot: Slot = {
			Index = index,
			Frame = frame,
			Button = if frame:IsA("GuiButton") then frame else nil,
			Render = render,
			Badge = Ui.gui(frame, "Badge"),
			BadgeKey = Ui.find(frame, "Badge.Key"),
			FillClip = Ui.gui(frame, "FillClip"),
			FillArt = Ui.image(frame, "FillClip.FillArt"),
			Ready = Ui.gui(frame, "Ready"),
			Lock = Ui.find(frame, "Lock"),
			Idle = idle,
			Held = held,
			Sel = if index == 1 then 1 else 0,
			Weapon = nil,
			PunchAt = -math.huge,
			Dim = false,
		}
		if slot.Ready ~= nil then
			(slot.Ready :: GuiObject).Visible = false
		end
		if slot.Lock ~= nil and slot.Lock:IsA("GuiObject") then
			(slot.Lock :: GuiObject).Visible = false
		end
		table.insert(self._slots, slot)
		button(self, frame, function()
			if index == 4 then
				act(self, "Special")
			else
				act(self, "Slot", index)
			end
		end)
	end
	-- the key bar and the key column
	local function bindKey(path: string, action: string, actionName: string)
		local gui = Ui.find(root, path)
		if gui == nil or not gui:IsA("GuiButton") then
			return
		end
		local keycap = Ui.gui(gui, "Keycap")
		local key: Key = {
			Name = gui.Name,
			Action = action,
			Button = gui :: GuiButton,
			Keycap = keycap,
			KeyText = Ui.find(keycap, "Key"),
			Label = Ui.find(gui, "Label"),
			Sweep = makeSweep(keycap),
			Visible = true,
		}
		table.insert(self._keys, key)
		button(self, gui, function()
			act(self, actionName)
		end)
	end
	bindKey("KeyBar.BoardBtn", "Scoreboard", "Board")
	bindKey("KeyBar.ReloadBtn", "Reload", "Reload")
	bindKey("KeyBar.MeleeBtn", "Melee", "Melee")
	bindKey("Controls.EmoteBtn", "Emote", "Emote")
	bindKey("Controls.SettingsBtn", "Settings", "Settings")
	bindKey("Controls.SlideBtn", "Slide", "Slide")
	bindKey("Controls.InspectBtn", "Inspect", "Inspect")
	setText(self._weaponName, "")
	return self
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

local function pose(self: GameplayNew, key: string, now: number): any
	local motion = self._motion
	if motion == nil then
		return { Scale = 1, Rotation = 0, Shown = true, Busy = false }
	end
	local ok, p = pcall(motion.Pose, motion, key, now)
	return if ok and type(p) == "table" then p else { Scale = 1, Rotation = 0, Shown = true, Busy = false }
end

local function kick(age: number, amount: number, length: number): number
	if age < 0 or age >= length then
		return 1
	end
	return HudMotion.kick(age, amount, length)
end

local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and math.abs(scale.Scale - value) > 1e-4 then
		scale.Scale = math.max(value, 0.001)
	end
end

local function stepTop(self: GameplayNew, frame: FrameInfo, now: number)
	local store = self._store
	local mine = store:LocalTeam()
	local leftId = if mine == 2 then 2 else 1
	local rightId = if leftId == 1 then 2 else 1
	-- scores: the viewer's team on the left, each painted in its team's ink; a point punches the digits
	for side, teamId in { leftId, rightId } do
		local label = if side == 1 then self._allyScore else self._enemyScore
		local score = math.floor(store.Match.TeamScores[teamId] or 0)
		if label ~= nil then
			if score ~= self._scoreShown[side] then
				if self._scoreShown[side] >= 0 and score > self._scoreShown[side] then
					self._scoreAt[side] = now
				end
				self._scoreShown[side] = score
				setText(label, tostring(score))
			end
			local gradient = label:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				local key = store:TeamColor(teamId):ToHex()
				if label:GetAttribute("InkKey") ~= key then
					label:SetAttribute("InkKey", key)
					gradient.Color = gradientOf(store:TeamColor(teamId))
				end
			end
			setScale(Ui.scaleOf(label, "NewPop"), kick(now - self._scoreAt[side], 0.18, 0.3))
		end
	end
	local p = pose(self, "ScoreL", now)
	setScale(self._scorePose, p.Scale)
	-- the clock (the live colours: yellow under 1:00, red in the last 10 s, pink from 3 s; the last ten stamp)
	local remaining: number? = GameplayScreen.remaining(store, frame.ServerNow)
	local time = self._time
	if time ~= nil then
		local text = if remaining ~= nil then TimerModel.format(remaining) else "--:--"
		if store.Match.Overtime then
			text = "+" .. text
		end
		if text ~= self._timeKey then
			self._timeKey = text
			setText(time, text)
		end
		local color = WHITE
		if remaining ~= nil then
			if remaining <= 3 then
				color = PINK
			elseif remaining <= 10 then
				color = RED
			elseif remaining <= 60 then
				color = YELLOW
			end
		end
		if time.TextColor3 ~= color then
			time.TextColor3 = color
		end
		local whole = if remaining ~= nil then math.ceil(remaining - 1e-6) else nil
		if whole ~= self._timeSec then
			if self._timeSec ~= nil and whole ~= nil and (whole <= 10 or whole == 60 or whole == 30) and whole > 0 then
				self._timeAt = now
			end
			self._timeSec = whole
		end
		setScale(Ui.scaleOf(time, "NewPop"), kick(now - self._timeAt, 0.22, 0.28))
	end
	setText(self._tag, if store.Match.Overtime then "Overtime" elseif remaining == 0 then "Time's up!" else "Time Left")
	setScale(self._clockPose, pose(self, "Timer", now).Scale)
	-- mode + team sizes
	local match = store.Match
	local rotation = store.Rotation
	local modeId = match.ModeId or (if rotation ~= nil then rotation.ModeId else nil)
	setText(self._mode, GameplayNew.shortMode(modeId, Catalog.modeName(modeId)))
	local counts = { 0, 0 }
	for _, entry in store:Participants() do
		if entry.TeamId == leftId then
			counts[1] += 1
		elseif entry.TeamId == rightId then
			counts[2] += 1
		end
	end
	setText(self._size, GameplayNew.teamSize(counts[1], counts[2]))
	layoutInfo(self)
	setScale(self._infoPose, pose(self, "Mode", now).Scale)
	-- the old "TEAM DEATHMATCH" label stays in the template (GameplayScreen copies its look for the toast; the touch
	-- layout reads its box) but never shows: GameInfo is the mode line now
	if self._modeLabel ~= nil and (self._modeLabel :: GuiObject).Visible then
		(self._modeLabel :: GuiObject).Visible = false
	end
end

local function cardInk(color: Color3, grey: number): Color3
	return color:Lerp(CARD_GREY, 0.9 * math.clamp(grey, 0, 1))
end

local function stepCards(self: GameplayNew, frame: FrameInfo, now: number)
	local store = self._store
	local localId = store.Player.CombatantId
	local mine = store:LocalTeam()
	local leftId = if mine == 2 then 2 else 1
	local rightId = if leftId == 1 then 2 else 1
	local all: { [number]: { any } } = { [leftId] = {}, [rightId] = {} }
	for _, entry in store:Participants() do
		local list = all[entry.TeamId]
		if list ~= nil then
			table.insert(list, {
				Id = entry.Id,
				Name = store:Name(entry.Id),
				TeamId = entry.TeamId,
				Kills = entry.Kills,
				Deaths = entry.Deaths,
				Assists = entry.Assists,
			})
		end
	end
	local views = {
		Ally = KillBarModel.rank(all[leftId] :: any, localId, 5),
		Enemy = KillBarModel.rank(all[rightId] :: any, localId, 5),
	}
	local shown = {}
	for _, card in self._cards do
		local view = views[card.Team]
		local index = tonumber(string.match(card.Name, "%d+")) or 1
		local slot = if view ~= nil then view.Slots[index] else nil
		local entry = if slot ~= nil then store:Get(slot.Entry.Id) else nil
		local p = pose(self, card.Key, now)
		if entry == nil then
			card.Frame.Visible = false
			card.Id = nil
			continue
		end
		card.Frame.Visible = p.Shown ~= false
		if card.Id ~= entry.Id then
			card.Id = entry.Id
			card.ShownKills = nil
			card.Alive = nil
			card.LastHp = nil
			card.Grey = if entry.Alive then 0 else 1
			card.GreyFrom, card.GreyTo = card.Grey, card.Grey
			card.DrawKey = ""
		end
		-- kills: a new splat punches the card
		if card.ShownKills ~= nil and entry.Kills > (card.ShownKills :: number) then
			card.KillAt = now
		end
		card.ShownKills = entry.Kills
		-- splatted: grey in 0.25 s and the X stamps; colour back in 0.3 s with a punch
		if card.Alive ~= entry.Alive then
			if card.Alive ~= nil then
				card.GreyFrom = card.Grey
				card.GreyTo = if entry.Alive then 0 else 1
				card.GreyAt = now
				if not entry.Alive then
					card.XAt = now
				else
					card.KillAt = now
				end
			end
			card.Alive = entry.Alive
		end
		local length = if card.GreyTo > card.GreyFrom then GameplayNew.CardGreyIn else GameplayNew.CardGreyOut
		local u = math.clamp((now - card.GreyAt) / length, 0, 1)
		card.Grey = card.GreyFrom + (card.GreyTo - card.GreyFrom) * u
		-- HP: teammates live; (D4) an enemy shows its real HP only for a while after losing some, else full
		local fraction = if entry.MaxHP > 0 then math.clamp(entry.HP / entry.MaxHP, 0, 1) else 1
		if card.LastHp ~= nil and entry.HP < (card.LastHp :: number) then
			card.HurtAt = now
			card.TrailHoldUntil = now + GameplayNew.TrailHold
		end
		card.LastHp = entry.HP
		if card.Team == "Enemy" and now - card.HurtAt > GameplayNew.EnemyHpWindow and entry.Alive then
			fraction = 1
		end
		if not entry.Alive then
			fraction = 0
		end
		local intro = if self._motion ~= nil then (function()
			local ok, pour = pcall(self._motion.Pour, self._motion, card.Key, now)
			return if ok and type(pour) == "number" then pour else 1
		end)() else 1
		card.Hp = fraction * intro
		if card.Trail < card.Hp then
			card.Trail = card.Hp
		elseif now >= card.TrailHoldUntil then
			card.Trail = math.max(card.Hp, card.Trail - GameplayNew.TrailRate * frame.Dt)
		end
		if card.HpFill ~= nil then
			(card.HpFill :: GuiObject).Size = UDim2.fromScale(card.Hp, 1)
			local gradient = (card.HpFill :: GuiObject):FindFirstChildOfClass("UIGradient")
			local color = GameplayNew.healthColor(fraction)
			if gradient ~= nil then
				gradient.Color = ColorSequence.new(lighten(color, 0.3), darken(color, 0.05))
			else
				(card.HpFill :: GuiObject).BackgroundColor3 = color
			end
		end
		if card.HpTrail ~= nil then
			(card.HpTrail :: GuiObject).Size = UDim2.fromScale(card.Trail, 1)
		end
		-- the look: ink, avatar, texts (redrawn only when something changed)
		local ink = store:TeamColor(entry.TeamId)
		local isLocal = slot ~= nil and slot.IsLocal
		local avatar = if entry.AvatarUserId > 0 then entry.AvatarUserId elseif entry.UserId > 0 then entry.UserId else 0
		local drawKey = table.concat({ tostring(slot and slot.Rank), tostring(entry.Kills), ink:ToHex(), tostring(avatar), if isLocal then "L" else "", string.format("%.2f", card.Grey) }, "|")
		if drawKey ~= card.DrawKey then
			card.DrawKey = drawKey
			local paint = cardInk(ink, card.Grey)
			if card.Ink ~= nil then
				(card.Ink :: ImageLabel).ImageColor3 = paint
			end
			for _, drop in card.Drops do
				drop.ImageColor3 = paint
			end
			if card.Avatar ~= nil then
				local photo = card.Avatar :: ImageLabel
				photo.Image = if avatar > 0 then Ui.headshot(avatar) else photo.Image
				photo.ImageColor3 = WHITE:Lerp(Color3.fromRGB(110, 110, 120), card.Grey)
			end
			setText(card.Rank, KillBarModel.rankText(if slot ~= nil then slot.Rank else index))
			setText(card.Kills, tostring(math.floor(entry.Kills)))
			Ui.setTextColor(card.Rank, if isLocal then YELLOW else WHITE)
			Ui.setTextColor(card.Kills, if isLocal then YELLOW else WHITE)
			if card.WellStroke ~= nil then
				(card.WellStroke :: UIStroke).Color = if isLocal then WHITE else OUTLINE
			end
		end
		-- the X (stamps in from x1.8 over 0.12 s, gone when back)
		local x = card.X
		if x ~= nil then
			local dead = not entry.Alive or card.Grey > 0.01
			x.Visible = dead
			if dead then
				local age = now - card.XAt
				local s = if age < 0.12 then 1.8 + (0.95 - 1.8) * (1 - (1 - age / 0.12) ^ 4) elseif age < 0.22 then 0.95 + 0.05 * ((age - 0.12) / 0.1) else 1
				setScale(Ui.scaleOf(x, "NewPop"), s)
				x.TextTransparency = 1 - card.Grey
			end
		end
		setScale(card.Pose, p.Scale * kick(now - card.KillAt, 0.18, 0.3))
		card.Frame.Rotation = card.Home + p.Rotation
		shown[card.Name] = { Id = entry.Id, Rank = slot and slot.Rank, Kills = entry.Kills, Grey = card.Grey, Hp = card.Hp, Local = isLocal }
	end
	self._inspect.Cards = shown
end

local function stepPlayer(self: GameplayNew, frame: FrameInfo, now: number, entry: any)
	local store = self._store
	local p = pose(self, "Health", now)
	setScale(self._playerPose, p.Scale)
	if entry == nil then
		return
	end
	-- headshot + name
	local avatar = if entry.AvatarUserId > 0 then entry.AvatarUserId elseif entry.UserId > 0 then entry.UserId else 0
	if avatar ~= self._avatarId and self._avatar ~= nil then
		self._avatarId = avatar
		;(self._avatar :: ImageLabel).Image = if avatar > 0 then Ui.headshot(avatar) else ""
	end
	local player = Players.LocalPlayer
	setText(self._name, if player ~= nil and entry.Kind ~= "Bot" then player.DisplayName else store:Name(entry.Id))
	-- health: the fill drops at once, the pale trail holds then catches up; it pours in on the intro / reland
	local max = if entry.MaxHP > 0 then entry.MaxHP else 200
	local hp = if entry.Alive then math.clamp(entry.HP, 0, max) else 0
	local fraction = hp / max
	if fraction < self._hp - 1e-4 then
		self._hitAt = now
		self._trailHoldUntil = now + GameplayNew.TrailHold
	end
	self._hp = fraction
	local pour = 1
	if self._motion ~= nil then
		local ok, value = pcall(self._motion.Pour, self._motion, "Health", now)
		if ok and type(value) == "number" then
			pour = value
		end
	end
	local target = fraction * pour
	if target > self._hpShown then
		self._hpShown = math.min(target, self._hpShown + math.max(1.2, (target - self._hpShown) * 8) * frame.Dt)
	else
		self._hpShown = target
	end
	if self._trailShown < self._hpShown then
		self._trailShown = self._hpShown
	elseif now >= self._trailHoldUntil then
		self._trailShown = math.max(self._hpShown, self._trailShown - GameplayNew.TrailRate * frame.Dt)
	end
	local home = self._fillHome
	if self._fill ~= nil and home ~= nil then
		fillTo(self._fill :: GuiObject, self._fillLeft, self._hpShown, home)
		local gradient = (self._fill :: GuiObject):FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			local color = GameplayNew.healthColor(fraction)
			local low = fraction <= GameplayNew.CritAt and entry.Alive
			if low then
				color = lighten(color, 0.1 + 0.1 * math.sin(now * 8)) -- the live low-health glow
			end
			gradient.Color = gradientOf(color)
		end
	end
	if self._trail ~= nil and home ~= nil then
		fillTo(self._trail :: GuiObject, self._trailLeft, self._trailShown, home)
	end
	-- the number (pours with the bar), its colour, the live pulse at low health
	local cur = self._cur
	if cur ~= nil then
		local shownHp = if pour < 1 then math.floor(max * self._hpShown + 0.5) else math.floor(hp + 0.5)
		setText(cur, tostring(shownHp))
		local gradient = cur:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			gradient.Color = gradientOf(GameplayNew.healthColor(fraction))
		end
		local low = fraction <= GameplayNew.CritAt and entry.Alive
		local pulse = if low then 1 + 0.06 * math.max(0, math.sin(now * 7.5)) else 1
		setScale(Ui.scaleOf(cur, "NewPop"), pulse * kick(now - self._hitAt, 0.12, 0.3))
	end
	setText(self._max, tostring(math.floor(max)))
	-- the hit: the plate shakes (5 design px, 0.22 s) and the headshot flashes red
	local health, healthHome = self._health, self._healthHome
	if health ~= nil and healthHome ~= nil then
		local age = now - self._hitAt
		if age >= 0 and age < 0.22 then
			-- in the Player frame's scale (568 x 100 design px)
			local amount = 1 - age / 0.22
			health.Position = healthHome + UDim2.fromScale(amount * 5 / 568 * math.sin(age * 90), amount * 4 / 100 * math.cos(age * 70))
		elseif health.Position ~= healthHome then
			health.Position = healthHome
		end
	end
	if self._flash ~= nil then
		local age = now - self._hitAt
		;(self._flash :: Frame).BackgroundTransparency = if age >= 0 and age < 0.3 then 1 - 0.55 * (1 - age / 0.3) else 1
	end
	-- CRITICAL HEALTH!: stamps in at 30 %, pulses with the edges, gone when healed or splatted
	local critical = self._critical
	if critical ~= nil then
		local low = entry.Alive and fraction <= GameplayNew.CritAt and pour >= 1
		if low and self._critAt == nil then
			self._critAt = now
		elseif not low then
			self._critAt = nil
		end
		critical.Visible = low
		if low then
			local stamp = HudMotion.stamp(now - (self._critAt :: number), 1.6)
			setScale(self._criticalPose, stamp * (1 + 0.06 * math.max(0, math.sin(now * 7.5))))
		end
	end
end

local function slotWeapon(entry: any, index: number): string?
	local weapons = entry.Weapons
	local id = if type(weapons) == "table" then weapons[index] else nil
	if (id == nil or id == "") and index == 1 then
		id = entry.WeaponId
	end
	if (id == nil or id == "") and index == 3 then
		id = entry.SubWeaponId
	end
	return if id ~= nil and id ~= "" then id else nil
end

local function setFill(slot: Slot, fraction: number, color: Color3, transparency: number)
	local clip, art = slot.FillClip, slot.FillArt
	if clip == nil or art == nil then
		return
	end
	local f = math.clamp(fraction, 0, 1)
	clip.Visible = f > 0.002
	if f <= 0.002 then
		return
	end
	-- the clip grows up from the slot's bottom; the art keeps the slot's full shape (its scale undoes the clip's)
	clip.AnchorPoint = Vector2.new(0.5, 1)
	clip.Position = UDim2.fromScale(0.5, 1)
	clip.Size = UDim2.fromScale(1, f)
	art.AnchorPoint = Vector2.new(0.5, 1)
	art.Position = UDim2.fromScale(0.5, 1)
	art.Size = UDim2.fromScale(1, 1 / f)
	art.ImageColor3 = color
	art.ImageTransparency = transparency
end

local function stepSlots(self: GameplayNew, frame: FrameInfo, now: number, entry: any)
	local store = self._store
	local device = frame.Device
	local touch = device == "Touch"
	local p = pose(self, "Weapons", now)
	local slide = 0
	if self._motion ~= nil then
		local ok, value = pcall(self._motion.Slide, self._motion, "Weapons", now)
		if ok and type(value) == "number" then
			slide = value
		end
	end
	setScale(self._slotsPose, p.Scale)
	local slotsFrame, home = self._slotsFrame, self._slotsHome
	if slotsFrame ~= nil and home ~= nil then
		-- touch: slots 1-3 in the bottom-centre row (the live Loadout row's place), clear of the FIRE cluster
		local target = if touch then GameplayNew.TouchSlots else home
		slotsFrame.Position = target + UDim2.fromScale(slide / 1920, 0)
	end
	setScale(self._weaponPose, pose(self, "Weapons", now).Scale)
	if entry == nil then
		return
	end
	local held = entry.ActiveSlot
	if held ~= self._held then
		if self._held ~= nil then
			self._heldAt = now
		end
		self._held = held
	end
	local ink = store:InkColor(entry.Id)
	local inkCost = Catalog.subInkCost(entry.SubWeaponId)
	local grenadeOk = (entry.Ink or 0) >= inkCost
	if self._grenadeOk ~= nil and grenadeOk and not self._grenadeOk then
		local utility = self._slots[3]
		if utility ~= nil then
			utility.PunchAt = now
		end
	end
	self._grenadeOk = grenadeOk
	local weapons = {}
	for _, slot in self._slots do
		local index = slot.Index
		local isHeld = index == held and index <= 3
		local target = if isHeld then 1 else 0
		local stepAmount = frame.Dt / GameplayNew.SelectTime
		slot.Sel = if slot.Sel < target then math.min(target, slot.Sel + stepAmount) else math.max(target, slot.Sel - stepAmount)
		local u = 1 - (1 - slot.Sel) ^ 3
		local y = slot.Idle.Y + (slot.Held.Y - slot.Idle.Y) * u
		local h = slot.Idle.H + (slot.Held.H - slot.Idle.H) * u
		slot.Frame.Position = UDim2.new(slot.Frame.Position.X.Scale, 0, y, 0)
		slot.Frame.Size = UDim2.new(slot.Frame.Size.X.Scale, 0, h, 0)
		slot.Frame.Visible = not (touch and index == 4)
		setScale(Ui.scaleOf(slot.Frame, "NewPop"), kick(now - slot.PunchAt, 0.14, 0.3) * (if isHeld then kick(now - self._heldAt, 0.08, 0.25) else 1))
		-- the badge: the slot's key on this device ("1"-"3", "4" / Q for the special), none on touch
		local keyText = if index == 4 then KeyHints.text("Special", device) else KeyHints.text("Slot" .. index, device)
		if slot.Badge ~= nil then
			(slot.Badge :: GuiObject).Visible = keyText ~= ""
		end
		if keyText ~= "" then
			setText(slot.BadgeKey, keyText)
		end
		local render = slot.Render
		if index <= 3 then
			local weaponId = slotWeapon(entry, index)
			weapons[index] = weaponId
			if render ~= nil and weaponId ~= slot.Weapon then
				slot.Weapon = weaponId
				local shown = pcall(WeaponIcon.Set, render, weaponId, Vector2.new(1, 1), "Model")
				if not shown then
					render.ImageTransparency = 0
				end
			end
			-- the gun in hand at full strength, the others at the live 62 %; the grenade greys while the tank can't pay
			local dim = index == 3 and not grenadeOk
			if render ~= nil then
				pcall(WeaponIcon.SetTint, render, if dim then Color3.fromRGB(120, 120, 130) else WHITE, if isHeld then 0 elseif dim then 0.55 else GameplayNew.IdleTransparency)
			end
			-- reload: the player's ink rises inside the gun in hand
			if isHeld and entry.Reloading and entry.ReloadEndsAt ~= nil then
				local total = math.max(0.1, (slot :: any).ReloadTotal or 0.9)
				if (slot :: any).ReloadEnds ~= entry.ReloadEndsAt then
					(slot :: any).ReloadEnds = entry.ReloadEndsAt
					;(slot :: any).ReloadTotal = math.max(0.1, entry.ReloadEndsAt - frame.ServerNow)
					total = (slot :: any).ReloadTotal
				end
				local left = math.max(0, entry.ReloadEndsAt - frame.ServerNow)
				setFill(slot, 1 - left / total, ink, 0.45)
			else
				setFill(slot, 0, ink, 1)
			end
		else
			-- the special: its icon, its charge rising in the player's ink, READY, the live 5 s lock
			local locked = (entry.SpecialLockedUntil or 0) > frame.ServerNow
			local ready = entry.SpecialReady and not locked
			if ready and self._specialReady == false then
				slot.PunchAt = now
			end
			self._specialReady = ready
			if render ~= nil then
				local icon = slot.Frame:GetAttribute("Icon_" .. tostring(entry.SpecialId)) or slot.Frame:GetAttribute("IconDefault")
				if type(icon) == "string" and render.Image ~= icon then
					render.Image = icon
				end
				render.ImageTransparency = if ready then 0 else 0.45
				render.ImageColor3 = if ready then WHITE else Color3.fromRGB(190, 190, 200)
			end
			setFill(slot, if locked then 0 else math.clamp(entry.SpecialCharge or 0, 0, 1), ink, 0.5)
			if slot.Ready ~= nil then
				(slot.Ready :: GuiObject).Visible = ready
			end
			if slot.Lock ~= nil and slot.Lock:IsA("GuiObject") then
				(slot.Lock :: GuiObject).Visible = locked
				if locked then
					setText(slot.Lock, tostring(math.ceil((entry.SpecialLockedUntil :: number) - frame.ServerNow - 1e-6)))
				end
			end
		end
	end
	-- the gun in hand's name stamps in when it changes
	local name = if held ~= nil and weapons[held] ~= nil then Catalog.weapon(weapons[held]).Name else ""
	if name ~= self._weaponText then
		self._weaponText = name
		self._weaponAt = now
		setText(self._weaponName, name)
	end
	if self._weaponName ~= nil then
		(self._weaponName :: TextLabel).Visible = not touch
		setScale(Ui.scaleOf(self._weaponName :: TextLabel, "NewPop"), HudMotion.stamp(now - self._weaponAt, 1.3))
	end
	self._inspect.Slots = { Held = held, Weapons = weapons, Name = name, GrenadeOk = grenadeOk, SpecialReady = self._specialReady, Charge = entry.SpecialCharge }
end

local function stepKeys(self: GameplayNew, frame: FrameInfo, now: number, entry: any, info: StepInfo)
	local device = frame.Device
	local keys = {}
	for _, key in self._keys do
		local text = keyText(key.Action, device)
		local visible = text ~= "" or device == "Touch"
		if key.Button.Visible ~= visible then
			key.Button.Visible = visible
		end
		if text ~= "" then
			setText(key.KeyText, text)
		end
		-- cooldown sweeps: Quick Melee, Slide (their controllers' cooldowns), Reload (the live reload)
		local fraction = 0
		if key.Action == "Melee" or key.Action == "Slide" then
			local getter = (self._cooldowns :: any)[key.Action]
			if type(getter) == "function" then
				local ok, remaining, total = pcall(getter)
				if ok then
					fraction = GameplayNew.sweep(remaining, total)
				end
			end
		elseif key.Action == "Reload" and entry ~= nil and entry.Reloading and entry.ReloadEndsAt ~= nil then
			fraction = math.clamp((entry.ReloadEndsAt - frame.ServerNow) / 0.9, 0, 1)
		end
		if key.Sweep ~= nil then
			(key.Sweep :: Frame).Size = UDim2.fromScale(1, fraction)
		end
		local label = textOf(key.Label)
		if label ~= nil then
			label.TextTransparency = if fraction > 0 then 0.45 else 0
		end
		keys[key.Name] = { Text = text, Visible = visible, Cooldown = fraction }
	end
	-- the Score-Board cap stays down while the board shows
	self._inspect.Keys = keys
	self._inspect.BoardOpen = info.BoardOpen
end

function GameplayNew.Step(self: GameplayNew, frame: FrameInfo, info: StepInfo)
	local now = frame.Now
	self._now = now
	self._device = frame.Device
	local visible = info.Visible ~= false
	self._visible = visible
	-- the parts GameplayScreen doesn't show / hide: the plate and the slots step aside under the open map (its Super
	-- Jump bar and gun column sit there); Top, KeyBar and Controls are GameplayScreen's (SetMapOpen / _showParts)
	local mapOpen = info.MapOpen == true
	for _, part in { self._player, self._slotsFrame, self._weaponName :: any } do
		if part ~= nil then
			local want = not mapOpen
			if part == self._weaponName then
				want = want and frame.Device ~= "Touch"
			end
			if (part :: GuiObject).Visible ~= want then
				(part :: GuiObject).Visible = want
			end
		end
	end
	local entry = self._store:Local()
	local ok, err = pcall(stepTop, self, frame, now)
	if not ok then
		warn("[GameplayNew] top: " .. tostring(err))
	end
	ok, err = pcall(stepCards, self, frame, now)
	if not ok then
		warn("[GameplayNew] cards: " .. tostring(err))
	end
	ok, err = pcall(stepPlayer, self, frame, now, entry)
	if not ok then
		warn("[GameplayNew] player: " .. tostring(err))
	end
	ok, err = pcall(stepSlots, self, frame, now, entry)
	if not ok then
		warn("[GameplayNew] slots: " .. tostring(err))
	end
	ok, err = pcall(stepKeys, self, frame, now, entry, info)
	if not ok then
		warn("[GameplayNew] keys: " .. tostring(err))
	end
end

function GameplayNew.Reset(self: GameplayNew)
	for _, card in self._cards do
		card.Id = nil
		card.ShownKills = nil
		card.Alive = nil
		card.LastHp = nil
		card.DrawKey = ""
		card.Grey = 0
		card.Frame.Visible = false
	end
	self._scoreShown = { -1, -1 }
	self._timeKey = ""
	self._timeSec = nil
	self._hp = 1
	self._hpShown = 1
	self._trailShown = 1
	self._critAt = nil
	self._held = nil
	self._weaponText = ""
	self._specialReady = nil
	self._grenadeOk = nil
	for _, slot in self._slots do
		slot.Weapon = nil
	end
	setText(self._weaponName, "")
end

function GameplayNew.Inspect(self: GameplayNew): { [string]: any }
	local out = table.clone(self._inspect)
	out.Design = "GameplayNew"
	out.Device = self._device
	out.Visible = self._visible
	out.Score = { self._scoreShown[1], self._scoreShown[2] }
	out.Time = self._timeKey
	out.Mode = Ui.getText(self._mode)
	out.Size = Ui.getText(self._size)
	out.Hp = self._hp
	out.HpShown = self._hpShown
	out.Trail = self._trailShown
	out.Critical = self._critical ~= nil and (self._critical :: GuiObject).Visible
	out.WeaponName = self._weaponText
	out.CardCount = #self._cards
	out.SlotCount = #self._slots
	out.KeyCount = #self._keys
	return out
end

function GameplayNew.Destroy(self: GameplayNew)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, slot in self._slots do
		if slot.Render ~= nil and slot.Index <= 3 then
			pcall(WeaponIcon.Clear, slot.Render :: ImageLabel)
		end
	end
end

return GameplayNew
