--!strict
-- Hud/HudRedesignAim (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §1 R1 / R3c / R3d / R6
-- and §2; lane A2) — GameplayScreen's aim area and bottom row on a Redesign screen: the live
-- StarterGui.UI.GameplayHUDScreen once it carries Redesign = true, else StarterGui.UI.Drafts.GameplayHUDScreen_Redesign
-- (every test is skipped, with the reason, when there is neither). DETACHED script-free copies (the place is only
-- read; the one drawn check mounts its copy in CoreGui, never in the place), driven with fixed frame.Now values:
-- the reticle's shot / hit / splat kicks and flashes, no RELOADING stamp (2026-10-12), the enemy-ink border's landing, the HP
-- number's flash, the low-health edges, the idle guns with and without Redesign, the gun switch, the grenade's
-- grey-out, the key pills, the scrims under the open map, and the match-start poses (HudMotion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local HitInk = require(MatchHudFolder.Screens.GameplayScreen.HitInk) -- (2026-10-16, GameplayHUDNew D26) the border's breath
local Store = require(MatchHudFolder.Store)
local WeaponIcon = require(MatchHudFolder.WeaponIcon)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local hudMotionModule = MatchHudFolder:FindFirstChild("HudMotion")
local HudMotion: any = if hudMotionModule ~= nil and hudMotionModule:IsA("ModuleScript") then require(hudMotionModule) :: any else nil

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(238, 42, 70)
local YELLOW = Color3.fromRGB(255, 226, 64)
local GREY = Color3.fromRGB(190, 186, 204)
local LOW_TINT = Color3.fromRGB(255, 150, 160)
local CORE_GUI = "CoreGui" -- the drawn check's host (Edit mode: never the place)

-- The redesign template (and where it was found), or nil and why there is none.
local function redesignTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
		return live, "the live GameplayHUDScreen"
	end
	local holders: { Instance } = {}
	if folder ~= nil then
		local drafts = folder:FindFirstChild("Drafts")
		if drafts ~= nil then
			table.insert(holders, drafts)
		end
	end
	local ui = StarterGui:FindFirstChild("UI")
	local uiDrafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	if uiDrafts ~= nil then
		table.insert(holders, uiDrafts)
	end
	for _, holder in holders do
		local draft = holder:FindFirstChild("GameplayHUDScreen_Redesign")
		if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Redesign") == true then
			return draft, "Drafts.GameplayHUDScreen_Redesign"
		end
	end
	return nil, "no redesign template: neither GameplayHUDScreen with Redesign = true nor Drafts.GameplayHUDScreen_Redesign"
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
			local bar = crosshair:FindFirstChild("ReloadBar") :: GuiObject?
			if bar ~= nil then
				t.expect(bar.Visible).toBe(false)
			end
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

		test("flashes the HP number red and pops it x1.12 on a hit, then gives it back its look", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local value = (gui:FindFirstChild("Screen") :: any).HealthBar.Value :: GuiObject -- made by GameplayScreen.new
			local digits = (value :: any).Text :: TextLabel
			screen:Step(frame(1))
			t.expect(digits.TextColor3).toBe(WHITE)
			t.expect(digits.TextTransparency).toBeCloseTo(GameplayScreen.HealthTextTransparency, 1e-6)
			store:ApplyAttribute(1, ATTR.HP, 150)
			screen:Step(frame(2)) -- the hit
			t.expect(digits.TextColor3).toBe(RED)
			t.expect(scaleOf(value, "HudMotion")).toBeCloseTo(1.12, 1e-6)
			t.expect(digits.TextTransparency).toBe(0) -- opaque while it flashes
			screen:Step(frame(2.15))
			local color = digits.TextColor3
			local half = RED:Lerp(WHITE, 0.5)
			t.expect(math.abs(color.R - half.R) + math.abs(color.G - half.G) + math.abs(color.B - half.B) < 0.01).toBe(true)
			t.expect(scaleOf(value, "HudMotion")).toBeCloseTo(1.06, 1e-3)
			screen:Step(frame(2.4))
			t.expect(digits.TextColor3).toBe(WHITE)
			t.expect(scaleOf(value, "HudMotion")).toBe(1)
			t.expect(digits.TextTransparency).toBeCloseTo(GameplayScreen.HealthTextTransparency, 1e-6)
			t.expect(screen:Inspect().Hp).toBe("150")
			-- a heal of 10 % or more: one shine along the fill
			local shine = (gui:FindFirstChild("Screen") :: any).HealthBar.Fill:FindFirstChild("HudShine") :: GuiObject
			t.expect(shine ~= nil).toBe(true)
			store:ApplyAttribute(1, ATTR.HP, 160)
			screen:Step(frame(3))
			t.expect(shine.Visible).toBe(false) -- +5 %
			store:ApplyAttribute(1, ATTR.HP, 172)
			screen:Step(frame(3.2)) -- +11 % in one heal
			screen:Step(frame(3.4))
			t.expect(shine.Visible).toBe(true)
			screen:Step(frame(4))
			t.expect(shine.Visible).toBe(false)
			screen:Destroy()
			host:Destroy()
		end)

		test("shows the low-health edges at 25 % (pulsing, deeper as it drops) and hides them at 60 % and when splatted", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local overlays = gui:FindFirstChild("Overlays")
			local edge = if overlays ~= nil then overlays:FindFirstChild("LowHealthEdge") :: GuiObject else nil
			if edge == nil then
				t.fail("the template has no Overlays.LowHealthEdge")
				host:Destroy()
				return
			end
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local value = (gui:FindFirstChild("Screen") :: any).HealthBar.Value :: GuiObject
			local digits = (value :: any).Text :: TextLabel
			screen:Step(frame(1))
			t.expect(edge.Visible).toBe(false)
			store:ApplyAttribute(1, ATTR.HP, 50) -- 25 %
			local pulse = 2 * math.pi / 7.5 -- sin(7.5 t) = 0 at whole multiples: the pulse's middle
			screen:Step(frame(2 * pulse))
			screen:Step(frame(4 * pulse)) -- past the hit's flash
			t.expect(edge.Visible).toBe(true)
			-- alpha = (0.32 + 0.22 x (0.3 - 0.25) / 0.3) x (0.75 + 0.25 x 0.5); band = 1 - alpha / 0.55
			local alpha = (0.32 + 0.22 * (0.05 / 0.3)) * 0.875
			t.expect(GameplayScreen.lowHealthAlpha(0.25, 4 * pulse)).toBeCloseTo(alpha, 1e-6)
			local bands = 0
			for _, band in edge:GetChildren() do
				if band:IsA("GuiObject") then
					bands += 1
					t.expect(band.BackgroundTransparency).toBeCloseTo(1 - alpha / 0.55, 1e-3)
				end
			end
			t.expect(bands).toBe(4)
			-- deeper at 10 %
			t.expect(GameplayScreen.lowHealthAlpha(0.1, 4 * pulse) > alpha).toBe(true)
			-- the HP number pulses (x1.03 at the pulse's middle), half-way to pink-red, opaque
			t.expect(scaleOf(value, "HudMotion")).toBeCloseTo(1.03, 1e-3)
			local tint = WHITE:Lerp(LOW_TINT, 0.5)
			local color = digits.TextColor3
			t.expect(math.abs(color.R - tint.R) + math.abs(color.G - tint.G) + math.abs(color.B - tint.B) < 0.01).toBe(true)
			t.expect(digits.TextTransparency).toBe(0)
			-- 60 %: gone
			store:ApplyAttribute(1, ATTR.HP, 120)
			screen:Step(frame(6 * pulse))
			t.expect(edge.Visible).toBe(false)
			-- splatted at low health: gone too
			store:ApplyAttribute(1, ATTR.HP, 40)
			screen:Step(frame(8 * pulse))
			t.expect(edge.Visible).toBe(true)
			store:ApplyAttribute(1, ATTR.Alive, false)
			screen:Step(frame(10 * pulse))
			t.expect(edge.Visible).toBe(false)
			screen:Destroy()
			host:Destroy()
		end)

		test("draws the guns not in hand white at 62 % over a darker shadow (grey at 35 % without Redesign)", function()
			local checked = 0
			for _, redesign in { true, false } do
				local host = Instance.new("Folder")
				local gui = hud(host)
				gui:SetAttribute("Redesign", redesign)
				local panel = (gui:FindFirstChild("Screen") :: any).WeaponPanel
				local screen = GameplayScreen.new({ Gui = gui, Store = world() })
				screen:Step(frame(1))
				t.expect((screen:Inspect() :: any).RedesignAim ~= nil).toBe(redesign)
				for index, weaponId in { "InkAK", "InkPistol", "InkGrenade" } do
					if not WeaponIcon.HasModel(weaponId) then
						continue
					end
					local gun = panel["Slot" .. index].Gun
					local view = gun:FindFirstChild("WeaponView") :: ViewportFrame
					local shadow = gun:FindFirstChild("WeaponShadow") :: ViewportFrame
					t.expect(view ~= nil and shadow ~= nil).toBe(true)
					checked += 1
					if index == 1 then
						t.expect(view.ImageColor3).toBe(WHITE)
						t.expect(view.ImageTransparency).toBe(0)
					elseif redesign then
						t.expect(view.ImageColor3).toBe(WHITE)
						t.expect(view.ImageTransparency).toBeCloseTo(0.38, 1e-6)
						t.expect(shadow.ImageTransparency).toBeCloseTo(0.5, 1e-6)
					else
						t.expect(view.ImageColor3).toBe(Color3.fromRGB(150, 150, 162))
						t.expect(view.ImageTransparency).toBeCloseTo(0.35, 1e-6)
						t.expect(shadow.ImageTransparency > 0.75).toBe(true)
					end
				end
				screen:Destroy()
				host:Destroy()
			end
			if checked == 0 then
				t.fail("no weapon models (ReplicatedStorage.WeaponModels) to draw")
			end
		end)

		test("on a gun switch: one shine across the plate, the name stamps from x1.3, the slot's key flashes yellow", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local panel = (gui:FindFirstChild("Screen") :: any).WeaponPanel
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local pop = panel.Highlight.GunName:FindFirstChild("PanelPop") :: UIScale
			local plateShine = panel.Highlight.Plate:FindFirstChild("HudShine") :: GuiObject
			local key = panel.Slot2.Key.Text :: TextLabel
			t.expect(pop.Scale).toBe(1)
			t.expect(plateShine ~= nil).toBe(true)
			t.expect(plateShine.Visible).toBe(false)
			store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
			screen:Step(frame(2))
			t.expect(pop.Scale).toBeCloseTo(1.3, 0.01)
			t.expect(key.TextColor3).toBe(YELLOW)
			screen:Step(frame(2.25)) -- the shine starts 0.05 s in and sweeps for 0.45 s
			t.expect(plateShine.Visible).toBe(true)
			t.expect((screen:Inspect() :: any).RedesignAim.PlateShine).toBe(true)
			local stamp = pop.Scale
			t.expect(stamp ~= 1).toBe(true)
			if HudMotion ~= nil then
				t.expect(stamp).toBeCloseTo(HudMotion.stamp(0.25, 1.3), 1e-6)
			end
			t.expect(key.TextColor3 ~= YELLOW and key.TextColor3 ~= WHITE).toBe(true)
			screen:Step(frame(2.6))
			t.expect(plateShine.Visible).toBe(false) -- once
			t.expect(key.TextColor3).toBe(WHITE)
			screen:Step(frame(2.8))
			t.expect(pop.Scale).toBe(1)
			t.expect((panel.Slot1.Key.Text :: TextLabel).TextColor3).toBe(WHITE)
			screen:Destroy()
			host:Destroy()
		end)

		test("greys Grenade out while the ink can't pay for a grenade and pops it back when it can", function()
			t.expect(GameplayScreen.grenadeAffordable(49.9, 50)).toBe(false)
			t.expect(GameplayScreen.grenadeAffordable(50, 50)).toBe(true)
			local host = Instance.new("Folder")
			local gui = hud(host)
			local key = (gui:FindFirstChild("Screen") :: any).KeyBar.GrenadeShortcut.GrenadeKey :: GuiObject
			local text = (key :: any).Label.Text :: TextLabel
			local cap = (key :: any).Keycap :: GuiObject
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			t.expect(text.TextColor3).toBe(WHITE)
			t.expect(cap.BackgroundTransparency).toBe(0)
			store:ApplyAttribute(1, ATTR.Ink, 30) -- under InkCost 50
			screen:Step(frame(2))
			screen:Step(frame(2.125)) -- half-way: 0.71 shown
			t.expect(cap.BackgroundTransparency).toBeCloseTo(0.29, 1e-3)
			screen:Step(frame(2.3))
			t.expect(text.TextColor3).toBe(GREY)
			t.expect(text.TextTransparency).toBeCloseTo(0.58, 1e-3)
			t.expect(cap.BackgroundTransparency).toBeCloseTo(0.58, 1e-3)
			t.expect(scaleOf(key, "HudMotion")).toBe(1) -- no notice, no motion
			-- affordable again: back in 0.25 s with a punch (x1.14 at 0.06 plan s)
			store:ApplyAttribute(1, ATTR.Ink, 60)
			screen:Step(frame(3))
			screen:Step(frame(3.24))
			t.expect(scaleOf(key, "HudMotion")).toBeCloseTo(1.14, 1e-3)
			t.expect(cap.BackgroundTransparency).toBeCloseTo(1 - (0.42 + 0.58 * 0.96), 1e-3)
			screen:Step(frame(4))
			t.expect(text.TextColor3).toBe(WHITE)
			t.expect(cap.BackgroundTransparency).toBe(0)
			t.expect(scaleOf(key, "HudMotion")).toBe(1)
			-- a throw punches it x1.12
			screen:OnGrenade(5)
			screen:Step(frame(5.24))
			t.expect(scaleOf(key, "HudMotion")).toBeCloseTo(1.12, 1e-3)
			screen:Destroy()
			host:Destroy()
		end)

		test("keeps each key pill over its label: a longer Lobby label widens it to the left, its right end stays", function()
			-- the rule (row widths): the authored pill, or 14 px left of the text when the text needs it
			t.expect(GameplayScreen.pillLeft(0.3, 14 / 168, -0.17)).toBe(-0.17)
			t.expect(GameplayScreen.pillLeft(-0.12, 0.1, -0.17)).toBeCloseTo(-0.22, 1e-9)
			t.expect(GameplayScreen.pillLeft(nil, 0.1, -0.17)).toBe(-0.17)
			-- drawn: a copy in CoreGui (Edit mode; never in the place), measured where Studio lays it out
			local okCore, core = pcall(function(): Instance
				return game:GetService(CORE_GUI)
			end)
			if not okCore then
				return
			end
			local gui = ScreenCloner.CloneScreen(TEMPLATE :: ScreenGui)
			gui.Name = "HudRedesignAimSpec"
			gui.Archivable = false
			gui.Enabled = true
			if not pcall(function()
				gui.Parent = core
			end) then
				gui:Destroy()
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world(), Lobby = function() end })
			screen:Step(frame(1))
			task.wait()
			screen:Step(frame(2))
			task.wait()
			local row = (gui:FindFirstChild("Screen") :: any).Controls.LobbyKey :: GuiObject
			local pill = row:FindFirstChild("Pill") :: GuiObject
			local label = (row :: any).Label.Text :: TextLabel
			if pill == nil or label.TextBounds.X <= 0 or not row.Visible then
				-- (2026-10-11, user) the key column went back to its pre-redesign look: no pills to fit (the pill version
				-- is kept in Drafts.HudRedesignBackups.Controls_Pills); also not laid out (Studio isn't drawing) or no
				-- Lobby row on this device: nothing to measure
				screen:Destroy()
				gui:Destroy()
				return
			end
			local size = gui.AbsoluteSize
			local px = math.min(size.X / 1920, size.Y / 1080)
			local left0, width0 = pill.AbsolutePosition.X, pill.AbsoluteSize.X
			local right0 = left0 + width0
			screen:SetLobby("Leaving the match now...", "Busy")
			task.wait()
			screen:Step(frame(3))
			task.wait()
			local textLeft = label.AbsolutePosition.X + label.AbsoluteSize.X - label.TextBounds.X
			t.expect(pill.AbsoluteSize.X > width0 + 1).toBe(true)
			t.expect(pill.AbsolutePosition.X).toBeCloseTo(textLeft - 14 * px, 1.5)
			t.expect(pill.AbsolutePosition.X + pill.AbsoluteSize.X).toBeCloseTo(right0, 1)
			-- the inner outline keeps its inset
			local outline = pill:FindFirstChild("Outline") :: GuiObject
			if outline ~= nil then
				t.expect(pill.AbsoluteSize.X - outline.AbsoluteSize.X).toBeCloseTo(4 * px, 1)
			end
			-- back to "Lobby": the authored pill
			screen:SetLobby("Lobby", "Idle")
			task.wait()
			screen:Step(frame(4))
			task.wait()
			t.expect(pill.AbsolutePosition.X).toBeCloseTo(left0, 0.5)
			t.expect(pill.AbsoluteSize.X).toBeCloseTo(width0, 0.5)
			-- every shown row's pill covers its text (Settings, Inspect)
			for _, name in { "SettingsKey", "InspectKey" } do
				local other = (gui:FindFirstChild("Screen") :: any).Controls:FindFirstChild(name) :: GuiObject?
				local otherPill = if other ~= nil then other:FindFirstChild("Pill") :: GuiObject? else nil
				if other ~= nil and otherPill ~= nil and other.Visible then
					local otherLabel = (other :: any).Label.Text :: TextLabel
					local otherLeft = otherLabel.AbsolutePosition.X + otherLabel.AbsoluteSize.X - otherLabel.TextBounds.X
					t.expect(otherLeft - otherPill.AbsolutePosition.X >= 14 * px - 1).toBe(true)
				end
			end
			screen:Destroy()
			gui:Destroy()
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

		test("lands its parts at match start: the health bar pours in counting up, the gun list slides in, the reticle last", function()
			local host = Instance.new("Folder")
			local gui = hud(host)
			local root = gui:FindFirstChild("Screen") :: any
			local motion = HudMotion.new({
				Reduced = function(): boolean
					return false
				end,
			})
			local screen = GameplayScreen.new({ Gui = gui, Store = world(), Motion = motion } :: any)
			screen:Step(frame(1))
			local health, fill, panel = root.HealthBar :: GuiObject, root.HealthBar.Fill :: GuiObject, root.WeaponPanel :: GuiObject
			local home = panel.Position
			t.expect(fill.Size.X.Scale).toBeCloseTo(1, 1e-6)
			motion:Intro(10)
			-- before their turns: the health bar and the reticle wait at x0.001, the bar empty, the gauge hidden
			screen:Step(frame(10.3))
			t.expect(scaleOf(health, "HudMotion")).toBeCloseTo(0.001, 1e-6)
			t.expect(scaleOf(root.Crosshair.Reticle, "HudBloom")).toBeCloseTo(0.001, 1e-6)
			t.expect(fill.Size.X.Scale).toBeCloseTo(0, 1e-6)
			t.expect(root.Crosshair.InkTank.Visible).toBe(false)
			-- the health bar has landed; its fill pours, the number counts up with it
			local now = 10 + 0.56 + 0.25 + 0.35
			screen:Step(frame(now))
			local pour = motion:Pour("Health", now)
			t.expect(pour > 0 and pour < 1).toBe(true)
			t.expect(scaleOf(health, "HudMotion")).toBeCloseTo(motion:Pose("Health", now).Scale, 1e-6)
			t.expect(fill.Size.X.Scale).toBeCloseTo(pour, 1e-6)
			t.expect(screen:Inspect().Hp).toBe(tostring(math.ceil(200 * pour)))
			-- the gun list slides in from the right (design px x the screen's px per design px: 1 while not laid out)
			local slideAt = 10 + 0.7 + 0.2
			screen:Step(frame(slideAt))
			local slide = motion:Slide("Weapons", slideAt)
			t.expect(slide > 0).toBe(true)
			local size = gui.AbsoluteSize
			local px = if size.X > 0 and size.Y > 0 then math.min(size.X / 1920, size.Y / 1080) else 1
			t.expect(panel.Position.X.Offset).toBe(math.round(slide * px)) -- UDim offsets are whole px
			t.expect(panel.Position.X.Scale).toBe(home.X.Scale)
			t.expect(scaleOf(panel, "HudMotion")).toBeCloseTo(motion:Pose("Weapons", slideAt).Scale, 1e-6)
			-- the key rows land top to bottom; the map card shines 0.5 s into its landing
			local mapShineAt = 10 + 0.96 + 0.5 + 0.2
			screen:Step(frame(mapShineAt))
			t.expect((screen:Inspect() :: any).RedesignAim.MapShine).toBe(true)
			-- all in: at rest
			screen:Step(frame(10 + HudMotion.IntroLength + 0.1))
			t.expect(scaleOf(health, "HudMotion")).toBe(1)
			t.expect(fill.Size.X.Scale).toBeCloseTo(1, 1e-6)
			t.expect(panel.Position).toBe(home)
			t.expect(scaleOf(panel, "HudMotion")).toBe(1)
			t.expect(scaleOf(root.Crosshair.Reticle, "HudBloom")).toBeCloseTo(1, 1e-6)
			t.expect(scaleOf(root.Minimap, "HudMotion")).toBe(1)
			t.expect(screen:Inspect().Hp).toBe("200")
			for _, name in (screen:Inspect() :: any).RedesignAim.Keys do
				t.expect(scaleOf(root.Controls[name], "HudMotion")).toBe(1)
			end
			screen:Destroy()
			host:Destroy()
		end, true)
	end)
end
