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
	(2026-10-29, Lobby Minimal, lm-gamemodes: reference/lobby_minimal/screens/gamemodes/NOTES.md G1-G18, contract
	reference/lobby_minimal/build/BUILD_CONTRACT.md, record reference/lobby_minimal/build/gamemodes/CHANGES.md)
	  * Dispatcher: when Shared.Config.MinimalStyle.isMinimal() (attribute LobbyStyle, "Current" = rollback) and the gui
	    has a `Minimal` frame (and no gui attribute Style = "Current"), the child GamemodesMinimal binds instead of
	    GamemodesScreen (it hides gui.Screen while bound). Same bind(gui, actions) API; actions gain Cancel.
	  * A binder with StayOpen (the minimal one) keeps the screen up after a Play (G4: no quick Back; the gui attribute
	    BackAfterQueue = true brings the 10-20 quick Back back) and gets the whole search: :SetMatchmaking(GetState(),
	    serverNow, { Off, Refused }) on StateChanged and the 4 Hz tick. Off = no MatchmakingController or the gui's
	    Matchmaking = false; Refused = a refused Join ("Couldn't start the search") or a search ended with a reason the
	    player needs (MatchmakingModel.reasonText), shown RefusedHold s.
	  * G5: while shown, a Found / Teleporting search closes the screen FoundHold (1.2) s later, so the teleport (the
	    banner, the lime wipe, the teleport screen) plays over the lobby as before and the return lands on the lobby.
	  * G7: :SetPreferred(the last card queued this session) before :Prepare (the binder picks searched > that > TDM);
	    G16: while shown, ContextActionService keys -> binder:Key: Enter = Play, C / ButtonX = Cancel search (sunk only
	    while a search can be cancelled), Q / E / ButtonL1 / ButtonR1 = section, Up / Down = rows (keyboard).
	  * :SetProfile(coins, gems, level) from LobbyController:GetData() (the currency chips, the Ranked lock line).
	  Public: + :Cancel() -> boolean.  Specs: env gains Profile() -> { Coins, Gems, Level }? and ReasonText(reason) -> string?
	Nothing yields in require, Init or Start.
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19; matchmaking build, mm-gm, 2026-10-20; Lobby Minimal,
	lm-gamemodes, 2026-10-29.
]]

local ContextActionService = game:GetService("ContextActionService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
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
	Profile: () -> { [string]: number }?, -- (2026-10-29) { Coins, Gems, Level } (LobbyController:GetData())
	ReasonText: (reason: string?) -> string?, -- (2026-10-29) a reason's line for the player; nil = silent (MatchmakingModel)
	Minimal: () -> boolean, -- (2026-10-29) MinimalStyle.isMinimal() (false when the module is missing)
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
-- (2026-10-29, Lobby Minimal) a StayOpen binder: Match found shows this long before the screen closes (G5), a refusal's
-- line this long (the banner's NoteHold); the key binds' action name
GamemodesController.FoundHold = (Model :: any).Minimal and (Model :: any).Minimal.FoundHold or 1.2
GamemodesController.RefusedHold = (Model :: any).Minimal and (Model :: any).Minimal.RefusedHold or 2.2
GamemodesController.KeyAction = "GamemodesMinimalKeys"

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
-- (2026-10-29, Lobby Minimal)
local lastQueued: string? = nil -- the card of the last search this session (G7)
local foundBackAt: number? = nil -- G5: the close after Match found, at this env.Clock() time
local foundSeen = false -- the current Found / Teleporting already scheduled its close
local refused: { Text: string, Until: number }? = nil
local refusalKey = "" -- the last ended search's reason that made a line (each shows once)
local keysBound = false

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
local lookAgainAt: { [string]: number } = {} -- (audit client_ui_lobby#43) a failed lookup's next try

local function lazy(key: string, find: () -> Instance?): any
	if looked[key] then
		return modules[key]
	end
	-- (2026-11-12, audit client_ui_lobby#43) only a success is cached: a module missing early (or failing to load) is
	-- looked for again 2 s later (one early failure used to turn queueing off until rejoin)
	if os.clock() < (lookAgainAt[key] or -math.huge) then
		return nil
	end
	local ok, module = pcall(find)
	if ok and module ~= nil and module:IsA("ModuleScript") then
		local loaded, result = pcall(require, module)
		if loaded then
			modules[key] = result
			looked[key] = true
			return result
		end
	end
	lookAgainAt[key] = os.clock() + 2
	return nil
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

local function minimalStyle(): any
	return lazy("MinimalStyle", function(): Instance?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		return if config ~= nil then config:FindFirstChild("MinimalStyle") else nil
	end)
end

local function matchmakingModel(): any
	return lazy("MatchmakingModel", function(): Instance?
		local controller = script.Parent:FindFirstChild("MatchmakingController")
		return if controller ~= nil then controller:FindFirstChild("MatchmakingModel") else nil
	end)
end

-- (2026-10-29, Lobby Minimal) the dispatcher: the minimal binder for a gui with a `Minimal` frame while the lobby style
-- is Minimal (no gui Style = "Current"), else today's binder. A minimal module that fails to load falls back to today's.
local useMinimal: (gui: ScreenGui) -> boolean

local function binderModule(gui: ScreenGui?): any
	-- (2026-11-17, Select A Mode build; reference/select_a_mode_plan/build/README.md) the Figma SELECT A MODE frame (gui
	-- Version = "SelectAMode") binds the child SelectAMode; a module that fails to load falls through to the binders below.
	-- The rollback is the template swap (rollback.lua), not this line
	if gui ~= nil and gui:GetAttribute("Version") == "SelectAMode" then
		local pick = lazy("SelectAMode", function(): Instance?
			return script:FindFirstChild("SelectAMode")
		end)
		if pick ~= nil then
			return pick
		end
	end
	-- (2026-11-13, Gamemode Selector build; reference/gamemode_selector/build/lead/CHANGES.md) the Figma GamemodeSelector
	-- (gui Version = "GamemodeSelector") binds the child GamemodesSelector; a selector module that fails to load falls
	-- through to the binders below. The rollback is the template swap (rollback.lua), not this line
	if gui ~= nil and gui:GetAttribute("Version") == "GamemodeSelector" then
		local selector = lazy("GamemodesSelector", function(): Instance?
			return script:FindFirstChild("GamemodesSelector")
		end)
		if selector ~= nil then
			return selector
		end
	end
	if gui ~= nil and useMinimal(gui) then
		local minimal = lazy("GamemodesMinimal", function(): Instance?
			return script:FindFirstChild("GamemodesMinimal")
		end)
		if minimal ~= nil then
			return minimal
		end
	end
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
	Profile = function(): { [string]: number }?
		local controller = lobbyController()
		if controller == nil or type(controller.GetData) ~= "function" then
			return nil
		end
		local ok, data = pcall(controller.GetData, controller)
		if not ok or type(data) ~= "table" then
			return nil
		end
		return { Coins = tonumber(data.Coins) or 0, Gems = tonumber(data.Gems) or 0, Level = tonumber(data.Level) or 1 }
	end,
	ReasonText = function(reason: string?): string?
		local model = matchmakingModel()
		if model == nil then
			return if reason == nil then "Couldn't start the search" else nil
		end
		local ok, text = pcall(function(): string?
			if reason ~= nil and type(model.isSilent) == "function" and model.isSilent(reason) then
				return nil
			end
			return model.reasonText(reason)
		end)
		return if ok then text else nil
	end,
	Minimal = function(): boolean
		local style = minimalStyle()
		if style == nil or type(style.isMinimal) ~= "function" then
			return false
		end
		local ok, on = pcall(style.isMinimal)
		return ok and on == true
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

useMinimal = function(gui: ScreenGui): boolean
	if gui:FindFirstChild("Minimal") == nil or gui:GetAttribute("Style") == "Current" then
		return false
	end
	return env.Minimal() == true
end

-- the bound binder keeps the screen up after a Play (G4) unless the gui asks for the 10-20 quick Back
local function stayOpen(): boolean
	return binder ~= nil and binder.StayOpen == true and not (boundGui ~= nil and boundGui:GetAttribute("BackAfterQueue") == true)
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
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the first two results without a table (the frame step calls
	-- this every frame): the same pcall, the same warning, the same result
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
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
	if type(binder.SetProfile) == "function" then
		local profile = env.Profile()
		if profile ~= nil then
			call("SetProfile", profile.Coins, profile.Gems, profile.Level)
		end
	end
end

local function defaultSelection(): GuiObject?
	if binder == nil then
		return nil
	end
	return call("GetDefault")
end

local onShown: () -> ()
local onHidden: () -> ()

-- MatchmakingController:GetState() (nil without the controller or when it fails)
local function stateNow(): any
	local matchmaking = env.Matchmaking()
	if matchmaking == nil or type(matchmaking.GetState) ~= "function" then
		return nil
	end
	local ok, state = pcall(matchmaking.GetState, matchmaking)
	if not ok then
		warnOnce("GetState", "MatchmakingController:GetState failed: " .. tostring(state))
		return nil
	end
	return state
end

-- the searched card from MatchmakingController:GetState() (GamemodesModel.searching)
local function searchingNow(): (string?, string?)
	local state = stateNow()
	if state == nil then
		return nil, nil
	end
	return Model.searching(state, env.ServerNow())
end

-- (2026-10-29, Lobby Minimal) the whole search for a StayOpen binder: the action area, the row's clock, Match found's
-- close (G5) and the refusal line
local function feedMinimal(state: any)
	if binder == nil or type(binder.SetMatchmaking) ~= "function" then
		return
	end
	local now = env.Clock()
	local s = if type(state) == "table" then state.State else nil
	-- a search that ended with a reason the player needs: its line (once per ended search)
	if (s == "Cancelled" or s == "Idle") and type(state.Reason) == "string" then
		local key = state.Reason .. "|" .. tostring(state.StartedAt)
		if key ~= refusalKey then
			refusalKey = key
			local text = env.ReasonText(state.Reason)
			if type(text) == "string" and text ~= "" then
				refused = { Text = text, Until = now + GamemodesController.RefusedHold }
				note("refused:" .. state.Reason)
			end
		end
	elseif s ~= nil and s ~= "Idle" and s ~= "Cancelled" then
		refused = nil -- a search runs: no stale line
	end
	if refused ~= nil and now >= refused.Until then
		refused = nil
	end
	-- G5: Found / Teleporting closes the shown screen FoundHold s later (once per found match)
	local found = s == "Found" or s == "Teleporting"
	if found and not foundSeen then
		foundSeen = true
		if shown and stayOpen() then
			foundBackAt = now + GamemodesController.FoundHold
			note("found:close")
		end
	elseif not found then
		foundSeen = false
	end
	local gui = boundGui
	local off = env.Matchmaking() == nil or (gui ~= nil and gui:GetAttribute("Matchmaking") == false)
	call("SetMatchmaking", state, env.ServerNow(), { Off = off, Refused = if refused ~= nil then refused.Text else nil })
end

-- the SEARCHING chip on the screen (written only when it changes)
local function refreshSearching()
	if binder == nil then
		return
	end
	if type(binder.SetMatchmaking) == "function" then
		feedMinimal(stateNow())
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
	Queue = function(card: GuiButton, queueId: string): boolean
		return GamemodesController:Queue(queueId, card)
	end,
	Cancel = function(): boolean
		return GamemodesController:Cancel()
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
	stepConnection = RunService.RenderStepped:Connect(PerfProbe.Wrap("GamemodesController", function(dt: number)
		GamemodesController:Step(dt)
	end))
end

-- (2026-10-29, Lobby Minimal, G16) keys while the screen is shown -> binder:Key (sunk only when the binder used them)
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Return] = "Play",
	[Enum.KeyCode.KeypadEnter] = "Play",
	[Enum.KeyCode.C] = "Cancel",
	[Enum.KeyCode.ButtonX] = "Cancel",
	[Enum.KeyCode.Q] = "Prev",
	[Enum.KeyCode.ButtonL1] = "Prev",
	[Enum.KeyCode.E] = "Next",
	[Enum.KeyCode.ButtonR1] = "Next",
	[Enum.KeyCode.Up] = "Up",
	[Enum.KeyCode.Down] = "Down",
}

local function unbindKeys()
	if not keysBound then
		return
	end
	keysBound = false
	pcall(function()
		ContextActionService:UnbindAction(GamemodesController.KeyAction)
	end)
end

local function bindKeys()
	if keysBound or binder == nil or type(binder.Key) ~= "function" then
		return
	end
	if Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	local codes = {}
	for code in KEYS do
		table.insert(codes, code)
	end
	local ok = pcall(function()
		ContextActionService:BindActionAtPriority(GamemodesController.KeyAction, function(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if inputState ~= Enum.UserInputState.Begin or not shown then
				return Enum.ContextActionResult.Pass
			end
			local name = KEYS[input.KeyCode]
			if name == nil then
				return Enum.ContextActionResult.Pass
			end
			return if call("Key", name) == true then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
		end, false, Enum.ContextActionPriority.High.Value, table.unpack(codes))
	end)
	keysBound = ok
end

local function unbind()
	unbindKeys()
	if binder ~= nil then
		call("Destroy")
	end
	binder = nil
	boundGui = nil
	shown = false
	waitingUntil = nil
	backAt = nil
	foundBackAt = nil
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
	local Screen = binderModule(gui)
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
	note("bound:" .. gui.Name .. (if result.Design ~= nil then ":" .. tostring(result.Design) else ""))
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
	if type(binder.SetPreferred) == "function" then
		call("SetPreferred", lastQueued) -- (G7: the default row is the searched mode, else this, else TDM)
	end
	call("Prepare")
	waitingUntil = env.Clock() + GamemodesController.EntranceTimeout
	foundBackAt = nil
	foundSeen = false
	if type(binder.SetMatchmaking) == "function" then
		feedMinimal(stateNow()) -- (a search already Found when the screen opens closes it FoundHold s later)
	end
	bindKeys()
end

onHidden = function()
	shown = false
	waitingUntil = nil
	backAt = nil
	foundBackAt = nil
	unbindKeys()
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
	local foundAt = foundBackAt
	if foundAt ~= nil and t >= foundAt then
		foundBackAt = nil
		note("found:back")
		-- (2026-11-13, Gamemode Selector) a binder with HandleBack plays its close first (M7 + the fly-in E7, G5) and goes
		-- Back itself; the others: Back now
		if not GamemodesController:HandleBack() then
			GamemodesController:Back()
		end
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

-- (2026-11-13, Gamemode Selector; reference/gamemode_selector/build/CONTRACT.md §6) B / Backspace (LobbyController's
-- Back asks first, GamemodesCall) and G5's found close: a binder with HandleBack plays its close (M7, E7) and calls
-- actions.Back itself at its lobby moment (true = handled); without one (Minimal, InkShot): false = Back now.
function GamemodesController:HandleBack(): boolean
	if binder == nil or not shown or type(binder.HandleBack) ~= "function" then
		return false
	end
	return call("HandleBack") == true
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
			if result == false then
				-- (2026-10-29) a StayOpen binder says why in place (the banner stays down under it)
				refused = { Text = env.ReasonText(nil) or "Couldn't start the search", Until = env.Clock() + GamemodesController.RefusedHold }
				refreshSearching()
				return false
			end
			refused = nil
			lastQueued = Model.cardForQueue and Model.cardForQueue(queueId) or lastQueued
			refreshSearching()
			-- the quick Back only from the shown screen (a DevBridge queue from elsewhere leaves the lobby flow alone);
			-- a StayOpen binder keeps the screen up and shows the search in place (G4)
			backAt = if shown and not stayOpen() then env.Clock() + GamemodesController.QueueBackDelay else nil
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

-- (2026-10-29, Lobby Minimal) the search block's Cancel (and C / ButtonX): MatchmakingController:Leave(). true = sent.
function GamemodesController:Cancel(): boolean
	local matchmaking = env.Matchmaking()
	if matchmaking == nil or type(matchmaking.Leave) ~= "function" then
		return false
	end
	local ok, result = pcall(matchmaking.Leave, matchmaking)
	note("cancel:" .. tostring(if ok then result else "failed"))
	if not ok then
		warnOnce("Leave", "MatchmakingController:Leave failed: " .. tostring(result))
		return false
	end
	refreshSearching()
	return result ~= false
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
		Design = if binder ~= nil then binder.Design else nil, -- (2026-10-29) "Minimal" | nil (today's binder)
		StayOpen = stayOpen(),
		FoundBackPending = foundBackAt ~= nil,
		Refused = if refused ~= nil then refused.Text else nil,
		LastQueued = lastQueued,
		KeysBound = keysBound,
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
	lastQueued = nil
	foundBackAt = nil
	foundSeen = false
	refused = nil
	refusalKey = ""
	envOverride = {}
	rebuildEnv()
end

return GamemodesController
