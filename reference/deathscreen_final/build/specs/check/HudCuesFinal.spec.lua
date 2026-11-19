--!strict
-- Hud/HudCues (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2 "Sequences"): MatchHud's motion
-- cues for a GameplayHUDScreen with Redesign = true — the HUD appearing (a deploy, a match start, back from the results)
-- is the Intro, its return right after the respawn's swap is the Reland, the stage map and the Tab leaderboard cue
-- nothing (they never hide the gameplay HUD), no Redesign cues nothing; an intro under the deploy's cover waits for it to
-- open; the respawn wipe's reveal times the re-land — the key caps' press (MatchHud.HudKeycaps: the pure curve and
-- offsets, caps on DETACHED frames), and MatchHud itself on a preview source over a fake UiScreens with detached,
-- script-free copies of the authored screens (the redesign draft until it is live). The place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Client = StarterPlayer.StarterPlayerScripts.Client
local MatchHudFolder = Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local HudKeycaps = require(MatchHudFolder.HudKeycaps)
local HudMotion = require(MatchHudFolder.HudMotion)
local MatchHud = require(MatchHudFolder)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Client.Controllers.UiScreens.ScreenCloner)

-- (ds-specs, 2026-10-21) TEMPORARY CHECK COPY (never under ServerStorage.Tests): the templates folder as this spec
-- sees it, with StarterGui.UI.Drafts.SplattedScreen_Final standing in for the live SplattedScreen (the DeathScreenFinal
-- template before its swap; a detached clone is all the spec ever drives).
local FinalCheckCloner = (function(): any
	local real = ScreenCloner :: any
	local ui = game:GetService("StarterGui"):FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local finalTemplate = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Final") else nil
	assert(finalTemplate ~= nil, "Drafts.SplattedScreen_Final is missing")
	return setmetatable({
		FindTemplates = function(...: any): any
			local folder = real.FindTemplates(...)
			if folder == nil then
				return nil
			end
			return setmetatable({}, {
				__index = function(_self: any, key: string): any
					if key == "FindFirstChild" then
						return function(_proxy: any, name: string, recursive: boolean?): Instance?
							if name == "SplattedScreen" then
								return finalTemplate
							end
							return folder:FindFirstChild(name, recursive)
						end
					end
					local value = folder[key]
					if type(value) == "function" then
						return function(_proxy: any, ...: any): any
							return value(folder, ...)
						end
					end
					return value
				end,
			})
		end,
	}, { __index = real })
end)()
local GooWipe = require(Client.UI.GooWipe)
local InkSplatter = require(Client.UI.InkSplatter)
local SplatWipe = require(Client.UI.SplatWipe)
local UiFx = require(Client.UI.UiFx)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local HUD = SCREENS.GameplayHUDScreen
local BOARD: string? = (SCREENS :: any).LeaderboardQuestsScreen
local SHOW_DELAY = 0.35 -- MatchHud's REDESIGN.ShowDelay: UiScreens' fade is over
local COVER_WAIT = 3 -- REDESIGN.CoverWait

-- The viewer (1) deployed in a live round.
local function liveStore(): Store.Store
	local store = Store.new()
	store:ApplyAttribute(1, ATTR.TeamId, 1)
	store:ApplyAttribute(2, ATTR.TeamId, 2)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:SetMatchAttribute(Keys.MatchAttributes.MatchId, "m1")
	store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	return store
end

-- A UIShadow (nil where the engine has none), offset like UiScale leaves it at a factor of 1.
local function shadowOn(parent: Instance, base: Vector2): Instance?
	local ok, made = pcall(Instance.new, "UIShadow")
	if not ok or typeof(made) ~= "Instance" then
		return nil
	end
	local shadow = made :: Instance
	shadow.Name = "DropShadow"
	shadow:SetAttribute(Keys.UiAttributes.BaseOffset, base)
	;(shadow :: any).Offset = UDim2.fromOffset(0, math.max(1, math.round(base.Y)))
	shadow.Parent = parent
	return shadow
end

local function frameAt(name: string, parent: Instance, position: UDim2?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position or UDim2.fromScale(0.5, 0.5)
	frame.Parent = parent
	return frame
end

type Caps = { Root: Frame, Lobby: Frame, LobbyShadow: Instance?, Map: Frame, MapShadow: Instance? }

-- A detached Screen with two of the HUD's caps: Lobby (a 3 px shadow) and the map card's (2.1 px: 2 px at 1080p).
local function capTree(): Caps
	local root = Instance.new("Frame")
	root.Name = "Screen"
	local row = frameAt("LobbyKey", frameAt("Controls", root))
	local lobby = frameAt("Keycap", row, UDim2.fromScale(0.86, 0.5))
	local map = frameAt("Keycap", frameAt("Minimap", root), UDim2.fromScale(0.35, 0.08))
	return {
		Root = root,
		Lobby = lobby,
		LobbyShadow = shadowOn(lobby, Vector2.new(0, 3)),
		Map = map,
		MapShadow = shadowOn(map, Vector2.new(0, 2.1)),
	}
end

local function shadowY(shadow: Instance?): number?
	return if shadow ~= nil then ((shadow :: any).Offset :: UDim2).Y.Offset else nil
end

local function caps(tree: Caps): HudKeycaps.HudKeycaps
	return HudKeycaps.new(tree.Root, {
		Input = false,
		Factor = function(): number
			return 1
		end,
	})
end

------------------------------------------------------------------------------------------------
-- MatchHud on a preview source with a fake UiScreens
------------------------------------------------------------------------------------------------

-- The screens MatchHud binds, plus the transition layer (the deploy's wipe plays there).
local BOUND = {
	SCREENS.CombatTextScreen,
	SCREENS.SplattedScreen,
	SCREENS.StageMapScreen,
	SCREENS.ResultsScreen,
	SCREENS.JudgingScreen,
	(SCREENS :: any).MVPWinnerScreen,
	(SCREENS :: any).JudgingMeterScreen,
	(SCREENS :: any).Top5PlayersScreen,
	SCREENS.MapVotingScreen,
	BOARD,
	SCREENS.InkSplatterScreen,
}

type FakeUi = {
	Guis: { [string]: ScreenGui },
	Calls: { string },
	Ready: any,
	Bound: any,
	WaitFor: (self: FakeUi, name: string, timeout: number?) -> ScreenGui?,
	Get: (self: FakeUi, name: string) -> ScreenGui?,
	IsReady: (self: FakeUi) -> boolean,
	Show: (self: FakeUi, name: string, options: any) -> boolean,
	Hide: (self: FakeUi, name: string, options: any) -> boolean,
	SetDefaultSelection: (self: FakeUi, name: string, object: any) -> (),
}

local function fakeUi(): FakeUi
	return {
		Guis = {},
		Calls = {},
		Ready = Signal.new(),
		Bound = Signal.new(),
		WaitFor = function(self: FakeUi, name: string, _timeout: number?): ScreenGui?
			return self.Guis[name]
		end,
		Get = function(self: FakeUi, name: string): ScreenGui?
			return self.Guis[name]
		end,
		IsReady = function(_self: FakeUi): boolean
			return true
		end,
		Show = function(self: FakeUi, name: string, _options: any): boolean
			table.insert(self.Calls, "show:" .. name)
			local gui = self.Guis[name]
			if gui ~= nil then
				gui.Enabled = true
			end
			return gui ~= nil
		end,
		Hide = function(self: FakeUi, name: string, _options: any): boolean
			table.insert(self.Calls, "hide:" .. name)
			local gui = self.Guis[name]
			if gui ~= nil then
				gui.Enabled = false
			end
			return gui ~= nil
		end,
		SetDefaultSelection = function(_self: FakeUi, _name: string, _object: any) end,
	}
end

-- The redesigned gameplay screen: the live one once it has Redesign, else the draft (nil: neither exists yet).
local function redesignTemplate(folder: Instance): ScreenGui?
	local live = V1(folder:FindFirstChild(HUD))
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Redesign") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

type Rig = { Hud: any, Ui: FakeUi, Host: Folder, Root: Folder, Me: Folder, Events: BindableEvent, Shot: any }

-- The viewer (1, team 1) deployed in a live round on a preview source, every screen bound; the gameplay screen with
-- Redesign = true (`redesign`) or without the attribute. Nil when the place has no such template.
local function hudRig(redesign: boolean): Rig?
	local folder = FinalCheckCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local source = if redesign then redesignTemplate(folder) else folder:FindFirstChild(HUD)
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "HudCuesSpec"
	local ui = fakeUi()
	local gameplay = ScreenCloner.CloneScreen(source :: ScreenGui, host)
	gameplay:SetAttribute("Redesign", if redesign then true else nil)
	ui.Guis[HUD] = gameplay
	for _, name in BOUND do
		local found = if type(name) == "string" then folder:FindFirstChild(name) else nil
		if found ~= nil and found:IsA("ScreenGui") then
			ui.Guis[name] = ScreenCloner.CloneScreen(found, host)
		end
	end
	local root = Instance.new("Folder")
	local preview = Bindings.ensurePreviewFolder(root)
	local combatants = preview:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	local function record(id: number, attributes: { [string]: any }): Folder
		local entry = Instance.new("Folder")
		entry.Name = tostring(id)
		for name, value in attributes do
			entry:SetAttribute(name, value)
		end
		entry.Parent = combatants
		return entry
	end
	local me = record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true, [ATTR.HP] = 200, [ATTR.MaxHP] = 200 })
	record(2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true, [ATTR.HP] = 200, [ATTR.MaxHP] = 200 })
	local player = preview:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
	local match = preview:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	local shot = Signal.new()
	local hud = MatchHud.new({
		AutoStep = false,
		Source = Bindings.preview(preview),
		UiScreens = ui,
		Weapon = { LocalShot = shot }, -- WeaponController's signal (nothing else of the controller)
	})
	for _ = 1, 120 do
		if hud:Inspect().Ready then
			break
		end
		task.wait()
	end
	task.wait() -- attribute signals may be deferred
	hud:Step(1 / 60)
	return {
		Hud = hud,
		Ui = ui,
		Host = host,
		Root = root,
		Me = me,
		Events = preview:FindFirstChild("Events") :: BindableEvent,
		Shot = shot,
	}
end

local function frame(rig: Rig)
	task.wait() -- attribute signals and preview events may be deferred
	rig.Hud:Step(1 / 60)
end

-- `seconds` of the HUD's clock at once (MatchHud steps at most 0.25 s per frame)
local function advance(rig: Rig, seconds: number)
	local left = seconds
	while left > 0 do
		rig.Hud:Step(math.min(left, 0.25))
		left -= 0.25
	end
end

local function cleanup(rig: Rig)
	rig.Hud:Destroy()
	rig.Root:Destroy()
	rig.Host:Destroy()
end

local function motionEntries(history: { string }): number
	local count = 0
	for _, entry in history do
		if string.sub(entry, 1, 7) == "motion:" then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("MatchHud.motionCue (pure)", function()
		t.it("the HUD appearing is the intro; right after the respawn's swap it is the re-land", function()
			-- a deploy from the lobby, a match starting, back from the results or the map vote
			t.expect(MatchHud.motionCue(false, true, "Idle", true, false)).toBe("Intro")
			t.expect(MatchHud.motionCue(false, true, nil, true, nil)).toBe("Intro")
			-- under the respawn wipe (RespawnFlow Clearing), or a swap without a wipe (already Idle)
			t.expect(MatchHud.motionCue(false, true, "Clearing", true, false)).toBe("Reland")
			t.expect(MatchHud.motionCue(false, true, "Idle", true, true)).toBe("Reland")
		end)

		t.it("cues nothing while the HUD stays up or goes away, and nothing without Redesign", function()
			t.expect(MatchHud.motionCue(true, true, "Idle", true, false)).toBeNil()
			t.expect(MatchHud.motionCue(true, false, "Dead", true, false)).toBeNil()
			t.expect(MatchHud.motionCue(false, false, "Dead", true, true)).toBeNil()
			t.expect(MatchHud.motionCue(false, true, "Idle", false, false)).toBeNil()
			t.expect(MatchHud.motionCue(false, true, "Clearing", nil, true)).toBeNil()
		end)

		t.it("the stage map and the Tab leaderboard never hide the gameplay HUD, so they cue nothing", function()
			local store = liveStore()
			local plain = MatchHud.wanted(store, true, false, nil, nil, false, nil, false)
			t.expect(plain[HUD]).toBe(true)
			for _, case in { { true, false }, { false, true }, { true, true } } do
				local wanted = MatchHud.wanted(store, true, case[1], nil, nil, false, nil, case[2])
				t.expect(wanted[HUD]).toBe(true)
				t.expect(MatchHud.motionCue(plain[HUD], wanted[HUD], "Idle", true, false)).toBeNil()
				t.expect(MatchHud.motionCue(wanted[HUD], plain[HUD], "Idle", true, false)).toBeNil()
			end
			-- they show their own screens over it
			t.expect(MatchHud.wanted(store, true, true, nil, nil, false, nil, false)[SCREENS.StageMapScreen]).toBe(true)
			if BOARD ~= nil then
				t.expect(MatchHud.wanted(store, true, false, nil, nil, false, nil, true)[BOARD :: string]).toBe(true)
			end
		end)

		t.it("a splat hides the HUD; its return under the respawn wipe is the re-land, a menu's return the intro", function()
			local store = liveStore()
			local dead = MatchHud.wanted(store, true, false, nil, nil, true)[HUD]
			local back = MatchHud.wanted(store, true, false, nil, nil, false)[HUD]
			t.expect(dead).toBe(false)
			t.expect(back).toBe(true)
			t.expect(MatchHud.motionCue(dead, back, "Clearing", true, false)).toBe("Reland")
			local hidden = MatchHud.wanted(store, false, false, nil, nil, false)[HUD] -- a menu hid it
			t.expect(hidden).toBe(false)
			t.expect(MatchHud.motionCue(hidden, back, "Idle", true, false)).toBe("Intro")
		end)
	end)

	t.describe("the intro under a cover and the respawn's reveal (pure)", function()
		t.it("an intro waits under a closed cover, starts as it opens, and after the fade with nothing over the screen", function()
			t.expect(MatchHud.coverState(false, false)).toBe("Clear")
			t.expect(MatchHud.coverState(false, true)).toBe("Clear")
			t.expect(MatchHud.coverState(true, false)).toBe("Covered")
			t.expect(MatchHud.coverState(true, true)).toBe("Revealing")
			t.expect(MatchHud.introStart("Covered", 10, false)).toBeNil()
			t.expect(MatchHud.introStart("Covered", 10, true)).toBeNil()
			t.expect(MatchHud.introStart("Revealing", 10, false)).toBe(10)
			t.expect(MatchHud.introStart("Clear", 10, false)).toBeCloseTo(10 + SHOW_DELAY)
			t.expect(MatchHud.introStart("Clear", 10, true)).toBe(10) -- the cover it waited for has gone
		end)

		t.it("re-lands when the respawn wipe's reveal starts: covered + Hold, or at once when covered long enough", function()
			local cover = SplatWipe.coverTime()
			-- the swap came the moment the wipe was covered: its Release waits for the Hold
			t.expect(MatchHud.revealDelay("Splat", cover, 0.12)).toBeCloseTo(0.12)
			t.expect(MatchHud.revealDelay("Splat", cover + 0.05, 0.12)).toBeCloseTo(0.07)
			t.expect(MatchHud.revealDelay("Splat", cover + 2, 0.12)).toBe(0)
			t.expect(MatchHud.revealDelay("Splat", cover, nil)).toBeCloseTo(SplatWipe.Hold)
			t.expect(MatchHud.revealDelay("Goo", GooWipe.Close, 0.12)).toBeCloseTo(0.12)
			local timing = InkSplatter.Timeline.Defaults
			t.expect(MatchHud.revealDelay("Splatter", 4 * timing.Stagger + timing.SplatIn, 0.12)).toBeCloseTo(0.12)
			t.expect(MatchHud.revealDelay(nil, 0, 0.12)).toBe(0) -- previews: no wipe
			t.expect(MatchHud.relandAt(10, 0.12, 10)).toBeCloseTo(10.12)
			t.expect(MatchHud.relandAt(10, 0.12, 11)).toBe(11) -- a show after the reveal re-lands from the show
		end)

		t.it("pops the reticle hard for a head hit or a big hit", function()
			t.expect(MatchHud.heavyHit("Head", 22)).toBe(true)
			t.expect(MatchHud.heavyHit("Head", nil)).toBe(true)
			t.expect(MatchHud.heavyHit("Body", 72)).toBe(true) -- a sniper's body shot
			t.expect(MatchHud.heavyHit("Body", 22)).toBe(false)
			t.expect(MatchHud.heavyHit(nil, 59)).toBe(false)
			t.expect(MatchHud.heavyHit(nil, nil)).toBe(false)
		end)

		t.it("knows the viewer's own grenade leaving the hand", function()
			t.expect(MatchHud.grenadeThrown({ Kind = "Thrown", OwnerId = 1 }, 1)).toBe(true)
			t.expect(MatchHud.grenadeThrown({ Kind = "Thrown", OwnerId = 2 }, 1)).toBe(false)
			t.expect(MatchHud.grenadeThrown({ Kind = "Exploded", OwnerId = 1 }, 1)).toBe(false)
			t.expect(MatchHud.grenadeThrown({ Kind = "Thrown", OwnerId = 1 }, nil)).toBe(false)
			t.expect(MatchHud.grenadeThrown(nil, 1)).toBe(false)
		end)
	end)

	t.describe("HudKeycaps (pure)", function()
		t.it("goes down in Down s, stays while held, springs back over Back s (a little past rest)", function()
			t.expect(HudKeycaps.press(5, nil, nil)).toBe(0)
			t.expect(HudKeycaps.press(0, 0, nil)).toBe(0)
			t.expect(HudKeycaps.press(HudKeycaps.Down / 2, 0, nil)).toBeCloseTo(0.75)
			t.expect(HudKeycaps.press(HudKeycaps.Down, 0, nil)).toBe(1)
			t.expect(HudKeycaps.press(30, 0, nil)).toBe(1) -- held
			t.expect(HudKeycaps.press(1, 0, 1)).toBe(1) -- released this instant
			local mid = HudKeycaps.press(1 + HudKeycaps.Back / 2, 0, 1)
			t.expect(mid).toBeGreaterThan(-0.1)
			t.expect(mid).toBeLessThan(0.6)
			t.expect(HudKeycaps.press(1 + HudKeycaps.Back + 1e-6, 0, 1)).toBe(0)
			t.expect(HudKeycaps.press(9, 0, 1)).toBe(0)
			local lowest = 1
			for step = 0, 60 do
				lowest = math.min(lowest, HudKeycaps.press(1 + HudKeycaps.Back * step / 60, 0, 1))
			end
			t.expect(lowest).toBeLessThan(0) -- the spring passes rest ...
			t.expect(lowest).toBeGreaterThan(-0.1) -- ... only a little
			-- a quick tap (up before the cap reached the bottom) still goes all the way down first
			t.expect(HudKeycaps.press(0.03, 0, 0.01)).toBeCloseTo(HudKeycaps.press(0.03, 0, nil))
			t.expect(HudKeycaps.press(HudKeycaps.Down, 0, 0.01)).toBe(1)
			t.expect(HudKeycaps.press(HudKeycaps.Down + HudKeycaps.Back + 1e-6, 0, 0.01)).toBe(0)
		end)

		t.it("sinks Depth design px in whole screen px, never past its own shadow, which comes up the same", function()
			local down, shadow = HudKeycaps.offsets(1, 1, 3)
			t.expect(down).toBe(3) -- 2.5 design px at 1080p: 3 whole px, the whole 3 px shadow
			t.expect(shadow).toBe(0)
			down, shadow = HudKeycaps.offsets(1, 1, 2)
			t.expect(down).toBe(2) -- a 2 px shadow: no further
			t.expect(shadow).toBe(0)
			down, shadow = HudKeycaps.offsets(0.5, 1, 3) -- whole px on the way (a UDim's Offset is an integer)
			t.expect(down).toBe(2)
			t.expect(shadow).toBe(1)
			down, shadow = HudKeycaps.offsets(-0.05, 1, 3) -- the spring's little overshoot rounds away at this size
			t.expect(down).toBe(0)
			t.expect(shadow).toBe(3)
			down, shadow = HudKeycaps.offsets(1, 2, 6) -- 4K: 5 px into a 6 px shadow
			t.expect(down).toBe(5)
			t.expect(shadow).toBe(1)
			down, shadow = HudKeycaps.offsets(1, 1, nil) -- no shadow
			t.expect(down).toBe(3)
			t.expect(shadow).toBeNil()
			down, shadow = HudKeycaps.offsets(0, 1, 3)
			t.expect(down).toBe(0)
			t.expect(shadow).toBe(3)
		end)

		t.it("presses each cap with its action's keys and pad buttons", function()
			local function has(action: string, key: Enum.KeyCode): boolean
				return table.find(HudKeycaps.keysFor(action), key) ~= nil
			end
			t.expect(has("SubWeapon", Enum.KeyCode.G)).toBe(true)
			t.expect(has("SubWeapon", Enum.KeyCode.ButtonB)).toBe(true)
			if (require(ReplicatedStorage.Shared.Config.InputConfig) :: any).GameplayNew then
				-- (2026-10-14, GameplayNew D6) the Special moved to 4 / Q; F (pad R3) is Quick Melee
				-- (2026-10-16, GameplayHUDNew D8) X alone (4 / Q with InputConfig's HudNewInput = false)
				local hudNew = (require(ReplicatedStorage.Shared.Config.InputConfig) :: any).HudNew == true
				t.expect(has("Special", Enum.KeyCode.X)).toBe(hudNew)
				t.expect(has("Special", Enum.KeyCode.Four)).toBe(not hudNew)
				t.expect(has("Special", Enum.KeyCode.Q)).toBe(not hudNew)
				t.expect(has("Special", Enum.KeyCode.F)).toBe(false)
				t.expect(has("Melee", Enum.KeyCode.F)).toBe(true)
				t.expect(has("Melee", Enum.KeyCode.ButtonR3)).toBe(true)
			else
				t.expect(has("Special", Enum.KeyCode.F)).toBe(true)
			end
			t.expect(has("Special", Enum.KeyCode.ButtonY)).toBe(true)
			t.expect(has("Map", Enum.KeyCode.M)).toBe(true)
			t.expect(has("Inspect", Enum.KeyCode.V)).toBe(true)
			t.expect(has("Inspect", Enum.KeyCode.DPadDown)).toBe(true)
			t.expect(HudKeycaps.keysFor("Lobby")).toEqual({ Enum.KeyCode.L })
			t.expect(has("Settings", Enum.KeyCode.K)).toBe(true)
			t.expect(has("Settings", Enum.KeyCode.ButtonStart)).toBe(true)
			t.expect(has("Scoreboard", Enum.KeyCode.Tab)).toBe(true)
			t.expect(HudKeycaps.keysFor("NoSuchAction")).toEqual({})
			-- the V1 HUD's 7 + GameplayNew's 7 + (2026-10-16) GameplayHUDNew's Emote / Menu + (2026-10-19) Trythis's Settings /
			-- Grenade / Lobby hints
			t.expect(#HudKeycaps.Caps).toBe(19)
			for _, spec in HudKeycaps.Caps do
				t.expect(#HudKeycaps.keysFor(spec.Action)).toBeGreaterThan(0)
			end
		end)

		t.it("finds every cap on the gameplay screens (the live one and the redesign)", function()
			local folder = FinalCheckCloner.FindTemplates(ReplicatedStorage, StarterGui)
			t.expect(folder).never.toBeNil()
			if folder == nil then
				return
			end
			-- (2026-10-16) also the GameplayHUDNew draft (before its swap) / the parked GameplayNew template (after it)
			local ui = StarterGui:FindFirstChild("UI")
			local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
			-- (2026-10-19) and the Trythis template (Design = "Trythis": the draft before its swap, live after it)
			local extra = {
				if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_HUDNew") else nil,
				if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") else nil,
				if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Trythis") else nil,
			}
			local TRYTHIS = { ["KeyBar.SettingsBtn.Keycap"] = true, ["KeyBar.BoardBtn.Keycap"] = true, ["KeyBar.GrenadeBtn.Keycap"] = true, ["KeyBar.LobbyBtn.Keycap"] = true }
			for _, template in { folder:FindFirstChild(HUD), redesignTemplate(folder), extra[1], extra[2], extra[3] } :: { Instance? } do
				local root = if template ~= nil then template:FindFirstChild("Screen") else nil
				if root == nil then
					continue
				end
				-- (2026-10-14, GameplayNew) each layout has its own caps (Lobby and Map are on both);
				-- (2026-10-16, GameplayHUDNew) its four key-bar rows (Score / Melee / Emote / Menu) and the map card
				local layout = (template :: Instance):GetAttribute("Layout")
				local trythis = (template :: Instance):GetAttribute("Design") == "Trythis"
				for _, spec in HudKeycaps.Caps do
					local btnCap = string.find(spec.Path, "Btn.Keycap", 1, true) ~= nil
					local hudNewOnly = spec.Path == "KeyBar.EmoteBtn.Keycap" or spec.Path == "KeyBar.MenuBtn.Keycap"
					local trythisOnly = TRYTHIS[spec.Path] == true and spec.Path ~= "KeyBar.BoardBtn.Keycap"
					local want: boolean
					if trythis then
						-- the Trythis key hints (Settings / Leaderboard / Grenade / Lobby) and the round map's M
						want = spec.Action == "Map" or TRYTHIS[spec.Path] == true
					elseif layout == "GameplayHUDNew" then
						want = spec.Action == "Map" or (btnCap and string.sub(spec.Path, 1, 7) == "KeyBar." and spec.Path ~= "KeyBar.ReloadBtn.Keycap" and not trythisOnly)
					elseif layout == "GameplayNew" then
						want = (spec.Action == "Lobby" and not trythisOnly) or spec.Action == "Map" or (btnCap and not hudNewOnly and not trythisOnly)
					else
						want = not btnCap
					end
					if not want then
						continue
					end
					local node: Instance? = root
					for name in string.gmatch(spec.Path, "[^%.]+") do
						node = if node ~= nil then node:FindFirstChild(name) else nil
					end
					t.expect(node ~= nil and node:IsA("GuiObject")).toBe(true)
				end
			end
		end)
	end)

	t.describe("HudKeycaps on detached frames", function()
		t.beforeEach(function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = false })
		end)
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		t.it("a held key sinks its cap into its shadow and springs back; the other caps stay", function()
			local tree = capTree()
			local keycaps = caps(tree)
			local lobbyHome, mapHome = tree.Lobby.Position, tree.Map.Position
			keycaps:Step(0, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(lobbyHome)
			keycaps:Press("Lobby", 1)
			keycaps:Step(1 + HudKeycaps.Down / 2, "KeyboardMouse")
			t.expect(tree.Lobby.Position.Y.Offset).toBe(2) -- 0.75 of the way: 2 whole px
			if tree.LobbyShadow ~= nil then
				t.expect(shadowY(tree.LobbyShadow)).toBe(1)
			end
			keycaps:Step(1 + HudKeycaps.Down, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(lobbyHome + UDim2.fromOffset(0, 3))
			if tree.LobbyShadow ~= nil then
				t.expect(shadowY(tree.LobbyShadow)).toBe(0) -- the cap sits on its shadow, which stayed put
			end
			t.expect(tree.Map.Position).toEqual(mapHome)
			keycaps:Step(1.5, "KeyboardMouse") -- held
			t.expect(tree.Lobby.Position).toEqual(lobbyHome + UDim2.fromOffset(0, 3))
			t.expect(keycaps:Inspect().Caps.Lobby.Held).toBe(true)
			keycaps:Release("Lobby", 2)
			keycaps:Step(2 + HudKeycaps.Back / 2, "KeyboardMouse")
			t.expect(tree.Lobby.Position.Y.Offset).toBeLessThan(3)
			keycaps:Step(2 + HudKeycaps.Back + 1e-3, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(lobbyHome)
			if tree.LobbyShadow ~= nil then
				t.expect(shadowY(tree.LobbyShadow)).toBe(3)
			end
			t.expect(keycaps:Inspect().Caps.Lobby.Held).toBe(false)
			t.expect(keycaps:Inspect().Caps.Lobby.Press).toBe(0)
			-- the map card's cap: its shadow is 2 px at this size, so it sinks 2
			keycaps:Press("Map", 3)
			keycaps:Step(3 + HudKeycaps.Down, "KeyboardMouse")
			if tree.MapShadow ~= nil then
				t.expect(tree.Map.Position).toEqual(mapHome + UDim2.fromOffset(0, 2))
				t.expect(shadowY(tree.MapShadow)).toBe(0)
			end
			t.expect(keycaps:Inspect().Caps.Settings.Bound).toBe(false) -- a cap the screen doesn't have is skipped
			keycaps:Destroy()
			t.expect(tree.Map.Position).toEqual(mapHome) -- back at rest
			tree.Root:Destroy()
		end)

		t.it("a quick tap still shows the whole press; Rest puts every cap back at once", function()
			local tree = capTree()
			local keycaps = caps(tree)
			local home = tree.Lobby.Position
			keycaps:Step(0, "KeyboardMouse")
			keycaps:Press("Lobby", 1)
			keycaps:Release("Lobby", 1.01)
			keycaps:Step(1 + HudKeycaps.Down, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(home + UDim2.fromOffset(0, 3))
			keycaps:Step(1 + HudKeycaps.Down + HudKeycaps.Back + 1e-3, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(home)
			keycaps:Press("Lobby", 2)
			keycaps:Step(2.1, "KeyboardMouse")
			t.expect(tree.Lobby.Position).never.toEqual(home)
			keycaps:Rest() -- the HUD hid
			t.expect(tree.Lobby.Position).toEqual(home)
			if tree.LobbyShadow ~= nil then
				t.expect(shadowY(tree.LobbyShadow)).toBe(3)
			end
			keycaps:Step(2.2, "KeyboardMouse") -- the press was forgotten
			t.expect(tree.Lobby.Position).toEqual(home)
			keycaps:Destroy()
			tree.Root:Destroy()
		end)

		t.it("touch and reduced motion press nothing; a cap moved at rest is followed; Rebind finds a rebuilt cap", function()
			local tree = capTree()
			local keycaps = caps(tree)
			local home = tree.Lobby.Position
			keycaps:Step(0, "Touch")
			keycaps:Press("Lobby", 0.5)
			keycaps:Step(1, "Touch")
			t.expect(tree.Lobby.Position).toEqual(home)
			keycaps:Step(2, "KeyboardMouse")
			UiFx.Configure({ ReducedMotion = true })
			keycaps:Step(3, "KeyboardMouse")
			keycaps:Press("Lobby", 3)
			keycaps:Step(3.1, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(home)
			UiFx.Configure({ ReducedMotion = false })
			-- someone else moves the cap while it is at rest: that is its new rest place
			local moved = UDim2.fromScale(0.5, 0.25)
			tree.Lobby.Position = moved
			keycaps:Step(4, "KeyboardMouse")
			keycaps:Press("Lobby", 4)
			keycaps:Step(4 + HudKeycaps.Down, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(moved + UDim2.fromOffset(0, 3))
			keycaps:Release("Lobby", 5)
			keycaps:Step(5 + HudKeycaps.Back + 1e-3, "KeyboardMouse")
			t.expect(tree.Lobby.Position).toEqual(moved)
			-- the cap is rebuilt (a device's layout): Rebind finds the new one
			local row = tree.Lobby.Parent :: Instance
			tree.Lobby:Destroy()
			local rebuilt = frameAt("Keycap", row, UDim2.fromScale(0.9, 0.5))
			keycaps:Rebind()
			keycaps:Step(6, "KeyboardMouse")
			keycaps:Press("Lobby", 6)
			keycaps:Step(6 + HudKeycaps.Down, "KeyboardMouse")
			t.expect(rebuilt.Position).toEqual(UDim2.fromScale(0.9, 0.5) + UDim2.fromOffset(0, 3)) -- no shadow: 3 px
			keycaps:Destroy()
			tree.Root:Destroy()
		end)
	end)

	t.describe("MatchHud with a Redesign screen (preview source)", function()
		t.beforeEach(function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = false }) -- never the Studio user's accessibility setting
		end)
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		t.it("the HUD appearing plays the intro, the respawn re-lands it, the map and the leaderboard cue nothing", function()
			local rig = hudRig(true)
			if rig == nil then
				return -- no redesigned GameplayHUDScreen in this place yet
			end
			local first = rig.Hud:Inspect()
			t.expect(table.find(rig.Ui.Calls, "show:" .. HUD)).never.toBeNil()
			t.expect(first.Motion.Redesign).toBe(true)
			t.expect(first.Motion.Cue).toBe("Intro")
			t.expect(first.Motion.CueAt).toBeCloseTo(first.Motion.Now + SHOW_DELAY) -- after UiScreens' fade
			t.expect(first.Motion.Busy).toBe(true)
			t.expect(first.Motion.Keycaps).never.toBeNil()
			t.expect(first.Motion.Keycaps.Active).toBe(true)
			local motion = rig.Hud._motion :: HudMotion.HudMotion
			t.expect(motion:Pose("Timer", first.Motion.Now).Shown).toBe(false) -- waits for the fade
			-- the stage map and the leaderboard over it: no new cue
			local entries = motionEntries(first.History)
			rig.Hud:SetPreviewMap(true)
			frame(rig)
			rig.Hud:SetPreviewMap(false)
			frame(rig)
			rig.Hud:SetPreviewBoard(true)
			frame(rig)
			rig.Hud:SetPreviewBoard(false)
			frame(rig)
			local after = rig.Hud:Inspect()
			t.expect(after.Motion.Cue).toBe("Intro")
			t.expect(motionEntries(after.History)).toBe(entries)
			advance(rig, HudMotion.IntroLength + 1) -- the assembly is over
			t.expect(rig.Hud:Inspect().Motion.Busy).toBe(false)
			-- splatted, then back: the re-land (a preview plays no wipe: from the swap)
			rig.Me:SetAttribute(ATTR.Alive, false)
			rig.Me:SetAttribute(ATTR.RespawnAt, workspace:GetServerTimeNow() + 5)
			frame(rig)
			t.expect(rig.Hud:Inspect().HudHidden).toBe(true)
			rig.Me:SetAttribute(ATTR.RespawnAt, nil)
			rig.Me:SetAttribute(ATTR.Alive, true)
			frame(rig)
			local back = rig.Hud:Inspect()
			t.expect(back.HudHidden).toBe(false)
			t.expect(back.Motion.Cue).toBe("Reland")
			t.expect(back.Motion.CueAt).toBeCloseTo(back.Motion.Now)
			t.expect(table.find(back.History, "motion:Reland")).never.toBeNil()
			t.expect(motion:Pose("Reticle", back.Motion.Now).Shown).toBe(false) -- it pops from here
			t.expect(motion:Pose("Timer", back.Motion.Now).Shown).toBe(true) -- the top bar never left
			-- a menu hides the HUD, closing it shows it again: the intro
			rig.Hud:SetVisible(false)
			frame(rig)
			rig.Hud:SetVisible(true)
			frame(rig)
			local again = rig.Hud:Inspect()
			t.expect(again.Motion.Cue).toBe("Intro")
			t.expect(again.Motion.CueAt).toBeCloseTo(again.Motion.Now + SHOW_DELAY)
			cleanup(rig)
		end)

		t.it("under the deploy's splat wipe the intro waits until the hole opens", function()
			local rig = hudRig(true)
			if rig == nil then
				return
			end
			local layer = rig.Ui.Guis[SCREENS.InkSplatterScreen]
			if layer == nil or not SplatWipe.Supports(layer) then
				cleanup(rig)
				return -- no splat wipe on this place's transition screen
			end
			rig.Hud:SetVisible(false) -- the lobby
			frame(rig)
			local wipe = SplatWipe.Play({ Screen = layer, Manual = true, Sound = false })
			local ok, err = pcall(function()
				wipe:StepAt(SplatWipe.coverTime()) -- covered: the lobby hands over to the round under it
				rig.Hud:SetVisible(true)
				frame(rig)
				local covered = rig.Hud:Inspect().Motion
				t.expect(covered.Cue).toBe("Intro:Covered")
				t.expect(covered.Waiting).toBe(true)
				t.expect(covered.CueAt).toBeCloseTo(covered.Now + COVER_WAIT)
				local motion = rig.Hud._motion :: HudMotion.HudMotion
				t.expect(motion:Pose("Timer", covered.Now + 1).Shown).toBe(false) -- hidden under the cover
				frame(rig)
				t.expect(rig.Hud:Inspect().Motion.Waiting).toBe(true)
				wipe:Release(SplatWipe.coverTime() + 0.2)
				wipe:StepAt(SplatWipe.coverTime() + 0.4) -- the hole blasts open
				frame(rig)
				local open = rig.Hud:Inspect().Motion
				t.expect(open.Cue).toBe("Intro:Uncovered")
				t.expect(open.Waiting).toBe(false)
				t.expect(open.CueAt).toBeCloseTo(open.Now)
			end)
			wipe:Cancel()
			cleanup(rig)
			if not ok then
				error(err, 0)
			end
		end)

		t.it("hits, splats and shots reach the gameplay screen's feedback; nothing without Redesign", function()
			for _, redesign in { true, false } do
				local rig = hudRig(redesign)
				if rig == nil then
					continue
				end
				local calls: { string } = {}
				local gameplay = rig.Hud._screens.Gameplay :: any
				t.expect(gameplay).never.toBeNil()
				for _, method in { "OnShot", "OnHit", "OnSplat", "OnGrenade" } do
					gameplay[method] = function(_self: any, _now: number, heavy: boolean?)
						table.insert(calls, method .. (if heavy == true then ":heavy" elseif heavy == false then ":light" else ""))
					end
				end
				local position = Vector3.new(0, 5, 0)
				rig.Events:Fire("CombatFeedback", { VictimId = 2, Amount = 72, Damage = 72, Killed = false, Blocked = false, Position = position })
				rig.Events:Fire("CombatFeedback", { VictimId = 2, Amount = 24, Damage = 24, Killed = false, Blocked = false, Position = position, Zone = "Body" })
				rig.Events:Fire("CombatFeedback", { VictimId = 2, Amount = 30, Damage = 30, Killed = false, Blocked = false, Position = position, Zone = "Head" })
				rig.Events:Fire("CombatFeedback", { VictimId = 2, Amount = 0, Damage = 0, Killed = false, Blocked = true, Position = position })
				rig.Events:Fire("CombatantEliminated", { VictimId = 2, KillerId = 1, VictimName = "Bot", KillerName = "Me", Position = position })
				rig.Shot:Fire({})
				frame(rig)
				table.sort(calls) -- the shot's signal may run before the deferred preview events
				if redesign then
					t.expect(calls).toEqual({ "OnHit:heavy", "OnHit:heavy", "OnHit:light", "OnShot", "OnSplat" })
				else
					t.expect(calls).toEqual({})
					local view = rig.Hud:Inspect()
					t.expect(view.Motion.Redesign).toBe(false)
					t.expect(view.Motion.Cue).toBeNil()
					t.expect(view.Motion.Keycaps).toBeNil()
					t.expect(view.Motion.Busy).toBe(false)
				end
				cleanup(rig)
			end
		end)
	end)
end
