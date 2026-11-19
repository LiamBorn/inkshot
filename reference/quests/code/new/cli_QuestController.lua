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
	Studio only: QuestController.DevBridge (BindableFunction): "State", "Inject" <Quests view>, "Clear".
	Nothing yields in require, Init or Start.
	Owner: weekly quests build, client helper, 2026-10-10.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local UiScreens = require(script.Parent.UiScreens)

local QuestPanel = require(script.QuestPanel)

local QuestController = {
	Name = "QuestController",
	Dependencies = { "UiScreens" } :: { string },
}

-- The screen's name in UiScreens (= its template's name in StarterGui.UI; Keys.UiScreens names it once registered).
QuestController.ScreenName = ((Keys.UiScreens :: any).LeaderboardQuestsScreen or "LeaderboardQuestsScreen") :: string

local log = Log.new("QuestController")

local connections: { any } = {}
local panel: QuestPanel.Panel? = nil
local screenGui: ScreenGui? = nil
local questsFrame: GuiObject? = nil
local quests: any = nil -- the latest Quests view
local listening = false
local started = false
local bridge: BindableFunction? = nil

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

local function onStep(dt: number)
	local current = panel
	if current == nil then
		return
	end
	local ok, err = pcall(function()
		current:Step(dt, serverNow(), isShowing())
	end)
	if not ok then
		log:Warn("panel step failed: %s", tostring(err))
	end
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
		elseif command ~= "State" then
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
	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it
	bind(UiScreens:Get(name))
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name then
			bind(UiScreens:Get(name))
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		bind(UiScreens:Get(name))
	end))
	if Players.LocalPlayer ~= nil then
		table.insert(connections, RunService.Heartbeat:Connect(onStep))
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
	}
end

return QuestController
