--!strict
--[[
	Social/PartyClientR2 (2026-11-08, PartyUI round 2; reference/party_ui/build/r2/CONTRACT.md, record
	reference/party_ui/build/r2/party-client/CHANGES.md): the lobby client's round-2 picks on detached objects.
	  * D17: the invite card's pad links (settings gear ▼ ACCEPT ▶ DECLINE and back, the lobby's own re-link survives,
	    everything put back when the card goes; a lobby that isn't in front = no links).
	  * D7: M18's bubble timeline, and a real PLAY press: a member gets the bubble and no Gamemodes; a leader / a solo
	    player opens Gamemodes; the "Deploy" rollback never shows it.
	  * D26: the words, and the line under a real Matching Bar (the party size through the controller's environment).
]]

local GuiService = game:GetService("GuiService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local UiFx = require(Client.UI.UiFx)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local HudPolished = require(Controllers.LobbyController.Screens.LobbyScreen.HudPolished) :: any
local PartyToast = require(Controllers.PartyController.PartyToast) :: any
local Controller = require(Controllers.MatchmakingController) :: any
local Model = require(Controllers.MatchmakingController.MatchmakingModel) :: any

local FOLDER = "PartyClientR2Spec"

local function holder(): Folder
	local folder = ServerStorage:FindFirstChild(FOLDER)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = FOLDER
		made.Archivable = false
		made.Parent = ServerStorage
		folder = made
	end
	return folder :: Folder
end

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

------------------------------------------------------------------------------------------------
-- D17 world: a real PartyToast and a fake lobby (the gear, PLAY)
------------------------------------------------------------------------------------------------

local function button(name: string, parent: Instance): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.Parent = parent
	return b
end

local function toastWorld(): any
	local lobby = Instance.new("ScreenGui")
	lobby.Name = "FakeLobby"
	lobby.Archivable = false
	lobby.Parent = holder()
	local gear, down, other = button("SettingsBtn", lobby), button("PlayBtn", lobby), button("OtherBtn", lobby)
	gear.NextSelectionDown = down
	local world: any = { Now = 100, Answers = {}, LobbyFront = true, Gear = gear, Down = down, Other = other }
	world.Toast = PartyToast.new({
		Lobby = function(): any
			return nil
		end,
		Device = function(): string
			return "Pad"
		end,
		Now = function(): number
			return world.Now
		end,
		Parent = holder(),
		Gear = function(): any
			return if world.LobbyFront then gear else nil
		end,
		OnAccept = function(from: number)
			table.insert(world.Answers, "Accept " .. tostring(from))
		end,
		OnDecline = function(from: number)
			table.insert(world.Answers, "Decline " .. tostring(from))
		end,
	})
	return world
end

local function showCard(world: any)
	world.Toast:Show({ FromUserId = -101, Name = "InkDasher", ExpiresAt = world.Now + 60 })
end

local function linked(world: any): boolean
	local gear, accept, decline = world.Gear, world.Toast.Accept, world.Toast.Decline
	return gear.NextSelectionDown == accept and accept.NextSelectionUp == gear and accept.NextSelectionRight == decline
		and decline.NextSelectionLeft == accept and decline.NextSelectionUp == gear and accept.Selectable and decline.Selectable
end

local function restored(world: any, down: any): boolean
	local gear, accept, decline = world.Gear, world.Toast.Accept, world.Toast.Decline
	return gear.NextSelectionDown == down and accept.NextSelectionUp == nil and accept.NextSelectionRight == nil
		and accept.NextSelectionDown == nil and decline.NextSelectionUp == nil and decline.NextSelectionLeft == nil
		and decline.NextSelectionDown == nil and not accept.Selectable and not decline.Selectable
end

------------------------------------------------------------------------------------------------
-- D7 world: a real HudPolished binder on a script-free copy of the live lobby
------------------------------------------------------------------------------------------------

local function lobbyCopy(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("LobbyScreen") else nil
	if live == nil or not live:IsA("ScreenGui") or live:GetAttribute("Version") ~= HudPolished.Design then
		return nil
	end
	return ScreenCloner.CloneScreen(live, nil, 40)
end

local function playWorld(action: string): (ScreenGui?, any, any, any)
	local gui = lobbyCopy()
	if gui == nil then
		return nil, nil, nil, nil
	end
	local calls: any = { Open = {}, Deploys = 0 }
	local clock: any = { T = 1000 }
	local binder = HudPolished.new(gui, {
		Open = function(screen: string)
			table.insert(calls.Open, screen)
		end,
		Deploy = function()
			calls.Deploys += 1
		end,
		Settings = function() end,
		Soon = function() end,
		Vote = function() end,
		Has = function(): boolean
			return true
		end,
		Focus = function(): boolean
			return false
		end,
		SpawnAction = function(): string
			return action
		end,
	}, nil, {
		Clock = function(): number
			return clock.T
		end,
		Corner = false,
		Players = false,
	})
	return gui, binder, calls, clock
end

------------------------------------------------------------------------------------------------
-- D26 world: the real controller + Matching Bar on a fake environment
------------------------------------------------------------------------------------------------

local function barWorld(): any
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
	if live == nil or live:GetAttribute("Version") ~= "MatchingBar" then
		return nil
	end
	local gui = (live :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = holder()
	local state: any = { Clock = 100, Server = 5000, Party = 3 }
	Controller:Stop()
	Controller:UseEnv({
		Clock = function(): number
			return state.Clock
		end,
		ServerNow = function(): number
			return state.Server
		end,
		Fire = function() end,
		Studio = function(): boolean
			return true
		end,
		Role = function(): string
			return "Lobby"
		end,
		Show = function(): boolean
			return true
		end,
		Hide = function(): boolean
			return true
		end,
		Menus = function(): boolean
			return false
		end,
		Teleport = function(): any
			return nil
		end,
		Wipe = function(): any
			return nil
		end,
		Sound = function(_cue: string) end,
		Invite = function(): any
			return nil
		end,
		Under = function(): boolean
			return false
		end,
		Party = function(): number
			return state.Party
		end,
	})
	Controller:Bind(gui)
	return { Gui = gui, State = state }
end

local function run(world: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		world.State.Clock += 1 / 60
		world.State.Server += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function search(world: any)
	Controller:HandleStatus({ State = "Searching", QueueId = "QuickTeamDeathmatch", SearchStartedAt = world.State.Server })
end

return function(t: TestKit.Context)
	local savedStarts = HudPolished.leaderStarts
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({ PlaySound = function(_cue: string) end, ReducedMotion = false })
	end)
	t.afterEach(function()
		HudPolished.leaderStarts = savedStarts
		UiFx.ResetConfiguration()
		Controller:Stop()
		Controllers.MatchmakingController:SetAttribute("PartyLine", nil)
		pcall(function()
			GuiService.SelectedObject = nil
		end)
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("D17: the invite card on the pad", function()
		t.it("padLinks = gear ▼ ACCEPT ▶ DECLINE and back; ▼ from a button is what the gear's ▼ was", function()
			local gear, accept, decline, down = {} :: any, {} :: any, {} :: any, {} :: any
			local links = PartyToast.padLinks(gear, accept, decline, down)
			local found: { [string]: any } = {}
			for _, link in links do
				local who = if link[1] == gear then "Gear" elseif link[1] == accept then "Accept" else "Decline"
				found[who .. "." .. link[2]] = link[3]
			end
			t.expect(found["Gear.NextSelectionDown"]).toBe(accept)
			t.expect(found["Accept.NextSelectionUp"]).toBe(gear)
			t.expect(found["Accept.NextSelectionRight"]).toBe(decline)
			t.expect(found["Accept.NextSelectionDown"]).toBe(down)
			t.expect(found["Decline.NextSelectionUp"]).toBe(gear)
			t.expect(found["Decline.NextSelectionLeft"]).toBe(accept)
			t.expect(found["Decline.NextSelectionDown"]).toBe(down)
			t.expect(#links).toBe(7)
		end)

		t.it("links the gear to the card while it shows and puts everything back when it is answered", function()
			local world = toastWorld()
			t.expect(world.Toast.Accept.Selectable).toBe(false)
			t.expect(world.Toast.Decline.Selectable).toBe(false)
			world.Toast:Step(world.Now)
			t.expect(world.Gear.NextSelectionDown).toBe(world.Down) -- no card, nothing changes
			showCard(world)
			world.Toast:Step(world.Now)
			t.expect(linked(world)).toBe(true)
			t.expect(world.Toast.Accept.NextSelectionDown).toBe(world.Down)
			t.expect(world.Toast.Decline.NextSelectionDown).toBe(world.Down)
			t.expect(world.Toast:Inspect().PadLinked).toBe(true)
			-- A on DECLINE: answers once, the links go at once
			t.expect(world.Toast:Press("Decline")).toBe(true)
			t.expect(world.Answers).toEqual({ "Decline -101" })
			world.Toast:Step(world.Now)
			t.expect(restored(world, world.Down)).toBe(true)
			t.expect(world.Toast:Inspect().PadLinked).toBe(false)
			world.Toast:Destroy()
		end)

		t.it("a card that goes unanswered (Clear) gives everything back too", function()
			local world = toastWorld()
			showCard(world)
			world.Toast:Step(world.Now)
			t.expect(linked(world)).toBe(true)
			world.Toast:Clear()
			world.Toast:Step(world.Now)
			t.expect(restored(world, world.Down)).toBe(true)
			t.expect(world.Answers).toEqual({})
			world.Toast:Destroy()
		end)

		t.it("keeps the lobby's newest ▼ when the lobby re-links under the card, and gives that one back", function()
			local world = toastWorld()
			showCard(world)
			world.Toast:Step(world.Now)
			world.Gear.NextSelectionDown = world.Other -- HudPolished's relink()
			world.Toast:Step(world.Now)
			t.expect(world.Gear.NextSelectionDown).toBe(world.Toast.Accept) -- taken back
			t.expect(world.Toast.Decline.NextSelectionDown).toBe(world.Other) -- and ▼ from the buttons follows it
			world.Toast:Clear()
			world.Toast:Step(world.Now)
			t.expect(world.Gear.NextSelectionDown).toBe(world.Other)
			world.Toast:Destroy()
		end)

		t.it("no links while the lobby isn't in front (a menu over it); they come back with the lobby", function()
			local world = toastWorld()
			world.LobbyFront = false
			showCard(world)
			world.Toast:Step(world.Now)
			t.expect(world.Gear.NextSelectionDown).toBe(world.Down)
			t.expect(world.Toast.Accept.Selectable).toBe(false)
			world.LobbyFront = true
			world.Toast:Step(world.Now)
			t.expect(linked(world)).toBe(true)
			world.LobbyFront = false
			world.Toast:Step(world.Now)
			t.expect(restored(world, world.Down)).toBe(true)
			world.Toast:Destroy()
		end)

		t.it("focus on the card goes back to the gear when the card leaves", function()
			local world = toastWorld()
			showCard(world)
			world.Toast:Step(world.Now)
			local set = pcall(function()
				GuiService.SelectedObject = world.Toast.Accept
			end)
			if not set or GuiService.SelectedObject ~= world.Toast.Accept then
				world.Toast:Destroy()
				return -- (Edit may refuse a selection outside PlayerGui: nothing to check here)
			end
			world.Toast:Clear()
			world.Toast:Step(world.Now)
			t.expect(GuiService.SelectedObject).toBe(world.Gear)
			world.Toast:Destroy()
		end)
	end)

	t.describe("D7: a member's PLAY", function()
		t.it("M18: fade 0.12 s, grow 0.8 -> 1 Back Out 0.18 s, hold 1.9 s, out 0.15 s", function()
			local pose = HudPolished.leaderBubblePose
			t.expect(pose(0).Alpha).toBe(0)
			t.expect(pose(0).Scale).toBeCloseTo(0.8, 1e-6)
			t.expect(pose(0.06).Alpha).toBeCloseTo(0.5, 1e-6)
			t.expect(pose(0.12).Alpha).toBe(1)
			t.expect(pose(0.1).Scale).toBeGreaterThan(1) -- Back Out overshoots
			t.expect(pose(0.18).Scale).toBeCloseTo(1, 1e-6)
			t.expect(pose(1).Alpha).toBe(1)
			t.expect(pose(1).Scale).toBe(1)
			t.expect(pose(0.18 + 1.9).Alpha).toBeCloseTo(1, 1e-6)
			t.expect(pose(0.18 + 1.9 + 0.075).Alpha).toBeCloseTo(0.5, 1e-6)
			t.expect(pose(0.18 + 1.9 + 0.1).Scale).toBeGreaterThan(0.9)
			t.expect(pose(0.18 + 1.9 + 0.1).Scale).toBeLessThan(1)
			t.expect(pose(0.18 + 1.9 + 0.15 + 0.01)).toBeNil()
			t.expect(pose(-0.01)).toBeNil()
			local numbers = HudPolished.LeaderBubble
			t.expect(numbers.Fade).toBe(0.12)
			t.expect(numbers.Grow).toBe(0.18)
			t.expect(numbers.From).toBe(0.8)
			t.expect(numbers.Hold).toBe(1.9)
			t.expect(numbers.Out).toBe(0.15)
			t.expect(HudPolished.LeaderStartsText).toBe("Your party leader starts the match")
		end)

		t.it("asks PartyController lazily: no party = false (PLAY as today)", function()
			t.expect(savedStarts()).toBe(false)
		end)

		t.it("a member's press: the bubble, no Gamemodes; it dries away on its own", function()
			HudPolished.leaderStarts = function(): boolean
				return true
			end
			local gui, binder, calls, clock = playWorld("Matchmaking")
			if gui == nil then
				return
			end
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Open).toEqual({})
			t.expect(calls.Deploys).toBe(0)
			local info = binder:Inspect()
			t.expect(info.LeaderBubble).toBe(true)
			local bubble = (gui :: ScreenGui):FindFirstChild("LeaderBubble") :: Frame
			t.expect(bubble).never.toBeNil()
			t.expect((bubble:FindFirstChild("Text") :: TextLabel).Text).toBe(HudPolished.LeaderStartsText)
			-- pressing again restarts one bubble, never two
			clock.T += 0.5
			binder:Step(clock.T)
			UiFx.Activate(binder.Spawn)
			local count = 0
			for _, child in (gui :: ScreenGui):GetChildren() do
				if child.Name == "LeaderBubble" then
					count += 1
				end
			end
			t.expect(count).toBe(1)
			clock.T += 2.3
			binder:Step(clock.T)
			t.expect(binder:Inspect().LeaderBubble).toBe(false)
			t.expect((gui :: ScreenGui):FindFirstChild("LeaderBubble")).toBeNil()
			t.expect(calls.Open).toEqual({})
			binder:Destroy();
			(gui :: ScreenGui):Destroy()
		end)

		t.it("a leader or a solo player: Gamemodes as today, no bubble", function()
			HudPolished.leaderStarts = function(): boolean
				return false
			end
			local gui, binder, calls = playWorld("Matchmaking")
			if gui == nil then
				return
			end
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Open).toEqual({ "Gamemodes" })
			t.expect(binder:Inspect().LeaderBubble).toBe(false)
			binder:Destroy();
			(gui :: ScreenGui):Destroy()
		end)

		t.it("the Deploy rollback never shows it (only the matchmaking PLAY asks)", function()
			HudPolished.leaderStarts = function(): boolean
				return true
			end
			local gui, binder, calls = playWorld("Deploy")
			if gui == nil then
				return
			end
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(1)
			t.expect(binder:Inspect().LeaderBubble).toBe(false)
			binder:Destroy();
			(gui :: ScreenGui):Destroy()
		end)
	end)

	t.describe("D26: the party line under the Matching Bar", function()
		t.it("the words: only while a party of 2+ has a search or its match on the bar", function()
			local three = "PARTY \u{B7} 3 PLAYERS"
			t.expect(Model.partyLine("Searching", 3)).toBe(three)
			t.expect(Model.partyLine("AddingBots", 3)).toBe(three)
			t.expect(Model.partyLine("Found", 3)).toBe(three)
			t.expect(Model.partyLine("Teleporting", 3)).toBe(three)
			t.expect(Model.partyLine("Searching", 2)).toBe("PARTY \u{B7} 2 PLAYERS")
			t.expect(Model.partyLine("Searching", 1)).toBeNil()
			t.expect(Model.partyLine("Searching", nil)).toBeNil()
			t.expect(Model.partyLine("Cancelled", 3)).toBeNil()
			t.expect(Model.partyLine("Starting", 3)).toBeNil()
			t.expect(Model.partyLine("Idle", 3)).toBeNil()
			t.expect(Model.partyLine(nil, 3)).toBeNil()
		end)

		t.it("waits for the land, shows under the bar, leaves with a cancel", function()
			local world = barWorld()
			if world == nil then
				return
			end
			search(world)
			run(world, 0.1)
			t.expect(Controller:Inspect().PartyLineAlpha).toBe(0)
			run(world, 1)
			local info = Controller:Inspect()
			t.expect(info.PartyLine).toBe("PARTY \u{B7} 3 PLAYERS")
			t.expect(info.PartyLineAlpha).toBeCloseTo(1, 1e-6)
			local label = find(world.Gui, "Screen.Bar.Pose.PartyLine")
			t.expect(label).never.toBeNil()
			t.expect(label.Visible).toBe(true)
			t.expect(label.Text).toBe("PARTY \u{B7} 3 PLAYERS")
			t.expect(label.TextTransparency).toBeCloseTo(0.15, 1e-6)
			t.expect(Controller:Leave()).toBe(true)
			run(world, 0.3)
			info = Controller:Inspect()
			t.expect(info.PartyLine).toBeNil()
			t.expect(info.PartyLineAlpha).toBe(0)
		end)

		t.it("stays through MATCH FOUND! and goes with the bar", function()
			local world = barWorld()
			if world == nil then
				return
			end
			search(world)
			run(world, 1)
			Controller:HandleStatus({ State = "Found", QueueId = "QuickTeamDeathmatch" })
			run(world, 0.3)
			t.expect(Controller:Inspect().PartyLine).toBe("PARTY \u{B7} 3 PLAYERS")
			Controller:Stop()
			t.expect(find(world.Gui, "Screen.Bar.Pose.PartyLine")).toBeNil()
		end)

		t.it("no line for a solo search", function()
			local world = barWorld()
			if world == nil then
				return
			end
			world.State.Party = 1
			search(world)
			run(world, 1)
			t.expect(Controller:Inspect().PartyLine).toBeNil()
			t.expect(find(world.Gui, "Screen.Bar.Pose.PartyLine")).toBeNil()
		end)

		t.it("the PartyLine switch off = no line", function()
			local world = barWorld()
			if world == nil then
				return
			end
			Controllers.MatchmakingController:SetAttribute("PartyLine", false)
			search(world)
			run(world, 1)
			t.expect(Controller:Inspect().PartyLine).toBeNil()
			t.expect(find(world.Gui, "Screen.Bar.Pose.PartyLine")).toBeNil()
		end)
	end)
end
