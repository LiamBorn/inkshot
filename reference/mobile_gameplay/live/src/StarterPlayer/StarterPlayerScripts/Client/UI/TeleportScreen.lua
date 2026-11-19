--!strict
--[[
	TeleportScreen — the teleport screen, on the way out of a server (reference/matchmaking/build/CONTRACT.md "Client
	APIs", PLAN.md §5, notes/mm-teleport.md §2-§5; user 2026-10-20: "make it live"). It is loading screen v2 in its
	"Teleport" look (ReplicatedFirst.LoadingScreen.NewTeleport), so the copy Roblox carries across the teleport is
	already the next server's loading screen: ReplicatedFirst.LoadingBoot takes it over there (Variant "Match" / "Return").

	  TeleportScreen.Prepare(hint) -> ScreenGui?   the travel picture (posed: solid backdrop, dots, TELEPORTING, the
	                                               status line, the tip typed; never shown here, so it carries no
	                                               ShownAt until Show's own pictures replace it) + TeleportService:
	                                               SetTeleportGui. Call it when a search starts and again at MatchFound
	                                               (the map): safe to repeat. nil = no V2 teleport look (Style V1 / no
	                                               parts): Roblox's default teleport screen then.
	  TeleportScreen.Show(hint?) -> boolean        the live screen, first frame now: call it under a wipe's cover. The
	                                               blurred world under v2's 62 % ink tint (Lighting.TeleportBlur 22), the
	                                               solid backdrop 1.5 s later or at "Joining"; DisplayOrder 69, under the
	                                               ink transitions (70), so the wipe's hole opens onto it. Every shown
	                                               UiScreens screen under it is COVERED (its ScreenGui switched off, every
	                                               frame, also one its owner shows meanwhile) without telling UiScreens, so
	                                               the owners' own state never changes behind their backs; whenever the
	                                               screen goes (Hide, Failed, Handoff), each covered screen comes back
	                                               only while UiScreens still has it shown (2026-10-20 fix: a Studio-trip
	                                               Return left the LobbyScreen hidden while LobbyController had it shown). Its stamp ShownAt (this machine's clock)
	                                               rides on the travel picture: the arrival counts the 10 s minimum from it.
	                                               While it is up, the travel picture follows it (Snapshot every 0.5 s and
	                                               at each phase), so whatever moment the client leaves, the frozen picture
	                                               matches.
	  TeleportScreen.SetPhase(phase, info?)        "Teleporting" (TELEPORTING) | "Joining" (TeleportAsync next: solid now)
	                                               | "Retry" (back to the tint + "Teleport failed, retrying...") | "Failed"
	                                               (a lime wipe covers, the screen goes, the hidden screens come back, the
	                                               wipe opens on the lobby; info.OnCovered() runs under that cover) |
	                                               "Returning" (RETURNING TO LOBBY)
	  TeleportScreen.Hide()                        removes it now (no wipe: under the caller's own cover); the covered
	                                               screens go back to their owners
	  TeleportScreen.ShowUnderWipe(hint?) -> boolean   a lime wipe, then Show under its cover (the match server's
	                                               RETURNING TO LOBBY, MatchTripController)
	  TeleportScreen.IsShown() -> boolean   .Inspect()
	  TeleportScreen.Freeze(on)   .Handoff() -> ScreenGui?   the Studio trip (MatchTripController): hold the frame (the
	                                               simulated transfer), then pose and stop it and hand its gui to the
	                                               arrival screen (LoadingScreen.StartArrival { Arriving = gui }); the
	                                               covered screens go back to their owners under that opaque gui
	hint = the TeleportData shape { Kind = "Match" | "Return", QueueId?, ModeId?, MapId?, TeamSize?, Solo?, RewardLine? }
	(MatchFound's fields as they come); the catalog's names are added as ModeName / MapName (UIController.Catalog).
	Specs: TeleportScreen._setEnv({ SetTeleportGui, LoadingScreen, V2, UiScreens, Wipe, Parent, ViewSize, Names, Manual }),
	TeleportScreen._live(), ._cover() (one cover pass; Manual runs no per-frame loop) and ._reset(). Nothing here yields. Owner: matchmaking build (mm-tp), 2026-10-20.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local TeleportScreen = {}

TeleportScreen.RefreshEvery = 0.5 -- the travel picture follows the live screen this often
TeleportScreen.Lime = Color3.fromRGB(178, 240, 44)
TeleportScreen.RetryNote = "Teleport failed, retrying..."

export type Env = {
	SetTeleportGui: ((gui: ScreenGui) -> ())?,
	LoadingScreen: any?, -- the core module (ReplicatedFirst.LoadingScreen)
	V2: any?, -- its V2 child (texts)
	UiScreens: any?,
	Wipe: ((onCovered: () -> ()) -> boolean)?, -- a lime wipe; calls onCovered under its cover; false = none played
	Parent: Instance?, -- where the live screen goes (PlayerGui)
	ViewSize: (() -> Vector2)?,
	Names: ((hint: { [string]: any }) -> (string?, string?))?, -- (mode, map) display names
	Manual: boolean?, -- specs: the live screen steps only by :StepAt (TeleportScreen._live())
}

local env: Env = {}

type State = {
	Live: any?, -- the V2 teleport screen on show
	Travel: any?, -- a posed, never-shown V2 teleport screen (Prepare before Show)
	TravelGui: ScreenGui?, -- the picture handed to SetTeleportGui
	Hint: { [string]: any }?,
	Dev: string?,
	Line: string?,
	Hidden: { string },
	Phase: string?,
	RefreshAt: number,
	Connection: RBXScriptConnection?,
	Sets: number, -- SetTeleportGui calls (Inspect)
	Log: { string },
}

local state: State = {
	Live = nil,
	Travel = nil,
	TravelGui = nil,
	Hint = nil,
	Dev = nil,
	Line = nil,
	Hidden = {},
	Phase = nil,
	RefreshAt = 0,
	Connection = nil,
	Sets = 0,
	Log = {},
}

local function note(text: string)
	table.insert(state.Log, string.format("%.2f %s", os.clock(), text))
	if #state.Log > 40 then
		table.remove(state.Log, 1)
	end
end

------------------------------------------------------------------------------------------------
-- What it uses (env first: specs)
------------------------------------------------------------------------------------------------

local function loadingScreen(): any?
	if env.LoadingScreen ~= nil then
		return env.LoadingScreen
	end
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function v2(): any?
	if env.V2 ~= nil then
		return env.V2
	end
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	local child = if module ~= nil then module:FindFirstChild("V2") else nil
	if child == nil or not child:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, child)
	return if ok and type(result) == "table" then result else nil
end

local function controllers(): Instance?
	local client = script.Parent and script.Parent.Parent
	return if client ~= nil then client:FindFirstChild("Controllers") else nil
end

local function uiScreens(): any?
	if env.UiScreens ~= nil then
		return env.UiScreens
	end
	local folder = controllers()
	local module = if folder ~= nil then folder:FindFirstChild("UiScreens") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function setTeleportGui(gui: ScreenGui)
	state.Sets += 1
	local ok, err = pcall(function()
		if env.SetTeleportGui ~= nil then
			(env.SetTeleportGui :: (ScreenGui) -> ())(gui)
		else
			TeleportService:SetTeleportGui(gui)
		end
	end)
	if not ok then
		warn("[TeleportScreen] SetTeleportGui failed: " .. tostring(err))
	end
end

local function viewSize(): Vector2
	if env.ViewSize ~= nil then
		return (env.ViewSize :: () -> Vector2)()
	end
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
end

local function parent(): Instance?
	if env.Parent ~= nil then
		return env.Parent
	end
	local player = Players.LocalPlayer
	return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
end

-- the catalog's display names (UIController.Catalog), when the hint has none
local function names(hint: { [string]: any }): (string?, string?)
	if env.Names ~= nil then
		return (env.Names :: any)(hint)
	end
	local folder = controllers()
	local ui = if folder ~= nil then folder:FindFirstChild("UIController") else nil
	local module = if ui ~= nil then ui:FindFirstChild("Catalog") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil, nil
	end
	local ok, Catalog = pcall(require, module)
	if not ok or type(Catalog) ~= "table" then
		return nil, nil
	end
	local mode, map = nil, nil
	if type(hint.ModeId) == "string" and type(Catalog.modeName) == "function" then
		local okMode, value = pcall(Catalog.modeName, hint.ModeId)
		mode = if okMode and type(value) == "string" and value ~= "" then value else nil
	end
	if type(hint.MapId) == "string" and type(Catalog.mapName) == "function" then
		local okMap, value = pcall(Catalog.mapName, hint.MapId)
		map = if okMap and type(value) == "string" and value ~= "" then value else nil
	end
	return mode, map
end

-- the hint as the screen shows it: a copy, with the catalog's names added
local function withNames(hint: any): { [string]: any }
	local h: { [string]: any } = if type(hint) == "table" then table.clone(hint) else {}
	if h.Kind == nil then
		h.Kind = "Match"
	end
	if h.ModeName == nil or h.MapName == nil then
		local mode, map = names(h)
		if h.ModeName == nil and mode ~= nil and h.ModeId ~= "Duel" then
			h.ModeName = mode -- (a duel says "2V2 DUEL" from TeamSize; the catalog's name would drop the size)
		end
		if h.MapName == nil then
			h.MapName = map
		end
	end
	return h
end

-- the teleport screen's one tip, by the match's mode (V2.TeleportTips)
local function tipFor(hint: { [string]: any }): string?
	local texts = v2()
	local tips = if texts ~= nil then texts.TeleportTips else nil
	if type(tips) ~= "table" then
		return nil
	end
	if hint.Kind == "Return" then
		return tips.Return
	end
	if hint.Solo == true then
		return tips.Solo
	end
	local queue = if type(hint.QueueId) == "string" then hint.QueueId else ""
	if hint.ModeId == "Duel" or string.match(queue, "^Duels%d") ~= nil then
		return tips.Duel
	end
	return tips[hint.ModeId or ""] or tips.Default
end

local function preload(gui: ScreenGui)
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ gui })
		end)
	end)
end

------------------------------------------------------------------------------------------------
-- The travel picture
------------------------------------------------------------------------------------------------

local function setTravel(gui: ScreenGui)
	local old = state.TravelGui
	state.TravelGui = gui
	setTeleportGui(gui)
	if old ~= nil and old ~= gui then
		old:Destroy()
	end
end

-- the live screen's current look, posed for the transfer
local function refresh()
	local live = state.Live
	if live == nil or live:IsDone() then
		return
	end
	local ok, snap = pcall(function(): ScreenGui?
		return live:Snapshot()
	end)
	if ok and snap ~= nil then
		setTravel(snap)
	elseif not ok then
		warn("[TeleportScreen] snapshot failed: " .. tostring(snap))
	end
end

local function stopRefresh()
	if state.Connection ~= nil then
		(state.Connection :: RBXScriptConnection):Disconnect()
		state.Connection = nil
	end
end

local coverScreens: () -> ()

local function startRefresh()
	stopRefresh()
	state.RefreshAt = os.clock() + TeleportScreen.RefreshEvery
	-- before each frame draws: a screen its owner showed meanwhile is covered before it can flash through the tint
	state.Connection = RunService.RenderStepped:Connect(function()
		local live = state.Live
		if live == nil or live:IsDone() then
			stopRefresh()
			return
		end
		coverScreens()
		if os.clock() >= state.RefreshAt then
			state.RefreshAt = os.clock() + TeleportScreen.RefreshEvery
			refresh()
		end
	end)
end

------------------------------------------------------------------------------------------------
-- The screens under it
------------------------------------------------------------------------------------------------

local function screenGui(us: any, name: string): ScreenGui?
	local ok, gui = pcall(us.Get, us, name)
	return if ok and typeof(gui) == "Instance" and (gui :: Instance):IsA("ScreenGui") then gui :: ScreenGui else nil
end

-- every UiScreens screen shown under the teleport screen is switched off (ScreenGui.Enabled), UiScreens itself is not told:
-- its owner's state stays as the owner left it (and a screen the owner shows while this is up is switched off too)
coverScreens = function()
	local us = uiScreens()
	if us == nil then
		return
	end
	local ok, shown = pcall(us.GetShown, us)
	if not ok or type(shown) ~= "table" then
		return
	end
	local over = 69
	local live = state.Live
	if live ~= nil and live.Gui ~= nil then
		over = live.Gui.DisplayOrder
	end
	for _, name in shown :: { string } do
		local okOrder, order = pcall(us.GetDisplayOrder, us, name)
		if okOrder and type(order) == "number" and order >= over then
			continue -- the ink transitions stay over it (the wipe that is opening onto it)
		end
		local gui = screenGui(us, name)
		if gui ~= nil and gui.Enabled then
			gui.Enabled = false
			if table.find(state.Hidden, name) == nil then
				table.insert(state.Hidden, name)
				note("covered " .. name)
			end
		end
	end
end

-- the covered screens go back to their owners: each comes back only while UiScreens still has it shown (one its owner
-- hid meanwhile, the match HUD at a return say, stays off; one its owner showed meanwhile, the lobby, comes back)
local function restoreScreens()
	local us = uiScreens()
	local covered = state.Hidden
	state.Hidden = {}
	if us == nil then
		return
	end
	local back = {}
	for _, name in covered do
		local okShown, shownNow = pcall(us.IsShown, us, name)
		local gui = screenGui(us, name)
		if okShown and shownNow == true and gui ~= nil then
			gui.Enabled = true
			table.insert(back, name)
		end
	end
	if #covered > 0 then
		note("gave back " .. table.concat(back, ",") .. " of " .. table.concat(covered, ","))
	end
end

-- a lime wipe (the SPAWN / menu wipe) with `onCovered` under its cover; false = none could play
local function wipe(onCovered: () -> ()): boolean
	if env.Wipe ~= nil then
		return (env.Wipe :: any)(onCovered)
	end
	local ok, played = pcall(function(): boolean
		local folder = controllers()
		local usModule = if folder ~= nil then folder:FindFirstChild("UiScreens") else nil
		local openWipe = if usModule ~= nil then usModule:FindFirstChild("OpenWipe") else nil
		local us = uiScreens()
		if openWipe == nil or us == nil then
			return false
		end
		local OpenWipe = require(openWipe) :: any
		local screen = us:Get("InkSplatterScreen")
		if screen == nil or not OpenWipe.CanOpen(screen) then
			return false
		end
		return OpenWipe.Open(screen, onCovered, nil, { Color = TeleportScreen.Lime }) == true
	end)
	return ok and played == true
end

------------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------------

function TeleportScreen.Prepare(hint: any): ScreenGui?
	local LS = loadingScreen()
	if LS == nil or type(LS.NewTeleport) ~= "function" then
		return nil
	end
	local h = withNames(hint)
	state.Hint = h
	local live = state.Live
	if live ~= nil and not live:IsDone() then
		live:SetHint(h)
		refresh()
		return state.TravelGui
	end
	local screen = state.Travel
	if screen == nil or screen:IsDone() then
		screen = LS.NewTeleport({
			Hint = h,
			Detached = true,
			Manual = true,
			ViewSize = viewSize(),
			Dev = state.Dev,
			Line = state.Line or tipFor(h),
		})
		if screen == nil then
			return nil
		end
		state.Travel = screen
		state.Dev = screen:DevId()
		state.Line = screen:Line()
		for t = 0, 3, 0.1 do
			screen:StepAt(t) -- landed, solid, the bar at its travel fill
		end
	else
		screen:SetHint(h)
	end
	local ok, snap = pcall(function(): ScreenGui?
		return screen:Snapshot({ Prepared = true }) -- nobody saw it: no ShownAt (the arrival counts its own 10 s)
	end)
	if not ok or snap == nil then
		warn("[TeleportScreen] prepare failed: " .. tostring(snap))
		return nil
	end
	setTravel(snap :: ScreenGui)
	preload(snap :: ScreenGui)
	note("prepared " .. tostring(h.QueueId or h.Kind))
	return snap
end

function TeleportScreen.Show(hint: any?): boolean
	local live = state.Live
	if live ~= nil and not live:IsDone() then
		if hint ~= nil then
			state.Hint = withNames(hint)
			live:SetHint(state.Hint)
			refresh()
		end
		return true
	end
	local LS = loadingScreen()
	if LS == nil or type(LS.NewTeleport) ~= "function" then
		return false
	end
	local h = withNames(hint or state.Hint)
	state.Hint = h
	local ok, screen = pcall(LS.NewTeleport, {
		Hint = h,
		Dev = state.Dev,
		Line = state.Line or tipFor(h),
		Parent = parent(),
		Manual = env.Manual == true,
	})
	if not ok or screen == nil then
		warn("[TeleportScreen] show failed: " .. tostring(screen))
		return false
	end
	state.Live = screen
	state.Dev = screen:DevId()
	state.Line = screen:Line()
	state.Phase = if h.Kind == "Return" then "Returning" else "Teleporting"
	if state.Travel ~= nil then
		state.Travel:Destroy()
		state.Travel = nil
	end
	coverScreens()
	refresh()
	if env.Manual ~= true then
		startRefresh()
	end
	note("shown " .. tostring(h.QueueId or h.Kind))
	return true
end

-- A lime wipe, then Show under its cover (the match server's RETURNING TO LOBBY: MatchTripController). true = shown
-- (or showing once the ink covers).
function TeleportScreen.ShowUnderWipe(hint: any?): boolean
	if TeleportScreen.IsShown() then
		return true
	end
	local done = false
	local played = wipe(function()
		done = true
		TeleportScreen.Show(hint)
	end)
	if not played and not done then
		return TeleportScreen.Show(hint)
	end
	return true
end

function TeleportScreen.SetPhase(phase: string, info: any?)
	state.Phase = phase
	note("phase " .. tostring(phase))
	if phase == "Failed" then
		-- the lime wipe covers, the screen goes and the lobby's screens come back under it, the hole opens on them;
		-- info.OnCovered runs right then, still under the ink (MatchmakingController lands its banner there)
		local onCovered = if type(info) == "table" and type(info.OnCovered) == "function" then info.OnCovered else nil
		local hidden = false
		local function swap()
			hidden = true
			TeleportScreen.Hide()
			if onCovered ~= nil then
				local ok, err = pcall(onCovered)
				if not ok then
					warn("[TeleportScreen] Failed OnCovered: " .. tostring(err))
				end
			end
		end
		local played = wipe(swap)
		if not played and not hidden then
			swap()
		end
		return
	end
	local live = state.Live
	if live == nil or live:IsDone() then
		return
	end
	if phase == "Joining" then
		live:SetSolid(true)
		live:SetNote(nil)
	elseif phase == "Retry" then
		live:SetSolid(false)
		local texts = v2()
		live:SetNote(if texts ~= nil and type(texts.RetryNote) == "string" then texts.RetryNote else TeleportScreen.RetryNote)
	elseif phase == "Teleporting" then
		live:SetNote(nil)
		live:SetLabel("TELEPORTING")
	elseif phase == "Returning" then
		live:SetLabel("RETURNING TO LOBBY")
	end
	refresh()
end

function TeleportScreen.Hide(_options: any?)
	stopRefresh()
	local live = state.Live
	state.Live = nil
	if live ~= nil and not live:IsDone() then
		live:Destroy()
	end
	if state.Travel ~= nil then
		state.Travel:Destroy()
		state.Travel = nil
	end
	restoreScreens()
	state.Phase = nil
	note("hidden")
end

function TeleportScreen.IsShown(): boolean
	local live = state.Live
	return live ~= nil and not live:IsDone()
end

-- (the Studio trip) hold the live frame: nothing runs between servers
function TeleportScreen.Freeze(on: boolean)
	local live = state.Live
	if live ~= nil and not live:IsDone() then
		live:Freeze(on)
	end
end

-- (the Studio trip) pose and stop the live screen and hand its gui over: the arrival screen takes over from it (and
-- destroys it). The covered screens go back to their owners under that opaque gui: whatever the trip's flow wants
-- shown by now (the lobby LobbyController presented on the way back) is up again, the rest stays off.
function TeleportScreen.Handoff(): ScreenGui?
	local live = state.Live
	if live == nil or live:IsDone() then
		return nil
	end
	stopRefresh()
	local gui = live:Handoff()
	state.Live = nil
	restoreScreens()
	state.Phase = nil
	note("handed off")
	return gui
end

function TeleportScreen.Inspect(): { [string]: any }
	local live = state.Live
	local travel = state.TravelGui
	return {
		Shown = TeleportScreen.IsShown(),
		Phase = state.Phase,
		Hint = state.Hint,
		Dev = state.Dev,
		Line = state.Line,
		Hidden = table.clone(state.Hidden),
		Prepared = state.Travel ~= nil,
		Sets = state.Sets,
		Travel = if travel ~= nil then {
			Name = travel.Name,
			ShownAt = travel:GetAttribute("ShownAt"),
			Label = travel:GetAttribute("TeleportLabel"),
			Status = travel:GetAttribute("TeleportStatus"),
			Fill = travel:GetAttribute("TeleportFill"),
			DotsFrame = travel:GetAttribute("TeleportDotsFrame"),
		} else nil,
		Live = if live ~= nil and not live:IsDone() then live:Inspect() else nil,
		Log = table.clone(state.Log),
	}
end

-- specs: the live screen (StepAt it with env.Manual), one cover pass, fakes for what it uses, and a clean slate
function TeleportScreen._live(): any
	return state.Live
end

function TeleportScreen._cover()
	if TeleportScreen.IsShown() then
		coverScreens()
	end
end

function TeleportScreen._setEnv(fakes: Env?)
	env = fakes or {}
end

function TeleportScreen._reset()
	stopRefresh()
	if state.Live ~= nil and not state.Live:IsDone() then
		state.Live:Destroy()
	end
	if state.Travel ~= nil then
		state.Travel:Destroy()
	end
	if state.TravelGui ~= nil then
		(state.TravelGui :: ScreenGui):Destroy()
	end
	state.Live = nil
	state.Travel = nil
	state.TravelGui = nil
	state.Hint = nil
	state.Dev = nil
	state.Line = nil
	state.Hidden = {}
	state.Phase = nil
	state.Sets = 0
	state.Log = {}
end

return TeleportScreen
