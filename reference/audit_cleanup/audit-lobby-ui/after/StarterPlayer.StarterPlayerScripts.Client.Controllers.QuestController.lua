--!strict
--[[
	QuestController — the weekly quests on the client (reference/quests/PLAN.md §6.2, CONTRACT.md §6): fills the TAB
	board's Quests panel (LeaderboardQuestsScreen.Screen.Quests; the UI tweening session owns the rest of that screen,
	its visibility and the TAB key) from the profile view's Quests (PlayerDataSync, CONTRACT.md §2). The panel's look
	and rules live in the child QuestPanel; the quest moments other parts show (the eruption, the HUD call-out, the
	lobby coin counter's hold) go through the child QuestEvents (no controller requires).

	  * Data: Net PlayerDataSync (listened in Init, so the first view is not missed). A view without Quests (the
	    server side not there yet) is "no quests": the rows hide, the countdown still runs.
	  * Screen: bound when UiScreens has it, at Start or later (UiScreens.Bound), never an error when it never comes
	    (an older place, a rolled-back import). The starting look is written at bind, before any fade records it.
	  * Every frame while the screen shows (its ScreenGui enabled, the panel visible): the bars' springs and pulses,
	    and the countdown once a second (workspace:GetServerTimeNow()).
	Public: :GetQuests() -> the latest Quests view (or nil)   :GetPanel() -> QuestPanel.Panel?   :Inspect()
	        :SetQuests(quests?) (specs / previews: as if the server sent it)
	Studio only: QuestController.DevBridge (BindableFunction): "State", "Inject" <Quests view>, "Clear"; (2026-10-11)
	"Toast" { Amount?, Kind?, Text?, Lobby?, DoneAfter? } (a preview banner; pays nothing), "ToastState", "ToastClear",
	"ToastFrame" (frame-by-frame captures: { Start = true, Amount?, DoneAt? } a preview banner on a manual clock at 0,
	{ T = s } moves that clock, {} hands the banner back to real time).
	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) The child QuestToast shows each of the player's own
	completed quests on QuestCompletedScreen (the Figma "Quest Completed" banner, in front of everything): it starts
	with the coin eruption (QuestEvents.Started), holds 3-5 s, closes on its check and zooms into the top right; in a
	round the HUD's score bar and kill bar (the screen's CoverParts) step aside meanwhile. Bound like the panel
	(UiScreens), stepped every frame; while it is bound QuestEvents.hasBanner() is true and the HUD's own QUEST
	COMPLETE! call-out stands down.
	Nothing yields in require, Init or Start.
	Owner: weekly quests build, client helper, 2026-10-10.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local UiScreens = require(script.Parent.UiScreens)

local QuestPanel = require(script.QuestPanel)
local QuestEvents = require(script.QuestEvents)
local QuestToast = require(script.QuestToast) -- (2026-10-11, quest banner)

local QuestController = {
	Name = "QuestController",
	Dependencies = { "UiScreens" } :: { string },
}

-- The screen's name in UiScreens (= its template's name in StarterGui.UI; Keys.UiScreens names it once registered).
QuestController.ScreenName = ((Keys.UiScreens :: any).LeaderboardQuestsScreen or "LeaderboardQuestsScreen") :: string
-- (2026-10-11, quest banner) the "Quest Completed" banner's screen
QuestController.ToastScreenName = ((Keys.UiScreens :: any).QuestCompletedScreen or "QuestCompletedScreen") :: string

local log = Log.new("QuestController")

local connections: { any } = {}
local panel: QuestPanel.Panel? = nil
local screenGui: ScreenGui? = nil
local questsFrame: GuiObject? = nil
local quests: any = nil -- the latest Quests view
local listening = false
local started = false
local bridge: BindableFunction? = nil
-- (2026-10-11, quest banner)
local toast: QuestToast.Toast? = nil
local toastGui: ScreenGui? = nil
local pendingToasts: { { Kind: string, Info: any, Key: string? } } = {} -- quest moments before the bind
local previews = 0
local stepWarnings = 0
local toastClock: number? = nil -- (Studio DevBridge "ToastFrame") a manual clock for frame-by-frame captures
local ROUND_END_SCREENS = { "MVPWinnerScreen", "JudgingMeterScreen", "Top5PlayersScreen", "ResultsScreen", "JudgingScreen" }

local function serverNow(): number
	local ok, now = pcall(function(): number
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" then now else os.time()
end

local function onProfile(payload: any)
	if type(payload) ~= "table" then
		return
	end
	quests = if type(payload.Quests) == "table" then payload.Quests else nil
	if panel ~= nil then
		(panel :: QuestPanel.Panel):SetData(quests, serverNow())
	end
end

-- The panel shows: its ScreenGui is enabled and every frame up to it is visible.
local function isShowing(): boolean
	local gui = screenGui
	local frame = questsFrame
	if gui == nil or frame == nil or not gui.Enabled or gui.Parent == nil then
		return false
	end
	local node: Instance? = frame
	while node ~= nil and node ~= gui do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return true
end

local function bind(gui: ScreenGui?)
	if gui == nil or panel ~= nil then
		return
	end
	local ok, result = pcall(QuestPanel.bind, gui)
	if not ok then
		log:Warn("could not bind the quests panel: %s", tostring(result))
		return
	end
	if result == nil then
		log:Warn("%s has no Screen.Quests.Panel: the quests panel stays empty", QuestController.ScreenName)
		return
	end
	local bound = result :: QuestPanel.Panel
	panel = bound
	screenGui = gui
	local screen = gui:FindFirstChild("Screen")
	local frame = (if screen ~= nil then screen:FindFirstChild("Quests") else nil) or gui:FindFirstChild("Quests", true)
	questsFrame = if frame ~= nil and frame:IsA("GuiObject") then frame else nil
	bound:SetData(quests, serverNow())
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the banner's and the panel's steps are functions made once (they
-- were two new closures every Heartbeat); each pcall still covers the same calls (the panel's arguments included)
local function stepBanner(banner: any)
	banner:Step(toastClock or os.clock())
end

local function stepPanel(current: any, dt: number)
	current:Step(dt, serverNow(), isShowing())
end

local function onStep(dt: number)
	local banner = toast -- (2026-10-11, quest banner)
	if banner ~= nil then
		local ok, err = pcall(stepBanner, banner)
		if not ok and stepWarnings < 3 then
			stepWarnings += 1
			log:Warn("quest banner step failed: %s", tostring(err))
		end
	end
	local current = panel
	if current == nil then
		return
	end
	local ok, err = pcall(stepPanel, current, dt)
	if not ok then
		log:Warn("panel step failed: %s", tostring(err))
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, quest banner) QuestToast on QuestCompletedScreen
------------------------------------------------------------------------------------------------

-- The round-end show started: a round's banner leaves early (never a lobby banner's).
local function roundEnding(lobby: boolean): boolean
	if lobby then
		return false
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if phase == "Ended" or phase == "Results" then
		return true
	end
	for _, name in ROUND_END_SCREENS do
		if UiScreens:IsShown(name) then
			return true
		end
	end
	return false
end

-- The HUD screen whose parts the banner covers (the banner screen's CoverScreen attribute), shown or not.
local function coverRoot(): Instance?
	local gui = toastGui
	local name = if gui ~= nil then gui:GetAttribute("CoverScreen") else nil
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local hud = UiScreens:Get(name)
	if hud == nil then
		return nil
	end
	return hud:FindFirstChild("Screen") or hud
end

local function bindToast(gui: ScreenGui?)
	if gui == nil or toast ~= nil then
		return
	end
	local name = QuestController.ToastScreenName
	local ok, result = pcall(QuestToast.bind, gui, {
		Show = function()
			UiScreens:Show(name, { Transition = "None", Sound = false })
		end,
		Hide = function()
			UiScreens:Hide(name, { Transition = "None", Sound = false })
		end,
		CoverRoot = coverRoot,
		Interrupted = roundEnding,
		Reduced = function(): boolean
			return UiScreens.Fx.IsReducedMotion()
		end,
	})
	if not ok then
		log:Warn("could not bind the quest banner: %s", tostring(result))
		return
	end
	if result == nil then
		log:Warn("%s has no Screen.Banner (Glow, Plate, Clip.Content, Check): no quest banner", name)
		return
	end
	local bound = result :: QuestToast.Toast
	toast = bound
	toastGui = gui
	QuestEvents.setBanner(true)
	local now = os.clock()
	for _, moment in pendingToasts do
		if moment.Kind == "Start" then
			bound:Queue(moment.Info, now)
		elseif moment.Key ~= nil then
			bound:Done(moment.Key :: string, now)
		end
	end
	table.clear(pendingToasts)
end

local function onQuestStarted(info: any)
	local bound = toast
	if bound ~= nil then
		bound:Queue(info, os.clock())
	elseif #pendingToasts < 8 then
		table.insert(pendingToasts, { Kind = "Start", Info = info, Key = nil })
	end
end

local function onQuestFinished(key: string)
	local bound = toast
	if bound ~= nil then
		bound:Done(key, os.clock())
	elseif #pendingToasts < 8 then
		table.insert(pendingToasts, { Kind = "Done", Info = nil, Key = key })
	end
end

-- Studio previews: the banner as if a quest paid data.Amount (no coins move; the coins are "in" after DoneAfter s).
local function previewToast(data: any): boolean
	local bound = toast
	if bound == nil or type(data) ~= "table" then
		return false
	end
	previews += 1
	local key = "Preview:" .. previews
	local now = os.clock()
	local queued = bound:Queue({
		Key = key,
		Text = if type(data.Text) == "string" then data.Text else "Preview quest",
		Amount = if type(data.Amount) == "number" then data.Amount else 500,
		Kind = if type(data.Kind) == "string" then data.Kind else "Coins",
		Lobby = data.Lobby == true,
	}, now)
	local after = if type(data.DoneAfter) == "number" then data.DoneAfter else 0
	if after <= 0 then
		bound:Done(key, now)
	else
		task.delay(after, function()
			local current = toast
			if current ~= nil then
				current:Done(key, os.clock())
			end
		end)
	end
	return queued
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
		if command == "Inject" then
			QuestController:SetQuests(argument)
		elseif command == "Clear" then
			QuestController:SetQuests(nil)
		elseif command == "Toast" then
			previewToast(argument)
		elseif command == "ToastFrame" then
			local bound = toast
			local args = if type(argument) == "table" then argument else {}
			if bound ~= nil then
				if args.Start == true then
					bound:Clear()
					toastClock = 0
					previews += 1
					local key = "Frame:" .. previews
					local amount = if type(args.Amount) == "number" then args.Amount else 500
					bound:Queue({ Key = key, Text = "Preview quest", Amount = amount, Kind = "Coins" }, 0)
					bound:Done(key, if type(args.DoneAt) == "number" then args.DoneAt else 2.8)
					bound:Step(0)
				elseif type(args.T) == "number" then
					toastClock = args.T
					bound:Step(args.T)
				else
					toastClock = nil
					bound:Clear()
				end
			end
		elseif command == "ToastClear" then
			if toast ~= nil then
				(toast :: QuestToast.Toast):Clear()
			end
		elseif command ~= "State" and command ~= "ToastState" then
			error("QuestController DevBridge: unknown command " .. tostring(command), 0)
		end
		return QuestController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function QuestController:Init()
	if listening then
		return
	end
	listening = true
	local ok, connection = pcall(Net.Client.On, "PlayerDataSync", onProfile)
	if ok then
		table.insert(connections, connection)
	else
		log:Warn("cannot listen to PlayerDataSync: %s", tostring(connection))
	end
end

function QuestController:Start()
	if started then
		return
	end
	started = true
	local name = QuestController.ScreenName
	local toastName = QuestController.ToastScreenName
	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it
	bind(UiScreens:Get(name))
	bindToast(UiScreens:Get(toastName))
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name then
			bind(UiScreens:Get(name))
		elseif boundName == toastName then
			bindToast(UiScreens:Get(toastName))
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		bind(UiScreens:Get(name))
		bindToast(UiScreens:Get(toastName))
	end))
	-- (2026-10-11, quest banner) the eruption's moments drive the banner
	table.insert(connections, QuestEvents.Started:Connect(onQuestStarted))
	table.insert(connections, QuestEvents.Finished:Connect(onQuestFinished))
	if Players.LocalPlayer ~= nil then
		table.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap("QuestController", onStep)))
	end
	installDevBridge()
end

-- Specs: everything back to the start.
function QuestController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	if panel ~= nil then
		(panel :: QuestPanel.Panel):Destroy()
		panel = nil
	end
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	if toast ~= nil then
		(toast :: QuestToast.Toast):Destroy()
		toast = nil
	end
	toastGui = nil
	table.clear(pendingToasts)
	QuestEvents.setBanner(false)
	screenGui = nil
	questsFrame = nil
	quests = nil
	listening = false
	started = false
end

function QuestController:GetQuests(): any
	return quests
end

function QuestController:GetPanel(): QuestPanel.Panel?
	return panel
end

function QuestController:SetQuests(view: any)
	onProfile({ Quests = view })
end

function QuestController:Inspect(): { [string]: any }
	return {
		Bound = panel ~= nil,
		Screen = QuestController.ScreenName,
		Showing = isShowing(),
		Quests = quests ~= nil,
		Panel = if panel ~= nil then (panel :: QuestPanel.Panel):Inspect() else nil,
		Toast = if toast ~= nil then (toast :: QuestToast.Toast):Inspect() else nil, -- (2026-10-11, quest banner)
	}
end

return QuestController
