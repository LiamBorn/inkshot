--!strict
-- Hud/FinalV5Hud (2026-11-18, FinalV5 piece A "hud": reference/gameplay_ui_build/CONTRACT.md, hud/CHANGES.md) — the
-- FinalV5 template's HUD parts as GameplayHUDNew binds them, on script-free copies of StarterGui.UI.Drafts.
-- GameplayHUDScreen_FinalV5 (or the live template once it says FinalV5) parked in ServerStorage and stepped by hand: the
-- Slant HP bar (M4 a hit + its white chunk, M5 regen, no overheal, the <= 30 % pulse, the map rule, the entrance), the
-- Quick Melee pill (M11; PC / pad / touch), the ability key badges (D10), the hidden key hints (D18), the clock without its
-- roll (D2), D1's re-land hold in Duels, the fonts measured in Luckiest Guy (D29), the weapon name left to the Cards binder
-- on a Showcase row; and the FinalV4 template (live, or parked after the swap) bound exactly as before. The place is only
-- read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
local HudMotion = require(MatchHudFolder.HudMotion)
local KeyHints = require(MatchHudFolder.KeyHints)
local Trythis = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis)
local XPFeed = require(MatchHudFolder.Screens.GameplayHUDNew.Final.XPFeed)
local Announce = require(MatchHudFolder.Screens.GameplayHUDNew.Final.Announce)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local LG, FREDOKA = Enum.Font.LuckiestGuy, Enum.Font.FredokaOne

-- the template that says `version`: the live UI.GameplayHUDScreen, else the parked Drafts.GameplayHUDScreen_<version>
local function findVersion(version: string): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GameplayHUDScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == version then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_" .. version) else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == version then
		return parked
	end
	return nil
end

-- the viewer (id 1, team 1) and a rival (id 2), full health; a match in `modeId` with 2:05 left
local function world(modeId: string?): any
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 2 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.ActiveSlot] = 1,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.SpecialId] = "TidalSlam",
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = modeId or "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 125, Overtime = false, Data = { ScoreLimit = 30 } })
	return store
end

-- a stand-in for WeaponController's swings: Changed fires true per swing, Cooldown = (left, total)
local function fakeMelee(): any
	local handlers: { (any) -> () } = {}
	return {
		Changed = {
			Connect = function(_: any, fn: (any) -> ())
				table.insert(handlers, fn)
				return {
					Disconnect = function()
						table.clear(handlers)
					end,
				}
			end,
		},
		Cooldown = function(): (number, number)
			return 0.9, 0.9
		end,
		Fire = function()
			for _, fn in handlers do
				fn(true)
			end
		end,
	}
end

type Rig = { Host: Folder, Gui: ScreenGui, Root: any, Store: any, Hud: any, Motion: any, Melee: any, T: number, S0: number }
local open: { Rig } = {} -- every rig not yet done: a failing case's copies are removed after it (afterEach)
local function rig(version: string, modeId: string?, edit: ((root: any) -> ())?): Rig?
	local source = findVersion(version)
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "FinalV5HudSpec"
	host.Archivable = false
	local gui = ScreenCloner.CloneScreen(source, host)
	if edit ~= nil then
		edit(gui:FindFirstChild("Screen"))
	end
	host.Parent = ServerStorage -- parked: never drawn, never run (script-free)
	local store = world(modeId)
	local motion = HudMotion.new({
		Reduced = function(): boolean
			return false
		end,
	})
	local melee = fakeMelee()
	local hud = HudNew.new({ Gui = gui, Store = store, Motion = motion, Melee = melee, Actions = {} :: any } :: any)
	local made: Rig = { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen"), Store = store, Hud = hud, Motion = motion, Melee = melee, T = 0, S0 = Workspace:GetServerTimeNow() }
	table.insert(open, made)
	return made
end
local function step(r: Rig, seconds: number, device: string?, mapOpen: boolean?)
	local n = math.max(1, math.round(seconds * 60))
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = mapOpen == true, BoardOpen = false })
	end
end
local function done(r: Rig)
	local at = table.find(open, r)
	if at ~= nil then
		table.remove(open, at)
	end
	if r.Hud ~= nil then
		pcall(r.Hud.Destroy, r.Hud)
	end
	r.Host:Destroy()
end
local function chunkTransparency(age: number): number
	if age < 0.3 then
		return 0
	end
	local u = math.clamp((age - 0.3) / 0.11, 0, 1)
	return u * u
end

return function(t: TestKit.Context)
	t.describe("FinalV5Hud", function()
		t.afterEach(function()
			while #open > 0 do
				done(open[#open])
			end
		end)
		t.it("binds the FinalV5 parts: the Slant bar instead of Player, the Quick Melee pill, key badges under the ability cards, no key hints", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			local root = r.Root
			local i = r.Hud:Inspect()
			t.expect(i.Hp.Look).toBe("Slant")
			t.expect(root.Player.Visible).toBe(false)
			t.expect(root.HealthBar.Visible).toBe(true)
			t.expect(root.HealthBar.Value.Text).toBe("200")
			t.expect(root.HealthBar.Fill.Visible).toBe(true)
			t.expect(root.HealthBar.Fill.ImageRectSize.X).toBeCloseTo(980, 0.5)
			t.expect(root.HealthBar.LastHit.Visible).toBe(false)
			t.expect(root.HealthBar:GetAttribute("TouchPosition")).toBeA("UDim2")
			t.expect(i.Pill.Shown).toBe(true)
			t.expect(root.QuickPill.Visible).toBe(true)
			t.expect(root.QuickPill.Key.Text).toBe("F")
			t.expect(root.QuickPill.Cooldown.Visible).toBe(false)
			t.expect(root.QuickPill.Flash.Visible).toBe(false)
			-- (D18) the key hints stay hidden
			t.expect(i.Trythis.KeysHidden).toBe(true)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "InspectBtn", "LobbyBtn" } do
				local b = root.KeyBar:FindFirstChild(name)
				if b ~= nil then
					t.expect(b.Visible).toBe(false)
				end
			end
			-- (D10) X / G / Z as badges under the cards; Z (SOON) dimmed with its letter
			for _, k in { "X", "G", "Z" } do
				local key = root.Abilities["Ability" .. k].Key
				t.expect(key:GetAttribute("Badge")).toBe(true)
				t.expect(key.Text).toBe(k)
				t.expect(key.Visible).toBe(true)
				t.expect(key.Position.Y.Scale).toBeGreaterThan(1)
				t.expect(key:FindFirstChildOfClass("UIStroke")).toBeNil()
			end
			t.expect(root.Abilities.AbilityX.Key.BackgroundTransparency).toBeCloseTo(0.1, 1e-3)
			t.expect(root.Abilities.AbilityZ.Key.BackgroundTransparency).toBeCloseTo(1 - 0.9 * 0.45, 1e-3)
			-- a cooling X dims its badge too; ready again, it's back
			r.Store:ApplyAttribute(1, ATTR.SpecialLockedUntil, r.S0 + r.T + 3)
			step(r, 0.1)
			t.expect(root.Abilities.AbilityX.Key.BackgroundTransparency).toBeCloseTo(1 - 0.9 * 0.45, 1e-3)
			r.Store:ApplyAttribute(1, ATTR.SpecialLockedUntil, 0)
			step(r, 0.1)
			t.expect(root.Abilities.AbilityX.Key.BackgroundTransparency).toBeCloseTo(0.1, 1e-3)
			-- touch: no badges, no pill (the live MELEE button)
			step(r, 0.1, "Touch")
			t.expect(root.Abilities.AbilityX.Key.Visible).toBe(false)
			t.expect(root.QuickPill.Visible).toBe(false)
			done(r)
		end)

		t.it("(M4) a hit: the number and the green edge at once; the white chunk holds 0.3 s, then fades 0.11 s (Quad In); the red is the rest", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			local bar = r.Root.HealthBar
			local fullW = bar.Missing.Size.X.Scale
			local left = bar.Missing.Position.X.Scale - fullW / 2
			r.Store:ApplyAttribute(1, ATTR.HP, 160)
			step(r, 1 / 60)
			local hitAt = r.T
			local i = r.Hud:Inspect()
			t.expect(bar.Value.Text).toBe("160")
			t.expect(i.Hp.Shown).toBeCloseTo(0.8, 1e-6)
			t.expect(bar.Fill.Size.X.Scale).toBeCloseTo(0.8 * fullW, 1e-5)
			t.expect(bar.Fill.Position.X.Scale - bar.Fill.Size.X.Scale / 2).toBeCloseTo(left, 1e-5)
			t.expect(bar.Fill.ImageRectOffset.X).toBeCloseTo(0, 1e-6)
			t.expect(bar.Fill.ImageRectSize.X).toBeCloseTo(784, 0.5)
			-- the red behind is never cut
			t.expect(bar.Missing.Visible).toBe(true)
			t.expect(bar.Missing.Size.X.Scale).toBeCloseTo(fullW, 1e-9)
			-- the chunk: 0.8 .. 1 of the picture, white, opaque
			t.expect(bar.LastHit.Visible).toBe(true)
			t.expect(bar.LastHit.ImageRectOffset.X).toBeCloseTo(784, 0.5)
			t.expect(bar.LastHit.ImageRectSize.X).toBeCloseTo(196, 0.5)
			t.expect(bar.LastHit.Position.X.Scale - bar.LastHit.Size.X.Scale / 2).toBeCloseTo(left + 0.8 * fullW, 1e-5)
			t.expect(bar.LastHit.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the dots end where the green ends
			t.expect(bar.Dots.Position.X.Scale + bar.Dots.Size.X.Scale / 2).toBeCloseTo(bar.Fill.Position.X.Scale + bar.Fill.Size.X.Scale / 2, 1e-5)
			-- hold, fade, gone
			step(r, 0.25)
			t.expect(bar.LastHit.ImageTransparency).toBeCloseTo(0, 1e-3)
			step(r, 5 / 60)
			t.expect(bar.LastHit.ImageTransparency).toBeCloseTo(chunkTransparency(r.T - hitAt), 2e-3)
			t.expect(bar.LastHit.ImageTransparency).toBeGreaterThan(0.01)
			step(r, 3 / 60)
			t.expect(bar.LastHit.ImageTransparency).toBeCloseTo(chunkTransparency(r.T - hitAt), 2e-3)
			step(r, 3 / 60)
			t.expect(r.T - hitAt).toBeGreaterThan(0.41)
			t.expect(bar.LastHit.Visible).toBe(false)
			t.expect(r.Hud:Inspect().Hp.LastHit).toBeNil()
			-- no number kick, no shake: the bar stays where it was drawn
			t.expect(bar.Value.HudNewPop.Scale).toBeCloseTo(1, 1e-3)
			done(r)
		end)

		t.it("a second hit inside the hold shows only its own chunk (the first one is red at once)", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			local bar = r.Root.HealthBar
			r.Store:ApplyAttribute(1, ATTR.HP, 160)
			step(r, 0.1)
			r.Store:ApplyAttribute(1, ATTR.HP, 140)
			step(r, 1 / 60)
			local i = r.Hud:Inspect()
			t.expect(bar.Value.Text).toBe("140")
			t.expect(i.Hp.LastHit.From).toBeCloseTo(0.7, 1e-6)
			t.expect(i.Hp.LastHit.To).toBeCloseTo(0.8, 1e-6)
			t.expect(i.Hp.LastHit.Alpha).toBe(1)
			t.expect(bar.LastHit.ImageRectOffset.X).toBeCloseTo(686, 0.5)
			t.expect(bar.LastHit.ImageRectSize.X).toBeCloseTo(98, 0.5)
			step(r, 0.25)
			t.expect(r.Hud:Inspect().Hp.LastHit.Alpha).toBe(1) -- its own 0.3 s hold
			done(r)
		end)

		t.it("(M5) regen: the green follows each HP update over 0.1 s, linearly (the red shrinks with it); no overheal (D5)", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			local bar = r.Root.HealthBar
			local fullW = bar.Missing.Size.X.Scale
			r.Store:ApplyAttribute(1, ATTR.HP, 100)
			step(r, 0.5)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.5, 1e-6)
			r.Store:ApplyAttribute(1, ATTR.HP, 104.4)
			step(r, 1 / 60)
			t.expect(bar.Value.Text).toBe("104") -- the number at once
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.5, 1e-6)
			step(r, 3 / 60)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.5 + 0.022 * 0.5, 1e-4)
			step(r, 3 / 60)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.522, 1e-6)
			t.expect(bar.Fill.Size.X.Scale).toBeCloseTo(0.522 * fullW, 1e-5)
			t.expect(bar.LastHit.Visible).toBe(false) -- a rise is no hit
			-- the next update starts from where the edge is
			r.Store:ApplyAttribute(1, ATTR.HP, 108.8)
			step(r, 1 / 60)
			step(r, 6 / 60)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.544, 1e-6)
			-- (D5) HP over MaxHP fills the bar to its end, no further
			r.Store:ApplyAttribute(1, ATTR.HP, 230)
			step(r, 0.2)
			t.expect(bar.Value.Text).toBe("200")
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(1, 1e-6)
			t.expect(bar.Fill.ImageRectSize.X).toBeCloseTo(980, 0.5)
			done(r)
		end)

		t.it("the <= 30 % number pulse (x1.06 at most), the open map hides the bar and the pill, and the entrance pours it", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			local bar = r.Root.HealthBar
			r.Store:ApplyAttribute(1, ATTR.HP, 50)
			local lo, hi = math.huge, -math.huge
			for _ = 1, 60 do
				step(r, 1 / 60)
				local s = bar.Value.HudNewPop.Scale
				lo, hi = math.min(lo, s), math.max(hi, s)
			end
			t.expect(lo).toBeCloseTo(1, 1e-3)
			t.expect(hi).toBeCloseTo(1.06, 0.004)
			t.expect(r.Hud:Inspect().Hp.Low).toBe(true)
			r.Store:ApplyAttribute(1, ATTR.HP, 100)
			step(r, 0.2)
			t.expect(bar.Value.HudNewPop.Scale).toBeCloseTo(1, 1e-3)
			-- the big map: the bar and the pill step aside, and come back
			step(r, 0.1, nil, true)
			t.expect(bar.Visible).toBe(false)
			t.expect(r.Root.QuickPill.Visible).toBe(false)
			step(r, 0.1)
			t.expect(bar.Visible).toBe(true)
			t.expect(r.Root.QuickPill.Visible).toBe(true)
			-- the entrance: hidden until the Health beat, then it lands and pours
			r.Store:ApplyAttribute(1, ATTR.HP, 200)
			r.Motion:Intro(r.T)
			step(r, 0.3)
			t.expect(bar.HudNewPose.Scale).toBeLessThan(0.01)
			step(r, 0.5)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeLessThan(0.2)
			step(r, 3)
			t.expect(bar.HudNewPose.Scale).toBeCloseTo(1, 1e-3)
			t.expect(bar.Value.Text).toBe("200")
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(1, 1e-6)
			done(r)
		end)

		t.it("(M11) the pill: F on PC, the stick on a pad, none on touch; a swing pops 1.1 -> 1 (0.22 s), flashes (0.3 s) and drains its shade over 0.9 s", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			local pill = r.Root.QuickPill
			step(r, 0.2, "Gamepad")
			t.expect(pill.Visible).toBe(true)
			t.expect(pill.Key.Text).toBe(KeyHints.text("Melee", "Gamepad"))
			step(r, 0.2, "Touch")
			t.expect(pill.Visible).toBe(false)
			step(r, 0.2)
			t.expect(pill.Visible).toBe(true)
			t.expect(pill.Key.Text).toBe("F")
			r.Melee.Fire()
			local swingAt = r.T
			step(r, 1 / 60)
			local i = r.Hud:Inspect()
			t.expect(i.Pill.Pop).toBeGreaterThan(1.05)
			t.expect(pill.Pose.Scale).toBeCloseTo(i.Pill.Pop, 1e-3)
			t.expect(i.Pill.Flash).toBeGreaterThan(0.8)
			t.expect(pill.Flash.Visible).toBe(true)
			t.expect(pill.Flash.BackgroundTransparency).toBeCloseTo(1 - 0.22 * i.Pill.Flash, 1e-3)
			t.expect(pill.Cooldown.Visible).toBe(true)
			t.expect(i.Pill.Cooldown).toBeCloseTo(1 - (r.T - swingAt) / 0.9, 1e-4)
			step(r, 0.24)
			t.expect(r.Hud:Inspect().Pill.Pop).toBe(1)
			step(r, 0.08)
			t.expect(r.T - swingAt).toBeGreaterThan(0.3)
			t.expect(pill.Flash.Visible).toBe(false)
			-- half way the shade's top edge is at half the cap
			while r.T - swingAt < 0.45 do
				step(r, 1 / 60)
			end
			i = r.Hud:Inspect()
			t.expect(i.Pill.Cooldown).toBeCloseTo(0.5, 0.02)
			local keys = pill.Cooldown.Drain.Transparency.Keypoints
			t.expect(#keys).toBe(4)
			t.expect(keys[2].Time).toBeCloseTo(1 - i.Pill.Cooldown, 0.002)
			t.expect(keys[2].Value).toBe(1)
			t.expect(keys[3].Value).toBe(0)
			step(r, 0.5)
			t.expect(pill.Cooldown.Visible).toBe(false)
			t.expect(r.Hud:Inspect().Pill.Cooldown).toBe(0)
			done(r)
		end)

		t.it("(D1) in Duels the respawn's re-land is held on FinalV5 (the HUD stays on between rounds); in TDM it plays; the hold goes with the HUD", function()
			local r = rig("FinalV5", "Duel")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.2)
			t.expect(r.Hud:Inspect().RelandHold).toBe(true)
			r.Motion:Reland(r.T)
			t.expect(r.Motion:Inspect().RelandAt).toBeNil()
			t.expect(r.Motion:Pose("Health", r.T + 0.05).Scale).toBe(1)
			t.expect(r.Motion:Pour("Health", r.T + 0.05)).toBe(1)
			step(r, 0.1)
			t.expect(r.Root.HealthBar.HudNewPose.Scale).toBeCloseTo(1, 1e-3)
			local r2 = rig("FinalV5", "TeamDeathmatch") :: Rig
			step(r2, 0.2)
			r2.Motion:Reland(r2.T)
			t.expect(r2.Motion:Inspect().RelandAt).toBe(r2.T)
			t.expect(r2.Motion:Pose("Health", r2.T + 0.05).Scale).toBeLessThan(1)
			done(r2)
			r.Hud:Destroy()
			r.Hud = nil
			r.Motion:Reland(7)
			t.expect(r.Motion:Inspect().RelandAt).toBe(7)
			done(r)
		end)

		t.it("(D2) the clock's text changes at once on a tick (no roll); FinalV4 still rolls", function()
			for _, version in { "FinalV5", "FinalV4" } do
				local r = rig(version)
				if r == nil or r.Hud == nil then
					t.fail("no " .. version .. " template / binder")
					return
				end
				step(r, 0.3)
				local timer = r.Root.Timer
				local before = r.Hud:Inspect().Final.Time
				local changed = false
				for _ = 1, 90 do
					step(r, 1 / 60)
					if r.Hud:Inspect().Final.Time ~= before then
						changed = true
						break
					end
				end
				t.expect(changed).toBe(true)
				if version == "FinalV5" then
					t.expect(r.Hud:Inspect().Final.ClockRoll).toBe(false)
					t.expect(timer.RollNew.Visible).toBe(false)
					t.expect(timer.RollOld.Visible).toBe(false)
					t.expect(timer.Time.Visible).toBe(true)
				else
					t.expect(r.Hud:Inspect().Final.ClockRoll).toBe(true)
					t.expect(timer.RollNew.Visible).toBe(true)
				end
				done(r)
			end
		end)

		t.it("(D29) the words are measured in their labels' own font: Luckiest Guy on FinalV5, FredokaOne / MontserratBold on FinalV4", function()
			local v5, v4 = findVersion("FinalV5"), findVersion("FinalV4")
			if v5 == nil or v4 == nil then
				t.fail("no FinalV5 / FinalV4 template")
				return
			end
			local s5, s4 = (v5 :: any).Screen, (v4 :: any).Screen
			t.expect(Trythis.fontOf(s5.KeyBar.SettingsBtn:FindFirstChild("Label"))).toBe(LG)
			t.expect(Trythis.fontOf(s4.KeyBar.SettingsBtn:FindFirstChild("Label"))).toBe(FREDOKA)
			t.expect(Trythis.fontOf(nil)).toBe(FREDOKA)
			t.expect(Trythis.textWidth("Settings", 20, LG) ~= Trythis.textWidth("Settings", 20)).toBe(true)
			t.expect(XPFeed.fontOf(s5.XPFeed.Templates.Line.Words.Text)).toBe(LG)
			t.expect(XPFeed.fontOf(s4.XPFeed.Templates.Line.Words.Text)).toBe(FREDOKA)
			t.expect(XPFeed.textWidth("[+5 Coins] Kill", 22, LG) ~= XPFeed.textWidth("[+5 Coins] Kill", 22)).toBe(true)
			t.expect(XPFeed.textWidth("[+5 Coins] Kill", 22, FREDOKA)).toBe(XPFeed.textWidth("[+5 Coins] Kill", 22))
			t.expect(Announce.fontOf(s5.Announce.LaneA.Unit.Line)).toBe(LG)
			t.expect(Announce.fontOf(s4.Announce.LaneA.Unit.Line)).toBe(FREDOKA)
			local _, lgWidth = Announce.fitLine("DOUBLE SPLAT", "Splat", LG)
			local _, foWidth = Announce.fitLine("DOUBLE SPLAT", "Splat")
			t.expect(lgWidth ~= foWidth).toBe(true)
			-- the Server Status row: its words' boxes in the labels' font (Version: TextSize 22.9, digits as 0s, + 2)
			for _, case in { { "FinalV5", LG }, { "FinalV4", Enum.Font.MontserratBold } } do
				local r = rig(case[1])
				if r == nil or r.Hud == nil then
					t.fail("no " .. case[1] .. " binder")
					return
				end
				step(r, 0.3)
				local item = r.Hud:Inspect().ServerStatus.Items.Version
				local words = string.gsub(item.Text, "%d", "0")
				local want = TextService:GetTextSize(words, 22.9, case[2], Vector2.new(4096, 4096)).X + 2
				t.expect(item.Box.W).toBeCloseTo(want, 1e-3)
				done(r)
			end
		end)

		t.it("a Showcase gun row (CardLook = \"Showcase\") keeps the weapon name for the Cards binder; FinalV4's is GameplayHUDNew's", function()
			local r = rig("FinalV5", nil, function(root: any)
				root.GunSlots:SetAttribute("CardLook", "Showcase")
			end)
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			t.expect(r.Hud:Inspect().NameToCards).toBe(true)
			done(r)
			local r4 = rig("FinalV4")
			if r4 == nil or r4.Hud == nil then
				t.fail("no FinalV4 template / binder")
				return
			end
			t.expect(r4.Hud:Inspect().NameToCards).toBe(false)
			done(r4)
		end)

		t.it("Reset starts the Slant bar over: no chunk, the next HP read as it is", function()
			local r = rig("FinalV5")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV5 template / binder")
				return
			end
			step(r, 0.5)
			r.Store:ApplyAttribute(1, ATTR.HP, 120)
			step(r, 1 / 60)
			t.expect(r.Root.HealthBar.LastHit.Visible).toBe(true)
			r.Hud:Reset()
			r.Store:ApplyAttribute(1, ATTR.HP, 90)
			step(r, 1 / 60)
			t.expect(r.Root.HealthBar.LastHit.Visible).toBe(false)
			t.expect(r.Hud:Inspect().Hp.Shown).toBeCloseTo(0.45, 1e-6)
			done(r)
		end)

		t.it("FinalV4 binds as before: the pill bar and its trail, no Slant bar or pill, the key hints, plain ability keys, no D1 hold", function()
			local r = rig("FinalV4", "Duel")
			if r == nil or r.Hud == nil then
				t.fail("no FinalV4 template / binder")
				return
			end
			step(r, 0.5)
			local root = r.Root
			local i = r.Hud:Inspect()
			t.expect(i.Hp.Look).toBeNil()
			t.expect(i.Hp.Native).toBe(true)
			t.expect(root.Player.Visible).toBe(true)
			t.expect(root:FindFirstChild("HealthBar")).toBeNil()
			t.expect(root:FindFirstChild("QuickPill")).toBeNil()
			t.expect(i.Pill).toBeNil()
			t.expect(i.NameToCards).toBe(false)
			t.expect(i.RelandHold).toBe(false)
			t.expect(i.Trythis.KeysHidden).toBe(false)
			t.expect(root.KeyBar.SettingsBtn.Visible).toBe(true)
			t.expect(root.Abilities.AbilityX.Key.BackgroundTransparency).toBe(1)
			t.expect(root.Abilities.AbilityX.Key:GetAttribute("Badge")).toBeNil()
			-- a hit: the pill bar's pale trail holds (the live look)
			r.Store:ApplyAttribute(1, ATTR.HP, 120)
			step(r, 0.1)
			i = r.Hud:Inspect()
			t.expect(i.Hp.Shown).toBeCloseTo(0.6, 1e-6)
			t.expect(i.Hp.Trail).toBeCloseTo(1, 1e-6)
			-- the map rule still moves the pill bar
			step(r, 0.1, nil, true)
			t.expect(root.Player.Visible).toBe(false)
			step(r, 0.1)
			t.expect(root.Player.Visible).toBe(true)
			-- D1 is FinalV5's: a Duel's re-land plays on FinalV4
			r.Motion:Reland(r.T)
			t.expect(r.Motion:Inspect().RelandAt).toBe(r.T)
			done(r)
		end)
	end)
end
