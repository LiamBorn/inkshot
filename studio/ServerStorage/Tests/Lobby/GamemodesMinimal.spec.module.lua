--!strict
--[[
	GamemodesMinimal.spec (Lobby Minimal, lm-gamemodes, 2026-10-29: plan reference/lobby_minimal/screens/gamemodes/NOTES.md
	G1-G18, contract reference/lobby_minimal/build/BUILD_CONTRACT.md, record reference/lobby_minimal/build/gamemodes/
	CHANGES.md): the minimal Gamemodes frame. GamemodesController binds a non-Archivable clone of the Gamemodes gui (the
	live StarterGui.UI.GamemodesScreen) holding a `Minimal` frame (the live one, else
	Drafts.LobbyMinimal.GamemodesScreen.Minimal, else a fresh GamemodesMinimal.build), parked in ServerStorage, with a
	fake environment (LobbyController, MatchmakingController, a spec clock): nothing is drawn, nothing stays.
	Checks: the frame (parts, marks, anchors, sizes, phone touch targets), GamemodesModel's minimal rules (the action area
	in every state, G7's default, LB / RB and Up / Down steps, the level line, the facts against QueueConfig), the
	dispatcher (Minimal / Style = "Current" / LobbyStyle off), the panel per mode, Play keeps the screen up (G4) with
	the search in place, Switch, Cancel + toast, Match found closes after 1.2 s (G5), refusals, Ranked and matchmaking
	off never join, the default row, keys, double-click (G17), phone mode (G15), BackAfterQueue (the 10-20 rollback),
	the entrance, the currency, a clean Stop; MatchmakingController's HideUnder (G6).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local KitModule = StarterPlayer.StarterPlayerScripts.Client.UI:FindFirstChild("MinimalKit")
local StyleModule = ReplicatedStorage.Shared.Config:FindFirstChild("MinimalStyle")
local MinimalModule = Controllers.GamemodesController:FindFirstChild("GamemodesMinimal")

local FOLDER = "GamemodesMinimalSpec"
local DOT = "\u{00B7}"
local QUEUES = {
	CaptureTheFlagCard = "QuickCaptureTheFlag",
	TeamDeathmatchCard = "QuickTeamDeathmatch",
	FreeForAllCard = "QuickFreeForAll",
	Duel1v1Card = "Duels1v1",
	Duo2v2Card = "Duels2v2",
	Trio3v3Card = "Duels3v3",
	Squad4v4Card = "Duels4v4",
	RankedCard = "",
}
local ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard", "Duel1v1Card", "Duo2v2Card", "Trio3v3Card", "Squad4v4Card", "RankedCard" }
-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false takes the Ranked row, the RANKED section and its
-- phone tab off the screen: the cases expect what the live switch says (RANKED false = what players see while it's off)
local RANKED = (require(ReplicatedStorage.Shared.Config.RankedConfig) :: any).Enabled ~= false
if not RANKED then
	(QUEUES :: any).RankedCard = nil
	table.remove(ORDER, table.find(ORDER, "RankedCard") :: number)
end
local LAST_TAB = if RANKED then "Tab_3" else "Tab_2"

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

-- the Gamemodes gui the controller binds (as GamemodesScreen.spec finds it)
local function baseGui(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GamemodesScreen")
	-- (2026-11-17, Select A Mode swap) neither the 11-13 selector nor the Select A Mode screen holds the Minimal frame
	local version = if live ~= nil then live:GetAttribute("Version") else nil
	if live ~= nil and live:IsA("ScreenGui") and version ~= "GamemodeSelector" and version ~= "SelectAMode" then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:
	-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Minimal") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again
	return nil
end

-- the built frame: the live one (after the lead's swap), else the Drafts one (the builder's output)
local function frameSource(): Frame?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = find(ui, "GamemodesScreen.Minimal")
	if live ~= nil then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap) the parked rollback's own frame
	local parked = find(ui, "Drafts.GamemodesScreen_Minimal.Minimal")
	if parked ~= nil then
		return parked
	end
	return find(ui, "Drafts.LobbyMinimal.GamemodesScreen.Minimal")
end

type Rig = {
	Gui: ScreenGui,
	Folder: Folder,
	Calls: { string },
	Matchmaking: any,
	State: { [string]: any },
}

local Controller: any = nil
local Model: any = nil
local Minimal: any = nil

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

local REASONS = { Cooldown = "Wait a moment, then try again.", InRound = "Leave the round first." }

local function rig(prepare: ((gui: ScreenGui) -> ())?, envExtra: { [string]: any }?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (baseGui() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	if gui:FindFirstChild("Minimal") == nil then
		local source = frameSource()
		if source ~= nil then
			source:Clone().Parent = gui
		else
			Minimal.build(gui)
		end
	end
	if prepare ~= nil then
		prepare(gui)
	end
	local calls: { string } = {}
	local state: { [string]: any } = {
		Clock = 100,
		Server = 1000000,
		Shown = false,
		HasMatchmaking = true,
		Search = { State = "Idle" },
		Pick = nil,
		Minimal = true,
	}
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
	}
	local env: { [string]: any } = {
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
			return if state.HasMatchmaking then matchmaking else nil
		end,
		Soon = function(): any
			return { show = function(button: GuiObject): boolean
				table.insert(calls, "Soon " .. button.Name)
				return true
			end }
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
			return { Coins = 133711, Gems = 0, Level = 23 }
		end,
		ReasonText = function(reason: string?): string?
			if reason == nil then
				return "Couldn't start the search"
			end
			return REASONS[reason] -- (Left / Requeued / Deployed: silent)
		end,
		Minimal = function(): boolean
			return state.Minimal
		end,
	}
	for k, v in envExtra or {} do
		env[k] = v
	end
	Controller:Stop()
	Controller:UseEnv(env)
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

local function show(r: Rig)
	r.State.Shown = true
	Controller:SetShown(true)
	steps(r, 0.6)
end

local function binder(): any
	return Controller:GetBinder()
end

local function view(): any
	return binder():Inspect()
end

local function search(r: Rig, s: { [string]: any })
	r.State.Search = s
	r.Matchmaking.Fire()
end

return function(t: TestKit.Context)
	if baseGui() == nil or KitModule == nil or StyleModule == nil or MinimalModule == nil then
		t.skip("GamemodesMinimal (the Gamemodes gui, MinimalKit, MinimalStyle or GamemodesMinimal is not in this place)", function() end)
		return
	end
	Controller = require(Controllers.GamemodesController) :: any
	Model = require(Controllers.GamemodesController.GamemodesModel) :: any
	Minimal = require(MinimalModule :: ModuleScript) :: any
	local Kit = require(KitModule :: ModuleScript) :: any

	t.afterEach(function()
		Controller:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	-- ------------------------------------------------------------------------------------------------ the frame

	t.describe("the Minimal frame (builder output; contract shape)", function()
		local function frames(): { Frame }
			local list = {}
			local source = frameSource()
			if source ~= nil then
				table.insert(list, source)
			end
			local folder = Instance.new("Folder")
			folder.Name = FOLDER
			folder.Archivable = false
			folder.Parent = ServerStorage
			table.insert(list, Minimal.build(folder))
			return list
		end

		t.it("is a hidden Minimal frame (Scrim + Canvas Fit) with the shell, the 8 rows and the panel parts", function()
			for _, root in frames() do
				t.expect(root.Name).toBe("Minimal")
				t.expect(root.Visible).toBe(false)
				t.expect(root:GetAttribute("Version")).toBe("Minimal")
				t.expect(find(root, "Canvas.Fit") ~= nil).toBe(true)
				t.expect(find(root, "Scrim").Active).toBe(false)
				t.expect(find(root, "Canvas.Shell.Top.Title").Text).toBe("Gamemodes")
				for card, queueId in QUEUES do
					local row = find(root, "Canvas.Shell.Content.List.Rows.Row_" .. card)
					t.expect(row ~= nil and row:IsA("TextButton")).toBe(true)
					t.expect(row:GetAttribute("Card")).toBe(card)
					t.expect(row:GetAttribute("QueueId")).toBe(queueId)
				end
				for _, path in { "Content.Panel", "Content.Body.Facts.F4.Value", "Content.Body.Steps.S3.B", "Content.Body.Lock.Bar.Fill",
					"Content.Act.Note.Text", "Content.Act.Play", "Content.Act.Block.Cancel", "Content.Act.Found.Map", "Toast",
					"Content.List.Tabs." .. LAST_TAB, "Content.List.Sec_Duels.Sub" } do -- (round 4, Remove Ranked) the last tab M lists
					t.expect(find(root, "Canvas.Shell." .. path) ~= nil).toBe(true)
				end
				local sub = find(root, "Canvas.Shell.Content.List.Sec_Duels.Sub") :: TextLabel
				-- G2 (no COMPETITIVE); (2026-11-06, real players first) was "... vs bots for now"
				t.expect(sub.Text).toBe("Rounds " .. DOT .. " one life each " .. DOT .. " bots fill empty seats")
			end
		end)

		t.it("anchors every GuiObject at 0.5, has no full-screen Active frame and no text under 13 px", function()
			for _, root in frames() do
				for _, d in root:GetDescendants() do
					if d:IsA("GuiObject") then
						t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
						if d.Active and d:IsA("Frame") then
							t.expect(d.Size.X.Scale >= 0.99 and d.Size.Y.Scale >= 0.99).toBe(false)
						end
					end
					if d:IsA("TextLabel") then
						t.expect(d.TextSize >= 13).toBe(true)
					end
				end
			end
		end)

		t.it("lays the same parts out for phones: section tabs, 60 px rows, 3 facts, touch targets >= 44 design px", function()
			local folder = Instance.new("Folder")
			folder.Name = FOLDER
			folder.Archivable = false
			folder.Parent = ServerStorage
			local root = Minimal.build(folder)
			local refs = Minimal.refs(root)
			Minimal.layout(refs, "Phone")
			local _, rowH = Kit.size(refs.Row.TeamDeathmatchCard)
			t.expect(rowH).toBe(60)
			t.expect(refs.Tabs.Visible).toBe(true)
			t.expect(refs.Sections[1].Visible).toBe(false)
			t.expect(refs.Facts[4].Visible).toBe(false)
			for _, part in { refs.Play, refs.Cancel, refs.Shell.Back, find(refs.Tabs, "Tab_1") } do
				local _, h = Kit.size(part)
				t.expect(h >= 44).toBe(true)
			end
			local cw, ch = Kit.size(refs.Shell.Content)
			t.expect(cw).toBe(1097 - 57 * 2)
			t.expect(ch).toBe(507 - 84 - 12)
			Minimal.layout(refs, "Desktop")
			local _, back = Kit.size(refs.Row.TeamDeathmatchCard)
			t.expect(back).toBe(76)
		end)

		-- (2026-11-13, round 4, Remove Ranked)
		t.it("hides a saved frame's parts the model no longer lists; RANKED follows RankedConfig.Enabled", function()
			local folder = Instance.new("Folder")
			folder.Name = FOLDER
			folder.Archivable = false
			folder.Parent = ServerStorage
			local root = Minimal.build(folder)
			local refs = Minimal.refs(root)
			-- parts a saved frame keeps after the model stops listing them (as the live frame keeps the RANKED ones)
			local retired: { GuiObject } = {}
			for _, made in { { "Frame", "Sec_Retired", refs.List }, { "TextButton", "Row_RetiredCard", refs.Rows }, { "TextButton", "Tab_9", refs.Tabs } } do
				local part = Instance.new(made[1]) :: GuiObject
				part.Name = made[2]
				part.Parent = made[3]
				table.insert(retired, part)
			end
			local listed = { refs.Row.TeamDeathmatchCard, refs.Row.Squad4v4Card, find(refs.List, "Sec_Arcade"), find(refs.Tabs, "Tab_1"), find(refs.Tabs, "Tab_2") }
			local before = {}
			for i, part in listed do
				before[i] = part.Visible
			end
			Minimal.hideUnlisted(refs)
			for _, part in retired do
				t.expect(part.Visible).toBe(false)
			end
			for i, part in listed do
				t.expect(part.Visible).toBe(before[i])
			end
			-- the live switch: the RANKED section, the Ranked row and the third tab are built only while it is on
			t.expect(Model.rankedShown()).toBe(RANKED)
			t.expect(Model.minimalMode("RankedCard") ~= nil).toBe(RANKED)
			t.expect(#Model.Minimal.Sections).toBe(if RANKED then 3 else 2)
			t.expect(find(refs.Rows, "Row_RankedCard") ~= nil).toBe(RANKED)
			t.expect(find(refs.List, "Sec_Ranked") ~= nil).toBe(RANKED)
			t.expect(find(refs.Tabs, "Tab_3") ~= nil).toBe(RANKED)
		end)
	end)

	-- ------------------------------------------------------------------------------------------------ the model

	t.describe("GamemodesModel (minimal)", function()
		t.it("says what the action area shows in every state", function()
			local searching = { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = 88 }
			local a = Model.actionState("TeamDeathmatchCard", nil, 100, {})
			t.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ "Play", "Play", "Primary" })
			a = Model.actionState("TeamDeathmatchCard", searching, 100.4, {})
			t.expect({ a.Key, a.Block, a.Cancel, a.Primary }).toEqual({ "Searching", "Searching Team Deathmatch " .. DOT .. " 0:12", true, nil })
			a = Model.actionState("Duo2v2Card", searching, 100.4, {})
			t.expect({ a.Key, a.Primary, a.Note, a.NoteDot }).toEqual({ "Switch", "Switch to 2v2", "Searching Team Deathmatch " .. DOT .. " 0:12", true })
			a = Model.actionState("Duo2v2Card", { State = "Found", QueueId = "Duels2v2" }, 100, { Off = true })
			t.expect({ a.Key, a.Found, a.Cancel, a.Block, a.Map }).toEqual({ "Found", true, false, "Match found", "Starter Arena 2v2" })
			a = Model.actionState("TeamDeathmatchCard", { State = "Teleporting", QueueId = "Duels2v2" }, 100, {})
			t.expect({ a.Key, a.PrimaryKind }).toEqual({ "Busy", "Disabled" })
			a = Model.actionState("RankedCard", searching, 100, {})
			-- (2026-11-13, overnight decision) the level is RankedConfig.AntiFarm.MinLevel's (was 100)
			local rankedLevel = (require(ReplicatedStorage.Shared.Config.RankedConfig) :: any).AntiFarm.MinLevel
			t.expect(Model.Minimal.RankedLevel).toBe(rankedLevel)
			if RANKED then
				t.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ "Locked", "Locked " .. DOT .. " level " .. rankedLevel, "Disabled" })
			else -- (2026-11-13, round 4, Remove Ranked) no Ranked mode: the default card's action (here its search)
				t.expect({ a.Card, a.Key }).toEqual({ "TeamDeathmatchCard", "Searching" })
			end
			a = Model.actionState("Duel1v1Card", nil, 100, { Off = true })
			t.expect({ a.Key, a.PrimaryKind }).toEqual({ "Off", "Disabled" })
			a = Model.actionState("Duel1v1Card", { State = "Cancelled", Reason = "Cooldown" }, 100, { Refused = "Wait a moment" })
			t.expect({ a.Key, a.Note, a.NoteTone, a.Primary }).toEqual({ "Refused", "Wait a moment", "Danger", "Play" })
			a = Model.actionState("Duel1v1Card", { State = "Searching", QueueId = "Duels1v1", StartedAt = 50, Reason = "TeleportFailed" }, 81, {})
			t.expect({ a.Key, a.Cancel, a.Clock }).toEqual({ "Failed", true, "0:31" })
			a = Model.actionState("Duel1v1Card", { State = "Starting", QueueId = "Duels1v1" }, 81, {})
			t.expect({ a.Key, a.Block, a.Clock }).toEqual({ "Starting", "Starting...", nil })
			a = Model.actionState("Duel1v1Card", { State = "AddingBots", QueueId = "Duels1v1", StartedAt = 60 }, 81, {})
			t.expect({ a.Key, a.Block }).toEqual({ "AddingBots", "Adding bots " .. DOT .. " 0:21" })
		end)

		t.it("picks the default row (G7), steps sections and rows, and writes the level line", function()
			t.expect(Model.minimalDefault(nil, nil)).toBe("TeamDeathmatchCard")
			t.expect(Model.minimalDefault({ State = "Searching", QueueId = "Duels3v3" }, "Duel1v1Card")).toBe("Trio3v3Card")
			t.expect(Model.minimalDefault({ State = "Idle" }, "Duel1v1Card")).toBe("Duel1v1Card")
			t.expect(Model.minimalDefault(nil, "RankedCard")).toBe("TeamDeathmatchCard")
			t.expect(Model.sectionStep("TeamDeathmatchCard", 1)).toBe("Duel1v1Card")
			-- (2026-11-13, round 4, Remove Ranked) without the RANKED section, Duels is the last one
			t.expect(Model.sectionStep("Duo2v2Card", 1)).toBe(if RANKED then "RankedCard" else "Duo2v2Card")
			if RANKED then
				t.expect(Model.sectionStep("RankedCard", 1)).toBe("RankedCard")
			end
			t.expect(Model.sectionStep("Duo2v2Card", -1)).toBe("CaptureTheFlagCard")
			t.expect(Model.rowStep("FreeForAllCard", 1)).toBe("Duel1v1Card")
			t.expect(Model.rowStep("FreeForAllCard", 1, 1)).toBe("FreeForAllCard")
			t.expect(Model.rowStep("CaptureTheFlagCard", -1)).toBe("CaptureTheFlagCard")
			t.expect(Model.minimalOrder()).toEqual(ORDER)
			-- (2026-11-13, overnight decision) relative to RankedConfig.AntiFarm.MinLevel (was a copied 100)
			local need = Model.Minimal.RankedLevel
			local line, frac = Model.levelLine(need - 2)
			t.expect(line).toBe(("You're level %d " .. DOT .. " 2 levels to go"):format(need - 2))
			t.expect(frac).toBeCloseTo((need - 2) / need, 1e-6)
			t.expect((Model.levelLine(need - 1))).toBe(("You're level %d " .. DOT .. " 1 level to go"):format(need - 1))
			t.expect((Model.levelLine(need + 18))).toBe(("You're level %d " .. DOT .. " Ranked opens soon"):format(need + 18))
			t.expect(select(2, Model.levelLine(need + 50))).toBe(1)
		end)

		t.it("states the facts the playlists really have (QueueConfig, G13)", function()
			local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any
			local playlists = QueueConfig.Playlists
			for card, queueId in QUEUES do
				t.expect(Model.queueOf(card) or "").toBe(queueId)
			end
			for _, card in { "CaptureTheFlagCard", "TeamDeathmatchCard" } do
				local p = playlists[QUEUES[card]]
				local facts = Model.minimalFacts(card)
				t.expect(facts[1][2]).toBe(("%d v %d"):format(p.TeamSize, p.TeamSize))
				t.expect(p.MaxHumans).toBe(4)
				t.expect(p.JoinInProgress).toBe(true)
				t.expect(p.BotFill).toBe(true)
			end
			local ffa = playlists.QuickFreeForAll
			t.expect(ffa.MaxPlayers).toBe(8)
			t.expect(ffa.MaxPartySize).toBe(4) -- (2026-11-08, PartyUI D8) parties may queue Free-for-all (QueueConfig FFA_PARTY_SIZE; was 1)
			t.expect(Model.minimalFacts("FreeForAllCard")[1][2]).toBe("No teams " .. DOT .. " 8 players")
			for n, card in { "Duel1v1Card", "Duo2v2Card", "Trio3v3Card", "Squad4v4Card" } do
				local p = playlists[QUEUES[card]]
				local facts = Model.minimalFacts(card, "Bots")
				t.expect(p.TeamSize).toBe(n)
				t.expect(facts[1][2]).toBe(("%d v %d"):format(n, n))
				t.expect(p.MapPool[1]).toBe(("Starter%dv%d"):format(n, n))
				t.expect(facts[4][2]).toBe(("Starter Arena %dv%d"):format(n, n))
			end
			t.expect(Model.minimalFacts("Duel1v1Card", "Bots")[2][2]).toBe("You vs a bot, for now")
			t.expect(Model.minimalFacts("Duo2v2Card", "HumansOnly")[2][2]).toBe("Real players only")
			-- (2026-11-06, real players first) the live fill
			t.expect(Model.minimalFacts("Duel1v1Card", "RealFirst")[2][2]).toBe("A real player first, else a bot")
			t.expect(Model.minimalFacts("Squad4v4Card", "RealFirst")[2]).toEqual({ "Players", "Real players first " .. DOT .. " bots fill the rest", "Real players first + bots" })
			t.expect(#Model.minimalFacts("RankedCard")).toBe(0)
		end)
	end)

	-- ------------------------------------------------------------------------------------------------ controller + binder

	t.describe("GamemodesController + GamemodesMinimal", function()
		t.it("binds the minimal binder when the gui has a Minimal frame (hides Screen), else today's binder", function()
			local r = rig()
			local info = Controller:Inspect()
			t.expect(info.Design).toBe("Minimal")
			t.expect(info.StayOpen).toBe(true)
			t.expect(r.Gui.Screen.Visible).toBe(false)
			t.expect(r.Gui.Minimal.Visible).toBe(true)
			t.expect(r.Gui:GetAttribute("ShowsSearch")).toBe(true)
			t.expect(info.Warnings).toBe(0)
			done(r)
			local r2 = rig(function(gui)
				gui:SetAttribute("Style", "Current")
			end)
			t.expect(Controller:Inspect().Design == "Minimal").toBe(false)
			t.expect(r2.Gui.Screen.Visible).toBe(true)
			done(r2)
			local r4 = rig(nil, { Minimal = function(): boolean
				return false
			end })
			t.expect(Controller:Inspect().Design == "Minimal").toBe(false)
			done(r4)
		end)

		t.it("shows the selected mode in words: Arcade, Duels, Ranked (locked, your level)", function()
			local r = rig()
			show(r)
			t.expect(view().Selected).toBe("TeamDeathmatchCard")
			t.expect(view().Body.Title).toBe("Team Deathmatch")
			t.expect(view().Body.Facts[3]).toEqual({ "Joining", "Drops you into a match in progress, or starts one" })
			t.expect(Controller:Press("Row_Duo2v2Card")).toBe(true)
			steps(r, 0.2)
			local v = view()
			t.expect(v.Selected).toBe("Duo2v2Card")
			t.expect(v.Body.Section).toBe("DUELS")
			t.expect(v.Body.Title).toBe("2v2")
			t.expect(v.Body.Facts[1]).toEqual({ "Teams", "2 v 2" })
			t.expect(v.Body.Facts[4]).toEqual({ "Map", "Starter Arena 2v2" })
			t.expect(v.Body.Steps).toBe(true)
			t.expect(v.Rows.Duo2v2Card.Selected).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Selected).toBe(false)
			if RANKED then
				Controller:Press("Row_RankedCard")
				steps(r, 0.2)
				v = view()
				t.expect(v.Body.Lock).toBe(true)
				t.expect(v.Body.LockSub).toBe((Model.levelLine(23))) -- (2026-11-13, overnight decision) the level owner's line
				t.expect(v.Action.Primary).toBe("Locked " .. DOT .. " level " .. Model.Minimal.RankedLevel)
				t.expect(v.Action.PrimaryKind).toBe("Disabled")
			else -- (2026-11-13, round 4, Remove Ranked) no Ranked row to press; a saved frame's one stays hidden
				t.expect(Controller:Press("Row_RankedCard")).toBe(false)
				t.expect(view().Selected).toBe("Duo2v2Card")
				for _, path in { "Rows.Row_RankedCard", "Sec_Ranked", "Tabs.Tab_3" } do
					local part = find(r.Gui, "Minimal.Canvas.Shell.Content.List." .. path)
					t.expect(part == nil or part.Visible == false).toBe(true)
				end
			end
			t.expect(v.Currency).toEqual({ Coins = "133,711", Gems = "0" })
			done(r)
		end)

		t.it("Play joins and the screen stays up with the search in place: block, clock, Cancel, the row's clock (G4)", function()
			local r = rig()
			show(r)
			t.expect(has(view().HintLabels, "Play")).toBe(true)
			t.expect(Controller:Press("Play")).toBe(true)
			t.expect(has(r.Calls, "Join QuickTeamDeathmatch")).toBe(true)
			search(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server })
			steps(r, 5.1)
			local v = view()
			t.expect(has(r.Calls, "Back")).toBe(false)
			t.expect(Controller:Inspect().Shown).toBe(true)
			t.expect(v.Action.Key).toBe("Searching")
			t.expect(v.Action.Block).toBe("Searching Team Deathmatch " .. DOT .. " 0:05")
			t.expect(v.Action.Cancel).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Status).toBe("0:05")
			t.expect(Controller:Inspect().LastQueued).toBe("TeamDeathmatchCard")
			t.expect(has(v.HintLabels, "Cancel search")).toBe(true)
			t.expect(has(v.HintLabels, "Play")).toBe(false) -- (2026-10-30: Enter does nothing on your own search's block)
			done(r)
		end)

		t.it("another mode while searching says Switch, and Switch joins that mode", function()
			local r = rig()
			show(r)
			search(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server - 9 })
			Controller:Press("Row_Trio3v3Card")
			steps(r, 0.2)
			local v = view()
			t.expect(v.Action.Key).toBe("Switch")
			t.expect(v.Action.Primary).toBe("Switch to 3v3")
			t.expect(string.find(v.Action.Note, "Searching Team Deathmatch", 1, true) ~= nil).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Status).toBe("0:09")
			t.expect(has(v.HintLabels, "Cancel search")).toBe(true) -- (X / C cancel the running search from any row)
			t.expect(has(v.HintLabels, "Switch")).toBe(true) -- (2026-10-30: Enter / A says what the button does)
			t.expect(has(v.HintLabels, "Play")).toBe(false)
			Controller:Press("Play")
			t.expect(has(r.Calls, "Join Duels3v3")).toBe(true)
			t.expect(binder():Key("Cancel")).toBe(true)
			t.expect(has(r.Calls, "Leave")).toBe(true)
			done(r)
		end)

		t.it("Cancel leaves the search and shows the toast; C does nothing without a search", function()
			local r = rig()
			show(r)
			t.expect(binder():Key("Cancel")).toBe(false)
			search(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server })
			steps(r, 0.2)
			t.expect(Controller:Press("Cancel")).toBe(true)
			t.expect(has(r.Calls, "Leave")).toBe(true)
			t.expect(view().Toasts).toEqual({ "Search cancelled" })
			search(r, { State = "Idle", QueueId = "QuickTeamDeathmatch", Reason = "Left" })
			steps(r, 0.2)
			t.expect(view().Action.Key).toBe("Play")
			t.expect(Controller:Inspect().Refused).toBe(nil)
			done(r)
		end)

		t.it("Match found drops Cancel and closes the screen 1.2 s later (G5)", function()
			local r = rig()
			show(r)
			Controller:Press("Row_Duo2v2Card")
			Controller:Press("Play")
			search(r, { State = "Searching", QueueId = "Duels2v2", StartedAt = r.State.Server })
			steps(r, 0.5)
			search(r, { State = "Found", QueueId = "Duels2v2", StartedAt = r.State.Server - 0.5 })
			steps(r, 1.0)
			local v = view()
			t.expect(v.Action.Found).toBe(true)
			t.expect(v.Action.Cancel).toBe(false)
			t.expect(v.Rows.Duo2v2Card.Status).toBe("Found")
			t.expect(has(r.Calls, "Back")).toBe(false)
			steps(r, 0.3)
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)

		t.it("a refused join keeps the screen up and says why; a server's reason too, then the line goes", function()
			local r = rig()
			show(r)
			r.Matchmaking.Result = false
			Controller:Press("Play")
			steps(r, 0.2)
			local v = view()
			t.expect(v.Action.Key).toBe("Refused")
			t.expect(v.Action.Note).toBe("Couldn't start the search")
			t.expect(v.Action.NoteTone).toBe("Danger")
			steps(r, 1)
			t.expect(has(r.Calls, "Back")).toBe(false)
			steps(r, 1.5)
			t.expect(view().Action.Key).toBe("Play")
			r.Matchmaking.Result = true
			search(r, { State = "Cancelled", QueueId = "Duels1v1", Reason = "Cooldown", StartedAt = r.State.Server })
			steps(r, 0.2)
			t.expect(view().Action.Note).toBe("Wait a moment, then try again.")
			done(r)
		end)

		t.it("Ranked, Matchmaking = false and a missing MatchmakingController never join", function()
			local r = rig()
			show(r)
			if RANKED then
				Controller:Press("Row_RankedCard")
				Controller:Press("Play")
				binder():Key("Play")
				t.expect(has(r.Calls, "Join QuickTeamDeathmatch")).toBe(false)
				t.expect(#r.Calls).toBe(0)
			else -- (2026-11-13, round 4, Remove Ranked) no Ranked row to select, so nothing can queue ranked
				t.expect(Controller:Press("Row_RankedCard")).toBe(false)
				t.expect(view().Selected).toBe("TeamDeathmatchCard")
				t.expect(#r.Calls).toBe(0)
			end
			done(r)
			local r2 = rig(function(gui)
				gui:SetAttribute("Matchmaking", false)
			end)
			show(r2)
			t.expect(view().Action.Key).toBe("Off")
			Controller:Press("Play")
			t.expect(#r2.Calls).toBe(0)
			done(r2)
			local r3 = rig()
			r3.State.HasMatchmaking = false
			show(r3)
			t.expect(view().Action.Key).toBe("Off")
			done(r3)
		end)

		t.it("selects the searched mode, else the last mode queued, else Team Deathmatch; registers it as the default", function()
			local r = rig()
			show(r)
			t.expect(view().Selected).toBe("TeamDeathmatchCard")
			t.expect(r.State.Pick()).toBe(find(r.Gui, "Minimal.Canvas.Shell.Content.List.Rows.Row_TeamDeathmatchCard"))
			Controller:Press("Row_Duel1v1Card")
			Controller:Press("Play")
			r.State.Shown = false
			Controller:SetShown(false)
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.3)
			t.expect(view().Selected).toBe("Duel1v1Card")
			search(r, { State = "Searching", QueueId = "Duels3v3", StartedAt = r.State.Server })
			Controller:SetShown(false)
			Controller:SetShown(true)
			steps(r, 0.3)
			t.expect(view().Selected).toBe("Trio3v3Card")
			t.expect(r.State.Pick()).toBe(find(r.Gui, "Minimal.Canvas.Shell.Content.List.Rows.Row_Trio3v3Card"))
			done(r)
		end)

		t.it("keys: E / RB next section, Q / LB previous, Up / Down rows", function()
			local r = rig()
			show(r)
			local b = binder()
			b:Key("Next")
			t.expect(view().Selected).toBe("Duel1v1Card")
			b:Key("Next")
			-- (2026-11-13, round 4, Remove Ranked) without the RANKED section, Duels is the last one: RB stays put
			t.expect(view().Selected).toBe(if RANKED then "RankedCard" else "Duel1v1Card")
			if RANKED then
				b:Key("Prev")
				t.expect(view().Selected).toBe("Duel1v1Card")
			end
			b:Key("Down")
			t.expect(view().Selected).toBe("Duo2v2Card")
			b:Key("Up")
			b:Key("Up")
			t.expect(view().Selected).toBe("FreeForAllCard")
			done(r)
		end)

		t.it("a double-click on a row plays it (G17); two slow clicks only select", function()
			local r = rig()
			show(r)
			Controller:Press("Row_Squad4v4Card")
			steps(r, 0.5)
			Controller:Press("Row_Squad4v4Card")
			t.expect(has(r.Calls, "Join Duels4v4")).toBe(false)
			steps(r, 0.5)
			Controller:Press("Row_Squad4v4Card")
			steps(r, 0.1)
			Controller:Press("Row_Squad4v4Card")
			t.expect(has(r.Calls, "Join Duels4v4")).toBe(true)
			done(r)
		end)

		t.it("phone mode: section tabs, rows of one section, no rule lines, 3 facts, no key hints (G15)", function()
			local r = rig()
			show(r)
			binder():SetMode("Phone")
			steps(r, 0.2)
			local v = view()
			t.expect(v.Mode).toBe("Phone")
			t.expect(v.Tabs).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Visible).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Rule).toBe(false)
			t.expect(v.Rows.Duel1v1Card.Visible).toBe(false)
			t.expect(#v.Body.Facts).toBe(3)
			t.expect(v.Body.Steps).toBe(false)
			t.expect(v.Hints).toBe("Touch")
			Controller:Press("Tab_2")
			steps(r, 0.3)
			v = view()
			t.expect(v.PhoneSection).toBe(2)
			t.expect(v.Selected).toBe("Duel1v1Card")
			t.expect(v.Rows.Duel1v1Card.Visible).toBe(true)
			t.expect(v.Rows.TeamDeathmatchCard.Visible).toBe(false)
			binder():SetMode("Desktop")
			steps(r, 0.2)
			v = view()
			t.expect(v.Rows.TeamDeathmatchCard.Visible).toBe(true)
			t.expect(#v.Body.Facts).toBe(4)
			done(r)
		end)

		t.it("BackAfterQueue = true brings back the 10-20 quick Back after a queue", function()
			local r = rig(function(gui)
				gui:SetAttribute("BackAfterQueue", true)
			end)
			show(r)
			t.expect(Controller:Inspect().StayOpen).toBe(false)
			Controller:Press("Play")
			steps(r, 0.4)
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)

		t.it("opens with the K1 stagger after Prepare and rests when hidden", function()
			local r = rig()
			r.State.Shown = true
			Controller:SetShown(true)
			local v = view()
			t.expect(v.Prepared).toBe(true)
			t.expect(v.Alpha.List).toBe(0)
			steps(r, 0.6)
			v = view()
			t.expect(v.Entrances).toBe(1)
			t.expect(v.Alpha.List).toBe(1)
			t.expect(v.Alpha.Act).toBe(1)
			r.State.Shown = false
			Controller:SetShown(false)
			t.expect(view().Alpha.Panel).toBe(1)
			done(r)
		end)

		t.it("leaves the gui as it was when it stops: Screen back, Minimal hidden, nothing left behind", function()
			local r = rig()
			show(r)
			search(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.State.Server })
			Controller:Press("Row_RankedCard")
			Controller:Press("Play")
			steps(r, 0.5)
			Controller:Stop()
			t.expect(r.Gui.Screen.Visible).toBe(true)
			t.expect(r.Gui.Minimal.Visible).toBe(false)
			t.expect(r.Gui:GetAttribute("ShowsSearch")).toBe(nil)
			for _, d in r.Gui:GetDescendants() do
				t.expect(d:GetAttribute("MinimalRuntime")).toBe(nil)
			end
			local source = frameSource()
			if source ~= nil then
				t.expect(source.Visible).toBe(false)
				t.expect(source.Parent ~= nil).toBe(true)
			end
			r.Folder:Destroy()
		end)
	end)

	-- ------------------------------------------------------------------------------------------------ the banner (G6)

	t.describe("MatchmakingController HideUnder (G6)", function()
		local MM = require(Controllers.MatchmakingController) :: any
		local function bannerTemplate(): ScreenGui?
			local ui = StarterGui:FindFirstChild("UI")
			local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
			return if live ~= nil and live:IsA("ScreenGui") then live else nil
		end
		local function bannerRig(attr: string?): any
			local folder = Instance.new("Folder")
			folder.Name = FOLDER
			folder.Archivable = false
			folder.Parent = ServerStorage
			local gui = (bannerTemplate() :: ScreenGui):Clone()
			gui.Archivable = false
			gui.Parent = folder
			if attr ~= nil then
				gui:SetAttribute("HideUnder", attr)
			end
			local state = { Clock = 100, Server = 5000, Under = false, Asked = "" }
			MM:Stop()
			MM:UseEnv({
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
				Sound = function() end,
				Invite = function(): any
					return nil
				end,
				Under = function(names: string): boolean
					state.Asked = names
					return state.Under
				end,
			})
			MM:Bind(gui)
			return { Folder = folder, State = state }
		end
		local function run(b: any, seconds: number)
			for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
				b.State.Clock += 1 / 60
				b.State.Server += 1 / 60
				MM:Step(1 / 60)
			end
		end
		local function finish(b: any)
			MM:Stop()
			b.Folder:Destroy()
		end

		t.it("steps aside while a screen that shows the search is up, and lands again when it hides", function()
			if bannerTemplate() == nil then
				return
			end
			local b = bannerRig(nil)
			MM:Join("Duels2v2")
			MM:HandleStatus({ State = "Searching", QueueId = "Duels2v2", SearchStartedAt = b.State.Server })
			t.expect(MM:Inspect().Landed).toBe(true)
			b.State.Under = true
			run(b, 0.1)
			t.expect(b.State.Asked).toBe("GamemodesScreen")
			t.expect(MM:Inspect().Landed).toBe(false)
			t.expect(MM:Inspect().UnderHeld).toBe(true)
			b.State.Under = false
			run(b, 0.3)
			t.expect(MM:Inspect().Landed).toBe(true)
			t.expect(MM:Inspect().UnderHeld).toBe(false)
			finish(b)
		end)

		t.it("a search started under such a screen lands only when it hides; HideUnder = \"\" keeps today's dock", function()
			if bannerTemplate() == nil then
				return
			end
			local b = bannerRig(nil)
			b.State.Under = true
			MM:Join("Duels1v1")
			MM:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = b.State.Server })
			run(b, 0.2)
			t.expect(MM:Inspect().Landed).toBe(false)
			b.State.Under = false
			run(b, 0.3)
			t.expect(MM:Inspect().Landed).toBe(true)
			finish(b)
			local c = bannerRig("")
			c.State.Under = true
			MM:Join("Duels1v1")
			MM:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = c.State.Server })
			run(c, 0.2)
			t.expect(MM:Inspect().Landed).toBe(true)
			t.expect(c.State.Asked).toBe("")
			finish(c)
		end)
	end)
end
