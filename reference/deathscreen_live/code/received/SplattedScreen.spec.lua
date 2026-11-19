--!strict
-- Hud/SplattedScreen — the splatted screen (UIController MatchHud/Screens/SplattedScreen, the snapshot's
-- DeathScreen moved onto the wave H kit) driving a script-free copy of the authored StarterGui.UI.SplattedScreen
-- IN PLACE: the INKWAVE flood timeline, drips that keep lengthening, the killer's ink on the ink and the card,
-- the countdown, RESPAWN NOW (Chat 40: greyed out with "RESPAWN IN n" until MinDelay = 2.5 s, then green with
-- the ready cue; one request per press; none while the respawn transition runs), the instant hide under the
-- respawn splatter and clean-up, on DETACHED copies driven with a fixed clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UIController = Controllers.UIController
local Catalog = require(UIController.Catalog)
local DeathScreen = require(UIController.MatchHud.Screens.SplattedScreen)
local Icons = require(UIController.UI.Icons)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local Theme = require(UIController.Theme)

local TIME = Theme.Time
local RULES = PlayerConfig.Respawn.RespawnNow
local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local BLUE = Color3.fromRGB(40, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local DIED = 1000 -- ServerTime of the splat
local ROTATION_DELAY = 5 -- (Chat 40) the wave H rotation modes' respawn timer

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("SplattedScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- `root.A.B.C` by names (nil when a step is missing).
local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

-- What the fake host saw: RESPAWN NOW requests, SetShown calls ("show" / "hide" / "hide:instant"), and the
-- switch MatchHud's RespawnFlow drives (CanRespawn).
type Log = { Requests: { number }, Shown: { string }, CanRespawn: boolean }

-- A screen driving a detached, script-free copy of the template (as UiScreens' clone); the host's SetShown
-- toggles the copy (UiScreens:Show / Hide in the game).
local function rig(withRequest: boolean?, source: (() -> ScreenGui?)?): (DeathScreen.DeathScreen, Folder, { number }, Log)
	local host = Instance.new("Folder")
	host.Name = "SplattedScreenSpec"
	local authored = template()
	local gui: ScreenGui? = if authored ~= nil then ScreenCloner.CloneScreen(authored, host, 22) else nil
	local requests: { number } = {}
	local log: Log = { Requests = requests, Shown = {}, CanRespawn = true }
	local hostApi: DeathScreen.Host = {
		LocalColor = function(): Color3
			return LIME
		end,
		RequestRespawnNow = if withRequest == false
			then nil
			else function()
				table.insert(requests, #requests + 1)
			end,
		SetShown = function(shown: boolean, instant: boolean?)
			table.insert(log.Shown, if shown then "show" elseif instant then "hide:instant" else "hide")
			if gui ~= nil then
				gui.Enabled = shown
			end
		end,
		IsHudVisible = nil,
		CanRespawn = function(): boolean
			return log.CanRespawn
		end,
	}
	return DeathScreen.new(hostApi, source or function(): ScreenGui?
		return gui
	end), host, requests, log
end

local function info(): DeathScreen.DeathInfo
	return {
		KillerName = "Juno",
		WeaponId = "InkSniper",
		Color = MAGENTA,
		RespawnAt = DIED + ROTATION_DELAY,
		DiedAt = DIED,
	}
end

-- One frame at animation time `now` (Show(_, 0) = the splat) with the server clock at DIED + `server`.
local function at(screen: DeathScreen.DeathScreen, now: number, server: number?)
	screen:Step({
		Dt = 1 / 60,
		Now = now,
		ServerNow = DIED + (server or now),
		Canvas = Vector2.new(1920, 1080),
		Scale = 1,
		Camera = nil,
	})
end

local function cleanup(screen: DeathScreen.DeathScreen, host: Folder)
	screen:Destroy()
	host:Destroy()
end

return function(t: TestKit.Context)
	t.describe("SplattedScreen timeline", function()
		t.it("floods in, holds, then recedes into the frame (INKWAVE _simFlood)", function()
			t.expect(DeathScreen.floodScale(0)).toBeCloseTo(2, 1e-6)
			t.expect(DeathScreen.floodScale(TIME.FloodSurge)).toBe(0)
			t.expect(DeathScreen.floodScale((TIME.FloodSurge + TIME.FloodHold) / 2)).toBe(0)
			t.expect(DeathScreen.floodScale(TIME.FloodHold + TIME.FloodRecede)).toBeCloseTo(1, 1e-6)
			t.expect(DeathScreen.floodScale(10)).toBeCloseTo(1, 1e-6)
			local previous = -1
			for i = 0, 20 do
				local scale = DeathScreen.floodScale(TIME.FloodHold + TIME.FloodRecede * i / 20)
				t.expect(scale).toBeGreaterThanOrEqual(previous)
				previous = scale
			end
		end)

		t.it("(Chat 40) greys RESPAWN NOW out with the countdown, then turns it green", function()
			t.expect(DeathScreen.buttonText("Waiting", false, 4.2)).toBe("RESPAWN IN 5")
			t.expect(DeathScreen.buttonText("Waiting", false, 2.6)).toBe("RESPAWN IN 3")
			t.expect(DeathScreen.buttonText("Waiting", false, 0)).toBe("RESPAWN IN 1")
			t.expect(DeathScreen.buttonText("Ready", false, 2.4)).toBe("RESPAWN NOW")
			t.expect(DeathScreen.buttonText("Ready", true, 2.4)).toBe("RESPAWNING...")
			t.expect(DeathScreen.buttonText("Waiting", true, 3)).toBe("RESPAWNING...")
			local green = DeathScreen.buttonFace("Ready")
			local grey = DeathScreen.buttonFace("Waiting")
			t.expect(green.G).toBeGreaterThan(green.R + 0.3) -- green
			t.expect(green.G).toBeGreaterThan(green.B + 0.3)
			t.expect(math.abs(grey.R - grey.G) < 0.02 and math.abs(grey.G - grey.B) < 0.02).toBe(true) -- grey
		end)

		t.it("(Chat 40) RESPAWN NOW is usable from MinDelay = 2.5 s, i.e. with 2-3 s left of the 5 s timer", function()
			t.expect(RULES.MinDelay).toBe(2.5)
			local splat = info()
			t.expect(DeathScreen.respawnNowState(splat, DIED + 2.49)).toBe("Waiting")
			t.expect(DeathScreen.respawnNowState(splat, DIED + 2.5)).toBe("Ready")
			local left = (splat.RespawnAt :: number) - (DIED + RULES.MinDelay)
			t.expect(left >= 2 and left <= 3).toBe(true)
		end)

		t.it("drips grow at a steady speed up to their stretch limit", function()
			t.expect(DeathScreen.dripLength(0.1, 0.3, 50, 100, 2.5)).toBe(0)
			t.expect(DeathScreen.dripLength(1.3, 0.3, 50, 100, 2.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(DeathScreen.dripLength(4.3, 0.3, 50, 100, 2.5)).toBeCloseTo(2, 1e-9)
			t.expect(DeathScreen.dripLength(60, 0.3, 50, 100, 2.5)).toBe(2.5)
		end)

		t.it("arms RESPAWN NOW after MinDelay and drops it when the timer is about to end", function()
			local splat = info()
			t.expect(DeathScreen.respawnNowState(nil, DIED)).toBe("Hidden")
			t.expect(DeathScreen.respawnNowState(splat, DIED + RULES.MinDelay - 0.1)).toBe("Waiting")
			t.expect(DeathScreen.respawnNowState(splat, DIED + RULES.MinDelay + 0.1)).toBe("Ready")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY - RULES.MinRemaining / 2)).toBe("Hidden")
			local noTimer = info()
			noTimer.RespawnAt = nil
			t.expect(DeathScreen.respawnNowState(noTimer, DIED + 3)).toBe("Hidden")
			t.expect(DeathScreen.respawnNowState(splat, DIED + 3, { Enabled = false, MinDelay = 0, MinRemaining = 0 })).toBe("Hidden")
		end)

		t.it("names the killer, their weapon and its pictogram", function()
			local name, weapon, icon = DeathScreen.headlineFor(info())
			t.expect(name).toBe("Juno")
			t.expect(weapon).toBe(Catalog.weapon("InkSniper").Name)
			t.expect(icon).toBe(Icons.forWeapon("InkSniper"))
			local sea = info()
			sea.KillerName = nil
			sea.SourceKind = "Environment"
			t.expect((DeathScreen.headlineFor(sea))).toBe("The sea")
			-- (Chat 42) credited to the last attacker: their name, the sea and its skull (no weapon did it)
			local pushed = info()
			pushed.SourceKind = "Environment"
			pushed.WeaponId = nil
			local pushedName, pushedLine, pushedIcon = DeathScreen.headlineFor(pushed)
			t.expect(pushedName).toBe("Juno")
			t.expect(pushedLine).toBe("The sea")
			t.expect(pushedIcon).toBe("Skull")
			local ink = info()
			ink.KillerName = nil
			ink.SourceKind = "EnemyInk"
			t.expect((DeathScreen.headlineFor(ink))).toBe("Enemy ink")
			local unknown = info()
			unknown.KillerName = nil
			t.expect((DeathScreen.headlineFor(unknown))).toBe("Splatted!")
		end)
	end)

	t.describe("SplattedScreen template", function()
		t.it("the authored StarterGui.UI.SplattedScreen has every part the widget drives", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			local screen = node(gui, "Screen")
			for _, path in {
				"InkBorder.Drips",
				"InkBorder.Border.TopLeft",
				"SplatBanner.Splat",
				"SplatBanner.WeaponIcon.Icon",
				"SplatBanner.SplattedBy",
				"SplatBanner.PlayerName.Text",
				"SplatBanner.WeaponName.Text",
				"SplatBanner.Badge.Count.Text",
				"SplatBanner.RespawnPrompt.RespawnButton.Face",
				"SplatBanner.RespawnPrompt.RespawnButton.Label.Text",
				"SplatBanner.RespawnPrompt.RespawnButton.KeyCap.Key",
				"SplatBanner.RespawnPrompt.ProgressBar.Fill",
				"SuperJumpHint.Prefix",
				"SuperJumpHint.KeyCap.Key",
			} do
				if node(screen, path) == nil then
					t.fail("the template is missing Screen." .. path)
				end
			end
			for _, drip in (node(screen, "InkBorder.Drips") :: Instance):GetChildren() do
				t.expect(typeof(drip:GetAttribute("PixelSize"))).toBe("Vector2")
				t.expect(drip:GetAttribute("StretchTo")).toBeGreaterThan(drip:GetAttribute("StretchFrom") :: number)
			end
		end)

		t.it("drives the given screen in place: no copies of its own, the screen stays on Destroy", function()
			local screen, host = rig()
			local guis = 0
			for _, child in host:GetChildren() do
				if child:IsA("ScreenGui") then
					guis += 1
				end
			end
			t.expect(guis).toBe(1)
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.Enabled).toBe(false)
			t.expect(screen:Inspect().Built).toBe(true)
			-- the flood panels sit between the ink border and the card (one gui now)
			local border = node(gui, "Screen.InkBorder") :: GuiObject
			local panel = node(gui, "Screen.FloodTop") :: GuiObject
			local banner = node(gui, "Screen.SplatBanner") :: GuiObject
			t.expect(panel.ZIndex).toBeGreaterThan(border.ZIndex)
			t.expect(panel.ZIndex).toBeLessThan(banner.ZIndex)
			screen:Show(info(), 0)
			at(screen, 0.3)
			t.expect(gui.Enabled).toBe(true)
			screen:Destroy()
			t.expect(gui.Parent).toBe(host)
			t.expect(gui.Enabled).toBe(false)
			host:Destroy()
		end)

		t.it("works without the template: no splatted screen, no errors", function()
			local screen, host = rig(true, function(): ScreenGui?
				return nil
			end)
			screen:Show(info(), 0)
			at(screen, 1)
			t.expect(screen:IsShowing()).toBe(true)
			t.expect(screen:Inspect().Built).toBe(false)
			t.expect(screen:GetHeadline()).toBe("Juno")
			t.expect(screen:WantsCursor()).toBe(false)
			screen:Hide(true)
			at(screen, 2.5)
			t.expect(screen:IsShowing()).toBe(false)
			cleanup(screen, host)
		end)
	end)

	t.describe("SplattedScreen splat", function()
		t.it("floods the screen with the killer's ink and paints the card with it", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 0.35)
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Flood).toBe(0)
			t.expect(view.InkColor).toBe(MAGENTA)
			t.expect(screen:GetTint()).toBe(1)
			local top = node(host, "SplattedScreen.Screen.FloodTop") :: Frame
			t.expect(top.Visible).toBe(true)
			local shade = 204 / 255
			t.expect(top.BackgroundColor3).toBe(Color3.new(MAGENTA.R * shade, MAGENTA.G * shade, MAGENTA.B * shade))
			t.expect((node(host, "SplattedScreen.Screen.InkBorder.Border.TopLeft") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			local banner = node(host, "SplattedScreen.Screen.SplatBanner") :: Frame
			t.expect((node(banner, "Badge") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(banner, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA:Lerp(WHITE, 0.12))
			t.expect((node(banner, "PlayerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(banner, "WeaponName.Text") :: TextLabel).Text).toBe(Catalog.weapon("InkSniper").Name)
			-- recedes into the frame; the card is fully in
			at(screen, TIME.FloodHold + TIME.FloodRecede + 0.3)
			t.expect(screen:Inspect().Flood).toBeCloseTo(1, 1e-6)
			t.expect(top.Visible).toBe(false)
			t.expect(banner.Visible).toBe(true)
			t.expect((node(banner, "PlayerName.Text") :: TextLabel).TextTransparency).toBe(0)
			cleanup(screen, host)
		end)

		t.it("drips ooze out and keep lengthening by stretching only their stems", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 1)
			local early = screen:Inspect().Drip :: number
			t.expect(early).toBeGreaterThan(0)
			t.expect(early).toBeLessThan(1)
			at(screen, 5)
			local late = screen:Inspect().Drip :: number
			t.expect(late).toBeGreaterThan(1)
			local drip = node(host, "SplattedScreen.Screen.InkBorder.Drips.Drip01") :: ImageLabel
			t.expect(drip.ImageTransparency).toBe(1) -- drawn by its three parts
			local top = drip:FindFirstChild("InkTop") :: ImageLabel
			local stem = drip:FindFirstChild("InkStem") :: ImageLabel
			local drop = drip:FindFirstChild("InkDrop") :: ImageLabel
			t.expect(top.Size.Y.Scale + stem.Size.Y.Scale + drop.Size.Y.Scale).toBeCloseTo(1, 1e-6)
			local pixel = drip:GetAttribute("PixelSize") :: Vector2
			local to = drip:GetAttribute("StretchTo") :: number
			t.expect(drop.Size.Y.Scale).toBeCloseTo((pixel.Y - to) / (pixel.Y * late), 1e-6) -- the drop keeps its shape
			t.expect(drop.ImageColor3).toBe(MAGENTA)
			cleanup(screen, host)
		end)

		t.it("counts the respawn down on the server clock", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 0.5)
			t.expect(screen:Inspect().Count).toBe(tostring(math.ceil(ROTATION_DELAY - 0.5)))
			at(screen, 2.2)
			t.expect(screen:Inspect().Count).toBe(tostring(math.ceil(ROTATION_DELAY - 2.2)))
			at(screen, 6, ROTATION_DELAY + 0.1)
			t.expect(screen:Inspect().Count).toBe("GO")
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.Badge.Count.Text") :: TextLabel).Text).toBe("GO")
			cleanup(screen, host)
		end)

		t.it("(Chat 40) hides at once under the respawn splatter's cover (no fade lingering behind it)", function()
			local screen, host, _, log = rig()
			screen:Show(info(), 0)
			at(screen, 2)
			t.expect(log.Shown).toEqual({ "show" })
			screen:Hide(true)
			t.expect(log.Shown).toEqual({ "show", "hide:instant" })
			t.expect(screen:IsShowing()).toBe(false)
			t.expect(screen:GetTint()).toBe(0)
			t.expect(screen:Inspect().RespawnNow).toBe("Hidden")
			t.expect((host:FindFirstChild("SplattedScreen") :: ScreenGui).Enabled).toBe(false)
			at(screen, 2.1)
			t.expect(#log.Shown).toBe(2) -- stays hidden
			cleanup(screen, host)
		end)

		t.it("a splat after the respawn starts a new splatted screen in the new killer's ink", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 2)
			screen:Hide(true)
			local again = info()
			again.Color = BLUE
			again.DiedAt = DIED + 7
			again.RespawnAt = DIED + 7 + ROTATION_DELAY
			screen:Show(again, 7)
			at(screen, 7.3, 7.3)
			t.expect(screen:IsShowing()).toBe(true)
			t.expect(screen:Inspect().InkColor).toBe(BLUE)
			t.expect(screen:Inspect().Flood).toBe(0) -- flooded again, 0.3 s after the new splat
			t.expect(screen:Inspect().RespawnNow).toBe("Waiting")
			t.expect(screen:Inspect().ReadyAt).toBeNil()
			cleanup(screen, host)
		end)
	end)

	t.describe("SplattedScreen RESPAWN NOW", function()
		t.it("greys out with the countdown, turns green at MinDelay and sends one request per press", function()
			local screen, host, requests = rig()
			screen:Show(info(), 0)
			local early = RULES.MinDelay - 0.5
			at(screen, early)
			local waiting = screen:Inspect()
			t.expect(waiting.RespawnNow).toBe("Waiting")
			t.expect(waiting.ButtonText).toBe("RESPAWN IN " .. math.ceil(ROTATION_DELAY - early))
			t.expect(waiting.ButtonFace).toBe(DeathScreen.buttonFace("Waiting"):ToHex())
			t.expect(waiting.ReadyAt).toBeNil()
			t.expect(screen:WantsCursor()).toBe(true)
			t.expect(screen:TryRespawnNow(early)).toBe(false)
			t.expect(#requests).toBe(0)
			local prompt = node(host, "SplattedScreen.Screen.SplatBanner.RespawnPrompt") :: GuiObject
			t.expect(prompt.Visible).toBe(true)
			t.expect((node(prompt, "RespawnButton.Label.Text") :: TextLabel).Text).toBe(waiting.ButtonText)
			t.expect((node(prompt, "RespawnButton") :: GuiButton).Active).toBe(false)
			local ready = RULES.MinDelay + 0.05
			at(screen, ready)
			local armed = screen:Inspect()
			t.expect(armed.RespawnNow).toBe("Ready")
			t.expect(armed.ButtonText).toBe("RESPAWN NOW")
			t.expect(armed.ReadyAt).toBe(ready) -- the pop + ready cue start here
			t.expect((node(prompt, "RespawnButton.Face") :: Frame).BackgroundColor3).toBe(DeathScreen.buttonFace("Ready")) -- green
			t.expect((node(prompt, "RespawnButton.Label.Text") :: TextLabel).Text).toBe("RESPAWN NOW")
			t.expect((node(prompt, "RespawnButton") :: GuiButton).Active).toBe(true)
			t.expect(screen:TryRespawnNow(ready)).toBe(true)
			t.expect(#requests).toBe(1)
			t.expect(screen:TryRespawnNow(ready + 0.2)).toBe(false) -- still waiting for the server
			t.expect(#requests).toBe(1)
			at(screen, ready + 0.3)
			t.expect((node(prompt, "RespawnButton.Label.Text") :: TextLabel).Text).toBe("RESPAWNING...")
			-- an unanswered request re-arms the button (2 s later, still before the timer's last MinRemaining)
			at(screen, ready + 2.05)
			t.expect(screen:Inspect().Pending).toBe(false)
			t.expect(screen:TryRespawnNow(ready + 2.05)).toBe(true)
			t.expect(#requests).toBe(2)
			cleanup(screen, host)
		end)

		t.it("(Chat 40) takes no press while the respawn transition is under way", function()
			local screen, host, requests, log = rig()
			screen:Show(info(), 0)
			local ready = RULES.MinDelay + 0.3
			at(screen, ready)
			log.CanRespawn = false -- the timer's splatter started (MatchHud RespawnFlow)
			at(screen, ready + 0.05)
			t.expect(screen:Inspect().ButtonText).toBe("RESPAWNING...")
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.RespawnPrompt.RespawnButton") :: GuiButton).Active).toBe(false)
			t.expect(screen:TryRespawnNow(ready + 0.05)).toBe(false)
			t.expect(#requests).toBe(0)
			-- the timer's last moments under the incoming splats: the button stays up (no vanishing mid-cover)
			at(screen, ROTATION_DELAY - 0.1)
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.RespawnPrompt") :: GuiObject).Visible).toBe(true)
			t.expect(screen:Inspect().ButtonText).toBe("RESPAWNING...")
			cleanup(screen, host)
		end)

		t.it("offers nothing without a respawn timer, and sends nothing without a request hook", function()
			local screen, host, requests = rig(false)
			local noTimer = info()
			noTimer.RespawnAt = nil
			screen:Show(noTimer, 0)
			at(screen, 3)
			t.expect(screen:Inspect().RespawnNow).toBe("Hidden")
			t.expect(screen:WantsCursor()).toBe(false)
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.RespawnPrompt") :: GuiObject).Visible).toBe(false)
			screen:Show(info(), 3)
			at(screen, 3 + RULES.MinDelay + 0.2, RULES.MinDelay + 0.2)
			t.expect(screen:Inspect().RespawnNow).toBe("Ready")
			t.expect(screen:TryRespawnNow(nil)).toBe(false)
			t.expect(#requests).toBe(0)
			cleanup(screen, host)
		end)

		t.it("frees the cursor only while the button is up", function()
			local screen, host = rig()
			t.expect(screen:WantsCursor()).toBe(false)
			screen:Show(info(), 0)
			at(screen, 2)
			t.expect(screen:WantsCursor()).toBe(true)
			screen:Hide(true)
			t.expect(screen:WantsCursor()).toBe(false)
			cleanup(screen, host)
		end)

		t.it("shows the device's keys (none on touch)", function()
			local screen, host = rig()
			local pad = Catalog.key("Gamepad", "Jump")
			screen:SetRespawnKey(pad)
			local cap = node(host, "SplattedScreen.Screen.SplatBanner.RespawnPrompt.RespawnButton.KeyCap") :: GuiObject
			t.expect(cap.Visible).toBe(true)
			t.expect((node(cap, "Key") :: TextLabel).Text).toBe(pad)
			screen:SetRespawnKey("")
			t.expect(cap.Visible).toBe(false)
			screen:SetHintKey("")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.Prefix") :: TextLabel).Text).toBe("Tap")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.KeyCap.Key") :: TextLabel).Text).toBe("MAP")
			screen:SetHintKey(Catalog.key("KeyboardMouse", "Map"))
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.Prefix") :: TextLabel).Text).toBe("Hold")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.KeyCap.Key") :: TextLabel).Text).toBe(Catalog.key("KeyboardMouse", "Map"))
			cleanup(screen, host)
		end)
	end)
end
