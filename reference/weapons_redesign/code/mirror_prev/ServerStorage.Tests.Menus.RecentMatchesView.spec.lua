--!strict
-- (Chat 27B) PROFILE's match list: ProfileView.RecentMatches (saved, newest first) merged by MatchId
-- with this session's matches (Menus/Model/ProfileModel.history), plus the "time ago" labels, and the
-- screen rendering them (Screens/Profile built on a scratch canvas).
-- (2026-10-12, live audit) "now" is the server clock (ProfileModel.now), never the player's PC clock.

local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Menus = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local ProfileModel = require(Menus.Model.ProfileModel)

local NOW = 1700010000

local function saved(matchId: string, result: string, endedAt: number, xp: number): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "TidewaterPlaza",
		Result = result,
		Xp = xp,
		Currency = 100,
		Turf = 640,
		Kills = 3,
		Deaths = 2,
		EndedAt = endedAt,
	}
end

local function profile(recent: { any }?): any
	return {
		SchemaVersion = 2,
		Level = 5,
		Xp = 10,
		XpToNextLevel = 2550,
		Currency = 0,
		Loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
		OwnedWeapons = { "InkAK" },
		OwnedCosmetics = {},
		Settings = {},
		Stats = { Matches = 3, Wins = 2, Kills = 9, Deaths = 6, TurfInked = 1900 },
		RecentMatches = recent,
	}
end

local function session(matchId: string?, result: string, endedAt: number?): any
	return { MatchId = matchId, ModeId = "TurfWar", MapId = "TestArena", Result = result, EndedAt = endedAt }
end

local function findText(root: Instance, text: string): boolean
	for _, object in root:GetDescendants() do
		if object:IsA("TextLabel") and string.find(object.Text, text, 1, true) ~= nil then
			return true
		end
	end
	return false
end

-- (2026-10-12) Screens/Profile mounted on a scratch canvas (screen, canvas); nil, canvas, why when Profile.new fails.
local function mountProfile(recent: { any }): (any, Frame, string?)
	local Profile = require(Menus.Screens.Profile)
	local Signal = require(game:GetService("ReplicatedStorage").Shared.Utilities.Signal)
	local app: any = {
		Profile = profile(recent),
		LastReward = nil,
		History = {},
		DisplayName = "Tester",
		ProfileChanged = Signal.new(),
		Cue = function() end,
		Open = function() end,
		Back = function() end,
		GetDevice = function()
			return "KeyboardMouse"
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		DeviceChanged = Signal.new(),
	}
	local canvas = Instance.new("Frame")
	local ok, screenOrError = pcall(Profile.new, app, canvas)
	if not ok then
		return nil, canvas, tostring(screenOrError)
	end
	local screen = screenOrError :: any
	screen:Layout(Vector2.new(1920, 1080), false)
	screen:Show()
	return screen, canvas, nil
end

return function(t: TestKit.Context)
	t.describe("ProfileModel.history", function()
		t.it("lists the saved matches newest first", function()
			local rows = ProfileModel.history(profile({ saved("b", "Win", NOW - 60, 1500), saved("a", "Loss", NOW - 3600, 700) }), {}, 5)
			t.expect(#rows).toBe(2)
			t.expect(rows[1].MatchId).toBe("b")
			t.expect(rows[1].Saved).toBe(true)
			t.expect(rows[1].Session).toBe(false)
			t.expect(rows[2].Result).toBe("Loss")
			t.expect(rows[2].Xp).toBe(700)
		end)

		t.it("merges this session's matches by MatchId and keeps unsaved ones", function()
			local rows = ProfileModel.history(
				profile({ saved("b", "Win", NOW - 60, 1500) }),
				{ session("practice", "Played", NOW - 10), session("b", "Win", NOW - 58) },
				5
			)
			t.expect(#rows).toBe(2)
			t.expect(rows[1].MatchId).toBe("practice") -- a NoRewards match: session only
			t.expect(rows[1].Saved).toBe(false)
			t.expect(rows[2].MatchId).toBe("b")
			t.expect(rows[2].Saved).toBe(true)
			t.expect(rows[2].Session).toBe(true) -- also played this session
			t.expect(rows[2].Xp).toBe(1500)
		end)

		t.it("works without a profile, without saved history and caps the rows", function()
			t.expect(#ProfileModel.history(nil, {}, 5)).toBe(0)
			t.expect(#ProfileModel.history(profile(nil), { session(nil, "Draw", nil) }, 5)).toBe(1)
			local many = {}
			for index = 1, 8 do
				table.insert(many, saved("m" .. index, "Win", NOW - index * 100, index))
			end
			local rows = ProfileModel.history(profile(many), {}, 5)
			t.expect(#rows).toBe(5)
			t.expect(rows[1].MatchId).toBe("m1")
			t.expect(rows[5].MatchId).toBe("m5")
			-- Malformed saved entries are skipped, never shown.
			t.expect(#ProfileModel.history(profile({ { Result = "Win" }, saved("ok", "Win", NOW, 1) }), {}, 5)).toBe(1)
		end)

		t.it("says how long ago", function()
			t.expect(ProfileModel.ago(NOW - 20, NOW)).toBe("just now")
			t.expect(ProfileModel.ago(NOW - 300, NOW)).toBe("5 min ago")
			t.expect(ProfileModel.ago(NOW - 7300, NOW)).toBe("2 h ago")
			t.expect(ProfileModel.ago(NOW - 90000, NOW)).toBe("1 day ago")
			t.expect(ProfileModel.ago(NOW - 3 * 86400, NOW)).toBe("3 days ago")
			t.expect(ProfileModel.ago(nil, NOW)).toBe("")
		end)

		t.it("(2026-10-12) now is the server clock in whole seconds", function()
			local now = ProfileModel.now()
			t.expect(now).toBe(math.floor(now))
			t.expect(math.abs(now - Workspace:GetServerTimeNow()) < 2).toBe(true)
		end)
	end)

	t.describe("PROFILE screen", function()
		t.it("shows the last saved match and the recent list from the profile after a restart", function()
			local now = ProfileModel.now()
			local screen, canvas, why = mountProfile({
				saved("m3", "Win", now - 120, 1523),
				saved("m2", "Draw", now - 4000, 612),
				saved("m1", "Loss", now - 90000, 540),
			})
			if screen == nil then
				canvas:Destroy()
				t.fail("Profile.new failed: " .. tostring(why))
				return
			end
			t.expect(findText(screen.Root, "VICTORY")).toBe(true)
			t.expect(findText(screen.Root, "+1,523 XP")).toBe(true)
			t.expect(findText(screen.Root, "RECENT MATCHES")).toBe(true)
			t.expect(findText(screen.Root, "DRAW")).toBe(true)
			t.expect(findText(screen.Root, "DEFEAT")).toBe(true)
			t.expect(findText(screen.Root, "1 day ago")).toBe(true)
			screen:Destroy()
			canvas:Destroy()
		end)

		t.it("(2026-10-12) the screen and this session's rows read ProfileModel.now, never the PC clock", function()
			-- The screen and Menus hold frozen modules, so the clock can't be swapped here: check the sources.
			local screenSource = (Menus.Screens.Profile :: ModuleScript).Source
			t.expect(string.find(screenSource, "local now = ProfileModel.now()", 1, true) ~= nil).toBe(true)
			t.expect(string.find(screenSource, "os.time()", 1, true)).toBeNil()
			local menusSource = (Menus :: ModuleScript).Source
			t.expect(string.find(menusSource, "EndedAt = ProfileModel.now()", 1, true) ~= nil).toBe(true)
			t.expect(string.find(menusSource, "EndedAt = os.time()", 1, true)).toBeNil()
		end)
	end)
end
