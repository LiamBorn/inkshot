------------------------------------------------------------------------------------------------
-- (2026-11-18, FinalV5) CardLook = "Showcase": the GameplayShowcase weapon panel
------------------------------------------------------------------------------------------------

--[[
	(2026-11-18; plan reference/gameplay_ui_plan/PLAN.md §5 M7-M10 + round 3, D8 / D11 / D12; build record
	reference/gameplay_ui_build/cards/CHANGES.md; template cards/code/template_cards.lua) The FinalV5 template's GunSlots
	says CardLook = "Showcase": Figma NewInkShot GameplayShowcase 2214:2339 · Weapon Panel 2352:101 (506 x 165 design px
	over the board's x 1360-1866, y 873-1038). It has its own binder (PanelRow, the same API as Cards); the Classic and
	Frames looks above are untouched (FinalV4 is the rollback).
	  WeaponName          (D11) the held gun's class in capitals (ASSAULT RIFLE, PISTOL, ...), white @ 80 %, right edge
	                      x 1492.5; it changes at once on a switch (M10); hidden on touch. No tier states (no ShowName)
	  Bracket             the selection bracket (static); hidden on touch with the name
	  Slot1-3             121 px boxes (the taps) at x 1579.5 / 1697.9 / 1816.4, y 944.5
	    Card + CardPose   UIScale 1 held / 0.82 not (M10: 0.12 s Quad Out); the W1 landing at the HUD's Weapons beat
	      SlotFrame, Loaded  the held look (the white frame + glow, the light loaded face), cross-fading with
	      Face (+ Strip)  the idle look (gradient #F5F6F5 -> #C6C5C6, white bottom strip) in 0.08 s Quad Out (M10)
	      Empty (Cut)     (M7) the dark card, at once, while the held gun is empty or reloading; (M8) it recedes from the
	                      bottom up over the reload (the store's ReloadEndsAt, linear); (D8) a switch cancels the reload,
	                      so an empty gun's card stays dark in the holster and reloads once it is back in hand
	      Flash           (W6) a refused switch flashes it red (and shakes the card)
	      Render          (D12) the live 3-D gun with its skin over the live soft shadow; (M7) grey while the card is dark
	                      (GunGhost: a lit white copy, 45 % see-through, instead of the gun); (M9) when the reload ends a
	                      flat grey silhouette holds 0.12 s, then fades in 0.5 s Quad Out over the gun
	    Badge (Key)       the slot's key under the card, not scaled with it: 1 / 2 / 3, the d-pad arrows on a gamepad
	                      (W9 flip); hidden on touch, where a tap on a card picks it
	No ammo count and no badge numbers (round 3: the ammo is the crosshair bar).
]]

local BLACK = Color3.new(0, 0, 0)

Cards.Panel = {
	W = 506, -- GunSlots, design px
	H = 165,
	Card = 121, -- a card's box
	IdleScale = 0.82, -- (M10) a card that isn't held
	ScaleTime = 0.12, -- (M10) s, Quad Out
	FadeTime = 0.08, -- (M10) the held look's cross-fade, Quad Out
	NameAlpha = 0.8, -- the name: white @ 80 %
	GreyAlpha = 0.45, -- (M7) the grey gun's see-through
	GreyAmbient = Color3.fromRGB(196, 198, 204), -- (M7) the grey copy's ambient light (a light, shaded gun)
	GhostHold = 0.12, -- (M9) s
	GhostFade = 0.5, -- (M9) s, Quad Out
	-- (M9) the silhouette: the video (2:07.2) draws it as a flat mid grey over the light card
	GhostColor = Color3.fromRGB(146, 146, 146),
	DoneSlack = 0.15, -- s: a reload that stops this close to ReloadEndsAt has finished (the live W4 rule)
	StaleCount = 0.4, -- s after a finished reload while Ammo 0 is still the old count (GameplayScreen's 0.4 s)
	CutTop = 0.02, -- the dark card's drawn top and bottom in its picture (rows 4 / 195 of 200)
	CutBottom = 0.975,
	-- (D12) the gun's box on a card (px of the 121 card): cx, cy, w, h, rotation. GunSlots attributes GunPanel (Vector3
	-- cx, cy, rotation) and GunPanelSize (Vector2 w, h) win
	Gun = { 60.5, 52, 108, 74, -6 },
	Shadow = true, -- the live cards' soft drop shadow under the gun
	IdleGunFade = 0, -- the guns of the cards that aren't held stay solid (the board)
	BadgeColor = Color3.fromHex("#2b3348"),
	FlashAlpha = 0.55, -- (W6) the red flash at its strongest
	HeldZ = 4, -- the held card draws over its neighbours (its glow)
	-- (D11) the class names; the lobby's WeaponsModel.Classes wins when it loads
	Classes = {
		InkAK = "Assault Rifle",
		InkBurstRifle = "Burst Rifle",
		InkShotgun = "Shotgun",
		InkSniper = "Sniper",
		InkPistol = "Pistol",
		InkGrenade = "Grenade",
		InkRPG = "Launcher",
	} :: { [string]: string },
}

-- the lobby's class table (LobbyController.WeaponsModel.Classes), loaded on first use; false = not there
local classTable: any = nil
local function classes(): any
	if classTable == nil then
		classTable = false
		local here: Instance? = script
		while here ~= nil and here.Name ~= "Controllers" do
			here = here.Parent
		end
		local lobby = if here ~= nil then here:FindFirstChild("LobbyController") else nil
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponsModel") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			if ok and type(value) == "table" and type(value.Classes) == "table" then
				classTable = value.Classes
			end
		end
	end
	return classTable
end

-- (D11) a gun's name on the panel: its class in capitals ("ASSAULT RIFLE"), else its item name in capitals
function Cards.className(itemId: string?, itemName: string?): string
	if itemId == nil or itemId == "" then
		return ""
	end
	local found = classes()
	local class = if found then found[itemId] else nil
	if type(class) ~= "string" or class == "" or class == "Special" then
		class = Cards.Panel.Classes[itemId]
	end
	if type(class) == "string" and class ~= "" then
		return string.upper(class)
	end
	return string.upper(if itemName ~= nil and itemName ~= "" then itemName else itemId)
end
-- (M8) where the dark card is cut (0 its box's top .. 1 its bottom) at reload progress p: 0 all of it .. 1 none
function Cards.panelCut(p: number): number
	local P = Cards.Panel
	return P.CutTop + (P.CutBottom - P.CutTop) * (1 - clamp(p, 0, 1))
end
-- the Cut gradient for a cut at e (Rotation 90: 0 is the top): opaque above it, clear below
function Cards.cutSequence(e: number): NumberSequence
	local at = clamp(e, 0.002, 0.998)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(at - 0.001, 0),
		NumberSequenceKeypoint.new(at, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end
-- Quad Out from `from` to `to` over dur s, t s in
function Cards.quadOut(t: number, dur: number, from: number, to: number): number
	local u = clamp(t / math.max(dur, 1e-6), 0, 1)
	return from + (to - from) * (1 - (1 - u) * (1 - u))
end
-- (M9) the reload-done silhouette's transparency `age` s after the reload ended (1: not shown)
function Cards.ghostAlpha(age: number): number
	local P = Cards.Panel
	if age < 0 or age >= P.GhostHold + P.GhostFade then
		return 1
	end
	if age < P.GhostHold then
		return 0
	end
	return Cards.quadOut(age - P.GhostHold, P.GhostFade, 0, 1)
end

-- a value easing (Quad Out) toward its target; a new target starts from where it is
type Tween = { From: number, To: number, At: number, Time: number }
local function tweenValue(tw: Tween, now: number): number
	return Cards.quadOut(now - tw.At, tw.Time, tw.From, tw.To)
end
local function tweenTo(tw: Tween, to: number, now: number, snap: boolean)
	if snap then
		tw.From, tw.To, tw.At = to, to, -math.huge
	elseif tw.To ~= to then
		tw.From, tw.To, tw.At = tweenValue(tw, now), to, now
	end
end
-- a look's parts shown at `alpha` (hidden when it is gone)
local function showFade(list: { Fade }, alpha: number)
	for _, f in list do
		setVisible(f.Part :: GuiObject, alpha > 0.002)
	end
	if alpha > 0.002 then
		fade(list, alpha)
	end
end

type PanelCard = {
	Index: number,
	Button: GuiButton,
	Card: GuiObject,
	Home: UDim2,
	Pose: UIScale,
	HeldLook: { Fade }, -- SlotFrame + Loaded
	IdleLook: { Fade }, -- Face + Strip
	Empty: ImageLabel?,
	Cut: UIGradient?,
	CutShown: number,
	Flash: GuiObject?,
	Render: ImageLabel?,
	Badge: GuiObject?,
	BadgeSize: Vector2,
	BadgePose: UIScale?,
	Key: TextLabel?,
	BadgeText: string,
	BadgeK: number, -- (W6) the red share last painted on it
	Scale: Tween,
	Blend: Tween, -- 0 the idle look .. 1 the held look
	Drawn: boolean,
	Item: string?,
	Skin: string?,
	GunKey: string,
	GunView: ViewportFrame?,
	ShadowView: ViewportFrame?,
	ShadowCam: Camera?,
	Ghost: ViewportFrame?,
	GhostCam: Camera?,
	GhostFlat: boolean?,
	Dark: boolean, -- (M7 / D8) the dark card + the grey gun
	Ammo: number?, -- its magazine as last seen in hand
	Mag: number?,
	DoneAt: number, -- (M9)
	RefusedAt: number, -- (W6)
}

-- (M7 / M9) a white copy of the mounted gun in its own view (GunGhost) over it: lit grey while the card is dark, a flat
-- silhouette when the reload ends; its camera follows the gun's
local GHOST_DROP = { "SurfaceAppearance", "Decal", "Highlight", "ParticleEmitter", "Beam", "Trail", "Light", "Fire", "Smoke", "Sparkles" }
local function ghostOf(render: ImageLabel, view: ViewportFrame?): (ViewportFrame?, Camera?)
	local old = render:FindFirstChild("GunGhost")
	if old ~= nil then
		old:Destroy()
	end
	local model = if view ~= nil then view:FindFirstChildWhichIsA("Model") else nil
	if view == nil or model == nil then
		return nil, nil
	end
	local ghost = Instance.new("ViewportFrame")
	ghost.Name = "GunGhost"
	ghost.BackgroundTransparency = 1
	ghost.BorderSizePixel = 0
	ghost.AnchorPoint = view.AnchorPoint
	ghost.Size = view.Size
	ghost.Position = view.Position
	ghost.ZIndex = view.ZIndex + 1
	ghost.LightDirection = view.LightDirection
	ghost.ImageTransparency = 1
	ghost.Visible = false
	ghost.Active = false
	local camera = Instance.new("Camera")
	local main = view.CurrentCamera
	camera.FieldOfView = if main ~= nil then main.FieldOfView else 30
	if main ~= nil then
		camera.CFrame = main.CFrame
	end
	camera.Parent = ghost
	ghost.CurrentCamera = camera
	local copy = model:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = WHITE
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: MeshPart).TextureID = ""
				end)
			end
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.one
		else
			for _, class in GHOST_DROP do
				if d:IsA(class) then
					d:Destroy()
					break
				end
			end
		end
	end
	copy.Parent = ghost
	mark(ghost)
	ghost.Parent = render
	return ghost, camera
end

-- the gun's box on a card (card px), the attributes winning
local function panelGunBox(root: Instance): { number }
	local base = Cards.Panel.Gun
	local box = { base[1], base[2], base[3], base[4], base[5] }
	local at = root:GetAttribute("GunPanel")
	if typeof(at) == "Vector3" then
		box[1], box[2], box[5] = at.X, at.Y, at.Z
	end
	local size = root:GetAttribute("GunPanelSize")
	if typeof(size) == "Vector2" then
		box[3], box[4] = size.X, size.Y
	end
	return box
end

local function panelCard(button: GuiButton, index: number): PanelCard?
	local card = button:FindFirstChild("Card")
	if card == nil or not card:IsA("GuiObject") then
		return nil
	end
	-- the looks' parts are drawn opaque: their rest transparency is 0 (not read back: a bind during a fade reads ~1)
	local heldLook: { Fade } = {}
	for _, name in { "SlotFrame", "Loaded" } do
		local part = card:FindFirstChild(name)
		if part ~= nil and part:IsA("ImageLabel") then
			table.insert(heldLook, { Part = part, Prop = "ImageTransparency", Base = 0 })
		end
	end
	local idleLook: { Fade } = {}
	local face = card:FindFirstChild("Face")
	if face ~= nil and face:IsA("GuiObject") then
		table.insert(idleLook, { Part = face, Prop = "BackgroundTransparency", Base = 0 })
		local strip = face:FindFirstChild("Strip")
		if strip ~= nil and strip:IsA("GuiObject") then
			table.insert(idleLook, { Part = strip, Prop = "BackgroundTransparency", Base = 0 })
		end
	end
	local empty = card:FindFirstChild("Empty")
	local cut = if empty ~= nil then empty:FindFirstChild("Cut") else nil
	local flash = card:FindFirstChild("Flash")
	local render = card:FindFirstChild("Render")
	local badge = button:FindFirstChild("Badge")
	local key = if badge ~= nil then badge:FindFirstChild("Key") else nil
	local badgeGui: GuiObject? = if badge ~= nil and badge:IsA("GuiObject") then badge else nil
	return {
		Index = index,
		Button = button,
		Card = card,
		Home = card.Position,
		Pose = uiScale(card, "CardPose"),
		HeldLook = heldLook,
		IdleLook = idleLook,
		Empty = if empty ~= nil and empty:IsA("ImageLabel") then empty else nil,
		Cut = if cut ~= nil and cut:IsA("UIGradient") then cut else nil,
		CutShown = -1,
		Flash = if flash ~= nil and flash:IsA("GuiObject") then flash else nil,
		Render = if render ~= nil and render:IsA("ImageLabel") then render else nil,
		Badge = badgeGui,
		BadgeSize = if badgeGui ~= nil then Vector2.new(badgeGui.Size.X.Scale, badgeGui.Size.Y.Scale) else Vector2.zero,
		BadgePose = if badgeGui ~= nil then uiScale(badgeGui, "CardPose") else nil,
		Key = if key ~= nil and key:IsA("TextLabel") then key else nil,
		BadgeText = "",
		BadgeK = -1,
		Scale = { From = 1, To = 1, At = -math.huge, Time = Cards.Panel.ScaleTime },
		Blend = { From = 0, To = 0, At = -math.huge, Time = Cards.Panel.FadeTime },
		Drawn = false,
		Item = nil,
		Skin = nil,
		GunKey = "",
		GunView = nil,
		ShadowView = nil,
		ShadowCam = nil,
		Ghost = nil,
		GhostCam = nil,
		GhostFlat = nil,
		Dark = false,
		Ammo = nil,
		Mag = nil,
		DoneAt = -math.huge,
		RefusedAt = -math.huge,
	}
end

local PanelRow = {}
PanelRow.__index = PanelRow

-- Cards.new's answer on a GunSlots with CardLook = "Showcase": nil without three Slot cards that have a Card
function Cards._panelNew(ctx: Context): any
	local root = ctx.Root
	local cards: { PanelCard } = {}
	for index = 1, 3 do
		local button = root:FindFirstChild("Slot" .. index)
		if button == nil or not button:IsA("GuiButton") then
			return nil
		end
		local card = panelCard(button, index)
		if card == nil then
			return nil
		end
		table.insert(cards, card)
	end
	local name = ctx.Name
	local bracket = root:FindFirstChild("Bracket")
	local self: any = setmetatable({
		_root = root,
		_home = root.Position,
		_name = if name ~= nil and name:IsA("TextLabel") then name else nil,
		_bracket = if bracket ~= nil and bracket:IsA("GuiObject") then bracket else nil,
		-- the cards' centre across the box (scale): on touch it goes on TouchSlots
		_centre = (cards[1].Button.Position.X.Scale + cards[3].Button.Position.X.Scale) / 2,
		_motion = ctx.Motion,
		_input = ctx.Input,
		_lib = ctx.Lib,
		_cards = cards,
		_connections = {},
		_entry = nil,
		_now = 0,
		_held = nil,
		_reload = nil,
		_device = nil,
		_pad = false,
		_padAt = -math.huge,
		_nameText = "",
		_inspect = {},
	}, PanelRow)
	-- a tap on a card asks the game for its slot (W6 when it can't switch)
	local lib = self._lib
	for _, card in cards do
		if lib ~= nil and type(lib.Button) == "function" then
			lib.Button(card.Button, function()
				if lib.Act ~= nil then
					lib.Act("Slot", card.Index)
				end
				self:Pressed(card.Index, self._now)
			end)
		end
	end
	-- (W6) the slot keys
	local input = self._input
	local signal = if input ~= nil then (input :: any).SlotPressed else nil
	if signal ~= nil and type(signal) == "table" and type(signal.Connect) == "function" then
		local ok, connection = pcall(function()
			return signal:Connect(function(index: number)
				self:Pressed(index, self._now)
			end)
		end)
		if ok and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
	return self
end

-- (D12) the slot's gun with its skin (Cards._gun: the 3-D render over its shadow, WeaponIcon without the lobby), and the
-- GunGhost copy for M7 / M9
function PanelRow._gun(self: any, card: PanelCard, item: string?, skin: string?)
	local before = card.GunKey
	local mount: any = Cards._gun
	mount(self, card, item, skin)
	local render = card.Render
	if card.GunKey == before or render == nil then
		return
	end
	if not Cards.Panel.Shadow and card.ShadowView ~= nil then
		(card.ShadowView :: ViewportFrame):Destroy()
		card.ShadowView, card.ShadowCam = nil, nil
	end
	card.Ghost, card.GhostCam = ghostOf(render, card.GunView)
	card.GhostFlat = nil
end

-- the state behind the looks: the held card (M10), each slot's gun, the held gun's count and reload (M7-M9, D8)
function PanelRow._track(self: any, entry: any, now: number, serverNow: number)
	local P = Cards.Panel
	local lib = self._lib
	local cards: { PanelCard } = self._cards
	-- splatted: every gun comes back full at the respawn
	local alive = entry.Alive ~= false
	if not alive then
		for _, card in cards do
			card.Dark, card.Ammo, card.Mag = false, nil, nil
		end
		self._reload = nil
	end
	-- (M10) the held slot: the new card grows and takes the held look, the old one shrinks. (D8) the switch cancelled
	-- the old gun's reload: its card stays dark only if its magazine is empty
	local held = entry.ActiveSlot or 1
	if held ~= self._held then
		local first = self._held == nil
		local old: PanelCard? = if self._held ~= nil then cards[self._held] else nil
		if old ~= nil then
			local mag, ammo = old.Mag, old.Ammo
			old.Dark = mag ~= nil and ammo ~= nil and mag > 0 and ammo <= 0
		end
		self._held = held
		self._reload = nil
		for _, card in cards do
			local on = card.Index == held
			tweenTo(card.Scale, if on then 1 else P.IdleScale, now, first)
			tweenTo(card.Blend, if on then 1 else 0, now, first)
		end
	end
	-- each slot's gun and skin; another gun in a slot is a full one
	for _, card in cards do
		local item = lib.SlotWeapon(entry, card.Index)
		local skin = if type(entry.Skins) == "table" then entry.Skins[card.Index] else nil
		if skin == "" then
			skin = nil
		end
		if not card.Drawn or item ~= card.Item or skin ~= card.Skin then
			if card.Drawn and item ~= card.Item then
				card.Dark, card.Ammo, card.Mag = false, nil, nil
			end
			card.Drawn = true
			card.Item, card.Skin = item, skin
			self:_gun(card, item, skin)
		end
	end
	local card: PanelCard? = cards[held]
	if card == nil or not alive then
		return
	end
	-- (M8 / M9) the held gun's reload, from the store (server times); done when it stops at ReloadEndsAt
	local ends = entry.ReloadEndsAt
	local reloading = entry.Reloading == true and type(ends) == "number"
	if reloading then
		local r = self._reload
		if r == nil or r.Ends ~= ends or r.Slot ~= held then
			self._reload = { Slot = held, Seen = serverNow, Ends = ends }
		end
	elseif self._reload ~= nil then
		local r = self._reload
		if r.Slot == held and serverNow >= r.Ends - P.DoneSlack then
			card.DoneAt = now
			card.Ammo = nil -- the full count is on its way
		end
		self._reload = nil
	end
	-- (M7) its count: an empty magazine darkens the card at once (a 0 just after a finished reload is the old count)
	local mag, ammo = entry.MagSize, entry.Ammo
	local magazine = type(mag) == "number" and mag > 0 and type(ammo) == "number"
	local stale = now - card.DoneAt < P.StaleCount
	local empty = false
	if magazine then
		if ammo > 0 or not stale then
			card.Mag, card.Ammo = mag, ammo
		end
		empty = ammo <= 0 and not stale
	end
	card.Dark = reloading or empty
end

-- (D12, M7, M9) a card's gun this frame; returns the GunGhost's transparency (1: not shown)
function PanelRow._drawGun(self: any, card: PanelCard, box: { number }, now: number): number
	local P = Cards.Panel
	local render = card.Render
	if render == nil then
		return 1
	end
	setPos(render, box[1] / P.Card, box[2] / P.Card)
	setSize(render, box[3] / P.Card, box[4] / P.Card)
	setRotation(render, box[5])
	setVisible(render, card.Item ~= nil)
	local grey = card.Dark
	local ghostT = if grey then P.GreyAlpha else Cards.ghostAlpha(now - card.DoneAt)
	local view = card.GunView
	if view ~= nil then
		local idle = P.IdleGunFade * (1 - tweenValue(card.Blend, now))
		local t = if grey then 1 else idle
		if math.abs(view.ImageTransparency - t) > 1e-3 then
			view.ImageTransparency = t
		end
		local shadow = card.ShadowView
		if shadow ~= nil then
			local st = if grey then 1 else 1 - (1 - Cards.ShadowTransparency) * (1 - idle)
			if math.abs(shadow.ImageTransparency - st) > 1e-3 then
				shadow.ImageTransparency = st
			end
		end
		-- the shadow's and the ghost's cameras follow the gun's (WeaponModels refits it when the box resizes)
		local cam = view.CurrentCamera
		if cam ~= nil then
			local sc, gc = card.ShadowCam, card.GhostCam
			if sc ~= nil and sc.CFrame ~= cam.CFrame then
				sc.CFrame = cam.CFrame
			end
			if gc ~= nil and gc.CFrame ~= cam.CFrame then
				gc.CFrame = cam.CFrame
			end
		end
	elseif render.Image ~= "" then
		-- a flat WeaponIcon picture (no 3-D renderer): only see-through while the card is dark
		local t = if grey then P.GreyAlpha else 0
		if math.abs(render.ImageTransparency - t) > 1e-3 then
			render.ImageTransparency = t
		end
	end
	local ghost = card.Ghost
	if ghost ~= nil then
		local on = ghostT < 0.999 and card.Item ~= nil
		setVisible(ghost, on)
		if on then
			local flat = not grey
			if card.GhostFlat ~= flat then
				card.GhostFlat = flat
				ghost.Ambient = if flat then WHITE else P.GreyAmbient
				ghost.LightColor = if flat then BLACK else WHITE
				ghost.ImageColor3 = if flat then P.GhostColor else WHITE
			end
			if math.abs(ghost.ImageTransparency - ghostT) > 1e-3 then
				ghost.ImageTransparency = ghostT
			end
		end
	end
	return ghostT
end

-- a card's key badge this frame (W1 pop, W9 flip, W6 red); returns its text
function PanelRow._drawBadge(self: any, card: PanelCard, ci: number, L: number, now: number, device: string, touch: boolean): string
	local badge = card.Badge
	if badge == nil then
		return ""
	end
	local lib = self._lib
	local i = card.Index
	local key = lib.KeyText("Slot" .. i, device)
	local pf = now - self._padAt
	local flipping = pf >= 0 and pf < Cards.PadFlip
	-- mid-flip the old text shows until half way
	local show = if flipping and pf < Cards.PadFlip / 2 then lib.KeyText("Slot" .. i, if self._pad then "KeyboardMouse" else "Gamepad") else key
	local text = Cards.badgeText(show)
	if text ~= card.BadgeText then
		card.BadgeText = text
		if card.Key ~= nil then
			card.Key.Text = text
		end
	end
	setVisible(badge, not touch and key ~= "")
	setScale(card.BadgePose, if ci <= 0.1 * L then 0 else Cards.pop(ci - 0.1 * L, 0.25 * L, 0, 1.2))
	local bflip = if flipping then math.abs(math.cos(math.pi * pf / Cards.PadFlip)) else 1
	setSize(badge, card.BadgeSize.X, card.BadgeSize.Y * math.max(bflip, 0.02))
	local rf = now - card.RefusedAt
	local k = if rf > 0 and rf < Cards.FlashLength then 0.8 * (1 - rf / Cards.FlashLength) else 0
	if k ~= card.BadgeK then
		card.BadgeK = k
		badge.BackgroundColor3 = Cards.Panel.BadgeColor:Lerp(RED, k)
	end
	return text
end

-- (D11, M10) the name: the held gun's class, changed at once; (W1) it comes in after the cards (not again on a respawn).
-- The bracket comes with it; both are hidden on touch
function PanelRow._drawName(self: any, beat: number, L: number, reland: boolean, touch: boolean)
	local lib = self._lib
	local card: PanelCard? = self._cards[self._held]
	local item = if card ~= nil then card.Item else nil
	local text = if item ~= nil then Cards.className(item, lib.ItemName(item)) else ""
	self._nameText = text
	local ni = beat - Cards.NameAt * L
	local alpha = if reland or ni >= 0.08 then 1 elseif ni <= 0 then 0 else ni / 0.08
	local name = self._name
	if name ~= nil then
		if name.Text ~= text then
			name.Text = text
		end
		setVisible(name, not touch and text ~= "")
		local t = 1 - Cards.Panel.NameAlpha * alpha
		if math.abs(name.TextTransparency - t) > 1e-3 then
			name.TextTransparency = t
		end
	end
	local bracket = self._bracket
	if bracket ~= nil then
		setVisible(bracket, not touch and alpha > 0)
		if bracket:IsA("ImageLabel") and math.abs(bracket.ImageTransparency - (1 - alpha)) > 1e-3 then
			bracket.ImageTransparency = 1 - alpha
		end
	end
end

function PanelRow.Step(self: any, frame: FrameInfo, now: number, entry: any)
	self._now = now
	local P = Cards.Panel
	local lib = self._lib
	local device = frame.Device
	local touch = device == "Touch"
	local root = self._root
	-- the panel's spot: its own; on touch the live bottom-centre row (TouchSlots), the cards themselves centred on it
	local spot = self._home
	if touch and lib.TouchSlots ~= nil then
		local t = lib.TouchSlots :: UDim2
		local shift = (self._centre - 0.5) * root.AbsoluteSize.X
		spot = UDim2.new(t.X.Scale, t.X.Offset - math.floor(shift + 0.5), t.Y.Scale, t.Y.Offset)
	end
	if root.Position ~= spot then
		root.Position = spot
	end
	if entry == nil then
		return
	end
	self._entry = entry
	-- (W9) the badges flip when the gamepad comes or goes
	local pad = device == "Gamepad"
	if self._device ~= nil and pad ~= self._pad then
		self._padAt = now
	end
	self._pad = pad
	self._device = device
	local serverNow = frame.ServerNow
	self:_track(entry, now, serverNow)
	local beat, L, reland = Cards._beat(self, now)
	local held = self._held
	local r = self._reload
	local box = panelGunBox(root)
	local weapons, skins, scales, blends, darks, recede, ghosts, badges = {}, {}, {}, {}, {}, {}, {}, {}
	for _, card in self._cards :: { PanelCard } do
		local i = card.Index
		local isHeld = i == held
		-- (W1 / W7) its landing at the HUD's Weapons beat
		local ci = beat - (i - 1) * Cards.Stagger * L
		local intro = Cards.pop(ci, Cards.PopLength * L, 0, 1.12)
		local rise = if ci <= 0 then Cards.Rise else Cards.Rise * (1 - outCubic(u01(ci, Cards.PopLength * L)))
		setVisible(card.Button, ci > 0)
		-- (M10) its size and its look; (W6) the shake
		local s = tweenValue(card.Scale, now)
		local a = tweenValue(card.Blend, now)
		setScale(card.Pose, s * intro)
		local rf = now - card.RefusedAt
		local dx = Cards.shake(rf, Cards.ShakeLength, 3)
		setPos(card.Card, card.Home.X.Scale + dx / P.Card, card.Home.Y.Scale + rise / P.Card)
		local z = if isHeld then P.HeldZ else i
		if card.Button.ZIndex ~= z then
			card.Button.ZIndex = z
		end
		showFade(card.HeldLook, a)
		showFade(card.IdleLook, 1 - a)
		local flash = card.Flash
		if flash ~= nil then
			local k = if rf > 0 and rf < Cards.FlashLength then P.FlashAlpha * (1 - rf / Cards.FlashLength) else 0
			setVisible(flash, k > 0)
			if k > 0 and math.abs(flash.BackgroundTransparency - (1 - k)) > 1e-3 then
				flash.BackgroundTransparency = 1 - k
			end
		end
		-- (M7 / M8 / D8) the dark card, receding while the held gun reloads
		local p = 0
		local empty = card.Empty
		if empty ~= nil then
			setVisible(empty, card.Dark)
			if card.Dark then
				if isHeld and r ~= nil and r.Slot == i then
					p = clamp((serverNow - r.Seen) / math.max(r.Ends - r.Seen, 1e-3), 0, 1)
				end
				local e = Cards.panelCut(p)
				local cut = card.Cut
				if cut ~= nil and math.abs(card.CutShown - e) > 1e-4 then
					card.CutShown = e
					cut.Transparency = Cards.cutSequence(e)
				end
				if empty.ImageTransparency ~= 0 then
					empty.ImageTransparency = 0
				end
			end
		end
		ghosts[i] = self:_drawGun(card, box, now)
		badges[i] = self:_drawBadge(card, ci, L, now, device, touch)
		weapons[i], skins[i], scales[i], blends[i], darks[i], recede[i] = card.Item, card.Skin, s, a, card.Dark, p
	end
	self:_drawName(beat, L, reland, touch)
	self._inspect = {
		Style = "Cards",
		Look = "Showcase",
		Held = held,
		Weapons = weapons,
		Skins = skins,
		Scales = scales,
		Blends = blends,
		Dark = darks,
		Recede = recede,
		Ghost = ghosts,
		Badges = badges,
		Name = self._nameText,
		Reloading = r ~= nil,
		Beat = beat,
	}
end

-- a slot key or a tap: refused (W6) when the game can't switch to it (an empty slot, or splatted)
function PanelRow.Pressed(self: any, index: number, now: number?)
	local entry = self._entry
	if entry == nil or type(index) ~= "number" then
		return
	end
	if index == (entry.ActiveSlot or 1) then
		return
	end
	local item = self._lib.SlotWeapon(entry, index)
	if item == nil or entry.Alive == false then
		self:Refused(index, now)
	end
end

function PanelRow.Refused(self: any, index: number, now: number?)
	local card: PanelCard? = self._cards[index]
	if card == nil then
		return
	end
	card.RefusedAt = now or self._now
	local lib = self._lib
	if lib.Sound ~= nil then
		pcall(lib.Sound, "Error")
	end
end

function PanelRow.Reset(self: any)
	for _, card in self._cards :: { PanelCard } do
		card.Drawn = false
		card.Dark, card.Ammo, card.Mag = false, nil, nil
		card.DoneAt, card.RefusedAt = -math.huge, -math.huge
	end
	self._held = nil
	self._reload = nil
	self._entry = nil
end

function PanelRow.Inspect(self: any): { [string]: any }
	return table.clone(self._inspect)
end

function PanelRow.Destroy(self: any)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local lib = self._lib
	local loaded = weaponModels()
	for _, card in self._cards :: { PanelCard } do
		local render = card.Render
		if render ~= nil then
			if loaded ~= nil and type(loaded.icon) == "function" then
				pcall(loaded.icon, render, nil)
			end
			if lib ~= nil and lib.WeaponIcon ~= nil then
				pcall(lib.WeaponIcon.Clear, render)
			end
			for _, name in { "GunShadow", "GunGhost" } do
				local extra = render:FindFirstChild(name)
				if extra ~= nil then
					extra:Destroy()
				end
			end
		end
		card.GunView, card.ShadowView, card.ShadowCam, card.Ghost, card.GhostCam = nil, nil, nil, nil, nil
		card.GunKey = ""
	end
end

