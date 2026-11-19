--!strict
-- Lobby/LateScreens (2026-10-08, reference/lobby_bootrace): the lobby's screens bind even when UiScreens binds them
-- after their 30 s wait ran out (a slow client boot once took ~55 s). A fake UiScreens whose WaitFor returns nil at
-- first drives LobbyController.LateScreens: the late list in wait order, the bind on UiScreens.Bound / Ready (once,
-- in the order UiScreens binds them), the give-up only once UiScreens is ready without the screen, Destroy, a binder
-- that errors or binds re-entrantly; then the catch-up rule (the screen the flow already shows comes up again), and
-- the real LobbyScreen binder bound late over a detached, script-free clone of the authored screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local LateScreens = require(Lobby.LateScreens)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)

local SCREENS = Keys.UiScreens
local LOBBY = SCREENS.LobbyScreen
local WEAPONS = SCREENS.WeaponsScreen -- (2026-10-13) replaced LoadoutScreen + LoadoutEditScreen
local SHOP = SCREENS.WeaponShopScreen
local CARD = SCREENS.MonetizationPackScreen
local HUD = SCREENS.GunPreviewScreen

-- What LobbyController waits for, in its order: its own three screens (bindScreens), then the showroom's two.
local WAITED = { LOBBY, WEAPONS, SHOP, CARD, HUD }

type FakeUi = {
	Guis: { [string]: ScreenGui },
	Waits: { string },
	Timeouts: { any },
	ReadyNow: boolean,
	Bound: any?,
	Ready: any?,
	Made: { Instance },
	WaitFor: (self: FakeUi, name: string, timeout: number?) -> ScreenGui?,
	Get: (self: FakeUi, name: string) -> ScreenGui?,
	IsReady: (self: FakeUi) -> boolean,
}

-- A UiScreens still binding (a slow boot): WaitFor returns at once with what it has, nil for a screen not bound yet
-- (its wait "ran out"). signals = which of Bound / Ready it has (default both; an older UiScreens had no Bound).
local function fakeUi(signals: { string }?): FakeUi
	local ui: FakeUi = {
		Guis = {},
		Waits = {},
		Timeouts = {},
		ReadyNow = false,
		Bound = nil,
		Ready = nil,
		Made = {},
		WaitFor = function(self: FakeUi, name: string, timeout: number?): ScreenGui?
			table.insert(self.Waits, name)
			table.insert(self.Timeouts, if timeout == nil then "default" else timeout)
			return self.Guis[name]
		end,
		Get = function(self: FakeUi, name: string): ScreenGui?
			return self.Guis[name]
		end,
		IsReady = function(self: FakeUi): boolean
			return self.ReadyNow
		end,
	}
	for _, key in signals or { "Bound", "Ready" } do
		(ui :: any)[key] = Signal.new()
	end
	return ui
end

-- UiScreens binds `name` now (its clone appears, then Bound fires); gui = a real clone, else a bare ScreenGui.
local function bind(ui: FakeUi, name: string, gui: ScreenGui?): ScreenGui
	local screen = gui
	if screen == nil then
		local made = Instance.new("ScreenGui")
		made.Name = name
		table.insert(ui.Made, made)
		screen = made
	end
	ui.Guis[name] = screen :: ScreenGui
	if ui.Bound ~= nil then
		ui.Bound:Fire(name)
	end
	return screen :: ScreenGui
end

-- UiScreens bound everything it had (Ready fires).
local function finish(ui: FakeUi)
	ui.ReadyNow = true
	if ui.Ready ~= nil then
		ui.Ready:Fire()
	end
end

local function cleanup(ui: FakeUi)
	for _, made in ui.Made do
		made:Destroy()
	end
	for _, key in { "Bound", "Ready" } do
		local signal = (ui :: any)[key]
		if signal ~= nil then
			signal:Destroy()
		end
	end
end

type Calls = { Bound: { string }, Guis: { [string]: ScreenGui }, Missing: { string } }

local function recorder(onBind: ((name: string, gui: ScreenGui) -> ())?): (Calls, LateScreens.Handlers)
	local calls: Calls = { Bound = {}, Guis = {}, Missing = {} }
	return calls, {
		Bind = function(name: string, gui: ScreenGui)
			table.insert(calls.Bound, name)
			calls.Guis[name] = gui
			if onBind ~= nil then
				onBind(name, gui)
			end
		end,
		Missing = function(name: string)
			table.insert(calls.Missing, name)
		end,
	}
end

local function templates(): Instance?
	return (ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui))
end

local function clone(name: string): ScreenGui?
	local folder = templates()
	local template = if folder ~= nil then folder:FindFirstChild(name) else nil
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(template, nil, 40)
end

return function(t: TestKit.Context)
	t.describe("the waits over a slow UiScreens (WaitFor returns nil at first)", function()
		t.it("hands back a screen UiScreens has and lists the ones whose wait ran out as late, in wait order", function()
			local ui = fakeUi()
			bind(ui, WEAPONS) -- bound before the lobby waited (nobody listens yet)
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			t.expect(tracker:Wait(LOBBY)).toBeNil()
			t.expect(tracker:Wait(WEAPONS)).toBe(ui.Guis[WEAPONS])
			t.expect(tracker:Wait(SHOP)).toBeNil()
			t.expect(ui.Waits).toEqual({ LOBBY, WEAPONS, SHOP })
			t.expect(ui.Timeouts).toEqual({ "default", "default", "default" }) -- UiScreens' own 30 s, as before
			t.expect(tracker:GetLate()).toEqual({ LOBBY, SHOP })
			t.expect(tracker:IsLate(LOBBY)).toBe(true)
			t.expect(tracker:IsLate(WEAPONS)).toBe(false)
			t.expect(tracker:GetHistory()).toEqual({ "late:" .. LOBBY, "wait:" .. WEAPONS, "late:" .. SHOP })
			-- nothing binds before the first pass is over (Watch)
			t.expect(calls.Bound).toEqual({})
			t.expect(calls.Missing).toEqual({})
			tracker:Destroy()
			cleanup(ui)
		end)

		t.it("binds a late screen once UiScreens binds it (Bound), once, in the order UiScreens binds them", function()
			local ui = fakeUi()
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(LOBBY)
			tracker:Wait(SHOP)
			tracker:Watch()
			t.expect(calls.Bound).toEqual({})
			t.expect(tracker:GetLate()).toEqual({ LOBBY, SHOP })
			bind(ui, SCREENS.JudgingScreen) -- another screen: still waiting
			t.expect(calls.Bound).toEqual({})
			local shop = bind(ui, SHOP)
			t.expect(calls.Bound).toEqual({ SHOP })
			t.expect(calls.Guis[SHOP]).toBe(shop)
			t.expect(tracker:GetLate()).toEqual({ LOBBY })
			local lobby = bind(ui, LOBBY)
			t.expect(calls.Bound).toEqual({ SHOP, LOBBY })
			t.expect(calls.Guis[LOBBY]).toBe(lobby)
			t.expect(tracker:GetLate()).toEqual({})
			-- nothing late any more: the signals are dropped, a later Bound / Ready binds nothing twice
			bind(ui, LOBBY)
			finish(ui)
			t.expect(calls.Bound).toEqual({ SHOP, LOBBY })
			t.expect(calls.Missing).toEqual({})
			t.expect(tracker:GetHistory()).toEqual({ "late:" .. LOBBY, "late:" .. SHOP, "bind:" .. SHOP, "bind:" .. LOBBY })
			tracker:Destroy()
			cleanup(ui)
		end)

		t.it("binds at Watch what UiScreens bound between the wait running out and the end of the first pass", function()
			local ui = fakeUi()
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(LOBBY)
			bind(ui, LOBBY) -- while the other screens were waited for: nobody listened yet
			t.expect(calls.Bound).toEqual({})
			tracker:Watch()
			t.expect(calls.Bound).toEqual({ LOBBY })
			t.expect(tracker:GetLate()).toEqual({})
			tracker:Destroy()
			cleanup(ui)
		end)

		t.it("binds on Ready alone when UiScreens has no Bound signal", function()
			local ui = fakeUi({ "Ready" })
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(CARD)
			tracker:Watch()
			bind(ui, CARD) -- no Bound to fire
			t.expect(calls.Bound).toEqual({})
			finish(ui)
			t.expect(calls.Bound).toEqual({ CARD })
			t.expect(calls.Missing).toEqual({})
			tracker:Destroy()
			cleanup(ui)
		end)

		t.it("gives a screen up only once UiScreens is ready without it (Missing once, never a bind)", function()
			local ui = fakeUi()
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(LOBBY)
			tracker:Wait(CARD)
			tracker:Watch()
			bind(ui, LOBBY)
			t.expect(calls.Missing).toEqual({}) -- still binding: the card may come yet
			t.expect(tracker:GetLate()).toEqual({ CARD })
			finish(ui)
			t.expect(calls.Bound).toEqual({ LOBBY })
			t.expect(calls.Missing).toEqual({ CARD })
			t.expect(tracker:GetLate()).toEqual({})
			bind(ui, CARD) -- too late: given up
			t.expect(calls.Bound).toEqual({ LOBBY })
			t.expect(calls.Missing).toEqual({ CARD })
			-- a UiScreens already ready without a screen: given up at Watch
			local readyUi = fakeUi()
			finish(readyUi)
			local readyCalls, readyHandlers = recorder()
			local readyTracker = LateScreens.new(readyUi, readyHandlers)
			t.expect(readyTracker:Wait(HUD)).toBeNil()
			readyTracker:Watch()
			t.expect(readyCalls.Missing).toEqual({ HUD })
			t.expect(readyCalls.Bound).toEqual({})
			tracker:Destroy()
			readyTracker:Destroy()
			cleanup(ui)
			cleanup(readyUi)
		end)

		t.it("binds nothing after Destroy", function()
			local ui = fakeUi()
			local calls, handlers = recorder()
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(LOBBY)
			tracker:Watch()
			tracker:Destroy()
			t.expect(tracker:GetLate()).toEqual({})
			bind(ui, LOBBY)
			finish(ui)
			tracker:Flush()
			t.expect(calls.Bound).toEqual({})
			t.expect(calls.Missing).toEqual({})
			cleanup(ui)
		end)

		t.it("a binder that errors leaves the other late screens binding", function()
			local ui = fakeUi()
			local calls, handlers = recorder(function(name: string, _gui: ScreenGui)
				if name == WEAPONS then
					error("binder broke (on purpose)")
				end
			end)
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(WEAPONS)
			tracker:Wait(SHOP)
			tracker:Watch()
			bind(ui, WEAPONS) -- logs one warning (on purpose)
			bind(ui, SHOP)
			t.expect(calls.Bound).toEqual({ WEAPONS, SHOP })
			t.expect(tracker:GetLate()).toEqual({})
			t.expect(table.find(tracker:GetHistory(), "error:" .. WEAPONS)).never.toBeNil()
			tracker:Destroy()
			cleanup(ui)
		end)

		t.it("a binder that makes UiScreens bind another late screen: it binds in the same pass", function()
			local ui = fakeUi()
			local shopGui = Instance.new("ScreenGui")
			table.insert(ui.Made, shopGui)
			local calls, handlers = recorder(function(name: string, _gui: ScreenGui)
				if name == LOBBY then
					bind(ui, SHOP, shopGui) -- Bound fires while the tracker is still binding the lobby
				end
			end)
			local tracker = LateScreens.new(ui, handlers)
			tracker:Wait(SHOP) -- ahead of the lobby on the late list
			tracker:Wait(LOBBY)
			tracker:Watch()
			bind(ui, LOBBY)
			t.expect(calls.Bound).toEqual({ LOBBY, SHOP })
			t.expect(calls.Guis[SHOP]).toBe(shopGui)
			t.expect(tracker:GetLate()).toEqual({})
			tracker:Destroy()
			cleanup(ui)
		end)
	end)

	t.describe("the catch-up rule (LateScreens.catchUp)", function()
		local function plan(name: string, changes: { [string]: any }?): LateScreens.CatchUp
			local context: { [string]: any } = { Started = true, Shown = LOBBY, RoomOpen = false, Exiting = false }
			for key, value in changes or {} do
				context[key] = value
			end
			return LateScreens.catchUp(name, context :: any)
		end

		t.it("shows again the screen the open lobby already shows (UiScreens refused it while unbound)", function()
			t.expect(plan(LOBBY)).toEqual({ Show = true, Exit = false })
			t.expect(plan(SHOP, { Shown = SHOP })).toEqual({ Show = true, Exit = false })
			t.expect(plan(WEAPONS, { Shown = WEAPONS })).toEqual({ Show = true, Exit = false })
		end)

		t.it("nothing to show before the lobby starts, for a screen the flow doesn't show, or under the showroom", function()
			t.expect(plan(LOBBY, { Started = false })).toEqual({ Show = false, Exit = false })
			t.expect(plan(SHOP)).toEqual({ Show = false, Exit = false }) -- the lobby shows: the shop binds quietly
			local deployed = LateScreens.catchUp(LOBBY, { Started = true, Shown = nil, RoomOpen = false, Exiting = false })
			t.expect(deployed).toEqual({ Show = false, Exit = false }) -- deployed: no lobby screen
			t.expect(plan(CARD)).toEqual({ Show = false, Exit = false }) -- the card opens itself (join popup)
			t.expect(plan(LOBBY, { RoomOpen = true })).toEqual({ Show = false, Exit = false }) -- closing the room shows it
		end)

		t.it("a lobby screen under the deploy splatter shows and leaves again; no other screen exits", function()
			t.expect(plan(LOBBY, { Exiting = true })).toEqual({ Show = true, Exit = true })
			t.expect(plan(SHOP, { Shown = SHOP, Exiting = true })).toEqual({ Show = true, Exit = false })
			t.expect(plan(LOBBY, { Exiting = true, Started = false })).toEqual({ Show = false, Exit = false })
		end)
	end)

	if templates() == nil then
		t.skip("late lobby screens on the authored templates (the designer's screens are not in this place)", function() end)
		return
	end

	t.describe("the authored screens", function()
		t.it("every screen the lobby waits for is an authored designer screen (else it would be given up)", function()
			local folder = templates() :: Instance
			for _, name in WAITED do
				local template = folder:FindFirstChild(name)
				t.expect(if template ~= nil and template:IsA("ScreenGui") then name else "missing: " .. name).toBe(name)
			end
		end)

		t.it("the real LobbyScreen binder bound late (after its wait ran out) works like one bound on time", function()
			local gui = clone(LOBBY)
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local ui = fakeUi()
			table.insert(ui.Made, gui)
			local binder: LobbyScreen.Binder? = nil
			local opened: { string } = {}
			local deploys = 0
			local _calls, handlers = recorder(function(name: string, late: ScreenGui)
				if name == LOBBY then
					-- what LobbyController's bindLobby does
					local made = LobbyScreen.new(late, {
						Open = function(screen: string)
							table.insert(opened, screen)
						end,
						Deploy = function()
							deploys += 1
						end,
						Settings = function() end,
						Soon = function(_button: GuiObject, _what: string) end,
					}, nil)
					made:SetCurrency(1250, nil)
					binder = made
				end
			end)
			local tracker = LateScreens.new(ui, handlers)
			t.expect(tracker:Wait(LOBBY)).toBeNil() -- the 30 s ran out: no binder yet
			tracker:Watch()
			t.expect(binder).toBeNil()
			bind(ui, LOBBY, gui)
			t.expect(binder).never.toBeNil()
			if binder == nil then
				return
			end
			local lobby = binder :: LobbyScreen.Binder
			t.expect(lobby.Gui).toBe(gui)
			t.expect(lobby:Inspect().Currency.Coins).toBe("1,250")
			lobby:SetSpawn("Ready", true, "Press F")
			t.expect(lobby:Inspect().Prompt).toBe("Press F")
			t.expect(UiFx.Activate(lobby.Spawn :: GuiButton)).toBe(true)
			t.expect(deploys).toBe(1)
			UiFx.Activate(gui:FindFirstChild("ShopBtn", true) :: Instance)
			t.expect(opened).toEqual({ "Shop" })
			t.expect(tracker:GetLate()).toEqual({})
			lobby:Destroy()
			tracker:Destroy()
			cleanup(ui)
		end)
	end)
end
