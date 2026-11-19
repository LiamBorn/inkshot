--!strict
--[[
	(2026-11-10, weapon inspect build, decision D2; reference/weapon_inspect/build/settings/CHANGES.md) The match HUD's
	"L Lobby" pill made way for "V Inspect" and L no longer leaves a match while alive, so the SETTINGS screen
	(Menus/Screens/SettingsFinal) has a LOBBY button that leaves through the menu facade's QUIT MATCH. Pins:
	  * QuitModel: canLeave (a match id, a quittable phase, Deployed not false), one press sends (with `confirm` the
	    first press asks), the rate budget, the timeout, the answers; a refusal has no words;
	  * the facade (Menus, settings-only): App.CanQuitMatch reads the LIVE facts, App.QuitMatch(true) sends ONE
	    RequestLeaveMatch without toasts, a Notify LeftMatch that answers it tells App.QuitChanged and (Ok) closes the
	    panel, any other LeftMatch is left to the match HUD, no answer times out;
	  * the screen: hidden in the lobby, shown in a match (left of RESET; RESET and SAVE where they were), hidden with
	    the gui attribute LobbyButton = false, it asks first (LEAVE? for 3 s, the second press sends once; also with no
	    LobbyConfirm attribute at all) and LobbyConfirm = false makes one press leave, a refusal shakes with no text
	    and the button works again, no answer times out, the SAVE toast ends before it, the pad's links reach it,
	    nothing steps while it idles; a template without Footer.Lobby gets a copy of RESET.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local MenuSystem = require(Menus) :: any
local Kit = require(Menus.Kit)
local QuitModel = require(Menus.Model.QuitModel)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsFinal = require(Menus.Screens.SettingsFinal)
local StandIn = require(Menus.Screens.SettingsFinal.StandIn)

-- The live template while it is the Final design, else the code-built stand-in (as Menus/SettingsFinal.spec).
local function template(): ScreenGui
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	-- (2026-11-19, NewInkShot Settings build) parked as Drafts.SettingsScreen_Final once the live SettingsScreen is the Tabs design
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	return StandIn.template()
end

local function fakeSettings(): any
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	return source
end

------------------------------------------------------------------------------------------------ the screen on a fake app
type Match = { Can: boolean, Quits: number, Quiet: any, Sends: boolean, Why: string? }
type World = { App: any, Gui: ScreenGui, Screen: any, Canvas: Frame, Match: Match }

-- `noPart`: the template clone loses its Footer.Lobby first (a template from before this build, or a re-import).
local function build(device: string?, noPart: boolean?): World
	local match: Match = { Can = true, Quits = 0, Quiet = nil, Sends = true, Why = nil }
	local app: any = {
		Settings = SettingsBinding.new(fakeSettings()),
		DeviceChanged = Signal.new(),
		QuitChanged = Signal.new(),
		MatchChanged = Signal.new(),
		GetDevice = function()
			return device or "KeyboardMouse"
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
		CanQuitMatch = function(): boolean
			return match.Can
		end,
		QuitMatch = function(quiet: any): (boolean, string?)
			match.Quits += 1
			match.Quiet = quiet
			return match.Sends, match.Why
		end,
	}
	local gui = ScreenCloner.CloneScreen(template(), nil, 57)
	if noPart then
		local footer = gui:FindFirstChild("Footer", true)
		local part = if footer ~= nil then footer:FindFirstChild("Lobby") else nil
		if part ~= nil then
			part:Destroy()
		end
	end
	local canvas = Instance.new("Frame")
	local screen = SettingsFinal.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Canvas = canvas, Match = match }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function bridge(world: World, ...: any): any
	return (world.Gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke(...)
end

-- open on a frozen clock and render `seconds` after the reveal
local function openAt(world: World, seconds: number?)
	bridge(world, "Freeze", 1000)
	world.Screen:Show()
	bridge(world, "At", seconds or 3)
end

local function lobby(world: World): any
	return bridge(world, "Inspect").Lobby
end

-- LOBBY asks first: the press that asks (LEAVE?) and the press that leaves
local function leave(world: World)
	bridge(world, "Press", "Lobby")
	bridge(world, "Press", "Lobby")
end

------------------------------------------------------------------------------------------------ the facade on fakes
local function fakeNet(): any
	local net: any = { Handlers = {}, Fired = {} }
	net.On = function(name: string, handler: (any) -> ()): any
		net.Handlers[name] = handler
		return { Disconnect = function() end }
	end
	net.Fire = function(name: string, payload: any): boolean
		table.insert(net.Fired, { Name = name, Payload = payload })
		return true
	end
	return net
end

local function fakeInput(): any
	local input: any = { DeviceChanged = Signal.new(), Context = "Gameplay" }
	function input.GetDevice(_self: any)
		return "KeyboardMouse"
	end
	function input.GetContext(_self: any)
		return input.Context
	end
	function input.SetContext(_self: any, value: string)
		input.Context = value
	end
	return input
end

type Facts = { MatchId: any, Phase: string?, Deployed: any }

-- A settings-only facade on fakes with stand-in match facts (MenuSystem._matchFacts). `body` gets it, its Net, the
-- facts (change them freely) and what App.QuitChanged said. Everything is put back afterwards.
local function withFacade(facts: Facts, body: (menus: any, net: any, facts: Facts, heard: { { any } }) -> ())
	local original = MenuSystem._matchFacts
	MenuSystem._matchFacts = function(): (any, string?, any)
		return facts.MatchId, facts.Phase, facts.Deployed
	end
	local net = fakeNet()
	local menus = MenuSystem.new({ Net = net, SettingsController = fakeSettings(), InputController = fakeInput(), SettingsOnly = true })
	local heard: { { any } } = {}
	local connection = menus._app.QuitChanged:Connect(function(state: string, reason: string?)
		table.insert(heard, { state, reason :: any })
	end)
	local ok, problem = pcall(body, menus, net, facts, heard)
	connection:Disconnect()
	menus:Destroy()
	MenuSystem._matchFacts = original
	if not ok then
		error(problem, 0)
	end
end

-- MatchService's answer to RequestLeaveMatch (Notify LeftMatch)
local function leftMatch(ok: boolean, reason: string?, matchId: string?): any
	return { Kind = "LeftMatch", Data = { MatchId = matchId or "m1", Ok = ok, Reason = reason } }
end

local IN_MATCH: Facts = { MatchId = "m1", Phase = "Playing", Deployed = true }

return function(t: TestKit.Context)
	t.describe("QuitModel: the LOBBY button's rules", function()
		t.it("canLeave: a match id, a quittable phase, and not in the lobby (Deployed false)", function()
			t.expect(QuitModel.canLeave("m1", "Playing", true)).toBe(true)
			t.expect(QuitModel.canLeave("m1", "Intro", nil)).toBe(true) -- nothing writes Deployed: the match is theirs
			t.expect(QuitModel.canLeave("m1", "Playing", false)).toBe(false) -- a lobby server's lobby: the round runs without them
			for _, phase in { "Lobby", "Waiting", "Ended", "Results", "Resetting" } do
				t.expect(QuitModel.canLeave("m1", phase, true)).toBe(false)
			end
			t.expect(QuitModel.canLeave("m1", nil, true)).toBe(false)
			t.expect(QuitModel.canLeave(nil, "Playing", true)).toBe(false)
			t.expect(QuitModel.canLeave("", "Playing", true)).toBe(false)
		end)

		t.it("one press sends; one request at a time; an accepted leave is on its way", function()
			local leave = QuitModel.newLeave()
			t.expect({ QuitModel.leaveLabel(leave) }).toEqual({ "LOBBY", "Idle" })
			t.expect(QuitModel.pressLeave(leave, 10)).toBe("Send")
			t.expect(leave.Stage).toBe("Sending")
			t.expect({ QuitModel.leaveLabel(leave) }).toEqual({ "LEAVING...", "Busy" })
			t.expect(QuitModel.pressLeave(leave, 10.5)).toBeNil()
			t.expect(leave.Sent).toBe(1)
			QuitModel.replyLeave(leave, true, nil, 11)
			t.expect(leave.Stage).toBe("Left")
			t.expect(QuitModel.pressLeave(leave, 11.5)).toBeNil()
			t.expect(QuitModel.stepLeave(leave, 11 + QuitModel.Timeout + 0.1)).toBe(true) -- the screen never closed: it comes back
			t.expect(leave.Stage).toBe("Idle")
		end)

		t.it("a refusal has no words and the next press asks again; no answer times out", function()
			local leave = QuitModel.newLeave()
			QuitModel.pressLeave(leave, 0)
			QuitModel.replyLeave(leave, false, "InCombat", 0.2)
			t.expect(leave.Stage).toBe("Refused")
			t.expect(leave.Reason).toBe("InCombat")
			t.expect({ QuitModel.leaveLabel(leave) }).toEqual({ "LOBBY", "Refused" })
			t.expect(QuitModel.stepLeave(leave, 0.2 + QuitModel.RefusedHold / 2)).toBe(false)
			t.expect(QuitModel.stepLeave(leave, 0.2 + QuitModel.RefusedHold + 0.01)).toBe(true)
			t.expect(leave.Stage).toBe("Idle")
			t.expect(QuitModel.pressLeave(leave, 1)).toBe("Send")
			t.expect(QuitModel.stepLeave(leave, 1 + QuitModel.Timeout + 0.01)).toBe(true)
			t.expect(leave.Stage).toBe("Refused")
			t.expect(leave.Reason).toBe("Timeout")
			local idle = QuitModel.newLeave()
			QuitModel.replyLeave(idle, true, nil, 5) -- an answer to nothing this button sent
			t.expect(idle.Stage).toBe("Idle")
		end)

		t.it("never outruns the server's rate limit: a press over the budget is refused here", function()
			local limit = (Remotes :: any).RequestLeaveMatch.RateLimit
			t.expect(QuitModel.Burst).toBe(limit.Burst)
			t.expect(QuitModel.PerSecond).toBe(limit.PerSecond)
			t.expect({ QuitModel.Burst, QuitModel.PerSecond }).toEqual({ 2, 0.2 }) -- the timeline below counts on it
			local leave = QuitModel.newLeave()
			t.expect(QuitModel.pressLeave(leave, 0)).toBe("Send")
			QuitModel.replyLeave(leave, false, "InCombat", 0.1)
			t.expect(QuitModel.pressLeave(leave, 1)).toBe("Send")
			QuitModel.replyLeave(leave, false, "InCombat", 1.1)
			t.expect(QuitModel.pressLeave(leave, 2)).toBeNil() -- 0.4 of a request left: the server would drop it unanswered
			t.expect(leave.Stage).toBe("Refused")
			t.expect(leave.Reason).toBe("RateLimited")
			t.expect(leave.Sent).toBe(2)
			t.expect(QuitModel.pressLeave(leave, 5.3)).toBe("Send") -- refilled past one request and the margin
			local other = QuitModel.newLeave()
			QuitModel.pressLeave(other, 0)
			QuitModel.refuseLeave(other, "NoMatch", 0, true) -- it never left this client: its place comes back
			t.expect(other.Sent).toBe(0)
			t.expect(other.Tokens).toBe(QuitModel.Burst)
		end)

		t.it("with confirm the first press asks (LEAVE?, 3 s) and the second sends", function()
			local leave = QuitModel.newLeave()
			t.expect(QuitModel.pressLeave(leave, 0, true)).toBe("Arm")
			t.expect({ QuitModel.leaveLabel(leave) }).toEqual({ "LEAVE?", "Armed" })
			t.expect(leave.Sent).toBe(0)
			t.expect(QuitModel.pressLeave(leave, 1, true)).toBe("Send")
			t.expect(leave.Sent).toBe(1)
			local late = QuitModel.newLeave()
			QuitModel.pressLeave(late, 0, true)
			t.expect(QuitModel.stepLeave(late, QuitModel.ArmTime + 0.1)).toBe(true)
			t.expect(late.Stage).toBe("Idle")
			t.expect(QuitModel.pressLeave(late, QuitModel.ArmTime + 0.2, true)).toBe("Arm") -- it asks again
			t.expect(QuitModel.ArmTime).toBe(3)
		end)
	end)

	t.describe("Menus facade (settings-only): the leave path LOBBY uses", function()
		t.it("CanQuitMatch reads the live match id, phase and Deployed", function()
			withFacade(table.clone(IN_MATCH), function(menus, _net, facts)
				local app = menus._app
				t.expect(app.CanQuitMatch()).toBe(true)
				t.expect(menus:Inspect().CanQuitMatch).toBe(true)
				facts.Deployed = false -- in the lobby of a lobby server: its round runs without this player
				t.expect(app.CanQuitMatch()).toBe(false)
				facts.Deployed = nil
				t.expect(app.CanQuitMatch()).toBe(true)
				facts.Phase = "Results"
				t.expect(app.CanQuitMatch()).toBe(false)
				facts.Phase = "FinalPhase"
				facts.MatchId = nil
				t.expect(app.CanQuitMatch()).toBe(false)
			end)
		end)

		t.it("QuitMatch(true) sends ONE RequestLeaveMatch for the live match, quietly, whatever the flow last heard", function()
			withFacade(table.clone(IN_MATCH), function(menus, net)
				local app = menus._app
				t.expect(menus._flow.Phase).never.toBe("Playing") -- settings-only never follows it: the live attribute decides
				local sent, reason = app.QuitMatch(true)
				t.expect(sent).toBe(true)
				t.expect(reason).toBeNil()
				t.expect(net.Fired).toEqual({ { Name = "RequestLeaveMatch", Payload = { MatchId = "m1" } } })
				t.expect(app.IsQuitting()).toBe(true)
				t.expect(#menus._pendingToasts).toBe(0) -- quiet: the button shows the state
				local again, why = app.QuitMatch(true)
				t.expect(again).toBe(false)
				t.expect(why).toBe("Busy")
				t.expect(#net.Fired).toBe(1)
			end)
		end)

		t.it("without a match nothing is sent, and it says why", function()
			withFacade({ MatchId = nil, Phase = "Lobby", Deployed = false }, function(menus, net)
				local sent, reason = menus._app.QuitMatch(true)
				t.expect(sent).toBe(false)
				t.expect(reason).toBe("NoMatch")
				t.expect(#net.Fired).toBe(0)
				t.expect(menus._app.IsQuitting()).toBe(false)
			end)
		end)

		t.it("a refusal goes to App.QuitChanged with no toast, the panel stays, and the next request can go", function()
			withFacade(table.clone(IN_MATCH), function(menus, net, _facts, heard)
				menus:Open("Settings")
				menus._app.QuitMatch(true)
				net.Handlers.Notify(leftMatch(false, "InCombat"))
				t.expect(heard).toEqual({ { "Refused", "InCombat" } })
				t.expect(menus._app.IsQuitting()).toBe(false)
				t.expect(menus:IsOpen()).toBe(true)
				t.expect(#menus._pendingToasts).toBe(0)
				t.expect((menus._app.QuitMatch(true))).toBe(true)
				t.expect(#net.Fired).toBe(2)
			end)
		end)

		t.it("an accepted leave tells App.QuitChanged and closes the panel", function()
			withFacade(table.clone(IN_MATCH), function(menus, net, _facts, heard)
				menus:Open("Settings")
				t.expect(menus:IsOpen()).toBe(true)
				menus._app.QuitMatch(true)
				net.Handlers.Notify(leftMatch(true))
				t.expect(heard).toEqual({ { "Left" } })
				t.expect(menus:IsOpen()).toBe(false)
				t.expect(menus._app.IsQuitting()).toBe(false)
				t.expect(#menus._pendingToasts).toBe(0)
			end)
		end)

		t.it("a LeftMatch it did not ask for is still the match HUD's: no signal, the panel stays", function()
			withFacade(table.clone(IN_MATCH), function(menus, net, _facts, heard)
				menus:Open("Settings")
				net.Handlers.Notify(leftMatch(true)) -- the death screen's LOBBY: the HUD's own request
				t.expect(heard).toEqual({})
				t.expect(menus:IsOpen()).toBe(true)
				menus._app.QuitMatch(true)
				net.Handlers.Notify(leftMatch(false, "WrongMatch", "another-match")) -- an answer about another match
				t.expect(heard).toEqual({})
				t.expect(menus._app.IsQuitting()).toBe(true)
				net.Handlers.Notify({ Kind = "Callout", Data = { Id = "Go" } }) -- any other notification
				t.expect(heard).toEqual({})
				t.expect(menus:IsOpen()).toBe(true)
			end)
		end)

		t.it("no answer for QuitModel.Timeout: the request is dropped and App.QuitChanged says Timeout", function()
			withFacade(table.clone(IN_MATCH), function(menus, _net, _facts, heard)
				menus._app.QuitMatch(true)
				MenuSystem._quitTimeout(menus, os.clock() + QuitModel.Timeout - 1)
				t.expect(menus._app.IsQuitting()).toBe(true)
				MenuSystem._quitTimeout(menus, os.clock() + QuitModel.Timeout + 1)
				t.expect(menus._app.IsQuitting()).toBe(false)
				t.expect(heard).toEqual({ { "Refused", "Timeout" } })
				t.expect(#menus._pendingToasts).toBe(0)
			end)
		end)

		t.it("one leave path: the pause overlay's QUIT MATCH still toasts, and the screen sends nothing itself", function()
			withFacade(table.clone(IN_MATCH), function(menus, net)
				menus._app.QuitMatch()
				t.expect(#net.Fired).toBe(1)
				t.expect(#menus._pendingToasts).toBe(1) -- "Leaving the match..."
			end)
			local facade = (Menus :: any).Source :: string
			local _, senders = string.gsub(facade, '"RequestLeaveMatch", request', "")
			t.expect(senders).toBe(1) -- quitMatch, the one sender
			local screen = (Menus.Screens.SettingsFinal :: any).Source :: string
			t.expect(string.find(screen, "pcall(app.QuitMatch, true)", 1, true)).never.toBeNil()
			t.expect(string.find(screen, "Net.Fire", 1, true)).toBeNil()
		end)
	end)

	t.describe("SettingsFinal: the LOBBY button", function()
		t.it("is hidden in the lobby, and nothing else changes", function()
			local world = build()
			world.Match.Can = false
			openAt(world, 3)
			local screen = world.Screen
			local state = lobby(world)
			t.expect(state.Shown).toBe(false)
			t.expect(screen._lobbyButton.Visible).toBe(false)
			t.expect(state.ToastBox).toEqual(screen._L.Toast) -- the SAVE toast where it was designed
			t.expect(screen._resetButton.NextSelectionLeft).toBe(screen._back) -- today's links
			t.expect(screen._back.NextSelectionRight).toBe(screen._resetButton)
			bridge(world, "Press", "Lobby") -- nothing to press
			t.expect(world.Match.Quits).toBe(0)
			destroy(world)
		end)

		t.it("shows in a match, left of RESET with RESET's size and art and the footer's gap; RESET and SAVE stay put", function()
			local hidden = build()
			hidden.Match.Can = false
			openAt(hidden, 3)
			local resetWas = hidden.Screen._resetButton.Position
			local saveWas = hidden.Screen._saveButton.Position
			destroy(hidden)
			local world = build()
			openAt(world, 3)
			local screen = world.Screen
			local state = lobby(world)
			t.expect(state.Shown).toBe(true)
			t.expect(screen._lobbyButton.Visible).toBe(true)
			t.expect(state.Label).toBe("LOBBY")
			t.expect(state.Stage).toBe("Idle")
			local boxes = screen._boxes
			local lb, rb, sb = boxes[screen._lobbyButton], boxes[screen._resetButton], boxes[screen._saveButton]
			local gap = sb.x - (rb.x + rb.w)
			t.expect(lb.w).toBeCloseTo(rb.w, 0.5)
			t.expect(lb.h).toBeCloseTo(rb.h, 0.5)
			t.expect(lb.y).toBeCloseTo(rb.y, 0.5)
			t.expect(lb.x + lb.w + gap).toBeCloseTo(rb.x, 0.5)
			t.expect(screen._resetButton.Position).toBe(resetWas)
			t.expect(screen._saveButton.Position).toBe(saveWas)
			local art, resetArt = screen._lobbyButton:FindFirstChild("Art"), screen._resetButton:FindFirstChild("Art")
			t.expect(art ~= nil and resetArt ~= nil and (art :: any).Image == (resetArt :: any).Image).toBe(true) -- no picture of its own
			destroy(world)
		end)

		t.it("the gui attribute LobbyButton = false hides it everywhere, live", function()
			local world = build()
			world.Gui:SetAttribute("LobbyButton", false)
			openAt(world, 3)
			t.expect(lobby(world).Shown).toBe(false)
			world.Gui:SetAttribute("LobbyButton", true)
			task.wait() -- (attribute signals are deferred here)
			t.expect(lobby(world).Shown).toBe(true)
			world.Gui:SetAttribute("LobbyButton", false)
			task.wait()
			t.expect(lobby(world).Shown).toBe(false)
			t.expect(world.Screen._lobbyButton.Visible).toBe(false)
			destroy(world)
		end)

		t.it("LobbyConfirm = false: one press leaves (ONE quiet request, LEAVING... lit red until the answer)", function()
			local world = build()
			world.Gui:SetAttribute("LobbyConfirm", false)
			openAt(world, 3)
			bridge(world, "Press", "Lobby")
			t.expect(world.Match.Quits).toBe(1)
			t.expect(world.Match.Quiet).toBe(true)
			t.expect(lobby(world).Stage).toBe("Sending")
			bridge(world, "Step", 0.3)
			t.expect(lobby(world).Label).toBe("LEAVING...")
			local sure = world.Screen._lobbySureArt
			t.expect(sure ~= nil and (sure :: any).ImageTransparency < 0.05).toBe(true) -- RESET's red art, lit
			bridge(world, "Press", "Lobby") -- a press while the request is out sends nothing
			t.expect(Kit.activate(world.Screen._lobbyButton)).toBe(true) -- (A / Enter take the same path)
			t.expect(world.Match.Quits).toBe(1)
			world.App.QuitChanged:Fire("Left", nil)
			t.expect(lobby(world).Stage).toBe("Left") -- the facade closes the screen on it
			destroy(world)
		end)

		t.it("a refusal shakes the button, shows no text, and it works again", function()
			local world = build()
			openAt(world, 3)
			local button = world.Screen._lobbyButton
			local rest = button.Position.X.Scale
			leave(world)
			bridge(world, "Step", 0.5)
			world.App.QuitChanged:Fire("Refused", "InCombat") -- the 5 s combat lock
			local state = lobby(world)
			t.expect(state.Stage).toBe("Refused")
			t.expect(state.Reason).toBe("InCombat")
			t.expect(state.Shaking).toBe(true)
			bridge(world, "Step", 0.04)
			t.expect(math.abs(button.Position.X.Scale - rest) > 1e-4).toBe(true) -- mid-shake
			t.expect(lobby(world).Label).toBe("LOBBY") -- no words for it
			bridge(world, "Step", 0.5)
			state = lobby(world)
			t.expect(state.Stage).toBe("Idle")
			t.expect(state.Shaking).toBe(false)
			t.expect(button.Position.X.Scale).toBeCloseTo(rest, 1e-6)
			local sure = world.Screen._lobbySureArt
			t.expect(sure ~= nil and (sure :: any).ImageTransparency > 0.95).toBe(true) -- grey again
			leave(world)
			t.expect(world.Match.Quits).toBe(2)
			destroy(world)
		end)

		t.it("a request that could not be sent shakes too, and no answer times out", function()
			local world = build()
			openAt(world, 3)
			world.Match.Sends, world.Match.Why = false, "NoMatch"
			leave(world)
			local state = lobby(world)
			t.expect(state.Stage).toBe("Refused")
			t.expect(state.Reason).toBe("NoMatch")
			t.expect(state.Sent).toBe(0)
			bridge(world, "Step", 1)
			world.Match.Sends, world.Match.Why = true, nil
			leave(world)
			t.expect(lobby(world).Stage).toBe("Sending")
			bridge(world, "Step", QuitModel.Timeout + 0.1)
			state = lobby(world)
			t.expect(state.Stage).toBe("Refused")
			t.expect(state.Reason).toBe("Timeout")
			destroy(world)
		end)

		t.it("asks first (the default): LEAVE? lit red, the second press leaves; RESET's SURE? and it never ask together", function()
			local world = build()
			t.expect(world.Gui:GetAttribute("LobbyConfirm")).never.toBe(false) -- the template's switch (true, or not there)
			openAt(world, 3)
			t.expect(lobby(world).Confirm).toBe(true)
			bridge(world, "Press", "Lobby")
			t.expect(world.Match.Quits).toBe(0)
			bridge(world, "Step", 0.2)
			local state = lobby(world)
			t.expect(state.Stage).toBe("Armed")
			t.expect(state.Label).toBe("LEAVE?")
			local sure = world.Screen._lobbySureArt
			t.expect(sure ~= nil and (sure :: any).ImageTransparency < 0.05).toBe(true) -- RESET's red art, lit
			bridge(world, "Press", "Reset") -- RESET asks: LOBBY lets go
			t.expect(bridge(world, "Inspect").Armed).toBe(true)
			t.expect(lobby(world).Stage).toBe("Idle")
			bridge(world, "Press", "Lobby") -- and the other way round
			t.expect(bridge(world, "Inspect").Armed).toBe(false)
			t.expect(lobby(world).Stage).toBe("Armed")
			bridge(world, "Press", "Lobby")
			t.expect(world.Match.Quits).toBe(1)
			t.expect(world.Match.Quiet).toBe(true)
			t.expect(lobby(world).Stage).toBe("Sending")
			bridge(world, "Step", 0.3)
			t.expect(lobby(world).Label).toBe("LEAVING...")
			bridge(world, "Press", "Lobby") -- a press while the request is out sends nothing
			t.expect(world.Match.Quits).toBe(1)
			destroy(world)
		end)

		t.it("asks first with no LobbyConfirm attribute at all (the code's own default)", function()
			local world = build()
			world.Gui:SetAttribute("LobbyConfirm", nil)
			openAt(world, 3)
			t.expect(lobby(world).Confirm).toBe(true)
			bridge(world, "Press", "Lobby")
			t.expect(world.Match.Quits).toBe(0)
			t.expect(lobby(world).Stage).toBe("Armed")
			bridge(world, "Press", "Lobby")
			t.expect(world.Match.Quits).toBe(1)
			destroy(world)
		end)

		t.it("LEAVE? runs out after 3 s without sending, and the button reads LOBBY again", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Press", "Lobby")
			bridge(world, "Step", QuitModel.ArmTime + 0.2)
			local state = lobby(world)
			t.expect(state.Stage).toBe("Idle")
			t.expect(state.Label).toBe("LOBBY")
			t.expect(world.Match.Quits).toBe(0)
			destroy(world)
		end)

		t.it("follows the match: it goes when the match can no longer be left and pops back in when one can", function()
			local world = build()
			openAt(world, 3)
			local screen = world.Screen
			t.expect(lobby(world).Shown).toBe(true)
			local with = lobby(world).ToastBox
			world.Match.Can = false -- the round ended with the screen up
			world.App.MatchChanged:Fire()
			local state = lobby(world)
			t.expect(state.Shown).toBe(false)
			t.expect(screen._lobbyButton.Visible).toBe(false)
			t.expect(state.ToastBox).toEqual(screen._L.Toast)
			t.expect(screen._resetButton.NextSelectionLeft).toBe(screen._back)
			world.Match.Can = true
			world.App.MatchChanged:Fire()
			t.expect(lobby(world).Shown).toBe(true)
			t.expect(screen._lobbyButton.Size.X.Scale).toBe(0) -- it pops in from nothing
			bridge(world, "Step", 0.6)
			t.expect(screen._lobbyButton.Size.X.Scale).toBeGreaterThan(0.1)
			t.expect(lobby(world).ToastBox).toEqual(with)
			t.expect(screen._resetButton.NextSelectionLeft).toBe(screen._lobbyButton)
			destroy(world)
		end)

		t.it("a request on its way keeps it up until the answer, then it follows the match again", function()
			local world = build()
			openAt(world, 3)
			leave(world)
			world.Match.Can = false -- Deployed went false just before the answer arrived
			world.App.MatchChanged:Fire()
			t.expect(lobby(world).Shown).toBe(true)
			world.App.QuitChanged:Fire("Refused", "NotParticipant")
			t.expect(lobby(world).Shown).toBe(false)
			destroy(world)
		end)

		t.it("the SAVE toast ends 14 px before it on the board and on a phone; with no room it stays as designed", function()
			local world = build()
			openAt(world, 3)
			local state = lobby(world)
			local designed = world.Screen._L.Toast
			t.expect(state.ToastBox.x + state.ToastBox.w).toBeCloseTo(state.Box.x - 14, 1e-6)
			t.expect(state.ToastBox.w).toBeCloseTo(designed.w, 1e-6) -- slid left, not narrowed
			t.expect(state.ToastBox.y).toBe(designed.y)
			bridge(world, "Press", "Save")
			t.expect(bridge(world, "Inspect").Toast).toBe("SETTINGS SAVED")
			destroy(world)
			local phone = build("Touch")
			bridge(phone, "Viewport", Vector2.new(844, 390))
			openAt(phone, 3)
			state = lobby(phone)
			designed = phone.Screen._L.Toast
			t.expect(state.Shown).toBe(true)
			t.expect(state.ToastBox.x).toBe(designed.x)
			t.expect(state.ToastBox.x + state.ToastBox.w).toBeCloseTo(state.Box.x - 14, 1e-6)
			t.expect(state.ToastBox.w >= designed.w * 0.75).toBe(true)
			t.expect(state.Box.x + state.Box.w).toBeCloseTo(phone.Screen._L.Reset.x - 8, 1e-6) -- left of RESET, the phone's gap
			destroy(phone)
			local tablet = build("Touch")
			bridge(tablet, "Viewport", Vector2.new(1024, 768))
			openAt(tablet, 3)
			t.expect(lobby(tablet).Shown).toBe(true)
			t.expect(lobby(tablet).ToastBox).toEqual(tablet.Screen._L.Toast)
			destroy(tablet)
		end)

		t.it("a very narrow phone: LOBBY, RESET and SAVE share the panel's width while LOBBY shows", function()
			local world = build("Touch")
			bridge(world, "Viewport", Vector2.new(568, 320))
			openAt(world, 3)
			local screen = world.Screen
			local L = screen._L
			local boxes = screen._boxes
			local lb, rb, sb = boxes[screen._lobbyButton], boxes[screen._resetButton], boxes[screen._saveButton]
			t.expect(lobby(world).Shown).toBe(true)
			t.expect(L.Squeeze).never.toBeNil()
			t.expect(lb.x).toBeCloseTo(L.Panel.x + 22, 1e-6) -- inside the panel, at its side margin
			t.expect(lb.x + lb.w < rb.x and rb.x + rb.w < sb.x).toBe(true) -- side by side
			t.expect(lb.w).toBeCloseTo(rb.w, 1e-6)
			t.expect(rb.w).toBeCloseTo(sb.w, 1e-6)
			t.expect(sb.x + sb.w).toBeCloseTo(L.Save.x + L.Save.w, 1e-6) -- SAVE keeps its right edge
			world.Match.Can = false
			world.App.MatchChanged:Fire()
			boxes = screen._boxes
			t.expect(boxes[screen._resetButton]).toEqual(L.Reset) -- without LOBBY: RESET and SAVE as designed
			t.expect(boxes[screen._saveButton]).toEqual(L.Save)
			destroy(world)
			local wide = build("Touch")
			bridge(wide, "Viewport", Vector2.new(844, 390))
			openAt(wide, 3)
			t.expect(wide.Screen._L.Squeeze).toBeNil() -- an ordinary phone: nothing is squeezed
			t.expect(wide.Screen._boxes[wide.Screen._resetButton]).toEqual(wide.Screen._L.Reset)
			destroy(wide)
		end)

		t.it("a 4:3 tablet: the version line steps aside while LOBBY shows; a wide tablet keeps it", function()
			local world = build("Touch")
			bridge(world, "Viewport", Vector2.new(1024, 768))
			openAt(world, 3)
			local version = world.Screen._version
			t.expect(version).never.toBeNil()
			t.expect(lobby(world).Shown).toBe(true)
			t.expect(version.Visible).toBe(false) -- LOBBY would sit on its words
			world.Match.Can = false
			world.App.MatchChanged:Fire()
			t.expect(version.Visible).toBe(true) -- back with LOBBY gone
			destroy(world)
			local wide = build("Touch")
			bridge(wide, "Viewport", Vector2.new(1464, 640))
			openAt(wide, 3)
			t.expect(lobby(wide).Shown).toBe(true)
			t.expect(wide.Screen._version.Visible).toBe(true)
			destroy(wide)
			local board = build()
			openAt(board, 3)
			t.expect(board.Screen._version.Visible).toBe(true) -- the board has room for both
			destroy(board)
		end)

		t.it("gamepad: the D-pad reaches it from RESET and BACK, A presses it, the ring sits on it", function()
			local world = build("Gamepad")
			bridge(world, "Freeze", 1000)
			world.Screen:Show()
			task.wait(0.3) -- the pad's first row is selected 0.21 s after Show
			bridge(world, "At", 3)
			local screen = world.Screen
			local button, reset, back = screen._lobbyButton, screen._resetButton, screen._back
			t.expect(reset.NextSelectionLeft).toBe(button)
			t.expect(button.NextSelectionRight).toBe(reset)
			t.expect(button.NextSelectionLeft).toBe(back)
			t.expect(back.NextSelectionRight).toBe(button)
			t.expect(button.NextSelectionUp).never.toBeNil() -- up to the page's last row
			t.expect(reset.NextSelectionRight).toBe(screen._saveButton) -- the rest of the footer as it was
			t.expect(button.Selectable).toBe(true)
			t.expect(button.SelectionImageObject).toBe(screen._blank) -- the screen's own ring, not the engine's box
			bridge(world, "Focus", "Lobby")
			bridge(world, "Step", 0.3)
			local state = bridge(world, "Inspect")
			t.expect(state.Focus).toBe("ButtonLobby")
			t.expect(state.Ring).toBe(true)
			t.expect(Kit.activate(button)).toBe(true) -- A (and Enter) activate the selected button: it asks
			t.expect(lobby(world).Stage).toBe("Armed")
			t.expect(world.Match.Quits).toBe(0)
			Kit.activate(button) -- and A again leaves
			t.expect(world.Match.Quits).toBe(1)
			destroy(world)
		end)

		t.it("a template without Footer.Lobby gets a copy of RESET; one with the part uses it", function()
			local made = build(nil, true)
			openAt(made, 3)
			local screen = made.Screen
			local state = lobby(made)
			t.expect(state.Made).toBe(true)
			t.expect(state.Shown).toBe(true)
			t.expect(state.Label).toBe("LOBBY")
			local boxes = screen._boxes
			local lb, rb, sb = boxes[screen._lobbyButton], boxes[screen._resetButton], boxes[screen._saveButton]
			t.expect(lb.x + lb.w + (sb.x - (rb.x + rb.w))).toBeCloseTo(rb.x, 1e-6)
			t.expect(lb.w).toBe(rb.w)
			bridge(made, "Press", "Lobby")
			bridge(made, "Press", "Lobby")
			t.expect(made.Match.Quits).toBe(1)
			destroy(made)
			local footer = template():FindFirstChild("Footer", true)
			local part = if footer ~= nil then footer:FindFirstChild("Lobby") else nil
			if part ~= nil then
				local world = build()
				openAt(world, 3)
				t.expect(lobby(world).Made).toBe(false)
				t.expect(part:IsA("GuiButton") and not (part :: GuiButton).Visible).toBe(true) -- hidden in the template: the binder shows it
				destroy(world)
			end
		end)

		t.it("nothing steps while it idles, and every visible button is a live one", function()
			local world = build()
			openAt(world, 12)
			local state = bridge(world, "Inspect")
			t.expect(state.Lobby.Shown).toBe(true)
			t.expect(state.Busy).toBe(false)
			t.expect(state.Stepping).toBe(false)
			local screen = world.Screen
			local known: { [Instance]: boolean } = { [screen._back] = true, [screen._resetButton] = true, [screen._saveButton] = true, [screen._lobbyButton] = true }
			for _, tab in screen._tabs do
				known[tab.Button] = true
			end
			local dead = {}
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiButton") and not known[d] and d.Name ~= "UiFxHitArea" then
					local inRow, hidden = false, false
					for _, page in screen._pages do
						for _, rv in page.Rows do
							inRow = inRow or d:IsDescendantOf(rv.View.Gui)
						end
					end
					local a: Instance? = d
					while a ~= nil and a ~= world.Gui do
						hidden = hidden or (a:IsA("GuiObject") and not a.Visible)
						a = a.Parent
					end
					if not inRow and not hidden then
						table.insert(dead, d:GetFullName())
					end
				end
			end
			t.expect(dead).toEqual({})
			destroy(world)
		end)
	end)

	t.describe("SettingsFinal + the facade: LOBBY end to end (client side)", function()
		local function onFacade(facts: Facts, body: (menus: any, net: any, call: (...any) -> any) -> ())
			withFacade(facts, function(menus, net)
				local gui = ScreenCloner.CloneScreen(template(), nil, 57)
				local canvas = Instance.new("Frame")
				local screen = SettingsFinal.new(menus._app, canvas, gui, nil)
				local function call(...: any): any
					return (gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke(...)
				end
				local ok, problem = pcall(function()
					menus:Open("Settings")
					call("Freeze", 1000)
					screen:Show()
					call("At", 3)
					body(menus, net, call)
				end)
				screen:Destroy()
				gui:Destroy()
				canvas:Destroy()
				if not ok then
					error(problem, 0)
				end
			end)
		end

		t.it("LEAVE? -> press again -> RequestLeaveMatch; a refusal shakes; an accepted leave closes the panel", function()
			onFacade(table.clone(IN_MATCH), function(menus, net, call)
				t.expect(call("Inspect").Lobby.Shown).toBe(true)
				call("Press", "Lobby") -- it asks first
				t.expect(call("Inspect").Lobby.Stage).toBe("Armed")
				t.expect(#net.Fired).toBe(0)
				call("Press", "Lobby")
				t.expect(net.Fired).toEqual({ { Name = "RequestLeaveMatch", Payload = { MatchId = "m1" } } })
				t.expect(call("Inspect").Lobby.Stage).toBe("Sending")
				call("Step", 0.2)
				net.Handlers.Notify(leftMatch(false, "InCombat"))
				local state = call("Inspect").Lobby
				t.expect(state.Stage).toBe("Refused")
				t.expect(state.Shaking).toBe(true)
				t.expect(menus:IsOpen()).toBe(true)
				call("Step", 1.2)
				call("Press", "Lobby")
				call("Press", "Lobby")
				t.expect(#net.Fired).toBe(2)
				net.Handlers.Notify(leftMatch(true))
				t.expect(call("Inspect").Lobby.Stage).toBe("Left")
				t.expect(menus:IsOpen()).toBe(false) -- the facade closed the panel: the lobby, or the trip back, takes over
			end)
		end)

		t.it("in the lobby of a lobby server (Deployed false, a bot round Playing) the same screen shows no LOBBY", function()
			onFacade({ MatchId = "m1", Phase = "Playing", Deployed = false }, function(_menus, net, call)
				t.expect(call("Inspect").Lobby.Shown).toBe(false)
				call("Press", "Lobby")
				t.expect(#net.Fired).toBe(0)
			end)
		end)
	end)
end
