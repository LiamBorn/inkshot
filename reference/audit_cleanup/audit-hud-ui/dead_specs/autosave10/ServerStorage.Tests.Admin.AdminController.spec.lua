--!strict
-- Admin/AdminController: gating and the catalog with fake effects (client helper, admin panel 2026-10-08;
-- CONTRACT.md §3, §4.4, §7). A non-admin sends NOTHING (a non-admin DebugCommand is exploit evidence) and
-- gets no bar, but does see announcements; IsAdmin pulls the catalog once; the "\" key works only after the
-- catalog and ignores keys Roblox chat took; one command in flight with a 3 s timeout; an ok result closes
-- the bar, a refusal keeps it open on the failed prompt. The GUI is built in a detached Folder.
-- (live check 2026-10-08, nametags helper) "\" is also Roblox's UI-navigation toggle: after the bar handles it,
-- and while the bar is open, Roblox's selection is cleared on the next frame unless it lies inside the bar
-- (GuiService faked; GuiNavigationEnabled / AutoSelectGuiEnabled are never written).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local AdminController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController)

local CATALOG = {
	Version = 1,
	Commands = {
		{ Name = "startround", Group = "Match", Description = "Start a new round now", Args = {} },
		{ Name = "skip", Group = "Match", Description = "Skip the current phase", Args = {} },
		{ Name = "clearink", Group = "Match", Description = "Wipe all ink", Args = {} },
	},
}

type Fakes = {
	Fired: { { Name: string, Payload: any } },
	Notify: ((payload: any) -> ())?,
	Player: Folder,
	Gui: Folder,
	InputBegan: any,
	DeviceChanged: any,
	Focused: TextBox?,
	Cursor: { boolean },
	Delays: { { Seconds: number, Fn: () -> () } },
	Device: string,
	Clock: number,
	Selection: { Values: { [string]: any }, Writes: { string } },
	SelectionChanged: any,
	Deferred: { () -> () },
}

local function key(code: Enum.KeyCode): any
	return { KeyCode = code, UserInputType = Enum.UserInputType.Keyboard, Position = Vector3.zero }
end

return function(t: any)
	local fakes: Fakes

	local function notify(payload: any)
		local handler = fakes.Notify
		if handler == nil then
			error("no Notify handler connected")
		end
		handler(payload)
	end

	local function debugCommands(): { any }
		local list = {}
		for _, call in fakes.Fired do
			if call.Name == "DebugCommand" then
				table.insert(list, call.Payload)
			end
		end
		return list
	end

	local function feed(): { any }
		local state = AdminController:GetState()
		return if state.View ~= nil then state.View.Feed else {}
	end

	-- the next frame: runs what was deferred
	local function nextFrame()
		local queued = table.clone(fakes.Deferred)
		table.clear(fakes.Deferred)
		for _, fn in queued do
			fn()
		end
	end

	-- Roblox selects a GUI object (its UI navigation), firing the changed signal
	local function robloxSelects(object: Instance?)
		fakes.Selection.Values.SelectedObject = object
		fakes.SelectionChanged:Fire()
	end

	local function makeAdmin()
		fakes.Player:SetAttribute("IsAdmin", true)
		task.wait() -- attribute signals may be deferred
	end

	t.describe("Admin AdminController", function()
		t.beforeEach(function()
			UiFx.Configure({ ReducedMotion = true })
			local f: Fakes = {
				Fired = {},
				Notify = nil,
				Player = Instance.new("Folder"),
				Gui = Instance.new("Folder"),
				InputBegan = Signal.new(),
				DeviceChanged = Signal.new(),
				Focused = nil,
				Cursor = {},
				Delays = {},
				Device = "KeyboardMouse",
				Clock = 100,
				Selection = { Values = { GuiNavigationEnabled = true, AutoSelectGuiEnabled = true }, Writes = {} },
				SelectionChanged = Signal.new(),
				Deferred = {},
			}
			fakes = f
			-- GuiService: reads see Selection.Values, writes are recorded
			local guiService = setmetatable({}, {
				__index = function(_, name: string): any
					if name == "GetPropertyChangedSignal" then
						return function(_self: any, property: string): any
							assert(property == "SelectedObject", "unexpected property " .. property)
							return f.SelectionChanged
						end
					end
					return f.Selection.Values[name]
				end,
				__newindex = function(_, name: string, value: any)
					table.insert(f.Selection.Writes, name)
					f.Selection.Values[name] = value
				end,
			})
			AdminController:SetEffects({
				Fire = function(name: string, payload: any)
					table.insert(f.Fired, { Name = name, Payload = payload })
				end,
				On = function(name: string, handler: (any) -> ()): any
					if name == "Notify" then
						f.Notify = handler
					end
					return {
						Disconnect = function()
							if f.Notify == handler then
								f.Notify = nil
							end
						end,
					}
				end,
				GetLocalPlayer = function(): any
					return f.Player
				end,
				GetPlayerGui = function(): Instance?
					return f.Gui
				end,
				InputBegan = f.InputBegan,
				GetFocusedTextBox = function(): TextBox?
					return f.Focused
				end,
				IsKeyDown = function(): boolean
					return false
				end,
				SetCursorFree = function(free: boolean)
					table.insert(f.Cursor, free)
				end,
				GetDevice = function(): string
					return f.Device
				end,
				DeviceChanged = f.DeviceChanged,
				IsStudio = function(): boolean
					return false
				end,
				BuildEnv = function(): any
					return { Players = {}, Teams = {}, Bots = {} }
				end,
				Delay = function(seconds: number, fn: () -> ())
					table.insert(f.Delays, { Seconds = seconds, Fn = fn })
				end,
				Now = function(): number
					return f.Clock
				end,
				GuiService = guiService,
				Defer = function(fn: () -> ())
					table.insert(f.Deferred, fn)
				end,
			})
			AdminController:Init()
			AdminController:Start()
		end)

		t.afterEach(function()
			AdminController:Stop()
			AdminController:SetEffects(nil)
			fakes.Player:Destroy()
			fakes.Gui:Destroy()
			UiFx.ResetConfiguration()
		end)

		t.it("sends nothing and shows no bar to a non-admin", function()
			t.expect(#fakes.Fired).toBe(0)
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			t.expect(AdminController:IsEnabled()).toBe(false)
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), false)
			t.expect(AdminController:IsOpen()).toBe(false)
			notify({ Kind = "AdminResult", Text = "x", Data = { Command = "skip", Ok = true } })
			t.expect(#feed()).toBe(0)
			t.expect(#fakes.Fired).toBe(0)
		end)

		t.it("shows announcements to everyone, admin or not", function()
			notify({ Kind = "AdminAnnouncement", Text = "Double XP tonight!", Data = { From = "LiamBorn" } })
			local banner = AdminController:GetState().Banner
			t.expect(banner).never.toBeNil()
			t.expect(banner.Showing).toBe(true)
			t.expect(banner.Text).toBe("Double XP tonight!")
			t.expect(fakes.Gui:FindFirstChild("AdminPanel")).never.toBeNil()
			t.expect(#fakes.Fired).toBe(0)
		end)

		t.it("pulls the catalog once IsAdmin turns true and opens only after it arrives", function()
			makeAdmin()
			t.expect(debugCommands()).toEqual({ { Command = "Admin.catalog" } })
			t.expect(AdminController:IsEnabled()).toBe(false)
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), false)
			t.expect(AdminController:IsOpen()).toBe(false)
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			t.expect(AdminController:IsEnabled()).toBe(true)
			-- the retry is not needed any more
			for _, delay in fakes.Delays do
				delay.Fn()
			end
			t.expect(#debugCommands()).toBe(1)
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), false)
			t.expect(AdminController:IsOpen()).toBe(true)
			t.expect(AdminController:GetState().Rows).toEqual({ "startround", "skip", "clearink" })
			t.expect(fakes.Cursor).toEqual({ true })
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), false)
			t.expect(AdminController:IsOpen()).toBe(false)
			t.expect(fakes.Cursor).toEqual({ true, false })
		end)

		t.it("ignores the key while Roblox chat (another box) has it", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			fakes.Focused = Instance.new("TextBox")
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(false)
			fakes.Focused = nil
		end)

		t.it("opens on the key Roblox marks processed when no box has focus (its UI-navigation toggle shares it)", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			fakes.Focused = nil
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(true)
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(false)
		end)

		t.it("clears Roblox's UI-navigation selection after the key and while open, unless it is inside the bar", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			local outside = Instance.new("TextButton")
			-- the key opens the bar and Roblox's toggle selects something: gone on the next frame
			fakes.Selection.Values.SelectedObject = outside
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(true)
			t.expect(fakes.Selection.Values.SelectedObject).toBe(outside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBeNil()
			-- a selection inside the bar stays
			local panel = fakes.Gui:FindFirstChild("AdminPanel") :: Instance
			local inside = panel:FindFirstChildWhichIsA("GuiObject", true) :: GuiObject
			robloxSelects(inside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBe(inside)
			-- while open, anything selected outside goes
			fakes.Clock += 5
			robloxSelects(outside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBeNil()
			-- the key closes the bar: cleared again, and a late selection right after it too
			fakes.Selection.Values.SelectedObject = outside
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(false)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBeNil()
			robloxSelects(outside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBeNil()
			-- later, with the bar closed, the game's own selection (gamepad menus) is left alone
			fakes.Clock += 1
			robloxSelects(outside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBe(outside)
			-- only SelectedObject was ever written: never GuiNavigationEnabled or AutoSelectGuiEnabled
			for _, name in fakes.Selection.Writes do
				t.expect(name).toBe("SelectedObject")
			end
			t.expect(fakes.Selection.Values.GuiNavigationEnabled).toBe(true)
			t.expect(fakes.Selection.Values.AutoSelectGuiEnabled).toBe(true)
			outside:Destroy()
		end)

		t.it("leaves Roblox's selection alone when the bar doesn't take the key", function()
			local outside = Instance.new("TextButton")
			fakes.Selection.Values.SelectedObject = outside
			-- a non-admin's key (Roblox's UI navigation is theirs)
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			nextFrame()
			robloxSelects(outside)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBe(outside)
			-- an admin typing "\" in Roblox chat
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			fakes.Focused = Instance.new("TextBox")
			fakes.InputBegan:Fire(key(Enum.KeyCode.BackSlash), true)
			t.expect(AdminController:IsOpen()).toBe(false)
			nextFrame()
			t.expect(fakes.Selection.Values.SelectedObject).toBe(outside)
			t.expect(#fakes.Selection.Writes).toBe(0)
			fakes.Focused = nil
			outside:Destroy()
		end)

		t.it("keeps one command in flight; an ok result closes the bar with a green pill", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			AdminController:TypeText("startr")
			AdminController:PressKey("Enter")
			local sent = debugCommands()
			t.expect(sent[#sent]).toEqual({ Command = "Admin.startround", Args = {} })
			t.expect(AdminController:IsPending()).toBe(true)
			AdminController:TypeText("skip")
			AdminController:PressKey("Enter")
			t.expect(#debugCommands()).toBe(2) -- catalog + startround only
			notify({ Kind = "AdminResult", Text = "Round started", Data = { Command = "startround", Ok = true } })
			t.expect(AdminController:IsPending()).toBe(false)
			t.expect(AdminController:IsOpen()).toBe(false)
			t.expect(feed()[1].Text).toBe("Round started")
			t.expect(feed()[1].Ok).toBe(true)
			t.expect(AdminController:GetState().Input).toBe("")
			t.expect(AdminController:GetState().History).toEqual({ "startround" })
		end)

		t.it("keeps the bar open on a refusal and reopens the failed prompt", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			AdminController:TypeText("clearink")
			AdminController:PressKey("Enter")
			notify({ Kind = "AdminResult", Text = "No round is running", Data = { Command = "clearink", Ok = false } })
			t.expect(AdminController:IsOpen()).toBe(true)
			t.expect(AdminController:GetState().Input).toBe("clearink")
			t.expect(feed()[1].Ok).toBe(false)
			t.expect(feed()[1].Text).toBe("No round is running")
		end)

		t.it("gives up after the timeout with a refusal", function()
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			table.clear(fakes.Delays)
			AdminController:TypeText("skip")
			AdminController:PressKey("Enter")
			t.expect(#fakes.Delays).toBe(1)
			t.expect(fakes.Delays[1].Seconds).toBe(3)
			fakes.Delays[1].Fn()
			t.expect(AdminController:IsPending()).toBe(false)
			t.expect(feed()[1].Text).toBe("No answer from the server")
			t.expect(AdminController:IsOpen()).toBe(true)
		end)

		t.it("never fires for a non-admin, even with a preview catalog", function()
			AdminController:InjectCatalog(CATALOG)
			AdminController:TypeText("skip")
			AdminController:PressKey("Enter")
			t.expect(#fakes.Fired).toBe(0)
			t.expect(feed()[1].Text).toBe("You're not an admin")
		end)

		t.it("gives admins on touch devices a round button", function()
			fakes.Device = "Touch"
			makeAdmin()
			notify({ Kind = "AdminCatalog", Data = CATALOG })
			t.expect(AdminController:GetState().View.TouchButton).toBe(true)
			fakes.Device = "KeyboardMouse"
			fakes.DeviceChanged:Fire("KeyboardMouse")
			t.expect(AdminController:GetState().View.TouchButton).toBe(false)
		end)
	end)
end
