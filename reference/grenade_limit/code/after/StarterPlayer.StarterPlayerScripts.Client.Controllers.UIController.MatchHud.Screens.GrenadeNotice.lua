--!strict
--[[
	GrenadeNotice — the Grenade key's "out of grenades" state (grenade limit, user request 2026-10-10: "if a user tries
	to throw a grenade after they hit the limit of 2 grenades before death ... a notification where the grenade button
	is ... 'Out of grenades'"). Runtime additions in the GameplayHUDScreen clone only:

	  * none left this life (the record's GrenadesLeft is 0): the KeyBar's Grenade shortcut greys out (its text and
	    key cap colours: screen fades own every transparency, so this never touches one)
	  * a throw asked for with none left (SubSpecialController.GrenadeRefused, through MatchHud): "OUT OF GRENADES"
	    pops up right above the shortcut in the HUD's text style (a copy of the shortcut's own "Grenade" label, in the
	    ink warning's red), the shortcut shakes, and the message shrinks away after Hold seconds (scale only)
	The key bar is PC / console only (GameplayScreen hides it on touch and under the open map), so is all of this;
	touch shows the same message above its BOMB button (MobileController / TouchView).

		GrenadeNotice.new(screenRoot) -> Notice?    (nil when the screen has no KeyBar.GrenadeShortcut)
		:Refused(now)   :Step({ Now, Empty })   :Inspect()   :Destroy()
		GrenadeNotice.popScale(age, reduced?) -> number?   the message's scale `age` s after a refusal (nil: hidden)
]]

local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type StepInfo = {
	Now: number,
	Empty: boolean, -- no grenades left this life
}

export type Notice = {
	Refused: (self: Notice, now: number) -> (),
	Step: (self: Notice, info: StepInfo) -> (),
	Inspect: (self: Notice) -> { [string]: any },
	Destroy: (self: Notice) -> (),
}

local GrenadeNotice = {}

GrenadeNotice.Text = "OUT OF GRENADES"
GrenadeNotice.Color = Color3.fromRGB(238, 42, 70) -- the ink warning's NO INK red
GrenadeNotice.EmptyText = Color3.fromRGB(140, 140, 148) -- the shortcut's label while none are left
GrenadeNotice.EmptyKeycap = Color3.fromRGB(150, 150, 158) -- its key cap (multiplies the cap's gradient)

-- Timing (seconds after the refusal): pop up to Peak, settle, hold, shrink away.
GrenadeNotice.Timing = table.freeze({
	PopIn = 0.12,
	Settle = 0.12,
	Hold = 1.6, -- shown at full size until this age
	PopOut = 0.16,
	Peak = 1.18,
	Shake = 0.35, -- the shortcut's shake
	ShakePixels = 4,
})

-- Layout in the KeyBar's scale (the bar is aspect-locked): centred over the Grenade shortcut, its bottom just above
-- the bar (the gap under the gun plate).
GrenadeNotice.Layout = table.freeze({
	Width = 0.7,
	Height = 0.8,
	Bottom = -0.15,
})

local T = GrenadeNotice.Timing
local L = GrenadeNotice.Layout

local function easeOut(x: number): number
	return 1 - (1 - x) * (1 - x)
end

function GrenadeNotice.popScale(age: number, reduced: boolean?): number?
	if age < 0 then
		return nil
	end
	local finish = T.Hold + T.PopOut
	if age >= finish then
		return nil
	end
	if reduced then
		return if age < T.Hold then 1 else nil
	end
	if age < T.PopIn then
		return T.Peak * easeOut(age / T.PopIn)
	elseif age < T.PopIn + T.Settle then
		return T.Peak + (1 - T.Peak) * easeOut((age - T.PopIn) / T.Settle)
	elseif age < T.Hold then
		return 1
	end
	local u = (age - T.Hold) / T.PopOut
	return math.max(0, 1 - u * u)
end

-- The shortcut's sideways offset (pixels) `age` s after a refusal: a decaying shake.
function GrenadeNotice.shakeOffset(age: number, reduced: boolean?): number
	if reduced or age < 0 or age >= T.Shake then
		return 0
	end
	local fade = 1 - age / T.Shake
	return math.floor(T.ShakePixels * fade * math.sin(age * 2 * math.pi * 9) + 0.5)
end

function GrenadeNotice.new(screenRoot: Instance): Notice?
	local bar = Ui.gui(screenRoot, "KeyBar")
	local shortcut = Ui.gui(screenRoot, "KeyBar.GrenadeShortcut")
	local source = Ui.gui(screenRoot, "KeyBar.GrenadeShortcut.GrenadeKey.Label")
	if bar == nil or shortcut == nil or source == nil then
		return nil
	end
	local keycap = Ui.gui(screenRoot, "KeyBar.GrenadeShortcut.GrenadeKey.Keycap")
	local labelText = Ui.textLabel(source)
	local baseText = if labelText ~= nil then labelText.TextColor3 else Color3.new(1, 1, 1)
	local baseKeycap = if keycap ~= nil then keycap.BackgroundColor3 else Color3.new(1, 1, 1)
	local home = shortcut.Position

	local message = source:Clone()
	message.Name = "GrenadeNotice"
	for _, descendant in message:GetDescendants() do
		if descendant:IsA("UIGradient") then
			descendant:Destroy()
		end
	end
	message.AnchorPoint = Vector2.new(0.5, 1)
	message.Position = UDim2.fromScale(home.X.Scale, L.Bottom)
	message.Size = UDim2.fromScale(L.Width, L.Height)
	message.Visible = false
	message.ZIndex = 5
	message:SetAttribute("HudRuntime", true)
	for _, child in message:GetChildren() do
		if child:IsA("TextLabel") then
			child.TextXAlignment = Enum.TextXAlignment.Center
			child.TextScaled = true
			child.ZIndex += 4
		end
	end
	Ui.setText(message, GrenadeNotice.Text)
	Ui.setTextColor(message, GrenadeNotice.Color)
	message.Parent = bar
	local scale = Ui.scaleOf(message, "GrenadePop")

	local refusedAt = -math.huge
	local empty = false
	local shown = false
	local self = {} :: Notice

	local function setEmpty(on: boolean)
		empty = on
		if labelText ~= nil then
			labelText.TextColor3 = if on then GrenadeNotice.EmptyText else baseText
		end
		if keycap ~= nil then
			keycap.BackgroundColor3 = if on then GrenadeNotice.EmptyKeycap else baseKeycap
		end
	end

	function self.Refused(_self: Notice, now: number)
		refusedAt = now
	end

	function self.Step(_self: Notice, info: StepInfo)
		if info.Empty ~= empty then
			setEmpty(info.Empty)
		end
		local reduced = UiFx.IsReducedMotion()
		local age = info.Now - refusedAt
		local size = GrenadeNotice.popScale(age, reduced)
		local visible = size ~= nil
		if visible ~= shown then
			shown = visible
			message.Visible = visible
		end
		if size ~= nil and scale.Scale ~= size then
			scale.Scale = size
		end
		local offset = GrenadeNotice.shakeOffset(age, reduced)
		local position = UDim2.new(home.X.Scale, home.X.Offset + offset, home.Y.Scale, home.Y.Offset)
		if shortcut.Position ~= position then
			shortcut.Position = position
		end
	end

	function self.Inspect(_self: Notice): { [string]: any }
		return {
			Empty = empty,
			Shown = shown,
			Text = if shown then Ui.getText(message) else nil,
			Scale = scale.Scale,
		}
	end

	function self.Destroy(_self: Notice)
		setEmpty(false)
		shortcut.Position = home
		message:Destroy()
	end

	return self
end

return GrenadeNotice
