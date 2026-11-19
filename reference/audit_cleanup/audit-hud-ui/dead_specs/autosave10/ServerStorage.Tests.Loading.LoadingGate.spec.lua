--!strict
-- Loading/LoadingGate (2026-10-10, reference/loading_screen/PLAN.md §4, §5): the lobby waits for the join's loading
-- screen. LobbyController.LoadingHeld() (until the reveal) and LoadingUp() (until it is gone) follow the screen and
-- never error; the gate sits at the lobby's entrance (showScreen -> IntroOwed), the bundle card (popupContext), SPAWN
-- (deploy, runAction "Deploy": until Done) and the reveal (Start: Revealing plays the owed entrance); without a screen up LoadingController does nothing; its tips
-- name each device's keys; UiScreens:InspectPreload and AudioController:HoldMusic are there for it.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

-- the body of `local function name(` .. up to the first line that is exactly "end" at the top level
local function body(source: string, header: string): string?
	local start = string.find(source, header, 1, true)
	if start == nil then
		return nil
	end
	local stop = string.find(source, "\nend\n", start, true)
	return string.sub(source, start, stop or #source)
end

return function(t: TestKit.Context)
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	if module == nil or not module:IsA("ModuleScript") then
		t.skip("no ReplicatedFirst.LoadingScreen in this place", function() end)
		return
	end

	t.describe("LobbyController's gate", function()
		local okLobby, LobbyController = pcall(require, Controllers.LobbyController)
		if not okLobby then
			t.skip("LobbyController does not load in Edit: " .. tostring(LobbyController), function() end)
			return
		end
		local lobby = LobbyController :: any

		t.it("holds while the screen holds, and never errors (no screen = no gate)", function()
			local before = lobby.Loading
			lobby.Loading = nil
			t.expect(lobby.LoadingHeld()).toBe(false)
			lobby.Loading = {
				IsHolding = function(): boolean
					return true
				end,
			}
			t.expect(lobby.LoadingHeld()).toBe(true)
			lobby.Loading = {
				IsHolding = function(): boolean
					return false
				end,
			}
			t.expect(lobby.LoadingHeld()).toBe(false)
			lobby.Loading = {
				IsHolding = function(): boolean
					error("broken")
				end,
			}
			t.expect(lobby.LoadingHeld()).toBe(false)
			lobby.Loading = before
			t.expect(lobby.IntroOwed).toBe(false)
		end)

		t.it("keeps SPAWN shut until the screen is gone, through its reveal (no deploy wipe under its fade)", function()
			local before = lobby.Loading
			lobby.Loading = nil
			t.expect(lobby.LoadingUp()).toBe(false)
			lobby.Loading = {
				IsHolding = function(): boolean
					return false -- revealing
				end,
				IsActive = function(): boolean
					return true -- still up
				end,
			}
			t.expect(lobby.LoadingHeld()).toBe(false)
			t.expect(lobby.LoadingUp()).toBe(true)
			lobby.Loading = {
				IsActive = function(): boolean
					error("broken")
				end,
			}
			t.expect(lobby.LoadingUp()).toBe(false)
			lobby.Loading = before
		end)

		t.it("gates the entrance, SPAWN, the bundle card and plays the owed entrance at the reveal", function()
			local source = Controllers.LobbyController.Source
			local show = body(source, "local function showScreen(") or ""
			t.expect(string.find(show, "LobbyController.LoadingHeld()", 1, true)).never.toBeNil()
			t.expect(string.find(show, "LobbyController.IntroOwed = true", 1, true)).never.toBeNil()
			local deploy = body(source, "local function deploy(") or ""
			t.expect(string.find(deploy, "if LobbyController.LoadingUp() then", 1, true)).never.toBeNil()
			local run = body(source, "local function runAction(") or ""
			t.expect(string.find(run, "action == \"Deploy\" and LobbyController.LoadingUp()", 1, true)).never.toBeNil()
			local popup = body(source, "local function popupContext(") or ""
			t.expect(string.find(popup, "LobbyController.LoadingHeld()", 1, true)).never.toBeNil()
			local start = body(source, "function LobbyController:Start(") or ""
			t.expect(string.find(start, "loading.Revealing:Connect", 1, true)).never.toBeNil()
			t.expect(string.find(start, "loading.Done:Connect", 1, true)).never.toBeNil()
			t.expect(string.find(start, "lobbyBinder:PlayIntro()", 1, true)).never.toBeNil()
		end)
	end)

	t.describe("LoadingController", function()
		local okLoading, LoadingController = pcall(require, Controllers.LoadingController)
		if not okLoading then
			t.skip("LoadingController does not load: " .. tostring(LoadingController), function() end)
			return
		end
		local controller = LoadingController :: any

		t.it("does nothing without a screen up (feature-detected)", function()
			controller:Init()
			controller:Start()
			t.expect(controller:Inspect().Active).toBe(false)
		end)

		t.it("names each device's keys in its tips", function()
			local keyboard = controller.deviceTips("KeyboardMouse", "Xbox")
			local text = table.concat(keyboard, "\n")
			t.expect(#keyboard).toBeGreaterThan(5)
			t.expect(string.find(text, "[F]", 1, true)).never.toBeNil()
			t.expect(string.find(text, "[K]", 1, true)).never.toBeNil()
			t.expect(string.find(text, "[Tab]", 1, true)).never.toBeNil()
			local touch = table.concat(controller.deviceTips("Touch", nil), "\n")
			t.expect(string.find(touch, "Tap SPAWN", 1, true)).never.toBeNil()
			t.expect(string.find(touch, "[F]", 1, true)).toBeNil()
			local pad = controller.deviceTips("Gamepad", "Xbox")
			t.expect(#pad).toBeGreaterThan(5)
			t.expect(string.find(table.concat(pad, "\n"), "[Tab]", 1, true)).toBeNil()
		end)
	end)

	-- (2026-11-07, live audit C2: reference/live_audit_2026-11-06/fixes/ui_join, Round 2) the 6 s Pictures wait timed out
	-- on first joins: it waited for all ~585 pictures, in tree order, before the reveal
	t.describe("(2026-11-07) the Pictures gate", function()
		local okLoading, LoadingController = pcall(require, Controllers.LoadingController)
		if not okLoading then
			t.skip("LoadingController does not load: " .. tostring(LoadingController), function() end)
			return
		end
		local controller = LoadingController :: any

		t.it("waits for what the reveal shows: the lobby, or the match HUD on a match server", function()
			local match = { "GameplayHUDScreen", "EquipScreen", "InkSplatterScreen" }
			t.expect(controller.priorityScreens(nil, nil)).toEqual({ "LobbyScreen" })
			t.expect(controller.priorityScreens("Return", "Lobby")).toEqual({ "LobbyScreen" })
			t.expect(controller.priorityScreens("Match", nil)).toEqual(match)
			t.expect(controller.priorityScreens(nil, "Match")).toEqual(match) -- a match server without teleport data
			local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys) :: any
			for _, list in controller.PriorityScreens do
				for _, name in list do
					t.expect(Keys.UiScreens[name]).toBe(name)
				end
			end
		end)

		t.it("ends the stage when the priority set is tried; the rest warms after the reveal", function()
			local action, fraction = controller.picturesStep({
				Queued = 500,
				Loaded = 10,
				Failed = 0,
				Done = false,
				Priority = { Queued = 40, Settled = 10, Done = false },
			})
			t.expect(action).toBe("Report")
			t.expect(fraction).toBe(0.25)
			action = controller.picturesStep({ Queued = 500, Loaded = 40, Done = false, Priority = { Queued = 40, Settled = 40, Done = true } })
			t.expect(action).toBe("Finish") -- 460 still warming: the reveal does not wait for them
			action = controller.picturesStep({ Queued = 0, Done = false, Priority = { Queued = 0, Settled = 0, Done = true } })
			t.expect(action).toBe("Finish") -- none of those screens bound: nothing to wait for
			-- without a priority set (an older UiScreens): the whole first wave, as before
			action, fraction = controller.picturesStep({ Queued = 10, Loaded = 4, Failed = 1, Done = false })
			t.expect(action).toBe("Report")
			t.expect(fraction).toBe(0.5)
			t.expect(controller.picturesStep({ Queued = 10, Loaded = 9, Failed = 1 })).toBe("Finish")
			t.expect(controller.picturesStep(nil)).toBeNil()
			t.expect(controller.picturesStep({ Queued = 0, Done = false })).toBeNil() -- the preload hasn't started
			t.expect(controller.picturesLine({ Queued = 44, Seconds = 0.63, Failed = 0 }, { "LobbyScreen" }, 470)).toBe(
				"Pictures 44 in 0.6 s (LobbyScreen + loading art, 0 failed); 470 more in the background"
			)
		end)

		t.it("asks UiScreens for the priority at each screen, and UiScreens hands it to the preload", function()
			local attach = body(Controllers.LoadingController.Source, "local function attach(") or ""
			t.expect(string.find(attach, "LoadingController.priorityScreens(", 1, true)).never.toBeNil()
			t.expect(string.find(attach, "pcall(prioritize, UiScreens, pictures.Names", 1, true)).never.toBeNil()
			local build = body(Controllers.UiScreens.Source, "local function build(") or ""
			t.expect(string.find(build, "Priority = if preloadPriority ~= nil then priorityRoots() else nil", 1, true)).never.toBeNil()
		end)
	end)

	t.describe("the hooks it uses", function()
		t.it("UiScreens:InspectPreload and AudioController:HoldMusic exist", function()
			local UiScreens = require(Controllers.UiScreens) :: any
			local AudioController = require(Controllers.AudioController) :: any
			t.expect(type(UiScreens.InspectPreload)).toBe("function")
			t.expect(type(UiScreens.PrioritizePreload)).toBe("function") -- (2026-11-07)
			t.expect(type(AudioController.HoldMusic)).toBe("function")
		end)
	end)
end
