-- (V1's stepSplat, unchanged except that RESPAWN NOW's green droplets leave from the SPAWN button) The Splat motion:
-- the hit, the drips' cycles and let-go drops, and the droplets, `t` s after the splat.
local function stepSplat(self: DeathScreen, view: View, t: number, now: number, reduced: boolean)
	local ink = self._inkColor or WHITE
	local hit = view.Hit
	if hit ~= nil then
		local scale, alpha = DeathScreenModule.splatHit(t, reduced)
		local shown = alpha > 0.002
		if hit.Visible ~= shown then
			hit.Visible = shown
		end
		if shown then
			local size = view.Gui.AbsoluteSize
			local side = math.sqrt(size.X * size.X + size.Y * size.Y) / 2 / SPLAT_HIT_VALLEY * 1.04 * scale
			hit.Size = UDim2.fromOffset(side, side)
			hit.ImageColor3 = ink
			hit.ImageTransparency = 1 - alpha
		end
	end
	for _, drip in view.Drips do
		if reduced or drip.Grow == nil or drip.Parts == nil then
			placeDrip(drip, 1)
			placeFall(drip, nil, 1)
		else
			local length, bulb, fallAge, reach = DeathScreenModule.dripCycle(t, drip.Start, drip.Key)
			placeDrip(drip, length, bulb)
			placeFall(drip, fallAge, reach)
		end
	end
	local spray, fx = view.Spray, view.Fx
	if spray == nil or fx == nil then
		return
	end
	local origin = fx.AbsolutePosition
	local size = fx.AbsoluteSize
	local launched = view.Launched
	if not launched.Glass and t >= InkSplat.scaled(SPLAT_GLASS_AT) and size.X > 0 then
		launched.Glass = true
		local across = size.X * 0.415
		spray:Launch(now, size / 2, across, ink, {
			Count = SPLAT_GLASS_COUNT,
			Start = 1,
			Distance = { -0.06, -0.17 },
			Size = { 12, 30 },
			Squash = size.Y * 0.37 / across,
			Hold = 99, -- they stick to the glass until the respawn
			Drag = 16,
		}, reduced)
	end
	local splat = view.Splat
	if not launched.Card and t >= InkSplat.scaled(SPLAT_CARD_DROPS_AT) and splat ~= nil then
		launched.Card = true
		local centre = splat.AbsolutePosition + splat.AbsoluteSize / 2 - origin
		spray:Launch(now, centre, splat.AbsoluteSize.X * 0.42, ink, { Count = 8, Distance = { 0.12, 0.5 }, Size = { 12, 26 }, Hold = 0.45 }, reduced)
	end
	local button = view.Button
	if self._readyAt ~= nil and not launched.Ready and button ~= nil then
		launched.Ready = true
		local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - origin
		spray:Launch(now, centre, button.AbsoluteSize.X * 0.4, READY_GREEN, {
			Count = 4,
			Arc = math.pi,
			Direction = -math.pi / 2,
			Distance = { 0.1, 0.4 },
			Size = { 10, 18 },
			Hold = 0.3,
		}, reduced)
	end
	spray:Step(now)
end

-- The weapon line, the name, the tag, the headshot, the paint and the gun for `info` (Show and Update).
local function applyInfo(self: DeathScreen, info: DeathInfo)
	local nameLine = V1.headlineFor(info :: any)
	self._headline = nameLine
	local line = DeathScreenV2.lineFor(info)
	self._line = line
	self._killerId = if info.KillerName ~= nil and info.KillerName ~= "" then info.KillerId else nil
	local view = self._view
	if view == nil then
		return
	end
	local ink = info.Color
	paint(view, ink)
	self._inkColor = ink
	setTexts(view.Name, nameLine)
	local lineLabel = view.Line
	if lineLabel ~= nil then
		setTexts(lineLabel, line)
		lineLabel.Visible = line ~= ""
	end
	if view.Tag ~= nil then
		view.Tag.Visible = nameLine ~= "Splatted!"
	end
	for _, image in view.Tinted do
		image.ImageColor3 = ink -- white art: exactly the killer's ink
	end
	local photo = view.Photo
	if photo ~= nil then
		local userId = info.KillerUserId
		local headshot = if type(userId) == "number" and userId > 0
			then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(userId))
			else ""
		photo.Image = headshot
		photo.Visible = headshot ~= ""
		if view.Glyph ~= nil then
			(view.Glyph :: GuiObject).Visible = headshot == ""
		end
	end
	local item, kind = DeathScreenV2.gunFor(info, hasModel)
	local current = self._gun
	if current.Item ~= item or current.Kind ~= kind or current.Skin ~= info.KillerSkin then
		self._gun = setGun(view, item, kind, info.KillerSkin)
	end
	if view.Health ~= nil then
		(view.Health :: GuiObject).Visible = self._killerId ~= nil
	end
end

-- Shows / hides the screen through the host (UiScreens) only when that changes (V1).
local function setShown(self: DeathScreen, shown: boolean, instant: boolean?)
	if self._shown == shown then
		return
	end
	self._shown = shown
	local setter = self._host.SetShown
	if setter ~= nil then
		setter(shown, instant)
	else
		local view = self._view
		if view ~= nil then
			view.Gui.Enabled = shown
		end
	end
end

local function ensureView(self: DeathScreen): View?
	if self._view ~= nil then
		return self._view
	end
	local gui = self._source()
	if gui == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreenV2: the designer's SplattedScreen is not bound; the splatted screen is off")
		end
		return nil
	end
	local ok, built = pcall(build, gui)
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreenV2: the screen could not be used: " .. tostring(built))
		end
		return nil
	end
	local view = built :: View
	self._view = view
	local button = view.Button
	if button ~= nil then
		-- V1's press cues: confirm when it respawns, the error cue while it waits; UiFx gives the hover / press scale
		-- (2026-10-18) Jelly mode: UiFx keeps still and the binder plays the lobby's hover / press, as LobbyScreen.Hud
		local jelly = view.Jelly ~= nil
		local options: any = if jelly
			then { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = false, HoverSound = false }
			else { Sound = false, HoverSound = false }
		local handle = UiFx.Button(button, options)
		if jelly and (handle :: any).StateChanged ~= nil then
			table.insert(
				self._connections,
				((handle :: any).StateChanged :: any):Connect(function(visual: string)
					local hot = visual == "Hot" or visual == "Pressed"
					if hot == self._hoverHot then
						return
					end
					self._hoverHot = hot
					if hot then
						self._hoverSince = self._lastNow
						self._hoverLeftAt = nil
					else
						self._hoverLeftAt = self._lastNow
					end
				end)
			)
		end
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				if self:TryRespawnNow(nil) then
					UiFx.PlaySound(UiFx.Sounds.Confirm)
				elseif self._info ~= nil and self._respawnState == "Waiting" then
					UiFx.PlaySound(UiFx.Sounds.Error)
				end
			end)
		)
	end
	self:SetRespawnKey(self._respawnKey)
	return view
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

local NO_GUN = table.freeze({ Item = nil, Kind = nil, Skin = nil, Model = false, Image = "" })

local function resetDeath(self: DeathScreen)
	self._pendingAt = nil
	self._pressedAt = -math.huge
	self._countShown = false
	self._countText = ""
	self._countPhase = ""
	self._bumpAt = -math.huge
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._readyAt = nil
	self._respawning = false
	self._promptShown = false
	self._autoText = ""
	self._glintAt = nil
	self._hp = 0
	self._hpFrom = 0
	self._hpTarget = 0
	self._hpAt = -math.huge
	self._hpGhostFrom = 0
	self._hpGhostAt = -math.huge
	self._hpKnown = false
	self._hpPresent = false
	self._downAt = nil
	self._keyShown = false
	self._shine = false
	self._titleAt = -math.huge
	self._splashedAt = -math.huge
	self._grey = 1
	if self._jellyShine ~= nil then
		self._jellyShine:Destroy()
		self._jellyShine = nil
	end
end

-- `source` returns the screen to drive in place (MatchHud: the UiScreens clone; specs: a detached copy).
function DeathScreenV2.new(host: Host, source: () -> ScreenGui?): DeathScreen
	local self = {
		Design = "V2",
		Show = DeathScreenV2.Show,
		Update = DeathScreenV2.Update,
		Hide = DeathScreenV2.Hide,
		IsShowing = function(self: DeathScreen): boolean
			return self._info ~= nil
		end,
		GetTint = function(self: DeathScreen): number
			return self._tint
		end,
		GetHeadline = function(self: DeathScreen): string
			return self._headline
		end,
		SetHintKey = DeathScreenV2.SetHintKey,
		SetRespawnKey = DeathScreenV2.SetRespawnKey,
		TryRespawnNow = DeathScreenV2.TryRespawnNow,
		WantsCursor = function(self: DeathScreen): boolean
			return self._promptShown
		end,
		Inspect = DeathScreenV2.Inspect,
		Step = DeathScreenV2.Step,
		Destroy = DeathScreenV2.Destroy,
		_host = host,
		_source = source,
		_view = nil,
		_warned = false,
		_shown = false,
		_connections = {},
		_info = nil,
		_headline = "",
		_line = "",
		_shownAt = -math.huge,
		_lastNow = 0,
		_tint = 0,
		_flood = OFF_SCREEN,
		_inkColor = nil,
		_countText = "",
		_countPhase = "",
		_countShown = false,
		_bumpAt = -math.huge,
		_pendingAt = nil,
		_pressedAt = -math.huge,
		_respawnState = "Hidden",
		_readyAt = nil,
		_respawning = false,
		_buttonText = "",
		_buttonFace = nil,
		_hintKey = "",
		_respawnKey = Catalog.key("KeyboardMouse", "Jump"),
		_promptShown = false,
		_autoText = "",
		_gun = NO_GUN,
		_glintAt = nil,
		_killerId = nil,
		_hp = 0,
		_hpFrom = 0,
		_hpTarget = 0,
		_hpAt = -math.huge,
		_hpGhostFrom = 0,
		_hpGhostAt = -math.huge,
		_hpKnown = false,
		_hpPresent = false,
		_downAt = nil,
		_keyShown = false,
		_shine = false,
		_hoverHot = false,
		_hoverSince = -math.huge,
		_hoverLeftAt = nil,
		_titleAt = -math.huge,
		_splashedAt = -math.huge,
		_grey = 1,
		_jellyShine = nil,
	} :: DeathScreen
	ensureView(self)
	return self
end

function DeathScreenV2.Show(self: DeathScreen, info: DeathInfo, now: number)
	self._info = info
	self._shownAt = now
	self._lastNow = now
	resetDeath(self)
	local view = ensureView(self)
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		for _, drip in view.Drips do
			placeDrip(drip, 0)
		end
		resetSplat(view)
		table.clear(view.Fades)
		if view.Down ~= nil then
			(view.Down :: GuiObject).Visible = false
		end
		if view.Photo ~= nil then
			(view.Photo :: ImageLabel).ImageColor3 = WHITE
		end
		if view.Glint ~= nil then
			(view.Glint :: ImageLabel).Visible = false
		end
		if view.Shine ~= nil then
			(view.Shine :: GuiObject).Visible = false
		end
		if view.KeyCap ~= nil then
			(view.KeyCap :: GuiObject).Visible = false
		end
	end
	applyInfo(self, info)
end

function DeathScreenV2.Update(self: DeathScreen, info: DeathInfo)
	if self._info == nil then
		return
	end
	self._info = info
	applyInfo(self, info) -- the gun picture is only redone when the item / skin changes; the HP bar keeps its state
end

-- Gone (`instant`: no fade, the respawn cover hides the swap).
function DeathScreenV2.Hide(self: DeathScreen, instant: boolean?)
	self._info = nil
	resetDeath(self)
	setShown(self, false, instant)
	local view = self._view
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		resetSplat(view)
	end
end

-- No Super Jump hint on this design (D9): kept for MatchHud, which writes the map key on every device change.
function DeathScreenV2.SetHintKey(self: DeathScreen, key: string)
	self._hintKey = key
end

function DeathScreenV2.SetRespawnKey(self: DeathScreen, key: string)
	self._respawnKey = key
	local view = self._view
	if view == nil then
		return
	end
	if view.KeyText ~= nil then
		(view.KeyText :: TextLabel).Text = key
	end
	-- (2026-10-18) the lobby's key cap is square: a longer key ("SPACE") widens it
	local jelly = view.Jelly
	local cap = view.KeyCap
	if jelly ~= nil and cap ~= nil and jelly.KeyHomeSize ~= nil then
		local wide = if (utf8.len(key) or #key) > 2 then JELLY_WIDE_KEY else 1
		local home = jelly.KeyHomeSize :: UDim2
		cap.Size = UDim2.new(home.X.Scale * wide, home.X.Offset, home.Y.Scale, home.Y.Offset)
		local ratio = cap:FindFirstChildOfClass("UIAspectRatioConstraint")
		if ratio ~= nil then
			ratio.AspectRatio = wide
		end
	end
end

-- RESPAWN NOW (SPAWN click / tap, or the Jump input through MatchHud:TryRespawnNow): true when a request left (V1).
function DeathScreenV2.TryRespawnNow(self: DeathScreen, now: number?): boolean
	if self._info == nil or self._respawnState ~= "Ready" then
		return false
	end
	local at = now or self._lastNow
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and at - pendingAt < PENDING_TIMEOUT then
		return false
	end
	local request = self._host.RequestRespawnNow
	if request == nil then
		return false
	end
	local canRespawn = self._host.CanRespawn
	if canRespawn ~= nil and not canRespawn() then
		return false -- the respawn transition is already under way
	end
	self._pendingAt = at
	self._pressedAt = at
	local ok, err = pcall(function()
		request()
	end)
	if not ok then
		warn("[UIController] RESPAWN NOW request failed: " .. tostring(err))
	end
	return true
end

function DeathScreenV2.Inspect(self: DeathScreen): Inspection
	local view = self._view
	local firstDrip = if view ~= nil then view.Drips[1] else nil
	local entered = nil
	if view ~= nil and #view.Entrance > 0 then
		local last = DeathScreenModule.entranceEnd(view.Motion)
		last = math.max(last, InkSplat.scaled(ENTER.Spawn) + InkSplat.landEnd(InkSplat.Presets.Panel))
		entered = self._lastNow - self._shownAt >= last
	end
	local gun = self._gun
	return {
		Design = "V2",
		Layout = if view ~= nil then view.Layout else nil,
		Built = view ~= nil,
		Flood = self._flood,
		RespawnNow = self._respawnState,
		Pending = self._pendingAt ~= nil,
		Count = self._countText,
		CountPhase = self._countPhase,
		InkColor = self._inkColor,
		Visible = view ~= nil and self._shown,
		Drip = if firstDrip ~= nil then math.max(firstDrip.Shown, 0) else nil,
		ButtonText = self._buttonText,
		ButtonFace = if self._buttonFace ~= nil then (self._buttonFace :: Color3):ToHex() else nil,
		ReadyAt = self._readyAt,
		Avatar = if view ~= nil and view.Photo ~= nil then (view.Photo :: ImageLabel).Image else nil,
		Entered = entered,
		Motion = if view ~= nil then view.Motion else nil,
		Hit = if view ~= nil and view.Hit ~= nil and (view.Hit :: ImageLabel).Visible
			then 1 - (view.Hit :: ImageLabel).ImageTransparency
			else (if view ~= nil and view.Hit ~= nil then 0 else nil),
		Falling = if view ~= nil then fallingCount(view) else nil,
		Droplets = if view ~= nil and view.Spray ~= nil then (view.Spray :: InkSplat.Spray):Count() else nil,
		AutoText = self._autoText,
		WeaponLine = self._line,
		Gun = { Item = gun.Item, Kind = gun.Kind, Skin = gun.Skin, Model = gun.Model, Image = gun.Image },
		Health = {
			Shown = view ~= nil and view.Health ~= nil and (view.Health :: GuiObject).Visible,
			Fraction = math.floor(self._hp * 1000 + 0.5) / 1000,
			Target = math.floor(self._hpTarget * 1000 + 0.5) / 1000,
			Low = self._hpTarget > 0 and self._hpTarget <= HEALTH_LOW,
			Down = self._downAt ~= nil,
			Present = self._hpPresent,
		},
		KeyCap = self._keyShown,
		Shine = self._shine,
		Jelly = if view ~= nil and view.Jelly ~= nil
			then {
				Hover = self._hoverHot,
				Grey = self._grey,
				Drops = (function(): number
					local n = 0
					for _, drop in (view.Jelly :: JellyView).Drops do
						if drop.Visible then
							n += 1
						end
					end
					return n
				end)(),
			}
			else nil,
	}
end

------------------------------------------------------------------------------------------------
-- Step
------------------------------------------------------------------------------------------------

type Pose = { Scale: number, X: number, Y: number, Rotation: number, Alpha: number, Travel: number }

-- A card part's pose `t` s after the splat. V1's roles keep V1's motion (V1.cardMotion, either style); SPAWN takes the
-- countdown well's; the new parts (PLAN M2-M4) land in the Splat style and fade with the card in the Goo style.
local function roleMotion(view: View, role: string, t: number, reduced: boolean): Pose
	local style = view.Motion
	if role == "Spawn" then
		return DeathScreenModule.cardMotion("Countdown", t, reduced, style) :: any
	elseif role ~= "Gun" and role ~= "Line" and role ~= "Health" then
		return DeathScreenModule.cardMotion(role, t, reduced, style) :: any
	end
	local pose: Pose = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = 1, Travel = 1 }
	if style == "Goo" then
		pose.Alpha = (DeathScreenModule.cardMotion("Card", t, reduced, style) :: any).Alpha
		return pose
	end
	local at = InkSplat.scaled(ENTER[role])
	local u = t - at
	if role == "Line" then
		if reduced then
			pose.Alpha = InkSplat.land(u, InkSplat.Presets.Panel, 1, nil, true).Alpha
		else
			local k = math.clamp(u / InkSplat.scaled(LINE_RISE), 0, 1)
			local rise = 1 - (1 - k) ^ 3
			pose.Y = LINE_RISE_PX / view.CardDesign.Y * (1 - rise)
			pose.Alpha = if u <= 0 then 0 else rise
		end
		return pose
	end
	if role == "Health" then
		local land = InkSplat.land(u, InkSplat.Presets.Panel, 1, nil, reduced)
		pose.Scale, pose.Rotation, pose.Alpha = land.Scale, land.Rotation, land.Alpha
		return pose
	end
	-- the gun: slides in from the right while it lands, then kicks once as it hits (recoil) and settles
	local land = InkSplat.land(u, GUN, -1, nil, reduced)
	pose.Scale, pose.Rotation, pose.Alpha = land.Scale, land.Rotation, land.Alpha
	if not reduced then
		local slide = GUN_SLIDE * (1 - Easing.outCubic(math.clamp(u / InkSplat.scaled(GUN_SLIDE_TIME), 0, 1)))
		local kickAge = u - InkSplat.scaled(GUN.Hit)
		local kick, turn = 0, 0
		if kickAge >= 0 and kickAge < GUN_KICK_TIME then
			local e = (1 - kickAge / GUN_KICK_TIME) ^ 2
			kick, turn = GUN_KICK * e, -GUN_KICK_TURN * e
		end
		pose.X = (slide - kick) / view.CardDesign.X
		pose.Rotation += turn
	end
	return pose
end

-- The card part by part (V1's stepEntrance): places, turns, scales and fades each part from its authored place; the
-- splat group turns and scales about the splat's centre. SPAWN is scaled by Size (`spawnScale` adds the ready punch).
local function stepEntrance(self: DeathScreen, view: View, t: number, reduced: boolean, spawnScale: number)
	local centre = view.SplatCentre
	local aspect = view.CardAspect
	for _, item in view.Entrance do
		local motion = roleMotion(view, item.Role, t, reduced)
		local part = item.Part
		local home = item.Home
		local x, y = home.X.Scale, home.Y.Scale
		local rotation = item.HomeRotation + motion.Rotation
		if item.Role == "Splat" then
			local ox, oy = (x - centre.X) * motion.Scale * aspect, (y - centre.Y) * motion.Scale
			local angle = math.rad(motion.Rotation)
			local cos, sin = math.cos(angle), math.sin(angle)
			x = centre.X + (ox * cos - oy * sin) / aspect
			y = centre.Y + ox * sin + oy * cos
		elseif item.Role == "Droplet" then
			x = centre.X + (x - centre.X) * motion.Travel
			y = centre.Y + (y - centre.Y) * motion.Travel
		end
		local position = UDim2.new(x + motion.X, home.X.Offset, y + motion.Y, home.Y.Offset)
		if part.Position ~= position then
			part.Position = position
		end
		if part.Rotation ~= rotation then
			part.Rotation = rotation
		end
		local scale = item.Scale
		if scale ~= nil then
			scale.Scale = math.max(0.001, motion.Scale)
		else
			local s = math.max(0.001, motion.Scale * spawnScale)
			local size = item.HomeSize
			local sized = UDim2.new(size.X.Scale * s, size.X.Offset * s, size.Y.Scale * s, size.Y.Offset * s)
			if part.Size ~= sized then
				part.Size = sized
			end
		end
		local amount = 1 - motion.Alpha
		if view.Fades[part] ~= amount then
			fade(view, part, amount)
			if item.Role == "Spawn" and view.ButtonLabel ~= nil then
				view.Fades[view.ButtonLabel :: GuiObject] = nil -- the label's own dim goes on top again (stepButton)
			end
			if item.Role == "Spawn" and view.Jelly ~= nil then
				for _, grey in (view.Jelly :: JellyView).Greys do
					view.Fades[grey] = nil -- (2026-10-18) the grey look goes on top again (stepButton)
				end
			end
		end
	end
end

-- V1's ready punch (InkSplat.punch 1.12 with the Splat motion; 1.14 -> 1 in 0.35 s with the Goo one), on SPAWN's Size.
local function readyPunch(self: DeathScreen, view: View, now: number, reduced: boolean): number
	local readyAt = self._readyAt
	if readyAt == nil then
		return 1
	end
	if view.Motion == "Splat" then
		return InkSplat.punch(now - readyAt, 1.12, reduced)
	end
	local k = Easing.progress(now, readyAt, 0.35)
	return if k < 1 then Easing.lerp(1.14, 1, Easing.outBack(k, 2.2)) else 1
end

-- SPAWN (PLAN §6.4, M6-M9): grey while it waits, lime once ready, a shine every 2 s, the key cap, the words.
local function stepButton(self: DeathScreen, view: View, state: RespawnNowState, respawning: boolean, now: number, reduced: boolean)
	local readyAt = self._readyAt
	local ready = state == "Ready" or respawning
	local blend = if ready then (if readyAt ~= nil then math.clamp((now - readyAt) / READY_BLEND, 0, 1) else 1) else 0
	local colors = mixColors(FACE_GREY, FACE_LIME, blend)
	local press = Easing.progress(now, self._pressedAt, PRESS_TIME)
	if press < 1 then
		colors = mixColors(colors, { WHITE, WHITE, WHITE }, 0.6 * (1 - press))
	end
	self._buttonFace = colors[2]
	if view.FaceGradient ~= nil then
		(view.FaceGradient :: UIGradient).Color = colorSequence(colors)
	end
	-- (2026-10-18) Jelly mode: the grey copies over the lobby button fade out as it turns ready (with its entrance fade)
	local jelly = view.Jelly
	self._grey = 1 - blend
	if jelly ~= nil then
		local entering = view.Fades[view.Button :: any] or 0
		local amount = 1 - (1 - entering) * (1 - blend) -- all grey while it waits (blend 0), gone once lime (blend 1)
		for _, grey in jelly.Greys do
			fade(view, grey, amount)
		end
	end
	-- the words: "SPAWN", "SPAWNING..." once asked or once the respawn is under way (V1's "Respawning...")
	local text = if respawning then "SPAWNING..." else "SPAWN"
	if text ~= self._buttonText then
		if self._buttonText ~= "" then
			self._titleAt = now -- (Jelly) the lobby title stamps when its words change
		end
		self._buttonText = text
		setTexts(view.ButtonLabel, text)
	end
	local label = view.ButtonLabel
	if label ~= nil then
		local entering = view.Fades[view.Button :: any] or 0
		local dim = if state ~= "Ready" and not respawning then LABEL_WAIT else 0
		fade(view, label, 1 - (1 - entering) * (1 - dim))
	end
	-- the press area works only when ready (V1)
	if view.Button ~= nil then
		(view.Button :: GuiButton).Active = state == "Ready" and not respawning
	end
	-- the key cap (Jump) pops onto the left end once SPAWN can be pressed
	local keyCap = view.KeyCap
	local keyShown = keyCap ~= nil and self._respawnKey ~= "" and state == "Ready" and not respawning and readyAt ~= nil
	if jelly ~= nil and keyCap ~= nil and self._respawnKey ~= "" and readyAt ~= nil and now - self._pressedAt < 0.22 then
		keyShown = true -- (2026-10-18) the lobby key cap sinks under the press before it goes
	end
	self._keyShown = keyShown
	if keyCap ~= nil then
		if keyCap.Visible ~= keyShown then
			keyCap.Visible = keyShown
		end
		if keyShown and view.KeyScale ~= nil then
			local pop = InkSplat.land((now - (readyAt :: number)) * KEYCAP_SPEED, InkSplat.Presets.Dot, 1, nil, reduced)
			view.KeyScale.Scale = math.max(0.001, pop.Scale)
		end
	end
	-- the shine: the lobby SPAWN's sweep, a 0.8 s pass every 2 s while it can be pressed
	local shine = view.Shine
	local shineOn = false
	if shine ~= nil then
		if state == "Ready" and not respawning and readyAt ~= nil and not reduced then
			local since = now - readyAt - SHINE_AFTER
			if since >= 0 then
				local p = (since % SHINE_EVERY) / SHINE_PASS
				if p < 1 then
					shineOn = true
					if view.ShineGradient ~= nil then
						(view.ShineGradient :: UIGradient).Offset = Vector2.new(-1 + 2 * p, 0)
					end
				end
			end
		end
		if shine.Visible ~= shineOn then
			shine.Visible = shineOn
		end
	end
	self._shine = shineOn
end

-- (2026-10-18) Jelly mode: how hovered the lobby button is (0 .. ~1.1), only while it can be pressed (a hover that
-- started before that counts from the ready time)
local function jellyHover(self: DeathScreen, now: number, reduced: boolean, live: boolean): number
	if reduced or not live or (not self._hoverHot and self._hoverLeftAt == nil) then
		return 0
	end
	local since = math.max(self._hoverSince, self._readyAt or -math.huge)
	return math.min(Jelly.hover(self._hoverHot, since, self._hoverLeftAt or now, now), 1.15)
end

local function setPartSize(p: JellyPart, sx: number, sy: number)
	local b = p.Size
	local size = UDim2.new(b.X.Scale * sx, b.X.Offset * sx, b.Y.Scale * sy, b.Y.Offset * sy)
	if p.Inst.Size ~= size then
		p.Inst.Size = size
	end
end

local function setPartOffset(p: JellyPart, dx: number, dy: number)
	local position = p.Position + UDim2.fromOffset(math.floor(dx * 10 + 0.5) / 10, math.floor(dy * 10 + 0.5) / 10)
	if p.Inst.Position ~= position then
		p.Inst.Position = position
	end
end

-- (2026-10-18) The lobby SPAWN button's motion (LobbyScreen.Hud's SPAWN step): once it can be pressed (`live`) it
-- breathes, its bubbles float, its swirls drift and a shine passes every 2 s; hovered, it wobbles, pushes its side
-- bubbles out, turns its title yellow and drips its two lower drops; a press sinks the key cap and splashes lime.
local function stepJelly(self: DeathScreen, view: View, jelly: JellyView, now: number, reduced: boolean, live: boolean, hover: number)
	local button = view.Button
	if button == nil then
		return
	end
	local k = button.AbsoluteSize.X / JELLY_DESIGN_W -- screen px per lobby design px
	local calm = not reduced
	local idle = if calm and live then 1 else 0
	local since = math.max(self._hoverSince, self._readyAt or -math.huge)
	-- the drops drip only for a hover (one still on, or one that ended and is easing back)
	local hovered = self._hoverHot or self._hoverLeftAt ~= nil
	local hotSince: number? = if hovered and since > -1e8 then since else nil
	-- the jelly breathes; hovered, it wobbles
	local breathe = idle * Jelly.breathe(now)
	local wobble = if calm and live and self._hoverHot then Jelly.wobble(now - since, 0.06, 2.6, 6) else 0
	setPartSize(jelly.Blob, (1 + breathe) * (1 + wobble), (1 - breathe) * (1 - wobble))
	-- the bubbles float; hovered, the side ones push out and the two under it drip
	local blob = jelly.Blob.Inst
	for index, p in jelly.Bubbles do
		local under = index == 5 or index == 6
		local weight = idle * (if under then 1 - math.clamp(hover, 0, 1) else 1)
		local bx, by = Jelly.bob(index, now)
		local ox, oy = bx * weight, by * weight
		local hang = 0
		if under then
			local sx, sy = nil, nil
			if calm and live then
				sx, sy = Jelly.dripPose(index, hotSince, self._hoverLeftAt, now)
			end
			local fy = sy or 1
			setPartSize(p, sx or 1, fy)
			-- the top stays tucked under the jelly: the centre moves down by half the growth (screen px)
			hang = p.Size.Y.Scale * blob.AbsoluteSize.Y * (fy - 1) / 2
		elseif hover > 0 then
			local v = (p.Inst.AbsolutePosition + p.Inst.AbsoluteSize / 2) - (blob.AbsolutePosition + blob.AbsoluteSize / 2)
			if v.Magnitude > 0 then
				v = v.Unit
				ox += v.X * 7 * hover
				oy += v.Y * 7 * hover
			end
		end
		setPartOffset(p, ox * k, oy * k + hang)
	end
	if jelly.Swirls ~= nil then
		setPartOffset(jelly.Swirls :: JellyPart, 2.2 * idle * math.sin(2 * math.pi * now / 5.3) * k, 1.2 * idle * math.cos(2 * math.pi * now / 4.1) * k)
	end
	-- the title: yellow while hovered (kept with reduced motion), a stamp when its words change
	local label = view.ButtonLabel
	local words = if label ~= nil then label:FindFirstChild("Text") else nil
	if words ~= nil and words:IsA("TextLabel") then
		local mix = if calm then math.clamp(hover, 0, 1) else (if live and self._hoverHot then 1 else 0)
		local color = WHITE:Lerp(JELLY_YELLOW, mix)
		if words.TextColor3 ~= color then
			words.TextColor3 = color
		end
	end
	if jelly.TitleScale ~= nil then
		local age = now - self._titleAt
		local stamp = if calm and age >= 0 and age < 3
			then math.max(0.001, InkSplat.land(age * InkSplat.TimeScale, InkSplat.Presets.Stamp, 1).Scale)
			else 1
		;(jelly.TitleScale :: UIScale).Scale = stamp
	end
	-- the key cap sinks under a press
	local cap = view.KeyCap
	if cap ~= nil and jelly.KeyHome ~= nil then
		local sink = if calm then Jelly.keySink(now - self._pressedAt) else 0
		local position = (jelly.KeyHome :: UDim2) + UDim2.fromOffset(0, math.floor(40 * sink * k + 0.5) / 10)
		if cap.Position ~= position then
			cap.Position = position
		end
	end
	-- the two lower drops' droplets, falling while it's hovered
	local used = 0
	if calm and live and hotSince ~= nil then
		for _, index in { 5, 6 } do
			local source = jelly.Bubbles[index]
			if source == nil then
				continue
			end
			for _, age in Jelly.dripFalls(index, hotSince, self._hoverLeftAt, now) do
				local drop = jelly.Drops[used + 1]
				if drop == nil then
					break
				end
				used += 1
				local fallY, alpha = Jelly.dripFall(age)
				local base, size = source.Position, source.Size
				local tipY = base.Y.Scale + size.Y.Scale * (Jelly.Drip.Length - 0.5 - 0.22)
				drop.Position = UDim2.new(base.X.Scale, 0, tipY, fallY * k)
				drop.Size = UDim2.new(size.X.Scale * 0.6, 0, size.Y.Scale * 0.62 * (1 + 0.25 * math.clamp(age / 0.2, 0, 1)), 0)
				drop.ImageTransparency = 1 - alpha
				drop.Visible = true
			end
		end
	end
	for index = used + 1, #jelly.Drops do
		local drop = jelly.Drops[index]
		if drop.Visible then
			drop.Visible = false
		end
	end
	-- the shine: the lobby SPAWN's band (UiFx.Shine over Body's ShineMask), a 0.8 s pass every 2 s while it works
	local shineOn = calm and live
	if shineOn and self._jellyShine == nil then
		local body = jelly.Body
		local mask = if body ~= nil then body:GetAttribute("ShineMask") else nil
		if body ~= nil and type(mask) == "string" and mask ~= "" then
			local options = table.clone(JELLY_SHINE) :: any
			options.Mask = mask
			self._jellyShine = UiFx.Shine(body, options)
		end
	elseif not shineOn and self._jellyShine ~= nil then
		self._jellyShine:Destroy()
		self._jellyShine = nil
	end
	self._shine = self._jellyShine ~= nil
	-- a press splashes lime from the jelly (the lobby's deploy splash)
	if self._pressedAt > self._splashedAt and now - self._pressedAt < 0.5 then
		self._splashedAt = self._pressedAt
		local spray, fx = view.Spray, view.Fx
		if calm and spray ~= nil and fx ~= nil then
			local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - fx.AbsolutePosition
			spray:Launch(now, centre, button.AbsoluteSize.X * 0.45, JELLY_INK, {
				Count = 10,
				Distance = { 0.2, 0.6 },
				Size = { 14, 26 },
				Squash = 0.55,
				Hold = 0.3,
			}, reduced)
		end
	end
end

-- The corner number: each change stamps (V1: from x1.45, the first one with SPAWN's landing); white, then lime.
local function stepCount(self: DeathScreen, view: View, text: string, phase: string, now: number, reduced: boolean, respawning: boolean)
	if text ~= self._countText or phase ~= self._countPhase then
		self._countText = text
		self._countPhase = phase
		if view.Seconds ~= nil then
			(view.Seconds :: TextLabel).Text = text
			;(view.Seconds :: TextLabel).TextColor3 = if phase == "Auto" then DIGIT_LIME else DIGIT_WHITE
		end
		if self._countShown then
			self._bumpAt = now
		end
		self._countShown = true
	end
	local scale = view.SecondsScale
	if scale ~= nil then
		local stampAt = math.max(self._bumpAt, self._shownAt + InkSplat.scaled(ENTER.Spawn))
		local stamp = InkSplat.Presets.Stamp
		local s = if now - stampAt < InkSplat.landEnd(stamp)
			then math.max(0.001, InkSplat.land(now - stampAt, stamp, 1, 1.45, reduced).Scale)
			else 1
		if respawning then
			-- the number fades as SPAWNING... takes over
			local k = Easing.progress(now, if self._pendingAt ~= nil then self._pendingAt :: number else now, PRESS_TIME)
			s *= 1 - 0.3 * k
		end
		scale.Scale = s
	end
	local seconds = view.Seconds
	if seconds ~= nil then
		local hidden = respawning and (now - (self._pendingAt or now)) >= PRESS_TIME
		if seconds.Visible == hidden then
			seconds.Visible = not hidden
		end
	end
	-- V1's "Auto respawn in n" words for the lime phase (Inspect, RespawnGrace)
	self._autoText = if phase == "Auto" and not respawning then string.format("Auto respawn in %s", text) else ""
end

-- The gun's glint (M2): a white band across a white copy of the render, once, just after it lands.
local function stepGlint(self: DeathScreen, view: View, t: number, reduced: boolean)
	local glint = view.Glint
	if glint == nil or glint.Image == "" or reduced or view.Motion ~= "Splat" then
		if glint ~= nil and glint.Visible then
			glint.Visible = false
		end
		return
	end
	local start = InkSplat.scaled(ENTER.Gun) + InkSplat.landEnd(GUN) + GLINT_AFTER
	local p = (t - start) / GLINT_TIME
	local on = p >= 0 and p < 1
	if glint.Visible ~= on then
		glint.Visible = on
	end
	if on and view.GlintGradient ~= nil then
		(view.GlintGradient :: UIGradient).Offset = Vector2.new(-1 + 2 * p, 0)
	end
end

-- The killer's HP bar (PLAN §6.3, M4-M5): live from host.KillerHealth; it fills in once it has landed, drains behind a
-- white ghost, turns red and pulses at 25 % or less; a splatted killer empties it, greys the picture and stamps the X.
local function stepHealth(self: DeathScreen, view: View, t: number, now: number, reduced: boolean)
	local bar = view.Health
	local id = self._killerId
	local reader = self._host.KillerHealth
	local data: KillerHealth? = nil
	if id ~= nil and reader ~= nil then
		local ok, value = pcall(reader, id)
		if ok then
			data = value
		end
	end
	local present = data ~= nil and data.Present
	self._hpPresent = present
	if bar ~= nil then
		local shown = id ~= nil and present
		if bar.Visible ~= shown then
			bar.Visible = shown
		end
	end
	if data == nil then
		return
	end
	-- the target and its changes (the drain starts at the change, the ghost keeps the old value 0.5 s)
	local target = DeathScreenV2.healthFraction(data)
	if not self._hpKnown then
		self._hpKnown = true
		self._hpTarget = target
		self._hpFrom = target
		self._hp = target
		self._hpAt = -math.huge
	elseif target ~= self._hpTarget then
		self._hpFrom = self._hp
		if target < self._hpTarget then
			self._hpGhostFrom = math.max(self._hp, self._hpGhostFrom * (1 - Easing.progress(now, self._hpGhostAt, HEALTH_GHOST)))
			self._hpGhostAt = now
		end
		self._hpTarget = target
		self._hpAt = now
	end
	local k = Easing.progress(now, self._hpAt, HEALTH_DRAIN)
	self._hp = Easing.lerp(self._hpFrom, self._hpTarget, Easing.outCubic(k))
	-- the fill grows in from empty once the bar has landed
	local grow = if reduced then 1 else Easing.outCubic(math.clamp((t - InkSplat.scaled(ENTER.Health) - HEALTH_FILL_AFTER) / HEALTH_FILL_TIME, 0, 1))
	local shown = self._hp * grow
	local home = view.FillHome
	local left = 0.5 - home.X.Scale / 2 -- the full fill is centred in the bar; its left edge stays put
	local fill = view.Fill
	if fill ~= nil then
		local width = home.X.Scale * shown
		fill.Visible = width > 0.002
		fill.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
		fill.Position = UDim2.fromScale(left + width / 2, 0.5)
	end
	local low = self._hpTarget > 0 and self._hpTarget <= HEALTH_LOW
	if view.FillGradient ~= nil then
		(view.FillGradient :: UIGradient).Color = colorSequence(if low then HP_RED else HP_LIME)
	end
	if view.Flash ~= nil then
		local pulse = if low and not reduced then HEALTH_PULSE * (0.5 - 0.5 * math.cos(now * 2 * math.pi * HEALTH_PULSE_HZ)) else 0
		;(view.Flash :: GuiObject).BackgroundTransparency = 1 - pulse
	end
	local ghost = view.Ghost
	if ghost ~= nil then
		local age = Easing.progress(now, self._hpGhostAt, HEALTH_GHOST)
		local width = home.X.Scale * self._hpGhostFrom * grow
		local on = age < 1 and width > shown * home.X.Scale + 0.002
		ghost.Visible = on
		if on then
			ghost.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
			ghost.Position = UDim2.fromScale(left + width / 2, 0.5)
			ghost.BackgroundTransparency = 1 - 0.85 * (1 - age)
		end
	end
	-- the killer splatted while you watch: the picture greys, the X stamps (after the avatar has landed)
	local down = not data.Alive
	if down and self._downAt == nil then
		self._downAt = math.max(now, self._shownAt + InkSplat.scaled(0.44) + 0.2)
	elseif not down then
		self._downAt = nil
	end
	local downAt = self._downAt
	local photo = view.Photo
	if photo ~= nil then
		local g = if downAt ~= nil then Easing.progress(now, downAt, DOWN_GREY) else 0
		photo.ImageColor3 = WHITE:Lerp(DOWN_SHADE, g)
	end
	local x = view.Down
	if x ~= nil then
		local on = downAt ~= nil and now >= downAt + DOWN_STAMP_AFTER
		if x.Visible ~= on then
			x.Visible = on
		end
		if on and view.DownScale ~= nil then
			local stamp = InkSplat.land((now - (downAt :: number) - DOWN_STAMP_AFTER) * DOWN_STAMP_SPEED, InkSplat.Presets.Stamp, 1, nil, reduced)
			view.DownScale.Scale = math.max(0.001, stamp.Scale)
		end
	end
end

function DeathScreenV2.Step(self: DeathScreen, frame: FrameInfo)
	local info = self._info
	local view = self._view
	if info == nil then
		setShown(self, false)
		return
	end
	local now = frame.Now
	self._lastNow = now
	local t = now - self._shownAt
	self._tint = Easing.progress(t, 0, 0.3)
	local hudVisible = self._host.IsHudVisible
	local visible = hudVisible == nil or hudVisible()

	-- RESPAWN NOW from the server clock (V1's rules; the server decides)
	local state: RespawnNowState = DeathScreenModule.respawnNowState(info :: any, frame.ServerNow)
	local previous = self._respawnState
	self._respawnState = state
	if state == "Ready" and previous == "Waiting" and self._readyAt == nil then
		self._readyAt = now -- it just turned ready: the punch, the droplets, the cue
		if visible and view ~= nil then
			UiFx.PlaySound(READY_SOUND)
		end
	end
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and now - pendingAt >= PENDING_TIMEOUT then
		self._pendingAt = nil
	end
	local canRespawn = self._host.CanRespawn
	local respawning = self._pendingAt ~= nil or (canRespawn ~= nil and not canRespawn())
	if respawning and state == "Hidden" and self._promptShown then
		state = "Ready"
		self._respawnState = state
	end
	self._respawning = respawning
	self._promptShown = state ~= "Hidden"

	-- the border: the Splat style's slam (or the Goo style's goo), as V1
	local readyTarget = DeathScreenModule.readyTime(info :: any)
	local total = if readyTarget ~= nil then math.max(0.5, readyTarget - info.DiedAt) else PlayerConfig.Respawn.Time
	local reduced = reducedFor(view)
	local splatStyle = view ~= nil and view.Motion == "Splat"
	local scale = if splatStyle then DeathScreenModule.splatFrame(t, reduced) else DeathScreenModule.gooScale(t, total)
	self._flood = scale
	local countText, countPhase = DeathScreenV2.countFor(info, frame.ServerNow)
	if view == nil then
		self._countText = countText
		self._countPhase = countPhase
		return
	end

	setShown(self, visible)
	setFlood(view, scale)
	if splatStyle then
		stepSplat(self, view, t, now, reduced)
	else
		for _, drip in view.Drips do
			local grow = drip.Grow
			placeDrip(drip, if grow ~= nil
				then DeathScreenModule.gooDripLength(t, drip.Start, total, grow, drip.Length)
				else DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
		end
	end

	-- the card part by part (V1's timing), SPAWN, its number, the gun's glint, the HP bar
	view.Card.Visible = t > (if view.Motion == "Goo" then 0.18 else InkSplat.scaled(0.18))
	-- (2026-10-18) Jelly mode: the lobby button's hover growth and press squish ride on SPAWN's size with the punch
	local jelly = view.Jelly
	local live = state == "Ready" and not respawning
	local hover = if jelly ~= nil then jellyHover(self, now, reduced, live) else 0
	local spawnScale = readyPunch(self, view, now, reduced)
	if jelly ~= nil and not reduced then
		spawnScale *= (1 + JELLY_HOVER_GROW * hover) * Jelly.press(now - self._pressedAt)
	end
	stepEntrance(self, view, t, reduced, spawnScale)
	stepButton(self, view, state, respawning, now, reduced)
	if jelly ~= nil then
		stepJelly(self, view, jelly, now, reduced, live, hover)
	end
	stepCount(self, view, countText, countPhase, now, reduced, respawning)
	stepGlint(self, view, t, reduced)
	stepHealth(self, view, t, now, reduced)
end

function DeathScreenV2.Destroy(self: DeathScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	setShown(self, false)
	local view = self._view
	if view ~= nil then
		if view.Spray ~= nil then
			(view.Spray :: InkSplat.Spray):Destroy()
		end
		if view.Render ~= nil then
			clearIcon(view.Render :: ImageLabel)
		end
		for _, descendant in view.Gui:GetDescendants() do
			if descendant:GetAttribute(RUNTIME) == true then
				descendant:Destroy()
			end
		end
		Fade.forget(view.Gui)
		self._view = nil
	end
	self._info = nil
	self._promptShown = false
end

return DeathScreenV2
