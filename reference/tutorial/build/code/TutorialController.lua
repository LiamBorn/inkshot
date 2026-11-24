--!strict
--[[
	TutorialController — the first-time tutorial (2026-11-23; reference/tutorial/PLAN.md, build/CHANGES.md).

	A new player's first lobby: every other piece of UI is hidden and the screen dims except one highlighted button at
	a time, with a TUTORIAL PROGRESS tracker top left (the Figma "Tutorial Progress", node per step):
	  1 GEAR UP       LOADOUT -> PRIMARY: ASSAULT RIFLE -> SECONDARY: PISTOL -> UTILITY: GRENADE (a guided pick: each row
	                  clicked, BUY / EQUIP only when the gun needs it)
	  2 PICK A MODE   PLAY -> one of SELECT A MODE's 3 cards (done when a match is found)
	  3 YOUR LOADOUT  on the match server, the Loadout Select (EquipScreen) pops up: the same 3 guns, one card each
	Then TUTORIAL COMPLETE, and every piece of UI comes back. The rules are TutorialModel's (pure); the look is
	TutorialView's; the hiding is UiHider's.
	(2026-11-24, the user: "Add to this plan ... the Narrator prompt") COACH talks through it in the user's TextPrompt box
	(NarratorView, the Narrator Prompt plan's picks): a line before each sub-step's spotlight (TutorialModel.Lines), the
	lobby HUD steps aside while it talks and comes back before the spotlight lands, a menu's line waits for its reveal,
	the match's lines use the compact card, and SKIP TUTORIAL is the line's grey reply (D18). Module attributes Narrator
	(false = no lines) and PortraitImage (rbxassetid of the speaker's picture).
	This controller reads the live screens each frame, feeds the model a
	snapshot, points the view at what the model says, and saves the progress.

	Saved: the Hidden setting TutorialStep (finished steps, 0..3) through SettingsController (RequestSaveSettings, like
	LastSeenUpdate); flushed at once when a step ends (the trip to the match server leaves 3 s after Found).
	Who gets it: TutorialStep < 3, and not a veteran (Stats.Matches > 0 with TutorialStep 0). A match server never starts
	it; it only finishes step 3 there.
	While it runs in the lobby, LobbyController's join pop-ups (Update List, bundle card) wait: LobbyController.TutorialHold.

	Module attributes: Enabled (false = off for everyone), AllowSkip (false = no SKIP TUTORIAL reply), Narrator,
	PortraitImage.
	Public API
	  :IsRunning() -> boolean    :GetStep() -> number?    :Inspect() -> table
	Studio only: TutorialController.DevBridge (BindableFunction): "State", "Start" (also for a veteran), "Reset"
	(TutorialStep 0), "SetStep" n, "Skip", "Complete", "Click" (the current target, as the player would), "Press" (the
	narrator's card), "Reply" id (a narrator reply; "Skip" twice).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local SettingsController = require(script.Parent.SettingsController)
local UiScreens = require(script.Parent.UiScreens)
local UiFx = require(script.Parent.Parent.UI.UiFx) :: any

local TutorialModel = require(script.TutorialModel)
local NarratorView = require(script.NarratorView)
local TutorialView = require(script.TutorialView)
local UiHider = require(script.UiHider)

local log = Log.new("Tutorial")

local RENDER_NAME = "TutorialController"
local START_SETTLE = 1.0 -- s on the lobby screen (after the loading screen and the lobby's entrance) before it starts
local RELEASE_GRACE = 1.2 -- s without a live target before the hidden UI comes back (screen changes, open wipes)
local EXIT_AFTER = 4.2 -- s after TUTORIAL COMPLETE until the view is gone
-- s between decisions (the snapshot calls the binders' Inspect, and the Loadout's walks its screen): 10 a second; the
-- motion still steps every frame
local DECIDE_EVERY = 0.1

local TutorialController = {
	Name = "TutorialController",
	Dependencies = { "UiScreens", "SettingsController" } :: { string },
}

type State = {
	Known: boolean, -- the profile arrived
	Saved: number, -- TutorialStep (the profile's, then ours)
	Matches: number?,
	IsMatch: boolean,
	Running: boolean,
	Finished: boolean,
	Forced: boolean, -- DevBridge Start (a veteran too)
	Done: number, -- effective finished steps
	Picked: { [string]: boolean },
	EquipPicked: { [string]: boolean },
	Clicked: { [string]: boolean },
	EquipOpened: boolean,
	LobbySince: number?,
	LastFocusAt: number,
	FocusKey: string?,
	Focus: TutorialModel.Focus?,
	Targets: { GuiObject },
	HudHidden: boolean,
	FinishedAt: number?,
	TargetConns: { any },
	Problems: { [string]: boolean },
	Said: { [string]: boolean }, -- (2026-11-24) the narrator's lines said this session
	LineWaitKey: string?, -- a menu line waits for its screen's reveal
	LineWaitAt: number,
}

local state: State = {
	Known = false,
	Saved = 0,
	Matches = nil,
	IsMatch = false,
	Running = false,
	Finished = false,
	Forced = false,
	Done = 0,
	Picked = {},
	EquipPicked = {},
	Clicked = {},
	EquipOpened = false,
	LobbySince = nil,
	LastFocusAt = -math.huge,
	FocusKey = nil,
	Focus = nil,
	Targets = {},
	HudHidden = false,
	FinishedAt = nil,
	TargetConns = {},
	Problems = {},
	Said = {},
	LineWaitKey = nil,
	LineWaitAt = 0,
}

local view: any = nil
local narrator: any = nil -- (2026-11-24) NarratorView: COACH's talking box
local hider: any = nil
local nextDecideAt = 0
local connections: { RBXScriptConnection } = {}
local bound = false

local function warnOnce(key: string, message: string)
	if not state.Problems[key] then
		state.Problems[key] = true
		log:Warn("%s", message)
	end
end

local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end

-- a sibling controller, required lazily (nil: missing or failed to load)
local function sibling(name: string): any
	local ok, module = pcall(function(): any
		local m = script.Parent:FindFirstChild(name)
		return if m ~= nil and m:IsA("ModuleScript") then require(m) :: any else nil
	end)
	return if ok then module else nil
end

local function call(target: any, method: string, ...: any): (boolean, any)
	if target == nil or type(target[method]) ~= "function" then
		return false, nil
	end
	local packed = table.pack(pcall(target[method], target, ...))
	if not packed[1] then
		warnOnce(method, string.format("%s failed: %s", method, tostring(packed[2])))
		return false, nil
	end
	return true, packed[2]
end

local function now(): number
	return os.clock()
end

local function playerGui(): Instance?
	local player = Players.LocalPlayer
	return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
end

local function screenGui(name: string): Instance?
	local gui = UiScreens:Get(name)
	if gui ~= nil then
		return gui
	end
	local pg = playerGui()
	return if pg ~= nil then pg:FindFirstChild(name) else nil
end

-- "Screen.Board.List.Rows.Row3" under a ScreenGui
local function resolve(root: Instance, path: string): GuiObject?
	local node: Instance? = root
	for _, part in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return if node ~= nil and node:IsA("GuiObject") then node else nil
end

------------------------------------------------------------------------------------------------
-- Saving
------------------------------------------------------------------------------------------------

local function save(step: number)
	state.Saved = step
	local ok, err = pcall(function()
		SettingsController:Set(TutorialModel.SettingKey, step)
		SettingsController:Flush()
	end)
	if not ok then
		warnOnce("save", "TutorialStep could not be saved: " .. tostring(err))
	end
end

------------------------------------------------------------------------------------------------
-- View, hider, HUD
------------------------------------------------------------------------------------------------

local function releaseHud()
	if state.HudHidden then
		state.HudHidden = false
		call(sibling("UIController"), "SetHudVisible", true)
	end
end

local function releaseAll()
	if hider ~= nil then
		hider:Release()
	end
	releaseHud()
end

local function dropTargets()
	for _, c in state.TargetConns do
		c:Disconnect()
	end
	table.clear(state.TargetConns)
end

-- (2026-11-24) module attribute Narrator = false: the tutorial runs without COACH's lines
local function narratorOn(): boolean
	return script:GetAttribute("Narrator") ~= false
end

local finish: (boolean) -> ()

-- D18 (the Narrator Prompt plan): the grey SKIP TUTORIAL reply, SURE? on the first press
local function skipTutorial()
	save(TutorialModel.Total)
	log:Info("tutorial skipped at step %d", state.Done + 1)
	finish(false)
end

local function say(line: any)
	if narrator == nil then
		return
	end
	local replies = nil
	if line.Skip and script:GetAttribute("AllowSkip") ~= false then
		replies = { { Id = "Skip", Text = "SKIP TUTORIAL", Color = "Grey", Confirm = true } }
	end
	narrator:Say({
		Speaker = TutorialModel.Speaker,
		Text = line.Text,
		Replies = replies,
		Wait = line.Wait,
		HandOver = line.HandOver,
		Auto = line.Auto,
		Compact = line.Compact or state.IsMatch,
	}, function(reply: string?)
		if reply == "Skip" and state.Running then
			skipTutorial()
		end
	end)
end

function finish(celebrate: boolean)
	if state.Finished then
		return
	end
	state.Finished = true
	state.Running = false
	state.FinishedAt = now()
	state.Focus, state.FocusKey = nil, nil
	dropTargets()
	releaseAll()
	if view ~= nil then
		if celebrate then
			view:Celebrate()
			pcall(UiFx.PlaySound, UiFx.Sounds.Confirm)
		else
			view:Hide()
		end
	end
	if narrator ~= nil then
		if celebrate and narratorOn() then
			say(TutorialModel.Lines.Complete)
		elseif narrator:IsOpen() then
			narrator:Close()
		end
	end
end

local function ensureView(): any
	if view ~= nil then
		return view
	end
	local pg = playerGui()
	if pg == nil then
		return nil
	end
	local steps = {}
	for _, step in TutorialModel.Steps do
		table.insert(steps, { Title = step.Title })
	end
	view = TutorialView.new(pg, {
		Steps = steps,
		-- (2026-11-24) SKIP TUTORIAL moved to the narrator's grey reply (D18); the tracker's link stays off unless the
		-- narrator is switched off
		AllowSkip = script:GetAttribute("AllowSkip") ~= false and not narratorOn(),
		OnSkip = skipTutorial,
	})
	local portrait = script:GetAttribute("PortraitImage")
	narrator = NarratorView.new(pg, { PortraitImage = if type(portrait) == "string" then portrait else nil })
	hider = UiHider.new(pg, {
		-- UiScreens knows whether its own screens should be up (a screen it closed meanwhile stays closed)
		Truth = function(inst: Instance, prop: string): boolean?
			if prop ~= "Enabled" then
				return nil
			end
			if UiScreens:Get(inst.Name) == inst then
				return UiScreens:IsShown(inst.Name)
			end
			return nil
		end,
	})
	view:SetProgress(state.Done, false)
	view:Show()
	return view
end

------------------------------------------------------------------------------------------------
-- Clicks on the highlighted target
------------------------------------------------------------------------------------------------

local function noteClick()
	local f = state.Focus
	if f ~= nil and f.Click ~= nil then
		state.Clicked[f.Click] = true
	end
end

local function onInput(input: InputObject)
	-- the narrator: Enter, or pad A unless a reply has the selection (its own Activated chooses it)
	if narrator ~= nil and narrator:IsOpen() then
		local key = input.KeyCode
		if key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			narrator:Press()
			return
		elseif key == Enum.KeyCode.ButtonA then
			local selected = GuiService.SelectedObject
			if selected == nil or not selected:IsDescendantOf(narrator.Gui) then
				narrator:Press()
			end
			return
		end
	end
	if not state.Running or view == nil then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
		if view:HoleContains(Vector2.new(input.Position.X, input.Position.Y)) then
			noteClick()
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonA then
		local selected = GuiService.SelectedObject
		if selected ~= nil then
			for _, target in state.Targets do
				if selected == target or selected:IsDescendantOf(target) then
					noteClick()
					break
				end
			end
		end
	end
end

-- the game's own click signal: UiFx's handle (clicks, taps, gamepad A, UiFx.Activate), else the button's Activated;
-- on the target and the buttons inside it (a card's hit area)
local function watchButton(button: GuiButton)
	local ok, handle = pcall(UiFx.Get, button)
	if ok and handle ~= nil and handle.Activated ~= nil then
		table.insert(state.TargetConns, handle.Activated:Connect(noteClick))
	else
		table.insert(state.TargetConns, button.Activated:Connect(noteClick))
	end
end

local function watchTargets(targets: { GuiObject })
	dropTargets()
	for _, target in targets do
		if target:IsA("GuiButton") then
			watchButton(target :: GuiButton)
		end
		for _, d in target:GetDescendants() do
			if d:IsA("GuiButton") then
				watchButton(d :: GuiButton)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- The live screens -> a snapshot
------------------------------------------------------------------------------------------------

local function snapshot(): TutorialModel.Snapshot
	local s: TutorialModel.Snapshot = {
		Done = state.Done,
		IsMatch = state.IsMatch,
		Clicked = state.Clicked,
		Picked = state.Picked,
		EquipPicked = state.EquipPicked,
	}
	if state.IsMatch or state.Done >= 2 then
		local equip = sibling("EquipController")
		local _, open = call(equip, "IsOpen")
		if open == true then
			state.EquipOpened = true
		end
		local listStep, cards = nil, nil
		if open == true then
			local ok, info = call(equip, "Inspect")
			if ok and type(info) == "table" and type(info.View) == "table" then
				listStep = info.View.ListStep
				cards = info.View.Cards
			end
		end
		s.Equip = { Open = open == true, Opened = state.EquipOpened, ListStep = listStep, Cards = cards }
		if state.IsMatch then
			return s
		end
	end
	local lobby = sibling("LobbyController")
	local _, screen = call(lobby, "GetScreen")
	s.Screen = screen
	if screen == TutorialModel.Screens.Loadout and lobby ~= nil then
		local getter = (lobby :: any).TutorialWeapons
		if type(getter) == "function" then
			local ok, binder = pcall(getter)
			if ok and binder ~= nil then
				local okInspect, info = call(binder, "Inspect")
				if okInspect and type(info) == "table" then
					s.Loadout = {
						Open = info.Open,
						View = info.View,
						Slot = info.Slot,
						Rows = info.Rows,
						Action = info.Action,
					}
				end
			end
		else
			warnOnce("hook", "LobbyController.TutorialWeapons is missing: the Loadout step can't see its rows")
		end
	end
	local _, mm = call(sibling("MatchmakingController"), "GetState")
	if type(mm) == "table" then
		s.Match = mm.State
	end
	if screen == TutorialModel.Screens.Modes then
		local _, binder = call(sibling("GamemodesController"), "GetBinder")
		if type(binder) == "table" then
			s.SearchCard = binder.SearchCard
		end
	end
	return s
end

------------------------------------------------------------------------------------------------
-- Start / frame
------------------------------------------------------------------------------------------------

local function startRun(forced: boolean)
	state.Running = true
	state.Finished = false
	state.FinishedAt = nil
	state.Forced = forced
	state.Done = TutorialModel.effectiveStep(state.Saved, state.IsMatch)
	if state.Done > state.Saved then
		save(state.Done) -- a match server: picking a mode is behind the player
	end
	table.clear(state.Picked)
	table.clear(state.EquipPicked)
	table.clear(state.Clicked)
	table.clear(state.Said)
	state.LineWaitKey = nil
	state.EquipOpened = false
	state.LastFocusAt = now()
	if view ~= nil then
		view:SetProgress(state.Done, false)
		view:Show()
	end
	log:Info("tutorial running from step %d%s", state.Done + 1, if forced then " (forced)" else "")
end

local function readyToStart(t: number): boolean
	if not state.Known or not enabled() then
		return false
	end
	if not state.Forced and not TutorialModel.shouldRun(state.Saved, state.Matches, state.IsMatch) then
		return false
	end
	if state.IsMatch then
		-- the match's arrival plays first: the tracker comes up with the Loadout Select
		local _, open = call(sibling("EquipController"), "IsOpen")
		return open == true
	end
	local lobby = sibling("LobbyController")
	if lobby == nil then
		return false
	end
	local _, up = call(lobby, "LoadingUp")
	local _, screen = call(lobby, "GetScreen")
	if up == true or screen ~= TutorialModel.Screens.Lobby then
		state.LobbySince = nil
		return false
	end
	state.LobbySince = state.LobbySince or t
	return t - (state.LobbySince :: number) >= START_SETTLE
end

local function applyFocus(f: TutorialModel.Focus?, t: number)
	if f == nil then
		state.Focus = nil
		if state.FocusKey ~= nil then
			state.FocusKey = nil
			dropTargets()
		end
		table.clear(state.Targets)
		view:SetFocus(nil)
		if t - state.LastFocusAt > RELEASE_GRACE then
			releaseAll()
		end
		return
	end
	local gui = screenGui(f.Screen)
	local targets: { GuiObject } = {}
	if gui ~= nil then
		for _, path in f.Paths do
			local target = resolve(gui, path)
			if target ~= nil then
				table.insert(targets, target)
			end
		end
	end
	if #targets == 0 then
		applyFocus(nil, t)
		return
	end
	state.Focus = f
	state.Targets = targets
	if state.FocusKey ~= f.Key then
		state.FocusKey = f.Key
		watchTargets(targets)
		if f.Click ~= nil then
			state.Clicked[f.Click] = nil -- a fresh sub-step needs a fresh click
		end
		-- gamepad: the highlighted button gets the selection
		if UserInputService.GamepadEnabled and not UserInputService.MouseEnabled and targets[1].Selectable then
			GuiService.SelectedObject = targets[1]
		end
	end
	view:SetFocus({ Key = f.Key, Targets = targets, Tooltip = f.Tooltip, Passive = f.Passive })
	-- the game wants this screen up: hide the rest around it (this also brings back a screen the narrator's hold hid,
	-- so the HUD is back before the spotlight lands)
	local name = (gui :: Instance).Name
	local gameShows = UiScreens:Get(name) ~= gui or UiScreens:IsShown(name)
	if gameShows then
		hider:Apply({
			Focus = gui :: ScreenGui,
			Isolate = if f.Isolate then targets[1] else nil,
		})
	end
	if view:IsLive() then
		state.LastFocusAt = t
		if state.IsMatch and not state.HudHidden then
			state.HudHidden = true
			call(sibling("UIController"), "SetHudVisible", false)
		end
	elseif t - state.LastFocusAt > RELEASE_GRACE then
		releaseAll()
	end
end

-- the narrator owns the screen: no spotlight; in the lobby the whole HUD steps aside (the plan's M18), in a menu or the
-- match's Loadout Select that screen stays up under the line
local function holdForNarrator(f: TutorialModel.Focus?, t: number)
	view:SetFocus(nil)
	state.LastFocusAt = t
	local gui = if f ~= nil and f.Screen ~= TutorialModel.Screens.Lobby then screenGui(f.Screen) else nil
	hider:Apply({ Focus = gui :: any })
	if state.IsMatch and not state.HudHidden then
		state.HudHidden = true
		call(sibling("UIController"), "SetHudVisible", false)
	end
end

-- true while COACH talks before this sub-step's spotlight (a line it hasn't said yet, or one still open)
local function narrate(f: TutorialModel.Focus?, t: number): boolean
	if narrator == nil or not narratorOn() then
		return false
	end
	if narrator:IsOpen() then
		holdForNarrator(f, t)
		return true
	end
	if f == nil then
		return false
	end
	local key, line = TutorialModel.lineFor(f.Key, state.Done, state.Said)
	if key == nil or line == nil then
		return false
	end
	if f.Screen ~= TutorialModel.Screens.Lobby then
		-- a menu's line opens at its reveal, never under its open wipe: its target on screen for 0.45 s first
		local gui = screenGui(f.Screen)
		local target = if gui ~= nil then resolve(gui, f.Paths[1]) else nil
		if target == nil or not TutorialView.liveTarget(target) then
			state.LineWaitKey = nil
			return false
		end
		if state.LineWaitKey ~= f.Key then
			state.LineWaitKey = f.Key
			state.LineWaitAt = t
		end
		if t - state.LineWaitAt < 0.45 then
			holdForNarrator(f, t)
			return true
		end
	end
	state.Said[key] = true
	say(line)
	holdForNarrator(f, t)
	return true
end

local function frame(dt: number)
	local t = now()
	if not state.Running then
		if not state.Finished and readyToStart(t) then
			if ensureView() ~= nil then
				startRun(state.Forced)
			end
		end
	end
	if state.Running and view == nil then
		ensureView() -- (DevBridge Start before the PlayerGui was there)
	end
	if state.Running and view ~= nil and t >= nextDecideAt then
		nextDecideAt = t + DECIDE_EVERY
		if not enabled() then
			finish(false)
		else
			local decision = TutorialModel.decide(snapshot())
			if decision.Picked ~= nil then
				state.Picked[decision.Picked] = true
				pcall(UiFx.PlaySound, UiFx.Sounds.Confirm)
			end
			if decision.EquipPicked ~= nil then
				state.EquipPicked[decision.EquipPicked] = true
			end
			if decision.Complete ~= nil then
				local step = decision.Complete :: number
				state.Done = step
				save(step)
				log:Info("tutorial step %d done", step)
				table.clear(state.Clicked)
				if step >= TutorialModel.Total then
					finish(true)
				else
					view:SetProgress(step, true)
					applyFocus(nil, t)
				end
			elseif decision.Picked == nil and decision.EquipPicked == nil then
				if not narrate(decision.Focus, t) then
					applyFocus(decision.Focus, t)
				end
			end
		end
	end
	if hider ~= nil and hider:IsHiding() then
		hider:Step()
	end
	if narrator ~= nil then
		narrator:Step(dt)
	end
	if view ~= nil then
		view:Step(dt)
		if state.Finished and state.FinishedAt ~= nil and t - state.FinishedAt > EXIT_AFTER
			and (narrator == nil or not narrator:IsOpen())
		then
			view:Destroy()
			if narrator ~= nil then
				narrator:Destroy()
			end
			view, hider, narrator = nil, nil, nil
		end
	end
end

------------------------------------------------------------------------------------------------
-- Profile
------------------------------------------------------------------------------------------------

local function onPlayerDataSync(profileView: any)
	if type(profileView) ~= "table" then
		return
	end
	local settings = profileView.Settings
	local stats = profileView.Stats
	if type(stats) == "table" and type(stats.Matches) == "number" then
		state.Matches = stats.Matches
	end
	if not state.Known then
		state.Known = true
		local saved = if type(settings) == "table" then settings[TutorialModel.SettingKey] else nil
		state.Saved = if type(saved) == "number" then math.clamp(math.floor(saved), 0, TutorialModel.Total) else 0
	end
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function TutorialController:Init()
	state.IsMatch = ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) == "Match"
	table.insert(connections, Net.Client.On("PlayerDataSync", onPlayerDataSync) :: any)
end

-- LobbyController's join pop-ups wait while this answers true (its TutorialHeld)
local function holding(): boolean
	return state.Running and not state.IsMatch
end

local devCommand: (string, any) -> any

function TutorialController:Start()
	local lobby = sibling("LobbyController")
	if lobby ~= nil then
		(lobby :: any).TutorialHold = holding
	end
	table.insert(connections, UserInputService.InputBegan:Connect(onInput))
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Last.Value + 10, frame)
	bound = true
	if RunService:IsStudio() then
		local bridge = Instance.new("BindableFunction")
		bridge.Name = "DevBridge"
		bridge.Archivable = false
		bridge.OnInvoke = function(command: string, arg: any): any
			return devCommand(command, arg)
		end
		bridge.Parent = script
	end
end

function TutorialController:Stop()
	if bound then
		bound = false
		pcall(function()
			RunService:UnbindFromRenderStep(RENDER_NAME)
		end)
	end
	for _, c in connections do
		if typeof(c) == "RBXScriptConnection" then
			c:Disconnect()
		elseif type(c) == "table" and type((c :: any).Disconnect) == "function" then
			(c :: any):Disconnect()
		end
	end
	table.clear(connections)
	dropTargets()
	releaseAll()
	if view ~= nil then
		view:Destroy()
		view, hider = nil, nil
	end
	if narrator ~= nil then
		narrator:Destroy()
		narrator = nil
	end
end

function TutorialController:IsRunning(): boolean
	return state.Running
end

function TutorialController:GetStep(): number?
	return if state.Known then state.Saved else nil
end

function TutorialController:Inspect(): { [string]: any }
	local f = state.Focus
	return {
		Enabled = enabled(),
		Known = state.Known,
		Saved = state.Saved,
		Matches = state.Matches,
		IsMatch = state.IsMatch,
		Running = state.Running,
		Finished = state.Finished,
		Done = state.Done,
		Focus = if f ~= nil then { Key = f.Key, Screen = f.Screen, Paths = f.Paths, Tooltip = f.Tooltip } else nil,
		Targets = #state.Targets,
		Picked = table.clone(state.Picked),
		EquipPicked = table.clone(state.EquipPicked),
		Clicked = table.clone(state.Clicked),
		EquipOpened = state.EquipOpened,
		HudHidden = state.HudHidden,
		Hider = if hider ~= nil then hider:Inspect() else nil,
		View = if view ~= nil then view:Inspect() else nil,
		Narrator = if narrator ~= nil then narrator:Inspect() else nil,
		Said = table.clone(state.Said),
		Problems = (function(): { string }
			local out = {}
			for key in state.Problems do
				table.insert(out, key)
			end
			table.sort(out)
			return out
		end)(),
	}
end

devCommand = function(command: string, arg: any): any
	if command == "State" then
		return TutorialController:Inspect()
	elseif command == "Start" then
		state.Known = true
		state.Forced = true
		state.Finished = false
		if view == nil then
			ensureView()
		end
		startRun(true)
	elseif command == "Reset" then
		finish(false)
		save(0)
		state.Finished = false
		state.Forced = false
		state.LobbySince = nil
	elseif command == "SetStep" then
		local n = math.clamp(math.floor(tonumber(arg) or 0), 0, TutorialModel.Total)
		save(n)
		state.Done = n
		if view ~= nil then
			view:SetProgress(n, true)
		end
	elseif command == "Press" then
		-- the narrator's card, as a click / Enter / pad A would
		if narrator ~= nil then
			narrator:Press()
		end
	elseif command == "Reply" then
		-- a narrator reply by id ("Skip": twice, as SURE? asks)
		if narrator ~= nil then
			narrator:Choose(tostring(arg))
		end
	elseif command == "Skip" then
		save(TutorialModel.Total)
		finish(false)
	elseif command == "Complete" then
		save(TutorialModel.Total)
		state.Done = TutorialModel.Total
		finish(true)
	elseif command == "Click" then
		noteClick()
		local target = state.Targets[1]
		if target ~= nil and target:IsA("GuiButton") then
			pcall(UiFx.Activate, target)
		end
	else
		return "unknown command " .. tostring(command)
	end
	return TutorialController:Inspect()
end

-- pure parts for specs
TutorialController.resolve = resolve

return TutorialController
