--!strict
-- Menu state machine / navigation (Menus/Model/MenuFlow): boot, menu stack, roam, match, pause,
-- results, REMATCH / MAIN MENU, onboarding, and the derived presentation (input context, HUD,
-- lobby camera, results focus). Pure: no Instances.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local MenuFlow = require(UIController.Menus.Model.MenuFlow)

type State = MenuFlow.State

local function send(state: State, kind: string, fields: { [string]: any }?)
	local event: any = { Kind = kind }
	if fields ~= nil then
		for key, value in fields do
			event[key] = value
		end
	end
	return MenuFlow.handle(state, event)
end

local function booted(firstTime: boolean?, phase: string?): State
	local state = MenuFlow.new(0)
	if phase ~= nil then
		send(state, "Phase", { Phase = phase })
	end
	send(state, "ProfileLoaded", { FirstTime = firstTime == true })
	return state
end

local function play(state: State, phases: { string })
	for _, phase in phases do
		send(state, "Phase", { Phase = phase })
	end
end

return function(t: TestKit.Context)
	t.describe("boot", function()
		t.it("shows the loading screen with menu input until the profile arrives", function()
			local state = MenuFlow.new(0)
			local view = MenuFlow.present(state)
			t.expect(view.Flow).toBe("Boot")
			t.expect(view.Transition).toBe("Boot")
			t.expect(view.InputContext).toBe("Menu")
			t.expect(view.HudVisible).toBe(false)
			t.expect(view.Screen).toBeNil()
		end)

		t.it("opens the main menu on join outside a match", function()
			local state = booted(false, "Waiting")
			local view = MenuFlow.present(state)
			t.expect(view.Flow).toBe("Menu")
			t.expect(view.Screen).toBe("Home")
			t.expect(view.Backdrop).toBe("Menu")
			t.expect(view.LobbyCamera).toBe(true)
			t.expect(view.HudVisible).toBe(false)
			t.expect(view.Transition).toBeNil()
		end)

		t.it("goes straight into a running match (late join) and into its results", function()
			local playing = booted(false, "Playing")
			t.expect(MenuFlow.present(playing).Flow).toBe("Match")
			t.expect(MenuFlow.present(playing).InputContext).toBe("Gameplay")
			local results = booted(false, "Results")
			t.expect(MenuFlow.present(results).Flow).toBe("Results")
		end)

		t.it("opens the menu after the boot timeout without a profile", function()
			local state = MenuFlow.new(100)
			t.expect(send(state, "Tick", { Now = 100 + MenuFlow.BootTimeout - 0.1 })).toBe(false)
			t.expect(state.Flow).toBe("Boot")
			t.expect(send(state, "Tick", { Now = 100 + MenuFlow.BootTimeout })).toBe(true)
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
		end)
	end)

	t.describe("menu navigation", function()
		t.it("pushes and pops screens and never pops Home", function()
			local state = booted()
			send(state, "Open", { Screen = "Play" })
			t.expect(MenuFlow.present(state).Screen).toBe("Play")
			t.expect(MenuFlow.present(state).CanGoBack).toBe(true)
			send(state, "Open", { Screen = "Locker" })
			t.expect(state.Stack).toEqual({ "Home", "Play", "Locker" })
			t.expect(send(state, "Open", { Screen = "Locker" })).toBe(false) -- already on top
			send(state, "Back")
			t.expect(MenuFlow.present(state).Screen).toBe("Play")
			send(state, "Back")
			t.expect(send(state, "Back")).toBe(false)
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
			t.expect(MenuFlow.present(state).CanGoBack).toBe(false)
		end)

		t.it("Home resets the stack; unknown screens and Pause are refused", function()
			local state = booted()
			send(state, "Open", { Screen = "Settings" })
			send(state, "Open", { Screen = "Credits" })
			send(state, "Home")
			t.expect(state.Stack).toEqual({ "Home" })
			t.expect(send(state, "Open", { Screen = "Nope" })).toBe(false)
			t.expect(send(state, "Open", { Screen = "Pause" })).toBe(false)
			t.expect(state.Stack).toEqual({ "Home" })
		end)

		t.it("closes to the lobby (roam) and reopens with the pause key or the Roblox menu", function()
			local state = booted()
			send(state, "Close")
			local roam = MenuFlow.present(state)
			t.expect(roam.Flow).toBe("Roam")
			t.expect(roam.InputContext).toBe("Gameplay")
			t.expect(roam.HudVisible).toBe(true)
			t.expect(roam.LobbyCamera).toBe(false)
			send(state, "PauseKey")
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
			send(state, "PauseKey")
			t.expect(state.Flow).toBe("Roam")
			send(state, "SystemMenu")
			t.expect(state.Flow).toBe("Menu")
			-- The Roblox menu never closes ours.
			t.expect(send(state, "SystemMenu")).toBe(false)
			t.expect(state.Flow).toBe("Menu")
		end)

		t.it("opening a screen while roaming goes through Home", function()
			local state = booted()
			send(state, "Close")
			send(state, "Open", { Screen = "Settings" })
			t.expect(state.Stack).toEqual({ "Home", "Settings" })
		end)
	end)

	t.describe("match flow", function()
		t.it("closes every menu when a match loads and shows the loading transition", function()
			local state = booted()
			send(state, "Open", { Screen = "Locker" })
			send(state, "Phase", { Phase = "Loading" })
			local view = MenuFlow.present(state)
			t.expect(view.Flow).toBe("Match")
			t.expect(view.Screen).toBeNil()
			t.expect(view.Transition).toBe("MatchLoading")
			t.expect(view.InputContext).toBe("Gameplay")
			t.expect(view.HudVisible).toBe(true)
			t.expect(view.LobbyCamera).toBe(false)
			send(state, "Phase", { Phase = "Intro" })
			t.expect(MenuFlow.present(state).Transition).toBeNil()
		end)

		t.it("pauses and resumes during the match; pause screens stack on the overlay", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing" })
			send(state, "SystemMenu")
			local paused = MenuFlow.present(state)
			t.expect(paused.Flow).toBe("Paused")
			t.expect(paused.Screen).toBe("Pause")
			t.expect(paused.Backdrop).toBe("Pause")
			t.expect(paused.InputContext).toBe("Menu")
			t.expect(paused.HudVisible).toBe(true)
			send(state, "Open", { Screen = "Settings" })
			t.expect(MenuFlow.present(state).Screen).toBe("Settings")
			t.expect(send(state, "Open", { Screen = "Locker" })).toBe(false) -- not reachable mid-match
			send(state, "Back")
			t.expect(MenuFlow.present(state).Screen).toBe("Pause")
			send(state, "Back")
			t.expect(state.Flow).toBe("Match")
			send(state, "PauseKey")
			t.expect(state.Flow).toBe("Paused")
			send(state, "Resume")
			t.expect(MenuFlow.present(state).InputContext).toBe("Gameplay")
		end)

		t.it("closes the pause at time's up and cannot pause during the end sequence", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing", "FinalPhase" })
			send(state, "PauseKey")
			t.expect(state.Flow).toBe("Paused")
			send(state, "Phase", { Phase = "Ended" })
			t.expect(state.Flow).toBe("Match")
			t.expect(send(state, "PauseKey")).toBe(false)
			send(state, "Phase", { Phase = "Results" })
			t.expect(state.Flow).toBe("Results")
			t.expect(send(state, "SystemMenu")).toBe(false)
		end)

		t.it("gives the results buttons menu input and focus only while the results screen shows", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing", "Ended", "Results" })
			local judging = MenuFlow.present(state)
			t.expect(judging.FocusResults).toBe(false)
			t.expect(judging.InputContext).toBe("Gameplay")
			send(state, "ResultsShown", { Showing = true })
			local results = MenuFlow.present(state)
			t.expect(results.FocusResults).toBe(true)
			t.expect(results.InputContext).toBe("Menu")
			t.expect(results.HudVisible).toBe(true)
		end)

		t.it("MAIN MENU opens Home over the results; the lobby keeps it open", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing", "Ended", "Results" })
			send(state, "ResultsShown", { Showing = true })
			send(state, "MainMenu")
			local view = MenuFlow.present(state)
			t.expect(view.Screen).toBe("Home")
			t.expect(view.LobbyCamera).toBe(false) -- the match map is still loaded
			send(state, "Open", { Screen = "Profile" })
			play(state, { "Resetting", "Waiting" })
			t.expect(MenuFlow.present(state).Screen).toBe("Profile") -- no reset while already in the menu
			t.expect(MenuFlow.present(state).LobbyCamera).toBe(true)
		end)

		t.it("REMATCH keeps the results up; the lobby returns to Home with the ToLobby wipe", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing", "Ended", "Results" })
			t.expect(send(state, "Rematch")).toBe(false)
			t.expect(state.Flow).toBe("Results")
			send(state, "Tick", { Now = 50 })
			send(state, "Phase", { Phase = "Resetting" })
			local view = MenuFlow.present(state)
			t.expect(view.Screen).toBe("Home")
			t.expect(view.Transition).toBe("ToLobby")
			send(state, "Tick", { Now = 50 + MenuFlow.ToLobbyTime })
			t.expect(MenuFlow.present(state).Transition).toBeNil()
			-- The rematch search then starts the next match, which closes the menu again.
			send(state, "Phase", { Phase = "Loading" })
			t.expect(state.Flow).toBe("Match")
		end)

		t.it("a match ending while paused, roaming or in results always lands in the menu", function()
			for _, setup in { "Paused", "Results", "Match" } do
				local state = booted()
				play(state, { "Loading", "Intro", "Playing" })
				if setup == "Paused" then
					send(state, "PauseKey")
				elseif setup == "Results" then
					play(state, { "Ended", "Results" })
				end
				send(state, "Phase", { Phase = "Waiting" })
				t.expect(MenuFlow.present(state).Screen).toBe("Home")
			end
			local roaming = booted()
			send(roaming, "Close")
			play(roaming, { "Resetting", "Waiting" })
			t.expect(roaming.Flow).toBe("Roam")
		end)

		t.it("MAIN MENU always lands on Home (also from the lobby or a deeper screen)", function()
			local roaming = booted()
			send(roaming, "Close")
			t.expect(send(roaming, "MainMenu")).toBe(true)
			t.expect(MenuFlow.present(roaming).Screen).toBe("Home")
			send(roaming, "Open", { Screen = "Settings" })
			t.expect(send(roaming, "MainMenu")).toBe(true)
			t.expect(roaming.Stack).toEqual({ "Home" })
			t.expect(send(roaming, "MainMenu")).toBe(false) -- already there
		end)

		t.it("closing the menu opened over the results returns to the results", function()
			local state = booted()
			play(state, { "Loading", "Intro", "Playing", "Ended", "Results" })
			send(state, "MainMenu")
			send(state, "Close")
			t.expect(state.Flow).toBe("Results")
		end)
	end)

	t.describe("onboarding", function()
		t.it("opens the tips once for a first-timer and returns Home when done", function()
			local state = booted(true)
			local view = MenuFlow.present(state)
			t.expect(view.Screen).toBe("HowToPlay")
			t.expect(view.Onboarding).toBe(true)
			t.expect(send(state, "PauseKey")).toBe(false) -- modal: cannot be closed away
			t.expect(send(state, "Close")).toBe(false)
			send(state, "OnboardingDone")
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
			t.expect(MenuFlow.present(state).Onboarding).toBe(false)
			-- Not again after the next match.
			play(state, { "Loading", "Intro", "Playing", "Ended", "Results", "Waiting" })
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
		end)

		t.it("Back finishes the onboarding", function()
			local state = booted(true)
			send(state, "Back")
			t.expect(state.OnboardingPending).toBe(false)
			t.expect(MenuFlow.present(state).Screen).toBe("Home")
		end)

		t.it("waits for the menu when a first-timer joins mid-match", function()
			local state = booted(true, "Playing")
			t.expect(state.Flow).toBe("Match")
			play(state, { "Ended", "Results", "Resetting" })
			local view = MenuFlow.present(state)
			t.expect(view.Screen).toBe("HowToPlay")
			t.expect(view.Onboarding).toBe(true)
		end)

		t.it("can replay the tips on demand", function()
			local state = booted(false)
			t.expect(send(state, "StartOnboarding")).toBe(true)
			t.expect(MenuFlow.present(state).Screen).toBe("HowToPlay")
			t.expect(MenuFlow.present(state).Onboarding).toBe(true)
			send(state, "OnboardingDone")
			send(state, "Close")
			send(state, "StartOnboarding") -- from the lobby: opens the menu with the tips
			t.expect(MenuFlow.present(state).Screen).toBe("HowToPlay")
		end)

		t.it("a match starting during the tips keeps them pending", function()
			local state = booted(true)
			send(state, "Phase", { Phase = "Loading" })
			t.expect(state.Flow).toBe("Match")
			t.expect(state.OnboardingPending).toBe(true)
			play(state, { "Intro", "Playing", "Ended", "Results", "Waiting" })
			t.expect(MenuFlow.present(state).Screen).toBe("HowToPlay")
		end)
	end)

	t.describe("presentation", function()
		t.it("compares presentations field by field", function()
			local state = booted()
			local a = MenuFlow.present(state)
			t.expect(MenuFlow.samePresentation(a, MenuFlow.present(state))).toBe(true)
			send(state, "Open", { Screen = "Play" })
			t.expect(MenuFlow.samePresentation(a, MenuFlow.present(state))).toBe(false)
			t.expect(MenuFlow.samePresentation(nil, nil)).toBe(true)
			t.expect(MenuFlow.samePresentation(a, nil)).toBe(false)
		end)

		t.it("every flow has a valid input context and no menu screen in gameplay flows", function()
			local state = booted()
			local seen: { [string]: boolean } = {}
			local steps: { { any } } = {
				{ "Open", { Screen = "Settings" } },
				{ "Close" },
				{ "Phase", { Phase = "Loading" } },
				{ "Phase", { Phase = "Playing" } },
				{ "PauseKey" },
				{ "Phase", { Phase = "Ended" } },
				{ "Phase", { Phase = "Results" } },
				{ "ResultsShown", { Showing = true } },
				{ "Phase", { Phase = "Waiting" } },
			}
			for _, step in steps do
				send(state, step[1], step[2])
				local view = MenuFlow.present(state)
				seen[view.Flow] = true
				t.expect(view.InputContext == "Menu" or view.InputContext == "Gameplay").toBe(true)
				if view.Flow == "Match" or view.Flow == "Roam" or view.Flow == "Results" then
					t.expect(view.Screen).toBeNil()
				else
					t.expect(view.Screen).never.toBeNil()
				end
			end
			for _, flow in { "Menu", "Roam", "Match", "Paused", "Results" } do
				t.expect(seen[flow]).toBe(true)
			end
		end)
	end)
end
