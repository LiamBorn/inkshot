--!strict
-- Menus smoke test in Edit mode: every screen builds, lays out on a desktop and a phone canvas,
-- shows, steps and hides without errors and always offers a selectable focus target; the locker,
-- play and settings screens send the right requests through the App callbacks; the facade's Net
-- handlers drive the flow (profile -> menu / onboarding, queue refusals -> availability, equip
-- confirmation) without any UI mounted. Everything is built into detached instances.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UIController = Controllers.UIController
local Menus = UIController.Menus
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local Kit = require(Menus.Kit)
local LoadoutModel = require(Menus.Model.LoadoutModel)
local MenuSystem = require(Menus)
local QueueModel = require(Menus.Model.QueueModel)
local SettingsBinding = require(Menus.Model.SettingsBinding)

local SCREEN_MODULES = { "Home", "Play", "Room", "Locker", "Settings", "Profile", "HowToPlay", "Credits", "Pause" }

type Recorder = {
	Toasts: { string },
	Opened: { string },
	Joined: { string },
	Loadouts: { any },
	Lobby: { any },
	Finished: number,
	Backs: number,
}

local function fakeSettings(): any
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		if not SettingsSchema.isKey(key) then
			error("unknown setting " .. key)
		end
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local ok, clean, reason = SettingsSchema.sanitizeValue(key, value)
		if not ok then
			error(tostring(reason))
		end
		if values[key] ~= clean then
			values[key] = clean
			source.Changed:Fire(key, clean)
		end
	end
	source.Values = values
	return source
end

local function profile(level: number): any
	return {
		SchemaVersion = 2,
		Level = level,
		Xp = 200,
		XpToNextLevel = 1500,
		Currency = 420,
		Loadout = table.clone(ItemCatalog.DefaultLoadout),
		OwnedWeapons = { "InkAK", "SwellRoller" },
		OwnedCosmetics = {},
		-- (Chat 27B) the saved flag decides; a player with matches has seen the tips (v2 migration)
		Settings = { OnboardingDone = true },
		Stats = { Matches = 2, Wins = 1, Kills = 9, Deaths = 4, TurfInked = 1800 },
	}
end

local function fakeApp(recorder: Recorder, device: string?): any
	local app: any = {
		Profile = profile(3),
		LastReward = { Xp = 1280, Currency = 380, LeveledUp = true, Lines = { { Label = "Win", Amount = 1200 }, { Label = "Turf", Amount = 40 }, { Label = "Splats", Amount = 40 } } },
		History = { { ModeId = "TurfWar", MapId = "TestArena", Result = "Win", Xp = 1280 }, { ModeId = "TurfWar", MapId = "TidewaterPlaza", Result = "Loss", Xp = 600 } },
		Queue = QueueModel.new(),
		Availability = { QuickTeamDeathmatch = "Unavailable" },
		Equip = LoadoutModel.newTracker(),
		Settings = SettingsBinding.new(fakeSettings()),
		Studio = true,
		DisplayName = "Tester",
		UserId = 1,
		ProfileChanged = Signal.new(),
		QueueChanged = Signal.new(),
		EquipChanged = Signal.new(),
		DeviceChanged = Signal.new(),
		LobbyChanged = Signal.new(),
	}
	app.GetDevice = function()
		return device or "KeyboardMouse"
	end
	app.GetPadStyle = function()
		return "Xbox"
	end
	app.GetPhase = function()
		return nil
	end
	app.IsWeaponReady = function(weaponId: string): boolean
		return weaponId == "InkAK" or weaponId == "SwellRoller"
	end
	app.GetWeaponConfig = function()
		return nil
	end
	app.GetLoadout = function()
		return LoadoutModel.current(app.Profile)
	end
	app.Open = function(screen: string)
		table.insert(recorder.Opened, screen)
	end
	app.Back = function()
		recorder.Backs += 1
	end
	app.Close = function() end
	app.Resume = function() end
	app.FinishOnboarding = function()
		recorder.Finished += 1
	end
	app.JoinQueue = function(queueId: string)
		table.insert(recorder.Joined, queueId)
	end
	app.LeaveQueue = function() end
	app.RequestLoadout = function(loadout: any)
		table.insert(recorder.Loadouts, loadout)
	end
	app.Toast = function(text: string)
		table.insert(recorder.Toasts, text)
	end
	app.Cue = function() end
	app.CreateAvatar = function()
		return nil
	end
	app.LobbyAction = function(payload: any)
		table.insert(recorder.Lobby, payload)
	end
	app.SetReady = function() end
	app.GetLobby = function()
		return nil
	end
	-- (Chat 27B) QUIT MATCH
	app.Quits = 0
	app.QuitMatch = function()
		app.Quits += 1
	end
	app.IsQuitting = function()
		return false
	end
	app.IsBenched = function()
		return false
	end
	return app
end

local function newRecorder(): Recorder
	return { Toasts = {}, Opened = {}, Joined = {}, Loadouts = {}, Lobby = {}, Finished = 0, Backs = 0 }
end

local function build(name: string, app: any, parent: Frame): any
	local module = require(Menus.Screens:FindFirstChild(name) :: ModuleScript) :: any
	if name == "HowToPlay" then
		return module.new(app, parent, function()
			return true
		end)
	elseif name == "Pause" then
		return module.new(app, parent, function()
			return { ModeName = "Turf War", MapName = "Test Arena", Remaining = 75, Turf = 412, Kills = 2, Deaths = 1, SpecialReady = true }
		end)
	end
	return module.new(app, parent)
end

local function findButton(root: Instance, name: string): GuiButton?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("GuiButton") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("screens", function()
		t.it("build, lay out (desktop + phone), show, step and hide with a selectable focus", function()
			for _, device in { "KeyboardMouse", "Gamepad", "Touch" } do
				local recorder = newRecorder()
				local app = fakeApp(recorder, device)
				local canvas = Instance.new("Frame")
				canvas.Size = UDim2.fromOffset(1920, 1080)
				for _, name in SCREEN_MODULES do
					local screen = build(name, app, canvas)
					t.expect(screen.Id).toBe(name)
					t.expect(screen.Root.Visible).toBe(false)
					screen:Layout(Vector2.new(1920, 1080), false)
					screen:Show()
					screen:Step(1 / 60, 1)
					t.expect(screen.Root.Visible).toBe(true)
					local focus = screen:DefaultFocus()
					t.expect(focus).never.toBeNil()
					t.expect((focus :: GuiObject):IsA("GuiObject")).toBe(true)
					t.expect((focus :: GuiObject).Selectable).toBe(true)
					screen:Layout(Vector2.new(1645, 760), true)
					screen:Step(1 / 60, 2)
					app.DeviceChanged:Fire()
					app.ProfileChanged:Fire()
					screen:Hide()
					t.expect(screen.Root.Visible).toBe(false)
					screen:Destroy()
				end
				canvas:Destroy()
			end
		end)

		-- Chat 28: waiting out a quit match, P does nothing: the Home hint row does not offer it
		t.it("Home hides the Close menu hint while benched and shows it again when the bench ends", function()
			local app = fakeApp(newRecorder())
			local benched = true
			app.IsBenched = function()
				return benched
			end
			app.BenchChanged = Signal.new()
			local canvas = Instance.new("Frame")
			local Home = require(Menus.Screens.Home) :: any
			local screen = build("Home", app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			t.expect(Home.GetHintTexts(screen)).toEqual({ "Select" })
			app.DeviceChanged:Fire()
			t.expect(Home.GetHintTexts(screen)).toEqual({ "Select" })
			benched = false
			app.BenchChanged:Fire()
			t.expect(Home.GetHintTexts(screen)).toEqual({ "Select", "Close menu" })
			benched = true
			screen:Show()
			t.expect(Home.GetHintTexts(screen)).toEqual({ "Select" })
			screen:Destroy()
			canvas:Destroy()
		end)

		t.it("settings has one row button per SettingsConfig field and edits the source", function()
			local recorder = newRecorder()
			local app = fakeApp(recorder)
			local canvas = Instance.new("Frame")
			local screen = build("Settings", app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			for key, field in SettingsConfig.Fields do
				if field.Hidden == true then
					t.expect(findButton(screen.Root, key)).toBeNil() -- (Chat 27B) persisted state, not an option
				else
					t.expect(findButton(screen.Root, key)).never.toBeNil()
				end
			end
			local invert = findButton(screen.Root, "InvertY") :: GuiButton
			t.expect(Kit.activate(invert)).toBe(true)
			t.expect(app.Settings:Value("InvertY")).toBe(true)
			local fov = findButton(screen.Root, "FieldOfView") :: GuiButton
			t.expect(screen:HandleAdjust(fov, 1)).toBe(true)
			t.expect(app.Settings:Value("FieldOfView")).toBe(83)
			t.expect(screen:HandleTab(1)).toBe(true) -- next tab
			screen:Destroy()
			canvas:Destroy()
		end)

		t.it("locker equips owned, ready items and explains locked / coming-soon ones", function()
			local recorder = newRecorder()
			local app = fakeApp(recorder)
			local canvas = Instance.new("Frame")
			local screen = build("Locker", app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			local names: { [string]: GuiButton } = {}
			for _, descendant in screen.Root:GetDescendants() do
				if descendant:IsA("TextLabel") and descendant.Name == "ItemName" then
					local card = descendant:FindFirstAncestorWhichIsA("GuiButton")
					if card ~= nil and card.Visible then
						names[descendant.Text] = card
					end
				end
			end
			t.expect(names["Swell Roller"]).never.toBeNil()
			Kit.activate(names["Swell Roller"])
			t.expect(#recorder.Loadouts).toBe(1)
			t.expect(recorder.Loadouts[1].WeaponId).toBe("SwellRoller")
			Kit.activate(names["Ink Burst Rifle"]) -- owned at level 3, but not implemented in this fake
			t.expect(#recorder.Loadouts).toBe(1)
			t.expect(recorder.Toasts[#recorder.Toasts]).toBe("Ink Burst Rifle is coming soon")
			Kit.activate(names["Ink Sniper"]) -- level 7
			t.expect(recorder.Toasts[#recorder.Toasts]).toBe("Ink Sniper unlocks at level 7")
			screen:Destroy()
			canvas:Destroy()
		end)

		t.it("play joins the picked playlist and lists the Studio DevTurfWar playlist", function()
			local recorder = newRecorder()
			local app = fakeApp(recorder)
			local canvas = Instance.new("Frame")
			local screen = build("Play", app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			local dev = findButton(screen.Root, "DevTurfWar")
			t.expect(dev).never.toBeNil()
			Kit.activate(dev)
			t.expect(recorder.Joined[1]).toBe("DevTurfWar")
			Kit.activate(findButton(screen.Root, "QuickTeamDeathmatch")) -- learnt unavailable
			t.expect(#recorder.Joined).toBe(1)
			Kit.activate(findButton(screen.Root, "PrivateRoom"))
			t.expect(recorder.Opened[1]).toBe("Room")
			screen:Destroy()
			canvas:Destroy()
		end)

		t.it("onboarding finishes with LET'S GO! and room asks for a full code", function()
			local recorder = newRecorder()
			local app = fakeApp(recorder)
			local canvas = Instance.new("Frame")
			local tips = build("HowToPlay", app, canvas)
			tips:Layout(Vector2.new(1920, 1080), false)
			tips:Show()
			local done = findButton(tips.Root, "DoneButton") :: GuiButton
			Kit.activate(done)
			t.expect(recorder.Finished).toBe(1)
			local room = build("Room", app, canvas)
			room:Layout(Vector2.new(1920, 1080), false)
			room:Show()
			Kit.activate(findButton(room.Root, "JoinButton"))
			t.expect(recorder.Lobby[1]).toBeNil()
			Kit.activate(findButton(room.Root, "CreateButton"))
			t.expect(recorder.Lobby[1].Action).toBe("Create")
			tips:Destroy()
			room:Destroy()
			canvas:Destroy()
		end)

		t.it("room never sends a malformed code or settings without ModeId / MapId (SECURITY item 9)", function()
			local RoomModule = require(Menus.Screens.Room) :: any
			t.expect(RoomModule.cleanCode(" 9m-mv e ")).toBe("9MMVE")
			t.expect(RoomModule.cleanCode("ABCDEFGH")).toBe("ABCDE")
			t.expect(RoomModule.isValidCode("9MMVE")).toBe(true)
			t.expect(RoomModule.isValidCode("9MMV")).toBe(false) -- too short
			t.expect(RoomModule.isValidCode("AAAAA")).toBe(false) -- A is not in the code alphabet
			t.expect(RoomModule.isValidCode("")).toBe(false)
			t.expect(RoomModule.isValidSettings({ ModeId = "TurfWar", MapId = "TestArena" })).toBe(true)
			t.expect(RoomModule.isValidSettings({ ModeId = "TurfWar" })).toBe(false)
			t.expect(RoomModule.isValidSettings({ ModeId = "", MapId = "TestArena" })).toBe(false)
			t.expect(RoomModule.isValidSettings({ ModeId = string.rep("x", 200), MapId = "TestArena" })).toBe(false)
			t.expect(RoomModule.isValidSettings({ ModeId = "TurfWar", MapId = "TestArena", TeamAssignments = {} })).toBe(false)
			t.expect(RoomModule.isValidSettings(nil)).toBe(false)

			local recorder = newRecorder()
			local app = fakeApp(recorder)
			local canvas = Instance.new("Frame")
			local room = build("Room", app, canvas)
			room:Layout(Vector2.new(1920, 1080), false)
			room:Show()
			local box: TextBox? = nil
			for _, descendant in room.Root:GetDescendants() do
				if descendant:IsA("TextBox") then
					box = descendant
				end
			end
			t.expect(box).never.toBeNil()
			local join = findButton(room.Root, "JoinButton") :: GuiButton
			;(box :: TextBox).Text = "ab1"
			Kit.activate(join)
			t.expect(#recorder.Lobby).toBe(0)
			;(box :: TextBox).Text = "9mmve"
			Kit.activate(join)
			t.expect(#recorder.Lobby).toBe(1)
			t.expect(recorder.Lobby[1].Action).toBe("Join")
			t.expect(recorder.Lobby[1].Code).toBe("9MMVE")
			room:Destroy()
			canvas:Destroy()
		end)
	end)

	t.describe("facade without UI", function()
		local function fakeNet(): any
			local net: any = { Handlers = {}, Fired = {} }
			net.On = function(name: string, handler: (any) -> ()): any
				net.Handlers[name] = handler
				return { Disconnect = function() end }
			end
			net.Fire = function(name: string, payload: any): boolean
				table.insert(net.Fired, { Name = name, Payload = payload })
				return true
			end
			return net
		end

		local function fakeInput(): any
			local input: any = { DeviceChanged = Signal.new(), Contexts = {} }
			function input.GetDevice(_self: any)
				return "KeyboardMouse"
			end
			function input.SetContext(_self: any, context: string)
				table.insert(input.Contexts, context)
			end
			function input.GetContext(_self: any)
				return input.Contexts[#input.Contexts]
			end
			return input
		end

		t.it("listens to the social / data remotes and opens the menu when the profile arrives", function()
			local net = fakeNet()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = false })
			for _, name in { "PlayerDataSync", "RewardGranted", "MatchResults", "QueueStatus", "MatchFound", "CustomLobbyUpdated" } do
				t.expect(net.Handlers[name]).never.toBeNil()
			end
			t.expect(menus:GetPresentation().Flow).toBe("Boot")
			net.Handlers.PlayerDataSync(profile(3)) -- 2 matches played: no onboarding
			t.expect(menus:GetPresentation().Screen).toBe("Home")
			menus:Destroy()
		end)

		t.it("opens the tips for a first-timer", function()
			local net = fakeNet()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = false })
			local fresh = profile(1)
			fresh.Stats.Matches = 0
			fresh.Settings = { OnboardingDone = false }
			net.Handlers.PlayerDataSync(fresh)
			t.expect(menus:GetPresentation().Screen).toBe("HowToPlay")
			t.expect(menus:GetPresentation().Onboarding).toBe(true)
			menus:Destroy()
		end)

		t.it("marks a playlist unavailable when its join is refused and learns a started search", function()
			local net = fakeNet()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = false })
			net.Handlers.PlayerDataSync(profile(3))
			local app = (menus :: any)._app
			app.JoinQueue("QuickTeamDeathmatch")
			t.expect(net.Fired[1].Name).toBe("RequestJoinQueue")
			t.expect(net.Fired[1].Payload.QueueId).toBe("QuickTeamDeathmatch")
			net.Handlers.QueueStatus({ State = "Idle" })
			t.expect(app.Availability.QuickTeamDeathmatch).toBe("Unavailable")
			;(menus :: any)._lastJoinAt = -math.huge
			app.JoinQueue("DevTurfWar")
			net.Handlers.QueueStatus({ QueueId = "DevTurfWar", State = "Searching", SearchStartedAt = 1 })
			t.expect(app.Availability.DevTurfWar).toBe("Available")
			t.expect(app.Queue.Phase).toBe("Searching")
			menus:Destroy()
		end)

		t.it("confirms an equip only when PlayerDataSync carries it", function()
			local net = fakeNet()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = false })
			net.Handlers.PlayerDataSync(profile(3))
			local app = (menus :: any)._app
			local wanted = { WeaponId = "SwellRoller", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
			app.RequestLoadout(wanted)
			t.expect(net.Fired[#net.Fired].Name).toBe("RequestSetLoadout")
			t.expect(app.Equip.Status).toBe("Pending")
			local synced = profile(3)
			synced.Loadout = wanted
			net.Handlers.PlayerDataSync(synced)
			t.expect(app.Equip.Status).toBe("Confirmed")
			-- An unowned pick is refused locally (never sent).
			local sent = #net.Fired
			app.RequestLoadout({ WeaponId = "InkSniper", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })
			t.expect(#net.Fired).toBe(sent)
			menus:Destroy()
		end)

		-- (wave H, Chat 33) the old menus leave the player flow: only the settings panel, on request.
		t.it("settings-only mode (the rotation default) opens nothing but SETTINGS and never queues", function()
			local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
			local net = fakeNet()
			local input = fakeInput()
			local defaulted = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = input })
			t.expect((defaulted :: any)._settingsOnly).toBe(RotationConfig.Enabled == true)
			defaulted:Destroy()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = input, SettingsOnly = true })
			net.Handlers.PlayerDataSync(profile(3)) -- the old flow would open Home here
			t.expect(menus:IsOpen()).toBe(false)
			menus:Open(nil) -- Home
			menus:Open("Locker")
			t.expect(menus:IsOpen()).toBe(false)
			menus:Open("Settings")
			t.expect(menus:IsOpen()).toBe(true)
			menus:Open("Settings")
			t.expect(menus:IsOpen()).toBe(true)
			menus:Close()
			t.expect(menus:IsOpen()).toBe(false)
			menus:Open("Settings")
			local app = (menus :: any)._app
			app.Back()
			t.expect(menus:IsOpen()).toBe(false)
			local fired = #net.Fired
			menus:Rematch()
			menus:MainMenu()
			t.expect(#net.Fired).toBe(fired) -- no RequestJoinQueue
			t.expect(menus:IsOpen()).toBe(false)
			t.expect(#input.Contexts).toBe(0) -- the facade never touches the input context here
			menus:Destroy()
		end)

		t.it("records the session history from MatchResults and the reward", function()
			local net = fakeNet()
			local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = false })
			net.Handlers.MatchResults({
				MatchId = "m",
				ModeId = "TurfWar",
				MapId = "TestArena",
				DurationPlayed = 60,
				Winner = { Kind = "Draw", Reason = "Tie" },
				Teams = {},
				Combatants = {},
			})
			net.Handlers.RewardGranted({ Xp = 600, Currency = 100, LeveledUp = false, Lines = {} })
			local history = (menus :: any)._history
			t.expect(#history).toBe(1)
			t.expect(history[1].Result).toBe("Draw")
			t.expect(history[1].Xp).toBe(600)
			menus:Destroy()
		end)
	end)
end
