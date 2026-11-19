--!strict
--[[
	Hud/InspectPill (2026-11-10, weapon inspect: the match HUD's Inspect pill and the Lobby key; plan
	reference/weapon_inspect/PLAN.md "The pill (H1 - H5)", "6. Rules and devices", D2 / D15 / D16 / D17; record
	reference/weapon_inspect/build/hud/CHANGES.md). The key row's fourth pill is `V Inspect` (KeyBar.InspectBtn) while the
	KeyBar's LastPill switch says "Inspect"; "Lobby" brings back `L Lobby` and the L key as they were. Detached,
	script-free copies of the live StarterGui.UI.GameplayHUDScreen only (the place is only read):
	  * the template: InspectBtn is LobbyBtn's copy in the same box (key V, word Inspect, Fold = false), LobbyBtn kept
	    (saved hidden), LastPill = "Inspect";
	  * GameplayHUDNew.Trythis on it: the Inspect pill lands in exactly the Lobby pill's box and the other three do not
	    move; LastPill = "Lobby" and a template without the pill bind today's row; a click asks the Inspect action; an
	    inspect starting is the pill's press (H2); lit while one plays, the rim 1.75 times as thick (H3); a refused press
	    shakes it with the white flash and never calls Refuse (H4); a pad keeps it (three pills) with the pad's arrow
	    (D17); a rebound key shows on it; HudKeycaps sinks its letter (H5);
	  * MatchHud: WeaponController's InspectChanged / InspectRefused reach the pill (GameplayHUDNew:Step's info, beside
	    LobbyText / LobbyTone); a click fires InputController.InspectPressed; the Lobby key (:PressLobbyKey): beside the
	    Inspect pill L does not leave a running match, the death screen's LOBBY and the leave after the match stay; beside
	    the Lobby pill and with no HUD bound it presses exactly as before.
	Not here (Edit mode cannot press a key or move the mouse): the bare V key starting no press of its own, the hover, and
	how the light, the shake and the pad row look on screen. Those are a playtest's.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) :: any
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings) :: any
local HudKeycaps = require(MatchHudFolder.HudKeycaps) :: any
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local KeyHints = require(MatchHudFolder.KeyHints) :: any
local MatchHud = require(MatchHudFolder) :: any
local Trythis = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
local InputBindings = require(Controllers.InputController.InputBindings) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local UiFx = require(Client.UI.UiFx) :: any

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local K = 31 / 26 -- Trythis.Pills.K: design px per Figma px of the row
local WHITE = "ffffff"
local ARROW = "\u{25BC}" -- the plan's pad key for the pill

------------------------------------------------------------------------------------------------
-- Templates
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): any
	local at: Instance? = root
	for _, name in string.split(path, ".") do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end
-- the live HUD template
local function liveHud(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = find(folder, SCREENS.GameplayHUDScreen)
	-- (2026-11-18, FinalV5: reference/gameplay_ui_build/lead/NOTES.md) FinalV5 hides the key row (D18): the Inspect pill
	-- lives on the parked FinalV4 template (the rollback)
	if live ~= nil and live:GetAttribute("Version") == "FinalV5" then
		local parked = find(folder, "Drafts.GameplayHUDScreen_FinalV4")
		if parked ~= nil then
			live = parked
		end
	end
	return if live ~= nil and live:IsA("ScreenGui") then live else nil
end
-- the live template while its key row has the Inspect pill
local function template(): ScreenGui?
	local live = liveHud()
	return if live ~= nil and find(live, "Screen.KeyBar.InspectBtn") ~= nil then live else nil
end
local function keyText(action: string, device: string): string
	local ok, text = pcall(KeyHints.text, action, device)
	return if ok and type(text) == "string" then text else ""
end

------------------------------------------------------------------------------------------------
-- Rigs
------------------------------------------------------------------------------------------------

local open: { () -> () } = {}

-- GameplayHUDNew.Trythis on a detached copy of `source` (no HudMotion cue: the row at rest); `prepare` changes the copy's
-- KeyBar before the bind. r.Info is merged into every Step's info; r.Step(seconds, device?) steps at 60 fps
local function hintsRig(source: ScreenGui, prepare: ((bar: any) -> ())?): any
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local screen = gui:FindFirstChild("Screen") :: Instance
	local bar = find(screen, "KeyBar")
	if prepare ~= nil then
		prepare(bar)
	end
	local r: any = { Host = host, Gui = gui, Screen = screen, Bar = bar, T = 100, Acts = {}, Pressed = {}, Refuses = 0, Info = {} }
	table.insert(open, function()
		pcall(function()
			r.Hints:Destroy()
		end)
		host:Destroy()
	end)
	r.Hints = Trythis.new({
		Gui = gui,
		Root = screen,
		Store = nil,
		Motion = nil,
		Lib = {},
		Act = function(name: string)
			table.insert(r.Acts, name)
		end,
		Button = function(target: any, call: () -> ())
			r.Pressed[target] = call
		end,
		KeyText = keyText,
		Config = function(): any
			return nil
		end,
		Refuse = function()
			r.Refuses += 1
		end,
		Grenade = HudNew.grenadeOf,
	})
	function r.Step(seconds: number, device: string?)
		for _ = 1, math.max(1, math.round(seconds * 60)) do
			r.T += 1 / 60
			local info: { [string]: any } = { MapOpen = false, BoardOpen = false }
			for key, value in r.Info do
				info[key] = value
			end
			r.Hints:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.T, Device = device or "KeyboardMouse" }, info, { GrenadeLockedUntil = 0 })
		end
	end
	return r
end

-- a key row button's box in the bar's design px (its left and right edges and its width)
local function boxOf(r: any, name: string): { L: number, R: number, W: number }
	local b = find(r.Bar, name)
	local barW = r.Bar:GetAttribute("DesignW")
	local w = b.Size.X.Scale * barW
	local centre = b.Position.X.Scale * barW
	return { L = centre - w / 2, R = centre + w / 2, W = w }
end

-- A UiScreens stand-in holding detached copies.
local function fakeUi(): any
	return {
		Guis = {},
		Ready = Signal.new(),
		Bound = Signal.new(),
		WaitFor = function(self: any, name: string): ScreenGui?
			return self.Guis[name]
		end,
		Get = function(self: any, name: string): ScreenGui?
			return self.Guis[name]
		end,
		IsReady = function(): boolean
			return true
		end,
		Show = function(self: any, name: string): boolean
			local gui = self.Guis[name]
			if gui ~= nil then
				gui.Enabled = true
			end
			return gui ~= nil
		end,
		Hide = function(self: any, name: string): boolean
			local gui = self.Guis[name]
			if gui ~= nil then
				gui.Enabled = false
			end
			return gui ~= nil
		end,
		SetDefaultSelection = function() end,
	}
end

type HudOptions = { LastPill: string?, NoHud: boolean?, NoRefused: boolean?, LeaveAfterMatch: (() -> boolean)? }

-- MatchHud on a preview source (the viewer, 1, alive and deployed in the running round "m1") over a fake UiScreens holding
-- a copy of the live HUD (none with NoHud; its KeyBar's LastPill set first when given), with stand-ins for
-- WeaponController (InspectChanged, and InspectRefused unless NoRefused) and InputController (InspectPressed)
local function hudRig(options: HudOptions?): any
	local o: HudOptions = options or {}
	local source = liveHud()
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	local root = Instance.new("Folder")
	local r: any = { Host = host, Root = root, Gui = nil, Presses = 0 }
	table.insert(open, function()
		pcall(function()
			r.Hud:Destroy()
		end)
		root:Destroy()
		host:Destroy()
	end)
	local ui = fakeUi()
	if o.NoHud ~= true then
		local gui = ScreenCloner.CloneScreen(source, host)
		if o.LastPill ~= nil then
			find(gui, "Screen.KeyBar"):SetAttribute("LastPill", o.LastPill)
		end
		ui.Guis[SCREENS.GameplayHUDScreen] = gui
		r.Gui = gui
	end
	local preview = Bindings.ensurePreviewFolder(root)
	local combatants = preview:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	for id, team in { 1, 2 } do
		local entry = Instance.new("Folder")
		entry.Name = tostring(id)
		local attributes: { [string]: any } = { [ATTR.DisplayName] = "P" .. id, [ATTR.TeamId] = team, [ATTR.Alive] = true, [ATTR.HP] = 200, [ATTR.MaxHP] = 200 }
		for name, value in attributes do
			entry:SetAttribute(name, value)
		end
		entry.Parent = combatants
	end
	local player = preview:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
	local match = preview:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	r.Changed = Signal.new()
	r.Refused = if o.NoRefused == true then nil else Signal.new()
	local pressed = Signal.new()
	pressed:Connect(function()
		r.Presses += 1
	end)
	r.Hud = MatchHud.new({
		AutoStep = false,
		Source = Bindings.preview(preview),
		UiScreens = ui,
		Input = { InspectPressed = pressed },
		Weapon = { InspectChanged = r.Changed, InspectRefused = r.Refused },
		LeaveAfterMatch = o.LeaveAfterMatch,
	})
	for _ = 1, 120 do
		if r.Hud:Inspect().Ready then
			break
		end
		task.wait()
	end
	task.wait() -- attribute signals may be deferred
	r.Hud:Step(1 / 60)
	function r.Frames(n: number)
		for _ = 1, n do
			r.Hud:Step(1 / 60)
		end
	end
	return r
end

local function sent(r: any): number
	return r.Hud:Inspect().Lobby.Sent
end
local function remembered(r: any, entry: string): boolean
	return table.find(r.Hud:Inspect().History, entry) ~= nil
end

return function(t: TestKit.Context)
	local itPill: (string, () -> ()) -> () = if template() ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: the live GameplayHUDScreen's KeyBar has no InspectBtn]", function() end)
		end

	t.afterEach(function()
		for index = #open, 1, -1 do
			open[index]()
		end
		table.clear(open)
	end)

	t.describe("InspectPill: the template", function()
		t.it("has InspectBtn as LobbyBtn's copy in the same box (V, Inspect, Fold = false); LobbyBtn kept, saved hidden; LastPill = Inspect", function()
			local source = liveHud()
			t.expect(source ~= nil).toBe(true)
			if source == nil then
				return
			end
			local bar = find(source, "Screen.KeyBar")
			t.expect(bar ~= nil).toBe(true)
			t.expect(bar:GetAttribute("LastPill")).toBe("Inspect")
			t.expect(bar:GetAttribute("HintLook")).toBe("Pills")
			local inspect, lobby = find(bar, "InspectBtn"), find(bar, "LobbyBtn")
			t.expect(inspect ~= nil and inspect:IsA("GuiButton")).toBe(true)
			t.expect(lobby ~= nil and lobby:IsA("GuiButton")).toBe(true) -- kept: LastPill = "Lobby" shows it again
			if inspect == nil or lobby == nil then
				return
			end
			t.expect(inspect.ClassName).toBe(lobby.ClassName)
			t.expect(inspect.Position).toEqual(lobby.Position)
			t.expect(inspect.Size).toEqual(lobby.Size)
			t.expect(inspect.AnchorPoint).toEqual(lobby.AnchorPoint)
			t.expect(inspect.ZIndex).toBe(lobby.ZIndex)
			for _, name in { "DW", "DX", "DH", "DY", "PadShift" } do
				t.expect(inspect:GetAttribute(name)).toBe(lobby:GetAttribute(name))
			end
			t.expect(inspect:GetAttribute("DW")).toBeCloseTo(120 * K, 1e-3) -- 143.08 px at 1080p
			t.expect(inspect:GetAttribute("DX") + inspect:GetAttribute("DW")).toBeCloseTo(1883, 0.01) -- the row's right edge
			t.expect(inspect:GetAttribute("Fold")).toBe(false) -- it stays on a pad (D17)
			t.expect(lobby:GetAttribute("Fold")).toBe(true)
			t.expect(inspect.Visible).toBe(true)
			t.expect(lobby.Visible).toBe(false) -- saved hidden: the binder shows the row's own pill
			t.expect(find(inspect, "Keycap.Key").Text).toBe("V")
			t.expect(find(inspect, "Label.Text").Text).toBe("Inspect")
			t.expect(find(lobby, "Keycap.Key").Text).toBe("L")
			t.expect(find(lobby, "Label.Text").Text).toBe("Lobby")
			local missing, off = {}, {}
			for _, part in { "Pill", "Pill.Flash", "Pill.UICorner", "Pill.UIStroke", "Keycap.Key", "Label.Text", "Splat" } do
				if find(inspect, part) == nil then
					table.insert(missing, part)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			t.expect(find(inspect, "Splat").Visible).toBe(false)
			t.expect(find(inspect, "Pill.Flash").BackgroundTransparency).toBe(1)
			for _, d in inspect:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(table.concat(off, ", ")).toBe("")
		end)
	end)

	t.describe("InspectPill: GameplayHUDNew.Trythis on the template", function()
		itPill("lands the Inspect pill in exactly the Lobby pill's box: 143.08 px, its right edge on the row's, the other three unmoved", function()
			local source = template() :: ScreenGui
			local new = hintsRig(source)
			local old = hintsRig(source, function(bar: any)
				bar:SetAttribute("LastPill", "Lobby")
			end)
			new.Step(1)
			old.Step(1)
			t.expect(new.Hints:LastPill()).toBe("Inspect")
			t.expect(old.Hints:LastPill()).toBe("Lobby")
			local barW = new.Bar:GetAttribute("DesignW")
			local pill, was = boxOf(new, "InspectBtn"), boxOf(old, "LobbyBtn")
			t.expect(pill.W).toBeCloseTo(120 * K, 1e-3)
			t.expect(pill.W).toBeCloseTo(was.W, 1e-6)
			t.expect(pill.L).toBeCloseTo(was.L, 1e-6)
			t.expect(pill.R).toBeCloseTo(barW, 1e-3)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn" } do
				local a, b = boxOf(new, name), boxOf(old, name)
				t.expect(a.L).toBeCloseTo(b.L, 1e-6)
				t.expect(a.W).toBeCloseTo(b.W, 1e-6)
			end
			-- the same from the row's own rule: V + Inspect fit the 120 Figma px minimum, as L + Lobby do
			local P = Trythis.Pills
			local row = Trythis.pillRow({ { Key = Trythis.textWidth("V", P.KeyTs), Label = Trythis.textWidth("Inspect", P.LabelTs), On = true } }, barW)
			t.expect(row[1].W).toBeCloseTo(120 * K, 1e-6)
			t.expect(row[1].Centre + row[1].W / 2).toBeCloseTo(barW, 1e-6)
			-- on the 1920 px design: x 1739.92 .. 1883
			local left = (new.Bar.Position.X.Scale - new.Bar.Size.X.Scale / 2) * 1920
			t.expect(left + pill.L).toBeCloseTo(1739.92, 0.01)
			t.expect(left + pill.R).toBeCloseTo(1883, 0.01)
			-- the row: four hints, the Inspect pill shown and the Lobby pill hidden
			local i = new.Hints:Inspect()
			t.expect(i.HintCount).toBe(4)
			t.expect(i.LastPill).toBe("Inspect")
			t.expect(i.Keys.InspectBtn.Text).toBe(keyText("Inspect", "KeyboardMouse"))
			t.expect(i.Keys.InspectBtn.Folded).toBe(false)
			t.expect(i.Keys.LobbyBtn).toBeNil()
			t.expect(find(new.Bar, "InspectBtn").Visible).toBe(true)
			t.expect(find(new.Bar, "LobbyBtn").Visible).toBe(false)
		end)

		itPill("LastPill = Lobby binds today's row (L Lobby shown and clicked, the Inspect pill hidden); so does a template without the pill", function()
			local source = template() :: ScreenGui
			local r = hintsRig(source, function(bar: any)
				bar:SetAttribute("LastPill", "Lobby")
			end)
			r.Step(1)
			local i = r.Hints:Inspect()
			t.expect(i.LastPill).toBe("Lobby")
			t.expect(i.HintCount).toBe(4)
			t.expect(i.Keys.LobbyBtn.Text).toBe(keyText("Lobby", "KeyboardMouse"))
			t.expect(i.Keys.InspectBtn).toBeNil()
			t.expect(find(r.Bar, "LobbyBtn").Visible).toBe(true)
			t.expect(find(r.Bar, "InspectBtn").Visible).toBe(false)
			t.expect(r.Pressed[find(r.Bar, "InspectBtn")]).toBeNil()
			r.Pressed[find(r.Bar, "LobbyBtn")]()
			t.expect(r.Acts).toEqual({ "Lobby" })
			-- the pad row as before: Leaderboard and Lobby fold away
			r.Step(1.5, "Gamepad")
			i = r.Hints:Inspect()
			t.expect(i.Keys.LobbyBtn.Folded and i.Keys.BoardBtn.Folded).toBe(true)
			t.expect(find(r.Bar, "LobbyBtn").Visible).toBe(false)
			t.expect(find(r.Bar, "InspectBtn").Visible).toBe(false)
			-- the inspect's stamps do nothing on this row
			r.Step(1.5, "KeyboardMouse")
			r.Info.InspectActive = true
			r.Info.InspectStartedAt = r.T
			r.Info.InspectRefusedAt = r.T
			r.Step(0.3)
			t.expect(r.Hints:Inspect().Lit).toBe(0)
			t.expect(find(r.Bar, "LobbyBtn.Splat").Visible).toBe(false)
			t.expect(r.Refuses).toBe(0)
			-- a template without the Inspect pill (every rollback template): the old row, whatever LastPill says
			for _, lastPill in { "Inspect", "" } do
				local bare = hintsRig(source, function(bar: any)
					bar.InspectBtn:Destroy()
					bar.LobbyBtn.Visible = true
					bar:SetAttribute("LastPill", if lastPill == "" then nil else lastPill)
				end)
				bare.Step(0.5)
				t.expect(bare.Hints:LastPill()).toBe("Lobby")
				t.expect(bare.Hints:Inspect().Keys.LobbyBtn ~= nil).toBe(true)
				t.expect(find(bare.Bar, "LobbyBtn").Visible).toBe(true)
			end
		end)

		itPill("a click asks the Inspect action; an inspect starting is the pill's press: the dip and the splat at its left end (H2)", function()
			local r = hintsRig(template() :: ScreenGui)
			r.Step(1)
			local btn = find(r.Bar, "InspectBtn")
			local splat = find(btn, "Splat")
			local pose = btn:FindFirstChild("TrythisPose") :: UIScale
			t.expect(r.Pressed[btn] ~= nil).toBe(true)
			t.expect(r.Pressed[find(r.Bar, "LobbyBtn")]).toBeNil()
			r.Pressed[btn]()
			t.expect(r.Acts).toEqual({ "Inspect" })
			r.Step(1) -- (a click is a press too, as on every pill: let it finish)
			t.expect(splat.Visible).toBe(false)
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			-- an inspect started (the key, the pad, touch): MatchHud stamps it on the frame clock
			r.Info.InspectStartedAt = r.T
			r.Step(0.02)
			t.expect(pose.Scale < 1).toBe(true)
			r.Step(0.2)
			t.expect(splat.Visible).toBe(true)
			t.expect(splat.ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(splat.ImageColor3:ToHex()).toBe(find(btn, "Pill").BackgroundColor3:ToHex()) -- the pill's own colour
			t.expect(splat.Position.X.Scale < 0.2).toBe(true) -- at its left end
			r.Step(0.42)
			t.expect(splat.ImageTransparency > 0.3).toBe(true)
			r.Step(0.3)
			t.expect(splat.Visible).toBe(false)
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			-- the same stamp again is no new press; a restart (a later stamp) is one
			r.Step(0.5)
			t.expect(splat.Visible).toBe(false)
			r.Info.InspectStartedAt = r.T
			r.Step(0.2)
			t.expect(splat.Visible).toBe(true)
			t.expect(r.Refuses).toBe(0)
			t.expect(r.Acts).toEqual({ "Inspect" })
		end)

		itPill("is lit while the inspect plays: rim and word white in 0.12 s and back in 0.2 s, the rim 1.75 times as thick (H3)", function()
			t.expect(Trythis.LitIn).toBe(0.12)
			t.expect(Trythis.LitOut).toBe(0.2)
			t.expect(Trythis.LitRim).toBe(1.75)
			local r = hintsRig(template() :: ScreenGui)
			r.Step(1)
			local btn = find(r.Bar, "InspectBtn")
			local rim = find(btn, "Pill.UIStroke") :: UIStroke
			local word = find(btn, "Label.Text") :: TextLabel
			local restColor, restThick, idle = rim.Color:ToHex(), rim.Thickness, word.TextColor3:ToHex()
			t.expect(restColor).never.toBe(WHITE)
			t.expect(r.Hints:Inspect().Lit).toBe(0)
			r.Info.InspectActive = true
			r.Step(0.06)
			local part = r.Hints:Inspect().Lit
			t.expect(part > 0 and part < 1).toBe(true) -- on its way in
			r.Step(0.1)
			t.expect(r.Hints:Inspect().Lit).toBe(1) -- lit 0.12 s in (a frame's slack)
			t.expect(rim.Color:ToHex()).toBe(WHITE)
			t.expect(word.TextColor3:ToHex()).toBe(WHITE)
			t.expect(rim.Thickness).toBeCloseTo(restThick * 1.75, 1e-3)
			r.Step(2) -- it stays lit as long as the inspect plays
			t.expect(r.Hints:Inspect().Lit).toBe(1)
			t.expect(find(r.Bar, "GrenadeBtn.Pill.UIStroke").Color:ToHex()).toBe(restColor) -- the other pills are not
			-- a thickness someone else writes meanwhile (UiScale, on a resize) is the new rest
			rim.Thickness = restThick * 2
			r.Step(0.05)
			t.expect(rim.Thickness).toBeCloseTo(restThick * 2 * 1.75, 1e-3)
			-- the inspect ends: out over 0.2 s
			r.Info.InspectActive = false
			r.Step(0.1)
			part = r.Hints:Inspect().Lit
			t.expect(part > 0 and part < 1).toBe(true)
			r.Step(0.15)
			t.expect(r.Hints:Inspect().Lit).toBe(0)
			t.expect(rim.Color:ToHex()).toBe(restColor)
			t.expect(word.TextColor3:ToHex()).toBe(idle)
			t.expect(rim.Thickness).toBeCloseTo(restThick * 2, 1e-3)
			-- a binder destroyed while lit leaves the rim at rest
			r.Info.InspectActive = true
			r.Step(0.3)
			t.expect(rim.Thickness).toBeCloseTo(restThick * 2 * 1.75, 1e-3)
			r.Hints:Destroy()
			t.expect(rim.Thickness).toBeCloseTo(restThick * 2, 1e-3)
		end)

		itPill("a refused press shakes the pill with the white flash and no sound; the Lobby pill's refusal is the one that calls Refuse (H4)", function()
			local r = hintsRig(template() :: ScreenGui)
			r.Step(1)
			local btn = find(r.Bar, "InspectBtn")
			local flash = find(btn, "Pill.Flash") :: Frame
			local barW = r.Bar:GetAttribute("DesignW")
			local home = btn.Position.X.Scale
			t.expect(flash.BackgroundTransparency).toBe(1)
			r.Info.InspectRefusedAt = r.T
			local swing, shown = 0, 1
			for _ = 1, 18 do -- 0.3 s, frame by frame
				r.Step(1 / 60)
				swing = math.max(swing, math.abs(btn.Position.X.Scale - home) * barW)
				shown = math.min(shown, flash.BackgroundTransparency)
			end
			t.expect(swing > 0.5).toBe(true) -- it shook
			t.expect(swing <= 3 + 1e-3).toBe(true) -- 3 px at most
			t.expect(shown < 0.5).toBe(true) -- the flash showed
			t.expect(flash.BackgroundColor3:ToHex()).toBe(WHITE)
			t.expect(find(btn, "Splat").Visible).toBe(false) -- a refusal is no press
			r.Step(0.2)
			t.expect(btn.Position.X.Scale).toBeCloseTo(home, 1e-9)
			t.expect(flash.BackgroundTransparency).toBe(1)
			t.expect(r.Refuses).toBe(0) -- never the error sound
			t.expect(r.Acts).toEqual({})
			-- the Lobby pill's refusal (the server's "Refused" tone) is the one with the sound
			local old = hintsRig(template() :: ScreenGui, function(bar: any)
				bar:SetAttribute("LastPill", "Lobby")
			end)
			old.Step(1)
			old.Info.LobbyTone = "Refused"
			old.Step(0.1)
			t.expect(old.Refuses).toBe(1)
		end)

		itPill("stays on a pad: three pills (Settings, Grenade, Inspect) with the pad's arrow, and V again on the keyboard (D17)", function()
			local saved = Trythis.PadInspect
			table.insert(open, function()
				Trythis.PadInspect = saved
			end)
			Trythis.PadInspect = ARROW
			local r = hintsRig(template() :: ScreenGui)
			r.Step(0.5)
			r.Step(1.5, "Gamepad")
			local i = r.Hints:Inspect()
			t.expect(keyText("Inspect", "Gamepad")).never.toBe("") -- KeyHints names the d-pad's down for it ("DOWN")
			t.expect(i.Keys.InspectBtn.Text).toBe(ARROW)
			t.expect(find(r.Bar, "InspectBtn.Keycap.Key").Text).toBe(ARROW)
			t.expect(i.Keys.InspectBtn.Folded).toBe(false)
			t.expect(i.Keys.BoardBtn.Folded).toBe(true)
			local shown = {}
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "InspectBtn", "LobbyBtn" } do
				if find(r.Bar, name).Visible then
					table.insert(shown, name)
				end
			end
			t.expect(shown).toEqual({ "SettingsBtn", "GrenadeBtn", "InspectBtn" })
			t.expect(i.Keys.SettingsBtn.Text).toBe(keyText("Settings", "Gamepad"))
			t.expect(i.Keys.GrenadeBtn.Text).toBe(keyText("SubWeapon", "Gamepad"))
			-- right-aligned, a gap apart
			local barW = r.Bar:GetAttribute("DesignW")
			local s, g, p = boxOf(r, "SettingsBtn"), boxOf(r, "GrenadeBtn"), boxOf(r, "InspectBtn")
			t.expect(p.R).toBeCloseTo(barW, 0.5)
			t.expect(g.R).toBeCloseTo(p.L - 16 * K, 0.5)
			t.expect(s.R).toBeCloseTo(g.L - 16 * K, 0.5)
			r.Step(1.5, "KeyboardMouse")
			i = r.Hints:Inspect()
			t.expect(i.Keys.InspectBtn.Text).toBe(keyText("Inspect", "KeyboardMouse"))
			t.expect(boxOf(r, "InspectBtn").R).toBeCloseTo(barW, 0.5)
			t.expect(boxOf(r, "InspectBtn").W).toBeCloseTo(120 * K, 0.06)
			-- the way back: without the arrow the pill shows KeyHints' own word for the button, still at the right edge
			Trythis.PadInspect = nil
			local plain = hintsRig(template() :: ScreenGui)
			plain.Step(0.5)
			plain.Step(1.5, "Gamepad")
			t.expect(plain.Hints:Inspect().Keys.InspectBtn.Text).toBe(keyText("Inspect", "Gamepad"))
			t.expect(boxOf(plain, "InspectBtn").R).toBeCloseTo(barW, 0.5)
		end)

		itPill("follows a rebound Inspect key: the pill's letter and the cap's keys; the pad button stays", function()
			table.insert(open, function()
				KeyBinds._TestEnabled = nil
				KeyBinds.SetOverrides(nil)
				KeyBinds.Refresh()
				InputBindings.Rebuild(nil)
			end)
			local r = hintsRig(template() :: ScreenGui)
			r.Step(0.5)
			t.expect(r.Hints:Inspect().Keys.InspectBtn.Text).toBe("V")
			t.expect(HudKeycaps.keysFor("Inspect")).toEqual({ Enum.KeyCode.V, Enum.KeyCode.DPadDown })
			KeyBinds.SetOverrides({ Inspect = { "T" } })
			InputBindings.Rebuild(KeyBinds.InputOverrides())
			t.expect(keyText("Inspect", "KeyboardMouse")).toBe("T")
			r.Step(0.2)
			t.expect(r.Hints:Inspect().Keys.InspectBtn.Text).toBe("T")
			t.expect(find(r.Bar, "InspectBtn.Keycap.Key").Text).toBe("T")
			t.expect(HudKeycaps.keysFor("Inspect")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.DPadDown })
			t.expect(boxOf(r, "InspectBtn").R).toBeCloseTo(r.Bar:GetAttribute("DesignW"), 0.05)
			KeyBinds.SetOverrides(nil)
			InputBindings.Rebuild(nil)
			r.Step(0.2)
			t.expect(r.Hints:Inspect().Keys.InspectBtn.Text).toBe("V")
		end)

		itPill("HudKeycaps sinks the pill's letter while its key is held (H5); the Inspect cap is the key row's", function()
			table.insert(open, function()
				UiFx.ResetConfiguration()
			end)
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			table.insert(open, function()
				host:Destroy()
			end)
			local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, host)
			local screen = gui:FindFirstChild("Screen") :: Instance
			local caps = HudKeycaps.new(screen, {
				Input = false,
				Factor = function(): number
					return 1
				end,
			})
			local cap = find(screen, "KeyBar.InspectBtn.Keycap") :: GuiObject
			local home = cap.Position
			caps:Step(0, "KeyboardMouse")
			t.expect(caps:Inspect().Caps.Inspect.Bound).toBe(true)
			caps:Press("Inspect", 1)
			caps:Step(1 + HudKeycaps.Down)
			t.expect(cap.Position.Y.Offset > 0).toBe(true) -- down, in whole px
			t.expect(cap.Position.X).toEqual(home.X)
			t.expect(caps:Inspect().Caps.Inspect.Held).toBe(true)
			caps:Release("Inspect", 2)
			caps:Step(2 + HudKeycaps.Back + 0.01)
			t.expect(cap.Position).toEqual(home)
			caps:Destroy()
			local paths = {}
			for _, spec in HudKeycaps.Caps do
				if spec.Action == "Inspect" then
					table.insert(paths, spec.Path)
				end
			end
			t.expect(paths).toEqual({ "KeyBar.InspectBtn.Keycap" })
		end)
	end)

	t.describe("InspectPill: MatchHud", function()
		itPill("hands WeaponController's inspect to the pill: lit while it plays, shaken by a refused press; a click fires InspectPressed", function()
			local r = hudRig()
			t.expect(r ~= nil).toBe(true)
			if r == nil then
				return
			end
			local hud = r.Hud
			t.expect(hud:LastPill()).toBe("Inspect")
			local view = hud:Inspect()
			t.expect(view.InspectPill.LastPill).toBe("Inspect")
			t.expect(view.InspectPill.Active).toBe(false)
			t.expect(view.GameplayNew.LastPill).toBe("Inspect")
			-- what GameplayHUDNew gets each frame: the inspect beside the Lobby row's state
			local hudNew = hud._screens.GameplayNew
			local info: any = nil
			local step = hudNew.Step
			hudNew.Step = function(self: any, stepFrame: any, stepInfo: any)
				info = stepInfo
				return step(self, stepFrame, stepInfo)
			end
			r.Frames(1)
			t.expect(info ~= nil).toBe(true)
			if info == nil then
				return
			end
			t.expect(info.InspectActive).toBe(false)
			t.expect(type(info.InspectStartedAt)).toBe("number")
			t.expect(type(info.InspectRefusedAt)).toBe("number")
			t.expect(type(info.LobbyText)).toBe("string")
			t.expect(type(info.LobbyTone)).toBe("string")
			-- an inspect starts
			r.Changed:Fire(true)
			task.wait()
			view = hud:Inspect()
			t.expect(view.InspectPill.Active).toBe(true)
			t.expect(view.InspectPill.Starts).toBe(1)
			local startedAt = view.Motion.Now
			r.Frames(12)
			t.expect(info.InspectActive).toBe(true)
			t.expect(info.InspectStartedAt).toBeCloseTo(startedAt, 1e-6) -- the frame clock, as GameplayHUDNew's frame.Now
			t.expect(hud:Inspect().GameplayNew.Trythis.Lit).toBe(1)
			-- a restart: a later stamp
			r.Frames(30)
			r.Changed:Fire(true)
			task.wait()
			r.Frames(1)
			t.expect(hud:Inspect().InspectPill.Starts).toBe(2)
			t.expect(info.InspectStartedAt > startedAt).toBe(true)
			-- it ends
			r.Changed:Fire(false)
			task.wait()
			r.Frames(15)
			t.expect(hud:Inspect().InspectPill.Active).toBe(false)
			t.expect(info.InspectActive).toBe(false)
			t.expect(hud:Inspect().GameplayNew.Trythis.Lit).toBe(0)
			-- a refused press: the pill shakes
			local btn = find(r.Gui, "Screen.KeyBar.InspectBtn")
			local home = btn.Position.X.Scale
			r.Refused:Fire("Reload")
			task.wait()
			view = hud:Inspect()
			t.expect(view.InspectPill.Refusals).toBe(1)
			t.expect(view.InspectPill.Reason).toBe("Reload")
			local swing = 0
			for _ = 1, 18 do
				r.Frames(1)
				swing = math.max(swing, math.abs(btn.Position.X.Scale - home))
			end
			t.expect(swing > 0).toBe(true)
			r.Frames(12)
			t.expect(btn.Position.X.Scale).toBeCloseTo(home, 1e-9)
			t.expect(remembered(r, "lobby:send")).toBe(false)
			hudNew.Step = nil
			-- a click on the pill is what V is: InputController.InspectPressed
			t.expect(r.Presses).toBe(0)
			t.expect(UiFx.Activate(btn)).toBe(true)
			task.wait()
			t.expect(r.Presses).toBe(1)
		end)

		itPill("a WeaponController without InspectRefused binds as before: the pill is lit, never shaken", function()
			local r = hudRig({ NoRefused = true })
			t.expect(r ~= nil).toBe(true)
			if r == nil then
				return
			end
			r.Changed:Fire(true)
			task.wait()
			r.Frames(12)
			local view = r.Hud:Inspect()
			t.expect(view.InspectPill.Active).toBe(true)
			t.expect(view.InspectPill.Refusals).toBe(0)
			t.expect(view.GameplayNew.Trythis.Lit).toBe(1)
		end)

		itPill("the Lobby key beside the Inspect pill does not leave a running match; beside the Lobby pill it leaves as before", function()
			local new = hudRig()
			local old = hudRig({ LastPill = "Lobby" })
			t.expect(new ~= nil and old ~= nil).toBe(true)
			if new == nil or old == nil then
				return
			end
			-- alive in a running round with the HUD up: L beside the Inspect pill is not taken and nothing is sent
			t.expect(new.Hud:LastPill()).toBe("Inspect")
			t.expect(new.Hud:PressLobbyKey()).toBe(false)
			t.expect(new.Hud:PressLobbyKey()).toBe(false)
			t.expect(sent(new)).toBe(0)
			t.expect(new.Hud:Inspect().Lobby.Stage).never.toBe("Sending")
			t.expect(remembered(new, "lobby:send")).toBe(false)
			-- the same press beside the Lobby pill (the rollback): today's one-press leave
			t.expect(old.Hud:LastPill()).toBe("Lobby")
			t.expect(old.Hud:Inspect().InspectPill.LastPill).toBe("Lobby")
			t.expect(old.Hud:PressLobbyKey()).toBe(true)
			t.expect(sent(old)).toBe(1)
			t.expect(old.Hud:Inspect().Lobby.Stage).toBe("Sending")
			t.expect(remembered(old, "lobby:send")).toBe(true)
			-- :PressLobby itself (the Lobby pill's click, the DevBridge) is unchanged on either row
			t.expect(new.Hud:PressLobby()).toBe(true)
			t.expect(sent(new)).toBe(1)
		end)

		itPill("with no HUD bound the Lobby key presses as before; the death screen's LOBBY takes it first on either row; after the match L still leaves", function()
			-- no HUD bound (a slow boot): the switch is not known yet, so today's path
			local a, b = hudRig({ NoHud = true }), hudRig({ NoHud = true })
			t.expect(a ~= nil and b ~= nil).toBe(true)
			if a == nil or b == nil then
				return
			end
			t.expect(a.Hud:LastPill()).toBeNil()
			t.expect(a.Hud:Inspect().InspectPill.LastPill).toBeNil()
			local viaKey, direct = a.Hud:PressLobbyKey(), b.Hud:PressLobby()
			t.expect(viaKey).toBe(direct)
			t.expect(sent(a)).toBe(sent(b))
			t.expect(a.Hud:Inspect().Lobby.Stage).toBe(b.Hud:Inspect().Lobby.Stage)
			-- the death screen's LOBBY takes the key first, whatever the row (stood in for here: Hud/DeathLeave has the card)
			for _, lastPill in { "Inspect", "Lobby" } do
				local r = hudRig({ LastPill = lastPill })
				local asked = 0
				r.Hud.PressDeathLobby = function(): boolean
					asked += 1
					return true
				end
				t.expect(r.Hud:PressLobbyKey()).toBe(true)
				t.expect(asked).toBe(1)
				t.expect(sent(r)).toBe(0)
			end
			-- after the match on a match server (MatchTripController:LeaveAfterMatch, stood in for): beside the Inspect pill L
			-- still leaves; while the match runs (not taken) it does nothing
			local calls, taken = 0, true
			local live = hudRig({
				LeaveAfterMatch = function(): boolean
					calls += 1
					return taken
				end,
			})
			live.Hud._sourceKind = "Live" -- (the trip is asked on live sources only)
			t.expect(live.Hud:PressLobbyKey()).toBe(true)
			t.expect(calls).toBe(1)
			t.expect(remembered(live, "lobby:afterMatch")).toBe(true)
			taken = false
			t.expect(live.Hud:PressLobbyKey()).toBe(false)
			t.expect(calls).toBe(2)
			t.expect(sent(live)).toBe(0)
		end)
	end)
end
