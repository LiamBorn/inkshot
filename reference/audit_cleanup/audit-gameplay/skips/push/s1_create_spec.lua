-- audit-gameplay skips pass: create Tests.Audit.Gameplay["KeyCaptureFocus.spec"] (refuses if it exists)
local folder = game.ServerStorage.Tests.Audit.Gameplay
assert(folder:FindFirstChild("KeyCaptureFocus.spec") == nil, "KeyCaptureFocus.spec already exists")
local SOURCE = [=====[--!strict
--[[
	Audit/Gameplay/KeyCaptureFocus (audit 2026-11-13, client_gameplay#52; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Skips re-read"): a key capture that takes a mouse button keeps the Settings panel busy (KeyBindsController:IsCapturing)
	until that button comes up, so its click cannot press the panel's buttons. When the window loses focus the release can
	be lost, and the panel stayed busy until the same button was clicked again: the hold now also ends on
	WindowFocusReleased. KeyBindsController is compiled from its Source with stand-in UserInputService /
	ContextActionService / GuiService, so the spec can press, release and blur.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MODULE = StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController

-- A stand-in RBXScriptSignal: Connect / Disconnect, Fire (a handler disconnected meanwhile is skipped), Count.
local function fakeSignal(): any
	local handlers: { [any]: (...any) -> () } = {}
	local signal = {}
	function signal.Connect(_self: any, handler: (...any) -> ()): any
		local connection = { Connected = true }
		function connection.Disconnect(self: any)
			self.Connected = false
			handlers[self] = nil
		end
		handlers[connection] = handler
		return connection
	end
	function signal.Fire(_self: any, ...: any)
		local list = {}
		for connection in handlers do
			table.insert(list, connection)
		end
		for _, connection in list do
			local handler = handlers[connection]
			if handler ~= nil then
				handler(...)
			end
		end
	end
	function signal.Count(_self: any): number
		local n = 0
		for _ in handlers do
			n += 1
		end
		return n
	end
	return signal
end

-- A fresh KeyBindsController (its own state) on stand-in input services; the rest of the game is the real one.
local function load(): (any, any)
	local uis = {
		InputBegan = fakeSignal(),
		InputEnded = fakeSignal(),
		WindowFocusReleased = fakeSignal(),
		WindowFocused = fakeSignal(),
	}
	local fakes: { [string]: any } = {
		UserInputService = uis,
		ContextActionService = {
			BindActionAtPriority = function() end,
			UnbindAction = function() end,
		},
		GuiService = { MenuOpened = fakeSignal() },
	}
	local fakeGame = {
		GetService = function(_self: any, name: string): any
			return fakes[name] or game:GetService(name)
		end,
	}
	local chunk = (loadstring :: any)((MODULE :: any).Source, "=KeyBindsController (spec copy)")
	local env = setmetatable({ game = fakeGame, script = MODULE, require = require }, { __index = getfenv() })
	setfenv(chunk, env)
	return chunk(), uis
end

local function mouse(button: Enum.UserInputType): any
	return { UserInputType = button, KeyCode = Enum.KeyCode.Unknown }
end

return function(t: TestKit.Context)
	t.afterEach(function()
		KeyBinds._TestEnabled = nil
	end)

	t.describe("KeyBindsController: the mouse button a capture took (client_gameplay#52)", function()
		t.it("keeps the panel busy while the button is down and frees it when the button comes up", function()
			KeyBinds._TestEnabled = true
			local controller, uis = load()
			local got: string? = nil
			controller:Capture(function(name: string?)
				got = name
			end)
			uis.InputBegan:Fire(mouse(Enum.UserInputType.MouseButton2))
			task.wait()
			t.expect(got).toBe("MouseButton2")
			t.expect(controller:IsCapturing()).toBe(true) -- the capture is over; the button is still down
			uis.InputEnded:Fire(mouse(Enum.UserInputType.MouseButton2))
			task.wait() -- the release lands deferred
			t.expect(controller:IsCapturing()).toBe(false)
			t.expect(uis.InputEnded:Count()).toBe(0)
			t.expect(uis.WindowFocusReleased:Count()).toBe(0)
		end)

		t.it("frees the panel when the window loses focus and the release never comes", function()
			KeyBinds._TestEnabled = true
			local controller, uis = load()
			controller:Capture(function() end)
			uis.InputBegan:Fire(mouse(Enum.UserInputType.MouseButton1))
			t.expect(controller:IsCapturing()).toBe(true)
			uis.WindowFocusReleased:Fire()
			t.expect(controller:IsCapturing()).toBe(false)
			t.expect(uis.InputEnded:Count()).toBe(0)
			t.expect(uis.WindowFocusReleased:Count()).toBe(0)
			-- a release that turns up later changes nothing
			uis.InputEnded:Fire(mouse(Enum.UserInputType.MouseButton1))
			task.wait()
			t.expect(controller:IsCapturing()).toBe(false)
		end)
	end)
end
]=====]
local m = Instance.new("ModuleScript")
m.Name = "KeyCaptureFocus.spec"
m.Parent = folder
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return SOURCE end)
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return h end
return string.format("created %s %d B %d (want %d / %d)", m:GetFullName(), #m.Source, sum(m.Source), 4539, 2140121729)
