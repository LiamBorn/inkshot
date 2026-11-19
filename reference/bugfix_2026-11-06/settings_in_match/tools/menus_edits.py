import json
T = "\t"
edits = []
def e(old, new):
    edits.append({"old_string": old, "new_string": new})

# 1. header note
e("\tvisibility or the camera (LobbyController owns them).\n]]",
  "\tvisibility or the camera (LobbyController owns them).\n"
  "\t(2026-11-06, bug fix \"players can't open Settings in a match\"; reference/bugfix_2026-11-06/settings_in_match/\n"
  "\tCHANGES.md) LobbyController is off on a match server (ServerRole \"Match\", the matchmaking build's gate), and it\n"
  "\tbound the only K / gamepad Start for this panel, so nothing opened it in a live match (Studio's trip keeps the lobby\n"
  "\tclient, so no playtest showed it). Where the lobby's own binding (\"Inkwave.Lobby\") is not bound, this facade binds K /\n"
  "\tStart itself (InkMenu.SettingsKey, under the lobby's priority; K toggles, Start opens, a pad's Roblox-menu open opens\n"
  "\tit underneath, as the lobby does) and, while the panel is open, holds a Gameplay input context at Menu (gameplay\n"
  "\tinput and the touch controls off, the cursor free; Gameplay again on close). With the lobby's binding there, nothing\n"
  "\tchanges: the lobby decides.\n"
  "]]")

# 2. constants
e("local ACTION_PRIORITY = 3100 -- above InputController's gameplay bindings (3000)",
  "local ACTION_PRIORITY = 3100 -- above InputController's gameplay bindings (3000)\n"
  "-- (2026-11-06, bug fix: Settings in a match) K / gamepad Start where LobbyController's keys are not bound (a match\n"
  "-- server): under the lobby's own binding (3050, which decides wherever it runs), above InputController's (3000)\n"
  "local ACTION_SETTINGS_KEY = \"InkMenu.SettingsKey\"\n"
  "local SETTINGS_KEY_PRIORITY = 3040\n"
  "local LOBBY_KEYS_ACTION = \"Inkwave.Lobby\" -- LobbyController's ACTION_NAME (K / Start there: InputRouting \"Settings\")")

# 3. state type
e("\t_settingsOpen: boolean,\n}",
  "\t_settingsOpen: boolean,\n"
  "\t_settingsKeys: boolean, -- (2026-11-06) InkMenu.SettingsKey is bound (settings-only mode, once mounted)\n"
  "\t_heldContext: string?, -- (2026-11-06) the Gameplay context the open panel holds at Menu (no LobbyController)\n"
  "}")

# 4. constructor
e("\t\t_settingsOpen = false,\n\t}",
  "\t\t_settingsOpen = false,\n"
  "\t\t_settingsKeys = false,\n"
  "\t\t_heldContext = nil,\n"
  "\t}")

# 5. helpers before applySettingsOnly + call in applySettingsOnly
e("\tbindMenuActions(self, presentation.Screen ~= nil)\n\trefreshStatus(self)\n\tif presentation.Screen ~= nil and (previous == nil or previous.Screen ~= presentation.Screen) then\n\t\tfocusDefault(self)",
  "\tbindMenuActions(self, presentation.Screen ~= nil)\n"
  "\tholdSettingsContext(self, presentation.Screen ~= nil) -- (2026-11-06) a match server: no LobbyController to do it\n"
  "\trefreshStatus(self)\n"
  "\tif presentation.Screen ~= nil and (previous == nil or previous.Screen ~= presentation.Screen) then\n"
  "\t\tfocusDefault(self)")

HELPERS = '''-- (2026-11-06, bug fix: Settings in a match) Whether LobbyController's keys are bound here: wherever it runs it owns K /
-- Start, the input context and the HUD; on a match server it is off, and so is its binding.
local function lobbyKeysBound(): boolean
	local ok, info = pcall(function(): any
		return ContextActionService:GetBoundActionInfo(LOBBY_KEYS_ACTION)
	end)
	return ok and type(info) == "table" and next(info) ~= nil
end

-- (2026-11-06, bug fix: Settings in a match) With no LobbyController to do it, the open panel holds a Gameplay input
-- context at Menu (gameplay input and the touch controls off, as on a lobby server) and gives it back on close, unless
-- something else changed it meanwhile. Map / Disabled / Menu are left alone.
local function holdSettingsContext(self: Menus, open: boolean)
	local input = self._options.InputController
	if open then
		if self._heldContext ~= nil or lobbyKeysBound() then
			return
		end
		local ok, context = pcall(function(): any
			return input:GetContext()
		end)
		if not ok or context ~= "Gameplay" then
			return
		end
		self._heldContext = context
		pcall(function()
			input:SetContext("Menu")
		end)
		return
	end
	local held = self._heldContext
	if held == nil then
		return
	end
	self._heldContext = nil
	pcall(function()
		if input:GetContext() == "Menu" then
			input:SetContext(held)
		end
	end)
end

local function applySettingsOnly(self: Menus, force: boolean?)'''
e("local function applySettingsOnly(self: Menus, force: boolean?)", HELPERS)

# 6. key handler + binder before the Frame loop section
KEYS = '''--[[
	(2026-11-06, bug fix: Settings in a match; reference/bugfix_2026-11-06/settings_in_match/CHANGES.md) K / gamepad Start
	for the settings panel where LobbyController's keys are not bound (a match server, where LobbyController is off). The
	lobby's rules (LobbyController openSettings / onAction): K toggles the panel (sunk); Start only opens it and passes
	on (the Roblox menu may open with it); typing passes. Wherever the lobby's binding is there (a lobby server, Studio's
	trip) it passes untouched. Returns what the binding returns (specs / DevBridge "SettingsKey" call it directly).
]]
local function settingsKeyPress(self: Menus, keyCode: Enum.KeyCode): Enum.ContextActionResult
	if typing() or self._destroyed or not self._settingsOnly or lobbyKeysBound() then
		return Enum.ContextActionResult.Pass
	end
	if keyCode == Enum.KeyCode.ButtonStart then
		dispatch(self, { Kind = "Open", Screen = "Settings" })
		return Enum.ContextActionResult.Pass
	end
	if self._settingsOpen then
		dispatch(self, { Kind = "Close" })
	else
		dispatch(self, { Kind = "Open", Screen = "Settings" })
	end
	return Enum.ContextActionResult.Sink
end

local function bindSettingsKeys(self: Menus)
	if self._settingsKeys or not self._settingsOnly then
		return
	end
	self._settingsKeys = true
	ContextActionService:BindActionAtPriority(ACTION_SETTINGS_KEY, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return settingsKeyPress(self, input.KeyCode)
	end, false, SETTINGS_KEY_PRIORITY, Enum.KeyCode.K, Enum.KeyCode.ButtonStart) -- LobbyController.InputRouting.Keys.Settings
	-- a pad's Start opens Roblox's menu: the panel waits underneath (LobbyController's MenuOpened rule)
	table.insert(self._connections, GuiService.MenuOpened:Connect(function()
		if not self._destroyed and device(self) == "Gamepad" and not self._settingsOpen and not lobbyKeysBound() then
			dispatch(self, { Kind = "Open", Screen = "Settings" })
		end
	end))
end

-- specs / tools: the pieces above (internal)
MenuSystem._settingsKeyPress = settingsKeyPress
MenuSystem._holdSettingsContext = holdSettingsContext
MenuSystem._lobbyKeysBound = lobbyKeysBound
MenuSystem.SettingsKeyAction = ACTION_SETTINGS_KEY
MenuSystem.SettingsKeyPriority = SETTINGS_KEY_PRIORITY
MenuSystem.LobbyKeysAction = LOBBY_KEYS_ACTION

------------------------------------------------------------------------------------------------
-- Frame loop'''
e("------------------------------------------------------------------------------------------------\n-- Frame loop", KEYS)

# 7. Mount: bind in settings-only mode
e("\t\tlocal dim = if backdrop ~= nil then backdrop.Gui:FindFirstChild(\"PauseDim\") else nil",
  "\t\tbindSettingsKeys(self) -- (2026-11-06) K / Start where LobbyController's keys are not bound (a match server)\n"
  "\t\tlocal dim = if backdrop ~= nil then backdrop.Gui:FindFirstChild(\"PauseDim\") else nil")

# 8. Inspect
e("\t\tInputContext = if okContext then context else nil,",
  "\t\tInputContext = if okContext then context else nil,\n"
  "\t\t-- (2026-11-06, bug fix: Settings in a match) this facade's K / Start binding, whether the lobby's own is bound (it\n"
  "\t\t-- decides then), and the Gameplay context the open panel holds at Menu (nil = none)\n"
  "\t\tSettingsKeys = self._settingsKeys,\n"
  "\t\tLobbyKeys = lobbyKeysBound(),\n"
  "\t\tHeldContext = self._heldContext,")

# 9. Destroy
e("\tfor _, name in { ACTION_PAUSE, ACTION_BACK, ACTION_TABS, ACTION_ADJUST, ACTION_NAV, ACTION_CANCEL } do\n\t\tContextActionService:UnbindAction(name)\n\tend\n\tfor _, screen in self._screens do",
  "\tholdSettingsContext(self, false) -- (2026-11-06) a held Gameplay context goes back\n"
  "\tfor _, name in { ACTION_PAUSE, ACTION_BACK, ACTION_TABS, ACTION_ADJUST, ACTION_NAV, ACTION_CANCEL, ACTION_SETTINGS_KEY } do\n"
  "\t\tContextActionService:UnbindAction(name)\n"
  "\tend\n"
  "\tfor _, screen in self._screens do")

# 10. DevBridge
e("\t\telseif command == \"Toast\" then",
  "\t\telseif command == \"SettingsKey\" then\n"
  "\t\t\t-- (2026-11-06) what a press of K (or \"Start\") does on this facade (\"Pass\" while the lobby's keys are bound)\n"
  "\t\t\treturn settingsKeyPress(self, if a == \"Start\" then Enum.KeyCode.ButtonStart else Enum.KeyCode.K).Name\n"
  "\t\telseif command == \"Toast\" then")

json.dump(edits, open("tools/menus_edits.json", "w"), indent=1)
src = open("before/Menus.lua").read()
for ed in edits:
    n = src.count(ed["old_string"])
    assert n == 1, (n, ed["old_string"][:60])
    src = src.replace(ed["old_string"], ed["new_string"], 1)
open("after/Menus.lua", "w").write(src)
print(len(edits), "edits applied")
