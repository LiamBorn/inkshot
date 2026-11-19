--!strict
-- Lobby/LobbyFlow (Chat 33): the out-of-round state machine — lobby screens, SPAWN -> request ->
-- deployed -> splatter covered -> entered, refusals and timeouts, rotation phases, the way back to the
-- lobby, and the presentation (screen, lobby view, input context, HUD, splatter, SPAWN plate).
-- (2026-10-22, map voting D4 / B10; reference/map_voting/build/mv-flow/CHANGES.md) Results / Voting take the screen of
-- the round's players only: a lobby player keeps their menus (the switch PullLobbyIntoRoundEnd brings back the old
-- pull-in); the lobby's line at the lock ("Next: TDM · Tidewater Plaza", LobbyFlow.nextNotice).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyFlow = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyFlow)
local InputRouting = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.InputRouting)

local function ready(now: number?): LobbyFlow.State
	local state = LobbyFlow.new(true, now or 0)
	LobbyFlow.handle(state, { Kind = "Ready" })
	return state
end

-- (2026-10-22, map voting D4) a player in the round (deployed, the splatter done)
local function inRound(now: number?): LobbyFlow.State
	local state = ready(now)
	LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
	LobbyFlow.handle(state, { Kind = "Covered" })
	LobbyFlow.handle(state, { Kind = "Entered" })
	return state
end

return function(t: TestKit.Context)
	t.describe("lobby", function()
		t.it("shows nothing until the screens are bound, then the lobby with SPAWN ready", function()
			local state = LobbyFlow.new(true, 0)
			local before = LobbyFlow.present(state)
			t.expect(before.Lobby).toBe(true)
			t.expect(before.Screen).toBeNil()
			t.expect(before.SpawnEnabled).toBe(false)
			LobbyFlow.handle(state, { Kind = "Ready" })
			local view = LobbyFlow.present(state)
			t.expect(view.Screen).toBe("LobbyScreen")
			t.expect(view.SpawnEnabled).toBe(true)
			t.expect(view.Spawn).toBe("Ready")
			t.expect(view.Context).toBe("Menu")
			t.expect(view.HudVisible).toBe(false)
			t.expect(view.Splatter).toBe(false)
		end)

		t.it("does nothing at all outside rotation mode (no context, no HUD changes)", function()
			local state = LobbyFlow.new(false, 0)
			LobbyFlow.handle(state, { Kind = "Ready" })
			local view = LobbyFlow.present(state)
			t.expect(view.Lobby).toBe(false)
			t.expect(view.Screen).toBeNil()
			t.expect(view.Context).toBeNil()
			t.expect(view.HudVisible).toBeNil()
			t.expect(LobbyFlow.handle(state, { Kind = "DeployPressed" })).toBe(false)
		end)

		-- (2026-10-13, reference/weapons_redesign) the WEAPONS screen replaced the loadout cards, the loadout editor and
		-- its shop picker: "Loadouts", "LoadoutEdit" and "Weapons" all open it; there is no picker any more.
		t.it("opens the Weapons screen (Loadouts / LoadoutEdit / Weapons) and walks back, never below the lobby", function()
			local state = ready()
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Loadouts" })).toBe(true)
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponsScreen")
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(false) -- SPAWN only from the lobby itself
			t.expect(state.Stack).toEqual({ "Lobby", "Loadouts" })
			-- already open: the editor and the new name land on the same screen, nothing stacks
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "LoadoutEdit", Index = 3 })).toBe(false)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Weapons" })).toBe(false)
			t.expect(state.Stack).toEqual({ "Lobby", "Loadouts" })
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponsScreen")
			-- the shop picker belonged to the old editor
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop", Mode = "Picker", Slot = "Primary" })).toBe(false)
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			t.expect(LobbyFlow.handle(state, { Kind = "Back" })).toBe(false)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Weapons" })).toBe(true)
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponsScreen")
		end)

		t.it("opens the shop from the lobby or the Weapons screen, refuses a picker; a bad index still opens Weapons", function()
			local state = ready()
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop", Mode = "Picker", Slot = "Primary" })).toBe(false)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })).toBe(true)
			local shop = LobbyFlow.present(state)
			t.expect(shop.Screen).toBe("WeaponShopScreen")
			t.expect(shop.ShopMode).toBe("Shop")
			-- the old editor's entry point (with an index or a bad one) opens the Weapons screen over the lobby
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "LoadoutEdit", Index = 5 })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Loadouts" })
			t.expect(state.EditIndex).never.toBe(5)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Shop" })
			LobbyFlow.handle(state, { Kind = "Open", Screen = "LoadoutEdit", Index = 2 })
			t.expect(state.Stack).toEqual({ "Lobby", "Loadouts" })
			t.expect(state.EditIndex).toBe(2)
		end)

		-- (2026-10-13, Inventory build; reference/inventory) the Inventory sits one level above the lobby, like the shop
		t.it("opens the Inventory over the lobby, never twice, and Back returns to the lobby", function()
			local state = ready()
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Inventory" })).toBe(true)
			t.expect(LobbyFlow.present(state).Screen).toBe("InventoryScreen")
			t.expect(state.Stack).toEqual({ "Lobby", "Inventory" })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Inventory" })).toBe(false)
			-- another menu from the Inventory replaces it (one level above the lobby)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Shop" })
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Inventory" })
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
		end)

		-- (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new) the Gamemodes (D1) and Pass (D2) screens sit one
		-- level above the lobby too; Backspace / pad B leave them
		t.it("opens the Gamemodes and Pass screens over the lobby, never twice, and Back returns to the lobby", function()
			local state = ready()
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })).toBe(true)
			t.expect(LobbyFlow.present(state).Screen).toBe("GamemodesScreen")
			t.expect(state.Stack).toEqual({ "Lobby", "Gamemodes" })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })).toBe(false)
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(false) -- SPAWN only from the lobby itself
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Pass" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Pass" })
			t.expect(LobbyFlow.present(state).Screen).toBe("PassScreen")
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)
			for _, screen in { "Gamemodes", "Pass" } do
				t.expect(InputRouting.allowed("Back", { Screen = screen, SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)
			end
		end)

		-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List
		-- (News; UpdateListController opens it) sits one level above the lobby like Party; its controller binds its own
		-- Backspace / B / Q / E / LB / RB while shown (CAS 3102, Party's pattern), so InputRouting stays as it is
		t.it("(2026-11-11) opens the Update List over the lobby like Party, never twice, and Back returns to the lobby", function()
			t.expect(LobbyFlow.ScreenNames.UpdateList).toBe("UpdateListScreen")
			local state = ready()
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "UpdateList" })).toBe(true)
			t.expect(LobbyFlow.present(state).Screen).toBe("UpdateListScreen")
			t.expect(LobbyFlow.present(state).ScreenId).toBe("UpdateList")
			t.expect(state.Stack).toEqual({ "Lobby", "UpdateList" })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "UpdateList" })).toBe(false)
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(false) -- SPAWN only from the lobby itself
			-- another menu from it replaces it (one level above the lobby), and it replaces Party
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Party" })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "UpdateList" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "UpdateList" })
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)
			-- never while deploying, never in a round
			LobbyFlow.handle(state, { Kind = "DeployPressed" })
			t.expect(state.Deploy).toBe("Requesting")
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "UpdateList" })).toBe(false)
			local round = inRound()
			t.expect(LobbyFlow.handle(round, { Kind = "Open", Screen = "UpdateList" })).toBe(false)
			t.expect(LobbyFlow.present(round).Screen).toBeNil()
		end)
	end)

	t.describe("deploy", function()
		t.it("SPAWN -> Requesting -> Deployed -> Entering (splatter) -> Covered -> Entered", function()
			local state = ready(10)
			t.expect(LobbyFlow.handle(state, { Kind = "DeployPressed" })).toBe(true)
			local requesting = LobbyFlow.present(state)
			t.expect(state.Deploy).toBe("Requesting")
			t.expect(requesting.Spawn).toBe("Spawning")
			t.expect(requesting.SpawnEnabled).toBe(false)
			t.expect(requesting.Lobby).toBe(true)
			t.expect(LobbyFlow.handle(state, { Kind = "DeployPressed" })).toBe(false) -- no double request
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			local entering = LobbyFlow.present(state)
			t.expect(entering.Splatter).toBe(true)
			t.expect(entering.Lobby).toBe(true) -- still the lobby until the ink covers the screen
			t.expect(entering.Screen).toBe("LobbyScreen")
			LobbyFlow.handle(state, { Kind = "Covered" })
			local covered = LobbyFlow.present(state)
			t.expect(covered.Lobby).toBe(false)
			t.expect(covered.Screen).toBeNil()
			t.expect(covered.Context).toBe("Gameplay")
			t.expect(covered.HudVisible).toBe(true)
			t.expect(covered.Splatter).toBe(true) -- clearing
			LobbyFlow.handle(state, { Kind = "Entered" })
			t.expect(state.Deploy).toBe("Idle")
			t.expect(LobbyFlow.present(state).Splatter).toBe(false)
		end)

		t.it("a refusal goes back to SPAWN with the reason; an unanswered request times out", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "DeployPressed" })
			LobbyFlow.handle(state, { Kind = "DeployRefused", Reason = "Full" })
			local refused = LobbyFlow.present(state)
			t.expect(refused.SpawnEnabled).toBe(true)
			t.expect(refused.Notice).toBe(LobbyFlow.reasonText("Full"))
			LobbyFlow.handle(state, { Kind = "Tick", Now = 1 })
			LobbyFlow.handle(state, { Kind = "DeployPressed" })
			LobbyFlow.handle(state, { Kind = "Tick", Now = 1 + LobbyFlow.DeployTimeout - 0.1 })
			t.expect(state.Deploy).toBe("Requesting")
			LobbyFlow.handle(state, { Kind = "Tick", Now = 1 + LobbyFlow.DeployTimeout + 0.1 })
			t.expect(state.Deploy).toBe("Idle")
			t.expect(LobbyFlow.present(state).Notice).toBe(LobbyFlow.reasonText("Timeout"))
			LobbyFlow.handle(state, { Kind = "Tick", Now = 100 })
			t.expect(LobbyFlow.present(state).Notice).toBeNil() -- notices fade
			t.expect(LobbyFlow.reasonText(nil)).never.toBe("")
			t.expect((string.find(LobbyFlow.reasonText("Weird"), "Weird", 1, true))).never.toBeNil()
		end)

		t.it("an Entering that never finishes is closed after EnterTimeout", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "DeployPressed" })
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			LobbyFlow.handle(state, { Kind = "Tick", Now = LobbyFlow.EnterTimeout + 0.5 })
			t.expect(state.Deploy).toBe("Idle")
			t.expect(LobbyFlow.present(state).Lobby).toBe(false)
		end)

		t.it("a deploy the player did not ask for while the lobby shows still uses the splatter", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			t.expect(state.Deploy).toBe("Entering")
			-- already deployed before the screens were bound (rejoin): no splatter, no lobby
			local late = LobbyFlow.new(true, 0)
			LobbyFlow.handle(late, { Kind = "Deployed", Value = true })
			LobbyFlow.handle(late, { Kind = "Ready" })
			t.expect(late.Deploy).toBe("Idle")
			t.expect(LobbyFlow.present(late).Lobby).toBe(false)
		end)

		t.it("back from the round: lobby root, SPAWN ready, menus closed", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "DeployPressed" })
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			LobbyFlow.handle(state, { Kind = "Covered" })
			LobbyFlow.handle(state, { Kind = "Entered" })
			LobbyFlow.handle(state, { Kind = "Deployed", Value = false })
			local back = LobbyFlow.present(state)
			t.expect(back.Lobby).toBe(true)
			t.expect(back.Screen).toBe("LobbyScreen")
			t.expect(back.SpawnEnabled).toBe(true)
			t.expect(back.Context).toBe("Menu")
			t.expect(back.HudVisible).toBe(false)
		end)
	end)

	t.describe("rotation phases", function()
		-- (2026-10-22, map voting D4) the round's end no longer takes a lobby player out of their menus
		t.it("(map voting D4) a lobby player keeps their menus through Results / Voting; Loading disables SPAWN", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Results" })
			local results = LobbyFlow.present(state)
			t.expect(results.Lobby).toBe(true)
			t.expect(results.Screen).toBe("WeaponShopScreen") -- still in the shop
			t.expect(results.SpawnEnabled).toBe(false)
			t.expect(results.Context).toBe("Menu")
			t.expect(state.Stack).toEqual({ "Lobby", "Shop" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Voting" })
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = true, EndsAt = 50 } })
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponShopScreen")
			t.expect(LobbyFlow.present(state).Vote).toBe(false) -- the Vote button lives on the lobby screen
			LobbyFlow.handle(state, { Kind = "Back" })
			local voting = LobbyFlow.present(state)
			t.expect(voting.Screen).toBe("LobbyScreen")
			t.expect(voting.Vote).toBe(true) -- Gamemodes reads "Vote": it opens the vote (ReopenVote)
			t.expect(voting.Spawn).toBe("Loading") -- "Next round..."
			-- closing the vote (Esc / B / tap outside, the old X) asks for the lobby: the lobby screen stays
			LobbyFlow.handle(state, { Kind = "LobbyRequested" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = false } })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Loading" })
			local loading = LobbyFlow.present(state)
			t.expect(loading.Screen).toBe("LobbyScreen")
			t.expect(loading.Spawn).toBe("Loading")
			t.expect(loading.SpawnEnabled).toBe(false)
			t.expect(LobbyFlow.handle(state, { Kind = "DeployPressed" })).toBe(false)
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Round" })
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)
		end)

		t.it("(map voting D4) Results / Voting hide the round's players' screens; the switch pulls lobby players in again", function()
			local state = inRound(0)
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Results" })
			t.expect(LobbyFlow.present(state).Lobby).toBe(false) -- the round's world behind the results
			t.expect(LobbyFlow.present(state).Screen).toBeNil()
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Voting" })
			t.expect(LobbyFlow.present(state).Screen).toBeNil()
			-- the rollback switch: everyone's menus close under the results and the vote, as before
			local before = LobbyFlow.PullLobbyIntoRoundEnd
			LobbyFlow.PullLobbyIntoRoundEnd = true
			local ok, problem = pcall(function()
				local lobby = ready(0)
				LobbyFlow.handle(lobby, { Kind = "Open", Screen = "Shop" })
				LobbyFlow.handle(lobby, { Kind = "Phase", Value = "Results" })
				local results = LobbyFlow.present(lobby)
				t.expect(results.Lobby).toBe(true) -- the avatar shot stays behind
				t.expect(results.Screen).toBeNil()
				t.expect(lobby.Stack).toEqual({ "Lobby" }) -- the shop closed under the results
				LobbyFlow.handle(lobby, { Kind = "Phase", Value = "Voting" })
				t.expect(LobbyFlow.present(lobby).Screen).toBeNil()
			end)
			LobbyFlow.PullLobbyIntoRoundEnd = before
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the results screen's LOBBY button brings the lobby back under the results / vote", function()
			local state = inRound(0) -- (2026-10-22, map voting D4) the round's player (a lobby player never left the lobby)
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Results" })
			t.expect(LobbyFlow.present(state).Screen).toBeNil()
			t.expect(LobbyFlow.handle(state, { Kind = "LobbyRequested" })).toBe(true)
			local back = LobbyFlow.present(state)
			t.expect(back.Screen).toBe("LobbyScreen")
			t.expect(back.SpawnEnabled).toBe(false) -- the round is over
			t.expect(back.Spawn).toBe("Waiting")
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Voting" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen") -- stays for the vote
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Loading" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Round" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Results" })
			t.expect(LobbyFlow.present(state).Screen).toBeNil() -- the next round's results show first again
		end)

		t.it("(Chat 43) closing the vote brings a deployed player's lobby back until the next round", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true }) -- played the round
			LobbyFlow.handle(state, { Kind = "Covered" })
			LobbyFlow.handle(state, { Kind = "Entered" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Results" })
			t.expect(LobbyFlow.present(state).Lobby).toBe(false) -- the round's world behind the results
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Voting" })
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = true, EndsAt = 100 } })
			t.expect(LobbyFlow.present(state).Screen).toBeNil() -- the vote panel owns the screen
			-- the panel's X (UIController.MainMenuRequested -> LobbyRequested)
			t.expect(LobbyFlow.handle(state, { Kind = "LobbyRequested" })).toBe(true)
			local lobby = LobbyFlow.present(state)
			t.expect(lobby.Lobby).toBe(true) -- still counted deployed by the server, but the round is over
			t.expect(lobby.Screen).toBe("LobbyScreen")
			t.expect(lobby.Spawn).toBe("Loading") -- "Next round..."
			t.expect(lobby.SpawnEnabled).toBe(false)
			t.expect(lobby.Vote).toBe(true) -- the VOTE plate reopens the panel
			t.expect(lobby.Context).toBe("Menu")
			t.expect(LobbyFlow.handle(state, { Kind = "DeployPressed" })).toBe(false)
			-- the shop stays open through the lock and the server's "not deployed"
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Shop" })
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = false } })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Loading" })
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponShopScreen")
			t.expect(LobbyFlow.present(state).Vote).toBe(false)
			LobbyFlow.handle(state, { Kind = "Deployed", Value = false })
			t.expect(LobbyFlow.present(state).Screen).toBe("WeaponShopScreen")
			LobbyFlow.handle(state, { Kind = "Back" })
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Round" })
			local round = LobbyFlow.present(state)
			t.expect(round.Screen).toBe("LobbyScreen")
			t.expect(round.Spawn).toBe("Ready")
			t.expect(round.SpawnEnabled).toBe(true)
			t.expect(state.LobbyRequested).toBe(false)
		end)

		t.it("(Chat 43) a deployed player who keeps the vote open goes to the lobby at the round's reset as before", function()
			local state = ready(0)
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			LobbyFlow.handle(state, { Kind = "Covered" })
			LobbyFlow.handle(state, { Kind = "Entered" })
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Lobby" })
			for _, phase in { "Results", "Voting", "Loading" } do
				LobbyFlow.handle(state, { Kind = "Phase", Value = phase })
				t.expect(LobbyFlow.present(state).Lobby).toBe(false)
			end
			LobbyFlow.handle(state, { Kind = "Deployed", Value = false })
			local back = LobbyFlow.present(state)
			t.expect(back.Screen).toBe("LobbyScreen")
			t.expect(back.Spawn).toBe("Loading")
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Round" })
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)
		end)

		t.it("(Chat 43) the VOTE plate only on the lobby screen while the vote takes ballots", function()
			local state = inRound(0) -- (2026-10-22, map voting D4) the round's player (a lobby player: at the end)
			LobbyFlow.handle(state, { Kind = "Phase", Value = "Voting" })
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = true, EndsAt = 50 } })
			t.expect(LobbyFlow.present(state).Vote).toBe(false) -- the panel is up (no lobby screen)
			LobbyFlow.handle(state, { Kind = "LobbyRequested" })
			t.expect(LobbyFlow.present(state).Vote).toBe(true)
			t.expect(state.VoteEndsAt).toBe(50)
			t.expect(LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = true, EndsAt = 50 } })).toBe(false)
			t.expect(LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = true, EndsAt = 46 } })).toBe(true) -- early lock
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Loadouts" })
			t.expect(LobbyFlow.present(state).Vote).toBe(false)
			LobbyFlow.handle(state, { Kind = "Back" })
			LobbyFlow.handle(state, { Kind = "Vote", Value = { Open = false } })
			t.expect(LobbyFlow.present(state).Vote).toBe(false)
			t.expect(state.VoteEndsAt).toBeNil()
			-- (2026-10-22, map voting D4) a lobby player has the plate as soon as the vote opens
			local lobby = ready(0)
			LobbyFlow.handle(lobby, { Kind = "Phase", Value = "Voting" })
			LobbyFlow.handle(lobby, { Kind = "Vote", Value = { Open = true, EndsAt = 50 } })
			t.expect(LobbyFlow.present(lobby).Vote).toBe(true)
		end)

		t.it("compares presentations field by field", function()
			local state = ready(0)
			local a = LobbyFlow.present(state)
			t.expect(LobbyFlow.same(a, LobbyFlow.present(state))).toBe(true)
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Loadouts" })
			t.expect(LobbyFlow.same(a, LobbyFlow.present(state))).toBe(false)
			t.expect(LobbyFlow.same(nil, nil)).toBe(true)
			t.expect(LobbyFlow.same(a, nil)).toBe(false)
		end)
	end)

	t.describe("(2026-10-22, map voting B10) the lobby's line at the lock", function()
		t.it("reads Next: <MODE SHORT> · <Map> for a vote with modes, Next map: <Map> without them", function()
			local shorts: { [string]: string } = { TeamDeathmatch = "TDM", CaptureTheFlag = "CTF", FreeForAll = "FFA" }
			local function short(modeId: string): string?
				return shorts[modeId]
			end
			local vote: any = {
				Options = {
					{ Id = "TidewaterPlaza:CaptureTheFlag", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", DisplayName = "Tidewater Plaza", Replay = true, Votes = 1, Voters = {} },
					{ Id = "TidewaterPlaza:TeamDeathmatch", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 3, Voters = {} },
					{ Id = "TestingMap:FreeForAll", MapId = "TestingMap", ModeId = "FreeForAll", DisplayName = "Testing Map", Votes = 0, Voters = {} },
				},
				EndsAt = 10,
				WinnerOptionId = "TidewaterPlaza:TeamDeathmatch",
				WinnerMapId = "TidewaterPlaza",
			}
			t.expect(LobbyFlow.nextNotice(vote, short)).toBe("Next: TDM · Tidewater Plaza") -- the winner, not the map's first card
			vote.WinnerOptionId = "TestingMap:FreeForAll"
			vote.WinnerMapId = "TestingMap"
			t.expect(LobbyFlow.nextNotice(vote, short)).toBe("Next: FFA · Testing Map")
			t.expect(LobbyFlow.nextNotice(vote, nil)).toBe("Next: FreeForAll · Testing Map") -- no short name: the mode id
			-- a map-only vote (the RotationConfig.VoteModes rollback, an older server): the old line
			local mapOnly = { Options = { { MapId = "TestingMap", DisplayName = "Testing Map", Votes = 2, Voters = {} } }, EndsAt = 10, WinnerMapId = "TestingMap" }
			t.expect(LobbyFlow.nextNotice(mapOnly, short)).toBe("Next map: Testing Map")
			t.expect(LobbyFlow.nextNotice({ Options = {}, EndsAt = 10, WinnerMapId = "CoralDocks" }, short)).toBe("Next map: CoralDocks")
			t.expect(LobbyFlow.nextNotice({ Options = {}, EndsAt = 10 }, short)).toBeNil() -- no winner yet
			t.expect(LobbyFlow.nextNotice(nil, short)).toBeNil()
		end)
	end)
end
