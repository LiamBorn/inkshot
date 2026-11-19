--!strict
--[[
	EmoteController — the match emotes on the client (2026-10-14, GameplayNew HUD build, emote session;
	reference/gameplay_new/PLAN.md D9 ★A: a 6-emote wheel, Shared/Config/EmoteConfig).

	The wheel (EmoteController/EmoteWheel: a runtime ScreenGui "EmoteWheel" in PlayerGui at DisplayOrder 12, above the
	match HUD (8) and its combat text (9), under the map, overlays and menus; NOT a StarterGui.UI screen):
	  * opens on B (InputController.EmotePressed when it exists, else this module's own B key), the HUD's Emote row
	    and touch EMOTE (both call Toggle), only while deployed, alive, in a live match phase (Intro / Playing /
	    FinalPhase) and in the Gameplay input context (not while splatted, in the Map overlay or a menu); it closes
	    when any of that stops being true, on B again, pad B, Backspace or a shot;
	  * pops in ×0.7 -> 1 on a back ease over 0.16 s (EmoteConfig.pop) and frees the cursor while open
	    (InputController:SetCursorFree("EmoteWheel"), as UiScreens does for the Settings menu) with the camera's look
	    paused (CameraController:SetLookScale("EmoteWheel", 0)) so the right stick can aim at an option;
	  * pick: keys 1-6 (sunk at ContextActionService priority 3120 while open, so the weapon slots / Special never
	    see them), a click or a tap on an option, or the right stick's direction + pad A. The picked option rings
	    white and the wheel closes 0.35 s later.
	A pick sends RequestEmote { Index } when the same rules the server applies pass here (EmoteConfig.startRefusal:
	kid form on the ground, 1 s since the last one) and the player is not moving; EmoteService answers by writing
	the Player attributes Emote / EmoteAt.
	Playback, for EVERY player (the local one included, no prediction): while a player's Emote / EmoteAt pair is
	active (EmoteConfig.active), their puppet plays it (CharacterVisualController:SetEmote(CombatantId, name), applied
	every frame so a re-bound puppet picks it up; a new EmoteAt restarts it) and "None" when it ends.
	The local player's emote also:
	  * plays in third person: CameraController:SetBoomModifier("Emote", 1.5) while it plays (the "Emote" key is in
	    CameraConfig.FirstPerson.ThirdPersonBoomKeys, so first person eases out and back after);
	  * is cancelled here at once (and RequestEmote { Index = 0 } tells the server) on move input (>= 0.15),
	    fire, jump, squid, grenade, Special, zoom, reload, inspect, a slot change (and the new Melee / Slide: the
	    InputController signals and WeaponController.MeleeChanged / MovementController.SlideChanged when they
	    exist), a hit (record HP down), a death, a non-kid state or leaving the round. The
	    server ends it on its own for deaths, forms, hits and leaving.
	Attribute Enabled on this module: false = the wheel never opens, B does nothing, no request is sent and no emote
	plays on this client (rollback; EmoteService has its own).
	Public: :Toggle()  :Open() -> boolean  :Close()  :Pick(index) -> boolean (true = a request went out)
	        :IsOpen() -> boolean   :GetPlaying(player?) -> (name?, at?)   :Inspect()
	        Changed: Signal<(event: "Open" | "Close" | "Pick", index: number?)>
	        PlayingChanged: Signal<(name: string?)>   the local player's emote started (name) / ended (nil)
	Studio only: EmoteController.DevBridge (BindableFunction): "State", "Open", "Close", "Toggle", "Pick" i,
	"Stick" { X, Y } (pad focus), "Press" "A" (pad A).
	Nothing yields in require, Init or Start. Owner: GameplayNew emote session, 2026-10-14
	(reference/gameplay_new_live/emote/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local CameraController = require(script.Parent.CameraController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)

local EmoteWheel = require(script.EmoteWheel)

local EmoteController = {
	Name = "EmoteController",
	Dependencies = { "InputController", "CameraController", "CharacterVisualController" } :: { string },
}

EmoteController.Changed = Signal.new()
EmoteController.PlayingChanged = Signal.new()

local log = Log.new("EmoteController")

local W = EmoteConfig.Wheel
local ATTR = EmoteConfig.Attributes
local REQUEST = EmoteConfig.Request
local PLAYER: any = Keys.PlayerAttributes
local COMBATANT: any = Keys.CombatantAttributes
local MATCH: any = Keys.MatchAttributes
local COMBATANTS_FOLDER: string = (Keys.Instances :: any).CombatantsFolder or "Combatants"
local CURSOR_REASON = "EmoteWheel"
local LOOK_KEY = "EmoteWheel"
local ACTION = "InkEmoteWheel"

local NUMBER_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
}

-- InputController signals that end the local player's emote (the optional ones are feature-detected).
local CANCEL_SIGNALS = {
	"FirePressed",
	"JumpPressed",
	"SquidPressed",
	"SubWeaponPressed",
	"SpecialPressed",
	"ZoomPressed",
	"ReloadPressed",
	"InspectPressed",
	"SlotPressed",
	"SlotCyclePressed",
	"MeleePressed", -- (GameplayNew) Quick Melee, when the input session adds it
	"SlidePressed", -- (GameplayNew) Slide, when the input session adds it
}

type Playing = { Name: string, At: number, Id: number? }

local localPlayer = Players.LocalPlayer
local connections: { any } = {}
local started = false

-- wheel
local wheel: EmoteWheel.Wheel? = nil
local isOpen = false
local animAt = -math.huge -- os.clock() of the last open / close (the pop runs from there)
local picked: number? = nil
local focus: number? = nil -- right stick
local hover: number? = nil -- mouse
local closeAt: number? = nil -- os.clock() the wheel closes after a pick
local bound = false
local cursorFree = false
local lastSend = -math.huge -- os.clock() of the last emote request (EmoteConfig.MinInterval)

-- playback
local playing: { [Player]: Playing } = {}
local dirty: { [Player]: boolean } = {}
local cancelled: { [Player]: number } = {} -- EmoteAt values ended here first (ignored until the server clears them)
local localStartHp: number? = nil
local cameraSet = false
local tracked: { [Player]: { RBXScriptConnection } } = {}

local stats = { Sent = 0, Stops = 0, Refused = {} :: { [string]: number }, Cancels = {} :: { [string]: number } }

local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end

local function bump(map: { [string]: number }, key: string)
	map[key] = (map[key] or 0) + 1
end

------------------------------------------------------------------------------------------------
-- Local state
------------------------------------------------------------------------------------------------

local function recordOf(player: Player): Instance?
	local id = player:GetAttribute(PLAYER.CombatantId)
	if type(id) ~= "number" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(COMBATANTS_FOLDER)
	return if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
end

type Snapshot = { Deployed: boolean, Alive: boolean, State: number?, Phase: string?, Hp: number? }

local function snapshot(): Snapshot
	local record = recordOf(localPlayer)
	local state = if record ~= nil then record:GetAttribute(COMBATANT.State) else nil
	local hp = if record ~= nil then record:GetAttribute(COMBATANT.HP) else nil
	local phase = ReplicatedStorage:GetAttribute(MATCH.MatchPhase)
	-- Deployed: the rotation's attribute; without one (no RotationService) a player with a record counts (TeamOutline)
	local deployed = localPlayer:GetAttribute(PLAYER.Deployed)
	return {
		Deployed = deployed == true or (deployed == nil and record ~= nil),
		Alive = record ~= nil and record:GetAttribute(COMBATANT.Alive) == true,
		State = if type(state) == "number" then state else nil,
		Phase = if type(phase) == "string" then phase else nil,
		Hp = if type(hp) == "number" then hp else nil,
	}
end

local function inputContext(): string
	local ok, context = pcall(function()
		return InputController:GetContext()
	end)
	return if ok and type(context) == "string" then context else "Gameplay"
end

local function moving(): boolean
	local ok, vector = pcall(function()
		return InputController:GetMoveVector()
	end)
	return ok and typeof(vector) == "Vector2" and vector.Magnitude >= EmoteConfig.MoveCancel
end

-- Why the wheel can't be open now (nil = it can).
local function openRefusal(): string?
	if not enabled() then
		return "Disabled"
	end
	local s = snapshot()
	if not s.Deployed then
		return "NotDeployed"
	elseif not s.Alive then
		return "Dead"
	elseif s.Phase == nil or EmoteConfig.Phases[s.Phase] ~= true then
		return "Phase"
	elseif inputContext() ~= "Gameplay" then
		return "Context" -- the Map overlay, a menu, disabled input
	end
	return nil
end

-- Why picking emote `index` sends nothing (nil = it sends): the server's rules first, then moving / the context.
local function pickRefusal(index: number): string?
	if not enabled() then
		return "Disabled"
	end
	local s = snapshot()
	local refusal = EmoteConfig.startRefusal({
		Index = index,
		Deployed = s.Deployed,
		Alive = s.Alive,
		State = s.State,
		Phase = s.Phase,
		Now = os.clock(),
		LastStart = if lastSend > -math.huge then lastSend else nil,
	})
	if refusal ~= nil then
		return refusal
	elseif inputContext() ~= "Gameplay" then
		return "Context"
	elseif moving() then
		return "Moving"
	elseif (Remotes :: any)[REQUEST] == nil then
		return "NoRemote"
	end
	return nil
end

local function send(index: number): boolean
	if (Remotes :: any)[REQUEST] == nil then
		return false
	end
	local ok, err = pcall(function()
		Net.Client.Fire(REQUEST, { Index = index })
	end)
	if not ok then
		log:Warn("RequestEmote failed: %s", tostring(err))
	end
	return ok
end

------------------------------------------------------------------------------------------------
-- Playback (every player)
------------------------------------------------------------------------------------------------

local function setPuppet(id: number?, name: string)
	if type(id) ~= "number" then
		return
	end
	pcall(function()
		CharacterVisualController:SetEmote(id, name :: any)
	end)
end

local function setCamera(on: boolean)
	if on == cameraSet then
		return
	end
	cameraSet = on
	pcall(function()
		CameraController:SetBoomModifier(EmoteConfig.CameraKey, if on then EmoteConfig.CameraBoom else nil)
	end)
end

local function clearPlaying(player: Player)
	local entry = playing[player]
	if entry == nil then
		return
	end
	playing[player] = nil
	setPuppet(entry.Id, "None")
	if player == localPlayer then
		localStartHp = nil
		setCamera(false)
		EmoteController.PlayingChanged:Fire(nil)
	end
end

-- Reads `player`'s Emote / EmoteAt and plays, restarts or ends their emote.
local function refresh(player: Player)
	local name = player:GetAttribute(ATTR.Emote)
	local at = player:GetAttribute(ATTR.EmoteAt)
	local emote: EmoteConfig.Emote? = nil
	if enabled() then
		emote = EmoteConfig.active(name, at, Workspace:GetServerTimeNow())
	end
	if emote ~= nil and cancelled[player] ~= nil and cancelled[player] == at then
		emote = nil -- ended here first; the server's clear is on its way
	end
	if cancelled[player] ~= nil and cancelled[player] ~= at then
		cancelled[player] = nil
	end
	local current = playing[player]
	if emote == nil then
		clearPlaying(player)
		return
	end
	local id = player:GetAttribute(PLAYER.CombatantId)
	local combatantId = if type(id) == "number" then id else nil
	if current ~= nil and current.Name == emote.Name and current.At == at and current.Id == combatantId then
		return
	end
	if current ~= nil then
		setPuppet(current.Id, "None") -- a new start (or a new puppet id) plays from its beginning
	end
	playing[player] = { Name = emote.Name, At = at :: number, Id = combatantId }
	setPuppet(combatantId, emote.Name)
	if player == localPlayer then
		localStartHp = snapshot().Hp
		setCamera(true)
		if current == nil or current.Name ~= emote.Name or current.At ~= at then
			EmoteController.PlayingChanged:Fire(emote.Name)
		end
	end
end

-- Ends the local player's emote here at once and asks the server to clear it.
local function cancelLocal(reason: string)
	local entry = playing[localPlayer]
	if entry == nil then
		return
	end
	cancelled[localPlayer] = entry.At
	bump(stats.Cancels, reason)
	clearPlaying(localPlayer)
	if localPlayer:GetAttribute(ATTR.Emote) ~= nil then
		stats.Stops += 1
		send(EmoteConfig.StopIndex)
	end
end

-- Why the local player's playing emote must end now (nil = it keeps playing).
local function localEndReason(): string?
	if moving() then
		return "Move"
	end
	local s = snapshot()
	local hp, startHp = s.Hp, localStartHp
	local reason = EmoteConfig.endReason({
		Deployed = s.Deployed,
		Alive = s.Alive,
		State = s.State,
		Hit = hp ~= nil and startHp ~= nil and hp < startHp,
	})
	if reason == nil and hp ~= nil and startHp ~= nil and hp > startHp then
		localStartHp = hp -- healed: a later hit is measured from here
	end
	return reason
end

local function track(player: Player)
	if tracked[player] ~= nil then
		return
	end
	local function mark()
		dirty[player] = true
	end
	tracked[player] = {
		player:GetAttributeChangedSignal(ATTR.Emote):Connect(mark),
		player:GetAttributeChangedSignal(ATTR.EmoteAt):Connect(mark),
		player:GetAttributeChangedSignal(PLAYER.CombatantId):Connect(mark),
	}
	dirty[player] = true
end

local function untrack(player: Player)
	local list = tracked[player]
	if list ~= nil then
		for _, connection in list do
			connection:Disconnect()
		end
		tracked[player] = nil
	end
	dirty[player] = nil
	cancelled[player] = nil
	clearPlaying(player)
end

------------------------------------------------------------------------------------------------
-- The wheel
------------------------------------------------------------------------------------------------

local function ensureWheel(): EmoteWheel.Wheel?
	local current = wheel
	if current ~= nil and current.Gui.Parent ~= nil then
		return current
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	local old = playerGui:FindFirstChild(W.ScreenName)
	if old ~= nil then
		old:Destroy()
	end
	local built = EmoteWheel.build(playerGui)
	for index, option in built.Options do
		local button = option.Button
		button.Activated:Connect(function()
			if isOpen then
				EmoteController:Pick(index)
			end
		end)
		button.MouseEnter:Connect(function()
			hover = index
		end)
		button.MouseLeave:Connect(function()
			if hover == index then
				hover = nil
			end
		end)
		local hit = option.Hit -- (audit 2026-11-14, round 7, client_ui_meta#24) the option's 44 px touch area: the same pick
		if hit ~= nil then
			hit.Activated:Connect(function()
				if isOpen then
					EmoteController:Pick(index)
				end
			end)
		end
	end
	wheel = built
	return built
end

local function setCursor(on: boolean)
	if on == cursorFree then
		return
	end
	cursorFree = on
	pcall(function()
		InputController:SetCursorFree(CURSOR_REASON, on)
	end)
	pcall(function()
		CameraController:SetLookScale(LOOK_KEY, if on then 0 else nil)
	end)
end

local function handleAction(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not isOpen then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		local code = input.KeyCode
		local number = NUMBER_KEYS[code]
		if number ~= nil then
			EmoteController:Pick(number)
		elseif code == Enum.KeyCode.ButtonA then
			local target = focus or hover
			if target ~= nil then
				EmoteController:Pick(target)
			end
		elseif code == Enum.KeyCode.ButtonB or code == Enum.KeyCode.Backspace then
			EmoteController:Close()
		end
	end
	return Enum.ContextActionResult.Sink
end

local function bindInput(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		ContextActionService:BindActionAtPriority(ACTION, handleAction, false, W.Priority,
			Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
			Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
	else
		ContextActionService:UnbindAction(ACTION)
	end
end

local function renderWheel()
	local current = wheel
	if current == nil then
		return
	end
	local elapsed = os.clock() - animAt
	if not isOpen and elapsed >= W.PopSeconds then
		if current.Gui.Enabled then
			current:Render(W.PopFrom, 0, nil, nil)
			current.Gui.Enabled = false
		end
		return
	end
	local scale, alpha = EmoteConfig.pop(elapsed, isOpen)
	current:Render(scale, alpha, picked, if picked == nil then (focus or hover) else nil)
end

------------------------------------------------------------------------------------------------
-- Frame step
------------------------------------------------------------------------------------------------

local function step()
	-- playback: attribute changes, expiry, puppet re-binds
	for player in dirty do
		dirty[player] = nil
		if player.Parent ~= nil then
			refresh(player)
		end
	end
	local now = Workspace:GetServerTimeNow()
	for player, entry in playing do
		if player.Parent == nil or not enabled() or EmoteConfig.active(entry.Name, entry.At, now) == nil then
			clearPlaying(player)
		else
			setPuppet(entry.Id, entry.Name) -- a no-op unless the puppet was re-bound (PuppetAnimator keeps it)
		end
	end
	if playing[localPlayer] ~= nil then
		local reason = localEndReason()
		if reason ~= nil then
			cancelLocal(reason)
		end
	end
	-- the wheel
	if isOpen then
		local refusal = openRefusal()
		if refusal ~= nil then
			EmoteController:Close()
		elseif closeAt ~= nil and os.clock() >= closeAt then
			EmoteController:Close()
		end
	end
	renderWheel()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function EmoteController:IsOpen(): boolean
	return isOpen
end

function EmoteController:Open(): boolean
	if isOpen then
		return true
	end
	local refusal = openRefusal()
	if refusal ~= nil then
		bump(stats.Refused, "Open:" .. refusal)
		return false
	end
	local current = ensureWheel()
	if current == nil then
		return false
	end
	isOpen = true
	animAt = os.clock()
	picked, focus, hover, closeAt = nil, nil, nil, nil
	current.Gui.Enabled = true
	bindInput(true)
	setCursor(true)
	renderWheel()
	EmoteController.Changed:Fire("Open", nil)
	return true
end

function EmoteController:Close()
	if not isOpen then
		return
	end
	isOpen = false
	animAt = os.clock()
	closeAt = nil
	focus, hover = nil, nil
	bindInput(false)
	setCursor(false)
	EmoteController.Changed:Fire("Close", nil)
end

function EmoteController:Toggle()
	if isOpen then
		EmoteController:Close()
	else
		EmoteController:Open()
	end
end

-- Plays emote `index` (1-6): rings it on the open wheel (which closes 0.35 s later) and sends the request when the
-- rules allow it. Works with the wheel shut too (a quick-emote button). True when a request went out.
function EmoteController:Pick(index: number): boolean
	if not EmoteConfig.isIndex(index) or not enabled() then
		return false
	end
	if isOpen then
		picked = index
		closeAt = os.clock() + W.CloseDelay
	end
	local refusal = pickRefusal(index)
	EmoteController.Changed:Fire("Pick", index)
	if refusal ~= nil then
		bump(stats.Refused, "Pick:" .. refusal)
		return false
	end
	lastSend = os.clock()
	stats.Sent += 1
	return send(index)
end

-- The emote `player` (default: the local player) plays here now, and its start (server time).
function EmoteController:GetPlaying(player: Player?): (string?, number?)
	local entry = playing[player or localPlayer]
	if entry == nil then
		return nil, nil
	end
	return entry.Name, entry.At
end

function EmoteController:Inspect(): { [string]: any }
	local list = {}
	for player, entry in playing do
		list[player.Name] = { Emote = entry.Name, At = entry.At, CombatantId = entry.Id }
	end
	return {
		Enabled = enabled(),
		Started = started,
		IsOpen = isOpen,
		Visible = wheel ~= nil and (wheel :: EmoteWheel.Wheel).Gui.Enabled,
		Picked = picked,
		Focus = focus,
		Hover = hover,
		OpenRefusal = openRefusal(),
		Playing = list,
		Camera = cameraSet,
		CursorFree = cursorFree,
		Bound = bound,
		EmotePressed = (InputController :: any).EmotePressed ~= nil,
		Request = (Remotes :: any)[REQUEST] ~= nil,
		Sent = stats.Sent,
		Stops = stats.Stops,
		Refused = table.clone(stats.Refused),
		Cancels = table.clone(stats.Cancels),
	}
end

------------------------------------------------------------------------------------------------
-- DevBridge (Studio only)
------------------------------------------------------------------------------------------------

local function devCommand(command: string, arg: any): any
	if command == "State" then
		return EmoteController:Inspect()
	elseif command == "Open" then
		return EmoteController:Open()
	elseif command == "Close" then
		EmoteController:Close()
		return true
	elseif command == "Toggle" then
		EmoteController:Toggle()
		return isOpen
	elseif command == "Pick" then
		return EmoteController:Pick(tonumber(arg) or 0)
	elseif command == "Stick" then
		local x = if type(arg) == "table" then tonumber(arg.X) or 0 else 0
		local y = if type(arg) == "table" then tonumber(arg.Y) or 0 else 0
		focus = EmoteConfig.optionAt(Vector2.new(x, y)) or focus
		return focus
	elseif command == "Press" and arg == "A" then
		local target = focus or hover
		return if isOpen and target ~= nil then EmoteController:Pick(target) else false
	end
	error("EmoteController DevBridge: unknown command " .. tostring(command), 2)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function EmoteController:Init()
	if script:GetAttribute("Enabled") == nil then
		script:SetAttribute("Enabled", true)
	end
	if RunService:IsStudio() then
		local old = script:FindFirstChild("DevBridge")
		if old ~= nil then
			old:Destroy()
		end
		local bridge = Instance.new("BindableFunction")
		bridge.Name = "DevBridge"
		bridge.Archivable = false
		bridge.OnInvoke = devCommand
		bridge.Parent = script
		table.insert(connections, bridge)
	end
end

local function listen(signalName: string, callback: (...any) -> ())
	local signal = (InputController :: any)[signalName]
	if type(signal) == "table" and type(signal.Connect) == "function" then
		table.insert(connections, signal:Connect(callback))
	end
end

function EmoteController:Start()
	started = true
	-- B: the input session's EmotePressed (B / hold d-pad down) when InputController has it, else B here
	if (InputController :: any).EmotePressed ~= nil then
		listen("EmotePressed", function()
			EmoteController:Toggle()
		end)
	else
		table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or input.KeyCode ~= Enum.KeyCode.B or (InputController :: any).EmotePressed ~= nil then
				return
			end
			EmoteController:Toggle()
		end))
	end
	-- the local player's emote ends on these inputs; a shot also shuts the open wheel
	for _, name in CANCEL_SIGNALS do
		listen(name, function()
			if name == "FirePressed" and isOpen then
				EmoteController:Close()
			end
			cancelLocal(name)
		end)
	end
	listen("MoveVectorChanged", function(vector: any)
		if typeof(vector) == "Vector2" and vector.Magnitude >= EmoteConfig.MoveCancel then
			cancelLocal("Move")
		end
	end)
	-- (GameplayNew) a Quick Melee swing or a Slide started any other way (the HUD's buttons) ends it too: their
	-- controllers' signals, when they have them (already loaded by now: the Loader requires every unit first)
	for _, hook in { { "WeaponController", "MeleeChanged", "Melee" }, { "MovementController", "SlideChanged", "Slide" } } do
		local module = script.Parent:FindFirstChild(hook[1])
		local ok, unit = pcall(function(): any
			return if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
		end)
		local signal = if ok and type(unit) == "table" then unit[hook[2]] else nil
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(connections, signal:Connect(function(active: any)
				if active == true then
					cancelLocal(hook[3])
				end
			end))
		end
	end
	-- the right stick points at an option while the wheel is open
	table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if isOpen and input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local target = EmoteConfig.optionAt(Vector2.new(input.Position.X, input.Position.Y))
			if target ~= nil then
				focus = target
			end
		end
	end))
	-- every player's emote plays on their puppet
	for _, player in Players:GetPlayers() do
		track(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(track))
	table.insert(connections, Players.PlayerRemoving:Connect(untrack))
	table.insert(connections, script:GetAttributeChangedSignal("Enabled"):Connect(function()
		if not enabled() then
			EmoteController:Close()
			cancelLocal("Disabled")
		end
		for player in tracked do
			dirty[player] = true
		end
	end))
	-- Heartbeat, not RenderStepped: playback and cancels keep running while Studio is not drawing (playtests)
	table.insert(connections, RunService.Heartbeat:Connect(step))
end

return EmoteController
