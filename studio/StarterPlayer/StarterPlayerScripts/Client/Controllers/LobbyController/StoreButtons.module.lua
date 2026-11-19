--!strict
--[[
	StoreButtons — the Robux buy (PriceBtn) and gift (GiftBtn) buttons of the bundle card (MonetizationPackScreen)
	and of the showcase HUD (GunPreviewScreen): one behaviour, two places (weapon showroom, user request
	2026-10-08; PLAN §§9, 10, decision S14). The controller owns the requests (RequestStorePurchase) and feeds the
	store's answers back; both screens show the same states, so a purchase made in one place shows in the other.

	States (pure: StoreButtons.step(state, event) -> (state, effect)):
	  Idle         the price ("160" with the Robux icon); the icon twinkles (a 0.4 s sparkle every 1.25 s) and a
	               light band crosses the button every ~4 s. Hover: 1.04 and the inner outline turns white. Press:
	               the button sinks into its hard shadow (+4 px, the shadow offset 4 -> 0, 0.06 s), back on release
	  Waiting      a press sent the request (the purchase prompt is open): "···" pulses, presses are ignored; the
	               answer or a 60 s timeout ends it
	  Owned        "OWNED ✓" on a white face, no price; the gift button stays active
	  Unavailable  no store yet (the request's remote doesn't exist), no product yet (ids still 0: no price) or not
	               buyable: "SOON" (no price) / "—"; a press only says why (not as an error while it's just "soon")
	Effects: Request (send it), Success (white shockwave ring, "UNLOCKED!" slams in with confetti in the rarity
	colour, the button morphs to OWNED ✓), Cancel (a ±8 px shake, 3 cycles in 0.3 s), Fail (the shake and the
	"you weren't charged" notice), Owned / Unavailable (a notice).
	The gift button: the same hover / press; its gift icon wiggles (±12°, 0.4 s) while hovered.

	  StoreButtons.new(priceBtn?, giftBtn?, options) -> Handle
	  handle:Sync(entry?, ready)       the bundle's StoreCatalog entry { PriceRobux, OnSale, Owned, Purchasable } and
	                                   whether RequestStorePurchase exists; never interrupts Waiting
	  handle:Result(ok, reason?)       the StoreResult of a Buy
	  handle:Step(dt)                  the waiting timeout (the controller's frame step)
	  handle:GetState() -> State       handle:Inspect()       handle:Destroy()
	  StoreButtons.Burst(host, center, color)   the confetti (also the gift picker's)
	  StoreButtons.Slam(host, text)             the "UNLOCKED!" title
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Common)
local StatsCard = require(script.Parent.StatsCard)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)
local UiScale = require(script.Parent.Parent.Parent.UI.UiScale)

export type State = "Idle" | "Waiting" | "Owned" | "Unavailable"
export type Effect = "Request" | "Success" | "Cancel" | "Fail" | "Owned" | "Unavailable" | "Soon" | "Blocked"

export type StoreEntry = {
	PriceRobux: number?,
	OnSale: boolean?,
	Owned: boolean?,
	Purchasable: boolean?,
	Giftable: boolean?,
}

export type Event = {
	Kind: "Press" | "Result" | "Timeout" | "Sync",
	Ok: boolean?,
	Reason: string?,
	Entry: StoreEntry?,
	Ready: boolean?,
}

export type Options = {
	OnBuy: () -> boolean, -- sends the request; false = not sent (back to Idle)
	OnGift: () -> (),
	Notice: ((text: string, kind: string?) -> ())?,
	Host: GuiObject?, -- where "UNLOCKED!" and the confetti go (the screen's root frame)
	Color: Color3?, -- the confetti's main colour (the rarity's)
	OnSuccess: (() -> ())?, -- extra success visuals of the screen (the card's chest pop, the room's celebration)
}

export type Handle = {
	Price: GuiButton?,
	Gift: GuiButton?,
	Sync: (self: Handle, entry: StoreEntry?, ready: boolean) -> (),
	Result: (self: Handle, ok: boolean, reason: string?) -> (),
	Step: (self: Handle, dt: number) -> (),
	SetColor: (self: Handle, color: Color3) -> (),
	GetState: (self: Handle) -> State,
	Inspect: (self: Handle) -> { [string]: any },
	Destroy: (self: Handle) -> (),
}

local StoreButtons = {}

StoreButtons.Timeout = 60 -- seconds Waiting lasts without an answer
StoreButtons.OwnedText = "OWNED ✓"
StoreButtons.WaitingText = "···"
StoreButtons.SoonText = "SOON"
StoreButtons.NoPriceText = "—"
StoreButtons.SparkleImage = "rbxassetid://87915535746677" -- the card's white 4-point sparkle (Figma ChestSingle)
StoreButtons.SparklePeriod = 1.25
StoreButtons.ShinePeriod = 4

-- A StoreResult reason (StoreService, Shared/Types/Net StoreResult) -> the notice line (nil: no notice, the shake says
-- enough).
local REASONS: { [string]: string } = {
	Failed = "Purchase didn't go through, you weren't charged",
	Busy = "Please wait a moment",
	RateLimited = "Please wait a moment",
	NotLoaded = "Your profile is still loading",
	UnknownBundle = "This bundle isn't available",
	Unavailable = "The store isn't available right now",
	NotOnSale = "This bundle isn't on sale right now",
	AlreadyOwned = "You already own this bundle",
	NoProduct = "This bundle can't be bought yet",
	NoRecipient = "Pick who gets the gift",
	SelfGift = "You can't gift yourself",
	UnknownRecipient = "That player doesn't exist",
	RecipientOwns = "They already own this bundle",
	TryAgain = "Something went wrong - try again",
	TooManyGifts = "Too many gifts are waiting - try again later",
	UpdateFailed = "Something went wrong - try again",
	PromptFailed = "The purchase window didn't open - try again",
	-- the buyer WAS charged and keeps the gift: the next Gift request for the bundle sends it free (never "you weren't
	-- charged" here)
	GiftKept = "Not delivered - your paid gift is kept, send it again",
}
StoreButtons.Reasons = table.freeze(REASONS)

function StoreButtons.reasonText(reason: string?): string?
	if reason == "Cancelled" then
		return nil
	end
	if reason == nil or reason == "" then
		return REASONS.Failed
	end
	return REASONS[reason] or REASONS.Failed
end

-- "160", "1,200"; nil price: "—".
function StoreButtons.priceText(entry: StoreEntry?): string
	local price = if entry ~= nil then entry.PriceRobux else nil
	if type(price) ~= "number" or price ~= price then
		return StoreButtons.NoPriceText
	end
	local whole = tostring(math.floor(price + 0.5))
	local formatted = whole
	while true do
		local next, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = next
		if count == 0 then
			break
		end
	end
	return formatted
end

-- The resting state for a store entry: Owned beats everything; no remote / no product / not on sale: Unavailable.
function StoreButtons.restState(entry: StoreEntry?, ready: boolean): State
	if entry ~= nil and entry.Owned == true then
		return "Owned"
	end
	if not ready or entry == nil then
		return "Unavailable"
	end
	if entry.OnSale == false or entry.Purchasable == false or type(entry.PriceRobux) ~= "number" then
		return "Unavailable"
	end
	return "Idle"
end

-- The state machine (pure). Returns the next state and what to do about it (nil: nothing).
function StoreButtons.step(state: State, event: Event): (State, Effect?)
	local kind = event.Kind
	if kind == "Press" then
		if state == "Idle" then
			return "Waiting", "Request"
		elseif state == "Waiting" then
			return "Waiting", "Blocked"
		elseif state == "Owned" then
			return "Owned", "Owned"
		end
		return "Unavailable", "Unavailable"
	elseif kind == "Result" then
		if state ~= "Waiting" then
			if event.Ok == true then
				return "Owned", nil -- bought elsewhere (the other screen's button): just owned
			end
			return state, nil
		end
		if event.Ok == true then
			return "Owned", "Success"
		elseif event.Reason == "Cancelled" then
			return "Idle", "Cancel"
		elseif event.Reason == "AlreadyOwned" then
			return "Owned", "Fail"
		elseif event.Reason == "NoProduct" then
			return "Unavailable", "Soon" -- the product isn't created yet: "soon", not an error
		end
		return "Idle", "Fail"
	elseif kind == "Timeout" then
		if state == "Waiting" then
			-- no answer: back to what the store says (owned, if the grant's catalog came but its result didn't)
			local rest = StoreButtons.restState(event.Entry, event.Ready == true)
			return rest, if rest == "Owned" then nil else "Cancel"
		end
		return state, nil
	elseif kind == "Sync" then
		if state == "Waiting" then
			return "Waiting", nil -- the prompt is open: its answer decides (and celebrates)
		end
		return StoreButtons.restState(event.Entry, event.Ready == true), nil
	end
	return state, nil
end

------------------------------------------------------------------------------------------------
-- Effects (runtime instances in the screen clone, marked LobbyRuntime)
------------------------------------------------------------------------------------------------

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

local function factorOf(gui: Instance): number
	local screen = gui:FindFirstAncestorWhichIsA("LayerCollector")
	return if screen ~= nil then UiScale.FactorOf(screen) else 1
end

-- The confetti: small pieces flying out of `center` (absolute px) and falling, in `color`, white and lime.
function StoreButtons.Burst(host: GuiObject?, center: Vector2, color: Color3?)
	if host == nil or UiFx.IsReducedMotion() then
		return
	end
	local factor = factorOf(host)
	local origin = host.AbsolutePosition
	local colors = { color or Color3.fromRGB(232, 96, 104), Color3.new(1, 1, 1), Common.LobbyInk, color or Color3.fromRGB(255, 214, 64) }
	local pieces: { { Gui: Frame, Velocity: Vector2, Spin: number, At: Vector2 } } = {}
	local random = Random.new()
	for index = 1, 26 do
		local piece = Instance.new("Frame")
		piece.Name = "LobbyConfetti"
		piece.BorderSizePixel = 0
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.BackgroundColor3 = colors[(index % #colors) + 1]
		local w = random:NextNumber(7, 13) * factor
		piece.Size = UDim2.fromOffset(w, w * random:NextNumber(0.45, 0.8))
		piece.ZIndex = 60
		mark(piece)
		local at = center - origin
		piece.Position = UDim2.fromOffset(at.X, at.Y)
		piece.Parent = host
		local angle = random:NextNumber(-math.pi, 0) -- upward half
		local speed = random:NextNumber(420, 900) * factor
		table.insert(pieces, {
			Gui = piece,
			Velocity = Vector2.new(math.cos(angle) * speed, math.sin(angle) * speed * 1.1),
			Spin = random:NextNumber(-720, 720),
			At = at,
		})
	end
	local elapsed = 0
	local life = 1.15
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		for _, piece in pieces do
			piece.Velocity += Vector2.new(0, 1500 * factor * dt)
			piece.Velocity *= (1 - 1.6 * dt)
			piece.At += piece.Velocity * dt
			piece.Gui.Position = UDim2.fromOffset(piece.At.X, piece.At.Y)
			piece.Gui.Rotation += piece.Spin * dt
			piece.Gui.BackgroundTransparency = math.clamp((elapsed - life * 0.6) / (life * 0.4), 0, 1)
		end
		if elapsed >= life then
			if connection ~= nil then
				connection:Disconnect()
			end
			for _, piece in pieces do
				piece.Gui:Destroy()
			end
		end
	end)
end

-- "UNLOCKED!" slams in over the screen (scale 1.6 -> 1, 0.25 s Back Out), holds, fades.
function StoreButtons.Slam(host: GuiObject?, text: string, color: Color3?): TextLabel?
	if host == nil then
		return nil
	end
	local label = Common.label(host, {
		Name = "LobbySlam",
		Text = text,
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromScale(0.5, 0.11),
		ZIndex = 61,
		Stroke = 6,
		MaxTextSize = 100,
		Color = color,
	})
	label.Text = text
	label.TextTransparency = 0
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Transparency = 0
	end
	local scale = label:FindFirstChild("LobbySlamScale") :: UIScale?
	if scale == nil then
		local created = Instance.new("UIScale")
		created.Name = "LobbySlamScale"
		created.Parent = label
		scale = created
	end
	local uiScale = scale :: UIScale
	local token = (label:GetAttribute("SlamToken") or 0) + 1
	label:SetAttribute("SlamToken", token)
	if UiFx.IsReducedMotion() then
		uiScale.Scale = 1
	else
		uiScale.Scale = 1.6
		TweenService:Create(uiScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	task.delay(1.4, function()
		if label.Parent == nil or label:GetAttribute("SlamToken") ~= token then
			return
		end
		UiFx.Tween(label, 0.3, { TextTransparency = 1 })
		if stroke ~= nil then
			UiFx.Tween(stroke, 0.3, { Transparency = 1 })
		end
		task.delay(0.35, function()
			if label.Parent ~= nil and label:GetAttribute("SlamToken") == token then
				label:Destroy()
			end
		end)
	end)
	return label
end

-- A white shockwave ring from a button (size x3 and fade, 0.4 s).
local function ring(button: GuiObject)
	local parent = button.Parent
	if parent == nil or not parent:IsA("GuiObject") or UiFx.IsReducedMotion() then
		return
	end
	local size = button.AbsoluteSize
	local d = math.max(size.X, size.Y)
	local circle = Instance.new("Frame")
	circle.Name = "LobbyRing"
	circle.BackgroundTransparency = 1
	circle.BorderSizePixel = 0
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	local center = button.AbsolutePosition + size / 2 - (parent :: GuiObject).AbsolutePosition
	circle.Position = UDim2.fromOffset(center.X, center.Y)
	circle.Size = UDim2.fromOffset(d, d)
	circle.ZIndex = button.ZIndex + 5
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local line = Instance.new("UIStroke")
	line.Color = Color3.new(1, 1, 1)
	line.Thickness = math.max(2, 6 * factorOf(button))
	line.Parent = circle
	mark(circle)
	circle.Parent = parent
	local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(circle, info, { Size = UDim2.fromOffset(d * 3, d * 3) }):Play()
	TweenService:Create(line, info, { Transparency = 1 }):Play()
	task.delay(0.45, function()
		circle:Destroy()
	end)
end

------------------------------------------------------------------------------------------------
-- The buttons
------------------------------------------------------------------------------------------------

type Look = { Color: Color3, Transparency: number }

local WHITE_FACE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(240, 246, 232)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 216, 196)),
})

local function strokeOf(holder: Instance?): UIStroke?
	return if holder ~= nil then holder:FindFirstChildOfClass("UIStroke") else nil
end

local function shadowOf(button: Instance?): any
	if button == nil then
		return nil
	end
	for _, child in button:GetChildren() do
		if child.ClassName == "UIShadow" then
			return child
		end
	end
	return nil
end

local function lerpSequence(a: ColorSequence, b: ColorSequence, alpha: number): ColorSequence
	local points: { ColorSequenceKeypoint } = {}
	for _, key in a.Keypoints do
		local other = b.Keypoints[1].Value
		for i = 1, #b.Keypoints - 1 do
			local k0, k1 = b.Keypoints[i], b.Keypoints[i + 1]
			if key.Time >= k0.Time and key.Time <= k1.Time then
				local u = if k1.Time > k0.Time then (key.Time - k0.Time) / (k1.Time - k0.Time) else 0
				other = k0.Value:Lerp(k1.Value, u)
			end
		end
		table.insert(points, ColorSequenceKeypoint.new(key.Time, key.Value:Lerp(other, alpha)))
	end
	return ColorSequence.new(points)
end

-- A light band crossing a rounded button / card every `period` seconds (a white Frame with the target's corner
-- and a moving transparency band: works on gradient faces, which UiFx.Shine's image copy can't brighten).
function StoreButtons.Band(target: GuiObject, period: number, z: number?): Frame?
	if UiFx.IsReducedMotion() then
		return nil
	end
	local existing = target:FindFirstChild("LobbyBand")
	if existing ~= nil then
		existing:Destroy()
	end
	local band = Instance.new("Frame")
	band.Name = "LobbyBand"
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BackgroundTransparency = 0
	band.BorderSizePixel = 0
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.fromScale(1, 1)
	band.ZIndex = z or 2
	band.Active = false
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		corner:Clone().Parent = band
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1))
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Rotation = 20
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = band
	mark(band)
	band.Parent = target
	local sweep = math.min(0.9, period * 0.3)
	TweenService:Create(
		gradient,
		TweenInfo.new(sweep, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, period - sweep),
		{ Offset = Vector2.new(1, 0) }
	):Play()
	return band
end

function StoreButtons.new(priceBtn: GuiButton?, giftBtn: GuiButton?, options: Options): Handle
	local connections: { RBXScriptConnection | { Disconnect: (any) -> () } } = {}
	local state: State = "Unavailable"
	local entry: StoreEntry? = nil
	local ready = false
	local waited = 0
	local destroyed = false
	local confetti = options.Color
	local self = {} :: Handle
	self.Price = priceBtn
	self.Gift = giftBtn

	local content = if priceBtn ~= nil then priceBtn:FindFirstChild("Content") else nil
	local priceLabel = if content ~= nil then content:FindFirstChild("Price") else nil
	local robux = if content ~= nil then content:FindFirstChild("Robux") else nil
	local priceFit = StatsCard.textFit(priceLabel :: GuiObject?)
	local contentSize = if content ~= nil and content:IsA("GuiObject") then content.Size else nil
	local priceSize = if priceLabel ~= nil and priceLabel:IsA("GuiObject") then priceLabel.Size else nil
	local robuxSize = if robux ~= nil and robux:IsA("GuiObject") then robux.Size else nil
	local face = if priceBtn ~= nil then priceBtn:FindFirstChildOfClass("UIGradient") else nil
	local faceColor = if face ~= nil then face.Color else nil

	-- press: into the hard shadow ---------------------------------------------------------------------------
	type Press = { Button: GuiButton, Rest: UDim2, Shadow: any, Token: number }
	local presses: { Press } = {}
	local function pressable(button: GuiButton?): Press?
		if button == nil then
			return nil
		end
		local press: Press = { Button = button, Rest = button.Position, Shadow = shadowOf(button), Token = 0 }
		table.insert(presses, press)
		return press
	end
	local function sink(press: Press, down: boolean)
		press.Token += 1
		local factor = factorOf(press.Button)
		local base = if press.Shadow ~= nil then press.Shadow:GetAttribute("BaseOffset") else nil
		local depth = if typeof(base) == "Vector2" then base.Y else 4
		local px = UiScale.pixels(depth, factor)
		local info = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if UiFx.IsReducedMotion() then
			info = TweenInfo.new(0)
		end
		TweenService:Create(press.Button, info, { Position = press.Rest + (if down then UDim2.fromOffset(0, px) else UDim2.new()) }):Play()
		if press.Shadow ~= nil then
			local rest = if typeof(base) == "Vector2"
				then UDim2.fromOffset(UiScale.pixels(base.X, factor), UiScale.pixels(base.Y, factor))
				else press.Shadow.Offset
			TweenService:Create(press.Shadow, info, { Offset = if down then UDim2.fromOffset(0, 0) else rest }):Play()
		end
	end

	-- hover: the inner outline turns opaque white -------------------------------------------------------------
	local function hoverable(button: GuiButton?, onVisual: ((visual: string) -> ())?)
		if button == nil then
			return
		end
		local handle = UiFx.Button(button, { HoverScale = 1.04, PressScale = 1 })
		local outline = strokeOf(button:FindFirstChild("Outline"))
		local rest: Look? = if outline ~= nil then { Color = outline.Color, Transparency = outline.Transparency } else nil
		local press = pressable(button)
		local down = false
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			if outline ~= nil and rest ~= nil then
				local hot = visual == "Hot" or visual == "Pressed"
				UiFx.Tween(outline, 0.12, {
					Color = if hot then Color3.new(1, 1, 1) else rest.Color,
					Transparency = if hot then 0 else rest.Transparency,
				})
			end
			local isDown = visual == "Pressed"
			if press ~= nil and isDown ~= down then
				down = isDown
				sink(press, isDown)
			end
			if onVisual ~= nil then
				onVisual(visual)
			end
		end))
		return handle
	end

	-- the price text and the Robux icon, centred together on the button
	local function setPrice(text: string, icon: boolean)
		if priceLabel == nil then
			return
		end
		Common.setLabel(priceLabel, text)
		if robux ~= nil and robux:IsA("GuiObject") then
			robux.Visible = icon
		end
		local fit = priceFit
		if fit == nil or contentSize == nil or priceSize == nil or content == nil or not content:IsA("GuiObject") then
			return
		end
		-- design widths in Content units: [icon][gap][text], the pair centred
		local iconW = if icon and robuxSize ~= nil then robuxSize.X.Scale * contentSize.X.Scale else 0
		local gapW = if icon and robuxSize ~= nil then (priceSize.X.Scale * contentSize.X.Scale) * 0.08 + iconW * 0.12 else 0
		local textW = priceSize.X.Scale * contentSize.X.Scale * StatsCard.textWidth(text) / fit.Measure
		local total = math.min(0.92, iconW + gapW + textW)
		local scaleText = textW
		if iconW + gapW + textW > 0.92 then
			scaleText = math.max(0.05, 0.92 - iconW - gapW)
		end
		content.Size = UDim2.new(total, 0, contentSize.Y.Scale, contentSize.Y.Offset)
		local priceGui = priceLabel :: GuiObject
		priceGui.Size = UDim2.new(scaleText / total, 0, priceSize.Y.Scale, priceSize.Y.Offset)
		priceGui.Position = UDim2.new((iconW + gapW + scaleText / 2) / total, 0, priceGui.Position.Y.Scale, 0)
		if robux ~= nil and robux:IsA("GuiObject") and robuxSize ~= nil and icon then
			robux.Size = UDim2.new(iconW / total, 0, robuxSize.Y.Scale, robuxSize.Y.Offset)
			robux.Position = UDim2.new((iconW / 2) / total, 0, robux.Position.Y.Scale, 0)
		end
	end

	-- the sparkle on the Robux icon (Idle only) ----------------------------------------------------------------
	local sparkle: ImageLabel? = nil
	local sparkleTweens: { Tween } = {}
	local function setSparkle(on: boolean)
		for _, tween in sparkleTweens do
			tween:Cancel()
		end
		table.clear(sparkleTweens)
		if sparkle ~= nil then
			sparkle.Visible = false
		end
		if not on or robux == nil or UiFx.IsReducedMotion() then
			return
		end
		if sparkle == nil then
			local star = Instance.new("ImageLabel")
			star.Name = "LobbySparkle"
			star.BackgroundTransparency = 1
			star.BorderSizePixel = 0
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position = UDim2.fromScale(0.9, 0.12)
			star.Size = UDim2.fromScale(0.62, 0.62)
			star.Image = StoreButtons.SparkleImage
			star.ZIndex = 5
			local scale = Instance.new("UIScale")
			scale.Scale = 0
			scale.Parent = star
			mark(star)
			star.Parent = robux
			sparkle = star
		end
		local star = sparkle :: ImageLabel
		star.Visible = true
		star.Rotation = 0
		local scale = star:FindFirstChildOfClass("UIScale") :: UIScale
		scale.Scale = 0
		local hold = StoreButtons.SparklePeriod - 0.4
		local grow = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1, true, hold), { Scale = 1 })
		local turn = TweenService:Create(star, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false, hold), { Rotation = 90 })
		grow:Play()
		turn:Play()
		table.insert(sparkleTweens, grow)
		table.insert(sparkleTweens, turn)
	end

	-- the waiting pulse -----------------------------------------------------------------------------------------
	local pulse: { Tween } = {}
	local function setPulse(on: boolean)
		for _, tween in pulse do
			tween:Cancel()
		end
		table.clear(pulse)
		local text = if priceLabel ~= nil then priceLabel:FindFirstChild("Text") else nil
		local shadow = if priceLabel ~= nil then priceLabel:FindFirstChild("Shadow") else nil
		for _, label in { text, shadow } do
			if label ~= nil and label:IsA("TextLabel") then
				label.TextTransparency = 0
				if on and not UiFx.IsReducedMotion() then
					local tween = TweenService:Create(label, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.4 })
					tween:Play()
					table.insert(pulse, tween)
				end
			end
		end
	end

	local faceToken = 0
	local function setFace(owned: boolean, animate: boolean)
		if face == nil or faceColor == nil then
			return
		end
		faceToken += 1
		local token = faceToken
		local from = face.Color
		local to = if owned then WHITE_FACE else faceColor :: ColorSequence
		if not animate or UiFx.IsReducedMotion() then
			face.Color = to
			return
		end
		local start = os.clock()
		task.spawn(function()
			while token == faceToken and not destroyed do
				local alpha = math.clamp((os.clock() - start) / 0.3, 0, 1)
				face.Color = lerpSequence(from, to, alpha)
				if alpha >= 1 then
					break
				end
				task.wait()
			end
		end)
	end

	local function show(animate: boolean)
		setPulse(state == "Waiting")
		setSparkle(state == "Idle")
		if state == "Idle" then
			setPrice(StoreButtons.priceText(entry), true)
		elseif state == "Waiting" then
			setPrice(StoreButtons.WaitingText, false)
		elseif state == "Owned" then
			setPrice(StoreButtons.OwnedText, false)
		else
			local priced = ready and entry ~= nil and type(entry.PriceRobux) == "number"
			setPrice(if priced then StoreButtons.NoPriceText else StoreButtons.SoonText, false)
		end
		setFace(state == "Owned", animate)
		if priceBtn ~= nil then
			priceBtn:SetAttribute("StoreState", state)
		end
	end

	local function shake(button: GuiButton?)
		if button == nil or UiFx.IsReducedMotion() then
			return
		end
		local press = nil
		for _, item in presses do
			if item.Button == button then
				press = item
			end
		end
		local rest = if press ~= nil then press.Rest else button.Position
		local px = UiScale.pixels(8, factorOf(button))
		task.spawn(function()
			for _, x in { px, -px, px, -px, px, -px, 0 } do
				if destroyed or button.Parent == nil then
					return
				end
				local tween = TweenService:Create(button, TweenInfo.new(0.3 / 7, Enum.EasingStyle.Sine), { Position = rest + UDim2.fromOffset(x, 0) })
				tween:Play()
				tween.Completed:Wait()
			end
		end)
	end

	local function notice(text: string?, kind: string?)
		if text ~= nil and options.Notice ~= nil then
			options.Notice(text, kind)
		end
	end

	local function run(effect: Effect?)
		if effect == "Request" then
			waited = 0
			show(false)
			if not options.OnBuy() then
				state = StoreButtons.restState(entry, ready)
				show(false)
			end
		elseif effect == "Success" then
			show(true)
			if priceBtn ~= nil then
				ring(priceBtn)
				local center = priceBtn.AbsolutePosition + priceBtn.AbsoluteSize / 2
				StoreButtons.Burst(options.Host, center, confetti)
			end
			StoreButtons.Slam(options.Host, "UNLOCKED!")
			UiFx.PlaySound(UiFx.Sounds.Confirm)
			if options.OnSuccess ~= nil then
				task.spawn(options.OnSuccess)
			end
		elseif effect == "Cancel" then
			show(false)
			shake(priceBtn)
		elseif effect == "Fail" then
			show(false)
			shake(priceBtn)
			UiFx.PlaySound(UiFx.Sounds.Error)
		elseif effect == "Owned" then
			notice("You own this bundle - gift it to a friend!", "Good")
		elseif effect == "Unavailable" or effect == "Soon" then
			show(false)
			local current = entry
			if not ready or current == nil or type(current.PriceRobux) ~= "number" then
				notice("This bundle opens soon", nil) -- no store / no product yet: not an error
			elseif current.OnSale == false then
				UiFx.PlaySound(UiFx.Sounds.Error)
				notice("This bundle isn't on sale right now", "Error")
			else
				UiFx.PlaySound(UiFx.Sounds.Error)
				notice("This bundle can't be bought right now", "Error")
			end
		end
	end

	-- wiring -----------------------------------------------------------------------------------------------------
	local priceHandle = hoverable(priceBtn, nil)
	if priceHandle ~= nil then
		table.insert(connections, priceHandle.Activated:Connect(function()
			local nextState, effect = StoreButtons.step(state, { Kind = "Press" })
			state = nextState
			run(effect)
		end))
	end
	local giftIcon = if giftBtn ~= nil then giftBtn:FindFirstChild("Icon") else nil
	local wiggle: Tween? = nil
	local giftHandle = hoverable(giftBtn, function(visual: string)
		if giftIcon == nil or not giftIcon:IsA("GuiObject") then
			return
		end
		if wiggle ~= nil then
			wiggle:Cancel()
			wiggle = nil
		end
		if visual == "Hot" and not UiFx.IsReducedMotion() then
			giftIcon.Rotation = -12
			local tween = TweenService:Create(giftIcon, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 12 })
			tween:Play()
			wiggle = tween
		else
			giftIcon.Rotation = 0
		end
	end)
	if giftHandle ~= nil then
		table.insert(connections, giftHandle.Activated:Connect(function()
			options.OnGift()
		end))
	end
	-- (2026-11-12, audit client_ui_lobby#46) kept: its endless sweep goes with Destroy
	local band: Frame? = nil
	if priceBtn ~= nil then
		band = StoreButtons.Band(priceBtn, StoreButtons.ShinePeriod, 2)
	end
	show(false)

	function self.Sync(_self: Handle, newEntry: StoreEntry?, isReady: boolean)
		entry = newEntry
		ready = isReady
		local before = state
		local nextState = StoreButtons.step(state, { Kind = "Sync", Entry = newEntry, Ready = isReady })
		state = nextState
		show(before ~= state and state == "Owned")
	end

	function self.Result(_self: Handle, ok: boolean, reason: string?)
		local nextState, effect = StoreButtons.step(state, { Kind = "Result", Ok = ok, Reason = reason })
		local before = state
		state = nextState
		if effect ~= nil then
			run(effect)
			if effect == "Fail" then
				notice(StoreButtons.reasonText(reason), "Error")
			end
		elseif before ~= state then
			show(state == "Owned")
		end
	end

	function self.Step(_self: Handle, dt: number)
		if state ~= "Waiting" then
			return
		end
		waited += dt
		if waited >= StoreButtons.Timeout then
			local nextState, effect = StoreButtons.step(state, { Kind = "Timeout", Entry = entry, Ready = ready })
			state = nextState
			if effect ~= nil then
				run(effect)
			else
				show(state == "Owned")
			end
		end
	end

	function self.SetColor(_self: Handle, color: Color3)
		confetti = color
	end

	function self.GetState(_self: Handle): State
		return state
	end

	function self.Inspect(_self: Handle): { [string]: any }
		return {
			State = state,
			Price = Common.labelText(priceLabel),
			RobuxShown = robux ~= nil and robux:IsA("GuiObject") and robux.Visible,
			Waited = waited,
			Ready = ready,
		}
	end

	function self.Destroy(_self: Handle)
		destroyed = true
		setPulse(false)
		setSparkle(false)
		if wiggle ~= nil then
			wiggle:Cancel()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if band ~= nil then
			band:Destroy() -- (audit client_ui_lobby#46) its RepeatCount -1 tween goes with it
			band = nil
		end
	end

	return self
end

return StoreButtons
