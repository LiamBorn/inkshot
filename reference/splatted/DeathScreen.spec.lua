--!strict
-- UI/DeathScreen — the splatted screen (UIController Widgets/DeathScreen) on the authored template
-- StarterGui.UI.SplattedScreen: the INKWAVE flood / reveal timeline, drips that keep lengthening, the
-- killer's ink on the ink and the card, the countdown, RESPAWN NOW (arming, one request per press,
-- the free cursor it asks for) and clean-up, on DETACHED guis driven with a fixed clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Catalog = require(UIController.Catalog)
local DeathScreen = require(UIController.Widgets.DeathScreen)
local Icons = require(UIController.UI.Icons)
local Theme = require(UIController.Theme)

local TIME = Theme.Time
local RULES = PlayerConfig.Respawn.RespawnNow
local DELAY = PlayerConfig.Respawn.Time
local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local BLUE = Color3.fromRGB(40, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local DIED = 1000 -- ServerTime of the splat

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

-- A DeathScreen whose HUD lives in a detached folder; `requests` records RESPAWN NOW requests.
local function rig(withRequest: boolean?, source: (() -> ScreenGui?)?): (DeathScreen.DeathScreen, Folder, { number })
	local host = Instance.new("Folder")
	host.Name = "DeathScreenSpec"
	local fxGui = Instance.new("ScreenGui")
	fxGui.Name = "InkHudFx"
	fxGui.Parent = host
	local canvas = Instance.new("Frame")
	canvas.Parent = fxGui
	local requests: { number } = {}
	local ctx: any = {
		Layers = { Fx = canvas, Hud = canvas, Overlay = canvas },
		LocalColor = function(): Color3
			return LIME
		end,
		EnemyColor = function(): Color3
			return MAGENTA
		end,
		RequestRespawnNow = if withRequest == false
			then nil
			else function()
				table.insert(requests, #requests + 1)
			end,
	}
	return DeathScreen.new(ctx, source or template), host, requests
end

local function info(): DeathScreen.DeathInfo
	return {
		KillerName = "Juno",
		WeaponId = "GlintCharger",
		Color = MAGENTA,
		RespawnAt = DIED + DELAY,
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
	t.describe("DeathScreen timeline", function()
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

		t.it("reveals from a full cover out past the screen edges (INKWAVE _startReveal)", function()
			t.expect(DeathScreen.irisScale(0)).toBe(0)
			t.expect(DeathScreen.irisScale(TIME.IrisStart - 0.01)).toBe(0)
			t.expect(DeathScreen.irisScale((TIME.IrisStart + TIME.IrisEnd) / 2)).toBeGreaterThan(0)
			t.expect(DeathScreen.irisScale(TIME.IrisEnd)).toBeGreaterThan(1.99)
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
			t.expect(DeathScreen.respawnNowState(splat, DIED + DELAY - RULES.MinRemaining / 2)).toBe("Hidden")
			local noTimer = info()
			noTimer.RespawnAt = nil
			t.expect(DeathScreen.respawnNowState(noTimer, DIED + 3)).toBe("Hidden")
			t.expect(DeathScreen.respawnNowState(splat, DIED + 3, { Enabled = false, MinDelay = 0, MinRemaining = 0 })).toBe("Hidden")
		end)

		t.it("names the killer, their weapon and its pictogram", function()
			local name, weapon, icon = DeathScreen.headlineFor(info())
			t.expect(name).toBe("Juno")
			t.expect(weapon).toBe(Catalog.weapon("GlintCharger").Name)
			t.expect(icon).toBe(Icons.forWeapon("GlintCharger"))
			local sea = info()
			sea.KillerName = nil
			sea.SourceKind = "Environment"
			t.expect((DeathScreen.headlineFor(sea))).toBe("The sea")
			local ink = info()
			ink.KillerName = nil
			ink.SourceKind = "EnemyInk"
			t.expect((DeathScreen.headlineFor(ink))).toBe("Enemy ink")
			local unknown = info()
			unknown.KillerName = nil
			t.expect((DeathScreen.headlineFor(unknown))).toBe("Splatted!")
		end)
	end)

	t.describe("DeathScreen template", function()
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
				t.expect(drip:GetAttribute("StretchTo")).toBeGreaterThan(drip:GetAttribute("StretchFrom"))
			end
		end)

		t.it("builds two guis next to the HUD from a script-free clone, and removes them", function()
			local screen, host = rig()
			local ink = host:FindFirstChild("InkSplatted") :: ScreenGui
			local card = host:FindFirstChild("InkSplattedCard") :: ScreenGui
			t.expect(ink).never.toBeNil()
			t.expect(card).never.toBeNil()
			t.expect(ink.DisplayOrder).toBe(Theme.DisplayOrder.Fx + 1)
			t.expect(ink.ScreenInsets).toBe(Enum.ScreenInsets.None)
			t.expect(card.DisplayOrder).toBe(Theme.DisplayOrder.Hud + 1)
			t.expect(card.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(ink.Enabled).toBe(false)
			t.expect(card.Enabled).toBe(false)
			for _, descendant in host:GetDescendants() do
				t.expect(descendant:IsA("BaseScript")).toBe(false)
			end
			screen:Destroy()
			t.expect(host:FindFirstChild("InkSplatted")).toBeNil()
			t.expect(host:FindFirstChild("InkSplattedCard")).toBeNil()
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
			screen:Respawn(1)
			at(screen, 2.5)
			t.expect(screen:IsShowing()).toBe(false)
			cleanup(screen, host)
		end)
	end)

	t.describe("DeathScreen splat", function()
		t.it("floods the screen with the killer's ink and paints the card with it", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 0.35)
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Flood).toBe(0)
			t.expect(view.InkColor).toBe(MAGENTA)
			t.expect(screen:GetTint()).toBe(1)
			local top = node(host, "InkSplatted.Screen.FloodTop") :: Frame
			t.expect(top.Visible).toBe(true)
			local shade = 204 / 255
			t.expect(top.BackgroundColor3).toBe(Color3.new(MAGENTA.R * shade, MAGENTA.G * shade, MAGENTA.B * shade))
			t.expect((node(host, "InkSplatted.Screen.InkBorder.Border.TopLeft") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			local banner = node(host, "InkSplattedCard.Screen.SplatBanner") :: Frame
			t.expect((node(banner, "Badge") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(banner, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA:Lerp(WHITE, 0.12))
			t.expect((node(banner, "PlayerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(banner, "WeaponName.Text") :: TextLabel).Text).toBe(Catalog.weapon("GlintCharger").Name)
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
			local drip = node(host, "InkSplatted.Screen.InkBorder.Drips.Drip01") :: ImageLabel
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
			t.expect(screen:Inspect().Count).toBe(tostring(math.ceil(DELAY - 0.5)))
			at(screen, 2.2)
			t.expect(screen:Inspect().Count).toBe(tostring(math.ceil(DELAY - 2.2)))
			at(screen, 6, DELAY + 0.1)
			t.expect(screen:Inspect().Count).toBe("GO")
			t.expect((node(host, "InkSplattedCard.Screen.SplatBanner.Badge.Count.Text") :: TextLabel).Text).toBe("GO")
			cleanup(screen, host)
		end)

		t.it("reveals in the player's own ink, then hides", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 2)
			screen:Respawn(2)
			at(screen, 2.05)
			local view = screen:Inspect()
			t.expect(view.InkColor).toBe(LIME)
			t.expect(view.Flood).toBe(0)
			t.expect(view.RespawnNow).toBe("Hidden")
			t.expect(screen:IsShowing()).toBe(true)
			at(screen, 2 + TIME.IrisEnd - 0.04)
			t.expect(screen:Inspect().Flood).toBeGreaterThan(1.99)
			at(screen, 2 + TIME.IrisEnd + 0.1)
			t.expect(screen:IsShowing()).toBe(false)
			t.expect(screen:GetTint()).toBe(0)
			t.expect((host:FindFirstChild("InkSplatted") :: ScreenGui).Enabled).toBe(false)
			t.expect((host:FindFirstChild("InkSplattedCard") :: ScreenGui).Enabled).toBe(false)
			cleanup(screen, host)
		end)

		t.it("a splat during the reveal starts a new splatted screen", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, 2)
			screen:Respawn(2)
			at(screen, 2.3)
			local again = info()
			again.Color = BLUE
			again.DiedAt = DIED + 2.3
			again.RespawnAt = DIED + 2.3 + DELAY
			screen:Update(again)
			at(screen, 2.6)
			t.expect(screen:IsShowing()).toBe(true)
			t.expect(screen:Inspect().InkColor).toBe(BLUE)
			t.expect(screen:Inspect().Flood).toBe(0) -- flooded again, 0.3 s after the new splat
			cleanup(screen, host)
		end)
	end)

	t.describe("DeathScreen RESPAWN NOW", function()
		t.it("arms after MinDelay and sends one request per press", function()
			local screen, host, requests = rig()
			screen:Show(info(), 0)
			local early = RULES.MinDelay - 0.5
			at(screen, early)
			t.expect(screen:Inspect().RespawnNow).toBe("Waiting")
			t.expect(screen:WantsCursor()).toBe(true)
			t.expect(screen:TryRespawnNow(early)).toBe(false)
			t.expect(#requests).toBe(0)
			local prompt = node(host, "InkSplattedCard.Screen.SplatBanner.RespawnPrompt") :: GuiObject
			t.expect(prompt.Visible).toBe(true)
			local ready = RULES.MinDelay + 0.2
			at(screen, ready)
			t.expect(screen:Inspect().RespawnNow).toBe("Ready")
			t.expect((node(prompt, "RespawnButton.Face") :: Frame).BackgroundColor3).toBe(LIME) -- the player's own ink
			t.expect(screen:TryRespawnNow(ready)).toBe(true)
			t.expect(#requests).toBe(1)
			t.expect(screen:TryRespawnNow(ready + 0.2)).toBe(false) -- still waiting for the server
			t.expect(#requests).toBe(1)
			at(screen, ready + 0.3)
			t.expect((node(prompt, "RespawnButton.Label.Text") :: TextLabel).Text).toBe("RESPAWNING...")
			-- an unanswered request re-arms the button
			at(screen, ready + 2.3)
			t.expect(screen:Inspect().Pending).toBe(false)
			t.expect(screen:TryRespawnNow(ready + 2.3)).toBe(true)
			t.expect(#requests).toBe(2)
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
			t.expect((node(host, "InkSplattedCard.Screen.SplatBanner.RespawnPrompt") :: GuiObject).Visible).toBe(false)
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
			screen:Respawn(2)
			at(screen, 2.05)
			t.expect(screen:WantsCursor()).toBe(false)
			screen:Hide()
			t.expect(screen:WantsCursor()).toBe(false)
			cleanup(screen, host)
		end)

		t.it("shows the device's keys (none on touch)", function()
			local screen, host = rig()
			local pad = Catalog.key("Gamepad", "Jump")
			screen:SetRespawnKey(pad)
			local cap = node(host, "InkSplattedCard.Screen.SplatBanner.RespawnPrompt.RespawnButton.KeyCap") :: GuiObject
			t.expect(cap.Visible).toBe(true)
			t.expect((node(cap, "Key") :: TextLabel).Text).toBe(pad)
			screen:SetRespawnKey("")
			t.expect(cap.Visible).toBe(false)
			screen:SetHintKey("")
			t.expect((node(host, "InkSplattedCard.Screen.SuperJumpHint.Prefix") :: TextLabel).Text).toBe("Tap")
			t.expect((node(host, "InkSplattedCard.Screen.SuperJumpHint.KeyCap.Key") :: TextLabel).Text).toBe("MAP")
			screen:SetHintKey(Catalog.key("KeyboardMouse", "Map"))
			t.expect((node(host, "InkSplattedCard.Screen.SuperJumpHint.Prefix") :: TextLabel).Text).toBe("Hold")
			t.expect((node(host, "InkSplattedCard.Screen.SuperJumpHint.KeyCap.Key") :: TextLabel).Text).toBe(Catalog.key("KeyboardMouse", "Map"))
			cleanup(screen, host)
		end)
	end)
end
