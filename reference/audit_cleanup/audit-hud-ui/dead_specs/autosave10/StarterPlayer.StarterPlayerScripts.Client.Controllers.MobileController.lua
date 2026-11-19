--!strict
--[[
	MobileController — on-screen touch controls (GAMEPLAY.md §6, CONTRACTS §7). Every control feeds
	InputController's virtual API (SetVirtualAction / SetVirtualMove / AddVirtualLook), so gameplay
	rules, contexts, buffering and the ToggleSquid setting are exactly the keyboard/pad ones.

	  * Shown only while InputController's device is "Touch", the input context is Gameplay or Map,
	    the match phase does not lock controls and the Roblox menu is closed. While the local
	    combatant is splatted only the MAP target stays (plan a Super Jump).
	  * Left side: dynamic move stick (appears under the thumb, radial dead zone, follows the thumb).
	    Right side: drag to look (TouchSensitivity applies). Buttons: FIRE (hold, drag to aim), SQUID
	    (hold; toggle with ToggleSquid), JUMP, BOMB (hold to aim with a drag, release to throw),
	    SPECIAL (tap; lit when the record's SpecialReady is true). MAP: tap the HUD minimap corner
	    (toggle). Multi-touch safe: each finger is tracked by its InputObject (TouchRouter).
	  * (Chat 39) SETTINGS (gear, below MAP; full controls, and since 2026-11-06 while splatted too:
	    TouchView.SettingsWhenSplatted): opens the settings panel over the round (UIController:OpenMenu("Settings"),
	    as K / gamepad Start do); the panel switches the input context to Menu, which hides the touch controls until
	    it closes (LobbyController on a lobby server, the Menus facade on a match server).
	  * (2026-10-10, gun inspect) INSPECT (after SETTINGS: TouchLayout; full controls while the map is closed): a tap
	    is a press of the Inspect action (InputController:SetVirtualAction("Inspect", true), then false), so touch
	    goes through V's rules (WeaponController). It waits for a layout check after it comes back (the map closed,
	    a respawn), so it never shows at the column's old place while the HUD's map card returns.
	  * (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) MELEE and SLIDE (round buttons, right
	    cluster: presses of Melee / Slide, off while the map is open), EMOTE (a press of Emote, like INSPECT) and BOARD
	    (InputController:ToggleBoard: the leaderboard) below the HUD's live map card, shown like INSPECT. Only with
	    TouchConfig.HudExtras (InputConfig.GameplayNew).
	  * Layout (TouchLayout + Config/TouchConfig) follows the HUD's touch scale and the device safe
	    area and is recomputed when the screen size, orientation or the HUD minimap changes.
	    (Chat 41) The MAP column starts below the live bottom edge of the designer HUD's mode label
	    (GameplayHUDScreen.Screen.ModeLabel incl. its goal line, read every layout poll; solved with
	    HudGeometry for a Studio SetViewport size).
	  * Default Roblox touch controls stay hidden (GuiService.TouchControlsEnabled = false; the
	    ControlModule itself is disabled by MovementController).

	Public API: none beyond the lifecycle (CONTRACTS §7 lists no methods for this unit).
	Studio only: MobileController.DevBridge (BindableFunction named Keys.Instances.DevBridge under
	this module) — "Ping", "ForceTouch" (bool), "SetViewport" ({X, Y} | nil), "Touch" (phase, id, x,
	y in layer pixels: the same handlers real touches use), "Center" (control name), "Inspect",
	"Audit" (live overlap check against the HUD's GuiObjects; Chat 41: also the SETTINGS button, an optional
	{ Margin = px } gap demanded from MAP / SETTINGS, and the measured MAP-to-label gap), "SelfTest"
	(scripted touches: move, look, fire; yields ~1.5 s), "Settings" (Chat 39: a SETTINGS tap; returns
	whether the panel is open), "InspectTap" (2026-10-10, gun inspect: an INSPECT tap; returns whether the press
	went in). (2026-10-10, gun inspect) "Inspect" and "Audit" cover the INSPECT button too. (2026-10-14, GameplayNew)
	"EmoteTap" / "BoardTap" (what their taps do; whether it went in); "Inspect" and "Audit" cover EMOTE / BOARD.
	See Documentation/handoffs/23-cross-platform.md.
	Owner: Chat 23.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterController = require(script.Parent.CharacterController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)
local HudLayout = require(script.Parent.UIController.Layout)
local UiFx = require(script.Parent.Parent.UI.UiFx)
local HudGeometry = require(script.HudGeometry)
local TouchLayout = require(script.TouchLayout)
local TouchMath = require(script.TouchMath)
local TouchRouter = require(script.TouchRouter)
local TouchView = require(script.TouchView)

type Mode = TouchRouter.Mode

local MobileController = {
	Name = "MobileController",
	Dependencies = { "InputController", "UIController", "CharacterController" },
}

local GUI_NAME = "InkTouch"
local DISPLAY_ORDER = 7 -- above the HUD (6), below its judge/results overlay (30) and menus
local RENDER_STEP_NAME = "InkwaveTouch"
-- HUD objects read (never written) to align the MAP target with the minimap: Chat 14's
-- PlayerGui.InkHud.Canvas.Minimap, or (2026-10-06, Figma Gameplay Polishing) the wave H HUD's map card
-- PlayerGui.GameplayHUDScreen.Screen.Minimap: while it shows, it IS the MAP target (no standalone button);
-- the overlap audit scans GameplayHUDScreen.
local HUD_GUI_NAME = "InkHud"
local HUD_CANVAS_NAME = "Canvas"
local HUD_MINIMAP_NAME = "Minimap"
-- (Chat 41) the designer HUD's mode label (Chat 34 adds its goal line below the mode name at runtime)
local MODE_LABEL_PATH = { "Screen", "ModeLabel" }
local FALLBACK_ACCENT = Color3.fromRGB(255, 198, 46)
local LAYOUT_POLL = 0.2 -- seconds between checks for HUD minimap / inset changes
local ATTR = Keys.CombatantAttributes
local INSPECT_RELEASE = 0.05 -- (2026-10-10, gun inspect) seconds from an INSPECT tap's press to its release (slot taps')

local log = Log.new("MobileController")
local maid = Maid.new()

local router: TouchRouter.TouchRouter
local view: TouchView.TouchView? = nil
local canvas: Frame? = nil
local layout: TouchLayout.Layout? = nil
local layoutKey = ""
local lastLayoutCheck = -math.huge
local topInset = 0
local mode: Mode = "Hidden"
local forcedTouch = false -- Studio dev path: behave as if the device were Touch
local viewportOverride: Vector2? = nil -- Studio dev path: lay out for a centred WxH rectangle
local firePressedCount = 0 -- Studio inspector
local trackedTouches: { [InputObject]: boolean } = {} -- real touches the router is tracking
-- (2026-10-10, gun inspect) INSPECT: hidden since the last frame (map open, splatted, hidden controls), and the
-- moment it came back (it shows once a layout check is newer); the Inspect presses its taps sent (Studio inspector)
local inspectBlocked = true
local inspectAfter = -math.huge
local inspectTaps = 0
local extraTaps = { Emote = 0, Board = 0 } -- (2026-10-14, GameplayNew) EMOTE presses / BOARD toggles sent (inspector)
-- (Chat 28) reads the owner's PaintOwners value every frame: follows the colour-blind toggle live
local accentSource = TouchMath.newAccentSource(FALLBACK_ACCENT)

-- Reused every frame (no per-frame tables).
local pressed: { [string]: boolean } = {}
local disabled: { [string]: boolean } = {}
local stickState: TouchRouter.StickState = { Active = false, Base = Vector2.zero, Knob = Vector2.zero, Vector = Vector2.zero }
local renderState: TouchView.RenderState = {
	Stick = stickState,
	Pressed = pressed,
	Disabled = disabled,
	SquidOn = false,
	ZoomOn = false,
	MapOpen = false,
	SpecialCharge = 0,
	SpecialReady = false,
	Accent = FALLBACK_ACCENT,
	Now = 0,
	InspectShown = false, -- (2026-10-10, gun inspect)
	ExtrasShown = false, -- (2026-10-14, GameplayNew)
}

local sink: TouchRouter.Sink = {
	SetAction = function(action: string, down: boolean)
		InputController:SetVirtualAction(action, down)
	end,
	SetMove = function(vector: Vector2)
		InputController:SetVirtualMove(vector)
	end,
	AddLook = function(pixels: Vector2)
		local look = TouchConfig.Look
		InputController:AddVirtualLook(
			TouchMath.lookPixels(pixels, look.DegreesPerPixel, look.PitchScale, InputConfig.Touch.DegreesPerPixel)
		)
	end,
}

------------------------------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------------------------------

-- The HUD's TopInset rule (UIController Hud._layout): Roblox top-bar buttons on the right push the
-- right column and the compact minimap down. Design pixels.
local function hudTopInset(width: number, hudScale: number): number
	local ok, inset = pcall(function(): any
		return GuiService.TopbarInset
	end)
	if ok and typeof(inset) == "Rect" and width > 0 and inset.Max.X > 0 and inset.Max.X < width - 24 then
		return (inset.Height + 8) / hudScale
	end
	return 0
end

-- (2026-10-06) The designer HUD's map card when it shows (the screen enabled, every frame up to it visible).
local function findCardMinimap(playerGui: Instance): GuiObject?
	local hudGui = playerGui:FindFirstChild(Keys.UiScreens.GameplayHUDScreen)
	if hudGui == nil or not hudGui:IsA("ScreenGui") or not hudGui.Enabled then
		return nil
	end
	local screen = hudGui:FindFirstChild(MODE_LABEL_PATH[1])
	local card = if screen ~= nil then screen:FindFirstChild(HUD_MINIMAP_NAME) else nil
	if card == nil or not card:IsA("GuiObject") then
		return nil
	end
	local node: Instance? = card
	while node ~= nil and node ~= hudGui do
		if node:IsA("GuiObject") and not node.Visible then
			return nil
		end
		node = node.Parent
	end
	return card
end

local function findHudMinimap(): GuiObject?
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local card = if playerGui ~= nil then findCardMinimap(playerGui) else nil
	if card ~= nil then
		return card
	end
	local hudGui = if playerGui ~= nil then playerGui:FindFirstChild(HUD_GUI_NAME) else nil
	if hudGui == nil or not hudGui:IsA("ScreenGui") or not hudGui.Enabled then
		return nil
	end
	local hudCanvas = hudGui:FindFirstChild(HUD_CANVAS_NAME)
	local minimap = if hudCanvas ~= nil then hudCanvas:FindFirstChild(HUD_MINIMAP_NAME) else nil
	if minimap ~= nil and minimap:IsA("GuiObject") and minimap.Visible and hudCanvas:IsA("GuiObject") and hudCanvas.Visible then
		return minimap
	end
	return nil
end

-- Live minimap rect in layer pixels, rounded so tiny float drift does not relayout every frame.
local function minimapRect(frame: Frame): Rect?
	local minimap = findHudMinimap()
	if minimap == nil or minimap.AbsoluteSize.X <= 0 then
		return nil
	end
	local min = minimap.AbsolutePosition - frame.AbsolutePosition
	local max = min + minimap.AbsoluteSize
	return Rect.new(math.floor(min.X + 0.5), math.floor(min.Y + 0.5), math.floor(max.X + 0.5), math.floor(max.Y + 0.5))
end

-- (Chat 41) PlayerGui.GameplayHUDScreen.Screen.ModeLabel (read only), or nil.
local function findModeLabel(): GuiObject?
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local node: Instance? = if playerGui ~= nil then playerGui:FindFirstChild(Keys.UiScreens.GameplayHUDScreen) else nil
	for _, name in MODE_LABEL_PATH do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return if node ~= nil and node:IsA("GuiObject") then node else nil
end

local function roundedRect(min: Vector2, max: Vector2): Rect
	return Rect.new(math.floor(min.X + 0.5), math.floor(min.Y + 0.5), math.floor(max.X + 0.5), math.floor(max.Y + 0.5))
end

--[[
	(Chat 41) The mode label's rect in layer pixels: the label and everything below it (the runtime goal line,
	text shadows), visible or not (the stage map hides the label: the MAP button must not jump), rounded so
	float drift does not relayout. Live: its AbsolutePosition / AbsoluteSize (the HUD and the touch layer
	share the device safe area). A Studio SetViewport size: solved from its authored geometry (HudGeometry).
]]
local function modeLabelRect(frame: Frame): Rect?
	local label = findModeLabel()
	if label == nil then
		return nil
	end
	local override = viewportOverride
	if override ~= nil then
		local solved = HudGeometry.bounds(label, override)
		return if solved ~= nil then roundedRect(solved.Min, solved.Max) else nil
	end
	local origin = frame.AbsolutePosition
	local min, max = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	local function grow(object: Instance)
		if object:IsA("GuiObject") and object.AbsoluteSize.X > 0 and object.AbsoluteSize.Y > 0 then
			local position = object.AbsolutePosition - origin
			min = Vector2.new(math.min(min.X, position.X), math.min(min.Y, position.Y))
			max = Vector2.new(math.max(max.X, position.X + object.AbsoluteSize.X), math.max(max.Y, position.Y + object.AbsoluteSize.Y))
		end
	end
	grow(label)
	for _, descendant in label:GetDescendants() do
		grow(descendant)
	end
	if min.X > max.X then
		return nil
	end
	return roundedRect(min, max)
end

local function applyCanvasGeometry(frame: Frame)
	local override = viewportOverride
	if override ~= nil then
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(override.X, override.Y)
	else
		frame.AnchorPoint = Vector2.zero
		frame.Position = UDim2.fromScale(0, 0)
		frame.Size = UDim2.fromScale(1, 1)
	end
end

-- Recomputes the layout when the layer size, the HUD scale / inset or the minimap rect changed.
local function ensureLayout()
	local frame = canvas
	local touchView = view
	if frame == nil or touchView == nil then
		return
	end
	local size = viewportOverride or frame.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local hudScale = HudLayout.computeScale(size, true)
	topInset = if viewportOverride ~= nil then 0 else hudTopInset(size.X, hudScale)
	local map = minimapRect(frame)
	local label = modeLabelRect(frame)
	local key = string.format(
		"%d,%d,%.5f,%.2f,%s,%s",
		math.floor(size.X + 0.5),
		math.floor(size.Y + 0.5),
		hudScale,
		topInset,
		if map ~= nil then tostring(map) else "-",
		if label ~= nil then tostring(label) else "-"
	)
	if key == layoutKey then
		return
	end
	layoutKey = key
	local newLayout = TouchLayout.compute(
		size,
		{ HudScale = hudScale, TopInset = topInset, MinimapRect = map, ModeLabelRect = label }
	)
	layout = newLayout
	router:SetLayout(newLayout)
	touchView:SetLayout(newLayout)
end

------------------------------------------------------------------------------------------------
-- Mode (visibility)
------------------------------------------------------------------------------------------------

local function computeMode(deviceHint: string?): Mode
	local device = deviceHint or InputController:GetDevice()
	if forcedTouch then
		device = "Touch"
	end
	if device ~= "Touch" or canvas == nil or layout == nil then
		return "Hidden"
	end
	local context = InputController:GetContext()
	if context ~= "Gameplay" and context ~= "Map" then
		return "Hidden"
	end
	if InputController:IsControlsLocked() or GuiService.MenuIsOpen then
		return "Hidden"
	end
	local record = CharacterController:GetRecord()
	if record ~= nil then
		return if record:GetAttribute(ATTR.Alive) == false then "MapOnly" else "Full"
	end
	local player = Players.LocalPlayer
	if CharacterController:GetCharacter() ~= nil or (player ~= nil and player.Character ~= nil) then
		return "Full"
	end
	return "Hidden"
end

local function applyMode(newMode: Mode)
	if newMode == mode then
		return
	end
	mode = newMode
	router:SetMode(newMode)
	if newMode ~= "Full" then
		inspectBlocked = true -- (2026-10-10, gun inspect) INSPECT waits for a fresh layout when the full controls return
	end
	-- The ScreenGui stays enabled (a disabled one stops tracking viewport resizes); the controls
	-- root is hidden instead.
	local touchView = view
	if touchView ~= nil then
		touchView:SetVisible(newMode ~= "Hidden")
	end
end

-- Mode every call; the layout (which reads the HUD minimap) at most every LAYOUT_POLL seconds
-- unless forced (size changes, viewport override).
local function refresh(deviceHint: string?, forceLayout: boolean?)
	local now = os.clock()
	if forceLayout or now - lastLayoutCheck >= LAYOUT_POLL then
		lastLayoutCheck = now
		ensureLayout()
	end
	applyMode(computeMode(deviceHint))
end

------------------------------------------------------------------------------------------------
-- Rendering
------------------------------------------------------------------------------------------------

local function localAccent(record: Folder?): Color3
	local ownerId = if record ~= nil then record:GetAttribute(ATTR.PaintOwnerId) else nil
	return accentSource:Resolve(ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder), ownerId)
end

local function render()
	local touchView = view
	local current = layout
	if touchView == nil or current == nil then
		return
	end
	local record = CharacterController:GetRecord()
	local charge = if record ~= nil then record:GetAttribute(ATTR.SpecialCharge) else nil
	local mapDown = InputController:IsDown("Map")
	-- The touch MAP toggle follows InputController: when something else released the virtual Map
	-- input (e.g. the map UI after a Super Jump pick), the next tap opens the map again.
	if router:IsMapOpen() and not mapDown then
		router:CloseMap()
	end
	local mapOpen = router:IsMapOpen() or mapDown
	for _, name in current.Order do
		pressed[name] = router:IsPressed(name)
	end
	pressed.Settings = touchView.SettingsButton.GuiState == Enum.GuiState.Press -- (Chat 39)
	pressed.Inspect = touchView.InspectButton.GuiState == Enum.GuiState.Press -- (2026-10-10, gun inspect)
	local emoteButton, boardButton = touchView.EmoteButton, touchView.BoardButton -- (2026-10-14, GameplayNew)
	pressed.Emote = emoteButton ~= nil and emoteButton.GuiState == Enum.GuiState.Press
	pressed.Board = boardButton ~= nil and boardButton.GuiState == Enum.GuiState.Press
	-- (2026-10-10, gun inspect) INSPECT shows with the full controls while the map is closed, once the layout was
	-- checked after it came back: the HUD's map card returns with it (MatchHud steps after this, in the same frame),
	-- so that check is forced on the next frame and INSPECT never shows at the column's old place
	local inspectWanted = mode == "Full" and not mapOpen
	if not inspectWanted then
		inspectBlocked = true
	elseif inspectBlocked then
		inspectBlocked = false
		inspectAfter = os.clock()
		lastLayoutCheck = -math.huge
	end
	renderState.InspectShown = inspectWanted and lastLayoutCheck > inspectAfter
	renderState.ExtrasShown = renderState.InspectShown -- (2026-10-14, GameplayNew) EMOTE / BOARD follow INSPECT
	-- The Map context blocks fire and sub (InputConfig.Contexts.Map; a reload still runs there).
	disabled.Fire = mapOpen
	disabled.SubWeapon = mapOpen
	disabled.Zoom = mapOpen -- (2026-10-07) the map blocks aiming down the sights too
	disabled.Melee = mapOpen -- (2026-10-14, GameplayNew) and the quick melee and the slide
	disabled.Slide = mapOpen
	router:GetStick(stickState)
	renderState.SquidOn = InputController:IsDown("Squid")
	renderState.ZoomOn = InputController:IsDown("Zoom") -- (2026-10-07) a tap toggles it (InputConfig ToggleOn)
	renderState.MapOpen = mapOpen
	renderState.SpecialCharge = if type(charge) == "number" and charge == charge then charge else 0
	renderState.SpecialReady = record ~= nil and record:GetAttribute(ATTR.SpecialReady) == true
	renderState.Accent = localAccent(record)
	renderState.Now = os.clock()
	touchView:Render(renderState, mode == "MapOnly")
end

------------------------------------------------------------------------------------------------
-- Touch input
------------------------------------------------------------------------------------------------

local function layerPosition(input: InputObject): Vector2?
	local frame = canvas
	if frame == nil then
		return nil
	end
	return Vector2.new(input.Position.X, input.Position.Y) - frame.AbsolutePosition
end

local function onInputBegan(input: InputObject, processed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch or processed then
		return -- touches on menus, chat or Roblox buttons are not ours
	end
	-- A touch is itself proof of the Touch device, even if InputController has not switched yet.
	refresh("Touch")
	local position = layerPosition(input)
	if position ~= nil and router:Began(input, position) ~= nil then
		trackedTouches[input] = true
	end
end

local function onInputChanged(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local position = layerPosition(input)
	if position ~= nil then
		router:Moved(input, position)
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	trackedTouches[input] = nil
	router:Ended(input, layerPosition(input))
end

-- A touch whose end event never arrived (cancelled by the OS, lost during a rotation) must not
-- keep a button held: end every tracked touch the engine already reports as ended.
local function sweepEndedTouches()
	for input in trackedTouches do
		local state = input.UserInputState
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			trackedTouches[input] = nil
			router:Ended(input, nil)
		end
	end
end

-- InputController forgets held input on these events; keep the router in step with it.
local function releaseAll()
	table.clear(trackedTouches)
	router:ReleaseAll()
end

local function onRenderStep()
	sweepEndedTouches()
	refresh(nil)
	if mode ~= "Hidden" then
		render()
	end
end

-- (Chat 39) The settings panel over the round (the same call as K / Start: LobbyController's openSettings).
-- While it is open the input context is Menu, so the touch controls hide until it closes.
local function openSettings()
	-- (2026-11-06, bug fix: Settings in a match) also while splatted, where the button shows then
	if mode ~= "Full" and not (mode == "MapOnly" and TouchView.SettingsWhenSplatted == true) then
		return
	end
	pcall(UiFx.PlaySound, UiFx.Sounds.Click)
	local ok, problem = pcall(function()
		if not UIController:IsMenuOpen() then
			UIController:OpenMenu("Settings")
		end
	end)
	if not ok then
		log:Warn("settings button: %s", tostring(problem))
	end
end

-- (2026-10-10, gun inspect) A tap on INSPECT is a press of the Inspect action (V / d-pad down), so touch goes through
-- WeaponController's rules: down now, up INSPECT_RELEASE later, like the HUD's slot taps. InputController errors on
-- an action it does not have yet (pcall: the button does nothing then). Returns whether the press went in.
local function inspectTap(): boolean
	if mode ~= "Full" or renderState.MapOpen then
		return false
	end
	local action = TouchConfig.Inspect.Action
	if not pcall(InputController.SetVirtualAction, InputController, action, true) then
		return false
	end
	inspectTaps += 1
	task.delay(INSPECT_RELEASE, function()
		pcall(InputController.SetVirtualAction, InputController, action, false)
	end)
	return true
end

-- (2026-10-14, GameplayNew) A tap on EMOTE is a press of the Emote action (B / held d-pad down), like INSPECT's; a tap
-- on BOARD toggles the leaderboard (InputController:ToggleBoard -> MatchHud). Returns whether it went in.
local function extraTap(key: string): boolean
	if mode ~= "Full" or renderState.MapOpen then
		return false
	end
	if key == "Board" then
		if not pcall(InputController.ToggleBoard, InputController) then
			return false
		end
		extraTaps.Board += 1
		return true
	end
	local action = TouchConfig.Emote.Action
	if not pcall(InputController.SetVirtualAction, InputController, action, true) then
		return false
	end
	extraTaps.Emote += 1
	task.delay(INSPECT_RELEASE, function()
		pcall(InputController.SetVirtualAction, InputController, action, false)
	end)
	return true
end

local function build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.DisplayOrder = DISPLAY_ORDER
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = true -- always; see applyMode
	local frame = Instance.new("Frame")
	frame.Name = "Canvas"
	frame.BackgroundTransparency = 1
	frame.Active = false
	frame.Selectable = false
	frame.Parent = screen
	applyCanvasGeometry(frame)

	local labels: { [string]: string } = {}
	for _, name in TouchConfig.ButtonOrder do
		labels[name] = Glyphs.Text(TouchConfig.Buttons[name].Action, "Touch")
	end
	-- (2026-10-10, gun inspect) INSPECT's text: the Inspect action's touch name (Glyphs), else TouchView's default
	local namedInspect, inspectText = pcall(function(): string
		return Glyphs.Text(TouchConfig.Inspect.Action, "Touch")
	end)
	-- (2026-10-14, GameplayNew) EMOTE's text: the Emote action's touch name (Glyphs), else TouchView's default
	local extras: { Emote: string, Board: string }? = nil
	if TouchConfig.HudExtras then
		local namedEmote, emoteText = pcall(function(): string
			return Glyphs.Text(TouchConfig.Emote.Action, "Touch")
		end)
		extras = { Emote = if namedEmote and type(emoteText) == "string" then emoteText else "", Board = "" }
	end
	local touchView = TouchView.new(
		frame,
		labels,
		Glyphs.Text("Map", "Touch"),
		if namedInspect and type(inspectText) == "string" then inspectText else nil,
		extras
	)
	touchView:SetVisible(mode ~= "Hidden")
	view = touchView
	canvas = frame
	-- (Chat 39) the in-round SETTINGS button: the touch way to K / Start (the lobby has its own gear)
	maid:Add(touchView.SettingsButton.Activated:Connect(openSettings))
	-- (2026-10-10, gun inspect) the in-round INSPECT button: the touch way to V / d-pad down
	maid:Add(touchView.InspectButton.Activated:Connect(function()
		inspectTap()
	end))
	-- (2026-10-14, GameplayNew) EMOTE and BOARD: the touch ways to B / held d-pad down and to Tab
	local emoteButton, boardButton = touchView.EmoteButton, touchView.BoardButton
	if emoteButton ~= nil then
		maid:Add(emoteButton.Activated:Connect(function()
			extraTap("Emote")
		end))
	end
	if boardButton ~= nil then
		maid:Add(boardButton.Activated:Connect(function()
			extraTap("Board")
		end))
	end
	screen.Parent = playerGui
	maid:Add(screen)
	maid:Add(frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		refresh(nil, true)
	end))
	refresh(nil, true)
end

------------------------------------------------------------------------------------------------
-- Studio dev bridge
------------------------------------------------------------------------------------------------

local function yawOf(camera: Camera): number
	local look = camera.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function vectorTable(value: Vector2): { X: number, Y: number }
	return { X = value.X, Y = value.Y }
end

local function controlCenter(name: string): Vector2?
	local current = layout
	if current == nil then
		return nil
	end
	local button = current.Buttons[name]
	if button ~= nil then
		return button.Center
	elseif name == "Map" then
		return (current.Map.Min + current.Map.Max) / 2
	elseif name == "StickIdle" then
		return current.StickIdle
	elseif name == "Look" then
		return Vector2.new(current.Size.X * 0.72, current.Size.Y * 0.35)
	end
	return nil
end

-- (2026-10-14, GameplayNew) the EMOTE / BOARD button ("Emote" / "Board") for the inspector (nil when there is none)
local function extraInfo(key: string): { [string]: any }?
	local current = layout
	local touchView = view
	local button = if touchView == nil then nil elseif key == "Emote" then touchView.EmoteButton else touchView.BoardButton
	local rect = if current == nil then nil elseif key == "Emote" then current.EmoteButton else current.BoardButton
	if touchView == nil or button == nil or rect == nil then
		return nil
	end
	local word = button:FindFirstChild("Label")
	return {
		X = rect.Min.X,
		Y = rect.Min.Y,
		W = rect.Width,
		H = rect.Height,
		Visible = button.Visible and touchView.Root.Visible,
		Text = if word ~= nil and word:IsA("TextLabel") then word.Text else nil,
	}
end

local function inspect(): { [string]: any }
	local current = layout
	local inspectWord = if view ~= nil then view.InspectButton:FindFirstChild("Label") else nil -- (2026-10-10, gun inspect)
	local buttons: { [string]: any } = {}
	if current ~= nil then
		for name, button in current.Buttons do
			buttons[name] = { X = button.Center.X, Y = button.Center.Y, R = button.Radius, Hit = button.HitRadius }
		end
	end
	local snapshot = router:Snapshot()
	return {
		Mode = mode,
		Device = InputController:GetDevice(),
		Context = InputController:GetContext(),
		Locked = InputController:IsControlsLocked(),
		Forced = forcedTouch,
		Visible = if view ~= nil then view.Root.Visible else false,
		Accent = renderState.Accent:ToHex(), -- (Chat 28) the buttons' accent as last rendered
		Size = if current ~= nil then vectorTable(current.Size) else nil,
		Scale = if current ~= nil then current.Scale else nil,
		HudScale = if current ~= nil then current.HudScale else nil,
		TopInset = topInset,
		Portrait = if current ~= nil then current.Portrait else nil,
		Buttons = buttons,
		Map = if current ~= nil
			then { X = current.Map.Min.X, Y = current.Map.Min.Y, W = current.Map.Width, H = current.Map.Height }
			else nil,
		MapStandalone = if current ~= nil then current.MapStandalone else nil,
		-- (Chat 39) the in-round settings button as drawn
		Settings = if current ~= nil and view ~= nil
			then {
				X = current.SettingsButton.Min.X,
				Y = current.SettingsButton.Min.Y,
				W = current.SettingsButton.Width,
				H = current.SettingsButton.Height,
				Visible = view.SettingsButton.Visible and view.Root.Visible,
			}
			else nil,
		-- (2026-10-10, gun inspect) the in-round inspect button as drawn, and the Inspect presses its taps sent
		InspectButton = if current ~= nil and view ~= nil
			then {
				X = current.InspectButton.Min.X,
				Y = current.InspectButton.Min.Y,
				W = current.InspectButton.Width,
				H = current.InspectButton.Height,
				Visible = view.InspectButton.Visible and view.Root.Visible,
				Text = if inspectWord ~= nil and inspectWord:IsA("TextLabel") then inspectWord.Text else nil,
			}
			else nil,
		InspectTaps = inspectTaps,
		-- (2026-10-14, GameplayNew) EMOTE / BOARD as drawn, and the presses / toggles their taps sent
		EmoteButton = extraInfo("Emote"),
		BoardButton = extraInfo("Board"),
		EmoteTaps = extraTaps.Emote,
		BoardTaps = extraTaps.Board,
		StickIdle = if current ~= nil then vectorTable(current.StickIdle) else nil,
		-- (Chat 41) the designer HUD's mode label the MAP column clears, and the gap MAP keeps below it
		ModeLabel = if current ~= nil and current.ModeLabel ~= nil
			then {
				X = current.ModeLabel.Min.X,
				Y = current.ModeLabel.Min.Y,
				W = current.ModeLabel.Width,
				H = current.ModeLabel.Height,
			}
			else nil,
		MapLabelGap = if current ~= nil and current.ModeLabel ~= nil
			then current.MapButton.Min.Y - current.ModeLabel.Max.Y
			else nil,
		Fingers = snapshot.Fingers,
		Roles = snapshot.Roles,
		Holds = snapshot.Holds,
		MapOpen = snapshot.MapOpen,
		StickActive = snapshot.StickActive,
		StickVector = vectorTable(snapshot.StickVector),
		MoveVector = vectorTable(InputController:GetMoveVector()),
		FireDown = InputController:IsDown("Fire"),
		SquidDown = InputController:IsDown("Squid"),
		SubWeaponDown = InputController:IsDown("SubWeapon"),
		MapDown = InputController:IsDown("Map"),
		FirePressedCount = firePressedCount,
		DefaultTouchControls = (function(): any
			local ok, value = pcall(function(): any
				return (GuiService :: any).TouchControlsEnabled
			end)
			return if ok then value else "n/a"
		end)(),
	}
end

-- A HUD GuiObject that draws something (fill, text, image or stroke) and is shown.
local function drawsPixels(object: GuiObject): boolean
	if object.AbsoluteSize.X < 1 or object.AbsoluteSize.Y < 1 then
		return false
	end
	if object.BackgroundTransparency < 0.99 then
		return true
	end
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		local text = object :: any
		if text.Text ~= "" and text.TextTransparency < 0.99 then
			return true
		end
	end
	if object:IsA("ImageLabel") or object:IsA("ImageButton") then
		local image = object :: any
		if image.Image ~= "" and image.ImageTransparency < 0.99 then
			return true
		end
	end
	local outline = object:FindFirstChildOfClass("UIStroke")
	return outline ~= nil and outline.Enabled and outline.Transparency < 0.99
end

local function shownUnder(object: GuiObject, root: Instance): boolean
	local node: Instance? = object
	while node ~= nil and node ~= root do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node == root
end

--[[
	Live overlap audit: every shown HUD element (wave H: the designer's GameplayHUDScreen in PlayerGui,
	Chat 34; descendants that draw pixels, world-anchored ally markers and full-screen layers excluded)
	against the controls as laid out now. Returns "Control x HudPath" strings (empty = clean) and how many
	HUD elements were checked. The HUD's own tappable Item (weapon slot) buttons count as HUD elements.
	(Chat 41) The SETTINGS button is checked too (while the full controls show); `margin` (px, default 0)
	is the gap demanded around the MAP and SETTINGS buttons; MapLabelGap = MAP top minus the mode label's
	bottom as laid out now. (2026-10-10, gun inspect) The INSPECT button is checked like SETTINGS while it shows.
]]
local function audit(margin: number?): { [string]: any }
	local current = layout
	local frame = canvas
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local hudGui = if playerGui ~= nil then playerGui:FindFirstChild(Keys.UiScreens.GameplayHUDScreen) else nil
	local hudCanvas: Instance? = if hudGui ~= nil and hudGui:IsA("ScreenGui") and hudGui.Enabled then hudGui else nil
	if current == nil or frame == nil or hudCanvas == nil then
		return { Error = "no layout or no HUD", Overlaps = {}, Checked = 0 }
	end
	local origin = frame.AbsolutePosition
	local screen = frame.AbsoluteSize
	local overlaps: { string } = {}
	local checked = 0
	local gap = if type(margin) == "number" and margin == margin then margin else 0
	local settingsShown = view ~= nil and view.SettingsButton.Visible and view.Root.Visible
	local inspectShown = view ~= nil and view.InspectButton.Visible and view.Root.Visible -- (2026-10-10, gun inspect)
	-- (2026-10-14, GameplayNew) EMOTE / BOARD while they show
	local extrasShown: { { Name: string, Rect: Rect } } = {}
	local touchView = view
	if touchView ~= nil and touchView.Root.Visible then
		local emoteButton, emoteRect = touchView.EmoteButton, current.EmoteButton
		if emoteButton ~= nil and emoteButton.Visible and emoteRect ~= nil then
			table.insert(extrasShown, { Name = "EmoteButton", Rect = emoteRect })
		end
		local boardButton, boardRect = touchView.BoardButton, current.BoardButton
		if boardButton ~= nil and boardButton.Visible and boardRect ~= nil then
			table.insert(extrasShown, { Name = "BoardButton", Rect = boardRect })
		end
	end
	for _, object in hudCanvas:GetDescendants() do
		if not object:IsA("GuiObject") or not shownUnder(object, hudCanvas) or not drawsPixels(object) then
			continue
		end
		if object:FindFirstAncestor("AllyMarkers") ~= nil then
			continue
		end
		local size = object.AbsoluteSize
		if size.X >= screen.X * 0.9 and size.Y >= screen.Y * 0.9 then
			continue
		end
		checked += 1
		local rect = Rect.new(object.AbsolutePosition - origin, object.AbsolutePosition - origin + size)
		local path = object:GetFullName()
		local inMinimap = object:FindFirstAncestor(HUD_MINIMAP_NAME) ~= nil or object.Name == HUD_MINIMAP_NAME
		if mode == "Full" then
			for _, name in current.Order do
				local button = current.Buttons[name]
				if TouchMath.circleOverlapsRect(button.Center, button.Radius, rect) then
					table.insert(overlaps, name .. " x " .. path)
				end
			end
			if TouchMath.circleOverlapsRect(current.StickIdle, current.BaseRadius, rect) then
				table.insert(overlaps, "StickIdle x " .. path)
			end
		end
		if current.MapStandalone and not inMinimap and TouchMath.rectsOverlap(current.MapButton, rect, gap) then
			table.insert(overlaps, "MapButton x " .. path)
		end
		if settingsShown and not inMinimap and TouchMath.rectsOverlap(current.SettingsButton, rect, gap) then
			table.insert(overlaps, "SettingsButton x " .. path)
		end
		if inspectShown and not inMinimap and TouchMath.rectsOverlap(current.InspectButton, rect, gap) then
			table.insert(overlaps, "InspectButton x " .. path) -- (2026-10-10, gun inspect)
		end
		for _, extra in extrasShown do -- (2026-10-14, GameplayNew)
			if not inMinimap and TouchMath.rectsOverlap(extra.Rect, rect, gap) then
				table.insert(overlaps, extra.Name .. " x " .. path)
			end
		end
	end
	local label = current.ModeLabel
	return {
		Overlaps = overlaps,
		Checked = checked,
		Mode = mode,
		Margin = gap,
		InspectShown = inspectShown, -- (2026-10-10, gun inspect) whether INSPECT was part of the check
		ExtrasShown = #extrasShown, -- (2026-10-14, GameplayNew) how many of EMOTE / BOARD were
		MapLabelGap = if label ~= nil then current.MapButton.Min.Y - label.Max.Y else nil,
	}
end

-- Scripted touches through the router (the handlers real touches use): move, look, fire.
local function selfTest(): { [string]: any }
	local report: { [string]: any } = {}
	local wasForced = forcedTouch
	forcedTouch = true
	-- The layout is re-read before every step: the Studio viewport can still be resizing.
	local function current(): TouchLayout.Layout?
		refresh(nil, true)
		return if mode == "Full" then layout else nil
	end
	local first = current()
	if first == nil then
		forcedTouch = wasForced
		return { Error = "controls not in Full mode: " .. mode }
	end
	local camera = Workspace.CurrentCamera
	local root = CharacterController:GetRootPart()
	if root == nil then
		local character = Players.LocalPlayer.Character
		root = if character ~= nil then character.PrimaryPart else nil
	end
	report.Size = vectorTable(first.Size)

	-- 1. Stick: thumb down on the resting hint, pushed one full travel "up" (forward), held 0.8 s.
	local start = if root ~= nil then root.Position else Vector3.zero
	local stickFrom = first.StickIdle
	local stickTo = stickFrom + Vector2.new(0, -first.StickRadius)
	report.StickRole = router:Began("selftest:stick", stickFrom)
	router:Moved("selftest:stick", stickTo)
	report.MoveVector = vectorTable(InputController:GetMoveVector())
	task.wait(0.8)
	local moved = if root ~= nil then (root.Position - start) * Vector3.new(1, 0, 1) else Vector3.zero
	router:Ended("selftest:stick", stickTo)
	report.MovedStuds = moved.Magnitude
	report.MoveAfterRelease = vectorTable(InputController:GetMoveVector())

	-- 2. Look: a 120 px drag to the right on the right side.
	current()
	local yawBefore = yawOf(camera)
	local point = controlCenter("Look") :: Vector2
	report.LookRole = router:Began("selftest:look", point)
	for _ = 1, 10 do
		point += Vector2.new(12, 0)
		router:Moved("selftest:look", point)
		RunService.RenderStepped:Wait()
	end
	router:Ended("selftest:look", point)
	task.wait(0.1)
	report.YawDegrees = math.deg(MathUtil.angleDiff(yawBefore, yawOf(camera)))

	-- 3. FIRE: press, hold 0.15 s, release.
	local latest = current() or first
	local pressesBefore = firePressedCount
	local fire = latest.Buttons.Fire.Center
	report.FireRole = router:Began("selftest:fire", fire)
	report.FireDownWhileHeld = InputController:IsDown("Fire")
	task.wait(0.15)
	router:Ended("selftest:fire", fire)
	report.FirePressed = firePressedCount - pressesBefore
	report.FireDownAfterRelease = InputController:IsDown("Fire")

	forcedTouch = wasForced
	refresh(nil)
	return report
end

local function devCommand(command: any, a: any, b: any, c: any, d: any): any
	if command == "Ping" then
		return "pong"
	elseif command == "ForceTouch" then
		forcedTouch = a == true
		refresh(nil)
		return mode
	elseif command == "SetViewport" then
		if type(a) == "table" and type(a.X) == "number" and type(a.Y) == "number" and a.X > 0 and a.Y > 0 then
			viewportOverride = Vector2.new(a.X, a.Y)
		else
			viewportOverride = nil
		end
		local frame = canvas
		if frame ~= nil then
			applyCanvasGeometry(frame)
		end
		layoutKey = ""
		refresh(nil, true)
		return true
	elseif command == "Touch" then
		local id = "dev:" .. tostring(b)
		if type(c) ~= "number" or type(d) ~= "number" then
			if a == "Ended" then
				router:Ended(id, nil)
				return true
			end
			error("MobileController.DevBridge: Touch needs (phase, id, x, y)", 0)
		end
		local position = Vector2.new(c, d)
		if a == "Began" then
			refresh("Touch")
			return router:Began(id, position)
		elseif a == "Moved" then
			router:Moved(id, position)
			return true
		elseif a == "Ended" then
			router:Ended(id, position)
			return true
		end
		error("MobileController.DevBridge: unknown touch phase " .. tostring(a), 0)
	elseif command == "Center" then
		local center = controlCenter(tostring(a))
		return if center ~= nil then vectorTable(center) else nil
	elseif command == "Inspect" then
		return inspect()
	elseif command == "Audit" then
		return audit(if type(a) == "table" then tonumber(a.Margin) else nil)
	elseif command == "SelfTest" then
		return selfTest()
	elseif command == "Settings" then
		-- (Chat 39) what a tap on the SETTINGS button does; returns whether the settings panel is open
		openSettings()
		return UIController:IsMenuOpen()
	elseif command == "InspectTap" then
		-- (2026-10-10, gun inspect) what a tap on the INSPECT button does; returns whether the Inspect press went in
		return inspectTap()
	elseif command == "EmoteTap" then
		return extraTap("Emote") -- (2026-10-14, GameplayNew) what a tap on EMOTE does
	elseif command == "BoardTap" then
		return extraTap("Board") -- (2026-10-14, GameplayNew) what a tap on BOARD does
	end
	error("MobileController.DevBridge: unknown command " .. tostring(command), 0)
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing ~= nil then
		existing:Destroy()
	end
	maid:Add(InputController.FirePressed:Connect(function()
		firePressedCount += 1
	end))
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = devCommand
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MobileController:Init()
	router = TouchRouter.new(sink)
end

function MobileController:Start()
	-- Our controls replace the default thumbstick and jump button.
	local ok, err = pcall(function()
		(GuiService :: any).TouchControlsEnabled = false
	end)
	if not ok then
		log:Debug("TouchControlsEnabled unavailable: %s", tostring(err))
	end

	maid:Add(UserInputService.InputBegan:Connect(onInputBegan))
	maid:Add(UserInputService.InputChanged:Connect(onInputChanged))
	maid:Add(UserInputService.InputEnded:Connect(onInputEnded))
	maid:Add(UserInputService.WindowFocusReleased:Connect(releaseAll))
	maid:Add(UserInputService.TextBoxFocused:Connect(releaseAll))
	maid:Add(GuiService.MenuOpened:Connect(releaseAll))
	maid:Add(InputController.DeviceChanged:Connect(function()
		refresh(nil)
	end))

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Input.Value + 1, PerfProbe.Wrap("MobileController", onRenderStep))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		router:ReleaseAll()
	end)

	-- PlayerGui exists after game.Loaded, but never yield in Start.
	task.defer(function()
		local player = Players.LocalPlayer
		local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
		build(playerGui)
	end)
	installDevBridge()
end

return MobileController
