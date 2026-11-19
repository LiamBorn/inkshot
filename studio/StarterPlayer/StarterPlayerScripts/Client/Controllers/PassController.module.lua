--!strict
--[[
	PassController — the lobby's Pass screen (LobbyHUDNew build, Pass session, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §3, PLAN.md §2 / D2). Until a Season Pass is designed, the lobby's Pass
	button opens THIS WEEK'S QUESTS: the screen (StarterGui.UI.PassScreen, built by
	reference/pass_quests/build/template_v2.lua, gui attribute Version = "QuestsPass") holds a scaled-up clone of the
	TAB board's Quests panel, filled here by the quests build's own panel code (QuestController.QuestPanel, unchanged)
	from QuestController's data.

	  * Opening: LobbyController:OpenScreen("Pass") (LobbyFlow shows the screen with UiScreens:Show and the menu-open
	    splat wipe). This controller never shows its own screen (only the Studio mount below).
	  * Screen: UiScreens' "PassScreen" (Keys.UiScreens names it once registered), bound when UiScreens binds it (at
	    Start or later: UiScreens.Bound / Ready). Until it exists the controller is inert: no warnings, no frame step.
	  * Bind: QuestPanel.bind(Screen.Quests) (lazy, pcall-guarded require). Data: QuestController:GetQuests() (lazy,
	    pcall-guarded), sent with panel:SetData(quests, serverNow) at bind and whenever the view's table changes (every
	    profile sync makes a new one; a change while hidden pulses its row the next time the screen shows, as on the
	    TAB board). Every frame panel:Step(dt, serverNow, visible): visible = shown and revealed, so a bar springs to
	    its new progress in view, not under the open wipe's cover.
	  * Back: Screen.BackBtn (UiFx's Activated) -> LobbyController:Back() (else the screen hides). Backspace / pad B go
	    through LobbyController's InputRouting.
	  * Version line: Screen.Version = LobbyController.LoadoutModel.version(game.PlaceVersion, country, ping) (the
	    lobby's own line), the country from LocalizationService (asked once, spawned), the ping refreshed every
	    VersionTick s while shown.
	  * Gamepad: BACK is the default selection, registered in LobbyController.Defaults["PassScreen"] (LobbyController's
	    showScreen sets each screen's default when it shows it; CONTRACT.md §1, 2026-10-19).
	  * Entrance (InkSplat, 1/4 speed): when the screen comes into view (the open wipe's hole opens; at once without a
	    wipe; at the latest EntranceTimeout s after Shown) the panel lands (Presets.Panel) and the heading stamps
	    (Presets.Stamp) HeadingDelay plan-s later, on the template's "Pose" UIScales + Rotation + Visible (until a
	    part's start). Hidden puts them at rest. No transparency is written (UiScreens' transitions restore them).
	Public: :Back() -> boolean   :Open() -> boolean (LobbyController:OpenScreen("Pass"); the Studio mount)   :Inspect()
	        Specs: :UseEnv(partial?)  :Bind(gui?)  :Unbind()  :SetShown(shown)  :Step(dt, now?)  :Press(name)  :Stop()
	        PassController.versionText(placeVersion, countryCode?, pingMs?) -> string (pure)
	Studio only (a running client): PassController.DevBridge (BindableFunction): "State", "Mount" (clone
	StarterGui.UI.Drafts.PassScreen_V2 into PlayerGui while PassScreen is not registered), "Unmount", "Open", "Back",
	"Press" <path under the gui>, "Entrance" (replay it).
	Nothing yields in require, Init or Start.
	Owner: LobbyHUDNew build, Pass session, 2026-10-19 (reference/pass_quests/build/CHANGES.md).
	(2026-10-29, Lobby Minimal S1-S5; reference/lobby_minimal/build/lead/CHANGES.md) while Shared.Config.MinimalStyle's
	LobbyStyle is "Minimal" and the gui has a Minimal frame, the screen is Shop + Pass "coming soon": the child module
	SoonMinimal binds that frame (gui attribute Topic = "Shop" | "Pass", set by LobbyController.soonRoute) instead of the
	quests panel, and the quests path below is not used. Inspect().Soon reports it. LobbyStyle = "Current" = today's quests.
	(2026-11-04, Missions build; reference/missions/build/CONTRACT.md §1, ms-screen) when the gui has a Missions frame (the
	Missions design, gui attribute Version = "Missions") the child module PassController.Missions binds it next to
	SoonMinimal. The gui attribute Topic routes Shown / Hidden / Step / Press / the default selection: "Shop" -> the
	coming-soon frame, anything else -> Missions. Its data: MissionsController (GetView, Changed, ClaimResult,
	ResetResult; looked up again every 2 s until it exists) + the lobby's coins / gems; its actions: Back -> :Back(),
	Claim / Reset -> MissionsController, "+" -> ShopController:OpenAtPacks() when it exists. :CycleTab(dir) (Q / E,
	LB / RB) and :HandleBack() (B / Backspace: M9 first) are called by LobbyController. Inspect().Design = "Missions".
]]

local Lighting = game:GetService("Lighting") -- (2026-11-13, round 4 perf, audit client_ui_meta#13) soonResting's blur
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local UiScreens = require(script.Parent.UiScreens)
local InkSplat = require(script.Parent.Parent.UI.InkSplat)

type Callback = () -> ()

export type Env = {
	Clock: () -> number, -- real seconds: the entrance's clock and the version tick
	ServerNow: () -> number, -- workspace:GetServerTimeNow(): the quests' countdown
	Quests: () -> any, -- QuestController:GetQuests() (nil: no view yet, or no QuestController)
	Lobby: () -> any, -- the LobbyController module (nil when it can't be required)
	Revealed: () -> boolean, -- the shown screen is in view (no open wipe still covering it)
	Country: () -> string?, -- the player's country code (nil until known)
	Ping: () -> number?, -- network ping, ms
	PlaceVersion: () -> number,
	Hide: () -> boolean, -- Back without a lobby flow: the screen just hides
	RegisterDefault: (pick: () -> GuiObject?) -> boolean, -- gamepad: LobbyController.Defaults[PassScreen] = pick
	Reduced: () -> boolean, -- reduced motion (ignored game-wide today: UiFx says false)
	Missions: () -> any, -- (2026-11-04) the client MissionsController (nil until it exists)
	Shop: () -> any, -- (2026-11-04) the ShopController (D16: the "+" open its packs when it has OpenAtPacks)
	Currency: () -> (number, number), -- (2026-11-04) coins, gems for the Missions counters
}

type Part = {
	Name: string,
	Frame: GuiObject,
	Pose: UIScale?,
	Rotation: number,
	Preset: InkSplat.Preset,
	Delay: number, -- plan seconds after the entrance starts
	Sign: number,
}

type Bound = {
	Gui: ScreenGui,
	Screen: Instance,
	Quests: GuiObject?,
	Panel: any, -- QuestPanel.Panel (nil when Screen.Quests could not be bound)
	Back: GuiButton?,
	Version: TextLabel?,
	Parts: { Part },
	Connections: { any },
	Created: { Instance },
	Soon: any?, -- (2026-10-29, Lobby Minimal) SoonMinimal's binder when the minimal frame is bound
	Missions: any?, -- (2026-11-04, Missions build) PassController.Missions' binder when the gui has a Missions frame
}

type Mount = { Gui: ScreenGui, Shown: boolean, Unbind: Callback }

local PassController = {
	Name = "PassController",
	Dependencies = { "UiScreens" } :: { string },
}

-- The screen's name in UiScreens (= its template's name in StarterGui.UI; Keys.UiScreens names it once registered).
PassController.ScreenName = ((Keys.UiScreens :: any).PassScreen or "PassScreen") :: string
PassController.FlowScreen = "Pass" -- LobbyFlow's screen id (LobbyController:OpenScreen)
PassController.TemplateName = "PassScreen_V2" -- the Drafts template until the swap (the Studio mount)
PassController.EntranceTimeout = 3 -- s after Shown: the entrance plays even if no reveal was seen
PassController.VersionTick = 1 -- s between version-line refreshes while shown (the live ping)
PassController.HeadingDelay = 0.08 -- plan s (x InkSplat.TimeScale): the heading stamps after the panel lands

local log = Log.new("PassController")

local HISTORY = 24

local bound: Bound? = nil
local shown = false
local sent = false
local sentQuests: any = nil
local sends = 0
local entranceAt: number? = nil -- the running entrance's start (env.Clock)
local waitingUntil: number? = nil -- shown, waiting for the reveal until this time (env.Clock)
local entrances = 0
local nextVersionAt = 0
local versionShown = ""
local warnings = 0
local warned: { [string]: boolean } = {}
local history: { string } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local started = false
local bridge: BindableFunction? = nil
local mount: Mount? = nil
local country: string? = nil
local countryAsked = false
local defaultRegistered = false
local envOverride: { [string]: any } = {}
-- (2026-11-13, round 4 perf, audit client_ui_meta#13) SoonMinimal off screen and at rest is not stepped (soonResting)
local SOON_REST = 2 -- s of SoonMinimal's own clock after anything that can move it (its longest motion, K1's open: ~0.45 s)
local soonQuiet = 0 -- its clock since its bind / hide / press / a pointer, selection or activation on its buttons
local soonBlur: BlurEffect? = nil -- Lighting.MinimalBlur, MinimalKit's shared lobby blur (found again when it is gone)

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

local function childOf(name: string, childName: string?): () -> Instance?
	return function(): Instance?
		local node = script.Parent:FindFirstChild(name)
		if node ~= nil and childName ~= nil then
			return node:FindFirstChild(childName)
		end
		return node
	end
end

local function questController(): any
	return lazy("QuestController", childOf("QuestController"))
end

local function questPanel(): any
	return lazy("QuestPanel", childOf("QuestController", "QuestPanel"))
end

local function lobbyController(): any
	return lazy("LobbyController", childOf("LobbyController"))
end

local function loadoutModel(): any
	return lazy("LoadoutModel", childOf("LobbyController", "LoadoutModel"))
end

local function openWipe(): any
	return lazy("OpenWipe", childOf("UiScreens", "OpenWipe"))
end

-- (2026-10-29, Lobby Minimal) the coming-soon frame's binder and the style switch
local function soonModule(): any
	return lazy("SoonMinimal", function(): Instance?
		return script:FindFirstChild("SoonMinimal")
	end)
end

-- (2026-11-04, Missions build) the Missions binder (PassController.Missions; its stub says Stub = true), the client
-- MissionsController (ms-systems; looked up again every 2 s until it exists) and the ShopController (D16's packs)
local function missionsModule(): any
	return lazy("Missions", function(): Instance?
		return script:FindFirstChild("Missions")
	end)
end

-- (2026-11-19, TASKS build; reference/tasks_plan/build/CHANGES.md) the TASKS binder PassController.Tasks, bound instead of
-- PassController.Missions when the gui's Version is "Tasks" (the new look of this page; Missions = the rollback), and the
-- InventoryController it asks for SKIP TASK (a Quest Reroll on one weekly quest) and the rerolls owned
local function tasksModule(): any
	return lazy("Tasks", function(): Instance?
		return script:FindFirstChild("Tasks")
	end)
end

local function inventoryController(): any
	return lazy("InventoryController", childOf("InventoryController"))
end

local missionsController: any = nil
local missionsLookedAt = -math.huge

local function findMissionsController(): any
	if missionsController ~= nil then
		return missionsController
	end
	local now = os.clock()
	if now - missionsLookedAt < 2 then
		return nil
	end
	missionsLookedAt = now
	local module = script.Parent:FindFirstChild("MissionsController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			missionsController = result
		end
	end
	return missionsController
end

local function shopModule(): any
	return lazy("ShopController", childOf("ShopController"))
end

local function minimalOn(): boolean
	local style = lazy("MinimalStyle", function(): Instance?
		local config = ReplicatedStorage:FindFirstChild("Shared")
		config = config and config:FindFirstChild("Config")
		return config and config:FindFirstChild("MinimalStyle")
	end)
	if style == nil or type(style.isMinimal) ~= "function" then
		return false
	end
	local ok, on = pcall(style.isMinimal)
	return ok and on == true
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
	Quests = function(): any
		local controller = questController()
		if controller == nil or type(controller.GetQuests) ~= "function" then
			return nil
		end
		local ok, view = pcall(controller.GetQuests, controller)
		return if ok then view else nil
	end,
	Lobby = lobbyController,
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
	Hide = function(): boolean
		local m = mount
		if m ~= nil then
			return mountHide(m)
		end
		return UiScreens:Hide(PassController.ScreenName)
	end,
	RegisterDefault = function(pick: () -> GuiObject?): boolean
		local controller = lobbyController()
		if controller == nil then
			return false
		end
		local ok = pcall(function()
			controller.Defaults = controller.Defaults or {}
			controller.Defaults[PassController.ScreenName] = pick
		end)
		return ok
	end,
	Reduced = function(): boolean
		local ok, reduced = pcall(function(): boolean
			return UiScreens.Fx.IsReducedMotion()
		end)
		return ok and reduced == true
	end,
	Missions = findMissionsController,
	Shop = shopModule,
	Currency = function(): (number, number)
		-- MissionsController's balances (PlayerDataSync: Currency / Gems) when it has them, else the lobby's data
		local missions = findMissionsController()
		if missions ~= nil and type(missions.GetBalances) == "function" then
			local okBalances, balance, gemBalance = pcall(missions.GetBalances, missions)
			if okBalances and type(balance) == "number" then
				return balance, if type(gemBalance) == "number" then gemBalance else 0
			end
		end
		local controller = lobbyController()
		local ok, data = pcall(function(): any
			return if controller ~= nil and type(controller.GetData) == "function" then controller:GetData() else nil
		end)
		local coins = if ok and type(data) == "table" and type(data.Coins) == "number" then data.Coins else 0
		local gems = if ok and type(data) == "table" and type(data.Gems) == "number" then data.Gems else 0
		return coins, gems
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
-- leaves its part out). The same shape from here when LoadoutModel can't be required (the code as it is).
function PassController.versionText(placeVersion: number?, countryCode: string?, pingMs: number?): string
	local model = loadoutModel()
	if model ~= nil and type(model.version) == "function" then
		local ok, text = pcall(model.version, placeVersion, countryCode, pingMs)
		if ok and type(text) == "string" then
			return text
		end
	end
	local v = if type(placeVersion) == "number" and placeVersion == placeVersion then placeVersion else 0
	local parts = { "v" .. tostring(math.max(0, math.floor(v))) .. " (BETA)" }
	if type(countryCode) == "string" and countryCode ~= "" then
		table.insert(parts, countryCode)
	end
	if type(pingMs) == "number" and pingMs == pingMs and pingMs >= 0 and pingMs ~= math.huge then
		table.insert(parts, tostring(math.round(pingMs)) .. "ms")
	end
	return table.concat(parts, " • ")
end

------------------------------------------------------------------------------------------------
-- The screen
------------------------------------------------------------------------------------------------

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
	local b = bound
	local label = if b ~= nil then b.Version else nil
	if label == nil then
		return
	end
	local text = PassController.versionText(env.PlaceVersion(), env.Country(), env.Ping())
	if text ~= versionShown or label.Text ~= text then
		versionShown = text
		label.Text = text
	end
end

local function sendQuests(force: boolean)
	local b = bound
	if b == nil or b.Panel == nil then
		return
	end
	local view = env.Quests()
	if sent and not force and view == sentQuests then
		return
	end
	sent = true
	sentQuests = view
	sends += 1
	local panel = b.Panel
	local ok, err = pcall(function()
		panel:SetData(view, env.ServerNow())
	end)
	if not ok then
		warnOnce("SetData", "the quests panel refused the quests: " .. tostring(err))
	end
end

local function pose(part: Part, age: number, reduced: boolean)
	local p = InkSplat.land(age - InkSplat.scaled(part.Delay), part.Preset, part.Sign, nil, reduced)
	local scale = part.Pose
	if scale ~= nil and scale.Scale ~= p.Scale then
		scale.Scale = p.Scale
	end
	local rotation = part.Rotation + p.Rotation
	if part.Frame.Rotation ~= rotation then
		part.Frame.Rotation = rotation
	end
	local visible = p.Alpha > 0
	if part.Frame.Visible ~= visible then
		part.Frame.Visible = visible
	end
end

local function rest(part: Part)
	local scale = part.Pose
	if scale ~= nil then
		scale.Scale = 1
	end
	part.Frame.Rotation = part.Rotation
	part.Frame.Visible = true
end

-- Real seconds from the entrance's start until every part is at rest.
local function entranceLength(b: Bound, reduced: boolean): number
	local length = 0
	for _, part in b.Parts do
		length = math.max(length, InkSplat.scaled(part.Delay) + InkSplat.landEnd(part.Preset, reduced))
	end
	return length
end

local function partsAtRest(b: Bound)
	for _, part in b.Parts do
		rest(part)
	end
end

local function findParts(b: Bound): { Part }
	local parts: { Part } = {}
	local function add(name: string, preset: InkSplat.Preset, delay: number, sign: number)
		local node = b.Screen:FindFirstChild(name)
		if node == nil or not node:IsA("GuiObject") then
			return
		end
		local frame = node :: GuiObject
		local scale = frame:FindFirstChild("Pose")
		local poseScale: UIScale? = if scale ~= nil and scale:IsA("UIScale") then scale else nil
		if poseScale == nil and frame:FindFirstChildOfClass("UIScale") == nil then
			local created = Instance.new("UIScale")
			created.Name = "Pose"
			created.Parent = frame
			table.insert(b.Created, created)
			poseScale = created
		end
		table.insert(parts, {
			Name = name,
			Frame = frame,
			Pose = poseScale,
			Rotation = frame.Rotation,
			Preset = preset,
			Delay = delay,
			Sign = sign,
		})
	end
	add("Quests", InkSplat.Presets.Panel, 0, 1)
	add("Heading", InkSplat.Presets.Stamp, PassController.HeadingDelay, -1)
	return parts
end

local function connectStep()
	if stepConnection ~= nil or Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	stepConnection = RunService.Heartbeat:Connect(PerfProbe.Wrap("PassController", function(dt: number)
		PassController:Step(dt)
	end))
end

local function disconnectStep()
	local connection = stepConnection
	if connection ~= nil then
		connection:Disconnect()
		stepConnection = nil
	end
end

------------------------------------------------------------------------------------------------
-- (2026-11-04, Missions build) the Missions design: its binder, its data, the Topic routing
------------------------------------------------------------------------------------------------

local missionsWires: { any } = {}
local missionsWired: any = nil -- the MissionsController the wires belong to
local missionsSent: { [string]: any } = { View = false, Coins = -1, Gems = -1 }
local missionsPollAt = 0

-- "Missions" (the Missions frame shows: PASS), "Soon" (the coming-soon frame: SHOP) or "Quests" (no new design)
local function topicOf(b: Bound): string
	if b.Missions ~= nil and (b.Soon == nil or b.Gui:GetAttribute("Topic") ~= "Shop") then
		return "Missions"
	elseif b.Soon ~= nil then
		return "Soon"
	end
	return "Quests"
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13) SoonMinimal (the coming-soon frame) while it is not the frame on
-- screen: once its motions are over, its step (MinimalKit's motion runs every each() every frame) only writes its
-- hidden frame and Lighting.MinimalBlur again with the same values: ~0.15-0.25 ms a frame, in matches too. At rest =
-- SOON_REST s of its own clock since anything that can start one of its motions, and the shared blur already at its
-- rest values (0, off): while another screen's blur is on, it still steps and sets the blur back every frame as before.
local function soonResting(b: Bound, dt: number): boolean
	if shown and topicOf(b) == "Soon" then
		soonQuiet = 0
		return false
	end
	if soonQuiet < SOON_REST then
		soonQuiet += if dt == dt then math.clamp(dt, 0, 0.25) else 0 -- its clock's own step (MinimalKit clamps the same)
		if soonQuiet < SOON_REST then
			return false
		end
	end
	local blur = soonBlur
	if blur == nil or blur.Parent ~= Lighting then
		local found = Lighting:FindFirstChild("MinimalBlur")
		blur = if found ~= nil and found:IsA("BlurEffect") then found :: BlurEffect else nil
		soonBlur = blur
	end
	return blur ~= nil and blur.Size == 0 and not blur.Enabled
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13) a pointer, selection or activation on the coming-soon frame's
-- buttons can start one of its motions (Kit.wire's hover / focus / press): it steps again until it is at rest
local function stirSoon()
	soonQuiet = 0
end

local function watchSoon(b: Bound)
	local root = b.Gui:FindFirstChild("Minimal")
	if root == nil then
		return
	end
	for _, node in root:GetDescendants() do
		if node:IsA("GuiButton") then
			table.insert(b.Connections, node.MouseEnter:Connect(stirSoon))
			table.insert(b.Connections, node.MouseLeave:Connect(stirSoon))
			table.insert(b.Connections, node.SelectionGained:Connect(stirSoon))
			table.insert(b.Connections, node.SelectionLost:Connect(stirSoon))
			table.insert(b.Connections, node.Activated:Connect(stirSoon))
			local okHandle, handle = pcall(UiScreens.Fx.Get, node)
			if okHandle and handle ~= nil then
				table.insert(b.Connections, (handle :: any).Activated:Connect(stirSoon)) -- UiFx.Activate too
			end
		end
	end
end

local function missionsCall(method: string, ...: any): any
	local b = bound
	local binder = if b ~= nil then b.Missions else nil
	if binder == nil or type(binder[method]) ~= "function" then
		return nil
	end
	local ok, result = pcall(binder[method], binder, ...)
	if not ok then
		warnOnce("Missions" .. method, "the Missions binder's " .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

-- the view (MissionsController:GetView()) + the lobby's coins / gems -> the binder, when any of them changed
local function sendMissions(force: boolean)
	local b = bound
	if b == nil or b.Missions == nil then
		return
	end
	local controller = env.Missions()
	local view: any = nil
	if controller ~= nil and type(controller.GetView) == "function" then
		local ok, v = pcall(controller.GetView, controller)
		view = if ok then v else nil
	end
	local okCurrency, coins, gems = pcall(env.Currency)
	if not okCurrency then
		coins, gems = 0, 0
	end
	if not force and view == missionsSent.View and coins == missionsSent.Coins and gems == missionsSent.Gems then
		return
	end
	missionsSent.View = view
	missionsSent.Coins = coins
	missionsSent.Gems = gems
	missionsCall("SetData", view, coins, gems, env.ServerNow())
end

local function disconnectMissions()
	for _, connection in missionsWires do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(missionsWires)
	missionsWired = nil
end

-- MissionsController's signals -> the binder (Changed: a new view; ClaimResult / ResetResult: the server's answers,
-- which the CLAIM / RESET motions finish on)
local function wireMissions()
	local controller = env.Missions()
	if controller == nil or controller == missionsWired then
		return
	end
	disconnectMissions()
	missionsWired = controller
	local function hook(name: string, fn: (...any) -> ())
		local signal = controller[name]
		if signal == nil or not (typeof(signal) == "RBXScriptSignal" or (type(signal) == "table" and type(signal.Connect) == "function")) then
			return
		end
		local ok, connection = pcall(function(): any
			return signal:Connect(fn)
		end)
		if ok and connection ~= nil then
			table.insert(missionsWires, connection)
		end
	end
	hook("Changed", function()
		sendMissions(true)
	end)
	hook("ClaimResult", function(result: any)
		missionsCall("ClaimResult", result)
		sendMissions(false)
	end)
	hook("ResetResult", function(result: any)
		missionsCall("ResetResult", result)
		sendMissions(false)
	end)
end

-- the binder on the gui's Missions frame (nil: no frame, the stub, or a failed bind; the frame then stays inert)
local function bindMissions(gui: ScreenGui): any
	if gui:FindFirstChild("Missions") == nil then
		return nil
	end
	local tasks = gui:GetAttribute("Version") == "Tasks" -- (2026-11-19, TASKS build)
	local M = if tasks then tasksModule() else missionsModule()
	if M == nil or type(M.bind) ~= "function" or M.Stub == true then
		warnOnce("MissionsModule", PassController.ScreenName .. " has a Missions frame but PassController." .. (if tasks then "Tasks" else "Missions") .. " is not built: it stays inert")
		return nil
	end
	local function send(method: string, ...: any): (boolean, string?)
		local controller = env.Missions()
		if controller == nil or type(controller[method]) ~= "function" then
			return false, "NoController"
		end
		local ok, sent, reason = pcall(controller[method], controller, ...)
		if not ok then
			return false, tostring(sent)
		end
		return sent == true, reason
	end
	local ok, result = pcall(M.bind, gui, {
		Back = function()
			PassController:Back()
		end,
		Claim = function(kind: string, slot: number): (boolean, string?)
			return send("Claim", kind, slot)
		end,
		Reset = function(): (boolean, string?)
			return send("Reset")
		end,
		Plus = function(kind: string): boolean
			local shop = env.Shop()
			if shop == nil or type(shop.OpenAtPacks) ~= "function" then
				return false -- the binder shows today's "Soon!" (D16)
			end
			local okOpen, opened = pcall(shop.OpenAtPacks, shop, kind)
			return okOpen and opened ~= false
		end,
		Sound = function(cue: string)
			pcall(function()
				UiScreens.Fx.PlaySound(cue)
			end)
		end,
		Revealed = function(): boolean
			return env.Revealed()
		end,
		ServerNow = function(): number
			return env.ServerNow()
		end,
		-- (2026-11-19, TASKS build) the weekly quests, SKIP TASK and its answer, the Quest Rerolls owned (the Missions
		-- binder never asks for them)
		Quests = function(): any
			return env.Quests()
		end,
		Skip = function(slot: number): (boolean, string?)
			local inventory = inventoryController()
			if inventory == nil or type(inventory.RequestUse) ~= "function" then
				return false, "NoController"
			end
			local okUse, sentUse, reason = pcall(inventory.RequestUse, inventory, "QuestReroll", slot)
			if not okUse then
				return false, tostring(sentUse)
			end
			return sentUse == true, reason
		end,
		SkipState = function(): (any, any)
			local inventory = inventoryController()
			if inventory == nil or type(inventory.Inspect) ~= "function" then
				return nil, nil
			end
			local okState, state = pcall(inventory.Inspect, inventory)
			if not okState or type(state) ~= "table" then
				return nil, nil
			end
			return state.PendingUse, state.LastUse
		end,
		Rerolls = function(): number
			local inventory = inventoryController()
			if inventory == nil or type(inventory.GetState) ~= "function" then
				return 0
			end
			local okState, state = pcall(inventory.GetState, inventory)
			local consumables = if okState and type(state) == "table" then state.Consumables else nil
			local n = if type(consumables) == "table" then consumables.QuestReroll else nil
			return if type(n) == "number" then n else 0
		end,
	})
	if not ok then
		warnOnce("MissionsBind", "the Missions frame could not bind: " .. tostring(result))
		return nil
	end
	return result
end

local function unbind()
	local b = bound
	if b == nil then
		return
	end
	bound = nil
	for _, connection in b.Connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	if b.Panel ~= nil then
		local panel = b.Panel
		pcall(function()
			panel:Destroy()
		end)
	end
	if b.Soon ~= nil then
		local soon = b.Soon
		pcall(function()
			soon:Destroy()
		end)
	end
	if b.Missions ~= nil then
		local missions = b.Missions
		pcall(function()
			missions:Destroy()
		end)
	end
	disconnectMissions()
	missionsSent = { View = false, Coins = -1, Gems = -1 }
	partsAtRest(b)
	for _, instance in b.Created do
		instance:Destroy()
	end
	disconnectStep()
	shown = false
	sent = false
	sentQuests = nil
	entranceAt = nil
	waitingUntil = nil
	versionShown = ""
	note("unbound:" .. b.Gui.Name)
end

-- Gamepad: the screen's default selection (LobbyController.Defaults calls it, in a pcall, when it shows the screen).
local function defaultSelection(): GuiObject?
	local b = bound
	if b ~= nil and b.Missions ~= nil and topicOf(b) == "Missions" then
		return missionsCall("GetDefault")
	end
	if b ~= nil and b.Soon ~= nil then
		local ok, pick = pcall(function(): GuiObject?
			return b.Soon:GetDefault()
		end)
		return if ok then pick else nil
	end
	local back = if b ~= nil then b.Back else nil
	if back == nil or not back.Visible then
		return nil
	end
	return back
end

local function bind(gui: ScreenGui?)
	if gui == nil then
		return
	end
	local current = bound
	if current ~= nil and current.Gui == gui then
		return
	end
	unbind()
	local screen = gui:FindFirstChild("Screen") or gui
	-- (2026-11-04, Missions build) the Missions design: its binder when the gui has a Missions frame
	local missions = bindMissions(gui)
	-- (2026-10-29, Lobby Minimal) Shop + Pass coming soon: the Minimal frame instead of the quests panel
	if gui:FindFirstChild("Minimal") ~= nil and minimalOn() then
		local Soon = soonModule()
		if Soon ~= nil and type(Soon.bind) == "function" then
			local ok, result = pcall(Soon.bind, gui, {
				Back = function()
					PassController:Back()
				end,
				Loadout = function()
					local controller = env.Lobby()
					if controller ~= nil and type(controller.OpenScreen) == "function" then
						pcall(controller.OpenScreen, controller, "Loadouts")
					end
				end,
				Currency = function(): (number, number)
					local controller = env.Lobby()
					local okData, data = pcall(function(): any
						return if controller ~= nil and type(controller.GetData) == "function" then controller:GetData() else nil
					end)
					local coins = if okData and type(data) == "table" and type(data.Coins) == "number" then data.Coins else 0
					local gems = if okData and type(data) == "table" and type(data.Gems) == "number" then data.Gems else 0
					return coins, gems
				end,
			})
			if ok and result ~= nil then
				local soonBound: Bound = {
					Gui = gui,
					Screen = screen,
					Quests = nil,
					Panel = nil,
					Back = nil,
					Version = nil,
					Parts = {},
					Connections = {},
					Created = {},
					Soon = result,
					Missions = missions,
				}
				bound = soonBound
				-- (2026-11-13, round 4 perf, audit client_ui_meta#13) a new coming-soon frame steps until at rest
				soonQuiet = 0
				watchSoon(soonBound)
				note("bound:" .. gui.Name .. (if missions ~= nil then " (minimal + missions)" else " (minimal)"))
				if missions ~= nil then
					wireMissions()
					sendMissions(true)
				end
				defaultRegistered = env.RegisterDefault(defaultSelection) == true
				connectStep()
				return
			end
			warnOnce("SoonBind", "the minimal frame could not bind: " .. tostring(result))
		end
	end
	-- (2026-11-04, Missions build) Missions without the coming-soon frame (or with the minimal style off)
	if missions ~= nil then
		-- (2026-11-12, audit client_ui_meta#26) the older quests panel (Screen) never draws under Missions (Missions'
		-- root is the gui's Missions frame, beside it)
		if screen ~= gui and screen:IsA("GuiObject") then
			(screen :: GuiObject).Visible = false
		end
		local missionsBound: Bound = {
			Gui = gui,
			Screen = screen,
			Quests = nil,
			Panel = nil,
			Back = nil,
			Version = nil,
			Parts = {},
			Connections = {},
			Created = {},
			Soon = nil,
			Missions = missions,
		}
		bound = missionsBound
		note("bound:" .. gui.Name .. " (missions)")
		defaultRegistered = env.RegisterDefault(defaultSelection) == true
		wireMissions()
		sendMissions(true)
		connectStep()
		return
	end
	local questsNode = screen:FindFirstChild("Quests")
	local quests: GuiObject? = if questsNode ~= nil and questsNode:IsA("GuiObject") then questsNode else nil
	local backNode = screen:FindFirstChild("BackBtn")
	local versionNode = screen:FindFirstChild("Version")
	local b: Bound = {
		Gui = gui,
		Screen = screen,
		Quests = quests,
		Panel = nil,
		Back = if backNode ~= nil and backNode:IsA("GuiButton") then backNode else nil,
		Version = if versionNode ~= nil and versionNode:IsA("TextLabel") then versionNode else nil,
		Parts = {},
		Connections = {},
		Created = {},
	}
	-- the quests panel: the quests build's own code on this screen's copy of the panel
	local Panel = questPanel()
	if quests ~= nil and Panel ~= nil and type(Panel.bind) == "function" then
		local ok, result = pcall(Panel.bind, quests)
		if ok then
			b.Panel = result
		else
			warnOnce("PanelBind", "could not bind the quests panel: " .. tostring(result))
		end
	end
	if b.Panel == nil then
		warnOnce("NoPanel", PassController.ScreenName .. " has no Screen.Quests.Panel the quests panel can bind: no quests shown")
	end
	-- Back
	local back = b.Back
	if back ~= nil then
		local okHandle, handle = pcall(UiScreens.Fx.Button, back)
		if okHandle and handle ~= nil then
			table.insert(b.Connections, (handle :: any).Activated:Connect(function()
				PassController:Back()
			end))
		else
			table.insert(b.Connections, back.Activated:Connect(function()
				PassController:Back()
			end))
		end
	else
		warnOnce("NoBack", PassController.ScreenName .. " has no Screen.BackBtn: only Backspace / pad B go back")
	end
	b.Parts = findParts(b)
	bound = b
	note("bound:" .. gui.Name)
	if b.Back ~= nil then
		defaultRegistered = env.RegisterDefault(defaultSelection) == true
	end
	sendQuests(true)
	askCountry()
	writeVersion()
	connectStep()
end

local function onShown()
	local b = bound
	shown = true
	note("shown")
	if b == nil then
		return
	end
	-- (2026-11-04, Missions build) the gui's Topic picks the frame: Missions (PASS) or the coming-soon frame (SHOP)
	if b.Missions ~= nil then
		local missionsFrame = b.Gui:FindFirstChild("Missions")
		local minimal = b.Gui:FindFirstChild("Minimal")
		local active = topicOf(b) == "Missions"
		if missionsFrame ~= nil and missionsFrame:IsA("GuiObject") then
			missionsFrame.Visible = active
		end
		if minimal ~= nil and minimal:IsA("GuiObject") then
			minimal.Visible = not active
		end
		if active then
			wireMissions()
			sendMissions(true)
			missionsCall("Shown")
			return
		end
	end
	if b.Soon ~= nil then
		local soon = b.Soon
		local topic = b.Gui:GetAttribute("Topic")
		local ok, err = pcall(function()
			soon:Shown(topic)
		end)
		if not ok then
			warnOnce("SoonShown", "the minimal frame failed to show: " .. tostring(err))
		end
		return
	end
	sendQuests(false)
	writeVersion()
	nextVersionAt = env.Clock() + PassController.VersionTick
	-- the entrance waits for the reveal (the open wipe's hole); the parts wait in their first pose
	entranceAt = nil
	waitingUntil = env.Clock() + PassController.EntranceTimeout
	local reduced = env.Reduced()
	for _, part in b.Parts do
		pose(part, 0, reduced)
	end
end

local function onHidden()
	shown = false
	waitingUntil = nil
	entranceAt = nil
	note("hidden")
	local b = bound
	if b ~= nil and b.Missions ~= nil then
		missionsCall("Hidden")
	end
	if b ~= nil and b.Soon ~= nil then
		soonQuiet = 0 -- (2026-11-13, round 4 perf, audit client_ui_meta#13) its hide starts motions (the blur closes)
		local soon = b.Soon
		pcall(function()
			soon:Hidden()
		end)
		return
	end
	if b ~= nil then
		partsAtRest(b)
	end
end

------------------------------------------------------------------------------------------------
-- The frame step
------------------------------------------------------------------------------------------------

function PassController:Step(dt: number, now: number?)
	local b = bound
	if b == nil then
		return
	end
	local t = if now ~= nil then now else env.Clock()
	-- (2026-11-04, Missions build) the Missions binder steps on its own clock; its data is polled while it shows
	if b.Missions ~= nil then
		missionsCall("Step", dt)
		if shown and topicOf(b) == "Missions" and t >= missionsPollAt then
			missionsPollAt = t + 0.25
			wireMissions()
			sendMissions(false)
		end
		if b.Soon == nil then
			return
		end
	end
	if b.Soon ~= nil then
		-- (2026-11-13, round 4 perf, audit client_ui_meta#13) off screen and at rest: its step would only write the same
		-- values again (soonResting)
		if soonResting(b, dt) then
			return
		end
		local soon = b.Soon
		local ok, err = pcall(soon.Step, soon, dt) -- (2026-11-13, round 4 perf, audit client_ui_meta#13) no closure a frame
		if not ok then
			warnOnce("SoonStep", "the minimal frame's step failed: " .. tostring(err))
		end
		return
	end
	sendQuests(false)
	if shown then
		local waiting = waitingUntil
		if waiting ~= nil and (env.Revealed() or t >= waiting) then
			waitingUntil = nil
			entranceAt = t
			entrances += 1
			note("entrance")
		end
		local start = entranceAt
		if start ~= nil then
			local reduced = env.Reduced()
			local age = t - start
			if age >= entranceLength(b, reduced) then
				entranceAt = nil
				partsAtRest(b)
			else
				for _, part in b.Parts do
					pose(part, age, reduced)
				end
			end
		end
		if t >= nextVersionAt then
			nextVersionAt = t + PassController.VersionTick
			writeVersion()
		end
	end
	local panel = b.Panel
	if panel ~= nil then
		local visible = shown and waitingUntil == nil and b.Gui.Enabled
		local ok, err = pcall(function()
			panel:Step(dt, env.ServerNow(), visible)
		end)
		if not ok then
			warnOnce("PanelStep", "the quests panel's step failed: " .. tostring(err))
		end
	end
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
			local found = (if drafts ~= nil then drafts:FindFirstChild(PassController.TemplateName) else nil)
				or root:FindFirstChild(PassController.ScreenName)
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
	local registered = UiScreens:Get(PassController.ScreenName)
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
		order = if policy.Screens[PassController.ScreenName] ~= nil
			then policy.displayOrder(PassController.ScreenName)
			else policy.Layers.Menu.DisplayOrder + 9
	end)
	local gui = ScreenCloner.CloneScreen(template, nil, order) :: ScreenGui
	gui.Name = PassController.ScreenName .. "Mount"
	gui.Parent = playerGui
	local attachment = (UiScreens.Scale :: any).Attach(gui)
	local unbindText = (UiScreens.BigText :: any).Bind(gui)
	UiScreens.Fx.BindAll(gui)
	local m: Mount = {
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
	mount = m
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
	local b = bound
	if b ~= nil and b.Gui == m.Gui then
		unbind()
	end
	mount = nil
	m.Unbind()
	bind(UiScreens:Get(PassController.ScreenName))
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
			return { Ok = ok, How = how, State = PassController:Inspect() }
		elseif command == "Unmount" then
			doUnmount()
		elseif command == "Open" then
			PassController:Open()
		elseif command == "Back" then
			PassController:Back()
		elseif command == "Press" then
			local b = bound
			local path = if type(argument) == "table" then argument.Path else argument
			local target = if b ~= nil and type(path) == "string" then findPath(b.Gui, path) else nil
			if target == nil then
				return { Ok = false, Reason = "NotFound" }
			end
			return { Ok = UiScreens.Fx.Activate(target) }
		elseif command == "Entrance" then
			if shown and bound ~= nil then
				onShown()
			end
		elseif command == "Missions" then
			-- (2026-11-04, Missions build) a binder method: { Method = "SetDevice" | "Press" | "SetTab" | "Hover" | "Select"
			-- | "Inspect", Args = { ... } }
			local spec = if type(argument) == "table" then argument else {}
			if type(spec.Method) == "string" then
				local result = missionsCall(spec.Method, table.unpack(spec.Args or {}))
				return { Result = result, State = PassController:Inspect() }
			end
		elseif command ~= "State" then
			error("PassController DevBridge: unknown command " .. tostring(command), 0)
		end
		return PassController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function PassController:Init() end

function PassController:Start()
	if started then
		return
	end
	started = true
	local name = PassController.ScreenName
	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it; until the
	-- screen exists (the swap registers it) nothing below runs. Deferred: binding requires modules lazily, and the
	-- Loader stops the whole boot if Start yields.
	task.defer(function()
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
		if shownName == name and mount == nil then
			onShown()
		end
	end))
	table.insert(connections, UiScreens.Hidden:Connect(function(hiddenName: string)
		if hiddenName == name and mount == nil then
			onHidden()
		end
	end))
	installDevBridge()
end

-- Back: LobbyController:Back() when the lobby flow has it (it pops its stack and hides this screen), else the screen
-- just hides. (The Studio mount always just hides.)
function PassController:Back(): boolean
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

-- (2026-11-04, Missions build) Q / E, LB / RB (LobbyController's TabPrev / TabNext on the Pass screen): Missions'
-- REWARDS / CHALLENGES. true = switched.
function PassController:CycleTab(dir: number): boolean
	local b = bound
	if b == nil or b.Missions == nil or not shown or topicOf(b) ~= "Missions" then
		return false
	end
	return missionsCall("CycleTab", dir) == true
end

-- (2026-11-04, Missions build) B / Backspace on Missions: its close (M9) plays first and goes Back when it ends.
-- true = handled (LobbyController then does nothing more).
function PassController:HandleBack(): boolean
	local b = bound
	if b == nil or b.Missions == nil or not shown or topicOf(b) ~= "Missions" then
		return false
	end
	return missionsCall("HandleBack") == true
end

-- Studio / specs: the lobby flow opens the screen (LobbyController:OpenScreen("Pass")); the mount shows itself.
function PassController:Open(): boolean
	local m = mount
	if m ~= nil then
		return mountShow(m)
	end
	local controller = env.Lobby()
	if controller ~= nil and type(controller.OpenScreen) == "function" then
		local ok, result = pcall(controller.OpenScreen, controller, PassController.FlowScreen)
		if ok then
			return result ~= false
		end
		warnOnce("OpenScreen", "LobbyController:OpenScreen failed: " .. tostring(result))
	end
	return false
end

-- (2026-11-19, TASKS build) D28: a lobby quest row opens TASKS on that quest (kind "Weekly" | "Daily" | "Special", slot);
-- the Missions binder has no Focus, so it just opens
function PassController:OpenTask(kind: string, slot: number): boolean
	local b = bound
	if b ~= nil and b.Missions ~= nil then
		missionsCall("Focus", kind, slot)
	end
	return PassController:Open()
end

-- Specs: a press, the same as a click (refuses a missing or hidden button).
function PassController:Press(name: string): boolean
	local b = bound
	if b == nil then
		return false
	end
	if b.Missions ~= nil and topicOf(b) == "Missions" then
		return missionsCall("Press", if name == "BackBtn" then "Back" else name) == true
	end
	if b.Soon ~= nil then
		soonQuiet = 0 -- (2026-11-13, round 4 perf, audit client_ui_meta#13) a press starts its button's squash
		local soon = b.Soon
		local ok, pressed = pcall(function(): boolean
			return soon:Press(if name == "BackBtn" then "Back" else name)
		end)
		return ok and pressed == true
	end
	if name == "BackBtn" or name == "Back" then
		local back = b.Back
		if back == nil or not back.Visible then
			return false
		end
		PassController:Back()
		return true
	end
	return false
end

-- Specs: bind a screen directly (live, UiScreens' screen binds itself). nil = unbind.
function PassController:Bind(gui: ScreenGui?)
	if gui == nil then
		unbind()
		return
	end
	bind(gui)
end

function PassController:Unbind()
	unbind()
end

-- Specs: the screen came into view / went away (what UiScreens.Shown / Hidden do live).
function PassController:SetShown(value: boolean)
	if value then
		onShown()
	else
		onHidden()
	end
end

-- Specs: parts of the environment (nil = the live one).
function PassController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: everything back to the start.
function PassController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	local m = mount
	if m ~= nil then
		mount = nil
		unbind()
		m.Unbind()
	end
	unbind()
	disconnectStep()
	local b = bridge
	if b ~= nil then
		b:Destroy()
		bridge = nil
	end
	started = false
	shown = false
	sends = 0
	entrances = 0
	nextVersionAt = 0
	versionShown = ""
	warnings = 0
	table.clear(warned)
	table.clear(history)
	table.clear(modules)
	table.clear(looked)
	country = nil
	countryAsked = false
	defaultRegistered = false
	disconnectMissions()
	missionsController = nil
	missionsLookedAt = -math.huge
	missionsSent = { View = false, Coins = -1, Gems = -1 }
	missionsPollAt = 0
	soonQuiet = 0 -- (2026-11-13, round 4 perf, audit client_ui_meta#13) SoonMinimal's rest check from the start
	soonBlur = nil
	envOverride = {}
	rebuildEnv()
end

function PassController:Inspect(): { [string]: any }
	local b = bound
	local parts: { [string]: any } = {}
	if b ~= nil then
		for _, part in b.Parts do
			parts[part.Name] = {
				Scale = if part.Pose ~= nil then (part.Pose :: UIScale).Scale else 1,
				Rotation = part.Frame.Rotation,
				Visible = part.Frame.Visible,
			}
		end
	end
	local panel: any = nil
	if b ~= nil and b.Panel ~= nil then
		local p = b.Panel
		local ok, result = pcall(function(): any
			return p:Inspect()
		end)
		panel = if ok then result else nil
	end
	local soon: any = nil
	if b ~= nil and b.Soon ~= nil then
		local s = b.Soon
		local ok, result = pcall(function(): any
			return s:Inspect()
		end)
		soon = if ok then result else nil
	end
	return {
		Screen = PassController.ScreenName,
		Registered = UiScreens:Get(PassController.ScreenName) ~= nil,
		Bound = b ~= nil,
		Gui = if b ~= nil then b.Gui.Name else nil,
		Design = if b ~= nil and b.Missions ~= nil then (if b.Gui:GetAttribute("Version") == "Tasks" then "Tasks" else "Missions") elseif b ~= nil and b.Soon ~= nil then "SoonMinimal" elseif b ~= nil then b.Gui:GetAttribute("Version") else nil,
		Active = if b ~= nil then topicOf(b) else nil, -- (2026-11-04) "Missions" | "Soon" | "Quests"
		Topic = if b ~= nil then b.Gui:GetAttribute("Topic") else nil,
		Missions = if b ~= nil and b.Missions ~= nil then missionsCall("Inspect") else nil,
		MissionsWired = missionsWired ~= nil,
		Soon = soon,
		Mounted = mount ~= nil,
		Shown = shown,
		Entrance = if waitingUntil ~= nil then "Waiting" elseif entranceAt ~= nil then "Playing" else "Rest",
		Entrances = entrances,
		Parts = parts,
		Version = versionShown,
		Quests = sentQuests ~= nil,
		Sends = sends,
		Panel = panel,
		Back = b ~= nil and b.Back ~= nil,
		DefaultRegistered = defaultRegistered,
		Stepping = stepConnection ~= nil,
		Warnings = warnings,
		History = table.clone(history),
	}
end

return PassController
