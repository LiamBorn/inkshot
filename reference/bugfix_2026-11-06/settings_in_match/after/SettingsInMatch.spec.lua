--!strict
--[[
	(2026-11-06, bug fix "players can't open Settings in a match"; reference/bugfix_2026-11-06/settings_in_match/CHANGES.md)
	LobbyController is off on a match server (ServerRole "Match"), and it bound the only K / gamepad Start for the
	settings panel, so a live match could not open Settings. The Menus facade now binds K / Start itself wherever the
	lobby's binding ("Inkwave.Lobby") is not bound, holds a Gameplay input context at Menu while the panel is open there,
	and the touch SETTINGS button also shows (and opens) while splatted. Pins:
	  * no lobby keys (a match server): K toggles the panel (sunk), Start opens it (passed on), nothing else opens;
	  * the lobby's binding present (a lobby server / Studio's trip): the facade passes and opens nothing;
	  * the old full menus (not settings-only): passes;
	  * the input context: Gameplay -> Menu while open, back on close; Map / Menu left alone; none with lobby keys;
	  * wiring: the binding is under LobbyController's (its name / priority read from its source), above InputController,
	    on InputRouting's Settings keys, bound at Mount in settings-only mode, the context held from applySettingsOnly;
	  * touch: SETTINGS shows with the full controls and while splatted (TouchView.SettingsWhenSplatted; false = the
	    Chat 39 rule), and MobileController's tap follows the same switch.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local MenuSystem = require(Menus) :: any
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local InputRouting = require(Controllers.LobbyController.InputRouting)
local TouchView = require(Controllers.MobileController.TouchView) :: any
local TouchLayout = require(Controllers.MobileController.TouchLayout)

local function fakeSettings(): any
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	return source
end

local function fakeNet(): any
	local net: any = { Handlers = {} }
	net.On = function(name: string, handler: (any) -> ()): any
		net.Handlers[name] = handler
		return { Disconnect = function() end }
	end
	net.Fire = function(): boolean
		return true
	end
	return net
end

local function fakeInput(context: string): any
	local input: any = { DeviceChanged = Signal.new(), Context = context, Sets = 0 }
	function input.GetDevice(_self: any)
		return "KeyboardMouse"
	end
	function input.GetContext(_self: any)
		return input.Context
	end
	function input.SetContext(_self: any, value: string)
		input.Context = value
		input.Sets += 1
	end
	return input
end

local function newMenus(settingsOnly: boolean, input: any?): any
	return MenuSystem.new({
		Net = fakeNet(),
		SettingsController = fakeSettings(),
		InputController = input or fakeInput("Gameplay"),
		SettingsOnly = settingsOnly,
	})
end

-- Runs `body` with a stand-in for LobbyController's key binding (a lobby server), always unbinding it.
local function withLobbyKeys(body: () -> ())
	local name = MenuSystem.LobbyKeysAction :: string
	ContextActionService:BindActionAtPriority(name, function(): Enum.ContextActionResult
		return Enum.ContextActionResult.Pass
	end, false, 3050, Enum.KeyCode.K, Enum.KeyCode.ButtonStart)
	local ok, problem = pcall(body)
	ContextActionService:UnbindAction(name)
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("Settings in a match: K / Start where LobbyController's keys are not bound", function()
		t.it("a match server (no lobby keys): K toggles the panel, Start opens it and passes on", function()
			t.expect(MenuSystem._lobbyKeysBound()).toBe(false) -- Edit mode: no LobbyController binding
			local menus = newMenus(true)
			t.expect(menus:IsOpen()).toBe(false)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Sink)
			t.expect(menus:IsOpen()).toBe(true)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Sink)
			t.expect(menus:IsOpen()).toBe(false)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.ButtonStart)).toBe(Enum.ContextActionResult.Pass)
			t.expect(menus:IsOpen()).toBe(true)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.ButtonStart)).toBe(Enum.ContextActionResult.Pass)
			t.expect(menus:IsOpen()).toBe(true) -- Start never closes (the Roblox menu may open with it)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Sink)
			t.expect(menus:IsOpen()).toBe(false)
			menus:Destroy()
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Pass)
		end)

		t.it("a lobby server (the lobby's binding is there): passes, opens nothing", function()
			local menus = newMenus(true)
			withLobbyKeys(function()
				t.expect(MenuSystem._lobbyKeysBound()).toBe(true)
				t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Pass)
				t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.ButtonStart)).toBe(Enum.ContextActionResult.Pass)
				t.expect(menus:IsOpen()).toBe(false)
			end)
			t.expect(MenuSystem._lobbyKeysBound()).toBe(false)
			menus:Destroy()
		end)

		t.it("the old full menus (not settings-only) pass", function()
			local menus = newMenus(false)
			t.expect(MenuSystem._settingsKeyPress(menus, Enum.KeyCode.K)).toBe(Enum.ContextActionResult.Pass)
			t.expect(menus:IsOpen()).toBe(false)
			menus:Destroy()
		end)

		t.it("holds a Gameplay context at Menu while open and gives it back on close", function()
			local input = fakeInput("Gameplay")
			local menus = newMenus(true, input)
			MenuSystem._holdSettingsContext(menus, true)
			t.expect(input.Context).toBe("Menu")
			t.expect(menus:Inspect().HeldContext).toBe("Gameplay")
			MenuSystem._holdSettingsContext(menus, true) -- a second open holds nothing new
			t.expect(input.Sets).toBe(1)
			MenuSystem._holdSettingsContext(menus, false)
			t.expect(input.Context).toBe("Gameplay")
			t.expect(menus:Inspect().HeldContext).toBeNil()
			-- something else changed it meanwhile: left as it is
			MenuSystem._holdSettingsContext(menus, true)
			input.Context = "Map"
			MenuSystem._holdSettingsContext(menus, false)
			t.expect(input.Context).toBe("Map")
			-- Map / Menu are never taken
			for _, other in { "Map", "Menu", "Disabled" } do
				input.Context = other
				MenuSystem._holdSettingsContext(menus, true)
				t.expect(input.Context).toBe(other)
				t.expect(menus:Inspect().HeldContext).toBeNil()
			end
			-- Destroy gives a held context back
			input.Context = "Gameplay"
			MenuSystem._holdSettingsContext(menus, true)
			menus:Destroy()
			t.expect(input.Context).toBe("Gameplay")
		end)

		t.it("leaves the context to LobbyController where its keys are bound", function()
			local input = fakeInput("Gameplay")
			local menus = newMenus(true, input)
			withLobbyKeys(function()
				MenuSystem._holdSettingsContext(menus, true)
				t.expect(input.Context).toBe("Gameplay")
				t.expect(input.Sets).toBe(0)
				t.expect(menus:Inspect().LobbyKeys).toBe(true)
			end)
			menus:Destroy()
		end)

		t.it("wiring: under the lobby's binding, above InputController, on InputRouting's keys, bound at Mount", function()
			local lobby = (Controllers.LobbyController :: any).Source :: string
			t.expect(string.match(lobby, 'local ACTION_NAME = "([^"]+)"')).toBe(MenuSystem.LobbyKeysAction)
			local lobbyPriority = tonumber(string.match(lobby, "local ACTION_PRIORITY = (%d+)"))
			t.expect(lobbyPriority).never.toBeNil()
			t.expect(MenuSystem.SettingsKeyPriority < (lobbyPriority :: number)).toBe(true)
			t.expect(MenuSystem.SettingsKeyPriority > InputConfig.ActionPriority).toBe(true)
			-- the reason this exists: the lobby (and its keys) are off on a match server
			t.expect(string.find(lobby, 'ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) ~= "Match"', 1, true)).never.toBeNil()
			t.expect(InputRouting.Keys.Settings).toEqual({ Enum.KeyCode.K, Enum.KeyCode.ButtonStart })
			local source = (Menus :: any).Source :: string
			t.expect(string.find(source, "SETTINGS_KEY_PRIORITY, Enum.KeyCode.K, Enum.KeyCode.ButtonStart)", 1, true)).never.toBeNil()
			t.expect(string.find(source, "\t\tbindSettingsKeys(self) -- (2026-11-06)", 1, true)).never.toBeNil()
			t.expect(string.find(source, "\tholdSettingsContext(self, presentation.Screen ~= nil)", 1, true)).never.toBeNil()
			t.expect(MenuSystem.SettingsKeyAction).toBe("InkMenu.SettingsKey")
		end)
	end)

	t.describe("Settings in a match: the touch SETTINGS button", function()
		local function render(mapOnly: boolean): boolean
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromOffset(844, 390)
			local labels: { [string]: string } = {}
			for _, name in TouchConfig.ButtonOrder do
				labels[name] = name
			end
			local view = TouchView.new(frame, labels, "MAP", "INSPECT", nil)
			view:SetLayout(TouchLayout.compute(Vector2.new(844, 390), { HudScale = 0.6, TopInset = 0 }))
			view:SetVisible(true)
			view:Render({
				Stick = { Active = false, Base = Vector2.zero, Knob = Vector2.zero, Vector = Vector2.zero },
				Pressed = {},
				Disabled = {},
				SquidOn = false,
				ZoomOn = false,
				MapOpen = false,
				SpecialCharge = 0,
				SpecialReady = false,
				Accent = Color3.new(1, 1, 0),
				Now = 0,
				InspectShown = true,
				ExtrasShown = false,
			}, mapOnly)
			local visible = view.SettingsButton.Visible
			frame:Destroy()
			return visible
		end

		t.it("shows with the full controls and while splatted; the switch brings back the Chat 39 rule", function()
			t.expect(TouchView.SettingsWhenSplatted).toBe(true)
			t.expect(render(false)).toBe(true)
			t.expect(render(true)).toBe(true)
			TouchView.SettingsWhenSplatted = false
			local ok, problem = pcall(function()
				t.expect(render(true)).toBe(false)
				t.expect(render(false)).toBe(true)
			end)
			TouchView.SettingsWhenSplatted = true
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("MobileController's tap follows the same switch", function()
			local source = (Controllers.MobileController :: any).Source :: string
			t.expect(string.find(source, 'if mode ~= "Full" and not (mode == "MapOnly" and TouchView.SettingsWhenSplatted == true) then', 1, true)).never.toBeNil()
			t.expect(string.find(source, "touchView.SettingsButton.Activated:Connect(openSettings)", 1, true)).never.toBeNil()
		end)
	end)
end
