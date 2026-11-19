--!strict
-- Loading/TeleportScreen (2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md "Client APIs",
-- build/tp/CHANGES.md): Client.UI.TeleportScreen with its environment faked (TeleportService:SetTeleportGui, a
-- UiScreens with real ScreenGuis and its own shown state, the lime wipe, the parent; the real loading screen module
-- makes the look). Prepare sets a posed travel picture with no ShownAt (and replaces it when the map comes); Show puts
-- the live screen up at DisplayOrder 69 and COVERS the shown screens under it (their ScreenGuis off, UiScreens' own
-- state untouched; not the ink transitions over it); the phases (Joining solid, Retry back to the tint with the note,
-- Failed wipes back, gives the screens back and runs OnCovered, Returning); Hide; ShowUnderWipe; the Studio trip's
-- Freeze / Handoff. The giving back follows each screen's owner: (2026-10-20, the lead's Studio-trip Return bug) a
-- screen its owner shows while the teleport screen is up (the lobby LobbyController presents on the way back) is
-- covered too and comes back at the hand-off; one its owner hid meanwhile (the match HUD) stays off. No V2 look = nil.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
local template = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
local client = StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")
local tsModule = if client ~= nil then client.UI:FindFirstChild("TeleportScreen") else nil

local SEARCH = { Kind = "Match", QueueId = "Duels2v2", ModeId = "Duel", TeamSize = 2 }
local FOUND = { Kind = "Match", QueueId = "Duels2v2", ModeId = "Duel", TeamSize = 2, MapId = "Tidewater", MatchId = "m1" }

type Fakes = {
	Sets: { ScreenGui },
	Wipes: number,
	Holder: Folder,
	Shown: { [string]: boolean }, -- UiScreens' own state (its owners')
	Guis: { [string]: ScreenGui },
	Told: number, -- UiScreens:Show / :Hide calls (TeleportScreen never makes them)
}

return function(t: TestKit.Context)
	if module == nil or template == nil or tsModule == nil or (template :: Instance):GetAttribute("TeleportParts") == nil then
		t.skip("no LoadingScreen V2 with teleport parts / Client.UI.TeleportScreen in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any
	local V2 = require((module :: Instance):FindFirstChild("V2") :: ModuleScript) :: any
	local TeleportScreen = require(tsModule :: ModuleScript) :: any

	local ORDERS = { LobbyScreen = 40, GamemodesScreen = 45, MatchmakingScreen = 54, GameplayHUDScreen = 8, InkSplatterScreen = 70 }

	local function withFakes(body: (Fakes) -> (), loading: any?)
		local holder = Instance.new("Folder")
		holder.Name = "TeleportScreenSpec"
		local fakes: Fakes = { Sets = {}, Wipes = 0, Holder = holder, Shown = {}, Guis = {}, Told = 0 }
		for name in ORDERS do
			local gui = Instance.new("ScreenGui")
			gui.Name = name
			gui.Enabled = false
			gui.Parent = holder
			fakes.Guis[name] = gui
		end
		-- the owners' starting state: the lobby, the banner and the transition screen are up
		for _, name in { "LobbyScreen", "MatchmakingScreen", "InkSplatterScreen" } do
			fakes.Shown[name] = true
			fakes.Guis[name].Enabled = true
		end
		local ui = {}
		function ui.GetShown(_self: any): { string }
			local list = {}
			for name, on in fakes.Shown do
				if on then
					table.insert(list, name)
				end
			end
			table.sort(list)
			return list
		end
		function ui.GetDisplayOrder(_self: any, name: string): number
			return (ORDERS :: any)[name] or 0
		end
		function ui.Get(_self: any, name: string): ScreenGui?
			return fakes.Guis[name]
		end
		function ui.IsShown(_self: any, name: string): boolean
			return fakes.Shown[name] == true
		end
		function ui.Show(_self: any, _name: string, _options: any): boolean
			fakes.Told += 1
			return true
		end
		function ui.Hide(_self: any, _name: string, _options: any): boolean
			fakes.Told += 1
			return true
		end
		TeleportScreen._reset()
		TeleportScreen._setEnv({
			SetTeleportGui = function(gui: ScreenGui)
				table.insert(fakes.Sets, gui)
			end,
			LoadingScreen = loading or LoadingScreen,
			V2 = V2,
			UiScreens = ui,
			Wipe = function(onCovered: () -> ()): boolean
				fakes.Wipes += 1
				onCovered()
				return true
			end,
			Parent = holder,
			ViewSize = function(): Vector2
				return Vector2.new(1920, 1080)
			end,
			Names = function(hint: any): (string?, string?)
				return nil, if hint.MapId == "Tidewater" then "Tidewater" else nil
			end,
			Manual = true,
		})
		local ok, err = pcall(body, fakes)
		TeleportScreen._reset()
		TeleportScreen._setEnv(nil)
		holder:Destroy()
		if not ok then
			error(err, 0)
		end
	end
	-- an owner shows / hides its screen through UiScreens (the real one switches the ScreenGui on / off)
	local function ownerShows(fakes: Fakes, name: string)
		fakes.Shown[name] = true
		fakes.Guis[name].Enabled = true
	end
	local function ownerHides(fakes: Fakes, name: string)
		fakes.Shown[name] = false
		fakes.Guis[name].Enabled = false
	end
	local function step(seconds: number)
		local live = TeleportScreen._live()
		local at = live:Inspect().Clock
		local stop = at + seconds
		while at < stop do
			at += 1 / 30
			live:StepAt(at)
		end
	end

	t.describe("Prepare (the travel picture)", function()
		t.it("sets a posed picture at search start (no ShownAt: nobody saw it) and a new one with the map at MatchFound", function()
			withFakes(function(fakes)
				local first = TeleportScreen.Prepare(SEARCH)
				t.expect(first ~= nil).toBe(true)
				t.expect(#fakes.Sets).toBe(1)
				t.expect(fakes.Sets[1]).toBe(first)
				t.expect((first :: ScreenGui).Name).toBe("TeleportScreen")
				t.expect((first :: ScreenGui).Parent).toBeNil() -- never shown here
				t.expect((first :: ScreenGui):GetAttribute("TeleportLabel")).toBe("TELEPORTING")
				t.expect((first :: ScreenGui):GetAttribute("ShownAt")).toBeNil() -- the arrival counts its own 10 s
				t.expect((first :: ScreenGui):GetAttribute("TeleportPrepared")).toBe(true)
				local status = (first :: ScreenGui):GetAttribute("TeleportStatus") :: string
				t.expect(string.find(status, "2V2 DUEL", 1, true) ~= nil).toBe(true)
				t.expect(string.find(status, "TIDEWATER", 1, true)).toBeNil()
				local second = TeleportScreen.Prepare(FOUND)
				t.expect(#fakes.Sets).toBe(2)
				t.expect(fakes.Sets[2]).toBe(second)
				t.expect(string.find((second :: ScreenGui):GetAttribute("TeleportStatus") :: string, "TIDEWATER", 1, true) ~= nil).toBe(true)
				t.expect(TeleportScreen.Inspect().Prepared).toBe(true)
				t.expect(TeleportScreen.IsShown()).toBe(false)
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(true) -- Prepare covers nothing
			end)
		end)

		t.it("answers nil when there is no V2 teleport look (Roblox's default screen then)", function()
			withFakes(function(fakes)
				t.expect(TeleportScreen.Prepare(FOUND)).toBeNil()
				t.expect(TeleportScreen.Show(FOUND)).toBe(false)
				t.expect(#fakes.Sets).toBe(0)
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(true)
			end, {})
		end)
	end)

	t.describe("Show and the phases", function()
		t.it("puts the live screen up at 69 and covers the screens under it without telling UiScreens", function()
			withFakes(function(fakes)
				TeleportScreen.Prepare(FOUND)
				local dev = TeleportScreen.Inspect().Dev
				t.expect(TeleportScreen.Show(FOUND)).toBe(true)
				t.expect(TeleportScreen.IsShown()).toBe(true)
				local gui = fakes.Holder:FindFirstChild("TeleportScreen") :: ScreenGui
				t.expect(gui ~= nil).toBe(true)
				t.expect(gui.DisplayOrder).toBe(69)
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(false)
				t.expect(fakes.Guis.MatchmakingScreen.Enabled).toBe(false)
				t.expect(fakes.Guis.InkSplatterScreen.Enabled).toBe(true) -- the ink transition stays over it
				t.expect(fakes.Shown.LobbyScreen).toBe(true) -- its owner's state is untouched
				t.expect(fakes.Told).toBe(0)
				t.expect(TeleportScreen.Inspect().Hidden).toEqual({ "LobbyScreen", "MatchmakingScreen" })
				t.expect(#fakes.Sets).toBe(2) -- the live screen's own travel picture replaced the prepared one
				t.expect(type(fakes.Sets[2]:GetAttribute("ShownAt"))).toBe("number") -- the screen the player sees: its first frame
				t.expect(fakes.Sets[2]:GetAttribute("TeleportPrepared")).toBeNil()
				t.expect(TeleportScreen.Inspect().Dev).toBe(dev) -- the same dev on both
				t.expect(TeleportScreen.Inspect().Prepared).toBe(false)
				t.expect(TeleportScreen.Show(FOUND)).toBe(true) -- again: already up
			end)
		end)

		t.it("Joining turns the backdrop solid; Retry brings the tint and the note back; Joining clears it", function()
			withFakes(function(fakes)
				TeleportScreen.Show(FOUND)
				step(0.3)
				TeleportScreen.SetPhase("Joining")
				step(0.6)
				local live = TeleportScreen.Inspect().Live
				t.expect(live.Solid).toBeCloseTo(1, 1e-6)
				TeleportScreen.SetPhase("Retry")
				step(0.6)
				live = TeleportScreen.Inspect().Live
				t.expect(live.Solid).toBeCloseTo(0, 1e-6)
				t.expect(live.Note).toBe(V2.RetryNote)
				TeleportScreen.SetPhase("Joining")
				step(0.6)
				live = TeleportScreen.Inspect().Live
				t.expect(live.Solid).toBeCloseTo(1, 1e-6)
				t.expect(live.Note).toBeNil()
				t.expect(#fakes.Sets).toBeGreaterThanOrEqual(4) -- each phase refreshes the travel picture
			end)
		end)

		t.it("Failed: the wipe covers, the screen goes, the screens come back, OnCovered runs under the cover", function()
			withFakes(function(fakes)
				TeleportScreen.Show(FOUND)
				ownerHides(fakes, "MatchmakingScreen") -- the banner's own flow cleared it meanwhile
				local shownWhenCovered: boolean? = nil
				TeleportScreen.SetPhase("Failed", {
					OnCovered = function()
						shownWhenCovered = TeleportScreen.IsShown()
					end,
				})
				t.expect(shownWhenCovered).toBe(false) -- the screen is already gone when the caller's banner lands
				t.expect(fakes.Wipes).toBe(1)
				t.expect(TeleportScreen.IsShown()).toBe(false)
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(true)
				t.expect(fakes.Guis.MatchmakingScreen.Enabled).toBe(false) -- its owner hid it: it stays off
				t.expect(fakes.Holder:FindFirstChild("TeleportScreen")).toBeNil()
				t.expect(fakes.Told).toBe(0)
			end)
		end)

		t.it("covers a screen its owner shows while it is up, and Hide gives every screen back to its owner", function()
			withFakes(function(fakes)
				TeleportScreen.Show(FOUND)
				ownerShows(fakes, "GamemodesScreen") -- an owner shows a screen under the teleport screen
				TeleportScreen._cover()
				t.expect(fakes.Guis.GamemodesScreen.Enabled).toBe(false)
				ownerHides(fakes, "LobbyScreen")
				TeleportScreen.Hide()
				t.expect(fakes.Guis.GamemodesScreen.Enabled).toBe(true)
				t.expect(fakes.Guis.MatchmakingScreen.Enabled).toBe(true)
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(false)
				t.expect(#TeleportScreen.Inspect().Hidden).toBe(0)
			end)
		end)

		t.it("RETURNING TO LOBBY for a return, shown under its own wipe (ShowUnderWipe)", function()
			withFakes(function(fakes)
				local hint = { Kind = "Return", RewardLine = "+60 COINS \u{00B7} quests saved" }
				t.expect(TeleportScreen.ShowUnderWipe(hint)).toBe(true)
				t.expect(fakes.Wipes).toBe(1)
				local live = TeleportScreen.Inspect().Live
				t.expect(live.Label).toBe("RETURNING TO LOBBY")
				t.expect(string.find(live.StatusLine, "+60 COINS", 1, true) ~= nil).toBe(true)
				t.expect(TeleportScreen.Inspect().Phase).toBe("Returning")
			end)
		end)
	end)

	t.describe("the Studio trip", function()
		t.it("Handoff poses and stops the screen and hands its gui over, stamped", function()
			withFakes(function(fakes)
				TeleportScreen.Show(FOUND)
				step(1.0)
				TeleportScreen.Freeze(true)
				local gui = TeleportScreen.Handoff()
				t.expect(gui ~= nil).toBe(true)
				t.expect(TeleportScreen.IsShown()).toBe(false)
				t.expect(type((gui :: ScreenGui):GetAttribute("ShownAt"))).toBe("number")
				t.expect((gui :: ScreenGui):GetAttribute("TeleportLabel")).toBe("TELEPORTING")
				t.expect((gui :: ScreenGui).DisplayOrder).toBe(1000)
				local info = V2.readArriving(gui) :: any
				t.expect(info.Dev).toBe(TeleportScreen.Inspect().Dev)
				;(gui :: ScreenGui):Destroy()
			end)
		end)

		t.it("a Return gives the lobby back: the screen its owner showed on the way back is up after the hand-off, the match HUD its owner hid is not", function()
			withFakes(function(fakes)
				-- in the match: the HUD is up, the lobby is not
				ownerHides(fakes, "LobbyScreen")
				ownerHides(fakes, "MatchmakingScreen")
				ownerShows(fakes, "GameplayHUDScreen")
				TeleportScreen.Show({ Kind = "Return" })
				t.expect(fakes.Guis.GameplayHUDScreen.Enabled).toBe(false)
				-- the trip back: the match flow hides its HUD, LobbyController presents the lobby (both through UiScreens)
				ownerHides(fakes, "GameplayHUDScreen")
				ownerShows(fakes, "LobbyScreen")
				TeleportScreen._cover() -- the next frame: the lobby can't show through the tint
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(false)
				local gui = TeleportScreen.Handoff()
				t.expect(fakes.Guis.LobbyScreen.Enabled).toBe(true) -- back under the opaque arrival screen
				t.expect(fakes.Guis.GameplayHUDScreen.Enabled).toBe(false)
				t.expect(fakes.Shown.LobbyScreen).toBe(true) -- UiScreens and LobbyController agree again
				t.expect(fakes.Told).toBe(0)
				if gui ~= nil then
					gui:Destroy()
				end
			end)
		end)
	end)
end
