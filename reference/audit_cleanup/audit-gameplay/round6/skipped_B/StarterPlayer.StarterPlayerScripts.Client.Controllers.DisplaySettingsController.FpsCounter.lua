--!strict
--[[
	DisplaySettingsController/FpsCounter — the SHOW FPS counter (2026-11-02, FinalSettings plan D18;
	reference/final_settings/build/systems/CHANGES.md): "60 FPS" in a small dark pill at the top left, under the Roblox
	top bar, as the plan's preview draws it (22 px in and 20 px under the bar, Builder Sans ExtraBold 20 px, white on
	black at 55 %, 6 px corners: design px of 1920 x 1080, scaled with the screen like the HUD (never under 75 %) and by
	the UI Scale setting). It fades in over 0.2 s, counts rendered frames only while shown (the controller steps it
	from PreRender) and writes the rate twice a second.
	(2026-11-02, the user's ★ D17 in reference/lobby_hud_polished/PLAN.md §10: "The lobby line always shows FPS (it's
	your design); the toggle drives the in-match counter") The lobby's status line shows the frame rate itself, so the
	pill is the in-match counter: hidden while the player is in the lobby (LobbyHidden; false = shown wherever Show FPS
	is on, as before).
	  FpsCounter.wanted(showFps, inLobby, lobbyHidden?) -> boolean   whether the pill shows
	  FpsCounter.rate(frames, seconds) -> number      whole frames per second (0 before anything was measured)
	  FpsCounter.text(rate?) -> string                "60 FPS" ("-- FPS" before the first measure)
	  FpsCounter.factor(viewport, k) -> number        screen px per design px
	  FpsCounter.new(parent, options?) -> Counter     options { Scale: number? (the UI Scale setting) }
	  counter:SetShown(shown)   counter:SetScale(k)   counter:Step(dt)   counter:GetText() -> string
	  counter:IsShown() -> boolean   counter.Gui (the ScreenGui "FpsCounter")   counter:Destroy()
	Owner: FinalSettings systems session (2026-11-02).
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UiScale = require(script.Parent.Parent.Parent.UI.UiScale)

local GUI_NAME = "FpsCounter"
local DISPLAY_ORDER = 90 -- above the HUD and the menus
local INSET = Vector2.new(22, 20) -- design px from the top-left corner under the top bar
local TEXT_SIZE = 20
local PADDING = Vector2.new(10, 4)
local CORNER = 6
local MIN_FIT = 0.75 -- small screens keep 15 px text
local WINDOW = 0.5 -- s between two readings
local FADE_IN = 0.2
local FADE_OUT = 0.15
local BACKGROUND_TRANSPARENCY = 0.45 -- black at 55 %
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

export type Options = { Scale: number? }

export type Counter = {
	Gui: ScreenGui,
	SetShown: (self: Counter, shown: boolean) -> (),
	SetScale: (self: Counter, k: number) -> (),
	Step: (self: Counter, dt: number) -> (),
	GetText: (self: Counter) -> string,
	IsShown: (self: Counter) -> boolean,
	Destroy: (self: Counter) -> (),
}

local FpsCounter = {}

FpsCounter.GuiName = GUI_NAME
FpsCounter.Window = WINDOW
-- (2026-11-02, LobbyHUD plan ★ D17) the switch: true = the pill is the in-match counter (hidden in the lobby, whose
-- status line shows the frame rate); false = shown wherever Show FPS is on (the first build)
FpsCounter.LobbyHidden = true

-- Whether the pill shows: Show FPS on and, while LobbyHidden (default: the switch above), the player not in the lobby.
function FpsCounter.wanted(showFps: boolean, inLobby: boolean, lobbyHidden: boolean?): boolean
	local hide = if lobbyHidden == nil then FpsCounter.LobbyHidden else lobbyHidden
	return showFps == true and not (hide == true and inLobby == true)
end

function FpsCounter.rate(frames: number, seconds: number): number
	if type(frames) ~= "number" or type(seconds) ~= "number" or frames ~= frames or seconds ~= seconds then
		return 0
	end
	if frames < 0 or seconds <= 0 or seconds == math.huge then
		return 0
	end
	return math.floor(frames / seconds + 0.5)
end

function FpsCounter.text(rate: number?): string
	return if rate == nil then "-- FPS" else string.format("%d FPS", rate)
end

function FpsCounter.factor(viewport: Vector2, k: number): number
	local setting = if type(k) == "number" and k == k and k > 0 then k else 1
	return math.max(UiScale.factor(viewport), MIN_FIT) * setting
end

function FpsCounter.new(parent: Instance, options: Options?): Counter
	local scale = if options ~= nil and type(options.Scale) == "number" then options.Scale else 1
	local shown = false
	local destroyed = false
	local frames, elapsed = 0, 0
	local tweens: { Tween } = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- under the Roblox top bar (audit 2026-11-14, cg#69)
	gui.DisplayOrder = DISPLAY_ORDER
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.fromOffset(0, 0)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = FONT
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = FpsCounter.text(nil)
	label.Selectable = false
	label.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.Parent = label
	local corner = Instance.new("UICorner")
	corner.Parent = label

	local function layout()
		local camera = Workspace.CurrentCamera
		local viewport = if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
		local f = FpsCounter.factor(viewport, scale)
		label.Position = UDim2.fromOffset(math.round(INSET.X * f), math.round(INSET.Y * f))
		label.TextSize = math.clamp(math.round(TEXT_SIZE * f), 1, 100)
		local x, y = math.round(PADDING.X * f), math.round(PADDING.Y * f)
		padding.PaddingLeft = UDim.new(0, x)
		padding.PaddingRight = UDim.new(0, x)
		padding.PaddingTop = UDim.new(0, y)
		padding.PaddingBottom = UDim.new(0, y)
		corner.CornerRadius = UDim.new(0, math.round(CORNER * f))
	end

	local sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	gui.Parent = parent

	local function cancelTweens()
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
	end

	local function fade(text: number, background: number, seconds: number, onDone: (() -> ())?)
		cancelTweens()
		local tween = TweenService:Create(
			label,
			TweenInfo.new(seconds, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
			{ TextTransparency = text, BackgroundTransparency = background }
		)
		table.insert(tweens, tween)
		if onDone ~= nil then
			tween.Completed:Once(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed then
					onDone()
				end
			end)
		end
		tween:Play()
	end

	local counter = {} :: Counter
	counter.Gui = gui

	function counter.SetShown(_self: Counter, value: boolean)
		if destroyed or value == shown then
			return
		end
		shown = value
		if value then
			frames, elapsed = 0, 0
			label.Text = FpsCounter.text(nil)
			layout()
			gui.Enabled = true
			fade(0, BACKGROUND_TRANSPARENCY, FADE_IN)
		else
			fade(1, 1, FADE_OUT, function()
				if not shown and not destroyed then
					gui.Enabled = false
				end
			end)
		end
	end

	function counter.SetScale(_self: Counter, k: number)
		if destroyed then
			return
		end
		scale = if type(k) == "number" and k == k and k > 0 then k else 1
		layout()
	end

	function counter.Step(_self: Counter, dt: number)
		if not shown or destroyed or type(dt) ~= "number" or dt ~= dt or dt < 0 then
			return
		end
		frames += 1
		elapsed += dt
		if elapsed >= WINDOW then
			label.Text = FpsCounter.text(FpsCounter.rate(frames, elapsed))
			frames, elapsed = 0, 0
		end
	end

	function counter.GetText(_self: Counter): string
		return label.Text
	end

	function counter.IsShown(_self: Counter): boolean
		return shown
	end

	function counter.Destroy(_self: Counter)
		if destroyed then
			return
		end
		destroyed = true
		cancelTweens()
		sizeConnection:Disconnect()
		gui:Destroy()
	end

	return counter
end

return table.freeze(FpsCounter)
