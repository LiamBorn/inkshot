--!strict
--[[
	UiScreens — binds the designer's 12 ScreenGuis (Studio-authored StarterGui.UI; Documentation/WAVE_H.md
	§4.7) for the wave H screens (Chats 33 / 34 build the behaviour with this and the Client/UI kit).

	At boot the server (UiTemplateService) moves StarterGui.UI to ReplicatedStorage.UITemplates, so the
	engine never copies the screens into PlayerGui on a spawn and their Scaler / BigTextBinder LocalScripts
	never run. This controller then clones each screen ONCE into PlayerGui: every script is stripped from
	the clone before it is parented, ResetOnSpawn = false (it survives respawns), Enabled = false until
	shown, DisplayOrder from the z-order policy (ScreenPolicy), and it attaches the kit:
	  UiScale (replaces the Scalers: strokes, shadows, FitLine labels, text copies, viewport changes),
	  BigText.Bind (replaces BigTextBinder), UiFx.BindAll (every button: states, drips, sounds, gamepad ring,
	  touch hit areas; buttons added later are bound too), and the InkSplatterScreen for InkSplatter.
	Without UITemplates (a server without the relocation) it clones StarterGui.UI the same script-free way
	and removes the engine's copies from PlayerGui.

	API
	  UiScreens.Ready: Signal<()>   UiScreens.Shown: Signal<(name)>   UiScreens.Hidden: Signal<(name)>
	  (2026-10-08) UiScreens.Bound: Signal<(name)>  one screen was bound (before Ready): late waiters (MatchHud)
	  :IsReady() -> boolean          :WaitFor(name, timeout?) -> ScreenGui?  (yields; use in spawned code)
	  :Get(name) -> ScreenGui?       :GetNames() -> { string }     :GetSource() -> "UITemplates" | "StarterGui" | nil
	  :Show(name, options?) -> boolean    options { Transition = "Fade" | "Pop" | "Slide" | "None",
	                                      Duration, Exclusive, Select (gamepad selection), Sound (cue | false) }
	  :Hide(name, options?) -> boolean    options { Transition, Duration, Sound }
	  :Toggle(name, options?) -> boolean (shown afterwards)
	  :IsShown(name) -> boolean      :GetShown() -> { string }
	  :SetDefaultSelection(name, object?)   gamepad selection when the screen shows (default: its first
	                                        visible selectable button)
	  :GetDisplayOrder(name) -> number      :PlaySplatter(options) -> InkSplatter.Handle (InkSplatterScreen)
	  UiScreens.Fx / .Scale / .BigText / .Splatter / .Policy   the Client/UI modules (also requirable)
	Z-order, transitions and flags: ScreenPolicy (Menu screens are exclusive within their layer; Menu /
	Results / Splatted / StageMap screens free the mouse cursor while shown; Menu / Results screens keep
	gamepad selection inside themselves). Escape is untouched (Roblox's menu).
	Studio only: UiScreens.DevBridge (BindableFunction, child of this module) — "State", "Smoke", "Show",
	"Hide", "Hover", "Leave", "Activate", "Splatter", "Release", "Splatting", "Preload", "OpenWipe".
	(2026-10-10, user request: the UI must be preloaded for gameplay) Once the screens are bound, Client/UI/UiPreload
	warms, in the background: every picture in the bound screens (also the parts hidden until their moment), the
	HUD's gun models (ReplicatedStorage.WeaponModels) and every combatant's avatar headshot as records appear.
	(2026-10-10, loading screen) :InspectPreload() -> UiPreload.Inspection? (nil until the preload starts): the join's
	loading screen follows its first wave (LoadingController).
	(2026-11-07, live audit C2: reference/live_audit_2026-11-06/fixes/ui_join, Round 2) :PrioritizePreload(names, extra?):
	the screens the loading screen is about to reveal (and its own art) preload first, ahead of the rest; the loading
	screen's Pictures stage follows only them (InspectPreload().Priority) while the rest keeps warming after the reveal.
	(2026-10-13, user request: opening a UI frame plays the SPAWN effect; reference/ui_frame_open) Show of a screen whose
	ScreenPolicy rule has OpenWipe plays the lobby SPAWN's splat wipe (UiScreens.OpenWipe -> Client/UI/SplatWipe): the
	screen stays off while the player's ink lands, goes up under the cover, and the hole blasts open on it. Show options
	Wipe (nil = the rule unless a Transition is asked for; false = never, e.g. going back; true = always) and OnReveal
	(runs as the screen comes into view: at once, or as the hole starts opening; not if it was hidden meanwhile);
	OnPresent (runs as it goes up: at once, or under the cover). :InspectOpenWipe(); DevBridge "OpenWipe".
	Owner: Chat 30.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)

local UiFolder = script.Parent.Parent.UI
local BigText = require(UiFolder.BigText)
local InkSplatter = require(UiFolder.InkSplatter)
local UiFx = require(UiFolder.UiFx)
local UiScale = require(UiFolder.UiScale)
local UiPreload = require(UiFolder.UiPreload)

local ScreenCloner = require(script.ScreenCloner)
local ScreenPolicy = require(script.ScreenPolicy)
local Transitions = require(script.Transitions)
local OpenWipe = require(script.OpenWipe) -- (2026-10-13) the SPAWN splat wipe on opening a menu

-- (2026-10-29, Lobby Minimal D2; reference/lobby_minimal/build/lead/CHANGES.md) a screen that shows its minimal frame
-- (gui.Minimal, MinimalStyle.LobbyStyle = "Minimal") opens and closes with no splat wipe and no transition of its own:
-- the frame plays the kit's K1 rise itself. LobbyStyle = "Current" brings the wipe and the policy transitions back.
local function showsMinimal(gui: Instance): boolean
	local frame = gui:FindFirstChild("Minimal")
	if frame == nil or not frame:IsA("GuiObject") or not frame.Visible then
		return false
	end
	local ok, on = pcall(function(): boolean
		local config = ReplicatedStorage.Shared.Config
		local style = config:FindFirstChild("MinimalStyle")
		return style ~= nil and (require(style) :: any).isMinimal() == true
	end)
	return ok and on == true
end

type Signal<T...> = Signal.Signal<T...>
type TransitionName = ScreenPolicy.TransitionName

export type ShowOptions = {
	Transition: TransitionName?,
	Duration: number?,
	Exclusive: boolean?,
	Select: GuiObject?,
	Sound: (string | false)?,
	Wipe: boolean?, -- (2026-10-13) the open wipe: nil = the screen's rule unless a Transition is asked for
	OnPresent: (() -> ())?, -- (2026-10-13) the screen goes up (at once, or under the open wipe's cover)
	OnReveal: (() -> ())?, -- (2026-10-13) the screen comes into view (at once, or as the open wipe's hole opens)
}

export type HideOptions = {
	Transition: TransitionName?,
	Duration: number?,
	Sound: (string | false)?,
}

type Entry = {
	Name: string,
	Gui: ScreenGui,
	Serial: number,
	Scale: UiScale.Attachment,
	UnbindBigText: () -> (),
	Connections: { RBXScriptConnection },
}

local TEMPLATE_WAIT = 20 -- seconds to wait for ReplicatedStorage.UITemplates before StarterGui.UI
local CURSOR_REASON = "UiScreens"
local SERIAL_ATTRIBUTE = "UiScreensSerial"
local HIT_AREA_NAME = "UiFxHitArea"

local log = Log.new("UiScreens")

local UiScreens = {
	Name = "UiScreens",
	Dependencies = { "AudioController", "InputController" },

	Ready = Signal.new() :: Signal<()>,
	Bound = Signal.new() :: Signal<string>, -- (2026-10-08) one screen bound (fires before Ready)
	Shown = Signal.new() :: Signal<string>,
	Hidden = Signal.new() :: Signal<string>,

	Fx = UiFx,
	Scale = UiScale,
	BigText = BigText,
	Splatter = InkSplatter,
	Policy = ScreenPolicy,
}

local entries: { [string]: Entry } = {}
local names: { string } = {}
local shown: { [string]: boolean } = {}
local defaultSelections: { [string]: GuiObject } = {}
local connections: { RBXScriptConnection } = {}
local deviceConnection: Signal.Connection? = nil
local ready = false
local source: string? = nil
local serialCounter = 0
local warnedEarly: { [string]: boolean } = {}
local devSplatter: InkSplatter.Handle? = nil
local showSerials: { [string]: number } = {} -- (2026-10-13) bumps per Show: a stale open-wipe callback does nothing
local preloader: UiPreload.Handle? = nil -- (2026-10-10) the UI's art and headshots, warmed after the bind
-- (2026-11-07) the screens to preload first (PrioritizePreload: the join's loading screen asks)
local preloadPriority: { Names: { string }, Extra: { Instance } }? = nil

-- (2026-11-07, live audit C2) the priority roots: the bound screens PrioritizePreload named, then its extra roots (the
-- loading screen's own art) while they are still in the game
local function priorityRoots(): { Instance }
	local roots: { Instance } = {}
	local asked = preloadPriority
	if asked == nil then
		return roots
	end
	for _, name in asked.Names do
		local entry = entries[name]
		if entry ~= nil then
			table.insert(roots, entry.Gui)
		end
	end
	for _, extra in asked.Extra do
		if typeof(extra) == "Instance" and extra.Parent ~= nil then
			table.insert(roots, extra)
		end
	end
	return roots
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function refreshCursor()
	local free = false
	for name in shown do
		if ScreenPolicy.freesCursor(name) then
			free = true
			break
		end
	end
	InputController:SetCursorFree(CURSOR_REASON, free)
end

local function isGamepad(): boolean
	local ok, device = pcall(function(): any
		return InputController:GetDevice()
	end)
	return ok and device == "Gamepad"
end

local function selectIn(name: string, preferred: GuiObject?)
	local entry = entries[name]
	if entry == nil then
		return
	end
	local target: GuiObject? = preferred or defaultSelections[name]
	if target ~= nil and target:IsDescendantOf(entry.Gui) then
		UiFx.Select(target)
		if GuiService.SelectedObject == target then
			return
		end
	end
	local first = UiFx.FirstSelectable(entry.Gui)
	if first ~= nil then
		UiFx.Select(first)
	end
end

-- The shown screen that should own gamepad selection: the highest DisplayOrder among modal screens.
local function topModal(): string?
	local best: string? = nil
	local bestOrder = -math.huge
	for name in shown do
		if ScreenPolicy.layer(name).Modal then
			local order = ScreenPolicy.displayOrder(name)
			if order > bestOrder then
				best, bestOrder = name, order
			end
		end
	end
	return best
end

local function ourScreenOf(object: Instance?): string?
	if object == nil then
		return nil
	end
	for name, entry in entries do
		if object:IsDescendantOf(entry.Gui) then
			return name
		end
	end
	return nil
end

local function adoptButton(gui: ScreenGui, instance: Instance)
	task.defer(function()
		if instance:IsA("GuiButton") and instance.Name ~= HIT_AREA_NAME and instance:IsDescendantOf(gui) then
			UiFx.Button(instance)
		end
	end)
end

local function bindScreen(name: string, template: ScreenGui, playerGui: Instance): Entry
	local gui = ScreenCloner.CloneScreen(template, nil, ScreenPolicy.displayOrder(name))
	serialCounter += 1
	gui:SetAttribute(SERIAL_ATTRIBUTE, serialCounter)
	if ScreenPolicy.layer(name).Modal then
		for _, child in gui:GetChildren() do
			if child:IsA("GuiObject") then
				child.SelectionGroup = true -- gamepad selection stays inside the screen
			end
		end
	end
	gui.Parent = playerGui
	local attachment = UiScale.Attach(gui)
	local unbind = BigText.Bind(gui)
	UiFx.BindAll(gui)
	UiFx.SetRingScale(gui, attachment:GetFactor())
	local entry: Entry = {
		Name = name,
		Gui = gui,
		Serial = serialCounter,
		Scale = attachment,
		UnbindBigText = unbind,
		Connections = {},
	}
	table.insert(entry.Connections, gui.DescendantAdded:Connect(function(instance: Instance)
		adoptButton(gui, instance)
	end))
	return entry
end

local function watchEngineCopies(playerGui: Instance)
	ScreenCloner.RemoveEngineCopies(playerGui)
	table.insert(connections, playerGui.ChildAdded:Connect(function(child: Instance)
		if child.Name == Keys.Instances.StarterUi and child:IsA("Folder") then
			task.defer(function()
				if child.Parent == playerGui then
					child:Destroy()
				end
			end)
		end
	end))
end

local function build()
	local started = os.clock()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui", 30)
	if playerGui == nil then
		log:Warn("no PlayerGui: the designer screens are unavailable")
		return
	end
	watchEngineCopies(playerGui)
	local folder = ReplicatedStorage:WaitForChild(Keys.Instances.UiTemplates, TEMPLATE_WAIT)
	local from: string? = if folder ~= nil then "UITemplates" else nil
	if folder == nil then
		folder, from = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	end
	if folder == nil then
		log:Warn(
			"no ReplicatedStorage.%s or StarterGui.%s: the designer screens are unavailable",
			Keys.Instances.UiTemplates,
			Keys.Instances.StarterUi
		)
		return
	end
	source = from
	local templates: { ScreenGui } = {}
	for _, child in (folder :: Instance):GetChildren() do
		if child:IsA("ScreenGui") then
			table.insert(templates, child)
		end
	end
	table.sort(templates, function(a: ScreenGui, b: ScreenGui): boolean
		return a.Name < b.Name
	end)
	for _, template in templates do
		local name = template.Name
		if entries[name] == nil then
			local ok, result = pcall(bindScreen, name, template, playerGui)
			if ok then
				entries[name] = result
				table.insert(names, name)
				UiScreens.Bound:Fire(name)
			else
				log:Error("could not bind %s: %s", name, tostring(result))
			end
			task.wait() -- one screen per frame: no boot hitch
		end
	end
	local splatter = entries[Keys.UiScreens.InkSplatterScreen]
	InkSplatter.SetDefaultScreen(if splatter ~= nil then splatter.Gui else nil)
	ready = true
	-- (2026-10-08) the time it took: a slow client boot once took ~55 s (waits on the screens can run out)
	log:Info("bound %d designer screen(s) from %s in %.1f s", #names, tostring(source), os.clock() - started)
	UiScreens.Ready:Fire()
	-- (2026-10-10, user request) warm the screens' art, the HUD's gun models and the combatants' headshots, so nothing
	-- pops in the first time it shows during a match (UiPreload: background batches)
	local guis: { Instance } = {}
	for _, name in names do
		local entry = entries[name]
		if entry ~= nil then
			table.insert(guis, entry.Gui)
		end
	end
	local recordsName = Keys.Instances.CombatantsFolder
	local records = ReplicatedStorage:FindFirstChild(recordsName) or ReplicatedStorage:WaitForChild(recordsName, 30)
	preloader = UiPreload.Start({
		Screens = guis,
		Models = ReplicatedStorage:FindFirstChild("WeaponModels"),
		Records = records,
		-- (2026-11-07) the screens about to show first (a PrioritizePreload asked before the preload started)
		Priority = if preloadPriority ~= nil then priorityRoots() else nil,
	})
	local handle = preloader :: UiPreload.Handle
	task.spawn(function()
		local began = os.clock()
		while not handle:Inspect().Done and os.clock() - began < 120 do
			task.wait(0.5)
		end
		local seen = handle:Inspect()
		log:Info("preloaded %d UI asset(s) in %.1f s (%d failed); headshots follow the combatants", seen.Loaded, os.clock() - began, seen.Failed)
	end)
end

------------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------------

function UiScreens:IsReady(): boolean
	return ready
end

-- (2026-10-10, loading screen) the UI preload's counts: Queued / Loaded / Failed / Pending / Headshots / Done
function UiScreens:InspectPreload(): UiPreload.Inspection?
	return if preloader ~= nil then (preloader :: UiPreload.Handle):Inspect() else nil
end

-- (2026-11-07, live audit C2) The screens about to show (the join's loading screen asks: the lobby, or the match HUD on
-- a match server) and `extra` roots (its own art) preload first; InspectPreload().Priority follows them. Asked before
-- the preload starts, it waits for it; a later call replaces the set (the Studio trip's arrival and return).
function UiScreens:PrioritizePreload(names: { string }, extra: { Instance }?)
	preloadPriority = { Names = table.clone(names), Extra = if extra ~= nil then table.clone(extra) else {} }
	if preloader ~= nil then
		(preloader :: UiPreload.Handle):Prioritize(priorityRoots())
	end
end

function UiScreens:GetSource(): string?
	return source
end

function UiScreens:Get(name: string): ScreenGui?
	local entry = entries[name]
	return if entry ~= nil then entry.Gui else nil
end

function UiScreens:GetNames(): { string }
	return table.clone(names)
end

-- Yields until the screen is bound (or timeout seconds, default 30). Call from spawned code, never Init.
function UiScreens:WaitFor(name: string, timeout: number?): ScreenGui?
	local deadline = os.clock() + (timeout or 30)
	while entries[name] == nil and os.clock() < deadline do
		if ready then
			return nil -- bound everything: this screen does not exist
		end
		task.wait(0.1)
	end
	return UiScreens:Get(name)
end

function UiScreens:IsShown(name: string): boolean
	return shown[name] == true
end

function UiScreens:GetShown(): { string }
	local list: { string } = {}
	for name in shown do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

function UiScreens:GetDisplayOrder(name: string): number
	return ScreenPolicy.displayOrder(name)
end

function UiScreens:SetDefaultSelection(name: string, object: GuiObject?)
	if type(name) ~= "string" then
		error("UiScreens:SetDefaultSelection: name must be a string", 2)
	end
	defaultSelections[name] = object :: any
end

function UiScreens:Hide(name: string, options: HideOptions?): boolean
	local entry = entries[name]
	if entry == nil or not shown[name] then
		return false
	end
	local opts: HideOptions = options or {}
	shown[name] = nil
	local gui = entry.Gui
	UiFx.ResetButtons(gui)
	local selected = GuiService.SelectedObject
	if selected ~= nil and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
		local next = topModal()
		if next ~= nil and isGamepad() then
			selectIn(next, nil)
		end
	end
	local transition: TransitionName = if opts.Transition == nil and showsMinimal(gui)
		then "None"
		else ScreenPolicy.transitionFor(name, opts.Transition, UiFx.IsReducedMotion())
	local seconds = opts.Duration or ScreenPolicy.Transitions[transition].Out
	Transitions.Play(gui, transition, "Out", seconds, function(completed: boolean)
		if completed and not shown[name] then
			gui.Enabled = false
		end
	end)
	refreshCursor()
	local rule = ScreenPolicy.rule(name)
	UiFx.PlaySound(if opts.Sound ~= nil then opts.Sound else rule.CloseSound)
	UiScreens.Hidden:Fire(name)
	return true
end

function UiScreens:Show(name: string, options: ShowOptions?): boolean
	if type(name) ~= "string" then
		error("UiScreens:Show: name must be a string", 2)
	end
	local entry = entries[name]
	if entry == nil then
		if not ready and not warnedEarly[name] then
			warnedEarly[name] = true
			log:Warn("Show(%s) before the screens are bound (wait for UiScreens.Ready / WaitFor)", name)
		end
		return false
	end
	local opts: ShowOptions = options or {}
	if shown[name] then
		if opts.Select ~= nil then
			UiFx.Select(opts.Select)
		end
		return true
	end
	local rule = ScreenPolicy.rule(name)
	local layer = ScreenPolicy.Layers[rule.Layer]
	local exclusive = if opts.Exclusive ~= nil then opts.Exclusive else layer.Exclusive
	if exclusive then
		for other in shown do
			if other ~= name and ScreenPolicy.rule(other).Layer == rule.Layer then
				UiScreens:Hide(other, { Sound = false })
			end
		end
	end
	shown[name] = true
	local gui = entry.Gui
	local serial = (showSerials[name] or 0) + 1
	showSerials[name] = serial
	local function current(): boolean
		return shown[name] == true and showSerials[name] == serial
	end
	local function present(transition: TransitionName, seconds: number)
		gui.Enabled = true
		entry.Scale:Refresh()
		UiFx.SetRingScale(gui, entry.Scale:GetFactor())
		Transitions.Play(gui, transition, "In", seconds)
		if isGamepad() and (layer.Modal or opts.Select ~= nil) then
			selectIn(name, opts.Select)
		end
		if opts.OnPresent ~= nil then
			task.spawn(opts.OnPresent)
		end
	end
	-- (2026-10-13, user request) opening a menu plays the SPAWN splat wipe: the screen stays off while the ink lands,
	-- goes up under the cover (no transition of its own), and the hole blasts open on it
	local wiped = false
	local minimal = opts.Transition == nil and opts.Wipe ~= true and showsMinimal(gui)
	local wantsWipe = if minimal then false
		elseif opts.Wipe ~= nil then opts.Wipe
		else (opts.Transition == nil and rule.OpenWipe == true)
	local wipeScreen = if wantsWipe then UiScreens:Get(Keys.UiScreens.InkSplatterScreen) else nil
	if wantsWipe and OpenWipe.CanOpen(wipeScreen) then
		Transitions.Cancel(gui)
		gui.Enabled = false
		Transitions.SetVisibility(gui, 0)
		local onReveal = opts.OnReveal
		wiped = OpenWipe.Open(wipeScreen, function()
			if current() then
				present("None", 0)
			end
		end, if onReveal ~= nil
			then function()
				if current() then
					onReveal()
				end
			end
			else nil)
	end
	if not wiped then
		local transition: TransitionName = if minimal
			then "None"
			else ScreenPolicy.transitionFor(name, opts.Transition, UiFx.IsReducedMotion())
		present(transition, opts.Duration or ScreenPolicy.Transitions[transition].In)
		if opts.OnReveal ~= nil then
			task.spawn(opts.OnReveal)
		end
	end
	refreshCursor()
	-- (2026-10-13) with the wipe its own splat-in / splat-clear cues play (as on SPAWN), not the screen's open cue
	UiFx.PlaySound(if opts.Sound ~= nil then opts.Sound elseif wiped then false else rule.OpenSound)
	UiScreens.Shown:Fire(name)
	return true
end

function UiScreens:Toggle(name: string, options: ShowOptions?): boolean
	if shown[name] then
		UiScreens:Hide(name, options :: any)
		return false
	end
	return UiScreens:Show(name, options)
end

-- (2026-10-13) The menus' open wipe (OpenWipe.Inspect: Enabled, Style, Hold, Playing, Phase, Opens, Played, LastSkip).
function UiScreens:InspectOpenWipe(): { [string]: any }
	return OpenWipe.Inspect()
end

-- The ink transition on the InkSplatterScreen clone (see Client/UI/InkSplatter).
function UiScreens:PlaySplatter(options: InkSplatter.PlayOptions): InkSplatter.Handle
	local merged = table.clone(options)
	if merged.Screen == nil then
		merged.Screen = UiScreens:Get(Keys.UiScreens.InkSplatterScreen)
	end
	return InkSplatter.Play(merged)
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge (scripted playtests)
------------------------------------------------------------------------------------------------

local function findPath(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(part) else nil
	end
	return current
end

local function smoke(): { [string]: any }
	local problems: { string } = {}
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local counts: { [string]: number } = {}
	local serials: { [string]: number } = {}
	local expected = 0
	for _, name in Keys.UiScreens :: { [string]: string } do
		expected += 1
		local entry = entries[name]
		if entry == nil then
			table.insert(problems, name .. ": not bound")
			continue
		end
		local gui = entry.Gui
		serials[name] = entry.Serial
		local count = 0
		if playerGui ~= nil then
			for _, child in playerGui:GetChildren() do
				if child.Name == name then
					count += 1
				end
			end
		end
		counts[name] = count
		if count ~= 1 then
			table.insert(problems, string.format("%s: %d copies in PlayerGui", name, count))
		end
		if gui.Parent ~= playerGui then
			table.insert(problems, name .. ": clone not in PlayerGui")
		end
		local scripts = ScreenCloner.CountScripts(gui)
		if scripts ~= 0 then
			table.insert(problems, string.format("%s: %d script(s) in the clone", name, scripts))
		end
		if gui.ResetOnSpawn then
			table.insert(problems, name .. ": ResetOnSpawn")
		end
		if gui.DisplayOrder ~= ScreenPolicy.displayOrder(name) then
			table.insert(problems, name .. ": DisplayOrder " .. gui.DisplayOrder)
		end
		if gui:GetAttribute(SERIAL_ATTRIBUTE) ~= entry.Serial then
			table.insert(problems, name .. ": serial changed")
		end
	end
	if #names ~= expected then
		table.insert(problems, string.format("%d screens bound, %d expected", #names, expected))
	end
	local engineCopies = 0
	if playerGui ~= nil then
		for _, child in playerGui:GetChildren() do
			if child.Name == Keys.Instances.StarterUi then
				engineCopies += 1
			end
		end
	end
	if engineCopies > 0 then
		table.insert(problems, string.format("%d StarterGui copies in PlayerGui", engineCopies))
	end
	if StarterGui:FindFirstChild(Keys.Instances.StarterUi) ~= nil then
		table.insert(problems, "StarterGui.UI still exists (the server did not relocate it)")
	end
	-- Pixel values follow UiScale's math at the current size.
	local strokes, strokeErrors = 0, 0
	local factors: { [string]: number } = {}
	for name, entry in entries do
		local factor = UiScale.FactorOf(entry.Gui)
		factors[name] = factor
		for _, descendant in entry.Gui:GetDescendants() do
			if descendant:IsA("UIStroke") then
				local base = descendant:GetAttribute(Keys.UiAttributes.BaseThickness)
				if type(base) == "number" then
					strokes += 1
					local big = descendant.Parent and descendant.Parent:FindFirstChild("BigText")
					local k = if big ~= nil and big:IsA("UIScale") then big.Scale else 1
					local want = UiScale.strokeThickness(base, factor, k)
					if math.abs(descendant.Thickness - want) > 1e-3 then
						strokeErrors += 1
					end
				end
			end
		end
	end
	if strokeErrors > 0 then
		table.insert(problems, string.format("%d of %d strokes off the UiScale math", strokeErrors, strokes))
	end
	return {
		Ok = #problems == 0,
		Problems = problems,
		Source = source,
		Ready = ready,
		Counts = counts,
		Serials = serials,
		Strokes = strokes,
		Factors = factors,
		Viewport = if Workspace.CurrentCamera ~= nil then tostring(Workspace.CurrentCamera.ViewportSize) else "?",
	}
end

local function devCommand(command: string, arg: any): any
	if command == "Ping" then
		return "pong"
	elseif command == "OpenWipe" then
		-- (2026-10-13) the menus' open wipe: its state
		return OpenWipe.Inspect()
	elseif command == "Preload" then
		-- (2026-10-10) the UI preload's counts: Queued / Loaded / Failed / Pending / Headshots / Done
		return if preloader ~= nil then (preloader :: UiPreload.Handle):Inspect() else nil
	elseif command == "State" then
		local screens: { [string]: any } = {}
		for name, entry in entries do
			screens[name] = {
				Enabled = entry.Gui.Enabled,
				Shown = shown[name] == true,
				DisplayOrder = entry.Gui.DisplayOrder,
				Descendants = #entry.Gui:GetDescendants(),
				Scripts = ScreenCloner.CountScripts(entry.Gui),
				Factor = entry.Scale:GetFactor(),
			}
		end
		return {
			Ready = ready,
			Source = source,
			Screens = screens,
			Shown = UiScreens:GetShown(),
			Preload = if preloader ~= nil then (preloader :: UiPreload.Handle):Inspect() else nil, -- (2026-10-10)
			OpenWipe = OpenWipe.Inspect(), -- (2026-10-13)
		}
	elseif command == "Smoke" then
		return smoke()
	elseif command == "Show" then
		return UiScreens:Show(arg)
	elseif command == "Hide" then
		return UiScreens:Hide(arg)
	elseif command == "Hover" or command == "Leave" or command == "Activate" then
		local args = arg :: { Screen: string, Path: string }
		local gui = UiScreens:Get(args.Screen)
		local target = if gui ~= nil then findPath(gui, args.Path) else nil
		local handle = if target ~= nil then UiFx.Get(target) else nil
		if handle == nil then
			return false
		end
		if command == "Hover" then
			handle:Feed("PointerEnter")
		elseif command == "Leave" then
			handle:Feed("PointerLeave")
		else
			UiFx.Activate(target :: Instance)
		end
		return handle:GetVisual()
	elseif command == "Splatter" then
		local args = if type(arg) == "table" then arg else {}
		devSplatter = UiScreens:PlaySplatter({
			Color = if typeof(args.Color) == "Color3" then args.Color else Color3.fromRGB(178, 240, 44),
			Hold = if type(args.Hold) == "number" then args.Hold else nil,
			WaitForRelease = args.WaitForRelease ~= false,
		})
		return true
	elseif command == "Release" then
		local handle = devSplatter
		if handle ~= nil then
			handle:Release()
			return true
		end
		return false
	elseif command == "Splatting" then
		local handle = devSplatter
		if handle == nil then
			return nil
		end
		return { Phase = handle:GetPhase(), Covered = handle:IsCovered(), Done = handle:IsDone() }
	end
	error("UiScreens.DevBridge: unknown command " .. tostring(command), 2)
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = devCommand
	bridge.Parent = script
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function UiScreens:Init()
	UiFx.Configure({
		PlaySound = function(cue: string)
			AudioController:Play(cue)
		end,
	})
end

function UiScreens:Start()
	deviceConnection = InputController.DeviceChanged:Connect(function(device: string)
		local selected = GuiService.SelectedObject
		if device == "Gamepad" then
			if selected == nil then
				local name = topModal()
				if name ~= nil then
					selectIn(name, nil)
				end
			end
		elseif ourScreenOf(selected) ~= nil then
			GuiService.SelectedObject = nil -- the ring is a gamepad affordance
		end
	end)
	installDevBridge()
	task.spawn(function()
		local ok, err = pcall(function(): string?
			build()
			return nil
		end)
		if not ok then
			log:Error("binding the designer screens failed: %s", tostring(err))
		end
	end)
end

function UiScreens:Stop()
	if preloader ~= nil then
		(preloader :: UiPreload.Handle):Stop()
		preloader = nil
	end
	local device = deviceConnection
	if device ~= nil then
		device:Disconnect()
		deviceConnection = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, entry in entries do
		entry.Scale:Destroy()
		entry.UnbindBigText()
		for _, connection in entry.Connections do
			connection:Disconnect()
		end
	end
end

return UiScreens
