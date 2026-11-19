--!strict
--[[
	MonetizationPackScreen binder — the bundle card (designer screen "MonetizationPackScreen", Figma "Splatoon UI" >
	Gameplay HUD > MonetizationPack 586:556, ChestSingle 586:585; weapon showroom, user request 2026-10-08;
	PLAN §2, decisions S6, S14, S15). A popup over the lobby (ScreenPolicy layer Popup): it never hides the lobby.

	Parts (Screen.Bundle, the aspect-locked card section):
	  ChestSingle            the card: Splatter, Shine, Sparkle1 / Sparkle2 (they twinkle), Outline, Render (the
	                         bundle's CardImage), GiftBtn, PriceBtn (Content { Robux, Price }), Title (DisplayName),
	                         NewTag ("NEW!" until NewUntil), ValueLabel (ValueText)
	  InspectBtn { Icon, Label }   "Click here to Inspect"; the chest and the card body inspect too
	  Timer                  the countdown "100D 00H 43M 23S" to EndsAt, from workspace:GetServerTimeNow(), written
	                         once a second; it pulses under an hour; at 0 the card closes (actions.Expired)
	  CloseBtn               closes (also a click on Screen.Backdrop, Escape / Backspace / gamepad B: the controller)
	The buy and gift buttons are StoreButtons (binder.Buttons), wired by the controller.
	Tweens (§2): appear (the backdrop dims; the card pops 0.6 -> 1.04 -> 1, then NEW! stamps in and the title slides
	12 px), idle (the chest bobs and sways, the sparkles twinkle out of step, a light band crosses the card every
	~4 s, NEW! wobbles), hover on the card / chest / Inspect (the chest grows 1.06 and tilts 3°, the magnifier
	wiggles), Inspect (a chest bump before the TV transition), close (0.92 and the screen's fade), success (the
	chest pops with a white flash, NEW! flips away).
	Pure helpers for specs: MonetizationPackScreen.countdownText, .pickBundle, .popDecision, .popReason, .isTripBack,
	.productReady, .Parts; .tripBack() / .buyable(bundle) read this client (TeleportData, Studio).
	(2026-11-06, live audit #3: reference/live_audit_2026-11-06/fixes/ui_join) The join popup also skips a trip back
	from a match server (TeleportData Kind "Return": live, every match -> lobby trip is a new client session, so the
	card popped after every match) and, live, a bundle whose product isn't created yet (ProductId 0: an unbuyable SOON
	price). Studio still pops it (its test purchases work).
	(2026-11-11, Update List build D14; reference/update_list/build/ul-lobby/CHANGES.md) The Update List's own join pop goes
	first through the same gate (updateListReason / updateListDecision); PopContext.UpdateList = true (it is open, or still
	owed this join) makes this card wait (reason "UpdateList").
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players") -- (2026-11-06) the Studio-only stand-in attributes
local RunService = game:GetService("RunService") -- (2026-11-06) Studio pops an unmade product (test purchases)
local TeleportService = game:GetService("TeleportService") -- (2026-11-06) the arrival's TeleportData

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local Common = require(script.Parent.Parent.Common)
local StoreButtons = require(script.Parent.Parent.StoreButtons)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)

type Bundle = BundleCatalog.Bundle

export type Actions = {
	Inspect: () -> (),
	Close: () -> (),
	Buy: () -> boolean,
	Gift: () -> (),
	Expired: () -> (),
}

export type Binder = {
	Gui: ScreenGui,
	Buttons: StoreButtons.Handle,
	SetBundle: (self: Binder, bundle: Bundle?, now: number) -> (),
	GetBundle: (self: Binder) -> Bundle?,
	Tick: (self: Binder, now: number) -> (),
	Step: (self: Binder, dt: number) -> (),
	PlayOpen: (self: Binder) -> (),
	PlayClose: (self: Binder) -> (),
	PlayInspect: (self: Binder) -> (),
	Celebrate: (self: Binder) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

export type PopContext = {
	Pending: boolean, -- this join's popup hasn't happened (or been skipped) yet
	InLobby: boolean, -- the lobby shows (not deployed, not covered by results / the vote)
	LobbyScreen: boolean, -- the lobby's main screen is the one on display (not loadouts / the shop)
	Busy: boolean, -- deploying, the settings panel, the vote panel, the room, another popup
	IntroDone: boolean, -- the lobby's entrance intro has played out
	Known: boolean, -- the profile or the store catalog arrived (ownership is known)
	Waited: number, -- seconds since the intro ended
	Bundle: Bundle?, -- the bundle the card would show (nil: none on sale and unowned)
	-- (2026-11-06, live audit #3) nil = as before (false / true)
	TripBack: boolean?, -- a match server sent this client back (MonetizationPackScreen.tripBack)
	Buyable: boolean?, -- the bundle can be bought here (MonetizationPackScreen.buyable): live, its product exists
	-- (2026-11-11, Update List D14) nil = as before
	UpdateList: boolean?, -- the Update List is open, or its join pop is still owed (it goes first: this card waits)
}

-- (2026-11-11, Update List D14) the Update List's join pop: this card's gate + its own facts (updateListReason)
export type UpdateListContext = {
	Pending: boolean, -- this join's Update List pop hasn't been decided yet
	InLobby: boolean,
	LobbyScreen: boolean,
	Busy: boolean,
	IntroDone: boolean,
	Known: boolean, -- the profile (its settings: LastSeenUpdate) arrived
	Waited: number,
	TripBack: boolean?,
	Controller: boolean, -- Controllers.UpdateListController is there and on (its Enabled attribute isn't false)
	Bound: boolean, -- its screen (UpdateListScreen) is bound
	Latest: number, -- UpdateLogModel.latest() (0: an empty log, D23)
	Wanted: boolean?, -- UpdateListController:ShouldAutoOpen() (a new update, AutoOpen on, not shown this session)
}

export type Decision = "Show" | "Skip" | "Wait"

local MonetizationPackScreen = {}

MonetizationPackScreen.Design = "MonetizationPack"
MonetizationPackScreen.KnownWait = 8 -- seconds the popup waits for the profile / store before it shows anyway
MonetizationPackScreen.Parts = table.freeze({
	"Screen.Backdrop",
	"Screen.Bundle.ChestSingle",
	"Screen.Bundle.ChestSingle.Splatter",
	"Screen.Bundle.ChestSingle.Shine",
	"Screen.Bundle.ChestSingle.Sparkle1",
	"Screen.Bundle.ChestSingle.Sparkle2",
	"Screen.Bundle.ChestSingle.Outline",
	"Screen.Bundle.ChestSingle.Render",
	"Screen.Bundle.ChestSingle.GiftBtn",
	"Screen.Bundle.ChestSingle.GiftBtn.Icon",
	"Screen.Bundle.ChestSingle.PriceBtn",
	"Screen.Bundle.ChestSingle.PriceBtn.Content.Price",
	"Screen.Bundle.ChestSingle.PriceBtn.Content.Robux",
	"Screen.Bundle.ChestSingle.Title",
	"Screen.Bundle.ChestSingle.NewTag",
	"Screen.Bundle.ChestSingle.ValueLabel",
	"Screen.Bundle.InspectBtn",
	"Screen.Bundle.InspectBtn.Icon",
	"Screen.Bundle.InspectBtn.Label",
	"Screen.Bundle.Timer",
	"Screen.Bundle.CloseBtn",
})

local PULSE_UNDER = 3600 -- seconds: the countdown pulses in its last hour

-- The countdown's text at `now` (the card's format, "100D 00H 43M 23S").
function MonetizationPackScreen.countdownText(bundle: Bundle, now: number): string
	return BundleCatalog.formatCountdown(BundleCatalog.secondsLeft(bundle, now))
end

--[[
	The bundle the card shows: the first of `order` that is on sale and, unless `includeOwned`, not owned. The
	join popup skips owned bundles (S6); the shop's entry shows an owned one too (its button reads OWNED).
]]
function MonetizationPackScreen.pickBundle(
	order: { string },
	bundles: { [string]: Bundle },
	onSale: (bundle: Bundle) -> boolean,
	owned: (bundle: Bundle) -> boolean,
	includeOwned: boolean?
): Bundle?
	local fallback: Bundle? = nil
	for _, id in order do
		local bundle = bundles[id]
		if bundle ~= nil and onSale(bundle) then
			if not owned(bundle) then
				return bundle
			end
			fallback = fallback or bundle
		end
	end
	return if includeOwned then fallback else nil
end

--[[
	(2026-11-06, live audit #3) Studio-only stand-ins for a playtest check, LocalPlayer attributes read while the popup
	is pending (set them in the first seconds of a playtest, under the loading screen):
	  BundlePopArrival = "Return"   this session arrived on a trip back from a match server (any TeleportData Kind)
	  BundlePopLiveRules = true     the live product rule: an unmade product (ProductId 0) is not buyable
]]
MonetizationPackScreen.ArrivalAttribute = "BundlePopArrival"
MonetizationPackScreen.LiveRulesAttribute = "BundlePopLiveRules"

-- A TeleportData that a match server sent the player back to a lobby with (MatchPlaceReceiver.ReturnData; the
-- server's MatchReconnect.isTripBack reads the same field). Pure.
function MonetizationPackScreen.isTripBack(teleportData: any): boolean
	return type(teleportData) == "table" and teleportData.Kind == "Return"
end

-- Can the bundle be bought? Its product exists (ProductId > 0), or Studio, where an unmade product is a test
-- purchase (ShopCatalog.StudioTestPurchases). Pure.
function MonetizationPackScreen.productReady(bundle: Bundle?, studio: boolean): boolean
	if bundle == nil then
		return false
	end
	local id = bundle.ProductId
	return studio or (type(id) == "number" and id > 0)
end

local arrival: any = nil -- this client's TeleportData, read once (false: none)

local function studioAttribute(name: string): any
	if not RunService:IsStudio() then
		return nil
	end
	local player = Players.LocalPlayer
	return if player ~= nil then player:GetAttribute(name) else nil
end

-- This client session arrived on a trip back from a match server (TeleportService:GetLocalPlayerTeleportData()).
function MonetizationPackScreen.tripBack(): boolean
	local kind = studioAttribute(MonetizationPackScreen.ArrivalAttribute)
	if type(kind) == "string" then
		return MonetizationPackScreen.isTripBack({ Kind = kind })
	end
	if arrival == nil then
		local ok, data = pcall(function(): any
			return TeleportService:GetLocalPlayerTeleportData()
		end)
		arrival = if ok and data ~= nil then data else false
	end
	return MonetizationPackScreen.isTripBack(arrival)
end

-- The bundle can be bought on this client: live only once its product exists; Studio always (unless the
-- BundlePopLiveRules stand-in asks for the live rule).
function MonetizationPackScreen.buyable(bundle: Bundle?): boolean
	local studio = RunService:IsStudio() and studioAttribute(MonetizationPackScreen.LiveRulesAttribute) ~= true
	return MonetizationPackScreen.productReady(bundle, studio)
end

local DECISIONS: { [string]: Decision } = {
	Show = "Show",
	Done = "Skip",
	TripBack = "Skip",
	NoBundle = "Skip",
	Unbuyable = "Skip",
	Away = "Wait",
	Unknown = "Wait",
	-- (2026-11-11, Update List D14) this card waits for the Update List; the Update List's own reasons
	UpdateList = "Wait",
	Off = "Skip",
	Empty = "Skip",
	Unbound = "Skip",
	Seen = "Skip",
}

--[[
	The join popup's rule (2026-10-08, S6): once per join (client memory: every rejoin pops again), after the
	lobby's entrance intro, on the lobby's main screen, never while deploying, in a match, under the results / the
	vote or another menu; skipped (for this join) when the player owns the bundle or nothing is on sale.
	(2026-11-06, live audit #3) Also skipped for the session on a trip back from a match server (TripBack), and when
	the bundle can't be bought here (Buyable false: live, its product isn't created yet).
	popReason names the rule: "Show" | "Done" (already happened) | "TripBack" | "Away" (not on the lobby's main screen,
	busy, or before the intro) | "Unknown" (ownership not known yet) | "NoBundle" (owned / nothing on sale) | "Unbuyable" |
	"UpdateList" (2026-11-11: the Update List is open or its join pop still owed: it goes first, D14).
]]
function MonetizationPackScreen.popReason(ctx: PopContext): string
	if not ctx.Pending then
		return "Done"
	end
	if ctx.TripBack == true then
		return "TripBack"
	end
	if not ctx.InLobby or not ctx.LobbyScreen or ctx.Busy or not ctx.IntroDone then
		return "Away"
	end
	-- (2026-11-11, Update List D14) the Update List goes first: wait while it is open or still owed this join
	if ctx.UpdateList == true then
		return "UpdateList"
	end
	if not ctx.Known and ctx.Waited < MonetizationPackScreen.KnownWait then
		return "Unknown"
	end
	if ctx.Bundle == nil then
		return "NoBundle"
	end
	if ctx.Buyable == false then
		return "Unbuyable"
	end
	return "Show"
end

function MonetizationPackScreen.popDecision(ctx: PopContext): Decision
	return DECISIONS[MonetizationPackScreen.popReason(ctx)]
end

--[[
	(2026-11-11, Update List build D14; reference/update_list/PLAN.md section 8) the Update List opens by itself once per new
	update after the loading screen, before this card, through this card's gate: never on a trip back from a match, only
	on the lobby's main screen with its intro played and nothing busy, the profile known (or KnownWait seconds). Reasons:
	"Show" | "Done" (decided already) | "TripBack" | "Off" (no UpdateListController, or its Enabled is false) | "Empty"
	(no update in the log, D23) | "Away" | "Unknown" (the profile or the screen not there yet) | "Unbound" (still no
	screen after KnownWait) | "Seen" (ShouldAutoOpen() is false: nothing new for this player, AutoOpen off, shown).
]]
function MonetizationPackScreen.updateListReason(ctx: UpdateListContext): string
	if not ctx.Pending then
		return "Done"
	end
	if ctx.TripBack == true then
		return "TripBack"
	end
	if not ctx.Controller then
		return "Off"
	end
	if ctx.Latest <= 0 then
		return "Empty"
	end
	if not ctx.InLobby or not ctx.LobbyScreen or ctx.Busy or not ctx.IntroDone then
		return "Away"
	end
	if (not ctx.Known or not ctx.Bound) and ctx.Waited < MonetizationPackScreen.KnownWait then
		return "Unknown"
	end
	if not ctx.Bound then
		return "Unbound"
	end
	if ctx.Wanted ~= true then
		return "Seen"
	end
	return "Show"
end

function MonetizationPackScreen.updateListDecision(ctx: UpdateListContext): Decision
	return DECISIONS[MonetizationPackScreen.updateListReason(ctx)]
end

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function buttonChild(parent: Instance?, name: string): GuiButton?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiButton") then found else nil
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

local function uiScale(target: GuiObject, name: string): UIScale
	local found = target:FindFirstChild(name)
	if found ~= nil and found:IsA("UIScale") then
		return found
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	mark(scale)
	scale.Parent = target
	return scale
end

function MonetizationPackScreen.new(gui: ScreenGui, actions: Actions): Binder
	local connections: { any } = {}
	local loops: { Tween } = {} -- idle tweens (only while the card shows)
	local screen = gui:FindFirstChild("Screen")
	local bundleFrame = guiChild(screen, "Bundle")
	local chest = guiChild(bundleFrame, "ChestSingle")
	local render = guiChild(chest, "Render")
	local title = guiChild(chest, "Title")
	local newTag = guiChild(chest, "NewTag")
	local valueLabel = guiChild(chest, "ValueLabel")
	local timer = guiChild(bundleFrame, "Timer") or guiChild(bundleFrame, "Countdown")
	local inspectBtn = buttonChild(bundleFrame, "InspectBtn")
	local inspectIcon = guiChild(inspectBtn, "Icon")
	local closeBtn = buttonChild(bundleFrame, "CloseBtn")
	local backdrop = guiChild(screen, "Backdrop")
	local sparkles = { guiChild(chest, "Sparkle1") or guiChild(chest, "Sparkle"), guiChild(chest, "Sparkle2") }
	local current: Bundle? = nil
	local shownSecond = -1
	local pulsing: Tween? = nil
	local expired = false
	local celebrated = false
	local self = {} :: Binder
	self.Gui = gui

	-- authored rests (the tweens always come back to them)
	local renderRest = if render ~= nil then { Position = render.Position, Rotation = render.Rotation } else nil
	local titleRest = if title ~= nil then title.Position else nil
	local newRest = if newTag ~= nil then newTag.Rotation else 0
	local iconRest = if inspectIcon ~= nil then inspectIcon.Rotation else 0
	local timerRest = if timer ~= nil and timer:IsA("TextLabel") then timer.TextTransparency else 0
	local pop = if bundleFrame ~= nil then uiScale(bundleFrame, "LobbyPop") else nil
	local chestScale = if render ~= nil then uiScale(render, "LobbyHover") else nil
	local newScale = if newTag ~= nil then uiScale(newTag, "LobbyStamp") else nil

	local notice = if screen ~= nil and screen:IsA("GuiObject")
		then Common.notice(screen, UDim2.fromScale(0.5, 0.775), UDim2.fromScale(0.42, 0.038))
		else nil

	local function on(target: GuiButton?, callback: () -> (), options: UiFx.ButtonOptions?): UiFx.ButtonHandle?
		if target == nil then
			return nil
		end
		local handle = UiFx.Button(target, options)
		table.insert(connections, handle.Activated:Connect(callback))
		return handle
	end

	-- the buy / gift buttons ---------------------------------------------------------------------------------------
	self.Buttons = StoreButtons.new(buttonChild(chest, "PriceBtn"), buttonChild(chest, "GiftBtn"), {
		OnBuy = actions.Buy,
		OnGift = actions.Gift,
		Notice = function(text: string, kind: string?)
			self:Notice(text, kind)
		end,
		Host = if screen ~= nil and screen:IsA("GuiObject") then screen else nil,
		OnSuccess = function()
			self:Celebrate()
		end,
	})

	-- hover on the card / chest / Inspect: the chest grows and tilts, the magnifier wiggles -----------------------
	local hovered: { [Instance]: boolean } = {}
	local wiggle: Tween? = nil
	local function setHover(source: Instance, hot: boolean)
		hovered[source] = if hot then true else nil
		local any = next(hovered) ~= nil
		if chestScale ~= nil and render ~= nil and renderRest ~= nil then
			UiFx.Tween(chestScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if any then 1.06 else 1 })
		end
		if inspectIcon ~= nil then
			if wiggle ~= nil then
				wiggle:Cancel()
				wiggle = nil
			end
			if any and not UiFx.IsReducedMotion() then
				inspectIcon.Rotation = iconRest - 14
				local tween = TweenService:Create(inspectIcon, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Rotation = iconRest + 14 })
				tween:Play()
				tween.Completed:Once(function()
					if inspectIcon ~= nil then
						inspectIcon.Rotation = iconRest
					end
				end)
				wiggle = tween
			else
				inspectIcon.Rotation = iconRest
			end
		end
	end

	local function inspect()
		self:PlayInspect()
		actions.Inspect()
	end

	-- the card body (under the buttons): a click inspects too
	local body: TextButton? = nil
	if chest ~= nil then
		local hit = Instance.new("TextButton")
		hit.Name = "LobbyBodyHit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.BorderSizePixel = 0
		hit.AutoButtonColor = false
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = if render ~= nil then render.ZIndex else 6 -- above the chest, under the buy / gift buttons
		hit.Selectable = false
		mark(hit)
		hit.Parent = chest
		body = hit
		local handle = on(hit, inspect, { HoverScale = 1, PressScale = 1, HoverSound = false, SelectionRing = false })
		if handle ~= nil then
			table.insert(connections, handle.StateChanged:Connect(function(visual: string)
				setHover(hit, visual == "Hot" or visual == "Pressed")
			end))
		end
	end
	local inspectHandle = on(inspectBtn, inspect, { Sound = UiFx.Sounds.Confirm })
	if inspectHandle ~= nil and inspectBtn ~= nil then
		local target: GuiButton = inspectBtn
		table.insert(connections, inspectHandle.StateChanged:Connect(function(visual: string)
			setHover(target, visual == "Hot" or visual == "Pressed")
		end))
	end
	on(closeBtn, actions.Close, { Sound = UiFx.Sounds.Back })
	if backdrop ~= nil then
		table.insert(connections, backdrop.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				actions.Close()
			end
		end))
	end
	-- gamepad: Inspect first, then down to the gift / buy row; the close button above
	local giftBtn = self.Buttons.Gift
	local priceBtn = self.Buttons.Price
	if inspectBtn ~= nil then
		local target = inspectBtn :: any
		target.NextSelectionDown = giftBtn
		target.NextSelectionUp = closeBtn
		target.NextSelectionRight = closeBtn
	end
	if giftBtn ~= nil then
		local target = giftBtn :: any
		target.NextSelectionRight = priceBtn
		target.NextSelectionUp = inspectBtn
	end
	if priceBtn ~= nil then
		local target = priceBtn :: any
		target.NextSelectionLeft = giftBtn
		target.NextSelectionUp = inspectBtn
	end
	if closeBtn ~= nil then
		(closeBtn :: any).NextSelectionDown = inspectBtn
	end

	-- idle motion ---------------------------------------------------------------------------------------------------
	local function stopLoops()
		for _, tween in loops do
			tween:Cancel()
		end
		table.clear(loops)
		if render ~= nil and renderRest ~= nil then
			render.Position = renderRest.Position
			render.Rotation = renderRest.Rotation
		end
		if newTag ~= nil then
			newTag.Rotation = newRest
		end
		for _, sparkle in sparkles do
			if sparkle ~= nil then
				local scale = sparkle:FindFirstChild("LobbyTwinkle")
				if scale ~= nil and scale:IsA("UIScale") then
					scale.Scale = 1
				end
				sparkle.Rotation = 0
			end
		end
		local band = if chest ~= nil then chest:FindFirstChild("LobbyBand") else nil
		if band ~= nil then
			band:Destroy()
		end
	end

	local function loop(target: Instance, info: TweenInfo, goals: { [string]: any })
		local tween = TweenService:Create(target, info, goals)
		tween:Play()
		table.insert(loops, tween)
	end

	local function startLoops()
		stopLoops()
		if UiFx.IsReducedMotion() then
			return
		end
		if render ~= nil and renderRest ~= nil then
			-- the chest bobs ±4 px (2 s) and sways ±2°
			local px = 4 * (if gui.AbsoluteSize.Y > 0 then gui.AbsoluteSize.Y / 1080 else 1)
			render.Position = renderRest.Position - UDim2.fromOffset(0, px)
			loop(render, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = renderRest.Position + UDim2.fromOffset(0, px) })
			render.Rotation = renderRest.Rotation - 2
			loop(render, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = renderRest.Rotation + 2 })
		end
		for index, sparkle in sparkles do
			if sparkle ~= nil then
				-- scale 0 -> 1 -> 0 with a 90° turn in 0.4 s, every 1.25 s, out of step
				local scale = uiScale(sparkle, "LobbyTwinkle")
				scale.Scale = 0
				sparkle.Rotation = 0
				local delay = 0.85
				local offset = (index - 1) * 0.6
				task.delay(offset, function()
					if scale.Parent == nil or #loops == 0 then
						return
					end
					loop(scale, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1, true, delay), { Scale = 1 })
					loop(sparkle, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false, delay), { Rotation = 90 })
				end)
			end
		end
		if chest ~= nil then
			StoreButtons.Band(chest, 4, 2)
		end
	end

	-- NEW! wobbles ±3° (1.2 s), once its stamp has landed
	local function wobbleNew()
		if newTag == nil or not newTag.Visible or UiFx.IsReducedMotion() or not gui.Enabled then
			return
		end
		newTag.Rotation = newRest - 3
		loop(newTag, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 0), { Rotation = newRest + 3 })
	end

	-- fill -----------------------------------------------------------------------------------------------------------
	local function writeTimer(now: number)
		local bundle = current
		if bundle == nil or timer == nil then
			return
		end
		local left = BundleCatalog.secondsLeft(bundle, now)
		local second = math.floor(left)
		if second ~= shownSecond then
			shownSecond = second
			Common.setLabel(timer, MonetizationPackScreen.countdownText(bundle, now))
		end
		local pulse = left > 0 and left < PULSE_UNDER and not UiFx.IsReducedMotion()
		if pulse and pulsing == nil and timer:IsA("TextLabel") then
			local tween = TweenService:Create(timer, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.3 })
			tween:Play()
			pulsing = tween
		elseif not pulse and pulsing ~= nil then
			(pulsing :: Tween):Cancel()
			pulsing = nil
			if timer:IsA("TextLabel") then
				timer.TextTransparency = timerRest
			end
		end
		if left <= 0 and not expired then
			expired = true
			task.spawn(actions.Expired)
		end
	end

	function self.SetBundle(_self: Binder, bundle: Bundle?, now: number)
		current = bundle
		shownSecond = -1
		expired = false
		celebrated = false
		if bundle == nil then
			return
		end
		Common.setLabel(title, bundle.DisplayName)
		Common.setLabel(valueLabel, bundle.ValueText)
		if render ~= nil and render:IsA("ImageLabel") and bundle.CardImage ~= "" then
			render.Image = bundle.CardImage
		end
		if newTag ~= nil then
			newTag.Visible = BundleCatalog.isNew(bundle, now)
			newTag.Rotation = newRest
			if newScale ~= nil then
				newScale.Scale = 1
			end
		end
		writeTimer(now)
	end

	function self.GetBundle(_self: Binder): Bundle?
		return current
	end

	function self.Tick(_self: Binder, now: number)
		writeTimer(now)
	end

	function self.Step(_self: Binder, dt: number)
		self.Buttons:Step(dt)
	end

	function self.PlayOpen(_self: Binder)
		startLoops()
		local reduced = UiFx.IsReducedMotion()
		if pop ~= nil then
			pop.Scale = if reduced then 1 else 0.6
			if not reduced then
				TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
		if reduced then
			return
		end
		if newTag ~= nil and newTag.Visible and newScale ~= nil then
			-- NEW! stamps in after the pop: scale 1.6 -> 1, rotation -30° -> its own -15.8° (0.25 s Back Out)
			newScale.Scale = 0
			local stamp = newScale
			task.delay(0.28, function()
				if stamp.Parent == nil then
					return
				end
				stamp.Scale = 1.6
				if newTag ~= nil then
					newTag.Rotation = newRest - 14
					TweenService:Create(newTag, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = newRest }):Play()
				end
				local landing = TweenService:Create(stamp, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				landing:Play()
				landing.Completed:Once(function(state: Enum.PlaybackState)
					if state == Enum.PlaybackState.Completed then
						wobbleNew()
					end
				end)
			end)
		end
		if title ~= nil and titleRest ~= nil then
			-- the title slides in 12 px
			local px = 12 * (if gui.AbsoluteSize.Y > 0 then gui.AbsoluteSize.Y / 1080 else 1)
			title.Position = titleRest + UDim2.fromOffset(px, 0)
			TweenService:Create(title, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.12), { Position = titleRest }):Play()
		end
	end

	-- (2026-11-12, audit client_ui_lobby#19) the idle loops stop when the gui goes off (PlayClose's 0.2 s check missed a
	-- longer hide fade: eight or more RepeatCount -1 tweens kept running on the hidden card until the next open)
	table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			stopLoops()
		end
	end))

	function self.PlayClose(_self: Binder)
		if pop ~= nil and not UiFx.IsReducedMotion() then
			TweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 }):Play()
		end
		-- (audit client_ui_lobby#19) the countdown's pulse stops with the close (the step starts it again on the next show)
		if pulsing ~= nil then
			(pulsing :: Tween):Cancel()
			pulsing = nil
			if timer ~= nil and timer:IsA("TextLabel") then
				timer.TextTransparency = timerRest
			end
		end
		task.delay(0.2, function()
			if not gui.Enabled then
				stopLoops()
			end
		end)
		table.clear(hovered)
	end

	-- Inspect: a chest bump (1 -> 1.15 -> 1, 0.18 s) as the TV transition starts
	function self.PlayInspect(_self: Binder)
		if chestScale == nil or UiFx.IsReducedMotion() then
			return
		end
		local scale = chestScale :: UIScale
		local up = TweenService:Create(scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.15 })
		up:Play()
		up.Completed:Once(function()
			TweenService:Create(scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
		end)
	end

	-- Success on the card: the chest pops with a white flash and NEW! flips away.
	function self.Celebrate(_self: Binder)
		if celebrated then
			return
		end
		celebrated = true
		if render ~= nil and chestScale ~= nil and not UiFx.IsReducedMotion() then
			local flash = Instance.new("Frame")
			flash.Name = "LobbyFlash"
			flash.BackgroundColor3 = Color3.new(1, 1, 1)
			flash.BackgroundTransparency = 0.15
			flash.BorderSizePixel = 0
			flash.AnchorPoint = Vector2.new(0.5, 0.5)
			flash.Position = render.Position
			flash.Size = UDim2.fromScale(render.Size.X.Scale * 0.3, render.Size.Y.Scale * 0.3)
			flash.ZIndex = render.ZIndex - 1
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = flash
			mark(flash)
			flash.Parent = render.Parent
			TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(render.Size.X.Scale * 1.5, render.Size.Y.Scale * 1.5),
				BackgroundTransparency = 1,
			}):Play()
			task.delay(0.5, function()
				flash:Destroy()
			end)
			local scale = chestScale :: UIScale
			local up = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.22 })
			up:Play()
			up.Completed:Once(function()
				TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end)
		end
		if newTag ~= nil and newTag.Visible and newScale ~= nil then
			local tag = newTag
			local scale = newScale
			if UiFx.IsReducedMotion() then
				tag.Visible = false
			else
				TweenService:Create(tag, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Rotation = newRest + 200 }):Play()
				local away = TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
				away:Play()
				away.Completed:Once(function()
					tag.Visible = false
					tag.Rotation = newRest
					scale.Scale = 1
				end)
			end
		end
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		if notice ~= nil then
			notice:Show(text, kind)
		end
	end

	function self.GetDefault(_self: Binder): GuiObject?
		return inspectBtn
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local missing: { string } = {}
		for _, path in MonetizationPackScreen.Parts do
			if Common.find(gui, path) == nil then
				table.insert(missing, path)
			end
		end
		return {
			Design = MonetizationPackScreen.Design,
			Bundle = if current ~= nil then current.Id else nil,
			Title = Common.labelText(title),
			Value = Common.labelText(valueLabel),
			Timer = Common.labelText(timer),
			New = newTag ~= nil and newTag.Visible,
			Image = if render ~= nil and render:IsA("ImageLabel") then render.Image else nil,
			Store = self.Buttons:Inspect(),
			Missing = missing,
			Idle = #loops,
			BodyHit = body ~= nil,
			Notice = if notice ~= nil then notice.Label.Text else nil,
		}
	end

	function self.Destroy(_self: Binder)
		stopLoops()
		if pulsing ~= nil then
			(pulsing :: Tween):Cancel()
		end
		if wiggle ~= nil then
			wiggle:Cancel()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		self.Buttons:Destroy()
		if notice ~= nil then
			notice:Destroy()
		end
		if body ~= nil then
			body:Destroy()
		end
	end

	return self
end

return MonetizationPackScreen
