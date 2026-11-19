-- audit-hud-ui round 8, window B: the teardown of SettingsFinal, SplattedScreenV2 and GameplayScreen (UiRestore, marks)
-- + the spec Audit/Hud/Teardown (client_ui_hud#10). Gated; runs -> DevTools attribute HudR8B.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal, Base = 209820269, After = 687002191, Swaps = {
	{ [==[local UiScale = require(Menus.Parent.Parent.Parent.UI.UiScale) -- Client.UI.UiScale (its FitLine text fitter)
]==], [==[local UiScale = require(Menus.Parent.Parent.Parent.UI.UiScale) -- Client.UI.UiScale (its FitLine text fitter)
local UiRestore = require(Menus.Parent.Parent.Parent.UI.UiRestore) -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy puts the template back
]==], 1 },
	{ [==[local LOBBY_NAME = "Lobby"
]==], [==[local LOBBY_NAME = "Lobby"
local RUNTIME = "SettingsRuntime" -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) on what the bind made (Destroy removes it)
]==], 1 },
	{ [==[	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
]==], [==[	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored, before this bind changes anything
	local restoreSnap = UiRestore.capture(gui)
]==], 1 },
	{ [==[	gui:SetAttribute("SettingsBound", true)
	self:_relayout(true)
	return self :: SettingsFinal
end
]==], [==[	gui:SetAttribute("SettingsBound", true)
	self:_relayout(true)
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) what the bind made carries RUNTIME (Destroy)
	UiRestore.markNew(restoreSnap, RUNTIME)
	self._restore = restoreSnap
	return self :: SettingsFinal
end
]==], 1 },
	{ [==[			local made = Instance.new("UIScale")
			made.Name = "ViewScale"
]==], [==[			local made = Instance.new("UIScale")
			made.Name = "ViewScale"
			made:SetAttribute(RUNTIME, true) -- (2026-11-14) a preview's scale: Destroy removes it
]==], 1 },
	{ [==[	self._blank:Destroy()
	self.Root:Destroy()
end
]==], [==[	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored again: what this screen made
	-- goes, the row prototypes go back into the List, every part's look and place is put back, and the gui is no longer
	-- "already bound", so a later bind on the same ScreenGui works (it fell back to the classic settings before)
	if self._restore ~= nil then
		UiRestore.restore(self._restore, RUNTIME)
		self._restore = nil
	end
	self.Gui:SetAttribute("SettingsBound", nil)
	self._blank:Destroy()
	self.Root:Destroy()
end
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2, Base = 3954081616, After = 2880858769, Swaps = {
	{ [==[local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
]==], [==[local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local UiRestore = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiRestore) -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy puts the template back
]==], 1 },
	{ [==[	local ok, built = pcall(build, gui)
]==], [==[	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template before the view is built (Destroy puts it
	-- back); what the build makes (SplattedScreenParts' drips, falls and flood panels too) is marked RUNTIME at the end
	local restoreSnap = UiRestore.capture(gui)
	local ok, built = pcall(build, gui)
]==], 1 },
	{ [==[	self:SetRespawnKey(self._respawnKey)
	self:SetLobbyKey(self._lobbyKey)
	return view
end
]==], [==[	self:SetRespawnKey(self._respawnKey)
	self:SetLobbyKey(self._lobbyKey)
	UiRestore.markNew(restoreSnap, RUNTIME) -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8)
	local selfAny: any = self
	selfAny._restore = restoreSnap
	return view
end
]==], 1 },
	{ [==[		for _, descendant in view.Gui:GetDescendants() do
			if descendant:GetAttribute(RUNTIME) == true then
				descendant:Destroy()
			end
		end
		Fade.forget(view.Gui)
]==], [==[		-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) SPAWN's and LOBBY's UiFx handles and the jelly's shine
		-- go too, and once what this binder made is gone the template is put back as authored (UiRestore), so a later bind
		-- on the same ScreenGui does not draw a second set of drips, falls and flood panels
		for _, button in { view.Button, if view.Lobby ~= nil then view.Lobby.Button else nil } :: { any } do
			local handle = if button ~= nil then UiFx.Get(button) else nil
			if handle ~= nil then
				handle:Destroy()
			end
		end
		if self._jellyShine ~= nil then
			self._jellyShine:Destroy()
			self._jellyShine = nil
		end
		for _, descendant in view.Gui:GetDescendants() do
			if descendant:GetAttribute(RUNTIME) == true then
				descendant:Destroy()
			end
		end
		local selfAny: any = self
		local snap = selfAny._restore
		selfAny._restore = nil
		if snap ~= nil then
			UiRestore.restore(snap)
		end
		Fade.forget(view.Gui)
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen, Base = 90158967, After = 632580712, Swaps = {
	{ [==[-- A copy of a designer text frame (Frame { Shadow, Text }) next to it, renamed.
local function copyText(]==], [==[-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) RUNTIME marks what this binder makes on the screen
-- (Destroy removes them; the gui is shared with GameplayHUDNew, whose parts stay); ownScale is Ui.scaleOf that marks a
-- scale it had to add
local RUNTIME = "GameplayRuntime"
local function mark(instance: any): any
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function ownScale(object: Instance, name: string): UIScale
	local had = object:FindFirstChild(name)
	local scale = Ui.scaleOf(object, name)
	if had == nil then
		mark(scale)
	end
	return scale
end

-- A copy of a designer text frame (Frame { Shadow, Text }) next to it, renamed.
local function copyText(]==], 1 },
	{ [==[	copy.Parent = parent or source.Parent
]==], [==[	mark(copy)
	copy.Parent = parent or source.Parent
]==], 1 },
	{ [==[		InkSplat.layer(root, "InkFx", 15)
]==], [==[		local hadFx = root:FindFirstChild("InkFx")
		local fx = InkSplat.layer(root, "InkFx", 15)
		if hadFx == nil then
			mark(fx) -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) made here: Destroy removes it
		end
]==], 1 },
	{ [==[			bubble.Parent = fill
]==], [==[			mark(bubble)
			bubble.Parent = fill
]==], 1 },
	{ [==[		flash.Parent = reticle
]==], [==[		mark(flash)
		flash.Parent = reticle
]==], 1 },
	{ [==[	local strip = self._strip
	if strip ~= nil then
		self._strip = nil
		pcall(function()
			strip:Destroy() -- (2026-10-19, Trythis) the strip rows go with the screen
		end)
	end
end
]==], [==[	local strip = self._strip
	if strip ~= nil then
		self._strip = nil
		pcall(function()
			strip:Destroy() -- (2026-10-19, Trythis) the strip rows go with the screen
		end)
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) what this binder made on the screen goes (the Goal, Toast
	-- and Ammo text copies, the InkFx layer it made, the tank's bubbles, the reticle flash, the scales it added), so a
	-- later bind on the same ScreenGui does not copy them a second time
	for _, descendant in self._root:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
	self._toast = nil
end
]==], 1 },
	{ [==[local scale = Ui.scaleOf(part, "HudMotion")]==], [==[local scale = ownScale(part, "HudMotion")]==], 1 },
	{ [==[local reticleScale = Ui.scaleOf(reticle, "HudBloom")]==], [==[local reticleScale = ownScale(reticle, "HudBloom")]==], 1 },
	{ [==[local scale = Ui.scaleOf(part, scaleName)]==], [==[local scale = ownScale(part, scaleName)]==], 1 },
	{ [==[aim.Bloom = Ui.scaleOf(reticle, "HudBloom").Scale]==], [==[aim.Bloom = ownScale(reticle, "HudBloom").Scale]==], 1 },
	{ [==[local bloom = Ui.scaleOf(reticle, "HudBloom")]==], [==[local bloom = ownScale(reticle, "HudBloom")]==], 1 },
} })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local count, from = 0, 1
		while true do
			local a, b = string.find(text, swap[1], from, true)
			if a == nil then
				break
			end
			count += 1
			from = b + 1
		end
		if count ~= swap[3] then
			return string.format("REFUSED (nothing landed): %s swap %d found %d times, expected %d", p.Inst:GetFullName(), i, count, swap[3])
		end
		local pieces, at = {}, 1
		while true do
			local a, b = string.find(text, swap[1], at, true)
			if a == nil then
				break
			end
			table.insert(pieces, string.sub(text, at, a - 1))
			table.insert(pieces, swap[2])
			at = b + 1
		end
		table.insert(pieces, string.sub(text, at))
		text = table.concat(pieces)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] ~= nil and copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if game.StarterPlayer.StarterPlayerScripts.Client.UI:FindFirstChild("UiRestore") == nil then
	return "REFUSED (nothing landed): window A first (no Client.UI.UiRestore)"
end
local NEW = { Name = "Teardown.spec", Parent = game.ServerStorage.Tests.Audit.Hud, Sum = 3511224610, Text = [==[--!strict
-- Audit/Hud/Teardown (2026-11-14, audit client_ui_hud#10; ROUND8.md F; DECISIONS_OVERNIGHT Round 8): the HUD / Settings
-- teardown. Each binder the finding names is bound TWICE on ONE script-free copy of its template (bind, step, Destroy, bind
-- again, step), the way a rebuild on the same ScreenGuis would: Destroy leaves the copy as it was (nothing it made stays,
-- nothing it moved stays away, no UiFx handle alive, no SettingsBound), and the second bind builds what the first did
-- (the judging meter and Settings also draw / lay out the same). MatchHud's Destroy reaches CombatText, the StageMap and
-- the MatchEndShow and stops its bind pass. Latent: nothing calls MatchHud:Destroy in the live flow.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Screens = MatchHudFolder.Screens
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local Store = require(MatchHudFolder.Store)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local MatchHud = require(MatchHudFolder) :: any
local Bindings = require(MatchHudFolder.Bindings) :: any
local MatchEndShow = require(MatchHudFolder.MatchEndShow) :: any
local GameplayScreen = require(Screens.GameplayScreen) :: any
local CombatTextScreen = require(Screens.CombatTextScreen) :: any
local ResultsScreen = require(Screens.ResultsScreen) :: any
local StageMapScreen = require(Screens.StageMapScreen) :: any
local JudgingMeterScreen = require(Screens.JudgingMeterScreen) :: any
local Dispatcher = require(Screens.SplattedScreen) :: any
local JudgeModel = require(Controllers.UIController.ViewModels.JudgeModel) :: any
local SettingsFinal = require(Controllers.UIController.Menus.Screens.SettingsFinal) :: any
local SettingsBinding = require(Controllers.UIController.Menus.Model.SettingsBinding) :: any
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema) :: any

local ATTR = Keys.CombatantAttributes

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
	local attrs: { [string]: any } = {}
	attrs[ATTR.HP] = 128
	attrs[ATTR.MaxHP] = 200
	attrs[ATTR.Ink] = 62
	attrs[ATTR.MaxInk] = 100
	attrs[ATTR.ActiveSlot] = 2
	attrs[ATTR.WeaponPrimary] = "InkAK"
	attrs[ATTR.WeaponSecondary] = "InkPistol"
	attrs[ATTR.WeaponUtility] = "InkGrenade"
	for name, value in attrs do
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

-- what b has more than a: "0", or a count and the first names
local function delta(a: { [string]: number }, b: { [string]: number }): string
	local n, names = 0, {}
	for k, c in b do
		local extra = c - (a[k] or 0)
		if extra > 0 then
			n += extra
			if #names < 4 then
				table.insert(names, k)
			end
		end
	end
	return if n == 0 then "0" else n .. " (" .. table.concat(names, ", ") .. ")"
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

-- a stable text of an Inspect table (numbers to 3 places; instances by class and name)
local function flat(value: any, depth: number?): string
	local d = depth or 0
	local kind = typeof(value)
	if kind == "number" then
		return string.format("%.3f", value)
	elseif kind == "table" then
		if d > 6 then
			return "{...}"
		end
		local keys = {}
		for k in value do
			table.insert(keys, k)
		end
		table.sort(keys, function(x, y)
			return tostring(x) < tostring(y)
		end)
		local parts = {}
		for _, k in keys do
			local v = value[k]
			if type(v) ~= "function" and type(v) ~= "thread" then
				table.insert(parts, tostring(k) .. "=" .. flat(v, d + 1))
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif kind == "Instance" then
		return value.ClassName .. ":" .. value.Name
	end
	return tostring(value)
end

type Run = { Left: string, Gone: string, Handles: number, Attrs: string, Extra: string, Missing: string, First: string?, Second: string? }

-- bind, step, Destroy, bind again, step on one copy; inspect(b) gives what to compare between the two binds
local function twice(templateName: string, make: (ScreenGui) -> any, step: ((any) -> ())?, inspect: ((any) -> any)?): Run
	local source = template(templateName)
	assert(source ~= nil, "no template " .. templateName)
	local host = Instance.new("Folder")
	host.Name = "TeardownSpec"
	host.Archivable = false
	local ok, result = pcall(function(): Run
		local gui = ScreenCloner.CloneScreen(source, host)
		local s0 = snap(gui)
		local a0 = gui:GetAttributes()
		local a = make(gui)
		if step ~= nil then
			step(a)
		end
		local first = if inspect ~= nil then flat(inspect(a)) else nil
		local s1 = snap(gui)
		a:Destroy()
		local s2 = snap(gui)
		local attrs = {}
		for k, v in gui:GetAttributes() do
			if a0[k] ~= v then
				table.insert(attrs, k .. "=" .. tostring(v))
			end
		end
		local run: Run = {
			Left = delta(s0, s2),
			Gone = delta(s2, s0),
			Handles = liveHandles(gui),
			Attrs = if #attrs == 0 then "-" else table.concat(attrs, ", "),
			Extra = "?",
			Missing = "?",
		}
		local b = make(gui)
		if step ~= nil then
			step(b)
		end
		run.Second = if inspect ~= nil then flat(inspect(b)) else nil
		run.First = first
		local s3 = snap(gui)
		run.Extra = delta(s1, s3)
		run.Missing = delta(s3, s1)
		b:Destroy()
		return run
	end)
	host:Destroy()
	if not ok then
		error(result, 0)
	end
	return result :: Run
end

local function clean(t: TestKit.Context, run: Run)
	t.expect(run.Left).toBe("0")
	t.expect(run.Gone).toBe("0")
	t.expect(run.Handles).toBe(0)
	t.expect(run.Attrs).toBe("-")
	t.expect(run.Extra).toBe("0")
	t.expect(run.Missing).toBe("0")
	if run.First ~= nil then
		t.expect(run.Second).toBe(run.First)
	end
end

local function frame(now: number): any
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end

return function(t: TestKit.Context)
	t.describe("HUD / Settings teardown: a rebind on the same ScreenGui (audit client_ui_hud#10)", function()
		t.it("GameplayScreen: Destroy removes its text copies, InkFx, bubbles, flash and scales; a rebind adds no second set", function()
			clean(t, twice("GameplayHUDScreen", function(gui)
				return GameplayScreen.new({ Gui = gui, Store = world() })
			end, function(s)
				for i = 1, 3 do
					s:Step(frame(i))
				end
			end))
		end)

		t.it("CombatTextScreen (a Destroy since 11-14): numbers, pool rows, PopHit, FeedWipes and scales go", function()
			clean(t, twice("CombatTextScreen", function(gui)
				return CombatTextScreen.new(gui)
			end))
		end)

		t.it("ResultsScreen: its row / header / badge copies and the LOBBY handle go; rows back home; a rebind draws the same", function()
			clean(t, twice("ResultsScreen", function(gui)
				return ResultsScreen.new(gui, world(), function() end)
			end, function(s)
				s:Step()
			end, function(s)
				return s:Inspect()
			end))
		end)

		t.it("StageMapScreen (a Destroy since 11-14): the close well's rim, drips and scales go; its handlers end", function()
			clean(t, twice("StageMapScreen", function(gui)
				return StageMapScreen.new(gui, world())
			end, function(s)
				s:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			end))
		end)

		t.it("JudgingMeterScreen: markers and fills back home, nothing left faded: a rebind draws the same meter", function()
			local data = { Kind = "Score", FractionA = 0.4, FractionB = 0.6, ScoreA = 40, ScoreB = 60, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "B" }
			clean(t, twice("JudgingMeterScreen", function(gui)
				return JudgingMeterScreen.new(gui)
			end, function(s)
				s:Render(1, JudgeModel.sample(1, data, 1, nil), false)
			end, function(s)
				return s:Inspect()
			end))
		end)

		t.it("the death screen (V2): its drips, falls, flood panels and handles go; a rebind adds no second set", function()
			clean(t, twice("SplattedScreen", function(gui)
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
			end))
		end)

		t.it("SettingsFinal: the prototypes go home, nothing it made stays, SettingsBound clears: a second bind works", function()
			local canvases = {}
			local run = twice("SettingsScreen", function(gui)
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
			end, nil, function(s)
				local view = s:_inspect()
				return { Layout = view.Layout, Rows = view.Rows, Kinds = view.Kinds, Tab = view.Tab }
			end)
			for _, c in canvases do
				c:Destroy()
			end
			clean(t, run)
		end)

		t.it("MatchHud: Destroy reaches CombatText, the StageMap and the MatchEndShow, and its bind pass stops", function()
			local root = Instance.new("Folder")
			local ok, err = pcall(function()
				local folder = Bindings.ensurePreviewFolder(root)
				local waits = { 0 }
				local fakeUi: any = {
					WaitFor = function(_self: any, _name: string, _timeout: number?): any
						waits[1] += 1
						task.wait(0.1)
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
				local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder), UiScreens = fakeUi })
				local called = {}
				local h: any = hud
				for _, name in { "CombatText", "StageMap" } do
					h._screens[name] = {
						Destroy = function()
							table.insert(called, name)
						end,
					}
				end
				h._show = {
					Destroy = function()
						table.insert(called, "MatchEndShow")
					end,
				}
				task.wait(0.15)
				hud:Destroy()
				local at = waits[1]
				task.wait(0.4)
				t.expect(table.concat(called, ",")).toBe("CombatText,StageMap,MatchEndShow")
				t.expect(waits[1]).toBe(at) -- no wait for a screen after Destroy
				hud:Destroy() -- twice is fine
			end)
			root:Destroy()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("CombatTextScreen, StageMapScreen and MatchEndShow have a Destroy; MatchEndShow's takes its stage down, twice is fine", function()
			t.expect(type(CombatTextScreen.Destroy)).toBe("function")
			t.expect(type(StageMapScreen.Destroy)).toBe("function")
			t.expect(type(MatchEndShow.Destroy)).toBe("function")
			local show = MatchEndShow.new({})
			show:Destroy()
			show:Destroy()
			t.expect(show._destroyed).toBe(true)
		end)
	end)
end
]==] }
local fnNew, cerrNew = loadstring(NEW.Text, "=" .. NEW.Name)
if fnNew == nil then
	return "REFUSED (nothing landed): new module " .. NEW.Name .. " does not compile: " .. tostring(cerrNew)
end
if sum(NEW.Text) ~= NEW.Sum then
	return "REFUSED (nothing landed): new module text checksum"
end
local existingNew = NEW.Parent:FindFirstChild(NEW.Name)
if existingNew ~= nil and sum(existingNew.Source) ~= NEW.Sum then
	return "REFUSED (nothing landed): " .. NEW.Name .. " exists with other text"
end
local out = {}
do
	local m = NEW.Parent:FindFirstChild(NEW.Name)
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = NEW.Name
		m.Parent = NEW.Parent
		local text = NEW.Text
		SES:UpdateSourceAsync(m, function()
			return text
		end)
	end
	table.insert(out, string.format("NEW %s %d%s", m:GetFullName(), sum(m.Source), if sum(m.Source) == NEW.Sum then "" else " MISMATCH"))
end

for _, r in ready do
	local copy = copies[r]
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", r.Inst:GetFullName())
		copy:SetAttribute("BeforeSum", sum(r.Inst.Source))
		copy.Parent = rollback
	end
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copy:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR8B", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/Teardown > ", "Menus/SettingsFinal > ", "Menus/SettingsLobby > ", "Menus/SettingsInMatch > ", "Audit/Hud/DeviceSettle > ", "Audit/Hud/PhoneLayout > ", "Hud/SplattedScreenV2 > ", "Hud/SplattedScreen > ", "Hud/DeathFlow > ", "Hud/DeathLeave > ", "Audit/Hud/SplattedParts > ", "Audit/Hud/LeaveTiming > ", "Hud/HudScreens > ", "Hud/FinalHud > ", "Hud/CrosshairNew > ", "Hud/HudPolish > ", "CrossPlatform/TouchLayout > ", "Audit/Hud/SafeScreens > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 10 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 360))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR8B", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
