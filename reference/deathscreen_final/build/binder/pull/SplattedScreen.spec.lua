--!strict
-- Hud/SplattedScreen — the splatted screen (UIController MatchHud/Screens/SplattedScreen, the snapshot's
-- DeathScreen moved onto the wave H kit) driving a script-free copy of the authored StarterGui.UI.SplattedScreen
-- IN PLACE: the INKWAVE flood timeline, drips that keep lengthening, the killer's ink on the ink and the card,
-- the countdown, RESPAWN NOW (Chat 40: greyed out with "RESPAWN IN n" until MinDelay = 2.5 s, then green with
-- the ready cue; one request per press; none while the respawn transition runs), the instant hide under the
-- respawn splatter and clean-up, on DETACHED copies driven with a fixed clock.
-- (2026-10-06) The live template is Figma "DeathScreen": Border tiles and card art painted with the killer's ink
-- (their Shine layers stay white), the killer's headshot, the countdown well and the "Respawn" label as RESPAWN
-- NOW. Group 310 (parked as Drafts.SplattedScreen_Group310) is still drivable: one rollback test.
-- (2026-10-07) The Deathscreen goo follows the user's reference video: covered, a hole pops open and grows into the
-- frame, which then creeps in and wobbles; the border's drips (cut out of the tiles) stretch until the respawn.
-- (2026-10-08) The Deathscreen card comes in part by part (cardMotion) and idles once in.
-- (2026-10-09) The Deathscreen motion is "Splat" (InkSplat, everything at 1/4 speed): the killer's ink hits the whole
-- screen and blows off, the border slams in from the edges, droplets stick to the glass, the drips drip for real
-- (dripCycle: the drop lets go and falls), and the card lands part by part with no idle motion. The template's
-- MotionStyle = "Goo" brings back the goo (tested on a copy).
-- (2026-10-11, user request: "it should auto respawn you when you didn't click respawn after the timer reached 0
-- seconds ... after 5 seconds") The countdown counts to the READY time (DeathInfo.ReadyAt): at 0 RESPAWN NOW turns
-- green (Chat 40's 2.5 s early window is gone), and a player who doesn't press it is respawned at RespawnAt,
-- PlayerConfig.Respawn.RespawnNow.AutoGrace s later, while "Auto respawn in n" counts that down under the label.
-- (2026-10-12, user: "Full death animation playing" in the published game) The template's FullMotion = true plays the
-- full animation even with Roblox's Reduce Motion setting on (forced here with UiFx.Configure); FullMotion = false
-- (the rollback, on a copy) honours the setting again.
-- (2026-10-17) The InkShot death screen (Figma 1025:583) went live: MatchHud's SplattedScreen is now a dispatcher and
-- SplattedScreenV2 binds the new template (Hud/SplattedScreenV2.spec). This spec drives the old binder, renamed
-- SplattedScreenV1 and otherwise unchanged, on the Deathscreen template parked as Drafts.SplattedScreen_Deathscreen,
-- so the rollback (swap that template back) stays tested. reference/deathscreen_inkshot/build/CHANGES.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UIController = Controllers.UIController
local Catalog = require(UIController.Catalog)
local DeathScreen = require(UIController.MatchHud.Screens.SplattedScreenV1) -- (2026-10-17) the old binder (rollback)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local Icons = require(UIController.UI.Icons)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local Theme = require(UIController.Theme)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local TIME = Theme.Time
local RULES = PlayerConfig.Respawn.RespawnNow
local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local BLUE = Color3.fromRGB(40, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local DIED = 1000 -- ServerTime of the splat
local ROTATION_DELAY = 5 -- (Chat 40) the wave H rotation modes' respawn timer
local GRACE = RULES.AutoGrace -- (2026-10-11) the automatic respawn comes this long after the countdown's 0

-- (2026-10-17) Figma "DeathScreen" (486:474), parked as Drafts.SplattedScreen_Deathscreen when the InkShot death screen
-- went live; before that swap, the live template (when it isn't the InkShot one).
local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Deathscreen") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local found = if folder ~= nil then folder:FindFirstChild("SplattedScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") and found:GetAttribute("Layout") ~= "InkShot" then found else nil
end

-- (2026-10-06) Group 310, parked in Drafts when DeathScreen went live.
local function group310(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local found = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Group310") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- (2026-10-09) A copy of the live template with MotionStyle = "Goo" (the rollback switch).
local function gooTemplate(): ScreenGui?
	local live = template()
	if live == nil then
		return nil
	end
	local copy = live:Clone()
	copy:SetAttribute("MotionStyle", "Goo")
	return copy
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
local function rig(withRequest: boolean?, source: (() -> ScreenGui?)?, authoredOverride: ScreenGui?): (DeathScreen.DeathScreen, Folder, { number }, Log)
	local host = Instance.new("Folder")
	host.Name = "SplattedScreenSpec"
	local authored = authoredOverride or template()
	local gui: ScreenGui? = if authored ~= nil then ScreenCloner.CloneScreen(authored, host, 22) else nil
	if gui ~= nil then
		gui.Name = "SplattedScreen" -- (the parked Group 310 copy answers to the live name too)
	end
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
		RespawnAt = DIED + ROTATION_DELAY + GRACE, -- (2026-10-11) the automatic respawn
		ReadyAt = DIED + ROTATION_DELAY, -- the countdown's 0: RESPAWN NOW
		DiedAt = DIED,
		KillerUserId = 156,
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

		t.it("(2026-10-06) words the Deathscreen label under the countdown: Respawn, Respawn Now, Respawning...", function()
			t.expect(DeathScreen.respawnLabelText("Waiting", false)).toBe("Respawn")
			t.expect(DeathScreen.respawnLabelText("Hidden", false)).toBe("Respawn")
			t.expect(DeathScreen.respawnLabelText("Ready", false)).toBe("Respawn Now")
			t.expect(DeathScreen.respawnLabelText("Ready", true)).toBe("Respawning...")
			t.expect(DeathScreen.respawnLabelText("Waiting", true)).toBe("Respawning...")
		end)

		t.it("(2026-10-11) RESPAWN NOW turns ready when the 5 s countdown ends; the automatic respawn is 5 s later", function()
			t.expect((RULES :: any).MinDelay).toBeNil()
			t.expect(GRACE).toBe(5)
			local splat = info()
			t.expect(DeathScreen.respawnNowState(splat, DIED + 2.5)).toBe("Waiting") -- the old early window
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY - 0.01)).toBe("Waiting")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY)).toBe("Ready")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY + GRACE - 0.5)).toBe("Ready")
			t.expect((splat.RespawnAt :: number) - (splat.ReadyAt :: number)).toBe(GRACE)
		end)

		t.it("(2026-10-11) the ready time: ReadyAt, else RespawnAt (no grace); never after the automatic respawn", function()
			local splat = info()
			t.expect(DeathScreen.readyTime(splat)).toBe(DIED + ROTATION_DELAY)
			splat.ReadyAt = nil
			t.expect(DeathScreen.readyTime(splat)).toBe(DIED + ROTATION_DELAY + GRACE)
			splat.ReadyAt = 0 / 0
			t.expect(DeathScreen.readyTime(splat)).toBe(DIED + ROTATION_DELAY + GRACE)
			splat.ReadyAt = DIED + 99
			t.expect(DeathScreen.readyTime(splat)).toBe(DIED + ROTATION_DELAY + GRACE)
			splat.RespawnAt = nil
			t.expect(DeathScreen.readyTime(splat)).toBeNil()
			t.expect(DeathScreen.readyTime(nil)).toBeNil()
		end)

		t.it("(2026-10-11) words the auto respawn line: only while ready, counting down to the automatic respawn", function()
			local splat = info()
			local ready = DIED + ROTATION_DELAY
			t.expect(DeathScreen.autoRespawnText(splat, ready - 0.1, "Waiting", false)).toBe("")
			t.expect(DeathScreen.autoRespawnText(splat, ready, "Ready", false)).toBe("Auto respawn in 5")
			t.expect(DeathScreen.autoRespawnText(splat, ready + 0.01, "Ready", false)).toBe("Auto respawn in 5")
			t.expect(DeathScreen.autoRespawnText(splat, ready + 2.3, "Ready", false)).toBe("Auto respawn in 3")
			t.expect(DeathScreen.autoRespawnText(splat, ready + GRACE - 0.5, "Ready", false)).toBe("Auto respawn in 1")
			t.expect(DeathScreen.autoRespawnText(splat, ready + 1, "Ready", true)).toBe("") -- asked for / under way
			t.expect(DeathScreen.autoRespawnText(splat, ready + 1, "Hidden", false)).toBe("")
			local noGrace = info()
			noGrace.ReadyAt = nil -- a bot's timing, or an older server: no line
			t.expect(DeathScreen.autoRespawnText(noGrace, ready + 1, "Ready", false)).toBe("")
			t.expect(DeathScreen.autoRespawnText(nil, ready, "Ready", false)).toBe("")
		end)

		t.it("(2026-10-07) the Deathscreen goo: covered, pops open, overshoots, settles, then creeps in until the respawn", function()
			local total = ROTATION_DELAY
			t.expect(DeathScreen.gooScale(0, total)).toBe(0)
			t.expect(DeathScreen.gooScale(0.07, total)).toBe(0)
			-- a third of the frame 0.05 s after the hold, then it grows past the frame and settles on it
			t.expect(DeathScreen.gooScale(0.13, total)).toBeCloseTo(0.33, 1e-6)
			local peak = 0
			for i = 0, 40 do
				peak = math.max(peak, DeathScreen.gooScale(0.13 + i * 0.01, total))
			end
			t.expect(peak > 1.02 and peak < 1.05).toBe(true)
			t.expect(DeathScreen.gooScale(0.68, total)).toBeCloseTo(1, 1e-6)
			-- it only grows while opening
			local previous = -1
			for i = 0, 40 do
				local scale = DeathScreen.gooScale(0.08 + i * 0.01, total)
				t.expect(scale >= previous - 1e-9).toBe(true)
				previous = scale
			end
			-- by the respawn the frame has closed in a little (a wobble of a few thousandths on top)
			t.expect(math.abs(DeathScreen.gooScale(total, total) - 0.95) < 0.006).toBe(true)
			t.expect(math.abs(DeathScreen.gooScale(2.5, total) - 1) < 0.05).toBe(true)
			-- the drips hang as drawn, then stretch steadily by their Grow until the respawn
			t.expect(DeathScreen.gooDripLength(0.3, 0.6, total, 200, 50)).toBe(1)
			t.expect(DeathScreen.gooDripLength(0.6 + (total - 0.6) / 2, 0.6, total, 200, 50)).toBeCloseTo(3, 1e-9)
			t.expect(DeathScreen.gooDripLength(total, 0.6, total, 200, 50)).toBeCloseTo(5, 1e-9)
			t.expect(DeathScreen.gooDripLength(60, 0.6, total, 200, 50)).toBeCloseTo(5, 1e-9)
		end)

		t.it("(2026-10-09) the Splat motion: the hit covers, the border slams in from the edges, at rest without overshoot", function()
			-- the border: off the screen's edges at first, in by (0.02 + 0.14) plan s, never inside its place
			t.expect(DeathScreen.splatFrame(0)).toBeCloseTo(1.3, 1e-9)
			t.expect(DeathScreen.splatFrame(InkSplat.scaled(0.16))).toBe(1)
			local previous = math.huge
			for i = 0, 40 do
				local scale = DeathScreen.splatFrame(InkSplat.scaled(0.16) * i / 40)
				t.expect(scale >= 1 - 1e-9).toBe(true)
				t.expect(scale <= previous + 1e-9).toBe(true)
				previous = scale
			end
			t.expect(DeathScreen.splatFrame(0.1, true)).toBe(1) -- reduced motion: in place at once
			-- the hit: lands over the screen, then blows off (bigger, fading) by 0.32 plan s
			local _, landed = DeathScreen.splatHit(InkSplat.scaled(0.07))
			t.expect(landed > 0.9).toBe(true)
			local grown, fading = DeathScreen.splatHit(InkSplat.scaled(0.2))
			t.expect(grown > 1 and fading < landed).toBe(true)
			local _, gone = DeathScreen.splatHit(InkSplat.scaled(0.33))
			t.expect(gone).toBe(0)
			-- the card is in by about 1.1 plan s (x4), no idle motion after
			t.expect(math.abs(DeathScreen.entranceEnd() - InkSplat.scaled(1.09)) < 1e-6).toBe(true)
		end)

		t.it("(2026-10-09) a drip drips for real: stretches, its drop lets go and falls, a new drop swells, again", function()
			local start, key = 0.6, 0.37
			local length, bulb, fallAge = DeathScreen.dripCycle(0.3, start, key)
			t.expect(length).toBe(1) -- hangs as drawn before its start
			t.expect(bulb).toBe(1)
			t.expect(fallAge).toBeNil()
			-- it stretches, slowly then faster, with its drop on
			local longest, letGo = 1, nil :: number?
			local previous = 1
			local t0 = start
			while t0 < start + 6 do
				local g, b, age = DeathScreen.dripCycle(t0, start, key)
				if letGo == nil and age ~= nil then
					letGo = t0
					t.expect(b < 0.05).toBe(true) -- the drop has just gone
				end
				if letGo == nil then
					t.expect(g >= previous - 1e-9).toBe(true)
					longest = math.max(longest, g)
				end
				previous = g
				t0 += 0.01
			end
			t.expect(letGo ~= nil).toBe(true)
			t.expect(longest > 1.4).toBe(true)
			-- the stem snaps back shorter than drawn, then a new drop swells and it hangs as drawn again
			local at = letGo :: number
			local snapped = DeathScreen.dripCycle(at + 0.14, start, key)
			t.expect(snapped < 0.9).toBe(true)
			local _, swelling = DeathScreen.dripCycle(at + 0.14 + 0.3, start, key)
			t.expect(swelling > 0.2 and swelling < 1).toBe(true)
			local rested, full = DeathScreen.dripCycle(at + 0.14 + 0.6 + 0.05, start, key)
			t.expect(rested).toBeCloseTo(1, 1e-6)
			t.expect(full).toBe(1)
			-- the let-go drop falls faster and faster
			local d1 = DeathScreen.dropFall(0.2)
			local d2 = DeathScreen.dropFall(0.4)
			t.expect(d2 - d1 > d1).toBe(true)
			-- every drip has its own rhythm
			local _, _, other = DeathScreen.dripCycle(at, start, 0.81)
			local _, _, mine = DeathScreen.dripCycle(at, start, key)
			t.expect(other ~= mine).toBe(true)
		end)

		t.it("drips grow at a steady speed up to their stretch limit", function()
			t.expect(DeathScreen.dripLength(0.1, 0.3, 50, 100, 2.5)).toBe(0)
			t.expect(DeathScreen.dripLength(1.3, 0.3, 50, 100, 2.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(DeathScreen.dripLength(4.3, 0.3, 50, 100, 2.5)).toBeCloseTo(2, 1e-9)
			t.expect(DeathScreen.dripLength(60, 0.3, 50, 100, 2.5)).toBe(2.5)
		end)

		t.it("(2026-10-11) arms RESPAWN NOW at the countdown's 0 and drops it when the automatic respawn is about to come", function()
			local splat = info()
			t.expect(DeathScreen.respawnNowState(nil, DIED)).toBe("Hidden")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY - 0.1)).toBe("Waiting")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY + 0.1)).toBe("Ready")
			t.expect(DeathScreen.respawnNowState(splat, DIED + ROTATION_DELAY + GRACE - RULES.MinRemaining / 2)).toBe("Hidden")
			local noTimer = info()
			noTimer.RespawnAt = nil
			t.expect(DeathScreen.respawnNowState(noTimer, DIED + 3)).toBe("Hidden")
			t.expect(DeathScreen.respawnNowState(splat, DIED + 3, { Enabled = false, MinRemaining = 0 })).toBe("Hidden")
			-- no grace (ReadyAt = RespawnAt): never usable, the timer respawns at the countdown's 0
			local noGrace = info()
			noGrace.ReadyAt = nil
			noGrace.RespawnAt = DIED + ROTATION_DELAY
			t.expect(DeathScreen.respawnNowState(noGrace, DIED + 3)).toBe("Waiting")
			t.expect(DeathScreen.respawnNowState(noGrace, DIED + ROTATION_DELAY - 0.1)).toBe("Hidden")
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
		t.it("the Deathscreen template (Figma DeathScreen, parked since 2026-10-17) has every part the screen drives", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			local screen = node(gui, "Screen")
			for _, path in {
				"Border.TileR0C0.Shine",
				"Border.TileR2C2.Shine",
				"SplatCard.Splat.Shine",
				"SplatCard.Droplet.Shine",
				"SplatCard.SplattedBy",
				"SplatCard.KillerName.Text",
				"SplatCard.AvatarWell.AvatarClip.Photo",
				"SplatCard.AvatarWell.AvatarClip.Glyph",
				"SplatCard.Countdown.Well.Seconds",
				"SplatCard.RespawnLabel",
				"SuperJumpHint.Pill.Outline.HoldLabel",
				"SuperJumpHint.TabKey.Keycap.Key",
			} do
				if node(screen, path) == nil then
					t.fail("the template is missing Screen." .. path)
				end
			end
			t.expect(node(screen, "InkBorder")).toBeNil()
			t.expect(type((node(screen, "Border") :: Instance):GetAttribute("BaseShade"))).toBe("number")
			for _, path in { "SplatCard.Splat", "SplatCard.Droplet" } do
				t.expect((node(screen, path) :: Instance):GetAttribute("InkTint")).toBe(true)
			end
			for _, tile in (node(screen, "Border") :: Instance):GetChildren() do
				if tile:IsA("ImageLabel") then
					t.expect((tile:FindFirstChild("Shine") :: Instance):GetAttribute("NoTint")).toBe(true)
				end
			end
			-- the user's rule for imports: every GuiObject anchored at its centre
			for _, d in (gui :: ScreenGui):GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
			-- Group 310 is parked, not deleted
			t.expect(group310()).never.toBeNil()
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
			t.expect(screen:Inspect().Layout).toBe("Deathscreen")
			-- the flood panels sit between the border and the card (one gui)
			local border = node(gui, "Screen.Border") :: GuiObject
			local panel = node(gui, "Screen.FloodTop") :: GuiObject
			local banner = node(gui, "Screen.SplatCard") :: GuiObject
			local hint = node(gui, "Screen.SuperJumpHint") :: GuiObject
			t.expect(panel.ZIndex).toBeGreaterThan(border.ZIndex)
			t.expect(panel.ZIndex).toBeLessThan(banner.ZIndex)
			t.expect(panel.ZIndex).toBeLessThan(hint.ZIndex)
			screen:Show(info(), 0)
			at(screen, 0.3)
			t.expect(gui.Enabled).toBe(true)
			screen:Destroy()
			t.expect(gui.Parent).toBe(host)
			t.expect(gui.Enabled).toBe(false)
			host:Destroy()
		end)

		t.it("(2026-10-09) the border's drips drip in the killer's ink: drops let go and fall (highlights stay white)", function()
			local screen, host = rig()
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			local drips = node(gui, "Screen.Border.Drips") :: Frame
			t.expect(drips).never.toBeNil()
			if drips == nil then
				cleanup(screen, host)
				return
			end
			local tints, shines = {}, {}
			for _, image in drips:GetChildren() do
				if image:IsA("ImageLabel") and image:GetAttribute("FallOf") == nil then -- (2026-10-09: not the falling drops)
					t.expect(type(image:GetAttribute("Grow"))).toBe("number")
					t.expect(image.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
					if image:GetAttribute("NoTint") == true then
						table.insert(shines, image)
					else
						table.insert(tints, image)
					end
				end
			end
			t.expect(#tints > 0 and #tints == #shines).toBe(true)
			screen:Show(info(), 0)
			at(screen, 0.3)
			local first = tints[1]
			local top = first.Position.Y.Scale - first.Size.Y.Scale * first.AnchorPoint.Y
			local restHeight = first.Size.Y.Scale
			t.expect((node(first, "InkStem") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(shines[1], "InkStem") :: ImageLabel).ImageColor3).toBe(WHITE)
			-- until the respawn: it stretches (its top where it was) and drops let go and fall down the screen
			local longest, falls, fallY = 1, 0, nil :: number?
			local fall = node(drips, first.Name .. "Fall") :: ImageLabel
			local shineFall = node(drips, shines[1].Name .. "Fall") :: ImageLabel
			t.expect(fall).never.toBeNil()
			local fell = false
			for i = 0, math.floor((ROTATION_DELAY - 0.4) * 30) do
				at(screen, 0.3 + i / 30)
				longest = math.max(longest, first.Size.Y.Scale / restHeight)
				if math.abs(first.AnchorPoint.Y - 0.5) < 1e-6 then
					-- stretching: its top stays put (after a drop lets go it pulls up behind the band for a moment)
					t.expect(first.Position.Y.Scale - first.Size.Y.Scale * first.AnchorPoint.Y).toBeCloseTo(top, 1e-6)
				end
				falls = math.max(falls, screen:Inspect().Falling :: number)
				if fall ~= nil and fall.Visible then
					if fallY ~= nil and fall.Position.Y.Scale > (fallY :: number) then
						fell = true -- it moves down
					end
					fallY = fall.Position.Y.Scale
				end
			end
			t.expect(longest > 1.4).toBe(true)
			t.expect(falls > 0).toBe(true)
			t.expect(fell).toBe(true)
			t.expect(fall.ImageColor3).toBe(MAGENTA)
			t.expect(shineFall.ImageColor3).toBe(WHITE)
			cleanup(screen, host)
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
		t.it("(2026-10-09) the killer's ink hits the screen, the border slams in, and the card is painted with it", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			at(screen, InkSplat.scaled(0.05)) -- the hit covers the screen, the border is still outside the edges
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Motion).toBe("Splat")
			t.expect((view.Hit :: number) > 0.9).toBe(true)
			t.expect(view.Flood > 1).toBe(true)
			t.expect(view.InkColor).toBe(MAGENTA)
			t.expect(screen:GetTint() > 0).toBe(true) -- (fully in by 0.3 s, checked below)
			local hit = node(host, "SplattedScreen.Screen.InkHit") :: ImageLabel
			t.expect(hit.Visible).toBe(true)
			t.expect(hit.ImageColor3).toBe(MAGENTA)
			local top = node(host, "SplattedScreen.Screen.FloodTop") :: Frame
			t.expect(top.Visible).toBe(false) -- no flood panels: the border comes in from outside
			-- white art in the killer's ink; the highlights stay white
			local tile = node(host, "SplattedScreen.Screen.Border.TileR0C0") :: ImageLabel
			t.expect(tile.ImageColor3).toBe(MAGENTA)
			t.expect((node(tile, "Shine") :: ImageLabel).ImageColor3).toBe(WHITE)
			local banner = node(host, "SplattedScreen.Screen.SplatCard") :: Frame
			t.expect((node(banner, "Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(banner, "Droplet") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(banner, "Splat.Shine") :: ImageLabel).ImageColor3).toBe(WHITE)
			t.expect((node(banner, "KillerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect((node(banner, "KillerName.Shadow") :: TextLabel).Text).toBe("Juno")
			-- the killer's headshot in the round well
			local photo = node(banner, "AvatarWell.AvatarClip.Photo") :: ImageLabel
			t.expect(photo.Visible).toBe(true)
			t.expect(photo.Image).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect((node(banner, "AvatarWell.AvatarClip.Glyph") :: GuiObject).Visible).toBe(false)
			t.expect(view.Avatar).toBe(photo.Image)
			-- the border is in place, the hit has blown off, the name has stamped (and nothing creeps)
			at(screen, InkSplat.scaled(0.4))
			t.expect(screen:Inspect().Flood).toBe(1)
			t.expect(screen:Inspect().Hit).toBe(0)
			t.expect(hit.Visible).toBe(false)
			t.expect(screen:GetTint()).toBe(1)
			t.expect(top.Visible).toBe(false)
			t.expect(banner.Visible).toBe(true)
			t.expect((node(banner, "KillerName.Text") :: TextLabel).TextTransparency).toBe(0)
			t.expect((screen:Inspect().Droplets :: number) >= 0).toBe(true)
			at(screen, ROTATION_DELAY - 0.2)
			t.expect(screen:Inspect().Flood).toBe(1)
			cleanup(screen, host)
		end)

		t.it("(2026-10-12) plays in full with Roblox's Reduce Motion on (FullMotion); FullMotion = false honours it", function()
			local live = template()
			t.expect(live).never.toBeNil()
			if live == nil then
				return
			end
			t.expect(live:GetAttribute("FullMotion")).toBe(true)
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				-- the live template: the hit covers the screen and the drips' drops let go and fall, as without it
				local screen, host = rig()
				screen:Show(info(), 0)
				at(screen, InkSplat.scaled(0.05))
				t.expect((screen:Inspect().Hit :: number) > 0.9).toBe(true)
				local falls = 0
				for i = 0, math.floor((ROTATION_DELAY - 0.4) * 30) do
					at(screen, 0.3 + i / 30)
					falls = math.max(falls, screen:Inspect().Falling :: number)
				end
				t.expect(falls > 0).toBe(true)
				cleanup(screen, host)
				-- FullMotion = false (the rollback): the setting is honoured again, the drips hang as drawn
				local copy = live:Clone()
				copy:SetAttribute("FullMotion", false)
				local still, stillHost = rig(nil, nil, copy)
				still:Show(info(), 0)
				local stillFalls = 0
				for i = 0, math.floor((ROTATION_DELAY - 0.4) * 30) do
					at(still, 0.3 + i / 30)
					stillFalls = math.max(stillFalls, still:Inspect().Falling :: number)
				end
				t.expect(stillFalls).toBe(0)
				cleanup(still, stillHost)
				copy:Destroy()
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("(2026-10-09) MotionStyle = Goo brings back the goo: covered at once, the hole opens, the frame creeps", function()
			local copy = gooTemplate()
			if copy == nil then
				t.fail("StarterGui.UI.SplattedScreen is missing")
				return
			end
			local screen, host = rig(true, nil, copy)
			screen:Show(info(), 0)
			at(screen, 0.05)
			t.expect(screen:Inspect().Motion).toBe("Goo")
			t.expect(screen:Inspect().Flood).toBe(0)
			local top = node(host, "SplattedScreen.Screen.FloodTop") :: Frame
			t.expect(top.Visible).toBe(true)
			local shade = (node(host, "SplattedScreen.Screen.Border") :: Instance):GetAttribute("BaseShade") :: number
			t.expect(top.BackgroundColor3).toBe(Color3.new(MAGENTA.R * shade, MAGENTA.G * shade, MAGENTA.B * shade))
			t.expect(node(host, "SplattedScreen.Screen.InkHit")).toBeNil()
			at(screen, TIME.FloodHold + TIME.FloodRecede + 0.3)
			t.expect(math.abs(screen:Inspect().Flood - 1) < 0.02).toBe(true)
			at(screen, ROTATION_DELAY - 0.05)
			t.expect(screen:Inspect().Flood < 0.97).toBe(true) -- it crept in
			cleanup(screen, host)
			copy:Destroy()
		end)

		t.it("shows the person icon when the killer has no avatar (the sea, enemy ink)", function()
			local screen, host = rig()
			local sea = info()
			sea.KillerName = nil
			sea.KillerUserId = nil
			sea.SourceKind = "Environment"
			screen:Show(sea, 0)
			at(screen, 1)
			local banner = node(host, "SplattedScreen.Screen.SplatCard") :: Frame
			t.expect((node(banner, "AvatarWell.AvatarClip.Photo") :: GuiObject).Visible).toBe(false)
			t.expect((node(banner, "AvatarWell.AvatarClip.Glyph") :: GuiObject).Visible).toBe(true)
			t.expect((node(banner, "KillerName.Text") :: TextLabel).Text).toBe("The sea")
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
			t.expect((node(host, "SplattedScreen.Screen.SplatCard.Countdown.Well.Seconds") :: TextLabel).Text).toBe("GO")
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
			again.ReadyAt = DIED + 7 + ROTATION_DELAY
			again.RespawnAt = DIED + 7 + ROTATION_DELAY + GRACE
			screen:Show(again, 7)
			at(screen, 7.05, 7.05)
			t.expect(screen:IsShowing()).toBe(true)
			t.expect(screen:Inspect().InkColor).toBe(BLUE)
			t.expect((screen:Inspect().Hit :: number) > 0).toBe(true) -- (2026-10-09) hit again, just after the new splat
			t.expect(screen:Inspect().Flood > 1).toBe(true)
			t.expect(screen:Inspect().RespawnNow).toBe("Waiting")
			t.expect(screen:Inspect().ReadyAt).toBeNil()
			cleanup(screen, host)
		end)
	end)

	t.describe("SplattedScreen RESPAWN NOW", function()
		t.it("(2026-10-11) dims Respawn while the countdown runs, then a green Respawn Now; one request per press", function()
			local screen, host, requests = rig()
			screen:Show(info(), 0)
			local early = ROTATION_DELAY - 0.5
			at(screen, early)
			local waiting = screen:Inspect()
			t.expect(waiting.RespawnNow).toBe("Waiting")
			t.expect(waiting.ButtonText).toBe("Respawn")
			t.expect(waiting.ReadyAt).toBeNil()
			t.expect(screen:WantsCursor()).toBe(true)
			t.expect(screen:TryRespawnNow(early)).toBe(false)
			t.expect(#requests).toBe(0)
			local card = node(host, "SplattedScreen.Screen.SplatCard") :: GuiObject
			local label = node(card, "RespawnLabel") :: TextLabel
			local button = node(card, "Countdown.RespawnButton") :: GuiButton
			t.expect(label.Text).toBe("Respawn")
			t.expect(label.TextColor3).toBe(WHITE)
			t.expect(button.Active).toBe(false)
			t.expect(waiting.AutoText).toBe("") -- (2026-10-11) no auto line while counting
			local ready = ROTATION_DELAY + 0.05
			at(screen, ready)
			local armed = screen:Inspect()
			t.expect(armed.RespawnNow).toBe("Ready")
			t.expect(armed.ButtonText).toBe("Respawn Now")
			t.expect(armed.ReadyAt).toBe(ready) -- the pop + ready cue start here
			t.expect(label.Text).toBe("Respawn Now")
			t.expect(label.TextColor3).toBe(DeathScreen.buttonFace("Ready")) -- green (nothing pressed yet: no flash)
			t.expect(button.Active).toBe(true)
			t.expect(armed.Count).toBe("GO") -- the countdown has reached 0 just as the button turned green
			t.expect(armed.AutoText).toBe("Auto respawn in 5")
			t.expect(screen:TryRespawnNow(ready)).toBe(true)
			t.expect(#requests).toBe(1)
			t.expect(screen:TryRespawnNow(ready + 0.2)).toBe(false) -- still waiting for the server
			t.expect(#requests).toBe(1)
			at(screen, ready + 0.3)
			t.expect(label.Text).toBe("Respawning...")
			t.expect(button.Active).toBe(false)
			t.expect(screen:Inspect().AutoText).toBe("") -- asked for: the auto line goes
			-- an unanswered request re-arms (2 s later, still before the timer's last MinRemaining)
			at(screen, ready + 2.05)
			t.expect(screen:Inspect().Pending).toBe(false)
			t.expect(screen:TryRespawnNow(ready + 2.05)).toBe(true)
			t.expect(#requests).toBe(2)
			cleanup(screen, host)
		end)

		t.it("(Chat 40) takes no press while the respawn transition is under way", function()
			local screen, host, requests, log = rig()
			screen:Show(info(), 0)
			local ready = ROTATION_DELAY + 0.3
			at(screen, ready)
			log.CanRespawn = false -- the timer's splatter started (MatchHud RespawnFlow)
			at(screen, ready + 0.05)
			t.expect(screen:Inspect().ButtonText).toBe("Respawning...")
			t.expect((node(host, "SplattedScreen.Screen.SplatCard.Countdown.RespawnButton") :: GuiButton).Active).toBe(false)
			t.expect(screen:TryRespawnNow(ready + 0.05)).toBe(false)
			t.expect(#requests).toBe(0)
			-- the timer's last moments under the incoming splats: the label keeps saying so
			at(screen, ROTATION_DELAY + GRACE - 0.1)
			t.expect(screen:Inspect().ButtonText).toBe("Respawning...")
			t.expect(screen:Inspect().AutoText).toBe("")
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
			t.expect((node(host, "SplattedScreen.Screen.SplatCard.RespawnLabel") :: TextLabel).Text).toBe("Respawn")
			t.expect((node(host, "SplattedScreen.Screen.SplatCard.Countdown.RespawnButton") :: GuiButton).Active).toBe(false)
			screen:Show(info(), 3)
			at(screen, 3 + ROTATION_DELAY + 0.2, ROTATION_DELAY + 0.2)
			t.expect(screen:Inspect().RespawnNow).toBe("Ready")
			t.expect(screen:TryRespawnNow(nil)).toBe(false)
			t.expect(#requests).toBe(0)
			cleanup(screen, host)
		end)

		t.it("(2026-10-11) shows Auto respawn in n under the label during the grace, in the card, hidden otherwise", function()
			local screen, host, requests, log = rig()
			local card = node(host, "SplattedScreen.Screen.SplatCard") :: GuiObject
			local line = node(card, "AutoRespawn") :: TextLabel
			local label = node(card, "RespawnLabel") :: TextLabel
			t.expect(line).never.toBeNil()
			t.expect(line:IsA("TextLabel")).toBe(true)
			t.expect(line.FontFace.Family).toBe(label.FontFace.Family)
			t.expect(line.Position.X.Scale).toBeCloseTo(label.Position.X.Scale, 1e-6)
			t.expect(line.Position.Y.Scale > label.Position.Y.Scale + label.Size.Y.Scale / 2).toBe(true) -- under it
			t.expect(line.Size.Y.Scale < label.Size.Y.Scale).toBe(true) -- smaller
			screen:Show(info(), 0)
			at(screen, 2)
			t.expect(line.Visible).toBe(false)
			at(screen, ROTATION_DELAY + 0.05)
			t.expect(line.Visible).toBe(true)
			t.expect(line.Text).toBe("Auto respawn in 5")
			at(screen, ROTATION_DELAY + 2.4)
			t.expect(line.Text).toBe("Auto respawn in 3")
			t.expect(screen:Inspect().AutoText).toBe("Auto respawn in 3")
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-6) -- faded in
			-- the timer's cover starts (MatchHud RespawnFlow): the line goes, the label says Respawning...
			log.CanRespawn = false
			at(screen, ROTATION_DELAY + GRACE - 1.2)
			t.expect(line.Visible).toBe(false)
			t.expect(screen:Inspect().ButtonText).toBe("Respawning...")
			t.expect(#requests).toBe(0)
			-- a new splat starts without it
			screen:Hide(true)
			log.CanRespawn = true
			local again = info()
			again.DiedAt = DIED + 20
			again.ReadyAt = DIED + 20 + ROTATION_DELAY
			again.RespawnAt = DIED + 20 + ROTATION_DELAY + GRACE
			screen:Show(again, 20)
			t.expect(line.Visible).toBe(false)
			at(screen, 21, 21)
			t.expect(line.Visible).toBe(false)
			t.expect(screen:Inspect().AutoText).toBe("")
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

		t.it("shows the device's keys: the Jump key on the countdown once usable, the map key on the hint", function()
			local screen, host = rig()
			local pad = Catalog.key("Gamepad", "Jump")
			screen:SetRespawnKey(pad)
			screen:Show(info(), 0)
			at(screen, 1)
			local cap = node(host, "SplattedScreen.Screen.SplatCard.Countdown.RespawnKey") :: GuiObject
			t.expect(cap).never.toBeNil()
			t.expect(cap.Visible).toBe(false) -- not usable yet
			at(screen, ROTATION_DELAY + 0.1)
			t.expect(cap.Visible).toBe(true)
			t.expect((cap:FindFirstChild("Key", true) :: TextLabel).Text).toBe(pad)
			screen:SetRespawnKey("")
			at(screen, ROTATION_DELAY + 0.2)
			t.expect(cap.Visible).toBe(false) -- touch: no key, tap the countdown
			screen:SetHintKey("")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.Pill.Outline.HoldLabel") :: TextLabel).Text).toBe("Tap")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.TabKey.Keycap.Key") :: TextLabel).Text).toBe("MAP")
			screen:SetHintKey("TAB")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.Pill.Outline.HoldLabel") :: TextLabel).Text).toBe("Hold")
			t.expect((node(host, "SplattedScreen.Screen.SuperJumpHint.TabKey.Keycap.Key") :: TextLabel).Text).toBe("TAB")
			cleanup(screen, host)
		end)
	end)

	-- (2026-10-08, user request: "when a user gets killed tween/animate the spectating UI")
	-- (2026-10-09) The Splat motion: every part lands like ink (InkSplat, 1/4 speed) and then sits still.
	t.describe("SplattedScreen entrance", function()
		t.it("(2026-10-09) lands the card part by part: splat, name, tag, droplet, wells, label, hint; still once in", function()
			local roles = { "Splat", "Name", "Tag", "Droplet", "Avatar", "Countdown", "Label", "Hint" }
			local starts: { [string]: number } = {}
			for _, role in roles do
				local at = 0
				while DeathScreen.cardMotion(role, at).Alpha <= 0 and at < 8 do
					at += 0.01
				end
				starts[role] = at
			end
			t.expect(starts.Splat < starts.Name).toBe(true)
			t.expect(starts.Name < starts.Tag).toBe(true)
			t.expect(starts.Tag < starts.Avatar).toBe(true)
			t.expect(starts.Avatar < starts.Countdown).toBe(true)
			t.expect(starts.Countdown < starts.Label).toBe(true)
			t.expect(starts.Label < starts.Hint).toBe(true)
			t.expect(math.abs(starts.Splat - InkSplat.scaled(0.18)) < 0.02).toBe(true)
			-- the moves: the splat lands from small to one overshoot, the name and the tag stamp down from big, the
			-- wells land turning in, the droplet pops onto its spot (it never travels)
			local landing = InkSplat.scaled(0.18)
			t.expect(DeathScreen.cardMotion("Splat", landing + 0.01).Scale < 0.5).toBe(true)
			local peak = 0
			for i = 0, 100 do
				peak = math.max(peak, DeathScreen.cardMotion("Splat", landing + i * 0.01).Scale)
			end
			t.expect(math.abs(peak - 1.12) < 0.01).toBe(true)
			t.expect(DeathScreen.cardMotion("Name", InkSplat.scaled(0.28) + 0.01).Scale > 1.7).toBe(true)
			t.expect(DeathScreen.cardMotion("Tag", InkSplat.scaled(0.36) + 0.01).Scale > 1.4).toBe(true)
			local avatar = DeathScreen.cardMotion("Avatar", InkSplat.scaled(0.44) + 0.01)
			t.expect(avatar.Scale < 0.7 and avatar.Rotation < -6).toBe(true)
			t.expect(DeathScreen.cardMotion("Countdown", InkSplat.scaled(0.5) + 0.01).Rotation > 6).toBe(true)
			t.expect(DeathScreen.cardMotion("Droplet", InkSplat.scaled(0.4) + 0.01).Scale < 0.3).toBe(true)
			t.expect(DeathScreen.cardMotion("Droplet", InkSplat.scaled(0.4) + 0.01).Travel).toBe(1)
			t.expect(DeathScreen.cardMotion("Hint", InkSplat.scaled(0.85) + 0.01).Scale < 0.7).toBe(true)
			-- once in: exactly home, no idle motion
			for _, role in roles do
				for _, at in { DeathScreen.entranceEnd(), DeathScreen.entranceEnd() + 1.3, 9 } do
					local motion = DeathScreen.cardMotion(role, at)
					t.expect(motion.Alpha).toBe(1)
					t.expect(math.abs(motion.Scale - 1) < 1e-6).toBe(true)
					t.expect(math.abs(motion.X) + math.abs(motion.Y) < 1e-6).toBe(true)
					t.expect(math.abs(motion.Rotation) < 1e-6).toBe(true)
					t.expect(motion.Travel).toBe(1)
				end
			end
			-- reduced motion: no movement, plain fades in the same order
			local calm = DeathScreen.cardMotion("Avatar", InkSplat.scaled(0.44) + 0.2, true)
			t.expect(calm.X).toBe(0)
			t.expect(calm.Rotation).toBe(0)
			t.expect(calm.Scale).toBe(1)
			t.expect(calm.Alpha > 0 and calm.Alpha <= 1).toBe(true)
			t.expect(DeathScreen.cardMotion("Hint", 0.5, true).Alpha).toBe(0)
		end)

		t.it("(MotionStyle Goo) the 2026-10-08 jelly entrance and idle still play", function()
			local starts: { [string]: number } = {}
			for _, role in { "Splat", "Name", "Tag", "Avatar", "Countdown", "Label", "Hint" } do
				local at = 0
				while DeathScreen.cardMotion(role, at, nil, "Goo").Alpha <= 0 and at < 3 do
					at += 0.01
				end
				starts[role] = at
			end
			t.expect(starts.Splat < starts.Name).toBe(true)
			t.expect(starts.Label < starts.Hint).toBe(true)
			t.expect(DeathScreen.entranceEnd("Goo") <= 1.6).toBe(true)
			local peak = 0
			for i = 0, 60 do
				peak = math.max(peak, DeathScreen.cardMotion("Splat", 0.18 + i * 0.01, nil, "Goo").Scale)
			end
			t.expect(peak > 1.1).toBe(true)
			t.expect(DeathScreen.cardMotion("Avatar", 0.52, nil, "Goo").X < -0.05).toBe(true)
			t.expect(DeathScreen.cardMotion("Droplet", 0.43, nil, "Goo").Travel < 0.3).toBe(true)
			local idle = DeathScreen.cardMotion("Splat", 4.1, nil, "Goo")
			t.expect(math.abs(idle.Scale - 1) <= 0.021).toBe(true)
		end)

		t.it("plays it on the template: parts land after the hit, all home and opaque once in, still after", function()
			local screen, host = rig()
			screen:Show(info(), 0)
			local card = node(host, "SplattedScreen.Screen.SplatCard") :: GuiObject
			local hint = node(host, "SplattedScreen.Screen.SuperJumpHint") :: GuiObject
			local authored = template() :: ScreenGui
			local function home(path: string): GuiObject
				return node(authored, "Screen." .. path) :: GuiObject
			end
			at(screen, 0.1)
			t.expect(card.Visible).toBe(false) -- the hit is still on the screen
			t.expect(screen:Inspect().Entered).toBe(false)
			at(screen, InkSplat.scaled(0.18) + 0.3)
			t.expect(card.Visible).toBe(true)
			local splatScale = node(card, "Splat.EnterScale") :: UIScale
			t.expect(splatScale ~= nil).toBe(true)
			t.expect(math.abs(splatScale.Scale - 1) > 0.01).toBe(true) -- mid-landing
			t.expect(hint.Visible).toBe(false) -- the hint comes last
			at(screen, InkSplat.scaled(0.44) + 0.12)
			local avatar = node(card, "AvatarWell") :: GuiObject
			local avatarScale = node(avatar, "EnterScale") :: UIScale
			t.expect(math.abs(avatarScale.Scale - 1) > 0.01).toBe(true) -- landing
			t.expect(math.abs(avatar.Rotation - home("SplatCard.AvatarWell").Rotation) > 1).toBe(true) -- turning in
			t.expect((node(card, "Countdown") :: GuiObject).Visible).toBe(true)
			-- once in: home, and it stays there
			local done = DeathScreen.entranceEnd() + 0.02
			for _, moment in { done, done + 0.5 } do
				at(screen, moment, math.min(moment, ROTATION_DELAY - 0.4))
				t.expect(screen:Inspect().Entered).toBe(true)
				for _, child in card:GetChildren() do
					if child:IsA("GuiObject") then
						local source = home("SplatCard." .. child.Name)
						if source ~= nil then
							t.expect(math.abs(child.Position.X.Scale - source.Position.X.Scale) <= 1e-4).toBe(true)
							t.expect(math.abs(child.Position.Y.Scale - source.Position.Y.Scale) <= 1e-4).toBe(true)
							t.expect(math.abs(child.Rotation - source.Rotation) <= 1e-3).toBe(true)
						end
						local scale = child:FindFirstChild("EnterScale")
						if scale ~= nil and scale:IsA("UIScale") then
							t.expect(math.abs(scale.Scale - 1) <= 1e-4).toBe(true)
						end
					end
				end
			end
			t.expect((node(card, "KillerName.Text") :: TextLabel).TextTransparency).toBe(0)
			t.expect(hint.Visible).toBe(true)
			t.expect(math.abs(hint.Position.Y.Scale - home("SuperJumpHint").Position.Y.Scale) <= 1e-4).toBe(true)
			-- a new splat plays it again
			screen:Hide(true)
			screen:Show(info(), 10)
			at(screen, 10.1)
			t.expect(card.Visible).toBe(false)
			t.expect(screen:Inspect().Entered).toBe(false)
			cleanup(screen, host)
		end)
	end)

	t.describe("SplattedScreen rollback", function()
		t.it("still drives the parked Group 310 screen: ink, drips, countdown badge and RESPAWN NOW button", function()
			local parked = group310()
			if parked == nil then
				t.fail("Drafts.SplattedScreen_Group310 is missing")
				return
			end
			local screen, host, requests = rig(true, nil, parked)
			t.expect(screen:Inspect().Layout).toBe("Group310")
			screen:Show(info(), 0)
			at(screen, 1)
			t.expect((node(host, "SplattedScreen.Screen.InkBorder.Border.TopLeft") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.PlayerName.Text") :: TextLabel).Text).toBe("Juno")
			t.expect(screen:Inspect().Drip :: number).toBeGreaterThan(0)
			t.expect(screen:Inspect().ButtonText).toBe("RESPAWN IN " .. math.ceil(ROTATION_DELAY - 1))
			t.expect((node(host, "SplattedScreen.Screen.SplatBanner.Badge.Count.Text") :: TextLabel).Text).toBe(tostring(math.ceil(ROTATION_DELAY - 1)))
			local ready = ROTATION_DELAY + 0.05
			at(screen, ready)
			t.expect(screen:Inspect().ButtonText).toBe("RESPAWN NOW")
			t.expect(screen:Inspect().AutoText).toBeNil() -- (2026-10-11) Group 310 has no auto line
			t.expect(screen:TryRespawnNow(ready)).toBe(true)
			t.expect(#requests).toBe(1)
			cleanup(screen, host)
		end)
	end)
end
