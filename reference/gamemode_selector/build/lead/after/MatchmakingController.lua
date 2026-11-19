--!strict
--[[
	MatchmakingController (2026-10-20, matchmaking build, banner session; reference/matchmaking/PLAN.md §2 / §4 / §7,
	code_map/BACKEND.md §E1, build/CONTRACT.md "Client APIs"; record build/banner/CHANGES.md) — the client half of a
	matchmaking search and its banner: the user's Figma "Matchmaking Banner" (1160:242 in LobbyHUDNew), live as
	StarterGui.UI.MatchmakingScreen (ScreenPolicy Toast -1 = DisplayOrder 54: over the menus and the Equip frame).

	  * A search: :Join(queueId) sends RequestJoinQueue { QueueId } (0.6 s client spacing; the remote allows 3 a
	    second), :Leave() / the ✖ send RequestLeaveQueue {}. QueueStatus / MatchFound (and Notify MatchTrip in Studio)
	    drive the pure MatchmakingModel; its view draws the banner through the child binder Banner (motion B1-B12 of
	    notes/mm-lobby.md): MATCHMAKING... with the clock from SearchStartedAt (server time), ADDING BOTS... (only with
	    QueueConfig.Matchmaking.CompetitiveFill = "BotsAfter"), MATCH FOUND! (lime, the ✖ dries: a formed match can't be
	    cancelled), TELEPORTING... 1.2 s later, CANCELLED / a short reason line in red. A Solo playlist shows SOLO ·
	    STARTING... and goes straight to TELEPORTING....
	  * The teleport: Client.UI.TeleportScreen.Prepare(hint) (the teleport session's module: the travel picture +
	    TeleportService:SetTeleportGui) when a search starts and again at MATCH FOUND! with the map, long before the
	    server's TeleportDelay of 3.0 s; 0.9 s after TELEPORTING... the lime SPAWN SplatWipe covers the screen, the
	    banner leaves and TeleportScreen.Show(hint) goes up under the cover (its DisplayOrder 69 is under the ink, 70),
	    and the hole opens on it 0.2 s later. QueueStatus Joining -> SetPhase("Joining"), Joining + Reason TeleportRetry
	    -> SetPhase("Retry"); Searching + Reason TeleportFailed -> SetPhase("Failed", { OnCovered }) (the teleport
	    screen's own lime wipe takes it away and opens on the lobby; OnCovered lands the banner under that cover,
	    searching again with its original time; FailLand s at the latest). TeleportScreen is required lazily through a pcall: without it the banner stays at TELEPORTING....
	  * Layout: the banner lands 0.17 s after a menu's quick Back (G5); while a menu (Menu / Popup / Results / Settings
	    layer, not the lobby) is up it docks at x0.8 at the top edge (B11). Gamepad: the ✖ is Up from the lobby's party
	    invite button (D18, no keycap); UiFx gives it the selection ring and a 44 px touch hit area on phones.
	  * Match servers (ReplicatedStorage ServerRole = "Match") have no queue: the controller stays inert there.
	  * Rollback: the template's gui attribute Enabled = false -> the banner never shows (searches still run).
	  * (2026-11-08, PartyUI round 2, D26; PLAN M17) "PARTY · N PLAYERS" under the bar while a party of 2+ searches (module
	    attribute PartyLine = false: no line): a runtime label inside the bar's Pose, so it rides the land, punch, dock and dry.
	Public (CONTRACT): :Join(queueId) -> boolean   :Leave() -> boolean   :GetState() -> { State, QueueId, StartedAt?,
	  Reason? }   .StateChanged: Signal<(state)> (fires with :GetState()'s table on every change). States: Idle,
	  Requesting, Searching, AddingBots, Starting, Found, Teleporting, Cancelled (MatchmakingModel).
	Specs: :UseEnv(partial?) :Bind(gui?) :Step(dt) :HandleStatus(p) :HandleMatchFound(p) :HandleNotify(p)
	  :GetBinder() :Inspect() :Stop().   Studio only: MatchmakingController.DevBridge (BindableFunction): "State",
	  "Join" <queueId>, "Leave", "Press" "CancelBtn", "Status" <QueueStatus>, "Found" <MatchFound>, "Notify" <payload>.
	Nothing yields in require, Init or Start. Owner: matchmaking build, banner session (mm-banner), 2026-10-20.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)

local UiScreens = require(script.Parent.UiScreens)

-- the pure model, through a pcall: a broken child leaves this controller inert, never the client boot
local modelOk, ModelOrError = pcall(require, script:FindFirstChild("MatchmakingModel") :: any)
local Model: any = if modelOk then ModelOrError else nil

export type Env = {
	Clock: () -> number, -- real seconds (motion, holds)
	ServerNow: () -> number, -- workspace:GetServerTimeNow() (the search clock)
	Fire: (name: string, payload: any) -> (), -- Net.Client.Fire
	Studio: () -> boolean,
	Role: () -> string?, -- ReplicatedStorage ServerRole ("Lobby" | "Match")
	Config: () -> any, -- QueueConfig
	Show: () -> boolean, -- the banner screen up (UiScreens:Show, no transition)
	Hide: () -> boolean,
	Menus: () -> boolean, -- a menu is up over the lobby (the dock)
	Teleport: () -> any, -- Client.UI.TeleportScreen (nil = not there)
	Wipe: (onCovered: () -> ()) -> any, -- plays the lime SplatWipe (a handle with :Release()), or nil (no wipe)
	Sound: (cue: string) -> (),
	Invite: () -> GuiObject?, -- the lobby's party invite button (gamepad: Up from it is the ✖)
	Party: () -> number, -- (2026-11-08, PartyUI round 2, D26) the players in your party (1 = no party)
	Under: (names: string) -> boolean, -- (2026-10-29, Lobby Minimal G6) one of these screens is up and shows the search
}

local MatchmakingController = {
	Name = "MatchmakingController",
	Dependencies = { "UiScreens" } :: { string },
	StateChanged = Signal.new(),
}

MatchmakingController.ScreenName = ((Keys.UiScreens :: any).MatchmakingScreen or "MatchmakingScreen") :: string
MatchmakingController.JoinSpacing = 0.6 -- s between two joins (Menus' JOIN_COOLDOWN; the remote allows 3 a second)
MatchmakingController.LandAfterMenu = 0.17 -- s after a menu's Back the banner lands (G5: after the lobby's quick pop)
MatchmakingController.TeleportToWipe = 0.9 -- s from TELEPORTING... to the lime wipe (notes: T + 2.1)
MatchmakingController.ReleaseHold = 0.2 -- s the wipe holds covered before the hole opens on the teleport screen
MatchmakingController.FailLand = 1.5 -- s: the latest the banner lands after a failed teleport (TeleportScreen's
-- SetPhase("Failed", { OnCovered }) lands it under its wipe's cover, sooner)
MatchmakingController.WipeTimeout = 3 -- s a wipe may take to cover before the swap happens anyway
-- (2026-10-29, Lobby Minimal G6; record reference/lobby_minimal/build/gamemodes/CHANGES.md) screens that show the search
-- themselves: while one of them is up AND its gui says so (attribute ShowsSearch, set by the minimal Gamemodes binder)
-- the banner stays down instead of docking (B11) and lands (B1, 0.17 s after its Back) when it hides. The banner gui's
-- attribute HideUnder overrides the list (comma-separated; "" = never: today's dock everywhere).
MatchmakingController.HideUnder = "GamemodesScreen"
-- (2026-11-08, PartyUI round 2, D26; PLAN M17) the party line's box inside the bar's Pose (fractions of it): under the
-- pill and the status, as in the plan's video; the old banner (the rollback) has its own
MatchmakingController.PartyLineBox = table.freeze({
	Bar = table.freeze({ X = 0.584, Y = 1.035, W = 0.62, H = 0.126 }), -- the Matching Bar (design 582 x 167)
	Banner = table.freeze({ X = 0.5, Y = 1.16, W = 0.62, H = 0.2 }), -- the old banner (design 596.55 x 102.27)
})
MatchmakingController.PartyLineFade = 0.15 -- s
MatchmakingController.PartyLineDelay = 0.36 -- s after the land (the bar's status arrives then)
MatchmakingController.PartyLineMinText = 14 -- pt: the line's box never gets shorter than this (PLAN §6, phones)

local log = Log.new("MatchmakingController")
local HISTORY = 40
local LIME = Color3.fromRGB(178, 240, 44)
local MENU_LAYERS = { Menu = true, Popup = true, Results = true, Settings = true }

local model: any = if Model ~= nil then Model.new() else nil
local binder: any = nil
local boundGui: ScreenGui? = nil
local screenUp = false
local landed = false -- the banner has landed for the current run (binder shown)
local landAt: number? = nil -- a land waiting for a menu's Back to finish
local lastJoinAt = -math.huge
local menuHiddenAt = -math.huge
local menusUp: { [string]: boolean } = {}
local hint: { [string]: any }? = nil
local prepared = false
local wipeAt: number? = nil -- the teleport wipe starts at this time
local wipe: { Handle: any, Kind: string, StartedAt: number, CoveredAt: number?, ReleaseAt: number? }? = nil
local teleportShown = false
local inviteLink: { Button: GuiObject, Up: GuiObject? }? = nil
local underHeld = false -- (2026-10-29, G6) the banner stepped aside for a screen that shows the search
local lastPublic: { State: any, QueueId: any, StartedAt: any, Reason: any }? = nil -- the last state published
local warned: { [string]: boolean } = {}
local warnings = 0
local history: { string } = {}
local connections: { any } = {}
local stepConnection: RBXScriptConnection? = nil
local listening = false
local started = false
local envOverride: { [string]: any } = {}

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

if Model == nil then
	warnOnce("Model", "MatchmakingModel failed to load: the matchmaking banner is off (" .. tostring(ModelOrError) .. ")")
end

------------------------------------------------------------------------------------------------
-- Lazy modules (each looked up and required once, through a pcall)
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
		else
			warnOnce("Require" .. key, key .. " failed to load: " .. tostring(result))
		end
	end
	return modules[key]
end

local function uiModule(name: string): any
	return lazy(name, function(): Instance?
		local ui = script.Parent.Parent:FindFirstChild("UI")
		return if ui ~= nil then ui:FindFirstChild(name) else nil
	end)
end

-- (2026-11-08, PartyUI round 2, D26) the players in your party (1 = no party): PartyController, looked up lazily and
-- feature-detected; no controller or its Enabled = false = 1 (no line)
local function partySize(): number
	local ok, size = pcall(function(): number
		local module = script.Parent:FindFirstChild("PartyController")
		if module == nil or not module:IsA("ModuleScript") or module:GetAttribute("Enabled") == false then
			return 1
		end
		local state = (require(module) :: any):GetState()
		return if type(state) == "table" and state.InParty == true and type(state.Count) == "number" then state.Count else 1
	end)
	return if ok and type(size) == "number" then size else 1
end

local function bannerModule(): any
	return lazy("Banner", function(): Instance?
		return script:FindFirstChild("Banner")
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

-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the lobby's party invite button, found once per lobby gui
-- (again when it is gone): Invite looked three levels down every frame of a search
local inviteFound: Instance? = nil
local inviteLobby: Instance? = nil

local DEFAULT_ENV: Env = {
	Clock = os.clock,
	ServerNow = serverNow,
	Fire = function(name: string, payload: any)
		Net.Client.Fire(name, payload)
	end,
	Studio = function(): boolean
		return RunService:IsStudio()
	end,
	Role = function(): string?
		local value = ReplicatedStorage:GetAttribute((Keys :: any).MatchmakingAttributes and (Keys :: any).MatchmakingAttributes.ServerRole or "ServerRole")
		return if type(value) == "string" then value else nil
	end,
	Config = function(): any
		return QueueConfig
	end,
	Show = function(): boolean
		return UiScreens:Show(MatchmakingController.ScreenName, { Transition = "None", Sound = false })
	end,
	Hide = function(): boolean
		return UiScreens:Hide(MatchmakingController.ScreenName, { Transition = "None", Sound = false })
	end,
	Menus = function(): boolean
		for name in menusUp do
			local gui = UiScreens:Get(name)
			-- (2026-11-13, Gamemode Selector E7) a screen playing its close under the landing bar (gui attribute Leaving =
			-- true, set by its binder) no longer counts as a menu up: the bar lands at rest, not docked
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("Leaving") ~= true then
				return true
			end
		end
		return false
	end,
	Teleport = function(): any
		return uiModule("TeleportScreen")
	end,
	Wipe = function(onCovered: () -> ()): any
		local SplatWipe = uiModule("SplatWipe")
		if SplatWipe == nil then
			return nil
		end
		local ok, handle = pcall(function(): any
			local screen = UiScreens:Get(Keys.UiScreens.InkSplatterScreen)
			if not SplatWipe.Supports(screen) or SplatWipe.IsPlaying() then
				return nil
			end
			-- (2026-11-06, user: speed up spawning into a match) SplatWipe.spawnSpeed(): reference/wipe_speed
			return SplatWipe.Play({ Color = LIME, Screen = screen, Speed = SplatWipe.spawnSpeed() })
		end)
		if not ok or handle == nil then
			return nil
		end
		handle.Covered:Connect(onCovered)
		return handle
	end,
	Sound = function(cue: string)
		pcall(UiScreens.Fx.PlaySound, cue)
	end,
	Under = function(names: string): boolean
		for name in string.gmatch(names, "[^,%s]+") do
			local gui = UiScreens:Get(name)
			-- (2026-11-13, Gamemode Selector E7) not while that screen plays its close (gui Leaving = true): the bar lands now
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("ShowsSearch") == true
				and gui:GetAttribute("Leaving") ~= true then
				return true
			end
		end
		return false
	end,
	Party = partySize, -- (2026-11-08, PartyUI round 2, D26)
	Invite = function(): GuiObject?
		local lobby = UiScreens:Get(Keys.UiScreens.LobbyScreen)
		if lobby == nil or not lobby.Enabled then
			return nil
		end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) kept while it stays (looked up again when it is gone)
		local invite = inviteFound
		if invite == nil or inviteLobby ~= lobby or invite.Parent == nil then
			local screen = lobby:FindFirstChild("Screen")
			local party = if screen ~= nil then screen:FindFirstChild("Party") else nil
			invite = if party ~= nil then party:FindFirstChild("InviteBtn") else nil
			inviteFound, inviteLobby = invite, lobby
		end
		return if invite ~= nil and invite:IsA("GuiObject") and invite.Visible then invite else nil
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

local function config(): any
	local ok, value = pcall(env.Config)
	return if ok and value ~= nil then value else QueueConfig
end

local function isMatchServer(): boolean
	local ok, role = pcall(env.Role)
	return ok and role == "Match"
end

------------------------------------------------------------------------------------------------
-- The binder (child Banner) through pcalls: one bad call never stops the controller
------------------------------------------------------------------------------------------------

local function call(method: string, ...: any): any
	local target = binder
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		warnOnce("Missing" .. method, "the banner binder has no :" .. method .. "()")
		return nil
	end
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the first two results without a table (a search's frame
	-- step makes seven calls): the same pcall, the same warning, the same result
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("Call" .. method, "banner:" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

local function teleportCall(method: string, ...: any): any
	local ok, module = pcall(env.Teleport)
	if not ok or module == nil then
		return nil
	end
	local fn = module[method]
	if type(fn) ~= "function" then
		warnOnce("Teleport" .. method, "Client.UI.TeleportScreen has no ." .. method .. "()")
		return nil
	end
	local result = table.pack(pcall(fn, ...))
	if not result[1] then
		warnOnce("TeleportCall" .. method, "TeleportScreen." .. method .. " failed: " .. tostring(result[2]))
		return nil
	end
	note("teleport:" .. method)
	return result[2]
end

local function hasTeleportScreen(): boolean
	local ok, module = pcall(env.Teleport)
	return ok and module ~= nil and type(module.Show) == "function"
end

local function bannerEnabled(): boolean
	local gui = boundGui
	return gui ~= nil and gui:GetAttribute("Enabled") ~= false
end

-- (2026-10-29, G6) a screen that shows the search itself is up: the banner stays down
local function hideUnderNow(): boolean
	local gui = boundGui
	local list = if gui ~= nil then gui:GetAttribute("HideUnder") else nil
	local names = if type(list) == "string" then list else MatchmakingController.HideUnder
	if names == "" then
		return false
	end
	local ok, under = pcall(env.Under, names)
	return ok and under == true
end

local function colorOf(name: string): Color3
	return Model.Colors[name] or Model.Colors.Grey
end

local function view(): any
	return Model.view(model, env.Clock(), env.ServerNow(), config())
end

local function showScreen()
	if screenUp then
		return
	end
	local ok, result = pcall(env.Show)
	screenUp = ok and result ~= false
	if not ok then
		warnOnce("Show", "could not show the banner screen: " .. tostring(result))
	end
end

local function hideScreen()
	if not screenUp then
		return
	end
	screenUp = false
	pcall(env.Hide)
end

local function unlinkInvite()
	local link = inviteLink
	if link == nil then
		return
	end
	inviteLink = nil
	pcall(function()
		local button = link.Button :: any
		if button.NextSelectionUp == (if binder ~= nil then call("GetCancel") else nil) then
			button.NextSelectionUp = link.Up
		end
	end)
end

------------------------------------------------------------------------------------------------
-- The party line (2026-11-08, PartyUI round 2, D26; PLAN M17): "PARTY · N PLAYERS" under the bar while a party of 2+ searches
------------------------------------------------------------------------------------------------

local partyLabel: TextLabel? = nil
local partyAlpha = 0
local partyDelay = 0 -- s until the line fades in (the bar lands first)
-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the line's box in its host (taken when the label is made) and
-- the values written last (this controller is the only writer of its runtime label)
local partyBox: any = nil
local partyDrawn: { [string]: any } = {}

local function removePartyLine()
	if partyLabel ~= nil then
		partyLabel:Destroy()
	end
	partyLabel = nil
	partyAlpha = 0
	partyDelay = 0
end

-- the bound template's Pose (the Matching Bar's, or the old banner's) and the line's box in it
local function partyHost(): (GuiObject?, any)
	local screen = if boundGui ~= nil then boundGui:FindFirstChild("Screen") else nil
	if screen == nil then
		return nil, nil
	end
	for name, box in MatchmakingController.PartyLineBox do
		local section = screen:FindFirstChild(name)
		local pose = if section ~= nil then section:FindFirstChild("Pose") else nil
		if pose ~= nil and pose:IsA("GuiObject") then
			return pose, box
		end
	end
	return nil, nil
end

local function ensurePartyLabel(): TextLabel?
	if partyLabel ~= nil and partyLabel.Parent ~= nil then
		return partyLabel
	end
	partyLabel = nil
	local pose, box = partyHost()
	if pose == nil then
		return nil
	end
	local label = Instance.new("TextLabel")
	label.Name = "PartyLine"
	label.Archivable = false
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(box.X, box.Y)
	label.Size = UDim2.fromScale(box.W, box.H)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Active = false
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = Color3.fromRGB(10, 7, 18)
	label.TextScaled = true
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.ZIndex = 8
	label.Visible = false
	label:SetAttribute("LobbyRuntime", true)
	label.Parent = pose
	partyLabel = label
	partyBox = box -- (2026-11-13, round 4 perf, audit client_ui_lobby#31) its host's box; a new label is written in full
	table.clear(partyDrawn)
	return label
end

-- every frame while a bar is up: the words, the fade (white 85 %, a soft dark edge), the phone floor
local function stepPartyLine(dt: number, state: string?)
	local text: string? = nil
	if state ~= nil and script:GetAttribute("PartyLine") ~= false then
		local ok, size = pcall(env.Party)
		text = Model.partyLine(state, if ok then size else nil)
	end
	local label = if text ~= nil then ensurePartyLabel() else partyLabel
	if label == nil then
		return
	end
	if partyDelay > 0 then
		partyDelay = math.max(partyDelay - dt, 0)
	end
	local target = if text ~= nil and partyDelay <= 0 then 1 else 0
	local fade = math.max(MatchmakingController.PartyLineFade, 1e-3)
	partyAlpha = math.clamp(partyAlpha + math.clamp(target - partyAlpha, -dt / fade, dt / fade), 0, 1)
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) each write only on change, with the box the label was made
	-- in (its host was looked up again every frame)
	if text ~= nil and text ~= partyDrawn.Text then
		partyDrawn.Text = text
		label.Text = text
	end
	local box = partyBox
	local section = if label.Parent ~= nil then label.Parent.Parent else nil
	local height = if section ~= nil and section:IsA("GuiObject") then section.AbsoluteSize.Y else 0
	if box ~= nil and height > 0 then
		local h = math.max(box.H, MatchmakingController.PartyLineMinText / height)
		if h ~= partyDrawn.H then
			partyDrawn.H = h
			label.Size = UDim2.fromScale(box.W, h)
		end
	end
	if partyAlpha ~= partyDrawn.Alpha then
		partyDrawn.Alpha = partyAlpha
		label.Visible = partyAlpha > 0
		label.TextTransparency = 1 - partyAlpha * 0.85
		label.TextStrokeTransparency = 1 - partyAlpha * 0.55
	end
end

-- the banner leaves at once (no dry): the screen hides, the binder resets
local function clearBanner()
	landAt = nil
	underHeld = false
	landed = false
	unlinkInvite()
	removePartyLine() -- (D26)
	call("Reset")
	hideScreen()
end

-- B1: the banner lands with the model's view (the screen goes up first)
local function land()
	landAt = nil
	partyAlpha = 0 -- (D26) the party line waits for the bar, on every land
	partyDelay = MatchmakingController.PartyLineDelay
	if binder == nil or not bannerEnabled() then
		return
	end
	if hideUnderNow() then
		-- (G6) a screen that shows the search is up: land when it hides
		underHeld = true
		note("land:under")
		return
	end
	local v = view()
	showScreen()
	call("Land", v.Mode, v.Status, colorOf(v.Color), v.Seconds)
	if not v.CanCancel then
		call("HideCancel")
	end
	if model.State == "Cancelled" then
		-- a refusal / an ended search with nothing up before: the reason line shows, then the banner dries
		call("Dry", if model.Note ~= nil then Model.NoteHold else Model.CancelHold)
	end
	landed = true
	note("land:" .. v.Mode .. ":" .. v.Status)
end

local function ensureLanded()
	if not landed then
		land()
	end
end

-- the banner lands now, or 0.17 s after a menu's Back (the lobby's quick pop first)
local function scheduleLand(now: number)
	local at = math.max(now, menuHiddenAt + MatchmakingController.LandAfterMenu)
	if at <= now then
		land()
	else
		landAt = at
	end
end

local function buildHint(now: number): { [string]: any }
	local found = (model.Found or {}) :: any
	return {
		Kind = "Match",
		MatchId = found.MatchId,
		QueueId = found.QueueId or model.QueueId,
		ModeId = found.ModeId,
		MapId = found.MapId,
		TeamSize = found.TeamSize,
		Solo = model.Solo,
		JoinInProgress = found.JoinInProgress,
		SentAt = env.ServerNow(),
	}
end

local function teleports(): boolean
	local found = model.Found
	return found == nil or found.Teleporting ~= false
end

local function prepareTeleport(now: number)
	if prepared or model.Found == nil or not teleports() then
		return
	end
	prepared = true
	hint = buildHint(now)
	teleportCall("Prepare", hint)
end

-- (2026-11-12, audit client_ui_lobby#9) a wipe record dropped before its time still opens (its cover never stays up)
local function releaseWipe()
	local current = wipe
	wipe = nil
	local handle = if current ~= nil then current.Handle else nil
	if handle ~= nil then
		pcall(function()
			handle:Release()
		end)
	end
end

-- under the wipe's cover: the banner leaves, then the teleport screen goes up (TeleportScreen.Show hides every screen
-- still shown and brings them back later: the banner is gone first, so it isn't one of them); the hole opens
-- ReleaseHold s later
local function swap(current: any, now: number)
	if wipe ~= current or current.CoveredAt ~= nil then
		return
	end
	-- (2026-11-12, audit client_ui_lobby#9) the match went away while the wipe closed (a failed teleport, the server's
	-- Idle): no teleport screen over a search; the wipe just opens again
	local state = model.State
	if state ~= "Found" and state ~= "Teleporting" and state ~= "Starting" then
		releaseWipe()
		return
	end
	current.CoveredAt = now
	current.ReleaseAt = now + MatchmakingController.ReleaseHold
	clearBanner()
	teleportCall("Show", hint)
	teleportShown = true
end

local function startWipe(kind: string, now: number)
	if wipe ~= nil then
		return
	end
	local current: any = { Kind = kind, StartedAt = now, CoveredAt = nil, ReleaseAt = nil, Handle = nil }
	wipe = current
	note("wipe:" .. kind)
	local ok, handle = pcall(env.Wipe, function()
		swap(current, env.Clock())
	end)
	current.Handle = if ok then handle else nil
	if current.Handle == nil then
		swap(current, now) -- no wipe (no ink screen, another transition playing): the swap happens at once
	end
end

local function stepWipe(now: number)
	local current = wipe
	if current == nil then
		return
	end
	if current.CoveredAt == nil and now - current.StartedAt >= MatchmakingController.WipeTimeout then
		swap(current, now) -- the wipe never covered (another transition took the screen): swap anyway
	end
	if current.ReleaseAt ~= nil and now >= current.ReleaseAt then
		local handle = current.Handle
		if handle ~= nil then
			pcall(function()
				handle:Release()
			end)
		end
		if wipe == current then
			wipe = nil
		end
	end
end

------------------------------------------------------------------------------------------------
-- Model outcomes -> the banner
------------------------------------------------------------------------------------------------

local function apply(out: any, now: number)
	if out == nil or Model == nil then
		return
	end
	local kind = out.Kind
	note(kind .. (if out.QueueId ~= nil then ":" .. tostring(out.QueueId) else "") .. (if out.Reason ~= nil then ":" .. tostring(out.Reason) else ""))
	if kind == "Requested" then
		return
	elseif kind == "Started" then
		wipeAt = nil
		prepared = false
		hint = { Kind = "Match", QueueId = model.QueueId, Solo = model.Solo, SentAt = env.ServerNow() }
		if landed then
			land() -- a fresh search on a banner still drying: land again (B5)
		else
			scheduleLand(now)
		end
		teleportCall("Prepare", hint) -- (TeleportScreen: at the search start, and again at MATCH FOUND! with the map)
	elseif kind == "Switched" then
		ensureLanded()
		call("ShowCancel")
		call("SetMode", view().Mode)
	elseif kind == "Refused" then
		if out.Land then
			scheduleLand(now) -- nothing else was up: the banner lands with the reason (red) and dries (land())
		end
	elseif kind == "Cancelled" then
		if landed then
			call("Cancel")
		else
			clearBanner()
		end
	elseif kind == "Ended" then
		if landed then
			call("HideCancel")
			call("Dry", if model.Note ~= nil then Model.NoteHold else Model.CancelHold)
		else
			scheduleLand(now) -- the line shows, then the banner dries (land())
		end
	elseif kind == "AddingBots" then
		ensureLanded()
	elseif kind == "Found" then
		ensureLanded()
		if not model.Solo then
			call("Found")
			pcall(env.Sound, "UiConfirm")
		end
		prepareTeleport(now)
		if model.Teleport == "Joining" or model.Teleport == "Retry" then
			wipeAt = now -- the teleport already started: no time to wait
		end
	elseif kind == "Teleporting" then
		ensureLanded()
		call("HideCancel")
		prepareTeleport(now)
		if teleports() and hasTeleportScreen() then
			wipeAt = now + MatchmakingController.TeleportToWipe
		end
	elseif kind == "Joining" or kind == "Retry" then
		prepareTeleport(now)
		teleportCall("SetPhase", kind)
		if wipe == nil and not teleportShown and teleports() and hasTeleportScreen() then
			wipeAt = math.min(wipeAt or now, now)
		end
	elseif kind == "TeleportFailed" then
		wipeAt = nil
		prepared = false
		if teleportShown then
			-- the teleport screen's own lime wipe takes it away and opens on the lobby; the banner lands under that cover
			-- (its OnCovered: right after its screen is gone and the screens it hid are back; at once without a wipe)
			teleportShown = false
			releaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens
			clearBanner()
			landAt = now + MatchmakingController.FailLand -- (the latest, for a TeleportScreen without OnCovered)
			teleportCall("SetPhase", "Failed", {
				OnCovered = function()
					landAt = nil
					if not landed and Model.view(model, env.Clock(), env.ServerNow(), config()).Visible then
						land()
					end
				end,
			})
		else
			releaseWipe() -- (audit client_ui_lobby#9) a lime wipe still closing opens again (no teleport screen)
			if landed then
				call("ShowCancel")
			else
				scheduleLand(now)
			end
		end
	elseif kind == "Done" then
		wipeAt = nil
		if landed and not teleportShown then
			call("HideCancel")
			call("Dry", 0)
		elseif not teleportShown then
			clearBanner()
		end
		-- (2026-11-12, audit client_ui_lobby#8) the run is over: the next search prepares and wipes again. A given-up
		-- teleport (a reason) also takes the teleport screen down through its own wipe; a match that goes on (no reason:
		-- the Studio trip, the teleport itself) keeps it for its arrival.
		prepared = false
		local current = wipe
		if current ~= nil and current.CoveredAt == nil then
			releaseWipe()
		end
		if teleportShown then
			teleportShown = false
			if out.Reason ~= nil then
				teleportCall("SetPhase", "Failed", {})
			end
		end
	elseif kind == "TimedOut" then
		-- (2026-11-12, audit client_ui_lobby#7) no word from the server in TELEPORTING...: the teleport screen and the
		-- banner go; the player can search again
		wipeAt = nil
		prepared = false
		releaseWipe()
		if teleportShown then
			teleportShown = false
			teleportCall("SetPhase", "Failed", {})
		end
		clearBanner()
	elseif kind == "LeaveAgain" then
		-- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed (no Idle): sent once more
		local ok, problem = pcall(env.Fire, "RequestLeaveQueue", {})
		if not ok then
			warnOnce("FireLeave", "RequestLeaveQueue failed: " .. tostring(problem))
		end
	elseif kind == "Gone" then
		clearBanner()
	end
end

local function publish()
	if Model == nil then
		return
	end
	-- (2026-11-12, audit client_ui_lobby#29) field by field: no table or string built per frame while nothing changed
	-- (the step runs for the whole session, match servers too)
	local last = lastPublic
	if last ~= nil and last.State == model.State and last.QueueId == model.QueueId and last.StartedAt == model.StartedAt
		and last.Reason == model.Reason then
		return
	end
	lastPublic = { State = model.State, QueueId = model.QueueId, StartedAt = model.StartedAt, Reason = model.Reason }
	MatchmakingController.StateChanged:Fire(Model.public(model))
end

------------------------------------------------------------------------------------------------
-- Gamepad: Up from the lobby's party invite button is the ✖ while the banner can cancel (D18)
------------------------------------------------------------------------------------------------

local function stepLink(canCancel: boolean)
	local cancel: GuiObject? = if binder ~= nil then call("GetCancel") else nil
	if not canCancel or cancel == nil or not cancel.Visible then
		unlinkInvite()
		return
	end
	local ok, invite = pcall(env.Invite)
	if not ok or invite == nil then
		unlinkInvite()
		return
	end
	local link = inviteLink
	if link ~= nil and link.Button ~= invite then
		unlinkInvite()
		link = nil
	end
	local button = invite :: any
	if link == nil then
		inviteLink = { Button = invite, Up = button.NextSelectionUp }
	end
	if button.NextSelectionUp ~= cancel then
		button.NextSelectionUp = cancel
	end
	if (cancel :: any).NextSelectionDown ~= invite then
		(cancel :: any).NextSelectionDown = invite
	end
end

------------------------------------------------------------------------------------------------
-- The frame step
------------------------------------------------------------------------------------------------

function MatchmakingController:Step(dt: number)
	if Model == nil then
		return
	end
	local now = env.Clock()
	local serverTime = env.ServerNow()
	apply(Model.step(model, now, serverTime, config()), now)
	if model.State == "Idle" and not landed and landAt == nil and wipe == nil and wipeAt == nil then
		publish()
		return
	end
	if landAt ~= nil and now >= landAt then
		land()
	end
	if binder ~= nil and bannerEnabled() then
		local under = hideUnderNow()
		if under and landed and wipe == nil then
			-- (G6) a screen that shows the search opened over the banner: it steps aside (no dry) until that screen hides
			landed = false
			landAt = nil
			unlinkInvite()
			call("Reset")
			hideScreen()
			underHeld = true
			note("under")
		elseif not under and underHeld then
			underHeld = false
			if view().Visible then
				scheduleLand(now) -- (0.17 s after that screen's Back, G5)
			end
		end
	end
	if wipeAt ~= nil and now >= wipeAt then
		wipeAt = nil
		startWipe("Teleport", now)
	end
	stepWipe(now)
	if binder ~= nil then
		if landed and model.State ~= "Idle" and model.State ~= "Requesting" then
			-- (Idle: the banner is drying after the match started; Requesting: a new search on a drying banner)
			local v = view()
			call("SetStatus", v.Status, colorOf(v.Color))
			call("SetTimer", v.Seconds, v.Frozen)
			call("SetMode", v.Mode)
			local ok, menus = pcall(env.Menus)
			call("SetDock", ok and menus == true)
			stepLink(v.CanCancel)
		end
		stepPartyLine(dt, if landed then model.State else nil) -- (2026-11-08, PartyUI round 2, D26)
		call("Step", dt)
		if landed and call("IsGone") == true then
			landed = false
			unlinkInvite()
			hideScreen()
		end
	end
	publish()
end

------------------------------------------------------------------------------------------------
-- Network
------------------------------------------------------------------------------------------------

function MatchmakingController:HandleStatus(payload: any)
	if Model == nil or isMatchServer() then
		return
	end
	local now = env.Clock()
	apply(Model.status(model, payload, now, env.ServerNow(), config()), now)
	publish()
end

function MatchmakingController:HandleMatchFound(payload: any)
	if Model == nil or isMatchServer() then
		return
	end
	local now = env.Clock()
	local out = Model.matchFound(model, payload, now, env.ServerNow(), config())
	apply(out, now)
	if out == nil then
		prepareTeleport(now) -- QueueStatus Found came first: the payload is here now
	end
	publish()
end

-- Notify { Kind = "MatchTrip", Data = { Phase = "Arrive" | "Return" } } (the Studio trip, CONTRACT): on arrival the
-- banner is gone (the teleport session's arrival screen owns the view).
function MatchmakingController:HandleNotify(payload: any)
	if Model == nil or type(payload) ~= "table" or payload.Kind ~= "MatchTrip" then
		return
	end
	local data = if type(payload.Data) == "table" then payload.Data else {}
	note("trip:" .. tostring(data.Phase))
	if data.Phase == "Arrive" then
		Model.reset(model, env.Clock())
		wipeAt = nil
		releaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens
		prepared = false
		teleportShown = false
		clearBanner()
		publish()
	end
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACT "Client APIs")
------------------------------------------------------------------------------------------------

-- A search for `queueId` (a Gamemodes card, the DevBridge). true = sent (or that search is already running).
function MatchmakingController:Join(queueId: string): boolean
	if Model == nil or type(queueId) ~= "string" or queueId == "" then
		return false
	end
	if isMatchServer() then
		note("join:refused:MatchServer")
		return false
	end
	if not Model.canQueue(queueId, env.Studio(), config()) then
		warnOnce("Queue" .. queueId, "Join: " .. queueId .. " is not a queueable playlist here")
		note("join:refused:" .. queueId)
		-- the banner says why (NOT AVAILABLE) when nothing else is on it
		local now = env.Clock()
		apply(Model.refuseLocal(model, queueId, "PlaylistUnavailable", now), now)
		publish()
		return false
	end
	local now = env.Clock()
	if now - lastJoinAt < MatchmakingController.JoinSpacing then
		note("join:spaced")
		return false
	end
	local out = Model.join(model, queueId, now, config())
	if out == nil then
		return true -- already searching it
	end
	if out.Kind == "Refused" then
		note("join:refused:" .. tostring(out.Reason))
		return false
	end
	lastJoinAt = now
	local ok, problem = pcall(env.Fire, "RequestJoinQueue", { QueueId = queueId })
	if not ok then
		warnOnce("FireJoin", "RequestJoinQueue failed: " .. tostring(problem))
	end
	apply(out, now)
	publish()
	return ok
end

-- Cancels the search (the ✖ does the same). true = there was one to cancel.
function MatchmakingController:Leave(): boolean
	if Model == nil then
		return false
	end
	local now = env.Clock()
	local out = Model.leave(model, now, env.ServerNow())
	if out == nil then
		return false
	end
	local ok, problem = pcall(env.Fire, "RequestLeaveQueue", {})
	if not ok then
		warnOnce("FireLeave", "RequestLeaveQueue failed: " .. tostring(problem))
	end
	apply(out, now)
	pcall(env.Sound, "UiBack")
	publish()
	return true
end

function MatchmakingController:GetState(): { [string]: any }
	if Model == nil then
		return { State = "Idle" }
	end
	return Model.public(model)
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local ACTIONS = {
	Cancel = function()
		MatchmakingController:Leave()
	end,
}

local function connectStep()
	if stepConnection ~= nil or Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	stepConnection = RunService.RenderStepped:Connect(PerfProbe.Wrap("MatchmakingController", function(dt: number)
		MatchmakingController:Step(dt)
	end))
end

local function unbind()
	if binder ~= nil then
		unlinkInvite()
		call("Destroy")
	end
	binder = nil
	boundGui = nil
	landed = false
	landAt = nil
	screenUp = false
	removePartyLine() -- (D26)
end

local function bind(gui: ScreenGui?)
	if gui == nil or (gui == boundGui and binder ~= nil) then
		return
	end
	local Banner = bannerModule()
	if Banner == nil or type(Banner.bind) ~= "function" then
		warnOnce("NoBinder", "MatchmakingController.Banner (the binder) is missing or broken: the banner stays off")
		return
	end
	if binder ~= nil then
		unbind()
	end
	local ok, result = pcall(Banner.bind, gui, ACTIONS)
	if not ok or result == nil then
		warnOnce("Bind", "could not bind the matchmaking banner: " .. tostring(result))
		return
	end
	binder = result
	boundGui = gui
	note("bound:" .. gui.Name)
	-- a search already running when the screen binds (a late bind): land it now
	if Model ~= nil then
		local v = view()
		if v.Visible and model.State ~= "Cancelled" then
			land()
		end
	end
end

local function menuScreen(name: string): boolean
	if name == MatchmakingController.ScreenName or name == Keys.UiScreens.LobbyScreen then
		return false
	end
	local ok, rule = pcall(UiScreens.Policy.rule, name)
	return ok and rule ~= nil and MENU_LAYERS[rule.Layer] == true
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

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
		if command == "Join" then
			return { Ok = MatchmakingController:Join(argument), State = MatchmakingController:Inspect() }
		elseif command == "Leave" then
			return { Ok = MatchmakingController:Leave(), State = MatchmakingController:Inspect() }
		elseif command == "Press" then
			local pressed = binder ~= nil and call("Press", if type(argument) == "string" then argument else "CancelBtn") == true
			return { Ok = pressed, State = MatchmakingController:Inspect() }
		elseif command == "Status" then
			MatchmakingController:HandleStatus(argument)
		elseif command == "Found" then
			MatchmakingController:HandleMatchFound(argument)
		elseif command == "Notify" then
			MatchmakingController:HandleNotify(argument)
		elseif command ~= "State" then
			error("MatchmakingController DevBridge: unknown command " .. tostring(command), 0)
		end
		return MatchmakingController:Inspect()
	end
	bindable.Parent = script
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MatchmakingController:Init()
	if listening then
		return
	end
	listening = true
	for name, handler in {
		QueueStatus = function(payload: any)
			MatchmakingController:HandleStatus(payload)
		end,
		MatchFound = function(payload: any)
			MatchmakingController:HandleMatchFound(payload)
		end,
		Notify = function(payload: any)
			MatchmakingController:HandleNotify(payload)
		end,
	} :: { [string]: (any) -> () } do
		local ok, connection = pcall(Net.Client.On, name, handler)
		if ok then
			table.insert(connections, connection)
		else
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
end

function MatchmakingController:Start()
	if started then
		return
	end
	started = true
	local name = MatchmakingController.ScreenName
	-- bound when UiScreens binds the screen (after boot); deferred: binding requires modules lazily, and the Loader
	-- stops the whole boot if Start yields
	task.defer(function()
		if started then
			bind(UiScreens:Get(name))
		end
	end)
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name then
			bind(UiScreens:Get(name))
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		bind(UiScreens:Get(name))
	end))
	table.insert(connections, UiScreens.Shown:Connect(function(shownName: string)
		if menuScreen(shownName) then
			menusUp[shownName] = true
		end
	end))
	table.insert(connections, UiScreens.Hidden:Connect(function(hiddenName: string)
		if menuScreen(hiddenName) then
			menusUp[hiddenName] = nil
			menuHiddenAt = env.Clock()
		elseif hiddenName == name then
			screenUp = false
		end
	end))
	connectStep()
	installDevBridge()
end

------------------------------------------------------------------------------------------------
-- Specs / inspection
------------------------------------------------------------------------------------------------

function MatchmakingController:GetBinder(): any
	return binder
end

function MatchmakingController:Inspect(): { [string]: any }
	local current = wipe
	return {
		Screen = MatchmakingController.ScreenName,
		Bound = binder ~= nil,
		Gui = if boundGui ~= nil then boundGui.Name else nil,
		Enabled = bannerEnabled(),
		ScreenUp = screenUp,
		Landed = landed,
		LandPending = landAt ~= nil,
		UnderHeld = underHeld, -- (2026-10-29, G6) stepped aside for a screen that shows the search
		State = if Model ~= nil then Model.public(model) else nil,
		View = if Model ~= nil then view() else nil,
		Prepared = prepared,
		Hint = hint,
		TeleportShown = teleportShown,
		WipeAt = wipeAt,
		Wipe = if current ~= nil then { Kind = current.Kind, Covered = current.CoveredAt ~= nil } else nil,
		InviteLinked = inviteLink ~= nil,
		PartyLine = if partyLabel ~= nil and partyLabel.Visible then partyLabel.Text else nil, -- (D26)
		PartyLineAlpha = partyAlpha,
		MatchServer = isMatchServer(),
		Warnings = warnings,
		History = table.clone(history),
		Banner = if binder ~= nil then call("Inspect") else nil,
	}
end

-- Specs: swap parts of the environment (nil = the real one again).
function MatchmakingController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: bind a screen directly (live, UiScreens' screen binds itself). nil = unbind.
function MatchmakingController:Bind(gui: ScreenGui?)
	if gui == nil then
		unbind()
		return
	end
	bind(gui)
end

-- Specs: back to a fresh state (no binder, no search, the real environment).
function MatchmakingController:Stop()
	unbind()
	if Model ~= nil then
		model = Model.new()
	end
	hint = nil
	prepared = false
	wipeAt = nil
	wipe = nil
	teleportShown = false
	underHeld = false
	lastJoinAt = -math.huge
	menuHiddenAt = -math.huge
	table.clear(menusUp)
	lastPublic = nil
	warnings = 0
	table.clear(warned)
	table.clear(history)
	envOverride = {}
	rebuildEnv()
end

return MatchmakingController
