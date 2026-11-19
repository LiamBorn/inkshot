--!strict
-- Hud/HudRedesignAim (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §1 R1 / R3c / R3d / R6
-- and §2; lane A2) — GameplayScreen's aim area and bottom row on a Redesign screen: the live
-- StarterGui.UI.GameplayHUDScreen once it carries Redesign = true, else StarterGui.UI.Drafts.GameplayHUDScreen_Redesign
-- (every test is skipped, with the reason, when there is neither). DETACHED script-free copies (the place is only
-- read; the one drawn check mounts its copy in CoreGui, never in the place), driven with fixed frame.Now values:
-- the reticle's shot / hit / splat kicks and flashes, no RELOADING stamp (2026-10-12), the enemy-ink border's landing, the HP
-- number's flash, the low-health edges, the idle guns with and without Redesign, the gun switch, the grenade's
-- grey-out, the key pills, the scrims under the open map, and the match-start poses (HudMotion).
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD and the redesign draft are gone: the
-- checks run on the live template; the cases that only drew V1 parts (HealthBar's HP number and low-health edges,
-- the weapon plate's idle guns and switch, the Grenade shortcut, the key pills, the V1 match-start poses) went with it.
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the hidden reload bar is no longer made,
-- and the key bar gets no V1 landing (the user: "Drop it"): + 1 case (the mode label still lands; the key bar doesn't).
-- (2026-10-29, old HUD cleanup stage 8b: build/cleanup/strip/stage8b/NOTES.md) the bottom row's V1 parts and the key
-- column's code went: + 2 cases (the low-health edges still show; a template with the V1 bottom row keeps it hidden and
-- the Reload key cap follows the device).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local KeyHints = require(MatchHudFolder.KeyHints) -- (2026-10-29, stage 8b) the Reload key cap's text per device
local HitInk = require(MatchHudFolder.Screens.GameplayScreen.HitInk) -- (2026-10-16, GameplayHUDNew D26) the border's breath
local Store = require(MatchHudFolder.Store)
local WeaponIcon = require(MatchHudFolder.WeaponIcon)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
-- (2026-11-18) FinalV5 is live: this spec keeps testing the FinalV4 template, its parked rollback
-- Drafts.GameplayHUDScreen_FinalV4 (reference/gameplay_ui_build/CHANGES.md; the Hud/FinalV5* specs test FinalV5)
local function v4Hud(folder: Instance): Instance?
	local g = folder:FindFirstChild("GameplayHUDScreen")
	if g ~= nil and g:GetAttribute("Version") == "FinalV5" then
		local drafts = folder:FindFirstChild("Drafts")
		local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV4") else nil
		if parked ~= nil then
			return parked
		end
	end
	return g
end

local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local hudMotionModule = MatchHudFolder:FindFirstChild("HudMotion")
local HudMotion: any = if hudMotionModule ~= nil and hudMotionModule:IsA("ModuleScript") then require(hudMotionModule) :: any else nil

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(238, 42, 70)

-- The redesign template (and where it was found), or nil and why there is none. (2026-10-28, old HUD cleanup) the live
-- one only: the parked V1 HUD and the redesign draft are gone.
local function redesignTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then v4Hud(folder) else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
		return live, "the live GameplayHUDScreen"
	end
	return nil, "no redesign template: the live GameplayHUDScreen has no Redesign = true"
end

local TEMPLATE, WHERE = redesignTemplate()

local function hud(host: Instance): ScreenGui
	return ScreenCloner.CloneScreen(TEMPLATE :: ScreenGui, host)
end

-- 2 v 2: the viewer is id 1 (team 1) with 200 HP, a full tank, InkAK / InkPistol / InkGrenade, slot 1 in hand.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.State, CharacterState.Id.KidGround)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.Ink] = 100,
		[ATTR.MaxInk] = 100,
		[ATTR.ActiveSlot] = 1,
		[ATTR.Ammo] = 30,
		[ATTR.MagSize] = 30,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	return store
end

local function frame(now: number): GameplayScreen.FrameInfo
	return {
		Dt = 1 / 60,
		Now = now,
		ServerNow = Workspace:GetServerTimeNow(),
		Device = "KeyboardMouse",
		Camera = Workspace.CurrentCamera,
	}
end

local function scaleOf(part: Instance, name: string): number
	local scale = part:FindFirstChild(name)
	return if scale ~= nil and scale:IsA("UIScale") then scale.Scale else 1
end

return function(t: TestKit.Context)
	local function test(name: string, body: () -> (), needsMotion: boolean?)
		if TEMPLATE == nil then
			t.skip(name .. " (" .. WHERE .. ")", body)
		elseif needsMotion and HudMotion == nil then
			t.skip(name .. " (no MatchHud.HudMotion module yet)", body)
		else
			t.it(name, body)
		end
	end

	t.describe("GameplayScreen redesign: aim area and bottom row (" .. WHERE .. ")", function()
		t.beforeEach(function()
			UiFx.Configure({ ReducedMotion = false })
		end)
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		test("kicks the reticle on a shot, pops it with a white flash on a hit and a red one on a splat, then rests", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local reticle = (gui:FindFirstChild("Screen") :: any).Crosshair.Reticle :: ImageLabel
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			screen:Step(frame(1))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			local flash = reticle:FindFirstChild("HudFlash") :: ImageLabel
			t.expect(flash ~= nil and flash:IsA("ImageLabel")).toBe(true)
			t.expect(flash.Archivable).toBe(false)
			t.expect(flash.Visible).toBe(false)
			-- a shot: x1.07 at the middle of its 0.09 s, then back
			screen:OnShot(10)
			screen:Step(frame(10.045))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1.07, 1e-3)
			t.expect(flash.Visible).toBe(false)
			screen:Step(frame(10.2))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			-- a hit: x1.16 at 0.08 s with a white flash (half-way faded: 1 - 0.5 x 0.5)
			screen:OnHit(20)
			screen:Step(frame(20.08))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1.16, 1e-3)
			t.expect(flash.Visible).toBe(true)
			t.expect(flash.ImageColor3).toBe(WHITE)
			t.expect(flash.ImageTransparency).toBeCloseTo(0.75, 1e-3)
			screen:Step(frame(20.3))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			t.expect(flash.Visible).toBe(false)
			-- a heavy hit pops more
			local heavy = GameplayScreen.reticleKick(0.08, -math.huge, 0, true, -math.huge)
			t.expect(heavy).toBeCloseTo(1.22, 1e-3)
			-- a splat: x1.26 at 0.15 s, the flash and the reticle red, gone by 0.42 s
			screen:OnSplat(30)
			screen:Step(frame(30.15))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1.26, 1e-3)
			t.expect(flash.Visible).toBe(true)
			t.expect(flash.ImageColor3).toBe(RED)
			local tint = reticle.ImageColor3
			t.expect(tint.G < 0.7 and tint.R > 0.9).toBe(true)
			local view = (screen:Inspect() :: any).RedesignAim
			t.expect(view ~= nil).toBe(true)
			t.expect(view.ReticleScale).toBeCloseTo(1.26, 1e-3)
			screen:Step(frame(30.5))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			t.expect(flash.Visible).toBe(false)
			t.expect(reticle.ImageColor3).toBe(WHITE)
			-- reduced motion: no kick (the flash still shows)
			UiFx.Configure({ ReducedMotion = true })
			screen:OnHit(40)
			screen:Step(frame(40.08))
			t.expect(scaleOf(reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			t.expect(flash.Visible).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-12, user request: "Remove the reloading text") A reload shows no "RELOADING" stamp and no reload bar
		-- under the crosshair any more; the ink gauge beside it shows the refill.
		test("shows no RELOADING text or reload bar while reloading; the ink gauge shows it", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local crosshair = (gui:FindFirstChild("Screen") :: any).Crosshair
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local ammo = crosshair:FindFirstChild("Ammo") :: GuiObject
			t.expect(ammo ~= nil).toBe(true)
			store:ApplyAttribute(1, ATTR.Ammo, 3)
			store:ApplyAttribute(1, ATTR.Reloading, true)
			store:ApplyAttribute(1, ATTR.ReloadEndsAt, Workspace:GetServerTimeNow() + 1.6)
			screen:Step(frame(5))
			screen:Step(frame(5.1))
			t.expect(ammo.Visible).toBe(false)
			t.expect(screen:Inspect().Ammo == "RELOADING").toBe(false)
			-- (2026-10-29, old HUD cleanup stage 8a) the bar (hidden since 2026-10-12) is no longer made
			t.expect(crosshair:FindFirstChild("ReloadBar")).toBeNil()
			local view = (screen:Inspect() :: any).Crosshair
			if view ~= nil then
				t.expect(view.Gauge.Shown).toBe(true)
			end
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-16, user request: GameplayHUDNew PLAN.md §7, D26) while the viewer stays in the ink the border breathes
		-- +-0.6 % (HitInk.breath of frame.Now); EnemyInkBorder InkDrops = false gives back the 2026-10-11 still border.
		test("lands the enemy-ink border from the edges (x1.3 -> x1), breathes while in the ink, and lets it dry out", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local border = (gui:FindFirstChild("Screen") :: any).EnemyInkBorder :: GuiObject
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local home = border.Size
			screen:Step(frame(1))
			t.expect(border.Visible).toBe(false)
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidEnemyInk)
			-- (coordinator, 2026-10-11) the change counts from the frame that just ran (one frame, DT, already in),
			-- so the border shows on the first frame on enemy ink (HudPolish's border test needs that)
			local DT = 1 / 60
			screen:Step(frame(2)) -- it starts: x1.3, one frame in
			local startScale, startAlpha = GameplayScreen.enemyBorderPose(0, true, 1.3, 0)
			t.expect(startScale).toBeCloseTo(1.3, 1e-9)
			t.expect(startAlpha).toBe(0)
			local firstScale = GameplayScreen.enemyBorderPose(DT, true, 1.3, 0)
			local start = (screen:Inspect() :: any).RedesignAim.Border
			t.expect(start.In).toBe(true)
			t.expect(start.Scale).toBeCloseTo(firstScale, 1e-9)
			t.expect(border.Visible).toBe(true)
			screen:Step(frame(2.05))
			local scale = GameplayScreen.enemyBorderPose(0.05 + DT, true, 1.3, 0) * HitInk.breath(2.05)
			t.expect(border.Visible).toBe(true)
			t.expect(border.Size.X.Scale).toBeCloseTo(home.X.Scale * scale, 1e-5)
			t.expect(border.Size.Y.Scale).toBeCloseTo(home.Y.Scale * scale, 1e-5)
			-- landed (0.16 plan s at the kit's speed): home (x the breath), faded in, in the enemy's ink
			local landedAt = 2 + 0.16 * InkSplat.TimeScale
			screen:Step(frame(landedAt))
			t.expect(border.Size.X.Scale).toBeCloseTo(home.X.Scale * HitInk.breath(landedAt), 1e-6)
			t.expect(border.Size.Y.Scale).toBeCloseTo(home.Y.Scale * HitInk.breath(landedAt), 1e-6)
			for _, image in border:GetDescendants() do
				if image:IsA("ImageLabel") then
					t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-3)
					if image:GetAttribute("NoTint") ~= true then
						t.expect(image.ImageColor3).toBe(MAGENTA)
					end
				end
			end
			-- then it only breathes, within +-0.6 % of home
			for _, now in { 3, 3.37, 4.11, 5.5 } do
				screen:Step(frame(now))
				t.expect(border.Size.X.Scale).toBeCloseTo(home.X.Scale * HitInk.breath(now), 1e-6)
				t.expect(math.abs(border.Size.X.Scale / home.X.Scale - 1) <= HitInk.Breath + 1e-9).toBe(true)
			end
			-- InkDrops = false: the 2026-10-11 border, still at home
			border:SetAttribute("InkDrops", false)
			for _, now in { 5.6, 5.9 } do
				screen:Step(frame(now))
				t.expect(border.Size).toBe(home)
			end
			border:SetAttribute("InkDrops", nil)
			-- leaving: fades out in 0.6 s while it grows to x1.05
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidGround)
			screen:Step(frame(6))
			screen:Step(frame(6.3))
			local view = (screen:Inspect() :: any).RedesignAim
			local outScale, outAlpha = GameplayScreen.enemyBorderPose(0.3 + DT, false, 1, 1)
			t.expect(view.Border.Alpha).toBeCloseTo(outAlpha, 1e-3)
			t.expect(math.abs(outAlpha - 0.5) < 0.05).toBe(true) -- about half way out after 0.3 s
			t.expect(border.Size.X.Scale).toBeCloseTo(home.X.Scale * outScale, 1e-5)
			screen:Step(frame(6.7))
			t.expect(border.Visible).toBe(false)
			screen:Destroy()
			host:Destroy()
		end)

		test("hides the scrims under the open stage map", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local overlays = gui:FindFirstChild("Overlays")
			local top = if overlays ~= nil then overlays:FindFirstChild("TopScrim") :: GuiObject else nil
			local bottom = if overlays ~= nil then overlays:FindFirstChild("BottomScrim") :: GuiObject else nil
			if top == nil or bottom == nil then
				t.fail("the template has no Overlays.TopScrim / BottomScrim")
				host:Destroy()
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			screen:Step(frame(1))
			t.expect(top.Visible and bottom.Visible).toBe(true)
			screen:SetMapOpen(true)
			t.expect(top.Visible or bottom.Visible).toBe(false)
			screen:SetMapOpen(false)
			t.expect(top.Visible and bottom.Visible).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-29, old HUD cleanup stage 8a; the user's pick: "Drop it") MatchHud's presence timeline (HudMotion) still lands
		-- the mode label at match start ("Mode", on its own "HudMotion" UIScale; never on touch: MobileController measures the
		-- label), but Screen.KeyBar gets no V1 landing any more (a "HudMotion" pose UIScale on the bar: x0.001 until 0.86 s, then
		-- x0.15 -> x1.04 -> x1 with a turn; again 0.22 s into a respawn). GameplayHUDNew.Trythis moves the key hints.
		test("(2026-10-29) a match start lands the mode label; the key bar gets no V1 landing, at match start or on a respawn", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local root = gui:FindFirstChild("Screen") :: Instance
			local keyBar = root:FindFirstChild("KeyBar") :: GuiObject?
			local mode = root:FindFirstChild("ModeLabel") :: GuiObject?
			if keyBar == nil or mode == nil then
				t.fail("the template has no Screen.KeyBar / Screen.ModeLabel")
				host:Destroy()
				return
			end
			local barRotation, modeRotation = keyBar.Rotation, mode.Rotation
			local motion = HudMotion.new({
				Reduced = function(): boolean
					return false
				end,
			})
			local screen = GameplayScreen.new({ Gui = gui, Store = world(), Motion = motion })
			motion:Intro(10)
			for _, now in { 10.2, 10.5, 10.9, 11.3, 11.9, 13 } do
				screen:Step(frame(now))
				t.expect(keyBar:FindFirstChild("HudMotion")).toBeNil()
				t.expect(keyBar.Rotation).toBe(barRotation)
				if now < 11 then
					t.expect(scaleOf(mode, "HudMotion")).toBeCloseTo(motion:Pose("Mode", now).Scale, 1e-5)
				end
			end
			t.expect(scaleOf(mode, "HudMotion")).toBe(1) -- back at rest
			t.expect(mode.Rotation).toBe(modeRotation)
			motion:Reland(20)
			for _, now in { 20.1, 20.3, 20.6, 21.5 } do
				screen:Step(frame(now))
				t.expect(keyBar:FindFirstChild("HudMotion")).toBeNil()
				t.expect(keyBar.Rotation).toBe(barRotation)
			end
			screen:Destroy()
			host:Destroy()
		end, true)

		-- (2026-10-29, old HUD cleanup stage 8b) the HealthBar's own motion went (its landing, the HP number's flash and pulse,
		-- the heal shine, the pour); Overlays.LowHealthEdge (R6) is still GameplayScreen's: at 30 % health or less its bands
		-- show, deeper as health drops; hidden at full health, once healed and while splatted
		test("(2026-10-29) the low-health edges show at 30 % health or less, deeper as it drops, and hide when healed or splatted", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local overlays = gui:FindFirstChild("Overlays")
			local edge = if overlays ~= nil then overlays:FindFirstChild("LowHealthEdge") :: GuiObject? else nil
			if edge == nil then
				t.fail("the template has no Overlays.LowHealthEdge")
				host:Destroy()
				return
			end
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			t.expect(edge.Visible).toBe(false) -- 200 / 200
			store:ApplyAttribute(1, ATTR.HP, 50) -- 25 %
			screen:Step(frame(2))
			t.expect(edge.Visible).toBe(true)
			local alpha = GameplayScreen.lowHealthAlpha(0.25, 2, false)
			local view = (screen:Inspect() :: any).RedesignAim.LowHealthEdge
			t.expect(view.Shown).toBe(true)
			t.expect(view.Alpha).toBeCloseTo(alpha, 1e-6)
			local bands = 0
			for _, band in edge:GetChildren() do
				if band:IsA("GuiObject") then
					bands += 1
					t.expect(band.BackgroundTransparency).toBeCloseTo(GameplayScreen.edgeTransparency(alpha), 1e-6)
				end
			end
			t.expect(bands > 0).toBe(true)
			-- deeper at 10 % (the same instant: the same pulse)
			store:ApplyAttribute(1, ATTR.HP, 20)
			screen:Step(frame(2))
			t.expect((screen:Inspect() :: any).RedesignAim.LowHealthEdge.Alpha > alpha).toBe(true)
			-- healed: hidden
			store:ApplyAttribute(1, ATTR.HP, 200)
			screen:Step(frame(3))
			t.expect(edge.Visible).toBe(false)
			-- splatted at low health: hidden
			store:ApplyAttribute(1, ATTR.HP, 50)
			store:ApplyAttribute(1, ATTR.Alive, false)
			screen:Step(frame(4))
			t.expect(edge.Visible).toBe(false)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-29, old HUD cleanup stage 8b) the bottom row's V1 parts (only the deleted templates had them) are no longer
		-- drawn: a template that still has them binds without an error and keeps them hidden (RETIRED_PARTS) through a map
		-- cycle and a touch round trip. The live template's Actions row stays hidden behind its KeyBar, and its Reload key cap
		-- still gets the device's key (InkWarning copies that cap for RELOAD)
		test("(2026-10-29) a template with the V1 bottom row binds safely: its parts stay hidden; the Reload hint's key follows the device", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local root = gui:FindFirstChild("Screen") :: Instance
			local old = { "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak" }
			for _, name in old do
				t.expect(root:FindFirstChild(name)).toBeNil() -- the live template has none of them
				local part = Instance.new("Frame")
				part.Name = name
				part.BackgroundTransparency = 1
				part.Visible = true
				part.Parent = root
			end
			-- a few of their insides, as the old templates had them: a weapon slot button, the bar's fill, a key row
			local slot = Instance.new("TextButton")
			slot.Name = "Item1Btn"
			slot.Parent = root:FindFirstChild("Loadout")
			local fill = Instance.new("Frame")
			fill.Name = "Fill"
			fill.Parent = root:FindFirstChild("HealthBar")
			local row = Instance.new("Frame")
			row.Name = "LobbyKey"
			row.Parent = root:FindFirstChild("Controls")
			local actions = root:FindFirstChild("Actions") :: GuiObject
			local keyBar = root:FindFirstChild("KeyBar") :: GuiObject
			local key = (root :: any).Actions.ReloadKey.Keycap.Key :: TextLabel
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			local function shown(): string
				local list = {}
				for _, name in old do
					if (root:FindFirstChild(name) :: GuiObject).Visible then
						table.insert(list, name)
					end
				end
				return table.concat(list, ", ")
			end
			local function step(now: number, device: string)
				screen:Step({ Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = device :: any, Camera = Workspace.CurrentCamera })
			end
			step(1, "KeyboardMouse")
			t.expect(shown()).toBe("")
			t.expect(actions.Visible).toBe(false)
			t.expect(keyBar.Visible).toBe(true)
			t.expect(key.Text).toBe(KeyHints.text("Reload", "KeyboardMouse"))
			screen:SetMapOpen(true)
			step(2, "KeyboardMouse")
			t.expect(keyBar.Visible).toBe(false)
			screen:SetMapOpen(false)
			step(3, "KeyboardMouse")
			t.expect(shown()).toBe("")
			t.expect(keyBar.Visible).toBe(true)
			step(4, "Touch")
			t.expect(shown()).toBe("")
			t.expect(actions.Visible or keyBar.Visible).toBe(false)
			step(5, "Gamepad")
			t.expect(shown()).toBe("")
			t.expect(actions.Visible).toBe(false)
			t.expect(key.Text).toBe(KeyHints.text("Reload", "Gamepad"))
			-- the view has no V1 bottom-row fields any more
			local view = screen:Inspect() :: any
			t.expect(view.Hp == nil and view.Items == nil and view.Panel == nil and view.Lobby == nil and view.Hints == nil).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)
	end)
end
