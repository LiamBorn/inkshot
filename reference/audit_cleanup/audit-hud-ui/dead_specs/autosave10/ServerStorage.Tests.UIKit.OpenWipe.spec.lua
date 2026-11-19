--!strict
-- UIKit/OpenWipe (2026-10-13, user request: "Whenever a user is opening a UI frame have the same spawning into a match
-- effect/animation"; reference/ui_frame_open): opening a menu plays the lobby SPAWN's splat wipe (Client/UI/SplatWipe)
-- through UiScreens.OpenWipe. The menus a player opens have ScreenPolicy's OpenWipe (the lobby screen, held overlays,
-- the showroom HUD and the round-end screens don't); the screen goes up at the cover and the hole opens on it after
-- the beat; several opens share one cover; an open while the hole opens starts a new wipe; another transition on the
-- screen (SPAWN, respawn, match end) means no wipe, and one that cuts ours short still lets the screens up; the
-- "Reveal" style starts covered (SplatWipe Skip); the switch (Enabled = false) turns it off; the ink is SPAWN's.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local SplatWipe = require(StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local OpenWipeModule = Controllers.UiScreens.OpenWipe
local OpenWipe = require(OpenWipeModule)

local BLUE = Color3.fromRGB(40, 80, 255)
local LIME = Color3.fromRGB(178, 240, 44)
local QUIET: OpenWipe.Options = { Manual = true, Hold = 0, Color = BLUE, Sound = false }

-- (2026-11-06, reference/wipe_speed) A hair past the open wipe's cover at its Speed (StepAt is real seconds; the wipe's
-- clock is real seconds x Speed, so the exact cover time can land a rounding error short).
local function coverAt(): number
	return OpenWipe.coverTime() + 1e-6
end

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- A detached clone of the live InkSplatterScreen (nil without the template).
local function screen(): ScreenGui?
	local authored = template()
	if authored == nil then
		return nil
	end
	return ScreenCloner.CloneScreen(authored, Instance.new("Folder"), 70)
end

local function part(gui: ScreenGui, name: string): GuiObject
	local wipe = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("SplatWipe") :: Instance
	return wipe:FindFirstChild(name) :: GuiObject
end

-- Runs `body` with the module's attributes set as given, then puts them back (and stops any wipe left running).
local function withAttributes(values: { [string]: any }, body: () -> ())
	local saved: { [string]: any } = {}
	for name, value in values do
		saved[name] = OpenWipeModule:GetAttribute(name)
		OpenWipeModule:SetAttribute(name, value)
	end
	local ok, problem = pcall(body)
	for name in values do
		OpenWipeModule:SetAttribute(name, saved[name])
	end
	OpenWipe.Stop()
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("OpenWipe policy", function()
		t.it("wipes the menus a player opens, not the lobby, held overlays, the showroom HUD or round-end screens", function()
			-- (2026-10-19, reference/lobby_hud_new) + the lobby's Gamemodes and Pass screens; (2026-11-08) + the party screen
			-- (2026-11-11, reference/update_list/build) + the Update List (from the top bar; its join pop passes Wipe = false)
			for _, name in { "WeaponsScreen", "InventoryScreen", "WeaponShopScreen", "MonetizationPackScreen", "SettingsScreen", "GamemodesScreen", "PassScreen", "PartyScreen", "UpdateListScreen" } do
				t.expect(ScreenPolicy.rule(name).OpenWipe).toBe(true)
			end
			for _, name in {
				"LobbyScreen",
				"LeaderboardQuestsScreen",
				"StageMapScreen",
				"GunPreviewScreen",
				"ResultsScreen",
				"MapVotingScreen",
				"JudgingScreen",
				"GameplayHUDScreen",
				"SplattedScreen",
				"QuestCompletedScreen",
				"MatchmakingScreen", -- (2026-10-20, reference/matchmaking/build) the search banner lands on its own
				"InkSplatterScreen",
			} do
				t.expect(ScreenPolicy.rule(name).OpenWipe == true).toBe(false)
			end
		end)

		t.it("ships switched on, in the full SPAWN style at 3x its pace with a short beat, in SPAWN's ink", function()
			t.expect(OpenWipe.IsEnabled()).toBe(true)
			t.expect(OpenWipe.style()).toBe("Full")
			-- (2026-11-06, user: "Opening should be a lot quicker"; reference/wipe_speed) 3x SPAWN's old pace, a 0.1 s beat
			t.expect(OpenWipe.Inspect().Hold).toBeCloseTo(0.1, 1e-9)
			t.expect(OpenWipe.speed()).toBeCloseTo(3, 1e-9)
			t.expect(OpenWipe.Inspect().Speed).toBeCloseTo(3, 1e-9)
			t.expect(OpenWipe.coverTime()).toBeCloseTo(SplatWipe.coverTime() / 3, 1e-9)
			t.expect(OpenWipe.inkColor()).toBe(LIME) -- Edit: no combatant, the lobby's lime as on SPAWN
		end)
	end)

	t.describe("OpenWipe on the InkSplatterScreen", function()
		t.it("lands SPAWN's wipe, puts the screen up at the cover, then opens the hole on it", function()
			local gui = screen()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			withAttributes({}, function()
				local covered, revealed = 0, 0
				t.expect(OpenWipe.CanOpen(gui)).toBe(true)
				local ok = OpenWipe.Open(gui, function()
					covered += 1
				end, function()
					revealed += 1
				end, QUIET)
				t.expect(ok).toBe(true)
				local handle = OpenWipe.GetHandle()
				t.expect(handle).never.toBeNil()
				if handle == nil then
					return
				end
				t.expect(gui.Enabled).toBe(true)
				t.expect((part(gui, "Cover1") :: ImageLabel).ImageColor3).toBe(BLUE)
				t.expect(handle:GetPhase()).toBe("Covering")
				-- still landing: the screen stays down
				handle:StepAt(OpenWipe.coverTime() * 0.5)
				t.expect(covered).toBe(0)
				-- covered: the screen goes up; no beat here (Hold 0): the hole starts opening on it
				handle:StepAt(coverAt())
				t.expect(covered).toBe(1)
				t.expect(revealed).toBe(1)
				t.expect(handle:GetPhase()).toBe("Clearing")
				handle:StepAt(coverAt() + SplatWipe.Hold + InkSplat.scaled(0.05) / OpenWipe.speed())
				t.expect(part(gui, "Hole").Visible).toBe(true)
				handle:StepAt(coverAt() + 5)
				t.expect(handle:IsDone()).toBe(true)
				t.expect(OpenWipe.IsPlaying()).toBe(false)
				t.expect(gui.Enabled).toBe(false)
				t.expect(covered).toBe(1)
				t.expect(revealed).toBe(1)
			end)
		end)

		t.it("holds the cover for its beat before the hole opens, as on SPAWN", function()
			local gui = screen()
			if gui == nil then
				return
			end
			withAttributes({}, function()
				local revealed = 0
				OpenWipe.Open(gui, function() end, function()
					revealed += 1
				end, { Manual = true, Hold = 0.05, Sound = false })
				local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
				handle:StepAt(coverAt())
				t.expect(handle:GetPhase()).toBe("Covered")
				t.expect(revealed).toBe(0)
				local deadline = os.clock() + 2
				while revealed == 0 and os.clock() < deadline do
					task.wait()
				end
				t.expect(revealed).toBe(1)
				t.expect(handle:GetPhase()).toBe("Clearing")
			end)
		end)

		t.it("shares one cover between opens; an open while the hole opens starts a new wipe", function()
			local gui = screen()
			if gui == nil then
				return
			end
			withAttributes({}, function()
				local played = OpenWipe.Inspect().Played
				local a, b, c = 0, 0, 0
				OpenWipe.Open(gui, function()
					a += 1
				end, nil, QUIET)
				local first = OpenWipe.GetHandle() :: SplatWipe.Handle
				OpenWipe.Open(gui, function()
					b += 1
				end, nil, QUIET)
				t.expect(OpenWipe.GetHandle()).toBe(first)
				t.expect(OpenWipe.Inspect().Opens).toBe(2)
				t.expect(OpenWipe.Inspect().Played).toBe(played + 1)
				first:StepAt(coverAt())
				t.expect(a).toBe(1)
				t.expect(b).toBe(1)
				-- the hole is opening: a new open lands a new wipe
				OpenWipe.Open(gui, function()
					c += 1
				end, nil, QUIET)
				local second = OpenWipe.GetHandle()
				t.expect(second ~= nil and second ~= first).toBe(true)
				t.expect(first:IsDone()).toBe(true)
				t.expect(OpenWipe.Inspect().Played).toBe(played + 2)
				t.expect(c).toBe(0)
				OpenWipe.Stop() -- cut short: the screen still goes up
				t.expect(c).toBe(1)
			end)
		end)

		t.it("leaves the swap to another transition on the screen; one that cuts it short still lets the screen up", function()
			local gui = screen()
			local other = screen()
			if gui == nil or other == nil then
				return
			end
			withAttributes({}, function()
				-- SPAWN's / the respawn's wipe is already running: no open wipe (it hides the swap itself)
				local foreign = SplatWipe.Play({ Screen = other, Manual = true, Sound = false })
				t.expect(OpenWipe.CanOpen(gui)).toBe(false)
				local called = 0
				t.expect(OpenWipe.Open(gui, function()
					called += 1
				end, nil, QUIET)).toBe(false)
				t.expect(called).toBe(0)
				t.expect(OpenWipe.Inspect().LastSkip).toBe("Busy")
				foreign:Cancel()
				-- ours runs, then the respawn's wipe takes the screen: our screen goes up anyway
				local covered, revealed = 0, 0
				OpenWipe.Open(gui, function()
					covered += 1
				end, function()
					revealed += 1
				end, QUIET)
				t.expect(OpenWipe.IsPlaying()).toBe(true)
				local respawn = SplatWipe.Play({ Screen = other, Manual = true, Sound = false })
				task.wait() -- (Signal handlers may run deferred)
				t.expect(covered).toBe(1)
				t.expect(revealed).toBe(1)
				t.expect(OpenWipe.IsPlaying()).toBe(false)
				respawn:Cancel()
			end)
		end)

		t.it("Reveal style: starts covered in ink (no landing) and the hole blasts open", function()
			local gui = screen()
			if gui == nil then
				return
			end
			withAttributes({ Style = "Reveal" }, function()
				local covered = 0
				OpenWipe.Open(gui, function()
					covered += 1
				end, nil, QUIET)
				local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
				t.expect(handle:IsCovered()).toBe(true)
				t.expect(part(gui, "Backdrop").BackgroundTransparency).toBe(0)
				t.expect(OpenWipe.Inspect().Style).toBe("Reveal")
				local deadline = os.clock() + 1
				while covered == 0 and os.clock() < deadline do
					task.wait()
				end
				t.expect(covered).toBe(1)
				t.expect(handle:GetPhase()).toBe("Clearing")
			end)
		end)

		t.it("does nothing when switched off (Enabled = false: the menus' old transitions)", function()
			local gui = screen()
			if gui == nil then
				return
			end
			withAttributes({ Enabled = false }, function()
				t.expect(OpenWipe.CanOpen(gui)).toBe(false)
				t.expect(OpenWipe.Open(gui, function() end, nil, QUIET)).toBe(false)
				t.expect(OpenWipe.IsPlaying()).toBe(false)
				t.expect(OpenWipe.Inspect().LastSkip).toBe("Off")
			end)
		end)

		-- (2026-11-06, user: "Opening should be a lot quicker"; reference/wipe_speed)
		t.it("plays at its Speed: covered at SPAWN's cover time / Speed, not before; a caller's Speed wins", function()
			local gui = screen()
			if gui == nil then
				return
			end
			for _, speed in { 1, 2, 3 } do
				withAttributes({ Speed = speed }, function()
					t.expect(OpenWipe.coverTime()).toBeCloseTo(SplatWipe.coverTime() / speed, 1e-9)
					local covered = 0
					OpenWipe.Open(gui, function()
						covered += 1
					end, nil, QUIET)
					local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
					handle:StepAt(SplatWipe.coverTime() / speed - 0.02)
					t.expect(covered).toBe(0)
					handle:StepAt(SplatWipe.coverTime() / speed + 1e-6)
					t.expect(covered).toBe(1)
				end)
			end
			withAttributes({ Speed = 3 }, function()
				OpenWipe.Open(gui, function() end, nil, { Manual = true, Hold = 0, Sound = false, Speed = 1 })
				local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
				handle:StepAt(SplatWipe.coverTime() / 3 + 1e-6)
				t.expect(handle:IsCovered()).toBe(false)
			end)
		end)
	end)

	t.describe("SplatWipe Skip", function()
		t.it("starts that far in: Skip = coverTime() is covered at once, the backdrop sealed", function()
			local gui = screen()
			if gui == nil then
				return
			end
			local handle = SplatWipe.Play({ Screen = gui, Manual = true, Sound = false, Skip = SplatWipe.coverTime() })
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(handle:GetPhase()).toBe("Covered")
			t.expect(part(gui, "Backdrop").BackgroundTransparency).toBe(0)
			handle:Release(SplatWipe.coverTime())
			handle:StepAt(SplatWipe.coverTime() + 5)
			t.expect(handle:IsDone()).toBe(true)
			-- no Skip: the cover still lands from the start (unchanged)
			local plain = SplatWipe.Play({ Screen = gui, Manual = true, Sound = false })
			t.expect(plain:IsCovered()).toBe(false)
			plain:Cancel()
		end)
	end)
end
