--!strict
--[[
	TitleController — where titles show on the client (titles build, helper B2, 2026-10-12;
	reference/titles/build/CONTRACT.md §5, PLAN.md §4.2 / §4.3). Titles are drawn by B1's renderer
	(Client.UI.Titles.TitleRender, CONTRACT §3, looked up lazily: without it every surface keeps its plain name and
	nothing breaks). This unit only places them:
	  * OverheadTitles  above heads in a match (pooled BillboardGuis, the hiding rules and the LOD of CONTRACT §5);
	  * RowTitles       the TAB leaderboard's rows (LeaderboardScreen asks for a board: :RowBoard());
	  * LobbyTitle      the lobby: a title over every walker on the walkable plate (LobbyController.LobbyWalk.current():
	                    GetWalkers(), each player's TitleId attribute), or your own over the pedestal puppet
	                    (LobbyView.current():GetAvatar()); while a lobby view runs, no match titles show.
	TitleMount wraps one render per surface. ONE RenderStepped connection steps every title (renders draw at
	<= 30 Hz); the graphics level (UserGameSettings.SavedQualityLevel 1-3 = low: no Full detail) is read once a second.

	Public:
	  TitleController:MountRow(container, titleId, name, ink?) -> handle?    a "Row" render in a name cell
	  TitleController:MountOverhead(attachment, titleId, name, ink?) -> handle?   an "Overhead" billboard on it
	      handle = TitleMount.Handle: :SetShown(bool), :Destroy() (and :SetLod / :SetCam / :Restart / :Inspect);
	      nil when `titleId` is not a title or the renderer is missing. Handles are stepped by the render loop.
	  TitleController:GetTitle(combatantId) -> string?   the record's TitleId (nil = none)
	  TitleController.IsTitle(id) -> boolean   (TitleConfig.IsTitle when TitleConfig is there, else any non-empty id)
	  TitleController:RowBoard() -> RowTitles   (LeaderboardScreen)
	  TitleController:Step(dt)   the render loop's body (specs and previews call it by hand)
	  TitleController:UseRender(module?)   specs / previews: a stand-in renderer (nil = the real one)
	  TitleController:Inspect()   TitleController:Stop()   (specs)
	Studio only (running): TitleController.DevBridge (BindableFunction): "State" -> :Inspect().
	Reads Keys.CombatantAttributes.TitleId / Keys.PlayerAttributes.TitleId ("TitleId" until Keys has them).
	(2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's SHOW NAMETAGS off: no titles
	over other players' heads (OverheadTitles and LobbyTitle's Unnamed; SettingsController.Readers), within a refresh.
	Nothing yields in require, Init or Start; requiring has no side effects.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local LobbyTitle = require(script.LobbyTitle)
local OverheadTitles = require(script.OverheadTitles)
local RowTitles = require(script.RowTitles)
local TitleMount = require(script.TitleMount)
-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, readers = pcall(require, module)
	return if ok then readers else nil
end)()

type Handle = TitleMount.Handle

local TitleController = {
	Name = "TitleController",
	Dependencies = { "CharacterVisualController" } :: { string },
}

TitleController.TitleAttribute = ((Keys.CombatantAttributes :: any).TitleId or "TitleId") :: string
TitleController.PlayerTitleAttribute = ((Keys.PlayerAttributes :: any).TitleId or "TitleId") :: string
TitleController.FolderName = "Titles" -- PlayerGui folder for the billboards
TitleController.RenderRetry = 2 -- seconds between looks for a missing renderer

local renderOverride: any = nil
local renderModule: any = nil
local renderLookedAt = -math.huge
local configModule: any = nil
local live: { [Handle]: boolean } = {} -- handles from MountRow / MountOverhead
local overhead: OverheadTitles.OverheadTitles? = nil
local lobby: LobbyTitle.LobbyTitle? = nil
local connection: RBXScriptConnection? = nil
local started = false
local bridge: BindableFunction? = nil
local folder: Folder? = nil
local quality: number? = nil
local qualityAt = -math.huge
local stepWarned = false

------------------------------------------------------------------------------------------------
-- Lookups
------------------------------------------------------------------------------------------------

-- B1's renderer: Client.UI.Titles.TitleRender (a stand-in from UseRender wins). Missing: looked for again later.
local function findRender(): any
	if renderOverride ~= nil then
		return renderOverride
	end
	if renderModule ~= nil then
		return renderModule
	end
	local now = os.clock()
	if now - renderLookedAt < TitleController.RenderRetry then
		return nil
	end
	renderLookedAt = now
	local client = script.Parent.Parent
	local ui = if client ~= nil then client:FindFirstChild("UI") else nil
	local titles = if ui ~= nil then ui:FindFirstChild("Titles") else nil
	local module = if titles ~= nil then titles:FindFirstChild("TitleRender") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require :: any)(module)
	end)
	if ok and type(result) == "table" and type(result.new) == "function" then
		renderModule = result
		return result
	end
	warn("[Titles] TitleRender could not be loaded: " .. tostring(result))
	return nil
end

local function config(): any
	if configModule ~= nil then
		return configModule
	end
	local configs = ReplicatedStorage:FindFirstChild("Shared")
	configs = if configs ~= nil then configs:FindFirstChild("Config") else nil
	local found = if configs ~= nil then configs:FindFirstChild("TitleConfig") else nil
	if found == nil or not found:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(function(): any
		return (require :: any)(found)
	end)
	if ok and type(value) == "table" then
		configModule = value
		return value
	end
	return nil
end

function TitleController.IsTitle(id: any): boolean
	if type(id) ~= "string" or id == "" then
		return false
	end
	local titles = config()
	if titles ~= nil and type(titles.IsTitle) == "function" then
		local ok, result = pcall(titles.IsTitle, id)
		return ok and result == true
	end
	return true
end

local function sizeClass(id: string): string?
	local titles = config()
	local byId = if titles ~= nil then titles.ById else nil
	local entry = if type(byId) == "table" then byId[id] else nil
	local class = if type(entry) == "table" then entry.SizeClass else nil
	return if type(class) == "string" then class else nil
end

-- The saved Roblox graphics level 1..10 (nil = Automatic), read at most once a second.
local function qualityLevel(): number?
	local now = os.clock()
	if now - qualityAt < 1 then
		return quality
	end
	qualityAt = now
	local ok, level = pcall(function(): number
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	quality = if ok and type(level) == "number" and level >= 1 and level <= 10 then level else nil
	return quality
end

local function lowGraphics(): boolean
	local level = qualityLevel()
	return level ~= nil and level <= OverheadTitles.LowQuality
end

-- PlayerGui.Titles (made when first needed, again if it went away); nil outside a client.
local function billboardParent(): Instance?
	local current = folder
	if current ~= nil and current.Parent ~= nil then
		return current
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui == nil then
		return nil
	end
	local made = Instance.new("Folder")
	made.Name = TitleController.FolderName
	made.Archivable = false
	made.Parent = playerGui
	folder = made
	return made
end

local function track(handle: Handle): Handle
	live[handle] = true
	handle.OnDestroy = function(gone: any)
		live[gone] = nil
	end
	return handle
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function TitleController:MountRow(container: GuiObject, titleId: string, name: string, ink: Color3?): Handle?
	if typeof(container) ~= "Instance" or not TitleController.IsTitle(titleId) then
		return nil
	end
	local Render = findRender()
	if Render == nil then
		return nil
	end
	local handle = TitleMount.row(Render, container, titleId, name, ink, if lowGraphics() then "Lite" else "Full")
	return if handle ~= nil then track(handle) else nil
end

function TitleController:MountOverhead(attachment: Attachment, titleId: string, name: string, ink: Color3?): Handle?
	if not TitleController.IsTitle(titleId) then
		return nil
	end
	local Render = findRender()
	if Render == nil then
		return nil
	end
	local handle = TitleMount.overhead(Render, billboardParent(), titleId, name, ink, sizeClass(titleId))
	if handle == nil then
		return nil
	end
	handle:SetAdornee(attachment)
	handle:SetLod(if lowGraphics() then "Lite" else "Full")
	handle:SetShown(true)
	return track(handle)
end

function TitleController:GetTitle(combatantId: number): string?
	local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if records ~= nil then records:FindFirstChild(tostring(combatantId)) else nil
	local value = if record ~= nil then record:GetAttribute(TitleController.TitleAttribute) else nil
	return if TitleController.IsTitle(value) then value else nil
end

function TitleController:RowBoard(): RowTitles.RowTitles
	return RowTitles.new({
		Mount = function(cell: GuiObject, titleId: string, name: string, ink: Color3?): Handle?
			return TitleController:MountRow(cell, titleId, name, ink)
		end,
		IsTitle = TitleController.IsTitle,
	})
end

function TitleController:UseRender(module: any)
	renderOverride = module
	renderModule = nil
	renderLookedAt = -math.huge
end

local function stepAll(dt: number)
	local current = overhead
	if current ~= nil then
		current:Step(dt)
	end
	local pedestal = lobby
	if pedestal ~= nil then
		pedestal:Step(dt)
	end
	local rowLod: TitleMount.Lod = if lowGraphics() then "Lite" else "Full"
	for handle in live do
		if handle.Destroyed then
			live[handle] = nil
			continue
		end
		if handle.Kind == "Row" then
			handle:SetLod(rowLod)
		end
		handle:Step(dt)
	end
end

-- One frame: the overhead pass, the lobby title, every mounted handle. Rows follow the graphics level too.
function TitleController:Step(dt: number)
	local ok, problem = pcall(stepAll, dt)
	if not ok and not stepWarned then
		stepWarned = true
		warn("[Titles] step failed: " .. tostring(problem))
	end
end

------------------------------------------------------------------------------------------------
-- Lifecycle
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
	bindable.OnInvoke = function(command: any): any
		if command ~= "State" then
			error("TitleController DevBridge: unknown command " .. tostring(command), 0)
		end
		return TitleController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

function TitleController:Init() end

function TitleController:Start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	if player == nil then
		return -- Edit mode / server: nothing to place
	end
	local CharacterVisualController = require(script.Parent.CharacterVisualController) :: any
	-- the lobby views: LobbyController.LobbyWalk (the walkable plate; may be missing) and LobbyView (the pedestal),
	-- found lazily and guarded (another session owns them)
	local views: { [string]: any } = {}
	local lookedAt: { [string]: number } = {}
	local function viewModule(name: string): any
		local found = views[name]
		if found ~= nil then
			return if found == false then nil else found
		end
		local now = os.clock()
		if now - (lookedAt[name] or -math.huge) < TitleController.RenderRetry then
			return nil
		end
		lookedAt[name] = now
		local lobbyFolder = script.Parent:FindFirstChild("LobbyController")
		local module = if lobbyFolder ~= nil then lobbyFolder:FindFirstChild(name) else nil
		if module == nil or not module:IsA("ModuleScript") then
			return nil -- not there (yet): looked for again later
		end
		local ok, result = pcall(function(): any
			return (require :: any)(module)
		end)
		views[name] = if ok and type(result) == "table" and type(result.current) == "function" then result else false
		return if views[name] == false then nil else views[name]
	end
	local function currentOf(name: string): any
		local module = viewModule(name)
		if module == nil then
			return nil
		end
		local ok, view = pcall(module.current)
		return if ok then view else nil
	end
	local function lobbyView(): any
		return currentOf("LobbyWalk") or currentOf("LobbyView")
	end
	local function playerOf(userId: number?, isLocal: boolean): Player?
		if isLocal then
			return player
		end
		if type(userId) ~= "number" then
			return nil
		end
		local ok, found = pcall(Players.GetPlayerByUserId, Players, userId)
		return if ok then found else nil
	end
	-- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) the player turned names over heads off
	local function unnamed(): boolean
		return SettingsReaders ~= nil and SettingsReaders.flag("ShowNametags", true) == false
	end
	overhead = OverheadTitles.new({
		Attachment = function(id: number, name: string): Attachment?
			return CharacterVisualController:GetAttachment(id, name)
		end,
		Root = function(id: number): BasePart?
			local model = CharacterVisualController:GetPuppet(id)
			return if model ~= nil then model.PrimaryPart else nil
		end,
		Parent = billboardParent,
		Render = findRender,
		IsTitle = TitleController.IsTitle,
		SizeClass = sizeClass,
		Quality = qualityLevel,
		Suppressed = function(): boolean
			return lobbyView() ~= nil
		end,
		Unnamed = unnamed, -- (2026-11-18) SHOW NAMETAGS
		Attribute = TitleController.TitleAttribute,
	})
	lobby = LobbyTitle.new({
		View = lobbyView,
		TitleOf = function(userId: number?, isLocal: boolean): any
			local who = playerOf(userId, isLocal)
			return if who ~= nil then who:GetAttribute(TitleController.PlayerTitleAttribute) else nil
		end,
		NameOf = function(userId: number?, isLocal: boolean): string?
			local who = playerOf(userId, isLocal)
			return if who ~= nil then who.DisplayName else nil
		end,
		Parent = billboardParent,
		Render = findRender,
		IsTitle = TitleController.IsTitle,
		SizeClass = sizeClass,
		Quality = qualityLevel,
		Unnamed = unnamed, -- (2026-11-18) SHOW NAMETAGS: other walkers' titles
	})
	connection = RunService.RenderStepped:Connect(PerfProbe.Wrap("TitleController", function(dt: number)
		TitleController:Step(dt)
	end))
	installDevBridge()
end

-- Specs: everything back to the start.
function TitleController:Stop()
	local current = connection
	connection = nil
	if current ~= nil then
		current:Disconnect()
	end
	if overhead ~= nil then
		(overhead :: OverheadTitles.OverheadTitles):Destroy()
		overhead = nil
	end
	if lobby ~= nil then
		(lobby :: LobbyTitle.LobbyTitle):Destroy()
		lobby = nil
	end
	local handles = {}
	for handle in live do
		table.insert(handles, handle)
	end
	for _, handle in handles do
		handle:Destroy()
	end
	table.clear(live)
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	if folder ~= nil then
		(folder :: Folder):Destroy()
		folder = nil
	end
	renderOverride = nil
	renderModule = nil
	renderLookedAt = -math.huge
	stepWarned = false
	started = false
end

function TitleController:Inspect(): { [string]: any }
	local count = 0
	local rows = 0
	for handle in live do
		count += 1
		if handle.Kind == "Row" then
			rows += 1
		end
	end
	return {
		Started = started,
		Render = findRender() ~= nil,
		Config = config() ~= nil,
		Quality = qualityLevel(),
		Mounted = count,
		Rows = rows,
		Overhead = if overhead ~= nil then (overhead :: OverheadTitles.OverheadTitles):Inspect() else nil,
		Lobby = if lobby ~= nil then (lobby :: LobbyTitle.LobbyTitle):Inspect() else nil,
	}
end

return TitleController
