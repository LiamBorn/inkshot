--!strict
--[[
	EnemyBars — health bars above enemies (Figma "Gameplay Polishing", user request 2026-10-06: "above the enemies
	avatar to show how much health a user has before dying, so the user that's targeting them can know how much
	health is left"). One BillboardGui per shown enemy holding a copy of the GameplayHUDScreen's EnemyHealthbar
	(the designer's dark capsule, lime fill with its gloss, outline and drop shadow: edit it there), adorned to
	the puppet's HeadTop attachment (SquidTop in squid form) through CharacterVisualController.

	An enemy's bar shows while the viewer aims at it (ReticleState.TargetHostile: the enemy nearest the screen
	centre) or for Linger seconds after it lost HP (anyone's hit, or the viewer's CombatFeedback at once). Never
	for a teammate, a splatted enemy, one swimming hidden in its ink (INKWAVE hides them), one farther than
	MaxDistance or off screen; walls hide it (not AlwaysOnTop). The fill follows HP / MaxHP (eased) with a white
	damage ghost that catches up a moment later; the bar grows in and shrinks away. The bar's outline and shadow
	follow its size on screen (UiScale's rule, the bar's design height = its "DH" attribute). At most Max bars.
	(2026-10-07, user request with a reference video) The look follows the video: the enemy's name above a thin
	square bar (dark see-through track, salmon fill). A hit drains the fill fast, leaves the lost part as a
	near-white "Ghost" that catches up a moment later, and flashes a bright line ("Flash": Core + pink Glow) at the
	fill's edge that fades out. The template supplies PlayerName / Ghost / Flash (edit them there); without them
	the bar still works (a runtime ghost, no name, no flash).
	(2026-10-07, user bug report: "sometimes the health display & the nametag of an enemy doesn't show up") Two causes,
	fixed here: (1) "aimed at" needed the camera's crosshair ray to touch the enemy's hitbox that frame
	(ReticleState.TargetHostile), which a thin ray rarely does, so an un-hurt enemy under the crosshair got no bar;
	now the visible enemy nearest the screen centre within AimAssist (or AimRadius while TargetHostile) is aimed at,
	and the bar lingers AimLinger seconds after the crosshair leaves it; (2) the bar was a 3D billboard that hats,
	guns and props in front of it could hide; it now draws on top (AlwaysOnTop) and a line-of-sight ray against the
	map (Workspace.ActiveMap, characters ignored) hides it when the enemy is behind a wall.

	(2026-10-10, user request: "Make it so that a user can also see their teammates health as well"; the user's answers:
	over their heads, only when hurt, hidden behind walls) Teammates get the same bar over their heads ("TeamBar" N in
	the same folder): its fill (and the hit line's glow) painted in the team's ink, their name above it. A teammate's
	bar shows while they are below full health (HP / MaxHP under TeamFullAt) and shrinks away once they heal up; the
	same rules as an enemy's otherwise (alive, on screen, within MaxDistance, not swimming hidden in ink, a wall hides
	it), never aimed at. At most TeamMax, the most hurt first. A hit drains, ghosts and flashes like an enemy's.
	(2026-10-11, user request: the teammates' bars "look the same as the players health bar on the bottom left", with
	"the tween effect when the health goes down the color will change") A teammate's fill takes the player's health
	colours instead of the team's ink: the HUD HealthBar.Fill's grey shading over GameplayScreen.healthColor (green ->
	lime -> yellow -> orange -> red) of the shown fill, so the colour sweeps along the ramp while the bar drains; the
	same low-health glow at 30 % and below, and the hit line's glow in the bar's colour. Enemies keep the salmon.

	(2026-11-18, NewInkShot Settings: SHOW NAMETAGS; reference/settings_newinkshot/build/systems) the player's
	ShowNametags off hides the name above every bar (enemies' and teammates'); the bars stay. Live: read each Step.
		EnemyBars.new(options) -> EnemyBars
		  options = { Store, Template: GuiObject?, Parent: Instance?, Attachment: ((id, name) -> Attachment?)? }
		:OnHit(victimId, now)    :Step(frame)    frame = { Now, Dt, Camera: Camera?, Aiming: boolean? }
		:Hide()    :Inspect() -> { Bars (enemies), Team (teammates, 2026-10-10), Aimed }    :Destroy()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-11-13, Modular) the map's instance name
local GameplayScreen = require(script.Parent.GameplayScreen) -- (2026-10-11) the player's health colours
local Store = require(script.Parent.Parent.Store)
-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, readers = pcall(require, module)
	return if ok then readers else nil
end)()

type Store = Store.Store

export type Options = {
	Store: Store,
	Template: GuiObject?, -- the screen's EnemyHealthbar (its Bar > Fill)
	Parent: Instance?, -- where the bars' folder goes (PlayerGui)
	Attachment: ((combatantId: number, name: string) -> Attachment?)?,
}

export type FrameInfo = {
	Now: number,
	Dt: number,
	Camera: Camera?,
	Aiming: boolean?, -- the reticle is over a hostile
}

type Bar = {
	Gui: BillboardGui,
	Root: GuiObject,
	Fill: GuiObject?,
	Ghost: GuiObject?,
	Name: TextLabel?, -- (2026-10-07) the enemy's name above the bar
	Flash: GuiObject?, -- (2026-10-07) the bright line at the fill's edge on a hit
	FlashLooks: { { Object: GuiObject, Base: number } },
	FlashAt: number,
	Scale: UIScale,
	Strokes: { UIStroke },
	Shadows: { UIShadow },
	Id: number?,
	Shown: number, -- 0..1 (grow in / shrink away)
	Fraction: number,
	GhostFraction: number,
	GhostHoldUntil: number,
	Factor: number,
	Adornee: Attachment?,
	-- (2026-10-10) a teammate's bar is painted at runtime ((2026-10-11) in the player's health colours)
	Glow: GuiObject?, -- the hit line's glow (Flash.Glow)
	Tint: Color3?, -- the fill's colour now (nil: as authored)
}

local EnemyBars = {}
EnemyBars.__index = EnemyBars

EnemyBars.Max = 8
EnemyBars.Linger = 4 -- seconds a hurt enemy's bar stays
EnemyBars.MaxDistance = 150 -- studs
EnemyBars.AimRadius = 0.16 -- of the viewport height: the enemy nearest the crosshair within it is the target
EnemyBars.AimAssist = 0.07 -- (2026-10-07) the same without the reticle's hostile flag: the crosshair is on it
EnemyBars.AimLinger = 1.2 -- (2026-10-07) seconds an aimed-at enemy's bar stays after the crosshair leaves
EnemyBars.Size = UDim2.new(3.4, 60, 0.288, 5.1) -- studs + pixels (the bar's 11.8 : 1): shrinks with distance, stays readable
EnemyBars.Lift = 0.55 -- studs above the head-top attachment
EnemyBars.TeamMax = 9 -- (2026-10-10) teammates' bars at once (a 10 v 10 team), the most hurt first
EnemyBars.TeamFullAt = 0.995 -- (2026-10-10) a teammate at or above this HP fraction counts as healed: no bar
EnemyBars.RayPeriod = 0.1 -- (2026-11-12, audit client_ui_hud#1) seconds a line-of-sight answer stands (10 rays a second per combatant)

local FOLDER_NAME = "EnemyHealthbars"
local DESIGN_HEIGHT = 39 -- the Figma bar's section height (design px) when the template has no "DH"
local SHOW_RATE = 1 / 0.12
local HIDE_RATE = 1 / 0.18
local FILL_RATE = 14
local GHOST_RATE = 4
local GHOST_DELAY = 0.35
local MIN_STROKE = 0.75
local FLASH_TIME = 0.45 -- (2026-10-07) seconds the hit line takes to fade
local GHOST_COLOR = Color3.fromRGB(236, 233, 228) -- (2026-10-07) the lost part (the video's near-white)
local WHITE = Color3.new(1, 1, 1)
-- (2026-10-11) a teammate's fill: the HUD HealthBar.Fill's shading (white -> light grey -> grey, top to bottom), which
-- tints the fill's colour like on the player's bar
local HEALTH_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(235, 235, 235)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 180, 180)),
})
local HEALTH_LOW = 0.3 -- (2026-10-11) the player's bar glows at this fraction and below (GameplayScreen._stepHealth)

type Fields = {
	_options: Options,
	_store: Store,
	_template: GuiObject?,
	_folder: Folder?,
	_bars: { Bar },
	_teamBars: { Bar }, -- (2026-10-10) the teammates' bars
	_hp: { [number]: number },
	_hurtAt: { [number]: number },
	_before: { [number]: number }, -- (2026-10-07) the HP fraction before the latest loss (a new bar starts there)
	_aimed: number?,
	_aimedAt: { [number]: number }, -- (2026-10-07) when each enemy was last aimed at
	_ray: RaycastParams, -- (2026-10-07) line of sight against the map
	_designHeight: number,
	_rayAt: { [number]: number }, -- (2026-11-12, audit client_ui_hud#1) when each combatant's line of sight was last cast (frame clock)
	_rayHit: { [number]: boolean }, -- the answer then: the map was in the way
	_rayMap: Instance?, -- the map the ray's filter holds
	_away: boolean, -- (2026-11-12, audit client_ui_hud#3) Hide ran and no Step since: every bar is already off
}

export type EnemyBars = typeof(setmetatable({} :: Fields, EnemyBars))

local function clamp01(x: number): number
	if x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end

local function approach(value: number, target: number, rate: number, dt: number): number
	local step = rate * dt
	if math.abs(target - value) <= step then
		return target
	end
	return value + math.sign(target - value) * step
end

function EnemyBars.new(options: Options): EnemyBars
	local template = options.Template
	local designHeight = if template ~= nil then template:GetAttribute("DH") else nil
	local fields: Fields = {
		_options = options,
		_store = options.Store,
		_template = template,
		_folder = nil,
		_bars = {},
		_teamBars = {},
		_hp = {},
		_hurtAt = {},
		_before = {},
		_aimed = nil,
		_aimedAt = {},
		_ray = RaycastParams.new(),
		_designHeight = if type(designHeight) == "number" and designHeight > 0 then designHeight else DESIGN_HEIGHT,
		_rayAt = {},
		_rayHit = {},
		_rayMap = nil,
		_away = false,
	}
	return setmetatable(fields, EnemyBars)
end

-- The viewer's hit on `victimId` (CombatFeedback): its bar shows at once.
function EnemyBars.OnHit(self: EnemyBars, victimId: number, now: number)
	self._hurtAt[victimId] = now
end

local function newBar(self: EnemyBars, index: number, kind: string): Bar?
	local template = self._template
	local parent = self._options.Parent
	if template == nil or parent == nil then
		return nil
	end
	local folder = self._folder
	if folder == nil or folder.Parent == nil then
		local made = Instance.new("Folder")
		made.Name = FOLDER_NAME
		made.Parent = parent
		folder = made
		self._folder = made
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = (if kind == "Team" then "TeamBar" else "EnemyBar") .. index
	gui.Size = EnemyBars.Size
	gui.StudsOffsetWorldSpace = Vector3.new(0, EnemyBars.Lift, 0)
	gui.AlwaysOnTop = true -- (2026-10-07) never hidden by hats / guns / props; walls hide it by line of sight
	gui.LightInfluence = 0
	gui.MaxDistance = EnemyBars.MaxDistance
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.Active = false
	gui.Enabled = false
	local root = template:Clone()
	root.Name = "Health"
	root.Visible = true
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Rotation = 0
	for _, name in { "TouchPosition", "TouchSize" } do
		root:SetAttribute(name, nil)
	end
	local scale = Instance.new("UIScale")
	scale.Name = "BarScale"
	scale.Scale = 0
	scale.Parent = root
	root.Parent = gui
	local fill: GuiObject? = nil
	local found = root:FindFirstChild("Fill", true)
	if found ~= nil and found:IsA("GuiObject") then
		fill = found
	end
	local ghost: GuiObject? = nil
	local authored = root:FindFirstChild("Ghost", true)
	if authored ~= nil and authored:IsA("GuiObject") then
		ghost = authored
	elseif fill ~= nil then
		local fillObject = fill :: GuiObject
		fillObject.ZIndex = 2
		local frame = Instance.new("Frame")
		frame.Name = "Ghost"
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = GHOST_COLOR
		frame.BackgroundTransparency = 0.05
		frame.AnchorPoint = fillObject.AnchorPoint
		frame.Position = fillObject.Position
		frame.Size = fillObject.Size
		frame.ZIndex = 1
		local corner = fillObject:FindFirstChildOfClass("UICorner")
		if corner ~= nil then
			corner:Clone().Parent = frame
		end
		frame.Parent = fillObject.Parent
		ghost = frame
	end
	local nameLabel: TextLabel? = nil
	local foundName = root:FindFirstChild("PlayerName", true)
	if foundName ~= nil and foundName:IsA("TextLabel") then
		nameLabel = foundName
	end
	local flash: GuiObject? = nil
	local flashLooks: { { Object: GuiObject, Base: number } } = {}
	local foundFlash = root:FindFirstChild("Flash", true)
	if foundFlash ~= nil and foundFlash:IsA("GuiObject") then
		flash = foundFlash
		for _, part in { foundFlash :: Instance, table.unpack(foundFlash:GetDescendants()) } do
			if part:IsA("GuiObject") and part.BackgroundTransparency < 1 then
				table.insert(flashLooks, { Object = part, Base = part.BackgroundTransparency })
			end
		end
		foundFlash.Visible = false
	end
	local strokes: { UIStroke } = {}
	local shadows: { UIShadow } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("UIStroke") then
			table.insert(strokes, descendant)
		elseif descendant:IsA("UIShadow") then
			table.insert(shadows, descendant)
		end
	end
	gui.Parent = folder
	local fillGradient = if fill ~= nil then (fill :: GuiObject):FindFirstChildOfClass("UIGradient") else nil
	if kind == "Team" and fillGradient ~= nil then
		fillGradient.Color = HEALTH_SHADE -- (2026-10-11) the player's bar's shading; colorTeam sets the colour
	end
	local glow = if flash ~= nil then (flash :: GuiObject):FindFirstChild("Glow") else nil
	return {
		Gui = gui,
		Root = root,
		Fill = fill,
		Ghost = ghost,
		Name = nameLabel,
		Flash = flash,
		FlashLooks = flashLooks,
		FlashAt = -math.huge,
		Scale = scale,
		Strokes = strokes,
		Shadows = shadows,
		Id = nil,
		Shown = 0,
		Fraction = 1,
		GhostFraction = 1,
		GhostHoldUntil = 0,
		Factor = -1,
		Adornee = nil,
		Glow = if glow ~= nil and glow:IsA("GuiObject") then glow else nil,
		Tint = nil,
	}
end

--[[
	(2026-10-11) A teammate's bar in the player's health colours (GameplayScreen._stepHealth's look): the colour of the
	SHOWN fill, so it sweeps green -> red while the bar drains; at HEALTH_LOW and below the same gentle glow toward
	white; the hit line's glow is the colour toward white. (Was the team's ink, 2026-10-10.)
]]
local function colorTeam(bar: Bar, now: number)
	local fill = bar.Fill
	if fill == nil then
		return
	end
	local base = GameplayScreen.healthColor(bar.Fraction)
	local color = base
	if bar.Fraction <= HEALTH_LOW then
		local pulse = GameplayScreen.HealthPulse
		color = base:Lerp(WHITE, pulse + pulse * math.sin(now * 8))
	end
	bar.Tint = color
	if fill.BackgroundColor3 ~= color then
		fill.BackgroundColor3 = color
	end
	local glow = bar.Glow
	if glow ~= nil then
		local tint = base:Lerp(WHITE, 0.45)
		if glow.BackgroundColor3 ~= tint then
			glow.BackgroundColor3 = tint
		end
	end
end

-- A fill (centre- or left-anchored) at `fraction` of its bar, growing from the left edge.
local function placeFill(fill: GuiObject?, fraction: number)
	if fill == nil then
		return
	end
	local anchor = fill.AnchorPoint.X
	local size = UDim2.new(fraction, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
	local position = UDim2.new(fraction * anchor, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
	if fill.Size ~= size then
		fill.Size = size
	end
	if fill.Position ~= position then
		fill.Position = position
	end
	local visible = fraction > 0.005
	if fill.Visible ~= visible then
		fill.Visible = visible
	end
end

-- (2026-10-07) The hit line: at the fill's edge, bright at the hit, fading out over FLASH_TIME.
local function placeFlash(bar: Bar, now: number)
	local flash = bar.Flash
	if flash == nil then
		return
	end
	local age = now - bar.FlashAt
	local alpha = if age >= 0 and age < FLASH_TIME then 1 - age / FLASH_TIME else 0
	alpha = alpha * alpha * (3 - 2 * alpha) -- smoothstep: a bright hold, then a soft fade
	local visible = alpha > 0.01
	if flash.Visible ~= visible then
		flash.Visible = visible
	end
	if not visible then
		return
	end
	local position = UDim2.new(bar.Fraction, 0, flash.Position.Y.Scale, flash.Position.Y.Offset)
	if flash.Position ~= position then
		flash.Position = position
	end
	for _, look in bar.FlashLooks do
		look.Object.BackgroundTransparency = 1 - (1 - look.Base) * alpha
	end
end

-- The outline and drop shadow follow the bar's size on screen (UiScale's rule for the design pixels).
local function scaleLooks(bar: Bar, designHeight: number)
	local height = bar.Gui.AbsoluteSize.Y
	if height <= 0 then
		return
	end
	local factor = height / designHeight
	if bar.Factor > 0 and math.abs(factor - bar.Factor) < bar.Factor * 0.03 then
		return
	end
	bar.Factor = factor
	for _, stroke in bar.Strokes do
		local base = stroke:GetAttribute("BaseThickness")
		if type(base) == "number" then
			stroke.Thickness = math.max(base * factor, MIN_STROKE)
		end
	end
	for _, shadow in bar.Shadows do
		local offset = shadow:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			shadow.Offset = UDim2.fromOffset(math.round(offset.X * factor), math.max(math.round(offset.Y * factor), if offset.Y ~= 0 then 1 else 0))
		end
		local spread = shadow:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			local px = math.max(math.round(spread * factor), if spread ~= 0 then 1 else 0)
			shadow.Spread = UDim2.fromOffset(px, px)
		end
	end
end

type Candidate = { Id: number, Attachment: Attachment, Fraction: number, Rank: number }

local stepBars: (self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number) -> ()

-- (2026-10-07) Whether the map hides `position` from `eye` (characters, bars and effects never do). Without a
-- map (Studio specs) nothing does.
local function blocked(self: EnemyBars, eye: Vector3, position: Vector3, id: number, now: number): boolean
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil then
		return false
	end
	-- (2026-11-12, audit client_ui_hud#1) one ray per combatant per RayPeriod (10 a second), not every frame: the last
	-- answer stands until then (a bar shows / hides up to 0.1 s late at a wall's edge); the filter is set once per map
	-- instead of a new table per ray
	local castAt = self._rayAt[id]
	if castAt ~= nil and now >= castAt and now - castAt < EnemyBars.RayPeriod then
		return self._rayHit[id] == true
	end
	local params = self._ray
	if self._rayMap ~= map then
		self._rayMap = map
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
	end
	local direction = position - eye
	local result = Workspace:Raycast(eye, direction * 0.97, params)
	self._rayAt[id] = now
	self._rayHit[id] = result ~= nil
	return result ~= nil
end

function EnemyBars.Step(self: EnemyBars, frame: FrameInfo)
	self._away = false -- (2026-11-12, audit client_ui_hud#3) bars may show again (the next Hide hides them)
	-- (2026-11-12, audit client_ui_hud#40) the bars' folder was destroyed from outside: its pooled BillboardGuis died
	-- with it, so both pools start over (newBar makes a new folder); else no bar would show again until a rebuild
	local folder = self._folder
	if folder ~= nil and folder.Parent == nil then
		self._folder = nil
		table.clear(self._bars)
		table.clear(self._teamBars)
	end
	local store = self._store
	local now = frame.Now
	local dt = math.max(frame.Dt, 0)
	local camera = frame.Camera
	local attach = self._options.Attachment
	local localId = store.Player.CombatantId
	local localTeam = store:LocalTeam()
	-- HP drops (anyone's hits) keep a bar up for a while
	for id, entry in store.Combatants do
		local last = self._hp[id]
		if last ~= nil and entry.HP < last - 0.5 then
			self._hurtAt[id] = now
			self._before[id] = clamp01(last / math.max(entry.MaxHP, 1))
		end
		self._hp[id] = entry.HP
	end
	local candidates: { Candidate } = {}
	local teamCandidates: { Candidate } = {} -- (2026-10-10) hurt teammates
	local aimed: number? = nil
	local bestAim = math.huge
	local viewport = if camera ~= nil then camera.ViewportSize else Vector2.zero
	if attach ~= nil and camera ~= nil and viewport.Y > 0 then
		local eye = camera.CFrame.Position
		for id, entry in store.Combatants do
			if id == localId or not entry.Present or not entry.Alive or entry.HP <= 0 then
				continue
			end
			-- (2026-10-10) a teammate: only while below full health (then the same visibility rules, never aimed at)
			local teammate = localTeam ~= 0 and entry.TeamId == localTeam
			local fraction = clamp01(entry.HP / math.max(entry.MaxHP, 1))
			if teammate and fraction >= EnemyBars.TeamFullAt then
				continue
			end
			local ok, info = pcall(CharacterState.GetInfo, entry.State)
			if ok and info ~= nil and info.Submerged then
				continue -- swimming hidden in its ink
			end
			local squid = ok and info ~= nil and info.Form == "Squid"
			local anchor = attach(id, if squid then "SquidTop" else "HeadTop") or attach(id, "HeadTop")
			if anchor == nil then
				continue
			end
			local position = anchor.WorldPosition
			if (position - eye).Magnitude > EnemyBars.MaxDistance then
				continue
			end
			local point, onScreen = camera:WorldToViewportPoint(position)
			if not onScreen or point.Z <= 0 then
				continue
			end
			if blocked(self, eye, position, id, now) then
				continue -- (2026-10-07) behind a wall
			end
			if teammate then
				table.insert(teamCandidates, { Id = id, Attachment = anchor, Fraction = fraction, Rank = fraction })
				continue
			end
			-- (2026-10-07) aimed at: under the crosshair (AimAssist), or near it while the reticle says hostile
			local body = attach(id, if squid then "SquidBody" else "Chest") or anchor
			local aim = camera:WorldToViewportPoint(body.WorldPosition)
			local distance = (Vector2.new(aim.X, aim.Y) - viewport / 2).Magnitude / viewport.Y
			local radius = if frame.Aiming then EnemyBars.AimRadius else EnemyBars.AimAssist
			if aim.Z > 0 and distance < radius and distance < bestAim then
				bestAim = distance
				aimed = id
			end
			local hurt = self._hurtAt[id]
			local lastAim = self._aimedAt[id]
			local recent = (hurt ~= nil and now - hurt <= EnemyBars.Linger)
				or (lastAim ~= nil and now - lastAim <= EnemyBars.AimLinger)
			table.insert(candidates, {
				Id = id,
				Attachment = anchor,
				Fraction = fraction,
				Rank = if recent then now - math.max(hurt or -math.huge, lastAim or -math.huge) else math.huge,
			})
		end
	end
	self._aimed = aimed
	if aimed ~= nil then
		self._aimedAt[aimed] = now
	end
	-- the shown set: the aimed enemy first, then the most recently hurt
	local wanted: { [number]: Candidate } = {}
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		local aAim = if a.Id == aimed then 0 else 1
		local bAim = if b.Id == aimed then 0 else 1
		if aAim ~= bAim then
			return aAim < bAim
		end
		return a.Rank < b.Rank
	end)
	local count = 0
	for _, candidate in candidates do
		if count >= EnemyBars.Max then
			break
		end
		if candidate.Id == aimed or candidate.Rank < math.huge then
			wanted[candidate.Id] = candidate
			count += 1
		end
	end
	stepBars(self, self._bars, wanted, EnemyBars.Max, "Enemy", now, dt)
	-- (2026-10-10) the teammates' bars: the most hurt first ((2026-10-11) in the player's health colours)
	table.sort(teamCandidates, function(a: Candidate, b: Candidate): boolean
		if a.Rank ~= b.Rank then
			return a.Rank < b.Rank
		end
		return a.Id < b.Id
	end)
	local teamWanted: { [number]: Candidate } = {}
	for index, candidate in teamCandidates do
		if index > EnemyBars.TeamMax then
			break
		end
		teamWanted[candidate.Id] = candidate
	end
	stepBars(self, self._teamBars, teamWanted, EnemyBars.TeamMax, "Team", now, dt)
end

--[[
	(2026-10-10, from Step) One pool of bars (the enemies' or the teammates'): bars keep their combatant, free bars take
	new ones (at most `max`), then every bar grows / shrinks, drains, ghosts and flashes.
]]
function stepBars(self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number)
	local store = self._store
	-- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) off: the bars without the names above them
	local names = SettingsReaders == nil or SettingsReaders.flag("ShowNametags", true) == true
	-- bars keep their combatant; free bars take new ones
	local held: { [number]: Bar } = {}
	for _, bar in bars do
		if bar.Id ~= nil and wanted[bar.Id :: number] ~= nil then
			held[bar.Id :: number] = bar
		end
	end
	for id, candidate in wanted do
		if held[id] == nil then
			local free: Bar? = nil
			for _, bar in bars do
				if (bar.Id == nil or wanted[bar.Id :: number] == nil) and bar.Shown <= 0 then
					free = bar
					break
				end
			end
			if free == nil and #bars < max then
				free = newBar(self, #bars + 1, kind)
				if free ~= nil then
					table.insert(bars, free)
				end
			end
			if free ~= nil then
				free.Id = id
				free.FlashAt = -math.huge
				-- (2026-10-07) a bar that shows for a fresh hit starts from the health before it, so the first hit
				-- drains, ghosts and flashes like the others
				local hurt = self._hurtAt[id]
				local before = self._before[id]
				local start = if hurt ~= nil and before ~= nil and now - hurt < 0.5 then math.max(before, candidate.Fraction) else candidate.Fraction
				if free.Name ~= nil then
					local name = store:Name(id)
					;(free.Name :: TextLabel).Text = if type(name) == "string" then name else ""
				end
				free.Fraction = start
				free.GhostFraction = start
				free.GhostHoldUntil = 0
				held[id] = free
			end
		end
	end
	for _, bar in bars do
		local candidate = if bar.Id ~= nil then wanted[bar.Id :: number] else nil
		local isHeld = candidate ~= nil and held[candidate.Id] == bar
		-- a splatted or departed combatant's bar goes at once (its puppet may already be recycled)
		local entry = if bar.Id ~= nil then store.Combatants[bar.Id :: number] else nil
		local gone = entry == nil or not entry.Alive or not entry.Present
		bar.Shown = if isHeld then approach(bar.Shown, 1, SHOW_RATE, dt)
			elseif gone then 0
			else approach(bar.Shown, 0, HIDE_RATE, dt)
		if isHeld and candidate ~= nil then
			if bar.Adornee ~= candidate.Attachment then
				bar.Adornee = candidate.Attachment
				bar.Gui.Adornee = candidate.Attachment
			end
			local target = candidate.Fraction
			if target < bar.Fraction - 1e-3 and bar.GhostFraction <= bar.Fraction + 1e-3 then
				bar.GhostFraction = bar.Fraction -- a new loss: the ghost holds the old value a moment
				bar.GhostHoldUntil = now + GHOST_DELAY
			end
			if target < bar.Fraction - 1e-3 then
				bar.FlashAt = now -- (2026-10-07) every hit flashes the line
			end
			bar.Fraction = approach(bar.Fraction, target, FILL_RATE * math.max(math.abs(target - bar.Fraction), 0.05), dt)
			if now >= bar.GhostHoldUntil then
				bar.GhostFraction = approach(bar.GhostFraction, bar.Fraction, GHOST_RATE * math.max(bar.GhostFraction - bar.Fraction, 0.05), dt)
			end
			if bar.GhostFraction < bar.Fraction then
				bar.GhostFraction = bar.Fraction
			end
		end
		local shown = bar.Shown > 0
		if not shown and bar.Id ~= nil and not isHeld then
			bar.Id = nil
			bar.Adornee = nil
			bar.Gui.Adornee = nil
		end
		if bar.Gui.Enabled ~= shown then
			bar.Gui.Enabled = shown
		end
		if shown then
			local grow = 1 - (1 - bar.Shown) ^ 3
			bar.Scale.Scale = grow
			local label = bar.Name -- (2026-11-18) SHOW NAMETAGS
			if label ~= nil and label.Visible ~= names then
				label.Visible = names
			end
			placeFill(bar.Fill, bar.Fraction)
			placeFill(bar.Ghost, bar.GhostFraction)
			if kind == "Team" then
				colorTeam(bar, now) -- (2026-10-11)
			end
			placeFlash(bar, now)
			scaleLooks(bar, self._designHeight)
		end
	end
end

-- Every bar away at once (the HUD hides: the map, a menu, the death screen); (2026-10-10) the teammates' too.
function EnemyBars.Hide(self: EnemyBars)
	-- (2026-11-12, audit client_ui_hud#3) MatchHud calls this every frame while the HUD is away: after the first call
	-- every bar is already off (only Step shows bars again), so the other frames write nothing
	if self._away then
		return
	end
	self._away = true
	for _, pool in { self._bars, self._teamBars } do
		for _, bar in pool do
			bar.Shown = 0
			bar.Id = nil
			bar.Adornee = nil
			bar.Gui.Adornee = nil
			if bar.Gui.Enabled then
				bar.Gui.Enabled = false
			end
		end
	end
	self._aimed = nil
	table.clear(self._aimedAt) -- (2026-10-07)
end

export type BarView = { Id: number, Fill: number, Shown: number, Ghost: number, Flash: boolean, Name: string?, Tint: Color3? }

export type Inspection = {
	Bars: { BarView }, -- the enemies'
	Team: { BarView }, -- (2026-10-10) the teammates'
	Aimed: number?,
}

local function viewsOf(pool: { Bar }): { BarView }
	local bars: { BarView } = {}
	for _, bar in pool do
		if bar.Id ~= nil and bar.Gui.Enabled then
			table.insert(bars, {
				Id = bar.Id :: number,
				Fill = math.floor(bar.Fraction * 100 + 0.5) / 100,
				Shown = math.floor(bar.Shown * 100 + 0.5) / 100,
				Ghost = math.floor(bar.GhostFraction * 100 + 0.5) / 100, -- (2026-10-07)
				Flash = bar.Flash ~= nil and (bar.Flash :: GuiObject).Visible,
				Name = if bar.Name ~= nil then (bar.Name :: TextLabel).Text else nil,
				Tint = bar.Tint,
			})
		end
	end
	table.sort(bars, function(a, b)
		return a.Id < b.Id
	end)
	return bars
end

function EnemyBars.Inspect(self: EnemyBars): Inspection
	return { Bars = viewsOf(self._bars), Team = viewsOf(self._teamBars), Aimed = self._aimed }
end

-- (2026-11-12, audit client_ui_hud#14) A new match (MatchHud's noteMatch): the per-combatant memory starts over, so
-- ids the store has dropped (combatant ids are never reused) leave these tables too
function EnemyBars.Reset(self: EnemyBars)
	table.clear(self._hp)
	table.clear(self._hurtAt)
	table.clear(self._before)
	table.clear(self._aimedAt)
	table.clear(self._rayAt)
	table.clear(self._rayHit)
	self._aimed = nil
end
function EnemyBars.Destroy(self: EnemyBars)
	local folder = self._folder
	if folder ~= nil then
		folder:Destroy()
		self._folder = nil
	end
	table.clear(self._bars)
	table.clear(self._teamBars)
end

return EnemyBars
