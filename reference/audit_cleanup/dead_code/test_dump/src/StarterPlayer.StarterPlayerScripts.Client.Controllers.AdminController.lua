--!strict
--[[
	AdminController: the admin command bar (the "\" key), its result feed and the announcement banner.
	Owner: client helper, admin panel 2026-10-08. CONTRACT.md §3 (transport), §4.4 (Notify payloads), §7.

	* Gate: everything admin-only waits for the Player attribute IsAdmin == true, which only the server writes.
	  Nothing is ever sent before that (a non-admin's DebugCommand is reported as exploit evidence). Once it
	  is true the client pulls its catalog ({ Command = "Admin.catalog" }; one retry), and the bar works only
	  after a Notify AdminCatalog arrived. Studio's DevBridge "Catalog" can inject one for previews; sending
	  still needs IsAdmin.
	* Keys: "\" (UserInputService.InputBegan, KeyCode.BackSlash; not an InputConfig action: keyboard-only
	  actions break the Glyphs and CrossPlatform/Coverage specs) opens / closes the bar. It is ignored when
	  gameProcessed while another TextBox (Roblox chat) has focus; Roblox's UI-navigation toggle shares the key, so
	  gameProcessed alone doesn't count. While the box has focus,
	  InputBegan gives Up / Down (Ctrl: history) / Tab / Backspace; FocusLost gives Enter and Escape; a click
	  outside closes. InputController:SetCursorFree("AdminPanel", open) frees the mouse; ContextActionService
	  already ignores game keys while a TextBox has focus. Touch devices get a small round button.
	  (live check 2026-10-08) "\" is also Roblox's keyboard UI-navigation toggle, which selects a GUI object that
	  then captures the arrow and WASD keys. So whenever the bar handles "\", and while it is open, Roblox's
	  selection (GuiService.SelectedObject) is cleared on the next frame unless it lies inside the AdminPanel.
	  GuiNavigationEnabled / AutoSelectGuiEnabled are never touched (the menus use gamepad selection).
	* Requests: Net.Client.Fire("DebugCommand", { Command = "Admin.<name>", Args }), one in flight, 3 s timeout.
	  Notify AdminResult closes the bar with a green pill, or keeps it open (shake, red pill, the failed prompt
	  reopens). Notify AdminAnnouncement shows the banner to EVERY player, admin or not.
	* Name tags (nametags helper, 2026-10-08): the child NameTags draws the `nametags` command's tags (the local
	  player's AdminNameTags attribute, ReplicatedStorage's NameTagsForAll); GetState().NameTags inspects them.
	* Children: PanelModel (pure state), PanelView (the ScreenGui "AdminPanel"), Banner, NameTags. In Studio a
	  BindableFunction AdminController.DevBridge drives it for playtests:
	      Open, Close, Toggle, Type <text>, Key <Up|Down|Tab|Enter|Backspace|Escape|CtrlUp|CtrlDown>, Run,
	      State, Catalog <{ Commands } | { CatalogEntry }>, Result <{ Ok, Text, Lines?, Command? }>,
	      Announce <{ Text, From? }>
	Public: :Open() :Close() :Toggle() :IsOpen() :IsEnabled() :TypeText(text) :PressKey(name) :GetState()
	        :InjectCatalog(commands) :SetEffects(effects?) (specs; nil restores) :Stop() (specs)
	Nothing yields in require, Init or Start.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AdminUiConfig = require(ReplicatedStorage.Shared.Config.AdminUiConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local Banner = require(script.Banner)
local InputController = require(script.Parent.InputController)
local NameTags = require(script.NameTags)
local PanelModel = require(script.PanelModel)
local PanelView = require(script.PanelView)

type View = PanelView.View
type BannerT = Banner.Banner

export type Effects = {
	Fire: (name: string, payload: any) -> (),
	On: (name: string, handler: (payload: any) -> ()) -> any,
	GetLocalPlayer: () -> any,
	GetPlayerGui: () -> Instance?,
	InputBegan: any, -- RBXScriptSignal or a Signal: Connect(fn(input, gameProcessed))
	GetFocusedTextBox: () -> TextBox?,
	IsKeyDown: (keyCode: Enum.KeyCode) -> boolean,
	SetCursorFree: (free: boolean) -> (),
	GetDevice: () -> string,
	DeviceChanged: any, -- Signal<(device)>
	IsStudio: () -> boolean,
	BuildEnv: () -> { [string]: any },
	Delay: (seconds: number, fn: () -> ()) -> (),
	Now: () -> number,
	-- (live check 2026-10-08) Roblox's UI-navigation selection: SelectedObject + GetPropertyChangedSignal
	GuiService: any,
	Defer: (fn: () -> ()) -> (),
	-- (nametags, 2026-10-08) a puppet's named attachment (the EnemyBars lookup) and where NameTagsForAll lives
	GetAttachment: (combatantId: number, name: string) -> Attachment?,
	NameTagHost: () -> Instance?,
}

local CONFIG = AdminUiConfig
local log = Log.new("Admin")

local FALLBACK_PROTOCOL = {
	CommandPrefix = "Admin.",
	CatalogCommand = "Admin.catalog",
	Notify = { Catalog = "AdminCatalog", Result = "AdminResult", Announcement = "AdminAnnouncement" },
	Attributes = { IsAdmin = "IsAdmin" },
}

local protocolCache: any = nil

local function protocol(): any
	if protocolCache ~= nil then
		return protocolCache
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = if shared ~= nil then shared:FindFirstChild("Admin") else nil
	local module = if folder ~= nil then folder:FindFirstChild("AdminProtocol") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			protocolCache = result
			return result
		end
	end
	return FALLBACK_PROTOCOL
end

-- Client-side catalogs for the ArgTypes suggestions (looked up lazily; a missing one only thins the lists).
local catalogs: { [string]: any }? = nil

local function loadCatalogs(): { [string]: any }
	local loaded = catalogs
	if loaded ~= nil then
		return loaded
	end
	local found: { [string]: any } = {}
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local function try(path: { string }): any
		local node: Instance? = shared
		for _, name in path do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil and node:IsA("ModuleScript") then
			local ok, result = pcall(require, node)
			if ok then
				return result
			end
		end
		return nil
	end
	found.ItemCatalog = try({ "Config", "ItemCatalog" })
	found.ModeCatalog = try({ "Modes", "ModeCatalog" })
	-- the client has no MapService: the rotation's maps stand in for MapService:GetMapInfo
	local rotation = try({ "Config", "RotationConfig" })
	if type(rotation) == "table" and type(rotation.Maps) == "table" then
		local maps: { { [string]: any } } = {}
		for _, entry in rotation.Maps do
			if type(entry) == "table" and type(entry.MapId) == "string" then
				table.insert(maps, {
					Id = entry.MapId,
					DisplayName = entry.MapId,
					SupportedModes = if type(entry.Modes) == "table" then entry.Modes else { "*" },
					IsTestMap = false,
				})
			end
		end
		found.MapInfo = maps
	end
	catalogs = found
	return found
end

local function defaultEnv(): { [string]: any }
	local teams: { { Id: number, Name: string } } = {}
	local teamsFolder = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
	if teamsFolder ~= nil then
		for _, folder in teamsFolder:GetChildren() do
			local id = folder:GetAttribute(Keys.TeamAttributes.TeamId)
			if type(id) ~= "number" then
				id = tonumber(folder.Name)
			end
			if type(id) == "number" then
				local name = folder:GetAttribute(Keys.TeamAttributes.DisplayName)
				table.insert(teams, { Id = id, Name = if type(name) == "string" then name else folder.Name })
			end
		end
		table.sort(teams, function(a, b)
			return a.Id < b.Id
		end)
	end
	local bots: { { Id: number, Name: string, TeamId: number? } } = {}
	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if combatants ~= nil then
		local A = Keys.CombatantAttributes
		for _, record in combatants:GetChildren() do
			if record:GetAttribute(A.Kind) == "Bot" then
				local id = record:GetAttribute(A.Id)
				if type(id) ~= "number" then
					id = tonumber(record.Name)
				end
				if type(id) == "number" then
					local name = record:GetAttribute(A.DisplayName)
					local team = record:GetAttribute(A.TeamId)
					table.insert(bots, {
						Id = id,
						Name = if type(name) == "string" then name else record.Name,
						TeamId = if type(team) == "number" then team else nil,
					})
				end
			end
		end
		table.sort(bots, function(a, b)
			return a.Id < b.Id
		end)
	end
	local lists = loadCatalogs()
	return {
		LocalPlayer = Players.LocalPlayer,
		Players = Players:GetPlayers(),
		Teams = teams,
		Bots = bots,
		IsDeployed = function(player: Player): boolean
			return player:GetAttribute(Keys.PlayerAttributes.Deployed) == true
		end,
		TeamOf = function(player: Player): number?
			local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
			local record = if combatants ~= nil and id ~= nil then combatants:FindFirstChild(tostring(id)) else nil
			local team = if record ~= nil then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
			return if type(team) == "number" then team else nil
		end,
		ItemCatalog = lists.ItemCatalog,
		ModeCatalog = lists.ModeCatalog,
		MapInfo = lists.MapInfo,
	}
end

local DEFAULT_EFFECTS: Effects = {
	Fire = function(name: string, payload: any)
		Net.Client.Fire(name, payload)
	end,
	On = function(name: string, handler: (payload: any) -> ()): any
		return Net.Client.On(name, handler)
	end,
	GetLocalPlayer = function(): any
		return Players.LocalPlayer
	end,
	GetPlayerGui = function(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	end,
	InputBegan = UserInputService.InputBegan,
	GetFocusedTextBox = function(): TextBox?
		return UserInputService:GetFocusedTextBox()
	end,
	IsKeyDown = function(keyCode: Enum.KeyCode): boolean
		return UserInputService:IsKeyDown(keyCode)
	end,
	SetCursorFree = function(free: boolean)
		InputController:SetCursorFree("AdminPanel", free)
	end,
	GetDevice = function(): string
		return InputController:GetDevice()
	end,
	DeviceChanged = InputController.DeviceChanged,
	IsStudio = function(): boolean
		return RunService:IsStudio()
	end,
	BuildEnv = defaultEnv,
	Delay = function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end,
	Now = os.clock,
	GuiService = GuiService,
	Defer = function(fn: () -> ())
		task.defer(fn)
	end,
	-- the lookup UIController hands MatchHud for EnemyBars (CharacterVisualController:GetAttachment), required
	-- on first use (only while name tags are on) so this controller's boot order stays as it was
	GetAttachment = function(combatantId: number, name: string): Attachment?
		local ok, attachment = pcall(function(): any
			local visuals = (require :: any)((script :: any).Parent.CharacterVisualController)
			return visuals:GetAttachment(combatantId, name)
		end)
		return if ok and typeof(attachment) == "Instance" and attachment:IsA("Attachment") then attachment else nil
	end,
	NameTagHost = function(): Instance?
		return ReplicatedStorage
	end,
}

local effects: Effects = DEFAULT_EFFECTS

local AdminController = {
	Name = "AdminController",
	Dependencies = { "InputController" } :: { string },
}

-- session state
local connections: { any } = {}
local model = PanelModel.new({
	GetEnv = function(): { [string]: any }
		return effects.BuildEnv()
	end,
	HistorySize = CONFIG.History,
	HintFormat = CONFIG.Bubble.HintFormat,
})
local view: View? = nil
local banner: BannerT? = nil
local bridge: BindableFunction? = nil
local localPlayer: any = nil
local started = false
local listening = false
local adminSeen = false -- IsAdmin was true (the catalog was pulled)
local hasCatalog = false
local devCatalog = false -- Studio DevBridge preview catalog
local opened = false
local pending: { Name: string, Token: number, Callback: ((boolean, string, any) -> ())? }? = nil
local requestToken = 0
-- (review fix 2026-10-14) requests that timed out, by command name: os.clock() deadlines. A reply that arrives later
-- is theirs (replies come in order), so it is shown but never credited to a newer request with the same name.
local LATE_WINDOW = 10
local timedOut: { [string]: { number } } = {}
local catalogToken = 0
local emptiedAt = -math.huge
local selectionGuardUntil = -math.huge -- Roblox's selection is cleared until then (after a "\")
local nameTags: NameTags.NameTags? = nil

local function connect(signal: any, handler: (...any) -> ())
	if signal ~= nil then
		table.insert(connections, signal:Connect(handler))
	end
end

local function isAdmin(): boolean
	local player = localPlayer
	if player == nil then
		return false
	end
	local ok, value = pcall(function(): any
		return player:GetAttribute(protocol().Attributes.IsAdmin)
	end)
	return ok and value == true
end

local function isEnabled(): boolean
	return (isAdmin() and hasCatalog) or devCatalog
end

local function stripPrefix(name: string): string
	local prefix = tostring(protocol().CommandPrefix or "Admin.")
	if string.sub(name, 1, #prefix) == prefix then
		return string.sub(name, #prefix + 1)
	end
	return name
end

------------------------------------------------------------------------------------------------
-- View plumbing
------------------------------------------------------------------------------------------------

local onText: (text: string) -> ()
local onFocusLost: (enterPressed: boolean, input: InputObject?) -> ()
local onRowActivated: (index: number) -> ()
local onRowHovered: (index: number) -> ()
local toggle: () -> ()

local function ensureView(): View?
	if view ~= nil then
		return view
	end
	local parent = effects.GetPlayerGui()
	if parent == nil then
		return nil
	end
	local created = PanelView.new(parent, {
		OnText = function(text: string)
			onText(text)
		end,
		OnFocusLost = function(enterPressed: boolean, input: InputObject?)
			onFocusLost(enterPressed, input)
		end,
		OnRowActivated = function(index: number)
			onRowActivated(index)
		end,
		OnRowHovered = function(index: number)
			onRowHovered(index)
		end,
		OnTouchButton = function()
			toggle()
		end,
	})
	view = created
	banner = Banner.new(created:GetColumn())
	return created
end

local function render(reason: PanelView.Reason)
	local v = view
	if v ~= nil then
		v:Render(model:GetState() :: any, reason)
	end
end

local function refocus()
	task.defer(function()
		local v = view
		if opened and v ~= nil then
			v:FocusBox()
		end
	end)
end

local function updateTouchButton()
	local v = view
	if v == nil then
		if isEnabled() and effects.GetDevice() == "Touch" then
			v = ensureView()
		end
		if v == nil then
			return
		end
	end
	(v :: View):SetTouchButton(isEnabled() and effects.GetDevice() == "Touch")
end

------------------------------------------------------------------------------------------------
-- Open / close
------------------------------------------------------------------------------------------------

local function open()
	if opened or not isEnabled() then
		return
	end
	local v = ensureView()
	if v == nil then
		return
	end
	opened = true
	model:Refresh()
	v:Render(model:GetState() :: any, "Open")
	v:Open()
	effects.SetCursorFree(true)
	v:FocusBox()
end

local function close()
	if not opened then
		return
	end
	opened = false
	local v = view
	if v ~= nil then
		v:Close()
		v:ReleaseFocus()
	end
	effects.SetCursorFree(false)
end

toggle = function()
	if opened then
		close()
	else
		open()
	end
end

------------------------------------------------------------------------------------------------
-- Results
------------------------------------------------------------------------------------------------

local function showResult(ok: boolean, text: string, lines: { string }?)
	local v = ensureView()
	if v ~= nil then
		v:ShowResult({ Ok = ok, Text = text, Lines = lines })
	end
end

local function onResult(payload: any)
	local data = if type(payload) == "table" and type(payload.Data) == "table" then payload.Data else {}
	local ok = data.Ok == true
	local text = if type(payload) == "table" and type(payload.Text) == "string" then payload.Text else ""
	local lines: { string }? = nil
	if type(data.Lines) == "table" then
		local list: { string } = {}
		for _, line in data.Lines do
			if type(line) == "string" then
				table.insert(list, line)
			end
		end
		lines = if #list > 0 then list else nil
	end
	local name = if type(data.Command) == "string" then stripPrefix(data.Command) else nil
	if name ~= nil and data.TimedOut ~= true and timedOut[name] ~= nil then
		local list, now = timedOut[name], os.clock()
		while list[1] ~= nil and list[1] < now do
			table.remove(list, 1)
		end
		if list[1] ~= nil then
			table.remove(list, 1)
			if #list == 0 then
				timedOut[name] = nil
			end
			if isAdmin() then
				showResult(ok, text, lines) -- the late answer to a request that already said "No answer"
			end
			log:Info("late %s: %s", if ok then "done" else "refused", text)
			return
		end
		timedOut[name] = nil
	end
	local current = pending
	local mine = current ~= nil and (name == nil or name == current.Name)
	if mine then
		pending = nil
	elseif not isAdmin() and not devCatalog then
		return
	end
	-- (admin dashboard 2026-10-14) a request sent with :Run answers its caller, not the bar
	if mine and current ~= nil and current.Callback ~= nil then
		task.spawn(current.Callback, ok, text, data)
		log:Info("%s: %s", if ok then "done" else "refused", text)
		return
	end
	if mine and ok then
		model:Reset()
		close()
		showResult(true, text, lines)
	elseif mine then
		model:ReopenFailed(if type(data.Arg) == "number" then data.Arg else nil)
		render("Prompt")
		local v = view
		if opened and v ~= nil then
			v:Shake()
			refocus()
		end
		showResult(false, text, lines)
	else
		showResult(ok, text, lines)
	end
	log:Info("%s: %s", if ok then "done" else "refused", text)
end

local function send(request: PanelModel.Request, line: string?)
	if pending ~= nil then
		return
	end
	local v = view
	if not isAdmin() then
		-- never fire DebugCommand for a non-admin (it is exploit evidence)
		if v ~= nil then
			v:Shake()
		end
		showResult(false, "You're not an admin")
		return
	end
	model:Remember()
	requestToken += 1
	local token = requestToken
	local name = stripPrefix(request.Command)
	local fired, problem = pcall(effects.Fire, "DebugCommand", { Command = request.Command, Args = request.Args })
	if not fired then
		warn("[Admin] couldn't send " .. name .. ": " .. tostring(problem))
		if v ~= nil then
			v:Shake()
		end
		showResult(false, "Couldn't send that")
		return
	end
	pending = { Name = name, Token = token }
	log:Info("sent %s", line or name)
	if v ~= nil then
		v:Flash()
		v:Collapse()
	end
	effects.Delay(CONFIG.Request.Timeout, function()
		local current = pending
		if current ~= nil and current.Token == token then
			onResult({ Kind = "AdminResult", Text = "No answer from the server", Data = { Command = name, Ok = false, TimedOut = true } })
			local list = timedOut[name] or {}
			table.insert(list, os.clock() + LATE_WINDOW)
			timedOut[name] = list
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------------------------------

local function handleEnter()
	if pending ~= nil then
		return
	end
	local before = model:GetState()
	local action = model:Enter()
	local v = view
	if action.Kind == "Run" and action.Request ~= nil then
		render("Prompt")
		send(action.Request :: PanelModel.Request, action.Line)
	elseif action.Kind == "Next" then
		if v ~= nil then
			v:PopRow(before.Highlight)
		end
		render("Prompt")
	elseif action.Kind == "Close" then
		close()
	elseif action.Kind == "Cancelled" then
		render("Prompt")
	elseif v ~= nil then
		v:Shake()
		if action.Reason ~= nil and action.Reason ~= "NoMatch" then
			showResult(false, action.Reason)
		end
	end
end

local function handleTab()
	if pending ~= nil then
		return
	end
	local before = model:GetState()
	local result = model:Tab()
	local v = view
	if result == "Accepted" or result == "Skipped" then
		if v ~= nil and result == "Accepted" then
			v:PopRow(before.Highlight)
		end
		render("Prompt")
	elseif result == "Cancelled" then
		render("Prompt")
	elseif result == "NoRow" and v ~= nil then
		v:Shake()
		local reason = model:BlockedReason()
		if reason ~= nil then
			showResult(false, reason)
		end
	end
end

local function handleBack()
	if pending ~= nil then
		return
	end
	if model:Back() then
		render("Prompt")
	end
end

local function handleMove(delta: number)
	if model:Move(delta) then
		render("Highlight")
	end
end

local function handleHistory(older: boolean)
	if pending ~= nil then
		return
	end
	local moved = if older then model:HistoryPrev() else model:HistoryNext()
	if moved then
		render("Prompt")
	end
end

onText = function(text: string)
	if pending ~= nil then
		render("Refresh") -- the line is locked while a command is in flight
		return
	end
	local before = model:GetState().PromptKey
	local result = model:SetText(text)
	if model:GetState().Input == "" then
		emptiedAt = effects.Now()
	end
	local after = model:GetState().PromptKey
	render(if after ~= before then "Prompt" else "Filter")
	local v = view
	if result.NoMatch and v ~= nil then
		v:Shake()
	end
end

onFocusLost = function(enterPressed: boolean, input: InputObject?)
	if not opened then
		return
	end
	if enterPressed then
		handleEnter()
		refocus()
		return
	end
	local v = view
	if input ~= nil then
		if input.KeyCode == Enum.KeyCode.Escape then
			close()
			return
		end
		local kind = input.UserInputType
		if (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) and v ~= nil then
			local position = input.Position
			if v:Contains(Vector2.new(position.X, position.Y)) then
				refocus()
				return
			end
		end
	end
	-- a click outside, or another box took the focus (Roblox chat)
	close()
end

onRowActivated = function(index: number)
	if not opened or pending ~= nil then
		return
	end
	local result = model:Accept(index)
	local v = view
	if result == "Accepted" then
		if v ~= nil then
			v:PopRow(index)
		end
		render("Prompt")
	elseif result == "Cancelled" then
		render("Prompt")
	elseif v ~= nil then
		v:Shake()
		local reason = model:BlockedReason(index)
		if reason ~= nil then
			showResult(false, reason)
		end
	end
	refocus()
end

onRowHovered = function(index: number)
	if model:SetHighlight(index) then
		render("Hover")
	end
end

local function ctrlDown(): boolean
	return effects.IsKeyDown(Enum.KeyCode.LeftControl) or effects.IsKeyDown(Enum.KeyCode.RightControl)
end

local function pressKey(name: string)
	if name == "Up" or name == "Down" then
		if ctrlDown() then
			handleHistory(name == "Up")
		else
			handleMove(if name == "Up" then -1 else 1)
		end
	elseif name == "CtrlUp" or name == "CtrlDown" then
		handleHistory(name == "CtrlUp")
	elseif name == "Tab" then
		handleTab()
	elseif name == "Enter" then
		handleEnter()
	elseif name == "Backspace" then
		if model:GetState().Input == "" then
			handleBack()
		else
			local input = model:GetState().Input
			onText(string.sub(input, 1, (utf8.offset(input, -1) or #input + 1) - 1))
		end
	elseif name == "Escape" then
		close()
	end
end

-- (live check 2026-10-08) Roblox's UI-navigation selection, cleared unless it lies inside our AdminPanel.
local SELECTION_GUARD = 0.5 -- seconds after a "\" that a new selection is still cleared (Roblox may select late)

local function insidePanel(object: Instance): boolean
	local v = view
	local gui = if v ~= nil then v.Gui else nil
	return gui ~= nil and (object == gui or object:IsDescendantOf(gui))
end

local function clearSelection()
	local service = effects.GuiService
	if service == nil then
		return
	end
	local ok, selected = pcall(function(): any
		return service.SelectedObject
	end)
	if ok and typeof(selected) == "Instance" and not insidePanel(selected) then
		pcall(function()
			service.SelectedObject = nil
		end)
	end
end

local function clearSelectionSoon()
	effects.Defer(clearSelection)
end

local function onSelectionChanged()
	if opened or effects.Now() < selectionGuardUntil then
		clearSelectionSoon()
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	local v = view
	local box = if v ~= nil then v:GetBox() else nil
	local focused = effects.GetFocusedTextBox()
	local ours = box ~= nil and focused == box
	local key = input.KeyCode
	if key == Enum.KeyCode.BackSlash then
		-- (live check 2026-10-08) "\" always arrives gameProcessed: Roblox binds its UI-navigation toggle
		-- (ContextActionService "EnableKeyboardUINavigation") to it. Only another focused box means typing
		-- (Roblox chat too: GetFocusedTextBox returns its CoreGui box).
		if gameProcessed and focused ~= nil and not ours then
			return -- typing in Roblox chat or another box
		end
		if not isEnabled() then
			return
		end
		toggle()
		-- the same key may have switched Roblox's UI navigation on: drop its selection next frame
		selectionGuardUntil = effects.Now() + SELECTION_GUARD
		clearSelectionSoon()
		return
	end
	if not ours or not opened then
		return
	end
	if key == Enum.KeyCode.Up then
		pressKey("Up")
	elseif key == Enum.KeyCode.Down then
		pressKey("Down")
	elseif key == Enum.KeyCode.Tab then
		handleTab()
	elseif key == Enum.KeyCode.Backspace then
		-- only a Backspace on an already empty prompt steps back (not the one that emptied it)
		if model:GetState().Input == "" and effects.Now() - emptiedAt > 0.05 then
			handleBack()
		end
	end
end

------------------------------------------------------------------------------------------------
-- Catalog and Notify
------------------------------------------------------------------------------------------------

local function pullCatalog()
	if not isAdmin() then
		return
	end
	catalogToken += 1
	local token = catalogToken
	effects.Fire("DebugCommand", { Command = protocol().CatalogCommand })
	effects.Delay(CONFIG.Request.CatalogRetry, function()
		if token == catalogToken and not hasCatalog and isAdmin() then
			catalogToken += 1
			effects.Fire("DebugCommand", { Command = protocol().CatalogCommand })
		end
	end)
end

local function commandsOf(data: any): { any }?
	if type(data) ~= "table" then
		return nil
	end
	if type(data.Commands) == "table" then
		return data.Commands
	end
	if #data > 0 then
		return data
	end
	return nil
end

local function applyCatalog(commands: { any })
	model:SetCatalog(commands :: any)
	updateTouchButton()
	if opened then
		render("Refresh")
	end
end

local function onAdminChanged()
	local admin = isAdmin()
	if admin and not adminSeen then
		adminSeen = true
		if not hasCatalog then
			pullCatalog()
		end
	elseif not admin and adminSeen then
		adminSeen = false
		hasCatalog = false
		if not devCatalog then
			model:SetCatalog({})
			close()
		end
	end
	updateTouchButton()
end

local function onNotify(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local notify = protocol().Notify
	local kind = payload.Kind
	if kind == notify.Catalog then
		if not isAdmin() then
			return
		end
		local commands = commandsOf(payload.Data)
		if commands == nil then
			return
		end
		hasCatalog = true
		catalogToken += 1 -- no retry needed
		applyCatalog(commands)
		log:Info("catalog: %d commands", #model:GetCatalog())
	elseif kind == notify.Result then
		onResult(payload)
	elseif kind == notify.Announcement then
		local text = payload.Text
		if type(text) ~= "string" or text == "" then
			return
		end
		local data = if type(payload.Data) == "table" then payload.Data else {}
		local v = ensureView()
		local b = banner
		if v ~= nil and b ~= nil then
			v:Relayout()
			b:Show(text, if type(data.From) == "string" then data.From else nil)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

local function snapshot(): { [string]: any }
	local state = model:GetState()
	local labels: { string } = {}
	for _, row in state.Rows do
		table.insert(labels, row.Label)
	end
	local v = view
	return {
		IsAdmin = isAdmin(),
		Enabled = isEnabled(),
		HasCatalog = hasCatalog,
		DevCatalog = devCatalog,
		Commands = #model:GetCatalog(),
		Open = opened,
		Pending = if pending ~= nil then (pending :: any).Name else nil,
		Prefix = state.Prefix,
		Input = state.Input,
		Hint = state.Hint,
		Rows = labels,
		Highlight = state.Highlight,
		Prompt = state.Prompt,
		Ready = state.Ready,
		History = model:GetHistory(),
		View = if v ~= nil then v:Inspect() else nil,
		Banner = if banner ~= nil then (banner :: BannerT):Inspect() else nil,
		NameTags = if nameTags ~= nil then (nameTags :: NameTags.NameTags):Inspect() else nil,
	}
end

local function makeBridge(parent: Instance)
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Open" then
			open()
		elseif command == "Close" then
			close()
		elseif command == "Toggle" then
			toggle()
		elseif command == "Type" then
			AdminController:TypeText(tostring(argument or ""))
		elseif command == "Key" or command == "Run" then
			if not opened then
				open()
			end
			pressKey(if command == "Run" then "Enter" else tostring(argument))
		elseif command == "Catalog" then
			AdminController:InjectCatalog(argument)
		elseif command == "Result" then
			local info = if type(argument) == "table" then argument else {}
			onResult({ Kind = "AdminResult", Text = tostring(info.Text or ""), Data = info })
		elseif command == "Announce" then
			local info = if type(argument) == "table" then argument else { Text = tostring(argument) }
			onNotify({ Kind = protocol().Notify.Announcement, Text = info.Text, Data = { From = info.From } })
		elseif command ~= "State" then
			error("AdminController DevBridge: unknown command " .. tostring(command), 0)
		end
		return snapshot()
	end
	bindable.Parent = parent
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

-- Init listens to Notify already, so a catalog pushed while the other controllers boot is not missed.
function AdminController:Init()
	if localPlayer == nil then
		localPlayer = effects.GetLocalPlayer()
	end
	if not listening then
		listening = true
		table.insert(connections, effects.On("Notify", onNotify))
	end
end

function AdminController:Start()
	if started then
		return
	end
	started = true
	AdminController:Init()
	connect(effects.InputBegan, onInputBegan)
	connect(effects.DeviceChanged, function()
		updateTouchButton()
	end)
	local player = localPlayer
	if player ~= nil then
		local ok, signal = pcall(function(): any
			return player:GetAttributeChangedSignal(protocol().Attributes.IsAdmin)
		end)
		if ok then
			connect(signal, onAdminChanged)
		end
	end
	onAdminChanged()
	local guiService = effects.GuiService
	if guiService ~= nil then
		local ok, signal = pcall(function(): any
			return guiService:GetPropertyChangedSignal("SelectedObject")
		end)
		if ok then
			connect(signal, onSelectionChanged)
		end
	end
	-- (nametags, 2026-10-08) the `nametags` command's tags
	local tags = NameTags.new({
		Player = player,
		Host = effects.NameTagHost(),
		GetParent = function(): Instance?
			return effects.GetPlayerGui()
		end,
		Attachment = function(combatantId: number, name: string): Attachment?
			return effects.GetAttachment(combatantId, name)
		end,
	})
	nameTags = tags
	tags:Start()
	if effects.IsStudio() and RunService:IsRunning() then
		makeBridge(script)
	end
end

-- Specs: tears everything down so a fresh Start can run with other effects.
function AdminController:Stop()
	if opened then
		close()
	end
	for _, connection in connections do
		if type(connection) == "table" or typeof(connection) == "RBXScriptConnection" then
			pcall(function()
				connection:Disconnect()
			end)
		end
	end
	table.clear(connections)
	if nameTags ~= nil then
		(nameTags :: NameTags.NameTags):Destroy()
		nameTags = nil
	end
	selectionGuardUntil = -math.huge
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	if banner ~= nil then
		(banner :: BannerT):Destroy()
		banner = nil
	end
	if view ~= nil then
		(view :: View):Destroy()
		view = nil
	end
	started = false
	listening = false
	adminSeen = false
	hasCatalog = false
	devCatalog = false
	opened = false
	pending = nil
	table.clear(timedOut)
	localPlayer = nil
	model = PanelModel.new({
		GetEnv = function(): { [string]: any }
			return effects.BuildEnv()
		end,
		HistorySize = CONFIG.History,
		HintFormat = CONFIG.Bubble.HintFormat,
	})
end

-- Specs: swap any effect (nil restores the defaults). Missing keys keep their default.
function AdminController:SetEffects(overrides: { [string]: any }?)
	if overrides == nil then
		effects = DEFAULT_EFFECTS
		return
	end
	local merged = table.clone(DEFAULT_EFFECTS) :: any
	for key, value in overrides do
		merged[key] = value
	end
	effects = merged :: Effects
end

function AdminController:Open()
	open()
end

function AdminController:Close()
	close()
end

function AdminController:Toggle()
	toggle()
end

function AdminController:IsOpen(): boolean
	return opened
end

function AdminController:IsEnabled(): boolean
	return isEnabled()
end

function AdminController:IsPending(): boolean
	return pending ~= nil
end

-- Types into the bar as if from the keyboard (DevBridge, specs); opens it first.
function AdminController:TypeText(text: string)
	if not opened then
		open()
	end
	if opened then
		onText(text)
	end
end

function AdminController:PressKey(name: string)
	if not opened and name ~= "Escape" then
		open()
	end
	pressKey(name)
end

function AdminController:GetState(): { [string]: any }
	return snapshot()
end

-- Studio previews: a catalog without the server. Sending still needs IsAdmin.
function AdminController:InjectCatalog(data: any)
	local commands = commandsOf(data)
	if commands == nil then
		error("AdminController:InjectCatalog: expected { Commands = { ... } } or a list of commands", 2)
	end
	devCatalog = true
	applyCatalog(commands)
end

-- (admin dashboard 2026-10-14) the dashboard (AdminDashboardController) sends through the bar's own request path:
-- one request in flight, the same timeout, never for a non-admin. Returns false + "NotAdmin" / "Busy" / why when
-- nothing was sent; otherwise callback(ok, text, data) runs once with the server's AdminResult (or the timeout).
function AdminController:Run(name: string, args: { any }?, callback: (boolean, string, any) -> ()): (boolean, string?)
	if not isAdmin() then
		return false, "NotAdmin"
	end
	if pending ~= nil then
		return false, "Busy"
	end
	requestToken += 1
	local token = requestToken
	local fired, problem = pcall(effects.Fire, "DebugCommand", { Command = protocol().CommandPrefix .. name, Args = args or {} })
	if not fired then
		warn("[Admin] couldn't send " .. name .. ": " .. tostring(problem))
		return false, "SendFailed"
	end
	pending = { Name = name, Token = token, Callback = callback }
	log:Info("dashboard sent %s", name)
	effects.Delay(CONFIG.Request.Timeout, function()
		local current = pending
		if current ~= nil and current.Token == token then
			onResult({ Kind = "AdminResult", Text = "No answer from the server", Data = { Command = name, Ok = false, TimedOut = true } })
			local list = timedOut[name] or {}
			table.insert(list, os.clock() + LATE_WINDOW)
			timedOut[name] = list
		end
	end)
	return true, nil
end

-- (review fix 2026-10-14) the bar's toast, always on screen: the dashboard's answers while the dashboard is closed
function AdminController:ShowResult(ok: boolean, text: string, lines: { string }?)
	if isAdmin() then
		showResult(ok, text, lines)
	end
end

-- (admin dashboard 2026-10-14) the catalog the server sent (CatalogEntry list) and the ArgTypes client env
function AdminController:GetCatalog(): { any }
	return model:GetCatalog()
end

function AdminController:BuildEnv(): { [string]: any }
	return effects.BuildEnv()
end

return AdminController
