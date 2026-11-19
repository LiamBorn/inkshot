-- async wrapper: the leak probe runs in a thread; its report lands in ServerStorage.DevTools attribute HudR8Leak
local DevToolsNote = game:GetService("ServerStorage").DevTools
DevToolsNote:SetAttribute("HudR8Leak", "running")
task.spawn(function()
	local okAll, res = pcall(function(): string
-- audit-hud-ui round 8 (client_ui_hud#10), READ-ONLY probe: every HUD / Settings binder the finding names, bound TWICE on one
-- script-free copy of its template (bind, step, Destroy, bind again, step), the way a rebuild on the same ScreenGuis would.
-- Reports per binder: what Destroy leaves (instances not in the pristine copy), what it does not restore (template parts gone),
-- what the second bind duplicates or misses against the first, UiFx button handles still alive after Destroy, and the gui's
-- attributes left. MatchHud: does Destroy reach CombatText / StageMap / the MatchEndShow, and does the bind thread stop.
-- Fresh modules (DevTools.FreshRequire); the copies live in an unparented Folder and are destroyed at the end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local DevTools = game:GetService("ServerStorage").DevTools

local F = loadstring(DevTools.FreshRequire.Source)().new()
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Screens = MatchHudFolder.Screens
local ScreenCloner = F:Require(Controllers.UiScreens.ScreenCloner)
local Store = F:Require(MatchHudFolder.Store)
local UiFx = F:Require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local ATTR = Keys.CombatantAttributes

local out = {}
local hostAll = Instance.new("Folder")
hostAll.Name = "LeakProbe"
hostAll.Archivable = false

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 16 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 30 - id)
		store:ApplyAttribute(id, ATTR.Deaths, 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128,
		[ATTR.MaxHP] = 200,
		[ATTR.Ink] = 62,
		[ATTR.MaxInk] = 100,
		[ATTR.ActiveSlot] = 2,
		[ATTR.Ammo] = 9,
		[ATTR.MagSize] = 12,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 125.4, Overtime = false, Data = { ScoreLimit = 500 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 345 }, { Id = 2, Score = 290 } }, Combatants = {} })
	local rows = {}
	for id = 1, 16 do
		table.insert(rows, { CombatantId = id, TeamId = if id % 2 == 1 then 1 else 2, Score = 30 - id, Kills = 30 - id, Deaths = 2, Assists = 1, TurfPoints = 0, Medals = if id == 2 then { "MVP" } else {}, Left = id == 16 })
	end
	store.Results = { MatchId = "m1", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", DurationPlayed = 600, Winner = { Kind = "Team", TeamId = 2, Reason = "Score limit" }, Teams = { { TeamId = 1, Score = 461 }, { TeamId = 2, Score = 500 } }, Combatants = rows }
	store.Reward = { Xp = 340, Currency = 60, Lines = {}, LeveledUp = false }
	return store
end

local function snap(root: Instance): { [string]: number }
	local counts: { [string]: number } = {}
	local base = #root:GetFullName()
	for _, d in root:GetDescendants() do
		local key = string.sub(d:GetFullName(), base + 2) .. "|" .. d.ClassName
		counts[key] = (counts[key] or 0) + 1
	end
	return counts
end
local function delta(a: { [string]: number }, b: { [string]: number }): string
	local n, names = 0, {}
	for k, c in b do
		local extra = c - (a[k] or 0)
		if extra > 0 then
			n += extra
			if #names < 5 then
				table.insert(names, k .. (if extra > 1 then " x" .. extra else ""))
			end
		end
	end
	return if n == 0 then "0" else n .. " (" .. table.concat(names, ", ") .. (if n > #names then ", …" else "") .. ")"
end
local function liveHandles(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and UiFx.Get(d) ~= nil then
			n += 1
		end
	end
	return n
end
local function attrDelta(before: { [string]: any }, gui: Instance): string
	local parts = {}
	for k, v in gui:GetAttributes() do
		if before[k] ~= v then
			table.insert(parts, k .. "=" .. tostring(v))
		end
	end
	return if #parts == 0 then "-" else table.concat(parts, ", ")
end

-- one binder: make(gui) -> (binder, step(binder)); hasDestroy false = the module has no Destroy
local function probe(label: string, templateName: string, make: (ScreenGui) -> any, step: ((any) -> ())?)
	local ok, err = pcall(function()
		local source = template(templateName)
		if source == nil then
			table.insert(out, label .. ": no template " .. templateName)
			return
		end
		local host = Instance.new("Folder")
		host.Parent = hostAll
		local gui = ScreenCloner.CloneScreen(source, host)
		local s0 = snap(gui)
		local a0 = gui:GetAttributes()
		local a = make(gui)
		if step ~= nil then
			pcall(step, a)
		end
		local s1 = snap(gui)
		local destroyOk, destroyErr = true, nil
		if type(a.Destroy) == "function" then
			destroyOk, destroyErr = pcall(a.Destroy, a)
		else
			destroyOk, destroyErr = false, "NO Destroy"
		end
		local s2 = snap(gui)
		local handles = liveHandles(gui)
		local attrs = attrDelta(a0, gui)
		local bOk, b = pcall(make, gui)
		local s3 = nil
		if bOk then
			if step ~= nil then
				pcall(step, b)
			end
			s3 = snap(gui)
			if type(b.Destroy) == "function" then
				pcall(b.Destroy, b)
			end
		end
		table.insert(out, string.format("%s: Destroy %s | left after Destroy %s | gone after Destroy %s | handles alive %d | attrs left %s",
			label, if destroyOk then "ok" else tostring(destroyErr), delta(s0, s2), delta(s2, s0), handles, attrs))
		if s3 ~= nil then
			table.insert(out, string.format("    rebind: extra %s | missing %s", delta(s1, s3), delta(s3, s1)))
		else
			table.insert(out, "    rebind FAILED: " .. string.sub(tostring(b), 1, 200))
		end
	end)
	if not ok then
		table.insert(out, label .. ": probe error " .. string.sub(tostring(err), 1, 300))
	end
end

local function frame(now: number): any
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end

-- 1. the old HUD binder (still bound on the live HUD template beside GameplayHUDNew)
local GameplayScreen = F:Require(Screens.GameplayScreen)
probe("GameplayScreen", "GameplayHUDScreen", function(gui)
	return GameplayScreen.new({ Gui = gui, Store = world() })
end, function(s)
	for i = 1, 3 do
		s:Step(frame(i))
	end
end)
-- 2. combat text
local CombatTextScreen = F:Require(Screens.CombatTextScreen)
probe("CombatTextScreen", "CombatTextScreen", function(gui)
	return CombatTextScreen.new(gui)
end, nil)
-- 3. results
local ResultsScreen = F:Require(Screens.ResultsScreen)
probe("ResultsScreen", "ResultsScreen", function(gui)
	return ResultsScreen.new(gui, world(), function() end)
end, function(s)
	s:Step()
end)
-- 4. the stage map (no Destroy today)
local StageMapScreen = F:Require(Screens.StageMapScreen)
probe("StageMapScreen", "StageMapScreen", function(gui)
	return StageMapScreen.new(gui, world())
end, function(s)
	s:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
end)
-- 5. the judging meter
local JudgingMeterScreen = F:Require(Screens.JudgingMeterScreen)
probe("JudgingMeterScreen", "JudgingMeterScreen", function(gui)
	return JudgingMeterScreen.new(gui)
end, function(s)
	pcall(function()
		local JudgeModel = F:Require(Controllers.UIController.ViewModels.JudgeModel)
		local data = { Kind = "Score", FractionA = 0.4, FractionB = 0.6, ScoreA = 40, ScoreB = 60, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "B" }
		s:Render(1, JudgeModel.sample(1, data, 1, nil), false)
	end)
end)
-- 6. the death screen (the dispatcher: V2 on the live Final template)
local Dispatcher = F:Require(Screens.SplattedScreen)
probe("SplattedScreen(V2)", "SplattedScreen", function(gui)
	local api = {
		LocalColor = function()
			return Color3.new(0.6, 1, 0.1)
		end,
		RequestRespawnNow = function() end,
		SetShown = function(shown: boolean)
			gui.Enabled = shown
		end,
		CanRespawn = function()
			return true
		end,
		KillerHealth = function()
			return nil
		end,
		RequestLeave = function()
			return true
		end,
	}
	return Dispatcher.new(api :: any, function()
		return gui
	end)
end, function(s)
	local died = Workspace:GetServerTimeNow()
	s:Show({ KillerName = "Juno", WeaponId = "InkSniper", SourceKind = "Weapon", Color = Color3.new(1, 0, 1), RespawnAt = died + 10, ReadyAt = died + 5, DiedAt = died, KillerUserId = 156, KillerId = 4 }, 0)
	for i = 1, 30 do
		s:Step({ Dt = 1 / 30, Now = i / 30, ServerNow = died + i / 30, Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = nil })
	end
end)
-- 7. Settings (Final) with a fake app
local SettingsFinal = F:Require(Controllers.UIController.Menus.Screens.SettingsFinal)
local SettingsBinding = F:Require(Controllers.UIController.Menus.Model.SettingsBinding)
local SettingsSchema = F:Require(Controllers.SettingsController.SettingsSchema)
local Signal = F:Require(ReplicatedStorage.Shared.Utilities.Signal)
local canvases = {}
probe("SettingsFinal", "SettingsScreen", function(gui)
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return "KeyboardMouse"
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
	}
	local canvas = Instance.new("Frame")
	table.insert(canvases, canvas)
	return SettingsFinal.new(app, canvas, gui, nil)
end, nil)
for _, c in canvases do
	c:Destroy()
end

-- 8. MatchHud: Destroy's reach and the bind thread
local okHud, errHud = pcall(function()
	local MatchHud = F:Require(MatchHudFolder)
	local Bindings = F:Require(MatchHudFolder.Bindings)
	local folder = Bindings.ensurePreviewFolder(hostAll)
	local waits = { 0 }
	local fakeUi: any = {
		WaitFor = function(_self: any, _name: string, _timeout: number?): any
			waits[1] += 1
			task.wait(0.2)
			return nil
		end,
		Get = function()
			return nil
		end,
		Hide = function()
			return false
		end,
		Show = function()
			return false
		end,
		IsShown = function()
			return false
		end,
	}
	local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder), UiScreens = fakeUi } :: any)
	local called = {}
	local h: any = hud
	for _, name in { "CombatText", "StageMap" } do
		h._screens[name] = {
			Destroy = function()
				table.insert(called, name)
			end,
		}
	end
	local hadShow = h._show ~= nil
	local realShow = h._show
	h._show = {
		Destroy = function()
			table.insert(called, "MatchEndShow")
		end,
	}
	task.wait(0.3)
	hud:Destroy()
	local at = waits[1]
	task.wait(0.7)
	table.insert(out, string.format("MatchHud: Destroy reached [%s] of CombatText, StageMap, MatchEndShow | bind thread WaitFor calls %d at Destroy, %d 0.7 s later (%s) | real MatchEndShow made here: %s",
		table.concat(called, ", "), at, waits[1], if waits[1] > at then "STILL RUNNING" else "stopped", tostring(hadShow)))
	if realShow ~= nil and type(realShow.Destroy) == "function" then
		pcall(realShow.Destroy, realShow)
	end
end)
if not okHud then
	table.insert(out, "MatchHud: probe error " .. string.sub(tostring(errHud), 1, 300))
end
-- which of the modules have a Destroy at all
for _, m in { Screens.CombatTextScreen, Screens.StageMapScreen, MatchHudFolder:FindFirstChild("MatchEndShow") } do
	if m ~= nil then
		local okM, mod = pcall(F.Require, F, m)
		table.insert(out, string.format("%s.Destroy: %s", m.Name, if okM and type(mod) == "table" and type(mod.Destroy) == "function" then "yes" else "NO"))
	end
end
hostAll:Destroy()
return table.concat(out, "\n")

	end)
	DevToolsNote:SetAttribute("HudR8Leak", if okAll then res else "ERROR " .. string.sub(tostring(res), 1, 500))
end)
return "started"
