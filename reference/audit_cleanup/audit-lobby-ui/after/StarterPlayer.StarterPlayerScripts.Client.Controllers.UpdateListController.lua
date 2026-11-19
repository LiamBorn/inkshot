--!strict
--[[
	UpdateListController — the Update List (WHAT'S NEW) screen (2026-11-11, Update List build, session ul-screen; plan
	reference/update_list/PLAN.md with all 23 ★ picks, contract reference/update_list/build/CONTRACT.md, record
	build/ul-screen/CHANGES.md). The lobby top bar's News button becomes "Update List" (D1, HudCorner / LobbyController:
	ul-lobby) and opens it; it also opens by itself once per new update after the loading screen (D14: LobbyController's
	join gate asks ShouldAutoOpen, then Open { Source = "Join" }). The cards come from Shared.UpdateLogModel (the
	UpdateLog module, ul-data); the seen mark is the Hidden setting LastSeenUpdate (SettingsController, D15).
	Copied from the PartyController pattern (11-08):
	  * the screen  UiScreens "UpdateListScreen" (Figma 1701:101), bound by the child UpdateListScreen; opened by
	                LobbyController:OpenScreen("UpdateList") (LobbyFlow, a Menu screen: the SPAWN wipe from the top bar, D2;
	                OpenScreen(..., { Wipe = false }) for the join pop, M14); M1 plays as the wipe's hole opens (Party's
	                whenRevealed). Closing plays M8 first, then LobbyController:Back() (no wipe on the way out).
	  * keys at CAS 3102 only while shown: Q / E and LB / RB turn pages (the screen's CycleTab), B / Backspace close the
	    opened card first, then the screen (HandleBack), D-pad ◀ ▶ (and the left stick) move the ring, ▶ past the edge
	    turns the page, A opens the focused card, the mouse wheel turns one page per notch (sunk: the lobby camera
	    doesn't zoom behind it). Touch: swipe sideways (1 : 1, 18 % of a page or a flick). Esc stays Roblox's menu.
	  * Blur 6 on the lobby while it's up (E3), MarkSeen on close.
	Children: UpdateListScreen (the binder), UpdateListMotion (PLAN §5 as data + the clock-driven tween value),
	UpdateListLayout (PLAN §6: PC / TV x 0.92 / tablet / phone).
	Public: :Open({ Source = "TopBar" | "Join" }?) -> boolean (false = it did not open: off, no update, not ready; the top
	        bar then says "Soon!")   :Close() -> boolean   :IsOpen() -> boolean (from a successful Open until the close has
	        finished)   :ShouldAutoOpen() -> boolean   :MarkSeen() -> boolean   :Inspect()   Signal: Changed(open: boolean)
	Switches (attributes on this module, all on by default): Enabled (false = News says "Soon!" again and nothing pops),
	AutoOpen (the join pop), Wrap (D11), Shine (D16), InkFx (§5a splats), Blur (E3), DetailCard (D8).
	Studio only: UpdateListController.DevBridge (BindableFunction): "State", "Open" Source?, "Close", "Turn" dir, "Wheel" dir,
	"Card" slot, "Back", "Pad" "Left" | "Right" | "A", "Swipe" { Px, Velocity? }, "Seen", "Unsee" (LastSeenUpdate = 0),
	"Preview" { Device?, TenFoot?, Size? } (the screen's ForceDevice / ForceTenFoot / PreviewSize).
	Nothing yields in require, Init or Start.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local UiScreens = require(script.Parent.UiScreens)
local OpenWipe = require(script.Parent.UiScreens.OpenWipe)
local Transitions = require(script.Parent.UiScreens.Transitions)
local UpdateListScreen = require(script.UpdateListScreen)
local UpdateListMotion = require(script.UpdateListMotion)

local T = UpdateListMotion.T

local UpdateListController = {
	Name = "UpdateListController",
	Dependencies = { "UiScreens" } :: { string },
}

UpdateListController.ScreenName = "UpdateListScreen"
UpdateListController.FlowScreen = "UpdateList" -- LobbyFlow route (ul-lobby)
UpdateListController.Changed = Signal.new()
UpdateListController.Priority = 3102 -- CAS while shown (Party's)
UpdateListController.RevealWait = 3 -- s: the most M1 waits for the wipe's reveal

local KEY_ACTION, WHEEL_ACTION = "Inkwave.UpdateListKeys", "Inkwave.UpdateListWheel"

local started = false
local binder: any = nil
local boundGui: ScreenGui? = nil
local shown = false -- UiScreens shows it
local active = false -- the binder is stepped (shown, closing, or until UiScreens has hidden it)
local stepping = false -- our own motion runs (false after an unexpected hide: UiScreens' fade takes it away)
local closing = false
local lobbyCalled = false
local fadeCalled = false
local closeTimes = { Fade = 0, Lobby = 0, Done = 0 }
local opening: { Source: string, At: number }? = nil
local openFlag = false -- IsOpen
local shownThisSession = false
local profileSeen = false -- (ul-data) LastSeenUpdate is only known once the first PlayerDataSync has arrived
local pendingOpen: string? = nil
local keysBound = false
local blur: BlurEffect? = nil
local warned: { [string]: boolean } = {}
local swipe: any = nil
local stickArmed = true

local function now(): number
	return os.clock()
end
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[UpdateListController] " .. message)
end
local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end
local function switch(name: string): boolean
	return script:GetAttribute(name) ~= false
end
local function onMatchServer(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Match"
end
local function device(): string
	if GuiService:IsTenFootInterface() or UserInputService:GetLastInputType().Name:find("Gamepad") then
		return "Pad"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "PC"
end
local function lobbyController(): any
	local ok, lc = pcall(function(): any
		local module = script.Parent:FindFirstChild("LobbyController")
		return if module ~= nil then require(module :: any) :: any else nil
	end)
	return if ok then lc else nil
end
local function settingsController(): any
	local ok, sc = pcall(function(): any
		local module = script.Parent:FindFirstChild("SettingsController")
		return if module ~= nil then require(module :: any) :: any else nil
	end)
	return if ok then sc else nil
end
-- Shared.UpdateLogModel (ul-data): nil until it exists (the screen then has nothing to show: "Soon!")
local function model(): any
	local ok, m = pcall(function(): any
		local module = ReplicatedStorage.Shared:FindFirstChild("UpdateLogModel")
		return if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
	end)
	return if ok then m else nil
end
local function entries(): { any }
	local m = model()
	if m == nil then
		return {}
	end
	local ok, list = pcall(m.entries)
	if not ok or type(list) ~= "table" then
		warnOnce("entries", "UpdateLogModel.entries failed: " .. tostring(list))
		return {}
	end
	if not warned.problems then
		warned.problems = true
		local okP, problems = pcall(m.problems)
		if okP and type(problems) == "table" then
			for _, line in problems do
				warn("[UpdateListController] UpdateLog: " .. tostring(line))
			end
		end
	end
	return list
end
local function latest(): number
	local m = model()
	if m == nil then
		return 0
	end
	local ok, n = pcall(m.latest)
	return if ok and type(n) == "number" then n else 0
end
local function lastSeen(): number
	local sc = settingsController()
	if sc == nil then
		return 0
	end
	local ok, v = pcall(function(): any
		return sc:GetValue("LastSeenUpdate")
	end)
	return if ok and type(v) == "number" then v else 0
end

-- ------------------------------------------------------------------ the open wipe's reveal (Party's whenRevealed)
local function wipePlaying(): boolean
	local ok, playing = pcall(function(): any
		return (OpenWipe :: any).IsPlaying()
	end)
	return ok and playing == true
end
local function revealed(): boolean
	local gui = boundGui
	if gui == nil or not gui.Enabled then
		return false
	end
	local okH, handle = pcall(function(): any
		return (OpenWipe :: any).GetHandle()
	end)
	if okH and handle ~= nil then
		local okP, phase = pcall(function(): any
			return handle:GetPhase()
		end)
		return okP and (phase == "Clearing" or phase == "Done")
	end
	return true
end
local function whenRevealed(fn: () -> ())
	local t0 = now()
	task.spawn(function()
		while now() - t0 < UpdateListController.RevealWait and not revealed() do
			task.wait()
		end
		fn()
	end)
end

-- ------------------------------------------------------------------ E3 blur
local function blurIn()
	if not switch("Blur") then
		return
	end
	local b = blur
	if b == nil or b.Parent == nil then
		local made = Instance.new("BlurEffect")
		made.Name = "UpdateListBlur"
		made.Size = 0
		made.Parent = Lighting
		b = made
		blur = made
	end
	TweenService:Create(b :: BlurEffect, TweenInfo.new(T.Blur.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = T.Blur.Size }):Play()
end
local function blurOut()
	local b = blur
	if b == nil then
		return
	end
	blur = nil
	TweenService:Create(b, TweenInfo.new(T.Blur.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = 0 }):Play()
	task.delay(T.Blur.Time + 0.05, function()
		b:Destroy()
	end)
end

-- ------------------------------------------------------------------ keys (CAS 3102, only while shown)
local function onKey(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not shown or binder == nil then
		return Enum.ContextActionResult.Pass
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Thumbstick1 then
		local x = input.Position.X
		if math.abs(x) < 0.3 then
			stickArmed = true
		elseif stickArmed and math.abs(x) > 0.6 and not closing then
			stickArmed = false
			binder:PadMove(if x > 0 then 1 else -1)
		end
		return Enum.ContextActionResult.Sink
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if closing then
		return Enum.ContextActionResult.Sink
	end
	if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
		if not binder:HandleBack() then
			UpdateListController:Close()
		end
	elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonL1 then
		binder:CycleTab(-1)
	elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonR1 then
		binder:CycleTab(1)
	elseif key == Enum.KeyCode.DPadLeft then
		binder:PadMove(-1)
	elseif key == Enum.KeyCode.DPadRight then
		binder:PadMove(1)
	elseif key == Enum.KeyCode.ButtonA then
		binder:PadA()
	end
	return Enum.ContextActionResult.Sink
end
-- M4: one page per notch (down = next); sunk, so the lobby camera doesn't zoom behind the screen
local function onWheel(_name: string, _state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not shown or binder == nil then
		return Enum.ContextActionResult.Pass
	end
	if not closing then
		local z = input.Position.Z
		if z ~= 0 then
			binder:Wheel(if z < 0 then 1 else -1)
		end
	end
	return Enum.ContextActionResult.Sink
end
local function bindKeys()
	if keysBound then
		return
	end
	keysBound = true
	local p = UpdateListController.Priority
	ContextActionService:BindActionAtPriority(KEY_ACTION, onKey, false, p,
		Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonB,
		Enum.KeyCode.Backspace, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.ButtonA, Enum.KeyCode.Thumbstick1)
	pcall(function()
		ContextActionService:BindActionAtPriority(WHEEL_ACTION, onWheel, false, p, Enum.UserInputType.MouseWheel)
	end)
end
local function unbindKeys()
	if not keysBound then
		return
	end
	keysBound = false
	ContextActionService:UnbindAction(KEY_ACTION)
	ContextActionService:UnbindAction(WHEEL_ACTION)
end

-- ------------------------------------------------------------------ binding the screen
local ctx = {
	Now = now,
	Device = device,
	TenFoot = function(): boolean
		return GuiService:IsTenFootInterface()
	end,
	Close = function()
		UpdateListController:Close()
	end,
	Switch = switch,
}
local function bindScreen(gui: ScreenGui)
	if boundGui == gui and binder ~= nil then
		return
	end
	if binder ~= nil then
		pcall(binder.Destroy, binder)
		binder = nil
	end
	boundGui = gui
	local ok, made = pcall(UpdateListScreen.bind, gui, ctx)
	if not ok then
		warn("[UpdateListController] UpdateListScreen did not bind: " .. tostring(made))
		gui:SetAttribute("BindError", tostring(made))
		return
	end
	binder = made
	pcall(function()
		binder:SetEntries(entries())
	end)
end

-- ------------------------------------------------------------------ open / close
local function finish()
	active = false
	stepping = false
	closing = false
	if binder ~= nil then
		pcall(binder.Rest, binder, false)
	end
	if openFlag then
		openFlag = false
		UpdateListController:MarkSeen()
		UpdateListController.Changed:Fire(false)
	end
	local again = pendingOpen
	pendingOpen = nil
	if again ~= nil then
		task.defer(function()
			UpdateListController:Open({ Source = again })
		end)
	end
end

-- the flow takes it away (the lobby comes back); without a route it is hidden directly
local function goBack()
	local lc = lobbyController()
	if lc ~= nil and type(lc.Back) == "function" then
		local ok, err = pcall(lc.Back, lc)
		if not ok then
			warnOnce("back", "LobbyController:Back failed: " .. tostring(err))
		end
	end
	if UiScreens:IsShown(UpdateListController.ScreenName) then
		UiScreens:Hide(UpdateListController.ScreenName)
	end
end

function UpdateListController:Open(opts: { Source: string? }?): boolean
	local source = if type(opts) == "table" and opts.Source == "Join" then "Join" else "TopBar"
	if not enabled() or onMatchServer() or not started or binder == nil then
		return false
	end
	if closing or (active and not shown) then
		pendingOpen = source -- it opens again once the close has finished
		return true
	end
	if shown then
		return true
	end
	local list = entries()
	if #list == 0 then
		return false -- D23: never an empty screen ("Soon!")
	end
	local okPrep, err = pcall(function()
		binder:SetEntries(list)
		binder:Prepare(lastSeen())
	end)
	if not okPrep then
		warnOnce("prepare", "Prepare failed: " .. tostring(err))
		return false
	end
	opening = { Source = source, At = now() }
	local opened = false
	local lc = lobbyController()
	if lc ~= nil and type(lc.OpenScreen) == "function" then
		local ok, result = pcall(lc.OpenScreen, lc, UpdateListController.FlowScreen, if source == "Join" then { Wipe = false } else nil)
		if not ok then
			warnOnce("open", "LobbyController:OpenScreen failed: " .. tostring(result))
		end
		opened = ok and result == true
	else
		opened = UiScreens:Show(UpdateListController.ScreenName, { Wipe = if source == "Join" then false else nil })
	end
	if not opened and UiScreens:IsShown(UpdateListController.ScreenName) then
		opened = true
	end
	opening = nil
	if not opened then
		return false
	end
	shownThisSession = true
	if not openFlag then
		openFlag = true
		UpdateListController.Changed:Fire(true)
	end
	return true
end

function UpdateListController:Close(): boolean
	if binder == nil or not shown then
		return false
	end
	if closing then
		return true
	end
	closing = true
	lobbyCalled = false
	fadeCalled = false
	local ok, fadeAt, lobbyAt, doneAt = pcall(binder.PlayClose, binder)
	if ok then
		closeTimes = { Fade = fadeAt, Lobby = lobbyAt, Done = doneAt }
	else
		warnOnce("close", "PlayClose failed: " .. tostring(fadeAt))
		local t = now()
		closeTimes = { Fade = t, Lobby = t, Done = t }
	end
	UpdateListController:MarkSeen()
	return true
end

function UpdateListController:IsOpen(): boolean
	return openFlag
end

-- D14: once per new update (the lobby's join gate asks this once everything else says yes)
function UpdateListController:ShouldAutoOpen(): boolean
	if not enabled() or onMatchServer() or script:GetAttribute("AutoOpen") == false then
		return false
	end
	if shownThisSession then
		return false
	end
	local newest = latest()
	if newest <= 0 then
		return false
	end
	local seen = lastSeen()
	if not profileSeen and seen <= 0 then
		return false -- the profile (and so the seen mark) hasn't arrived: a returning player would see it again
	end
	return newest > seen
end

-- D15: LastSeenUpdate = the newest Update (called on close)
function UpdateListController:MarkSeen(): boolean
	local newest = latest()
	if newest <= 0 then
		return false
	end
	local sc = settingsController()
	if sc == nil then
		return false
	end
	if lastSeen() >= newest then
		return true
	end
	local ok, err = pcall(function()
		sc:Set("LastSeenUpdate", newest)
	end)
	if not ok then
		warnOnce("seen", "LastSeenUpdate could not be saved: " .. tostring(err))
	end
	return ok
end

function UpdateListController:Inspect(): { [string]: any }
	return {
		Enabled = enabled(),
		Started = started,
		Bound = binder ~= nil,
		Shown = shown,
		Open = openFlag,
		Closing = closing,
		Active = active,
		ShownThisSession = shownThisSession,
		ProfileSeen = profileSeen,
		Latest = latest(),
		LastSeen = lastSeen(),
		ShouldAutoOpen = UpdateListController:ShouldAutoOpen(),
		Device = device(),
		Switches = {
			AutoOpen = switch("AutoOpen"),
			Wrap = switch("Wrap"),
			Shine = switch("Shine"),
			InkFx = switch("InkFx"),
			Blur = switch("Blur"),
			DetailCard = switch("DetailCard"),
		},
		Screen = if binder ~= nil then binder:Inspect() else nil,
	}
end

-- ------------------------------------------------------------------ screen events
local function onShown(name: string)
	if name ~= UpdateListController.ScreenName or binder == nil then
		return
	end
	shown = true
	active = true
	stepping = true
	closing = false
	if opening == nil and not openFlag then
		-- shown by someone else (the flow): get ready now
		pcall(function()
			binder:SetEntries(entries())
			binder:Prepare(lastSeen())
		end)
		shownThisSession = true
		openFlag = true
		UpdateListController.Changed:Fire(true)
	end
	local wiped = wipePlaying() or (boundGui ~= nil and not boundGui.Enabled)
	binder:SetShown(true)
	binder:Present(wiped)
	bindKeys()
	blurIn()
	if device() == "Pad" then
		pcall(function()
			local sel = GuiService.SelectedObject
			if sel ~= nil and boundGui ~= nil and sel:IsDescendantOf(boundGui) then
				GuiService.SelectedObject = nil
			end
		end)
	end
	if wiped then
		whenRevealed(function()
			if shown and not closing and binder ~= nil then
				binder:PlayOpen(now() + T.Open.Start)
			end
		end)
	else
		binder:PlayJoin()
	end
end

local function onHidden(name: string)
	if name ~= UpdateListController.ScreenName then
		return
	end
	shown = false
	unbindKeys()
	blurOut()
	swipe = nil
	if binder ~= nil then
		binder:SetShown(false)
	end
	if not closing then
		-- hidden by something else (another menu, a trip): no M8, UiScreens' own fade takes it away
		stepping = false
		UpdateListController:MarkSeen()
	end
end

local function step()
	if binder == nil or not active then
		return
	end
	local t = now()
	if stepping then
		binder:Step(t)
	end
	if closing then
		if not fadeCalled and t >= closeTimes.Fade then
			fadeCalled = true
			blurOut()
		end
		if not lobbyCalled and t >= closeTimes.Lobby then
			lobbyCalled = true
			goBack() -- the lobby comes back while the screen finishes fading (M8)
		end
		if t >= closeTimes.Done then
			closing = false
			stepping = false
			if shown then
				goBack()
			end
		end
	end
	if not shown and not closing then
		-- once UiScreens has finished hiding it, every part rests hidden (the next open starts clean)
		local gui = boundGui
		local busy = false
		if gui ~= nil then
			local ok, running = pcall(function(): any
				return (Transitions :: any).IsRunning(gui)
			end)
			busy = gui.Enabled or (ok and running == true)
		end
		if not busy then
			finish()
		end
	end
end

-- ------------------------------------------------------------------ touch swipe (M5)
local function onTouchBegan(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if not shown or closing or binder == nil or binder:IsCardOpen() then
		return
	end
	swipe = { Input = input, X0 = input.Position.X, Y0 = input.Position.Y, Dragging = false, Samples = { { now(), input.Position.X } } }
end
local function onTouchChanged(input: InputObject)
	local s = swipe
	if s == nil or input ~= s.Input or binder == nil then
		return
	end
	local x = input.Position.X
	local dx = s.X0 - x -- > 0: the finger moves left, towards the next page
	local dy = input.Position.Y - s.Y0
	if not s.Dragging then
		if math.abs(dx) > T.Swipe.Slop and math.abs(dx) > math.abs(dy) then
			s.Dragging = true
		else
			return
		end
	end
	binder:DragTo(dx)
	local t = now()
	table.insert(s.Samples, { t, x })
	while #s.Samples > 2 and t - s.Samples[1][1] > 0.12 do
		table.remove(s.Samples, 1)
	end
end
local function onTouchEnded(input: InputObject)
	local s = swipe
	if s == nil or input ~= s.Input then
		return
	end
	swipe = nil
	if not s.Dragging or binder == nil then
		return
	end
	local first, last = s.Samples[1], s.Samples[#s.Samples]
	local dt = last[1] - first[1]
	local velocity = if dt > 0.005 then (first[2] - last[2]) / dt else 0 -- px / s, > 0: moving left
	binder:Release(velocity)
end

-- ------------------------------------------------------------------ Studio DevBridge
local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(command: string, arg: any): any
		if command == "State" then
			return HttpService:JSONEncode(UpdateListController:Inspect())
		elseif command == "Open" then
			return UpdateListController:Open({ Source = if type(arg) == "string" then arg else "TopBar" })
		elseif command == "Close" then
			return UpdateListController:Close()
		elseif binder == nil then
			return false
		elseif command == "Turn" then
			return binder:Turn(if tonumber(arg) and (tonumber(arg) :: number) < 0 then -1 else 1, "key")
		elseif command == "Wheel" then
			return binder:Wheel(if tonumber(arg) and (tonumber(arg) :: number) < 0 then -1 else 1)
		elseif command == "Card" then
			return binder:OpenCard(tonumber(arg) or 0)
		elseif command == "Back" then
			if not binder:HandleBack() then
				return UpdateListController:Close()
			end
			return true
		elseif command == "Pad" then
			if arg == "Left" then
				binder:PadMove(-1)
			elseif arg == "Right" then
				binder:PadMove(1)
			elseif arg == "A" then
				binder:PadA()
			end
			return true
		elseif command == "Swipe" then
			local a = if type(arg) == "table" then arg else {}
			binder:DragTo(tonumber(a.Px) or 0)
			binder:Release(tonumber(a.Velocity) or 0)
			return true
		elseif command == "Seen" then
			return UpdateListController:MarkSeen()
		elseif command == "Unsee" then
			local sc = settingsController()
			return sc ~= nil and pcall(function()
				sc:Set("LastSeenUpdate", 0)
			end)
		elseif command == "Preview" then
			local gui = boundGui
			if gui ~= nil then
				local a = if type(arg) == "table" then arg else {}
				gui:SetAttribute("ForceDevice", a.Device)
				gui:SetAttribute("ForceTenFoot", a.TenFoot)
				gui:SetAttribute("PreviewSize", if type(a.Size) == "table" then Vector2.new(a.Size[1], a.Size[2]) else nil)
			end
			return true
		end
		error("UpdateListController.DevBridge: unknown command " .. tostring(command), 0)
	end
	bridge.Parent = script
end

-- ------------------------------------------------------------------ lifecycle
function UpdateListController:Init()
	local ok, err = pcall(function()
		-- (ul-data) the seen mark is only real once the profile arrived (listened in Init, as QuestController)
		local okOn, problem = pcall(Net.Client.On, "PlayerDataSync", function()
			profileSeen = true
		end)
		if not okOn then
			warnOnce("sync", "cannot listen to PlayerDataSync: " .. tostring(problem))
		end
		installDevBridge()
	end)
	if not ok then
		warn("[UpdateListController] Init failed: " .. tostring(err))
	end
end

local startBody: () -> ()
function UpdateListController:Start()
	started = true
	-- contained: a failure here must never stop the client's boot
	local ok, err = pcall(startBody)
	if not ok then
		warn("[UpdateListController] Start failed: " .. tostring(err))
		script:SetAttribute("StartError", tostring(err))
	end
end

startBody = function()
	if onMatchServer() then
		return -- a lobby screen (match servers have no top bar and no join pop)
	end
	local function tryBind()
		local gui = UiScreens:Get(UpdateListController.ScreenName)
		if gui ~= nil then
			bindScreen(gui)
		end
	end
	tryBind()
	UiScreens.Bound:Connect(function(name: string)
		if name == UpdateListController.ScreenName then
			tryBind()
		end
	end)
	UiScreens.Ready:Connect(tryBind)
	UiScreens.Shown:Connect(function(name: string)
		local ok, err = pcall(onShown, name)
		if not ok then
			warnOnce("shown", "showing failed: " .. tostring(err))
		end
	end)
	UiScreens.Hidden:Connect(function(name: string)
		local ok, err = pcall(onHidden, name)
		if not ok then
			warnOnce("hidden", "hiding failed: " .. tostring(err))
		end
	end)
	RunService.RenderStepped:Connect(PerfProbe.Wrap("UpdateListController", function()
		local ok, err = pcall(step)
		if not ok then
			warnOnce("step", "Step failed: " .. tostring(err))
		end
	end))
	UserInputService.InputBegan:Connect(onTouchBegan)
	UserInputService.InputChanged:Connect(onTouchChanged)
	UserInputService.InputEnded:Connect(onTouchEnded)
	-- a mouse or a finger takes over from the pad: the ring goes (the next D-pad press brings it back)
	UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
		if not shown or binder == nil then
			return
		end
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			local okI, state = pcall(binder.Inspect, binder)
			if okI and state.Focus ~= nil then
				binder:Focus(nil)
			end
		end
	end)
end

return UpdateListController
