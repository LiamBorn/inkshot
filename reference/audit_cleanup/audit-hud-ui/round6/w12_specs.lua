-- audit-hud-ui round 6 items 1-2, step A: the new specs Audit/Hud/VoteCooldown (#33) and Audit/Hud/DeviceSettle (#23)
-- (own specs; both must fail before step B). Result in DevTools attribute HudR6B.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local hud = game.ServerStorage.Tests.Audit.Hud
local made = {}
do
	local SRC = [==[--!strict
-- Audit/Hud/VoteCooldown (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6): MapVotingScreenV2.VoteCooldown,
-- a client copy of the server's RequestMapVote rate budget (Remotes RateLimit; QuitModel.trySpend's rule, VoteMargin s of
-- refill kept in hand). Off (the default) = today: every change press sends. On: change presses past the budget do
-- nothing (nothing sent, no sound); the budget refills on the binder's clock. The InkShot vote's binder on a
-- non-Archivable clone of its template (Hud/MapVotingScreenV2's way), the binder's clock moved only by Step.

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = require(MatchHudFolder.Screens.MapVotingScreen) :: any
local BinderV2 = require(MatchHudFolder.Screens.MapVotingScreenV2) :: any
local Store = require(MatchHudFolder.Store)

local MAP = "TidewaterPlaza"
local CTF, TDM = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch"
local ME = 4242
local SERVER = 5000

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MapVotingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function option(id: string, modeId: string): any
	return { Id = id, MapId = MAP, ModeId = modeId, DisplayName = "Tidewater Plaza", Votes = 0, Voters = {}, Replay = false }
end

type Rig = { Screen: any, Store: any, Sent: { string }, Played: { string }, Folder: Folder, Clock: number, Server: number }

local function rig(): Rig?
	local source = template()
	if source == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "VoteCooldownSpec"
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = source:Clone()
	gui.Archivable = false
	gui.Parent = folder
	local store = Store.new()
	local vote = { Options = { option(CTF, "CaptureTheFlag"), option(TDM, "TeamDeathmatch") }, EndsAt = SERVER + 30 }
	store:OnRotation({ Phase = "Voting", MapId = MAP, ModeId = "CaptureTheFlag", Deployed = true, Vote = vote } :: any, 0)
	local r: Rig = { Screen = nil, Store = store, Sent = {}, Played = {}, Folder = folder, Clock = 0, Server = SERVER }
	r.Screen = Dispatcher.new(gui, store, function(id: string)
		table.insert(r.Sent, id)
	end, function() end, { Random = Random.new(22), UserId = ME, PlaySound = function(cue: string)
		table.insert(r.Played, cue) -- every cue (the binder's own log keeps 40)
	end, LowQuality = function()
		return false
	end })
	return r
end

local function step(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.Clock += 1 / 60
		r.Server += 1 / 60
		r.Screen:Step({ Now = r.Clock, ServerNow = r.Server })
	end
end

local function done(r: Rig)
	r.Screen:Destroy()
	r.Folder:Destroy()
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, entry in list do
		if entry == value then
			n += 1
		end
	end
	return n
end

-- eight change presses at one instant (cards 1, 2, 1, 2, ...: each one changes the vote)
local function burst(r: Rig, presses: number)
	for i = 1, presses do
		r.Screen:_press(if i % 2 == 1 then 1 else 2)
	end
end

return function(t: TestKit.Context)
	t.describe("the vote's client cool-down (audit client_ui_hud#33)", function()
		local function withSwitch(value: boolean, body: () -> ())
			local module = BinderV2 :: any
			local was = module.VoteCooldown
			module.VoteCooldown = value
			local ok, err = pcall(body)
			module.VoteCooldown = was
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the default, today): every change press sends", function()
			t.expect((BinderV2 :: any).VoteCooldown).toBe(false)
			withSwitch(false, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				step(r, 1.2)
				burst(r, 8)
				t.expect(#r.Sent).toBe(8)
				done(r)
			end)
		end)

		t.it("on: presses past the server's budget do nothing (nothing sent, no sound); it refills on the binder's clock", function()
			withSwitch(true, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				local burstN, rate, margin = (BinderV2 :: any).VoteBurst, (BinderV2 :: any).VotePerSecond, (BinderV2 :: any).VoteMargin
				t.expect(burstN).toBe(5) -- Remotes: RequestMapVote's RateLimit
				t.expect(rate).toBe(2)
				local allowed = 0 -- what the budget lets through at one instant (the margin kept in hand)
				local tokens = burstN
				while tokens + 1e-9 >= 1 + margin * rate do
					tokens -= 1
					allowed += 1
				end
				step(r, 1.2)
				local before = #r.Played
				burst(r, 8)
				t.expect(#r.Sent).toBe(allowed)
				local played = { table.unpack(r.Played, before + 1) }
				t.expect(count(played, "UiConfirm")).toBe(allowed) -- one Confirm per sent change
				t.expect(count(played, "UiError")).toBe(0) -- nothing for the ignored ones
				-- the budget refills: after a second a change sends again
				step(r, 1)
				r.Screen:_press(if allowed % 2 == 0 then 1 else 2)
				t.expect(#r.Sent).toBe(allowed + 1)
				done(r)
			end)
		end)
	end)
end
]==]
	assert(sum(SRC) == 11433934, "VoteCooldown.spec sum " .. sum(SRC))
	local fn, err = loadstring(SRC)
	assert(fn ~= nil, "VoteCooldown.spec does not compile: " .. tostring(err))
	assert(hud:FindFirstChild("VoteCooldown.spec") == nil, "VoteCooldown.spec already exists")
	table.insert(made, { Name = "VoteCooldown.spec", Source = SRC })
end
do
	local SRC = [==[--!strict
-- Audit/Hud/DeviceSettle (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6): SettingsFinal.SettleDevice. Off
-- (the default) = today: every device change (mouse <-> pad) lays the rows out again at once. On: the layout follows only
-- once the device has stayed changed for DeviceSettle s: a flicker that ends on the same device rebuilds nothing, a real
-- switch rebuilds once. SettingsFinal on a script-free copy of its template with a fake app (Menus/SettingsFinal's way);
-- rebuilds counted on the instance's _buildPages.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsFinal = require(Menus.Screens.SettingsFinal) :: any
local StandIn = require(Menus.Screens.SettingsFinal.StandIn)

local function template(): ScreenGui
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return StandIn.template()
end

type World = { App: any, Gui: ScreenGui, Screen: any, Canvas: Frame, Device: { string }, Builds: { number } }

local function build(): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	local current = { "KeyboardMouse" }
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return current[1]
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
	}
	local gui = ScreenCloner.CloneScreen(template(), nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsFinal.new(app, canvas, gui, nil)
	local builds = { 0 }
	screen._buildPages = function(s: any, ...: any)
		builds[1] += 1
		return SettingsFinal._buildPages(s, ...)
	end
	return { App = app, Gui = gui, Screen = screen, Canvas = canvas, Device = current, Builds = builds }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function rowKey(world: World): any
	local rows = (world.Gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke("Rows", 4)
	return rows[4].Key
end

local function flip(world: World, device: string)
	world.Device[1] = device
	world.App.DeviceChanged:Fire()
end

return function(t: TestKit.Context)
	t.describe("the Settings rows and device flicker (audit client_ui_hud#23)", function()
		local function withSwitch(value: boolean, settle: number, body: () -> ())
			local was, wasSettle = SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle
			SettingsFinal.SettleDevice = value
			SettingsFinal.DeviceSettle = settle
			local ok, err = pcall(body)
			SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle = was, wasSettle
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the default, today): a mouse -> pad -> mouse flicker rebuilds the rows twice, at once", function()
			t.expect(SettingsFinal.SettleDevice).toBe(false)
			withSwitch(false, 0.5, function()
				local world = build()
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("AimAssist")
				flip(world, "KeyboardMouse")
				t.expect(world.Builds[1]).toBe(2)
				destroy(world)
			end)
		end)

		t.it("on: a flicker that ends on the same device rebuilds nothing; a real switch rebuilds once, after the settle", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				flip(world, "KeyboardMouse")
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("ToggleAim") -- not yet: the device has to settle
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(1)
				t.expect(rowKey(world)).toBe("AimAssist")
				destroy(world)
			end)
		end)

		t.it("on: a change pending when the screen goes does nothing after Destroy", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				destroy(world)
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
			end)
		end)
	end)
end
]==]
	assert(sum(SRC) == 2833726206, "DeviceSettle.spec sum " .. sum(SRC))
	local fn, err = loadstring(SRC)
	assert(fn ~= nil, "DeviceSettle.spec does not compile: " .. tostring(err))
	assert(hud:FindFirstChild("DeviceSettle.spec") == nil, "DeviceSettle.spec already exists")
	table.insert(made, { Name = "DeviceSettle.spec", Source = SRC })
end
for _, m in made do
	local spec = Instance.new("ModuleScript")
	spec.Name = m.Name
	spec.Archivable = true
	spec.Source = m.Source
	spec.Parent = hud
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR6B", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/VoteCooldown > ", "Audit/Hud/DeviceSettle > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR6B", table.concat(lines, "\n"))
end)
return "SPECS made: " .. #made .. "; runs in 0.2 s"
