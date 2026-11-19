--!strict
--[[
	GamemodeSelectorFlow.spec (Gamemode Selector build, gs-specs, 2026-11-13; plan reference/gamemode_selector/PLAN.md
	§2 / §7 / §8 (D3, D4, D21, D22), contract reference/gamemode_selector/build/CONTRACT.md §2 / §4 / §6, record
	build/specs/CHANGES.md): how the selector plugs into the game.
	  * The names the swap keeps: Keys.UiScreens / LobbyFlow.ScreenNames / GamemodesController.ScreenName =
	    "GamemodesScreen", MatchmakingController.HideUnder (G6), InputRouting's Back on the Gamemodes screen (D3).
	  * ScreenPolicy keeps GamemodesScreen a Menu screen at DisplayOrder 45 with the SPAWN OpenWipe on open and Pop on
	    close; the selector template has no `Minimal` child, so UiScreens' minimal no-wipe path never takes it (D21).
	  * LobbyController.LobbyFlow D22 (LobbyFlow.PartyOverGamemodes): the party screen opened from the selector stacks
	    over it and Back returns to it; Party from the lobby, other menus from the selector, and the false rollback as
	    before.
	  * GamemodesController's dispatcher: gui Version "GamemodeSelector" binds GamemodesController.GamemodesSelector
	    (Design "GamemodeSelector", StayOpen); today's Minimal gui (the rollback) still binds GamemodesMinimal; through
	    the real controller a card press queues 0.12 s later and the screen stays open (G4), Match found closes it 1.2 s
	    later through the binder's HandleBack (G5: the fly-in close goes Back once), the searched card stops the search.
	The dispatcher and LobbyFlow parts depend on the lead's hunks, the binder and the template: each skips with its
	reason until its piece is live. Nothing is drawn; clones are non-Archivable and parked in ServerStorage.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local GamemodesFolder = Controllers:FindFirstChild("GamemodesController")
local SelectorModule = if GamemodesFolder ~= nil then GamemodesFolder:FindFirstChild("GamemodesSelector") else nil
local LobbyFolder = Controllers:FindFirstChild("LobbyController")
local FlowModule = if LobbyFolder ~= nil then LobbyFolder:FindFirstChild("LobbyFlow") else nil
local RoutingModule = if LobbyFolder ~= nil then LobbyFolder:FindFirstChild("InputRouting") else nil
local UiScreensModule = Controllers:FindFirstChild("UiScreens")
local PolicyModule = if UiScreensModule ~= nil then UiScreensModule:FindFirstChild("ScreenPolicy") else nil

local FOLDER = "GamemodeSelectorFlowSpec"
local SCREEN = "GamemodesScreen"

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, v in list do
		if v == value then
			n += 1
		end
	end
	return n
end

-- the selector template: UI.GamemodesScreen once swapped (Version "GamemodeSelector"), else the Drafts build
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild(SCREEN)
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "GamemodeSelector" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Selector") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
end

-- today's Minimal gui (the rollback): parked as Drafts.GamemodesScreen_Minimal after the swap, UI.GamemodesScreen before
local function rollbackGui(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Minimal") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = ui:FindFirstChild(SCREEN)
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") ~= "GamemodeSelector" and live:FindFirstChild("Minimal") ~= nil then
		return live
	end
	return nil
end

-- the lead's dispatcher hunk is live when the controller names the new binder
local function dispatcherLive(): boolean
	if GamemodesFolder == nil or not GamemodesFolder:IsA("ModuleScript") then
		return false
	end
	local ok, source = pcall(function(): string
		return (GamemodesFolder :: any).Source
	end)
	return ok and string.find(source, "GamemodesSelector", 1, true) ~= nil
end

-- why the dispatcher checks cannot run yet (nil = they can)
local function dispatcherBlocked(): string?
	if not dispatcherLive() then
		return "the lead's GamemodesController dispatcher hunk is not live yet (no \"GamemodesSelector\" in the controller)"
	end
	if SelectorModule == nil or not SelectorModule:IsA("ModuleScript") then
		return "GamemodesController.GamemodesSelector (gs-binder) is not in this place yet"
	end
	if template() == nil then
		return "no selector template (Drafts.GamemodesScreen_Selector or UI.GamemodesScreen with Version GamemodeSelector)"
	end
	return nil
end

-- a fake MatchmakingController (the controller's API: :Join(queueId) -> boolean, :Leave(), :GetState(), .StateChanged)
local function fakeMatchmaking(calls: { string }, state: any): any
	local listeners: { () -> () } = {}
	local fake: any = { Result = true }
	fake.StateChanged = {
		Connect = function(_signal: any, fn: () -> ()): any
			table.insert(listeners, fn)
			return {
				Disconnect = function()
					local i = table.find(listeners, fn)
					if i ~= nil then
						table.remove(listeners, i)
					end
				end,
			}
		end,
	}
	fake.Join = function(self: any, queueId: string): boolean
		table.insert(calls, "Join " .. queueId)
		return self.Result
	end
	fake.Leave = function(_self: any): boolean
		table.insert(calls, "Leave")
		return true
	end
	fake.GetState = function(_self: any): any
		return state.Search
	end
	fake.Fire = function()
		for _, fn in table.clone(listeners) do
			fn()
		end
	end
	return fake
end

type Rig = { Gui: ScreenGui, Folder: Folder, Calls: { string }, Matchmaking: any, State: { [string]: any } }

local Controller: any = nil

local function rig(source: ScreenGui, minimal: boolean?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = source:Clone()
	gui.Archivable = false
	gui.Parent = folder
	local calls: { string } = {}
	local state: { [string]: any } = { Clock = 100, Server = 1000000, Shown = false, Search = { State = "Idle" }, Pick = nil }
	local matchmaking = fakeMatchmaking(calls, state)
	local lobby = {
		Back = function(_self: any): boolean
			table.insert(calls, "Back")
			return true
		end,
		Spawn = function(_self: any): boolean
			table.insert(calls, "Spawn")
			return true
		end,
		OpenScreen = function(_self: any, screen: string): boolean
			table.insert(calls, "OpenScreen " .. screen)
			return true
		end,
	}
	Controller:Stop()
	Controller:UseEnv({
		Clock = function(): number
			return state.Clock
		end,
		ServerNow = function(): number
			return state.Server
		end,
		UserId = function(): number
			return 156
		end,
		Lobby = function(): any
			return lobby
		end,
		Matchmaking = function(): any
			return matchmaking
		end,
		Soon = function(): any
			return {
				show = function(button: GuiObject): boolean
					table.insert(calls, "Soon " .. button.Name)
					return true
				end,
			}
		end,
		Revealed = function(): boolean
			return true
		end,
		Country = function(): string
			return "US"
		end,
		Ping = function(): number
			return 31
		end,
		PlaceVersion = function(): number
			return 12544
		end,
		IsShown = function(): boolean
			return state.Shown
		end,
		Hide = function(): boolean
			table.insert(calls, "Hide")
			return true
		end,
		RegisterDefault = function(pick: any): boolean
			state.Pick = pick
			return true
		end,
		Profile = function(): any
			return { Coins = 1000, Gems = 0, Level = 23 }
		end,
		ReasonText = function(reason: string?): string?
			return if reason == nil then "Couldn't start the search" else nil
		end,
		Minimal = function(): boolean
			return minimal ~= false
		end,
	})
	Controller:Bind(gui)
	return { Gui = gui, Folder = folder, Calls = calls, Matchmaking = matchmaking, State = state }
end

local function done(r: Rig)
	Controller:Stop()
	r.Folder:Destroy()
end

local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.ceil(seconds * 60 - 1e-6)) do
		r.State.Clock += 1 / 60
		r.State.Server += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function history(): string
	local info = Controller:Inspect()
	return table.concat(info.History or {}, ", ")
end

return function(t: TestKit.Context)
	t.afterEach(function()
		if Controller ~= nil then
			Controller:Stop()
		end
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	-- ------------------------------------------------------------------------------------------- names the swap keeps

	t.describe("the names the swap keeps (CONTRACT §4: the template becomes UI.GamemodesScreen)", function()
		t.it("Keys, LobbyFlow, GamemodesController and the Matching Bar's HideUnder all say GamemodesScreen", function()
			local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
			t.expect(Keys.UiScreens.GamemodesScreen).toBe(SCREEN)
			if FlowModule ~= nil then
				local LobbyFlow = require(FlowModule :: ModuleScript) :: any
				t.expect(LobbyFlow.ScreenNames.Gamemodes).toBe(SCREEN)
			end
			local GC = require(GamemodesFolder :: ModuleScript) :: any
			t.expect(GC.ScreenName).toBe(SCREEN)
			t.expect(GC.FlowScreen).toBe("Gamemodes")
			local MM = require(Controllers.MatchmakingController) :: any
			t.expect(MM.HideUnder).toBe(SCREEN) -- G6: the bar stays down under a screen that shows the search itself
		end)

		t.it("Backspace / pad B leave the Gamemodes screen through the lobby's Back (D3; Esc stays Roblox's)", function()
			if RoutingModule == nil then
				return
			end
			local InputRouting = require(RoutingModule :: ModuleScript) :: any
			t.expect(InputRouting.allowed("Back", { Screen = "Gamemodes", SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)
		end)
	end)

	-- ------------------------------------------------------------------------------------------- screen policy, D21

	t.describe("ScreenPolicy and the SPAWN open wipe (D21)", function()
		t.it("keeps GamemodesScreen a Menu screen at DisplayOrder 45: OpenWipe on open, Pop on close, the cursor free", function()
			local ScreenPolicy = require(PolicyModule :: ModuleScript) :: any
			local rule = ScreenPolicy.rule(SCREEN)
			t.expect(rule.Layer).toBe("Menu")
			t.expect(rule.Order).toBe(5)
			t.expect(ScreenPolicy.displayOrder(SCREEN)).toBe(45)
			t.expect(rule.Transition).toBe("Pop")
			t.expect(rule.OpenWipe).toBe(true)
			t.expect(ScreenPolicy.freesCursor(SCREEN)).toBe(true)
		end)

		t.it("UiScreens decides 'minimal' (no wipe, no transition) by a visible `Minimal` child only", function()
			local ok, source = pcall(function(): string
				return (UiScreensModule :: any).Source
			end)
			t.expect(ok).toBe(true)
			-- (the premise of the next check: if this changes, re-check D21 by hand)
			t.expect(string.find(source, "local function showsMinimal", 1, true) ~= nil).toBe(true)
			t.expect(string.find(source, "FindFirstChild(\"Minimal\")", 1, true) ~= nil).toBe(true)
		end)

		if template() == nil then
			t.skip("D21 template check: no selector template yet (gs-import builds Drafts.GamemodesScreen_Selector)", function() end)
			return
		end
		t.it("the selector template has no `Minimal` child, so it opens with the SPAWN wipe (D21) and closes with Pop", function()
			local gui = template()
			t.expect((gui :: ScreenGui):FindFirstChild("Minimal")).toBe(nil)
			-- nothing else may be named Minimal right under it either (showsMinimal looks at the gui's children)
			for _, child in (gui :: ScreenGui):GetChildren() do
				t.expect(child.Name == "Minimal").toBe(false)
			end
		end)
	end)

	-- ------------------------------------------------------------------------------------------- LobbyFlow D22

	t.describe("LobbyFlow D22: Back from the party screen returns to the selector", function()
		local function flow(): any
			return require(FlowModule :: ModuleScript) :: any
		end
		local function ready(LobbyFlow: any): any
			local state = LobbyFlow.new(true, 0)
			LobbyFlow.handle(state, { Kind = "Ready" })
			return state
		end
		if FlowModule == nil or flow().PartyOverGamemodes == nil then
			t.skip("D22: the lead's LobbyFlow hunk is not live yet (no LobbyFlow.PartyOverGamemodes)", function() end)
			return
		end

		t.it("ships the D22 switch PartyOverGamemodes on", function()
			t.expect(flow().PartyOverGamemodes).toBe(true)
		end)

		t.it("Party opened from the selector stacks over it; Back returns to the selector, Back again to the lobby", function()
			local LobbyFlow = flow()
			local state = ready(LobbyFlow)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })).toBe(true)
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Gamemodes", "Party" })
			t.expect(LobbyFlow.present(state).Screen).toBe("PartyScreen")
			t.expect(LobbyFlow.present(state).ScreenId).toBe("Party")
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })).toBe(false) -- never twice
			t.expect(LobbyFlow.handle(state, { Kind = "Back" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Gamemodes" })
			t.expect(LobbyFlow.present(state).Screen).toBe(SCREEN)
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(state.Stack).toEqual({ "Lobby" })
			t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			t.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)
		end)

		t.it("Party from the lobby, and other menus from the selector, still sit one level above the lobby", function()
			local LobbyFlow = flow()
			local state = ready(LobbyFlow)
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })
			t.expect(state.Stack).toEqual({ "Lobby", "Party" })
			LobbyFlow.handle(state, { Kind = "Back" })
			t.expect(state.Stack).toEqual({ "Lobby" })
			for _, other in { "UpdateList", "Inventory", "Pass" } do
				LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })
				t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = other })).toBe(true)
				t.expect(state.Stack).toEqual({ "Lobby", other })
				LobbyFlow.handle(state, { Kind = "Back" })
			end
			-- the selector over Party-over-the-selector does not stack twice: it replaces the party screen
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })).toBe(true)
			t.expect(state.Stack).toEqual({ "Lobby", "Gamemodes" })
		end)

		t.it("PartyOverGamemodes = false is the rollback: Party replaces the selector and Back lands on the lobby", function()
			local LobbyFlow = flow()
			local saved = LobbyFlow.PartyOverGamemodes
			local ok, problem = pcall(function()
				LobbyFlow.PartyOverGamemodes = false
				local state = ready(LobbyFlow)
				LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })
				LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })
				t.expect(state.Stack).toEqual({ "Lobby", "Party" })
				LobbyFlow.handle(state, { Kind = "Back" })
				t.expect(LobbyFlow.present(state).Screen).toBe("LobbyScreen")
			end)
			LobbyFlow.PartyOverGamemodes = saved
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("deploying or a round in progress opens no party screen over the selector", function()
			local LobbyFlow = flow()
			local state = ready(LobbyFlow)
			LobbyFlow.handle(state, { Kind = "Open", Screen = "Gamemodes" })
			LobbyFlow.handle(state, { Kind = "Deployed", Value = true })
			t.expect(LobbyFlow.handle(state, { Kind = "Open", Screen = "Party" })).toBe(false)
		end)
	end)

	-- ------------------------------------------------------------------------------------------- the dispatcher

	t.describe("GamemodesController's dispatcher (the lead's hunk) + the selector binder", function()
		local blocked = dispatcherBlocked()
		if blocked ~= nil then
			t.skip("dispatcher: " .. blocked, function() end)
			return
		end

		t.it("sends gui Version \"GamemodeSelector\" to GamemodesSelector: Design GamemodeSelector, StayOpen, no warnings", function()
			Controller = require(GamemodesFolder :: ModuleScript) :: any
			local r = rig(template() :: ScreenGui)
			local info = Controller:Inspect()
			if info.Design ~= "GamemodeSelector" or info.Warnings ~= 0 then
				t.fail("bound " .. tostring(info.Design) .. " with " .. tostring(info.Warnings) .. " warning(s): " .. history())
			end
			t.expect(info.Bound).toBe(true)
			t.expect(info.Design).toBe("GamemodeSelector")
			t.expect(info.StayOpen).toBe(true)
			t.expect(Controller:GetBinder().Design).toBe("GamemodeSelector")
			t.expect(Controller:GetBinder().StayOpen).toBe(true)
			t.expect(info.DefaultRegistered).toBe(true)
			-- G7: the pad starts on Team Deathmatch (no search, nothing queued yet)
			t.expect(r.State.Pick ~= nil).toBe(true)
			local pick = r.State.Pick()
			t.expect(pick ~= nil and pick.Name == "TeamDeathmatchCard").toBe(true)
			-- G6: the Matching Bar stays down under it
			t.expect(r.Gui:GetAttribute("ShowsSearch")).toBe(true)
			done(r)
			t.expect(Controller:Inspect().Bound).toBe(false)
		end)

		t.it("still binds today's Minimal gui (the rollback, parked as Drafts.GamemodesScreen_Minimal) to GamemodesMinimal", function()
			local parked = rollbackGui()
			if parked == nil then
				return -- (the parked copy is the lead's swap; GamemodesMinimal.spec covers the binder itself)
			end
			Controller = require(GamemodesFolder :: ModuleScript) :: any
			local r = rig(parked :: ScreenGui, true)
			t.expect(Controller:Inspect().Design).toBe("Minimal")
			done(r)
		end)

		t.it("through the controller: a card press queues 0.12 s later and the screen stays open (G4); Match found closes it 1.2 s later (G5)", function()
			Controller = require(GamemodesFolder :: ModuleScript) :: any
			local r = rig(template() :: ScreenGui)
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.8) -- the open, at rest
			t.expect(Controller:Press("TeamDeathmatchCard")).toBe(true)
			t.expect(has(r.Calls, "Join QuickTeamDeathmatch")).toBe(false) -- the press reads first
			steps(r, 0.15)
			t.expect(count(r.Calls, "Join QuickTeamDeathmatch")).toBe(1)
			r.State.Search = { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server }
			r.Matchmaking.Fire()
			steps(r, 2)
			t.expect(has(r.Calls, "Back")).toBe(false)
			t.expect(Controller:Inspect().Shown).toBe(true)
			t.expect(Controller:Inspect().LastQueued).toBe("TeamDeathmatchCard")
			r.State.Search = { State = "Found", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server - 2 }
			r.Matchmaking.Fire()
			steps(r, 1.0)
			t.expect(has(r.Calls, "Back")).toBe(false)
			-- at 1.2 s the controller asks the binder's HandleBack: the fly-in close (E7) goes Back 0.12 s into it
			steps(r, 0.6)
			t.expect(count(r.Calls, "Back")).toBe(1)
			t.expect(Controller:GetBinder():Inspect().Closes).toBe(1)
			done(r)
		end)

		t.it("through the controller: the searched card again stops the search (Leave), another card switches it", function()
			Controller = require(GamemodesFolder :: ModuleScript) :: any
			local r = rig(template() :: ScreenGui)
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.8)
			r.State.Search = { State = "Searching", QueueId = "QuickCaptureTheFlag", StartedAt = r.State.Server - 5 }
			r.Matchmaking.Fire()
			steps(r, 0.3)
			Controller:Press("CaptureTheFlagCard")
			steps(r, 0.15)
			t.expect(count(r.Calls, "Leave")).toBe(1)
			t.expect(has(r.Calls, "Join QuickCaptureTheFlag")).toBe(false)
			Controller:Press("FreeForAllCard")
			steps(r, 0.15)
			t.expect(count(r.Calls, "Join QuickFreeForAll")).toBe(1)
			done(r)
		end)
	end)
end
