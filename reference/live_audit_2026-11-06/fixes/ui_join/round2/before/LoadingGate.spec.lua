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

	t.describe("the hooks it uses", function()
		t.it("UiScreens:InspectPreload and AudioController:HoldMusic exist", function()
			local UiScreens = require(Controllers.UiScreens) :: any
			local AudioController = require(Controllers.AudioController) :: any
			t.expect(type(UiScreens.InspectPreload)).toBe("function")
			t.expect(type(AudioController.HoldMusic)).toBe("function")
		end)
	end)
end
