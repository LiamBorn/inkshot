--!strict
--[[
	GamemodesController — the lobby's InkShot Gamemodes screen (LobbyHUDNew build, decision D1 ★, Gamemodes session,
	2026-10-19; reference/lobby_hud_new/build/CONTRACT.md §2, PLAN.md §2 / §7 D1; record
	reference/gamemodes/build/CHANGES.md). The lobby HUD's Gamemodes button opens the user's Figma "Gamemodes" design
	(962:26; template StarterGui.UI.GamemodesScreen, gui attribute Version = "InkShotGamemodes", built by
	reference/gamemodes/build/template_v2.lua). The look and motion are the child binder GamemodesScreen (pure rules in
	GamemodesModel); this controller feeds it and talks to the rest of the game.
	(2026-10-20, matchmaking build, mm-gm: reference/matchmaking/build/CONTRACT.md, PLAN.md §6, notes/mm-lobby.md G4-G6,
	record build/gm/CHANGES.md) every card but Ranked queues: Gun Game became Capture the Flag, and the Team Deathmatch
	card lost its rotation strip (it queues too).

	  * Opening: LobbyController:OpenScreen("Gamemodes") (LobbyFlow shows the screen with UiScreens:Show and the menu
	    open wipe). This controller never shows its own screen (only the Studio mount below).
	  * Screen: UiScreens' "GamemodesScreen" (Keys.UiScreens names it once registered), bound when UiScreens binds it
	    (at Start or later: UiScreens.Bound / Ready). Until it exists the controller is inert: no warnings, no frame
	    step (only the RotationStateChanged listener keeps the latest state).
	  * Queue cards (a QueueId: 1v1-4v4 -> Duels1v1-4v4, Capture the Flag / Team Deathmatch / Free For All ->
	    QuickCaptureTheFlag / QuickTeamDeathmatch / QuickFreeForAll): the binder dips the card and throws a lime splash
	    (G4), then MatchmakingController:Join(queueId) (lazy, pcall-guarded require; a different card while searching
	    switches the search) and, when it took the request, the quick Back QueueBack s later (LobbyController:Back(): no
	    wipe, the 10-13 rule; the banner lands over the lobby). A refused Join keeps the screen up (the banner says why).
	    No MatchmakingController: "Soon!". The gui attribute Matchmaking = false is the rollback: the queue cards say
	    "Soon!" again.
	  * SEARCHING chip (G6): while MatchmakingController:GetState() is searching (GamemodesModel.SearchStates) the card
	    with that QueueId wears its SearchChip "SEARCHING m:ss" (the banner's clock: server time - StartedAt) and a lime
	    outline; it moves to the new card on a switch. Fed by MatchmakingController.StateChanged and a 4 Hz refresh
	    while shown.
	  * A Playable card (none in the matchmaking template; the rollback can mark one): a press leaves a running search,
	    then LobbyController:Spawn({ Direct = true }) (the lobby deploys it; Back when Spawn is missing or fails). A Join
	    card that still has the old live strip gets it from Net RotationStateChanged (inert otherwise).
	  * Ranked and Party.Invite1-3 -> Client.UI.SoonBubble.show(button) (lazy, pcall-guarded): the button shakes and a
	    "Soon!" ink bubble lands above it. BackBtn -> LobbyController:Back() (else the screen hides).
	  * Party.Me = your headshot (rbxthumb AvatarHeadShot 150). Version line = LobbyController.LoadoutModel.version
	    (place version, your country from LocalizationService, ping refreshed every VersionTick s while shown).
	  * Gamepad: the 1v1 card is the default selection (GamemodesModel.DefaultCard), registered in
	    LobbyController.Defaults["GamemodesScreen"] (LobbyController's showScreen sets each screen's default when it
	    shows it; CONTRACT §1).
	  * Entrance: when the screen comes into view (the open wipe's hole opens; at once without a wipe; at the latest
	    EntranceTimeout s after Shown) the cards land as ink splats (InkSplat Splat, staggered, 1/4 speed); Hidden ->
	    everything at rest.
	Public: :Open() -> boolean   :Back() -> boolean   :Queue(queueId, card?) -> boolean   :Join() -> boolean
	        :Soon(button) -> boolean   :Inspect()   :GetBinder()
	        Specs: :UseEnv(partial?)  :Bind(gui?)  :SetShown(shown)  :HandleRotation(state)  :HandleMatchmaking()
	        :Step(dt, now?)  :Press(name) -> boolean  :Stop()
	Studio only (a running client): GamemodesController.DevBridge (BindableFunction): "State", "Mount" (clone
	StarterGui.UI.Drafts.GamemodesScreen_V2 into PlayerGui while GamemodesScreen is not registered), "Unmount",
	"Open", "Back", "Press" <card / BackBtn / InviteN, or a path under the gui>, "Queue" <queueId>, "Searching"
	(re-read MatchmakingController), "Matchmaking" <boolean> (the bound gui's switch), "Rotation" <RotationState> (as
	if the server sent it), "Entrance" (replay it).
	Nothing yields in require, Init or Start.
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19; matchmaking build, mm-gm, 2026-10-20.
]]

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local UiScreens = require(script.Parent.UiScreens)
local Model = require(script.GamemodesModel)

export type Env = {
	Clock: () -> number, -- real seconds: the entrance wait and the version tick
	ServerNow: () -> number, -- workspace:GetServerTimeNow(): the round's countdown
	UserId: () -> number?,
	Lobby: () -> any, -- the LobbyController module (nil when it can't be required)
	Matchmaking: () -> any, -- the MatchmakingController module (nil when it can't be required)
	Soon: () -> any, -- Client.UI.SoonBubble (nil when it can't be required)
	Revealed: () -> boolean, -- the shown screen is in view (no open wipe still covering it)
	Country: () -> string?, -- the player's country code (nil until known)
	Ping: () -> number?, -- network ping, ms
	PlaceVersion: () -> number,
	IsShown: () -> boolean,
	Hide: () -> boolean, -- Back without a lobby flow: the screen just hides
	RegisterDefault: (pick: () -> GuiObject?) -> boolean, -- gamepad: LobbyController.Defaults[GamemodesScreen] = pick
}

type Mount = { Gui: ScreenGui, Shown: boolean, Unbind: () -> () }

local GamemodesController = {
	Name = "GamemodesController",
	Dependencies = { "UiScreens" } :: { string },
}

-- The screen's name in UiScreens (= its template's name in StarterGui.UI; Keys.UiScreens names it once registered).
GamemodesController.ScreenName = ((Keys.UiScreens :: any).GamemodesScreen or "GamemodesScreen") :: string
GamemodesController.FlowScreen = "Gamemodes" -- LobbyFlow's screen id (LobbyController:OpenScreen)
GamemodesController.TemplateName = "GamemodesScreen_V2" -- the Drafts template until the swap (the Studio mount)
GamemodesController.EntranceTimeout = 3 -- s after Shown: the entrance plays even if no reveal was seen
GamemodesController.VersionTick = 1 -- s between version-line refreshes while shown (the live ping)
GamemodesController.QueueBackDelay = Model.QueueBack -- s from a queue press to the quick Back (the splash reads first)
GamemodesController.SearchTick = 0.25 -- s between SEARCHING chip refreshes while shown (the m:ss ticks)
GamemodesController.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"

local log = Log.new("GamemodesController")

local HISTORY = 30

local binder: any = nil
local boundGui: ScreenGui? = nil
local shown = false
local waitingUntil: number? = nil -- shown, waiting for the reveal until this time (env.Clock)
local entrances = 0
local nextVersionAt = 0
local rotation: any = nil
local rotations = 0
local warnings = 0
local warned: { [string]: boolean } = {}
local history: { string } = {}
local connections: { any } = {}
local stepConnection: RBXScriptConnection? = nil
local listening = false
local started = false
local bridge: BindableFunction? = nil
local mount: Mount? = nil
local country: string? = nil
local countryAsked = false
local defaultRegistered = false
local envOverride: { [string]: any } = {}
local backAt: number? = nil -- a queue press: the quick Back at this env.Clock() time
local nextSearchAt = 0
local searchShown: { QueueId: string?, Text: string? } = { QueueId = nil, Text = nil }
local matchmakingConnection: any = nil
local queues = 0

local function note(text: string)
	table.insert(history, text)
	if #history > HISTORY then
		table.remove(history, 1)
	end
end

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warnings += 1
	log:Warn("%s", message)
end

------------------------------------------------------------------------------------------------
-- Lazy modules: each is looked up and required once, through a pcall (it may be missing or broken; this
-- controller never stops the boot)
------------------------------------------------------------------------------------------------

local modules: { [string]: any } = {}
local looked: { [string]: boolean } = {}

local function lazy(key: string, find: () -> Instance?): any
	if looked[key] then
		return modules[key]
	end
	looked[key] = true
	local ok, module = pcall(find)
	if ok and module ~= nil and module:IsA("ModuleScript") then
		local loaded, result = pcall(require, module)
		if loaded then
			modules[key] = result
		end
	end
	return modules[key]
end

local function lobbyController(): any
	return lazy("LobbyController", function(): Instance?
		return script.Parent:FindFirstChild("LobbyController")
	end)
end

local function loadoutModel(): any
	return lazy("LoadoutModel", function(): Instance?
		local lobby = script.Parent:FindFirstChild("LobbyController")
		return if lobby ~= nil then lobby:FindFirstChild("LoadoutModel") else nil
	end)
end

local function soonBubble(): any
	return lazy("SoonBubble", function(): Instance?
		local ui = script.Parent.Parent:FindFirstChild("UI")
		return if ui ~= nil then ui:FindFirstChild("SoonBubble") else nil
	end)
end

local function openWipe(): any
	return lazy("OpenWipe", function(): Instance?
		return script.Parent.UiScreens:FindFirstChild("OpenWipe")
	end)
end

local function matchmakingController(): any
	return lazy("MatchmakingController", function(): Instance?
		return script.Parent:FindFirstChild("MatchmakingController")
	end)
end

local function binderModule(): any
	return lazy("GamemodesScreen", function(): Instance?
		return script:FindFirstChild("GamemodesScreen")
	end)
end

------------------------------------------------------------------------------------------------
-- Environment (specs swap parts of it with :UseEnv)
------------------------------------------------------------------------------------------------

local function serverNow(): number
	local ok, now = pcall(function(): number
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" then now else os.time()
end

local mountHide: (m: Mount) -> boolean

local DEFAULT_ENV: Env = {
	Clock = os.clock,
	ServerNow = serverNow,
	UserId = function(): number?
		local player = Players.LocalPlayer
		return if player ~= nil then player.UserId else nil
	end,
	Lobby = lobbyController,
	Matchmaking = matchmakingController,
	Soon = soonBubble,
	Revealed = function(): boolean
		local wipe = openWipe()
		if wipe == nil or type(wipe.GetHandle) ~= "function" then
			return true
		end
		local ok, phase = pcall(function(): any
			local handle = wipe.GetHandle()
			return if handle ~= nil then handle:GetPhase() else "Done"
		end)
		return not ok or phase == "Clearing" or phase == "Done"
	end,
	Country = function(): string?
		return country
	end,
	Ping = function(): number?
		local player = Players.LocalPlayer
		if player == nil then
			return nil
		end
		local ok, value = pcall(function(): number
			return player:GetNetworkPing() * 1000
		end)
		return if ok and type(value) == "number" then value else nil
	end,
	PlaceVersion = function(): number
		return game.PlaceVersion
	end,
	IsShown = function(): boolean
		local m = mount
		if m ~= nil then
			return m.Shown
		end
		return UiScreens:IsShown(GamemodesController.ScreenName)
	end,
	Hide = function(): boolean
		local m = mount
		if m ~= nil then
			return mountHide(m)
		end
		return UiScreens:Hide(GamemodesController.ScreenName)
	end,
	RegisterDefault = function(pick: () -> GuiObject?): boolean
		local controller = lobbyController()
		if controller == nil then
			return false
		end
		local ok = pcall(function()
			controller.Defaults = controller.Defaults or {}
			controller.Defaults[GamemodesController.ScreenName] = pick
		end)
		return ok
	end,
}

local env: Env = DEFAULT_ENV

local function rebuildEnv()
	local merged = table.clone(DEFAULT_ENV) :: any
	for key, value in envOverride do
		merged[key] = value
	end
	env = merged :: Env
end

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- The lobby's version line: "v12544 (BETA) • United States • 31ms" (LoadoutModel.version; a missing country or ping
-- leaves its part out). GamemodesModel.version's shape when LoadoutModel can't be required.
function GamemodesController.versionText(placeVersion: number?, countryCode: string?, pingMs: number?): string
	local model = loadoutModel()
	if model ~= nil and type(model.version) == "function" then
		local ok, text = pcall(model.version, placeVersion, countryCode, pingMs)
		if ok and type(text) == "string" then
			return text
		end
	end
	return Model.version(placeVersion, countryCode, pingMs)
end

function GamemodesController.headshotFor(userId: number?): string
	if type(userId) ~= "number" or userId <= 0 then
		return ""
	end
	return string.format(GamemodesController.Headshot, userId)
end

------------------------------------------------------------------------------------------------
-- The binder (child GamemodesScreen) through pcalls: one bad call never stops the controller
------------------------------------------------------------------------------------------------

local function call(method: string, ...: any): any
	local target = binder
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		warnOnce("Missing" .. method, "the Gamemodes binder has no :" .. method .. "()")
		return nil
	end
	local result = table.pack(pcall(fn, target, ...))
	if not result[1] then
		warnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result[2]))
		return nil
	end
	return result[2]
end

local function askCountry()
	if countryAsked then
		return
	end
	local player = Players.LocalPlayer
	if player == nil or not RunService:IsRunning() then
		return
	end
	countryAsked = true
	task.spawn(function()
		local ok, code = pcall(function(): string
			return LocalizationService:GetCountryRegionForPlayerAsync(player)
		end)
		if ok and type(code) == "string" and code ~= "" then
			country = code
			nextVersionAt = 0 -- written at the next step
		end
	end)
end

local function writeVersion()
	if binder == nil then
		return
	end
	call("SetVersion", GamemodesController.versionText(env.PlaceVersion(), env.Country(), env.Ping()))
end

local function defaultSelection(): GuiObject?
	if binder == nil then
		return nil
	end
	return call("GetDefault")
end

local onShown: () -> ()
local onHidden: () -> ()

-- the searched card from MatchmakingController:GetState() (GamemodesModel.searching)
local function searchingNow(): (string?, string?)
	local matchmaking = env.Matchmaking()
	if matchmaking == nil or type(matchmaking.GetState) ~= "function" then
		return nil, nil
	end
	local ok, state = pcall(matchmaking.GetState, matchmaking)
	if not ok then
		warnOnce("GetState", "MatchmakingController:GetState failed: " .. tostring(state))
		return nil, nil
	end
	return Model.searching(state, env.ServerNow())
end

-- the SEARCHING chip on the screen (written only when it changes)
local function refreshSearching()
	if binder == nil then
		return
	end
	local queueId, text = searchingNow()
	if queueId == searchShown.QueueId and text == searchShown.Text then
		return
	end
	searchShown = { QueueId = queueId, Text = text }
	if queueId ~= nil then
		note("searching:" .. queueId)
	end
	call("SetSearching", queueId, text)
end

-- MatchmakingController.StateChanged -> the chip at once (its payload is ignored: GetState is read again)
local function connectMatchmaking()
	if matchmakingConnection ~= nil then
		return
	end
	local matchmaking = env.Matchmaking()
	local signal = if matchmaking ~= nil then matchmaking.StateChanged else nil
	if signal == nil then
		return
	end
	local ok, connection = pcall(function(): any
		return signal:Connect(function()
			GamemodesController:HandleMatchmaking()
		end)
	end)
	if ok and connection ~= nil then
		matchmakingConnection = connection
	else
		warnOnce("StateChanged", "cannot listen to MatchmakingController.StateChanged: " .. tostring(connection))
	end
end

local function disconnectMatchmaking()
	local connection = matchmakingConnection
	matchmakingConnection = nil
	if connection ~= nil then
		pcall(function()
			connection:Disconnect()
		end)
	end
end

local ACTIONS = {
	Queue = function(card: GuiButton, queueId: string)
		GamemodesController:Queue(queueId, card)
	end,
	Join = function(_card: GuiButton)
		GamemodesController:Join()
	end,
	Soon = function(button: GuiButton)
		GamemodesController:Soon(button)
	end,
	Back = function()
		GamemodesController:Back()
	end,
}

local function connectStep()
	if stepConnection ~= nil or Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	stepConnection = RunService.RenderStepped:Connect(function(dt: number)
		GamemodesController:Step(dt)
	end)
end

local function unbind()
	if binder ~= nil then
		call("Destroy")
	end
	binder = nil
	boundGui = nil
	shown = false
	waitingUntil = nil
	backAt = nil
	searchShown = { QueueId = nil, Text = nil }
	local connection = stepConnection
	if connection ~= nil then
		connection:Disconnect()
		stepConnection = nil
	end
end

local function bind(gui: ScreenGui?)
	if gui == nil or (gui == boundGui and binder ~= nil) then
		return
	end
	local Screen = binderModule()
	if Screen == nil or type(Screen.bind) ~= "function" then
		warnOnce("NoBinder", "GamemodesController.GamemodesScreen (the binder) is missing or broken: the screen stays inert")
		return
	end
	if binder ~= nil then
		unbind()
	end
	local ok, result = pcall(Screen.bind, gui, ACTIONS)
	if not ok or result == nil then
		warnOnce("Bind", "could not bind the Gamemodes screen: " .. tostring(result))
		return
	end
	binder = result
	boundGui = gui
	note("bound:" .. gui.Name)
	call("SetHeadshot", GamemodesController.headshotFor(env.UserId()))
	call("SetRotation", rotation, env.ServerNow())
	connectMatchmaking()
	refreshSearching()
	defaultRegistered = env.RegisterDefault(defaultSelection) == true
	askCountry()
	writeVersion()
	connectStep()
	if env.IsShown() then
		onShown()
	end
end

onShown = function()
	shown = true
	note("shown")
	if binder == nil then
		return
	end
	call("Reset")
	writeVersion()
	nextVersionAt = env.Clock() + GamemodesController.VersionTick
	backAt = nil
	connectMatchmaking()
	refreshSearching()
	nextSearchAt = env.Clock() + GamemodesController.SearchTick
	-- the entrance waits for the reveal (the open wipe's hole opens), the parts in their first pose meanwhile; at the
	-- latest EntranceTimeout s later
	call("Prepare")
	waitingUntil = env.Clock() + GamemodesController.EntranceTimeout
end

onHidden = function()
	shown = false
	waitingUntil = nil
	backAt = nil
	note("hidden")
	call("Reset")
end

------------------------------------------------------------------------------------------------
-- Rotation (Net RotationStateChanged) and the frame step
------------------------------------------------------------------------------------------------

function GamemodesController:HandleRotation(state: any)
	if type(state) ~= "table" then
		return
	end
	rotation = state
	rotations += 1
	call("SetRotation", state, env.ServerNow())
end

function GamemodesController:Step(dt: number, now: number?)
	if binder == nil or not shown then
		return
	end
	local t = if now ~= nil then now else env.Clock()
	local waiting = waitingUntil
	if waiting ~= nil and (env.Revealed() or t >= waiting) then
		waitingUntil = nil
		entrances += 1
		note("entrance")
		call("PlayEntrance")
	end
	call("Step", dt, env.ServerNow())
	if t >= nextVersionAt then
		nextVersionAt = t + GamemodesController.VersionTick
		writeVersion()
	end
	if t >= nextSearchAt then
		nextSearchAt = t + GamemodesController.SearchTick
		refreshSearching() -- the m:ss ticks
	end
	local pending = backAt
	if pending ~= nil and t >= pending then
		backAt = nil
		note("queue:back")
		GamemodesController:Back()
	end
end

-- MatchmakingController.StateChanged (specs call it directly): the SEARCHING chip follows the search at once.
function GamemodesController:HandleMatchmaking()
	refreshSearching()
end

------------------------------------------------------------------------------------------------
-- Studio: the mount (the Drafts template in PlayerGui before the screen is registered) and the DevBridge
------------------------------------------------------------------------------------------------

local function findTemplate(): ScreenGui?
	local instances = Keys.Instances :: any
	local roots = {
		ReplicatedStorage:FindFirstChild(instances.UiTemplates or "UITemplates"),
		StarterGui:FindFirstChild(instances.StarterUi or "UI"),
	}
	for _, root in roots do
		if root ~= nil then
			local drafts = root:FindFirstChild("Drafts")
			local found = (if drafts ~= nil then drafts:FindFirstChild(GamemodesController.TemplateName) else nil)
				or root:FindFirstChild(GamemodesController.ScreenName)
			if found ~= nil and found:IsA("ScreenGui") then
				return found
			end
		end
	end
	return nil
end

local function mountShow(m: Mount): boolean
	if m.Shown then
		return true
	end
	m.Shown = true
	m.Gui.Enabled = true
	onShown()
	return true
end

mountHide = function(m: Mount): boolean
	if not m.Shown then
		return false
	end
	m.Shown = false
	m.Gui.Enabled = false
	onHidden()
	return true
end

local function doMount(): (boolean, string)
	local registered = UiScreens:Get(GamemodesController.ScreenName)
	if registered ~= nil then
		bind(registered)
		return true, "Registered"
	end
	if mount ~= nil then
		return true, "Mounted"
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local template = findTemplate()
	if playerGui == nil or template == nil then
		return false, if template == nil then "NoTemplate" else "NoPlayerGui"
	end
	local ScreenCloner = require(script.Parent.UiScreens.ScreenCloner) :: any
	local order = 30
	pcall(function()
		local policy = UiScreens.Policy :: any
		order = if policy.Screens[GamemodesController.ScreenName] ~= nil
			then policy.displayOrder(GamemodesController.ScreenName)
			else policy.Layers.Menu.DisplayOrder + 8
	end)
	local gui = ScreenCloner.CloneScreen(template, nil, order) :: ScreenGui
	gui.Name = GamemodesController.ScreenName .. "Mount"
	gui.Parent = playerGui
	local attachment = (UiScreens.Scale :: any).Attach(gui)
	local unbindText = (UiScreens.BigText :: any).Bind(gui)
	UiScreens.Fx.BindAll(gui)
	mount = {
		Gui = gui,
		Shown = false,
		Unbind = function()
			pcall(function()
				attachment:Destroy()
			end)
			pcall(unbindText)
			gui:Destroy()
		end,
	}
	bind(gui)
	return true, "Mounted"
end

local function doUnmount()
	local m = mount
	if m == nil then
		return
	end
	if m.Shown then
		mountHide(m)
	end
	if boundGui == m.Gui then
		unbind()
	end
	mount = nil
	m.Unbind()
	bind(UiScreens:Get(GamemodesController.ScreenName))
end

local function findPath(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function installDevBridge()
	if not RunService:IsStudio() or not RunService:IsRunning() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Mount" then
			local ok, how = doMount()
			return { Ok = ok, How = how, State = GamemodesController:Inspect() }
		elseif command == "Unmount" then
			doUnmount()
		elseif command == "Open" then
			GamemodesController:Open()
		elseif command == "Back" then
			GamemodesController:Back()
		elseif command == "Press" then
			local name = if type(argument) == "table" then (argument.Name or argument.Path) else argument
			if type(name) ~= "string" then
				return { Ok = false, Reason = "NoName" }
			end
			if GamemodesController:Press(name) then
				return { Ok = true, State = GamemodesController:Inspect() }
			end
			local target = if boundGui ~= nil then findPath(boundGui, name) else nil
			if target == nil then
				return { Ok = false, Reason = "NotFound" }
			end
			return { Ok = UiScreens.Fx.Activate(target) }
		elseif command == "Queue" then
			if type(argument) ~= "string" then
				return { Ok = false, Reason = "NoQueueId" }
			end
			return { Ok = GamemodesController:Queue(argument), State = GamemodesController:Inspect() }
		elseif command == "Searching" then
			GamemodesController:HandleMatchmaking()
		elseif command == "Matchmaking" then
			if boundGui ~= nil then
				(boundGui :: ScreenGui):SetAttribute("Matchmaking", argument ~= false)
			end
		elseif command == "Rotation" then
			GamemodesController:HandleRotation(argument)
		elseif command == "Entrance" then
			if shown and binder ~= nil then
				onShown()
			end
		elseif command ~= "State" then
			error("GamemodesController DevBridge: unknown command " .. tostring(command), 0)
		end
		return GamemodesController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function GamemodesController:Init()
	if listening then
		return
	end
	listening = true
	-- the latest rotation state is kept even while the screen does not exist (it shows the moment it binds)
	local ok, connection = pcall(Net.Client.On, "RotationStateChanged", function(state: any)
		GamemodesController:HandleRotation(state)
	end)
	if ok then
		table.insert(connections, connection)
	else
		log:Warn("cannot listen to RotationStateChanged: %s", tostring(connection))
	end
end

function GamemodesController:Start()
	if started then
		return
	end
	started = true
	local name = GamemodesController.ScreenName
	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it; until the
	-- screen exists (the swap registers it) nothing below does anything. Deferred: binding requires modules lazily,
	-- and the Loader stops the whole boot if Start yields.
	task.defer(function()
		connectMatchmaking()
		if started and mount == nil then
			bind(UiScreens:Get(name))
		end
	end)
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name and mount == nil then
			bind(UiScreens:Get(name))
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		if mount == nil then
			bind(UiScreens:Get(name))
		end
	end))
	table.insert(connections, UiScreens.Shown:Connect(function(shownName: string)
		if shownName == name and mount == nil and binder ~= nil then
			onShown()
		end
	end))
	table.insert(connections, UiScreens.Hidden:Connect(function(hiddenName: string)
		if hiddenName == name and mount == nil and binder ~= nil then
			onHidden()
		end
	end))
	installDevBridge()
end

-- Studio / specs: the lobby flow opens the screen (LobbyController:OpenScreen("Gamemodes")); the mount shows itself.
function GamemodesController:Open(): boolean
	local m = mount
	if m ~= nil then
		return mountShow(m)
	end
	local controller = env.Lobby()
	if controller ~= nil and type(controller.OpenScreen) == "function" then
		local ok, result = pcall(controller.OpenScreen, controller, GamemodesController.FlowScreen)
		if ok then
			return result ~= false
		end
		warnOnce("OpenScreen", "LobbyController:OpenScreen failed: " .. tostring(result))
	end
	return false
end

-- Back: LobbyController:Back() when the lobby flow has it (it pops its stack and hides this screen), else the screen
-- just hides. (The Studio mount always just hides.)
function GamemodesController:Back(): boolean
	note("back")
	local controller = if mount == nil then env.Lobby() else nil
	if controller ~= nil and type(controller.Back) == "function" then
		local ok, result = pcall(controller.Back, controller)
		if ok then
			return result ~= false
		end
		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide()
end

-- A queue card: MatchmakingController:Join(queueId) (a different card while searching switches the search). When it
-- took the request the quick Back follows QueueBackDelay s later (the press splash reads first); a refused request
-- keeps the screen up. Without a MatchmakingController the card says "Soon!". true = the request went out.
function GamemodesController:Queue(queueId: string, card: GuiObject?): boolean
	queues += 1
	local matchmaking = env.Matchmaking()
	if matchmaking ~= nil and type(matchmaking.Join) == "function" then
		local ok, result = pcall(matchmaking.Join, matchmaking, queueId)
		if ok then
			note("queue:" .. queueId .. ":" .. tostring(result))
			refreshSearching()
			if result == false then
				return false
			end
			-- the quick Back only from the shown screen (a DevBridge queue from elsewhere leaves the lobby flow alone)
			backAt = if shown then env.Clock() + GamemodesController.QueueBackDelay else nil
			return true
		end
		warnOnce("Join", "MatchmakingController:Join failed: " .. tostring(result))
	end
	note("queue:none:" .. queueId)
	if card ~= nil then
		GamemodesController:Soon(card)
	end
	return false
end

-- Join (a Playable card; none in the matchmaking template): leaves a running search, then LobbyController:Spawn
-- ({ Direct = true }) presses the lobby's SPAWN as a deploy (the Equip frame first; between rounds it queues). Back to
-- the lobby when Spawn is missing or fails. true = SPAWN was pressed.
function GamemodesController:Join(): boolean
	local matchmaking = env.Matchmaking()
	if matchmaking ~= nil and type(matchmaking.Leave) == "function" and searchingNow() ~= nil then
		local ok, result = pcall(matchmaking.Leave, matchmaking)
		note("join:leave:" .. tostring(if ok then result else "failed"))
	end
	local controller = env.Lobby()
	if controller ~= nil and type(controller.Spawn) == "function" then
		local ok, result = pcall(controller.Spawn, controller, { Direct = true })
		if ok then
			note("join:" .. tostring(result))
			return result == true
		end
		warnOnce("Spawn", "LobbyController:Spawn failed: " .. tostring(result))
	end
	note("join:back")
	GamemodesController:Back()
	return false
end

-- A not-yet-playable card or an invite slot: SoonBubble's shake + "Soon!" ink bubble. true = shown.
function GamemodesController:Soon(button: GuiObject): boolean
	local soon = env.Soon()
	if soon ~= nil and type(soon.show) == "function" then
		local ok, result = pcall(soon.show, button)
		if ok then
			note("soon:" .. button.Name)
			return result ~= false
		end
		warnOnce("Soon", "SoonBubble.show failed: " .. tostring(result))
	end
	note("soon:none:" .. button.Name)
	return false
end

-- Specs / DevBridge: a press on a card, BackBtn or InviteN, the same as a click.
function GamemodesController:Press(name: string): boolean
	if binder == nil then
		return false
	end
	return call("Press", name) == true
end

function GamemodesController:GetBinder(): any
	return binder
end

function GamemodesController:Inspect(): { [string]: any }
	return {
		Screen = GamemodesController.ScreenName,
		Bound = binder ~= nil,
		Gui = if boundGui ~= nil then boundGui.Name else nil,
		Mounted = mount ~= nil,
		Shown = shown,
		WaitingForReveal = waitingUntil ~= nil,
		Entrances = entrances,
		Rotation = if type(rotation) == "table" then { Phase = rotation.Phase, MapId = rotation.MapId, ModeId = rotation.ModeId } else nil,
		Rotations = rotations,
		MatchmakingListening = matchmakingConnection ~= nil, -- (Inspect never requires MatchmakingController itself)
		Searching = { QueueId = searchShown.QueueId, Text = searchShown.Text },
		Queues = queues,
		BackPending = backAt ~= nil,
		Country = country,
		DefaultRegistered = defaultRegistered,
		Warnings = warnings,
		History = table.clone(history),
		Binder = if binder ~= nil then call("Inspect") else nil,
	}
end

-- Specs: swap parts of the environment (nil = the real one again).
function GamemodesController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: bind a screen directly (live, UiScreens' screen binds itself). nil = unbind.
function GamemodesController:Bind(gui: ScreenGui?)
	if gui == nil then
		unbind()
		return
	end
	bind(gui)
end

-- Specs: the screen came into view / went away (what UiScreens.Shown / Hidden do live).
function GamemodesController:SetShown(value: boolean)
	if binder == nil then
		shown = value
		return
	end
	if value then
		onShown()
	else
		onHidden()
	end
end

-- Specs: back to a fresh state (no binder, no rotation, the real environment).
function GamemodesController:Stop()
	unbind()
	disconnectMatchmaking()
	rotation = nil
	rotations = 0
	entrances = 0
	queues = 0
	nextSearchAt = 0
	warnings = 0
	table.clear(warned)
	table.clear(history)
	defaultRegistered = false
	envOverride = {}
	rebuildEnv()
end

return GamemodesController
