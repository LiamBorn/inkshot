--!strict
--[[
	GamemodesScreen.spec (LobbyHUDNew build, decision D1 ★, Gamemodes session, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2, record reference/gamemodes/build/CHANGES.md; matchmaking build, mm-gm,
	2026-10-20: reference/matchmaking/build/CONTRACT.md, record build/gm/CHANGES.md): the InkShot Gamemodes screen.
	GamemodesController binds a non-Archivable clone of the template (StarterGui.UI.GamemodesScreen when its Version is
	"InkShotGamemodes") parked in ServerStorage, with a fake environment (fake
	LobbyController / MatchmakingController / SoonBubble, a spec clock): nothing is drawn, nothing stays.
	Checks: the template contract (the Capture the Flag card, every card's QueueId, the hidden SEARCHING chips, no
	rotation strip), the pure rules (GamemodesModel), the controller inert without a screen, the queue cards ->
	MatchmakingController:Join + the quick Back, a refused / missing matchmaking, the Matchmaking = false rollback, a
	Playable card -> Spawn({ Direct }), Ranked / invites -> SoonBubble, BACK -> Back, the SEARCHING chip, the version
	line, the headshot, the gamepad default (1v1), the entrance / reset and the hover look.
	(2026-10-29, Lobby Minimal) still today's binder: the clones drop the `Minimal` frame (GamemodesMinimal.spec has it).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.GamemodesController) :: any
local Model = require(Controllers.GamemodesController.GamemodesModel) :: any
-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false (as the model reads it): the binder hides the Ranked
-- card and leaves it unbound; the cases expect what the live switch says
local RANKED = type(Model.rankedShown) ~= "function" or Model.rankedShown()
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local FOLDER = "GamemodesScreenSpec"
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801
local BULLET = "\u{2022}"
local MODES = {
	Duel1v1Card = "Duel",
	Duo2v2Card = "Duo",
	Trio3v3Card = "Trio",
	Squad4v4Card = "Squad",
	RankedCard = "Ranked",
	CaptureTheFlagCard = "CaptureTheFlag",
	TeamDeathmatchCard = "TeamDeathmatch",
	FreeForAllCard = "FreeForAll",
}
local SECTIONS = {
	Duel1v1Card = "Competitive",
	Duo2v2Card = "Competitive",
	Trio3v3Card = "Competitive",
	Squad4v4Card = "Competitive",
	RankedCard = "Competitive",
	CaptureTheFlagCard = "Arcade",
	TeamDeathmatchCard = "Arcade",
	FreeForAllCard = "Arcade",
}
-- reference/matchmaking/build/CONTRACT.md "Playlists"
local QUEUES = {
	Duel1v1Card = "Duels1v1",
	Duo2v2Card = "Duels2v2",
	Trio3v3Card = "Duels3v3",
	Squad4v4Card = "Duels4v4",
	CaptureTheFlagCard = "QuickCaptureTheFlag",
	TeamDeathmatchCard = "QuickTeamDeathmatch",
	FreeForAllCard = "QuickFreeForAll",
}

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotGamemodes" then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:
	-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Minimal") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "InkShotGamemodes" then
		return parked
	end
	-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again (Drafts.GamemodesScreen_PreMatchmaking is the older design)
	return nil
end

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, item in list do
		if item == value then
			n += 1
		end
	end
	return n
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1.5 / 255 and math.abs(a.G - b.G) < 1.5 / 255 and math.abs(a.B - b.B) < 1.5 / 255
end

type Rig = {
	Gui: ScreenGui,
	Folder: Folder,
	Calls: { string },
	Matchmaking: any,
	State: {
		Clock: number,
		Server: number,
		Revealed: boolean,
		Shown: boolean,
		Spawn: boolean,
		HasMatchmaking: boolean,
		Search: any,
		Pick: any,
	},
}

-- a fake MatchmakingController (mm-banner's API: :Join(queueId) -> boolean, :Leave(), :GetState(), .StateChanged)
local function fakeMatchmaking(calls: { string }, state: any): any
	local listeners: { () -> () } = {}
	local fake: any = {}
	fake.Result = true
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
	fake.Listeners = function(): number
		return #listeners
	end
	return fake
end

local function rig(prepare: ((gui: ScreenGui) -> ())?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	-- (2026-10-29, Lobby Minimal) this spec checks today's binder: the clone loses the `Minimal` frame, else the
	-- dispatcher binds GamemodesMinimal (its own spec: Lobby/GamemodesMinimal.spec)
	local minimal = gui:FindFirstChild("Minimal")
	if minimal ~= nil then
		minimal:Destroy()
	end
	if prepare ~= nil then
		prepare(gui)
	end
	local calls: { string } = {}
	local state = {
		Clock = 100,
		Server = 1000000,
		Revealed = true,
		Shown = false,
		Spawn = true,
		HasMatchmaking = true,
		Search = { State = "Idle" } :: any,
		Pick = nil :: any,
	}
	local matchmaking = fakeMatchmaking(calls, state)
	local lobby = {
		Spawn = function(_self: any, options: any): boolean
			table.insert(calls, if type(options) == "table" and options.Direct == true then "Spawn Direct" else "Spawn")
			return true
		end,
		Back = function(_self: any): boolean
			table.insert(calls, "Back")
			return true
		end,
	}
	local lobbyWithoutSpawn = {
		Back = lobby.Back,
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
			return if state.Spawn then lobby else lobbyWithoutSpawn
		end,
		Matchmaking = function(): any
			return if state.HasMatchmaking then matchmaking else nil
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
			return state.Revealed
		end,
		Country = function(): string
			return "US"
		end,
		Ping = function(): number
			return 31.4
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
	})
	Controller:Bind(gui)
	return { Gui = gui, Folder = folder, Calls = calls, Matchmaking = matchmaking, State = state }
end

local function done(r: Rig)
	Controller:Stop()
	r.Folder:Destroy()
end

-- spec clock: env.Clock and the binder's dt move together
local function steps(r: Rig, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		r.State.Clock += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function show(r: Rig)
	r.State.Shown = true
	Controller:SetShown(true)
	steps(r, 3) -- the entrance, at rest
end

local function binder(): any
	return Controller:GetBinder()
end

local function card(r: Rig, name: string): GuiButton
	return find(r.Gui, "Screen." .. SECTIONS[name] .. "." .. name) :: GuiButton
end

local function inspectCard(name: string): any
	for _, item in binder():Inspect().Cards do
		if item.Name == name then
			return item
		end
	end
	return nil
end

-- which cards show their SEARCHING chip (and outline)
local function searched(r: Rig): { string }
	local list = {}
	for name in QUEUES do
		local chip = find(card(r, name), "SearchChip") :: GuiObject
		local glow = find(card(r, name), "SearchGlow") :: GuiObject
		if chip.Visible or glow.Visible then
			table.insert(list, name)
		end
	end
	return list
end

local function chipText(r: Rig, name: string): string
	return (find(card(r, name), "SearchChip.Label") :: TextLabel).Text
end

local ROUND = { Phase = "Round", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", RoundEndsAt = 1000151, Deployed = false }

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("GamemodesScreen (the InkShot Gamemodes template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		Controller:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("template (CONTRACT §2.2; matchmaking CONTRACT)", function()
		t.it("has the screen settings, the marks, the Matchmaking switch and the standard Scaler", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe("InkShotGamemodes")
			t.expect(gui:GetAttribute("Figma")).toBe("962:26 Gamemodes")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui:GetAttribute("Matchmaking")).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui.ZIndexBehavior).toBe(Enum.ZIndexBehavior.Sibling)
			t.expect(gui.ResetOnSpawn).toBe(false)
			local scaler = gui:FindFirstChild("Scaler")
			t.expect(scaler ~= nil and scaler:IsA("LocalScript")).toBe(true)
			local source = (scaler :: any).Source :: string
			t.expect(#source).toBe(SCALER_BYTES)
			t.expect(sum(source)).toBe(SCALER_SUM)
		end)

		t.it("names every mode card with its ModeId and QueueId (Ranked none); no card is Playable", function()
			local gui = template() :: ScreenGui
			for name, modeId in MODES do
				local button = find(gui, "Screen." .. SECTIONS[name] .. "." .. name)
				t.expect(button ~= nil and button:IsA("ImageButton")).toBe(true)
				t.expect((button :: Instance):GetAttribute("ModeId")).toBe(modeId)
				t.expect((button :: Instance):GetAttribute("QueueId")).toBe(QUEUES[name])
				t.expect((button :: Instance):GetAttribute("Playable") == true).toBe(false)
			end
			t.expect(find(gui, "Screen.Arcade.GunGameCard")).toBe(nil)
			for _, spec in Model.Cards do
				t.expect(spec.QueueId).toBe(QUEUES[spec.Name])
			end
		end)

		t.it("has the Capture the Flag card's art and texts (Figma 962:343)", function()
			local gui = template() :: ScreenGui
			local ctf = find(gui, "Screen.Arcade.CaptureTheFlagCard") :: Instance
			for _, gone in { "Sniper", "Pistol", "Pistol2" } do
				t.expect(ctf:FindFirstChild(gone)).toBe(nil)
			end
			for _, path in { "SplatMagenta", "SplatLime", "CrossedFlags.FlagLime", "CrossedFlags.FlagMagenta" } do
				local art = find(ctf, path)
				t.expect(art ~= nil and art:IsA("ImageLabel")).toBe(true)
				t.expect(string.match((art :: ImageLabel).Image, "^rbxassetid://%d+$") ~= nil).toBe(true)
			end
			t.expect(near((find(ctf, "SplatMagenta") :: ImageLabel).ImageColor3, Color3.fromRGB(236, 40, 206))).toBe(true)
			t.expect(near((find(ctf, "SplatLime") :: ImageLabel).ImageColor3, Color3.fromRGB(150, 226, 16))).toBe(true)
			t.expect((find(ctf, "Title.Text") :: TextLabel).Text).toBe("Capture the Flag")
			t.expect((find(ctf, "Title.Shadow") :: TextLabel).Text).toBe("Capture the Flag")
			t.expect((find(ctf, "Subtitle.Text") :: TextLabel).Text).toBe("Steal the enemy flag to score!")
			t.expect((find(ctf, "ArcadeChip.Label") :: TextLabel).Text).toBe("ARCADE")
		end)

		t.it("has BACK, the version line, the party row, and no rotation strip on Team Deathmatch", function()
			local gui = template() :: ScreenGui
			t.expect((find(gui, "Screen.BackBtn") :: Instance):IsA("GuiButton")).toBe(true)
			t.expect((find(gui, "Screen.Version") :: Instance):IsA("TextLabel")).toBe(true)
			t.expect((find(gui, "Screen.Party.Me") :: Instance):IsA("ImageLabel")).toBe(true)
			for i = 1, 3 do
				t.expect((find(gui, "Screen.Party.Invite" .. i) :: Instance):IsA("GuiButton")).toBe(true)
			end
			for _, gone in { "NowPlaying", "Live", "JoinGlow" } do
				t.expect(find(gui, "Screen.Arcade.TeamDeathmatchCard." .. gone)).toBe(nil)
			end
		end)

		t.it("gives every queue card a hidden SEARCHING chip and lime outline (G6), Ranked none", function()
			local gui = template() :: ScreenGui
			for name in QUEUES do
				local button = find(gui, "Screen." .. SECTIONS[name] .. "." .. name) :: GuiObject
				local chip = find(button, "SearchChip") :: Frame
				local glow = find(button, "SearchGlow") :: Frame
				t.expect(chip ~= nil and glow ~= nil).toBe(true)
				t.expect(chip.Visible).toBe(false)
				t.expect(glow.Visible).toBe(false)
				local label = find(chip, "Label") :: TextLabel
				t.expect(label.Text).toBe("SEARCHING 0:00")
				t.expect(near(label.TextColor3, Color3.fromRGB(26, 26, 26))).toBe(true)
				local gradient = chip:FindFirstChildOfClass("UIGradient") :: UIGradient
				t.expect(near(gradient.Color.Keypoints[1].Value, Color3.fromRGB(230, 255, 116))).toBe(true)
				t.expect(near(gradient.Color.Keypoints[#gradient.Color.Keypoints].Value, Color3.fromRGB(169, 228, 44))).toBe(true)
				local stroke = glow:FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(near(stroke.Color, Color3.fromRGB(178, 240, 44))).toBe(true)
				t.expect(stroke.Thickness).toBe(3)
				-- 22 design px tall, its top-left at (10, 11) of the card (scale of the card's own design size)
				local section = button.Parent :: GuiObject
				local ch = button.Size.Y.Scale * section.Size.Y.Scale * 1080
				local cw = button.Size.X.Scale * section.Size.X.Scale * 1920
				t.expect(chip.Size.Y.Scale * ch).toBeCloseTo(22, 0.05)
				t.expect(chip.Position.Y.Scale * ch - 11).toBeCloseTo(11, 0.05)
				t.expect(chip.Position.X.Scale * cw - chip.Size.X.Scale * cw / 2).toBeCloseTo(10, 0.05)
				t.expect(chip.ZIndex > glow.ZIndex).toBe(true)
			end
			local ranked = find(gui, "Screen.Competitive.RankedCard") :: Instance
			t.expect(ranked:FindFirstChild("SearchChip")).toBe(nil)
			t.expect(ranked:FindFirstChild("SearchGlow")).toBe(nil)
		end)

		t.it("anchors every GuiObject at 0.5, 0.5 and has no full-screen Active frame", function()
			local gui = template() :: ScreenGui
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
					end
					if d.Active and not d:IsA("GuiButton") and d.Size.X.Scale >= 0.99 and d.Size.Y.Scale >= 0.99 then
						t.fail("full-screen Active frame: " .. d:GetFullName())
					end
				end
			end
			local backdrop = find(gui, "Screen.Backdrop") :: GuiObject
			t.expect(backdrop ~= nil).toBe(true)
			t.expect(backdrop.Active).toBe(false)
		end)
	end)

	t.describe("GamemodesModel", function()
		t.it("formats the countdown (rounded up, never negative)", function()
			t.expect(Model.clock(151)).toBe("2:31")
			t.expect(Model.clock(150.2)).toBe("2:31")
			t.expect(Model.clock(59.4)).toBe("1:00")
			t.expect(Model.clock(0)).toBe("0:00")
			t.expect(Model.clock(-5)).toBe("0:00")
			t.expect(Model.clock(nil)).toBe("0:00")
			t.expect(Model.clock(0 / 0)).toBe("0:00")
		end)

		t.it("formats the search time (rounded down, never negative)", function()
			t.expect(Model.elapsed(5.9)).toBe("0:05")
			t.expect(Model.elapsed(60)).toBe("1:00")
			t.expect(Model.elapsed(659.99)).toBe("10:59")
			t.expect(Model.elapsed(-3)).toBe("0:00")
			t.expect(Model.elapsed(nil)).toBe("0:00")
			t.expect(Model.elapsed(0 / 0)).toBe("0:00")
		end)

		t.it("finds the searched card and its chip text from MatchmakingController's state", function()
			local queueId, text = Model.searching({ State = "Searching", QueueId = "Duels2v2", StartedAt = 995 }, 1000.4)
			t.expect(queueId).toBe("Duels2v2")
			t.expect(text).toBe("SEARCHING 0:05")
			for _, state in { "Requesting", "AddingBots", "Starting" } do
				local id, chip = Model.searching({ State = state, QueueId = "QuickFreeForAll" }, 1000)
				t.expect(id).toBe("QuickFreeForAll")
				t.expect(chip).toBe("SEARCHING 0:00")
			end
			for _, state in { "Idle", "Found", "Teleporting", "Joining", "Cancelled" } do
				t.expect((Model.searching({ State = state, QueueId = "Duels1v1", StartedAt = 990 }, 1000))).toBe(nil)
			end
			t.expect((Model.searching({ State = "Searching" }, 1000))).toBe(nil)
			t.expect((Model.searching(nil, 1000))).toBe(nil)
		end)

		t.it("names maps short, from the vote, or prettified", function()
			t.expect(Model.mapName("TidewaterPlaza")).toBe("Tidewater")
			t.expect(Model.mapName("TestingMap")).toBe("Testing Map")
			local vote = { Options = { { MapId = "CoralDocks", DisplayName = "Coral Docks Deluxe", Votes = 0, Voters = {} } } }
			t.expect(Model.mapName("CoralDocks", vote)).toBe("Coral Docks Deluxe")
			t.expect(Model.mapName("CoralDocks")).toBe("Coral Docks")
			t.expect(Model.mapName(nil)).toBe("")
		end)

		t.it("builds a Join card's strip for every rotation phase", function()
			local catalog = function(id: string): string
				return ({ CaptureTheFlag = "Capture the Flag", TeamDeathmatch = "Team Deathmatch" } :: any)[id] or id
			end
			local round = Model.strip(ROUND, 1000000, catalog)
			t.expect(round.Text).toBe("Capture the Flag on Tidewater " .. BULLET .. " 2:31")
			t.expect(round.Chip).toBe("NOW PLAYING")
			t.expect(round.Live).toBe(true)
			local noClock = Model.strip({ Phase = "Round", MapId = "TestingMap", ModeId = "TeamDeathmatch" }, 1000000, catalog)
			t.expect(noClock.Text).toBe("Team Deathmatch on Testing Map")
			for _, phase in { "Results", "Voting", "Loading" } do
				local between = Model.strip({ Phase = phase, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag" }, 1000000, catalog)
				t.expect(between.Text).toBe("Next round soon")
				t.expect(between.Chip).toBe("NEXT ROUND")
				t.expect(between.Live).toBe(false)
			end
			t.expect(Model.strip(nil, nil).Text).toBe("Next round soon")
		end)

		t.it("keeps the version line's shape without LoadoutModel", function()
			t.expect(Model.version(12544, "US", 31.4)).toBe("v12544 (BETA) " .. BULLET .. " US " .. BULLET .. " 31ms")
			t.expect(Model.version(12544, nil, nil)).toBe("v12544 (BETA)")
		end)
	end)

	t.describe("GamemodesController", function()
		t.it("stays inert without a screen: no binder, no warnings", function()
			Controller:Stop()
			Controller:Bind(nil)
			Controller:HandleRotation(ROUND)
			Controller:SetShown(true)
			Controller:Step(1 / 60)
			Controller:SetShown(false)
			local state = Controller:Inspect()
			t.expect(state.Bound).toBe(false)
			t.expect(state.Warnings).toBe(0)
			t.expect(Controller:Press("TeamDeathmatchCard")).toBe(false)
		end)

		t.it("binds the screen, listens to MatchmakingController and registers the 1v1 card as the gamepad default", function()
			local r = rig()
			local state = Controller:Inspect()
			t.expect(state.Bound).toBe(true)
			t.expect(state.DefaultRegistered).toBe(true)
			t.expect(state.MatchmakingListening).toBe(true)
			t.expect(r.Matchmaking.Listeners()).toBe(1)
			t.expect(r.State.Pick ~= nil).toBe(true)
			t.expect(r.State.Pick()).toBe(card(r, "Duel1v1Card"))
			t.expect(binder():Inspect().Default).toBe("Duel1v1Card")
			t.expect(binder():Inspect().Join).toBe(nil)
			done(r)
			t.expect(r.Matchmaking.Listeners()).toBe(0)
		end)

		t.it("every queue card joins its playlist, splashes, then goes Back (quick, after the splash)", function()
			for name, queueId in QUEUES do
				local r = rig()
				show(r)
				t.expect(Controller:Press(name)).toBe(true)
				t.expect(r.Calls[1]).toBe("Join " .. queueId)
				t.expect(has(r.Calls, "Back")).toBe(false) -- the splash reads first
				t.expect(Controller:Inspect().BackPending).toBe(true)
				local view = binder():Inspect()
				t.expect(view.Splash.Count).toBe(1)
				t.expect(view.Splash.Last).toBe(name)
				t.expect(view.Presses[#view.Presses]).toBe("Queue:" .. name)
				steps(r, 0.05)
				t.expect(inspectCard(name).Press < 1).toBe(true) -- the dip
				steps(r, Model.QueueBack)
				t.expect(count(r.Calls, "Back")).toBe(1)
				t.expect(has(r.Calls, "Spawn")).toBe(false)
				t.expect(has(r.Calls, "Soon " .. name)).toBe(false)
				done(r)
			end
		end)

		t.it("a real click path (UiFx.Activate) on a queue card joins", function()
			local r = rig()
			show(r)
			UiFx.Activate(card(r, "CaptureTheFlagCard"))
			task.wait()
			t.expect(count(r.Calls, "Join QuickCaptureTheFlag")).toBe(1)
			done(r)
		end)

		t.it("a refused join keeps the screen up; no MatchmakingController says Soon!", function()
			local r = rig()
			show(r)
			r.Matchmaking.Result = false
			Controller:Press("Duel1v1Card")
			t.expect(count(r.Calls, "Join Duels1v1")).toBe(1)
			steps(r, 1)
			t.expect(has(r.Calls, "Back")).toBe(false)
			r.State.HasMatchmaking = false
			Controller:Press("Trio3v3Card")
			t.expect(has(r.Calls, "Soon Trio3v3Card")).toBe(true)
			steps(r, 1)
			t.expect(has(r.Calls, "Back")).toBe(false)
			t.expect(Controller:Inspect().Warnings).toBe(0)
			done(r)
		end)

		t.it("the rollback: Matchmaking = false makes the queue cards say Soon! again", function()
			local r = rig(function(gui: ScreenGui)
				gui:SetAttribute("Matchmaking", false)
			end)
			show(r)
			for name in QUEUES do
				Controller:Press(name)
				t.expect(has(r.Calls, "Soon " .. name)).toBe(true)
			end
			t.expect(binder():Inspect().Matchmaking).toBe(false)
			t.expect(binder():Inspect().Splash.Count).toBe(0)
			for _, entry in r.Calls do
				t.expect(string.sub(entry, 1, 4) == "Join").toBe(false)
			end
			done(r)
		end)

		t.it("a Playable card (rollback) leaves a running search and deploys directly", function()
			local r = rig(function(gui: ScreenGui)
				gui:SetAttribute("Matchmaking", false)
				local tdm = find(gui, "Screen.Arcade.TeamDeathmatchCard") :: Instance
				tdm:SetAttribute("Playable", true)
			end)
			show(r)
			t.expect(binder():Inspect().Join).toBe("TeamDeathmatchCard")
			r.State.Search = { State = "Searching", QueueId = "Duels1v1", StartedAt = r.State.Server - 3 }
			Controller:Press("TeamDeathmatchCard")
			t.expect(r.Calls[1]).toBe("Leave")
			t.expect(r.Calls[2]).toBe("Spawn Direct")
			r.State.Spawn = false
			Controller:Press("TeamDeathmatchCard")
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)

		t.it("Ranked and the invite slots answer Soon!, BACK goes Back", function()
			local r = rig()
			if RANKED then
				Controller:Press("RankedCard")
				t.expect(has(r.Calls, "Soon RankedCard")).toBe(true)
			else -- (2026-11-13, round 4, Remove Ranked) the Ranked card is hidden and not bound: nothing to press
				t.expect(Controller:Press("RankedCard")).toBe(false)
				t.expect(has(r.Calls, "Soon RankedCard")).toBe(false)
				t.expect(card(r, "RankedCard").Visible).toBe(false)
			end
			for i = 1, 3 do
				Controller:Press("Invite" .. i)
				t.expect(has(r.Calls, "Soon Invite" .. i)).toBe(true)
			end
			t.expect(has(r.Calls, "Spawn")).toBe(false)
			for _, entry in r.Calls do
				t.expect(string.sub(entry, 1, 4) == "Join").toBe(false)
			end
			Controller:Press("BackBtn")
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)

		t.it("puts the SEARCHING chip on the searched card, ticks it, moves it on a switch, drops it when found", function()
			local r = rig()
			show(r)
			t.expect(#searched(r)).toBe(0)
			r.State.Search = { State = "Searching", QueueId = "Duels2v2", StartedAt = r.State.Server - 5 }
			r.Matchmaking.Fire()
			t.expect(searched(r)).toEqual({ "Duo2v2Card" })
			t.expect(chipText(r, "Duo2v2Card")).toBe("SEARCHING 0:05")
			t.expect(inspectCard("Duo2v2Card").Glow).toBe(true)
			r.State.Server += 61
			steps(r, 0.3)
			t.expect(chipText(r, "Duo2v2Card")).toBe("SEARCHING 1:06")
			-- a switch: the chip moves, the clock restarts with the new search
			r.State.Search = { State = "Searching", QueueId = "QuickFreeForAll", StartedAt = r.State.Server }
			r.Matchmaking.Fire()
			t.expect(searched(r)).toEqual({ "FreeForAllCard" })
			t.expect(chipText(r, "FreeForAllCard")).toBe("SEARCHING 0:00")
			r.State.Search = { State = "AddingBots", QueueId = "QuickFreeForAll", StartedAt = r.State.Server - 20 }
			steps(r, 0.3) -- the 4 Hz refresh, no signal
			t.expect(chipText(r, "FreeForAllCard")).toBe("SEARCHING 0:20")
			r.State.Search = { State = "Found", QueueId = "QuickFreeForAll", StartedAt = r.State.Server - 20 }
			r.Matchmaking.Fire()
			t.expect(#searched(r)).toBe(0)
			-- a search running before the screen binds shows at once
			r.State.Search = { State = "Searching", QueueId = "Duels1v1", StartedAt = r.State.Server - 2 }
			Controller:Bind(nil)
			Controller:Bind(r.Gui)
			t.expect(searched(r)).toEqual({ "Duel1v1Card" })
			r.State.Search = { State = "Idle" }
			r.Matchmaking.Fire()
			t.expect(#searched(r)).toBe(0)
			done(r)
		end)

		t.it("writes the version line and your headshot", function()
			local r = rig()
			local view = binder():Inspect()
			t.expect(view.Version).toBe("v12544 (BETA) " .. BULLET .. " United States " .. BULLET .. " 31ms")
			t.expect(view.Headshot).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect((find(r.Gui, "Screen.Party.Me") :: ImageLabel).Image).toBe(view.Headshot)
			done(r)
		end)

		t.it("lands the cards when the screen is revealed and resets when hidden", function()
			local r = rig()
			r.State.Revealed = false
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.5)
			local view = binder():Inspect()
			t.expect(view.Entrance.Prepared).toBe(true)
			t.expect(view.Entrance.Count).toBe(0)
			t.expect(card(r, "Duel1v1Card").Visible).toBe(false)
			r.State.Revealed = true
			steps(r, 0.25)
			t.expect(binder():Inspect().Entrance.Count).toBe(1)
			t.expect(card(r, "Duel1v1Card").Visible).toBe(true)
			t.expect(card(r, "FreeForAllCard").Visible).toBe(false) -- the last card lands ~0.9 s in
			steps(r, 3)
			view = binder():Inspect()
			t.expect(view.Entrance.Playing).toBe(false)
			for _, item in view.Cards do
				t.expect(item.Visible).toBe(true)
				t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			end
			-- hidden mid-entrance: everything back at rest
			Controller:SetShown(true)
			steps(r, 0.25)
			Controller:SetShown(false)
			for _, item in binder():Inspect().Cards do
				t.expect(item.Visible).toBe(true)
				t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			end
			done(r)
		end)

		t.it("lifts, grows and yellows a hovered card, and lets go", function()
			local r = rig()
			show(r)
			local button = card(r, "CaptureTheFlagCard")
			local baseY = button.Position.Y.Scale
			binder():SetHover("CaptureTheFlagCard", true)
			steps(r, 1)
			local item = inspectCard("CaptureTheFlagCard")
			t.expect(item.Hover).toBeCloseTo(1, 1e-3)
			t.expect(item.Scale).toBeCloseTo(1.04, 1e-3)
			t.expect(item.TitleYellow).toBe(true)
			t.expect(baseY - button.Position.Y.Scale).toBeGreaterThan(0)
			binder():SetHover("CaptureTheFlagCard", false)
			steps(r, 1)
			item = inspectCard("CaptureTheFlagCard")
			t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			t.expect(item.TitleYellow).toBe(false)
			t.expect(button.Position.Y.Scale).toBeCloseTo(baseY, 1e-6)
			done(r)
		end)

		t.it("leaves the clone at rest, its splash layer gone and the template untouched when it stops", function()
			local r = rig()
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.3)
			binder():SetHover(if RANKED then "RankedCard" else "Squad4v4Card", true) -- (round 4, Remove Ranked) a bound card
			steps(r, 0.2)
			t.expect(find(r.Gui, "Screen.GamemodesInkFx") ~= nil).toBe(true)
			Controller:Stop()
			task.wait()
			t.expect(find(r.Gui, "Screen.GamemodesInkFx")).toBe(nil)
			local source = template() :: ScreenGui
			for name in MODES do
				local live = card(r, name)
				local original = find(source, "Screen." .. SECTIONS[name] .. "." .. name) :: GuiButton
				t.expect(live.Size).toBe(original.Size)
				t.expect(live.Position).toBe(original.Position)
				t.expect(live.Rotation).toBe(original.Rotation)
				t.expect(live.Visible).toBe(true)
			end
			t.expect(find(source, "Screen.GamemodesInkFx")).toBe(nil)
			t.expect(source.Enabled).toBe(false)
			r.Folder:Destroy()
		end)
	end)
end
