--!strict
-- Hud/SplattedScreenV2 — the InkShot death screen (2026-10-17; plan reference/deathscreen_inkshot/PLAN.md, record
-- reference/deathscreen_inkshot/build/CHANGES.md): Figma "Splatoon UI" › InkShot › DeathScreen (1025:583) bound by
-- MatchHud/Screens/SplattedScreenV2 through the SplattedScreen dispatcher, on DETACHED script-free copies driven with
-- a fixed clock (as Hud/SplattedScreen does for V1).
-- Checked: the dispatcher's choice; the template contract; the kept motion (the ink hit, the border slam, the drips,
-- the card landing part by part); the corner number (to the ready time in white, then the automatic spawn in lime,
-- never "GO"); SPAWN (grey while waiting, lime once ready, the key cap, the shine, one request per press, SPAWNING...);
-- the weapon line and the gun picture for every kind of splat; the killer's live HP bar (fill, drain, low, the X);
-- Update keeping the gun; the instant hide; clean-up. The template is the live StarterGui.UI.SplattedScreen once it
-- carries Layout = "InkShot", else the draft StarterGui.UI.Drafts.SplattedScreen_InkShot.
-- (2026-10-18) SPAWN is the lobby's button (SpawnButton.Blob, Jelly mode): grey until ready, then lime; it breathes and
-- shines; hovered it grows, turns yellow and drips; a press squishes it. The Figma face, parked as
-- Drafts.SplattedScreen_InkShotFigmaSpawn, still binds (Face mode): one test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UIController = Controllers.UIController
local Screens = UIController.MatchHud.Screens
local Dispatcher = require(Screens.SplattedScreen)
local V2 = require(Screens.SplattedScreenV2)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local RULES = PlayerConfig.Respawn.RespawnNow
local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local WHITE = Color3.new(1, 1, 1)
local DIED = 1000 -- ServerTime of the splat
local DELAY = 5 -- the rotation modes' respawn timer (ready 5 s after the splat)
local GRACE = RULES.AutoGrace -- the automatic spawn comes this long after the ready time

local function drafts(): Instance?
	local folder = StarterGui:FindFirstChild("UI")
	return if folder ~= nil then folder:FindFirstChild("Drafts") else nil
end

-- The InkShot template: live once swapped, else the draft.
local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local live = if folder ~= nil then folder:FindFirstChild("SplattedScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "InkShot" then
		return live
	end
	local box = drafts()
	local draft = if box ~= nil then box:FindFirstChild("SplattedScreen_InkShot") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- Today's card (the rollback): parked after the swap, live before it.
local function previous(): ScreenGui?
	local box = drafts()
	local parked = if box ~= nil then box:FindFirstChild("SplattedScreen_Deathscreen") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local folder = StarterGui:FindFirstChild("UI")
	local live = if folder ~= nil then folder:FindFirstChild("SplattedScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") ~= "InkShot" then
		return live
	end
	return nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function card(host: Instance): any
	local gui = host:FindFirstChild("SplattedScreen")
	return if gui ~= nil then gui:FindFirstChild("SplatCard", true) else nil
end

type Killer = { HP: number, MaxHP: number, Alive: boolean, Present: boolean }
type Log = { Requests: { number }, Shown: { string }, CanRespawn: boolean, Killer: Killer? }

local function rig(authoredOverride: ScreenGui?): (any, Folder, Log)
	local host = Instance.new("Folder")
	host.Name = "SplattedScreenV2Spec"
	local authored = authoredOverride or template()
	local gui: ScreenGui? = if authored ~= nil then ScreenCloner.CloneScreen(authored, host, 22) else nil
	if gui ~= nil then
		gui.Name = "SplattedScreen"
	end
	local log: Log = { Requests = {}, Shown = {}, CanRespawn = true, Killer = { HP = 120, MaxHP = 200, Alive = true, Present = true } }
	local api = {
		LocalColor = function(): Color3
			return LIME
		end,
		RequestRespawnNow = function()
			table.insert(log.Requests, #log.Requests + 1)
		end,
		SetShown = function(shown: boolean, instant: boolean?)
			table.insert(log.Shown, if shown then "show" elseif instant then "hide:instant" else "hide")
			if gui ~= nil then
				gui.Enabled = shown
			end
		end,
		CanRespawn = function(): boolean
			return log.CanRespawn
		end,
		KillerHealth = function(id: number): Killer?
			return if id == 4 then log.Killer else nil
		end,
	}
	return Dispatcher.new(api :: any, function(): ScreenGui?
		return gui
	end), host, log
end

local function info(overrides: { [string]: any }?): any
	local base = {
		KillerName = "Juno",
		WeaponId = "InkSniper",
		SourceKind = "Weapon",
		Color = MAGENTA,
		RespawnAt = DIED + DELAY + GRACE,
		ReadyAt = DIED + DELAY,
		DiedAt = DIED,
		KillerUserId = 156,
		KillerId = 4,
		KillerSkin = nil,
	}
	for key, value in overrides or {} do
		(base :: any)[key] = if value == false then nil else value
	end
	return base
end

local function at(screen: any, now: number, server: number?)
	screen:Step({ Dt = 1 / 60, Now = now, ServerNow = DIED + (server or now), Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = nil })
end

-- Steps every 1/30 s from `from` to `to` (the clock the binder sees).
local function run(screen: any, from: number, to: number)
	local n = math.max(1, math.floor((to - from) * 30 + 0.5))
	for i = 0, n do
		at(screen, from + (to - from) * i / n)
	end
end

local function cleanup(screen: any, host: Folder)
	screen:Destroy()
	host:Destroy()
end

return function(t: TestKit.Context)
	t.describe("SplattedScreenV2 pure rules", function()
		t.it("the corner number counts to the ready time (white), then the automatic spawn (lime), never GO", function()
			local i = info()
			t.expect(table.pack(V2.countFor(i, DIED + 0.2))[1]).toBe("5")
			t.expect(table.pack(V2.countFor(i, DIED + 0.2))[2]).toBe("Ready")
			t.expect((V2.countFor(i, DIED + 3.5))).toBe("2")
			local text, phase = V2.countFor(i, DIED + DELAY + 0.01)
			t.expect(text).toBe(tostring(GRACE))
			t.expect(phase).toBe("Auto")
			local last, lastPhase = V2.countFor(i, DIED + DELAY + GRACE - 0.05)
			t.expect(last).toBe("1")
			t.expect(lastPhase).toBe("Auto")
			t.expect((V2.countFor(i, DIED + DELAY + GRACE + 1))).toBe("1") -- never "GO"
			-- without a ready time (bots, older servers) it counts to the automatic respawn
			local noReady = info({ ReadyAt = false })
			t.expect((V2.countFor(noReady, DIED + 1.5))).toBe(tostring(math.ceil(DELAY + GRACE - 1.5)))
			t.expect((V2.countFor(nil, DIED))).toBe("")
		end)

		t.it("names the weapon under the killer for every kind of splat", function()
			t.expect(V2.lineFor(info())).toBe("Splatted by Ink Sniper")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }))).toBe("Splatted by Ink Grenade")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Special", SpecialId = "InkTempest" }))).toBe("Splatted by Ink Tempest")
			t.expect(V2.lineFor(info({ WeaponId = false, SourceKind = "Environment" }))).toBe("Splatted into the sea")
			t.expect(V2.lineFor(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "Environment" }))).toBe("")
			t.expect(V2.lineFor(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "System" }))).toBe("")
		end)

		t.it("picks the gun picture: guns, the grenade, specials; nothing for the sea, no killer or no picture", function()
			local item, kind = V2.gunFor(info())
			t.expect(item).toBe("InkSniper")
			t.expect(kind).toBe("Gun")
			item, kind = V2.gunFor(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }))
			t.expect(item).toBe("InkGrenade")
			t.expect(kind).toBe("Tall")
			item, kind = V2.gunFor(info({ WeaponId = false, SourceKind = "Special", SpecialId = "TidalSlam" }))
			t.expect(item).toBe("TidalSlam")
			t.expect(kind).toBe("Icon")
			t.expect((V2.gunFor(info({ WeaponId = false, SourceKind = "Environment" })))).toBeNil()
			t.expect((V2.gunFor(info({ KillerName = false })))).toBeNil()
			t.expect((V2.gunFor(info({ WeaponId = "QuickMeleeSpec" }), function(): boolean
				return false
			end))).toBeNil()
			t.expect((V2.gunFor(info({ WeaponId = "FutureGunSpec" }), function(): boolean
				return true
			end))).toBe("FutureGunSpec")
		end)

		t.it("turns the killer's record into a health fraction", function()
			t.expect(V2.healthFraction({ HP = 50, MaxHP = 200, Alive = true, Present = true })).toBeCloseTo(0.25, 1e-6)
			t.expect(V2.healthFraction({ HP = 50, MaxHP = 0, Alive = true, Present = true })).toBeCloseTo(0.25, 1e-6)
			t.expect(V2.healthFraction({ HP = 150, MaxHP = 200, Alive = false, Present = true })).toBe(0)
			t.expect(V2.healthFraction(nil)).toBe(0)
		end)
	end)

	t.describe("SplattedScreen dispatcher", function()
		t.it("binds V2 for the InkShot template and V1 for today's card and Group 310", function()
			local inkShot = template()
			t.expect(inkShot).never.toBeNil()
			t.expect(Dispatcher.designOf(inkShot)).toBe("V2")
			local old = previous()
			if old ~= nil then
				t.expect(Dispatcher.designOf(old)).toBe("V1")
			end
			local box = drafts()
			local g310 = if box ~= nil then box:FindFirstChild("SplattedScreen_Group310") else nil
			if g310 ~= nil and g310:IsA("ScreenGui") then
				t.expect(Dispatcher.designOf(g310)).toBe("V1")
			end
			local screen, host = rig()
			t.expect(screen.Design).toBe("V2")
			t.expect(screen:Inspect().Design).toBe("V2")
			cleanup(screen, host)
			-- V1's pure functions still reach the specs through the dispatcher
			t.expect(Dispatcher.splatFrame(0)).toBeCloseTo(1.3, 1e-6)
			t.expect(type(Dispatcher.headlineFor)).toBe("function")
		end)
	end)

	t.describe("SplattedScreenV2 template", function()
		t.it("has every part the binder drives, no hint / countdown well / label, centre anchors", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			t.expect(gui:GetAttribute("Layout")).toBe("InkShot")
			t.expect(gui:GetAttribute("FullMotion")).toBe(true)
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			local screen = node(gui, "Screen")
			t.expect(node(screen, "Border.TileR0C0.Shine")).never.toBeNil()
			t.expect(node(screen, "Border.TileR2C2.Shine")).never.toBeNil()
			t.expect(type(node(screen, "Border"):GetAttribute("BaseShade"))).toBe("number")
			local drips = node(screen, "Border.Drips")
			t.expect(drips).never.toBeNil()
			t.expect(#drips:GetChildren() >= 18).toBe(true)
			local c = screen:FindFirstChild("SplatCard", true)
			t.expect(c).never.toBeNil()
			t.expect(type(c:GetAttribute("DesignW"))).toBe("number")
			for _, path in {
				"Splat.Shine", "SplatOutline", "LeftGloss", "BottomGloss", "TopGloss", "Droplet.Shine",
				"SplattedBy", "AvatarWell.AvatarClip.Photo", "AvatarWell.AvatarClip.Glyph", "AvatarWell.KillerDown",
				"KillerGun.Render", "KillerGun.Glint", "KillerName.Text", "KillerName.Shadow", "WeaponLine",
				"KillerHealth.Track", "KillerHealth.Fill", "KillerHealth.Fill.Flash", "KillerHealth.Ghost",
				"SpawnButton.Blob.Body", "SpawnButton.Blob.Body.Grey", "SpawnButton.Blob.Rim.Grey", "SpawnButton.Blob.Bubble5.Grey",
				"SpawnButton.Label.Text", "SpawnButton.Seconds", "SpawnButton.KeyCap.Key",
			} do
				t.expect(node(c, path)).never.toBeNil()
			end
			t.expect(node(c, "SpawnButton"):IsA("GuiButton")).toBe(true)
			t.expect(node(c, "Splat"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Droplet"):GetAttribute("InkTint")).toBe(true)
			t.expect(node(c, "Splat.Shine"):GetAttribute("NoTint")).toBe(true)
			t.expect(node(c, "KillerGun.Glint"):FindFirstChildOfClass("UIGradient")).never.toBeNil()
			t.expect(type(node(c, "SpawnButton.Blob.Body"):GetAttribute("ShineMask"))).toBe("string") -- (2026-10-18) the lobby's shine mask
			t.expect(node(c, "SpawnButton.Face")).toBeNil() -- the Figma face is parked
			t.expect(node(c, "KillerHealth.Fill"):FindFirstChildOfClass("UIGradient")).never.toBeNil()
			t.expect(screen:FindFirstChild("SuperJumpHint", true)).toBeNil()
			t.expect(c:FindFirstChild("Countdown")).toBeNil()
			t.expect(c:FindFirstChild("RespawnLabel")).toBeNil()
			local off = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
		end)
	end)

	t.describe("SplattedScreenV2 screen", function()
		t.it("keeps today's motion: the ink hit, the border slam, the paint, the drips, the card landing", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			at(screen, InkSplat.scaled(0.05))
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Motion).toBe("Splat")
			t.expect((view.Hit :: number) > 0.9).toBe(true)
			t.expect(view.Flood > 1).toBe(true)
			t.expect(log.Shown[1]).toBe("show")
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			local tile = node(gui, "Screen.Border.TileR0C0") :: ImageLabel
			t.expect(tile.ImageColor3).toBe(MAGENTA)
			t.expect((node(tile, "Shine") :: ImageLabel).ImageColor3).toBe(WHITE)
			local c = card(host)
			t.expect(c.Visible).toBe(false) -- the card lands from 0.72 s
			t.expect((node(c, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "Droplet") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(c, "KillerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "KillerName.Shadow") :: TextLabel).Text).toBe("Juno")
			t.expect((node(c, "WeaponLine") :: TextLabel).Text).toBe("Splatted by Ink Sniper")
			t.expect((node(c, "AvatarWell.AvatarClip.Photo") :: ImageLabel).Image).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect(view.Gun.Item).toBe("InkSniper")
			t.expect(view.Gun.Model).toBe(false)
			t.expect((node(c, "KillerGun.Render") :: ImageLabel).Image).toBe(V2.Images.InkSniper)
			-- the drips drip and the card comes home part by part (by 4.5 s)
			local falls = 0
			for i = 0, 130 do
				at(screen, 0.3 + i / 30)
				falls = math.max(falls, screen:Inspect().Falling :: number)
			end
			t.expect(falls > 0).toBe(true)
			t.expect(screen:Inspect().Flood).toBe(1)
			t.expect(screen:Inspect().Entered).toBe(true)
			t.expect(c.Visible).toBe(true)
			local authored = (template() :: ScreenGui):FindFirstChild("SplatCard", true)
			for _, name in { "Splat", "KillerName", "SplattedBy", "AvatarWell", "KillerGun", "WeaponLine", "KillerHealth", "SpawnButton" } do
				local part = node(c, name) :: GuiObject
				local home = node(authored, name) :: GuiObject
				t.expect(math.abs(part.Position.X.Scale - home.Position.X.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Position.Y.Scale - home.Position.Y.Scale) < 1e-3).toBe(true)
				t.expect(math.abs(part.Rotation - home.Rotation) < 0.05).toBe(true)
				t.expect(math.abs(part.Size.X.Scale - home.Size.X.Scale) < 1e-3).toBe(true)
			end
			cleanup(screen, host)
		end)

		t.it("SPAWN waits in grey with the number, turns lime with the key cap and the lime count, one request per press", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			run(screen, 0, 2.6)
			local view = screen:Inspect()
			t.expect(view.RespawnNow).toBe("Waiting")
			t.expect(view.ButtonText).toBe("SPAWN")
			t.expect(view.ButtonFace).toBe("bebec4")
			t.expect(view.Count).toBe("3")
			t.expect(view.CountPhase).toBe("Ready")
			t.expect(view.KeyCap).toBe(false)
			t.expect(screen:TryRespawnNow(2.6)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			local c = card(host)
			t.expect((node(c, "SpawnButton") :: GuiButton).Active).toBe(false)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).Text).toBe("3")
			-- the ready time: lime, the key cap, the lime count of the automatic spawn
			run(screen, 2.6, DELAY + 0.3)
			view = screen:Inspect()
			t.expect(view.RespawnNow).toBe("Ready")
			t.expect(view.ButtonFace).toBe("afff00")
			t.expect(view.KeyCap).toBe(true)
			t.expect(view.Count).toBe(tostring(GRACE))
			t.expect(view.CountPhase).toBe("Auto")
			t.expect(view.AutoText).toBe("Auto respawn in " .. tostring(GRACE))
			t.expect(view.ReadyAt).never.toBeNil()
			t.expect((node(c, "SpawnButton") :: GuiButton).Active).toBe(true)
			t.expect((node(c, "SpawnButton.KeyCap") :: GuiObject).Visible).toBe(true)
			t.expect((node(c, "SpawnButton.Seconds") :: TextLabel).TextColor3).never.toBe(WHITE)
			-- the shine passes within its 2 s cycle
			local shone = false
			for i = 0, 70 do
				at(screen, DELAY + 0.3 + i / 30)
				shone = shone or screen:Inspect().Shine
			end
			t.expect(shone).toBe(true)
			-- one request per press; SPAWNING... while it is pending
			local now = DELAY + 2.8
			t.expect(screen:TryRespawnNow(now)).toBe(true)
			t.expect(screen:TryRespawnNow(now + 0.5)).toBe(false)
			at(screen, now + 0.1)
			t.expect(#log.Requests).toBe(1)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			at(screen, now + 0.3) -- (2026-10-18) the lobby key cap sinks under the press (0.22 s), then goes
			t.expect(screen:Inspect().KeyCap).toBe(false)
			cleanup(screen, host)
		end)

		t.it("(2026-10-18) SPAWN is the lobby's button: grey until ready, then lime; breathes and shines; hovered it grows, turns yellow and drips; a press squishes it", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			local c = card(host)
			local button = node(c, "SpawnButton") :: GuiButton
			local blob = node(c, "SpawnButton.Blob") :: GuiObject
			local grey = node(c, "SpawnButton.Blob.Body.Grey") :: ImageLabel
			t.expect(blob).never.toBeNil()
			t.expect(grey).never.toBeNil()
			if blob == nil or grey == nil then
				cleanup(screen, host)
				return
			end
			-- waiting: all grey and still
			run(screen, 0, 3.2)
			local view = screen:Inspect()
			t.expect(view.Jelly).never.toBeNil()
			t.expect(view.Jelly.Grey).toBe(1)
			t.expect(grey.ImageTransparency).toBe(0)
			t.expect(view.Shine).toBe(false)
			local rest = blob.Size
			at(screen, 3.5)
			t.expect(blob.Size).toBe(rest)
			-- the ready time: the grey goes, it breathes, the shine runs, nothing drips without a hover
			run(screen, 3.5, DELAY + 0.4)
			view = screen:Inspect()
			t.expect(view.Jelly.Grey).toBe(0)
			t.expect(grey.ImageTransparency).toBe(1)
			t.expect(view.Shine).toBe(true)
			local sizes: { [number]: boolean } = {}
			local count = 0
			for i = 0, 20 do
				at(screen, DELAY + 0.4 + i * 0.1)
				local x = blob.Size.X.Scale
				if not sizes[x] then
					sizes[x] = true
					count += 1
				end
				t.expect(screen:Inspect().Jelly.Drops).toBe(0)
			end
			t.expect(count > 3).toBe(true)
			-- hovered (as UiFx's StateChanged sets it): bigger, a yellow title, the two lower drops drip
			local base = button.Size.X.Scale
			screen._hoverHot = true
			screen._hoverSince = DELAY + 2.4
			screen._hoverLeftAt = nil
			local dripped = 0
			for i = 0, 60 do
				at(screen, DELAY + 2.4 + i / 30)
				dripped = math.max(dripped, screen:Inspect().Jelly.Drops)
			end
			t.expect(button.Size.X.Scale > base * 1.03).toBe(true)
			t.expect((node(c, "SpawnButton.Label.Text") :: TextLabel).TextColor3).never.toBe(WHITE)
			t.expect(dripped > 0).toBe(true)
			-- a press: a squish, SPAWNING..., one request, the key cap sinks then goes, the shine stops
			local now = DELAY + 4.5
			local before = button.Size.X.Scale
			t.expect(screen:TryRespawnNow(now)).toBe(true)
			at(screen, now + 0.05)
			t.expect(button.Size.X.Scale < before).toBe(true)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			t.expect(screen:Inspect().KeyCap).toBe(true)
			at(screen, now + 0.3)
			t.expect(screen:Inspect().KeyCap).toBe(false)
			t.expect(screen:Inspect().Shine).toBe(false)
			t.expect(#log.Requests).toBe(1)
			cleanup(screen, host)
		end)

		t.it("(2026-10-18) the parked Figma face (Drafts.SplattedScreen_InkShotFigmaSpawn) still binds: its gradient goes grey to lime", function()
			local box = drafts()
			local parked = if box ~= nil then box:FindFirstChild("SplattedScreen_InkShotFigmaSpawn") else nil
			t.expect(parked).never.toBeNil()
			if parked == nil or not parked:IsA("ScreenGui") then
				return
			end
			local screen, host = rig(parked)
			screen:Show(info(), 0)
			local c = card(host)
			local gradient = node(c, "SpawnButton.Face"):FindFirstChildOfClass("UIGradient") :: UIGradient
			run(screen, 0, 3)
			t.expect(screen:Inspect().Jelly).toBeNil()
			t.expect(screen:Inspect().ButtonFace).toBe("bebec4")
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe("bebec4")
			run(screen, 3, DELAY + 0.5)
			t.expect(screen:Inspect().ButtonFace).toBe("afff00")
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe("afff00")
			t.expect(screen:TryRespawnNow(DELAY + 0.6)).toBe(true)
			cleanup(screen, host)
		end)

		t.it("says SPAWNING... and takes no press once the respawn transition runs (CanRespawn false)", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			run(screen, 0, DELAY + 0.5)
			log.CanRespawn = false
			at(screen, DELAY + 0.6)
			t.expect(screen:Inspect().ButtonText).toBe("SPAWNING...")
			t.expect(screen:TryRespawnNow(DELAY + 0.7)).toBe(false)
			t.expect(#log.Requests).toBe(0)
			cleanup(screen, host)
		end)

		t.it("follows the killer's health live: it fills, drains behind a ghost, turns red when low, empties with the X", function()
			local screen, host, log = rig()
			screen:Show(info(), 0)
			run(screen, 0, 3.4)
			local health = screen:Inspect().Health
			t.expect(health.Shown).toBe(true)
			t.expect(health.Fraction).toBeCloseTo(0.6, 0.01)
			t.expect(health.Low).toBe(false)
			local c = card(host)
			local fill = node(c, "KillerHealth.Fill") :: Frame
			local track = node(c, "KillerHealth.Track") :: Frame
			-- the fill starts at the track's left edge
			local trackLeft = track.Position.X.Scale - track.Size.X.Scale * 0.5
			local fillLeft = fill.Position.X.Scale - fill.Size.X.Scale * 0.5
			t.expect(math.abs(trackLeft - fillLeft) < 0.02).toBe(true)
			-- a hit: low (15 %) and red, with the white ghost right after
			log.Killer = { HP = 30, MaxHP = 200, Alive = true, Present = true }
			at(screen, 3.45)
			at(screen, 3.55) -- the fill has started draining: the white ghost shows what was lost
			t.expect((node(c, "KillerHealth.Ghost") :: GuiObject).Visible).toBe(true)
			run(screen, 3.45, 4.2)
			health = screen:Inspect().Health
			t.expect(health.Fraction).toBeCloseTo(0.15, 0.01)
			t.expect(health.Low).toBe(true)
			local gradient = (node(c, "KillerHealth.Fill") :: Frame):FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(gradient.Color.Keypoints[#gradient.Color.Keypoints].Value.R > 0.9).toBe(true) -- red
			-- splatted while you watch: empty, greyed picture, the X
			log.Killer = { HP = 0, MaxHP = 200, Alive = false, Present = true }
			run(screen, 4.2, 5.2)
			health = screen:Inspect().Health
			t.expect(health.Down).toBe(true)
			t.expect(health.Fraction).toBe(0)
			t.expect((node(c, "AvatarWell.KillerDown") :: GuiObject).Visible).toBe(true)
			t.expect((node(c, "AvatarWell.AvatarClip.Photo") :: ImageLabel).ImageColor3).never.toBe(WHITE)
			-- a killer who left: the bar goes
			log.Killer = { HP = 0, MaxHP = 200, Alive = false, Present = false }
			at(screen, 5.3)
			t.expect(screen:Inspect().Health.Shown).toBe(false)
			cleanup(screen, host)
		end)

		t.it("shows the right picture and words for a grenade, a special, a skin, the sea and no killer", function()
			local screen, host = rig()
			screen:Show(info({ WeaponId = false, SourceKind = "Bomb", SubWeaponId = "InkGrenade" }), 0)
			at(screen, 1)
			local view = screen:Inspect()
			t.expect(view.Gun.Item).toBe("InkGrenade")
			t.expect(view.Gun.Kind).toBe("Tall")
			t.expect(view.WeaponLine).toBe("Splatted by Ink Grenade")
			screen:Show(info({ WeaponId = false, SourceKind = "Special", SpecialId = "InkTempest" }), 10)
			at(screen, 11)
			t.expect(screen:Inspect().Gun.Item).toBe("InkTempest")
			t.expect(screen:Inspect().Gun.Kind).toBe("Icon")
			-- a skinned gun is drawn as a 3D model in the render box
			screen:Show(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin" }), 20)
			at(screen, 21)
			t.expect(screen:Inspect().Gun.Model).toBe(true)
			local c = card(host)
			t.expect((node(c, "KillerGun.Render") :: ImageLabel).Image).toBe("")
			-- the sea, credited: no gun, "Splatted into the sea", the killer's bar
			screen:Show(info({ WeaponId = false, SourceKind = "Environment" }), 30)
			at(screen, 31)
			view = screen:Inspect()
			t.expect(view.Gun.Item).toBeNil()
			t.expect((node(c, "KillerGun") :: GuiObject).Visible).toBe(false)
			t.expect(view.WeaponLine).toBe("Splatted into the sea")
			t.expect(view.Health.Shown).toBe(true)
			-- nobody: "The sea", no line, no bar, the person icon
			screen:Show(info({ KillerName = false, KillerId = false, KillerUserId = false, WeaponId = false, SourceKind = "Environment" }), 40)
			at(screen, 41)
			view = screen:Inspect()
			t.expect(screen:GetHeadline()).toBe("The sea")
			t.expect((node(c, "WeaponLine") :: TextLabel).Visible).toBe(false)
			t.expect(view.Health.Shown).toBe(false)
			t.expect((node(c, "AvatarWell.AvatarClip.Glyph") :: GuiObject).Visible).toBe(true)
			-- an admin kill: "Splatted!" without SPLATTED BY
			screen:Show(info({ KillerName = false, KillerId = false, WeaponId = false, SourceKind = "System" }), 50)
			at(screen, 51)
			t.expect(screen:GetHeadline()).toBe("Splatted!")
			t.expect((node(c, "SplattedBy") :: GuiObject).Visible).toBe(false)
			cleanup(screen, host)
		end)

		t.it("Update keeps the gun and the HP bar; Hide(true) hides at once; Destroy leaves no runtime part", function()
			local screen, host, log = rig()
			screen:Show(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin" }), 0)
			run(screen, 0, 3.2)
			local c = card(host)
			local render = node(c, "KillerGun.Render") :: ImageLabel
			local icon = render:FindFirstChildWhichIsA("ViewportFrame")
			screen:Update(info({ WeaponId = "InkShotgun", KillerSkin = "SpecSkin", RespawnAt = DIED + 11 }))
			at(screen, 3.3)
			t.expect(render:FindFirstChildWhichIsA("ViewportFrame")).toBe(icon)
			t.expect(screen:Inspect().Health.Fraction).toBeCloseTo(0.6, 0.01)
			screen:Hide(true)
			t.expect(log.Shown[#log.Shown]).toBe("hide:instant")
			t.expect((host:FindFirstChild("SplattedScreen") :: ScreenGui).Enabled).toBe(false)
			t.expect(screen:IsShowing()).toBe(false)
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			screen:Destroy()
			local left = {}
			for _, d in gui:GetDescendants() do
				if d:GetAttribute("DeathRuntime") == true or d.Name == "LobbyIcon" then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(left).toEqual({})
			host:Destroy()
		end)

		t.it("plays in full with Roblox's Reduce Motion on (FullMotion), and the Goo style still binds", function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				local screen, host = rig()
				screen:Show(info(), 0)
				at(screen, InkSplat.scaled(0.05))
				t.expect((screen:Inspect().Hit :: number) > 0.9).toBe(true)
				cleanup(screen, host)
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
			local live = template() :: ScreenGui
			local copy = live:Clone()
			copy:SetAttribute("MotionStyle", "Goo")
			local goo, gooHost = rig(copy)
			goo:Show(info(), 0)
			at(goo, 0.05)
			t.expect(goo:Inspect().Motion).toBe("Goo")
			t.expect(goo:Inspect().Flood < 1).toBe(true)
			run(goo, 0.05, 3)
			t.expect(goo:Inspect().Flood > 0.9).toBe(true)
			cleanup(goo, gooHost)
			copy:Destroy()
		end)
	end)
end
