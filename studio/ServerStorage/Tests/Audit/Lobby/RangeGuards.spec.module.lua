--!strict
--[[
	Audit/Lobby/RangeGuards (2026-11-12, audit fixes client_ui_lobby#3 and #4; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	the Test Range (LobbyController.Showroom.Range) gives the camera back on every way out.
	  #4: a session destroyed while its open wipe is still closing builds nothing when the wipe covers (no hall, render
	      step, input, camera or mouse lock made after the Destroy).
	  #3: a frame that throws closes the range at once: the camera, the mouse and the lobby view go back and the owner
	      hears OnExit (it used to warn every frame with all of it still taken). A build that fails does the same.
	A real Range session from a fresh loader with its scene, input, the wipe, settings, sounds, the renderer and the network
	stubbed (the Lobby/TestRange.spec way). Edit mode; the stub hall sits in a ServerStorage folder, nothing in the Workspace.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local Room = Controllers.LobbyController.Showroom

local FOLDER = "AuditRangeGuardsSpec"

local function holder(): Folder
	local folder = ServerStorage:FindFirstChild(FOLDER)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = FOLDER
		made.Archivable = false
		made.Parent = ServerStorage
		folder = made
	end
	return folder :: Folder
end

local function freshLoader(): any?
	local load = (loadstring :: any)
	local devTools = ServerStorage:FindFirstChild("DevTools")
	local fresh = if devTools ~= nil then devTools:FindFirstChild("FreshRequire") else nil
	if type(load) ~= "function" or fresh == nil then
		return nil
	end
	local ok, module = pcall(function(): any
		return load((fresh :: ModuleScript).Source)()
	end)
	return if ok then module.new() else nil
end

-- answers every call with nil (a puppet, a renderer, the input controller)
local function permissive(): any
	return setmetatable({}, {
		__index = function()
			return function()
				return nil
			end
		end,
	})
end

-- every call through this table is logged: the range must make none
local function netStub(log: { string }): any
	local function side(name: string): any
		return setmetatable({}, {
			__index = function(_, key: string)
				return function()
					table.insert(log, name .. "." .. tostring(key))
					return nil
				end
			end,
		})
	end
	return setmetatable({ Client = side("Client"), Server = side("Server") }, {
		__index = function(_, key: string)
			return function()
				table.insert(log, tostring(key))
				return nil
			end
		end,
	})
end

-- wipe "Hold": the open wipe keeps its callbacks for the spec to call; "None": no wipe here (the open runs at once).
-- noHall: the scene answers no hall (a failed build).
local function world(wipe: string, noHall: boolean?): any?
	local rangeScript = Room:FindFirstChild("Range")
	local screens = Controllers:FindFirstChild("UiScreens")
	local openWipe = if screens ~= nil then screens:FindFirstChild("OpenWipe") else nil
	local rendering = Client:FindFirstChild("Rendering")
	local renderer = if rendering ~= nil then rendering:FindFirstChild("ProjectileRenderer") else nil
	if rangeScript == nil or screens == nil or openWipe == nil or renderer == nil or ReplicatedStorage:FindFirstChild("TestRange") == nil then
		return nil
	end
	local loader = freshLoader()
	if loader == nil then
		return nil
	end
	local w: any = { Suspended = 0, Resumed = 0, Exits = 0, Opens = 0, Closes = 0, Wipe = nil, Net = {} }
	-- the hall: parented (so the frame's "the hall went away" check is not what closes it), outside the Workspace
	local model = Instance.new("Model")
	model.Name = "RangeHall"
	model.Parent = holder()
	local origin = CFrame.new(0, 3000, 600)
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(64, 1, 170)
	floor.CFrame = origin * CFrame.new(0, -0.5, -75)
	floor.Parent = model
	local frames = {
		Model = model, Origin = origin, Spawn = origin, ExitPad = nil,
		Wide = origin * CFrame.new(0, 24, 36), WideLook = origin.Position + Vector3.new(0, 2, -40),
		Bounds = { Min = origin.Position + Vector3.new(-32, 0, -160), Max = origin.Position + Vector3.new(32, 30, 10) },
		Solids = { floor }, Floor = origin.Position.Y,
	}
	loader._cache[Controllers.SettingsController] = { value = { GetValue = function(): any
		return nil
	end } }
	loader._cache[Controllers.AudioController] = { value = { Play = function() end, StartLoop = function(): any
		return nil
	end } }
	loader._cache[Controllers.InputController] = { value = permissive() }
	loader._cache[renderer] = { value = permissive() }
	loader._cache[ReplicatedStorage.Shared.Networking.Net] = { value = netStub(w.Net) }
	loader._cache[screens] = { value = { Get = function(): any
		return if wipe == "Hold" then Instance.new("ScreenGui") else nil
	end } }
	loader._cache[openWipe] = { value = { Open = function(_screen: any, onCovered: () -> (), onRevealed: () -> ()): boolean
		w.Wipe = { Covered = onCovered, Revealed = onRevealed }
		return true
	end } }
	local sceneModule = rangeScript:FindFirstChild("Scene") :: ModuleScript
	local realScene = loader:Require(sceneModule)
	loader._cache[sceneModule] = { value = setmetatable({
		new = function(): any
			local lit = false
			return setmetatable({
				Open = function(): any
					w.Opens += 1
					if noHall then
						return nil
					end
					lit = true
					return frames
				end,
				Close = function()
					w.Closes += 1
					lit = false
				end,
				GetModel = function(): any
					return if lit then model else nil
				end,
				GetFrames = function(): any
					return if lit then frames else nil
				end,
				IsLit = function(): boolean
					return lit
				end,
				InkCount = function(): number
					return 0
				end,
			}, { __index = function()
				return function()
					return nil
				end
			end })
		end,
		Origin = origin,
	}, { __index = realScene }) }
	-- the input has no Read: a range frame that gets that far throws (#3)
	local inputModule = rangeScript:FindFirstChild("Input") :: ModuleScript
	local realInput = loader:Require(inputModule)
	loader._cache[inputModule] = { value = setmetatable({
		new = function(handlers: any): any
			w.Handlers = handlers
			return { Bind = function() end, Unbind = function() end, IsBound = function(): boolean
				return false
			end }
		end,
	}, { __index = realInput }) }
	local Range = loader:Require(rangeScript :: ModuleScript)
	w.Session = Range.new({
		View = {
			IsActive = function(): boolean
				return true
			end,
			Suspend = function()
				w.Suspended += 1
			end,
			Resume = function()
				w.Resumed += 1
			end,
		},
		CharacterVisualController = { CreateDisplayPuppet = function(_self: any, _options: any): any
			return permissive()
		end },
		CameraController = {
			GetMode = function(): string
				return "Scripted"
			end,
			SetMode = function() end,
		},
		OnExit = function()
			w.Exits += 1
		end,
		OnChanged = function() end,
	})
	return w
end

local OPEN = { TryOut = true, Items = { { ItemId = "InkAK" } }, Index = 1 }

return function(t: TestKit.Context)
	local live: { any } = {}
	t.afterEach(function()
		for _, w in live do
			pcall(function()
				w.Session:Destroy()
			end)
		end
		table.clear(live)
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)
	local function make(wipe: string, noHall: boolean?): any?
		local w = world(wipe, noHall)
		if w ~= nil then
			table.insert(live, w)
		end
		return w
	end

	t.describe("client_ui_lobby#4: the open wipe's cover after a Destroy builds nothing", function()
		t.it("destroyed while the wipe closes: no hall, no camera, no step, no input when it covers and reveals", function()
			local w = make("Hold")
			if w == nil then
				return
			end
			local s = w.Session
			t.expect(s:Open(OPEN)).toBe(true)
			t.expect(s:GetPhase()).toBe("Opening")
			t.expect(w.Wipe).never.toBeNil()
			t.expect(w.Opens).toBe(0)
			s:Destroy()
			w.Wipe.Covered()
			w.Wipe.Revealed()
			t.expect(w.Opens).toBe(0)
			t.expect(w.Suspended).toBe(0)
			local d = s:Describe()
			t.expect(d.CameraTaken).toBe(false)
			t.expect(d.StepBound).toBe(false)
			t.expect(s:GetPhase()).toBe("Closed")
			t.expect(w.Net).toEqual({})
		end)

		t.it("still opening when the wipe covers: the hall is built as before, and a Destroy gives the camera back", function()
			local w = make("Hold")
			if w == nil then
				return
			end
			local s = w.Session
			s:Open(OPEN)
			w.Wipe.Covered()
			t.expect(w.Opens).toBe(1)
			t.expect(s:Describe().CameraTaken).toBe(true)
			w.Wipe.Revealed()
			t.expect(s:GetPhase()).toBe("Open")
			s:Destroy()
			t.expect(s:Describe().CameraTaken).toBe(false)
			t.expect(w.Resumed).toBe(1)
		end)
	end)

	t.describe("client_ui_lobby#3: a range that cannot step or build gives the camera back", function()
		t.it("a frame that throws closes the range once: camera, lobby view and OnExit; the next frame does nothing", function()
			local w = make("None")
			if w == nil then
				return
			end
			local s = w.Session
			t.expect(s:Open(OPEN)).toBe(true)
			t.expect(s:GetPhase()).toBe("Open")
			t.expect(s:Describe().CameraTaken).toBe(true)
			s._step(1 / 60) -- the stub input has no Read: this frame throws
			t.expect(s:GetPhase()).toBe("Closed")
			t.expect(s:Describe().CameraTaken).toBe(false)
			t.expect(w.Resumed).toBe(1)
			t.expect(w.Exits).toBe(1)
			t.expect(w.Closes).toBe(1)
			s._step(1 / 60)
			t.expect(w.Exits).toBe(1)
			t.expect(w.Closes).toBe(1)
		end)

		t.it("#27: two Closes during the opening are both answered once the open has finished", function()
			local w = make("Hold")
			if w == nil then
				return
			end
			local s = w.Session
			local heard: { string } = {}
			s:Open(OPEN)
			for _, who in { "A", "B" } do
				s:Close({
					OnCovered = function()
						table.insert(heard, who .. " covered")
					end,
					OnClosed = function()
						table.insert(heard, who .. " closed")
					end,
				})
			end
			t.expect(s:GetPhase()).toBe("Opening")
			local opening = w.Wipe
			opening.Covered()
			opening.Revealed() -- the open finishes, then the queued close plays (its own wipe)
			t.expect(s:GetPhase()).toBe("Closing")
			t.expect(w.Wipe).never.toBe(opening)
			w.Wipe.Covered()
			w.Wipe.Revealed()
			t.expect(s:GetPhase()).toBe("Closed")
			table.sort(heard)
			t.expect(heard).toEqual({ "A closed", "A covered", "B closed", "B covered" })
			t.expect(s:Describe().CameraTaken).toBe(false)
		end)

		t.it("#27: a wipe that never reveals: the open finishes after OpeningTimeout (Exit can close it then)", function()
			local w = make("Hold")
			if w == nil then
				return
			end
			local s = w.Session
			s:Open(OPEN)
			t.expect(s:GetPhase()).toBe("Opening")
			task.wait(8.3) -- Range.OpeningTimeout (8 s; the module is frozen)
			t.expect(s:GetPhase()).toBe("Open")
			t.expect(w.Opens).toBe(1)
		end)

		t.it("no hall (a failed build): closed at once with the camera and the lobby view back", function()
			local w = make("None", true)
			if w == nil then
				return
			end
			local s = w.Session
			s:Open(OPEN)
			t.expect(w.Opens).toBe(1)
			t.expect(s:GetPhase()).toBe("Closed")
			t.expect(s:Describe().CameraTaken).toBe(false)
			t.expect(w.Resumed).toBe(1)
			t.expect(w.Exits).toBe(1)
		end)
	end)
end
